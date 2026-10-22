# H5CHAN (2026-10-21): WRF-Hydro channel routing on the GPU (PLAN stage H5) + H6LAKE lake wiring

Tree: `tracks/OPT2/tree/WRFV4.8.0`. Patch: `notes/H5CHAN.patch` (diff -u vs the OPT tree copy, 2 files).
Nothing built, run or submitted. `module_HYDRO_drv.F90` and `mpp_land.F90` NOT touched (selectors live in
`module_channel_routing.F90`). Originals of my two files before editing: `cc_H5CHAN/orig/`.

## Files changed
| file | change |
|---|---|
| `hydro/Routing/module_channel_routing.F90` | selectors in `drive_CHANNEL` (channel_option 3 and 1/2) and `drive_CHANNEL_RSL` (1/2); device code at the end of the module (`chd_*` routine-seq copies, `chk_*` kernels, `chn_*` host drivers, module scratch); upstream fix in `SUBMUSKINGCUNGE` |
| `hydro/MPP/module_mpp_ReachLS.F90` | new `gbcastReal2_2col` (both QLINK columns: one gather + one MPI_Bcast) |
| `hydro/Routing/module_NWM_io.F90` | upstream fix (run-time round, see below): Route_Link open in `output_chrt_NWM` via `nf90_open` |

## Selector (per call, host)
`chn_dev` = `MPP_LAND`, not `HYDRO_D`, `did == 1`, `hydro_gpu_enabled()` (HYDRO_GPU_FORCE_HOST=1 -> host) and
* channel_option 3: `gwBaseSwCRT /= 3` (gw2d channel exchange stays host) and `chn_diff_ready` = .true.;
* channel_option 1/2 (drive_CHANNEL, UDMP_OPT 0): `chn_reach_ready` and `chn_lat_ready`;
* RSL (UDMP_OPT 1): not `WRF_HYDRO_NUDGING`, not `channel_bypass`, `chn_reach_ready(blocked = diversions_active)`.
The `*_ready` functions run once (cached state), are collective (`mpp_land_max_int1` of a bad flag) so all ranks take
the same path (device and host halos use different MPI messages). With `chn_dev = .false.` every original statement
runs unchanged (host blocks only wrapped in `if/else`). T1/T1w with HYDRO_GPU_FORCE_HOST=1 = OPT host path.

## (a) Gridded diffusive wave, channel_option 3 -> `chn_diff_dev` (replaces the whole option-3 branch)
* Host control flow kept: DTCT doubling/halving, `crnt` loop, KRT/DT_STEPS, `mpp_same_int1(flag)`, lakes (MPI).
* Node loops (iyw order = `nlinks_index`) as kernels, one thread per node, each thread writes only its own node:
  lateral inflow (`chk_lat`; `QLateral(CH_NETLNK(CHANXI(i),CHANYJ(i)))` is node i: checked), face flows (`chk_diff2`,
  `chk_diff11`), Courant check (`chk_unstable`, reduction(min) of 99/-99 = same flag), volume/depth (`chk_vol`: DIFFUSION,
  HEAD bisection, CD; own node only).
* Scatter-adds -> ordered gathers (CSR lists in host loop order, built once): `QSUM8(TO_NODE(i)) += QLINK(i,1)`
  (TYPEL 0) starts from 0 and adds in iyw order (real*8, bitwise); `QSUM = QSUM8` then `QSUM(FROM_NODE(i)) -= QLINK(i,1)`
  per target in iyw order. Lake accumulations `QLLAKE8(LAKE_MSKRT)`, `QLAKEI8(LAKENODE(TO_NODE))`: one device thread
  over the (short, static) list of lake / lake-inflow nodes in iyw order (bitwise).
* Halos: device `MPP_CHANNEL_COM_REAL/_REAL8` = `chn_com_dev/chn_com8_dev`: pack kernel (grid scratch = -999, frame
  lines 1,2,n-1,n = node values), FIX49 `MPP_LAND_COM_GRP_DEV` (same flag: 99 copy / 0 sum), unpack kernel (frame cells
  with link_location > 0 and value /= -999). Exact because link_location is injective on the frame (checked).
  Grouped: HLINK+CVOL (start), CVOLTMP+CD+HLINKTMP (one exchange; host did CVOLTMP, CD, lake sum, HLINKTMP: the lake sum
  does not touch them).
* Lakes (H6LAKE interface): `levelpool_dev_setup(rt_domain%reservoirs, NLAKES, all_lp)`; all level pool ->
  `levelpool_lakes_run_dev(NLAKES, lake_index, QLAKEIP, QLAKEI, QLLAKE, RESHT, QLAKEO, DTCT, final_type, assim_value,
  assim_file)` (device, ends with wait), else the polymorphic host loop. `sum_real8` and the 5 `updateLake_grid` stay host.
  The drive_CHANNEL automatics QLAKEIP/QLLAKE/QLLAKE8/QLAKEI8 are replaced in the device path by persistent managed
  module allocatables `chd_qlakeip/chd_qllake/chd_qllake8/chd_qlakei8` (allocated once in `chn_diff_ready`; semantics
  equal: drive_CHANNEL resets them every call). The host-path automatics themselves are left as they are (host path
  must stay statement-identical; the device path never passes them to device code).
* Static fatal errors (all hit by the host path in its first call, so checked once on the host with the same message
  and hydro_stop): node_area = 0; DIFFUSION channel coefficients (every node reaches DIFFUSION: TYPEL 0 in the final
  QLINK loop, 1/2 in the volume loop); TYPEL not 0/1/2. The device copies therefore carry no stops.
* Exactness checks -> host path on all ranks if violated (printed once): node/FROM/TO/LAKENODE/lake indices in range,
  CH_NETLNK(CHANXI(i),CHANYJ(i)) = i, link_location injective on the frame.

## (b) Reach routing, channel_option 1/2 (drive_CHANNEL UDMP_OPT 0, and drive_CHANNEL_RSL)
Key fact: inside one routing sub-step the host loop is Jacobi: every link reads only gQLINK (previous sub-step,
broadcast before the loop), its own QLINK(k,1), QLateral(k), HLINK(k); it writes its own tmpQLINK/velocity/qloss/HLINK.
So no topological levels are needed: one thread per link, upstream inflows summed in the gtoNode order of the host
(`do n = 1, gtoNode(k,1)`, `!$acc loop seq`; RSL: positive values only, not for TYPEL 2) -> identical sums.
* Lateral inflow (drive_CHANNEL): `LQLateral(k) +=` over grid channel nodes -> per-reach ordered gather (CSR in iyw order,
  the CH_LNKRT_SL / LAKE_MSKRT branch per node), then `updateLinkV` (host MPI, after wait). RSL lateral (LUDRSL derived
  type) stays host.
* Per sub-step: `chn_reach_bcast_dev` (wait, `gbcastReal2_2col` = one gather + one Bcast for QLINK(:,2) and QLINK(:,1)
  into managed gQLINK), `chk_links` kernel (tmpQLINK=0, MUSKING / SUBMUSKINGCUNGE copies), reservoirs, `updateLake_seq*`
  (host, unchanged), `chk_copyback` (QLINK(k,2)=tmpQLINK unless TYPEL 1 / RSL 2; QLINK(k,1)=QLINK(k,2)).
* Reservoir links (TYPEL 1): independent of the channel links (write only their own QLINK/tmpQLINK, RESHT, QLAKEO,
  QLAKEI), processed after the kernel in link order. All lakes level pool (H6LAKE) -> `chk_res_links`: one device
  thread, link order (several links may feed one lake), `levelpool_run_one_dev(l, Qup, Quc, 0.0, DTRT_CH, RESHT(l), ...)`,
  then the constant run outputs (final_reservoir_type 1, assimilated value -9999, source "") on the host; else the
  polymorphic host calls with the same arguments. A lake index 0 or > NLAKES (host UB) keeps the host loop.
* Fatal SUBMUSKINGCUNGE coefficient check (every non-reservoir link, first sub-step) done once on the host (same text).
  `D == 0` -> error code (unreachable for dt > 0). The two WARNING prints (no convergence, negative channel loss) become
  per-sub-step counts + first link printed by the host ("(GPU path, n links)"): stdout differs, values do not.
* Diversions active (RSL) or nudging builds -> host path (calculate_diversion / nudge routines are host code).

## Device functions (statement-preserving copies)
`chd_diffusion`, `chd_head`, `chd_areaf`, `chd_sgnf`, `chd_musking`, `chd_submc`: same statements/literals/order; scalar
inputs VALUE (trap 3), outputs into the caller's local scalars (no array element passed by reference); loop-carried
locals of the DO WHILE/GOTO loops VOLATILE (trap 4: HEAD hl/hu/hr/hrold/fl/fr/error/maxiter; SUBMC h, h_0, h_1,
rerror, aerror, iter, maxiter, tries, Qj_0, Qj, C1-C4, D, WPk, Km, X, Ck, R, Twl, WP, WPC, AREA, AREAC). No runtime-size
automatics or array sections in device code (trap 1); kernels see only explicit-shape dummies (no rt_domain/grid, trap 2);
module scratch passed as dummies (rule 9).
Transcendentals now on the device: DIFFUSION `R**(2./3.)`, `sqrt`; SUBMC `R**(2./3.)`, `R**(5./3.)`, `(h-bfd)**(2./3.)`,
`**0.5`, `**2.0`, `sqrt`; level pool `x**(3./2.)`, `sqrt` (H6LAKE). HEAD and MUSKING: no libm.
Not bitwise vs host by construction: `Q_GW_CHAN_FLUX(i) + (...)` with Q_GW_CHAN_FLUX = 0 is `qgwf + (...)` with a local
`qgwf = 0.` (only a -0.0 sum could differ in sign).

## Upstream fix (host and device)
`SUBMUSKINGCUNGE` no-flow branch (`ql, qup, qdp <= 0`) computes `qloss = ChannK*dx*WPk` and tests `(qloss*dt)/D >
(ql*dt)/D - C4` with WPk, D, C4 never set (undefined; on the host = the previous link's stack values). Fix: `WPk = 0.,
C4 = 0., D = dt` at routine start. Flowing links set all three in their first secant iteration -> unchanged. qloss is
only output (CHRTOUT with channel_loss_option > 0). T1/T1w (channel_option 3) never call it.

## Compile check (`cc_H5CHAN/`, Derecho login, relative names, `cc_my.sh` = OPT chain .mod seed + my files)
Base (OPT tree, `OPT/cc_FIX49/final_chain.txt`): ReachLS, channel_routing 0 W / 0 severe / 0 implicit copy.
Final (`cc_H5CHAN/final/`): module_mpp_ReachLS rc 0, 0 W, 0 severe, 0 implicit; module_levelpool (H6LAKE, needed .mod)
rc 0; module_channel_routing rc 0, 0 W, 0 severe, implicit copy = reduction scalars only (`f`; `fl,fb,nl,nc,fc`);
dependents module_UDMAP, module_GW_baseflow, module_HYDRO_io, module_RT, module_NWM_io, module_HYDRO_drv all rc 0, 0 W
(drv implicit copies 3 = other agents' hunks, not mine). All new kernels `default(present)`.
SASS (`cuobjdump -sass`): 32 device functions, 0 malloc/free. Scanner `scan_byref.py --loose` on both files:
0 candidates (`cc_H5CHAN/scan.tsv`).

## Test cases
* Gridded channel (channel_option 3): existing T1 / T1w (`infra/test1_hydro.pbs`, BIN = OPT2 binary); lakes in the
  gridded path: H6LAKE `case_T1l/test1l_hydro.pbs` (6 level pool lakes: lake nodes, TYPEL 2 inflow nodes, outlets,
  a lake on 2 ranks).
* New `case_T1r/` (reach routing): `make_fulldom.py` = case_T1 generator + `--routelink Route_Link.nc` (reach network from
  the same CHANNELGRID; LINKID added to Fulldom, all other 15 variables value-identical to case_T1, checked). Run:
  `make_fulldom.py --out Fulldom_hires.nc --routelink Route_Link.nc` (5 s). 2810 reaches (chains between confluences,
  11.2 cells/reach mean, 252 pour-point reaches, up to 3 upstream reaches, orders 1-5: 1545/714/337/162/52), acyclic,
  ids <= channel cells (module_RT `buf(GNLINKS)`), Qi = 0.05*2^(order-1) m3/s (every reach starts with flow -> MC iterates
  from the first sub-step), So >= 1e-5, Kchan 0, no lakes. Reaches cross the 2x2 rank split (cross-rank updateLinkV sums,
  gtoNode across rank blocks). `hydro.namelist` = T1 + channel_option 2 + route_link_f; `hydro.namelist.mk` = channel_option
  1. Other inputs link to case_T1 / case_T1w (wet soil, so QSTRMVOLRT lateral inflow becomes nonzero).
* RSL (UDMP_OPT 1) device path: compiled, not exercised (needs a spatial-weights UDMAP file; none on disk).

## Run test for the lead (build OPT2 first)
1. `qsub -q main@desched1 -v BIN=<OPT2 wrf_hydro.exe> case_T1r/test1r_hydro.pbs` (arms T1r: gpu, gpu_r2, hhost, gpu_mk,
   hhost_mk, gpu_g1). Expect: gpu = gpu_r2 bitwise; gpu_mk vs hhost_mk bitwise (Muskingum: no libm; reach lateral sums,
   gathers, copies exact); gpu vs hhost GPU-vs-GPU gate (MC powf/sqrt); rsl.out.0000 shows
   "phase 49 H5CHAN: reach routing (channel_option 2) on the GPU". Compare CHRTOUT streamflow/velocity/head + HYDRO_RST qlink, hlink.
2. `infra/test1_hydro.pbs` arms `T1:gpu T1:hhost T1w:gpu T1w:gpu_r2 T1w:hhost T1w:gpu_g1` with BIN = OPT2:
   rsl shows "gridded channel routing (channel_option 3) on the GPU"; gpu = gpu_r2; gpu vs hhost: channel fields
   (CHRTOUT streamflow/head, HYDRO_RST hlink/cvol/qlink) GPU-vs-GPU gate (DIFFUSION powf), everything upstream of the channel
   (RTOUT, SMOIS, sfcheadrt) as before. hhost must equal OPT hhost bitwise (host path untouched).
3. `case_T1l/test1l_hydro.pbs` (H6LAKE): gridded lakes now on the device (levelpool_lakes_run_dev): LAKEOUT/resht/qlakeo
   are a libm (powf) gate; gpu = gpu_r2.
4. Timing: compare T1w gpu mean/median s/step vs OPT (0.1078 / 0.0773): host channel loops over ~31k nodes with page
   migration are gone; per Courant sub-step ~10 kernels + 6 grouped halos + 1 reduction sync + mpp_same_int1.

## Risks
1. Device path untested at run time (no GPU job allowed); unit-level only by compile/scan/SASS.
2. `default(present)` relies on managed actuals: all are rt_domain allocatables or module allocatables (drive_CHANNEL
   automatics are never passed to device code).
3. Courant flag uses the same expression on the device; FMA contraction could flip a borderline -0.01 test vs host
   (GPU-vs-GPU gate covers it).
4. Single domain only (did = 1); a nested hydro domain falls back to the host path.
5. QLateral = 0 at the top of drive_CHANNEL still runs on the host (unchanged statement): small page migration per call.

## Run-time round (2026-10-21, after lead build 7895946 / test 7895949: all T1r arms died at hydro init)
### Diagnosis (data)
* Debug arm with `NVCOMPILER_TERM=trace` (job 7896311, runs/h5dbg_7896311): SIGSEGV in `pgf90_copy_proc_desc_i8`; the
  OPT binary (no round-3 code at all, job 7896317, runs/h5dbg_7896317) dies identically -> not round-3 code.
* gdb backtrace (job 7896322, `T1r_dbg1/gdb.log`): `output_chrt_nwm () at module_NWM_io.F90:564` <- `hydro_out`
  (`module_HYDRO_drv.F90:347`) <- `hydro_ini` (2024): the t0 CHRTOUT. Line 564 =
  `orchestrator%IO_Manager%netcdf_layer%open_file(route_link_f, ...)`; `orchestrator%init` (which allocates
  `IO_Manager%netcdf_layer`) is never called in WRF-coupled runs (grep: no caller in hydro/ or CPL) -> polymorphic call on an
  unallocated object. Reached only for `channel_option /= 3` with `io_form_outputs /= 0` (T1/T1w/T1l never get there).
### Fixes
1. `module_NWM_io.F90:564` (upstream bug, file owned by nobody in round 3): call `nf90_open` directly (the commented
   alternative on the next line; `open_file => nf90_open` in io_manager.F90, so the same operation). Only the reach-routing
   CHRTOUT path executes it.
2. `module_channel_routing.F90`: `rt_domain%qloss` is allocated only for channel_option 2 (module_RT.F90:435), so the
   channel_option 1 device path received an unallocated array in an explicit-shape dummy. `chn_reach_links_dev` now takes
   `qloss(:)` and passes a placeholder (`chd_qlph`, never touched by MUSKING) for channel_option 1.
Compile: module_NWM_io, module_NWM_io_dict, module_channel_routing rc 0, 0 W, 0 severe (cc_H5CHAN/final).
Private rebuild: job 7896344 (`infra/build_hydro.pbs`, TREE=OPT2, OUT=tracks/OPT2/bin_h5), 19 min, wrf_hydro.exe sha256
3ba547ed... (lead's tracks/OPT2/bin untouched; the OPT2 tree objects were rebuilt in place).

### T1r test, job 7896529 (runs/7896529, BIN = tracks/OPT2/bin_h5), all 6 arms SUCCESS, 360 steps
| arm | mean / median s/step | result |
|---|---:|---|
| gpu | 0.0859 / 0.0557 | "reach routing (channel_option 2) on the GPU"; streamflow active (sum 322 -> 6934 m3/s over 3 h, all 2810 reaches > 0) |
| gpu_r2 | 0.0859 / 0.0557 | = gpu bitwise (wrfout + all 10 hydro files) |
| hhost | 0.2134 / 0.1825 | wrfout = gpu bitwise; CHRTOUT/HYDRO_RST differ (below) |
| gpu_mk / hhost_mk | 0.0857 / 0.2117 mean | **bitwise identical** (wrfout + all hydro files): Muskingum has no libm -> the reach framework (lateral gathers, combined gather/bcast, kernels, copy-back) is exact |
| gpu_g1 | 0.1633 / 0.1067 | 1 rank, informational (WRF decomposition differs) |
gpu vs hhost (Muskingum-Cunge): RTOUT/wrfout identical; CHRTOUT streamflow/velocity/head and HYDRO_RST qlink/hlink differ in about half
of the reaches (01:00: 1384/2810, max |dQ| 115 m3/s; network totals 3220 vs 3102 m3/s). Not a code defect, shown by a unit test:
### Unit test (`cc_H5CHAN/unit/`, derecho3 login A100; mc_mod.F90 = the two routines extracted verbatim from the tree file)
200,000 random MC solves (T1r-like parameters, 20% with depth -999), same inputs:
* device copy run on the HOST vs host original, FMA off: **0 differences** (statement equivalence); with FMA on: 128 at
  rounding level, 0 > 1e-3.
* GPU vs host: 26.6k differ, 31-32 depths > 0.1% (fma on or off).
* host original alone, FMA on vs off: **623 depths > 0.1% (max rel 1e4)**, 52k flows differ. The secant solver stops on step
  size (rerror <= 1%), not on the residual, so a 1-ULP change can stop it at a different depth; the GPU-vs-host spread
  (libm powf/sqrt) is 20x smaller than the host's own FMA sensitivity.
* Without VOLATILE the device spread grows to 863 > 0.1% (FMA contraction across the iteration; with -gpu=nofma it returns
  to 31): VOLATILE stays.
Verdict: channel_option 2 = GPU-vs-GPU gate (repeat bitwise: PASS); channel_option 1 = bitwise vs host (PASS).
