# Phase 60 stage 7: option coverage of the CFBM device path

2026-12-16. Binary for every run: `stage5_integration/gates/build_fix/bin/wrf.exe` (sha256 58833914c5300395..., not rebuilt).
1 A100 (develop queue), 1 MPI rank, job name p60_opt. No source file was edited. Paths relative to this folder.

## Files
- `run_opt.pbs`: copy of `stage5_integration/gates/run_gates.pbs` (same launcher, environment, selector export, rsl checks);
  specs `NAME:CFG:RUNSEC[:SEL[:EXTRA]]`, CFG = '+'-joined tokens of `cfg.sh` (namelist.cfbm / namelist.input edits and
  wrfinput choice), SEL = HOST | LS | PHYS | COUPLING, EXTRA OUT1 = fire_output every 1 s. Every run records
  `selectors.txt` (the `CFBM: ... runs on` lines): every run printed the requested path for all three groups.
- `cfg.sh`: the configurations (below). `patch_forcing.py`, `patch_tsk.py`: wrfinput variants in `inputs/`.
- `opt_cmp.py REF DEV`: per frame (wrfout and fire_output) ndiff/maxULP/maxrel/maxabs of selected variables, number of
  differing variables, burning cells (lfn<0), burned area, total heat flux with relative differences, NaN scan of every
  float variable, scan of all rsl files for nan/fatal/stop/abort/error lines, VERDICT. Same ULP definition as
  `gates/cmp_gate.py` (reproduces its H-vs-Df numbers). Outputs in `cmp/<REF>_vs_<DEV>.txt`; `cmp/summary.txt` (`summ.py`).
- `rep_check.sh`: repeat identity = md5 of every wrfout and fire_output file (`cmp/repeats.txt`).
- `first_order.py` (1 s output, first burning seconds), `ffrac.py`, `rsl_heat.py` (per-step heat output from Print_summary).

## Case and reference
- Base case = stage 1 `lc` (Lambert hill, dt 0.5 s, 600 s = 1200 steps, history and fire_output every 60 s).
- **`strong`** (test 1, and the base of every other test so that the options act on a large, spreading fire):
  `fuelmc_g=0.05`, `fire_wind_height=6.1`, two ignition lines: 3 km at x=1500 m (y 1000-4000 m) from 10 to 40 s and
  2 km at x=2500 m (y 1500-3500 m) from 60 to 80 s, `fire_ignition_ros=1.0`, radius 25 m (lat/lon from stage 1
  `lc_proj.py`). Result (sD): 1045 burning cells at 60 s, 5639 at 300 s, **10634 at 600 s**, 1.66 km2 burned, total heat
  flux 7-10 GW, front-advance lower bound 0.29-0.6 m/s (stage 1 default case: 332 cells, 0.34 GW).
  The calibration alternative `strongw1` (wind height 1 m) reached only 4365 cells and was not used.
- Reference for options that do not touch the coupling: **mixed M = WRF_CFBM_HOST_LS=1 + WRF_CFBM_HOST_PHYS=1**
  (level set + physics + fuel moisture on the host, coupling on the device). For wind_vinterp_opt, hinterp_opt,
  fire_lsm_zcoupling: all-host H (WRF_CFBM_HOST=1).
- Mixed reference consistency (default stage-1 case, 420 s, `runs/8557234/mixD`, `cmp_H_vs_mixD.txt`): vs the stage-5 all-host
  H (8556840) wrfout bit identical at 0-240 s; fire_output before heat release differs only in uf/vf (<= 2 ULP, the
  same 275/386, 129/124, 124/128, 180/214 points as gate Df vs H) and lfn is bit identical at 180/240 s (Df vs H had
  2/8 ULP there from the device level set); after heat release the same growth as Df vs H (burned area 2.8e-9/5.6e-8/
  1.9e-7, heat 2.7e-7/1.3e-6/5.0e-6 at 300/360/420 s). mixD wrfout md5 set = hLSf (952ae0ecf0e9). **Mixed reference is
  consistent: it differs from all-host only through the coupling's wind ULPs.** On the strong case the same holds for
  sH vs sM (table in test 1).

## Results (one row per test; D = all device, D2 = device repeat, M = mixed, H = all host, L = WRF_CFBM_HOST_LS only)
Columns: burning cells REF/DEV at the last frame (equal in every frame unless stated), max relative difference of burned
area and of total heat flux over all frames, repeat = D vs D2 md5 of every output file.

| # | Test (options on top of `strong` unless stated) | Run dirs (runs/JOB/) | Ref | Result | Key numbers |
|---|---|---|---|---|---|
| 0 | mixed reference check, default case 420 s | 8557234/mixD vs gates H, Df | H | PASS | see above |
| 1 | strong fire, 600 s, 1200 steps | 8557234/sD, 8557315/sD2, sM, 8557303/sH | H and M | PASS | cells 10634/10634; D vs H area <= 8.2e-7, heat <= 6.7e-6; D vs M 1.1e-6 / 6.9e-6; H vs M 5.9e-7 / 7.6e-6; repeat identical (21 files); no NaN |
| 2a | fmoist_run, fmoist_freq=120, patched constant T2/Q2/PSFC (`forc`) | 8557234/fmD, 8557315/fmD2, fmM | M | PASS (moisture changes only at the first call: upstream, see F2) | fmc_g 53663 pts <= 100 ULP (6.8e-6) constant in time; cells 11295/11295; area 4.5e-6; repeat identical |
| 2b | fmoist_run freq=120 + sf_sfclay_physics=1 + warm skin TSK 308-312 K (`sfc+tsk`): fmc_g changes every update | 8557395/fmtD, fmtD2, fmtM | M | PASS | fmc_g changes in 2663 -> 169744 cells per update; device vs host <= 91 ULP (6.6e-6), not growing over 10 updates; cells 1624/1624; area 1.8e-11, heat 1e-8; repeat identical |
| 2c | as 2b with fmoist_freq=0, fmoist_dt=60 | 8557395/fmtdtD, fmtdtM | M | PASS | fmc_g <= 89 ULP; heat 1.6e-8 |
| 2d | fmoist + sfclay without warm skin (fmoist_freq=120 and fmoist_dt=60) | 8557316/fmsD, fmsD2, fmsM, fmdtD, fmdtM | M | PASS | fmc_g <= 110 ULP; repeat identical |
| 2e | fmoist_run with the unpatched input (T2=PSFC=0): error path | 8557695/fm0D, fm0M | M | PASS | both stop at step 1 with `FMC requires positive temperature and pressure ...` (device path: Count_bad_forcing_d -> host rerun -> stop) |
| 3a | wind_vinterp_opt=1 (10 m winds + WAF), patched U10/V10 | 8557234/w10D, 8557645/w10D2, 8557315/w10H | H | PASS | **uf, vf bit identical in all 10 frames**; cells 3981/3981; area 4.3e-9, heat 4.5e-8; repeat identical |
| 3b | hinterp_opt=1 (nearest), 3-D winds, 300 s | 8557304/nnD, nnD2, nnH | H | PASS | cells 5656/5656; area 5.6e-7, heat 2.5e-6; uf 966 ULP at 60 s (same as bilinear sH vs sD: 950); repeat identical. The index clamp in `Interp_horizontal_nearest` is correct in this tree (interp_mod.F90:44-45, also at base 1b5cd3c75): no typo to report |
| 3c | hinterp_opt=1 + wind_vinterp_opt=1, 300 s | 8557304/nnw10D, 8557645/nnw10D2, 8557304/nnw10H | H | PASS | uf, vf bit identical; area 4.7e-9, heat 5.2e-8; repeat identical |
| 3d | fire_lsm_zcoupling=.true. (ref 50 m), 300 s (not in the list; ported, never run) | 8557645/zcD, zcD2, zcH | H | PASS | cells 5665/5665; area <= 1.3e-6; heat <= 3.9e-6 except a single-frame spike 4.3e-3 at 300 s (F4: fuel_frac differs by 0.036 at 2 front cells); before ignition uf/vf <= 5 ULP; repeat identical; host 2.95 s/step |
| 4 | fire_upwinding 0,1,2,3,4,5,6,7,8,10 (9 = test 1), 300 s each | 8557305/up0-5, 8557306/up6-8,10 | M | PASS (all) | cells equal in every frame for every value; area <= 4.0e-6 (up8), heat <= 1.6e-5 (up8) except single-frame spikes up2/up3 3.7e-3 at 120 s (F4); all repeats identical |
| 4 | fire_upwinding_reinit 1, 2, 3 | 8557306/upr1-2, 8557307/upr3 | M | PASS | area <= 2.1e-6; heat <= 2.6e-6 except upr2 spike 3.2e-3 at 240 s (F4); repeats identical |
| 4 | fire_lsm_reinit=.false. | 8557307/noreinit* | M | PASS | area 1.9e-6, heat 1.2e-5; repeat identical |
| 4 | fire_lsm_reinit_iter=2 | 8557307/rit2* | M | PASS | area 1.3e-6, heat 8.5e-6; repeat identical |
| 4 | fire_lsm_band_ngp=2 / 6 | 8557307/band2*, band6* | M | PASS | band6: area 6.6e-7, heat 5e-6; band2: area 3.2e-7, heat 3.8e-6, **one cell differs in sign at 300 s (5630/5629)**: lfn of that cell 2.9e-3 m from zero (ULP growth, F4) |
| 4 | viscosity variant fire_viscosity=0.6, _bg=0.1, _ngp=3, _band=1.0 (selects the band branches of Calc_tend_ls) | 8557307/visc* | M | PASS | area 2.3e-6, heat 9.4e-5; repeat identical |
| 4 | first order, all 19 level-set variants, fire_output every 1 s, 20 s | 8557456/o*D, o*M (`cmp/first_order_all.txt`) | M | PASS | first lfn difference at 15 s (first ignition step), <= 1 ULP (7 pts); at 20 s (68 cells): lfn <= 4 ULP (23 pts), fire_area <= 1 ULP, fgrnhfx <= 3 ULP, for every variant |
| 4 | fire_upwinding=11 (illegal): error path | 8557695/up11D, up11M | M | device PASS; **host F1** | device: `STOP: Unknown upwinding option in level set : 11`; host: crash `FIO-F-219 ... write past end of record` (rc 127) |
| 5 | emis_opt=1 | 8557318/e1D, e1D2, e1M | M | PASS | emis_smoke sum 3.76e-2 vs 3.47e-2 with emis_opt=0 (option active); area 1.1e-6, heat 3.2e-6; repeat identical |
| 5 | tracer_opt=3 | (case default in namelist.input) | - | covered | smoke tracer and AOD5502D_SMOKE were on in every stage-5 gate and every run here |
| 5 | tracer_opt=0 | 8557318/tr0D, tr0M | M | PASS | area 1.1e-6, heat 3.2e-6 (no D2 run) |
| 5 | fire_atm_feedback=0 | 8557318/nfD, nfD2, nfM | M | PASS | RTHFRTEN = 0 everywhere, GRNHFX still filled (upstream: the factor scales only the tendencies); area 5.5e-9, heat 4.0e-8; repeat identical |
| 6 | num_tiles = numtiles = 4 vs 1 (both device), 300 s | 8557318/t4D, t4D2 vs 8557234/sD | D | PASS | **bit identical** to 1 tile in all 6 wrfout + 5 fire_output frames (common files byte identical); repeat identical. Host tiling also bit identical (t4M vs sM). Cost 0.180 vs 0.114 s/step |
| 7a | fast_dist_reinit_opt=1, freq 100 (6 calls) | 8557318/fsD, fsD2, fsL | L | PASS (see note) | runs without error; FSM active (6071 vs 5639 cells without); fsL vs fsD: cells equal, area 2.8e-7, heat 2.8e-6 = the same pattern as sL vs sD without FSM (area 2.1e-6, heat 1.1e-5 at 300 s); repeat identical. Not bit identical to L: neither is the default case (level set host vs device differ by ULPs after ignition) |
| 7b | check_isolated_neg_lfn=1 (devel_opt=1), progressive ignition | 8557318/isD, isD2, isL | L | upstream F3 | device and host-LS stop identically at 15 s: `Isolated negative LFN cluster (size 2) near (i=120, j=81)` |
| 7c | check_isolated_neg_lfn=1 with instantaneous ignitions (`ign0`) | 8557452/iiD, isiD, isiD2, isiL | L | PASS | runs 600 steps; **device with check = device without check byte identical** (iiD vs isiD); repeat identical; isiL vs isiD: cells equal, area 2.2e-6, heat spike 9.2e-3 at 300 s only (F4) |
| 8 | restart: WRF restart_interval_s=300, restart from 300 s (namelist.cfbm restart_interval=-1, as start_em.F requires) | 8557319/rwD, rrD (device), rwM, rrM (mixed) | uninterrupted | PASS | **restarted run bit identical** to the uninterrupted run in all 5 wrfout and 5 fire_output frames after 300 s, device and mixed; writing the restart does not perturb the run (rwD files = sD files) |

Before ignition (fire_output every 1 s, 1-6 s, job 8557851, `cmp/preignition.txt`), device vs reference, every variable of
every frame: strong case (bilinear, 3-D winds) and hinterp_opt=1: only uf/vf differ, <= 2 ULP (<= 551 points);
fire_lsm_zcoupling: uf/vf <= 5 ULP (<= 7843 points; two more device logf calls, stage 3/6 report); wind_vinterp_opt=1
(bilinear and nearest): bit identical; fuel moisture (2b): only fmc_g, <= 91 ULP from the first call. wrfout at 0 s
bit identical in all six pairs.

No NaN in any output of any run; no nan/fatal/stop/abort/error line in any rsl file except the intended stops (2e, 7b, up11).
Timing (mean s/step, steps 4..end, 1 A100): device 0.110-0.115 for every option except tiles=4 (0.180),
fire_lsm_reinit=.false. (0.094), fire_lsm_reinit_iter=2 (0.128); mixed 0.113-0.147 (tiles=4: 0.188); all-host 2.96 (3-D winds),
2.79 (nearest, 3-D winds), 0.38 (10 m winds).

## Test 1: how device/host differences grow (strong fire, 1200 steps)
Fire grid per frame: lfn ndiff / maxULP / maxrel / maxabs (m); burned area and total heat relative differences.
Atmosphere: U and THM maxabs. Only the 0 s frame precedes ignition (10 s): bit identical in all three pairs.

| t (s) | cells | D vs H lfn | area rel | heat rel | U maxabs (m/s) | THM maxabs (K) | H vs M lfn maxrel | H vs M area / heat |
|---|---|---|---|---|---|---|---|---|
| 60 | 1045 | 11093 / 25856 / 2.4e-3 / 3.7e-4 | 7.8e-9 | 5.4e-7 | 5.5e-4 | 3.9e-5 | 7.9e-4 | 1.2e-8 / 1.2e-6 |
| 120 | 2433 | 57836 / 1.3e5 / 8.2e-3 / 4.9e-4 | 3.1e-7 | 4.8e-9 | 5.6e-4 | 5.2e-5 | 6.0e-4 | 4.3e-8 / 4.5e-7 |
| 180 | 3537 | 74742 / 2.4e5 / 2.8e-2 / 1.7e-2 | 6.1e-7 | 3.3e-7 | 5.9e-4 | 5.9e-4 | 9.4e-3 | 2.2e-7 / 3.7e-7 |
| 300 | 5639 | 85170 / 1.1e5 / 9.1e-3 / 1.2e-3 | 3.8e-7 | 1.2e-6 | 6.2e-4 | 3.6e-4 | 7.9e-3 | 5.9e-7 / 1.5e-7 |
| 420 | 7869 | 95585 / 1.9e5 / 1.8e-2 / 1.8e-1 | 8.6e-8 | 1.2e-7 | 6.8e-4 | 3.6e-4 | 9.0e-3 | 3.5e-7 / 1.6e-6 |
| 540 | 9596 | 1.03e5 / 6.9e5 / 4.8e-2 / 7.2e-3 | 5.9e-7 | 9.6e-7 | 6.8e-4 | 4.4e-4 | 3.9e-2 | 6.2e-8 / 6.0e-6 |
| 600 | 10634 | 1.05e5 / 9.5e5 / 5.8e-2 / 3.4e-3 | 8.2e-7 | 6.7e-6 | 6.0e-4 | 3.3e-4 | 1.2e-1 | 2.1e-7 / 7.6e-6 |

Burning cells are equal in every frame of all three pairs. The number of differing lfn points grows with the burned
region and its stencil (11k -> 105k of 170k), max ULP grows by ~40x over 540 s, but burned area stays at 6-7 digits and
heat flux at 5-6 digits through 1200 steps. Pointwise relative differences of O(1e-2) in lfn, fire_area, fgrnhfx and
near-zero atmospheric fields (W, V, fire_smoke sign flips; U maxrel 0.29 at 600 s at a near-zero value, maxabs
6.0e-4 m/s) are the same in H vs M, where the fire model is the same host code on both sides and the only initial
difference is the <= 2 ULP of the device wind interpolation. The growth is the model's own amplification of ULP-level
input differences in a strongly coupled, turbulent plume (7-10 GW), not a device effect.
Per-step Print_summary heat output (3 printed digits, `cmp/rsl_heat_steps.txt`): 20 of 1200 steps differ in H vs M
(max rel 4.9e-3), 26 in H vs D (6.1e-3), 35 in M vs D (6.1e-3), 0 in D vs D2.

## Findings
**F1 (upstream host defect, not in the device path).** `phys/fire_behavior/physics/level_set_mod.F90`, host `Calc_tend_ls`:
`character (len = :), allocatable :: msg` is never allocated before `write (msg, '(a, i2)') 'Unknown upwinding option in level set : ', fire_upwinding`
in `case default`. With fire_upwinding=11 and the level set on the host the run dies with
`FIO-F-219/formatted write/internal file/attempt to read/write past end of record` (level_set_mod.tmp.f90 line 1279,
rc 127, `runs/8557695/up11M/rsl.error.0000`) instead of the intended Stop_simulation message; the device path
(`Calc_tend_ls_d`, `character(len=128)`) stops correctly (`up11D`). Only reachable with an illegal namelist value.
Proposed fix (host routine, same as the device copy): declare `character (len = 128) :: msg` in `Calc_tend_ls`
(the stage-4 report lists the same latent defect). Other host routines with the same pattern were not searched.

**F2 (upstream property, fuel moisture).** With all physics off (the stage-1 case) T2 = Q2 = PSFC = 0 and fmoist_run stops at
step 1 (`FMC requires positive temperature ...`, both paths, test 2e). With constant forcing (patched T2/Q2/PSFC) fmc_g
changes only at the first call: classes 1-4 are initialised at equilibrium (`fmc_gc_initialization = [2,2,2,2,3]`,
fmc_wrffire_mod.F90:81) and `equi = max(min(fmc_old, emc_d), emc_w)` keeps fmc_old while the forcing stays inside the
drying/wetting band, so every later update returns fmc_old exactly (fmD: fmc_g identical in all frames 60-600 s;
fmsD with sfclay but a small T2 change: also unchanged). The smallest change that makes the model update fmc_g in time:
`sf_sfclay_physics=1` (T2/Q2/PSFC computed each step) plus a warm skin in wrfinput (TSK 308-312 K, `patch_tsk.py`),
which warms the air and lowers the RH during the run (fmtD: fmc_g changes in every cell by 600 s). In that case the
fire dies after 120 s because fmc (0.122-0.133) is above the short-grass moisture of extinction (0.12); the moisture
model itself is exercised.
Device vs host fmc_g: <= 110 ULP (rel <= 8.2e-6) from the first call, not growing. Cause: the saturation vapour
pressure `pws = exp(54.84 - 6763.22/t - 4.21 log t + ... )` cancels terms of magnitude ~50: a 1-ULP change of log(t)
alone changes pws by 77 (median) to 181 ULP over T2 = 296-306 K (numpy float32 check). Expected libm/FMA difference,
not a defect.

**F3 (upstream property).** `check_isolated_neg_lfn=1` stops at the first newly ignited cells of a progressive line ignition
(cluster of 2 cells <= default max_size 6, `Check_isolated_negative_lfn(grid)` called without size arguments at
fire_model_mod.F90:236, level_set_mod.F90:332). Host LS and device stop at the same step with the same message
(7b). With instantaneous ignitions the check runs to the end and does not change the device result (7c).

**F4 (expected numerics, documented because it exceeds the 4-digit policy for single frames).** The instantaneous total
heat flux of one frame can differ by 3e-3 to 9e-3 (up2/up3 at 120 s, upr2 and sL-vs-sD at 240 s, isi and zc at 300 s, fm at 600 s)
while the burned area agrees to 6 digits and the next frame is back at 1e-6. `ffrac.py`/`rsl_heat.py`: either one or a
few front cells whose ignition time differs by about one step (fuel_frac differs by 0.035 at 1-4 cells, gone one frame
later), or one cell whose per-step burn moves to the neighbouring step (fgrnhfx 1.6e5 vs 3.6e5 W/m2 with fuel_frac
equal to 1e-5). The spikes appear as pairs of consecutive steps in the per-step heat output, and they occur equally in
host-vs-host H vs M (16 steps >= 2 printed units, max 4.9e-3), so they come from the fire model's sensitivity at
lfn ~ 0 crossings, not from the port. The default-case gate showed the same effect at smaller size (fire_area 1724 ULP
at 360 s). A gate that compares single-frame heat flux needs a tolerance of ~1e-2, or should compare the cumulative
heat (or the burned area).

No device defect was found.

## Not run / limits
- check_isolated_neg_lfn and fast_dist_reinit were compared against WRF_CFBM_HOST_LS=1 only (as specified); a bit-identity
  comparison is not possible after ignition (the level set itself differs by ULPs host vs device); the checks that can be
  exact were done (check on/off byte identical on the device; repeat identical).
- tracer_opt=0 had no repeat run. Host restart was run only in mixed mode (rrM: host level set + physics + fuel state);
  the all-host restart was not needed because the device restart is bit identical.
- Fuel moisture with rain forcing (wetting branch) not exercised: the case has no microphysics (rainc + rainnc = 0).
- emis_opt=1 PM2.5 tested on the strong case only; fire_is_real_perim (perimeter ignition) not tested.
- More than one GPU was not part of this stage (stage 5 gate M covers 2x2 on the default case).
- 1-s first-order runs cover the first 4-5 s of burning (first burning cell at 16 s, run 20 s).

## Jobs (16)
8557234 (mixD sD sw1D fmD w10D), 8557303 (sH, 3558 s), 8557304 (nn*), 8557305/8557306/8557307 (level-set variants),
8557315 (sD2 sM fmD2 fmM w10H), 8557316 (fms* fmdt* sfcD), 8557318 (emis, nofb, tiles, fsm, iso, tr0), 8557319 (restart),
8557395 (fmt*), 8557452 (ign0/iso, sL), 8557456 (1-s first order), 8557645 (w10D2 nnw10D2 zc*), 8557695 (error paths),
8557851 (pre-ignition, 1-s output).
