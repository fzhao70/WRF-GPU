# Phase 60: CFBM (ifire = 1) on the GPU

Started 2026-12-15. Worktree `/glade/derecho/scratch/fzhao/WRF-GPU/phase60_wt`, branch `phase60_cfbm`,
base `1b5cd3c75` (tag wrf-gpu-v4.8.1.1, all physics in tree). CFBM source is in tree at
`phys/fire_behavior/` = upstream NCAR/fire_behavior `f456cd5f0` (tree a4a15394). User decisions
(2026-12-15): CFBM stays in tree on this branch; start from the v4.8.1.1 line; no SFIRE work.

## Rules for every agent
- Write only inside this worktree. Never touch the main checkout
  (`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`), its `real_case_multires_derecho_build/`
  (production binaries and run arms), or any other `phase*_wt` worktree (phase58_wt is a live Morrison port).
- Do not use `build_a100.pbs` as it is: a successful build copies wrf.exe into the production run arms.
  Build with a copy that stages nothing (model: `/glade/derecho/scratch/fzhao/WRF-GPU/phase57_release_tarball/build_tar.pbs`).
- No `git commit`, no `git push`, no branch changes. Leave edits in the working tree.
- Login node: one compile at a time, `-j 1`. Full builds go to a Derecho batch job; take the account,
  queue and module set from existing job scripts, do not invent them. From a Casper login node
  (`crlogin*`) submit with `-q main@desched1` and query with `qstat @desched1`.
- Ground every claim in a file or log; record what was run and what it printed in a short
  `RESULT.md` in your own subfolder of this directory. State failures plainly.
- Device code conventions (as phase 47): `!$acc parallel loop ... async(1) default(present)`;
  kernels see only dummy arrays and local scalars, never `grid%x`, `this%x`, `config_flags%x`;
  no type-bound or polymorphic call on the device; `routine seq` procedures take scalars by VALUE;
  no array sections or automatic arrays in device code (per-thread device malloc); device routines
  are statement copies of the host routines (same statements, same order); the host reads a device
  result only after `!$acc wait(1)`. WRF compiles with `-w`: recompile a changed file without `-w`
  and with `-Minfo=accel` before trusting it.
- Editing a Registry file does not retrigger the registry by itself; force it and check `inc/` was regenerated.

## Facts already verified (2026-12-15)
- CFBM is CMake-only upstream: `WRF_CFBM` is set at `CMakeLists.txt:792`; CMake carries no OpenACC/GPU
  flags and this project has never built with it. The production build is configure/compile.
- `WRF_CFBM` guards code in `dyn_em/module_first_rk_step_part1.F`, `dyn_em/start_em.F`,
  `frame/module_configure.F`, `frame/module_domain_type.F` (uses `state_mod`, `namelist_mod`: CFBM must
  compile before `frame/`), `phys/module_physics_addtendc.F`, `share/mediation_wrfmain.F`,
  `Registry/registry.fire`. The registry tool sees `-D` symbols from `ARCHFLAGS`/`ENVCOMPDEFS`
  (`frame/Makefile`), so `-DWRF_CFBM` there reaches both the registry and cpp.
- Cray MPICH for NVHPC has `mpi.mod` but no `mpi_f08` module; CFBM uses `mpi_f08` in `share/mpi_mod.F90`,
  `io/namelist_mod.F90`, `driver/initialize_mod.F90` (and elsewhere: grep). nvfortran also rejects a file
  that mixes `use mpi` and `use mpi_f08`. These must become `use mpi` with integer communicators.
- No name clash between CFBM module names and other WRF modules. A `.F90.o` rule exists in `arch/postamble`.
- Coupled run: CFBM reads `namelist.cfbm`; needs Lambert conformal, one fire domain, CFBM dt = WRF dt,
  `num_tiles` equal to WRF's. Uses WRF's patch bounds and communicator (no own decomposition).
- Per step (default namelist, `wind_vinterp_opt=0`): five 2-D horizontal interpolations plus 3-D winds, each
  recomputing the Lambert projection per fire cell; level set (3 RK stages + reinit); 11 host-packed halo
  exchanges (`share/mpi_mod.F90`, buffers allocated per call); 12 MPI reductions in `Prop_level_set`;
  atmosphere feedback (`io/wrf_mod.F90`). The call site has no `!$acc wait`.
- CFBM has no spotting, no crown fire, no Truncated Gaussian release. Fuel moisture is off by default.
- Off by default and to stay on the host: `fast_dist_reinit_opt=1` (Gauss-Seidel fast sweeping),
  `check_isolated_neg_lfn=1` (queue flood fill).

## Stages and gates
| Stage | Work | Gate |
|---|---|---|
| 0 Build | CFBM in the configure/compile GPU build, host code; `!$acc wait(1)` before the CFBM block | builds; `ifire=0` output byte identical to the same tree built without `-DWRF_CFBM` |
| 1 Reference | Lambert-conformal coupled case; CFBM on the host = reference | runs; repeat identity; 1 vs 4 GPU |
| 2 Data layout | host wrapper passes plain arrays to `_d` routines; `Calc_ros` as `routine seq`; persistent scratch | byte identical to stage 1 |
| 3 Interpolation | indices/weights once at init on the host; one gather kernel; fused wind kernel | fire-grid inputs identical to host |
| 4 Level set | tendency, propagation, reinit, ignition times, fuel fraction, fluxes, emissions, ignition | before heat release: atmosphere byte identical |
| 5 Halos, reductions | device pack/unpack in CFBM's own halo routines, persistent device buffers; device reductions | 1 GPU vs 4 GPU |
| 6 Feedback | fire-to-atmosphere sums and `Fire_tendency` on the device | with feedback: burned area, heat flux digits |
| 7 Optional | fuel moisture, WAF winds, nearest interpolation, PM2.5 emissions, smoke AOD | per option |

Gating policy (phase 47, assumed until the user says otherwise): reference = this GPU build with CFBM on
the host; byte identity before heat release, first-order differences <= a few ULP on the fire grid, burned
area and heat flux to 4 digits after.

## Subfolders
`stage0_build/`, `stage1_case/`, ... one per stage, each with its own `RESULT.md`.
