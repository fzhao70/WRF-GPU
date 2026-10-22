# H8INIT (2026-10-21): WRF-Hydro init on the device (phase 49 round 3)

Tree `tracks/OPT2/tree/WRFV4.8.0`; patch `H8INIT.patch` = diff -u vs `tracks/OPT/tree` of module_RT, module_HYDRO_utils,
module_HYDRO_drv. NOTE: the module_HYDRO_drv hunks marked `phase 49 (H6LAKE)` belong to another agent; mine are marked `H8INIT`.
module_wrf_HYDRO.F90 was NOT changed (init block already ends with HYDRO_ini; nothing there touches RT_DOMAIN arrays).
Nothing built/run/submitted (rules). Selector everywhere: `hydro_gpu_enabled()` (MPP_LAND, no HYDRO_D); `HYDRO_GPU_FORCE_HOST=1` = original host statements.

## Ported (all synchronous kernels, `default(present)`, plain explicit-shape dummies)
| where | what |
|---|---|
| `module_HYDRO_utils.F90` `get_dxdy_mp_dev` + `get_dist_lrt` | routing-grid `distance_to_neighbor(ixrt,jxrt,9)` fill, one thread per cell, layers in the original order; `v1=sqrt(dx*dx+dy*dy)` stays on the host (no device libm). The 9 per-layer `MPP_LAND_COM_REAL(...,99)` calls -> one `MPP_LAND_COM_GRP_DEV(9 layers)` (same per-layer op) |
| `module_RT.F90` `hyd_ini_slopes_dev` (called from `LandRT_ini`) | `surface_slope=-999`, the slope/steepest-neighbour loop (x,y,8 dirs, max_surface_slope_index, retention-depth slope reduction for RT_OPTION 1/2), imperv/RETDEPRTFAC/OVROUGHRTFAC scalings, `ch_netrt>=0 -> retention 5.0`, boundary slope copies on sides without a neighbour rank; then ONE grouped device halo (`retention_depth, roughness, slope_x, slope_y, slope(8)` + `max_surface_slope_index(3)` integer) replacing 1+1+1+1+8+3 per-layer host halos |
| `module_HYDRO_drv.F90` `lsm_input` | HYDRO.TBL per-cell lookup (`lksat, SMCMAX1/REF1/WLT1` clamps, `OV_ROUGH2d`) -> `hyd_ini_lsm_k` (tables copied in); `soldeprt` fill via existing `hyd_drv_set2_k` |
| `module_HYDRO_drv.F90` `hyd_ini_resident` (last statement of `HYDRO_ini`) | residency: 50 arrays used by the ported per-step kernels (list in routine: STC/SMC/SICE/SH2OX/SH2OWGT/SMCMAX1.. , INFXS*, SOLDRAIN, q_sfcflx, QSTRMVOLRT_*, LAKE_INFLORT_*, ELRT, dist_lsm, landRunOff, VEGTYP/soiltyp*, overland control/properties/streams, subsurface transform/properties/state) are read once by `hyd_touch_r4/i4` (sum reduction -> module var `hyd_touch_sink`, arrays unmodified); under mem:managed the first device access migrates the pages, so step 1 does not. It runs after HYDRO_out(t0) and HYDRO_rst_in (last host readers); no host access to these arrays follows in init |

Stays on host (file I/O, MPI bcast, small): Fulldom/table/RouteLink reads, READ_ROUTING_seq/MPP_READ_CHROUTING_new decomposition, `get_dist_lsm` (global array on IO rank + decompose), channel/lake/GW setup (nlinks-sized), rt_allocate and the sub-struct `init` zero fills (touched once on host, then migrated by the residency pass), HYDRO.TBL.nc branch, `where` on WRF vegtyp/soltyp sections, restart read/t0 output.

## Identity argument
Only subtract, divide, compare, min/max, multiply; no transcendentals, no reductions with changed order (residency sums are discarded). Same statements per element, so byte identity is expected. Local-only differences: `RT_DOMAIN%RETDEPFRAC` (write-only scalar, read nowhere: grep) is thread-local; Vmax thread-local; 4 boundary copies as separate loops (disjoint elements).
Upstream issues seen, not changed: `lsm_input` broadcasts `OV_ROUGH` with count 100 while the component is `real ov_rough(50)` (writes 50 reals past it); `OV_ROUGH2d` and `smcrefrt` are never initialised (same data on host/device paths); soil/veg index out of range = UB on both paths.

## Compile check (`cc_H8INIT/`, base chain `base/`, new chain `final/`, 64 files each)
All rc=0, 0 NVFORTRAN-W, 0 S/F in base and final. Changed files: implicit copy only for reduction scalars (`t` in hyd_touch_*; 0 for module_RT/utils); no big array in a data clause; kernels generated (module_RT 7, utils 1, drv lsm 1 + touch 2). Scanner `scan_byref.py --loose` on the 3 files: 0 candidates (`cc_H8INIT/scan.tsv`).

## Run test for the lead (build OPT2 tree with the hydro WRF build, then `infra/test1_hydro.pbs`)
`qsub -v BIN=<OPT2 wrf_hydro.exe>,ARMS="T1w:gpu T1w:gpu_r2 T1w:hhost T1w:gpu_g1" infra/test1_hydro.pbs` (4 ranks 2x2 and 1 rank; the 4-rank arms exercise the grouped halos and the edge copies on interior sides only; 1 rank exercises all four boundary copies).
Pass: gpu vs hhost byte identical for wrfout (SMOIS/SH2O/SFCHEADRT/...), CHRTOUT, RTOUT, HYDRO_RST (cmp_hydro.py), gpu vs gpu_r2 identical. First-step time: compare `Timing for main` step 1 (and the init time before step 1 in rsl) of gpu vs the OPT2-before arm; expect step 1 close to step 2 (managed-page migration moved into init). If the first step is still slow, check with `NVCOMPILER_ACC_TIME`/nsys whether `hyd_cpl_in_k` still faults: the residency pass assumes a device read fault migrates the page (if pages are only mapped remotely, replace the read in hyd_touch_* by a write-back of a loaded value into a device scratch).
Not covered by T1w: `HYDRO.TBL.nc` branch (hydrotbl_f exists), GW (GWBASESWCRT 0), UDMP_OPT 1, RT_OPTION 2 branch of the slope kernel (T1 uses rt_option 1): needs a variant namelist if wanted.
