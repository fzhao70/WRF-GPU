# Phase 47: WRF-Fire on the GPU, porting plan (2026-10-20)

Branch `phase47_wrffire` (from d10a13d9b). Static survey only: no source edited, nothing built, no job run.
Line numbers refer to the repository tree `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0` at d10a13d9b.
Anything not checked against a file or a run is marked UNVERIFIED; cost figures not yet measured are marked ESTIMATE.

## 0. Review and revisions (2026-10-20, reviewer; supersedes conflicting text below)

Checked against the files: CFBM `wrf_error_fatal('CFBM requires compilation with CMake')` (`start_em.F:2304`);
`ifire == 2` SFIRE call (`module_first_rk_step_part1.F:1523`); 0 `!$acc` in all seven `module_fr_fire_*.F`;
upstream smoke bug `do i=i_st,i_st` (`module_fr_fire_atm.F:81`); `test/em_fire` has hill_simple / rain / two_fires
namelists, hill_simple uses `diff_opt=2, km_opt=2, sr_x=4, fire_print_msg=1`. All as stated.

Revisions:
1. **Open questions resolved by default** (user may override):
   - Q2 upstream defects: port **bug-for-bug** (keeps the oracle at 0); each fix is a separate, gated patch after
     stage 5, listed in RESULT.md.
   - Q3: firebrand spotting and CFBM out of scope.
   - Q4: ideal cases only (no fuel data / fire geogrid on disk); real-data fire is a later phase.
   - Q5: stage 0 runs on the production installed at that time (record the sha). Phase 44 does not touch any fire
     file, so stage 1-4 patches apply unchanged; stage 5 rebuilds on the post-phase-44 tree and redoes the ABBA timing.
   - Q1 gating: propose the GPU-vs-GPU exception (G1 attribution 0 + G2 + G3 envelope) as for MYJ/MYNN; needs the
     user's confirmation before stage 2 is accepted.
2. **km_opt=2 in all em_fire cases** disables `t2_batch` (`solve_em.F:708`) and runs the LES TKE diffusion path,
   which phase 48 (NBA) also exercises. The fire-off twin isolates that atmosphere cost; any host fallback found
   there is a phase 48 item, not a fire item.
3. **G0 scope:** keep the plan (only `phys/module_fr_fire_*.F` change, so 5 km coast/ocean + CONUS 2 h byte identity
   suffice); if stage 1 needs any shared file (`module_first_rk_step_part1.F`, `start_em.F`, Registry), the 7-day
   ocean 43/43 + coast 37/37 arms become mandatory.
4. **Stage 0 build isolation:** the `ideal.exe` link happens in `tracks/BASE/tree` (copy of the production build
   tree), never in `real_case_multires_derecho_build/` (the phase 44 install is running there).
5. **Stage swap rule made concrete:** if the stage 0 nsys run attributes more page-fault time to the 3-D fields
   (u_2, v_2, ph_2, phb, rho, z_at_w, dz8w, rthfrten, rqvfrten) than to fire-grid host compute, do stage 3 before stage 2.
6. **Repo HEAD is not the production source.** 7 files differ between HEAD (d10a13d9b, which these branches
   point at) and the production build tree (`module_advect_em.F`, `module_big_step_utilities_em.F`, `module_em.F`,
   `module_small_step_em.F`, `solve_em.F`, `share/module_bc.F`, `phys/module_ra_rrtmg_lw.F`: ACCQ + T2-periodic
   merges from gpu-porting, absent from 53327d25 and from the phase 44 COMBINED2 tree). Track trees are copied from the
   installed production build tree (`real_case_multires_derecho_build/build/WRFV4.8.0`), never from the git checkout.

## 1. Which fire code runs in this build

| switch | code | built by `./compile em_real` (production) | evidence |
|---|---|---|---|
| `ifire=0` (default) | none | - | `Registry/registry.fire:151`; `module_first_rk_step_part1.F:1408-1410` |
| `ifire=1` | CFBM = NCAR `fire_behavior` (`phys/fire_behavior`, submodule) | **no**. Only CMake with `ENABLE_CFBM=ON` defines `WRF_CFBM` and builds the submodule (`CMakeLists.txt:163,373-388,792-793`; `phys/CMakeLists.txt:456-461`). In this build `start_em.F:2304` stops with `'CFBM requires compilation with CMake'` | `configure.wrf` and the production compile log (`real_case_multires_derecho_build/logs/build.7836548.desched1/compile.log`) contain no `WRF_CFBM`/`fire_behavior`; no `.o` under `build/WRFV4.8.0/phys/fire_behavior` |
| `ifire=2` | legacy SFIRE: `phys/module_fr_fire_{driver_wrf,driver,model,core,phys,atm,util}.F` (8,466 lines) | **yes**: `phys/Makefile:227-236` (FIRE_MODULES), objects in `libwrflib.a` (compile.log line 3598) | package `fire_sfire ifire==2` (`registry.fire:16`) |

* `phys/fire_behavior`: the files are on disk (3,669 lines in `physics/*.F90`), but the gitlink is uninitialised
  (`git submodule status`: `-eb7758055a`) and the make build never references it. CFBM also requires Lambert
  conformal and `dt` equal to the namelist.fire `dt` (`start_em.F:2257-2263`).
* Spotting (`module_firebrand_spotting{,_mpi}.F`, 4,659 lines) is compiled and runs only with `ifire=2` and
  `fs_firebrand_gen_lim>0` (default 0) on the innermost domain (`solve_em.F:5225-5264`, init `start_em.F:2320-2352`).
* `module_fire_emis.F` is **not** WRF-Fire: it is the Thompson aerosol-aware smoke emission (`wif_fire_emit`,
  `Registry.EM_COMMON:2691-2693`), called from `module_microphysics_driver.F:1137,1242`, independent of `ifire`.
* No WRF-Chem in this build (no `-DWRF_CHEM` in the cpp line of the compile log). Fire chemistry coupling is only
  the passive tracer `fire_smoke` (`tracer_opt=3`, `registry.fire:343-344`).

**Decision: port the legacy SFIRE (`ifire=2`).** It is the only fire model that the production (make) build
contains and can run. CFBM would need a CMake build of the whole GPU port (never done in this project), an
uninitialised submodule, and supports only Lambert projections. If the project later moves to CMake, CFBM is a
separate phase.

## 2. Per-step call graph (`ifire=2`)

Called once per atmospheric step (rk_step 1 only): `solve_em.F:954` -> `first_rk_step_part1` ->
`module_first_rk_step_part1.F:1523-1546` (after the PBL driver, before cumulus; needs `sr_x>0 or sr_y>0`) ->
`fire_driver_em_step` (`module_fr_fire_driver_wrf.F:68-146`) -> `fire_driver_em(ifun=3..6)`
(`module_fr_fire_driver.F:46-363`) -> per ifun, per tile: `fire_driver_phys` (`:370-1039`) -> `fire_model`
(`module_fr_fire_model.F:12-546`). Then `fire_tendency` per tile (`driver_wrf.F:118-137`). The theta/qv tendencies
are added in part 2 by `phy_fr_ten` -> `add_a2a` (`module_physics_addtendc.F:194-201, 2146-2221, 2450-2497`;
`add_a2a` is **already an OpenACC kernel**). Init: `start_em.F:2307-2311` -> `fire_driver_em_init` -> ifun 1-2.

Fire mesh: Registry dimension `*i*j` (sub-grid), memory `ifms=(ims-1)*sr_x+1 .. ime*sr_x`
(`frame/module_domain.F:305-317`). Every fire array is `sr_x*sr_y` times an atmospheric 2-D field. The model works
on the domain shrunk by one atmospheric cell (`ifde-ir`, `driver.F:263-272`).

Order inside one step (halo includes are at the top of the ifun loop, `driver.F:214-257`, and after the tile loop,
`:327-343`; all are `HALO_FIRE_*` from `registry.fire:124-125,422-438`):

| ifun | halos before | work (host today) |
|---|---|---|
| 3 | `HALO_FIRE_WIND_A` (8: **3-D** `u_2,v_2`), `HALO_FIRE_PH` (8: **3-D** `ph_2`) | `advance_moisture` if due; `interpolate_atm2fire` (u,v,ph,phb,z0 -> uf,vf on fire grid; uah,vah) |
| 4 | `HALO_FIRE_WIND_F` (12: uf,vf), `HALO_FIRE_MFG` if fuel moisture | `fuel_moisture` if due; `fire_model(4)`: `set_fire_params` if moisture changed, `prop_ls_rk3` (halos `LFN_0, LFN_1, LFN_2, LFN_2`, width 3), `tign_update`, `calc_flame_length`, `reinit_ls_rk3` (halos `LFN_S3, S1, S2, S3`) |
| 5 | - | `fire_model(5)`: `lfn=lfn_out`; observed-perimeter or `ignite_fire` for every ignition line |
| 6 | `HALO_FIRE_LFN` (48), `HALO_FIRE_TIGN` (8) | `fire_model(6)`: `fuel_left`, burnt fraction, `heat_fluxes`; `sum_2d_cells` x3 -> avg_fuel_frac, grnhfx, grnqfx; `add_fire_tracer_emissions` if `tracer_opt=3` |
| after | - | `fire_tendency` -> `rthfrten, rqvfrten` (3-D); `print_3d_stats` NaN scans of both |

Halo exchanges per step: 13 with defaults (`fire_lsm_reinit=.true.`, `fire_lsm_reinit_iter=1`): 10 on the fire grid
(widths up to 3) and 3 on 3-D atmospheric fields. Halo pack/unpack already runs on the GPU in this port
(`external/RSL_LITE/f_pack.F90:202-214, 281-291`, `async(1)`, waited for at the top of `RSL_LITE_EXCH_X/Y`,
`c_code.c:1187,1245`), so no new MPI code is needed; the fire halos become GPU-native once the arrays are
device-resident.

MPI reductions per step with `fire_print_msg=0` (registry default): **none**. `fun_real` (`util.F:1528-1644`,
`wrf_dm_sum_real/max_real`) runs only for `fire_print_msg>=1` (`model.F:267-286, 466-510`: 7 allreduces/step) and
`print_chsum` (`util.F:1450-1525`, `wrf_dm_bxor_integer`, 11/step) only for `fire_print_msg>0`. The ignition check
`wrf_dm_maxval` (`driver.F:975-995`) is dead code: `ignitions_done` is always 0 at ifun 3 (`model.F:183,249-250`).
The shipped `test/em_fire` namelists set `fire_print_msg=1`; the gates below set 0.

## 3. Scope table

Pattern: P = per point (fire or atm column), S = stencil (needs halo), R = reduction, B = boundary strip, G =
gather. Frequency per atmospheric step unless noted.

| routine | file:lines | freq | pattern | host-only constructs | difficulty |
|---|---|---|---|---|---|
| `fire_driver_em_step` | driver_wrf.F:68-146 | 1 | tile loop, calls | `print_3d_stats` on 3-D tendencies (host NaN scan, 141-142) | easy |
| `fire_driver_em` | driver.F:46-363 | 1 | ifun loop 3..6, halos | `fp` pointer setup `fp%vx=>grid%uf` ... (105-117); moisture timing scalars (152-193); `lfn_out` automatic fire-size array (88) | easy (host control stays) |
| `fire_driver_phys` | driver.F:370-1039 | 4 | tile loop, scalar checks | ~40 internal WRITEs + `message`; `check_fmesh` crash; `!$OMP` | easy (host control) |
| `interpolate_atm2fire` | driver.F:1172-1604 | 1 | P (atm column k-search with `goto`, `log`), B, G | automatic tile arrays `ua,va,altw,altub,altvb,hgtu,hgtv` (1224-1225); reads **whole 3-D** ph,phb (1317-1323) | medium |
| `interpolate_2d` | util.F:519-591 | 2 (+init, moisture) | G | overlapping writes "same value up to rounding" (571-573): a parallel scatter is a race; must become a fine-node gather that reproduces the sequential last writer (largest j2, then largest i2) | medium |
| `continue_at_boundary` | util.F:293-391 | ~12 | B (x, then y, then corners; order matters) | message WRITEs | easy |
| `prop_ls_rk3` | core.F:1271-1504 | 1 | P stage updates + 3 `tend_ls` + 4 halos | automatic `tend(ifms:ifme,jfms:jfme)` (1368) | medium |
| `tend_ls` | core.F:1886-2124 | 3 | S (WENO5 width 3 in the band, ENO1 else), R (max `tbound`) | calls `fire_ros(...,fp)` (pointer components), module flags `fire_upwinding`, `fire_viscosity*`, `fire_grows_only`, `fire_slope_factor`, `fire_upwind_split` (crash for 2, 2091-2095) | medium |
| `select_*` | core.F:2131-2366 | per point | routine seq, scalars | none | easy |
| `fire_ros` | phys.F:1540-1670 | 3 x points | routine seq | `type(fire_params)` with pointer components (`phys.F:20-30`); module flag `fire_advection`; `**` real exponents (powf) | easy after de-pointering |
| `reinit_ls_rk3` + `advance_ls_reinit` | core.F:1510-1667, 1673-1769 | 1 (+3 stage kernels) | S, B | `fire_upwinding_reinit`, `fire_lsm_band_ngp` module flags; `**2.0` real exponent (1576) | medium |
| `tign_update` | core.F:1775-1847 | 1 | P + boundary-guard check | `crash` inside loops (1817-1842) | easy (error flag) |
| `calc_flame_length` | core.F:1853-1880 | 1 | P | `**0.46` | easy |
| ifun 5 copy, observed perimeter | model.F:366-394 | 1 | P, R (+count) | - | easy |
| `ignite_fire` + `nearest` | core.F:85-336 | per ignition line | P, R (+count, max, min) | WRITEs under `fire_print_msg>=3` | easy |
| `fuel_left` + `fuel_left_cell_1` | core.F:343-583, 589-731 | 1 | P (2x2 sub-cells, seq), R (max, message only) | `crash` in loops (522-529, 562-569, 714-723); `fuel_left_cell_2` (737-) crashes "not implemented" (822): out of scope | easy-medium |
| burnt update, `heat_fluxes` | model.F:446-464; phys.F:1411-1448 | 1 | P | `fp%fmc_g` | easy |
| `sum_2d_cells` + scaling | util.F:427-514; driver.F:914-955 | 3 + 1 | G (ir*jr seq sum per atm cell: bitwise reproducible) | - | easy |
| `fire_tendency` | atm.F:112-304 | 1 (per tile) | P over (i,k,j), `exp` | automatic `hfx,qfx,prop_heat` (171-173); `wrf_error_fatal` in loop (274); TG branch (`fire_sfc_flx=1`) uses uninitialised `z_w` (257,266) and `canqfx` for `canhfx` (262) | easy (sfc_flx=0) |
| `add_fire_tracer_emissions` | atm.F:15-106 | 1 (tracer_opt=3) | P | upstream bug `do i=i_st,i_st` (81): only the first column of each row emits; 4-D `tracer(...,p_fire_smoke)` runtime index (implicit-copy trap 6); `tg_dist` `z_w` uninitialised (347) | easy |
| `print_2d_stats`/`print_3d_stats` | util.F:1122-1190 | ~15 | R | **always** scan the array for NaN on the host even with `fire_print_msg=0` (1133-1142) | easy (device NaN reduction) |
| `advance_moisture` | phys.F:454-733 | every `fmoist_dt` or `fmoist_freq` (`fmoist_run`) | P on atm grid x 5 classes; `exp`,`log`,`tanh`,`**` | crash on bad T2/PSFC (531-543); needs T2>0 (surface layer on) | easy |
| `fuel_moisture` | phys.F:352-452 | with moisture | per class: copy, `interpolate_z2fire`, P sum | automatic `fmc_k, fmc_f` (388-389); table `fmc_gw` | easy-medium |
| `set_fire_params` | phys.F:1197-1405 | init + with moisture | P, many `exp`/`**` | local `ksb(204)` built per call (1232-1301); fuel tables (SAVE, `phys.F` header); crash on bad category | easy |
| init: `set_ideal_coord`, `interpolate_z2fire`, `set_nfuel_cat`, `init_no_fire`, `init_fuel_cats`/`read_namelist_fire` | util.F:260-286, 58-138; phys.F:1455-1534, 878-1069, 736-876; core.F:40-78 | once | P / file I/O + `wrf_dm_bcast` | file read on monitor + bcast | stays host |
| `fire_ignition_convert`, `set_flags`, `check_fmesh` | driver.F:1044-1166, 1631-1670, 1610-1626 | 1 | scalars | - | stays host |
| `fun_real`, `print_chsum` | util.F:1528-1644, 1450-1525 | only `fire_print_msg>=1` | R + MPI | MPI, `!$OMP` | stays host (debug path) |
| firebrand spotting | module_firebrand_spotting*.F | 1 if `fs_firebrand_gen_lim>0` | Lagrangian particles, PACK/COUNT, `random_number`, point-to-point MPI | everything | **out of scope** (host) |
| CFBM (`ifire=1`) | phys/fire_behavior | - | - | not compiled | **out of scope** |

SAVE / module state used inside kernels: run flags in `module_fr_fire_util` (`util.F:18-51`), fuel and moisture
tables in `module_fr_fire_phys` (header, filled by `init_fuel_cats` and broadcast at `phys.F:902-932`),
`moisture_classes`. `fun_real` and `print_chsum` keep `SAVE psum,gsum` (debug path only).

## 4. Data residency and host-fallback cost

Package `fire_sfire` (`registry.fire:16`) allocates 39 fire-grid (`*i*j`) arrays (lfn, lfn_0..2, lfn_s0..s3,
lfn_hist, tign_g, fuel_frac, fire_area, uf, vf, fgrnhfx, fgrnqfx, fcanhfx, fcanqfx, ros, burnt_area_dt,
flame_length, ros_front, fmc_g, fxlong, fxlat, fz0, fuel_time, bbb, betafl, phiwc, r_0, fgip, ischap, iboros,
nfuel_cat, zsf, dzdxf, dzdyf, fs_fire_ROSdt), ~22 atm 2-D arrays, `rthfrten/rqvfrten` (3-D) and
`fmc_gc/fmc_equi/fmc_lag/fmep`. All are `grid%` allocatables (managed). Today every fire kernel-free loop runs on
the host, so per step under `mem:managed`:

1. Host compute on N_f = (patch atm cells) x sr_x x sr_y points, about 15-20 sweeps (3 `tend_ls`, 3 reinit stages,
   ~10 simple passes, `fuel_left` with 4 sub-cells) on one core per rank.
2. 3-D atmospheric fields migrated device->host and back: `ph_2, phb` (whole columns), `u_2, v_2` (low levels only,
   but with (i,k,j) layout and j-slabs < 64 KB the whole array moves), `rho, z_at_w, dz8w` (`fire_tendency`),
   `rthfrten, rqvfrten` (written on host, read by the device `add_a2a`), plus `tracer(:,kts,:,p_fire_smoke)`.
3. Fire-grid halo strips packed by device kernels on host-resident pages (10 exchanges).
4. Host NaN scans of every array passed to `print_2d/3d_stats` (~15 per step, incl. two 3-D tendencies).

ESTIMATE (to be replaced by stage 0 numbers): `hill_big` (below), 4 A100, per rank 201x201x51 atm and ~650k fire
points: item 2 ~9 arrays x 9.3 MB each way = ~170-190 MB/rank/step; item 1 ~0.1-0.4 s/step; so host fallback
~3-10x the fire-off step. GPU-resident fire memory ~39 x 2.9 MB = ~115 MB/rank (+ ~15 MB scratch): negligible.

## 5. Scope decision

On the GPU: everything executed per step with the default/most common options:
`ifire=2`, `fire_fuel_read` -1/0/1 (init only), `fire_upwinding` 0-9, `fire_upwind_split=0`,
`fire_lsm_reinit` on/off and any `fire_lsm_reinit_iter`, `fire_upwinding_reinit` 1-4, `fire_fuel_left_method=1`,
`fire_advection` 0/1, `fire_lsm_zcoupling` on/off, `fire_is_real_perim` on/off, `fire_const_time`/const fluxes,
`fire_sfc_flx=0`, `fire_smk_scheme=0`, `tracer_opt=3`, and (stage 4) `fmoist_run`/`fmoist_interp`.

Stays on the host (justification):
* Init (ifun 1-2, `init_fuel_cats`, namelist.fire read + bcast): once per run; one migration afterwards.
* `fire_print_msg>=1` statistics and `fire_print_file>0` text dumps: debug only, MPI reductions and file I/O.
* `fire_upwind_split=1` (experimental; `=2` crashes upstream), `fire_fuel_left_method=2` (crashes upstream, core.F:822):
  keep the host branch, selected by a host test before the kernels.
* `fire_sfc_flx=1` / `fire_smk_scheme=1` (Truncated Gaussian): upstream reads uninitialised `z_w` (atm.F:257,266,347),
  so host and GPU results would be undefined; keep host and ask the user (open question 2).
* Firebrand spotting: off by default, Lagrangian particle lists with point-to-point MPI and RNG; a GPU port is a
  separate project. If enabled, it pulls `burnt_area_dt` and 3-D met fields to the host each step.
* CFBM: not in this build.
* `num_tiles>1` (OpenMP tiling): production is pure MPI with one tile; the port loops tiles on the host around the
  kernels, so it stays correct.

## 6. Stages (one track each, phase 44 workflow)

Layout: `diagnostics/phase47_wrffire_20261020/{PLAN.md, infra/, cases/, tracks/<NAME>/{tree,harness,gates,RESULT.md}}`.
Track tree = copy of `real_case_multires_derecho_build/build/WRFV4.8.0` (production), patch, build with a copy
of `diagnostics/phase44_myj_hail_20261019/tracks/MYJ/infra/build.pbs` (`-j 1`, account WYOM0247,
`job_priority=premium`), gate with copies of its `gate.pbs`. Only `phys/module_fr_fire_*.F` change; the call
sites (`module_first_rk_step_part1.F`, `start_em.F`, `module_physics_addtendc.F`) stay untouched, so fire-off
byte identity is structural. Per-track checks as phase 44: compile without `-w` (0 new warnings), `-Minfo=accel`
review for implicit whole-array copies, `nvdisasm` 0 `(malloc)/(free)` in fire device functions, phase 29
lost-store scanner (`diagnostics/phase29_byref_audit_20261008/`) 0 candidates.

### Stage 0 (track `BASE`): test cases and host-fallback baseline (~1.5 days)

1. `ideal.exe` for em_fire: in the track tree (never in the production build dir; another session installs there)
   compile `dyn_em/module_initialize_fire.F` and `main/ideal_em.F` and link
   `cd main; make SOLVER=em IDEAL_CASE=fire em_ideal` (`main/Makefile:27-29`). `wrf.exe` is the common `wrf`
   target, so the production `wrf.exe` runs ideal fire input (UNVERIFIED at run time: open boundaries, `mp=0`,
   `diff_opt=2/km_opt=2` at dx=50 m may hit host fallbacks in the atmosphere; stage 0 measures the fire-off step).
2. Cases (`cases/`; all with `fire_print_msg=0`, `fire_print_file=0`):
   * `hill_simple` = `test/em_fire/namelist.input_hill_simple` + `input_sounding_hill_simple`: 103x103x51,
     dx=50 m, `sr_x=sr_y=4` (fire 408x408), dt=0.5 s, 60 min (7200 steps), `tracer_opt=3`, `ifire=2`,
     `fire_fuel_read=0`, `fire_fuel_cat=1`, hill 100 m, 1 ignition line (x=2000, y=2000-3000 m, r=80 m,
     t=120-145 s), `fire_upwinding=9`, reinit defaults, `fire_atm_feedback=1`. 1 A100 and 4 A100 (2x2).
   * `hill_big` (performance and multi-node halos): as `hill_simple` but `e_we=e_sn=403` (20.1 km, fire 1612x1612
     = 2.6M points), `fire_mountain_start_x/y=9300`, `end=10800`, ignition 1 `start_x1=end_x1=9550`,
     `start_y1=9550`, `end_y1=10550`, `start_time1=10`, `end_time1=35`, `fire_num_ignitions=2` with line 2
     `x=9550, y=8050-9450, r=18, t=3-503` (exercises two lines), `run_minutes=10` for timing (1200 steps),
     30 for gates. 4 A100 (2x2) and 8 A100 (4x2, 2 nodes).
   * `rain` (stage 4 only) = `namelist.input_rain`: 42x42x41, dx=2000 m, `sr=10`, `mp_physics=1`,
     `sf_sfclay_physics=1`, `sf_surface_physics=1`, `fmoist_run=.true.`, `fmoist_interp=.true.`, `fmoist_dt=10`,
     `fire_fmc_read=0` (needs T2/PSFC > 0, `phys.F:531-543`). Shorten to 60 min.
   * Fire-off twins: each case with `ifire=0` (same grid, same `sr`) gives the atmosphere-only step.
3. Runs with the production binary (record its sha; 53327d25 or the phase 44 build if installed by then):
   fire on x2 (host-fallback repeat identity; this also tests whether host code can read a halo strip before the
   last `async(1)` unpack has finished, UNVERIFIED), fire off x1; `hill_simple` host ensemble: 3 members with a
   1-ULP perturbation of `THM` in `wrfinput_d01` (not `T`; memory note) for the tolerance envelope.
4. Timing breakdown: (a) mean/median s/step fire on minus fire off; (b) an instrumented track build
   (`MPI_Wtime` around each `fire_driver_phys` ifun pass, each `HALO_FIRE_*`, `fire_tendency`; printed every
   step to rsl) on `hill_big` 4 A100; (c) `nsys` with `--cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true`
   for 20 steps to count migrated bytes per 3-D field (UVM fault PC -> addr2line names the host routine).
Acceptance: all runs SUCCESS; host fallback repeat byte identical (if not: the halo race is real and is fixed first).

### Stage 1 (track `FDRV`): device-ready refactor, still host (~1 day)

No `!$acc` yet; numerics unchanged statement by statement.
* `fire_ros` takes the point values (`vx, vy, dzdxf, dzdyf, ischap, bbb, phiwc, betafl, r_0`) and `fire_advection`
  as arguments instead of `fp` (phys.F:1540-1670; caller core.F:2047); `heat_fluxes` and `set_fire_params` take
  explicit arrays; `fire_model`/`prop_ls_rk3` receive `grid%uf` etc. as plain dummies (no pointer actuals, no
  `grid%` in any kernel routine: trap 2). Delete the unused `speed_func` (core.F:2372).
* Module flags used in the loops copied to local scalars in the host routine (kernels capture them firstprivate);
  flags needed in `routine seq` code passed as arguments.
* Fuel/moisture tables (`weight, ichap, fgi, fgi_lh, fueldepthm, fueldens, savr, st, se, fuelmce, fmc_gw,
  drying_lag, ...`, scalars `fuelheat, fuelmc_g, fuelmc_g_lh, no_fuel_cat, nfuelcats`) get `!$acc declare create`
  and an `!$acc update device` at the end of `init_fuel_cats` (after the bcasts). `ksb(204)` becomes a module
  PARAMETER table (no per-thread array).
* Persistent scratch module (`module_fr_fire_scratch`, allocatable, grow-on-demand, phase 20/44 pattern) replaces
  the automatic arrays `lfn_out, tend, fuel_frac_burnt/end, ua, va, altw, altub, altvb, hgtu, hgtv, hfx, qfx,
  prop_heat, prop_smk, fmc_k, fmc_f, za`.
* `print_2d/3d_stats` split: NaN/Inf detection as one reduction (host now, device later) + crash with the same
  message; statistics only for `fire_print_msg>0`. `crash` calls inside loops -> error code + first index, crash
  after the loop with the same text.
* `interpolate_2d` rewritten as a fine-node gather that picks the sequential last writer.
Gate: fire-on wrfout **byte identical** to stage 0 host fallback on `hill_simple` (1 and 4 ranks) and `hill_big`
(4 ranks); fire-off production arms byte identical (below, G0). This proves the restructuring is exact before any
device code.

### Stage 2 (track `FCORE`): level set and fuel on the GPU (~3-4 days)

Kernels (`parallel loop gang vector collapse(2)` over the fire tile unless noted; `routine seq` for `select_*`,
`fire_ros`, `nearest`, `fuel_left_cell_1`):
* `prop_ls_rk3`: 3 stage-update kernels; `tend_ls`: `continue_at_boundary` as 1-D strip kernels (x, y, corners, in
  that order) + one stencil kernel with `reduction(max:tbound)`; halos unchanged (device pack).
* `reinit_ls_rk3`: init kernel, 3 x (`advance_ls_reinit` kernel + strip kernels), final `min` kernel.
* `tign_update` (+ boundary-guard flag `reduction(max:)`), `calc_flame_length`, ifun 5 copy, observed perimeter
  (`reduction(+:ignited)`), `ignite_fire` (`reduction(+:ignited) max:dmax min:dmin`; early time-window return stays
  on the host).
* `fuel_left`: one kernel over cells with the 2x2 sub-cell loop sequential in the original order; consistency
  flags; averaging kernel. Burnt update and `heat_fluxes` kernels. `sum_2d_cells` as per-atm-cell gather with the
  ir*jr sum in source order (bitwise) + the scaling loop.
* Residency: all fire-grid arrays live on the device; uf/vf still come from host `interpolate_atm2fire` (two fire
  arrays H->D per step) until stage 3.
Trap risks: (1) malloc: only scalar locals in `routine seq` callees (`tignf(2,2)` fixed size); check nvdisasm.
(3)/(4): `fire_ros` returns three by-reference outputs right after `nvx,nvy` stores; `select_weno*` swap locals
-> run the lost-store scanner; VOLATILE if a stale value shows. (5) `powf` (`umid**bbb`, `betafl**(-0.3)`,
`spdms**1.41`, `**0.46`), `expf` (fuel_left_cell_1), `sqrtf` (exact) and `x**2.0` (UNVERIFIED whether both
compilers emit `x*x`).
Gate: G1-G4 below on `hill_simple` 1/4 GPU and `hill_big` 4/8 GPU. Acceptance: repeat identity; oracle
attribution 0 with shared math + no FMA; whole-model within the host ensemble envelope.

### Stage 3 (track `FCPL`): atmosphere coupling on the GPU (~2 days)

* `interpolate_atm2fire`: `altw` (collapse 3), `altub/hgtu`, `altvb/hgtv` kernels; per atm column kernel for
  `ua`/`va` (k search as a loop with an exit flag instead of `goto`, `log` as before); edge copies; strip kernels
  for `continue_at_boundary(ua/va)`; `uah/vah` copy; two `interpolate_2d` gathers; `fire_lsm_zcoupling` kernel.
* `fire_tendency` (`fire_sfc_flx=0`): zero kernel (k to `min(kte+1,kde)`), hfx/qfx kernel (collapse 3, `exp`),
  tendency kernel; option check moved to the host before the kernels.
* `add_fire_tracer_emissions` (`fire_smk_scheme=0`): kernel over (j, i in `i_st..i_st` as upstream) with the
  ir x jr inner loop sequential; pass `tracer(ims,kms,jms,p_fire_smoke)` as an explicit 3-D dummy (trap 6).
* `print_3d_stats` on `rthfrten/rqvfrten` -> device NaN reduction.
After this stage no 3-D atmospheric field is touched on the host by fire (u_2, v_2, ph_2, phb, rho, z_at_w,
dz8w, mut, rthfrten, rqvfrten, tracer). Swap stages 2 and 3 if the stage 0 breakdown shows the 3-D migrations
cost more than the host level set.
Gate: as stage 2, plus the per-call oracle of `interpolate_atm2fire` and `fire_tendency` (`log`/`exp` differences).

### Stage 4 (track `FMOIST`): fuel moisture model (~1-1.5 days)

`advance_moisture` (atm grid, collapse(2) with the 5 classes sequential; T2/PSFC check as flag; `copy2old`;
`fmep` decay), `fuel_moisture` (per class: copy, `interpolate_z2fire` with the stage 1 gather, weighted sum in
class order), `set_fire_params` (per point; also used at init). Gate on the `rain` case (`fmoist_run=.true.`,
runs every 10 s) with the same G1-G4; plus `hill_simple` unchanged vs stage 3 (moisture off) byte identical.

### Stage 5 (track `COMBINED`): integration and install (~1-2 days)

All stages in one tree; full gate set; timing A/B (ABBA in one allocation, as phase 44) on `hill_big` 4 and 8 A100
and `hill_simple` 1 A100; install record. 7-day ocean/coast arms only if any file outside
`phys/module_fr_fire_*.F` changed (plan: none).

Total ESTIMATE: 9-12 working days.

## 7. Validation and gates

| gate | what | arms | pass |
|---|---|---|---|
| G0 fire off | production physics arms, port binary vs base binary (production tree rebuilt unchanged) | 5 km coast + ocean 4 A100 3 steps (phase 44 `gate.pbs`), CONUS 6 km 2 h 8 A100, 1 km 8 A100 `history_interval=20` | **byte identical** wrfout |
| G1 per-call oracle | in-model dual call: at chosen steps (before ignition, during ignition, active spread at 10/30/60 min) save the fire state, run the original host fire step (renamed copies of the 7 modules compiled without `-acc`), restore, run the port, compare every output the step hands back (lfn, tign_g, fuel_frac, fire_area, ros, flame_length, ros_front, burnt_area_dt, fgrnhfx/qfx, uf, vf, uah, vah, grnhfx/qfx, avg_fuel_frac, rthfrten, rqvfrten, fire_smoke, fmc_*); 1 and 4 ranks | `hill_simple`, `hill_big`, `rain` | variants as phase 44: `aa` (GPU vs GPU) 0; `hport` (port compiled for host vs original) 0; shared double-then-round math for exp/log/`**`/tanh (`tracks/MYJ/harness/cu_mathx.F90`) + FMA off both sides + host `-Mnovect` -> GPU vs host 0; `prod` max ULP per output reported |
| G2 repeat | same binary twice, fire on | `hill_simple` 1/4 GPU, `hill_big` 4/8 GPU, `rain` 1 GPU | byte identical wrfout (all frames) |
| G3 whole model vs host fallback | GPU port vs production host fallback (stage 0 output) | `hill_simple` 60 min (+3 THM 1-ULP host members), `hill_big` 30 min | every metric inside 1.5x the host-ensemble spread at every history time: burned area (sum fire_area*dxf*dyf), fire-front position (lfn=0 contour, Hausdorff distance), tign_g where both burned, domain-integrated GRNHFX, lowest-level theta and fire_smoke near the fire; ignition time at the ignition nodes equal within 1 dt; no NaN; same completion |
| G4 ideal run | `hill_simple` full 60 min on 1 and 4 GPU | | SUCCESS, fire spreads (burned area grows monotonically) |
| G5 timing | ABBA, fire on and off | `hill_big` 4/8 A100, `hill_simple` 1 A100 | report; fire-on overhead vs fire-off step |

Why not the 1-ULP rule: the level set is sign sensitive (`tign_update` tests `.not. lfn_out>0`, core.F:1809;
`ignite_fire` `.not. lfn_new>0`, core.F:214-217; `fuel_left_cell_1` `lfn>0` masks, core.F:689-696), so a 1-ULP
`powf`/`expf`/`logf` difference near the front flips a node and moves its ignition time by O(dt); the heat flux
then feeds back into the atmosphere. Expect `prod` first-order differences >1 ULP (same mechanism as MYJ/MYNN/
cumulus). The proposed acceptance is the GPU-vs-GPU exception (repeat identity + oracle attribution + G3
envelope), which needs the user's decision (open question 1).

## 8. Risks and open questions

Risks
1. Race in the original `interpolate_2d` overlap writes if ported naively (non-deterministic repeat runs). Stage 1
   gather with the last-writer rule removes it; G2 detects it.
2. Host-fallback halo race (UNVERIFIED): halo unpack is `async(1)` and only waited for at the next exchange
   (`c_code.c:1187,1245`); host fire code reads `grid%lfn` right after `HALO_FIRE_LFN_*`. Stage 0 repeat runs test
   it; the port removes host reads.
3. Atmosphere of the ideal case may not be fully on the GPU (open BCs, `sf_sfclay_physics=0`, `isfflx=1`,
   `tracer_opt=3`): UNVERIFIED; the fire-off twin measures it. It does not affect fire correctness but limits the
   measured speedup.
4. Trap 6 (`tracer(...,p_fire_smoke)` runtime index), trap 1 (automatic arrays: moved to scratch), trap 2 (no
   `grid%`/`fp%` in kernels), traps 3/4 (scanner), trap 5 (libm: unavoidable, oracle attributes it).
5. Small fire meshes underfill the A100 (`hill_simple`: 166k fire points, ~25 kernels/step): expect launch-bound
   behaviour; `hill_big` is the meaningful performance case.
6. No real-data fire case: WPS_GEOG on disk has `topo_gmted2010_30s` and `SRTM_topo_3s` but no fuel (LANDFIRE)
   data and no `GEOGRID.TBL.ARW_FIRE` setup; the WRF-SFIRE Yellowstone 1988 output referenced from
   `/glade/derecho/scratch/fzhao/3d_fire/data` (400x400 at 200 m, sr 5) belongs to another user, is not readable,
   and is the openwfm WRF-SFIRE/WRF-Chem 4.4 code, not this SFIRE. Whether `real.exe`/`wrf.exe` tolerate missing
   sub-grid fields with `fire_fuel_read=0` (flat ZSF) is UNVERIFIED.

Open questions for the user
1. Accept GPU-vs-GPU gating (G1 attribution + G2 + G3 envelope) for fire, as for Noah-MP, Thompson, cumulus and
   MYJ/MYNN? The 1-ULP first-order rule is not expected to hold (section 7).
2. Upstream defects found (none is a GPU issue): (a) `add_fire_tracer_emissions` loops `do i=i_st,i_st`
   (atm.F:81), so smoke is emitted only in the first column of each row; (b) the Truncated Gaussian heat/smoke
   release (`fire_sfc_flx=1`, `fire_smk_scheme=1`) uses uninitialised `z_w` (atm.F:257,266,347), `canqfx` instead
   of `canhfx` (atm.F:262), and passes `prop_heat(its:ite,...)` to a dummy declared `(i_st:i_en,...)`;
   (c) the ignition-failure check (driver.F:975-995) can never fire. Port bug-for-bug (keeps G1 at 0) and fix in a
   separate step, or fix now?
3. Firebrand spotting and CFBM out of scope: agreed?
4. Is a real-data fire case wanted later (needs fuel data and WPS fire geogrid), or are the ideal cases enough?
5. Base binary: production 53327d25, or the phase 44 build once it is installed?

## 9. Facts that differ from the task context

* `ifire=1` is not legacy SFIRE: it selects CFBM (`fire_behavior`), which this make build rejects at
  `start_em.F:2304`. Legacy SFIRE is `ifire=2` only.
* `phys/fire_behavior` is present on disk but not initialised as a submodule and not compiled (CMake-only option).
* `module_fire_emis.F` is the Thompson aerosol-aware smoke emission, not part of WRF-Fire.
* Fire mesh arrays are Registry dimension `*i*j` (sub-grid), not `{ij}`.
* Fire halos already run as device pack/unpack kernels in this port; they need residency, not new MPI code.
* With default namelists the fire step has no MPI reductions; the shipped em_fire namelists turn debug
  reductions on (`fire_print_msg=1`).
