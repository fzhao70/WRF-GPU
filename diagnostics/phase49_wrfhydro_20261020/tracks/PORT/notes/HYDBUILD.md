# HYDBUILD (2026-10-20): WRF_HYDRO=1 GPU build infrastructure (nothing built or submitted)

## Created / changed (tree = tracks/PORT/tree/WRFV4.8.0; no .F/.F90 touched)
- `configure.wrf`: `ENVCOMPDEFS = -DPNETCDF_QUILT=1 -DWRF_HYDRO`; original = `configure.wrf.nohydro`.
- `hydro/macros` (H0b): mpif90/mpicc, `F90FLAGS = -Mfree -c -byteswapio -O2 -tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed -Minfo=accel`
  (no -Kieee, no -w), `CPPFLAGS = -DMPP_LAND -DWRF_HYDRO -I../Data_Rec`, all HYDRO_D/SPATIAL_SOIL/NUDGING/OUTPUT_CHAN_CONN/PRECIP_DOUBLE/REALTIME empty,
  no `.IGNORE:`, netcdf 4.9.3 nvhpc include/lib literal paths. Extra fix: `MODFLAGS = $(MODFLAG)` (Routing/Overland and Routing/Subsurface Makefiles use that typo'd name).
  `hydro/arc/*` untouched. `hydro/Makefile.comm` = copy of `arc/Makefile.mpp`. (`hydro/configure 1` not run: it also writes macros.tmp, nf-config flags.)
- `infra/build_hydro.pbs`, `infra/cc_hydro.sh`.

## Build command (lead runs)
    cd .../diagnostics/phase49_wrfhydro_20261020
    qsub -o tracks/PORT/logs/hbuild.submit.log infra/build_hydro.pbs     # mkdir -p tracks/PORT/logs first; optional -v JOBS=1
Output: `tracks/PORT/bin/{wrf_hydro.exe,SHA256SUMS,build.ok}`; logs `tracks/PORT/logs/hbuild.<jobid>/` (compile.log, libHYDRO.objs, missing.objs, ldd.txt).
Production is never touched (no staging code). The script does NOT run ./configure or ./clean (they would regenerate/delete configure.wrf).

## Recompile policy (decision)
Registry needs no regeneration: package `wrfhydro` is chosen at run time (`wrf_hydro==1`, set by `#ifdef WRF_HYDRO` in module_check_a_mundo.F);
`SOLDRAIN/INFXSRT/...` already exist in `frame/module_domain_type.f90`, `inc/*`. `-DWRF_HYDRO` only changes: share/module_check_a_mundo.F,
phys/module_{surface_driver,sf_noahdrv,sf_noahlsm}.F, dyn_em/module_first_rk_step_part1.F and phys/noahmp/**. The script touches those plus every
phys/noahmp .F/.F90 (NoahmpIOVarType layout changes under WRF_HYDRO), deletes hydro/*.o,*.mod and lib, mkdir hydro/lib hydro/mod, removes main/wrf.exe,
then `./compile -j 1 em_real` (compile derives hydro from env WRF_HYDRO=1 -> `-L../hydro/lib -lHYDRO`; top Makefile `wrf_hydro` target builds the lib before linking).
Dependents of touched modules rely on WRF's phys/Makefile and dyn_em deps (untested). If a link/type mismatch appears, rerun with a wider touch.
Note: the other agents' in-flight edits are compiled as they are at job start; a failing Noah-MP/hydro source stops the build.

## Gates in the script
rc=0; no NVFORTRAN-S/F, NVVM_ERROR, `Error N`, undefined reference; libHYDRO.a contains all 68 expected objects (list derived from the hydro Makefiles, NUDGING off);
libwrflib.a >= 700 objects; `nm wrf.exe` has wrf_drv_hydro; ldd clean + Cray MPICH; cc80/managed flags and `-DWRF_HYDRO` in compile.log; hydro lines carry `-acc=gpu`;
share/module_check_a_mundo.f90 (if kept) contains `wrf_hydro = 1`.

## Expected time (estimate, not measured)
1 core: hydro lib ~10-15 min (68 files, -acc), Noah-MP + touched WRF files + dependents (solve_em, first_rk_step) ~30-60 min, link ~2 min. Walltime 4 h requested.
-j >1 is supported by ./compile (`-j N`), but the hydro sub-makes are serial; kept at 1 like build.pbs (ncpus=1). Raising select ncpus and JOBS=4 is untested.

## cc_hydro.sh
`infra/cc_hydro.sh <tree> <path under hydro/, e.g. MPP/mpp_land.F90> <outdir>`: reads F90FLAGS/CPPFLAGS from `hydro/macros`, same `-Mpreprocess` call as the hydro Makefiles,
adds -module/-I outdir (searched first), hydro/MPP, WRF frame/main/share/phys/inc/esmf_time_f90; hydro/mod is NOT searched. Defines NWM_VERSION="" and WRF_HYDRO_VERSION.
Tested (outdir tracks/PORT/cc_HYDBUILD/t1): hashtable (rc=0, no deps); utils/module_hydro_stop alone fails (needs module_mpp_land.mod, expected);
chain CPL_WRF -> mpp_land -> module_hydro_stop all rc=0, 0 warnings. Missing USEd module = NVFORTRAN-F-0004, so compile chains in this order, same outdir
(from a `use` scan; Makefile order is equivalent; nudging, module_wrf_HYDRO_downscale excluded; libfortglob.c is C, not needed for .mod):
 MPP/hashtable, MPP/CPL_WRF, MPP/mpp_land, MPP/module_mpp_GWBUCKET, MPP/module_mpp_ReachLS, IO/netcdf_layer, utils/fortglob/fortglob, utils/module_hydro_stop,
 utils/module_version, OrchestratorLayer/{config,io_manager,orchestrator}, Routing/Diversions/{module_diversions_timeslice,module_diversions},
 Routing/Overland/{module_overland_control,_mass_balance,_routing_properties,_streams_and_lakes,module_overland}, Routing/Subsurface/{_grid_transform,_properties,_state,module_subsurface,_input,_output,_static_data} (all module_subsurface_*),
 Routing/Reservoirs/{module_reservoir_utilities,module_reservoir,Level_Pool/*,module_reservoir_read_timeslice_data,Persistence_Level_Pool_Hybrid/*,module_reservoir_read_rfc_time_series_data,RFC_Forecasts/*},
 Data_Rec/{module_namelist_inc,module_namelist,module_rt_inc,module_RT_data,module_gw_gw2d_data}, Debug_Utilities/debug_dump_variable,
 Routing/{module_date_utilities_rt,module_UDMAP,module_HYDRO_utils,module_noah_chan_param_init_rt,module_GW_baseflow,module_gw_gw2d,module_HYDRO_io,module_channel_routing,module_RT,
          Noah_distr_routing,Noah_distr_routing_overland,Noah_distr_routing_subsurface,module_lsm_forcing,module_NWM_io_dict,module_NWM_io,module_reservoir_routing},
 HYDRO_drv/module_HYDRO_drv, CPL/WRF_cpl/module_wrf_HYDRO, CPL/WRF_cpl/wrf_drv_HYDRO
(module_wrf_HYDRO also USEs WRF module_domain/module_configure: found through -I frame/main only if those .mod exist in the tree: they do, from the copied objects.
module_HYDRO_io needs Data_Rec; strict order is by USE, check with grep if a compile fails.)

## Risks
1. Hydro sub-makefiles were never run with `.IGNORE` removed: a latent error upstream (e.g. Routing/Reservoirs `mod:` prerequisite on `../../MPP/module_mpp_land.mod`, which exists only after MPP is built) will now stop the build, intended.
2. Unknown: nvfortran `-acc=gpu` on hydro sources may emit NVFORTRAN-S (host-only constructs, polymorphic/OOP in reservoirs). Fix then by per-file flags, not by hiding errors.
3. `hydro/.nwm_version` does not exist; utils/Makefile prints a cat error and NWM_VERSION is "" (harmless; upstream behaviour).
4. WRF/Noah-MP files under concurrent edit: build reflects their state at job start.
5. Runtime (not build): hydro needs `hydro.namelist`, nio_tasks_per_group=0, single domain (PLAN.md sections 2.3, 2.4).
