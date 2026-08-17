# WRF v4.8.0 OpenACC GPU Port — Project Log (MASTER / START HERE)


> ## STATUS 2026-08-16 — read this before trusting anything below
>
> Ported and validated since this document was last accurate: all four microphysics schemes
> (Kessler, WSM5, WSM6, WSM7), the full RRTMG longwave+shortwave chain including every
> cloud-overlap mode and both McICA RNGs, and the **thermal-diffusion slab land surface
> (`sf_surface_physics=1`, commit `02d6e63`, −7.404% on the 400³ step)**.
>
> Current documents, in reading order:
> - `SLAB_PORT_RESULTS.md` — the slab port, its evidence and its traps (newest work)
> - `UNIVERSAL_PORT_GATE.md` — **the acceptance procedure for any port in this tree**, which
>   replaced the seven-gate durable-packet chain on 2026-08-16
> - `PHASE_LSM_PLAN.md` — slab (done) and unified Noah (not started)
> - `phase0/SESSION_2026-08-16_HANDOFF.md` — state of the combined-build integration
> - `diagnostics/slab_port/` — the tracked slab harness and its result packet
> Its §9 "WHERE TO CONTINUE" and the 2026-07-26 handoff pointer at the top are both stale.

**Last updated:** 2026-07-26. **>>> READ `phase0/SESSION_2026-07-26_HANDOFF.md` FIRST. <<<**
Sections 0, 5 and 9 below are HISTORICAL and materially wrong: the CPU-vs-GPU headline, the
roofline claim and the whole "where to continue" list have all been overturned by measurement
(the dycore is now ~5x faster than this document records, and its top-ranked next task turned
out to be a profiler artifact). This file is kept for the phase-by-phase change log in section 4
and the build recipe in section 2, both still accurate.

**For current performance numbers use `BENCHMARKS.md` TABLE 0** (in this repo, so it survives a
clone).  **Correction 2026-08-16: `phase0/` IS version-controlled** — it is a separate git
repository of its own, tracking 278 files including every `*_RESULTS.md` and `*_PLAN.md`.  It
is scratch only in the sense that it holds the run directories and binaries, which are not
tracked. Measured 2026-07-26 at 400x400x100:
one GPU node (8xV100) is **3.82x a full CPU node**, and 4 GPUs are 3.02x. Section 0's claim below
that "a single full CPU node beats 4 A100s by ~1.3x" is **no longer true**. Caveat that matters:
the hardware moved too — the GPU side is now V100 rather than A100 and the CPU side is Genoa
rather than Milan — so this is not a controlled re-measurement of the old table. See TABLE 0e.

**Target:** dry + moist fine-grid LES on NCAR Casper/Derecho A100 GPUs, with an eye to a 10× V100
deployment. **Source:** `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0` (git repo, baseline =
official `wrf-model/WRF` v4.8.0 @ `06d4240`). **Work artifacts:** `.../WRF-GPU/phase0/`.

---

## 0. HONEST HEADLINE STATUS (read this)

- The port **works and is correct**: dry dynamics + diffusion + Kessler microphysics run on the
  GPU, validated (bit-identical or FMA-level vs CPU), and **scale across multiple GPUs** thanks to
  Phase-4 GPU-aware halos.
- **BUT: a single full CPU node beats 4 A100s** for this workload (~1.3×). The "GPU 2× faster"
  claim from earlier was measured against only **4 CPU cores** — an unfair baseline. Against a real
  64-core node the GPU loses. See §5.
- **Why:** WRF LES is memory-bandwidth-bound. 4 A100s have ~20× the aggregate bandwidth of the CPU
  node yet run ~1.3× slower → the GPU is at **~4% of its roofline** → it is **overhead-bound**
  (many small synchronous kernel launches, host-holdout managed migration, serialized halos), not
  compute-bound. That is bad for the current comparison but means **large headroom exists**.
- **Next step (agreed):** profile one GPU step to bucket the time (kernel compute / launch+sync
  gaps / halo MPI / managed migration) and decide which optimization ("pipeline") is worth
  building. See `PROFILING_AND_PIPELINE.md` and §9.

---

## 1. Problem configuration

Dry LES with surface layer active: `bl_pbl_physics=0, cu_physics=0, mp_physics=0` (dry) or `=1`
(moist Kessler), `diff_opt=2, km_opt=2, sf_sfclay_physics=1, isfflx=2, tke_heat_flux=0.24`.
Single domain, periodic lateral BCs. Test grids: 100³, 400³, 800³ (`phase0/run_scaleup_*`).

---

## 2. Build environment & recipe (Casper A100)

- **Build on a Milan A100 node** (`-tp=zen3`; login host is Zen5/AVX-512, illegal on Milan → SIGILL).
- **`-j 1` required** (parallel make races on `.mod` deps).
- Modules: `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3`; `NETCDF_classic=1`;
  `ulimit -s unlimited`. Account/queue **WYOM0200 / casper**.
- **TRAP:** `frame/module_domain.F` is compiled `-O0` **without `-acc`** → any `!$acc` there is a
  dead comment. Always verify directives are live in the compile log. (phys/ and dyn_em/ *do* get
  `-acc` via `FCOPTIM`; the gfl-cumulus files are explicitly stripped of it in `phys/Makefile`.)
- GPU flags (managed config `configure.wrf.phase3a-managed-VALIDATED`):
  `-O2 -tp=zen3 -acc=gpu -gpu=cc80,lineinfo,mem:managed -Minfo=accel`, plus `-DWRF_OPENACC` in
  `CFLAGS_LOCAL` (for the Phase-4 C code).
- **Multi-GPU: 1 rank/GPU via `phase0/gpu_bind.sh`** (`CUDA_VISIBLE_DEVICES=$OMPI_COMM_WORLD_LOCAL_RANK`)
  — no code binding, avoids the `acc_set_device_num` `cuInit 999` trap.
- OpenMPI 5.0.8 is **CUDA-aware** (UCX 1.19 `--with-cuda --with-gdrcopy`); device pointers to MPI
  work automatically. (`MPICH_GPU_SUPPORT_ENABLED` is a MPICH var — no-op here.)
- **Incremental rebuild** (fast, ~2 min): `rm` the changed `.o` + `librsl_lite.a`/exe, `./compile
  -j 1 em_les` reuses the rest.

---

## 3. Git structure

```
* 81f9ce2 phase7-kessler-moist  Kessler microphysics GPU port (moist) + WSM6 plan   <-- MOIST TIP
* b3fadc2 phase6-gpu-halos      Phase 4: GPU-aware MPI halos (device buffers+CUDA-aware MPI)  <-- DRY TIP / PROD
* 88ab61d phase5-managed        full-port kernels on Phase-2 base, no explicit residency
| * 37c9622 phase5-fullport      (explicit-residency full port; superseded)
| * ee44386 main                 Phase 3b explicit residency (union-sync; ABANDONED)
| | * fbefd46 phase3b-narrow-wip  (narrow-sync; BROKEN, parked)
* cd0c1e7 Phase 2 dynamics
* 577ff0b Phase 1 diffusion
* 828742b Phase 0 build config
* 06d4240 official v4.8.0 baseline
```
**Production branches:** `phase6-gpu-halos` (dry) and `phase7-kessler-moist` (dry + Kessler). The
Phase-3b explicit-residency line (`main`) is abandoned. Commits are **local only** (origin is the
read-only official repo; add a personal fork remote to push).

---

## 4. Phase-by-phase change log

| Phase | Commit / branch | What | Files |
|---|---|---|---|
| 0 | 828742b | GPU build config | arch/configure.defaults, phys/Makefile |
| 1 | 577ff0b | SGS diffusion (~165 kernels) | module_diffusion_em.F |
| 2 | cd0c1e7 | dynamics core | module_big_step_utilities_em.F, module_advect_em.F, module_small_step_em.F, module_em.F |
| 3b | ee44386 (main) | **ABANDONED** explicit union-sync residency (16.9 s/step, dead end) | module_em.F, solve_em.F, part1/2 |
| 5 | 88ab61d | host holdouts ported on managed base (WW_SPLIT, vdiff2, phy_prep, rhs_ph, calc_mu_uv_1, hpg) | module_ieva_em.F, module_diffusion_em.F, module_big_step_utilities_em.F |
| 4 | b3fadc2 | **GPU-aware MPI halos** (device buffers + CUDA-aware MPI) | external/RSL_LITE/{buf_for_proc.c, f_pack.F90} |
| 7 | 81f9ce2 | **Kessler microphysics** GPU port (moist) | phys/module_mp_kessler.F |

**Phase 4 detail** (the key enabler): RSL_LITE halo/period buffers → device memory (`acc_malloc`),
`f_(un)pack_int_ikj`/`_ijk` → `!$acc parallel loop collapse(3) deviceptr(inbuf,outbuf)` with
bit-identical layout; MPI Isend/Irecv now hand device pointers to CUDA-aware UCX (NVLink P2P /
GPUDirect RDMA). De-risked in isolation (`phase0/cuda_mpi_test/`). Only int/RWORDSIZE=4 converted
(dry-LES halos are all 4-byte). Backups `.pre-phase4`.

**Phase 7 detail** (Kessler): two device kernels — sedimentation (thread-per-column, `gang vector
collapse(2)` over i,j, sequential-k flux-upstream recurrence + variable-trip `DO WHILE`, private
vertical scratch) and production (`collapse(3)` pointwise); shared `prod` scratch in `!$acc data
create()`. Column-local, no halos. Managed handles all other moist residency (advection, coupling,
prep/finish migrate on demand). Backup `.pre-gpu`.

---

## 5. Performance results

> **→ Full measurement tables (every run, all grids, scaling, roofline, correctness, I/O cost,
> job-ID provenance) are in `BENCHMARKS.md`.** Summary below.

### Multi-GPU vs managed vs CPU (all dry, s/step, lower=better)
| grid | Phase4 4×A100 | managed 4×A100 | managed 1×A100(4rk) | **CPU 64-core node** | CPU 4-core |
|---|---|---|---|---|---|
| 100³ | 0.337 | 0.742 | 1.566 | — | 0.35 |
| 400³ | 2.085 | 4.942 | 9.37 | **1.658** | 4.22 |
| 800³ | 8.184 | 20.04 | 36.5 | **6.164** | 16.5 |

**Reading the table:**
- Phase 4 is **2.2–2.4× faster than managed** on the same GPUs, and scales **~4.6× from 1→4 GPUs**
  (managed only 2.1× — halos capped it). That part is a real, validated win *within the GPU world*.
- **A full CPU node beats 4 A100s: 1.26× (400³), 1.33× (800³).** The CPU **saturates at ~32 cores**
  (32-core: 1.674/6.344; 64-core: 1.658/6.164 — memory-bandwidth bound).
- The old "GPU ~2× faster than CPU" was **only vs 4 cores** and is not a fair claim.

### Roofline reality
4 A100 ≈ 20× the CPU node's aggregate memory bandwidth but ~1.3× slower ⇒ GPU at **~4% of
roofline** ⇒ **overhead-bound, not compute-bound.** Headroom is large *if* the overhead is
removable (see §9). 10 V100 ≈ 5–6 A100-equiv ≈ **~1 CPU node** for this problem as-is — not a
compelling win without further optimization or free/idle GPUs.

---

## 6. Correctness validation

- **Phase 4 (dry):** bit-identical to managed, 0.00e+00 across U,V,W,T,PH,MU,P (4 GPU, 100³).
  Halo mechanism introduced zero error (identical kernels + identical buffer layout).
- **Kessler (moist):** device vs host (same build, kessler on host = `wrf.exe.p4`) at mp_physics=1,
  4×A100, **moist-convective 12-min run that actually rains** (sounding moistened to ~19 g/kg):
  cloud AND rain form; FMA-level agreement (rel: qv 2.2e-4, qcloud 3.2e-3, qrain 4.0e-3, T 3.7e-3;
  abs tiny); **surface rain RAINNC identical (8.797e-3 mm)** → the restructured sedimentation
  recurrence is validated. Bit-identical in the dry limit.
- **LESSON:** microphysics must be validated on a case that **actually precipitates** — a dry/short/
  subsaturated run leaves condensation and (especially) sedimentation unexercised and looks
  trivially "bit-identical."
- FMA note: ported device kernels use fused multiply-add → differ ~1e-4–1e-5 from a no-FMA host
  build. For strict bit-compare use `-nofma -Kieee` vs CPU.

---

## 7. Key findings / lessons

1. **Halos, not host holdouts, were the multi-GPU bottleneck** (managed+fullport == managed).
2. **Explicit union-sync residency is a dead end** (16.9 s/step); managed on-demand migration wins.
3. **GPU-aware MPI (Phase 4) restores multi-GPU scaling** — the one clear win within the GPU world.
4. **Against a full CPU node, the GPU loses per-node** for this memory-bound LES; the earlier win
   was a 4-core-baseline artifact. Always benchmark GPU vs a full CPU node.
5. **The GPU is overhead-bound (~4% roofline), not compute-bound** → real optimization headroom.
6. `!$acc` only lives in files compiled with `-acc` — verify in the compile log.
7. 1 rank/GPU via `CUDA_VISIBLE_DEVICES` wrapper avoids the `cuInit 999` binding trap.
8. Validate microphysics on a precipitating case; validate with short `history_interval` so wrfout
   holds *evolved* state.

---

## 8. Artifact inventory (`phase0/`)

**Exes:** `wrf.exe.p4` (Phase 4 dry, production), `wrf.exe.kessler` (Phase 4 + Kessler moist),
`wrf.exe.mfp` (managed+fullport), `wrf.exe.managed-3a`, `wrf.exe.cpu-3a`+`ideal.exe.cpu-3a` (CPU),
`wrf.exe.pkc-std`, and the abandoned residency exes (`fullport`, `phase3b`, `narrow`).
**Config:** `configure.wrf.phase3a-managed-VALIDATED` (managed + `-DWRF_OPENACC`), `configure.wrf.cpu-dmpar`.
**Wrapper:** `gpu_bind.sh`. **Run dirs:** `run_scaleup_{100,400,800}`, `run_moist_kessler{,2}`.
**De-risk:** `cuda_mpi_test/`. **PBS jobs:** `build_phase4.pbs`, `multigpu_test.pbs`,
`validate_phase4.pbs`, `sweep_400_800.pbs`, `build_kessler.pbs`, `validate_kessler_moist.pbs`,
`cpu_node_bench.pbs`. **Validation netCDF:** `wrfout_{managed,phase4}.nc`, `wrfoutM_{host,dev}kess.nc`.
**Docs:** this file (master), **`BENCHMARKS.md`** (all timing/evaluation tables + provenance),
`PROFILING_AND_PIPELINE.md` (next-step plan), `PHASE4_HALO_MAP.md`, `PHASE_WSM6_PLAN.md`, and
historical `PHASE0_SUMMARY.md`/`PHASE3_PLAN.md`/`PHASE3B_DESIGN.md`/`STAGE1_ENV.md`.

---

## 9. WHERE TO CONTINUE (open work, prioritized)

The central question: **is the GPU's ~25× headroom recoverable?** If yes, the port can beat a CPU
node; if the time is genuinely in kernel compute, it cannot and the effort should stop.

1. **PROFILE ONE GPU STEP FIRST (agreed next step).** Bucket step time into kernel compute /
   launch+sync gaps / halo MPI / managed migration (D2H,H2D). Tools: Nsight Systems (`nsys`) +
   `NV_ACC_TIME=1` + `NV_ACC_NOTIFY=3` (migration counts). See `PROFILING_AND_PIPELINE.md`. The
   dominant bucket decides which "pipeline" to build:
   - big MPI → overlap halo comm with interior compute (pipeline #2)
   - big gaps → async kernel queues + kernel fusion (pipeline #3)
   - big migration → port remaining host holdouts (`advect_scalar_pd`, `w_damp`, surface driver)
   - big kernel compute → near roofline, stop optimizing
2. **Task #18: port `advect_scalar_pd`** (module_advect_em.F:6171) — positive-definite moist scalar
   advection, still host; managed migrates it (correct, not optimized). Only matters for moist perf.
3. **WSM6 port** — plan in `PHASE_WSM6_PLAN.md`; fully column-local like Kessler; hard part is the
   two semi-Lagrangian PLM sedimentation routines.
4. **Async I/O (quilting)** — WRF already supports it (`nio_tasks_per_group`, `nio_groups`; code in
   `frame/module_io_quilt.F`). Turn on for production output overlap. **Note: I/O was NOT in the
   benchmark s/step**, so this does not affect the CPU-vs-GPU result — it only hides the periodic
   output-write stall (~1.3 s at 100³) in long production runs.
5. **10× V100 deployment** — same `gpu_bind.sh`; halos cross nodes via GPUDirect RDMA (gdrcopy in
   the UCX build); needs an inter-node CUDA-aware MPI check. Expected ≈ 1 CPU node as-is (see §5).
