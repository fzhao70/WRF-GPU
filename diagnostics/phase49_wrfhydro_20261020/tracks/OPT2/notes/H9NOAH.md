# H9NOAH: Noah LSM (sf_surface_physics=2) GPU path in a WRF_HYDRO build (phase 49 round 3, 2026-10-21)

Tree: `tracks/OPT2/tree/WRFV4.8.0`. Patch: `notes/H9NOAH.patch` (diff -u vs `tracks/OPT/tree`).
Files: `phys/module_sf_noahdrv.F` changed (+40/-2); `phys/module_sf_noahlsm.F` NOT changed (reason below).
Every new line is inside `#ifdef WRF_HYDRO` (or the `#else` of a block that keeps the old text verbatim).

## What changed (module_sf_noahdrv.F)
| place | change |
|---|---|
| `lsm` selector (~816) | the `#ifdef WRF_HYDRO NOAH_USE_GPU = .FALSE.` refusal removed (replaced by a hydro-only comment). All other tests unchanged (urban /= 0, fasdas /= 0, NSOIL > NSOLD, land-ice / IRR_CHAN scan). |
| `lsm` device kernel, `CALL NOAH_COL` | hydro build passes `SFCHEADRT(I,J), INFXSRT(I,J), SOLDRAIN(I,J)` as 3 trailing args (`#ifdef/#else`, non-hydro call text unchanged). The arrays join the kernel's existing implicit-copy lists (managed `grid%` arrays, like every other array of that kernel). |
| `NOAH_COL` header + decls | hydro build: dummies `SFCHEADRT_C, INFXSRT_C, SOLDRAIN_C` (REAL, INTENT(INOUT): upstream leaves them untouched on water/sea-ice/land-ice columns) and local `etpnd1` (upstream lsm-level scalar, assigned, never read). |
| `NOAH_COL`, ICE == 0 branch before `CALL SFLX` | `etpnd1_hydro = 0.; sfcheadrt_hydro = SFCHEADRT_C; infxsrt_hydro = INFXSRT_C` = upstream lsm lines 1380-1383 (same statements, same order; the FASDAS block between DID_SFLX and them is fasdas==1 only, excluded on this path). |
| `NOAH_COL`, right after `CALL SFLX` | `SOLDRAIN_C = RUNOFF2*DT*1000.0; SFCHEADRT_C = sfcheadrt_hydro; INFXSRT_C = INFXSRT_hydro; etpnd1 = etpnd1_hydro` = upstream lsm 1414-1419. Upstream calls `NOAH_RAISE_IERR` between SFLX and these; on the device the error code is raised by lsm after the kernel (an error aborts the run in both, so outputs never differ). |

The non-hydro stand-in zeros at the top of NOAH_COL are kept (overwritten on the ICE==0 path in a hydro build, as upstream sets
them right before SFLX). Nothing else in lsm is under WRF_HYDRO except comments (`QFX += ETPND1` is commented out upstream).

## Why module_sf_noahlsm.F needs no change
All its `#ifdef WRF_HYDRO` blocks are inside routines that are already `!$acc routine seq` and are compiled for the device in
any hydro build: EVAPO (calls plain DEVAP in both branches; `DEVAP_hydro`, the only routine without `routine seq`, is
called only in commented-out code), SMFLX (`PCPDRP += SFHEAD1RT/1000./DT`, ~2921), SRT (SFCWATR/INFXS1RT, 3880-3994), SSTEP
(WPLUS redistribution + INFXS1RT, 4191-4233), SNOPAC (`ETPND1*1000.`). SFLX passes SFHEAD1RT/INFXS1RT/ETPND1 down
unchanged. Verified by compiling it with -DWRF_HYDRO: rc0 W0 S0, all routines "Generating acc routine seq".
No transcendental added (the hydro blocks are + - * / max/min only); SRT's EXP was already on the device.

## Compile check (`infra/cc1.sh`, Derecho login node, `cc_H9NOAH/{base,base_h,new,new_h}`; noahlsm compiled first)
| file | base | new | base -DWRF_HYDRO | new -DWRF_HYDRO |
|---|---|---|---|---|
| module_sf_noahlsm | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 | rc0 W0 S0 ic0 |
| module_sf_noahdrv | rc0 W0 S0 ic11 | rc0 W0 S0 ic11 | rc0 W0 S0 ic11 | rc0 W0 S0 ic11 |
Non-hydro identity: preprocessed `module_sf_noahdrv.f90` base vs new **byte identical** (cmp), -Minfo log identical.
Hydro build Minfo: only change is `sfcheadrt(:,:), infxsrt(:,:), soldrain(:,:)` added to the existing implicit-copy lines
of the main kernel (managed, no transfer); the count of implicit-copy lines is unchanged (11).
Scanner `scan_byref.py --loose` on both files: 0 candidates (`cc_H9NOAH/scan_byref.tsv`).

## FIX46B (phase 46 per-column land-ice/irrigation fallback)
Not in this tree (only in `phase46_wrfsolar_20261020/tracks/OPT`); not copied. Compatibility when both are merged: FIX46B's
mixed-tile kernel has a SECOND `CALL NOAH_COL`; it needs the same `#ifdef WRF_HYDRO` argument tail
(`SFCHEADRT(I,J), INFXSRT(I,J), SOLDRAIN(I,J)`) or the hydro build will not compile (argument count) — a compile error, not a
silent fault. FIX46B's note lists "WRF_HYDRO" among the whole-tile fallbacks: after H9NOAH that entry disappears, and the
flagged (land-ice / IRR_CHAN) columns of a hydro run then go to FIX46B's upstream host loop, which already carries the hydro
statements. No other interaction (FIX46B touches lsm's selector/scan/kernels, H9NOAH only the call tail and NOAH_COL).

## Test (case_T1wN, job see RESULT below)
Case `case_T1wN/` (new): `case_T1w` (wet-soil wrfinput, same Fulldom/hydro.namelist) with `sf_surface_physics = 2`
(`make_namelist_noah.sh`; only diff vs case_T1 namelist). wrfinput has 4 soil layers (ZS 0.05/0.25/0.7/1.5 m), no land-ice
(IVGTYP==ISICE count 0) and urban physics 0, so every tile takes the device path. Noah tables (VEGPARM/SOILPARM/GENPARM/
LANDUSE.TBL) come from the coast arm's run/.
Binaries: NEW = private build `cc_H9NOAH/build/bin/wrf_hydro.exe` (OPT tree + OPTC comm fix + H9NOAH noahdrv; build 7895131,
sha256 27779a43...); REF = `tracks/OPTC/bin/wrf_hydro.exe` (same tree without H9NOAH, sha256 4ea3d02a...: Noah takes the
upstream host loop, NOAH_PATH=UPSTREAM_FALLBACK).
Noah host forcing: none at run time (only the compile-time `-DNOAH_HOST_ONLY`, which runs the same kernel on the host); the
REF binary is the Noah-host reference instead.
Script `cc_H9NOAH/test_h9noah.pbs` (copy of infra/test1_hydro.pbs), arms (4 ranks 2x2, 3 h, dt 30):
gpu, gpu_r2, hhost (HYDRO_GPU_FORCE_HOST=1), nhost (REF), nhost_hhost (REF + HYDRO_GPU_FORCE_HOST=1).

## RESULT (job 7895458, 3 h, 4 A100 2x2; outputs `cc_H9NOAH/runs/7895458/`)
| arm | binary / env | NOAH_PATH | mean / median s/step | wrfout md5 | hydro md5 |
|---|---|---|---|---|---|
| gpu | NEW | DEVICE | 0.1034 / 0.0744 | ab5828cee78b | 01b1ba03af9c |
| gpu_r2 | NEW | DEVICE | 0.1032 / 0.0743 | ab5828cee78b | 01b1ba03af9c |
| hhost | NEW, HYDRO_GPU_FORCE_HOST=1 | DEVICE | 0.2436 / 0.2141 | ab5828cee78b | 01b1ba03af9c |
| nhost | REF | UPSTREAM_FALLBACK | 0.1455 / 0.1159 | cb5d5833e906 | ea538172a05b |
| nhost_hhost | REF, HYDRO_GPU_FORCE_HOST=1 | UPSTREAM_FALLBACK | 0.2684 / 0.2390 | cb5d5833e906 | ea538172a05b |
- Repeat: gpu = gpu_r2 byte identical (wrfout 201 vars, all CHRTOUT/RTOUT/HYDRO_RST/hydro2dtbl). PASS.
- Hydro device vs host path with Noah on the device: gpu = hhost byte identical. PASS.
- Exchange active: SFCHEADRT/INFXSRT max ~52-60 mm per frame, SOLDRAIN 0.14 mm, sfcheadsubrt up to 323 mm, streamflow > 0 on
  31,195 channel cells (same activity statistics as REF).
- Noah device vs upstream host loop (gpu vs nhost): not byte identical, as expected (Noah device libm: EXP in SFLX/PENMAN/
  SRT/etc., `**`; the accepted Phase LSM/B port has the same property). Short oracle (job 7895874,
  `namelist.input.short`: 3 min, history every 30 s, arms gpu + nhost): frame 1 (after Noah step 1 + hydro call 1)
  SFCHEADRT/INFXSRT identical, SOLDRAIN differs at 58 cells by <= 4.7e-10 mm (rel 9.5e-8 = 1 ULP); frame 2 (first Noah step that
  consumes the routed head, max 52 mm) SFCHEADRT/INFXSRT differ at 12/9 cells by <= 1.5e-6 / 7.9e-7 mm; SMOIS <= 2 ULP.
  A missing or misplaced exchange would show mm-size differences at frame 2. The 3 h divergence (U/V/W, SFCHEADRT
  maxabs 0.025 mm, SOIL_M 4.6e-4) is the usual growth of these roundoff seeds through the atmosphere.
- Speed: Noah on the device in a hydro build: mean -28.9% / median -35.8% per step vs REF (0.1455 -> 0.1034 s).
- Not tested: restart continuity (INFXSRT/SOLDRAIN/SFCHEADRT are restart fields; unchanged handling), land-ice/IRR_CHAN
  tiles (whole-tile host fallback in this tree), Noah-MP hydro arms (code path untouched: lsm is not called for sf_surface 4).

## Files outside the tree (all mine)
`case_T1wN/` (make_namelist_noah.sh, namelist.input, namelist.input.short, links to case_T1/case_T1w);
`tracks/OPT2/cc_H9NOAH/`: base/base_h/new/new_h compile checks, orig/ (pre-edit copies), scan_byref.tsv, build/ (private
build tree + bin, build 7895131), test_h9noah.pbs (`qsub -q main@desched1 [-v NLSUF=short]`), runs/.
