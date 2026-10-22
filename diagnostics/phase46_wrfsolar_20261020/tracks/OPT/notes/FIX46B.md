# FIX46B (candidate 2: Noah LSM land-ice / irrigation fallback per column, not per tile)
File: phys/module_sf_noahdrv.F, SUBROUTINE lsm only (OPT tree). module_sf_noahlsm.F not touched.
Patch: FIX46B.patch (vs PORT tree; +190/-1 lines).

## Decision: split, not port SFLX_GLACIAL
- Split keeps the flagged columns on the ORIGINAL host statements (host libm), as required; a routine-seq port of
  SFLX_GLACIAL (module_sf_noahlsm_glacial_only.F, 1280 lines, 0 !$acc) would move them to device libm (no identity)
  and would not cover IRR_CHAN /= 0 columns, which take the same whole-tile fallback.
- Change is driver-only (~190 lines), no new state, no change to NOAH_COL / SFLX.

## What changed (lsm)
1. Scan (unchanged kernels): a hit now sets `NOAH_MIXED=.TRUE.` instead of `NOAH_USE_GPU=.FALSE.`. Whole-tile fallbacks
   (WRF_HYDRO, urban /= 0, fasdas /= 0, NSOIL > NSOLD) are unchanged: they skip the scan, NOAH_MIXED stays false.
2. Mixed tile only: new kernels mark `NOAH_HOSTCOL(i,j)=1` with the SAME per-column test as the scan
   (IRR_CHAN /= 0 if present, or XLAND<1.5 .and. XICE<XICE_THRESHOLD .and. IVGTYP==ISICE), and count per row
   (`NOAH_ROWCNT(j)`, total NOAH_NHOST). ALLOCATABLE (managed), default(present).
3. Device: clean tile runs the original kernel text unchanged; mixed tile runs a copy of it with the body under
   `IF (NOAH_HOSTCOL(I,J)==0)` (flagged columns: NOAH_DID_TILE=0, NOAH_RC_TILE=0, nothing else written).
   The rc2/xlai2 kernel is unchanged (DID=0 keeps it off flagged columns). Device IERR raised before the host loop.
4. Host (upstream loop, mixed tile only): rows with NOAH_ROWCNT=0 are skipped (`CYCLE JLOOP`); the ITIMESTEP==1
   `DO 50` init and ILOOP run only for NOAH_HOSTCOL=1 columns; all upstream statements of a host column unchanged.
   All kernels are synchronous (no async), so the host loop sees the device results; no wait needed.
5. Loop-carried RC (only upstream cross-column dependence on this path): a land-ice column writes rc2(i,j)=RC of the
   last column that ran SFLX (J outer, I inner). Reproduced: at each host column, backward search in loop order for the
   nearest NOAH_DID_TILE==1 and take its NOAH_RC_TILE; host columns record RC/DID after the rc2 write. If none, RC
   keeps its (undefined) value, as upstream. All other glacial-path inputs are set per column (checked: SFLX_GLACIAL
   writes Z0K/ALBEDOK/EMBRD/ETA..; XLAI, SOILM, RUNOFF2/3, SMC/SWC/SMAV set before it; SOILW/FLX4..FGSN at ILOOP head).
   RS (rc2) is a restart-only field.
6. NOAH_PATH message (step 1): mixed tile prints `NOAH_PATH=DEVICE+UPSTREAM_COLUMNS n=<count>`
   (host-only build: `HOST_KERNEL+UPSTREAM_COLUMNS n=`). Clean/whole-fallback messages unchanged.
7. NOAH_HOSTCOL/ROWCNT/RC_TILE/DID_TILE freed after JLOOP (urban 2/3 blocks are off on this path).

## Identity
- Production (Noah-MP, sf_surface=4) never calls lsm: untouched.
- Clean Noah tile: SASS of every pre-existing device function is identical base vs OPT (cuobjdump, addresses/identifier
  stripped): original Noah kernel, NOAH_COL, both scan kernels + reductions, rc2 kernel. Host path differs only by the
  NOAH_MIXED=false tests.
- Mixed tile: non-flagged columns call the same out-of-line NOAH_COL (identical SASS) with the same gathers/scatters;
  flagged columns execute the upstream host statements.
- Uninitialised locals: none added (NOAH_RCNT set before use; RC carry mirrors upstream).
- Transcendentals moved to device: none.

## Compile check / scanner
- cc1.sh: rc=0, warnings=0, severe=0 (base 0/0). implicit_copy 11 -> 13: the 2 new lines are the reduction scalars
  noah_nhost and noah_ierr_tile; no array implicit copies in the new kernels.
- scan_byref --loose: 0 candidates (`cc_FIX46B/scan_byref.tsv`).

## Run test for the lead
1. CONUS 6 km REF namelist (runs/7889916/port_ref: MYNN edmf=0+tkeadvect, icloud_bl=0, shcu=5, sf_surface_physics=2,
   radt=5, aer_opt=1, swint_opt=2, solar_diagnostics=1; nproc 4x2), PORT vs OPT, 1 h, same decomposition.
   - `grep NOAH_PATH rsl.error.000*`: rank 4 must print `NOAH_PATH=DEVICE+UPSTREAM_COLUMNS n=53` (PORT: UPSTREAM_FALLBACK),
     ranks 0-3,5-7 `NOAH_PATH=DEVICE`.
   - wrfout is NOT expected byte identical to PORT (rank 4's 57 k non-ice columns move from host to device arithmetic,
     then spread); expect differences of device-vs-host roundoff size growing from rank 4's tile. Check the 53 ice
     columns (IVGTYP==24, XLAND<1.5) stay physical (TSK, HFX, LH, SNOW, ALBEDO) and no NaN anywhere.
   - Timing: ordinary-step median OPT vs PORT (expect ~-125 ms if FIX46A also applied: p_noah was +130.6 ms); rank 4
     host idle / CPU faults (`lsm` 390/step in PORT) should drop to a few faults per flagged-column page.
2. Byte-identity arms: production YSU/Noah-MP config PORT vs OPT byte identical; a Noah arm on a domain without land ice
   (e.g. coast 5 km with sf_surface_physics=2) PORT vs OPT byte identical (clean tiles).
3. Optional exactness oracle: OPT with 4x2 vs 2x4 (or 8x1) decomposition, REF config: the Noah split is now
   decomposition independent (PORT is not: the host/device mix follows the tile); identical iff the rest of the REF
   config is decomposition invariant (verify with a base-config pair first).
## Risks
- Host still touches the managed pages holding the flagged columns (~60 2-D fields x pages around 53 columns) every step;
  cost should be ms, not 130 ms; measure rank 4 CPU faults.
- An irrigation run (IRR_CHAN active on many columns) now uses this path too: correct by construction, speed not tested.
