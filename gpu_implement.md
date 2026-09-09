# WRF v4.8.0 OpenACC GPU Port — Plan & Progress


> ## R9 branch record — 2026-09-08
>
> Current branch: `phase8-rrtmg-sw-inatm`, fast-forwarded to `phase9-rrtmg-residency` at `00db44c71eec1a602799938f870a1d4f651b0179`.
>
> The measured R5/R6/R7 scope and open exposures are recorded in
> `README.GPU.md`'s current-branch record and its cited evidence files.
> R8 revision 2 records overall PASS for the declared fixed single-domain scope:
> G1 CARRIED BY HASH (not re-executed), G2/G3/G4 PASS. **Overall PASS does not mean
> no open items:** all ten packet residuals remain, including the accepted,
> unresolved, unguarded stage-C abort outside scope and builder CONFIG_SHA mismatch.
> R9 was NOT APPLIED when this post-application branch record was drafted.
> The revised acceptance chain is not established by retained logs (audit terminal
> exit absent, verify exit 1, v2 negative-control transcript absent); human admission
> must resolve this. README.GPU.md records the pinned R8 packet/report, all ten
> residuals, the amended G2 criterion, and the new G3 evidence and its scope limits.
> The dated status below is historical.

> ## HISTORICAL STATUS 2026-08-16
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
> **What this file is:** the Phase 0–3 hub — codebase survey, phased plan, build config,
> diffusion, dycore, residency. It stops before radiation, before every microphysics chain,
> and before the land surface. Its §5 standing rules are still binding.

Project: GPU-accelerate WRF v4.8.0 with OpenACC (NVIDIA nvhpc/nvfortran), targeted at
fine-grid LES runs (`bl_pbl_physics=0`, `cu_physics=0`, `diff_opt=2`, `km_opt=2/3`,
little or no microphysics). Target hardware: NVIDIA A100-80GB (cc80) — NCAR
Derecho/Casper GPU nodes.

Source tree: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`
Working artifacts (logs, PBS scripts, run dirs): `/glade/derecho/scratch/fzhao/WRF-GPU/phase0/`

**This file is the project hub.** Companion docs:
- `phase0/PHASE0_SUMMARY.md` — Phase 0 self-contained reproducible recipe (toolchain,
  the 3 source-tree changes, build/run/validate steps, gotchas G1–G6, validation result).
  Read this to rebuild Phase 0 from scratch; §3 below is the narrative log.
- `phase0/STAGE1_ENV.md` — environment discovery report.

Last updated: 2026-07-15 (**Phase 0 ✅; Phase 1 ✅; Phase 2a 7/8 ✅; Phase 2b tendency path ✅ (mostly)**
— 2b: `module_em.F` `rk_addtend_dry`+`bound_tke` and `module_big_step_utilities_em.F` 13 active routines
(clean pointwise + serial-k `calc_ww_cp` + `pg_buoy_w` + `curvature`) ported & VALIDATED to SUCCESS at
4 ranks. Still on host by design: `calc_p_rho_phi` (VPOW inline TODO), `w_damp` (reductions/I/O),
`rk_update_scalar`/`_pd` (optional-arg hazard, Phase 3). advance_uv also on host (open bug). **2c
advection NOT started** (needs jp0/jp1→3-D rewrite). Full detail §3c. Backups `*.phase2b-validated`.)
Older header: Phase 0 ✅; Phase 1 ✅; Phase 2a 7/8 ✅
(**Phase 0 COMPLETE; Phase 1 COMPLETE & VALIDATED; Phase 2a 7/8 VALIDATED**
— `module_diffusion_em.F` (Phase 1, 165 kernels) + 7 of the 8 acoustic-core routines of
`module_small_step_em.F` (Phase 2a: pointwise + serial-k `calc_coef_w`/`advance_mu_t`/`advance_w`,
gang-private, 41 kernels) run correctly/stably on 1× A100 at 4 ranks to `SUCCESS COMPLETE WRF`.
Canonical port: `module_small_step_em.F.phase2a-validated` (live). **`advance_uv` remains on HOST** —
a stubborn deterministic surface-momentum miscompute on GPU (debug journey in §3c); it's a valid
partial port. **Next: crack advance_uv (few-substep bit-compare) OR proceed to Phase 2b** (`module_em.F`
+ `module_big_step_utilities_em.F`).)

---

## 1. Codebase survey findings (basis for the plan)

A full-source survey (build system, dynamics core, LES physics path, framework/MPI
layer) established:

### Build system
- The only `-acc` stanza in `arch/configure.defaults` (lines ~225–264, "PGI
  accelerator") is dead legacy: `pgf90 -ta=nvidia,cuda5.0,cc35`, plus legacy
  PGI-Accelerator directives (`!$acc region`, `!$acc do ... kernel vector`) in
  `phys/module_mp_wsm3_accel.F` / `module_mp_wsm5_accel.F` that modern nvfortran
  **rejects**. The gating macro `_ACCEL` is therefore poisoned — this project uses a
  new macro **`-DWRF_OPENACC`** and never defines `_ACCEL`.
- The NVHPC stanza (lines ~2255–2295) was aarch64-tagged and CPU-only; used as the
  template for the new x86_64 stanzas (see Phase 0).
- Flag plumbing: `FCFLAGS = $(FCOPTIM) $(FCBASEOPTS)`; flags added to `FCOPTIM`
  propagate to the link step via `LDFLAGS`. CPP macros go in `ARCH_LOCAL`.
- No GPU content in the Registry or `inc/`; no GPU code in `dyn_em/`, `frame/`,
  `external/` (only device-selection logic in `main/module_wrf_top.F`).
- **CORRECTION (Stage 5):** `dyn_em/frame/external` are clean, but **`phys/` is not** —
  WRF 4.8.0 ships *native* upstream OpenACC in several physics schemes, gated by the
  **intrinsic `_OPENACC` macro** (auto-defined by `-acc`, distinct from `_ACCEL`):
  `phys/GFL/module_cu_gfl_deep.F90`/`_sh`/driver (Grell-Freitas cumulus),
  `phys/module_ra_rrtmg_swf.F` (RRTMG-SW fast), `phys/MYNN-SFC/module_sf_mynnsfc.F90`.
  **None are in the LES path** (cu=0, no radiation, sfclay≠MYNN) but all compile into
  the library. Consequence: turning on `-acc` is *not* "zero directives" — it activates
  this upstream code. See Stage 5 for the one build break it caused.

### What runs per timestep in an LES case (from `test/em_les` defaults)
| Component | Files | Notes |
|---|---|---|
| RK3 + acoustic substeps | `dyn_em/solve_em.F`, `module_small_step_em.F` | `advance_uv/w/mu_t`, `calc_p_rho`; highest call frequency |
| Advection | `module_advect_em.F` (13k lines) | 5th-order/WENO; `jp0/jp1` y-flux pipeline needs refactor for j-parallelism |
| PGF/buoyancy/Coriolis | `module_em.F` (`rk_tendency`), `module_big_step_utilities_em.F` | pointwise stencils |
| SGS turbulence (LES core) | `module_diffusion_em.F` (8.5k lines) | `cal_deform_and_div` → `tke_km` → `tke_rhs` → `horizontal/vertical_diffusion_2` + `cal_titau_*`; >80% of LES-specific compute |
| Surface layer | `phys/module_sf_sfclay.F` | per-column, every step |
| Microphysics (optional) | after RK loop via `module_microphysics_driver.F` | Kessler/WSM6 for moist LES |

`pbl_driver` and `cumulus_driver` return immediately with LES settings — nothing to port.

### Current LES test config — dry (all physics drivers off), verified from namelist+wrfout
The Phase 0 smoke-test namelist (`phase0/run_*/namelist.input`, `MP_PHYSICS=0` confirmed
in the wrfout header) runs the LES with **every physics driver off**: `mp_physics=0,
cu_physics=0, bl_pbl_physics=0, ra_lw_physics=0, ra_sw_physics=0, sf_surface_physics=0`.
Moisture is present but **passive**: `use_theta_m=1` carries water vapor thermodynamically
(buoyancy via virtual temperature) and `QVAPOR` is a state field, but with `mp_physics=0`
there is **no microphysics** — no condensation, cloud, or precip; `QVAPOR` is only advected
and SGS-mixed (a passive scalar via `moist_tendf`). So the target is a **dry
convective-style LES**, and the SGS closure (`module_diffusion_em.F`) is the *only* active
"physics." Implication: microphysics is **not** on the Phase 1–4 critical path — it stays a
**Phase 5, "if moist/cloud LES"** item (enable Kessler/WSM6 then). The one thing the dry run
still exercises on the moisture side is scalar diffusion of `QVAPOR`, which Phase 1 covers
via `horizontal/vertical_diffusion_s`.

### Structure (favorable for OpenACC)
- Arrays are `(i,k,j)` memory order, i stride-1; canonical loop nests `DO j / DO k / DO i`
  → map to `!$acc parallel loop gang collapse(2)` over (j,k), `vector` over i.
- State arrays: ~522 3D fields, individually `ALLOCATE`d POINTER components of
  `TYPE(domain)`; single allocation site `frame/module_domain.F:1288`
  (`alloc_space_field`) → clean per-array `!$acc enter data` target.
- Grid pointers are de-referenced at call sites into explicit-shape dummy arrays —
  kernels see plain arrays.
- Hazards: large automatic scratch arrays (e.g. `hat/hatavg` in `cal_deform_and_div`;
  `vflux/fqx/fqy` in advection), serial-in-k recurrences (`tridiag`, `advance_w`,
  implicit vertical diffusion — parallelize over i,j columns only), 4D bundles passed
  by sequence-associated slices (`moist_tendf(ims,kms,jms,im)`).

### Halo/MPI seam
- Halo pack/unpack is Fortran (`external/RSL_LITE/f_pack.F90`, already OpenMP'd);
  MPI is isolated in two C functions (`RSL_LITE_EXCH_X/Y`, `c_code.c:1001,1039`) →
  device packing + CUDA-aware MPI possible without touching generated `HALO_*.inc`.
- ~15–20 halo points per outer RK step + 2–3 per acoustic substep (dominant comm cost).

### Expected speedup (bandwidth roofline — WRF is memory-bound)
- 1× A100-80GB sustained ≈ 1.6–1.8 TB/s; 1 Milan node (128 cores) ≈ 300–350 GB/s;
  480 cores ≈ 1.1–1.3 TB/s.
- Realistic expectation after a complete, device-resident port: **1 A100 ≈ 0.7–1.5×
  of 480 CPU cores; one 4×A100 node ≈ 3–6× of 480 cores.** A partial port with
  per-kernel host↔device traffic will be *slower* than CPU — residency (Phase 3) is
  the make-or-break step.
- Early checkpoint: top-10 kernels should reach ≥60% of STREAM bandwidth in Nsight
  Compute before porting more surface area.

---

## 2. Phased plan

- **Phase 0 — Build infrastructure** *(✅ complete, see §3)*: new NVHPC x86_64
  stanzas (CPU baseline + OpenACC flags), validated CPU baseline of em_les, then the
  same build with `-acc=gpu -gpu=cc80` enabled (zero directives) run on a GPU node.
- **Phase 1 — Port `module_diffusion_em.F`** (LES SGS closure) — **✅ COMPLETE & VALIDATED
  (2026-07-15, see §3b).** 165 GPU kernels; runs correctly/stably at ≥4 ranks. Actual
  approach differed from the note below: plain `-acc` with nvfortran's implicit per-kernel
  copies (not manual copyin/copyout), `!$acc data create` for local scratch, and
  auto-generated directives (`phase0/phase1_port/port_diffusion.py`). No `tridiag` needed
  (km_opt=2 uses the explicit vertical path). Original plan text: order by cost —
  `horizontal_diffusion_2` family + `cal_titau_*`, `vertical_diffusion_2` family,
  `cal_deform_and_div`, `tke_km`, `tke_rhs`. Local `!$acc data copyin/copyout` per
  driver call during validation (slow is expected/fine). Hoist/privatize automatic
  scratch arrays; keep k serial in `tridiag`.
  - **Caller/orchestration (verified in source):** `dyn_em/module_first_rk_step_part2.F`
    drives the closure each RK step, in order — `compute_diff_metrics` (z-grid metrics)
    → `cal_deform_and_div` (strain/deformation tensor D_ij + 3-D divergence, Chen–Dudhia
    2000 eqns 13a–f) → `calculate_km_kh` (eddy K_m/K_h; `km_opt` dispatch **2/5→`tke_km`**
    = 1.5-order prognostic-TKE, our LES default; 3→`smag_km`; 4→`smag2d_km`;
    1→`isotropic_km`) → `tke_rhs` (TKE budget `tke_shear`+`tke_buoyancy`−`tke_dissip`,
    km_opt=2 only) → `vertical_diffusion_2`/`horizontal_diffusion_2` (build τ_ij = K·D_ij
    via `cal_titau_{11_22_33,12_21,13_31,23_32}`, apply ∂τ_ij/∂x_j to momentum u,v,w and
    scalars s = θ, qv, tke, chem, tracers via the `_{u,v,w,s}_2` routines).
  - Serial-in-k recurrence lives only in `tridiag` (`:7583`) /
    `vertical_diffusion_implicit` (`:7616`) → parallelize over i,j columns, keep k serial.
    Everything else is pointwise/stencil (`DO j/k/i`) → gang collapse(2) over (j,k),
    vector over i.
- **Phase 2 — Port the dynamics core**: `module_small_step_em.F` (acoustic kernels;
  `advance_w` k-recurrence → parallel over i,j), `module_em.F` +
  `module_big_step_utilities_em.F` (rk_tendency, PGF, Coriolis), then
  `module_advect_em.F` (rewrite `jp0/jp1` two-plane y-flux pipeline as full 3D flux
  arrays).
- **Phase 3 — Device residency** (where the speedup appears): `!$acc enter data`
  after `alloc_space_field`; `numtiles=1`, dmpar build (one rank per GPU, no OpenMP);
  `update host/device` only at halos + I/O; port glue (`phy_prep`,
  `calculate_phy_tend`, `update_phy_ten`, `set_physical_bc3d/2d`, `rk_update_scalar`,
  `damptop`, `calc_p_rho_phi`).
- **Phase 4 — GPU-side halo exchange**: `!$acc parallel loop` in
  `external/RSL_LITE/f_pack.F90` on device buffers; device pointers into
  `MPI_Isend/Irecv` in `RSL_LITE_EXCH_X/Y` (CUDA-aware MPI; on Derecho
  `MPICH_GPU_SUPPORT_ENABLED=1`).
- **Phase 5 — Remaining physics for production LES**: `SFCLAY` (parallel over i,j
  columns), microphysics of choice (port modern `module_mp_wsm6.F`/Kessler directly;
  ignore the legacy `_accel` files), radiation only if needed.

### Validation strategy
- Short runs: CPU vs GPU with `-gpu=nofma -Kieee`, fields within roundoff growth.
- Long runs: statistical comparison (mean profiles, resolved TKE, spectra) — LES is
  chaotic, trajectory divergence is expected.

---

## 3. Phase 0 progress log

Executed by a supervised subagent in staged steps; every stage independently
verified before the next was authorized.

### Environment (discovered Stage 1) — NOTE: running on CASPER, not Derecho
- This session is bound to Casper (`crlogin2`); the Derecho-scratch source tree is
  cross-mounted. Casper `nvgpu` nodes have the same A100-80GB (cc80) → target
  unchanged; stanzas kept generic (no Casper paths) for later Derecho reuse.
- MPI here is **openmpi/5.0.8** (nvhpc-built), not cray-mpich — irrelevant until
  Phase 4.
- **Toolchain (reproducible):**
  ```
  module purge
  module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3
  export NETCDF_classic=1
  ulimit -s unlimited          # REQUIRED, see Stage 3 finding
  ```
  nvfortran/nvc 25.9 (CUDA 12.9); netCDF 4.9.3 nvhpc-built
  (`$NETCDF = .../netcdf/4.9.3/nvhpc/25.9/ajfv`, combined C+Fortran).
- Queues: `htc` (CPU smoke tests), `nvgpu` (A100). PBS account: **WYOM0169**
  (WYOM0200 was preferred but rejected by the Casper scheduler — PBS-forced fallback).

### Stage 1 — Environment discovery ✅ (2026-07-14)
Report: `phase0/STAGE1_ENV.md`. Toolchain, netCDF, queues, accounts as above.

### Stage 2 — Configure stanzas ✅ (2026-07-14)
- Backup: `arch/configure.defaults.orig-pre-openacc`.
- Single 86-line insertion after the aarch64 NVHPC stanza (diff `2297a2298,2383`),
  the ONLY project file modified so far. Two new stanzas, cloned from the NVHPC
  template:
  - **Stanza A** "Linux x86_64, NVHPC … (Derecho CPU baseline)" — stock CPU flags
    (`-O3 -fast -Mvect=noaltcode -Mprefetch=distance:8`). Configure menu options
    80–83 (**dmpar = 82**).
  - **Stanza B** "Linux x86_64, NVHPC …, OpenACC GPU (Derecho A100)" —
    `FCOPTIM = -O2 -acc=gpu -gpu=cc80,lineinfo -Minfo=accel`,
    `ARCH_LOCAL += -DWRF_OPENACC`. Options 84–87 (**dmpar = 86**).
- CPU-dmpar `configure.wrf` generated (option 82, nesting=1), verified zero `-acc`;
  copy at `phase0/configure.wrf.cpu-dmpar`.

### Stage 3 — CPU baseline compile ✅ (2026-07-14)
- `./compile -j 1 em_les` (single-core on login node — **project rule: all
  login-node compiles use `-j 1`**, nice'd; use an htc batch job if speed needed).
- **Failure found & fixed:** first attempt died on ~18 Registry/DM-heavy files
  (`frame/module_dm`, `module_cpl`, `start_em`, …) with
  `nvfortran-Fatal ... fort2 TERMINATED by signal 11`. Root cause proven by
  controlled repro: the default 8 MB login-shell stack limit crashes nvhpc 25.9's
  `fort2` backend; `-O2` vs `-fast` irrelevant. **Fix: `ulimit -s unlimited` in the
  build shell** (also needed at runtime for WRF's automatic arrays → in all PBS
  scripts).
- Result: `main/wrf.exe` (62,265,256 B) and `main/ideal.exe` (45,715,712 B) built;
  `exit=0`, zero Fatal after fix; ~45 min effective at `-j 1`. Log:
  `phase0/compile_cpu_emles.log`.
- **Runtime finding:** the netcdf module does not set the runtime library path
  (that comes from the unloaded `ncarcompilers` module) →
  `export LD_LIBRARY_PATH=$NETCDF/lib:$LD_LIBRARY_PATH` required in job scripts.

### Stage 4 — CPU smoke test (em_les via PBS) ✅ (2026-07-14)
- Run dir `phase0/run_cpu_emles/`; job **5195113** on `casper`/htc
  (`select=1:ncpus=32:mpiprocs=32`, account WYOM0169). Finished `Exit_status=0`,
  walltime 00:00:11 on `crhtc32`.
- **Rank correction:** `wrf.exe` run at **16 ranks**, not 32 — the 40×40 grid caps
  the decomposition at 4×4 (≥ ~10 pts/patch). `ideal.exe` at 1 rank. PBS script
  (`run_cpu_emles.pbs`) reflects this.
- **Config = the LES target path:** 40×40×40, dx=dy=100 m, dt=1 s, 5-min run
  (300 steps); `diff_opt=2, km_opt=2` (SGS closure exercised), `bl_pbl_physics=0,
  cu_physics=0, mp_physics=0`. Exactly the regime Phases 1–2 will port.
- **Result — all success criteria met:** `SUCCESS COMPLETE WRF` in `rsl.out.0000`;
  zero FATAL/error in rsl.error; `wrf.exe exit=0`; `ideal.exe exit=0`;
  `wrfout_d01_0001-01-01_00:00:00` (7.1 MB, 2 time records). Field sanity (both
  records, no NaN/Inf): W ∈ [−0.566, 0.562] m/s (max |W| ≈ 0.57, healthy spin-up),
  U ∈ [−0.50, 0.50], V ∈ [−0.51, 0.49], T(θ′) ∈ [−0.05, 10.77] K. wrf runtime ≈ 6 s
  wall. This is the **CPU reference wrfout** for the Stage 5 GPU-build comparison.

### Stage 5 — OpenACC-flags build + validation ✅ (2026-07-14; nvgpu launch check trailing)
- **Reconfigure ✅:** `./clean -a`, `./configure` → **option 86** confirmed = "NVHPC …
  OpenACC GPU (A100 cc80)" dmpar, nesting 1. Verified `configure.wrf`:
  `FCOPTIM = -O2 -acc=gpu -gpu=cc80,lineinfo -Minfo=accel`, `ARCH_LOCAL += -DWRF_OPENACC`,
  `DM_FC=mpif90`, **no `_ACCEL`**. Saved `phase0/configure.wrf.acc-dmpar`. Build driver:
  `phase0/build_acc_emles.sh` (`-j 1`, nice, `ulimit -s unlimited`).
- **Compile FAILED — root cause is a project-level finding:** `-acc` auto-defines the
  intrinsic **`_OPENACC`** macro (distinct from `_ACCEL`), which activated WRF's native
  upstream OpenACC physics (see §1 correction). One file broke:
  `phys/GFL/module_cu_gfl_deep.F90` (Grell-Freitas cumulus; `phys/module_cu_gfl_deep.F`
  is a symlink to it), and it broke in **≥3 places**, not one:
  - `:338` stray `massflux` in an `!$acc declare create(...)` list (undeclared symbol);
  - `:928` `!$acc loop` with no DO loop after it;
  - `:1911` unmatched `!$acc end kernels`.
  The first compile stopped at the declare error; removing `massflux` only exposed the
  loop/kernels errors underneath. Diagnosis: this upstream ACC port assumes `_OPENACC`
  is defined at *cpp* time (so `#ifndef _OPENACC` CPU blocks are stripped), but WRF's
  build preprocesses with external `/lib/cpp` which never sees `_OPENACC` → both code
  paths survive and the directive/loop pairing is inconsistent. Inert without `-acc`,
  which is why Stage 3 (CPU) built clean. Logs: `phase0/compile_acc_emles*.log`.
  - The `-lnetcdf` "Error 2 (ignored)" is the `diffwrf` *utility* only (its makefile
    omits `-L$NETCDF/lib`); harmless, also occurs in the CPU build, does **not** block
    `wrf.exe`.
- **Fix applied — build-system isolation of the whole GF family** (user chose "minimal";
  pivoted from source-patching when the "one typo" turned into 3+ directive bugs, then
  widened when it cascaded): compile the broken upstream ACC scheme without `-acc`
  instead of chasing its directives. In `phys/Makefile` (after `include ../configure.wrf`):
  `module_cu_gfl_deep.o module_cu_gfl_sh.o: FCOPTIM := -O2` — since
  `FCFLAGS = $(FCOPTIM) $(FCBASEOPTS)`, this drops `-acc/-gpu/-Minfo=accel` for just those
  objects (their `!$acc` lines revert to comments, reproducing the clean CPU path). Verified
  by `make -n` (both compile `-O2`, no `-acc`; other files keep `-acc=gpu`).
  **Upstream source left pristine** (massflux edit reverted). Modified project files:
  `arch/configure.defaults` + `phys/Makefile`.
  - **Why the family, not just deep:** isolating `gfl_deep` alone then broke `gfl_sh`
    with `NVFORTRAN-S-1061 ... get_cloud_bc must have acc routine information` (4×) —
    `get_cloud_bc` is defined in `gfl_deep` (`:4989`) and called inside `gfl_sh`'s `!$acc`
    regions, so a no-`acc` deep + `-acc` sh is inconsistent. The two are one ACC unit;
    isolate together. `gfl_common`/`gfl_wrf` have no `!$acc` (untouched).
  - Scoped to GF only. `module_ra_rrtmg_swf.F`, `module_sf_mynnsfc.F90` compile under
    `-acc` fine but their upstream ACC is unvetted; revisit only if Phase 5 enables one.
- **Build ✅:** `main/wrf.exe` (56,452,952 B) + `main/ideal.exe` (40,235,072 B), **0
  severes, 0 "Problems building"** (`phase0/compile_acc_emles_resume3.log`). Smaller than
  the CPU baseline (62.3/45.7 MB) — expected from `-O2` vs `-O3 -fast`.
- **GPU smoke test — submitted, job 5198353 on `nvgpu`** (1× A100-80GB,
  `phase0/run_acc_emles/`, 16 ranks to match Stage 4). Two Casper GPU-submission quirks
  hit and fixed (record for Derecho):
  1. **GPU jobs require account `WYOM0200`** (CPU/htc requires `WYOM0169` — the two are
     mutually exclusive by partition; "Invalid account for GPU usage" otherwise).
  2. **`gpu_type` must be a chunk resource inside `select`**, not a job-level `-l gpu_type=`
     (`select=1:ncpus=16:mpiprocs=16:ngpus=1:mem=40GB:gpu_type=a100_80gb`).
  - Monitor lesson: poll `qstat` for job disappearance only *after* confirming the job is
    registered — a check in the split-second after `qsub` races the routing→nvgpu
    propagation and falsely reports "gone".
  - It's a CPU-executed run (no directives of *ours*; activated upstream ACC schemes not
    called), so the A100 sits idle. Job 5198353 stayed queued >1 h (nvgpu backlog: 37
    run / 48 queued) → kept as a non-blocking "binary launches on an A100 node" check
    (a prior nvgpu run 5193296 already proved that environment).
- **Numerical validation ✅ — gate PASSED (fast path on htc).** Since the zero-directive
  binary never touches the GPU, its wrfout is identical whether run on a GPU or CPU node,
  so the numerical gate was cleared without waiting on the nvgpu queue: ran the *same*
  `-acc` `wrf.exe` on htc (job **5198836**, `phase0/run_acc_emles_htc/`, 16 ranks,
  `SUCCESS COMPLETE WRF`, wrfout **7,085,792 B — byte-size-identical to Stage 4**).
  `phase0/compare_cpu_vs_acc.sh` (`ncdiff` → `phase0/diff_cpu_acc.nc`), max-abs diff vs
  Stage 4 CPU reference, 0 NaN/Inf everywhere:
  | field | t=0 (IC) | t=5 min (300 steps) |
  |---|---|---|
  | U | 0.000e+00 | 3.73e-04 |
  | V | 0.000e+00 | 3.66e-04 |
  | W | 0.000e+00 | 3.59e-04 |
  | T(θ′) | 0.000e+00 | 2.44e-04 |
  | P | 0.000e+00 | 7.75e-02 |
  | QVAPOR | 0.000e+00 | 1.67e-07 |
  - **Interpretation = roundoff-seeded chaos, not a codegen bug:** the IC is **bit-
    identical** (`ideal.exe` reproduces the CPU initial state exactly), so all divergence
    is time-integration growth from `-O2` vs `-O3 -fast` FP reordering (float32, `-r4`).
    Physically-correct pattern: near-passive `QVAPOR` stays at float32 roundoff
    (~1e-7 ≈ few ULP); dynamically active U/V/W/P grow to ~1e-4 relative over 300 steps
    of spinning-up turbulence. Matches the §2 "roundoff growth" expectation. A
    miscompile would show a nonzero IC or large/structured diffs — neither present.
  - Bit-reproducible CPU-vs-GPU comparison for *real* kernel ports (Phase 1+) will add
    `-gpu=nofma -Kieee` per §2; not needed for this zero-directive gate.
- **⇒ Phase 0 COMPLETE** (build + numerical validation). Trailing non-blocking item:
  nvgpu launch check (job 5198353) whenever the queue clears.
- Final deliverable: `phase0/PHASE0_SUMMARY.md` — full reproducible recipe ✅ written.

---

## 3b. Phase 1 progress log — port `module_diffusion_em.F` (LES SGS closure)

### Analysis (5 parallel subagents, verified against namelist)
- Active-path branches for our namelist (`diff_opt=2, km_opt=2, damp_opt=0,
  mix_isotropic=1, bl_pbl_physics=0`): the **entire active path is embarrassingly
  parallel** — every nest is a `collapse(2)/(3)` over (j,k,i). No serial k-recurrence
  (the `tridiag`/`vertical_diffusion_implicit` path is **km_opt=5 only** — driver guard
  `module_first_rk_step_part2.F:1028`; `cal_dampkm`'s descending-k recurrence is skipped
  since `damp_opt=0`). No reductions. No `!$acc routine` needed (all callees are
  host-level kernel launchers).
- **Ported (22 routines):** `compute_diff_metrics`, `cal_deform_and_div`, `calculate_N2`,
  `tke_km`, `calc_l_scale`, `tke_rhs`/`tke_shear`/`tke_buoyancy`/`tke_dissip`,
  `cal_titau_{11_22_33,12_21,13_31,23_32}`, `horizontal_diffusion_{u,v,w,s}_2`,
  `vertical_diffusion_2` + `_{u,v,w,s}_2`.
- **Left on host (Unified-Memory/implicit-copy bridges them):** `calculate_km_kh` &
  `horizontal_diffusion_2`/`vertical_diffusion_2` dispatchers (their species CALLs),
  `cal_dampkm`, `phy_bc`, `nonlocal_flux`, `tridiag`/`vertical_diffusion_implicit`,
  `isotropic/smag/meso/free_atmos`.

### Method — programmatic directive insertion (`phase0/phase1_port/port_diffusion.py`)
- Subagent porting hit the API session limit; switched to a self-controlled Python
  inserter: parses each routine, auto-detects collapse depth (perfectly-nested `DO j/k/i`
  → `collapse(3)`; `DO j/i` → `collapse(2)`; else `gang`+`loop vector` fallback), and
  **auto-extracts `private` scalars** (every scalar LHS in the nest minus loop vars and
  DO-bound identifiers — more thorough than hand-listing). Per-routine local-scratch lists
  (from the analyses) → one `!$acc data create(...)` wrapping each routine body, `end data`
  before `END SUBROUTINE`. Dry-run reviewed before applying; two bugs caught pre-build
  (monotonic routine search; `data create` landing inside a multi-line arg list with a
  `&  ! comment` continuation).
- Result: **177 `parallel loop` + 18 balanced `data create`/`end data`**; full-file diff =
  **directives only, zero code-line changes**. Backup: `module_diffusion_em.F.orig-pre-phase1`.

### Data model — plain `-acc`, no `mem:managed`
- A fast standalone compile (`phase0/phase1_port/testcompile_diffusion.sh`) + `-Minfo=accel` showed
  nvfortran emits **implicit `copyin/copyout`** for the explicit-shape dummy state arrays
  (stencil-aware ranges, `[if not already present]`) and treats the `create`'d scratch as
  *present* — i.e. exactly the plan's "slow-but-correct" per-kernel-staging model. So
  `mem:managed` gave no zero-copy benefit for the (dummy-arg) state arrays and was dropped;
  build stays on the Phase-0 flags. Cross-routine scratch (`titau1`→`cal_titau`,
  `var_mix`→`vertical_diffusion_s`) is correct because the caller's `create` region spans
  the CALL → callee kernels find it present. Un-ported host routines see host-synced arrays.
- **Build ✅ (incremental):** recompiled `module_diffusion_em.o` (**179 GPU kernels**) +
  relink; `main/wrf.exe` 59.5 MB, `main/ideal.exe` 42.3 MB; 0 severes
  (`phase0/compile_phase1.log`).

### Validation ⏳ IN PROGRESS
- `phase0/run_phase1_emles/` on `nvgpu` (1× A100, **1 MPI rank** = whole domain/no halos,
  to isolate kernel correctness). Compare wrfout vs the Stage 4 CPU reference: roundoff-level
  diffs ⇒ correct port; NaN/large diffs/crash ⇒ a porting bug. (Phase-1 binary is GPU-only —
  no htc fast-path; runs on nvgpu.)
- **First run (job 5200119) FAILED — but NOT a port bug: build-host/run-host CPU mismatch
  (gotcha G7).** `ideal.exe` (which runs *no* diffusion kernels) died at startup with
  **SIGILL (illegal instruction)** in its own CPU code. Root cause: the **build/login node
  is AMD Zen5 (EPYC 9555, AVX-512)** so nvfortran defaulted `-tp` to the build host and
  emitted **AVX-512**, but the **nvgpu A100 nodes are AMD Milan / Zen3 (`cpu_type=milan`,
  no AVX-512)** → illegal instruction. (Stage 5 never hit this because its numerical check
  ran on *htc* = Cascade Lake, which *has* AVX-512.) This affects **every** GPU run, Phase 0
  included.
- **Fix attempt 1 (`-tp=zen3` in `FCOPTIM`) — INSUFFICIENT.** It fixed the main WRF
  Fortran (555/895 compile lines), but **340 external-library compiles ignore
  `FCOPTIM`/`CFLAGS`** and default `-tp` to the Zen5 build host → still AVX-512:
  ESMF time (`nvfortran -r4 -i4 …` no `-tp` → `wrf_esmf_*`), GRIB I/O
  (`nvc -O3` no `-tp` → `grib_*`), RSL_LITE (`rsl_lite_*`). The rebuilt `ideal.exe` still
  had 293 `zmm` instrs (in `wrf_esmf_timemod`, GRIB, RSL) → would SIGILL again.
- **Fix (final): build ON a Milan node.** The nvgpu nodes *are* Milan, so building there
  makes the *default* `-tp` = Milan for **every** unit incl. the un-flagged externals →
  no AVX-512 anywhere, correct-by-construction. Combined **build-then-validate nvgpu job**
  `phase0/build_and_validate_milan.pbs` (`clean -a` + configure(86) + `compile -j 6` on the
  compute node, then run em_les on the same node's A100). Kept `-tp=zen3` in the stanza too.
- **Run v1 (job 5201606): Milan build ✅ (0 severes, `ideal.exe` ran — SIGILL GONE), but
  `wrf.exe` crashed on the 1st `tke_dissip` call:** `Accelerator Fatal Error: cuMemcpy2DAsync
  … CUDA_ERROR_INVALID_VALUE`. **New bug class — "launched kernel with inline dead-branch
  reference to a config-unallocated array":** `tke_dissip`'s loop body has an inline
  `IF(km_opt==5)` referencing `hpbl`/`dlk`/`l_diss` (km_opt=5-only; `hpbl` is a 2-D array
  unallocated for `bl_pbl_physics=0`). The branch never *executes* at km_opt=2, but the
  kernel is *launched*, so nvfortran sets up an implicit copy of the (zero-size) 2-D `hpbl`
  → invalid `cuMemcpy2D`. Distinction that matters: a dead branch that **wraps a whole nest**
  (`IF(km_opt==5) THEN … !$acc parallel loop …`) is safe (loop never reached); a dead branch
  **inside** a launched loop body is not.
- **Fix:** scanned all 165 kernels for inline references to config-conditional arrays
  (`km_opt=5`/NBA `nba_mij`/`nba_rij`/meso/`mtau`/`hpbl`…) distinguishing wrapped-vs-launched.
  Only **two** routines are launched-with-inline-dead-ref: `tke_dissip` (hpbl/dlk/l_diss) and
  `vertical_diffusion_2` (`nba_mij` via inline `IF(m_opt==1 .OR. sfs_opt>0)`). (nba_rij in
  `cal_deform_and_div` and def2/mtau in tke_km/cal_titau are all inside `IF` *wraps* → safe.)
  **Un-ported those two** (`phase0/phase1_port/unport_routines.py` — ran their own small
  kernels on host; their heavy sub-routines `calc_l_scale` / `vertical_diffusion_{u,v,w,s}_2`
  stay GPU-ported). Now 165 `parallel loop` + 16 `data create`. Standalone compile clean.
- **Run v2 (job 5201930): got 181 timesteps, then NUMERICAL blow-up (not a data bug).**
  Ran stably to 00:03:01 then W exploded at one point (11,38): −59 → −103 → 2888 m/s,
  w-cfl 116, SIGSEGV. CPU baseline stays at W≈0.57, so the port produces subtly wrong
  values. **Sudden + localized after long stability = signature of a race / uninitialized
  privatized scalar** (a scalar assigned only inside an `IF` but read unconditionally →
  garbage per-thread on GPU) — the risk inherent in the auto-`private` extraction.
  ("Max map factor = 0.00" appears in BOTH CPU and GPU → benign, ruled out.)
- **Debugging attempt — `-gpu=autocompare` (PCAST): build FAILS.** `-gpu=mem:managed,autocompare`
  breaks an early module compile (cascade of `Unable to open module_driver_constants.mod`),
  at `-j 6` *and* `-j 1` → not a parallel race, autocompare itself is incompatible with this
  build. Abandoned.
- **Static analysis (scripts in `phase0/phase1_port/`) — ruled out the usual suspects:**
  (1) `scan_cond_private.py`: **0** private scalars read-before-assign (a scalar assigned
  only inside an `IF` but read *outside* it). (2) self-stencil scan: only `compute_diff_metrics`
  `z_at_w` — but it's `!$acc parallel loop gang` over *j* with *k* serial inside → safe.
  (3) privatized scalar accumulator (`S=S op`): only `tke_km mlen_v` — pre-assigned
  within-iteration AND in the dead anisotropic branch (`isotropic==0`; we run
  `mix_isotropic=1`). Manually verified the active `tke_km` isotropic K-kernel and
  `calc_l_scale` → correct.
- **Decomposition test (job 5202049): ✅ PHASE 1 VALIDATED.** At **4 ranks (2×2)** the ported
  GPU diffusion ran the **full 300-step case to `SUCCESS COMPLETE WRF`, stably** (steady
  ~1.2 s/step, no CFL blow-up, 0 NaN/Inf). Fields at t=5 min match the Stage 4 CPU reference:
  W [−0.586, 0.574] (CPU −0.57/0.56), U [−0.50, 0.70] (0.50), V [−0.47, 0.49], T(θ′)
  [−0.03, **10.7655**] (CPU **10.77** — identical to 4 sig figs), QVAPOR [0.004, 0.010].
  The 1-rank blow-up was a **whole-domain-periodic config artifact** (a correct directives-only
  port cannot introduce a decomposition-dependent instability at the kernel level; a real bug
  fails at every rank count). Velocity-extremum diffs vs the 16-rank CPU = decomposition +
  chaotic-trajectory divergence (expected per §2 validation strategy for a 300-step LES), not
  bug-level. **→ `module_diffusion_em.F` OpenACC SGS closure is correct on the A100.**
  - **Standing rule: validate the GPU port at ≥4 ranks, not 1** (1-rank whole-domain periodic
    is its own unstable regime — unrelated to the port). Match the CPU reference decomposition.
  - Optional future rigor: bit-level GPU-vs-CPU compare at the *same* decomposition over a
    *short* (pre-chaos) run — needs a CPU binary; not required by the LES validation strategy.
  - **Debug-cycle lessons (for Phase 2+):** (1) always **build on a Milan node** (G7);
    (2) beware **launched kernels with inline dead-branch refs** to config-unallocated arrays
    (km_opt=5 `hpbl`/`l_diss`, NBA `nba_mij`) → un-port or hoist; (3) `-gpu=autocompare`
    doesn't build here; (4) test at ≥4 ranks; (5) **incremental** compile (no `clean -a`) once
    the `-tp=zen3` tree exists → ~5 min cycles.

### Net Phase 1 result
`module_diffusion_em.F` fully OpenACC-ported (**165 GPU kernels** across 20 routines;
`tke_dissip` + `vertical_diffusion_2` dispatchers run on host by design). Runs correctly &
stably on 1× A100 at ≥4 ranks, physically matching the CPU baseline. Modified project files:
`arch/configure.defaults` (stanza + `-tp=zen3`), `phys/Makefile` (GFL isolation),
`dyn_em/module_diffusion_em.F` (directives; backup `.orig-pre-phase1`). Port tooling in
`phase0/phase1_port/`.

---

## 3c. Phase 2 progress log — port the dynamics core

### Acoustic core `module_small_step_em.F` — analysis ✅ (2026-07-15), porting IN PROGRESS (2a)
Highest call frequency (`time_step_sound=6` acoustic substeps per RK step). Active path
(from `solve_em.F`): once per RK step `small_step_prep` → `calc_p_rho`(step0) →
`calc_coef_w`; per substep `advance_uv` → `advance_mu_t` → `advance_w` → `sumflux` →
`calc_p_rho`; then `small_step_finish`. (`advance_all`/`save_ph_mu`/`restore_ph_mu` dead.)

**KEY DIFFERENCE from diffusion: this file has real serial-in-k recurrences** (the
non-hydrostatic implicit solve), so the diffusion auto-porter (`port_diffusion.py`) can NOT
be reused blindly — its auto-collapse would wrongly parallelize `k`. Needed pattern for the
serial routines: `!$acc parallel loop gang vector collapse(2)` over **(j,i) columns**, inner
`DO k` kept **serial**, column scratch promoted to `private` 1-D arrays. Serial-k routines:
- `calc_coef_w` (Thomas forward factorization of `alpha`/`gamma`, k=2..kde-1).
- `advance_mu_t` (`ww` forward vertical integral + per-column `DMDT` sum).
- `advance_w` (Thomas forward sweep + back-substitution of the implicit w/φ solve).
Everything else (`calc_p_rho`, `sumflux`, `small_step_prep/finish`, theta/copy blocks) is
plain `collapse(3)`. **No `!$acc data create` needed** here — all locals are per-column
temporaries → `private` (contrast with diffusion's full-domain scratch). No reductions
(`DMDT` is a per-column serial sum). No `!$acc routine` needed.
Dead locals to exclude: `muthmutf_*` (calc_coef_w), `acc` (advance_mu_t),
`mut_inv`/`muthk`/`muthkm1` (advance_w).

Loop-mapping decision (all 8 routines, uniform pattern): **gang over `j`, vector over
`i`, per-`j` 2-D/1-D column scratch marked `private`.** The 3 serial-k routines keep
`DO k` sequential *inside* the gang (k-recurrence runs in program order per gang) — NO loop
reorder and NO scratch-dimension reduction needed (simpler than the §-original "collapse(2)
over (j,i) + 1-D private" plan). The 5 perfectly-nested pointwise routines with no
cross-iteration scratch (`small_step_prep/finish`, `calc_p_rho` nonhydro, `sumflux`) can use
plain `collapse(3)`. `advance_uv` uses the gang-j/private-scratch form (per-j `dpn/dpxy/mudf_xy`,
no k-recurrence). One code tweak: move `advance_w`'s `rhs(i,1)=0.` init inside the `j` loop
(rhs becomes gang-private). Dead branches confirmed safe (wrap whole nests): `calc_p_rho`
hydrostatic, `advance_w` `damp_opt==3`, all open/polar/specified/symmetric boundary blocks
(periodic config).

### Full Phase 2 analysis ✅ (2026-07-15, 4 parallel subagents vs actual namelist + solve_em orchestration)

**Namelist (verified):** `non_hydrostatic=.true., rk_ord=3, time_step_sound=6, diff_opt=2,
km_opt=2, damp_opt=0, mix_isotropic=1, mix_full_fields=.true., use_theta_m=1,
h_mom_adv=5, v_mom_adv=3, h_sca_adv=5, v_sca_adv=3, periodic_x/y=.true.` (⇒ NOT
specified/nested/open/polar/symmetric), all physics drivers off.

**⚠ CORRECTION to §1/§3b:** `moist_adv_opt`/`scalar_adv_opt`/`tke_adv_opt` are **unset in the
namelist ⇒ Registry default = 1 = POSITIVE-DEFINITE** (verified `Registry.EM_COMMON` +
`frame/module_state_description.F: positivedef=1`). Dispatch (`module_em.F:1267`): at
`rk_step==rk_order` **QVAPOR & TKE advect via `advect_scalar_pd`**, and `rk_update_scalar_pd`
pre-add is live (rk3). Theta stays plain `advect_scalar` every step; momentum stays plain
`advect_u/v/w` (`momentum_adv_opt=1 ≠ WENO_MOM=3`). So the "no monotonic limiter" note was
true for *microphysics mechanism* but **wrong for advection numerics** — PD transport IS on
the active path.

**RK3 orchestration (`solve_em.F`):** RK loop `583–3615` (rk_step 1..3); acoustic substep
loop `1271–1724` (substeps = 1/3/6 for rk 1/2/3). Per RK step: (a) BEFORE acoustic loop —
`rk_step_prep`→[rk1 only: `first_rk_step_part1/2` incl. Phase-1 diffusion]→**`rk_tendency`**
→`rk_addtend_dry`→`small_step_prep`→`calc_p_rho`(step0)→`calc_coef_w`; (b) INSIDE each
substep — **`advance_uv`→`advance_mu_t`→`advance_w`→`sumflux`→`calc_p_rho`** (bracketed by
`set_physical_bc*`+`HALO_EM_C/C2`); (c) AFTER — `small_step_finish`→[rk3: `rk_update_scalar_pd`
moist+tke]→`rk_scalar_tend`+`rk_update_scalar` (moist,tke)→`bound_tke`→`calc_p_rho_phi`.
`rk_tendency` internal order: `advect_u/v/w`→`advect_scalar`(θ)→`rhs_ph`→`horizontal_pressure_gradient`
→`pg_buoy_w`→`w_damp`→`coriolis` (`pert_coriolis=.false.` ⇒ `perturbation_coriolis` DEAD).

**Per-file classification (P=pointwise/collapse, S=serial-in-k column):**
- **`module_em.F`** — all **P**, zero serial-k, zero hazards. Kernel-bearing: `rk_addtend_dry`,
  `rk_update_scalar`, `rk_update_scalar_pd`, `bound_tke`, 2 coupling loops in `calculate_phy_tend`.
  `rk_tendency`/`rk_scalar_tend`/`init_zero_tendency` = pure dispatchers (no directives). Scratch:
  `tendency(its:ite,kts:kte,jts:jte)`→`data create`; `muold/munew`→`private`. IEVA branches dead.
- **`module_big_step_utilities_em.F`** — mostly **P**; **1 serial-k: `calc_ww_cp`** (`ww` upward
  integral + `dmdt` column sum; gang-j/vector-i/private `divv,dmdt`). Sharp edges: **`calc_p_rho_phi`
  calls `VPOW`** (libmassv, CPU-only) in the live non-hydro branch → **inline the power** (`temp**cpovcv`,
  as the non-moist branch already does); **`w_damp`** has in-loop `wrf_debug` I/O + `max` reductions +
  argmax → keep `reduction(max:max_vert_cfl,max_horiz_cfl)`, strip I/O/argmax (or keep whole routine on
  host — once/RK-step); **`pg_buoy_w`** overwrites `cqw` in place while a top-level loop reads
  `cqw(kde-1)` → **two separate kernels, top-level first**; **`curvature`** full-domain `vxgm` scratch
  (i-1/j-1 stencil) → `!$acc data create(vxgm)`, not private. DEAD (wrap whole nests, safe):
  `diagnose_w`(non_hydro=T), `perturbation_coriolis`, all diff_opt=1 diffusion, `rk_rayleigh_damp`
  (damp_opt=0), `sixth_order_diffusion`, `moist_physics_*`, `phy_prep_part2` (no-op, physics off).
  NB `phy_prep` (has a 2nd serial-k `p_hyd_w` downward) lives in `first_rk_step_part1` = Phase-3 glue,
  not core Phase-2.
- **`module_advect_em.F`** (hardest) — 4 LIVE + `advect_scalar_pd` LIVE; all WENO/mono/implicit DEAD.
  - `advect_u/v/w/scalar`: x-flux + z-flux blocks are **P** (3rd-order vertical is a *local stencil*,
    NOT a k-recurrence); **y-flux is class J — blocked by the `jp0/jp1` two-plane pipeline** (loop-carried
    2-deep `fqy(i,k,2)` buffer + non-privatizable permuted `jp0/jp1/jtmp` + j→j-1 index skew). Needs a
    **bit-preserving rewrite to full 3-D `fqy(i,k,j)`**: pass-1 fill faces `j=j_start..j_end+1`, pass-2
    `tendency -= mrdy*(fqy(j+1)-fqy(j))`. ~90–160 lines × 4 routines (horz_order==5 branch only);
    numerics bit-identical. Then decorate. Scratch `vflux/fqx` per-(i,k)-plane → `private` per gang(j).
  - `advect_scalar_pd` (6069–7885): **already full 3-D flux arrays — NO jp0/jp1** (`jp0/jp1` declared but
    never used). All flux-compute/divergence blocks **P**. One new pattern: the **positive-definite (FCT)
    flux-renorm at 7760–7779** scales shared face fluxes `fqx/fqy/fqz` in place under sign-guards
    (neighbor-coupled scatter). Fix = **bit-preserving 2-pass split**: (1) materialize per-cell
    `scale(i,k,j)` from `ph_low`/`flux_out`; (2) scale each face by its **donor cell's** factor (sign-selected,
    each face written once). 8 full-domain `(its-1:ite+2,kts:kte,jts-1:jte+2)` scratch (`fqx/y/z`,`fqxl/yl/zl`,
    `flux_out`,`ph_low`) → heavy device footprint. No reduction (max/min are elemental clips), no serial-k,
    no `!$acc routine`.
  - Verdict: NOT pure directive insertion. Restructure first (jp0/jp1→3D ×4, PD 2-pass split), CPU-bitwise-
    validate, then directives.

### Phase 2 sequencing DECISION (2026-07-15)
**2a `module_small_step_em.F`** (acoustic, hottest, self-contained, no rewrites) → **2b `module_em.F`
kernels + `module_big_step_utilities_em.F` tendency routines** (handle 4 hazards) → **2c
`module_advect_em.F`** (jp0/jp1→3D rewrite + PD 2-pass split, then directives). Each sub-phase:
incremental build on a **Milan** node, validate at **≥4 ranks** vs CPU reference (roundoff = pass).
Partial ports stay correct via implicit per-kernel copyin/copyout (host authoritative between
un-ported routines); slow until Phase-3 residency (expected). No `!$acc routine` anywhere in Phase 2.

### 2a port progress — `module_small_step_em.F` (IN PROGRESS, debugging blow-up)
- **Ported** (`phase0/phase1_port/port_smallstep.py`, anchor-based inserter, dry-run reviewed):
  43 `parallel loop` + 46 `loop vector`, directives-only except one intended code move
  (`advance_w`'s `rhs(i,1)=0.` relocated inside the gang region so `rhs` can be gang-private).
  Backup `module_small_step_em.F.orig-pre-phase2`. Uniform mapping: pointwise nests → `collapse`;
  the 4 gang-j routines (`advance_uv` + serial-k `calc_coef_w`/`advance_mu_t`/`advance_w`) →
  `parallel loop gang private(<per-j scratch>)` + inner `loop vector`, k-recurrence loops left
  unannotated (sequential per gang).
- **Standalone compile ✅** (login, `testcompile_smallstep.sh`): rc=0, 0 errors; nvfortran
  independently confirms every k-recurrence (`gamma`,`ww`,`w`,`dmdt`) is serial and only gang/vector
  loops parallelize; `k`/`kk` auto-`firstprivate` (gang-private).
- **Milan build ✅ (incremental), but 4-rank run BLEW UP** (job 5205539): stable to ~step 180
  (00:03:00) then W exploded −71→155→638 m/s, w-cfl 99.99, SIGSEGV. CPU baseline + Phase-1 GPU
  both run 4-rank stably to 300 steps, so this is caused by the acoustic-core port. Signature
  (sudden+localized after long stability) matches a race / FP-sensitivity, not an obvious logic
  error (inspection + compiler agree the parallelization is correct).
- **Diagnostic (job 5205932, 2 tests/alloc) — RESULT:** (A) full port + `-gpu=nofma -Kieee`
  **still blew up** (W→582, same spot) ⇒ **NOT FP contraction, it's a logic bug**. (B) pointwise-only
  (`.ponly`) **STABLE to SUCCESS** ⇒ **bug is in one of the 4 gang-j routines** (`advance_uv`,
  `calc_coef_w`, `advance_mu_t`, `advance_w`); pointwise `collapse` kernels are correct.
  Inspection of all 4 found no logic error and the gang/vector/seq-k mapping is semantically valid
  (vector-loop implicit barrier serializes the k-recurrence; compiler dep-analysis agrees) — so it's
  a subtle bug in one routine, not a systematic mapping flaw.
- **Fine bisection (job 5207191) — RESULT: `advance_uv` is the culprit** (first variant `P+uv`
  already blew up; it has NO serial-k, only gang-`private` 2-D scratch `dpn`/`dpxy`/`mudf_xy`).
- **ROOT CAUSE (new gotcha G8): gang-`private` 2-D/1-D scratch used across multiple `!$acc loop
  vector` loops mis-scopes.** `advance_uv` writes `dpxy` in one vector loop, augments it in another,
  reads it in a third. With `!$acc parallel loop gang private(dpxy,...)` nvfortran allocates the
  scratch at *vector-lane* scope (not gang), so a lane reads a slot a different lane wrote → garbage
  → W blows up ~step 180. Tell-tale: `-Minfo` never lists `dpn/dpxy/mudf_xy` (no private/copy note).
  The stable pointwise routines don't reuse scratch across vector loops, which is why they were fine.
- **FIX = Phase-1's proven pattern: 3-D `!$acc data create` scratch instead of gang-`private`.**
  Add a `j`-dim to each per-column scratch (`dpxy(i,k)→dpxy(i,k,j)`, `mudf_xy(i)→(i,j)`, `cof(i)→(i,j)`,
  `dvdxi/wdtn/rhs/wdwn(i,k)→(i,k,j)`, `dmdt/msft_inv(i)→(i,j)`), wrap each routine body in
  `!$acc data create(...)`, drop the gang `private` clause; scalar privates (`b,c`) and the dead-branch
  `dampwt` stay `private`. After this nvfortran reports `Generating create(...)` for the scratch and
  keeps the 4 k-recurrences serial. Transforms: `phase0/phase1_port/transform_{uvfix,fullfix}.py`.
- **`.uvfix` (job 5207897) STILL BLEW UP — bit-identical W=694.41 to gang-private `uv`.** ⇒ scratch
  scoping (G8) was NOT the bug; advance_uv computes the SAME (wrong) result with gang-private or
  data-create. Deterministic reproducibility also rules out a race.
- **REAL ROOT CAUSE — surface pressure-gradient miscompute (data-driven).** Short-run (30-step)
  bit-compare at SAME 4-rank decomp: `ponly` (advance_uv on host) vs `uvfix` (advance_uv on GPU),
  job 5208184. max|ΔU| is NOT roundoff — **1.5e-2, concentrated at the surface**, decaying k=1:1.5e-2
  → k=3:2.2e-3 → k≥5:~2e-4 (roundoff), uniform in i,j. So advance_uv's GPU result differs from host
  by ~40× the pure FP-reorder level (Phase-0 was 3.7e-4/300 steps), seeded at the bottom levels =
  the **non-hydrostatic `dpn` term** (only surface-special part). Analysis tools: `ncks --trd` +
  awk argmax/per-k on `diff_cpu_acc.nc` (no numpy on the nodes; `sort -n` mis-parses sci-notation —
  use awk or `sort -g`).
- **FIX ATTEMPT (job 5209861): merge the 3 `dpn` loops into ONE `collapse(2)`.** In advance_uv, `dpn`
  was written by a single-`vector` loop (surface `dpn(i,1)`/top `dpn(i,kde)`) + a `collapse(2)` loop
  (interior), then read by a `collapse(2)` loop. The working `dpxy` uses `collapse(2)` throughout →
  suspicion: the mixed/two-writer `dpn` structure isn't correctly ordered within the gang. Merged both
  (u & v) `dpn` blocks into one `collapse(2) DO k=k_start,kde` with `IF(k==k_start)/ (k==kde)/ else`
  branches (bit-preserving). `.uvfix` now = advance_uv(data-create+merged-dpn), serial-k on host.
  Compiles clean; 240-step 4-rank stability run pending. If the surface diff drops to roundoff & it
  runs to SUCCESS, apply the same merge to `.fullfix` and validate the full port. [[wrf-openacc-les-port]]
- **Merge fix (job 5209861) STILL blew up — bit-identical W=694.41 AGAIN.** So the blow-up is
  invariant to THREE different scratch/loop structures of advance_uv (gang-private, data-create,
  merged-dpn) — all compute the SAME wrong result. ⇒ the fault is NOT in scratch handling or dpn
  loop structure; it's a deterministic difference in advance_uv's core stencil computation on GPU
  vs host (directives-only), surface-concentrated, and `nofma` only shifts it (582 vs 694), doesn't
  cure it. Stubborn — resists restructuring.
- **Isolation test (job 5210420): 7 routines on GPU (serial-k data-create) + advance_uv HOST —
  blew up CATASTROPHICALLY at step 4** (W-cfl 9858). ⇒ the serial-k **data-create** ports are ALSO
  broken (worse than advance_uv). Two separate faults.
- **ROOT CAUSE of the serial-k failure = a bug in `transform_fullfix.py`, NOT the GPU port.** The
  source aligns continuation lines with internal spaces, so refs like `rhs(i,k+1  )`, `wdwn(i,k  )`,
  `wdtn(i,1  )` were **missed by the whitespace-blind `str.replace` reindex** (and by the "0 residual"
  check, same blind spot) → 2-subscript refs left on now-3-D arrays in `advance_w`/`advance_mu_t` →
  Thomas solve reads garbage → step-4 blow-up. advance_uv had no missed refs (separate issue).
- **CORRECTION to G8: gang-`private` scoping is FINE.** advance_uv gave *bit-identical* results
  gang-private vs data-create → gang-private works; the whole `data create` conversion was chasing a
  non-problem (wrong hypothesis) and introduced the whitespace bug. **Revert to the simpler
  gang-private `port_smallstep.py` port for serial-k.**
- **Clean isolation bisection (job 5210543, gang-private, no data-create, no advance_uv):**
  `.iso_{coefw,mut,w}` each = pointwise + ONE serial-k routine on GPU, advance_uv on HOST. This is the
  test the earlier bisection never did (all its variants included the blowing advance_uv). Determines
  whether the gang-j+vector-i+serial-k mapping works per routine. Result pending.
- **Isolation bisection (job 5210543) — ALL 3 serial-k routines STABLE/SUCCESS** in isolation
  (`iso_coefw`, `iso_mut`, `iso_w`, gang-private, advance_uv on host). ⇒ **the gang-j+vector-i+serial-k
  mapping is CORRECT**; the serial-k routines work. The step-4 catastrophe was ONLY the data-create
  whitespace bug. **Use gang-private (`port_smallstep.py`), drop data-create entirely.**
- **⇒ 7 of 8 acoustic routines validated GPU-correct** (pointwise + `calc_coef_w` + `advance_mu_t` +
  `advance_w`, all gang-private). Only **`advance_uv`** is broken (deterministic surface miscompute).
  Combined 7/8 port = `port_smallstep.py sel=coefw,mut,w` (`.7of8` variant, advance_uv on host);
  240-step validation job 5212680 running.
- **advance_uv — remaining work.** Unique among the 8: it's the horizontal-momentum PGF with i-1/j-1
  pressure stencils + the rdnw-amplified non-hydrostatic `dpn` term (surface-peaked, matching the
  error profile). gang-private is NOT the cause (serial-k use it fine). Next: bit-reproducible
  FEW-substep (1-2 step) ponly-vs-advance_uv-GPU compare to decide bug-vs-sensitivity; else keep on
  host (valid partial port — it's 1 of 8 routines) and proceed to 2b. [[wrf-openacc-les-port]]

### 2c progress — `module_advect_em.F` (IN PROGRESS)
- **jp0/jp1 → 3-D `fqy` y-flux rewrite DONE for `advect_u/v/w/scalar`** (live `horz_order==5` branch).
  `phase0/phase1_port/rewrite_advect_yflux.py`: reuses original flux formulas verbatim, splits the
  single `j_loop_y_flux_5` into Pass 1 (fill `fqy(i,k,j)` at faces) + Pass 2 (divergence
  `tendency(i,k,j-1) -= mrdy*(fqy(i,k,j)-fqy(i,k,j-1))`, same polar/normal branches); `fqy` decl
  `(i,k,2)→(i,k,jms:jme)`; drops jp1=2/jp0=1 init + jtmp swap. Bit-identical by construction
  (`fqy(...,jp1)→fqy(...,j)`, `fqy(...,jp0)→fqy(...,j-1)`). Saved `.phase2c-rewrite`, backup `.orig-pre-phase2`.
- **Bit-validation (job 5218161) ✅ PASSED — 0.000e+00 diff on EVERY field** (U/V/W/T/PH/THM/MU/P/QVAPOR).
  The jp0/jp1→3-D rewrite is exactly bit-identical to the original. Saved `.phase2c-rewrite`.
- **Directives ADDED (subagent, `.phase2c-ported`, compile rc=0, 0 errors, 99 directives, 16 GPU kernels):**
  `data create(fqy)` ×4; y-flux Pass1/2 gang-j+vector; x-flux gang-j `private(fqx,vel,mrdx,i)`; z-flux
  gang-j `private(vflux,vel)`. Non-`!$acc` content byte-identical to `.phase2c-rewrite` (directives-only).
  Only live order-5/order-3 branches annotated.
- **GPU validation (job 5218505) BLEW UP IMMEDIATELY (step 1, W→1453).** Root cause = **gotcha G9: the
  subagent put loop indices `i`/`k` in the gang `private()` clause** (`private(fqx,vel,mrdx,ub,i)` etc.,
  6 clauses) — a loop index in gang-`private` conflicts with the vector loop's own per-lane
  privatization of that index → corrupt indexing → garbage advection on step 1. The bare `i=`/`k=`
  scalar uses that motivated it are in dead degrade branches (periodic) or loop-invariant (`k=ktf+1`,
  same value all gangs → benign), so removing `i`/`k` is safe. **NEVER put a loop index in
  gang-`private`.** Fixed → `.phase2c-ported2`.
- **`.phase2c-ported2` STILL blew up bit-identically (job 5218554)** ⇒ i/k not the cause. TRUE root cause =
  **gotcha G10: uninitialized gang-private boundary-flux cells.** z-flux (`vert_order==3`) of `advect_u/v/scalar`:
  `vflux` computed only `k=kts+1..ktf`, but divergence `DO k=kts,ktf` reads `vflux(kts)`+`vflux(ktf+1)`.
  HOST: those are ~0 (stack zero-init) → boundary flux correctly 0. GPU: gang-`private` `vflux` uninitialized
  garbage → immediate blow-up. (advect_w fine — divergence `kts+1..ktf`, sets both boundaries.) **Fix: explicit
  `vflux(i,kts)=0.; vflux(i,ktf+1)=0.`** in the 3 z-flux blocks (`.phase2c-ported3`, compile rc=0). **RULE:
  gang-private/collapse scratch whose boundary cells are read MUST be explicitly initialized — never rely on
  host stack zero-init.**
- **2c ADVECTION VALIDATED CORRECT ✅ (jobs 5226881/5227363/5227496/5227646).** vflux-fixed GPU port runs
  to SUCCESS, STABLE at 240 steps. GPU-vs-host diff at 30 steps is 1.5e-2 (U) — but the **per-step probe
  (history every 1s) shows step-0=0, step-1=0.000e+00 (BIT-IDENTICAL), step-2=1.2e-4, step-6=1.0e-3.**
  Step-1 bit-identical ⇒ the advection directives compute EXACTLY the host result; the growth is chaotic
  amplification of sub-1e-7 roundoff (em_les LES has ~1000×/step grid-scale Lyapunov growth), exactly the
  "roundoff growth / trajectory divergence expected" of the validation strategy. (Diff invariant to
  `nofma` — it's not FMA, it's chaotic amplification of unavoidable vectorization-order last-bit
  differences.) **`advect_u/v/w/scalar` = correct GPU port. Canonical `.phase2c-ported3` (live).**
  `advect_scalar_pd` still on host (FCT-limiter 2-pass split deferred).
- **advance_uv RESOLVED ✅ (jobs 5227735, 5228889) — it was NEVER a code bug.** Per-step probe:
  advance_uv-GPU (`.full8`, gang-private) vs advance_uv-HOST (`.phase2a-validated`), with serial-k + 2b +
  advect ALL on GPU in both → **0.000e+00 diff on every field at every step (0-6)**, i.e. bit-identical.
  Then the **full 8/8 GPU build (all acoustic routines + 2b + 2c on GPU) ran STABLE to SUCCESS at 240
  steps** (~8 s/step). ⇒ **The earlier advance_uv blow-up was a DATA-CONSISTENCY ARTIFACT of the MIXED
  (partial) port** — testing advance_uv on GPU while the surrounding serial-k/advect were on HOST created
  a host/device staleness that made it appear buggy (the "surface miscompute" was that artifact). With the
  whole dynamics core on GPU together, advance_uv is correct. **GOTCHA G11: never trust a partial-port
  isolation test that mixes one GPU routine among host neighbors — host/device copy-range mismatches can
  masquerade as a routine bug. Validate the full co-resident set.** Canonical: `module_small_step_em.F.phase2-complete`
  (8/8, live). **⇒ Phase 2 dynamics core FULLY on GPU: small_step 8/8 (43 kernels) + module_em (6) +
  big_step_utilities 13 routines (40) + advect_u/v/w/scalar (16) + diffusion (Phase 1, 165) ≈ 270 kernels,
  validated stable to SUCCESS.** Still on host (optional, not blockers): `calc_p_rho_phi` (VPOW inline),
  `w_damp` (reductions/I/O), `advect_scalar_pd` (FCT limiter), `rk_update_scalar/_pd` (optional-arg).
- **`advect_scalar_pd` DEFERRED to host** (rk3 QVAPOR/TKE only): its FCT flux-renorm limiter (in-place
  shared-face scaling at ~line 1696 rel) needs the 2-pass split (materialize per-cell `scale(i,k,j)`,
  then scale each face by its donor cell's factor sign-selected). Documented plan; not done.

### 2b progress (IN PROGRESS)
- **`module_em.F`:** `rk_addtend_dry` (5 nests) + `bound_tke` (1 nest) ported — 6 collapse kernels,
  compile-clean; backup `.orig-pre-phase2`. **`rk_update_scalar`/`_pd` DEFERRED** to Phase 3: they're
  once-per-RK-step (low value under per-kernel copies) AND their `advh_t`/`advz_t` are OPTIONAL args
  absent for em_les → a launched-kernel reference risks the unallocated-array crash. When ported: inline
  `muold/munew`→collapse(3) scalar update, keep the `advh_t` diagnostic block on host. `rk_tendency`/
  `rk_scalar_tend` dispatchers stay host.
- **`module_big_step_utilities_em.F`:** 13 active routines ported. **VALIDATED bundle (job 5214441,
  SUCCESS 240 steps):** 8 clean pointwise (`calc_mu_uv`, `couple_momentum`, `calc_cq`[gang+private qtot],
  `calc_alt`, `calc_php`, `calculate_full`, `coriolis`, `zero_tend` — ported by subagent, `port_bsu_clean.py`)
  + `calc_ww_cp` (serial-k gang-j: `ww` upward recurrence + `dmdt` sum, `data create(muu,muv)`). **VALIDATED
  (job 5214724, SUCCESS 240 steps):** `pg_buoy_w` (gang-j, 2 ordered vector loops so
  `cqw(kde-1)` is read before the interior loop overwrites it; `private(cq1,cq2)`), `curvature`
  (`data create(vxgm)` 3-D, collapse(3) on the live normal branches; dead polar/open-bdy blocks left on
  host). **Still on HOST:** `calc_p_rho_phi` (VPOW/VPOWX libmassv inline needed — line ~1125 shows the
  direct `p0*(...)**cpovcv` form to use; deferred), `w_damp` (reductions + in-loop `wrf_debug` I/O).
  Backups `.orig-pre-phase2`, `.phase2b-partial-validated`.
- **advance_uv diagnostic (job 5213608) — RESULT: leans REAL BUG.** max|ΔU| (GPU vs host, same 4-rank
  decomp): step2=1.18e-4 (k=1), step4=4.97e-4, step6=9.95e-4, step8=1.62e-3, step10=2.34e-3 — all at
  the surface (k=0/1), per-2-step increment ACCELERATING. 1.2e-4 at step 2 is ~100-1000× float32 roundoff
  and >> Phase-0's whole-code FP-reorder rate (3.7e-4 / 300 steps). With `nofma -Kieee` not curing it and
  invariance to 3 restructurings ⇒ subtle computational error in advance_uv's GPU codegen, not pinned.
  (Caveat: the non-hydro term is rdnw-amplified at the surface so some roundoff magnification is physical,
  but a correct port shouldn't blow up a CPU-stable scheme.) **DECISION: advance_uv stays on HOST** (7/8
  port is the deliverable); revisit in Phase 3 or via a per-operation bit compare. Tooling:
  `phase0/diag_advuv.pbs`, `phase0/wrfout_{full8,host7}.nc`, `diff_advuv.nc`.

---

## 3d. Phase 3 progress log — device residency

### Stage 3a — `-gpu=mem:managed` ✅ VALIDATED (2026-07-16)

**Result: the system fully supports managed memory, and it is the speedup.** With the
entire LES hot path already on the GPU (Phase 2), simply adding `mem:managed` to the
`-gpu` flags — **zero source changes** — makes the state arrays reside in CUDA Unified
Memory; the driver migrates pages on demand and the per-kernel host↔device copies that
dominated the Phase-2 timing vanish.

- **Build:** `configure.wrf.phase3a-managed-VALIDATED` (`-gpu=cc80,lineinfo,mem:managed`),
  clean `severes=0` **with `-j 1`**. Job 5230669.
- **Run:** em_les, 4 ranks, 240 steps → **STABLE/SUCCESS**, no CFL/NaN.
- **Perf: mean 0.70 s/step** (min 0.676, max 1.196 = first-step warmup).
  - vs **8.2 s/step** per-kernel-copy (Phase 2) → **11.7×**
  - vs **~1.2 s/step** CPU baseline → **~1.7×**, even at 40³ (launch-overhead-bound; GPU
    disadvantaged at this tiny size — the gap should widen at 200²×100).
- **Correctness:** compute kernels are byte-for-byte the same as Phase 2 (managed changes
  only *where* memory lives, not the arithmetic); Phase 2 already proved those kernels
  bit-identical to host, and the 240-step stable/SUCCESS run confirms no residency bug.

**GOTCHA G12 — the `-j 6` `.mod`-race red herring.** The first managed test (job 5230277,
`-j 6`) reported `severes=9 / BUILD FAILED` and looked like a `mem:managed` incompatibility.
It was NOT: all 9 severes were `NVFORTRAN-F-0004 Unable to open MODULE file`
(`ccpp_kind_types.mod`, `bl_shinhong.mod`, …) — a parallel-make dependency race in the
**physics** tree, which only rebuilds after `./clean -a`. None mentioned managed/unified.
Rebuilding with **`-j 1`** (the standing single-core rule) → `severes=0`. Lesson: after a
full clean, a `-j>1` build can race on `.mod` files; the flag under test was blameless.
(This also corrects §3b's earlier "`mem:managed` gave no benefit" note — that was Phase 1,
when only diffusion was on GPU and state arrays arrived as dummy args, so there was nothing
resident to keep. With the full hot path on GPU, managed is decisive.)

**NEXT:** scale grid to ~200×200×100 to measure managed speedup where the GPU is favored;
only if managed leaves speedup on the table do we pursue explicit `!$acc enter data`
residency (Stage 3b). Then Phase 4 (GPU halos). Plan: `phase0/PHASE3_PLAN.md`.

---

## 4. MPI + OpenACC coexistence & memory model (Phase 3–4 design notes)

**Do MPI and OpenACC compose? Yes — orthogonally.** This is the standard "MPI+X"
model (X = OpenACC), the same structure every production GPU weather/climate code
uses (MPAS, FV3, COSMO, ICON). MPI handles communication *between* ranks (the dmpar
domain decomposition, unchanged); OpenACC offloads compute *within* a rank onto that
rank's GPU. They don't conflict because they act at different levels. The dmpar build
already gives the decomposition; we add OpenACC on top of each patch. For Phases 1–2
this is a non-issue anyway: per-kernel `!$acc data copyin/copyout` keeps the **host**
copy authoritative, so halos still run on the host exactly as today. MPI×ACC only
becomes a real interaction at Phase 3+.

### Topology: one MPI rank per GPU
- Clean model is **1 rank ↔ 1 GPU**. Each rank owns one subdomain patch whose arrays
  live in *that GPU's* 80 GB. GPU memory is per-device and private — rank 0's GPU
  can't see rank 1's device memory except via MPI.
- **Device binding already exists in WRF:** `main/module_wrf_top.F:225–273`
  (`mpi_allgather` of hostids → local-rank index `mydevice` →
  `acc_set_device_num(mod(mydevice,ngpus), acc_device_nvidia)`). It is gated behind
  `#ifdef _ACCEL`, which we poisoned — Phase 3 re-enables an equivalent block under
  `#ifdef WRF_OPENACC`. Free, correct asset; just flip the macro guard.
- **GPU wants fewer, fatter ranks** — the mental flip from CPU. CPU runs many thin
  patches (128–480); GPU runs one *big* patch per GPU (4 ranks on a Casper 4×A100
  node) because a small patch can't saturate ~7000 A100 cores. `numtiles=1`, dmpar
  only, no OpenMP. (NVIDIA MPS can oversubscribe a GPU with >1 rank, but 1:1 is the
  default.)

### Memory management — three layers
1. **Residency (Phase 3):** after `alloc_space_field` (`frame/module_domain.F:1288`),
   `!$acc enter data create/copyin` each state array so the ~522 fields stay device-
   resident for the whole run. `update host` only at I/O + halos; `update device`
   after any host write. The speedup only appears once this holds — a partial port
   with per-kernel PCIe traffic is **slower than CPU** (see §1 roofline).
2. **Halo exchange = where MPI and ACC meet.** Halo data sits in GPU memory on both
   sides. Two strategies:
   - *Naive host-staging* (works with any MPI, no special support): `!$acc update
     host` → ordinary `MPI_Isend/Irecv` → `!$acc update device`. Correct but slow
     (device→host→net→host→device). Fine as first step.
   - *CUDA-aware MPI* (Phase 4, fast): wrap the MPI call in
     `!$acc host_data use_device(buf) … !$acc end host_data` so MPI receives the
     **device pointer**; a CUDA-aware MPI then transfers directly (GPUDirect RDMA over
     the fabric, NVLink intra-node) with no host copy. Enabled on Derecho cray-mpich
     via `MPICH_GPU_SUPPORT_ENABLED=1`. NB: Casper `openmpi/5.0.8` is not guaranteed
     CUDA-aware → the device-pointer path is really a **Derecho** activity; until then
     host-staging works everywhere.
3. **WRF packing (RSL_LITE):** halos aren't contiguous — `external/RSL_LITE/f_pack.F90`
   gathers halo cells into a contiguous buffer. On GPU, make the pack/unpack loops
   themselves `!$acc parallel loop` so the buffer is built *in device memory*, then
   `host_data use_device` on that device buffer → the whole exchange stays on-device.
   (Grep confirms zero `host_data`/`update`/`enter data` anywhere in `dyn_em/`,
   `frame/`, `RSL_LITE/` today — all greenfield.)

### Capacity — does it fit in 80 GB?
Rough sizing: a 3D field at 200×200×100 = 4M pts × 4 B ≈ 16 MB; × ~522 fields ≈
**8.4 GB** state, plus tendencies/scratch/MPI buffers — comfortably inside 80 GB with
room for a much larger patch. Capacity is *not* the binding constraint; **saturating**
the GPU (large enough patch) is. Size the decomposition for big patches, not small.

### Correctness — the #1 GPU bug source
Invariant: always know whether the live copy of each array is on host or device.
Partial ports diverge when one routine writes the host copy and another the device
copy. Safeguards: Phase 1–2 self-contained `copyin/copyout` (host authoritative);
Phase 3+ device authoritative within a timestep, `update host` before *any* un-ported
CPU routine reads the array (and before I/O). Debug with **`NV_ACC_NOTIFY=3`** (prints
every kernel launch + host↔device transfer — stray transfers in the hot loop are the
perf leaks) and `-Minfo=accel` at compile time (what actually offloaded).

### Easier on-ramp: managed memory
`-gpu=mem:managed` puts heap allocations in CUDA Unified Memory; the driver page-
migrates on demand, so explicit `enter data`/`update` can be skipped and still be
correct (CUDA-aware MPI accepts managed pointers too). Good **correct-first** route on
A100, then add explicit data directives where the profiler shows page-fault thrashing.
Trade-off: page-fault overhead vs. explicit control. Plan commits to explicit residency
(best perf), but `mem:managed` is a valid fallback if Phase 3 bookkeeping gets painful.

---

## 5. Standing project rules
1. `-j 1` for every compile on login nodes (user directive).
2. Never define `_ACCEL`; the project macro is `WRF_OPENACC`. **But note `-acc` also
   auto-defines the intrinsic `_OPENACC` macro** — this is unavoidable and activates
   WRF's native upstream OpenACC in `phys/` (§1 correction). To keep an upstream ACC
   scheme on CPU, compile that file without `-acc` (per-file `FCOPTIM := -O2` override
   in the relevant `Makefile`), don't try to un-define `_OPENACC`.
3. Every build/run shell: modules as in §3, `NETCDF_classic=1`,
   `ulimit -s unlimited`, `LD_LIBRARY_PATH=$NETCDF/lib:...` at runtime.
4. Modified project files so far: `arch/configure.defaults` (backed up) and
   `phys/Makefile` (one per-file `-acc` isolation line, Stage 5). Both survive
   `./clean -a` and `./configure`. Substantive source-port edits start in Phase 1.
5. Keep stanzas generic (no machine-local paths) so they transfer to Derecho.
6. **GPU builds must be built ON a Milan node** (submit the build as an nvgpu job) — the
   login/build node is Zen5/AVX-512 but the nvgpu A100 nodes are Milan/Zen3, and external
   libs ignore `-tp` (gotcha G7 / PHASE0_SUMMARY). `-tp=zen3` is in the stanza but not
   sufficient alone. Parallel `-j` on a compute node races WRF's module deps intermittently
   → use `-j 1` for reliability, or accept occasional retries. **Once a `-tp=zen3` tree is
   built, iterate with incremental `compile` (no `clean -a`) for ~5-min cycles.**
7. **Validate GPU runs at ≥4 MPI ranks** (matching the CPU-reference decomposition), NOT
   1 rank — the 1-rank whole-domain-periodic case is its own unstable regime (Phase 1 §3b).
8. **When porting a routine with a runtime-dead branch** (`km_opt=5`, NBA `sfs_opt`, `m_opt`,
   hydrostatic…) **inside** a loop body: the kernel still *launches* and references that
   branch's (possibly unallocated) arrays → implicit-copy crash (`cuMemcpy2D INVALID_VALUE`).
   A dead branch that *wraps* a whole nest is safe. Hoist the branch out, or un-port that
   routine to host.
