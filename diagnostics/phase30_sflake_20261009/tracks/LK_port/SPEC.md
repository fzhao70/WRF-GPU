# LK_port SPEC: CLM lake model (sf_lake_physics=1) on the GPU

Track folder (the only writable place): `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase30_sflake_20261009/tracks/LK_port`
Tree: `tree/WRFV4.8.0` (copy of production 0493240f build tree). Original file for reference:
`../../base/tree/WRFV4.8.0/phys/module_sf_lake.F` (read only; 5399 lines).

Only ONE source file changes: `tree/WRFV4.8.0/phys/module_sf_lake.F`. `module_surface_driver.F` keeps
calling `Lake(...)` with the unchanged argument list (the sst_update/lake coupling there is already on the
device). `lakeini` (init only) stays host code and is not modified.

## 1. Goal

One GPU thread per lake column. The (i,j) loop of `Lake()` becomes one
`!$acc parallel loop gang vector collapse(2)` kernel; the per-point body is moved, unchanged, into a new
`!$acc routine seq` subroutine `LakePoint`; `LakeMain` and every routine it calls become `!$acc routine seq`.
Arithmetic must be unchanged statement by statement (same expressions, same operand order, same kinds,
same literal constants); only the transformations listed below are allowed.

Build flags (WRF): `-O2 -tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed -r4 -i4`. All grid
arrays are CUDA managed memory: do NOT add `copy/copyin/copyout/create` data clauses for dummy/grid arrays.

## 2. Allowed transformations (nothing else)

T1. **Module-state race.** Delete the module arrays `watsat, tksatu, tkmg, tkdry, csol` (module lines
    111-116). They become local arrays `real(r8) :: watsat(1,nlevsoil), csol(1,nlevsoil), tkmg(1,nlevsoil),
    tkdry(1,nlevsoil), tksatu(1,nlevsoil)` of `LakePoint`, filled by the same loop as the original
    (lines 350-356), and are passed as new explicit-shape `intent(in)` dummies
    `real(r8), intent(in) :: watsat(1,nlevsoil)` (etc.) down the call chain to every routine that reads them:
    LakeMain -> ShalLakeTemperature -> SoilThermProp_Lake (both calls) and LakeMain -> ShalLakeHydrology
    (watsat only; add the others only where actually referenced). Keep the names, so the statements that
    read them are textually unchanged. Append the new dummies at the END of each argument list.
T2. **dtime.** Keep the module scalar `dtime`; add `!$acc declare create(dtime)` next to its declaration.
    In `Lake()`: `dtime = dtbl` (unchanged) followed by `!$acc update device(dtime)`.
T3. **DATA statements -> PARAMETER.** The local DATA-initialised arrays (implicit SAVE, not allowed in device
    code): `beta` in ShalLakeFluxes (line 771), `beta` and `za` in ShalLakeTemperature (1361-1362), `dzmin`
    in CombineSnowLayers (3862). Replace declaration+DATA by e.g.
    `real(r8), parameter :: beta(2) = (/0.4_r8, 0.4_r8/)` with the identical literals and the declared kind
    of the original variable (check each original declaration: dzmin may be declared `real(r8)` with
    default-real literals `0.010` etc.; keep the literals exactly as written so the stored values are
    identical).
T4. **Array-section / whole-array assignments in device routines** -> explicit DO loops with the same RHS:
    `eta(:) = ...` (1542 and the #else 1544), `rootr_column(c,:) = spval` (3205), `qin(:) = 0._r8` (3629),
    `burden(:) = 0._r8` (3744). Use the declared bounds of the array. Search for any other whole-array or
    section expression in device code (`(:`, `:)`, whole-array assignment like `x = 0._r8` where x is an
    array, intrinsics `sum/minval/maxval/any/count` on arrays) and convert the same way; list them.
T5. **Unused pointer declarations** in ShalLakeHydrology (the `#ifndef SHLAKE` block, lines 2669-2686:
    `sucsat, bsw, bsw2, psisat, vwcsat, wf, soilpsi`, `psi, vwc, fsat`): they are referenced only inside
    `#if (defined DGVM) || (defined CN)` blocks that are not compiled. Wrap the whole declaration block in
    `#if (defined DGVM) || (defined CN)` ... `#endif` (do not delete text) so no pointer descriptor exists in
    device code. Verify with grep that none of these names is referenced in compiled code.
T6. **Lost-store bug (NVHPC 25.9, phase 29).** Add the `VALUE` attribute to scalar `intent(in)` dummies of
    `QSat` (T, p) and of `StabilityFunc1` / `StabilityFunc2` (zeta). Then run the source scanner (section 5)
    and fix every reported TRIGGER by the same method (VALUE dummy, or copy to a local scalar before the
    call), arithmetic unchanged. Report every hit and its fix.
T7. **Error/diagnostic I/O -> device flags.** Only these three sites are compiled (all others are inside
    `#if (defined LAKEDEBUG)`; leave LAKEDEBUG blocks textually as they are):
    (a) ShalLakeFluxes 795-799: `snl(c) > 0 .or. snl(c) < -5` -> wrf_message + wrf_error_fatal (FATAL).
    (b) ShalLakeTemperature 1622-1625: `abs(t_soisno(c,j)-288) > 150` -> wrf_error_fatal (FATAL), level j.
    (c) ShalLakeTemperature 2102-2105: `abs(errsoi(c)) > 1.e-1_r8` -> wrf_message (WARNING, value errsoi(c)).
    Add three trailing dummies to LakeMain, ShalLakeFluxes, ShalLakeTemperature:
    `integer, intent(inout) :: lk_ierr, lk_ilev` and `real(r8), intent(inout) :: lk_errsoi`
    (LakePoint initialises them to 0 / 0 / 0._r8 before calling LakeMain).
    (a): `lk_ierr = ior(lk_ierr,1); return` (RETURN at once: the code below would index out of bounds).
    (b): `lk_ierr = ior(lk_ierr,2); lk_ilev = j; return` (RETURN at once, original aborts here).
    (c): `lk_ierr = ior(lk_ierr,4); lk_errsoi = errsoi(c)` and continue (non-fatal, as the original).
    LakeMain: after `CALL ShalLakeFluxes` and after `CALL ShalLakeTemperature`, `if (iand(lk_ierr,3) /= 0) return`.
    Remove the `character*256 message` locals from routines that become device code only if they are no
    longer referenced in compiled code (they are still referenced in LAKEDEBUG blocks: wrap such a
    declaration in `#if (defined LAKEDEBUG)` ... `#endif` instead of deleting it).
    Host side in `Lake()` (after the kernel, only if the kernel's reduction count `lk_nflag > 0`): loop
    `DO J = jts,jte; DO I = its,ite` (the original point order) over the flag arrays and reproduce the
    original messages exactly. Within one point the three flags are mutually exclusive (a returns before
    b/c are reached, b returns before c), so per point: bit 4 -> warning, bit 1 -> fatal, bit 2 -> fatal.
    Use an integer local `c = 1` printed where the original printed `c`:
      bit 1: `WRITE(message,*) 'snl is not defined in ShalLakeFluxesMod'; CALL wrf_message(message);
              CALL wrf_error_fatal("snl: out of range value")`
      bit 2: `WRITE(message,*) 'WARNING: Extreme t_soisno at c, level',c, lk_ilev_arr(i,j); CALL wrf_error_fatal(message)`
      bit 4: `write(message,*)'errsoi incorporated into sensible heat in ShalLakeTemperature: c, (W/m^2):', c, lk_errsoi_arr(i,j);
              CALL wrf_message(message)`
    (copy the message strings from the original file character for character).
    Flag storage: module allocatable arrays `lk_ierr_arr(:,:)` (integer), `lk_ilev_arr(:,:)` (integer),
    `lk_errsoi_arr(:,:)` (real(r8)), allocated on the host in `Lake()` with bounds (ims:ime,jms:jme) when not
    allocated or when the bounds differ (deallocate first). Under mem:managed they are managed. The kernel
    writes all three at EVERY (i,j) of the tile each call (0 at non-lake points), so the host never sees
    stale values; the host reads them only when `lk_nflag > 0`.
T8. **Kernel.** `Lake()` keeps its interface. Body:
    ```
    IF (.NOT.(PRESENT(U_PHY) .AND. PRESENT(V_PHY) .AND. PRESENT(XLAT_URB2D))) &
       CALL wrf_error_fatal('module_sf_lake: Lake needs U_PHY, V_PHY and XLAT_URB2D')
    (allocate flag arrays if needed)
    dtime = dtbl
    !$acc update device(dtime)
    lk_nflag = 0
    !$acc parallel loop gang vector collapse(2) reduction(+:lk_nflag)
    DO J = jts,jte
    DO I = its,ite
       lk_ierr_arr(i,j) = 0; lk_ilev_arr(i,j) = 0; lk_errsoi_arr(i,j) = 0._r8
    #if (EM_CORE==1)
       if (lakemask(i,j).eq.1) THEN
    #else
       if (ivgtyp(i,j)==iswater.and.ht(i,j)>= lake_min_elev ) THEN
    #endif
          CALL LakePoint(i, j, <every array/scalar the original body used>, ..., lk_ierr, lk_ilev, lk_errsoi)
          lk_ierr_arr(i,j) = lk_ierr; lk_ilev_arr(i,j) = lk_ilev; lk_errsoi_arr(i,j) = lk_errsoi
          if (lk_ierr /= 0) lk_nflag = lk_nflag + 1
       endif
    ENDDO
    ENDDO
    (host message loop of T7 when lk_nflag > 0)
    ```
    `lk_ierr, lk_ilev, lk_errsoi` are scalars declared in Lake() and listed in `private(...)`.
    `LakePoint(i,j, ...)`: `!$acc routine seq`; dummies are the same arrays as Lake() with the same
    explicit shapes (`ims:ime, kms:kme, jms:jme` etc., bounds passed as integer dummies) and the scalars
    `dtbl` (REAL, intent(in), pass by VALUE). Its body = the original per-point body (lines 283-292
    SFCTMP..SOLNET, then 308-415: gather loops, LakeMain call, scatter loops, HFX..qfx, state renewal),
    textually unchanged except: the LakeMain call gets the T1 and T7 arguments appended. The original
    locals of Lake() (`SFCTMP .. SOLNET`, `forc_t(1)` .. `z0mg(1)`, `c, k`) move into LakePoint as locals
    (fixed-size arrays; no automatic arrays). The original computed SFCTMP..SOLNET at every point before
    the lake test; computing them only at lake points is allowed (they are used only there).
    OPTIONAL dummies of Lake() (U_PHY, V_PHY, XLAT_URB2D) are passed to LakePoint as non-optional dummies.
T9. **routine seq.** Add `!$acc routine seq` to LakePoint, LakeMain, ShalLakeFluxes, ShalLakeTemperature,
    SoilThermProp_Lake, PhaseChange_Lake, ShalLakeHydrology, QSat, Tridiagonal, SnowWater, SnowCompaction,
    CombineSnowLayers, DivideSnowLayers, Combo, BuildSnowFilter, FrictionVelocity, StabilityFunc1,
    StabilityFunc2, MoninObukIni (all routines reachable from LakeMain; verify the call graph).
    No `!$acc` on lakeini / LakeDebug.
T10. Comments: one short comment block at the top of `Lake()` describing the GPU path (kernel, flags, why).
    No other comment changes; do not reformat, re-indent or reflow existing lines.

T11. **Runtime-sized local scratch arrays (added after codex run 1).** Locals whose bounds come from dummy
    arguments (lbc/ubc/lbj/ubj/lbp/ubp dummies) are automatic arrays = per-thread device malloc. Give them
    the constant bounds that the only caller chain passes (lbc=ubc=lbp=ubp=1, lbj=-nlevsnow+1,
    ubj=nlevlake+nlevsoil): Tridiagonal gam/bet, SnowWater qin/qout/vol_liq/vol_ice/eff_porosity,
    SnowCompaction burden, CombineSnowLayers msn_old/mssi/zwice/zwliq, DivideSnowLayers dzsno/swice/swliq/tsno,
    FrictionVelocity zldis/zeta (= codex tmp/proposed_T11.patch). Declarations only; dummy interfaces,
    loop bounds and arithmetic unchanged.

Forbidden: changing any arithmetic expression, literal, kind, loop order or bound, IF condition (except the
T7 RETURNs), moving statements between routines (except T8), deleting code other than the DATA lines (T3)
and the section assignments (T4), touching any other file in the tree, adding data clauses on grid arrays,
`async` (keep the kernel synchronous: the host needs lk_nflag right away).

## 3. Deliverables (all under the track folder)

* modified `tree/WRFV4.8.0/phys/module_sf_lake.F`;
* `LK_port.patch` = `diff -u ../../base/tree/WRFV4.8.0/phys/module_sf_lake.F tree/WRFV4.8.0/phys/module_sf_lake.F`
  (paths relative to the WRF root: `a/phys/module_sf_lake.F`, `b/phys/module_sf_lake.F`);
* `tools/compile_lake.sh` - standalone compile of the modified module with the production flags plus
  `-Minfo=accel` (adapt `../../../phase28_ntiedtke_20261008/tracks/NTK_port/tools/compile_ntk.sh`: same cpp
  defines, same flags, module/obj output in `tmp/compile.XXXXXX`, log in `logs/`). module_sf_lake.F only USEs
  `module_wrf_error` and `module_model_constants`; take their .mod files from `tree/WRFV4.8.0/frame` and
  `tree/WRFV4.8.0/share` (already built). Must exit 0 with no NVFORTRAN-S/F messages.
* `tools/check_minfo.py` - parses the -Minfo log; FAIL if any line reports an implicit data clause
  (`Generating implicit copy`, `copyin`, `copyout`, `create`) for anything other than: the dummy grid
  arrays of Lake(), the three flag arrays, and `lk_nflag` (reduction); FAIL if the Lake kernel is not
  generated (`Generating NVIDIA GPU code` with `gang, vector(128)` collapse); print the routine-seq list
  found in -Minfo and FAIL if any routine of T9 lacks `Generating acc routine seq`.
* `tools/check_malloc.sh` + `tools/check_sass.py` - adapt the phase 28 ones
  (`../../../phase28_ntiedtke_20261008/tracks/NTK_port/tools/`): extract the cubin of the standalone object,
  nvdisasm, count `(malloc)` / `(free)` calls (and `vprintf`) per function; PASS only if 0.
* `tools/scan_byref.py` - copy of `../../../phase29_byref_audit_20261008/tracks/SCAN/tools/scan_byref.py`
  (do not modify the copy's logic); run it on the tree's `phys/module_sf_lake.F`
  (strict and `--loose`), save outputs `logs/scan_strict.txt`, `logs/scan_loose.txt`; 0 TRIGGER required.
* `tools/stmt_check.py` - an independent statement-level check: normalise both files (join continuation
  lines, drop comments, collapse whitespace, lower-case), then for every executable statement of the
  original physics routines (Lake .. MoninObukIni, lines 120-4884) report whether it appears unchanged and
  in the same order in the port (inside the same routine, or inside LakePoint for Lake()'s body). Print
  every original statement that is missing/changed and every new statement in the port, grouped by
  routine; the only differences allowed are those of T1-T10. Save `logs/stmt_check.txt`.
* `codex/NOTES.md`: list of every edit by T-number with line numbers; every scan hit and fix.

## 4. Self-verification (run all, iterate until all pass)

1. `bash tools/compile_lake.sh` exits 0; 0 `NVFORTRAN-S`/`-F` in the log.
2. `python3 tools/check_minfo.py` PASS.
3. `bash tools/check_malloc.sh` PASS (0 malloc/free/vprintf in device code).
4. `python3 tools/scan_byref.py tree/WRFV4.8.0 phys` (or the invocation the script documents, restricted to
   module_sf_lake.F): 0 triggers strict and loose (near misses listed, each argued SAFE in NOTES.md).
5. `python3 tools/stmt_check.py`: only T1-T10 differences.
6. `grep -n -i -E 'write *\(|wrf_message|wrf_error_fatal|print' ` on compiled (non-LAKEDEBUG) device code
   lines: none left in routine-seq routines.

Do NOT submit PBS jobs and do NOT run the full WRF build; Claude does that.
