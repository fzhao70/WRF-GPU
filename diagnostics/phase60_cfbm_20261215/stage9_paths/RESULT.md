# Phase 60 stage 9: untested code paths of the CFBM (ifire = 1) device port

2026-12-16. Worktree `phase60_wt`, branch phase60_cfbm, commit bd49fae61. Binary for every run:
`stage8_final/build_on/bin/wrf.exe` (sha256 670c59bbd85b6749..., not rebuilt). No source file was edited, nothing
committed. Paths are relative to this folder unless absolute. Develop queue, A100, job name p60_path.

## Files
- `run_path.pbs`: copy of `stage8_final/run_fin.pbs` (same launcher, environment, selector export, rsl checks). Changes:
  one binary; a CASE field (`hill`, `sr2`, `sr10`, `rain`); expected stops classified as STOP with the message
  (`stopmsg.txt`) and per-rank step counts (`steps.txt`); `mem.csv` sampled every 20 s (process GPU memory, host VmRSS,
  and, from job 8566282 on, the whole-GPU `memory.used`); for `rain` the WRF `*.TBL` files of the worktree `run/` are linked.
  Spec `NAME:CASE:CFG:NGPU:RUNSEC[:SEL]`; SEL as stage 8 (HOST, LS, PHYS, COUPLING, HALO).
- `cfg.sh` (copy of stage 8) + `cfg9.sh` (new tokens: `set_KEY-VALUE`, `tset_KEY-VALUE`, `hist_N`, `perim`, `per`, `perx`,
  `edgee`, `edgew`, `ignout`, `dt25`, `dtbad`, `tilesmis`, `dy40`, `forcsr10`, `thmp`).
- `inputs/` (SHA256SUMS): stage 8 inputs plus
  - `wrfinput_d01_hill_lc_sr2`, `_sr10`, `_forc_sr10`: `make_sr_input.py` (fire subgrid re-sampled to sr = 2 / 10: ZSF bilinear,
    DZDXF/DZDYF centred differences; the sr = 4 round trip reproduces the ideal.exe DZDXF to 3.7e-9);
  - `wrfinput_d01_rain_lc`: phase 47 `case_rain/wrfinput_d01` (42x42x41, dx 2 km, sr 10, warm bubble, Kessler) through the
    stage 1 `make_wrfinput_lc.py`, NFUEL_CAT = 3; `namelist.input_rain` (phase 47 rain physics: mp 1, sfclay 1, slab 1;
    60 min, dt 12 s, &fire reduced to ifire = 1); `namelist.cfbm_rain` (dt 12, fmoist_run, fmoist_freq 0, fmoist_dt 60,
    phase 47 ignition line 1 converted with `lc_proj.py`);
  - `wrfinput_d01_hill_lc_dy40` (DY attribute 40); `wrfinput_d01_hill_lc_thm1ulp` (THM + 1 ULP at all 520200 points).
- `opt_cmp.py` (stage 7 tool; fire-cell size now dx/sr_x from the run's namelist), `cmp_gate.py` (stage 5), `rain_wet.py`
  (wetting-branch check), `long_ts.py` (step-time blocks, memory, area/heat series). Outputs in `cmp/`.
- `unit_tests/` (test 8, run by a sub-agent; its own `RESULT.md`).
- `jobs.txt`: job ids.

## Results
D = all device, D2 = device repeat, M = mixed reference (WRF_CFBM_HOST_LS + _PHYS), H = all host, HC = only coupling on
the host, L = only the level set on the host. Area / heat = max relative difference of burned area / total fire heat flux
over all frames; cells = burning cells (lfn < 0), equal in every frame unless stated. "Repeat identical" = md5 of every
wrfout and fire_output file equal. No NaN in any output of any run (opt_cmp NaN scan).

| # | Test (options) | Run dirs `runs/JOB/` | Reference | Result | Key numbers |
|---|---|---|---|---|---|
| 1 | Perimeter ignition, `fire_is_real_perim=.true.` (one ignition record, 120 s, aligned) | 8565895/perimD, perimH | H | **upstream: not supported when coupled**; device = host | both stop at initialisation with `STOP:Not ready to initialize from fire perimeter inside WRF` (no step run). No input can reach it (code below) |
| 2 | Fuel moisture with rain: rain case (Kessler, sfclay, slab, sr 10, dt 12 s, fmoist_dt 60), 60 min | 8565963/rainD, rainD2, rainM, rainH; 8565965/rainD4 | M and H | **PASS** | wetting branch taken: fmc_g max 0.1444 -> 0.819 where it rains, rising in 121-19132 wet cells per frame, never falling in a wet cell except 2-6 (`cmp/rain_wet_rainD.txt`); D vs M: atmosphere bit identical to 120 s; fmc_g 797 pts <= 59 ULP before rain, cells 57/57 equal in every frame, area <= 3.3e-6, heat <= 3.3e-5; D vs H the same (3.3e-6 / 2.1e-5); H vs M (host vs host) 3.9e-6 / 2.6e-5 with the same single-cell fmc_g jump (1.2e-2 at 3600 s); repeat identical; 1 GPU = 4 GPUs every variable |
| 3a | hinterp_opt=1 (strong, 300 s) | 8565898/nnD, nnD2 | stage 7 nnD (8557304) | **PASS** | 11/11 files byte identical to stage 7; repeat identical |
| 3b | fire_lsm_zcoupling=.true., ref 50 m | 8565898/zcD, zcD2 | stage 7 zcD (8557645) | **PASS** | 11/11 byte identical; repeat identical |
| 3c | emis_opt=1 | 8565898/e1D, e1D2 | stage 7 e1D (8557318) | **PASS** | 11/11 byte identical; repeat identical |
| 3d | fire_atm_feedback=0 | 8565898/nfD, nfD2 | stage 7 nfD | **PASS** | 11/11 byte identical; repeat identical |
| 3e | tracer_opt=0 | 8565898/tr0D, tr0D2 | stage 7 tr0D | **PASS** | 11/11 byte identical; repeat identical (stage 7 had no repeat) |
| 4a | periodic_x = periodic_y (strong, 300 s), 1 GPU | 8565899/perD, perD2, perM, perH | M and H | **PASS** | D vs H: cells equal, area <= 8.9e-8, heat <= 9.3e-7; D vs M 5.2e-8 / 2.5e-6; repeat identical |
| 4b | periodic_x only (mixed), 1 GPU | 8565899/perxD, perxM | M | **PASS** | area <= 8.7e-8, heat <= 1.3e-6 |
| 4c | periodic, 4 GPUs: 2x2, 1x4, 4x1, and periodic_x 1x4 | 8565900/perD4, perD4b, perD14, perxD4, perH4; 8566265/perD41, perD14o, perD14hh, perpxD14, perH14, poff1/14/41; 8566528 (4x1 attribution) | 1 GPU | **2x2 PASS; 1x4 and 4x1 differ: WRF property, not CFBM (F3)** | 2x2 = 1 GPU every variable (device and host); perxD 1x4 = 1 GPU; host halos = device halos (perD14hh = perD14 bytes); periodic 1x4 differs from 1 GPU **with the fire off** (poff14) and on the host CFBM path (perH14); periodic 4x1: only the tracer fire_smoke at ~1e-32, host path the same (perH41); see F3 |
| 4d | boundary guard, fire driven into the east guard band (ignition x = 4950 m), open and periodic, 1 and 4 GPUs | 8565899/edgeeD, edgeeD2, edgeeM, edgeePD, edgeePM; 8565900/edgeeD4, edgeeH4, edgeePD4 | M, H4 | **PASS** | every run stops with `STOP:Fire too close to domain boundary.` after 389 completed steps (open) / 411 (periodic), device = mixed = host; on 4 GPUs rank 1 (east patch) stops; D1 = D4 every variable; D vs H4 area <= 1.5e-7, heat <= 3.1e-6 (D vs M 4.8e-6 / 8.2e-5: M is the farther reference here) |
| 4e | ignition inside the west guard band (x = 60 m) | 8565896/edgewD, edgewM | M | **PASS** | both stop after 29 steps (ignition at 10 s + one step) with the same message |
| 5 | long run: strong fire 60 min (7200 steps), 1 GPU | 8565901/longD, longD2, longM; 8566282/longDm; 8566294/longMp, longDp (THM + 1 ULP) | M, and the 1-ULP envelopes M vs Mp, D vs Dp | **PASS** | no NaN; 3 device runs byte identical; burned area monotone 0.163 -> 7.30 km2 (46792 cells, guard band not reached), heat 1.7-12.1 GW; drift D vs M: area <= 2.9e-5, heat <= 9.1e-2 (instantaneous, late fire 1.8 GW), cells first differ at 1200 s (max 6 of 46k); host envelope M vs Mp: 1.7e-5 / 5.9e-2, first at 1320 s, max 7; device envelope D vs Dp: 5.2e-5 / 8.6e-2, first at 1200 s, max 5; U / THM maxabs at 60 min D-M 0.36 m/s / 0.25 K, M-Mp 0.42 / 0.30. Step time steady (median 0.0345 s every 600-step block, mean 0.0372-0.0378 except one block 0.0415 with one 1.78 s step); host RSS 746 -> 754 MB; whole-GPU memory.used 1301 MiB constant (20-261 s, longDm) |
| 6a | sr = 10 (hill, fire grid 1030x1030, 5 m), strong 300 s | 8565903/sr10D, sr10D2, sr10M | M | **PASS** | cells 37895/37895, area <= 6.0e-7, heat <= 9.3e-7; repeat identical; 0.046 s/step (sr 4: 0.040) |
| 6b | sr = 10 fire-to-atmosphere sums isolated: `wind_vinterp_opt=1` with constant U10/V10 (fire grid independent of the atmosphere), output every 2 s, 30 s | 8565903/sr10wD, sr10wHC, sr10wH | HC | **PASS (rounding only)** | every fire_output frame byte identical D vs HC (fgrnhfx, fuel fraction, smoke identical); GRNHFX differs at 2-27 of 10404 cells, <= 5 ULP, rel <= 3.3e-7; GRNQFX <= 5 ULP, GRNSMK <= 5 ULP: the host's vector reassociation of the subcell sum (stage 3_6 analysis); RTHFRTEN/RQVFRTEN <= 6 ULP at the first burning step (expf/FMA, as at sr 4) |
| 6c | sr = 10 on the rain case, same isolation (1 burning cell) | 8565963/rainw10D, rainw10HC | HC | PASS | GRNHFX byte identical (one cell, one subcell term); RTHFRTEN <= 2 ULP |
| 6d | sr = 2 (fire grid 206x206, 25 m), strong 300 s | 8565902/sr2D, sr2D2, sr2M, sr2H | M and H | **PASS** | D vs H cells 1217/1217, area <= 6.6e-7, heat <= 4.3e-6; D vs M 6.8e-7 / 2.6e-6; H vs M 2.3e-7 / 6.1e-6; repeat identical |
| 6e | WRF dt = CFBM dt = 0.25 s (1200 steps / 300 s) | 8565902/dt25D, dt25D2, dt25M | M | **PASS** | cells 5644/5644, area <= 1.6e-6, heat <= 2.2e-6; repeat identical |
| 7 | error paths (each device and host, 1 GPU) | 8565895/e_*D, e_*H; 8565896/edgew*; 8565964/dy40fsD, dy40fsL | H (L for FSM) | **PASS (14/14 + 2)** | identical message, both stop inside step 1 (no completed step) unless stated: hinterp_opt=3, emis_opt=2, fuel_opt=2, ros_opt=1, fmc_opt=5, tile_strategy=9, fast_dist_reinit_opt=2, fire_num_ignitions=0, fuelmc_g=-0.1, ignition radius 0, restart_interval=10, CFBM dt 0.4 (`CFBM dt should match WRF dt`), WRF numtiles 2 vs CFBM 1 (`num_tiles in WRF and CFBM should match`), wind_vinterp_opt=2 (`The vertical wind interpolation option does not exist in CFBM`); dx/=dy (dy 40) + fast_dist_reinit_opt=1: both stop after 99 completed steps (first FSM call) with `This eikonal sover only works for homogenous grids (dx = dy)` |
| 7b | states upstream does not stop on | 8565896/ignoutD, ignoutM; 8565964/dy40D, dy40M; 8565896/upr5D | M; stage 8 sD1 | PASS (upstream property) | ignition line outside the domain: no fire, no message, D = M byte identical; dx/=dy without FSM runs (D vs M area <= 8.6e-7, heat <= 3.4e-6); fire_upwinding_reinit=5 is not validated and takes `case default` (= 4): upr5D byte identical to sD1 (11/11 common files) |
| 8 | upstream unit/regression tests (sub-agent, `unit_tests/RESULT.md`) | `unit_tests/` (PBS 8566010, 8566255) | upstream base 1b5cd3c75 | **finding F1 (port), F2 (port build plumbing)** | GNU 12.2 Strict: port 90/90 serial, 95/95 MPI, github-pr baseline PASS, output byte identical to base (42/42 files); NVHPC 25.9 host-only `-fast -O3`: port 88/90 serial, 91/95 MPI (6 terrain cases stop with `FMC requires valid atmospheric forcing (device check)`), base 90/90 serial; base MPI does not compile with nvfortran (no mpi_f08) |

## Test 1: how a perimeter reaches CFBM (code)
- Coupled initialisation: `dyn_em/start_em.F:2312-2320` calls `Init_fire_state_within_wrf` with nfuel_cat, zsf, dzdxf, dzdyf only
  (`LFN_HIST` is registered as an input field, `Registry/registry.fire:29`, but only in package `fire_sfire` = ifire 2, line 16; package `cfbm`, line 14, does not contain it, and start_em.F does not pass it); `initialize_mod.F90:190` -> `state%Initialization`
  -> `Init_domain` with `INIT_MODE_WRF`. There (`state/state_mod.F90:688-693`) the WRF branch reads
  `if (config_flags%fire_is_real_perim) call Stop_simulation ('Not ready to initialize from fire perimeter inside WRF')`
  (the assignment `this%lfn_hist = lfn_hist` is commented out). Only `INIT_MODE_GEOGRID` (standalone driver,
  `geogrid%lfn_init`) installs a perimeter (`state_mod.F90:678-683`, `Init_fire_perimeter`); `INIT_MODE_IDEAL` also stops.
- A restart does not open it: `Read_restart` (which would read `lfn_hist` and `fire_perimeter_ignited` from the fire restart file,
  `state_restart_submod.F90:434-470`) runs after `Initialization` (`initialize_mod.F90:201`), so the stop comes first.
- So no input file or field can reach the perimeter path in a coupled run; the device-side handling
  (`fire_model_mod.F90:241-265`: `!$acc wait(1)` when `fire_is_real_perim`, then the host `Ignite_fire_perimeter` writing lfn and
  tign_g, managed memory) is unreachable in WRF and was not executed. The upstream standalone regression case "Delayed observed
  perimeter" (`tests/regression/cases.yaml:166`) is not in the `pr` suite that test 8 ran.

## Test 4: CFBM halos on a periodic WRF domain (code) and what the host model does at the edge
- CFBM's `cart_comm` is `grid%communicator` (`start_em.F:2320`, `state_mod.F90:589`), which is
  `local_communicator_store(id)` (`frame/module_domain.F:981`), created in `external/RSL_LITE/module_dm.F:1810-1812` with
  `isperiodic = .false.`. WRF's periodic communicator (`module_dm.F:192-198`, periods true) is a different handle and is not given
  to CFBM. Both halo implementations take neighbours from `MPI_Cart_shift` (`share/mpi_mod.F90:407-408`,
  `share/mpi_dev_mod.F90:204-205`): at the domain edge the neighbour is `MPI_PROC_NULL` and nothing is exchanged, on a periodic
  domain as on an open one. **The fire grid does not wrap.** The atmosphere -> fire interpolation also clamps to the domain
  (`share/interp_mod.F90:34-46`, indices limited to ids..ide), so periodic atmosphere halos are never read.
- At the edge the host model extrapolates lfn/tign_g into the ghost rows (`Extrapol_var_at_bdys`, `level_set_mod.F90:2223`),
  uses first-order ENO within `BDY_ENO1 = 10` cells of the boundary, and stops the run when any lfn_out < 0 lies within
  `BOUNDARY_GUARD = 8` fire cells of the fire-domain edge (`Stop_if_close_to_bdy`, `level_set_mod.F90:2192-2221`; on the north and
  east sides the fire domain includes the 4 fire cells beyond the atmosphere domain, `ifde = e_we*sr_x`). The device copy
  (`Stop_if_close_to_bdy_d`, 2473-2505) counts the same cells in one kernel, waits, and calls the same stop: confirmed by test 4d/4e.

## Findings
### Port defects
**F1 (port, latent in WRF-GPU; real in any build without OpenACC): the `_d` copies run on the CPU when the code is compiled
without OpenACC, and nvfortran -O2 miscompiles one of them.**
- The selectors default to the device path regardless of whether OpenACC is enabled (`Cfbm_ls_on_device`,
  `level_set_mod.F90:2313-2344`; `Cfbm_phys_on_device`, `fire_physics_mod.F90:141`; `Cfbm_coupling_on_device`, `wrf_mod.F90:409`;
  `Cfbm_halo_on_device`, `mpi_dev_mod.F90:49`). In a host-only build (the CMake standalone CFBM, or a CPU WRF build with
  `-DWRF_CFBM`) the `_d` routines therefore run on the CPU.
- In that case `Count_bad_forcing_d` (`physics/fmc_wrffire_mod.F90:694-726`) returns a wrong count: nvfortran 25.9 host `-O2`
  and `-fast -O3` inline `Forcing_is_bad_d` and its bit-pattern sign tests (`Fmc_is_nonpositive_d`: `ix = transfer (x, ix);
  return_value = (ix <= 0_INT32)`, line ~803; `Fmc_is_negative_d`, line ~784) and flag every cell. Standalone reproducer
  (verbatim copy, 72x72 valid forcing, `unit_tests/debug/repro/repro2.F90`, `unit_tests/logs/repro2_count_bad_forcing_d.txt`):
  count 1296 / 2592 (expected 0 / 0) at `-O2` and `-fast -O3`; 0 at `-O0`, `-O1`, `-O2 -Mnoinline`, gfortran `-O2`. Effect: the
  upstream terrain regression cases (fmoist_run) stop at the first moisture update with
  `STOP:FMC requires valid atmospheric forcing (device check)` (6 of 95 tests, `unit_tests/RESULT.md` section 4).
- WRF-GPU is not affected: the same reproducer built with WRF's flags (`-O2 -tp=zen3 -acc=gpu -gpu=cc80,lineinfo[,mem:managed]`)
  counts 0 on an A100 (PBS 8566255, `unit_tests/logs/repro_acc_gpu.out`), and every fmoist_run device run here and in stage 7
  completed (rainD: 60 min with rain).
- Also from the same cause: NVHPC host-only builds of the port are not byte identical to upstream in the circle/fuels cases
  (first difference at step 2; byte identical at `-O0` and with `WRF_CFBM_HOST=1`): the optimiser orders the `_d` copies
  differently from the original routines.
- Proposed fix (two parts): (a) make every selector return .false. when the file is compiled without OpenACC, e.g. at the top of
  each `Cfbm_*_on_device`: `#ifndef _OPENACC` / `return_value = .false.; return` / `#endif` (the files are .F90, preprocessed),
  so host-only builds execute the original upstream routines; (b) make the helper robust for any host execution: write the three
  tests without `transfer` (`.not. ieee_is_finite (x)`, `x <= 0.0`, `x < 0.0`, as the host `Validate_forcing`), or keep the bit
  tests but compile `fmc_wrffire_mod.F90` with `-Mnoinline` on the host side. (b) changes device semantics only for subnormal
  inputs (the reason for the bit tests is device flush-to-zero, `fmc_wrffire_mod.F90:697-699`); re-gate with the reproducer
  (host and GPU) and the stage 7 2b/2e runs.

**F2 (port, build plumbing outside WRF): standalone CMake build of the port.** `phys/fire_behavior/CMakeLists.txt` does not list
the new `share/mpi_dev_mod.F90`, so the standalone MPI build fails (`Unable to open MODULE file mpi_dev_mod.mod`,
`unit_tests/logs/build_nv_mpi_port_asis.log`). Fix: add `share/mpi_dev_mod.F90` to `_share_files`. After the `mpi_f08` -> `mpi`
change gfortran >= 10 needs `-fallow-argument-mismatch` for `share/mpi_mod.F90` (WRF's GNU configure already passes it). The WRF
build is unaffected (`phys/Makefile` lists mpi_dev_mod.o).

No defect was found in the device path that WRF-GPU executes.

### Upstream properties and WRF properties (not port defects)
**F3 (WRF, both CFBM paths): periodic domains with a 1x4 decomposition are not decomposition invariant.** With
`periodic_x = periodic_y = .true.` and `nproc_x = 1, nproc_y = 4`, the run differs from 1 GPU **with the fire off**
(poff14 vs poff1: U, V, W, PH, T, THM, MU, P, P_HYD, QVAPOR at 300 s, U <= 1470 ULP, maxabs 3.5e-4 m/s; `cmp/gate_poff1_vs_poff14.txt`).
With the fire (perD14o vs perDo, 5-s output) the atmosphere differs first at 150 s while RTHFRTEN, RQVFRTEN, GRNHFX and
every fire-grid field except vf (interpolated from the already different atmosphere) are still bit identical at that frame (`cmp/gate_perDo_vs_perD14o.txt`), and the host CFBM path shows the
same (perH14 vs perH from 120 s). CFBM's halo choice does not matter (perD14hh = perD14 byte identical). periodic_x alone with 1x4
(perpxD14) and 2x2 periodic are bit identical to 1 GPU; fire-off 4x1 periodic is identical. So the source is WRF's periodic-y
handling with one rank in x, outside CFBM; whether the CPU WRF build shares it was not tested.
F3b (4x1 periodic, fire on): perD41 vs perD: fire grid and all atmosphere fields bit identical, only fire_smoke and AOD5502D_SMOKE
differ at 300 s (193 points at i 47-65, all j, k 1-7, values ~1e-29, maxabs 4.4e-32). The host CFBM path shows the same
kind of difference (perH41 vs perH: only fire_smoke and AOD5502D_SMOKE at 300 s, 97 points, maxabs 3.4e-36; job 8566528);
device repeat perD41b and host halos perD41hh are byte identical to perD41. So it is decomposition dependence of the tiny
far-field smoke tracer values on a periodic 4x1 domain, on both CFBM paths (open 4x1 was bit identical in stage 8), not the device port.

**F4 (upstream, fuel moisture): single-cell wetting-threshold flips.** In the rain case one cell's fmc_g differs by 8.7e-3
(rel 1.2e-2) at 3360-3600 s between D and M and equally between H and M (host vs host): the cell's rain intensity over the
moisture step is ~0.03 mm/h against `rain_threshold = 0.05` (`fmc_wrffire_mod.F90:77`), and ULP-level differences of the
convective rain (RAINNC maxabs 6.4e-4 mm, 507 cells) switch it between the drying and wetting branches.

**F5 (upstream): negative fire heat flux at a newly ignited cell.** Rain case with wind_vinterp_opt=1, dt 12 s: one cell has
fuel_frac 0.9999862 at 72 s and 1.0 at 84 s, i.e. fuel_frac_burnt_dt = -1.38e-5 and fgrnhfx = -11.8 W m-2 (Print_summary:
latent heat output -0.477E+05 W). Identical in all-host H, L, P, M and D (8566279/rainw10*): the fuel-left estimate of
`Calc_fuel_left` is not monotone in time for a cell whose corner lfn/tign change between steps. Possible upstream fix: clamp
fuel_frac to its previous value (fuel_frac_burnt_dt >= 0).

**F6 (upstream): ignition outside the domain is silent** (no fire, no message); `fire_upwinding_reinit` is not validated
(values outside 1-4 take the `case default` = 4 branch); dx /= dy is accepted except by the fast-sweeping reinitialisation.

**F7 (expected numerics, as stages 7/8):** after heat release, device vs reference differences grow from ULPs with the plume;
over 60 min they stay inside the 1-ULP-THM envelope of the host path itself (test 5). Instantaneous heat differences reach
1e-2 to 9e-2 late in the long run (small 1.8 GW late fire, front cells moving between steps) in M vs Mp as well; burned area
stays <= 5e-5.

## Not run, and why
- Perimeter ignition in a coupled run: upstream stops at initialisation (test 1); the device-side perimeter code is unreachable.
  The standalone perimeter regression case was not part of the suites run in test 8.
- An all-host (H) reference for the 60-min run (6 h at 3 s/step): replaced by the mixed reference plus the 1-ULP envelopes.
- 4-GPU runs for sr 2 / sr 10 / dt 0.25 (1 GPU only).
- CPU (non-GPU) WRF build, to decide whether F3 is upstream WRF or the WRF-GPU port.
- Upstream `restart`, `full`, OpenMP and NUOPC/ESMX test suites; a real-data (WPS) case (no fuel data on disk).
- More than one node.

## Jobs
See `jobs.txt`: 8565895 (J1a errors, perimeter), 8565896 (J1b edge/ignout/upr5), 8565897 (rain, failed: missing LANDUSE.TBL,
rerun as 8565963), 8565898 (options), 8565899 (periodic/edge 1 GPU), 8565900 (periodic/edge 4 GPU; its rainD4 failed for the same
table reason, rerun as 8565965), 8565901 (long), 8565902 (sr 2, dt), 8565903 (sr 10), 8565963 (rain), 8565964 (dy 40 rerun;
the first dy40 runs stopped on WRF's dt/dy check, fixed by reasonable_time_step_ratio 13), 8565965 (rainD4), 8566265 (periodic
1x4 bisection), 8566279 (rain w10 heat bisection), 8566282 (long run with GPU memory), 8566294 (1-ULP envelopes),
8566528 (4x1 attribution); sub-agent jobs 8566010, 8566255 (unit tests).
