# Combined RRTMG-residency / Noah-MP GPU fixture provenance

WRFROOT is `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`. All source locations below are relative to WRFROOT.
Created by source inspection only; no WRF source was edited and WRF was neither built nor run.

## Parents and merge policy

- **radiation half:** `/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/perf/perf_grid400.5835096.casper-pbs/run_01_P/namelist.input`
- **land half:** `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w7_gates/model_fixtures/fix4_land_2x2/namelist.input`
- **new:** an explicit fixture decision, even if its numerical value happens to occur in a parent.

The radiation parent supplies radiation/microphysics options and the base namelist.
The land parent supplies `sf_surface_physics=4`, all four soil/snow/radiation layer counts,
its complete 40-key `&noah_mp` block, and keys absent from the radiation parent.
Every physics and dynamics key in either parent is retained. Where those groups overlap,
radiation values win except the explicitly selected land surface/layer settings and `radt`.
Every assignment has one scalar value; the first domain value is used when importing a list.
The grid is 100 x 100 x 100, dx=dy=100 m, ztop=2000 m, dt=1 s, with a 2 x 2 MPI decomposition,
one domain, periodic x/y, ideal case 9, and all-land selector 1. The run starts at the
radiation parent's 12:00:00 and ends at 12:00:20; duration and end timestamp agree.
History is every 20 seconds and restart is false. `input_from_file=.false.` is retained
for the ideal case. `num_land_cat=21` is retained; it does **not** select LLANDUSE.

## Radiation cadence, derived from source

The requested case-insensitive STEPRA search in `share/` and `dyn_em/` found the `phy_init`
call in `dyn_em/start_em.F:1033`, including `grid%stepra` at line 1050, and the radiation
call in `dyn_em/module_first_rk_step_part1.F:273,295`. Following the initialization call
reaches `phys/module_physics_init.F:1497` (`CALL ra_init(...)`), whose routine begins at 2159.
The exact conversion lines are:

`phys/module_physics_init.F:2276`:
```fortran
    STEPRA = nint(RADT*60./DT)
```
`phys/module_physics_init.F:2277`:
```fortran
    STEPRA = max(STEPRA,1)
```

Choose **`radt=0` minutes**. With DT=1 s, NINT(0*60/1)=0 and MAX(0,1)=1.
Zero is explicitly handled by `phys/module_radiation_driver.F:1133-1136`:
```fortran
   IF ( ( .NOT. decided ) .AND. &
        ( ( radt .EQ. 0. ) .OR. ( stepra .EQ. 1 ) ) ) THEN
      run_param   = .TRUE.
      decided     = .TRUE.
```
The first step also fires at lines 1127-1130, and the radiation block tests `run_param`
at line 1211. Thus all 20 integration timesteps are scheduled for radiation, permitting
state retention between successive calls. This is a static cadence proof, not a claim
that a run or retained-state correctness test has occurred. The parent's `radt=1` would
produce STEPRA=60 and only the initial call in this 20-second window.

`time_step_sound=6` and the radiation parent's two-line stability comment are retained.
The exact automatic rule at `dyn_em/solve_em.F:462` is:
```fortran
       num_sound_steps = max ( 2 * ( INT (300. * grid%dt /  spacing             - 0.01 ) + 1 ), 4 )
```
At dt=1 and spacing=100: MAX(2*(INT(2.99)+1),4)=6. The parent comment records that 4
blew up in three steps; this task did not repeat that experiment.

## What the checker proves and what remains external

The separate `NoahmpGpuCapabilityMod.F90` file does not exist in this tree. The full
predicate was read in `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:12-147`, including every early return.
The full radiation assignment and rejection clauses were read at `phys/module_radiation_driver.F:1191-1209`.
The checker contains one entry for every Noah-MP early return, including redundant
positive fallback controls, and every radiation conjunction/optional-argument rejection.
Its last two booleans are the **namelist projection** of those predicates. A TRUE result
means all evaluated namelist requirements pass. `NOT_NAMELIST_DERIVED` entries have their
own counts, are excluded from PASS and the boolean conjunction, and remain obligations
for the actual build/runtime. A namelist alone cannot logically prove those live predicates.

The checker uses only Python's standard library and its embedded condition/default
snapshot. It reads only argv[1], not WRF source, a WRF executable, environment variables,
or Registry files. Qualified group/key parsing prevents an option in the wrong group
from masquerading as the requested option. Comma-separated domain values use the first
value; trailing commas, inline comments, booleans, quoted strings and N*value repeats
are supported. Ordinary input/parse errors print FAIL, end with two FALSE summaries,
and still exit 0, as do predicate mismatches. No process exit status encodes eligibility.

- **Radiation build envelope:** `phys/module_radiation_driver.F:1192` requires EM_CORE=1, WRF_CHEM=0, WRF_CMAQ=0.
  These are preprocessor definitions, not namelist settings; neither build arm was inspected
  as a compiled executable in this task.
- **Tile count:** `numtiles_x=numtiles_y=1` explicitly determines one tile by
  `frame/module_tiles.F:363-365`, with `tile_sz_x=tile_sz_y=0` defaults from
  `Registry/Registry.EM_COMMON:2347-2348`. The plain `numtiles=1` default is insufficient
  because OpenMP and WRF_NUM_TILES can replace it at `frame/module_tiles.F:271-285`.
  Explicit axis counts override that total, and bypass WRF_NUM_TILES_X/Y fallback.
- **Vertical bound:** `phys/module_radiation_driver.F:1197` requires kts=1. The EM caller passes k_start at
  `dyn_em/module_first_rk_step_part1.F:373`; `dyn_em/solve_em.F:306` sets k_start=kps.
  The live vertical patch must begin at 1. The 2 x 2 MPI layout is horizontal; the
  checker does not observe the resulting runtime patch.
- **Moisture flags and optional fields:** all four F_Q arguments are supplied at
  `dyn_em/module_first_rk_step_part1.F:419-425`. Their presence remains a source/caller
  obligation (`phys/module_radiation_driver.F:1204-1207`). WSM6's package activates qv, qc, qi and qs at
  `Registry/Registry.EM_COMMON:3077`, providing the namelist proof for their truth values
  at `phys/module_radiation_driver.F:1205`, conditional on generated scalar indices matching the Registry.
  QI_BL is supplied independently of bl_pbl_physics at
  `dyn_em/module_first_rk_step_part1.F:412`; its presence is checked at `phys/module_radiation_driver.F:1209`.
- **Radiation name mapping:** `solar_opt_local` comes from optional `solar_opt`, supplied
  as `config_flags%solar_diagnostics` at `dyn_em/module_first_rk_step_part1.F:288`.
  That key belongs to **&diags**, with its actual default in `Registry/registry.solar_fields:5`;
  the fixture sets it explicitly to avoid incorrectly attributing its default to EM_COMMON.
  `sw_eclipse` is `ra_sw_eclipse` at caller line 486. `icloud_cu` is a **derived** Registry
  member (`Registry/Registry.EM_COMMON:2642`), not a namelist key. The checker derives it
  from cu_physics and cu_rad_feedback using `phys/module_physics_init.F:1194-1206`.
  With cu_physics=0 it stays zero. It never invents solar_opt, sw_eclipse or icloud_cu keys.
- **Noah-MP allocation/identity:** early returns at `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:23,29,40-42` require allocated
  XLAND, XICE, SEAICE and IVGTYP and recognition of XLAND's live allocation identity.
  Allocation sites are `phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:45,49,50,70`.
  `phys/module_surface_driver.F:3325` passes `NoahmpIOdom(inest)`. These are runtime
  facts, not values in a namelist.
- **Noah-MP OpenMP:** `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:34` requires the calling team to have at most one thread
  when OpenMP is compiled in. Launch with OMP_NUM_THREADS=1 per MPI rank and no nested
  team overrides; no namelist assignment can guarantee the actual team size.
- **WRF_HYDRO:** `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:35-39,87,102` requires this preprocessor macro to be **undefined**
  (even defining it as 0 would enter #ifdef). It cannot be disabled by a namelist.
- **Land metadata:** ideal_case=9 and sf_surface_physics=4 enter the initializer branch
  at `dyn_em/module_initialize_ideal.F:667-672`, which sets MMINLU='USGS'.
  `phys/noahmp/drivers/wrf/NoahmpWRFinitMod.F90:200` maps that metadata to LLANDUSE;
  `NoahmpWRFmainMod.F90:510` refreshes it from the caller. LLANDUSE checks at
  `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:88,101` are reported as external, even though the initializer predicts USGS.
- **Land categories:** `noah_ideal_is_water` at `dyn_em/module_initialize_ideal.F:1994-2008` returns false for
  selector 1; `noah_ideal_is_seaice` at lines 2013-2024 also returns false. Thus
  `dyn_em/module_initialize_ideal.F:1827-1830,1849` sets XLAND=1, LU_INDEX=18, IVGTYP=18, ISLTYP=8, XICE=0.
  `phys/noahmp/parameters/NoahmpTable.TBL:43,46,50` gives USGS urban=1, ice=24,
  URBTYPE_beg=50. Category 18 is neither urban nor glacier. Live field/table comparisons
  at `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:48-59,84-86,103-105` still determine has_urban, has_glacier and has_seaice.
  Selectors 6 and 7 produce sea ice and are forbidden for this fixture.
- **SEAICE detail:** the predicate also checks a separate IO SEAICE field, not just XICE.
  `phys/noahmp/drivers/wrf/NoahmpIOVarInitMod.F90:645` initializes it to undefined_real,
  which is -9999.0 in `phys/noahmp/utility/Machine.F90:22`. The WRF main mapping has no
  SEAICE assignment. The sentinel is not positive, but it must not be described as
  a namelist-derived SEAICE=0; any live positive SEAICE would reject capability.
- **Noah-MP dimension mapping:** NSOIL is copied from WRF at
  `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:479`. NSNOW=3 and NUMRAD=2 are initialized
  IO-type members at `phys/noahmp/drivers/wrf/NoahmpIOVarType.F90:685,372`. The checker
  verifies the corresponding namelist dimensions agree with those fixed interface
  dimensions; the sum condition also verifies num_snso_layers consistency. The option
  mappings are at `NoahmpWRFmainMod.F90:482-511`; inactive SNICAR and noahmp_output
  values are read directly from model_config_rec by `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:134-145`.

## Every emitted namelist key

Source constraints refer to the required acceptance value, including the negation of
an early-return condition. Entries marked not predicate-constrained still preserve
parent settings or implement the user's grid/run/cadence requirements.

| Key (group.key) | Value | Parent | Predicate requirement / source |
| --- | --- | --- | --- |
| `time_control.run_days` | `0` | radiation half | not predicate-constrained |
| `time_control.run_hours` | `0` | radiation half | not predicate-constrained |
| `time_control.run_minutes` | `0` | land half | not predicate-constrained |
| `time_control.run_seconds` | `20` | land half | not predicate-constrained |
| `time_control.start_year` | `1` | radiation half | not predicate-constrained |
| `time_control.start_month` | `1` | radiation half | not predicate-constrained |
| `time_control.start_day` | `1` | radiation half | not predicate-constrained |
| `time_control.start_hour` | `12` | radiation half | not predicate-constrained |
| `time_control.start_minute` | `0` | radiation half | not predicate-constrained |
| `time_control.start_second` | `0` | radiation half | not predicate-constrained |
| `time_control.end_year` | `1` | radiation half | not predicate-constrained |
| `time_control.end_month` | `1` | radiation half | not predicate-constrained |
| `time_control.end_day` | `1` | radiation half | not predicate-constrained |
| `time_control.end_hour` | `12` | radiation half | not predicate-constrained |
| `time_control.end_minute` | `0` | new | not predicate-constrained |
| `time_control.end_second` | `20` | new | not predicate-constrained |
| `time_control.interval_seconds` | `600` | radiation half | not predicate-constrained |
| `time_control.input_from_file` | `.false.` | radiation half | not predicate-constrained |
| `time_control.history_interval_s` | `20` | land half | not predicate-constrained |
| `time_control.frames_per_outfile` | `1` | radiation half | not predicate-constrained |
| `time_control.restart` | `.false.` | radiation half | not predicate-constrained |
| `time_control.io_form_history` | `2` | radiation half | not predicate-constrained |
| `time_control.io_form_restart` | `2` | radiation half | not predicate-constrained |
| `time_control.io_form_input` | `2` | radiation half | not predicate-constrained |
| `time_control.io_form_boundary` | `2` | radiation half | not predicate-constrained |
| `time_control.ignore_iofields_warning` | `.false.` | radiation half | not predicate-constrained |
| `time_control.debug_level` | `0` | radiation half | not predicate-constrained |
| `time_control.history_interval_m` | `0` | land half | not predicate-constrained |
| `time_control.restart_interval_m` | `60` | land half | not predicate-constrained |
| `domains.time_step` | `1` | radiation half | not predicate-constrained |
| `domains.use_adaptive_time_step` | `.false.` | radiation half | not predicate-constrained |
| `domains.max_dom` | `1` | radiation half | single domain `id==1` (`phys/module_radiation_driver.F:1197`) |
| `domains.e_we` | `100` | land half | not predicate-constrained |
| `domains.e_sn` | `100` | land half | not predicate-constrained |
| `domains.e_vert` | `100` | radiation half | not predicate-constrained |
| `domains.dx` | `100.0` | radiation half | not predicate-constrained |
| `domains.dy` | `100.0` | radiation half | not predicate-constrained |
| `domains.ztop` | `2000` | land half | not predicate-constrained |
| `domains.grid_id` | `1` | radiation half | single domain `id==1` (`phys/module_radiation_driver.F:1197`) |
| `domains.parent_id` | `0` | radiation half | not predicate-constrained |
| `domains.i_parent_start` | `1` | radiation half | not predicate-constrained |
| `domains.j_parent_start` | `1` | radiation half | not predicate-constrained |
| `domains.parent_grid_ratio` | `1` | radiation half | not predicate-constrained |
| `domains.parent_time_step_ratio` | `1` | radiation half | not predicate-constrained |
| `domains.feedback` | `0` | radiation half | not predicate-constrained |
| `domains.smooth_option` | `0` | radiation half | not predicate-constrained |
| `domains.nproc_x` | `2` | radiation half | not predicate-constrained |
| `domains.nproc_y` | `2` | radiation half | not predicate-constrained |
| `domains.num_metgrid_levels` | `100` | radiation half | not predicate-constrained |
| `domains.num_metgrid_soil_levels` | `4` | radiation half | not predicate-constrained |
| `domains.time_step_fract_num` | `0` | land half | not predicate-constrained |
| `domains.time_step_fract_den` | `1` | land half | not predicate-constrained |
| `domains.s_we` | `1` | land half | not predicate-constrained |
| `domains.s_sn` | `1` | land half | not predicate-constrained |
| `domains.s_vert` | `1` | land half | not predicate-constrained |
| `domains.numtiles_x` | `1` | new | derives `num_tiles==1` (`phys/module_radiation_driver.F:1197`; `frame/module_tiles.F:363-365`) |
| `domains.numtiles_y` | `1` | new | derives `num_tiles==1` (`phys/module_radiation_driver.F:1197`; `frame/module_tiles.F:363-365`) |
| `physics.mp_physics` | `6` | radiation half | `mp_physics == 6` (`phys/module_radiation_driver.F:1194`); WSM6 activates F_QV/F_QC/F_QI/F_QS (`phys/module_radiation_driver.F:1205`; `Registry/Registry.EM_COMMON:3077`) |
| `physics.ra_lw_physics` | `4` | radiation half | `ra_lw_physics == 4` (`phys/module_radiation_driver.F:1193`) |
| `physics.ra_sw_physics` | `4` | radiation half | `ra_sw_physics == 4` (`phys/module_radiation_driver.F:1194`) |
| `physics.radt` | `0` | new | not predicate-constrained |
| `physics.sf_sfclay_physics` | `1` | radiation half | not predicate-constrained |
| `physics.sf_surface_physics` | `4` | land half | `sf_surface_physics != 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:90`); `sf_surface_physics == 4` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:95`) |
| `physics.bl_pbl_physics` | `0` | radiation half | not predicate-constrained |
| `physics.cu_physics` | `0` | radiation half | derives `icloud_cu=0` (`phys/module_radiation_driver.F:1196`; `phys/module_physics_init.F:1194-1206`) |
| `physics.isfflx` | `1` | radiation half | not predicate-constrained |
| `physics.num_soil_layers` | `4` | land half | `num_soil_layers != 5` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:89`); `num_soil_layers == 4` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:96`); `NSOIL+NSNOW==7`, consistent combined dimension (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:98`) |
| `physics.icloud` | `1` | radiation half | `icloud == 1` (`phys/module_radiation_driver.F:1195`) |
| `physics.cldovrlp` | `2` | radiation half | not predicate-constrained |
| `physics.rrtmg_irng` | `0` | radiation half | not predicate-constrained |
| `physics.idcor` | `0` | radiation half | not predicate-constrained |
| `physics.use_mp_re` | `1` | radiation half | not predicate-constrained |
| `physics.do_radar_ref` | `1` | radiation half | not predicate-constrained |
| `physics.ideal_xland` | `1` | radiation half | initializer evidence for external `has_urban/has_glacier/has_seaice==false` and `LLANDUSE==USGS` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:84-88,101-105`; `dyn_em/module_initialize_ideal.F:667-697,1827-1849,1994-2024); fixture-specific sufficient choice |
| `physics.surface_input_source` | `3` | radiation half | not predicate-constrained |
| `physics.num_land_cat` | `21` | radiation half | not predicate-constrained |
| `physics.sf_urban_physics` | `0` | radiation half | `sf_urban_physics != 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:83`); `sf_urban_physics == 0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:100`) |
| `physics.isftcflx` | `0` | radiation half | not predicate-constrained |
| `physics.ifsnow` | `1` | radiation half | not predicate-constrained |
| `physics.bldt` | `0` | land half | not predicate-constrained |
| `physics.cudt` | `0` | land half | not predicate-constrained |
| `physics.num_snow_layers` | `3` | land half | `num_snow_layers == 3` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:97`); `NSOIL+NSNOW==7`, consistent combined dimension (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:98`) |
| `physics.num_snso_layers` | `7` | land half | `NSOIL+NSNOW==7`, consistent combined dimension (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:98`) |
| `physics.num_radn_layers` | `2` | land half | `num_radn_layers == 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:99`) |
| `noah_mp.dveg` | `4` | land half | `dveg != 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:66`); `dveg == 4` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:106`) |
| `noah_mp.opt_crs` | `1` | land half | `opt_crs != 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:81`); `opt_crs == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:107`) |
| `noah_mp.opt_btr` | `1` | land half | `opt_btr == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:108`) |
| `noah_mp.opt_runsrf` | `3` | land half | `opt_runsrf != 5` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:67`); `opt_runsrf != 6` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:68`); `opt_runsrf != 7` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:69`); `opt_runsrf != 8` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:70`); `opt_runsrf == 3` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:109`) |
| `noah_mp.opt_runsub` | `3` | land half | `opt_runsub != 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:71`); `opt_runsub != 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:72`); `opt_runsub != 5` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:73`); `opt_runsub == 3` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:110`) |
| `noah_mp.opt_compact` | `2` | land half | `opt_compact != 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:79`); `opt_compact == 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:111`) |
| `noah_mp.opt_tksno` | `1` | land half | `opt_tksno == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:112`) |
| `noah_mp.opt_scf` | `1` | land half | `opt_scf != 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:78`); `opt_scf == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:113`) |
| `noah_mp.opt_wetland` | `0` | land half | `opt_wetland != 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:74`); `opt_wetland == 0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:114`) |
| `noah_mp.opt_sfc` | `1` | land half | `opt_sfc != 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:80`); `opt_sfc == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:115`) |
| `noah_mp.opt_frz` | `1` | land half | `opt_frz != 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:82`); `opt_frz == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:116`) |
| `noah_mp.opt_inf` | `1` | land half | `opt_inf == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:117`) |
| `noah_mp.opt_rad` | `3` | land half | `opt_rad == 3` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:118`) |
| `noah_mp.opt_alb` | `2` | land half | `opt_alb != 3` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:64`); `opt_alb != 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:77`); `opt_alb == 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:119`) |
| `noah_mp.opt_snf` | `1` | land half | `opt_snf == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:120`) |
| `noah_mp.opt_tbot` | `2` | land half | `opt_tbot == 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:121`) |
| `noah_mp.opt_stc` | `1` | land half | `opt_stc == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:122`) |
| `noah_mp.opt_gla` | `1` | land half | `opt_gla == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:123`) |
| `noah_mp.opt_rsf` | `1` | land half | `opt_rsf == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:124`) |
| `noah_mp.opt_soil` | `1` | land half | `opt_soil == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:125`) |
| `noah_mp.opt_pedo` | `1` | land half | `opt_pedo == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:126`) |
| `noah_mp.opt_crop` | `0` | land half | `opt_crop != 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:65`); `opt_crop == 0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:127`) |
| `noah_mp.opt_irr` | `0` | land half | `opt_irr != 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:76`); `opt_irr == 0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:128`) |
| `noah_mp.opt_irrm` | `0` | land half | `opt_irrm == 0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:129`) |
| `noah_mp.opt_infdv` | `0` | land half | `opt_infdv == 0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:130`) |
| `noah_mp.opt_tdrn` | `0` | land half | `opt_tdrn != 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:75`); `opt_tdrn == 0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:131`) |
| `noah_mp.soiltstep` | `0.0` | land half | `soiltstep == 0.0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:132`) |
| `noah_mp.noahmp_acc_dt` | `0.0` | land half | `noahmp_acc_dt == 0.0` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:133`) |
| `noah_mp.noahmp_output` | `1` | land half | `noahmp_output == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:134`) |
| `noah_mp.snicar_bandnumber_opt` | `1` | land half | `snicar_bandnumber_opt == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:135`) |
| `noah_mp.snicar_solarspec_opt` | `1` | land half | `snicar_solarspec_opt == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:136`) |
| `noah_mp.snicar_snowoptics_opt` | `3` | land half | `snicar_snowoptics_opt == 3` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:137`) |
| `noah_mp.snicar_dustoptics_opt` | `1` | land half | `snicar_dustoptics_opt == 1` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:138`) |
| `noah_mp.snicar_rtsolver_opt` | `2` | land half | `snicar_rtsolver_opt == 2` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:139`) |
| `noah_mp.snicar_snowshape_opt` | `3` | land half | `snicar_snowshape_opt == 3` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:140`) |
| `noah_mp.snicar_use_aerosol` | `.true.` | land half | `snicar_use_aerosol == .true.` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:141`) |
| `noah_mp.snicar_snowbc_intmix` | `.true.` | land half | `snicar_snowbc_intmix == .true.` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:142`) |
| `noah_mp.snicar_snowdust_intmix` | `.false.` | land half | `snicar_snowdust_intmix == .false.` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:143`) |
| `noah_mp.snicar_use_oc` | `.false.` | land half | `snicar_use_oc == .false.` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:144`) |
| `noah_mp.snicar_aerosol_readtable` | `.true.` | land half | `snicar_aerosol_readtable == .true.` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:145`) |
| `dynamics.hybrid_opt` | `0` | radiation half | not predicate-constrained |
| `dynamics.w_damping` | `0` | radiation half | not predicate-constrained |
| `dynamics.diff_opt` | `2` | radiation half | not predicate-constrained |
| `dynamics.km_opt` | `2` | radiation half | not predicate-constrained |
| `dynamics.damp_opt` | `0` | radiation half | not predicate-constrained |
| `dynamics.non_hydrostatic` | `.true.` | radiation half | not predicate-constrained |
| `dynamics.moist_adv_opt` | `1` | radiation half | not predicate-constrained |
| `dynamics.scalar_adv_opt` | `1` | radiation half | not predicate-constrained |
| `dynamics.tke_adv_opt` | `1` | radiation half | not predicate-constrained |
| `dynamics.h_mom_adv_order` | `5` | radiation half | not predicate-constrained |
| `dynamics.v_mom_adv_order` | `3` | radiation half | not predicate-constrained |
| `dynamics.h_sca_adv_order` | `5` | radiation half | not predicate-constrained |
| `dynamics.v_sca_adv_order` | `3` | radiation half | not predicate-constrained |
| `dynamics.time_step_sound` | `6` | radiation half | not predicate-constrained |
| `dynamics.base_temp` | `290.0` | radiation half | not predicate-constrained |
| `dynamics.use_baseparam_fr_nml` | `.true.` | radiation half | not predicate-constrained |
| `dynamics.rk_ord` | `3` | land half | not predicate-constrained |
| `dynamics.zdamp` | `5000.` | land half | not predicate-constrained |
| `dynamics.dampcoef` | `0.1` | land half | not predicate-constrained |
| `dynamics.khdif` | `1.` | land half | not predicate-constrained |
| `dynamics.kvdif` | `1.` | land half | not predicate-constrained |
| `dynamics.c_s` | `0.18` | land half | not predicate-constrained |
| `dynamics.c_k` | `0.10` | land half | not predicate-constrained |
| `dynamics.mix_isotropic` | `1` | land half | not predicate-constrained |
| `dynamics.smdiv` | `0.1` | land half | not predicate-constrained |
| `dynamics.emdiv` | `0.01` | land half | not predicate-constrained |
| `dynamics.epssm` | `0.1` | land half | not predicate-constrained |
| `dynamics.tke_heat_flux` | `0.24` | land half | not predicate-constrained |
| `dynamics.mix_full_fields` | `.true.` | land half | not predicate-constrained |
| `dynamics.pert_coriolis` | `.true.` | land half | not predicate-constrained |
| `dynamics.use_theta_m` | `1` | land half | not predicate-constrained |
| `bdy_control.periodic_x` | `.true.` | radiation half | not predicate-constrained |
| `bdy_control.periodic_y` | `.true.` | radiation half | not predicate-constrained |
| `bdy_control.open_xs` | `.false.` | radiation half | not predicate-constrained |
| `bdy_control.open_xe` | `.false.` | radiation half | not predicate-constrained |
| `bdy_control.open_ys` | `.false.` | radiation half | not predicate-constrained |
| `bdy_control.open_ye` | `.false.` | radiation half | not predicate-constrained |
| `bdy_control.specified` | `.false.` | radiation half | not predicate-constrained |
| `bdy_control.nested` | `.false.` | radiation half | not predicate-constrained |
| `bdy_control.symmetric_xs` | `.false.` | land half | not predicate-constrained |
| `bdy_control.symmetric_xe` | `.false.` | land half | not predicate-constrained |
| `bdy_control.symmetric_ys` | `.false.` | land half | not predicate-constrained |
| `bdy_control.symmetric_ye` | `.false.` | land half | not predicate-constrained |
| `ideal.ideal_case` | `9` | radiation half | initializer evidence for external `has_urban/has_glacier/has_seaice==false` and `LLANDUSE==USGS` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:84-88,101-105`; `dyn_em/module_initialize_ideal.F:667-697,1827-1849,1994-2024); fixture-specific sufficient choice |
| `diags.solar_diagnostics` | `0` | new | `solar_diagnostics == 0` (`phys/module_radiation_driver.F:1195`) |
| `namelist_quilt.nio_tasks_per_group` | `0` | radiation half | not predicate-constrained |
| `namelist_quilt.nio_groups` | `1` | radiation half | not predicate-constrained |

## Dropped keys and empty groups

| Key | Parent | Reason |
| --- | --- | --- |
| `time_control.iofields_filename` | radiation half | Explicit user prohibition: campaign-local iofields.txt is not part of these fixtures. |

No &physics or &dynamics keys were dropped. The land parent's empty &fdda and &grib2
groups contained no keys and were omitted. Comma-list elements for domains 2 and 3
were not copied because max_dom=1; their keys remain as scalar assignments.
`ignore_iofields_warning` remains at the radiation parent's false value, although
no iofields_filename is set. End time and radt changes are replacements, not dropped keys.

## Null control: actual diff output

The null file was made from the complete combo text by replacing only the two radiation
scheme lines. A parsed-key comparison and byte-level line comparison confirm all other
bytes are identical. The actual command (diff returns 1 for these expected differences):

```sh
diff fixtures/combo_2x2/namelist.input fixtures/null_rad_2x2/namelist.input
```

```diff
66,67c66,67
<  ra_lw_physics                       = 4,
<  ra_sw_physics                       = 4,
---
>  ra_lw_physics                       = 0,
>  ra_sw_physics                       = 0,
```

With both schemes zero, the radiation predicate is false while every Noah-MP namelist
condition is unchanged. Identical output between build arms is the intended future
runtime gate; it was not measured during this source-only task.

## Source snapshots (SHA-256)

These identify the read sources used for line citations and defaults, not a new build.

| File | SHA-256 |
| --- | --- |
| `/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/perf/perf_grid400.5835096.casper-pbs/run_01_P/namelist.input` | `4732f449d7a11f38211c18f8b49beb5307a58d8746047603daa46366e95c6537` |
| `diagnostics/noahmp_port/w7_gates/model_fixtures/fix4_land_2x2/namelist.input` | `2c5782debe652fe2a45b6e83c4dc77c5cb4267357e098bf09ba4ffc87b235b66` |
| `phys/module_radiation_driver.F` | `abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a` |
| `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90` | `3b9793d66b355bd11655d1700c241db57a8264668b47aa8aaa4a446e8dcd1c37` |
| `Registry/Registry.EM_COMMON` | `3fbe3500cb1cf1830b8425fc5dd2d1ec3a5c31526b36c7e5dbd2215fea6f488d` |
| `Registry/registry.solar_fields` | `40254d5deeb59d247b977de121d092ff7a8f4e180255f82251fb1320967d78f5` |
| `phys/module_physics_init.F` | `df49fe763e3458f5c01a6e29504fd77bb2419d267527a89092ae9623fb664ff1` |
| `dyn_em/module_initialize_ideal.F` | `7cba6aeaea4d5bc7edbef46be01a20b9ee0c09f9ddeeee59aa68d29b23508f69` |
| `frame/module_tiles.F` | `013f0c692f067d08e025d487f3fb1e48a815b1731f856de33097132ef6f7e0ba` |

The table contains 171 keys. All 27 physics and 31 dynamics parent-union keys are retained.
