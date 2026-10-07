# KFETA port spec: Kain-Fritsch Eta (cu_physics=1) on the GPU with OpenACC

Source: `phys/module_cu_kfeta.F` of `tree/WRFV4.8.0` (copy of base tree = production 46b9c755). Line numbers below
refer to the unmodified file (3303 lines). Only this file changes. `phys/module_cumulus_driver.F` is NOT changed
(reasons in section 7).

## 0. Hard rules

1. Do not change any arithmetic expression, the order of statements that compute values, the intrinsics used
   (AMIN1, AMAX1, ALOG, EXP, `**`, MAX0, MIN0, FLOAT, NINT, AINT, INT, SQRT, ABS), or any control flow other than
   what this spec lists. The goal is bit identity with the host code; the only permitted textual change to a
   statement that computes a value is the array-name substitution of section 3.
2. No automatic arrays, no runtime-bounded local arrays, no array-section expressions (`a(:)=`, `a(i,:)` actuals),
   no CHARACTER variables, no I/O (WRITE, PRINT, wrf_message, wrf_error_fatal, FORMAT) in any `!$acc routine seq`
   routine. Each would be a per-thread device malloc or an unsupported device call.
3. No explicit data clauses (copy/copyin/copyout/create/present/default(present)) on any compute construct.
   WRF builds with `-gpu=mem:managed`; grid arrays are managed. `PRATEC` is the driver's stack array `tmppratec`
   (not managed) and must get the implicit copy, which is why `default(present)` is forbidden here.
4. All compute constructs synchronous (no `async`).

## 1. Module-level lookup tables (lines 18-22)

After the declarations add

    !$acc declare create(TTAB, QSTAB, THE0K, ALU, RDPR, RDTHK, PLUTOP)

In `kf_eta_init`, right after `CALL KF_LUTAB(SVP1,SVP2,SVP3,SVPT0)` add

    !$acc update device(TTAB, QSTAB, THE0K, ALU, RDPR, RDTHK, PLUTOP)

## 2. Persistent per-column pool (slot-first)

New PRIVATE module allocatables, `REAL, ALLOCATABLE, SAVE :: kw_<name>(:,:)`, one per array listed below, layout
`(nslot, kts:kte)` (OMG: `(nslot, kts:kte+1)`; KCHECK: `INTEGER`), all in one `!$acc declare create(...)` list
(split over continuation lines). Pattern: `phys/module_ysu_gpu_workspace.F` (declare create mirrors host
allocate/deallocate; no enter/exit data, no update).

Arrays (name in the pool = `kw_` + lower-case name):

* KF_eta_PARA locals, lines 633-655 and 697: Q0 Z0 TV0 TU TVU QU TZ TVD QD QES THTES TG TVG QG WU WD W0 EMS EMSD UMF
  UER UDR DMF DER DDR UMF2 UER2 UDR2 DMF2 DER2 DDR2 DZA THTA0 THETEE THTAU THETEU THTAD THETED QLIQ QICE QLQOUT QICOUT
  PPTLIQ PPTICE DETLQ DETIC DETLQ2 DETIC2 RATIO RATIO2 DOMGDP EXN TVQU DP RH EQFRC WSPD QDT FXM THTAG THPA THFXOUT
  THFXIN QPA QFXOUT QFXIN QLPA QLFXIN QLFXOUT QIPA QIFXIN QIFXOUT QRPA QRFXIN QRFXOUT QSPA QSFXIN QSFXOUT QL0 QLG QI0
  QIG QR0 QRG QS0 QSG OMG RAINFB SNOWFB CLDHGT QSD DILFRC DDILFRC TKE TGU QGU THTEEG KCHECK.
  Arrays that are declared but never referenced in executable code are omitted (list them in a comment).
* KF_eta_PARA 1-D array dummies (become pool arrays, removed from the argument list): U0 V0 TPART_H0 TPART_V0 T0 QV0
  P0 RHOE DZQ W0AVG1D DQDT DQIDT DQCDT DQRDT DQSDT DTDT.
  The KF_eta_CPS per-column arrays that fed them are removed from KF_eta_CPS and replaced by the same pool arrays:
  U1D->kw_u0, V1D->kw_v0, T1D->kw_t0, QV1D->kw_qv0, P1D->kw_p0, RHO1D->kw_rhoe, DZ1D->kw_dzq,
  W0AVG1D->kw_w0avg1d, tpart_h1D->kw_tpart_h0, tpart_v1D->kw_tpart_v0, DQDT..DTDT->kw_dqdt..kw_dtdt.

Host subroutine `kf_ws_alloc(kts, kte, nslot)` (PRIVATE): grow-on-demand. Module integers `kf_ws_nslot=0`,
`kf_ws_kts`, `kf_ws_kte`. Return if allocated with the same kts/kte and `kf_ws_nslot >= nslot`; otherwise deallocate
EVERY pool array that is allocated, then allocate all of them, then set the geometry. No other code.

Slot index of column (I,J): `islot = (J-jts)*(ite-its+1) + (I-its) + 1`, `nslot = (ite-its+1)*(jte-jts+1)`.

Trigger=2 horizontal/vertical perturbations: replace the automatic locals `tpart_h, tpart_v` of KF_eta_CPS (line 191)
by module allocatables `REAL, ALLOCATABLE, SAVE :: kf_tpart_h(:,:,:), kf_tpart_v(:,:,:)` WITHOUT declare create
(plain managed memory, like grid arrays, because the trigger=2 code keeps writing them on the host). In KF_eta_CPS:
if `trigger.eq.2`, (re)allocate them to `(its:ite,kts:kte,jts:jte)` when unallocated or when their bounds differ;
otherwise, if unallocated, allocate them `(1,1,1)`. Every host statement of the trigger=2 block that referenced
tpart_h/tpart_v now references kf_tpart_h/kf_tpart_v (same subscripts). The other trigger=2 locals stay automatic
host arrays, and the trigger=2 block (lines 254-398) stays host code, otherwise unchanged.

## 3. KF_eta_PARA -> `!$acc routine seq`

* Add `!$acc routine seq` after the SUBROUTINE statement.
* Argument list: remove the 16 array dummies of section 2; add `islot` (INTEGER, INTENT(IN)) after `I, J`, and
  `kferr` (INTEGER, INTENT(OUT)) as the last argument. Set `kferr = 0` as the first executable statement.
  All other dummies unchanged (NCA, RAINCV, PRATEC, CUTOP, CUBOT, cldfra_*, qc_KF, qi_KF, *_KF, TIMEC_KF stay 2-D/3-D
  explicit-shape dummies indexed (I,J) / (I,K,J)).
* Every reference `X(e)` to one of the pool arrays becomes `kw_x(islot,e)` (OMG and KCHECK included). Element
  actuals in helper calls, e.g. `THETEU(K)` -> `kw_theteu(islot,K)`, are fine (scalar dummies, passed by reference).
* `DATA` (lines 711-715) -> `REAL, PARAMETER ::` with identical literals; verify none of these names is assigned.
* Delete `CHARACTER*1024 message` and every FORMAT statement in the routine.
* I/O and fatal errors:
  - 859-876: drop the WRITE/CALL wrf_message pairs; keep the structure (the `NK+1 .LT. KTS` branch becomes empty /
    `CONTINUE`; the `NK .GT. KTE` branch keeps its `EXIT`).
  - 1633-1638, 1823-1828: delete the IPRNT blocks (IPRNT is .FALSE. there).
  - 2033: `CALL wrf_error_fatal('QG, QG(NK).LT.0')` -> `kferr = 1` + `RETURN`.
  - 2065-2067 unchanged (ISTOP=1, IPRNT=.TRUE., EXIT iter).
  - 2396-2502 (both IPRNT print blocks through the `ISTOP.EQ.1` fatal) -> `IF (IPRNT) THEN; kferr = 2; RETURN; ENDIF`.
    (IPRNT can only be .TRUE. here via 2066, where ISTOP=1, so the host always aborted.)
  - 2509, 2528, 2534-2545 (the `write(98,...)` lines and the DO 311 loop that only writes), 2558-2562: delete.
    Keep `IPRNT=.TRUE.` and `ISTOP=1` at 2532-2533.
  - 2637: `CALL wrf_error_fatal('KAIN-FRITSCH, THIS MICROPHYSICS CHOICE IS NOT ALLOWED')` -> `kferr = 3` + `RETURN`.
* Keep all commented-out lines as they are (they are comments).

## 4. Helpers -> `!$acc routine seq`

TPMIX2, DTFRZNEW, CONDLOAD, PROF5, TPMIX2DD, ENVIRTHT: add `!$acc routine seq`. DATA -> `REAL, PARAMETER` (PROF5
2952, ENVIRTHT 3055). TPMIX2: delete the out-of-bounds IF block 2740-2743 (write only). TPMIX2DD: delete
`CHARACTER*256 :: MESS`. Nothing else changes. kf_eta_init and kf_lutab stay host code.

## 5. KF_eta_CPS

Host part unchanged up to the W0AVG loop (scalars DXSQ, NTST, TST, flags, lastdt, W0AVG factors). Add host logicals,
computed before the first kernel:

    l_thqv  = PRESENT(rthcuten) .AND. PRESENT(rqvcuten)
    l_qrqc  = PRESENT(rqrcuten) .AND. PRESENT(rqccuten)
    l_qi    = PRESENT(rqicuten)
    l_qs    = PRESENT(rqscuten)
    l_shall = PRESENT(shall)

and `CALL kf_ws_alloc(kts, kte, (ite-its+1)*(jte-jts+1))`, plus the kf_tpart_h/v allocation of section 2.

1. W0AVG loop (232-250): `!$acc parallel loop gang vector collapse(3) private(W0)` over the existing J,K,I nest.
   Body unchanged. `lastdt = dt` stays host.
2. trigger=2 block: host, unchanged except tpart_h/tpart_v -> kf_tpart_h/kf_tpart_v.
3. The CU_ACT_FLAG init loop (400-404) and the column loop (406-528) become ONE kernel:

        kferr = 0
        !$acc parallel loop gang vector collapse(2) private(islot, ishall, ierr_col, k) reduction(max:kferr)
        DO J = jts,jte
          DO I = its,ite
            islot = (J-jts)*(ite-its+1) + (I-its) + 1
            CU_ACT_FLAG(i,j) = .true.
            IF ( NCA(I,J) .ge. 0.5*DT ) then
              CU_ACT_FLAG(i,j) = .false.
            ELSE
              ... original body 414-460 with the 1-D arrays replaced by kw_*(islot,k);
                  tpart_h(I,K,J) -> kf_tpart_h(I,K,J), tpart_v(I,K,J) -> kf_tpart_v(I,K,J) ...
              ierr_col = 0
              CALL KF_eta_PARA(I, J, islot, trigger, DT,DX,DXSQ, XLV0,XLV1,XLS0,XLS1,CP,R,G,
                               EP2,SVP1,SVP2,SVP3,SVPT0, RAINCV,PRATEC,NCA, flag_QI,flag_QS,warm_rain,
                               CUTOP,CUBOT,ishall,CUDT, <ids..kte>, cldfra_dp_KF,cldfra_sh_KF,qc_KF,qi_KF,
                               UDR_KF,DDR_KF,UER_KF,DER_KF,TIMEC_KF,KF_EDRATES, ierr_col)
              kferr = MAX(kferr, ierr_col)
              IF (l_shall) shall(i,j) = ishall
              ... original tendency blocks 485-524 with PRESENT(...) replaced by l_thqv/l_qrqc/l_qi/l_qs,
                  F_QR -> flag_qr, F_QI -> flag_qi, F_QS -> flag_qs, and DTDT(K) etc. -> kw_dtdt(islot,K) etc.
            ENDIF
          ENDDO
        ENDDO
        IF (kferr == 1) CALL wrf_error_fatal('QG, QG(NK).LT.0')
        IF (kferr == 2) CALL wrf_error_fatal('KAIN-FRITSCH, istop=1, diags')
        IF (kferr == 3) CALL wrf_error_fatal('KAIN-FRITSCH, THIS MICROPHYSICS CHOICE IS NOT ALLOWED')

   Keep `if(present(shall))` semantics through l_shall; keep the argument order of the original call otherwise.
   Remove the declarations of the deleted locals (U1D ... W0AVG1D, DQDT ... DTDT, tpart_h, tpart_v).

## 6. Verification (build, gate, A/B are done by the track owner)

* Standalone compile (login node, one process) with the production flags; zero NVFORTRAN-S/F; `-Minfo=accel` shows
  the three kernels generated (W0AVG, column kernel) and `kf_eta_para`, helpers as device routines; no
  "implicit copy" for any array other than PRATEC/RAINCV-class 2-D dummies and the 3-D dummies (expected, they are
  managed); no `Generating implicit copy(kw_...)` (pool arrays must be found via declare create).
* cubin: zero `(malloc)`/`(free)` in every function of the object.
* WRF build via infra/build.pbs; gate kf_port/kf_port_rep vs kf_base; A/B CU=1.

## 7. Driver (`module_cumulus_driver.F`): no change

* HALO_CUP_G3_IN (rthften, rqvften, w_2, t_phy) goes through RSL_LITE_PACK, whose pack/unpack already run on the
  device (`external/RSL_LITE/f_pack.F90` `!$acc parallel loop ... deviceptr` + device staging buffers
  `buf_for_proc.c` acc_malloc): already the GPU-aware path.
* `tmppratec(:,:)=pratec(:,:)` / `pratec(:,:)=tmppratec(:,:)` and the akpbl loop stay host loops shared by all
  schemes (BMJ track also passes through them); the KF kernel sees tmppratec through the implicit copy (2-D, small).
