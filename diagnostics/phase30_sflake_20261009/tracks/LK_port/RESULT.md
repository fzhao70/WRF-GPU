# LK_port result (2026-10-09): CLM lake model (sf_lake_physics=1) on the GPU

Binary `bin/wrf.exe` **0b25608b** (source `tree/WRFV4.8.0/phys/module_sf_lake.F` sha256 f45af6563ff8e4ac, build job 7774796, `logs/build.7774796/`, 0 NVFORTRAN-S/F) = base 0493240f sources +
`LK_port.patch` (one file, `phys/module_sf_lake.F`: +262 / -74 lines, 5399 -> 5589 lines). Not installed, not committed.
Spec `SPEC.md` (T1-T11); implementation by Codex (session 01a1219c, 2 runs: `codex/prompt1.txt`, `codex/feedback1.txt`,
`codex/last{1,2}.txt`, `codex/NOTES.md`); every hunk of the 762-line patch reviewed by me; no files deleted (manifest check);
patch re-applied to a copy of the base file reproduces the tree file (cmp).

## Changes (`module_sf_lake.F`)

* `Lake()` keeps its interface; body = PRESENT check of U_PHY/V_PHY/XLAT_URB2D (always passed by first_rk_step_part1),
  `dtime = dtbl` + `!$acc update device(dtime)`, one synchronous `!$acc parallel loop gang vector collapse(2)
  reduction(+:lk_nflag)` over the tile; lake points call the new `!$acc routine seq` `LakePoint` (the original per-point
  gather / LakeMain / scatter body, unchanged). Lake state stays in the managed grid arrays (no host touch per step).
* Module-state race removed: module arrays watsat/csol/tkmg/tkdry/tksatu deleted; per-column locals of LakePoint passed
  as explicit-shape arguments to LakeMain -> ShalLakeTemperature -> SoilThermProp_Lake (x2) and ShalLakeHydrology (watsat).
* 19 routines `!$acc routine seq` (LakePoint, LakeMain and the 17 it reaches); `dtime` `!$acc declare create`.
* Compiled error sites -> flags: snl out of range (fatal, RETURN), extreme t_soisno (fatal, RETURN, level), errsoi > 0.1 W/m2
  (warning, value); module allocatable flag arrays written at every tile point; host replays the original messages in
  j,i order when the reduction count > 0. LAKEDEBUG blocks unchanged (not compiled).
* DATA -> PARAMETER (beta x2, za, dzmin; literals unchanged); 6 array-section assignments -> DO loops (fpcopy, eta x2,
  rootr_column, qin, burden); unused pointer declarations of ShalLakeHydrology guarded by the DGVM/CN #if;
  VALUE on QSat T/p and StabilityFunc1/2 zeta (phase 29 lost-store rule); T11: 18 locals with dummy-derived bounds
  (Tridiagonal, SnowWater, SnowCompaction, CombineSnowLayers, DivideSnowLayers, FrictionVelocity) given the constant
  bounds of the only call chain (these were 115 device malloc/free sites before T11).
* `module_surface_driver.F` unchanged: the lake/SST/xice coupling there was already device code; `lakeini` unchanged (host, init).

## Static checks

| check | result |
|---|---|
| standalone compile (`tools/compile_lake.sh`, production flags + -Minfo=accel) | rc 0, 0 NVFORTRAN-S/F |
| -Minfo (`tools/check_minfo.py`) | 1 kernel `gang, vector(128) collapse(2)`; 19/19 `routine seq`; implicit copy/copyin only on Lake() dummy grid arrays, the 3 flag arrays and lk_nflag (managed: no transfer) |
| (malloc)/(free)/vprintf in SASS, build object `tree/WRFV4.8.0/phys/module_sf_lake.o` (`tools/check_malloc.sh`, my run) | 0 / 0 / 0 in all 28 device functions, PASS |
| lost-store scan (`tools/scan_byref.py`, unmodified copy of phase 29, my run on the final file) | 0 triggers strict, 0 loose; 14 S1->call pairs without S2 (MoninObukIni ur/zldis, DivideSnowLayers->Combo), SAFE per phase 29 BUG.md s.3 |
| statement audit (`tools/stmt_check.py`, Codex) | 1749 original statements unchanged, 19 changed/moved, 74 new, 0 unauthorized |

## Gates (`../LK_base/gate_lake.pbs`, RUNSEC=600, HIST=40, 15 steps; `analysis/cmp_gates.txt`, `infra/cmp_wrfout.py`)

| criterion | port job | base job | result |
|---|---|---|---|
| 1. lake off, coast (production inputs), port vs base | 7774821 | 7774484 | byte identical (2 files x 279 vars), PASS |
| 1. lake off, ocean, port vs base | 7774821 | 7774484 | byte identical, PASS |
| 1. lake off same-binary repeat (coast, ocean) | 7774821 | - | byte identical, PASS |
| 1. lake off on the lake1 inputs (coast_lakein) port vs base | 7774822 | 7774483 | byte identical, PASS |
| 2. lake on, GPU repeat (lake_coast_port vs _rep) | 7774822 | - | byte identical (2 files x 301 vars), PASS |
| 2. lake on, port vs host lake (not gated) | 7774822 | 7774483 | all 301 variables byte identical except TH2: 1 value at 1 ULP in 4 of 16 frames (00:00:40, 00:06:00, 00:09:20, 00:10:00), each at one lake point (`analysis/th2_diff.txt`, `analysis/ulp_lake_file1.txt`); all lake state (T_LAKE3D, LAKE_ICEFRAC3D, T_SOISNO3D, H2OSOI_*, T_GRND2D, SNL2D, ...), T2, Q2, HFX, LH, TSK and the atmosphere bitwise equal |
| 2. messages | 7774822 | 7774483 | rsl.out/error message sets identical after masking numbers (`analysis/rsl_msg_diff_lake.txt` empty); 0 lake warnings both; 292 lake points |
| 2. lake state sane (`analysis/lake_state_port.txt`) | 7774822 | 7774483 | file identical (cmp) to `../LK_base/analysis/lake_state_base.txt`: T_LAKE3D 294.725-303.850 K, ice fraction 0 (in [0,1]), SNL2D 0, no NaN; lake-point LH max 1420.67 W/m2 (frame 2) and HFX min -83.98 W/m2 in BOTH base and port (the large LH is the host scheme's behaviour, HFX/LH bitwise equal in all 16 frames) |
| 3. cu=16 (ntk_ocean), cu=6 (tk_ocean), cu=1 (kf_ocean), mp=8 (thom_coast), Noah LSM (noah_coast) | 7774823 | 7774484 | byte identical (all 5), PASS |

TH2 = T2*(1.E5/PSFC)**RCP in LakePoint: fp32 `**` on the device vs host libm; diagnostic only (not fed back).
Exercised paths (from LK_base diag build): open water, convective mixing (3312 of 4380 column-calls); ice, snow layers,
phase change and the three error/warning flags do not fire in this July case (not exercised by these gates).

## Timing (`../LK_base/ab_lake.pbs`, coast 5 km 4 A100, arm namelist (adaptive dt, 20 min), `run_lake/` inputs, ORDER="A B B A", A = base 0493240f, B = port 0b25608b; mean s/step, first 3 steps dropped)

| case | job | A r1 / r2 | B r1 / r2 | A mean | B mean | B vs A |
|---|---|---|---|---:|---:|---:|
| LAKE=1 | 7774827 | 0.08658 / 0.08657 | 0.06580 / 0.06568 | 0.08658 | 0.06574 | **-24.1%** |
| LAKE=0 | 7774828 | 0.06574 / 0.06582 | 0.06570 / 0.06576 | 0.06578 | 0.06573 | -0.08% (noise) |

Ordinary steps LAKE=1: A 0.06922, B 0.04813. Port with lake on (0.06574) vs port with lake off (0.06573): +0.01 ms; the
host lake model cost +20.9 ms/step (LK_base). 27 steps per run. 7774827 A r2 is in `runs/7774827/job.log` (the
`results.txt` written by the script misses that last line); gate job 7774822's job.log also lost its last lines
(tee) after coast_lakein_port finished (rc=0, SUCCESS, 15 steps; PBS exit 0).

## Not done / open

* Acceptance 5 (coast 7-day lake on, port vs base) not run (README: before install only).
* Ice, snow, phase-change and error-flag paths are compiled and statically checked but not exercised by this summer case.
* No 2.5 km / 1 km lake arm.

## Files

`SPEC.md`, `LK_port.patch`, `RESULT.md`, `codex/` (prompts, run logs, last messages, NOTES.md), `tools/` (compile_lake.sh,
check_minfo.py, check_malloc.sh, check_sass.py, scan_byref.py, stmt_check.py), `logs/` (build, minfo, malloc, scans, stmt_check),
`arms/`, `gates/<job>/`, `runs/<job>/`, `analysis/`, `bin/`, `tree/`.
