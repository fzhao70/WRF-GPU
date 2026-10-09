# LK_base result (2026-10-09): host CLM lake model (sf_lake_physics=1) on the coast 5 km case

Base binary `base/bin/wrf.exe` 0493240f (production), real.exe c7b549eb. Coast 5 km, 4 A100, 292 lake points.

## 1. Inputs: real.exe must be re-run (done here)

* `dyn_em/module_initialize_real.F:316-333`: `grid%lake_depth_flag = flag_lake_depth` (and LAKE_DEPTH = -2/-3 off lakes) is
  set only when real.exe runs with `sf_lake_physics = 1`. The production coast wrfinput was made with sf_lake_physics=0:
  `LAKE_DEPTH_FLAG = 0`, `LAKEFLAG = 1` (ncdump). With `use_lakedepth = 1`, `lakeini` (`phys/module_sf_lake.F:5094`) then stops with
  'STOP: You need lake-depth information'. The met_em files carry `FLAG_LAKE_DEPTH = 1`.
* `real_lake.pbs` (job 7774295, base real.exe c7b549eb, 4 ranks on one A100 node, coast met_em, `namelist.input.real`):
  `inputs/lake0` (sf_lake_physics=0, control) and `inputs/lake1` (sf_lake_physics=1, use_lakedepth=1). Both SUCCESS COMPLETE REAL_EM.
  md5 lake1: wrfinput 8f5d1d38..., wrfbdy c9e25f05..., wrflowinp b48bf54f... (`lk_real.o7774295`).
* `logs/cmp_inputs.txt` (`tools/cmp_nc.py`):
  * lake0 vs lake1: wrfinput differs only in LAKE_DEPTH (61709 non-lake points set to -2/-3), LAKE_DEPTH_FLAG 0 -> 1, the 22 lake
    state arrays (only allocated with the lake package) and the SF_LAKE_PHYSICS attribute; wrflowinp only the attribute;
    wrfbdy identical (0 of 115 variables).
  * production (ifort real.exe) vs lake0 (base nvfortran real.exe): 34 wrfinput, 3 wrflowinp, 48 wrfbdy variables differ
    (compiler). Therefore lake-on and lake-off arms below both use `run_lake/` (= coast arm run/ with the lake1 input files),
    and the production coast inputs are used only for the sf_lake_physics=0 port gates.
* `infra/gate_cu.pbs` trap: its `lake_*` sed patterns (`^ sf_lake_physics .*`) never match the arm namelist, which separates
  `sf_lake_physics` / `use_lakedepth` from `=` with TABs. Track copy `gate_lake.pbs` uses `[[:space:]]` (and prints the lake lines;
  the gate logs show `sf_lake_physics = 1, 1, 1, 1,; use_lakedepth = 1, 1, 1, 1,` for lake_* arms). `ab_lake.pbs` = `infra/ab.pbs` + `LAKE=0|1`.
* Lake history fields need no IOFIELDS: the lake state arrays are `i012rhd` in `Registry/registry.lake` (in wrfout when the package is on;
  301 variables lake on vs 279 lake off).

## 2. Base gates (`gate_lake.pbs`, RUNSEC=600, HIST=40, 15 steps; `analysis/cmp_g1.txt`)

| gate | job | result |
|---|---|---|
| lake on: lake_coast_base vs lake_coast_base_rep (host lake repeat) | 7774483 | byte identical (2 files, 301 vars), GATE PASS |
| diag build 29559ee5 (counters, `tools/module_sf_lake.F.orig` + 8 hunks of integer counters) vs base | 7774483 | byte identical, GATE PASS |
| lake on vs lake off (coast_lakein_base, same lake1 inputs) | 7774483 | differ (U, V, W, T, ... all frames): the lake model is active |
| lake off references: coast_base, ocean_base, ntk_ocean (cu=16), tk_ocean (cu=6), kf_ocean (cu=1), thom_coast (mp=8), noah_coast (LSM=2) | 7774484 | all rc=0, 15 steps (references for the port gates) |

All lake-on runs: 'the total number of lake grid is' 5 + 0 + 214 + 73 = 292 (4 ranks); 0 lake warning/error messages
(no 'errsoi incorporated', 'snl is not defined', 'Extreme t_soisno').

## 3. Firing (diag build, job 7774483 lake_coast_diag, `LAKE_DIAG` lines, 15 steps x 292 columns = 4380 column-calls)

| path | count |
|---|---|
| convective mixing (density-unstable / ice-below test true at i==1) | 3383 level events in 3312 of 4380 column-calls |
| phase change (imelt > 0 layers) | 0 |
| lake ice (LAKE_ICEFRAC3D > 0) | 0 columns |
| snow layers (snl < 0) / snow water (h2osno > 0) | 0 / 0 |
| errsoi message (> 0.1 W/m2) | 0 |

July Gulf coast: ice, snow and phase-change paths do not fire; convective mixing fires in 76% of column-calls.

## 4. Lake state, base (`analysis/lake_state_base.txt`, lake points only)

T_LAKE3D 294.725-303.850 K (frame 0) -> 294.725-303.498 K (600 s); LAKE_ICEFRAC3D 0; SNL2D 0; H2OSNO2D 0; T_GRND2D 299.508-303.501 K
at 600 s; HFX -78.65..21.64 W/m2, LH 237.27..1190.50 W/m2 at 600 s (LH up to 1420.67 W/m2 at frame 2); no NaN.

## 5. Host cost of the lake model (`ab_lake.pbs`, base 0493240f, arm namelist = adaptive dt, 20 min, coast 5 km 4 A100, `run_lake/` inputs)

| run | job | r1 / r2 mean s/step | mean | ordinary |
|---|---|---|---|---|
| LAKE=1 | 7774485 | 0.08725 / 0.08651 | 0.08688 | 0.06953 |
| LAKE=0 | 7774486 | 0.06582 / 0.06610 | 0.06596 | 0.04838 |

Host lake model costs +20.9 ms/step (+31.7%, 1.317x) at 5 km on 4 A100 (27 steps each run; separate nodes deg0075/deg0077).

## Files

`real_lake.pbs`, `gate_lake.pbs`, `ab_lake.pbs`, `arms/`, `inputs/{lake0,lake1}` (real.exe outputs + rsl), `run_lake/` (links),
`tools/` (cmp_nc.py, ulp_frame.py, lake_state.py, module_sf_lake.F.orig), `tree/` (diag copy), `bin_diag/` (29559ee5), `gates/`, `runs/`,
`analysis/`, `logs/`.
