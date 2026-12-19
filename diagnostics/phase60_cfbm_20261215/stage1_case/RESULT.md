# Phase 60 stage 1: first coupled WRF + CFBM case (design, then runs: see "Runs (2026-12-16)" at the end)

2026-12-15. Nothing was built, submitted or run against model output. All paths relative to the worktree
`/glade/derecho/scratch/fzhao/WRF-GPU/phase60_wt` (base 1b5cd3c75) unless absolute. VERIFIED = lines read; INFERRED = deduced, to confirm at first run.
Note: another agent is editing `driver/initialize_mod.F90` (now `use mpi`); line numbers there may move.

## Recommendation (route a)
Reuse the phase 47 `case_hill/wrfinput_d01` (ideal.exe, ifire=2, already on disk, sha256 80df7ae5...30ce), patch it with
`make_wrfinput_lc.py` (Lambert attributes + fuel category + lat/lon + date), run `wrf.exe` with `ifire=1`.
Why: ideal.exe with ifire=1 cannot run (2.2), a WPS/geogrid route has no fuel data on disk (2.4), a source change to the
ideal init touches shared files. Route (a) needs no new executable beyond the CFBM wrf.exe, and keeps terrain/atmosphere
identical to the phase 47 SFIRE case, so SFIRE and CFBM fire behaviour can be compared on the same hill.

## 1. What CFBM needs from WRF at start

### 1.1 Chain of calls
- `frame/module_configure.F:240-246`: in `initial_config`, if any `ifire(i)==1`, `cfbm_namelist%Initialization("namelist.cfbm")`. VERIFIED.
  Reads blocks `&time`, `&fire`, `&atm` (`io/namelist_mod.F90:912-935`), `&ideal` only if `ideal_opt>0`, `&devel` only if `devel_opt>0`; then `Check_nml`. VERIFIED.
- `dyn_em/start_em.F:2245-2326` (case `ifire==1`, inside `#ifdef WRF_CFBM`): broadcast, checks (1.4), then `Init_fire_state_within_wrf` (`phys/fire_behavior/driver/initialize_mod.F90:159`). The block runs once (`is_cfbm_initialized`, start_em.F:149,2253). VERIFIED.
- Without `-DWRF_CFBM` the `ifire=1` case stops with `'CFBM requires compilation with CMake'` (start_em.F:2326). VERIFIED.

### 1.2 Grid fields and config values read (all VERIFIED, start_em.F:2285-2321)
| Item | Source in WRF | Use in CFBM |
|---|---|---|
| fire dims `ifds..kfpe` | `get_ijk_from_subgrid(grid)` = `ide*sr_x` etc. (`frame/module_domain.F:287-326`) | patch/memory/domain bounds; `nx=ifde`, `ny=jfde` (`state_mod.F90:~576`); so the fire grid has `e_we*sr_x` = 412 columns, of which 408 lie inside the atm domain |
| `kfts,kfte` | `kts,kte` | vertical bounds |
| `ide, jde` | grid | projection `nx=ide-1`, `ny=jde-1` |
| `dx, dy` | `config_flags%dx/dy` (namelist.input) | projection spacing; fire dx = dx/sr_x |
| `sr_x, sr_y` | `config_flags` (namelist.input `&domains`) | fire/atm ratio, tile conversion, lat/lon sub-cell offsets |
| `map_proj` | `config_flags%map_proj` | stop if not `PROJ_LC` (start_em.F:2281) |
| `cen_lat, cen_lon, truelat1, truelat2, stand_lon` | `nl_get_*(grid%id)` | `proj_lc_t(...)` (state_mod.F90:~636) |
| `nfuel_cat, zsf, dzdxf, dzdyf` | `grid%` fields of package `cfbm` (`Registry/registry.fire:14`), read from wrfinput (`i012hr`) | copied into the fire state (state_mod.F90:~697-700) |
| `communicator` | `grid%communicator` | CFBM comm (`Set_mpi_comm_cfbm`) |
| start/end date, `restart` | `config_flags` (start_em.F:2296-2309) | override the same fields of namelist.cfbm |

Not read by CFBM at init: WRF `xlat/xlong`, `msft*`, `sina/cosa`, `ht`, `f/e`. CFBM computes its own lat/lon (1.3). Per step it reads `znt, t2, q2, psfc, rainc+rainnc` (+ `u10,v10` only for `wind_vinterp_opt=1`) and `u_phy, v_phy, z_at_w` (`module_first_rk_step_part1.F:1412-1537`); it writes `rthfrten, rqvfrten, grnhfx, grnqfx, canhfx, canqfx, grnsmk, aod5502d_smoke` and adds to the `fire_smoke` tracer if `tracer_opt==3`. VERIFIED.

### 1.3 Projection and fire-grid lat/lon
- WRF obtains the five parameters from the wrfinput global attributes `CEN_LAT, TRUELAT1/2, MOAD_CEN_LAT, STAND_LON, MAP_PROJ` (`share/input_wrf.F:515-596`: `wrf_get_dom_ti_*` then `nl_set_*`), not from namelist.input. VERIFIED. `CEN_LON` is also read (the `nl_get_cen_lon` call in start_em.F:2290 needs it set; INFERRED same block as CEN_LAT at input_wrf.F:515).
- `proj_lc_t` (`share/proj_lc_mod.F90`): sphere R = 6370000 m; known point = (`cen_lat`,`cen_lon`) at `i=(nx+1)/2, j=(ny+1)/2`, `nx=ide-1`; i.e. the geometric centre of the mass grid. `hemi` from the sign of `truelat1`; cone factor `sin|truelat1|` if `|t1-t2|<=0.1`, else the two-parallel formula. VERIFIED.
- Fire cell (i,j) centre: atm index `i_atm=(i-0.5)/sr_x+0.5` (state_mod.F90:~866), then `Calc_latlon`. VERIFIED. Metres from the lower-left corner x map to `i_atm=x/dx+0.5`.
- Consequence: `truelat1=truelat2=0` (what ideal writes, 2.1) is a divide by zero in the cone factor (`sin 0`); a Lambert wrfinput needs `truelat` away from 0. INFERRED from the formula (cone = 0).

### 1.4 Checks that stop the run
| Check | Where | Condition |
|---|---|---|
| one CFBM domain | `share/module_check_a_mundo.F:2776-2789` | more than one `ifire==1` |
| dt | `start_em.F:2277` | `abs(grid%dt - cfbm dt) > 1e-5` |
| projection | `start_em.F:2281` | `map_proj /= PROJ_LC` |
| restart_interval | `start_em.F:2261` | `/= -1` in namelist.cfbm |
| restart | `start_em.F:2265` | CFBM `restart=.true.` with WRF `restart=.false.` |
| namelist | `namelist_mod.F90:385-425,427-462` | `fuelmc_g<0`, ignitions `<=0` in line mode, `>5`, non-finite/non-positive `dt`, `interval_atm` not multiple of dt (only if set), `restart_interval` not -1 or positive |
| ignition | `state/ignition_line_mod.F90:249` | any radius `<=0` |
| tiles at init | `state_mod.F90:~912-937` (`Init_tiles_in_wrf`) | cannot build `num_tiles` tiles |
| tiles per step | `module_first_rk_step_part1.F:1497-1536` | `fire_state%num_tiles /= grid%num_tiles` or `tile_strategy` differs: 'num_tiles in WRF and CFBM should match' |
| tile ratio | `io/wrf_mod.F90:200-224` (`Check_dims`, always on: `DEBUG_LOCAL=.true.` at wrf_mod.F90:~113) | fire/atm tile size ratio `/= sr_x, sr_y` |
| clock | `state_mod.F90:309-322` | CFBM clock vs `itimestep*dt` |
| vinterp | `module_first_rk_step_part1.F:1490` | unknown `wind_vinterp_opt` |
There is no explicit "time window" check at init: start/end come from WRF (start_em.F:2296-2309). `interval_output` is not validated at init (default -1); set a positive multiple of `dt` (doc/WRF.rst "interval_output" row). VERIFIED.

## 2. Can ideal.exe (em_fire) produce a CFBM-usable wrfinput?

### 2.1 What the ideal init does (`dyn_em/module_initialize_fire.F`) VERIFIED
- Hard-sets a Cartesian domain: `cen_lat=40, cen_lon=-105, truelat1=truelat2=0, moad_cen_lat=0, stand_lon=0, map_proj=0` (lines 217-225). Not read from namelist.input; there is no registry/namelist hook. The phase 47 file confirms: `MAP_PROJ=0 ("Cartesian"), CEN_LAT=0, TRUELAT1=0, STAND_LON=0` in `case_hill/wrfinput_d01`.
- `msft*=1, sina=0, cosa=1, f=e=0` (lines 232-244); `xlat=fire_lat_init, xlong=fire_lon_init` (253-254, only if `sfc_full_init`), then `set_ideal_coord` overwrites `xlat/xlong` with cell-centre metres `(i-0.5)*dx` (lines 565-579; file: XLAT 25...5075 m).
- Fire-grid block (lines 530-780) uses SFIRE-only fields (`fxlong, fxlat, fmc_g`, line 571 `grid%fxlong`, 596-603 `grid%fmc_g`); these belong to package `fire_sfire` (`registry.fire:16`) and are not allocated when `ifire=1`. INFERRED (standard package allocation): ideal.exe with `ifire=1` would write through unallocated arrays. Not tested.
- `nfuel_cat` is only read from a file (`fire_fuel_read=2`, line 610-612); otherwise it stays 0. File check: `NFUEL_CAT` min=max=0 in `case_hill/wrfinput_d01`. SFIRE fills it later inside `fire_driver_em_init`; CFBM never does. So NFUEL_CAT must be patched.
- `zsf`, `dzdxf`, `dzdyf` are filled for ifire=2 (mountain formula, lines 622-690; gradients 733-766). File check: ZSF 0...99.97 m, DZDXF +-0.209, DZDYF +-0.209. They are in package `cfbm` too (registry.fire:14), same names, same subgrid dimensions (west_east_subgrid=412 = e_we*sr_x), so a wrf.exe with `ifire=1` reads them. INFERRED (package-driven I/O); confirm via the 'Input data is acceptable' / NFUEL_CAT stats in rsl at first run.
- Extra SFIRE variables in the file (LFN_HIST, FXLAT, FMC_G...) are ignored by wrf.exe when their package is inactive (INFERRED, standard WRF behaviour).
- `T2, Q2, PSFC, U10` are 0 in the file (physics off). CFBM needs them only for `fmoist_run` (off by default, namelist_mod.F90 `fmoist_run=.false.`); `znt` is not in the file: phy_init sets `ZNT=ZZLND=0.1` for XLAND<1.5 when not restarting (`phys/module_physics_init.F:1165,1313-1314`). XLAND=0 in the file, so ZNT should be 0.1 m. INFERRED; **a zero ZNT would give log(0) in `Interp_profile` (`share/interp_mod.F90:148`, first layer) and NaN winds**. First-run check: `fz0` in `fire_output_*.nc` must be 0.1.

### 2.2 Answer
ideal.exe cannot produce a Lambert/ifire=1 wrfinput as is. It does allocate and fill `zsf, dzdxf, dzdyf` but only with `ifire=2`; `nfuel_cat` is zero; projection is hard-coded Cartesian.

### 2.3 Routes
| Route | Work | Risk |
|---|---|---|
| (a) **recommended**: ideal ifire=2 -> patch wrfinput -> wrf.exe ifire=1 | `make_wrfinput_lc.py` (written): MAP_PROJ=1 etc., NFUEL_CAT, XLAT/XLONG (cosmetic), start date 2020-08-01. Existing `case_hill/wrfinput_d01` can be reused, no ideal.exe run needed. For a new size/terrain run ideal.exe (CPU build exists: `phase47_wrffire_20261020/ideal_cpu`, recipe `infra/run_ideal.pbs`) with `ifire=2` | map_proj is a file attribute (input_wrf.F:593-597), so the patch is honoured. Coriolis stays 0 (F=E=0 in file; start_em.F only passes them through, lines 2061-2206). Map factors stay 1 while CFBM's LC uses `truelat=cen_lat`: the 5 km domain is ~0.5 km of cone distortion, ignored because the dynamics see Cartesian metrics. |
| (b) WPS real case | geogrid with fire fields | **Not available**: `/glade/work/wrfhelp/WPS_GEOG` has no fuel/fire/LANDFIRE/Anderson dataset (name search empty); no WPS tree of ours (geogrid.exe only in other users' trees under /gpfs/csfs1/work/ngrondin, /glade/derecho/scratch/jmantovani, not usable/owned). Needs a fuel dataset download: out of scope now. Real-data CFBM test belongs to a later stage. |
| (c) change ideal init | in `module_initialize_fire.F` set `map_proj=1`, truelat, and guard the SFIRE-only block by `ifire==2`; add nfuel fill | touches a shared source file that another agent works near; also needs ifire=1 package arrays for fxlat etc. Only if (a) proves insufficient. |

### 2.4 Domain vs fire edge (open)
Fire cells 409-412 (and 409-412 in j) lie outside the 102x102 atm domain (fire grid = `ide*sr_x`). Keep ignition and fire away from the north/east edge. The hill case does (ignition at x=2000-3000 m of 5100 m).

## 3. Draft namelists (this folder)
`namelist.input` = phase 47 `case_hill/namelist.input` with: `ifire=1` and the SFIRE options removed; run 10 min (`run_minutes=10`, `end_minute=10`; the SFIRE case ran 60 min); start/end date 2020-08-01 (CFBM prints the year with `i4`, `state_mod.F90` datetime format `datetime_mod.F90:164`; year 0001 would give a blank-padded file name, INFERRED harmless but avoided); `history_interval_s=60`; `numtiles=1` made explicit. Unchanged: dt 0.5 s (`time_step=0`, fract 1/2), `sr_x=sr_y=4`, 103x103x51, dx 50 m, all physics off, `diff_opt=2, km_opt=2`, open boundaries, `tracer_opt=3`. `map_proj` and truelat are NOT namelist items: they come from the patched wrfinput.
`namelist.cfbm`: `dt=0.5`, `interval_output=60`, `restart_interval=-1`, `num_tiles=1`, `tile_strategy=0`, empty `&atm`, `fire_print_msg=1`, `fuelmc_g=0.10` (SFIRE value; CFBM default 0.08), one ignition line from `ign_to_latlon.py`:
start (39.9950528, -105.0064574), end (40.0040474, -105.0064583), radius 80 m, ros 0.05 m/s, 120-145 s. All other options at CFBM defaults (`hinterp_opt` bilinear, `wind_vinterp_opt=0` 3-D winds at `fire_wind_height=1` m, upwinding 9, viscosity 0.4, reinit on, `fast_dist_reinit_opt=0`, `emis_opt` WRF-fire). Projection used: Lambert, cen (40, -105), truelat1=truelat2=40, stand_lon=-105 (same constants in `make_wrfinput_lc.py` and `ign_to_latlon.py`).
Ignition conversion checked: `lc_proj.py` mirrors `proj_lc_mod.F90`; `ign_to_latlon.py` agrees with an independent pyproj LCC to 0.000 m at five points (run, arithmetic only). CFBM turns lat/lon into metres with a local flat-earth factor (`unit_fxlong/unit_fxlat`, state_mod.F90:105; INFERRED), so a sub-metre line-shape difference to the SFIRE metre input is expected.

### SFIRE options without CFBM equivalent (INFERRED from `namelist_t` fields, namelist_mod.F90:20-190)
`fire_fuel_read/fire_fuel_cat` (fuel comes from wrfinput NFUEL_CAT), `fire_topo_from_atm`, `fire_mountain_*`, `fire_read_*` (ideal-only terrain), `fire_grows_only`, `fire_lfn_ext_up`, `fire_fuel_left_*`, `fire_const_*`, `fire_test_steps`, `fire_print_file`, `fmoist_*` file options and `namelist.fire` (`&fuel_scalars`, `&fuel_categories`: CFBM uses the built-in Anderson table `physics/fuel_anderson_mod.F90`; fgi, st, savr checked equal to namelist.fire; cmbcnst, hfgl, fueldens, weight not compared: open), spotting, crown fire (`fire_ext_crwn`, `fire_crwn_hgt` still read from the WRF namelist, defaults 50/15 m, passed as `alfc/z1can`). Equivalents by name: `fire_atm_feedback`, `fire_viscosity`, `fire_upwinding`, `fire_wind_height`, `fire_lsm_reinit*`, `fire_num_ignitions`, `fire_ignition_*` (lat/lon instead of x/y metres), `fuelmc_g/c`.
Registered but SFIRE-only package outputs (LFN, FIRE_AREA, TIGN_G, UF, VF, FUEL_FRAC) do not exist in CFBM wrfout (2.1/4).

## 4. What to compare in the gates
### 4.1 wrfout (WRF history, `history_interval_s=60`) VERIFIED registry
Package `cfbm` states (`registry.fire:14`): `NFUEL_CAT, ZSF, DZDXF, DZDYF` (static, `i012hr`), `RTHFRTEN, RQVFRTEN` (3-D, `hr`), `GRNHFX, GRNQFX, CANHFX, CANQFX` (2-D atm grid, `hr`), `GRNSMK, AOD5502D_SMOKE` (`hr`, only under `ifdef WRF_CFBM`, registry.fire:~58-60), plus tracer `fire_smoke` (tracer_opt=3). CANHFX/CANQFX are always 0 (no crown fire; PLAN.md). The atmosphere fields (U,V,W,T/THM,P,QVAPOR,fire_smoke) carry the feedback; before ignition (t<120 s) everything must equal the ifire=0 twin.
`diagnostics/.../tracks/COMBINED2/infra/cmp_wrfout.py` (read in full) globs `wrfout_d01_*`, compares every variable of every file bytewise and in ULP; it is variable-agnostic, so it works unchanged for the CFBM wrfout. It does not look at `fire_output_*.nc`.
### 4.2 CFBM own files (not in wrfout)
`state/state_mod.F90:1060-1177`, `Save_state`: file `fire_output_<yyyy-mm-dd_hh:mm:ss>.nc` in the run directory, written by rank 0 / parallel NetCDF at the end of every step whose clock equals the next output time; first at start + `interval_output`, then every `interval_output` seconds (`Handle_output`, state_mod.F90:324-340; called at `module_first_rk_step_part1.F:1539`). Frequency is `interval_output` in namelist.cfbm. Variables (fire grid, nx = e_we*sr_x): `lats, lons, fgrnhfx, fgrnqfx, fire_area, fuel_frac_burnt_dt, fuel_frac, emis_smoke, fire_t2, fire_q2, fire_psfc, fire_rain, fz0, fmc_g, uf, vf, zsf, lfn, nfuel_cat`; `grad_norm_ls, grad_norm_reinit` only if `output_level>0` (needs `devel_opt=1` and a `&devel` block; not used). These hold the fire-grid fields the gates need (lfn = fire perimeter, fire_area, uf/vf = interpolated winds, fgrnhfx = fire-grid flux before the atm sum).
`cmp_fire_output.py` (written, syntax-checked only) is the variant for them: bytewise and ULP per variable, plus burning-cell count and sum/max of fgrnhfx for the "4 digits" gate. `cmp_rain.py` (phase 47) cannot be reused: it hardcodes SFIRE names (FMC_GC, LFN, TIGN_G in wrfout).
### 4.3 Gate quantities (policy assumed from PLAN.md)
Before ignition: wrfout byte identical between CFBM-host and CFBM-GPU, and to the `ifire=0` twin. After: lfn/fgrnhfx ULP, burning cells, sum fgrnhfx 4 digits.

## 5. Step list once executables exist
1. Build (stage 0): CFBM-enabled wrf.exe from this tree (and an `ifire=0` twin for the identity gate). `ideal.exe` is not needed for the hill (existing wrfinput).
2. `mkdir run_hill_cfbm; cd run_hill_cfbm`; copy this folder's `namelist.input`, `namelist.cfbm`; link `wrf.exe`, plus the WRF run tables (`LANDUSE.TBL`, `RRTM*`, `*.formatted` etc. as the phase 47 run dirs use; copy from `phase47_wrffire_20261020/runs/<any>` once, not verified which are required with all physics off).
3. `python3 make_wrfinput_lc.py /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase47_wrffire_20261020/case_hill/wrfinput_d01 wrfinput_d01 1` (use the npl python, needs netCDF4).
4. `python3 ign_to_latlon.py` and confirm the ignition numbers in namelist.cfbm (only if projection or ignition position changes).
5. Check header: `ncdump -h wrfinput_d01 | grep -E "MAP_PROJ|CEN_|TRUELAT|STAND_LON|START_DATE"`; `ncdump -v NFUEL_CAT` must be 1.
6. Run `mpiexec -n 1 ./wrf.exe` (CPU/GPU launcher from the stage 0 job script). Expected in `rsl.out.0000`: 'CFBM Patch: IPS 1 IPE 412 JPS 1 JPE 412' (patch values INFERRED from `Print_message` at state_mod.F90:~600), 'CFBM restart selection ...', fire summary lines (`fire_print_msg=1`), `SUCCESS COMPLETE WRF`.
7. Inspect `fire_output_2020-08-01_00:01:00.nc`: `fz0`=0.1, `nfuel_cat`=1, `uf` about 3 m/s before ignition, `fire_area` 0 before t=120 s, >0 after. wrfout: `GRNHFX` >0 after ignition, `RTHFRTEN` nonzero near the line.
8. Repeat identity: run twice, `cmp_wrfout.py` + `cmp_fire_output.py`. 1 vs 4 GPU: set `numtiles` and `num_tiles` identically.

## 6. Open questions
1. Is ZNT = 0.1 m with `sf_sfclay_physics=0`? (2.1, INFERRED from phy_init). If `fz0` is 0 or winds are NaN at step 1, ZNT cannot be patched through wrfinput (not an input field); the fallback is `sf_sfclay_physics=1` with a ported land-surface option, which changes the atmosphere relative to phase 47.
2. Does wrf.exe accept the patched ideal wrfinput (missing `IDEAL_CASE` handling, `ISO_TEMP` check at start_em.F:567-571 uses `this_is_an_ideal_run`)? Same file type ran with `ifire=2`, so likely yes; unverified for `map_proj=1`.
3. Fire cells 409-412 outside the atm domain: behaviour of `Interp_horizontal` there (valid bounds `ide-1`) not read; no fire reaches them in this case.
4. Same-hill SFIRE vs CFBM fire comparison is not a gate (different ROS code paths expected); only CFBM host vs CFBM GPU is.
5. `cmbcnst, hfgl, fueldens, weight` equality between `namelist.fire` and the built-in Anderson table not checked.
6. 10 min / 1200 steps chosen for the first case; extend to 60 min (as phase 47) for timing.
7. Does the CMake-free build compile `HALO_EM_CFBM*.inc` into `-DDM_PARALLEL` runs (registry halo lines 3558-3559)? Stage 0 question.

## Files
`namelist.input`, `namelist.cfbm`, `make_wrfinput_lc.py`, `ign_to_latlon.py`, `lc_proj.py`, `cmp_fire_output.py`, this file.

## Runs (2026-12-16)
Infrastructure in `infra/`: `run_stage1.pbs` (pattern of phase 47 `infra/test1.pbs`: same `wrf_mpiexec` launcher,
`gpu_bind_pbs.sh` binding, `NVCOMPILER_ACC_CUDA_HEAPSIZE`, timing = mean of `Timing for main` after the first 3 steps;
environment = worktree `real_case_multires_derecho_build/environment.sh`), `cmp_wrfout.py` (copy of phase 44 COMBINED2),
`cmp_vars.py` (per file, per variable: differing values, max ULP), `fire_metrics.py` (fire area, heat flux, front advance
rate from CFBM output; GRNHFX, RTHFRTEN, atmosphere response vs an ifire=0 twin from wrfout). Run dirs: `runs/<jobid>/<name>`.

Binary choice: `bin/` (em_real wrf.exe), not `bin_les/`. Phase 47 ran its em_fire ideal cases (hill, hill_big, rain) with the
em_real production wrf.exe (`infra/test1.pbs` BIN = phase 44 COMBINED2 / tracks/PORT/bin, both built by `./compile em_real`,
phase 47 `infra/build.pbs:28`; PLAN.md: "wrf.exe is the common wrf"); only ideal.exe came from an ideal build.

Inputs: `make_wrfinput_lc.py` checked against the real file before use: the phase 47 `case_hill/wrfinput_d01` is netCDF-4
(deflate 2), has every variable the script writes (XLAT/XLONG(+_U,_V) 102x102/103, NFUEL_CAT/ZSF/DZDXF/DZDYF 412x412,
Times) and the attributes MAP_PROJ=0, CEN_LAT=0, TRUELAT1/2=0, STAND_LON=0, START_DATE 0001-01-01_00:00:00.
`python3 make_wrfinput_lc.py <p47>/case_hill/wrfinput_d01 inputs/wrfinput_d01_hill_lc 1` ran; a variable-by-variable
compare with the source shows exactly Times, XLAT, XLONG, XLAT_U, XLONG_U, XLAT_V, XLONG_V, NFUEL_CAT changed (ZSF etc.
byte identical), attributes MAP_PROJ=1, CEN_LAT=40, CEN_LON=-105, TRUELAT1/2=40, MOAD_CEN_LAT=40, STAND_LON=-105,
START_DATE 2020-08-01_00:00:00, JULYR 2020, JULDAY 214; XLAT 39.97728..40.02271, XLONG -105.02966..-104.97035, centre
(40,-105); NFUEL_CAT=1 everywhere; format stays netCDF-4. `ign_to_latlon.py` reproduces the namelist.cfbm ignition numbers.
hill_big variant: `inputs/wrfinput_d01_hillbig_lc` (same script on phase 47 `case_hill_big/wrfinput_d01`, 402x402, fire grid
1612), `namelist.cfbm_big` = namelist.cfbm with the ignition line at x=9550 m, y=9550..10550 m (phase 47 hill_big line 1,
same position relative to the hill), lat/lon from `lc_proj.py` with nx=402; ignition time kept at 120-145 s.

### Job list
| Job | Queue / GPUs | RUNS | Outcome |
|---|---|---|---|
| 8555637 | main, 4 GPU node | g0on g0off offlc_on offlc_off r1 r2 offlc_g4 r3 | queued 35 min ("exclusive node"), then deleted (its stored script had a 3000 s per-run timeout, too short once R1 showed 2.9 s/step) |
| 8555937 | develop, 1 GPU (deg0021) | g0on g0off r1 | G0 both OK; r1 FATAL `Time step too large` (below) |
| 8555954 | develop, 1 GPU (deg0020) | r1 (after the namelist fix) | ran (65 steps, winds finite, 2.93 s/step), deleted by me to raise the per-run timeout |
| 8556010 | develop, 1 GPU | offlc_on r1 r2 | all OK |
| 8556011 | main, 4 GPU node | offlc_off offlc_g4 r3 offlc_on_x big_off big_on | deleted while queued (moved to develop) |
| 8556186 | develop, 4 GPU | offlc_off offlc_g4 r3 big_off big_on | deleted while queued ("Placement set is too small") |
| 8556460 | develop, 1 GPU | offlc_off big_off(40 s) big_on(40 s) | all OK |
| 8556461 | main, 4 GPU node | offlc_g4 r3 | deleted after 75 min queued ("exclusive node ... in use"), once 8556898 started |
| 8556898 | develop, 4 GPU | offlc_g4 r3 | all OK |
Submit lines: `qsub [-q develop -l select=1:ncpus=4:mpiprocs=1:ngpus=1:mem=64GB -l walltime=...] -v RUNS="..." -o logs/ infra/run_stage1.pbs`.

### G0 (ifire = 0 identity, job 8555937, `runs/8555937/g0on`, `g0off`)
Case = phase 47 `case_hill/wrfinput_d01` + `namelist.input` (Cartesian, ifire=0, 10 min, history 60 s), 1 GPU.
| Run | wrf.exe | Result | mean s/step (steps 4..1200) |
|---|---|---|---|
| g0on | build_on/bin (06a5a28e) | SUCCESS, 11 wrfout | 0.03748 |
| g0off | build_off/bin (d2e5f39a) | SUCCESS, 11 wrfout | 0.03561 |
md5 of all 11 wrfout frames identical pairwise; `cmp_wrfout.py runs/8555937/g0on runs/8555937/g0off`: 161 vars per frame,
`bytes_identical=True` for every frame, `GATE PASS`. **G0 PASS.** (The frames differ from phase 47 port_foff 7891201: other WRF
version, 4.8.1 vs 4.8.0; not a gate.)

### R1 first attempt: what had to change
1. `FATAL: Time step too large` (8555937 r1, rsl.error.0000): with `MAP_PROJ=1` start_em.F:285-311 checks dt/dx on domain 1
   (Cartesian files skip it): 0.5 s / 0.05 km = 10 s/km > default `reasonable_time_step_ratio` 6. Namelist fix, no source
   change: `reasonable_time_step_ratio = 11.` in `&domains` of `namelist.input`. ("Max map factor = 0.00" is printed for the
   Cartesian G0 run too: MAPFAC_M is 0 in the ideal file; the dynamics use MAPFAC_MX/MY = 1.)
2. After that CFBM initialises: `CFBM Patch: IPS 1 IPE 412 JPS 1 JPE 412`, `CFBM TILE 1 IS 1 IE 412 JS 1 JE 412`, map_proj=1
   accepted, no NaN: `Average wind 0.102E+01 m/s` at t=0.5 s (8555954 rsl.out.0000).
3. Cost seen at once: 2.93 s per step with CFBM on vs 0.037 s off (8555954, steps 4-12). Code reading of the source that was
   built (`stage0_build/build_on/WRF/phys/fire_behavior/io/wrf_mod.F90:46-103`, `Interp_wrfwinds_to_cfbm`): every step it
   allocates three 412x412x51 fire-grid arrays (u_fire, v_fire, z_fire, 35 MB each, managed under `-gpu=mem:managed`), and
   loops over every level (`k = kfds, kfde-2` for u and v, `kfde-1` for z_at_w), each call
   `Interp_horizontal(u_phy(:, k, :) ...)` = strided section copy + `Calc_ij` (Lambert inverse) for each of 170k fire cells:
   about 148 x 170k = 25 M projections per step. Not profiled; split between these and the level set is open.

### R1 (reference, job 8556010, `runs/8556010/r1`; fire-off twin `runs/8556010/offlc_on`)
build_on/bin/wrf.exe, `inputs/wrfinput_d01_hill_lc`, this folder's `namelist.input` (with `reasonable_time_step_ratio = 11.`)
and `namelist.cfbm`, 10 model min, 1 GPU: `SUCCESS COMPLETE WRF`, 11 wrfout, 10 `fire_output_*.nc`, 1197 timed steps,
mean 2.96758 s/step, wall 3565 s. No NaN in rsl.out; no other source, namelist or input change was needed.
Open questions from the design, as settled by the run:
- ZNT / roughness: `fz0` = 0.1000 m everywhere in every fire_output (phy_init ZZLND with XLAND=0); winds finite
  (`Average wind 0.102E+01 m/s` at 0.5 s; max fire wind 1.12-1.34 m/s). No change needed.
- map_proj=1 on an ideal file: accepted after the dt/dx namelist fix above; projection constants reach CFBM (fire-grid
  `lats` 39.977100..40.023323, `lons` -105.029877..-104.969543, consistent with the LC corners from `lc_proj.py`).
- Fire cells 409-412 outside the atm domain: no failure; fire stays far from them (not otherwise tested).
- Fuel table: NFUEL_CAT=1 (Anderson short grass) from wrfinput reaches CFBM (`nfuel_cat` in fire_output = 1); the built-in
  table is used, no fuel file needed.
Fire behaviour (`fire_metrics_r1.txt`, rsl.out Print_summary): ignition line from 120 s, but the ignition disk grows at
`fire_ignition_ros1` = 0.05 m/s and the nearest fire-cell centre is 6.5 m from the line (lfn min 3.504 m at 180 s, 0.504 m at
240 s), so the first burning cells appear at 250.5 s (`Fire area 0.200E+03 m^2`; 255 s: 0.251E+04 m^2, heat output 0.587E+09 W).
| t (s) | lfn<0 cells | fire area (m2) | sum fgrnhfx*dxf^2 (W) | max fgrnhfx (W/m2) | wrfout sum GRNHFX*dx^2 (W) | max RTHFRTEN | max|dW| / max|dT| vs fire-off |
|---|---|---|---|---|---|---|---|
| 60-240 | 0 | 0 | 0 | 0 | 0 | 0 | 0 / 0 |
| 300 | 160 | 1.6755e4 | 4.1148e8 | 2.32e4 | 4.1148e8 | 956 | 0.708 m/s / 1.67 K |
| 360 | 164 | 2.4087e4 | 3.2588e8 | 2.12e4 | 3.2588e8 | 777 | 1.485 / 1.32 |
| 420 | 164 | 3.1673e4 | 3.4239e8 | 3.12e4 | 3.4239e8 | 761 | 1.476 / 0.91 |
| 480 | 244 | 3.8950e4 | 3.3424e8 | 3.75e4 | 3.3424e8 | 892 | 1.308 / 0.64 |
| 540 | 329 | 4.6273e4 | 3.2029e8 | 1.55e4 | 3.2029e8 | 688 | 0.826 / 0.72 |
| 600 | 332 | 5.3828e4 | 3.4268e8 | 1.64e4 | 3.4268e8 | 722 | 0.627 / 0.70 |
Fire area grows about 123 m2/s from 300 to 600 s along a 1 km line (about 0.06 m/s per flank). Front advance lower bound from
lfn (max signed distance of newly burnt cells / 60 s): 0.008-0.048 m/s; CFBM writes no ROS field, so a true max ROS is not
available from its output. The wrfout GRNHFX total equals CFBM's fire-grid total to all printed digits (heat conserved in the
fire-to-atm sum). Atmosphere response: W, T, U differ from the fire-off twin from the 300 s frame on; smoke tracer up to 2.2e-3.
Pre-heat-release identity: `cmp_vars.py r1 offlc_on` (`runs/8556010/cmp_r1_vs_offlc_on.txt`): in frames 0-240 s every
variable common to both files is bit identical (the only entries are the 12 CFBM package fields absent from the ifire=0 file);
from 300 s U V W PH T THM MU P P_HYD QVAPOR fire_smoke differ.
G0 on the Lambert case as well: offlc_on (build_on, job 8556010) and offlc_off (build_off, job 8556460) give the same wrfout
md5 set `51c88fae4864`.

### R4 (cost, 1 GPU, mean of `Timing for main` after the first 3 steps, as phase 47 `test1.pbs`)
All on develop-queue A100 nodes (shared node, 1 GPU + 4 cores per job).
| Case | Run | ifire | fire grid | steps timed | mean s/step |
|---|---|---|---|---|---|
| hill (Cartesian, phase 47 input) | 8555937 g0on / g0off | 0 | - | 1197 | 0.03748 / 0.03561 |
| hill Lambert | 8556010 offlc_on (build_on) | 0 | - | 1197 | 0.03580 |
| hill Lambert | 8556460 offlc_off (build_off) | 0 | - | 1197 | 0.03576 |
| hill Lambert | 8556010 r1 | 1 (host CFBM) | 412x412 | 1197 | **2.96758** (steps 4-500, before burning: 2.95774; steps 521-1200, burning: 2.97479) |
| hill_big Lambert, 40 s | 8556460 big_off | 0 | - | 77 | 0.18938 |
| hill_big Lambert, 40 s | 8556460 big_on | 1 (host CFBM) | 1612x1612 | 77 | **44.84569** (no burning yet at 40 s) |
Host CFBM adds 2.932 s/step on 169,744 fire cells (17.3 us per cell-step) and 44.66 s/step on 2,598,544 cells (17.2 us per
cell-step): linear in fire cells, independent of whether anything burns. Fire on = 83x the fire-off step (hill), 237x (hill_big).
For reference only (other binary, WRF 4.8.0): phase 47 host SFIRE on the same hill (base = phase 44 COMBINED2, 1 GPU) cost
0.17073 vs 0.16999 s/step fire on/off in 7891201 and 0.27029 vs 0.16894 in 7889936, i.e. 0.001-0.10 s/step added; host CFBM
adds 2.93 s/step on the same fire grid.

4-GPU timings (8556898, develop, 4 GPUs, 2x2 ranks): fire off `offlc_g4` 0.03471 s/step; fire on `r3` 0.83099 s/step (host CFBM
on 4 ranks, fire patches 204 or 208 cells per side: 0.796 s added, 3.7x less than on 1 rank).

### R2 (repeat identity, job 8556010, `runs/8556010/r2`)
Same binary, inputs, namelists as R1, same job (same node), run after R1: SUCCESS, 2.95817 s/step. All 21 output files (11 wrfout,
10 fire_output) md5 identical to R1; `cmp_wrfout.py r1 r2` GATE PASS; `cmp_fire_output.py r1 r2` GATE PASS (every variable of every
fire_output bit identical; burning cells 329/329, 332/332 at 540/600 s). **R2 PASS.**

### R3 (1 vs 4 GPU, job 8556898, `runs/8556898/r3`; twin `runs/8556898/offlc_g4`)
4 MPI ranks / 4 GPUs, `nproc_x = nproc_y = 2`, numtiles = num_tiles = 1. CFBM patches (rsl.out.000[0-3]): IPS..IPE / JPS..JPE =
1-204/1-204, 205-412/1-204, 1-204/205-412, 205-412/205-412 (ratio 4 to the WRF patches, `Check_dims` passed).
- Atmosphere alone: `cmp_vars.py offlc_on offlc_g4` (fire off, 1 vs 4 GPU): 11 files, 0 differing variables
  (`runs/8556898/cmp_offlc_g1_vs_g4.txt`). Whole-file md5 differ only by the NTASKS_X/Y/TOTAL global attributes.
- Fire on: `cmp_vars.py r1 r3` for wrfout (`cmp_r1_vs_r3_wrfout.txt`): 11 files, 0 differing variables (0 differing values,
  max ULP 0 for every variable in every frame, including GRNHFX, RTHFRTEN, RQVFRTEN, fire_smoke, U, V, W, T); for fire_output
  (`cmp_r1_vs_r3_fire.txt`): 10 files, 0 differing variables, and the fire_output files are md5 identical to R1's.
**R3: 1-GPU and 4-GPU runs are bit identical**; CFBM's halo exchange, decomposition, Gather and reductions (`fire_print_msg=1`
Print_summary) introduce no difference on this case. Nothing to characterise.

### Open problems after stage 1
1. Host CFBM costs 2.93 s/step (hill, 412x412 fire grid) = 83x the fire-off step, 17 us per fire cell-step, linear in fire cells;
   hill_big (1612x1612) 44.7 s/step. Not profiled; the per-step 3-D wind interpolation (148 level slices x 170k Lambert inverses
   + three 35 MB managed allocations per step) is the first suspect. An nsys/perf CPU profile of one R1 step is the next measurement.
2. CFBM writes no ROS field; max ROS is only bounded from lfn. If the gates need ROS, `ros`/`ros_front` would have to be added to
   `Save_state` (source change, not done).
3. The fire is short-lived in 10 min: first burning cell at 250.5 s (ignition disk grows at 0.05 m/s; nearest cell centre 6.5 m
   from the line), so only 350 s of burning are gated. A higher `fire_ignition_ros1` or a line through fire-cell centres would ignite earlier.
4. 4 GPU and 1 GPU timings come from shared develop nodes; the exclusive main-queue nodes did not start within 35-75 min.
5. CFBM restart, fuel moisture (`fmoist_run`), `wind_vinterp_opt=1`, nearest-neighbour interpolation, and fire near cells 409-412
   (outside the atmosphere domain) were not exercised.
Reference run directories: `runs/8556010/r1` (1 GPU, CFBM on), `runs/8556010/r2` (repeat), `runs/8556898/r3` (4 GPU),
fire-off twins `runs/8556010/offlc_on` (1 GPU) and `runs/8556898/offlc_g4` (4 GPU).
