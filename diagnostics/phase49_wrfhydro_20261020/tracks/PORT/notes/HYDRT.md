# HYDRT (2026-10-20): WRF-Hydro coupling + terrain routing on the GPU (PLAN stages H2, H3, H4)

Tree: `tracks/PORT/tree/WRFV4.8.0` (base = phase 44 COMBINED2). Patch: `notes/HYDRT.patch` (diff -u vs COMBINED2).
Nothing built, run or submitted.

## Files changed (all purely additive except 5 selector lines; every original host routine is unchanged)
| file | added |
|---|---|
| `hydro/MPP/mpp_land.F90` | `hydro_gpu_enabled()`; `MPP_LAND_COM_REAL_DEV`, `_REAL8_DEV`, `_INTEGER_DEV` (+ LR/UB drivers, pack/unpack kernels, managed buffers) |
| `hydro/CPL/WRF_cpl/module_wrf_HYDRO.F90` | `hyd_cpl_in_k`, `hyd_cpl_out_k` (WRF<->hydro copies, lines 196-216 of the original) |
| `hydro/HYDRO_drv/module_HYDRO_drv.F90` | `aggregateDomain_dev` + `hyd_agg_k`, `RunOffDisag_dev`, `RunoffAggregate_dev`, small set/copy/TS kernels; selectors in `HYDRO_exe` |
| `hydro/Routing/Noah_distr_routing.F90` | `disaggregateDomain_dev`; selectors in `disaggregateDomain_drv`, `SubsurfaceRouting_drv`, `OverlandRouting_drv`; `hyd_set2_k` |
| `hydro/Routing/Noah_distr_routing_subsurface.F90` | `subsurfaceRouting_dev`, `FINDZWAT_dev`, `ROUTE_SUBSURFACE1_dev` (+ `hyd_rs1_donor_k/_gather_k/_final_k`), `SUBSFC_UPDATE_dev` |
| `hydro/Routing/Noah_distr_routing_overland.F90` | `OverlandRouting_dev`, `ov_rtng_dev`, `ROUTE_OVERLAND1_dev` (+ `hyd_ro1_*` kernels), `hyd_ovr_*` kernels |

## Selector (host-side test, every call)
`use_gpu = hydro_gpu_enabled()` only `#if defined(MPP_LAND) && !defined(HYDRO_D)`; `hydro_gpu_enabled()` is .false. without
`_OPENACC` (H0a build) or with env `HYDRO_GPU_FORCE_HOST=1` (read once, printed once by IO_id). With use_gpu=.false. the
original statements run unchanged (G-fallback reference). Extra conditions: overland device path only for `rt_option=1`
(ROUTE_OVERLAND2 stays host); subsurface only `SUBRTSWCRT=1` (the only implemented option); aggregation only `NSOIL<=32`
(fixed private array); copy-in/out only when `RT_DOMAIN%STC` has the patch shape (ix,jx,>=nsoil).

## What runs where (use_gpu)
Device: copy-in/out (TSLB/SMOIS/SH2O/INFXSRT/SOLDRAIN in; SMOIS/SH2O/SFCHEADRT out), disaggregateDomain, SICE, all
HYDRO_exe whole-array assignments (surface_water_to_channel=0, LAKE_INFLORT_DUM, QSTRMVOLRT_TS/_ACC, LAKE_INFLORT_TS,
landRunOff, infiltration_excess=0, surface_water_head_routing=0, SOLDRAIN=0, qsubrt=0), RunOffDisag, RunoffAggregate,
FINDZWAT, ROUTE_SUBSURFACE1, SUBSFC_RTNG soil update, OverlandRouting mass-balance partials, sfcrt_flag, OV_RTNG capture,
ROUTE_OVERLAND1, aggregateDomain, SMC=SH2OX+SICE, all halo pack/unpack of these arrays.
Host (unchanged): init, I/O (HYDRO_out/rst), HYDRO_time_adv, GW baseflow (GWBASESWCRT>0), channel routing, lakes/reservoirs,
nudging, ROUTE_OVERLAND2, HYDRO_D water balances, MPI calls themselves, the DT/DTRT_TER sub-step loop, final ordered sums
of the small packed arrays (QSUBDRYT, QBDRYT, per-row diagnostic partials).
Every device routine ends with `!$acc wait(1)` (all kernels `async(1)`), so host code (channel routing, GW, I/O, MPI)
only ever sees completed managed data. `hyd_cpl_in_k` starts with `!$acc wait` (all queues) before reading WRF fields.

## Kernel strategy and order arguments
- Kernels only see explicit-shape dummy arrays (no `grid%`/`RT_DOMAIN%`/derived types; trap 2), `default(present)`
  (managed), module ids (`left_id`...) copied to dummies/locals (rule 9). No device calls (GETMAX8DIR/GET8DIR, GETSUB8/
  GETSUB8DIR inlined with the same neighbour order N,NE,E,SE,S,SW,W,NW and the same expressions): traps 3/4 not reachable.
  No runtime-size automatic arrays/array sections in device code (trap 1); private fixed array `SH2OAGGRT(32)` only.
- disaggregateDomain / aggregateDomain / RunOffDisag / RunoffAggregate: one thread per coarse cell (collapse(2) J,I), the
  AGGFACTRT^2 x NSOIL inner loops sequential in the original order. Fine cells of different coarse cells are disjoint, and
  SICE(I,J,:) (modified in the frozen-layer branch and re-read by later fine cells) belongs to the same thread -> identical.
  aggregateDomain: RT_DOMAIN%SFCHEADAGGRT/LSMVOL/SH2OAGGRT -> thread locals (grep: read nowhere else) -> identical sums.
- FINDZWAT, SUBSFC_RTNG update, OV_RTNG capture, final/edge/scrape updates: per cell, cells independent.
- ROUTE_SUBSURFACE1 / ROUTE_OVERLAND1 scatter-adds (qsub_tmp, QSUBDRY_tmp, DH_tmp, QBDRY_tmp, all real*8):
  donor kernel stores per donor its flux (qqsub | tmp_adjust,qqsfc), target code = 3x3 offset (+16 if the target is a
  domain-boundary cell); its own-cell updates (qsub(i,j), DH(i,j), q_sfcflx_x/y(i,j)) stay in the donor kernel (only the
  donor writes them). Gather kernel: every target (p,q) (incl. halo ring) starts from 0 and visits the 3x3 block in the serial
  donor order (j asc, then i asc: (p-1,q-1),(p,q-1),(p+1,q-1),(p-1,q),(p,q),(p+1,q),(p-1,q+1),(p,q+1),(p+1,q+1)), donors
  restricted to 2..XX-1 x 2..YY-1, applying for a matching donor exactly the original operations in the original order
  (subsurface: `-qqsub`, then if boundary `+qqsub` and QSUBDRY_tmp `+qqsub`; overland: `+tmp_adjust`, then if boundary
  QBDRY_tmp `-qqsfc*1000.` and `-tmp_adjust`). Targets are always one of the 8 neighbours (SO8RT_D from module_RT,
  GETSUB8DIR/GET8DIR offsets), so the gathered sums are bitwise the serial scatter sums.
- QSUBDRYT / QBDRYT (real scalars, serial j,i order): only donors with i in {2,XX-1} or j in {2,YY-1} can hit a boundary
  cell; the donor kernel packs their (flux, flag) into rows j=2, j=YY-1 and columns i=2, i=XX-1; the host replays the
  original loop restricted to those cells (rows fully, interior rows only i=2 and i=XX-1) -> identical value and order.
- sfcrt_flag (logical OR) -> reduction(max) (order-free, identical). Error flags -> reduction(min) of an encoded
  serial-order position (separate reduction clauses; combined `reduction(+:a,b)` with a second clause was mis-reported by
  -Minfo, so clauses are kept separate).
- NOT bitwise vs host (documented deviation, write-only diagnostics never read by the model or written to files, checked by
  grep): `mass_balance%pre/post_infiltration_excess`, local `chan_in/lake_in/qbdry 1/2` (OverlandRouting) = per-i partials
  over j (original inner loop) added in i order on the host; `accumulated_surface_water_to_channel/lake` (OV_RTNG) =
  per-j partials over i added in j order. A serial sum over the whole fine grid is not affordable on one GPU thread.
  `ct` (OV_RTNG counter), `OCEAN_INFXSUBRT` (disagg dump), `ZWATTABLRTTMP` (SUBSFC_RTNG) are written-never-read and dropped.

## Halos (`MPP_LAND_COM_*_DEV`)
Same MPI call sequence, tags (11/21, 31/41), sizes, datatypes and element order as MPP_LAND_LR_COM/UB_COM(8): flag 99
packs the two send lines up front (they are not touched by the receives), sends/receives contiguous managed buffers,
unpacks the halo lines; sum mode packs `a(nx-1:nx,:)`/`a(:,ny-1:ny)` in section element order, adds the received lines
with the same expression (`a(1,:)+data_r(1,:)`), re-packs the summed lines, replaces on the final receive. Integer
variant = whole-array int->real (`+0.0`), real halo, real->int (`+0`) as MPP_LAND_COM_INTEGER (also the round trip on
interior cells). Ranks without neighbours return without kernels (the originals do nothing there either).

## Uninitialised locals
Device scratch is fully written before being read each call (DH interior by donor kernel, ring by gather; dcode/dq/tadj/qqv
for every donor cell; pval/pflg entries read only where written; CWATAVAIL/SATLYRCHK per cell in FINDZWAT_dev). Per-thread
locals initialised as in the originals (mybad/code/edge/qqsub/qqsfc/tmp_adjust set at cell start).

## Transcendentals moved to device
`(1-z/soldep)**nexp` (powf), `hh**(5./3.)` (powf), `sqrt` (exact). `tan` only in an error print (not ported).

## Compile check (cc_HYDRT)
Baseline: whole hydro chain (64 files) compiled from the unmodified track tree into `cc_HYDRT/base/` (`base_chain.txt`): all
rc=0, 0 warnings, 0 severe. Modified tree: `cc_HYDRT/final/` (`final_chain.txt`, `chain_rel.sh`). Changed files: rc=0,
0 NVFORTRAN-W, 0 S/F; implicit copies = reduction scalars only (firstfatal/nfrozen, firstbad/nneg*, sfcrt_flag); no
`copy(grid)`, no derived type, no big array in any data clause (all `default present`).
Note: `cc_hydro.sh` passes the absolute source path; with the long track path nvfortran prints NVFORTRAN-W-0016
(file-name-derived identifier truncated to 63 chars) for files with ACC kernels + SAVE scratch. The Makefiles compile with a
relative file name (as `cc_HYDRT/cc_hydro_rel.sh` does): 0 warnings. Not a source issue.
Scanner: `scan_byref.py --loose` on the 6 changed files: 0 candidates (`cc_HYDRT/scan.tsv`); there are no device calls.

## Risks / run-time checks
1. `default(present)` relies on managed allocations being "present" (as in the rest of the port; the present table is not
   enforced for managed data). A non-managed actual (host automatic/temporary) would fault instead of copying: none found
   (all actuals are allocatable/pointer-allocated, contiguous; pointer-section actuals verified not to be copied).
2. Byte identity of the device path vs `HYDRO_GPU_FORCE_HOST=1` (G-fallback is the host path itself): disaggregation,
   aggregation, copies, halos, gathers have no libm -> expect bitwise; if not, suspect -O2 reassociation of the per-thread
   sequential sums (cf. BMJ note) -> try `-Mnovect`/`-O1` on these files. Subsurface/overland: libm powf -> G-oracle.
3. Stdout differences only: device paths print counts/first cell instead of per-cell messages (frozen-layer, negative SMCRT/
   SH2OWGT) and stop on the first bad cell in serial order with the same hydro_stop text.
4. Performance: ~4 small kernels + waits per halo call, ~30-60 launches per WRF step plus per sub-step; per-row capture/
   partial kernels have one thread per row. Channel routing/GW/I/O on the host still touch fine-grid pages (H5/H6).
5. Run T1/T1w (USGS coast 5 km, AGGFACTRT 5, nio_tasks_per_group=0, fixed dt) with SUBRTSWCRT=1, OVRTSWCRT=1,
   rt_option=1, CHANRTSWCRT=1, channel_option=3, GWBASESWCRT=0; repeat with 1 rank and with >=4 ranks (exercise both
   LR/UB halos, sum and copy) and with UDMP_OPT=0/OVRTSWCRT=0 (RunoffAggregate path).
   Compare GPU vs `HYDRO_GPU_FORCE_HOST=1` after 1 call and after hours: SMOIS, SH2O, SFCHEADRT (wrfout), RTOUT
   (sfcheadsubrt, zwattablrt, soil moisture), CHRTOUT streamflow, HYDRO_RST (smc, sh2ox, sfcheadrt, qstrmvolrt, lake_inflort,
   infxswgt, sh2owgt). Expect bitwise for T1 dry (no powf effect when no flux); T1w exercises powf (<=1 ULP oracle).
