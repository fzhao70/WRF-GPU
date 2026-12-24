# Phase 60 stage 8: final verification of the CFBM (ifire = 1) GPU port, clean builds

2026-12-16. Worktree `phase60_wt` (branch phase60_cfbm, base 1b5cd3c75 = tag wrf-gpu-v4.8.1.1). Nothing committed, no
source file edited in this stage. Paths are relative to this folder (`stage8_final/`) unless absolute.

## Files
- `build_cfbm.pbs`, `sync_tree.sh`, `nogit/git`: copies of the stage 0 scripts; only the folder, the job name and
  `ngpus=1` in the select line changed, plus the CFBM object count 29 -> 30 (mpi_dev_mod, stage 5b). The first on-build
  (8557940) was deleted at minute 0 because the old count check would have failed after the 77-minute compile.
- `run_fin.pbs`: merge of `stage5b_halo/run_5b.pbs` and `stage7_options/run_opt.pbs` (same launcher, environment,
  selector export, rsl checks). Specs `NAME:BIN:CFG:NGPU:RUNSEC[:SEL]`; BIN on/off (clean builds here), s0on/s0off;
  SEL adds HALO. Each run writes `selectors.txt` and `patches.txt` (CFBM patch/tile lines of all ranks).
- `cfg.sh`: copy of stage 7 `cfg.sh`, plus tokens `off` (ifire = 0), `out_N` (interval_output), `dec_XxY` (nproc_x/y).
- `inputs/`: copies of the stage 1 wrfinput/namelists, phase 47 namelist.fire/input_sounding, stage 7 wrfinput
  variants, and `inputs/les/` (the release demo inputs); `inputs/SHA256SUMS`.
- `run_les.pbs` (check 3), `cmp_pair.sh` (byte `cmp` of every common output file + `cmp_gate.py --brief`),
  `cmp_gate.py`, `opt_cmp.py` (copies of the stage 5/7 tools), `buildcmp.sh`, `classes.sh`, `fire_where.py`,
  `timing.py`. Comparison outputs `cmp/*.txt`; `buildcmp.txt`; `timing_raw.txt`; `tree_state.txt`; `jobs.txt`.

## Jobs (13)
| Job | What | Node |
|---|---|---|
| 8557940 | build on, deleted at once (object count check, above) | - |
| 8557941 / 8557946 | clean build off / on (develop, 1 GPU held), BUILD OK | deg0020 / deg0018 |
| 8557974 (J1) | check 2: fire off, 4 binaries | deg0066 |
| 8557975 (J2) | check 3: em_les release demo | deg0020 |
| 8557976 (J3) | checks 4, 5, 6, 9 at 1 GPU | deg0020 |
| 8557977 (J4) | checks 5, 6, 8 (H4), 9 at 4 GPUs | deg0039 |
| 8557978 / 79 / 80 (J5a-c) | check 8 selector matrix, 4 GPUs | deg0038 / deg0052 / deg0051 |
| 8557981 (J6) | check 7 at 1 GPU | deg0020 |
| 8557982 (J7) | check 7 at 4 GPUs | deg0052 |
| 8558976 (J8) | fast-sweeping decomposition check (finding F5) | deg0038 |
Run directories: `runs/<job>/<name>`. 4-GPU jobs ran 2 at a time (gpudev per-user GPU limit).

## 1. Clean builds
`sync_tree.sh` copied the worktree (no .git, no diagnostics/) into `build_on/WRF` / `build_off/WRF`; `clean -a`,
`configure` 86/1 (with `WRF_CFBM=1` for on), `compile -j 1 em_real`, then `em_les`. All 19 port files of both build
copies are byte identical to the worktree after the runs (cmp).
| | build_on (WRF_CFBM=1) | build_off |
|---|---|---|
| bin/wrf.exe (em_real) | 670c59bbd85b6749943384f336a6dd4c0b84b15a5169d7c42ec9b423eede80bf | 791b1dde5e5043a130482186ecec94ee20500fedd3a6f5f8431adf1c00d0185b |
| bin/real.exe | b1714c0f32cd232d515e81d02bd0745f54d68be8ee33a04fdfdb31622b8cdfa6 | 41f61c5a504d0cb6b2be7fd4516ab3bb4ac9db1274fea66fb9e4cf0f667e6dac |
| bin_les/wrf.exe | 547e98600d730f0a0c26867525407b5192b065f835f0a8e9fae8d22e3a8c439d | eb12c0e00c222242c00d90dcf3d8a0d74ae248419591d6bcf9cdffc833701a8d |
| bin_les/ideal.exe | a97d700e99a4798a6243053c7274ecc73b84a6a14294a8467671349d21b00cfe | 74318a3a668417908f007d710f71d796bf284ab6a661a7f7906ed350a673e28e |
| em_real compile | 4639 s, rc 0 | 4216 s, rc 0 |
| accelerator regions | **1659** = 1607 + 52 (stage 5: 49; stage 5b: mpi_dev_mod 2, fire_driver 1) | **1607** (= stage 0, = release build) |
| CFBM objects / state_mod symbols | 30 / 557 (wrf, real, ideal) | 0 / 0 |
| compile lines with -DWRF_CFBM | 940 (stage 0: 939; +1 mpi_dev_mod) | 0 |
| NVFORTRAN-W/S/F in compile.log | 0 (build uses -w; the stage 5/5b no -w recompiles of the changed files are the warning check) | 0 |
sm_80 only, Cray MPICH + GTL, ldd clean (job.log). Logs `logs/build_{on,off}.<job>.desched1/`.

### What the tree contains (`tree_state.txt`)
`git status`: 18 modified files, 1 new file (`phys/fire_behavior/share/mpi_dev_mod.F90`, 342 lines), plus
`diagnostics/`. `git diff --stat HEAD`: 18 files, +4228 / -154 (with mpi_dev_mod: +4570 lines).
| File | +/- | Kind |
|---|---|---|
| Makefile, clean, configure, dyn_em/Makefile, frame/Makefile, phys/Makefile | 10, 1/1, 9, 7, 6, 65 | build plumbing |
| dyn_em/module_first_rk_step_part1.F | 119/0 | call site, all inside `#ifdef WRF_CFBM` |
| phys/fire_behavior/io/wrf_mod.F90 | 871/1 | coupling device routines |
| phys/fire_behavior/physics/level_set_mod.F90 | 1642/1 | level-set device routines |
| fire_model_mod 342/123, fire_driver_mod 172/11, fire_physics_mod 162/1, fmc_wrffire_mod 479/0, ros_wrffire_mod 196/1 | | device routines and selectors |
| state/ignition_line_mod.F90 | 132/0 | device ignition |
| share/mpi_mod.F90 11/11, io/namelist_mod.F90 2/2, driver/initialize_mod.F90 2/2 | | mpi_f08 -> mpi |
| share/mpi_dev_mod.F90 (new) | 342 | device halo exchange |

### Changes outside phys/fire_behavior are inert without WRF_CFBM=1
- `module_first_rk_step_part1.F`: `stage5_integration/check_ifdef.py` on the current tree: added 119, removed 0,
  **outside WRF_CFBM 0**.
- Build plumbing (diffs read in full): `configure` appends `-DWRF_CFBM` only when `WRF_CFBM=1`; `Makefile` runs the
  `cfbm` target only if `-DWRF_CFBM` is in ENVCOMPDEFS; `dyn_em/Makefile`, `frame/Makefile` add prerequisites inside
  `ifneq ($(findstring -DWRF_CFBM,$(ENVCOMPDEFS)),)`; `phys/Makefile` adds `CFBM_MODULES`, the `cfbm` target and
  prerequisite lines for CFBM objects only; `clean` removes objects in 5 more directories.
- Generated files (`buildcmp.sh` -> `buildcmp.txt`, tree paths normalised): configure.wrf stage 8 off = stage 0 off
  **identical**; stage 8 on = stage 0 on identical; on vs off differ only in the ENVCOMPDEFS line. Compile command lines
  (every `-c` line of the em_real compile.log): stage 8 off vs stage 0 off 1075 vs 1075, **0 lines differ**;
  sample files module_bl_ysu, module_ra_rrtmg_sw, module_domain_type, module_first_rk_step_part1, solve_em, start_em,
  module_physics_addtendc identical. Stage 8 on vs off: the 30 extra lines are all `fire_behavior/` objects, and the
  cpp lines differ only by the `-DWRF_CFBM` token. Stage 8 on vs stage 0 on: one extra line (mpi_dev_mod).

## 2. Fire-off identity (Lambert hill, ifire = 0, 600 s, 1 GPU, J1) — PASS
off_on (clean on), off_off (clean off), off_s0on, off_s0off (stage 0 pair): all 11 wrfout files byte identical
pairwise, md5 set 51c88fae4864 = stage 1 offlc_on (8556010) / offlc_off (8556460) (`cmp/c2_*.txt`). The 420 s fire-off
runs off1 (J3) = stage 5b off1 (md5 set ec2e919f3ab0); off4 = stage 5b off4 (7e1a1f5f387a).

## 3. Non-fire regression: v4.8.1.1 release demo (J2) — PASS
Demo = `phase57_release_tarball/demo_em_les.pbs`: em_les as shipped (40x40x40, dx 100 m, dt 1 s, periodic), 10 min,
history 5 min, 1 A100 (develop, deg0020; the demo ran on deg0042, also an A100 develop node; same settings, same
environment script and binder). Inputs copied to `inputs/les/`.
- ideal.exe of clean off and on: wrfinput_d01 byte identical to the demo's.
- wrf.exe (bin_les) of clean off and clean on: wrfout byte identical to each other, md5 7a754791460becb9edc2f17fc306527e
  = the demo's tarball-build output and its phase 56 reference output (both on disk, same md5). 0.0123 s/step
  (demo 0.0124 / 0.0126). Run dirs `runs/8557975/{ideal,les}_{off,on}`.

## 4. Host path, clean build: WRF_CFBM_HOST=1 vs host reference H (default case, 420 s, 1 GPU) — PASS
hH (`runs/8557976/hH`) vs gates H (8556840): all 15 files byte identical (`cmp/c4_hH_vs_gatesH.txt`); also = stage 5b hH.
Selector lines: coupling, physics, level set on the host; no halo line (the device exchange is never called).

## 5. Device path vs stage 5b (default case, 420 s) — PASS
| Pair | Result |
|---|---|
| D1 (1 GPU) vs stage 5b Dh (8557364) | 15/15 files byte identical |
| D1 vs D1b (repeat) | byte identical |
| D4 (2x2) vs stage 5b Dh4 (8557365) | 15/15 byte identical |
| D4 vs D4b (repeat) | byte identical |
| D1 vs D4 | every variable of every frame bit identical (files differ only in NTASKS attributes) |

## 6. Device halos under the strong fire (stage 7 `strong`, 600 s, 10634 burning cells) — PASS
Where the fire is (`fire_where.py`, `cmp/fire_where_*.txt`; fire-grid indices): burning box i 118-219, j 78-323 at 600 s.
2x2 patches split at i 204/205 and j 204/205: the burning area crosses j 204/205 from 60 s (4 -> 52 burning cells on
each side) and i 204/205 from 180 s (163 -> 166 / 164; the second ignition line lies on that boundary); all four ranks
burn from 180 s. 1x4 (j splits 104/105, 204/205, 308/309): the fire crosses all three boundaries from 60 s. 4x1 (i
splits 104/105, 204/205, 308/309): crosses 204/205 from 180 s.
| Pair | Result |
|---|---|
| sD1 (clean, 1 GPU) vs stage 7 sD | 21/21 files byte identical |
| sD4 (2x2) vs sD1, and vs stage 7 sD | every variable bit identical (11 wrfout, 10 fire_output) |
| sD14 (1x4), sD41 (4x1) vs sD1 | every variable bit identical |
| sD4hh (WRF_CFBM_HOST_HALO=1, 2x2) vs sD4 | 21/21 byte identical |
| sD4 vs sD4b; sD1 vs sD1b (repeats) | byte identical |
| sH4 (all host, 4 GPU) vs stage 7 sH (all host, 1 GPU) | every variable bit identical |

## 7. Stage 7 subset on the clean build (each vs the stage 7 device run of the same configuration) — PASS
1-GPU runs (J6, J3) are byte identical to stage 7 in every case; 4-GPU runs (J7) are compared with the 1-GPU runs.
| Configuration | 1 GPU vs stage 7 | 4 GPUs (2x2) |
|---|---|---|
| strong, 1200 steps | sD1 = 8557234/sD, 21/21 bytes | sD4 = sD1, all variables |
| fuel moisture 2b (strong+sfc+tsk+fm) | fmtD = 8557395/fmtD, 21/21 bytes | fmtD4 = fmtD, all variables |
| wind_vinterp_opt=1 (strong+forc+w10) | w10D = 8557234/w10D, 21/21 | w10D4 = w10D, all variables |
| fire_upwinding 1 / 10 (300 s) | up1D, up10D = stage 7, 11/11 each | up1D4, up10D4 = 1 GPU, all variables |
| 4 tiles (300 s) | t4D = 8557318/t4D, 11/11; t4D = sD1 (common frames) | **t4D4 (4 tiles x 4 ranks) = sD4 byte identical, = t4D all variables** (device halos with tiles: new) |
| fast_dist_reinit_opt=1, freq 100 (300 s) | fsD = 8557318/fsD, 11/11 | fsD4 **differs** from fsD from 60 s (finding F5: upstream, not the device halos); fsD4hh (host halos) = fsD4 byte identical |
| check_isolated_neg_lfn=1 + instantaneous ignition (300 s) | isiD = 8557452/isiD, 11/11 | isiD4 = isiD, all variables; isiD4hh = isiD4 bytes (new) |
| restart at 300 s | rwD = stage 7 rwD 21/21; rrD = stage 7 rrD 10/10; rrD = sD1 all variables | rwD4 = sD4 21/21 bytes; **rrD4 = sD4 all variables**, = rrD all variables (multi-rank restart: new) |
fire_output every 90 s (o90 runs, used for timing) gives the same wrfout files and the same fire_output at the common
times (180, 360 s; 1 and 4 GPUs).

## 8. Selector matrix (default case, 420 s, 4 GPUs 2x2, clean build) — PASS
All 8 runs completed, every rank printed the expected selection lines (J5 `selectors.txt`). Classes by md5 of every
output file (`classes.sh` -> `cmp/selector_classes.txt`):
| Class | Runs (groups on the host) |
|---|---|
| A | D4, D4b, S_hHALO (HALO) |
| B | H4 (all), S_dHALO (LS+PHYS+COUPLING) |
| C..H (one run each) | S_hLS (LS); S_hPHYS (PHYS); S_hCOUP (COUPLING); S_dLS (PHYS+COUPLING+HALO); S_dPHYS (LS+COUPLING+HALO); S_dCOUP (LS+PHYS+HALO) |
Expected classes: the halo setting never changes a result (data movement only: A); with the level set on the host the
device halo selector is not reached at all (no halo line printed in S_hLS, S_dCOUP, S_dHALO), so S_dHALO is the
all-host run (B). The six remaining runs are the six mixed (LS, PHYS, COUPLING) combinations, each its own class.
Their relations are the known ones: the physics group alone changes only `lfn` at 5-21 points, <= 8 ULP, from 180 s,
and no wrfout value, identically in all four physics-only pairs (D4/S_hPHYS, H4/S_dPHYS, S_hCOUP/S_dLS,
S_hLS/S_dCOUP; `cmp/selector_phys_pairs.txt`, same pattern as stage 5 hPHYSf vs Df). Cross-checks: S_hLS = gates hLSf4
(byte identical) and = hLSf (1 GPU, all variables); S_hPHYS = gates hPHYSf (all variables); S_dCOUP = stage 7 mixD (all
variables); H4 = gates H (all variables) and = stage 1 R3 (byte identical, common frames). No unexpected class.

## 9. Timing (clean build_on; mean s/step after the first 3 steps; 1 GPU all on deg0020 (J3), 4 GPUs all on deg0039 (J4))
| Case | GPUs | fire off | host CFBM | device CFBM | device - off (mean) | device - off (median ordinary step) |
|---|---|---|---|---|---|---|
| default (420 s, 164 cells at 420 s) | 1 | 0.03539 | 2.96394 | 0.04006 (rep 0.03976) | +4.7 ms | +0.97 ms |
| default | 4 | 0.03448 | 0.83187 | 0.03939 (rep 0.03875) | +4.9 ms | +1.59 ms |
| strong (600 s, 10634 cells) | 1 | 0.03573 | 2.96116 (stage 7 sH, 8557303) | 0.04063 (rep 0.04037) | +4.9 ms | +1.16 ms |
| strong | 4 | 0.03438 | 0.82097 | 0.03947 (rep 0.03928) | +5.1 ms | +1.33 ms |
The 1-GPU strong host number is the stage 7 run (fix binary, host path unchanged, 59 min; `sH4` here = sH in every
variable), not rerun. J3 shared deg0020 with J2 and J6 for its first 6 minutes (separate GPUs and cores).
Output step cost (`timing.py`, `timing_raw.txt`; excess over the median ordinary step; o90 runs separate the two outputs):
| | 1 GPU default | 1 GPU strong | 4 GPU default | 4 GPU strong |
|---|---|---|---|---|
| one fire_output step (fire_output only) | 0.353 s | 0.344 s | 0.277 s | 0.367 s |
| one wrfout step, CFBM on (wrfout only) | 0.488 s | 0.486 s | 0.526 s | 0.530 s |
| one wrfout step, fire off | 0.403 s | 0.399 s | 0.442 s | 0.447 s |
At the default output intervals (both 60 s) the output steps add 7.0 / 6.4 ms per step (1 / 4 GPUs) to the mean.
One 4-GPU strong o90 fire_output step coinciding with a history step took 2.4 s (single outlier, not repeated).
Other device costs (4 GPUs): WRF_CFBM_HOST_HALO=1 0.0556 s/step (strong); 4 tiles 0.104 (1 tile 0.039).

## Findings
- **F5 (upstream property, not a port defect): `fast_dist_reinit_opt=1` is decomposition dependent.** fsD4 (2x2) vs
  fsD (1 GPU): first difference at 60 s (first FSM call at step 100), 101 lfn points <= 5 ULP, then ULP growth;
  burning cells equal in all frames, burned area <= 4.5e-7, heat <= 2.9e-6 (`cmp/opt_fsD_vs_fsD4.txt`). Not the device
  halos: fsD4hh (host halos) is byte identical to fsD4. The host level set shows the same: fsL1 vs fsL4
  (WRF_CFBM_HOST_LS=1) 67 points <= 6 ULP at 60 s, area <= 3.7e-7 (`cmp/opt_fsL1_vs_fsL4.txt`); fsL1 = stage 7 fsL
  byte identical; fsD14 (1x4) differs from fsD4 as well. Cause: `Reinit_ls_fsm` (host-only, unchanged) sweeps each patch
  Gauss-Seidel with halo exchanges between sweeps; its own header comment says "It will not give bit for bit results
  but will converge to the right solution" (level_set_mod.F90:1798-1799).
- No device defect was found. Device halos with tiles, multi-rank restart (Gather/Distribute through the mpi_f08 ->
  mpi edits), and the host-only level-set options with device halos all reproduce.
- Earlier findings still stand (stage 7 F1-F4: unallocated `msg` in host `Calc_tend_ls` for an illegal
  fire_upwinding; fuel moisture needs T2/PSFC > 0 and moves only at the first call under constant forcing;
  check_isolated_neg_lfn stops at progressive ignition; single-frame heat-flux spikes of 3e-3 to 9e-3).

## Not run
- fire_is_real_perim (perimeter ignition), periodic WRF domains, fuel-moisture wetting (rain), hinterp_opt=1 and
  fire_lsm_zcoupling on the clean build (their stage 7 runs used the pre-halo binary), emis_opt=1 / tracer_opt=0 /
  fire_atm_feedback=0 on the clean build, real-data (WPS) case: none of these was in the requested subset.
- Selector matrix at 1 GPU (at 1 GPU the halo group has no neighbour to exchange with; run at 4 GPUs instead).
- Host CFBM on the strong case at 1 GPU (stage 7 number used). No nsys profile in this stage.
- More than 4 GPUs / more than one node.
