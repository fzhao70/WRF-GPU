# THOMPSON port spec: Thompson microphysics (mp_physics=8) on the GPU with OpenACC

Source: `tree/WRFV4.8.0/phys/module_mp_thompson.F` (copy of production 0db34dbe; 6192 lines). Line numbers below
refer to the unmodified file. Only this file changes.

## 0. Hard rules

1. Do not change any arithmetic expression, the order of statements that compute values, the intrinsics used, the
   literals, or any control flow other than what this spec lists. The goal is bit identity with the host code. The only
   permitted textual change to a statement that computes a value is the array-name substitution of section 3.
2. No automatic arrays, no runtime-bounded local arrays, no array-section or whole-array expressions (`a(:)=`,
   `a=0.`, `a(i,:)` actuals, `ANY(a)`, `SUM(a)`), no CHARACTER variables, no I/O (WRITE, PRINT, wrf_debug,
   wrf_message, wrf_error_fatal), no initialised local variables (implicit SAVE) in any `!$acc routine seq` routine or
   inside a compute construct. Each is a per-thread device malloc, a race, or an unsupported device call.
3. No explicit data clauses (copy/copyin/copyout/create/present/default(present)) on any compute construct. WRF builds
   with `-gpu=mem:managed`; the 3-D/2-D grid arrays are managed.
4. All compute constructs synchronous (no `async`).
5. Keep every commented-out line as it is.

## 1. Module data on the device

1. Every module-level variable that is NOT a PARAMETER and is referenced (directly or through a callee) by device code
   gets one `!$acc declare create(...)` (split over continuation lines) placed after the declarations. At least:
   `is_aerosol_aware, is_hail_aware, rho_s, mu_c, av_g, bv_g, Sc3, D0i, xm0s, xm0g, nic1, nic2, nii2, nii3, nir2,
   nir3, nis2, nig2, nig3, niIN2, xDx, Dc, dtc, Di, dti, Dr, dtr, Ds, dts, Dg, dtg, t_Nc, cce, ccg, ocg1, ocg2, cie,
   cig, oig1, oig2, obmi, cre, crg, ore1, org1, org2, org3, obmr, cse, csg, oams, obms, ocms, cge, cgg, oge1, ogg1,
   ogg2, ogg3, obmg, oamg, ocmg, t1_qr_qc ... t2_qg_me` (all of lines 403-409), `dimNRHG` if referenced, and all
   lookup-table allocatables of lines 375-393 (`tcg_racg ... tnccn_act`). Check the list against the compiler: any
   module variable that device code references and that is not in the list is a compile error or an implicit copy.
   Module variables of other modules (module_mp_radar etc.) must not be referenced by device code.
2. Module logical `thom_dev_ready = .false.` (PRIVATE, SAVE). On the first GPU-path call of mp_gt_driver (section 4)
   execute one `!$acc update device(<every variable of item 1>)` and set it to `.true.`. thompson_init is not changed
   except as needed for item 1.

## 2. Persistent per-column pool (slot-first), following `phys/module_ysu_gpu_workspace.F`

New PRIVATE module allocatables, rank 2, layout `(nslot, kts:kte)` (`(nslot, kts:kte+1)` for the kte+1 arrays),
same type/kind as the original local (REAL, DOUBLE PRECISION, INTEGER, LOGICAL), name = `tw_` + lower-case original
name, all listed in `!$acc declare create(...)`:

* every `DIMENSION(kts:kte)` / `DIMENSION(kts:kte+1)` local of `mp_thompson` (lines 1541-1621, incl. `idx_bg`,
  `L_qc ... L_qg`, `vtik ... vtnck`, `vts_boost`);
* every array dummy of `mp_thompson` (qv1d ... t1d, p1d, w1d, dzq; `rainprod`, `evapprod` only inside
  `#if ( WRF_CHEM == 1 )`) -- they become pool arrays and are removed from its argument list; the mp_gt_driver locals
  that fed them (qv1d ... dz1d) are the SAME pool arrays (`dzq` <- driver `dz1d`: use one pool array `tw_dz1d`);
* the other `DIMENSION(kts:kte)` locals of `mp_gt_driver` (lines 1123-1131: rho, dBZ, re_qc1d, re_qi1d, re_qs1d;
  driver `rho` must be a different pool array from mp_thompson's `rho`: name it `tw_drho`);
* the `DIMENSION(kts:kte)` locals of `calc_effectRad` (rho, rc, nc, ri, ni, rs) -> own pool arrays `te_rho, te_rc,
  te_nc, te_ri, te_ni, te_rs` (never shared with mp_thompson's).

Fixed-size locals (`onstep(5)`, `ksed1(5)`) stay local; replace `onstep(:) = 1.0` / `ksed1(:) = 1` by explicit
`DO n=1,5` loops.

Host subroutine `thom_ws_alloc(kts, kte, nslot)` (PRIVATE), grow-on-demand: module integers `thom_ws_nslot=0`,
`thom_ws_kts`, `thom_ws_kte`. Return if allocated with the same kts/kte and `thom_ws_nslot >= nslot`; otherwise
deallocate EVERY pool array that is allocated, allocate all of them, set the geometry. Nothing else (no enter/exit
data, no update; declare create mirrors).

## 3. mp_thompson -> `!$acc routine seq`

* Add `!$acc routine seq` after the SUBROUTINE statement. New argument `islot` (INTEGER, INTENT(IN)) after `jj`.
* Every reference `X(e)` to a pool array becomes `tw_x(islot,e)`. Any whole-array use without subscript
  (`ANY(L_qr .eqv. .true.)`, whole-array assignment, whole-array actual argument) is rewritten as an explicit
  `DO k = kts, kte` loop (for ANY: a local LOGICAL scalar set in the loop; identical result).
* `REAL:: bfall = 3*b_coeff - 1` -> `REAL, PARAMETER:: bfall = 3*b_coeff - 1`.
* Delete `CHARACTER*256:: mp_debug`, every `write(mp_debug...)`/`CALL wrf_debug(...)` line, and the whole
  `if(debug_flag) then ... endif` blocks whose only purpose is printing (debug_flag is always .false.; the block at
  3129-3144 computes only values used by its own WRITE lines -- verify and say so). Keep `debug_flag` if still used.
* Calls to the helpers pass scalars/elements only (already the case); check.

## 4. Helpers -> `!$acc routine seq`

`rslf, rsif, iceDeMott, iceKoop, activ_ncloud, Eff_aero` and every other function/subroutine called from
mp_thompson or calc_effectRad (find them all): add `!$acc routine seq`. Any `DATA` -> `PARAMETER` with identical
literals (verify not assigned). `calc_effectRad`: `!$acc routine seq`, new argument `islot`, locals of section 2,
`re_qc1d(:) = RE_QC_BG` etc. -> loops; its dummies `t1d ... re_qs1d` become the driver pool arrays (removed from the
argument list, same substitution rule). RE_QC_BG/RE_QI_BG/RE_QS_BG are PARAMETERs of module_model_constants (check;
if not PARAMETERs, copy them into local PARAMETERs only if they are compile-time constants, otherwise stop and report).
`calc_refl10cm` stays host-only: it keeps its 1-D dummies, and the host path passes pool-row sections
(`tw_qv1d(islot,:)` etc.; host temporaries are fine there).

## 5. mp_gt_driver

Keep lines 1151-1203 (setup, host). Then:

    thom_gpu = .not.is_aerosol_aware .and. .not.is_hail_aware .and. PRESENT(snowncv) .and. PRESENT(snownc) &
               .and. PRESENT(graupelncv) .and. PRESENT(graupelnc)
    IF (PRESENT(diagflag) .AND. PRESENT(do_radar_ref)) THEN      ! nested IFs, no reliance on short-circuit
       IF (diagflag .AND. do_radar_ref == 1) thom_gpu = .false.
    ENDIF
    #if ( WRF_CHEM == 1 )
    thom_gpu = .false.
    #endif

`ni_ = i_end-i_start+1`, `ncol = ni_*(j_end-j_start+1)`, `INTEGER, PARAMETER :: THOM_NSLOT_MAX = 32768`.

**GPU path** (`thom_gpu`): `CALL thom_ws_alloc(kts, kte, MIN(ncol, THOM_NSLOT_MAX))`, the one-time update of
section 1, then batches `c0 = 1, ncol, THOM_NSLOT_MAX`, `nb = MIN(THOM_NSLOT_MAX, ncol-c0+1)`:

    !$acc parallel loop gang vector private(i, j, k, islot, lin, pptrain, pptsnow, pptgraul, pptice, ygra1, zans1, N0_exp, lam_exp, lamg)
    DO ic = 1, nb
       islot = ic
       lin = c0 + ic - 1
       j = j_start + (lin-1)/ni_
       i = i_start + MOD(lin-1, ni_)
       <body of lines 1208-1308 with: 1-D locals -> pool rows (islot,k); the is_aerosol_aware branch replaced by
        its ELSE part only (1249-1254); the is_hail_aware branch replaced by its ELSE part only (1266-1282); the
        PRESENT(snowncv)/PRESENT(graupelncv) tests removed (true on this path); pcp_ra/pcp_sn/pcp_gr/pcp_ic
        assignments dropped (never read); CALL mp_thompson(..., i, j, islot) with the WRF_CHEM-free argument list>
       <aerosol emission block 1317-1341 and hail block 1342-1347: omitted (false on this path)>
       <loop 1349-1447: keep the 8 scatter assignments, th = t1d/pii, and the negative-qv repair
        (1435-1446, statements that assign qv only, in the same order); drop the max tracking, the negative-value
        warnings and every write/wrf_debug>
       <radar block 1449-1464: omitted (false on this path)>
       <has_reqc block 1466-1479: unchanged except pool rows and CALL calc_effectRad(..., islot)>
    ENDDO

`has_reqc/has_reqi/has_reqs` are scalars; test them inside the loop exactly as the original (or hoist into a
LOGICAL computed before the kernel; same result). The final `MP-GT:` write (1485-1493) runs on the host only on the
host path.

**Host path** (`.not. thom_gpu`): the original loop 1205-1482 with every change of section 3 applied (pool rows,
`islot = 1`, CALL mp_thompson(..., i, j, 1), calc_effectRad with islot 1, calc_refl10cm with pool-row sections),
everything else including warnings, max tracking, aerosol/hail branches and the radar call unchanged. Then the
original `MP-GT:` debug write. This path must also call `thom_ws_alloc(kts, kte, 1)` (or the GPU-path size) first.

## 6. Verification you must run (inside the track folder)

1. Standalone compile, login node, one process, of the modified file with the production command (preprocess exactly
   as the build does: `sed` + `/lib/cpp` + `tools/standard.exe` + `/lib/cpp`, then `mpif90 ... -Minfo=accel`); use
   `tree/WRFV4.8.0/phys` as the working directory and the tree's own `main`/`inc`/`frame`/`share` include paths
   (the tree is already fully built). The exact production command lines are in
   `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/logs/build.7747348.desched1/compile.log`
   lines 6109-6116; replace the production build path by the track tree path. Source the environment with
   `source /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/environment.sh`.
   Pass: zero `NVFORTRAN-S`/`NVFORTRAN-F`; `-Minfo=accel` shows `mp_thompson`, `calc_effectRad` and every helper
   as `Generating acc routine seq`, the GPU-path loop as a `Generating NVIDIA GPU code` kernel; NO
   `Generating implicit copy*` for any `tw_*`/`te_*` pool array or module table. Save the full -Minfo output to
   `logs/minfo_thompson.txt`.
2. Device malloc check on the object: `cuobjdump -xelf all module_mp_thompson.o` (in a fresh TMPDIR under the track),
   `nvdisasm` each cubin, grep `\(malloc\)|\(free\)`: must be zero matches in every function. Save the count to
   `logs/malloc_check.txt`.
3. Do not run the WRF build, gates or timing (the track owner does).

Final message: list of changes by section, the list of module variables put in declare create, the pool array count
by type, the -Minfo summary lines for the kernels/routines, the malloc check result, and anything you could not do
as specified (with reason).
