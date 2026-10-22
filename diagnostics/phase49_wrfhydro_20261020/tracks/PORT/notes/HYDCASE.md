# HYDCASE (2026-10-20): WRF-Hydro test cases T1/T1w and the first run script (phase 49)

Nothing run with wrf_hydro.exe (build 7890077 still running when written). No source/tree/production touched.
Case prep ran on the login node (python, ~10 s); no PBS job submitted.

## Files
| path (under phase49_wrfhydro_20261020/) | what |
|---|---|
| `case_T1/make_fulldom.py` | generator of `Fulldom_hires.nc` (numpy + netCDF4, npl python); deterministic (re-run is byte identical, md5 8190a46d...) |
| `case_T1/check_fulldom.py` | reads the file back the way `module_HYDRO_io.F90` does (y flip, READ_ROUTEDIM loops) and checks it: ALL PASS |
| `case_T1/Fulldom_hires.nc` | 1245 x 1245 (y,x), 80.6 MB |
| `case_T1/hydro.namelist` | parsed with the exact `HYDRO_nlist` declarations of `config.F90` (gfortran test): ierr 0 |
| `case_T1/namelist.hrldas` | required, see trap 1 |
| `case_T1/{CHANPARM.TBL,HYDRO.TBL}` | copies of `hydro/template/HYDRO/` (HYDRO.TBL = 28 USGS classes + 19 STAS soils) |
| `case_T1/make_namelist.sh` -> `namelist.input`, `hydro_iofields.txt` | WRF namelist of the hydro arms |
| `case_T1w/make_wet.py` -> `case_T1w/wrfinput_d01` | wet-soil wrfinput (only SMOIS, SH2O differ from the original; checked) |
| `case_T1w/*` other | symlinks to case_T1 |
| `infra/test1_hydro.pbs` | the run test (arms, md5, comparisons) |
| `infra/cmp_hydro.py` | hydro output comparator (count / max abs / max ULP per variable) + `stats` activity mode |

Base: coast 5 km arm (`real_case_coast_5km_derecho_4a100/namelist.input`, `real_case_coast_inputs/5km/{wrfinput_d01,wrfbdy_d01,wrflowinp_d01,geo_em.d01.nc}`),
249 x 249 mass points, USGS (ISWATER 16, ISLAKE 28, ISURBAN 1, ISOILWATER 14 in geo_em), 4 soil layers.
geo_em LANDMASK == wrfinput LANDMASK (checked).

## What the reader requires (code reading, `hydro/Routing/module_HYDRO_io.F90`, `module_RT.F90`, `module_NWM_io.F90`)
* Global routing grid = (e_we-1)*AGGFACTRT = 249*5 = 1245 in x and y (`MPP_LAND_INIT(e_we-s_we-1, ...)`, `mpp_land.F90:1598`); netCDF dims ("y","x").
* All 2-D reads flip y (`readRT2d_*`, `nreadRT2d_*`: model j=1 = last file row): **file stores the north row first**; D8 codes are geographic
  (64 = N = model j+1). Integer fields are read with `nf90_get_var` into Fortran integers (any int type works; int32 used).
* Read for channel_option 3 / rt_option 1 / UDMP_OPT 0: TOPOGRAPHY, CHANNELGRID (>=0 channel), FLOWDIRECTION, LAKEGRID, LATITUDE, LONGITUDE,
  STREAMORDER, frxst_pts, LKSATFAC (missing -> 1000), RETDEPRTFAC (<0 -> 1), OVROUGHRTFAC (<=0 -> 1), CHAN_DEPTH (only GWBASESWCRT 3).
  Not read here: LINKID (channel_option /= 3 only), IMPERVFRAC (imperv_adj > 0 only), basn_msk (GW basins come from gwbasmskfil; written anyway).
* `x`, `y` coordinate variables are mandatory for NWM-format RTOUT (`output_rt_NWM`: nwmCheck -> hydro_stop); `crs` optional (not written).
* READ_ROUTEDIM consistency: every channel cell must point (D8) to a channel cell or be a pour point (target non-channel or off-grid),
  else "Apparent error in network topology" -> stop. STREAMORDER indexes CHANPARM.TBL (10 rows) -> must be 1..10.
* Ocean: TOPOGRAPHY -9999 (`ELRT < -9998` -> infiltration excess dumped, `Noah_distr_routing.F90`). FLOWDIRECTION is only used on channel
  cells; overland/subsurface directions come from TOPOGRAPHY (`SO8RT_D`, module_RT).
* LSM side: GEO_STATIC_FLNM = geo_em (`west_east/south_north`, HGT->HGT_M, XLAT->XLAT_M, LU_INDEX, SCT_DOM, ISWATER.. attrs); vegtyp/soiltyp
  are then overwritten by WRF's IVGTYP/ISLTYP (sys_cpl 2).

## Fulldom_hires.nc (T1 and T1w share it)
TOPOGRAPHY = bilinear refinement of geo_em HGT_M (not wrfinput HGT: smooth_cg_topo changes HGT by up to 223 m near the boundary), fine land mask =
block copy of LANDMASK (5x5 fine cells per LSM cell, the disaggregation mapping). Priority-Flood+epsilon (1 mm/cell) from outlets (land cells
touching water or the domain edge); D8 = direction to the cell it was reached from (acyclic by construction); written TOPOGRAPHY = filled DEM,
strictly decreasing along every D8 step in float32 (checked). Channels = accumulation >= 100 fine cells (100 km2).
Result: land 769,300 cells (49.6%), water 780,725 (TOPOGRAPHY -9999, CHANNELGRID -9999, FLOWDIRECTION 0); channel cells 31,447 (4.1% of land),
pour points 252 (to water or off-grid), Strahler 1..5 (15310/9342/4101/2177/517); 37,709 cells raised by filling (max 62.7 m);
LAKEGRID = frxst_pts = -9999; LKSATFAC 1000, RETDEPRTFAC 1, OVROUGHRTFAC 1, CHAN_DEPTH 1 m on channels; x/y synthetic centred metres (y descending).
Inland water (LANDMASK 0, IVGTYP 16, HGT_M up to 313 m) is treated like ocean (sink).

## hydro.namelist (key choices)
sys_cpl 2; DXRT 1000, AGGFACTRT 5; DTRT_TER = DTRT_CH = 10 (DT 30 must be a multiple: config.F90 stops otherwise; 3 sub-steps each);
SUBRTSWCRT 1, OVRTSWCRT 1, rt_option 1, CHANRTSWCRT 1, channel_option 3, GWBASESWCRT 0, UDMP_OPT 0, lake_option 0 (no route_lake_f), outlake 0;
rst_typ 0 (cold start: WRF SMOIS/SH2O copied in at the first call); out_dt 60 -> CHRTOUT + RTOUT at 00/01/02/03 (t0 written by HYDRO_ini);
rst_dt 180 -> one HYDRO_RST at 03:00 (rst_counts starts at 1) = the only fine-grid state dump for the comparison;
io_form_outputs 4 (NWM routines, raw floats, no scale/offset/compression -> ULP comparison possible), io_config_outputs 0 (all 5 RTOUT fields:
zwattablrt, sfcheadsubrt, QSTRMVOLRT, QBDRYRT, SOIL_M); HYDROTBL_F = hydro2dtbl.nc absent at start -> lsm_input reads HYDRO.TBL and writes
hydro2dtbl.nc (every arm writes its own; compared as an output). Empty `&reservoir_nlist` / `&NUDGING_nlist` groups (harmless if nudging is compiled).

## WRF namelist (case_T1/namelist.input = coast arm + make_namelist.sh)
run 3 h; time_step 30, use_adaptive_time_step .false. (30 = 6*dx_km, passes the default ratio check); nio_tasks_per_group 0; io_form_history 2,
history 60 min, 4 frames -> one wrfout with 00..03; iofields `+:h:0:SMOIS,SH2O,SFCHEADRT,INFXSRT,SOLDRAIN`; max_dom 1, sf_surface_physics 4,
Noah-MP opts as production (opt_tdrn default 0), USGS, 2x2. Everything else identical to the production arm (radt 5, WSM6, YSU, RRTMG, sst_update 1).

## T1w (case_T1w/wrfinput_d01)
Land (LANDMASK 1, ISLTYP /= 14) SMOIS = SH2O = 1.0 x MAXSMC(ISLTYP) (NoahmpTable.TBL STAS, = HYDRO.TBL MAXSMC) in all 4 layers; water unchanged (1.0).
All land TSLB >= 291.6 K (liquid). Noah-MP init clamps SMOIS to MAXSMC and sets SH2O = SMOIS (NoahmpInitMainMod.F90:109-127), so this is a no-op there.
Why 1.0 and not 0.95: FINDZWAT calls a layer saturated at SMC >= SMCREF, so 0.95 already gives lateral flow, but a cell exfiltrates only when
inflow hits a layer AT MAXSMC (SUBSFC_RTNG). Estimated lateral flux ~ 1000 m x 3e-3 m/s (SATDK*LKSATFAC) x 1.5 m x slope 1e-3 ~ 5e-3 m3/s per
1 km2 cell ~ 0.02 mm/h; the 0.05*MAXSMC gap (~3 cm) would need >> 3 h. At 1.0, convergent cells exfiltrate from the first call; overland flow starts
at a head of 0.001 mm (retention_depth 0.001 mm x RETDEPRTFAC, module_RT.F90:1084) -> overland routing (powf path) active within the first hour.
Channel inflow needs > 5 mm head on a channel cell (OV_RTNG sets retention 5.0 there) -> may not happen in 3 h. CHRTOUT streamflow is nonzero
anyway: channel_option 3 starts every node with HLINK from CHANPARM (0.02-0.3 m) that drains during the run (T1 too).

## infra/test1_hydro.pbs
1 node, 4 A100, premium, walltime 5 h, per-arm timeout 2400 s. Binary `tracks/PORT/bin/wrf_hydro.exe` (copied per arm, sha256 printed, also the
SHA256SUMS line). Each run dir: links to the coast arm's run/ tables + wrfinput/wrfbdy/wrflowinp, COPIES of hydro.namelist, Fulldom_hires.nc,
CHANPARM.TBL, HYDRO.TBL, namelist.hrldas, hydro_iofields.txt, geo_em.d01.nc; no hydro2dtbl.nc.
Arms (CASE:LABEL): T1:{gpu,gpu_r2,hhost,host}, T1w:{gpu,gpu_r2,hhost,host,gpu_g1}.
`hhost` = HYDRO_GPU_FORCE_HOST=1 only (added: the clean G-fallback of the hydro port, Noah-MP on the GPU in both); `host` = HYDRO_GPU_FORCE_HOST=1 +
NOAHMP_GPU_FORCE_HOST=1; `gpu_g1` = 1 rank 1x1 (no hydro halos). No prod arm (WRF_HYDRO binary needs hydro.namelist).
Per arm: `RESULT <case>_<label> SUCCESS|FAIL rc wall steps mean_s_step median_s_step wrfout md5set hydrofiles hydro_md5set`, the hydro switch line
from rsl.out.0000 ("WRF-Hydro routing on GPU ... T/F"), Noah-MP host-message count, `cmp_hydro.py stats` (streamflow, sfcheadsubrt, QSTRMVOLRT,
wrfout SFCHEADRT/INFXSRT/SOLDRAIN maxima). mean/median over steps 4..360 (hydro is inside the step; hourly history steps included).
Comparisons (cmp_wrfout.py of phase 44 + cmp_hydro.py): gpu vs gpu_r2 (identical expected), gpu vs hhost, hhost vs host, gpu vs host, T1w gpu vs gpu_g1.
Staging was dry-run in the scratchpad with a fake launcher (links, copies, nproc sed, env forwarding OK).

Submit (lead):

    cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase49_wrfhydro_20261020
    qsub infra/test1_hydro.pbs                                  # all 9 arms; outputs runs/<jobid>/
    qsub -v ARMS="T1:gpu T1:hhost" infra/test1_hydro.pbs        # subset

## Traps found in the code (relevant to any hydro run)
1. `config.F90:726` read_crocus_namelist() stops with "namelist.hrldas does not exist" in coupled WRF too: every run dir needs a namelist.hrldas
   (a `&CROCUS_nlist crocus_opt=0 /` file is enough).
2. Coupled hydro takes the soil depths from `-grid%zs` (module_wrf_HYDRO.F90:96-101), and WRF's ZS are layer CENTRES (0.05, 0.25, 0.7, 1.5 m in
   this wrfinput), so hydro's SLDPTH = 0.05/0.20/0.45/0.80 m and soil depth 1.5 m, not Noah-MP's 0.1/0.3/0.6/1.0 m. Upstream behaviour (ZSOIL8 in
   hydro.namelist is a dummy); affects GPU and host identically.
3. rst_typ 1 without a RESTART_FILE skips the first copy-in (module_wrf_HYDRO.F90:204); rst_typ is forced to 0 when RESTART_FILE is empty, and set 0 here.

## Open risks / uncertainties
1. Fulldom accepted by the Fortran reader is verified by code reading + check_fulldom.py, not by a run.
2. Coastline: land->ocean slopes are ~10 (elevation -9999), so coastal land cells drain to field capacity in the first steps (upstream NWM behaviour).
3. T1w: overland flow expected within the first hour; channel inflow from overland (> 5 mm head) is uncertain within 3 h (see above).
4. 1 vs 4 ranks: not expected bitwise (WRF decomposition and hydro reduction partials); informational, not a gate.
5. md5 of NWM netCDF-4 files: Fulldom re-generation was byte identical, so HDF5 adds no timestamps here; cmp_hydro.py compares values anyway.
6. Wall time unmeasured (host hydro on 1.55 M fine cells, 4 cores; GPU arms with host channel routing on managed pages).
