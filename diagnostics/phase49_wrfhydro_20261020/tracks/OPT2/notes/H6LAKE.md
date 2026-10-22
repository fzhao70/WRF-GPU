# H6LAKE (2026-10-21): WRF-Hydro lakes/reservoirs + GW bucket on the GPU (PLAN stage H6)

Tree: `tracks/OPT2/tree/WRFV4.8.0`. Patch: `notes/H6LAKE.patch` (diff -u vs the OPT tree copy; for
`module_HYDRO_drv.F90` only the 3 H6LAKE hunks are included, other agents' hunks filtered out, so apply with offsets).
Nothing built, run or submitted (compile check + login-node GPU unit test only).

## Files changed (additive; host routines unchanged except one upstream fix)
| file | change |
|---|---|
| `hydro/Routing/Reservoirs/Level_Pool/module_levelpool.F90` | SoA property copy `lpd_*`; `levelpool_dev_setup`; `LEVELPOOL_PHYSICS_DEV` (routine seq); `levelpool_run_one_dev` (routine seq); `levelpool_lakes_run_dev` + kernel `lpd_lakes_k`; `lake_gather_build` / `lake_gather_r8_dev` |
| `hydro/Routing/module_GW_baseflow.F90` | `simp_gw_buck_dev` + `gwd_build`, kernels `gwd_basin_sums_k`, `gwd_bucket_k`, `gwd_qinflow_k`, `gwd_zero2_k`; module CSR/scratch `gwd_*`; upstream fix `qout_spill = 0.` in `simp_gw_buck` |
| `hydro/HYDRO_drv/module_HYDRO_drv.F90` | `driveGwBaseflow`: selector block (`gw_use_gpu`), commented "phase 49 (H6LAKE) begin/end" |
| `hydro/MPP/module_mpp_GWBUCKET.F90` | unchanged (gw_sum_real / MPI stays host, same calls in the same order) |

## GW bucket (GWBASESWCRT 1 / 2 / >=4 with UDMP_OPT 0) -> `simp_gw_buck_dev` (same argument list)
Selector: `hydro_gpu_enabled()` (no `HYDRO_GPU_FORCE_HOST=1`), `MPP_LAND`, not `HYDRO_D`; else the unchanged host call.
1. `gwd_build` (host, once; rebuilt if ix/jx/numbasns change): per-basin CSR list of LSM cells built with the exact loops of
   `simp_gw_buck` (`do i; do j; do bas; if (gwsubbasmsk(i,j) == basnsInd(bas))`) -> host summation order. GWSUBBASMSK is
   static (written only by READ_SIMP_GW).
2. `gwd_basin_sums_k`: one thread per basin walks its list in order: clamp (<0 or >1000 -> 0) on read, `sum_perc8_surf`
   (OVRTSWCRT 0), `sum_perc8`, `ct_bas8 + 1` = the original statements -> bitwise identical partial sums
   (O(cells) instead of O(cells x basins)). Sums live in managed module arrays (the original's are host automatics).
3. `!$acc wait(1)`, then the three `gw_sum_real` (MPI, host) unchanged, also on ranks with numbasns = 0 (collective).
4. `gwd_bucket_k`: one thread per basin, the basin-loop statements in order; per-basin arrays of the original
   (net_perc, net_perc_surf, qin_gwsubbas_surf, sum_perc, ct_bas, real*8 z_gwsubbas) are thread locals.
5. `gwd_qinflow_k`: one thread per routing cell (`qinflowbase = 0`, then the original expression on stream cells).
   numbasns = 0: `gwd_zero2_k` only (no zero-size arrays in device clauses).
6. Ends with `!$acc wait(1)` (channel routing / GWOUT / restart read QINFLOWBASE, z/qin/qout on the host).
Not ported (host, documented): `simp_gw_buck_nhd` (UDMP_OPT 1: LUDRSL derived type with allocatable components,
updateLinkV, no Route_Link test domain); gw2d (GWBASESWCRT 3, `module_gw_gw2d`, 2130 lines: ADI line solves
pipelined across ranks (parysolv1/parxsolv1 Cart-shift recurrences), gwSoilFlux exp/pow, needs gw init files; not
feasible in this stage -> stays host). gw_strm_msk / gwbas_pix_ct / pix_ct_1 are init-only (host).

## Lakes / reservoirs (level pool) -> device-callable routines (call sites belong to H5CHAN)
The lake loops are in `module_channel_routing.F90` (H5CHAN's file); this agent did not edit it. Interface:
* `levelpool_dev_setup(reservoirs, nlakes, all_levelpool)` (host): copies the static properties of
  `rt_domain%reservoirs(:)` (`select type ... type is (levelpool)`) into managed `lpd_ar, lpd_we, lpd_maxh, lpd_wc,
  lpd_wl, lpd_dl, lpd_oe, lpd_oc, lpd_oa, lpd_opt` (size nlakes); cached by nlakes. `all_levelpool = .false.` if any lake
  is persistence / RFC (they read time-slice / RFC netCDF series during the run: stay host) or the build has RESERVOIR_D
  (diagnostic log only in the host path) -> caller keeps the polymorphic host loop.
* `LEVELPOOL_PHYSICS_DEV(lake_opt, qi0, qi1, ql, dt, H_in, ar, we, maxh, wc, wl, dl, oe, oc, oa, H_out, qo1, ierr)`:
  `!$acc routine seq`, all inputs VALUE (trap 3), statement-preserving copy of LEVELPOOL_PHYSICS (same statements, order,
  literals incl. integer `3`); `ierr = 1` where the original calls hydro_stop("Invalid lake option ...").
* `levelpool_run_one_dev(l, qi0, qi1, ql, dt, H_in, H_out, qo1, ierr, n, ar, we, maxh, wc, wl, dl, oe, oc, oa, opt)`:
  routine seq, = `reservoirs(l)%ptr%run(qi0, qi1, ql, H, qo, dt, ...)` for a level pool lake; for device per-link code
  (reach / channel_option 1-2 paths: `run(Qup, Quc, 0.0, RESHT(l), QLINK(k,2), DTRT_CH, ...)`); pass `lpd_*` into the
  kernel as dummies. The constant outputs of the level pool run (final_reservoir_type = 1, assimilated_value = -9999.0,
  source file "") must be set on the host by the caller. Reach path caveat: several links can point to the same lake
  (`LAKEIDX`, comment in drive_CHANNEL_RSL) -> keep those in serial order.
* `levelpool_lakes_run_dev(nlakes, lake_index, qlakeip, qlakei, qllake, resht, qlakeo, dtct, final_type, assim_value,
  assim_file)` (host driver, one device thread per lake, ends with wait(1), same hydro_stop text on error) replaces the
  gridded loop in drive_CHANNEL:
  ```
  do i = 1, NLAKES; if (lake_index(i) > 0) then
     call rt_domain(did)%reservoirs(i)%ptr%run(QLAKEIP(i), QLAKEI(i), QLLAKE(i), RESHT(i), QLAKEO(i), DTCT, ...)
     QLAKEIP(i) = QLAKEI(i)
  ```
  by `call levelpool_lakes_run_dev(NLAKES, lake_index, QLAKEIP, QLAKEI, QLLAKE, RESHT, QLAKEO, DTCT,
  rt_domain(did)%final_reservoir_type, rt_domain(did)%reservoir_assimilated_value,
  rt_domain(did)%reservoir_assimilated_source_file)` when `hydro_gpu_enabled() .and. all_levelpool`.
  **Precondition:** every array must be managed: QLAKEIP, QLLAKE (and QLLAKE8/QLAKEI8) are AUTOMATIC (host stack)
  locals of drive_CHANNEL -> make them SAVE allocatables in the device path. updateLake_grid (MPI) follows on the host
  (the driver has waited).
* `lake_gather_build(m, key, nlakes, start, idx)` (host, once) + `lake_gather_r8_dev(nlakes, nidx, m, start, idx, val,
  acc)` (async(1), caller waits): deterministic replacement of the lake-inflow scatter-adds in drive_CHANNEL,
  `QLLAKE8(LAKE_MSKRT(node)) += v(node)` and `QLAKEI8(LAKENODE(TO_NODE(i))) += QLINK(i,1)`: items in host loop order
  (iyw), key = lake id (<= 0 skipped); per lake the real values are added to the real*8 accumulator in item order ->
  bitwise the serial sum. `sum_real8` (MPI) stays host after a wait.
* Object side effects not reproduced on the device: `this%input%inflow/lateral_inflow/previous_timestep_inflow`,
  `this%state%water_elevation`, `this%output%outflow` of a `levelpool` object are written by run_levelpool_reservoir and
  never read for this type (LEVELPOOL_PHYSICS takes them via arguments; grep over hydro/: only the persistence hybrid
  reads its own state, and it is excluded) -> no effect on results; the host fallback re-initialises them from the
  arguments on every call.

## Uninitialised locals / upstream fix
* `simp_gw_buck`: `qout_spill` is read for every GWBASESWCRT (`qout = qout + qout_spill + qin_surf`) but assigned only in
  the GWBASESWCRT=1 branch -> uninitialised read for 2 and >=4. Fix (host and device): `qout_spill = 0.` at routine start
  (device: per basin). GWBASESWCRT=1 unchanged (assigned before use). Same bug in `simp_gw_buck_nhd` (not ported,
  not changed).
* Device locals are all written before read (sums zeroed per basin, qout_gwsubbas(bas) = 0 per basin as the original
  whole-array init, qinflowbase zeroed per cell).

## Transcendentals / libm sites moved to device
* GW: `EXP(ex*z_gwsubbas/z_mx)` (real*8, GWBASESWCRT 1 only). GWBASESWCRT 2 / >=4: none.
* Lakes: `sqrt` (exact) and `x**(3./2.)` (powf) in LEVELPOOL_PHYSICS_DEV.
* No reassociation: per-thread sums in the original order; no FMA-contractible add in the bucket statements except
  as the compiler chooses (same expressions).

## Compile check (`cc_H6LAKE/`, Derecho login, whole hydro chain, relative file names = `OPT/cc_FIX49/chain_rel.sh`)
* base (OPT tree): `base_chain.txt` 64/64 rc=0, 0 NVFORTRAN-W, 0 severe.
* final (OPT2 tree incl. other agents' current edits): `final_chain.txt` 64/64 rc=0, 0 W, 0 severe.
  module_levelpool: implicit copy = `firstbad` (reduction scalar) only; module_GW_baseflow: 0; module_HYDRO_drv: no new
  (the base `firstbad,nnegwgt,nnegsmc` + `copy(t)` from another agent's hunk). All new kernels `default(present)`, plain
  explicit-shape dummies only (no rt_domain/grid derived types, trap 2), no runtime automatics or array sections in
  device code (trap 1), no module arrays referenced inside kernels (passed as dummies, rule 9).
* Scanner `scan_byref.py --loose` on the 3 files: 0 candidates (`cc_H6LAKE/scan.tsv`).

## Unit test (`cc_H6LAKE/unit/`, derecho3 login A100, `build_run.sh`, results `run_1.txt`/`run_3.txt`, repeat `run_2.txt`)
Host routine vs device routine, same inputs, bitwise:
* lakes: 20,000 level pool objects (init through `levelpool%init`), 8 chained steps, polymorphic host loop
  (MPP form, 1/13 lakes lake_index = -99) vs `levelpool_dev_setup` + `levelpool_lakes_run_dev`; regimes at the end:
  qo>0 15956, overtop 3150, weir 4934, orifice 8708, dead pool 3208, lake_opt 2: 2857 -> RESHT, QLAKEO, QLAKEIP,
  assimilated_value, final_type, source_file: 0 differences (device powf matched host on these inputs).
* gather: 200,000 items into 37 lakes (out-of-range keys skipped): bitwise identical.
* GW: 60x50 LSM grid, 11 basins (gaps, 0 / -9999 cells, initial z up to 1.2 Zmax), 300x250 routing grid, 6 chained
  steps, GWBASESWCRT 1 (OVRTSWCRT 0/1), 2 (0/1), 4: z_gwsubbas, qin, qout, qinflowbase: 0 differences (incl. EXP).
* NVCOMPILER_ACC_TIME confirms the kernels ran on the GPU; repeat run identical. 26/26 comparisons bitwise.

## Test case `case_T1l/` (T1w wet soil + lakes + GW buckets)
* `make_fulldom.py` = case_T1 generator + `--lakes K --lake-radius R --gw-blocks B` (defaults reproduce case_T1: all 15
  variables value-identical to case_T1/Fulldom_hires.nc, only two long_name strings differ). Run:
  `make_fulldom.py --out Fulldom_hires.nc --lakes 6 --lake-radius 3 --gw-blocks 5` (~5 s).
* 6 lakes (29 fine cells each, R = 3): lake 1 straddles the 2x2 rank split (lake on 2 ranks: lake_index > 0 on both,
  updateLake_grid), lakes 2-6 interior. Per lake: 1 kept entry channel cell inside the lake (= lake node -> QLLAKE branch
  and pour point TYPEL 2 / LAKENODE -> QLAKEI), 1 outlet (CHANNELGRID = lake id -> QLateral = QLAKEO), 3-5 removed channel
  cells; NLINKS 31427 (= 31447 - 20), pour points 258. LAKEPARM.nc: OrificeE z_o-2, WeirE z_o+1, LkMxE z_o+3, ifd
  0.25/0.55/0.75/0.95 -> initial regimes orifice / orifice / orifice+weir / orifice+weir / orifice / orifice.
* GW: GWBASINS.nc 5x5 land blocks (17 of 25 ids present; blocks cross the rank split -> cross-rank basin sums),
  GWBUCKPARM.nc 25 rows (Coeff 0.5-2, Expon 2-5, Zmax 50 mm, Zinit 25-65 mm: some above Zmax -> spill), every present
  basin has stream cells (152..2919).
* `check_lakes.py`: ALL PASS (reads as hydro does; NLAKES, per-lake TYPEL 2 / outlet / lake node, outlet drains to a
  channel, OE < WE < MaxE, BASIN orientation = geo LANDMASK, BUCKPARM rows). `case_T1/check_fulldom.py` on the T1l
  Fulldom: all PASS except its "LAKEGRID all -9999" (expected for T1l).
* `hydro.namelist` = T1 + lake_option 1, route_lake_f LAKEPARM.nc, outlake 1, GWBASESWCRT 1, GWBUCKPARM_file,
  gwbasmskfil, output_gw 1; `hydro.namelist.gw2` = same with GWBASESWCRT 2. Both parsed with the HYDRO_nlist
  declarations (gfortran): ierr 0. Other inputs link to case_T1 / case_T1w.

## Run test for the lead (`case_T1l/test1l_hydro.pbs`, copy of infra/test1_hydro.pbs; BIN default tracks/OPT2/bin)
`qsub -q main@desched1 -v BIN=<OPT2 wrf_hydro.exe> case_T1l/test1l_hydro.pbs` (premium, WYOM0247, 1 node 4 A100, 3 h runs).
Arms (CASE T1l, 2x2 unless noted): gpu, gpu_r2, hhost (HYDRO_GPU_FORCE_HOST=1), gpu_gw2 / hhost_gw2 (GWBASESWCRT 2),
gpu_g1 (1 rank). Hashes and compares wrfout + CHRTOUT, RTOUT, LAKEOUT, GWOUT, HYDRO_RST (resht, qlakeo, qlakei,
z_gwsubbas), hydro2dtbl (`case_T1l/cmp_hydro_l.py` = infra/cmp_hydro.py + LAKEOUT/GWOUT patterns).
Expected: gpu = gpu_r2 bitwise; gpu_gw2 = hhost_gw2 bitwise (no libm in the GW=2 path); gpu vs hhost bitwise or
GPU-vs-GPU gated (device EXP; the unit test found 0 differences). Lakes run on the host in every arm until H5CHAN
wires `levelpool_lakes_run_dev`; with it, lake outputs (LAKEOUT, resht) are the libm (powf) gate.
Check in rsl/LAKEOUT that lakes are active (QLAKEO > 0 from the start: initial RESHT above OrificeE) and GWOUT
qout > 0. Also re-run T1/T1w gpu vs OPT: unchanged (GWBASESWCRT 0, lake_option 0 never reach the new code).

## Risks
1. Per-basin gather = one thread per basin walking up to ~2500 LSM cells (T1l) / O(10^5) for large real basins:
   serial latency per call (~ms); ordered by design (bitwise). Not measured.
2. `default(present)` on managed arrays (as all hydro ports); a non-managed actual (host automatic) faults -> the
   drive_CHANNEL locals QLAKEIP/QLLAKE/QLLAKE8/QLAKEI8 must become allocatables before H5CHAN calls the lake driver.
3. `lpd_*` / `gwd_*` caches are per process, single domain (keyed by sizes); a second hydro domain is not supported
   (WRF-Hydro coupled runs are single-domain here).
4. The GW device path depends on INFXSRT/SOLDRAIN having been completed by the preceding HYDRT kernels (they end with
   wait(1)); all GW kernels use queue 1.
