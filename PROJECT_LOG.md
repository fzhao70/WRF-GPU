# WRF v4.8.0 OpenACC GPU Port — Project Log

**Target:** dry fine-grid LES on NCAR Casper/Derecho A100 GPUs (and 10× V100 deployment).
**Source tree:** `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0` (git repo, baseline = official
`wrf-model/WRF` v4.8.0, commit `06d4240`).
**Work artifacts:** `/glade/derecho/scratch/fzhao/WRF-GPU/phase0/`.
**Last updated:** 2026-07-19.

---

## 1. Problem configuration

Dry LES, most physics off but **surface layer active**:
`bl_pbl_physics=0, cu_physics=0, mp_physics=0, diff_opt=2, km_opt=2`,
`sf_sfclay_physics=1, isfflx=2, tke_heat_flux=0.24`.
Single domain (`max_dom=1`). Periodic lateral BCs.

---

## 2. Build environment & recipe (Casper A100)

- **Must build on a Milan A100 node** (`-tp=zen3`; the login/build host is Zen5/AVX-512, and
  AVX-512 is illegal on Milan → SIGILL).
- **`-j 1` is required** — parallel make races on `.mod` dependencies (9 spurious
  "Unable to open MODULE file" severes with `-j 6`).
- Modules: `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3`; `NETCDF_classic=1`;
  `ulimit -s unlimited`.
- Accounts/queues: **WYOM0200** (casper, nvgpu/GPU), WYOM0169 (htc, CPU).
- **CRITICAL build trap:** `frame/module_domain.F` is compiled `-O0` **without `-acc`** (WRF
  special-cases that giant generated file). Any `!$acc` placed there is a dead comment.
  *Always verify directives are live against the compile log, not the source.*
- GPU compile flags (managed config): `-O2 -tp=zen3 -acc=gpu -gpu=cc80,lineinfo,mem:managed -Minfo=accel`.
- Multi-GPU: **1 rank per GPU via a launcher wrapper** `phase0/gpu_bind.sh`
  (`export CUDA_VISIBLE_DEVICES=$OMPI_COMM_WORLD_LOCAL_RANK`) — no code binding, avoids the
  `cuInit 999` trap from `acc_set_device_num`.
- OpenMPI 5.0.8 is **CUDA-aware** (built `--with-cuda`; UCX 1.19 `--with-cuda --with-gdrcopy`).
  It is *not* MPICH, so `MPICH_GPU_SUPPORT_ENABLED` is a no-op; CUDA-awareness is automatic when
  device pointers are passed to MPI.

---

## 3. Git structure

Baseline `06d4240` = official v4.8.0. Linear phase commits on `main`, then two divergent lines:

```
* b3fadc2 phase6-gpu-halos  Phase 4: GPU-aware MPI halos (device buffers + CUDA-aware MPI)  <-- CURRENT / PRODUCTION
* 88ab61d phase5-managed    Phase 5 (managed variant): full-port kernels on Phase-2 base, no residency
| * 37c9622 phase5-fullport  Phase 5 step B: remove call-site sync brackets
| * ca8c894                  Phase 5 step A: port host holdouts to device kernels
| | * fbefd46 phase3b-narrow-wip  Phase 3b step-2 narrow-sync (BROKEN, parked)
| |/
| * ee44386 main             Phase 3b: explicit device residency (union-sync, correct-but-slow)
|/
* cd0c1e7                    Phase 2: OpenACC port of dry-LES dynamics core
* 577ff0b                    Phase 1: OpenACC port of SGS diffusion
* 828742b                    Phase 0: OpenACC GPU build config
* 06d4240                    official v4.8.0 baseline
```

**The production branch is `phase6-gpu-halos`** (= Phase 0+1+2 + Phase-5 ported kernels on the
managed base + Phase-4 GPU-aware halos). It does **not** carry the Phase-3b explicit-residency
scaffolding — that approach was abandoned (see §5).

Whole port vs baseline: `git diff 06d4240 phase6-gpu-halos` = **11 files, +856 / −151**.

---

## 4. Phase-by-phase change log

### Phase 0 — GPU build config (`828742b`)
- `arch/configure.defaults`: added GPU stanza (`-acc=gpu -gpu=cc80`, `-DWRF_OPENACC`, `-tp=zen3`).
- `phys/Makefile`: isolated GF-cumulus ACC handling.

### Phase 1 — SGS diffusion (`577ff0b`)
- `dyn_em/module_diffusion_em.F`: ~165 `!$acc` kernels (the `diff_opt=2, km_opt=2` path:
  `vertical_diffusion_*_2`, tke, deformation, etc.).

### Phase 2 — dynamics core (`cd0c1e7`)
- `dyn_em/module_big_step_utilities_em.F`: `calc_p_rho_phi` (VPOW inlined), `calc_ww_cp`,
  `pg_buoy_w`, `curvature`, `coriolis`, `calc_mu_uv`, `couple_momentum`, `calc_cq`, `calc_alt`,
  `calc_php`.
- `dyn_em/module_advect_em.F`: advection kernels. `dyn_em/module_small_step_em.F`: acoustic
  step. `dyn_em/module_em.F`: `rk_addtend_dry`.
- Serial-k pattern for recurrences/Thomas solves (gang over j, vector over i, sequential inner k).

### Phase 3b — explicit device residency (`ee44386`, main) — **ABANDONED**
- Hand-rolled `!$acc enter data` residency + union-sync helpers in `dyn_em/module_em.F`
  (`gpu_state_upload`, `gpu_sync_to_host/device` over a 63-array union), halo/period seams
  bracketed in solve_em/part1/part2.
- **Result: correct but catastrophically slow** (union-sync 16.9 s/step @100³, ~11× worse than
  managed). Narrow per-halo payloads (`phase3b-narrow-wip`) were faster but crashed (incomplete
  payloads). **Conclusion: explicit union-sync residency is a dead end** — managed's on-demand
  migration is strictly better, and the halos (not residency bookkeeping) are the real cost.

### Phase 5 — full port of host holdouts (`ca8c894`, `37c9622` / `88ab61d`)
- Triage (dry LES): `surface_driver` is ~90% dead (only `ustm` live); `phy_prep`'s only live 3D
  output is `rho`. Ported the ~6 dynamics/diffusion routines that were still host:
  - `dyn_em/module_ieva_em.F`: `WW_SPLIT`.
  - `dyn_em/module_diffusion_em.F`: `vertical_diffusion_2` body.
  - `dyn_em/module_big_step_utilities_em.F`: `phy_prep`, `rhs_ph`, `calc_mu_uv_1`, `hpg`.
  - `w_damp`, `advect_scalar_pd` left host (managed migrates them on demand).
- **`phase5-managed`** = these ported kernels on the clean Phase-2 base with **no residency
  scaffolding** — managed handles all residency. This is the base Phase 4 builds on.

### Phase 4 — GPU-aware MPI halos (`b3fadc2`, `phase6-gpu-halos`) — **THE KEY WIN**
Removes the host round-trip from the RSL_LITE halo/period exchange so field data never migrates
to host during communication.
- `external/RSL_LITE/buf_for_proc.c`: MPI send/recv staging buffers allocated in **device
  memory** via `acc_malloc` (guarded `#ifdef WRF_OPENACC`; `-DWRF_OPENACC` added to
  `CFLAGS_LOCAL`). `acc_malloc` is an undefined symbol in `nm` but resolves dynamically at the
  final `-acc` link — works.
- `external/RSL_LITE/f_pack.F90`: `f_(un)pack_int_ikj` (XZY, 3D fields) and `f_(un)pack_int_ijk`
  (XYZ, 2D fields) converted to `!$acc parallel loop collapse(3) deviceptr(inbuf,outbuf)`.
  Each element computes its own linear buffer index → **bit-identical layout** to the host
  (OpenMP) path, which is kept under `#else`. Only `int`/`RWORDSIZE=4` converted — dry-LES halos
  are all 4-byte (the 8-byte `lint` path is never called, left host-only).
- `c_code.c` `RSL_LITE_EXCH_Y/X` + `period.c` `EXCH_PERIOD` now pass device pointers to
  `MPI_Isend/Irecv` → CUDA-aware UCX sends device-to-device (NVLink P2P / GPUDirect RDMA).
  **No C logic change needed** (buffer is only handed to F_PACK and MPI, never dereferenced on
  host; synchronous pack kernels + `MPI_Wait` give correct ordering).
- **De-risked first** in isolation (`phase0/cuda_mpi_test/`): device↔device `MPI_Sendrecv` via
  `host_data use_device`, verified bit-correct before touching WRF.
- Backups: `external/RSL_LITE/{f_pack.F90,buf_for_proc.c}.pre-phase4`.

---

## 5. Performance results (all 100³, dry LES)

| Configuration | s/step | Notes |
|---|---:|---|
| CPU, 4 cores | 0.35 | reference |
| Phase-3b union-sync residency, 1 GPU/4 ranks | 16.9 | dead end (abandoned) |
| managed, 1 GPU / 4 ranks | 1.566 | on-demand migration; halos stage through host |
| managed + full port, 1 GPU / 4 ranks | 1.566 | **identical** → host holdouts were never the bottleneck |
| Phase 4, 1 GPU / 4 ranks | 2.628 | slower — wrong regime (tiny intra-GPU msgs, cuda_ipc overhead) |
| managed, 4 GPU / 1 rank each | 0.742 | scales only 2.1× (halos cap it) |
| **Phase 4, 4 GPU / 1 rank each** | **0.337** | **2.2× over managed; 4.6× scaling 1→4 GPU; ties CPU** |

**Scaling story:** the halo host-traffic floor capped every prior configuration. Removing it
(Phase 4) makes GPUs scale near-linearly — 1.566 → 0.337 on 4 GPUs (4.6×), vs managed's 2.1×.

**Managed/CPU floor (earlier finding):** the managed/CPU ratio *plateaus* (100³=4.5×, 400³=2.2×,
800³=2.21×) — grid size alone cannot close it; the halos had to be fixed. Roofline caveat: these
tests are 1 A100 vs 4 CPU cores; 1 A100 ≈ 0.7–1.5× a full CPU node.

---

## 6. Correctness validation

- **Phase 4 vs managed (4 GPU, 100³, 20 steps, evolved state):** **bit-identical**, worst
  relative difference **0.00e+00** across U, V, W, T, PH, MU, P; all fields finite (job 5254098).
  Phase 4 introduced **zero** numerical error — guaranteed by identical compute kernels + the
  bit-identical halo buffer layout.
- Reference netCDFs: `phase0/wrfout_managed.nc`, `phase0/wrfout_phase4.nc`.
- Earlier: managed validated bit-identical to per-kernel-copy standard build at step 1
  (`wrf.exe.pkc-std`). Note ported device kernels use FMA and differ from a no-FMA host build by
  ~1e-4; validate ported code with `-nofma -Kieee` vs CPU when checking physics (not needed for
  Phase 4, which is halo-mechanism-only).

---

## 7. Key findings / lessons

1. **Halos, not host holdouts, were the bottleneck.** managed+fullport == managed (1.566)
   proved porting the holdouts changed nothing; the halo host round-trips were the cost.
2. **Explicit union-sync residency is a dead end** — brute-force syncs move everything;
   managed's on-demand migration is strictly better; narrow per-halo payloads are too fragile.
3. **GPU-aware MPI is the lever for multi-GPU.** Device-packed buffers + CUDA-aware MPI over
   NVLink give 2.2× over managed on 4 GPUs and restore near-linear scaling.
4. **Any `!$acc` must live in a file the build compiles with `-acc`** — verify against the
   compile log (`frame/module_domain.F` is `-O0`, no `-acc`).
5. **1 rank/GPU binding via `CUDA_VISIBLE_DEVICES` wrapper** is clean and avoids the
   `acc_set_device_num` `cuInit 999` trap.
6. Validation gotcha: `history_interval` must be short enough to write **evolved** state, else
   the wrfout only holds the IC and a bit-compare is trivially zero.

---

## 8. Artifact inventory (`phase0/`)

**Executables:** `wrf.exe.p4` (Phase 4, production), `wrf.exe.mfp` (managed+fullport),
`wrf.exe.managed-3a` (managed oracle), `wrf.exe.cpu-3a` (CPU), `wrf.exe.pkc-std` (per-kernel-copy
standard), `wrf.exe.fullport` / `wrf.exe.phase3b` / `wrf.exe.narrow` (abandoned residency line).
**Config:** `configure.wrf.phase3a-managed-VALIDATED` (mem:managed, +`-DWRF_OPENACC` in CFLAGS).
**Wrapper:** `gpu_bind.sh` (1 rank/GPU). **Docs:** `PHASE0_SUMMARY.md`, `PHASE3_PLAN.md`,
`PHASE3B_DESIGN.md`, `PHASE4_HALO_MAP.md` (RSL_LITE machinery map), this file.
**De-risk:** `cuda_mpi_test/` (standalone CUDA-aware MPI test). **Run dirs:**
`run_scaleup_{100,400,800}`. **PBS jobs:** `build_managed_fullport.pbs`, `build_phase4.pbs`,
`multigpu_test.pbs`, `validate_phase4.pbs`.

---

## 9. Current state & next steps

**State:** Phase 4 complete, correct (bit-identical), and validated on 4 A100s. The GPU port now
scales across GPUs and ties CPU at 100³ (a small, launch-bound worst case for the GPU).

**Open / recommended next:**
1. **Larger-grid multi-GPU sweep (400³, 800³)** — where each GPU has real work and the GPU/CPU
   margin should open up (100³ only ties because it's too small to saturate an A100).
2. **Scale past 4 GPUs** (8+ on Casper).
3. **10× V100 deployment** — same `gpu_bind.sh` wrapper; V100 nodes have fewer GPUs each, so
   halos will cross nodes via GPUDirect RDMA (gdrcopy is available in the UCX build). Needs an
   inter-node CUDA-aware MPI check.
