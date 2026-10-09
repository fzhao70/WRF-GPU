# Phase 30: GPU port of the CLM lake model (sf_lake_physics=1) (2026-10-09)

Today the lake model runs on the host (0 `!$acc` in `phys/module_sf_lake.F`, 5399 lines). Called from
`phys/module_surface_driver.F:4995` (`IF (LakeModel == 1)`, per tile -> `Lake(...)`).

Read-only assessment (2026-10-09):
* Pure column code: `column`, `lbc/ubc`, `lbp/ubp`, filters are all parameters = 1; `Lake()` loops `j,i`, gathers one
  point, calls `LakeMain` (17 routines: ShalLakeFluxes, ShalLakeTemperature, SoilThermProp_Lake, PhaseChange_Lake,
  ShalLakeHydrology, SnowWater, SnowCompaction, CombineSnowLayers, DivideSnowLayers, Combo, BuildSnowFilter,
  FrictionVelocity, MoninObukIni, QSat, Tridiagonal). Fixed levels: nlevlake 10, nlevsoil 10, nlevsnow 5. No GOTO, no
  allocatable; 2 array-section expressions. -> one thread per lake column, `routine seq` (Noah LSM / sfclayrev pattern).
* RACE: module arrays `watsat, csol, tkmg, tkdry, tksatu` (module scope, `(1,nlevsoil)`) are WRITTEN per point in
  `Lake()` (lines 351-355) and read as globals in SoilThermProp_Lake, ShalLakeTemperature, ShalLakeHydrology, SnowWater.
  Must become per-column locals passed as arguments. Read-only module data `zlak dzlak zsoi dzsoi zisoi` (set in
  `lakeini`) and `dtime` (set each call, line 278) need device copies or arguments.
* 31 `write`/`wrf_message`/`wrf_error_fatal` in the physics (several fatal energy/water-balance checks) -> device
  error/diagnostic flags reported by the host after the kernel (behaviour on the host path must not change).
* fp64 (`real(r8)`) throughout, 63 `log`, 15 `exp`, 8 `sqrt`, 5 `atan`; CUDA libm != host libm -> gate GPU vs GPU.
* Driver coupling: lakemask/xice/TSK=SST logic `module_surface_driver.F:1828-1870, 1934-1965, 2014-2091`; 14 inout 3-D
  lake state arrays (t_lake3d, lake_icefrac3d, t_soisno3d, h2osoi_ice/liq/vol3d, snl2d, t_grnd2d, ...) must be device
  resident; otherwise surface fields fault back to the host every step (urban fallback precedent).
* `lakeini` (init only) may stay on the host (then `update device` of what it writes).
* Test data: no existing arm runs the lake model (`sf_lake_physics = 0` everywhere). Lake points (LAKEMASK=1):
  coast 5 km 292 / 249x249, coast 2.5 km 1594 / 499x499, ocean 5 km and 1 km 0. `LAKE_DEPTH` is in the coast wrfinput.

## Base (do not modify)

| what | path |
|---|---|
| production 0493240f build tree (copy of `real_case_multires_derecho_build/build`, = commits 4de417daa/2a3fd90d7) | `base/tree/WRFV4.8.0` |
| production binary wrf.exe 0493240f, real.exe c7b549eb (sha256 checked) | `base/bin/` |

## Tests

* Gate: `qsub -v ARMS_FILE=<abs arms>,OUTDIR=<dir>,RUNSEC=600,HIST=40[,IOFIELDS=A/B/...] infra/gate_cu.pbs` (5 km, 4 A100,
  fixed dt 40 s). Labels `lake_*` -> `sf_lake_physics=1, use_lakedepth=1` on all domains (phase 30 addition);
  other labels as phase 28 (`ntk_*`, `tk_*`, `kf_*`, `thom_*`, `noah_*`). Compare `infra/cmp_wrfout.py DIR_A DIR_B` (ULP).
  Case: coast `../../real_case_coast_5km_derecho_4a100/run` (292 lake points); ocean 5 km = no-lake control.
  Lake history fields (IOFIELDS, Registry names): e.g. `T_LAKE3D/LAKE_ICEFRAC3D/T_SOISNO3D/H2OSOI_LIQ3D/H2OSOI_ICE3D/T_GRND2D/SNL2D/H2OSNO2D/SNOWDP2D/SAVEDTKE12D`
  (check the Registry for exact names and i/o flags).
* Timing: `infra/ab.pbs` (see its header), coast 5 km 4 A100 and coast 2.5 km / 1 km if a lake arm is set up.
* Build: `qsub -v TREE=tracks/<name>,TOUCH="<files>"[,OUT=<abs bin dir>] -o tracks/<name>/logs/build.log infra/build.pbs`.

## Acceptance (same policy as phases 26-28)

1. With `sf_lake_physics=0`: port vs base wrfout byte identical (5 km ocean, coast) + same-binary repeat identical.
2. With `sf_lake_physics=1` (coast): port repeat byte identical (GPU vs GPU); port vs base (host lake) reported in ULP
   on all wrfout + lake fields (first frame after step 1, and after 600 s), not gated on bit identity; no new
   error/warning messages vs base; lake state physically sane (T_LAKE3D range, ice fraction in [0,1]).
3. Other production gates byte identical to base (cu=0/1/6/16, Thompson, Noah LSM): shared surface driver code.
4. Performance: A/B (A = base, B = port) with `sf_lake_physics=1` lower mean s/step; `sf_lake_physics=0` unchanged.
5. Before install (not in this phase unless the user approves): coast 7-day with lake on, port vs base.

## Tracks

| track | goal | status |
|---|---|---|
| `tracks/LK_base` | lake arms on coast 5 km (does real.exe need re-running for sf_lake_physics=1? check); base gates lake on/off, repeat identity of the host lake, host cost A/B (lake on vs off); firing (ice, snow layers, convective mixing) | DONE: real.exe re-run needed (LAKE_DEPTH_FLAG=0 in prod wrfinput), inputs `inputs/lake1`; host lake repeat byte identical; convective mixing fires (3312/4380 column-calls), ice/snow/melt 0; host cost +20.9 ms/step (+31.7%); gate_cu.pbs lake sed never matches (TABs) -> `gate_lake.pbs` (`tracks/LK_base/RESULT.md`) |
| `tracks/LK_port` | the port (SPEC + codex), module-state race fix, device error flags, driver coupling on device, gates, baseline A/B | DONE: 0b25608b (one file, `LK_port.patch`); lake off + cu/mp/LSM gates byte identical, lake-on GPU repeat byte identical, vs host lake only TH2 1 ULP at 1 point in 4/16 frames; 0 malloc, 0 lost-store triggers; lake on -24.1% (= lake-off cost) (`tracks/LK_port/RESULT.md`) |

## Rules

Work only inside your own track (`cp -a base/tree tracks/<name>/tree` if you build). Never edit `base/`, `infra/`, the
repo checkout (git: no add/commit/branch), production arms (`real_case_*`), `real_case_multires_derecho_build`, or other
phase folders. No install, no commit, no push, never delete outside your track. Codex may implement to a written spec,
confined to the track folder; review its diff and verify on the built binary. Every PBS job `-l job_priority=premium`,
account WYOM0247. Lessons: `../phase24_convection_scheme_20261006/README.md` (rules 1-9),
`../phase27_tiedtke_20261007/tracks/*/RESULT.md`, `../phase28_ntiedtke_20261008/tracks/*/RESULT.md`,
`../phase29_byref_audit_20261008/README.md` (NVHPC store-call-store lost-store bug: use VALUE dummies / local copies).
`qstat` sometimes reports "Unknown Job Id" for running jobs: also check job end markers in logs.
