# H7OVN (2026-10-21): rt_option=2 overland routing (ROUTE_OVERLAND2) + stream nudging on the GPU

Tree `tracks/OPT2/tree/WRFV4.8.0`; patch `notes/H7OVN.patch` (diff -u vs OPT, 4 files). Nothing built/run/submitted.
All edits are inside blocks marked `H7OVN`. Host path (`HYDRO_GPU_FORCE_HOST=1`) and rt_option=1 device path unchanged.

## Files changed
| file | change |
|---|---|
| `hydro/Routing/Noah_distr_routing_overland.F90` | `OV_RTNG_dev`: `if(rt_option.eq.1) RO1_dev else ROUTE_OVERLAND2_dev` (same branch as OV_RTNG); new `ROUTE_OVERLAND2_dev` + kernels `hyd_ro2_xedge_k/_xcell_k/_yedge_k/_ycell_k` |
| `hydro/Routing/Noah_distr_routing.F90` | `OverlandRouting_drv` selector widened: `rt_option .eq. 1` -> `(rt_option .eq. 1 .or. rt_option .eq. 2)` (namelist allows only 1, 2) |
| `hydro/MPP/mpp_land.F90` | `MPP_LAND_COM_GRP_DEV`: optional last argument `phase` (1 = LR only, 2 = UB only); absent = unchanged (all existing callers) |
| `hydro/nudging/module_stream_nudging.F90` | `nudge_term_all`: selector `#if MPP_LAND && !HYDRO_D` -> `nudge_term_all_dev`; new `nudge_term_all_dev`, kernel routine `ndg_apply_k` |
module_HYDRO_drv.F90 and module_channel_routing.F90: NOT edited (no hook needed, see nudging).

## 1. ROUTE_OVERLAND2 (rt_option 2)
Original: x sweep over edges (i,i+1) (i=1..XX-1, all j) with scatter `Dh(i,j)-=t`, `Dh(i+1,j)+=t` and boundary branches
(i=1 & sfx<0 & left_id<0: Dh/QBDRY(i,j)/QBDRYT `+qqsfc*1000.`; i=XX-1 & sfx>0 & right_id<0: clamped t2 `-` from
Dh/QBDRY(i+1,j)/QBDRYT), `H=H+DH`, `MPP_LAND_LR_COM(H)`, `LR_COM(QBDRY)`; then the same in y with UB halos.
h is not modified during a sweep, so iterations are independent except for the DH/QBDRY/QBDRYT updates.
- Edge kernel (thread = original iteration): identical statements (GOTO 998/999 -> `exit` of a one-trip `loop seq`);
  writes q_sfcflx_x/y(i,j) (own element) and per edge: `act` (Dh update reached), `ead` (t), `btyp` (1/2 boundary branch),
  `bval` (qqsfc resp. t2); packs the boundary-edge flags/values of i=1, i=XX-1 (x) and j=1, j=YY-1 (y).
- Cell kernel: `d=0`; edge (i-1,i) first [`d+ead`, then if btyp 2: `d-bval`, `QBDRY-bval`], then edge (i,i+1)
  [`d-ead`, then if btyp 1: `d+bval*1000.`, `QBDRY+bval*1000.`] = the serial order of operations on each cell
  (iteration i-1 precedes i); `h=h+d`. Each QBDRY cell gets at most one update per sweep. -> bitwise DH/H/QBDRY.
- QBDRYT (scalar): host replay after `wait(1)` in serial order (x: per j, i=1 then i=XX-1; y: row 1 then row YY-1;
  YY=2 / XX=2 handled), accumulator `REAL, VOLATILE` because nvfortran -O2 otherwise vectorises (reassociates) the
  conditional sum (`-Minfo=vect`: "loop containing reductions"; with VOLATILE: "not vectorized").
- Halos: `MPP_LAND_COM_GRP_DEV(...,99, 1,h, 1,QBDRY, ..., phase=1)` (LR) and `phase=2` (UB) = the two LR_COM / UB_COM
  calls (distinct arrays, same operation sequence; FIX49 equivalence argument).
- Scratch: SAVE allocatables (ead,bval,act,btyp (XX,YY); pv,pf (max(XX,YY),4)), reallocated on size change.
  Every element read is written first in the same call (uninitialised-read free). Kernels: explicit-shape dummies,
  `default(present)`, async(1); no device calls, no derived types (-Minfo: present lists in bounds; implicit copies only
  the existing `sfcrt_flag` reduction).
- Transcendentals on device: `hh**(5./3.)` (powf), `(abs(sfx))**0.5` (pow or sqrt, compiler's choice), as host.
  Upstream behaviour kept: flow only moves for tmp_adjust>0 (the i=1/j=1 boundary branches are unreachable but ported).

Unit test (`cc_H7OVN/unit/`, `run.sh`, result `run.txt`): original ROUTE_OVERLAND2 vs ROUTE_OVERLAND2_dev (kernels built
`-acc=host`, macros -O2 flags; no GPU on the login nodes), stub halos, 3 sub-steps, sizes 7x5, 2x6, 6x2, 251x249, six
neighbour patterns: **24/24 bitwise** (h, QBDRY, q_sfcflx_x/y, QBDRYT; before the VOLATILE fix 4/24 differed in QBDRYT only).
Not covered: device libm (powf) and multi-rank halos -> run-time test below.

## 2. Stream nudging (nudging/module_stream_nudging.F90)
**Not compiled in our build**: hydro/macros has `CPPFLAGS = -DMPP_LAND -DWRF_HYDRO` (no `-DWRF_HYDRO_NUDGING`) and
`hydro/Makefile.comm` has no `make -C nudging`. Ported behind the existing guard.
nudge_term_all is called only from drive_CHANNEL_RSL (reach routing, UDMP_OPT=1, channel_option 1/2), once per channel
sub-step, after `QLINK(:,1)=QLINK(:,2)`. Original cost: `nudge_term_link` for EVERY local link (character date arithmetic
`geth_newdate` + `any()` over every obs time), then `discharge(l,2)+theNudge`, `nudgeAdj=d2-d1`, `d1=d2`.
- Exactness argument: for a link in neither `obsTimeStr(tt)%allCellInds` (any tt) nor `obsStaticStr_SoA%obsCellInd`,
  nudge_term_link has no side effect and returns its parameter `zero = 1.e-37` (all tt skipped at the allCellInds test,
  weighting=zero < 1e-8, persistence branch returns at the obsCellInd test).
- `nudge_term_all_dev`: `!$acc wait` (all queues), gather+bcast of discharge (host/MPI, unchanged), t0Discharge, mark the
  union of both index sets (local range) on the host, call the ORIGINAL nudge_term_link for marked links in ascending
  order (= original order of every call with side effects: temporalPersistence lastObs shifts) -> identical values;
  kernels: nv=zero, nv(marked)=value, `discharge(l,2)=discharge(l,2)+nv(l)`, `nudgeAdj=d2-d1`, `d1=d2`, wait(1).
  Bitwise vs host by construction; no device transcendentals. Gauge/obs work (files, strings) stays host (per gauge,
  O(gauges x obs times)); the O(links) part runs on the device. Remaining host touch of discharge: the
  ReachLS_write_io gather (whole array, as the original).
- Deviation only in undefined behaviour: original with unallocated obsTimeStr / obsCellInd would index unallocated arrays;
  the device path skips them (allocated() guards).
- `nudge_apply_upstream_muskingumCunge` (called per link inside the MC loop of module_channel_routing.F90:2049) is
  unchanged. Hook for whoever ports the MC loop to the device (H5CHAN/lead; not edited here): the routine reads the
  character array `rt_domain(1)%gages(k)` (derived type + string compare = not device-callable). Replace line 2049 by
  an integer flag precomputed once on the host, e.g. `gflag(k) = merge(0,1, rt_domain(1)%gages(k) .eq. rt_domain(1)%gageMiss)`,
  and inline in the kernel: `if (gflag(k) .ne. 0) then; Qup = Qup + nudge(k); Quc = Quc + nudge(k); end if`
  (same two additions; avoids a by-ref routine-seq call, trap 3).

### Build change for nudging (lead; not applied)
1. `hydro/macros`: `WRF_HYDRO_NUDGING = -DWRF_HYDRO_NUDGING` and `CPPFLAGS = -DMPP_LAND -DWRF_HYDRO -DWRF_HYDRO_NUDGING -I../Data_Rec`
   (the variable also switches the nudging prerequisites in Routing/Makefile).
2. `hydro/Makefile.comm` (BASIC): add `make -C nudging` after `make -C Data_Rec` (needs Data_Rec, OrchestratorLayer,
   utils, MPP/module_mpp_ReachLS) and before `make -C Routing`.
3. `hydro/nudging/Makefile` is stale upstream: OBJS lists `module_nudging_io.o`, but the source is `nudging/io/module_nudging_io.F90`.
   Use `OBJS = module_date_utils_nudging.o module_nudging_utils.o io/module_nudging_io.o module_stream_nudging.o` and rename the
   dependency target to `io/module_nudging_io.o` (suffix rule then compiles io/…F90; the .mod lands in nudging/, copied by `cp *.mod ../mod`).
4. Whole hydro lib + WRF relink must be rebuilt (the flag changes Data_Rec/rt_include.inc, config.F90 namelist, module_RT,
   module_HYDRO_io, module_channel_routing, module_HYDRO_drv). No WRF (non-hydro) source uses the flag (grep).
   build_hydro.pbs gate "68 expected objects" becomes 72.
5. A nudging binary cannot run T1/T1w/T1w2: init_stream_nudging runs whenever CHANRTSWCRT/=0 and opens nudgingParams.nc
   (hydro_stop if missing); nudging itself acts only with reach routing. Keep it a separate binary.
Compile check of this configuration (whole chain, 68 files incl. 4 nudging files, `-DWRF_HYDRO_NUDGING`):
`cc_H7OVN/new_ndg_chain.txt` all rc=0, 0 W, 0 S; base `base_ndg_chain.txt` (OPT sources) identical counts.

### Synthetic nudging inputs (`case_T1n/make_nudging_inputs.py`)
Writes Route_Link.nc copy with `gages` (N synthetic ids on the highest-order links if none), nudgingParams.nc (R=0 -> no
netwkReExFile, G=1, tau=15 min, qThresh/expCoeff), 15-min usgsTimeSlice files over the run window, and the `&NUDGING_nlist`
group (temporalPersistence=.true. to exercise the lastObs side effects). Format from module_nudging_io.F90 readers; tested on a
fake 20-link Route_Link (ncdump checked). **Blocked**: no reach-routed case exists (needs Fulldom LINKID, Route_Link.nc,
UDMP_OPT=1 spatial weights; PLAN section 4 "no test case"). Run test when one exists: arms nudging-binary gpu vs
HYDRO_GPU_FORCE_HOST=1 (+repeat), compare CHRTOUT streamflow/nudge, nudgingLastObs.*.nc, HYDRO_RST qlink: bitwise expected.

## Compile check (`cc_H7OVN/`, Derecho login, shadow trees = OPT hydro + only my 4 files, so other agents' in-flight edits
are excluded; relative file names as the Makefiles)
- default flags: `new_chain.txt` 64/64 rc=0, 0 NVFORTRAN-W, 0 S/F; implicit_copy of the 4 files = OPT (`OPT/cc_FIX49/final_chain.txt`):
  0/1/1/- (reduction scalars only). Changed files recompiled after the last edit: rc=0, 0 W.
- `-DWRF_HYDRO_NUDGING`: see above (new_ndg vs base_ndg, 68/68 each, equal counts).
- Scanner `scan_byref.py --loose` on the 4 files: 0 candidates (`cc_H7OVN/scan.tsv`).
- `-Minfo=vect` (`vect/`): RO2 replay loops not vectorised.

## Finding in existing (accepted) code, not changed
nvfortran -O2 vectorises (reassociates) the host "serial-order" replays of HYDRT: `ov_rtng_dev` row partials
(Noah_distr_routing_overland.F90 ~1158), `ROUTE_OVERLAND1_dev` QBDRYT (~1317), `ROUTE_SUBSURFACE1_dev` QSUBDRYT
(Noah_distr_routing_subsurface.F90 ~1147) (`cc_H7OVN/vect/*.log`, "loop containing reductions"). These scalars are
write-only diagnostics (boundary_flux_total, QSUBDRYT, accumulated_surface_water_*: never output or read), so outputs are
unaffected (consistent with T1w gpu==hhost). Fix if they ever matter: VOLATILE accumulator as in RO2_dev.

## Run-time test for the lead (OPT2 build, default flags)
`cd phase49_wrfhydro_20261020 && qsub -q main@desched1 -v BIN=<OPT2 wrf_hydro.exe> case_T1w2/test_T1w2.pbs`
(case_T1w2 = case_T1w with `rt_option = 2`, `make_case.sh`; test_T1w2.pbs = infra/test1_hydro.pbs with T1w2 arms only,
diff in the header). Arms T1w2: gpu, gpu_r2, hhost (HYDRO_GPU_FORCE_HOST=1), host, gpu_g1 (1 rank).
Expect: gpu == gpu_r2 bitwise; gpu vs hhost bitwise unless device powf differs (T1w rt_option 1 was bitwise with the same
powf, so bitwise is likely; otherwise <= few ULP in SFCHEADRT/sfcheadsubrt/QBDRYRT, accepted GPU-vs-GPU gating);
4-rank runs exercise the LR-only/UB-only grouped halos (phase argument). Also rerun T1/T1w (rt_option 1) on OPT2: must stay
byte identical to OPT (only the dispatch `if` and the optional halo argument touch that path).
Check that overland flow happens: `cmp_hydro.py stats` sfcheadsubrt/QBDRYRT nonzero in T1w2.

## Addendum 2026-10-21: job 7895951 (T1w2), gpu vs hhost "signed zero" differences = NaN payloads
- What the differences are: NaN on both sides. GPU NaN bits = 0x7FFFFFFF (CUDA canonical NaN); host NaN bits = 0xFFC00000
  (x86 SSE default NaN, sign bit set; hence the cmp "max abs 0, maxULP 4290772991"). No -0/+0 pair exists in these fields
  (checked bit patterns). Evidence: sfcheadsubrt 24833 NaN cells, sfcheadrt 2148, wrfout SFCHEADRT 0/2154/2155/2148 per frame
  (= 6457). The lead's count matches exactly.
- NaN-aware comparison of every variable of wrfout, RTOUT x4, HYDRO_RST, CHRTOUT x4 (gpu vs hhost): NaN sets identical; all
  finite values bitwise identical. The only remaining differences are the gridded-channel ones already accepted
  (streamflow, Head, qlink1, hlink, cvol).
- The NaNs are upstream behaviour of rt_option=2 on this case, independent of the port: T1w2_host (everything on the host)
  has 24824 NaN cells, gpu_g1 24821, T1w (rt_option 1) has 0. They are present from the first hour (RTOUT 01:00 shows 24242
  fill = NaN cells; 158 clusters, 17394 of them on ocean cells). Exact producing statement: not identified. The offline RO2
  replay (`cc_H7OVN/nanhunt/`: case statics, 1080 sub-steps) produces no NaN, so the NaN needs coupled-state inputs
  (inf/huge heads). Unverified hypothesis: RO2 leaves tiny negative heads (min -8.3e-12; RO1 never produces negatives). These
  cancel in the coarse-block sums of aggregateDomain (LSMVOL), which gives huge INFXSWGT, then inf*0 / inf-inf in
  disaggregation or RO2.
- A different NaN payload cannot be removed by statement order or by the sign of an expression. Any IEEE invalid operation
  (0*inf, inf-inf, 0/0) gives the canonical NaN of the hardware that runs it. The only device-side "fix" would be to
  canonicalise NaNs to 0xFFC00000 after the producing statement, which is not identified and may be in HYDRT's
  aggregate/disaggregate kernels. Not applied. No rebuild or job was submitted, because there is no code change to verify.
- What I recommend:
  - Gate: treat matching NaN positions as equal and require every finite value to be bitwise identical. The rt_option=2 device
    port meets this.
  - T1w2 as a physics case: NaN heads reach WRF (wrfout SFCHEADRT), so the case/rt_option=2 combination is not physically
    valid. Investigating it is an upstream topic, not a port defect.
