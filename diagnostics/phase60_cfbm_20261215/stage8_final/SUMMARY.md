# CFBM (WRF ifire = 1) on the GPU: summary (phase 60, 2026-12-16)

**What was ported.** The Community Fire Behavior Model (`phys/fire_behavior/`, upstream NCAR/fire_behavior f456cd5f0)
now builds in the configure/compile OpenACC A100 build of WRF-GPU v4.8.1.1 (it was CMake-only upstream), and its
per-step work runs on the GPU. Worktree `phase60_wt`, branch phase60_cfbm, base 1b5cd3c75; not committed.
18 files modified (+4228/-154) plus the new `share/mpi_dev_mod.F90` (342 lines). Outside `phys/fire_behavior` there are
build-plumbing edits (configure, Makefiles, clean) that do nothing without `WRF_CFBM=1`, and 119 call-site lines in
`dyn_em/module_first_rk_step_part1.F`, all inside `#ifdef WRF_CFBM`.
**Build.** `WRF_CFBM=1 ./configure` (86, 1), then `./compile em_real`. This adds `-DWRF_CFBM` to ENVCOMPDEFS (seen by the
registry and cpp) and builds 30 CFBM objects into libwrflib.a before frame/. Without the variable the build is
unchanged: same configure.wrf, same 1075 compile lines, 1607 GPU regions (with CFBM: 1659).
Cray MPICH's NVHPC build has no `mpi_f08`, so CFBM's `use mpi_f08` became `use mpi` with integer handles (3 files).
**Run.** `ifire = 1` in namelist.input, and a `namelist.cfbm` in the run directory. Requirements: Lambert conformal
projection (map_proj = 1), one fire domain, CFBM `dt` = WRF dt, `num_tiles`/`tile_strategy` equal to WRF's,
`restart_interval = -1` (CFBM restart files follow the WRF restart alarm), `interval_output` a positive multiple of dt.
The fire grid is `e_we*sr_x` by `e_sn*sr_y`. Test case: phase 47 ideal hill with a Lambert-patched wrfinput
(`stage1_case/make_wrfinput_lc.py`, NFUEL_CAT set); with dx 50 m it needs `reasonable_time_step_ratio = 11`.
**Selectors** (environment, read once, one line per rank in rsl.out): the default is everything on the device.
`WRF_CFBM_HOST=1` puts all of CFBM on the host (the original code); `WRF_CFBM_HOST_LS`, `_PHYS`, `_COUPLING`, `_HALO`
put one group on the host.
**On the device:** atmosphere -> fire interpolation (2-D fields, 3-D winds with log profile, 10 m winds + WAF; the
index/weight tables are built once at init), level set (tendency with all upwinding/ENO/WENO options, RK stages,
reinitialisation, boundary extrapolation, ignition times, fuel left, CFL bound), ROS parameters, flame length, fluxes,
smoke emissions, line ignition, fuel moisture model, fire -> atmosphere feedback (`Fire_tendency`, smoke AOD), the 11
halo exchanges per step (device pack/unpack, persistent buffers, GPU-aware MPI), and the Print_summary statistics.
**On the host:** initialisation, fire_output and restart I/O (`Save_state`), `fast_dist_reinit_opt=1`,
`check_isolated_neg_lfn=1`, perimeter ignition (`fire_is_real_perim`), MPI reductions of host scalars (level set 4 per
step, Print_summary 7 more when fire_print_msg = 1).
**Gates (all on clean builds, stage 8).** Fire off: CFBM-on = CFBM-off = stage 0 binaries, byte identical. Release demo
(em_les): byte identical to the v4.8.1.1 demo output. Host path = host reference, byte identical. Device path:
repeat identical; 1 GPU = 2x2 = 1x4 = 4x1 ranks in every variable, including the strong fire (10634 burning cells)
whose burning area crosses the rank boundaries; host halos = device halos; 4 tiles = 1 tile on 1 and 4 GPUs; restart
at 300 s = uninterrupted run on 1 and 4 GPUs. Device vs host (stages 5, 7): bit identical before ignition except
<= 2 ULP in the interpolated winds. After ignition, ULP-level growth: burned area agrees to 6-7 digits and total
heat flux to 5-6 digits over 1200 steps, with burning cells equal in every frame. Options covered: fuel moisture,
wind_vinterp_opt, hinterp_opt, fire_lsm_zcoupling, all fire_upwinding and reinit variants, emissions, feedback off,
tracer off. Selector matrix: every combination behaves as expected.
**Timing** (A100, s/step, mean after step 3, ideal hill 103x103x51, fire grid 412x412, dt 0.5 s, output every 60 s):

| Case | GPUs | fire off | host CFBM | device CFBM |
|---|---|---|---|---|
| default fire | 1 | 0.0354 | 2.964 | 0.0401 |
| default fire | 4 | 0.0345 | 0.832 | 0.0394 |
| strong fire | 1 | 0.0357 | 2.961 | 0.0406 |
| strong fire | 4 | 0.0344 | 0.821 | 0.0395 |

An ordinary step costs 1.0-1.6 ms more with the device CFBM than with the fire off. One fire_output step costs
0.28-0.37 s; one wrfout step costs 0.49-0.53 s, against 0.40-0.45 s with the fire off.
**Known limits.** fire_output is written from the host (cost above). `num_tiles = 4` costs 0.065-0.07 s/step more
than 1 tile. Not tested: perimeter ignition, periodic domains, fuel-moisture wetting by rain, a real-data (WPS)
case (there is no fuel dataset on disk), more than one node.
**Upstream defects and properties found** (none in the device path): (1) host `Calc_tend_ls` writes to an unallocated
`msg` when fire_upwinding is illegal, giving FIO-F-219 instead of the stop message. (2) fuel moisture stops when
T2/PSFC = 0, and under constant forcing it changes only at the first call. (3) `check_isolated_neg_lfn=1` stops at the
first cells of a progressive line ignition. (4) Single-frame heat-flux spikes of up to ~1e-2 at lfn zero crossings,
host vs host as well. (5) The fast-sweeping reinitialisation is decomposition dependent: a few ULP at the first call,
host and device alike, and documented in its own source comment. Details: `stage8_final/RESULT.md`,
`stage7_options/RESULT.md`.
