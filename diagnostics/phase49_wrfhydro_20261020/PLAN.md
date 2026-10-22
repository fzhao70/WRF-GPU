# Phase 49: coupled WRF/WRF-Hydro on the GPU — porting plan (2026-10-20)

Branch `phase49_wrfhydro` (from d10a13d9b). Static survey only: no source edited, nothing built or run.
Line numbers are for the repository working tree (`hydro/` is identical in the production build tree
`real_case_multires_derecho_build/build/WRFV4.8.0/hydro`, which contains no objects). UNVERIFIED marks
anything not checked against a file or a run.

## 0. Review and revisions (2026-10-20, reviewer; supersedes conflicting text below)

Checked against the files: `export WRF_HYDRO=0` (`real_case_multires_derecho_build/environment.sh:53`); 0 `-DWRF_HYDRO`
in `configure.wrf`; no `hydro/macros` in the build tree; Noah-MP `compiled_wrf_hydro=.true.` under `#ifdef WRF_HYDRO`
(`NoahmpGpuDriverMod.F90:64-67` in the COMBINED2 tree; the plan's 54-58 is the production-tree line); Noah LSM
`NOAH_USE_GPU=.FALSE.` under `WRF_HYDRO` (`module_sf_noahdrv.F:816-820`); single call site
`module_first_rk_step_part1.F:1145`. All as stated.

Revisions:
1. **Base tree** = phase 44 COMBINED2 (the install candidate, as for phases 46-48), not 53327d25; the hydro binary
   is separate (`tracks/PORT/bin/wrf_hydro.exe`), never staged into production.
2. **Direct port (user 2026-10-20):** stages H1 (Noah-MP GPU under WRF_HYDRO), H2 (coupling copies, disaggregation/
   aggregation, device halo pack/unpack), H3 (subsurface), H4 (overland) are written together in one track `PORT`
   and built with H0b flags (WRF's `-acc -gpu=mem:managed` for the hydro library, so `RT_DOMAIN` arrays are managed).
   H0a (upstream `-Kieee` host build) is built from the same source with the GPU code compiled out only if needed as
   a reference. H5/H6 (channel, GW) stay host.
3. **Defaults for open questions:** hydro arms use `nio_tasks_per_group=0` (no communicator patch); fixed dt; single
   domain; Noah LSM + hydro stays host (Noah-MP only); no "call hydro every N steps" option (not upstream);
   test domain = synthetic Fulldom from the coastal 5 km geo_em (T1/T1w) first.
4. **USGS-only Noah-MP envelope** is kept; the synthetic Fulldom is built for the USGS coastal case, so the GPU path
   is exercised.

* **WRF-Hydro is not in production `53327d25`.** The build never sets `WRF_HYDRO`: `environment.sh:53` exports
  `WRF_HYDRO=0`, the frozen `configure.wrf` has `ENVCOMPDEFS = -DPNETCDF_QUILT=1` (no `-DWRF_HYDRO`), and
  `build/WRFV4.8.0/hydro` has no `macros`, no `.o`, no `lib/libHYDRO.a`.
* **A hydro build must be a second binary (`wrf_hydro.exe`), not production.** A `WRF_HYDRO` binary (a) reads
  `hydro.namelist` at the first LSM step and stops if it is missing (`hydro/OrchestratorLayer/config.F90:706-711`),
  (b) cannot switch routing off cleanly (section 2.4), (c) deadlocks with quilt I/O servers (section 2.3), and
  (d) sends **all of Noah-MP and all of Noah LSM to the host** (section 2.5).
* **The first step that pays is not in `hydro/` at all**: it is the Noah-MP GPU path under `WRF_HYDRO`
  (Stage 1). Today a hydro build runs Noah-MP on the host every step.
* **Routing scope.** Disaggregation/aggregation, subsurface and overland routing are 2-D sweeps on the fine
  routing grid (`AGGFACTRT`^2 x the LSM grid) and are GPU-friendly after two rewrites (scatter-add -> ordered
  gather; scalar accumulators -> ordered reductions). Channel routing (gridded diffusive wave or reach
  Muskingum-Cunge), lakes/reservoirs (polymorphic), groundwater buckets (basin sums) and all hydro I/O stay on
  the host.
* **No WRF-Hydro domain exists on disk** (section 5). The cheapest valid case is a synthetic `Fulldom_hires.nc`
  built from the `geo_em.d01.nc` we already have (coastal 5/2.5/1 km, USGS) plus the CONUS 6 km geo_em.

## 2. Build feasibility

### 2.1 How WRF_HYDRO enters a normal WRF build

| step | file:line | what it does |
|---|---|---|
| configure | `configure:429-435` | env `WRF_HYDRO=1` -> appends `-DWRF_HYDRO` to compile flags (goes to `ENVCOMPDEFS`) |
| configure | `arch/Config.pl:892-894` | env `WRF_HYDRO=1` -> `cd hydro; ./wrf_hydro_config "<arch string>" dmpar` |
| hydro config | `hydro/wrf_hydro_config` | arch string containing `pgi` -> `./configure 1`; gfortran -> 2; ifort/ifx/intel -> 3; **anything else -> "Error : option not defined"** |
| hydro config | `hydro/configure:96-101` | option `1`/`nvfort` -> `cp arc/macros.mpp.linux macros; cp arc/Makefile.mpp Makefile.comm`; appends NETCDF_INC/LIB from `$NETCDF` / `nf-config` |
| compile | `compile:109-116` | env `WRF_HYDRO=1` -> `LIB_WRF_HYDRO="-L../hydro/lib -lHYDRO"` |
| make | `Makefile:170` | after `em_core`: `make wrf_hydro` -> `Makefile:1055-1057` -> `hydro/CPL/WRF_cpl/Makefile.cpl` |
| make | `hydro/CPL/WRF_cpl/Makefile.cpl` | `cd ../../; make -f Makefile.comm BASIC` (MPP, IO, utils/fortglob (C), utils, OrchestratorLayer, Routing/*, Data_Rec, Debug_Utilities, Routing, HYDRO_drv) then `module_wrf_HYDRO.o`, `wrf_drv_HYDRO.o`, all `ar -r ../../lib/libHYDRO.a` |
| link | `arch/postamble:64`, frozen `configure.wrf:275` | `LIB = ... $(LIB_WRF_HYDRO)` |

`hydro/arc/macros.mpp.linux` (the nvfortran option): `COMPILER90=mpif90`, `F90FLAGS = -Mfree -c -byteswapio -O2 -Kieee`,
`CPPFLAGS = -DMPP_LAND -I../Data_Rec $(HYDRO_D)...` with `-DWRF_HYDRO` added when make sees `WRF_HYDRO=1`.
`module_wrf_HYDRO_downscale.F90` is not in the coupled object list (not compiled).

### 2.2 Why the production build path skips all of it, and the exact track build

`build_a100.pbs` copies a frozen `provenance/configure.wrf.a100_derecho_craympich` and never runs `./configure`, so
`wrf_hydro_config` never runs and `hydro/macros` never exists. Do **not** use `build_a100.pbs` for the track: it
auto-stages a successful `wrf.exe` into the 7 ocean arms before any gate (memory: build_a100.pbs auto-stages).

Track `tracks/H0_BUILD` (layout as phase 44: `tree/`, `harness/`, `gates/`, `RESULT.md`):

1. `tree/` = copy of `real_case_multires_derecho_build/build/WRFV4.8.0` at `53327d25` (carrier already applied).
2. `tree/configure.wrf` = frozen cray-mpich file with `ENVCOMPDEFS = -DPNETCDF_QUILT=1 -DWRF_HYDRO`.
3. Batch build script `infra/build_hydro.pbs` (premium, WYOM0247, 1 CPU, no staging): `source environment.sh`,
   **then** `export WRF_HYDRO=1 HYDRO_D=0 SPATIAL_SOIL=0 WRF_HYDRO_RAPID=0 WRF_HYDRO_NUDGING=0 OUTPUT_CHAN_CONN=0 PRECIP_DOUBLE=0 HYDRO_REALTIME=0`,
   `(cd hydro && ./configure 1)`, `./clean -a` (keep `configure.wrf`), `./compile -j 1 em_real`.
4. Two hydro flag sets, both built in H0:
   * **H0a** upstream `macros` (`-O2 -Kieee`, no `-acc`): reference behaviour of the hydro library.
   * **H0b** `F90FLAGS` = WRF's `FCOPTIM`/`FCBASEOPTS` (`-O2 -tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed`,
     `-Mfree -byteswapio`, no `-Kieee`): needed from Stage 2 on so `RT_DOMAIN` allocatables are managed. H0b is the
     host-fallback reference for every later stage. Report H0a vs H0b output difference (expected: not identical).
5. Install `tracks/H0_BUILD/bin/wrf_hydro.exe` + sha256; never copy into production `bin/`.

Expected build problems (all UNVERIFIED until H0 runs):

* `hydro/arc/macros.mpp.linux` starts with `.IGNORE:` -> **hydro compile errors do not stop make**. Gate the build
  on: `grep -c 'Error\|error' compile.log` for hydro lines, `ar t hydro/lib/libHYDRO.a` contains every expected
  object (list from `Makefile.mpp` BASIC dirs), and the final link succeeding without undefined `wrf_drv_hydro_`.
* `module_wrf_HYDRO.F90` USEs `module_domain`/`module_configure` compiled with `-acc -gpu=mem:managed`; H0a compiles it
  without `-acc`. nvfortran normally accepts this; if not, H0a is dropped and H0b is the only build.
* `use mpi` in hydro needs the Cray MPICH nvhpc `mpi.mod` via `mpif90` (WRF uses the same wrapper).
* `utils/fortglob/libfortglob.c` is built with `$(COMPILERCC)` (=`mpicc`).
* `NETCDF_INC/NETCDF_LIB` come from `$NETCDF` (netcdf/4.9.3 nvhpc module, loaded by `environment.sh`).
* `-Kieee` vs WRF flags: host floating-point results of the hydro library differ between H0a and H0b.

### 2.3 MPI: hydro uses MPI_COMM_WORLD -> no quilting

`module_wrf_HYDRO.F90:89` `MPI_Comm_dup(MPI_COMM_WORLD, HYDRO_COMM_WORLD)`; `MPP/CPL_WRF.F90` `CPL_LAND_INIT` ->
`send_info` does `MPI_Recv` on rank 0 from **every** rank of that communicator plus `MPI_Barrier`/`MPI_Bcast`;
`MPP/mpp_land.F90:1542-1609` `wrf_LAND_set_INIT` aborts if `numprocs /= total_pe`. WRF quilt servers are in
`MPI_COMM_WORLD` and never call the LSM, so **`nio_tasks_per_group > 0` deadlocks at the first coupling call**
(code reading; UNVERIFIED by run). Production arms use quilting (coast 5 km namelist line 240 `nio_tasks_per_group = 1`;
CONUS 6 km line 133 `= 1`). Options: (a) hydro arms use `nio_tasks_per_group = 0`; (b) one-line track patch:
dup WRF's compute communicator (`local_communicator` from `module_dm`) at line 89 instead of `MPI_COMM_WORLD`
(UNVERIFIED that rank order then matches the patch list; `CPL_LAND_INIT` skips its own dup because MPI is
initialized). Plan uses (a) in Stage 0, offers (b) as an open question.

Hydro reuses WRF's patch decomposition: `wrf_drv_HYDRO` gets `grid%i_start(1), min(grid%i_end(1), ide-1)` etc.
(`dyn_em/module_first_rk_step_part1.F:1145-1149`); neighbours are found by exact patch adjacency
(`CPL_WRF.F90` `find_left/right/up/down`); the routing patch is `local_nx*AGGFACTRT + 2` with a 1-cell halo
(`mpp_land.F90:1590-1595`). Halo exchange is blocking host `MPI_Send/Recv` of **strided rows**
(`MPP_LAND_LR_COM`: `in_out_data(nx-1,:)`); `flag=99` copies, any other flag sums.

### 2.4 Runtime switch: there is no clean "hydro off" in a WRF_HYDRO binary

* `wrf_drv_HYDRO` is called every LSM step when `HYDRO_dt > 1` (`module_first_rk_step_part1.F:1146`);
  `HYDRO_dt = dtbl` only in the Noah (`phys/module_surface_driver.F:3114-3117`) and Noah-MP (`:3641-3644`)
  branches; `HYDRO_dt = -1` when the domain has nests (`module_first_rk_step_part1.F:576-580`) -> single domain only.
* `wrf_cpl_HYDRO` runs its init block while `RT_DOMAIN(did)%initialized` is false (`module_wrf_HYDRO.F90:82-154`),
  returns at `:182` when `rtFlag == 0` (set when SUBRTSWCRT = OVRTSWCRT = GWBASESWCRT = 0,
  `OrchestratorLayer/config.F90:720-722`), and sets `initialized` only at `:228`. With `rtFlag = 0` the init block
  re-runs every step and `allocate(nlst(did)%zsoil8(...))` (`:94`) hits an already-allocated array on step 2
  (code reading; UNVERIFIED by run). So routing-off is not a usable mode; production stays a non-hydro binary.
* `WRF_HYDRO` also changes non-hydro code: `share/module_check_a_mundo.F:121-125` sets `wrf_hydro = 1`, which turns on
  Registry package `wrfhydro` (`Registry/Registry.EM_COMMON:3443-3444`: SOLDRAIN, SFCHEADRT, INFXSRT, qtiledrain,
  ZWATBLE2D, all restart-only `r`, `:852-856`); Noah-MP water/balance/tile-drainage `#ifdef`s; Noah LSM
  (`phys/module_sf_noahlsm.F:2921-2924` etc.).

### 2.5 Both GPU land models are disabled in any WRF_HYDRO build

* Noah-MP: `NoahmpGpuCapable` sets `compiled_wrf_hydro = .true.` under `#ifdef WRF_HYDRO`
  (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:54-58`) and returns false at `:129` (control) and `:144`
  (envelope) -> whole tile runs host Noah-MP every step.
* The GPU Noah-MP path also lacks the hydro maps: `GpuWaterVarInTransferMod.F90` / `GpuWaterVarOutTransferMod.F90`
  have no `WaterHeadSfc`/`WaterTableHydro` input or `infxsrt/soldrain/qtiledrain` output (host versions:
  `WaterVarInTransferMod.F90:84-87`, `WaterVarOutTransferMod.F90:173-177`), while `GpuWaterMainMod.F90:177-179` already
  adds `WaterHeadSfc/MainTimeStep*0.001` under `WRF_HYDRO` and `GpuWaterVarInitMod.F90:82` initialises
  `WaterHeadSfc = undefined_real`. **Removing the gate alone would be silently wrong.**
* The hydro input map in `NoahmpWRFmainMod.F90:816-824` is a plain host loop (outside the `!$acc` input-map
  loops); the output map `:960-966` is inside the device loop.
* Noah LSM: `phys/module_sf_noahdrv.F:817-820` sets `NOAH_USE_GPU = .FALSE.` under `WRF_HYDRO`.
* Noah-MP envelope also requires USGS land use (`NoahmpGpuDriverMod.F90:130,143`). WRF-Hydro domains are usually
  MODIS (UNVERIFIED); with MODIS, Noah-MP stays on the host whatever this phase does.

## 3. Coupling architecture (per WRF step)

`solve_em` -> `first_rk_step_part1` -> `surface_driver` (Noah-MP on device) -> `wrf_drv_HYDRO` (host) -> `pbl_driver`.

`wrf_cpl_HYDRO` (`hydro/CPL/WRF_cpl/module_wrf_HYDRO.F90:44-229`) every call:

1. `nlst%dt = HYDRO_dt` (= WRF dt); terrain sub-steps `DT/DTRT_TER`, channel sub-steps `DT/DTRT_CH`, re-derived when
   adaptive dt changes (`:133-176`). Note `subsurface_static%dt` is set once at allocation
   (`Routing/module_RT.F90:66`), so subsurface `SUBDT` stays at the first step's dt under adaptive time stepping
   (upstream behaviour; use fixed dt in hydro arms).
2. Copy in (`:196-202`): `TSLB, SMOIS, SH2O` (`its:ite,k,jts:jte`, nsoil layers) -> `RT_DOMAIN%STC/smc/sh2ox`;
   `INFXSRT, SOLDRAIN` -> `RT_DOMAIN%infxsrt/soldrain`.
3. `HYDRO_exe` (`HYDRO_drv/module_HYDRO_drv.F90:561-752`): disaggregate -> subsurface -> overland -> GW/baseflow ->
   channel -> aggregate -> `HYDRO_time_adv` + `HYDRO_out(did,1)` (every call; writes only at `out_dt`/`rst_dt`).
4. Copy out (`:209-216`): `SMOIS, SH2O` <- `RT_DOMAIN%smc/sh2ox`; `SFCHEADRT` <- `surface_water_head_lsm`.
   `TSLB` is not written back. `qsgw` (GWBASESWCRT=3) is commented out.

Noah-MP side (next step): `sfcheadrt` -> `WaterHeadSfc` is added to soil-surface inflow; `infxsrt = max(RunoffSurface,0)`,
`soldrain = max(RunoffSubsurface,0)` go back to hydro. SMOIS/SH2O are re-read from `grid%` every call
(`NoahmpWRFmainMod.F90:689-691`), so host edits by hydro do propagate (correct, but the pages migrate).

## 4. Scope table

Fine grid per rank = `(LSM patch) * AGGFACTRT^2`. Frequency: every WRF step unless stated.

| component | file:lines | frequency | pattern | host-only constructs | GPU? / difficulty |
|---|---|---|---|---|---|
| Noah-MP hydro maps + capability gate | `NoahmpGpuDriverMod.F90:54-58,129,144`; `NoahmpWRFmainMod.F90:816-824`; `GpuWaterVar{In,Out}TransferMod.F90`; `GpuIOVarInitMod.F90:557-563,1040-1046` | every step | per land column (existing kernels) | none new | **yes, easy** (Stage 1) |
| Noah LSM hydro path | `module_sf_noahdrv.F:817-820`, `module_sf_noahlsm.F:2921-2924` | every step | per column | — | yes, easy-medium (Stage 1b, only if the user needs Noah+hydro) |
| WRF<->hydro copies | `module_wrf_HYDRO.F90:196-216` | every step | 2-D/3-D copies, LSM grid | none | yes, trivial (Stage 2) |
| disaggregateDomain | `Routing/Noah_distr_routing.F90:896-1243` | every step | per LSM cell writes its own AGGFACTRT^2 fine cells; upward excess loop per column | `hydro_stop` in loop | yes, easy (Stage 2) |
| RunOffDisag / RunoffAggregate | `module_HYDRO_drv.F90:1289-1348` | when OVRTSWCRT=0 | same | — | yes, easy |
| aggregateDomain | `module_HYDRO_drv.F90:1011-1287` | every step | per LSM cell reduce over fine cells; uses **module scalars** `RT_DOMAIN%SFCHEADAGGRT/LSMVOL/SH2OAGGRT(:)` as accumulators | `hydro_stop`, 1+nsoil halos (`:1216-1221`) | yes, easy after scalars -> locals (Stage 2) |
| subsurface: FINDZWAT | `Noah_distr_routing_subsurface.F90:457-543` | every step | per fine column | — | yes, easy (Stage 3) |
| subsurface: ROUTE_SUBSURFACE1 | `:567-746` | every step | steepest-descent; **scatter-add** `qsub_tmp(ixx0,jyy0)` (`:681,706-707`), scalar `QSUBDRYT` (`:709`); `**nexp`, `tan` | `hydro_stop`; halos `:721-722`, `:732-733` (REAL8 sum + copy) | yes, medium (gather rewrite) |
| subsurface: soil update | `:270-385` (inside SUBSFC_RTNG; loop order DO I / DO J) | every step | per fine column, layer loops with EXIT | `hydro_stop`; nsoil halos `:390` | yes, easy |
| overland: ov_rtng capture | `Noah_distr_routing_overland.F90:205-417` | DT/DTRT_TER sub-steps | per cell, **two scalar accumulators** (`accumulated_surface_water_to_channel/lake`) | prints only under HYDRO_D | yes, easy-medium (ordered reduction) |
| overland: ROUTE_OVERLAND1 | `:424-664` | per sub-step | steepest descent, `GETMAX8DIR` by-ref call, **scatter-add** `DH_tmp/QBDRY_tmp(ixx0,jyy0)`, scalar `QBDRYT`; `hh**(5./3.)`, `sqrt`; REAL*8 automatic arrays `DH, DH_tmp, QBDRY_tmp` | 4 halos per sub-step (2 sum, 2 copy) + edge halo | yes, medium |
| overland: ROUTE_OVERLAND2 (`rt_option=2`) | `:666-929` | per sub-step | x/y diffusive | halos | not ported (host fallback); default `rt_option=1` |
| GW bucket (`GWBASESWCRT=1/2/4`) | `Routing/module_GW_baseflow.F90:261-497` | every step | LSM-grid loop with **inner search over all basins** (`:320-332`), basin MPI sums `gw_sum_real` | MPI collectives | host (Stage 6: algorithmic index, only if H0 shows cost) |
| 2-D groundwater (`GWBASESWCRT=3`) | `Routing/module_gw_gw2d.F90` (2130 lines) | every step | iterative 2-D solver | MPI | out of scope |
| channel, gridded diffusive (`CHANRTSWCRT=1, channel_option=3`) | `Routing/module_channel_routing.F90:543-1323` (Courant loop `crnt` ~`:910-1298`) | DT/DTRT_CH, adaptive Courant sub-steps | sparse node list (`NLINKS` channel cells); scatter `qsum8(TO_NODE)` REAL8 + `MPP_CHANNEL_COM_REAL8`; global `mpp_same_int1` per sub-step | lakes via polymorphic `reservoirs(i)%ptr%run`, MPI per sub-step | host; Stage 5 only if H0 shows it dominates |
| channel, reach MC (`UDMP_OPT=1`, channel_option 1/2) | `module_channel_routing.F90:1613-2117`, nsteps loop `:1919-2093`, `SUBMUSKINGCUNGE :130-519` | DTRT_CH sub-steps | per link independent within a sub-step (Jacobi: upstream flows from previous broadcast `gbcastReal2`) | global broadcast of all links per sub-step, reservoirs, diversions, nudging | host (needs Route_Link domain; no test case) |
| lakes/reservoirs | `Routing/Reservoirs/*` | per sub-step | per lake, polymorphic types | class/procedure pointers | host |
| hydro I/O | `Routing/module_HYDRO_io.F90` (11399 lines), `module_NWM_io.F90` (5557) | `out_dt`, `rst_dt` | gathers to rank 0 (`write_IO_real`), netCDF | all | host; device data fetched only at output time |
| init | `module_HYDRO_drv.F90:1350-1632`, `module_RT.F90` | once | file reads, table reads, MPI bcast | all | host |

## 5. Test case

**On disk:** none. A name search (`Fulldom*`, `hydro.namelist`, `CHANPARM.TBL`, `GWBUCKPARM*`, `Route_Link*`,
`hydro2dtbl*`, `*croton*`) over `/glade/derecho/scratch/fzhao`, `/glade/work/fzhao`, `/glade/u/home/fzhao` — details
in section 5.4. The only hydro files are the templates `hydro/template/HYDRO/{hydro.namelist,CHANPARM.TBL,HYDRO.TBL,HYDRO_MODIS.TBL}`.

**WRF inputs we have:**

| case | geo_em | land use | moisture | size | notes |
|---|---|---|---|---|---|
| coastal (29.5N 91.5W) | `real_case_coast_inputs/{5km,2.5km,1km}/geo_em.d01.nc` | USGS (Noah-MP GPU envelope) | **dry**: wrfinput QVAPOR max 5.94e-6 kg/kg (5 km, checked) -> no rain | 250^2 / 500^2 / 1000^2 | Louisiana: flat, ~50% land; quilt 1 at 5 km |
| CONUS 6 km (EC-Earth3 2030) | `/glade/derecho/scratch/leihuang/conus/ec-earth3/WPS/geo_em.d01.nc` (other user, read only) | USGS (wrfinput checked) | moist (Thompson, real precipitation) | 1130x800 | 8 A100, quilt 1 |

### 5.1 Synthetic Fulldom (cheapest valid case)

Script `tracks/H0_BUILD/harness/make_fulldom.py` (numpy + netCDF; write it with Codex, verify by hand):

* Fine grid = LSM mass grid x `AGGFACTRT`; `TOPOGRAPHY` = bilinear refinement of `HGT_M`; ocean/water
  (`LANDMASK=0`) -> `-9999` (hydro treats `ELRT < -9998` as ocean, `Noah_distr_routing.F90` `OCEAN_INFXSUBRT`).
* Priority-flood depression filling, D8 `FLOWDIRECTION` (ESRI codes 1..128), flow accumulation,
  `CHANNELGRID` = 0 where accumulation >= threshold else -9999, Strahler `STREAMORDER`, `LAKEGRID = -9999`,
  `LKSATFAC = 1000`, `RETDEPRTFAC = 1`, `OVROUGHRTFAC = 1`, `frxst_pts = -9999`, `LATITUDE/LONGITUDE` (refined
  `XLAT_M/XLONG_M`), `x/y`. Variable names from `module_HYDRO_io.F90:743-778, 5631-5679, 7491-7499`.
* Tables: `CHANPARM.TBL`, `HYDRO.TBL` from `hydro/template/HYDRO`; `hydro2dtbl.nc` is written on the first run
  (`module_HYDRO_drv.F90:1777` `hdtbl_out`) — keep the generated file for every later run.
* `hydro.namelist`: `sys_cpl = 2` (required, `module_wrf_HYDRO.F90:123-126`), `GEO_STATIC_FLNM` = the same
  `geo_em.d01.nc` as WRF, `GEO_FINEGRID_FLNM`, `AGGFACTRT`, `DXRT`, `DTRT_TER = DTRT_CH = 10`, `SUBRTSWCRT=1`,
  `OVRTSWCRT=1`, `rt_option=1`, `CHANRTSWCRT=1`, `channel_option=3`, `lake_option=0` (key present in the template, line 159), `GWBASESWCRT=0` (first; `=1` needs GWBASINS/GWBUCKPARM), `UDMP_OPT=0`, `rst_typ=0`, `out_dt=60`,
  `RTOUT_DOMAIN=1`, `CHRTOUT_DOMAIN=1`.

### 5.2 Arms

| arm | WRF case | AGGFACTRT | fine cells | GPUs | purpose |
|---|---|---:|---:|---|---|
| **T1** | coast 5 km, fixed dt, `nio_tasks_per_group=0` | 5 (1 km routing) | 1245^2 = 1.55 M | 4 A100 (1 node) | gates (cheap) |
| **T1w** | T1 + "wet soil" fixture: copy of wrfinput with land `SMOIS/SH2O` raised toward saturation | 5 | 1.55 M | 4 A100 | exercises exfiltration -> overland -> channel despite dry inputs |
| **T2** | CONUS 6 km, fixed dt 36 s, `nio_tasks_per_group=0` | 6 (1 km routing) | 6774x4794 = 32.5 M (4.1 M/rank) | 8 A100 (2 nodes) | performance + moist physics |
| T3 (optional) | coast 1 km | 4 (250 m) | 3996^2 = 16 M (2 M/rank) | 8 A100 | typical WRF-Hydro resolution |

Memory (UNVERIFIED estimate): ~80 4-byte words per fine cell in `RT_DOMAIN` (about 40 2-D fields, 5 nsoil-layer
fields, `dist(9)`, `SO8RT(8)`, `SO8RT_D(3)`) -> ~1.3 GB per rank at 4.1 M cells; fits host and A100 40 GB.

### 5.3 Croton NY

NCAR's Croton NY testcase (WRF-Hydro website / GitHub releases of `wrf_hydro_nwm_public`) is an **offline**
(HRLDAS-forced) case on a ~16x15 1 km LSM grid (UNVERIFIED sizes). Coupled WRF needs the WRF grid = the hydro
LSM grid, so Croton would require a new WRF domain that small plus WPS + met data — not useful for a GPU port.
Use it only as a format reference for Fulldom attributes if `make_fulldom.py` output is rejected by hydro.

### 5.4 Disk search result

Searches run 2026-10-20: (1) `/glade/derecho/scratch/fzhao/WRF-GPU` to depth 6 (excluding diagnostics/, runs/, build.*):
only `hydro/template/HYDRO/{hydro.namelist,CHANPARM.TBL}` copies in WRF source trees; (2) `/glade/work/fzhao`,
`/glade/u/home/fzhao` to depth 6: nothing; (3) `/glade/derecho/scratch/fzhao` to depth 4 (outside WRF-GPU, also
`*wrf_hydro*`/`*wrfhydro*`): only `hydro/wrf_hydro_config` in other WRF source trees. A full-depth search of all of
scratch timed out after 25 min (incomplete). No `Fulldom*`, `Route_Link*`, `hydro2dtbl*` or Croton data found.

## 6. Stages (one track each; layout as phase 44)

Common rules: track tree = copy of the previous stage's tree; patch; build in batch (`infra/build_hydro.pbs`,
premium, WYOM0247, -j 1); never touch production `bin/` or arms. Every hydro arm: `nio_tasks_per_group=0`,
fixed dt, single domain. Kernel arrays are passed as dummy arguments (no `rt_domain(did)%...` or `grid%...`
inside kernels: trap 2). An in-binary switch `HYDRO_GPU_FORCE_HOST=1` (like `NOAHMP_GPU_FORCE_HOST`) selects the
unchanged host routines; it is the reference for every per-call oracle.

### Stage 0 — H0_BUILD: build, test case, host baseline (effort ~3 days)

1. Build H0a and H0b (section 2.2). Gate: libHYDRO.a object list complete; link clean; `ldd` clean.
2. Production identity: none needed (no production source changes).
3. `make_fulldom.py` for T1 and T2; `hydro.namelist` per arm.
4. Runs (2 h simulated each, then 7 days for T1 as the long reference):
   * production `53327d25` on the same namelists (no hydro) -> WRF step time without hydro;
   * H0b with hydro -> Noah-MP host + hydro host;
   * H0b repeat -> repeat identity of wrfout + `*.RTOUT_DOMAIN1`, `*.CHRTOUT_DOMAIN1`, `HYDRO_RST.*`.
5. Timing breakdown: track-only instrumentation `-DHYDRO_TIMING` with `MPI_Wtime` around copy-in, disaggregate,
   subsurface, overland, GW, channel, aggregate, copy-out, HYDRO_out; print per-rank sums every hour to rsl.
   Plus `nsys` UVM fault counts for the copy-in/out (expect: TSLB/SMOIS/SH2O/INFXSRT/SOLDRAIN in, SMOIS/SH2O/
   SFCHEADRT out; at T2 ~7 MB in + ~4.5 MB out per rank per step, i.e. a few ms — UNVERIFIED estimate).
6. CPU reference (recommended): pristine WRF 4.8.0 ifort with `WRF_HYDRO=1` (`hydro ./configure 3`) on T1/T1w,
   7 days, same Fulldom. Needed for the science comparison later; no such reference exists today.

Deliverable: `tracks/H0_BUILD/RESULT.md` with the per-component s/step table. Expected order of magnitude
(UNVERIFIED): host routing at a few hundred ns per fine cell per WRF step -> T2 ~1-2 s/step per rank vs
0.24 s/step for WRF on 8 A100. The table decides whether Stages 5/6 are needed.

### Stage 1 — H1_NOAHMP: Noah-MP GPU path under WRF_HYDRO (carrier stage 15; effort ~2 days)

* New carrier patch `patches/noahmp_gpu_port/15_wrf_hydro_maps.patch` (phys/noahmp is a submodule):
  remove the `compiled_wrf_hydro` control/envelope (`NoahmpGpuDriverMod.F90:54-58,129,144`); add device input map
  `sfcheadrt -> water_soa%state%WaterHeadSfc` (and `ZWATBLE2D -> WaterTableHydro`, used only with tile drainage,
  which stays outside the envelope); add device output map `infxsrt = max(RunoffSurface,0)`,
  `soldrain = max(RunoffSubsurface,0)`, `qtiledrain = max(TileDrain,0)`; include the five `NoahmpIO` hydro arrays
  in the residency set; move the host loop `NoahmpWRFmainMod.F90:816-824` into the device input-map loop. All
  edits inside `#ifdef WRF_HYDRO`.
* Stage 1b (only if the user wants Noah LSM + hydro): `module_sf_noahdrv.F:817-820` + the `sfcheadrt/infxsrt/etpnd1`
  exchange in `NOAH_COL`.
* Trap risk: `WaterHeadSfc` must be written before use every call (it is `undefined_real` from init).
* Gates: (G-prod) production non-hydro rebuild -> wrfout byte identical to `53327d25` on the short ocean/coast arms
  (non-hydro compile of the patched files must be unchanged); 7-day ocean 43/43 + coast 37/37 because a shared file
  changes. (G-oracle) H1 GPU Noah-MP vs `NOAHMP_GPU_FORCE_HOST=1` on identical inputs (first call, T1w): differences
  confined to the existing Noah-MP device-libm envelope (Noah-MP is gated GPU-vs-GPU since 2026-09-29); `infxsrt`,
  `soldrain`, `sfcheadrt` use differ only where `RunoffSurface/RunoffSubsurface` already differ. (G-repeat) repeat
  identity. Acceptance: all three + H1 step time < H0b.

### Stage 2 — H2_COUPLE: coupling copies, disaggregation, aggregation on the device (effort ~2-3 days)

* Compile the hydro library with H0b flags (managed `RT_DOMAIN` allocatables).
* Kernels: copy-in/out (`module_wrf_HYDRO.F90:196-216`, explicit `(i,k,j)->(i,j,k)` loops, arrays as dummies);
  `disaggregateDomain` (collapse over LSM `(I,J)`, inner AGGFACTRT^2 x nsoil sequential, `hydro_stop` -> device
  error flag checked on host after the kernel); `aggregateDomain` with `SFCHEADAGGRT/LSMVOL/SH2OAGGRT` turned into
  thread-local scalars (same summation order per LSM cell -> bitwise identical); `RunOffDisag/RunoffAggregate`.
* Halos: new helper `mpp_land_com_real_dev(a,nx,ny,flag)` = device pack of the 2 edge columns/rows into a contiguous
  buffer, `update self` of the buffer, unchanged host MPI, `update device`, device unpack (sum for flag 1). Reason:
  host access to `a(nx-1,:)` of a managed device array touches one element per row, i.e. every page -> the whole
  array migrates. Sum order of flag-1 halos is unchanged (same two operands).
* Trap risk: automatic arrays (`OCEAN_INFXSUBRT` in `disaggregateDomain`) -> persistent module scratch (host
  automatics are not managed: trap 6/implicit copy); runtime `nsoil` loops in seq code with fixed bounds.
* Gate: no libm in these routines -> **byte identical** wrfout + hydro outputs vs H1 on T1/T1w (1-ULP rule satisfied
  trivially); repeat identity; host fallback (`HYDRO_GPU_FORCE_HOST=1`) byte identical to H1.
* Performance is judged after Stage 4: with routing still on the host, H2 moves the page traffic from WRF arrays to
  the fine-grid arrays and may be slower than H1.

### Stage 3 — H3_SUBSFC: subsurface routing (effort ~3-4 days)

* `FINDZWAT` and the soil-layer update loop in `SUBSFC_RTNG` -> collapse(2) column kernels (error flag for `hydro_stop`).
* `ROUTE_SUBSURFACE1` -> two kernels: (1) per-cell donor: compute `qqsub`, target `(ixx0,jyy0)`, boundary contribution
  into per-cell arrays (Jacobi: reads only `z`, no in-loop writes to read data); (2) per-cell receiver **gather**:
  sum incoming `qqsub` from the 8 neighbours in the serial donor order (j-major, then i: (i-1,j-1),(i,j-1),(i+1,j-1),
  (i-1,j),(i+1,j),(i-1,j+1),(i,j+1),(i+1,j+1)) starting from the same initial value -> identical to the serial
  scatter. `QSUBDRYT`: per-cell contributions + one ordered serial sum (single-thread kernel or host over a small
  boundary list) -> identical order.
* `GETSUB8` is called by reference with `IXX0/JYY0/index` that are stored just before the call -> trap 3; pass
  copies / VALUE, return results in locals.
* Halos: `mpp_land_com_real8_dev` (flag 1) and copy halos via the Stage 2 helper.
* libm: `(1 - z/soldep)**nexp`, `tan` -> device libm. Gate: per-call oracle <= 1 ULP; if exceeded, shared-libm/no-FMA
  oracle bitwise (phase 44 method) + repeat identity + T1w 7-day vs H0 CPU reference.

### Stage 4 — H4_OVERLAND: overland routing (effort ~3-4 days)

* `ov_rtng` (`:205-417`): `DO KRT=1,DT_FRAC` stays a host loop; channel/lake capture -> per-cell kernel writing
  per-cell captured amounts; `accumulated_surface_water_to_channel/lake` -> ordered serial sum of the per-cell array
  (same order as the serial j/i loop).
* `ROUTE_OVERLAND1` (`:424-664`): donor kernel + gather kernel as in Stage 3 (`DH_tmp`, `QBDRY_tmp` are REAL*8);
  `QBDRYT` ordered sum; `GETMAX8DIR` by-ref trap 3; REAL*8 automatic arrays `DH, DH_tmp, QBDRY_tmp`,
  `edge_adjust` -> persistent device scratch (trap 1 if inside seq code; trap 6 if host automatics); `tmp_gsize_arr(9)`
  fixed size is fine. Edge loops `do j=1,YY,YY-1` -> small kernels.
* Halos per sub-step: `DH_tmp`, `QBDRY_tmp` (sum), `DH`, `QBDRY`, `edge_adjust` (copy) via the device helpers.
* `rt_option=2` (`ROUTE_OVERLAND2`) stays host fallback.
* libm: `hh**(5./3.)` (powf) -> device libm; `sqrt` is exact. Gate as Stage 3.
* Performance acceptance for Stages 2-4 together: T1 and T2 s/step vs H1; target: hydro overhead per step < 25% of
  the WRF step at T2 (UNVERIFIED target; set after H0).

### Stage 5 — H5_CHANNEL (conditional, effort ~5+ days)

Only if H0/H4 timing shows channel routing dominates. Gridded diffusive wave: node kernels for the three node loops
per Courant sub-step, deterministic gather for `qsum8` (needs an upstream-node list built at init), `mpp_same_int1`
stays host, lakes stay host (copy lake inflows/outflows each sub-step). Reach routing (`UDMP_OPT=1`) is per-link
parallel but needs an NWM-style Route_Link domain we do not have; not planned.

### Stage 6 — H6_GW (conditional)

`simp_gw_buck` basin search `O(cells x basins)` (`module_GW_baseflow.F90:320-332`): replace by a precomputed
cell->basin index (same summation order, host). Only if H0 with `GWBASESWCRT=1` shows it matters.

### Stage 7 — install

Hydro is a separate binary: `real_case_multires_derecho_build/bin/wrf_hydro.exe` (+ sha), built by a new
`build_hydro.pbs` from the same source tree with `WRF_HYDRO=1`; production `wrf.exe` is rebuilt from the same
commit and must stay byte identical in output (G-prod). README.GPU.md: new "WRF-Hydro" section with the envelope.

## 7. Validation plan

| gate | what | when |
|---|---|---|
| G-build | libHYDRO.a object list, `.IGNORE` errors grep, link, ldd | H0 and every build |
| G-prod | non-hydro production rebuild: wrfout byte identical to `53327d25` (ocean + coast short arms); 7-day 43/43 + 37/37 when a shared file changes | every stage that edits WRF/phys/noahmp |
| G-repeat | same hydro binary twice: wrfout + RTOUT/CHRTOUT/LDASOUT + HYDRO_RST byte identical | every stage |
| G-fallback | `HYDRO_GPU_FORCE_HOST=1` output byte identical to the previous stage's host reference | Stages 2-5 |
| G-oracle | per-call double-call oracle (same inputs, host vs device routine, every output handed back): <= 1 ULP; else shared-libm/no-FMA bitwise | Stages 1, 3, 4, 5 |
| G-7day | T1w 7 days: GPU hydro vs H0 host hydro vs ifort CPU reference; streamflow at channel outlets, SMOIS, SFCHEADRT, T2/Q2 within the THM-perturbation spread (as in the WUS evaluation) | after Stage 4 |
| G-perf | T1, T2 mean s/step (20-min window method of README) + per-component table | Stages 1, 4, 5 |

## 8. Risks and open questions for the user

1. **Separate binary.** Agree that WRF-Hydro ships as `wrf_hydro.exe`, not in production `wrf.exe`? (Section 2.4.)
2. **Quilting.** Hydro arms without quilt servers, or patch `module_wrf_HYDRO.F90:89` to use WRF's compute
   communicator (UNVERIFIED)?
3. **Adaptive dt.** Subsurface `SUBDT` is frozen at the first step (`module_RT.F90:66`). Run hydro arms at fixed dt,
   or fix this upstream behaviour (changes results vs upstream)?
4. **Land use.** Real WRF-Hydro domains are usually MODIS; Noah-MP's GPU envelope is USGS only. Is MODIS support
   (a separate Noah-MP project) in scope?
5. **Coupling interval.** The code couples every WRF step. A "call hydro every N steps with accumulated
   infxsrt/soldrain" option would cut host cost by N but changes results and is not upstream. Wanted?
6. **Test case realism.** Synthetic Fulldom + dry coastal inputs (QVAPOR <= 5.94e-6) is enough for bit-level gates,
   not for hydrologic skill. Is the CONUS 6 km moist case (other user's geo_em) acceptable as the science case?
7. **Determinism.** The scatter-add -> gather rewrite must reproduce serial summation order exactly; proven by
   G-fallback/G-oracle, not assumed.
8. **Host cores.** One MPI rank per GPU -> host hydro gets 4 cores per node; host baseline will look worse than a
   CPU WRF-Hydro run with 128 ranks per node. Report both.
9. **Compile flags.** H0a (`-Kieee`) vs H0b (WRF flags) differ; H0b becomes the reference. Acceptable?
10. Noah LSM + hydro (Stage 1b) needed, or Noah-MP only?
11. `.IGNORE:` in hydro macros can hide compile failures; the build gate must check objects explicitly.

## 9. Points where the code contradicts the task context

* `phys/module_sf_noahmpdrv.F` does not exist in 4.8.0; the Noah-MP coupling is
  `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90` (+ the GPU carrier files). `dyn_em/solve_em.F` has no `WRF_HYDRO`
  block; the only call site is `dyn_em/module_first_rk_step_part1.F:1145-1149`.
* The hydro library is built by the top `Makefile` target `wrf_hydro` -> `hydro/CPL/WRF_cpl/Makefile.cpl`, not by
  `compile_offline`; the production build's frozen configure.wrf bypasses `wrf_hydro_config`, so `hydro/macros` is
  never created.
* "Noah-MP is fully GPU-ported" does not hold for a hydro build: the GPU path refuses any `WRF_HYDRO` binary and has
  no hydro field maps; Noah LSM's GPU path is also off under `WRF_HYDRO`.
* There is no separate hydro coupling interval: hydro runs every LSM call (`HYDRO_dt = dtbl`) and sub-steps
  internally (`DTRT_TER`, `DTRT_CH`). `sf_surface_physics` 2 or 4 both couple (CLM branch in `wrf_cpl_HYDRO` is
  unreachable because `HYDRO_dt` is only set in the Noah/Noah-MP branches).
* Hydro MPI is its own layer on `MPI_COMM_WORLD` (dup), not WRF's communicator, but it reuses WRF's patch bounds.
