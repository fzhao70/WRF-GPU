MODULE module_cu_kfeta

   USE module_wrf_error

!
!  V3.3: A new trigger function is added based Ma and Tan (2009):
!   Ma, L.-M. and Z.-M. Tan, 2009: Improving the behavior of 
!   the cumulus parameterization for tropical cyclone prediction: 
!   Convection trigger. Atmospheric Research, 92, 190 - 211.
!
!ckay
!  WRF v3.5 with diagnosed deep and shallow KF cloud fraction using 
!  CAM3-CAM5 methodology, along with captured liquid and ice condensates.
!    JAH & KA (U.S. EPA) -- May 2013
!
!--------------------------------------------------------------------
! Lookup table variables:
      INTEGER, PARAMETER, PRIVATE :: KFNT=250,KFNP=220!wig, 24-Aug-2006: added private to prevent CuP conflicts !BSINGH - For WRFCuP scheme
      REAL, DIMENSION(KFNT,KFNP),PRIVATE, SAVE :: TTAB,QSTAB
      REAL, DIMENSION(KFNP),PRIVATE, SAVE :: THE0K
      REAL, DIMENSION(200),PRIVATE, SAVE :: ALU
      REAL, PRIVATE, SAVE :: RDPR,RDTHK,PLUTOP
      !$acc declare create(TTAB, QSTAB, THE0K, ALU, RDPR, RDTHK, PLUTOP)
! Note:  KF Lookup table is used by subroutines KF_eta_PARA, TPMIX2,
!        TPMIX2DD, ENVIRTHT
! End of Lookup table variables:

! Per-column workspace: slot first, vertical level second.
! Omitted as unreferenced in executable code: THTES, W0, RATIO.
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_q0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_z0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tv0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tu(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tvu(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qu(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tz(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tvd(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qd(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qes(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tg(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tvg(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qg(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_wu(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_wd(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_ems(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_emsd(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_umf(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_uer(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_udr(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dmf(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_der(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_ddr(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_umf2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_uer2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_udr2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dmf2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_der2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_ddr2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dza(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thta0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thetee(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thtau(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_theteu(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thtad(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_theted(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qliq(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qice(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qlqout(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qicout(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_pptliq(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_pptice(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_detlq(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_detic(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_detlq2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_detic2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_ratio2(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_domgdp(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_exn(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tvqu(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dp(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_rh(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_eqfrc(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_wspd(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qdt(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_fxm(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thtag(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thpa(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thfxout(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thfxin(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qpa(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qfxout(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qfxin(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qlpa(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qlfxin(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qlfxout(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qipa(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qifxin(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qifxout(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qrpa(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qrfxin(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qrfxout(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qspa(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qsfxin(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qsfxout(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_ql0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qlg(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qi0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qig(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qr0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qrg(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qs0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qsg(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_omg(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_rainfb(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_snowfb(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_cldhgt(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qsd(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dilfrc(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_ddilfrc(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tke(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tgu(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qgu(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_thteeg(:,:)
   INTEGER, ALLOCATABLE, PRIVATE, SAVE :: kw_kcheck(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_u0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_v0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tpart_h0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_tpart_v0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_t0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_qv0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_p0(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_rhoe(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dzq(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_w0avg1d(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dqdt(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dqidt(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dqcdt(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dqrdt(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dqsdt(:,:)
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kw_dtdt(:,:)
   !$acc declare create( &
   !$acc& kw_q0, kw_z0, kw_tv0, kw_tu, kw_tvu, kw_qu, &
   !$acc& kw_tz, kw_tvd, kw_qd, kw_qes, kw_tg, kw_tvg, &
   !$acc& kw_qg, kw_wu, kw_wd, kw_ems, kw_emsd, kw_umf, &
   !$acc& kw_uer, kw_udr, kw_dmf, kw_der, kw_ddr, kw_umf2, &
   !$acc& kw_uer2, kw_udr2, kw_dmf2, kw_der2, kw_ddr2, kw_dza, &
   !$acc& kw_thta0, kw_thetee, kw_thtau, kw_theteu, kw_thtad, kw_theted, &
   !$acc& kw_qliq, kw_qice, kw_qlqout, kw_qicout, kw_pptliq, kw_pptice, &
   !$acc& kw_detlq, kw_detic, kw_detlq2, kw_detic2, kw_ratio2, kw_domgdp, &
   !$acc& kw_exn, kw_tvqu, kw_dp, kw_rh, kw_eqfrc, kw_wspd, &
   !$acc& kw_qdt, kw_fxm, kw_thtag, kw_thpa, kw_thfxout, kw_thfxin, &
   !$acc& kw_qpa, kw_qfxout, kw_qfxin, kw_qlpa, kw_qlfxin, kw_qlfxout, &
   !$acc& kw_qipa, kw_qifxin, kw_qifxout, kw_qrpa, kw_qrfxin, kw_qrfxout, &
   !$acc& kw_qspa, kw_qsfxin, kw_qsfxout, kw_ql0, kw_qlg, kw_qi0, &
   !$acc& kw_qig, kw_qr0, kw_qrg, kw_qs0, kw_qsg, kw_omg, &
   !$acc& kw_rainfb, kw_snowfb, kw_cldhgt, kw_qsd, kw_dilfrc, kw_ddilfrc, &
   !$acc& kw_tke, kw_tgu, kw_qgu, kw_thteeg, kw_kcheck, kw_u0, &
   !$acc& kw_v0, kw_tpart_h0, kw_tpart_v0, kw_t0, kw_qv0, kw_p0, &
   !$acc& kw_rhoe, kw_dzq, kw_w0avg1d, kw_dqdt, kw_dqidt, kw_dqcdt, &
   !$acc& kw_dqrdt, kw_dqsdt, kw_dtdt)
   INTEGER, PRIVATE, SAVE :: kf_ws_nslot=0, kf_ws_kts=0, kf_ws_kte=-1
   REAL, ALLOCATABLE, PRIVATE, SAVE :: kf_tpart_h(:,:,:), kf_tpart_v(:,:,:)
   PRIVATE :: kf_ws_alloc

CONTAINS

   SUBROUTINE kf_ws_alloc(kts, kte, nslot)
      IMPLICIT NONE
      INTEGER, INTENT(IN) :: kts, kte, nslot

      IF (ALLOCATED(kw_q0)) THEN
         IF (kf_ws_kts == kts .AND. kf_ws_kte == kte .AND. kf_ws_nslot >= nslot) RETURN
      ENDIF
      IF (ALLOCATED(kw_q0)) DEALLOCATE(kw_q0)
      IF (ALLOCATED(kw_z0)) DEALLOCATE(kw_z0)
      IF (ALLOCATED(kw_tv0)) DEALLOCATE(kw_tv0)
      IF (ALLOCATED(kw_tu)) DEALLOCATE(kw_tu)
      IF (ALLOCATED(kw_tvu)) DEALLOCATE(kw_tvu)
      IF (ALLOCATED(kw_qu)) DEALLOCATE(kw_qu)
      IF (ALLOCATED(kw_tz)) DEALLOCATE(kw_tz)
      IF (ALLOCATED(kw_tvd)) DEALLOCATE(kw_tvd)
      IF (ALLOCATED(kw_qd)) DEALLOCATE(kw_qd)
      IF (ALLOCATED(kw_qes)) DEALLOCATE(kw_qes)
      IF (ALLOCATED(kw_tg)) DEALLOCATE(kw_tg)
      IF (ALLOCATED(kw_tvg)) DEALLOCATE(kw_tvg)
      IF (ALLOCATED(kw_qg)) DEALLOCATE(kw_qg)
      IF (ALLOCATED(kw_wu)) DEALLOCATE(kw_wu)
      IF (ALLOCATED(kw_wd)) DEALLOCATE(kw_wd)
      IF (ALLOCATED(kw_ems)) DEALLOCATE(kw_ems)
      IF (ALLOCATED(kw_emsd)) DEALLOCATE(kw_emsd)
      IF (ALLOCATED(kw_umf)) DEALLOCATE(kw_umf)
      IF (ALLOCATED(kw_uer)) DEALLOCATE(kw_uer)
      IF (ALLOCATED(kw_udr)) DEALLOCATE(kw_udr)
      IF (ALLOCATED(kw_dmf)) DEALLOCATE(kw_dmf)
      IF (ALLOCATED(kw_der)) DEALLOCATE(kw_der)
      IF (ALLOCATED(kw_ddr)) DEALLOCATE(kw_ddr)
      IF (ALLOCATED(kw_umf2)) DEALLOCATE(kw_umf2)
      IF (ALLOCATED(kw_uer2)) DEALLOCATE(kw_uer2)
      IF (ALLOCATED(kw_udr2)) DEALLOCATE(kw_udr2)
      IF (ALLOCATED(kw_dmf2)) DEALLOCATE(kw_dmf2)
      IF (ALLOCATED(kw_der2)) DEALLOCATE(kw_der2)
      IF (ALLOCATED(kw_ddr2)) DEALLOCATE(kw_ddr2)
      IF (ALLOCATED(kw_dza)) DEALLOCATE(kw_dza)
      IF (ALLOCATED(kw_thta0)) DEALLOCATE(kw_thta0)
      IF (ALLOCATED(kw_thetee)) DEALLOCATE(kw_thetee)
      IF (ALLOCATED(kw_thtau)) DEALLOCATE(kw_thtau)
      IF (ALLOCATED(kw_theteu)) DEALLOCATE(kw_theteu)
      IF (ALLOCATED(kw_thtad)) DEALLOCATE(kw_thtad)
      IF (ALLOCATED(kw_theted)) DEALLOCATE(kw_theted)
      IF (ALLOCATED(kw_qliq)) DEALLOCATE(kw_qliq)
      IF (ALLOCATED(kw_qice)) DEALLOCATE(kw_qice)
      IF (ALLOCATED(kw_qlqout)) DEALLOCATE(kw_qlqout)
      IF (ALLOCATED(kw_qicout)) DEALLOCATE(kw_qicout)
      IF (ALLOCATED(kw_pptliq)) DEALLOCATE(kw_pptliq)
      IF (ALLOCATED(kw_pptice)) DEALLOCATE(kw_pptice)
      IF (ALLOCATED(kw_detlq)) DEALLOCATE(kw_detlq)
      IF (ALLOCATED(kw_detic)) DEALLOCATE(kw_detic)
      IF (ALLOCATED(kw_detlq2)) DEALLOCATE(kw_detlq2)
      IF (ALLOCATED(kw_detic2)) DEALLOCATE(kw_detic2)
      IF (ALLOCATED(kw_ratio2)) DEALLOCATE(kw_ratio2)
      IF (ALLOCATED(kw_domgdp)) DEALLOCATE(kw_domgdp)
      IF (ALLOCATED(kw_exn)) DEALLOCATE(kw_exn)
      IF (ALLOCATED(kw_tvqu)) DEALLOCATE(kw_tvqu)
      IF (ALLOCATED(kw_dp)) DEALLOCATE(kw_dp)
      IF (ALLOCATED(kw_rh)) DEALLOCATE(kw_rh)
      IF (ALLOCATED(kw_eqfrc)) DEALLOCATE(kw_eqfrc)
      IF (ALLOCATED(kw_wspd)) DEALLOCATE(kw_wspd)
      IF (ALLOCATED(kw_qdt)) DEALLOCATE(kw_qdt)
      IF (ALLOCATED(kw_fxm)) DEALLOCATE(kw_fxm)
      IF (ALLOCATED(kw_thtag)) DEALLOCATE(kw_thtag)
      IF (ALLOCATED(kw_thpa)) DEALLOCATE(kw_thpa)
      IF (ALLOCATED(kw_thfxout)) DEALLOCATE(kw_thfxout)
      IF (ALLOCATED(kw_thfxin)) DEALLOCATE(kw_thfxin)
      IF (ALLOCATED(kw_qpa)) DEALLOCATE(kw_qpa)
      IF (ALLOCATED(kw_qfxout)) DEALLOCATE(kw_qfxout)
      IF (ALLOCATED(kw_qfxin)) DEALLOCATE(kw_qfxin)
      IF (ALLOCATED(kw_qlpa)) DEALLOCATE(kw_qlpa)
      IF (ALLOCATED(kw_qlfxin)) DEALLOCATE(kw_qlfxin)
      IF (ALLOCATED(kw_qlfxout)) DEALLOCATE(kw_qlfxout)
      IF (ALLOCATED(kw_qipa)) DEALLOCATE(kw_qipa)
      IF (ALLOCATED(kw_qifxin)) DEALLOCATE(kw_qifxin)
      IF (ALLOCATED(kw_qifxout)) DEALLOCATE(kw_qifxout)
      IF (ALLOCATED(kw_qrpa)) DEALLOCATE(kw_qrpa)
      IF (ALLOCATED(kw_qrfxin)) DEALLOCATE(kw_qrfxin)
      IF (ALLOCATED(kw_qrfxout)) DEALLOCATE(kw_qrfxout)
      IF (ALLOCATED(kw_qspa)) DEALLOCATE(kw_qspa)
      IF (ALLOCATED(kw_qsfxin)) DEALLOCATE(kw_qsfxin)
      IF (ALLOCATED(kw_qsfxout)) DEALLOCATE(kw_qsfxout)
      IF (ALLOCATED(kw_ql0)) DEALLOCATE(kw_ql0)
      IF (ALLOCATED(kw_qlg)) DEALLOCATE(kw_qlg)
      IF (ALLOCATED(kw_qi0)) DEALLOCATE(kw_qi0)
      IF (ALLOCATED(kw_qig)) DEALLOCATE(kw_qig)
      IF (ALLOCATED(kw_qr0)) DEALLOCATE(kw_qr0)
      IF (ALLOCATED(kw_qrg)) DEALLOCATE(kw_qrg)
      IF (ALLOCATED(kw_qs0)) DEALLOCATE(kw_qs0)
      IF (ALLOCATED(kw_qsg)) DEALLOCATE(kw_qsg)
      IF (ALLOCATED(kw_omg)) DEALLOCATE(kw_omg)
      IF (ALLOCATED(kw_rainfb)) DEALLOCATE(kw_rainfb)
      IF (ALLOCATED(kw_snowfb)) DEALLOCATE(kw_snowfb)
      IF (ALLOCATED(kw_cldhgt)) DEALLOCATE(kw_cldhgt)
      IF (ALLOCATED(kw_qsd)) DEALLOCATE(kw_qsd)
      IF (ALLOCATED(kw_dilfrc)) DEALLOCATE(kw_dilfrc)
      IF (ALLOCATED(kw_ddilfrc)) DEALLOCATE(kw_ddilfrc)
      IF (ALLOCATED(kw_tke)) DEALLOCATE(kw_tke)
      IF (ALLOCATED(kw_tgu)) DEALLOCATE(kw_tgu)
      IF (ALLOCATED(kw_qgu)) DEALLOCATE(kw_qgu)
      IF (ALLOCATED(kw_thteeg)) DEALLOCATE(kw_thteeg)
      IF (ALLOCATED(kw_kcheck)) DEALLOCATE(kw_kcheck)
      IF (ALLOCATED(kw_u0)) DEALLOCATE(kw_u0)
      IF (ALLOCATED(kw_v0)) DEALLOCATE(kw_v0)
      IF (ALLOCATED(kw_tpart_h0)) DEALLOCATE(kw_tpart_h0)
      IF (ALLOCATED(kw_tpart_v0)) DEALLOCATE(kw_tpart_v0)
      IF (ALLOCATED(kw_t0)) DEALLOCATE(kw_t0)
      IF (ALLOCATED(kw_qv0)) DEALLOCATE(kw_qv0)
      IF (ALLOCATED(kw_p0)) DEALLOCATE(kw_p0)
      IF (ALLOCATED(kw_rhoe)) DEALLOCATE(kw_rhoe)
      IF (ALLOCATED(kw_dzq)) DEALLOCATE(kw_dzq)
      IF (ALLOCATED(kw_w0avg1d)) DEALLOCATE(kw_w0avg1d)
      IF (ALLOCATED(kw_dqdt)) DEALLOCATE(kw_dqdt)
      IF (ALLOCATED(kw_dqidt)) DEALLOCATE(kw_dqidt)
      IF (ALLOCATED(kw_dqcdt)) DEALLOCATE(kw_dqcdt)
      IF (ALLOCATED(kw_dqrdt)) DEALLOCATE(kw_dqrdt)
      IF (ALLOCATED(kw_dqsdt)) DEALLOCATE(kw_dqsdt)
      IF (ALLOCATED(kw_dtdt)) DEALLOCATE(kw_dtdt)

      ALLOCATE(kw_q0(nslot,kts:kte))
      ALLOCATE(kw_z0(nslot,kts:kte))
      ALLOCATE(kw_tv0(nslot,kts:kte))
      ALLOCATE(kw_tu(nslot,kts:kte))
      ALLOCATE(kw_tvu(nslot,kts:kte))
      ALLOCATE(kw_qu(nslot,kts:kte))
      ALLOCATE(kw_tz(nslot,kts:kte))
      ALLOCATE(kw_tvd(nslot,kts:kte))
      ALLOCATE(kw_qd(nslot,kts:kte))
      ALLOCATE(kw_qes(nslot,kts:kte))
      ALLOCATE(kw_tg(nslot,kts:kte))
      ALLOCATE(kw_tvg(nslot,kts:kte))
      ALLOCATE(kw_qg(nslot,kts:kte))
      ALLOCATE(kw_wu(nslot,kts:kte))
      ALLOCATE(kw_wd(nslot,kts:kte))
      ALLOCATE(kw_ems(nslot,kts:kte))
      ALLOCATE(kw_emsd(nslot,kts:kte))
      ALLOCATE(kw_umf(nslot,kts:kte))
      ALLOCATE(kw_uer(nslot,kts:kte))
      ALLOCATE(kw_udr(nslot,kts:kte))
      ALLOCATE(kw_dmf(nslot,kts:kte))
      ALLOCATE(kw_der(nslot,kts:kte))
      ALLOCATE(kw_ddr(nslot,kts:kte))
      ALLOCATE(kw_umf2(nslot,kts:kte))
      ALLOCATE(kw_uer2(nslot,kts:kte))
      ALLOCATE(kw_udr2(nslot,kts:kte))
      ALLOCATE(kw_dmf2(nslot,kts:kte))
      ALLOCATE(kw_der2(nslot,kts:kte))
      ALLOCATE(kw_ddr2(nslot,kts:kte))
      ALLOCATE(kw_dza(nslot,kts:kte))
      ALLOCATE(kw_thta0(nslot,kts:kte))
      ALLOCATE(kw_thetee(nslot,kts:kte))
      ALLOCATE(kw_thtau(nslot,kts:kte))
      ALLOCATE(kw_theteu(nslot,kts:kte))
      ALLOCATE(kw_thtad(nslot,kts:kte))
      ALLOCATE(kw_theted(nslot,kts:kte))
      ALLOCATE(kw_qliq(nslot,kts:kte))
      ALLOCATE(kw_qice(nslot,kts:kte))
      ALLOCATE(kw_qlqout(nslot,kts:kte))
      ALLOCATE(kw_qicout(nslot,kts:kte))
      ALLOCATE(kw_pptliq(nslot,kts:kte))
      ALLOCATE(kw_pptice(nslot,kts:kte))
      ALLOCATE(kw_detlq(nslot,kts:kte))
      ALLOCATE(kw_detic(nslot,kts:kte))
      ALLOCATE(kw_detlq2(nslot,kts:kte))
      ALLOCATE(kw_detic2(nslot,kts:kte))
      ALLOCATE(kw_ratio2(nslot,kts:kte))
      ALLOCATE(kw_domgdp(nslot,kts:kte))
      ALLOCATE(kw_exn(nslot,kts:kte))
      ALLOCATE(kw_tvqu(nslot,kts:kte))
      ALLOCATE(kw_dp(nslot,kts:kte))
      ALLOCATE(kw_rh(nslot,kts:kte))
      ALLOCATE(kw_eqfrc(nslot,kts:kte))
      ALLOCATE(kw_wspd(nslot,kts:kte))
      ALLOCATE(kw_qdt(nslot,kts:kte))
      ALLOCATE(kw_fxm(nslot,kts:kte))
      ALLOCATE(kw_thtag(nslot,kts:kte))
      ALLOCATE(kw_thpa(nslot,kts:kte))
      ALLOCATE(kw_thfxout(nslot,kts:kte))
      ALLOCATE(kw_thfxin(nslot,kts:kte))
      ALLOCATE(kw_qpa(nslot,kts:kte))
      ALLOCATE(kw_qfxout(nslot,kts:kte))
      ALLOCATE(kw_qfxin(nslot,kts:kte))
      ALLOCATE(kw_qlpa(nslot,kts:kte))
      ALLOCATE(kw_qlfxin(nslot,kts:kte))
      ALLOCATE(kw_qlfxout(nslot,kts:kte))
      ALLOCATE(kw_qipa(nslot,kts:kte))
      ALLOCATE(kw_qifxin(nslot,kts:kte))
      ALLOCATE(kw_qifxout(nslot,kts:kte))
      ALLOCATE(kw_qrpa(nslot,kts:kte))
      ALLOCATE(kw_qrfxin(nslot,kts:kte))
      ALLOCATE(kw_qrfxout(nslot,kts:kte))
      ALLOCATE(kw_qspa(nslot,kts:kte))
      ALLOCATE(kw_qsfxin(nslot,kts:kte))
      ALLOCATE(kw_qsfxout(nslot,kts:kte))
      ALLOCATE(kw_ql0(nslot,kts:kte))
      ALLOCATE(kw_qlg(nslot,kts:kte))
      ALLOCATE(kw_qi0(nslot,kts:kte))
      ALLOCATE(kw_qig(nslot,kts:kte))
      ALLOCATE(kw_qr0(nslot,kts:kte))
      ALLOCATE(kw_qrg(nslot,kts:kte))
      ALLOCATE(kw_qs0(nslot,kts:kte))
      ALLOCATE(kw_qsg(nslot,kts:kte))
      ALLOCATE(kw_omg(nslot,kts:kte+1))
      ALLOCATE(kw_rainfb(nslot,kts:kte))
      ALLOCATE(kw_snowfb(nslot,kts:kte))
      ALLOCATE(kw_cldhgt(nslot,kts:kte))
      ALLOCATE(kw_qsd(nslot,kts:kte))
      ALLOCATE(kw_dilfrc(nslot,kts:kte))
      ALLOCATE(kw_ddilfrc(nslot,kts:kte))
      ALLOCATE(kw_tke(nslot,kts:kte))
      ALLOCATE(kw_tgu(nslot,kts:kte))
      ALLOCATE(kw_qgu(nslot,kts:kte))
      ALLOCATE(kw_thteeg(nslot,kts:kte))
      ALLOCATE(kw_kcheck(nslot,kts:kte))
      ALLOCATE(kw_u0(nslot,kts:kte))
      ALLOCATE(kw_v0(nslot,kts:kte))
      ALLOCATE(kw_tpart_h0(nslot,kts:kte))
      ALLOCATE(kw_tpart_v0(nslot,kts:kte))
      ALLOCATE(kw_t0(nslot,kts:kte))
      ALLOCATE(kw_qv0(nslot,kts:kte))
      ALLOCATE(kw_p0(nslot,kts:kte))
      ALLOCATE(kw_rhoe(nslot,kts:kte))
      ALLOCATE(kw_dzq(nslot,kts:kte))
      ALLOCATE(kw_w0avg1d(nslot,kts:kte))
      ALLOCATE(kw_dqdt(nslot,kts:kte))
      ALLOCATE(kw_dqidt(nslot,kts:kte))
      ALLOCATE(kw_dqcdt(nslot,kts:kte))
      ALLOCATE(kw_dqrdt(nslot,kts:kte))
      ALLOCATE(kw_dqsdt(nslot,kts:kte))
      ALLOCATE(kw_dtdt(nslot,kts:kte))
      kf_ws_nslot = nslot
      kf_ws_kts = kts
      kf_ws_kte = kte
   END SUBROUTINE kf_ws_alloc

   SUBROUTINE KF_eta_CPS(                                    &
              ids,ide, jds,jde, kds,kde                      &
             ,ims,ime, jms,jme, kms,kme                      &
             ,its,ite, jts,jte, kts,kte                      &
             ,trigger                                        &
             ,DT,KTAU,DX,CUDT,ADAPT_STEP_FLAG                &
             ,rho,RAINCV,PRATEC,NCA                          &
             ,U,V,TH,T,W,dz8w,Pcps,pi                        &
             ,W0AVG,XLV0,XLV1,XLS0,XLS1,CP,R,G,EP1           &
             ,EP2,SVP1,SVP2,SVP3,SVPT0                       &
             ,STEPCU,CU_ACT_FLAG,warm_rain,CUTOP,CUBOT       &
             ,QV                                             &
             ,shall                                          & !BSINGH - For WRFCuP scheme added "shall"
            ! optionals
             ,F_QV    ,F_QC    ,F_QR    ,F_QI    ,F_QS       &
             ,RTHCUTEN,RQVCUTEN,RQCCUTEN,RQRCUTEN            &
             ,RQICUTEN,RQSCUTEN, RQVFTEN                     &
!ckay
             ,cldfra_dp_KF,cldfra_sh_KF                      &
             ,qc_KF,qi_KF                                    &
!kf_edrates
             ,UDR_KF,DDR_KF                                  &
             ,UER_KF,DER_KF                                  &
             ,TIMEC_KF,KF_EDRATES                            &
                                                             )
!
!-------------------------------------------------------------
   IMPLICIT NONE
!-------------------------------------------------------------
   INTEGER,      INTENT(IN   ) ::                            &
                                  ids,ide, jds,jde, kds,kde, &
                                  ims,ime, jms,jme, kms,kme, &
                                  its,ite, jts,jte, kts,kte

   INTEGER,      INTENT(IN   ) :: trigger
   INTEGER,      INTENT(IN   ) :: STEPCU
   LOGICAL,      INTENT(IN   ) :: warm_rain

   REAL,         INTENT(IN   ) :: XLV0,XLV1,XLS0,XLS1
   REAL,         INTENT(IN   ) :: CP,R,G,EP1,EP2
   REAL,         INTENT(IN   ) :: SVP1,SVP2,SVP3,SVPT0

   INTEGER,      INTENT(IN   ) :: KTAU           

   REAL,  DIMENSION( ims:ime , kms:kme , jms:jme )         , &
          INTENT(IN   ) ::                                   &
                                                          U, &
                                                          V, &
                                                          W, &
                                                         TH, &
                                                          T, &
                                                         QV, &
                                                       dz8w, &
                                                       Pcps, &
                                                        rho, &
                                                         pi
!
   REAL,  DIMENSION( ims:ime , kms:kme , jms:jme )         , &
          INTENT(INOUT) ::                                   &
                                                      W0AVG   

   REAL,  INTENT(IN   ) :: DT, DX
   REAL,  INTENT(IN   ) :: CUDT
   LOGICAL,OPTIONAL,INTENT(IN   ) :: ADAPT_STEP_FLAG
!
   REAL, DIMENSION( ims:ime , jms:jme ),                     &
          INTENT(INOUT) ::                           RAINCV

   REAL,    DIMENSION( ims:ime , jms:jme ),                  &
          INTENT(INOUT) ::                           PRATEC

   REAL,    DIMENSION( ims:ime , jms:jme ),                  &
            INTENT(INOUT) ::                            NCA

   REAL,    DIMENSION( ims:ime , jms:jme ), OPTIONAL,        &
        INTENT(INOUT) ::                            SHALL !BSINGH -  For WRFCuP scheme
   
   REAL, DIMENSION( ims:ime , jms:jme ),                     &
          INTENT(OUT) ::                              CUBOT, &
                                                      CUTOP    

   LOGICAL, DIMENSION( ims:ime , jms:jme ),                  &
          INTENT(INOUT) :: CU_ACT_FLAG

!
! Optional arguments
!

   REAL, DIMENSION( ims:ime , kms:kme , jms:jme ),           &
         OPTIONAL,                                           &
         INTENT(INOUT) ::                                    &
                                                   RTHCUTEN, &
                                                   RQVCUTEN, &
                                                   RQCCUTEN, &
                                                   RQRCUTEN, &
                                                   RQICUTEN, &
                                                   RQSCUTEN, &
                                                   RQVFTEN
!
! Flags relating to the optional tendency arrays declared above
! Models that carry the optional tendencies will provdide the
! optional arguments at compile time; these flags all the model
! to determine at run-time whether a particular tracer is in
! use or not.
!
   LOGICAL, OPTIONAL ::                                      &
                                                   F_QV      &
                                                  ,F_QC      &
                                                  ,F_QR      &
                                                  ,F_QI      &
                                                  ,F_QS

!ckay
   REAL,  DIMENSION( ims:ime , kms:kme , jms:jme )         , &
          INTENT(INOUT) ::                                   &
                                               cldfra_dp_KF, &
                                               cldfra_sh_KF, &
                                                      qc_KF, &
                                                      qi_KF

!kf_edrates
   REAL,  DIMENSION( ims:ime , kms:kme , jms:jme )         , &
          INTENT(INOUT) ::                         &
                                                     UDR_KF, &
                                                     DDR_KF, &
                                                     UER_KF, &
                                                     DER_KF

   REAL,  DIMENSION( ims:ime , jms:jme )                   , &
          INTENT(INOUT) ::                         &
                                                   TIMEC_KF

   INTEGER, INTENT(IN) ::              KF_EDRATES

! LOCAL VARS

   LOGICAL :: flag_qr, flag_qi, flag_qs
   LOGICAL :: l_thqv, l_qrqc, l_qi, l_qs, l_shall



  REAL, DIMENSION (its-1:ite+1,kts:kte,jts-1:jte+1) ::  aveh_t, aveh_q
  REAL, DIMENSION (its:ite,kts:kte,jts:jte) :: aveh_qmax, aveh_qmin
  REAL, DIMENSION (its:ite,kts:kte,jts:jte) ::  avev_t, avev_q 
  REAL, DIMENSION (its:ite,kts:kte,jts:jte) :: avev_qmax, avev_qmin
  REAL, DIMENSION (its:ite,kts:kte,jts:jte) ::  coef_v, coef_h
  INTEGER :: ii,jj,kk

  REAL :: ttop
  REAL, DIMENSION (kts:kte)  :: z0

   REAL    ::         TST,tv,PRS,RHOE,W0,SCR1,DXSQ,tmp
   integer :: ibegh,iendh,jbegh,jendh
   integer :: istart,iend,jstart,jend
   INTEGER :: i,j,k,NTST
   INTEGER :: ishall !BSINGH -  For WRFCuP Scheme
   INTEGER :: islot, ierr_col, kferr
   REAL    :: lastdt = -1.0
   REAL    :: W0AVGfctr, W0fctr, W0den
   
!
   DXSQ=DX*DX

!----------------------
   NTST=STEPCU
   TST=float(NTST*2)
   flag_qr = .FALSE.
   flag_qi = .FALSE.
   flag_qs = .FALSE.
   IF ( PRESENT(F_QR) ) flag_qr = F_QR
   IF ( PRESENT(F_QI) ) flag_qi = F_QI
   IF ( PRESENT(F_QS) ) flag_qs = F_QS
!
   if (lastdt < 0) then
      lastdt = dt
   endif
   
   if (ADAPT_STEP_FLAG) then
      W0AVGfctr = 2 * MAX(CUDT*60,dt) - dt
      W0fctr = dt
      W0den = 2 * MAX(CUDT*60,dt)
   else
      W0AVGfctr = (TST-1.)
      W0fctr = 1.
      W0den = TST
   endif

   l_thqv  = PRESENT(rthcuten) .AND. PRESENT(rqvcuten)
   l_qrqc  = PRESENT(rqrcuten) .AND. PRESENT(rqccuten)
   l_qi    = PRESENT(rqicuten)
   l_qs    = PRESENT(rqscuten)
   l_shall = PRESENT(shall)
   CALL kf_ws_alloc(kts, kte, (ite-its+1)*(jte-jts+1))
   ! kf_tpart_h/v are always tile-shaped (managed; untouched unless trigger=2) so that the
   ! implicit present test of the column kernel sees a valid managed section for every trigger.
   IF (ALLOCATED(kf_tpart_h)) THEN
      IF (LBOUND(kf_tpart_h,1) /= its .OR. UBOUND(kf_tpart_h,1) /= ite .OR. &
          LBOUND(kf_tpart_h,2) /= kts .OR. UBOUND(kf_tpart_h,2) /= kte .OR. &
          LBOUND(kf_tpart_h,3) /= jts .OR. UBOUND(kf_tpart_h,3) /= jte) THEN
         DEALLOCATE(kf_tpart_h)
      ENDIF
   ENDIF
   IF (.NOT. ALLOCATED(kf_tpart_h)) ALLOCATE(kf_tpart_h(its:ite,kts:kte,jts:jte))
   IF (ALLOCATED(kf_tpart_v)) THEN
      IF (LBOUND(kf_tpart_v,1) /= its .OR. UBOUND(kf_tpart_v,1) /= ite .OR. &
          LBOUND(kf_tpart_v,2) /= kts .OR. UBOUND(kf_tpart_v,2) /= kte .OR. &
          LBOUND(kf_tpart_v,3) /= jts .OR. UBOUND(kf_tpart_v,3) /= jte) THEN
         DEALLOCATE(kf_tpart_v)
      ENDIF
   ENDIF
   IF (.NOT. ALLOCATED(kf_tpart_v)) ALLOCATE(kf_tpart_v(its:ite,kts:kte,jts:jte))

   !$acc parallel loop gang vector collapse(3) private(W0)
  DO J = jts,jte
      DO K=kts,kte
         DO I= its,ite
!            SCR1=-5.0E-4*G*rho(I,K,J)*(w(I,K,J)+w(I,K+1,J))
!            TV=T(I,K,J)*(1.+EP1*QV(I,K,J))
!            RHOE=Pcps(I,K,J)/(R*TV)
!            W0=-101.9368*SCR1/RHOE
            W0=0.5*(w(I,K,J)+w(I,K+1,J))

!           Old:            
!
!            W0AVG(I,K,J)=(W0AVG(I,K,J)*(TST-1.)+W0)/TST            
!
!           New, to support adaptive time step:
!
            W0AVG(I,K,J) = ( W0AVG(I,K,J) * W0AVGfctr + W0 * W0fctr ) / W0den
         ENDDO
      ENDDO
   ENDDO
   lastdt = dt

! New trigger function
     IF (trigger.eq.2) THEN         
!
! calculate 9-point average of moisture advection and temperature using halo (Horizontal)
!
     aveh_t=-999   ! horizontal 9-point ave
     aveh_q=-999
     avev_t=0   ! vertical 3-level ave
     avev_q=0
     avev_qmax=0
     avev_qmin=0
     aveh_qmax=0
     aveh_qmin=0
     kf_tpart_h=0
     kf_tpart_v=0
     coef_h=0
     coef_v=0
     ibegh=max(its-1, ids+1)   ! start from 2
     jbegh=max(jts-1, jds+1)
     iendh=min(ite+1, ide-2)   ! end at ide-2
     jendh=min(jte+1, jde-2)
        DO J = jbegh,jendh
        DO K = kts,kte
        DO I = ibegh,iendh
          aveh_t(i,k,j)=(T(i-1,k,j-1)+T(i-1,k,j)  +T(i-1,k,j+1)+ &
                         T(i,k,j-1)   +T(i,k,j)   +T(i,k,j+1)+         &
                         T(i+1,k,j-1) +T(i+1,k,j) +T(i+1,k,j+1))/9.
          aveh_q(i,k,j)=(rqvften(i-1,k,j-1)+rqvften(i-1,k,j)  +rqvften(i-1,k,j+1)+ &
                         rqvften(i,k,j-1)   +rqvften(i,k,j)   +rqvften(i,k,j+1)+         &
                         rqvften(i+1,k,j-1) +rqvften(i+1,k,j) +rqvften(i+1,k,j+1))/9.
        ENDDO
        ENDDO
        ENDDO
! boundary value ( all processors will do the following? Or just those processsors handling sub-area including boundary)
        DO K = kts,kte
           DO J = jts-1,jte+1
            DO I = its-1,ite+1

            if(i.eq.ids) then
            aveh_t(i,k,j)=aveh_t(i+1,k,j)
            aveh_q(i,k,j)=aveh_q(i+1,k,j)
            elseif(i.eq.ide-1) then
            aveh_t(i,k,j)=aveh_t(i-1,k,j)
            aveh_q(i,k,j)=aveh_q(i-1,k,j)
            endif

            if(j.eq.jds) then
             aveh_t(i,k,j)=aveh_t(i,k,j+1)
             aveh_q(i,k,j)=aveh_q(i,k,j+1)
            elseif(j.eq.jde-1) then
            aveh_t(i,k,j)=aveh_t(i,k,j-1)
            aveh_q(i,k,j)=aveh_q(i,k,j-1)
            endif

            if(j.eq.jds.and.i.eq.ids) then
            aveh_q(i,k,j)=aveh_q(i+1,k,j+1) 
            aveh_t(i,k,j)=aveh_t(i+1,k,j+1) 
            endif

            if(j.eq.jde-1.and.i.eq.ids) then
            aveh_q(i,k,j)=aveh_q(i+1,k,j-1) 
            aveh_t(i,k,j)=aveh_t(i+1,k,j-1) 
            endif

            if(j.eq.jde-1.and.i.eq.ide-1) then
            aveh_q(i,k,j)=aveh_q(i-1,k,j-1) 
            aveh_t(i,k,j)=aveh_t(i-1,k,j-1) 
            endif

            if(j.eq.jds.and.i.eq.ide-1) then
            aveh_q(i,k,j)=aveh_q(i-1,k,j+1) 
            aveh_t(i,k,j)=aveh_t(i-1,k,j+1) 
            endif

            ENDDO
           ENDDO
        ENDDO
! search for max/min moisture advection in 9-point range, calculate horizontal T-perturbation (tpart_h)
     istart=max(its, ids+1)   ! start from 2
     jstart=max(jts, jds+1)
     iend=min(ite, ide-2)   ! end at ide-2
     jend=min(jte, jde-2)
        DO K = kts,kte
        DO J = jstart,jend
        DO I = istart,iend
           aveh_qmax(i,k,j)=aveh_q(i,k,j)
           aveh_qmin(i,k,j)=aveh_q(i,k,j)
          DO ii=-1, 1
           DO jj=-1,1
             if(aveh_q(i+II,k,j+JJ).gt.aveh_qmax(i,k,j)) aveh_qmax(i,k,j)=aveh_q(i+II,k,j+JJ)
             if(aveh_q(i+II,k,j+JJ).lt.aveh_qmin(i,k,j)) aveh_qmin(i,k,j)=aveh_q(i+II,k,j+JJ)
           ENDDO
          ENDDO 
          if(aveh_qmax(i,k,j).gt.aveh_qmin(i,k,j))then
          coef_h(i,k,j)=(aveh_q(i,k,j)-aveh_qmin(i,k,j))/(aveh_qmax(i,k,j)-aveh_qmin(i,k,j))
          else
          coef_h(i,k,j)=0.
          endif
          coef_h(i,k,j)=amin1(coef_h(i,k,j),1.0)
          coef_h(i,k,j)=amax1(coef_h(i,k,j),0.0)
          kf_tpart_h(i,k,j)=coef_h(i,k,j)*(T(i,k,j)-aveh_t(i,k,j))
        ENDDO
        ENDDO
        ENDDO
    89 continue 
! vertical 3-layer calculation
        DO J = jts, jte
        DO I = its, ite
          z0(1) = 0.5 * dz8w(i,1,j)
          DO K = 2, kte
            Z0(K) = Z0(K-1) + .5 * (DZ8W(i,K,j) + DZ8W(i,K-1,j))
          ENDDO
        DO K = kts+1,kte-1
	  ttop = t(i,k,j) + ((t(i,k,j) - t(i,k+1,j)) / (z0(k) - z0(k+1))) * (z0(k)-z0(k-1))
          avev_t(i,k,j)=(T(i,k-1,j) + T(i,k,j) + ttop)/3.
!         avev_t(i,k,j)=(T(i,k-1,j)+T(i,k,j) + T(i,k+1,j))/3.
          avev_q(i,k,j)=(rqvften(i,k-1,j)+rqvften(i,k,j) + rqvften(i,k+1,j))/3.
        ENDDO
          avev_t(i,kts,j)=avev_t(i,kts+1,j)   ! lowest level value, is it the same as avev_t(i,kds,j)=avev_t(i,kds+1,j)?
          avev_q(i,kts,j)=avev_q(i,kts+1,j)   
          avev_t(i,kte,j)=avev_t(i,kte-1,j)   ! highest level value
          avev_q(i,kte,j)=avev_q(i,kte-1,j)   
        ENDDO
        ENDDO
! max /min value
        DO J = jts, jte
        DO I = its, ite
        DO K = kts+1,kte-1
          avev_qmax(i,k,j)=avev_q(i,k,j)
          avev_qmin(i,k,j)=avev_q(i,k,j)
         DO kk=-1,1
         if(avev_q(i,k+kk,j).gt.avev_qmax(i,k,j)) avev_qmax(i,k,j)=avev_q(i,k+kk,j) 
         if(avev_q(i,k+kk,j).lt.avev_qmin(i,k,j)) avev_qmin(i,k,j)=avev_q(i,k+kk,j) 
         ENDDO
         if(avev_qmax(i,k,j).gt.avev_qmin(i,k,j)) then
         coef_v(i,k,j)=(avev_q(i,k,j)-avev_qmin(i,k,j))/(avev_qmax(i,k,j)-avev_qmin(i,k,j))
         else
         coef_v(i,k,j)=0
         endif
         kf_tpart_v(i,k,j)=coef_v(i,k,j)*(T(i,k,j)-avev_t(i,k,j))
        ENDDO
         kf_tpart_v(i,kts,j)= kf_tpart_v(i,kts+1,j)    ! lowest level
         kf_tpart_v(i,kte,j)= kf_tpart_v(i,kte-1,j)    ! highest level
        ENDDO
        ENDDO
     ENDIF       ! endif (trigger.eq.2)          
!

     kferr = 0
     !$acc parallel loop gang vector collapse(2) private(islot, ishall, ierr_col, k) reduction(max:kferr)
     DO J = jts,jte
       DO I=its,ite
         islot = (J-jts)*(ite-its+1) + (I-its) + 1
         CU_ACT_FLAG(i,j) = .true.
          

         IF ( NCA(I,J) .ge. 0.5*DT ) then
            CU_ACT_FLAG(i,j) = .false.
         ELSE

            DO k=kts,kte
               kw_dqdt(islot,k)=0.
               kw_dqidt(islot,k)=0.
               kw_dqcdt(islot,k)=0.
               kw_dqrdt(islot,k)=0.
               kw_dqsdt(islot,k)=0.
               kw_dtdt(islot,k)=0.
!ckay
               cldfra_dp_KF(I,k,J)=0.
               cldfra_sh_KF(I,k,J)=0.
               qc_KF(I,k,J)=0.
               qi_KF(I,k,J)=0.
            ENDDO
!kf_edrates
            IF (KF_EDRATES == 1) THEN
               DO k=kts,kte
                  UDR_KF(I,k,J)=0.
                  DDR_KF(I,k,J)=0.
                  UER_KF(I,k,J)=0.
                  DER_KF(I,k,J)=0.
               ENDDO
               TIMEC_KF(I,J)=0.
            ENDIF
            RAINCV(I,J)=0.
            CUTOP(I,J)=KTS
            CUBOT(I,J)=KTE+1
            PRATEC(I,J)=0.
!
! assign vars from 3D to 1D

            DO K=kts,kte
               kw_u0(islot,K) =U(I,K,J)
               kw_v0(islot,K) =V(I,K,J)
               kw_t0(islot,K) =T(I,K,J)
               kw_rhoe(islot,K) =rho(I,K,J)
               kw_qv0(islot,K)=QV(I,K,J)
               kw_p0(islot,K) =Pcps(I,K,J)
               kw_w0avg1d(islot,K) =W0AVG(I,K,J)
               kw_dzq(islot,k)=dz8w(I,K,J)
               IF (trigger.eq.2) THEN
                  kw_tpart_h0(islot,K) =kf_tpart_h(I,K,J)
                  kw_tpart_v0(islot,K) =kf_tpart_v(I,K,J)
               ELSE
                  kw_tpart_h0(islot,K) = 0.
                  kw_tpart_v0(islot,K) = 0.
               ENDIF
            ENDDO
            ierr_col = 0
            CALL KF_eta_PARA(I, J, islot,                  &
                 trigger,                           &
                 DT,DX,DXSQ,                  &
                 XLV0,XLV1,XLS0,XLS1,CP,R,G,        &
                 EP2,SVP1,SVP2,SVP3,SVPT0,          &
                 RAINCV,PRATEC,NCA,                 &
                 flag_QI,flag_QS,warm_rain,         &
                 CUTOP,CUBOT,ishall,CUDT,           & !BSINGH -  Added ishall as arg for WRFCuP
                 ids,ide, jds,jde, kds,kde,         &
                 ims,ime, jms,jme, kms,kme,         &
                 its,ite, jts,jte, kts,kte,         &
!ckay
                 cldfra_dp_KF,cldfra_sh_KF,         &
                 qc_KF,qi_KF,                       &
!kf_edrates
                 UDR_KF,DDR_KF,                     &
                 UER_KF,DER_KF,                     &
                 TIMEC_KF,KF_EDRATES,ierr_col                )
            kferr = MAX(kferr, ierr_col)
            if(l_shall)shall(i,j) = ishall !,BSINGH -  For WRFCuP scheme


            IF(l_thqv) THEN
              DO K=kts,kte
                 RTHCUTEN(I,K,J)=kw_dtdt(islot,K)/pi(I,K,J)
                 RQVCUTEN(I,K,J)=kw_dqdt(islot,K)
              ENDDO
            ENDIF

            IF(l_qrqc) THEN
              IF( flag_qr )THEN
                DO K=kts,kte
                   RQRCUTEN(I,K,J)=kw_dqrdt(islot,K)
                   RQCCUTEN(I,K,J)=kw_dqcdt(islot,K)
                ENDDO
              ELSE
! This is the case for Eta microphysics without 3d rain field
                DO K=kts,kte
                   RQRCUTEN(I,K,J)=0.
                   RQCCUTEN(I,K,J)=kw_dqrdt(islot,K)+kw_dqcdt(islot,K)
                ENDDO
              ENDIF
            ENDIF

!......     QSTEN STORES GRAUPEL TENDENCY IF IT EXISTS, OTHERISE SNOW (V2)


            IF(l_qi) THEN
              IF ( flag_qi ) THEN
                DO K=kts,kte
                   RQICUTEN(I,K,J)=kw_dqidt(islot,K)
                ENDDO
              ENDIF
            ENDIF

            IF(l_qs) THEN
              IF ( flag_qs ) THEN
                DO K=kts,kte
                   RQSCUTEN(I,K,J)=kw_dqsdt(islot,K)
                ENDDO
              ENDIF
            ENDIF
!
         ENDIF 
       ENDDO     ! i-loop
     ENDDO       ! j-loop
     IF (kferr == 1) CALL wrf_error_fatal('QG, QG(NK).LT.0')
     IF (kferr == 2) CALL wrf_error_fatal('KAIN-FRITSCH, istop=1, diags')
     IF (kferr == 3) CALL wrf_error_fatal('KAIN-FRITSCH, THIS MICROPHYSICS CHOICE IS NOT ALLOWED')
!
   END SUBROUTINE KF_eta_CPS
! ****************************************************************************
!-----------------------------------------------------------
   SUBROUTINE KF_eta_PARA (I, J, islot,                           &
                      trigger,                             &
                      DT,DX,DXSQ,                     &
                      XLV0,XLV1,XLS0,XLS1,CP,R,G,          &
                      EP2,SVP1,SVP2,SVP3,SVPT0,            &
                      RAINCV,PRATEC,NCA,                   &
                      F_QI,F_QS,warm_rain,                 &
                      CUTOP,CUBOT,ishall,CUDT,             & !BSINGH - For WRFCuP scheme
                      ids,ide, jds,jde, kds,kde,           &
                      ims,ime, jms,jme, kms,kme,           &
                      its,ite, jts,jte, kts,kte,           &
!ckay
                      cldfra_dp_KF,cldfra_sh_KF,           &
                      qc_KF,qi_KF,                         &
!kf_edrates
                      UDR_KF,DDR_KF,                       &
                      UER_KF,DER_KF,                       &
                      TIMEC_KF,KF_EDRATES,kferr                  )
   !$acc routine seq
!-----------------------------------------------------------
!***** The KF scheme that is currently used in experimental runs of EMCs 
!***** Eta model....jsk 8/00
!
      IMPLICIT NONE
!-----------------------------------------------------------
      INTEGER, INTENT(IN   ) :: ids,ide, jds,jde, kds,kde, &
                                ims,ime, jms,jme, kms,kme, &
                                its,ite, jts,jte, kts,kte, &
                                I,J
          ! ,P_QI,P_QS,P_FIRST_SCALAR
      INTEGER, INTENT(IN   ) ::  trigger
      INTEGER, INTENT(IN) :: islot
      INTEGER, INTENT(OUT) :: kferr

      LOGICAL, INTENT(IN   ) :: F_QI, F_QS

      LOGICAL, INTENT(IN   ) :: warm_rain
!
!
      REAL,  INTENT(IN   ) :: DT,DX,DXSQ
!

      REAL,  INTENT(IN   ) :: XLV0,XLV1,XLS0,XLS1,CP,R,G
      REAL,  INTENT(IN   ) :: EP2,SVP1,SVP2,SVP3,SVPT0

!
      INTEGER, INTENT(INOUT) :: ISHALL

      REAL,    DIMENSION( ims:ime , jms:jme ),             &
            INTENT(INOUT) ::                          NCA

!ckay
      REAL, DIMENSION( ims:ime , kms:kme , jms:jme ),      &
            INTENT(INOUT) ::                 cldfra_dp_KF, &
                                             cldfra_sh_KF, &
                                                    qc_KF, &
                                                    qi_KF
!kf_edrates
      REAL, DIMENSION( ims:ime , kms:kme , jms:jme ),      &
            INTENT(INOUT) ::       UDR_KF,       &
                                             DDR_KF,       &
                                             UER_KF,       &
                                             DER_KF

      REAL, DIMENSION( ims:ime , jms:jme ),                &
            INTENT(INOUT) ::     TIMEC_KF

      INTEGER, INTENT(IN) ::         KF_EDRATES

      REAL, DIMENSION( ims:ime , jms:jme ),                &
            INTENT(INOUT) ::                       RAINCV

      REAL, DIMENSION( ims:ime , jms:jme ),                &
            INTENT(INOUT) ::                       PRATEC

      REAL, DIMENSION( ims:ime , jms:jme ),                &
            INTENT(OUT) ::                          CUBOT, &
                                                    CUTOP
      REAL,  INTENT(IN   ) :: CUDT
!
!...DEFINE LOCAL VARIABLES...
!





! LOCAL VARS

      REAL    :: GDRY,ROCP,ALIQ,BLIQ,                      &
                 CLIQ,DLIQ
      REAL    :: FBFRC,P300,DPTHMX,THMIX,QMIX,ZMIX,PMIX,   &
                 ROCPQ,TMIX,EMIX,TLOG,TDPT,TLCL,TVLCL,     &
                 CPORQ,PLCL,ES,DLP,TENV,QENV,TVEN,TVBAR,   &
                 ZLCL,WKL,WABS,TRPPT,WSIGNE,DTLCL,GDT,WLCL,&
                 TVAVG,QESE,WTW,RHOLCL,AU0,VMFLCL,UPOLD,   &
                 UPNEW,ABE,WKLCL,TTEMP,FRC1,   &
                 QNEWIC,RL,R1,QNWFRZ,EFFQ,BE,BOTERM,ENTERM,&
                 DZZ,UDLBE,REI,EE2,UD2,TTMP,F1,F2,         &
                 THTTMP,QTMP,TMPLIQ,TMPICE,TU95,TU10,EE1,  &
                 UD1,DPTT,QNEWLQ,DUMFDP,EE,TSAT,           &
                 THTA,VCONV,TIMEC,SHSIGN,VWS,PEF, &
                 CBH,RCBH,PEFCBH,PEFF,PEFF2,TDER,THTMIN,   &
                 DTMLTD,QS,TADVEC,DPDD,FRC,DPT,RDD,A1,     &
                 DSSDT,DTMP,T1RH,QSRH,PPTFLX,CPR,CNDTNF,   &
                 UPDINC,AINCM2,DEVDMF,PPR,RCED,DPPTDF,     &
                 DMFLFS,DMFLFS2,RCED2,DDINC,AINCMX,AINCM1, &
                 AINC,TDER2,PPTFL2,FABE,STAB,DTT,DTT1,     &
                 DTIME,TMA,TMB,TMM,BCOEFF,ACOEFF,QVDIFF,   &
                 TOPOMG,CPM,DQ,ABEG,DABE,DFDA,FRC2,DR,     &
                 UDFRC,TUC,QGS,RH0,RHG,QINIT,QFNL,ERR2,    &
                 RELERR,RLC,RLS,RNC,FABEOLD,AINCOLD,UEFRC, &
                 DDFRC,TDC,DEFRC,RHBAR,DMFFRC,DPMIN,DILBE
   REAL    ::    ASTRT,TP,VALUE,AINTRP,TKEMAX,QFRZ,&
                 QSS,PPTMLT,DTMELT,RHH,EVAC,BINC
!
      INTEGER :: INDLU,NU,NUCHM,NNN,KLFS
   REAL    :: CHMIN,PM15,CHMAX,DTRH,RAD,DPPP
   REAL    :: TVDIFF,DTTOT,ABSOMG,ABSOMGTC,FRDP
!ckay
   REAL    :: xcldfra,UMF_new

      INTEGER :: KX,K,KL
!
      INTEGER :: NCHECK

      INTEGER :: ISTOP,ML,L5,KMIX,LOW,                     &
                 LC,MXLAYR,LLFC,NLAYRS,NK,                 &
                 KPBL,KLCL,LCL,LET,IFLAG,                  &
                 NK1,LTOP,NJ,LTOP1,                        &
                 LTOPM1,LVF,KSTART,KMIN,LFS,               &
                 ND,NIC,LDB,LDT,ND1,NDK,                   &
                 NM,LMAX,NCOUNT,NOITR,                     &
                 NSTEP,NTC,NCHM,NSHALL
      LOGICAL :: IPRNT
      REAL :: u00,qslcl,rhlcl,dqssdt    !jfb
!
      REAL, PARAMETER :: P00=1.E5, T00=273.16
      REAL, PARAMETER :: RLF=3.339E5
      REAL, PARAMETER :: RHIC=1., RHBC=0.90
      REAL, PARAMETER :: PIE=3.141592654, TTFRZ=268.16, TBFRZ=248.16, C5=1.0723E-3
      REAL, PARAMETER :: RATE=0.03   ! wrf default
!      DATA RATE/0.01/  ! value used in NRCM
!      DATA RATE/0.001/  ! effectively turn off autoconversion
!-----------------------------------------------------------
      kferr = 0
      IPRNT=.FALSE.
      GDRY=-G/CP
      ROCP=R/CP
      NSHALL = 0
      KL=kte
      KX=kte
!
!     ALIQ = 613.3
!     BLIQ = 17.502
!     CLIQ = 4780.8
!     DLIQ = 32.19
      ALIQ = SVP1*1000.
      BLIQ = SVP2
      CLIQ = SVP2*SVPT0
      DLIQ = SVP3
!
!
!****************************************************************************
!                                                      ! PPT FB MODS
!...OPTION TO FEED CONVECTIVELY GENERATED RAINWATER    ! PPT FB MODS
!...INTO GRID-RESOLVED RAINWATER (OR SNOW/GRAUPEL)     ! PPT FB MODS
!...FIELD.  "FBFRC" IS THE FRACTION OF AVAILABLE       ! PPT FB MODS
!...PRECIPITATION TO BE FED BACK (0.0 - 1.0)...        ! PPT FB MODS
      FBFRC=0.0                                        ! PPT FB MODS
!...mods to allow shallow convection...
      NCHM = 0
      ISHALL = 0
      DPMIN = 5.E3
!...
      P300=kw_p0(islot,1)-30000.
!
!...PRESSURE PERTURBATION TERM IS ONLY DEFINED AT MID-POINT OF
!...VERTICAL LAYERS...SINCE TOTAL PRESSURE IS NEEDED AT THE TOP AND
!...BOTTOM OF LAYERS BELOW, DO AN INTERPOLATION...
!
!...INPUT A VERTICAL SOUNDING ... NOTE THAT MODEL LAYERS ARE NUMBERED
!...FROM BOTTOM-UP IN THE KF SCHEME...
!
      ML=0 
!SUE  tmprpsb=1./PSB(I,J)
!SUE  CELL=PTOP*tmprpsb
!
      DO K=1,KX
!
!  Saturation vapor pressure (ES) is calculated following Buck (1981)
!...IF Q0 IS ABOVE SATURATION VALUE, REDUCE IT TO SATURATION LEVEL...
!
         ES=ALIQ*EXP((BLIQ*kw_t0(islot,K)-CLIQ)/(kw_t0(islot,K)-DLIQ))
         kw_qes(islot,K)=0.622*ES/(kw_p0(islot,K)-ES)
         kw_q0(islot,K)=AMIN1(kw_qes(islot,K),kw_qv0(islot,K))
         kw_q0(islot,K)=AMAX1(0.000001,kw_q0(islot,K))
         kw_ql0(islot,K)=0.
         kw_qi0(islot,K)=0.
         kw_qr0(islot,K)=0.
         kw_qs0(islot,K)=0.
         kw_rh(islot,K) = kw_q0(islot,K)/kw_qes(islot,K)
         kw_dilfrc(islot,K) = 1.
         kw_tv0(islot,K)=kw_t0(islot,K)*(1.+0.608*kw_q0(islot,K))
!        RHOE(K)=P0(K)/(R*TV0(K))
!   DP IS THE PRESSURE INTERVAL BETWEEN FULL SIGMA LEVELS...
         kw_dp(islot,K)=kw_rhoe(islot,k)*g*kw_dzq(islot,k)
! IF Turbulent Kinetic Energy (TKE) is available from turbulent mixing scheme
! use it for shallow convection...For now, assume it is not available....
!         TKE(K) = Q2(I,J,NK)
         kw_tke(islot,K) = 0.
         kw_cldhgt(islot,K) = 0.
!        IF(P0(K).GE.500E2)L5=K
         IF(kw_p0(islot,K).GE.0.5*kw_p0(islot,1))L5=K
         IF(kw_p0(islot,K).GE.P300)LLFC=K
      ENDDO
!
!...DZQ IS DZ BETWEEN SIGMA SURFACES, DZA IS DZ BETWEEN MODEL HALF LEVEL
        kw_z0(islot,1)=.5*kw_dzq(islot,1)
!cdir novector
        DO K=2,KL
          kw_z0(islot,K)=kw_z0(islot,K-1)+.5*(kw_dzq(islot,K)+kw_dzq(islot,K-1))
          kw_dza(islot,K-1)=kw_z0(islot,K)-kw_z0(islot,K-1)
        ENDDO   
        kw_dza(islot,KL)=0.
!
!
!  To save time, specify a pressure interval to move up in sequential
!  check of different ~50 mb deep groups of adjacent model layers in
!  the process of identifying updraft source layer (USL).  Note that 
!  this search is terminated as soon as a buoyant parcel is found and 
!  this parcel can produce a cloud greater than specifed minimum depth
!  (CHMIN)...For now, set interval at 15 mb...
!
       NCHECK = 1
       kw_kcheck(islot,NCHECK)=1
       PM15 = kw_p0(islot,1)-15.E2
       DO K=2,LLFC
         IF(kw_p0(islot,K).LT.PM15)THEN
           NCHECK = NCHECK+1
           kw_kcheck(islot,NCHECK) = K
           PM15 = PM15-15.E2
         ENDIF
       ENDDO
!
       NU=0
       NUCHM=0
usl:   DO
           NU = NU+1
           IF(NU.GT.NCHECK)THEN 
             IF(ISHALL.EQ.1)THEN
               CHMAX = 0.
               NCHM = 0
               DO NK = 1,NCHECK
                 NNN=kw_kcheck(islot,NK)
                 IF(kw_cldhgt(islot,NNN).GT.CHMAX)THEN
                   NCHM = NNN
                   NUCHM = NK
                   CHMAX = kw_cldhgt(islot,NNN)
                 ENDIF
               ENDDO
               NU = NUCHM-1
               FBFRC=1.
               CYCLE usl
             ELSE
                !BSINGH - For WRFCuP scheme
                ! wig, 29-Aug-2006: I think this is where no convecion occurs. So, force
                ! ishall to a flag value to indicate this for accounting purposes.
                ishall = 2
                !BSINGH -ENDS                
               RETURN
             ENDIF
           ENDIF      
           KMIX = kw_kcheck(islot,NU)
           LOW=KMIX
!...
           LC = LOW
!
!...ASSUME THAT IN ORDER TO SUPPORT A DEEP UPDRAFT YOU NEED A LAYER OF
!...UNSTABLE AIR AT LEAST 50 mb DEEP...TO APPROXIMATE THIS, ISOLATE A
!...GROUP OF ADJACENT INDIVIDUAL MODEL LAYERS, WITH THE BASE AT LEVEL
!...LC, SUCH THAT THE COMBINED DEPTH OF THESE LAYERS IS AT LEAST 50 mb..
!   
           NLAYRS=0
           DPTHMX=0.
           NK=LC-1
           IF ( NK+1 .LT. KTS ) THEN
             CONTINUE
           ELSE
             DO 
               NK=NK+1   
               IF ( NK .GT. KTE ) THEN
                 EXIT
               ENDIF
               DPTHMX=DPTHMX+kw_dp(islot,NK)
               NLAYRS=NLAYRS+1
               IF(DPTHMX.GT.DPMIN)THEN
                 EXIT 
               ENDIF
             END DO    
           ENDIF
           IF(DPTHMX.LT.DPMIN)THEN 
              !BSINGH - For WRFCuP scheme
              ! wig, 29-Aug-2006: Indicate no convection occurred in ishall.
              ishall = 2
              !BSINGH -ENDS
             RETURN
           ENDIF
           KPBL=LC+NLAYRS-1   
!
!...********************************************************
!...for computational simplicity without much loss in accuracy,
!...mix temperature instead of theta for evaluating convective
!...initiation (triggering) potential...
!          THMIX=0.
           TMIX=0.
           QMIX=0.
           ZMIX=0.
           PMIX=0.
!
!...FIND THE THERMODYNAMIC CHARACTERISTICS OF THE LAYER BY
!...MASS-WEIGHTING THE CHARACTERISTICS OF THE INDIVIDUAL MODEL
!...LAYERS...
!
!cdir novector
           DO NK=LC,KPBL
             TMIX=TMIX+kw_dp(islot,NK)*kw_t0(islot,NK)
             QMIX=QMIX+kw_dp(islot,NK)*kw_q0(islot,NK)
             ZMIX=ZMIX+kw_dp(islot,NK)*kw_z0(islot,NK)
             PMIX=PMIX+kw_dp(islot,NK)*kw_p0(islot,NK)
           ENDDO   
!         THMIX=THMIX/DPTHMX
          TMIX=TMIX/DPTHMX
          QMIX=QMIX/DPTHMX
          ZMIX=ZMIX/DPTHMX
          PMIX=PMIX/DPTHMX
          EMIX=QMIX*PMIX/(0.622+QMIX)
!
!...FIND THE TEMPERATURE OF THE MIXTURE AT ITS LCL...
!
!        TLOG=ALOG(EMIX/ALIQ)
! ...calculate dewpoint using lookup table...
!
          astrt=1.e-3
          ainc=0.075
          a1=emix/aliq
          tp=(a1-astrt)/ainc
          indlu=int(tp)+1
          value=(indlu-1)*ainc+astrt
          aintrp=(a1-value)/ainc
          tlog=aintrp*alu(indlu+1)+(1-aintrp)*alu(indlu)
          TDPT=(CLIQ-DLIQ*TLOG)/(BLIQ-TLOG)
          TLCL=TDPT-(.212+1.571E-3*(TDPT-T00)-4.36E-4*(TMIX-T00))*(TMIX-TDPT)
          TLCL=AMIN1(TLCL,TMIX)
          TVLCL=TLCL*(1.+0.608*QMIX)
          ZLCL = ZMIX+(TLCL-TMIX)/GDRY
     !     NK = LC-1
     !     DO 
     !       NK = NK+1
     !       KLCL=NK
     !       IF(ZLCL.LE.Z0(NK) .or. NK.GT.KL)THEN
     !         EXIT
     !       ENDIF 
     !     ENDDO   
     !     IF(NK.GT.KL)THEN
     !       RETURN  
     !     ENDIF

       DO NK = LC, KL
         KLCL = NK
         IF ( ZLCL.LE.kw_z0(islot,NK) )  EXIT
     END DO
     IF ( ZLCL.GT.kw_z0(islot,KL) ) then
        !BSINGH - For WRFCuP scheme 
        !BSINGH - Improvised based on the following reason
        !Before every "RETURN" statement assign ishall=2
        ! wig, 29-Aug-2006: Indicate no convection occurred in ishall.
        ishall = 2
        !BSINGH -ENDS
        RETURN
     endif

          K=KLCL-1
! calculate DLP using Z instead of log(P)
          DLP=(ZLCL-kw_z0(islot,K))/(kw_z0(islot,KLCL)-kw_z0(islot,K))
!     
!...ESTIMATE ENVIRONMENTAL TEMPERATURE AND MIXING RATIO AT THE LCL...
!     
          TENV=kw_t0(islot,K)+(kw_t0(islot,KLCL)-kw_t0(islot,K))*DLP
          QENV=kw_q0(islot,K)+(kw_q0(islot,KLCL)-kw_q0(islot,K))*DLP
          TVEN=TENV*(1.+0.608*QENV)
!     
!...CHECK TO SEE IF CLOUD IS BUOYANT USING FRITSCH-CHAPPELL TRIGGER
!...FUNCTION DESCRIBED IN KAIN AND FRITSCH (1992)...W0 IS AN
!...APROXIMATE VALUE FOR THE RUNNING-MEAN GRID-SCALE VERTICAL
!...VELOCITY, WHICH GIVES SMOOTHER FIELDS OF CONVECTIVE INITIATION
!...THAN THE INSTANTANEOUS VALUE...FORMULA RELATING TEMPERATURE
!...PERTURBATION TO VERTICAL VELOCITY HAS BEEN USED WITH THE MOST
!...SUCCESS AT GRID LENGTHS NEAR 25 km.  FOR DIFFERENT GRID-LENGTHS,
!...ADJUST VERTICAL VELOCITY TO EQUIVALENT VALUE FOR 25 KM GRID
!...LENGTH, ASSUMING LINEAR DEPENDENCE OF W ON GRID LENGTH...
!     
          IF(ZLCL.LT.2.E3)THEN        ! Kain (2004) Eq. 2
            WKLCL=0.02*ZLCL/2.E3
          ELSE
            WKLCL=0.02                ! units of m/s
          ENDIF
          WKL=(kw_w0avg1d(islot,K)+(kw_w0avg1d(islot,KLCL)-kw_w0avg1d(islot,K))*DLP)*DX/25.E3-WKLCL
          IF(WKL.LT.0.0001)THEN
            DTLCL=0.
          ELSE 
            DTLCL=4.64*WKL**0.33      ! Kain (2004) Eq. 1
          ENDIF

! New trigger function
           IF(trigger.eq.2) then
              DTLCL=amax1(kw_tpart_h0(islot,KLCL)+kw_tpart_v0(islot,KLCL),0.0)
           ENDIF
! end for trigger function
!
        dtrh = 0.
	if (trigger  .eq. 3) then
!...for ETA model, give parcel an extra temperature perturbation based
!...the threshold RH for condensation (U00)...
! as described in Narita and Ohmori (2007, 12th Mesoscale Conf.
!
!...for now, just assume U00=0.75...
!...!!!!!! for MM5, SET DTRH = 0. !!!!!!!!
          U00 = 0.75
          IF(U00.lt.1.)THEN
            QSLCL=kw_qes(islot,K)+(kw_qes(islot,KLCL)-kw_qes(islot,K))*DLP
            RHLCL = QENV/QSLCL
            DQSSDT = QMIX*(CLIQ-BLIQ*DLIQ)/((TLCL-DLIQ)*(TLCL-DLIQ))
            IF(RHLCL.ge.0.75 .and. RHLCL.le.0.95)then
              DTRH = 0.25*(RHLCL-0.75)*QMIX/DQSSDT
            ELSEIF(RHLCL.GT.0.95)THEN
              DTRH = (1./RHLCL-1.)*QMIX/DQSSDT
            ELSE
               DTRH = 0.
            ENDIF
          ENDIF   
        endif   ! trigger 3
!         IF(ISHALL.EQ.1)IPRNT=.TRUE.
!         IPRNT=.TRUE.
!         IF(TLCL+DTLCL.GT.TENV)GOTO 45
 
trigger2:  IF(TLCL+DTLCL+DTRH.LT.TENV)THEN   
!
! Parcel not buoyant, CYCLE back to start of trigger and evaluate next potential USL...
!
            CYCLE usl
!
          ELSE                            ! Parcel is buoyant, determine updraft
!     
!...CONVECTIVE TRIGGERING CRITERIA HAS BEEN SATISFIED...COMPUTE
!...EQUIVALENT POTENTIAL TEMPERATURE
!...(THETEU) AND VERTICAL VELOCITY OF THE RISING PARCEL AT THE LCL...
!     
            CALL ENVIRTHT(PMIX,TMIX,QMIX,kw_theteu(islot,K),ALIQ,BLIQ,CLIQ,DLIQ)
!
!...modify calculation of initial parcel vertical velocity...jsk 11/26/97
!
            DTTOT = DTLCL+DTRH
            IF(DTTOT.GT.1.E-4)THEN
              GDT=2.*G*DTTOT*500./TVEN     ! Kain (2004) Eq. 3  (sort of)
              WLCL=1.+0.5*SQRT(GDT)
              WLCL = AMIN1(WLCL,3.)
            ELSE
              WLCL=1.
            ENDIF
            PLCL=kw_p0(islot,K)+(kw_p0(islot,KLCL)-kw_p0(islot,K))*DLP
            WTW=WLCL*WLCL
!
            TVLCL=TLCL*(1.+0.608*QMIX)
            RHOLCL=PLCL/(R*TVLCL)
!        
            LCL=KLCL
            LET=LCL
! make RAD a function of background vertical velocity...    (Kain (2004) Eq. 6)
            IF(WKL.LT.0.)THEN
              RAD = 1000.
            ELSEIF(WKL.GT.0.1)THEN
              RAD = 2000.
            ELSE
              RAD = 1000.+1000*WKL/0.1
            ENDIF
!     
!*******************************************************************
!                                                                  *
!                 COMPUTE UPDRAFT PROPERTIES                       *
!                                                                  *
!*******************************************************************
!     
!     
!...
!...ESTIMATE INITIAL UPDRAFT MASS FLUX (UMF(K))...
!     
            kw_wu(islot,K)=WLCL
            AU0=0.01*DXSQ
            kw_umf(islot,K)=RHOLCL*AU0
            VMFLCL=kw_umf(islot,K)
            UPOLD=VMFLCL
            UPNEW=UPOLD
!     
!...RATIO2 IS THE DEGREE OF GLACIATION IN THE CLOUD (0 TO 1),
!...UER IS THE ENVIR ENTRAINMENT RATE, ABE IS AVAILABLE
!...BUOYANT ENERGY, TRPPT IS THE TOTAL RATE OF PRECIPITATION
!...PRODUCTION...
!     
            kw_ratio2(islot,K)=0.
            kw_uer(islot,K)=0.
            ABE=0.
            TRPPT=0.
            kw_tu(islot,K)=TLCL
            kw_tvu(islot,K)=TVLCL
            kw_qu(islot,K)=QMIX
            kw_eqfrc(islot,K)=1.
            kw_qliq(islot,K)=0.
            kw_qice(islot,K)=0.
            kw_qlqout(islot,K)=0.
            kw_qicout(islot,K)=0.
            kw_detlq(islot,K)=0.
            kw_detic(islot,K)=0.
            kw_pptliq(islot,K)=0.
            kw_pptice(islot,K)=0.
            IFLAG=0
!     
!...TTEMP IS USED DURING CALCULATION OF THE LINEAR GLACIATION
!...PROCESS; IT IS INITIALLY SET TO THE TEMPERATURE AT WHICH
!...FREEZING IS SPECIFIED TO BEGIN.  WITHIN THE GLACIATION
!...INTERVAL, IT IS SET EQUAL TO THE UPDRAFT TEMP AT THE
!...PREVIOUS MODEL LEVEL...
!     
            TTEMP=TTFRZ
!     
!...ENTER THE LOOP FOR UPDRAFT CALCULATIONS...CALCULATE UPDRAFT TEMP,
!...MIXING RATIO, VERTICAL MASS FLUX, LATERAL DETRAINMENT OF MASS AND
!...MOISTURE, PRECIPITATION RATES AT EACH MODEL LEVEL...
!     
!    **1 variables indicate the bottom of a model layer
!    **2 variables indicate the top of a model layer
!     
            EE1=1.
            UD1=0.
            REI = 0.
            DILBE = 0.
updraft:    DO NK=K,KL-1
              NK1=NK+1
              kw_ratio2(islot,NK1)=kw_ratio2(islot,NK)
              FRC1=0.
              kw_tu(islot,NK1)=kw_t0(islot,NK1)
              kw_theteu(islot,NK1)=kw_theteu(islot,NK)
              kw_qu(islot,NK1)=kw_qu(islot,NK)
              kw_qliq(islot,NK1)=kw_qliq(islot,NK)
              kw_qice(islot,NK1)=kw_qice(islot,NK)
              call tpmix2(kw_p0(islot,nk1),kw_theteu(islot,nk1),kw_tu(islot,nk1),kw_qu(islot,nk1),kw_qliq(islot,nk1),        &
                     kw_qice(islot,nk1),qnewlq,qnewic,XLV1,XLV0)
!
!
!...CHECK TO SEE IF UPDRAFT TEMP IS ABOVE THE TEMPERATURE AT WHICH
!...GLACIATION IS ASSUMED TO INITIATE; IF IT IS, CALCULATE THE
!...FRACTION OF REMAINING LIQUID WATER TO FREEZE...TTFRZ IS THE
!...TEMP AT WHICH FREEZING BEGINS, TBFRZ THE TEMP BELOW WHICH ALL
!...LIQUID WATER IS FROZEN AT EACH LEVEL...
!
              IF(kw_tu(islot,NK1).LE.TTFRZ)THEN
                IF(kw_tu(islot,NK1).GT.TBFRZ)THEN
                  IF(TTEMP.GT.TTFRZ)TTEMP=TTFRZ
                  FRC1=(TTEMP-kw_tu(islot,NK1))/(TTEMP-TBFRZ)
                ELSE
                  FRC1=1.
                  IFLAG=1
                ENDIF
                TTEMP=kw_tu(islot,NK1)
!
!  DETERMINE THE EFFECTS OF LIQUID WATER FREEZING WHEN TEMPERATURE
!...IS BELOW TTFRZ...
!
                QFRZ = (kw_qliq(islot,NK1)+QNEWLQ)*FRC1
                QNEWIC=QNEWIC+QNEWLQ*FRC1
                QNEWLQ=QNEWLQ-QNEWLQ*FRC1
                kw_qice(islot,NK1) = kw_qice(islot,NK1)+kw_qliq(islot,NK1)*FRC1
                kw_qliq(islot,NK1) = kw_qliq(islot,NK1)-kw_qliq(islot,NK1)*FRC1
                CALL DTFRZNEW(kw_tu(islot,NK1),kw_p0(islot,NK1),kw_theteu(islot,NK1),kw_qu(islot,NK1),QFRZ,         &
                          kw_qice(islot,NK1),ALIQ,BLIQ,CLIQ,DLIQ)
              ENDIF
              kw_tvu(islot,NK1)=kw_tu(islot,NK1)*(1.+0.608*kw_qu(islot,NK1))
!
!  CALCULATE UPDRAFT VERTICAL VELOCITY AND PRECIPITATION FALLOUT...
!
              IF(NK.EQ.K)THEN
                BE=(TVLCL+kw_tvu(islot,NK1))/(TVEN+kw_tv0(islot,NK1))-1.
                BOTERM=2.*(kw_z0(islot,NK1)-ZLCL)*G*BE/1.5
                DZZ=kw_z0(islot,NK1)-ZLCL
              ELSE
                BE=(kw_tvu(islot,NK)+kw_tvu(islot,NK1))/(kw_tv0(islot,NK)+kw_tv0(islot,NK1))-1.
                BOTERM=2.*kw_dza(islot,NK)*G*BE/1.5
                DZZ=kw_dza(islot,NK)
              ENDIF
              ENTERM=2.*REI*WTW/UPOLD

              CALL CONDLOAD(kw_qliq(islot,NK1),kw_qice(islot,NK1),WTW,DZZ,BOTERM,ENTERM,      &
                        RATE,QNEWLQ,QNEWIC,kw_qlqout(islot,NK1),kw_qicout(islot,NK1),G)
!
!...IF VERT VELOCITY IS LESS THAN ZERO, EXIT THE UPDRAFT LOOP AND,
!...IF CLOUD IS TALL ENOUGH, FINALIZE UPDRAFT CALCULATIONS...
!
              IF(WTW.LT.1.E-3)THEN
                EXIT
              ELSE
                kw_wu(islot,NK1)=SQRT(WTW)
              ENDIF
!...Calculate value of THETA-E in environment to entrain into updraft...
!
              CALL ENVIRTHT(kw_p0(islot,NK1),kw_t0(islot,NK1),kw_q0(islot,NK1),kw_thetee(islot,NK1),ALIQ,BLIQ,CLIQ,DLIQ)
!
!...REI IS THE RATE OF ENVIRONMENTAL INFLOW...
!
              REI=VMFLCL*kw_dp(islot,NK1)*0.03/RAD          !    KF (1990) Eq. 1; Kain (2004) Eq. 5
              kw_tvqu(islot,NK1)=kw_tu(islot,NK1)*(1.+0.608*kw_qu(islot,NK1)-kw_qliq(islot,NK1)-kw_qice(islot,NK1))
              IF(NK.EQ.K)THEN
                DILBE=((TVLCL+kw_tvqu(islot,NK1))/(TVEN+kw_tv0(islot,NK1))-1.)*DZZ
              ELSE
                DILBE=((kw_tvqu(islot,NK)+kw_tvqu(islot,NK1))/(kw_tv0(islot,NK)+kw_tv0(islot,NK1))-1.)*DZZ
              ENDIF
              IF(DILBE.GT.0.)ABE=ABE+DILBE*G
!
!...IF CLOUD PARCELS ARE VIRTUALLY COLDER THAN THE ENVIRONMENT, MINIMAL 
!...ENTRAINMENT (0.5*REI) IS IMPOSED...
!
              IF(kw_tvqu(islot,NK1).LE.kw_tv0(islot,NK1))THEN    ! Entrain/Detrain IF BLOCK
                EE2=0.5       ! Kain (2004)  Eq. 4
                UD2=1.
                kw_eqfrc(islot,NK1)=0.
              ELSE
                LET=NK1
                TTMP=kw_tvqu(islot,NK1)
!
!...DETERMINE THE CRITICAL MIXED FRACTION OF UPDRAFT AND ENVIRONMENTAL AIR...
!
                F1=0.95
                F2=1.-F1
                THTTMP=F1*kw_thetee(islot,NK1)+F2*kw_theteu(islot,NK1)
                QTMP=F1*kw_q0(islot,NK1)+F2*kw_qu(islot,NK1)
                TMPLIQ=F2*kw_qliq(islot,NK1)
                TMPICE=F2*kw_qice(islot,NK1)
                call tpmix2(kw_p0(islot,nk1),thttmp,ttmp,qtmp,tmpliq,tmpice,        &
                           qnewlq,qnewic,XLV1,XLV0)
                TU95=TTMP*(1.+0.608*QTMP-TMPLIQ-TMPICE)
                IF(TU95.GT.kw_tv0(islot,NK1))THEN
                  EE2=1.
                  UD2=0.
                  kw_eqfrc(islot,NK1)=1.0
                ELSE
                  F1=0.10
                  F2=1.-F1
                  THTTMP=F1*kw_thetee(islot,NK1)+F2*kw_theteu(islot,NK1)
                  QTMP=F1*kw_q0(islot,NK1)+F2*kw_qu(islot,NK1)
                  TMPLIQ=F2*kw_qliq(islot,NK1)
                  TMPICE=F2*kw_qice(islot,NK1)
                  call tpmix2(kw_p0(islot,nk1),thttmp,ttmp,qtmp,tmpliq,tmpice,        &
                               qnewlq,qnewic,XLV1,XLV0)
                  TU10=TTMP*(1.+0.608*QTMP-TMPLIQ-TMPICE)
                  TVDIFF = ABS(TU10-kw_tvqu(islot,NK1))
                  IF(TVDIFF.LT.1.e-3)THEN
                    EE2=1.
                    UD2=0.
                    kw_eqfrc(islot,NK1)=1.0
                  ELSE
                    kw_eqfrc(islot,NK1)=(kw_tv0(islot,NK1)-kw_tvqu(islot,NK1))*F1/(TU10-kw_tvqu(islot,NK1))
                    kw_eqfrc(islot,NK1)=AMAX1(0.0,kw_eqfrc(islot,NK1))
                    kw_eqfrc(islot,NK1)=AMIN1(1.0,kw_eqfrc(islot,NK1))
                    IF(kw_eqfrc(islot,NK1).EQ.1)THEN
                      EE2=1.
                      UD2=0.
                    ELSEIF(kw_eqfrc(islot,NK1).EQ.0.)THEN
                      EE2=0.
                      UD2=1.
                    ELSE
!
!...SUBROUTINE PROF5 INTEGRATES OVER THE GAUSSIAN DIST TO DETERMINE THE
!   FRACTIONAL ENTRAINMENT AND DETRAINMENT RATES...
!
                      CALL PROF5(kw_eqfrc(islot,NK1),EE2,UD2)
                    ENDIF
                  ENDIF
                ENDIF
              ENDIF                            ! End of Entrain/Detrain IF BLOCK
!
!
!...NET ENTRAINMENT AND DETRAINMENT RATES ARE GIVEN BY THE AVERAGE FRACTIONAL
!   VALUES IN THE LAYER...
!
              EE2 = AMAX1(EE2,0.5)
              UD2 = 1.5*UD2
              kw_uer(islot,NK1)=0.5*REI*(EE1+EE2)
              kw_udr(islot,NK1)=0.5*REI*(UD1+UD2)
!
!...IF THE CALCULATED UPDRAFT DETRAINMENT RATE IS GREATER THAN THE TOTAL
!   UPDRAFT MASS FLUX, ALL CLOUD MASS DETRAINS, EXIT UPDRAFT CALCULATIONS...
!
              IF(kw_umf(islot,NK)-kw_udr(islot,NK1).LT.10.)THEN
!
!...IF THE CALCULATED DETRAINED MASS FLUX IS GREATER THAN THE TOTAL UPD MASS
!   FLUX, IMPOSE TOTAL DETRAINMENT OF UPDRAFT MASS AT THE PREVIOUS MODEL LVL..
!   First, correct ABE calculation if needed...
!
                IF(DILBE.GT.0.)THEN
                  ABE=ABE-DILBE*G
                ENDIF
                LET=NK
!               WRITE(98,1015)P0(NK1)/100.
                EXIT 
              ELSE
                EE1=EE2
                UD1=UD2
                UPOLD=kw_umf(islot,NK)-kw_udr(islot,NK1)
                UPNEW=UPOLD+kw_uer(islot,NK1)
                kw_umf(islot,NK1)=UPNEW
                kw_dilfrc(islot,NK1) = UPNEW/UPOLD
!
!...DETLQ AND DETIC ARE THE RATES OF DETRAINMENT OF LIQUID AND
!...ICE IN THE DETRAINING UPDRAFT MASS...
!
                kw_detlq(islot,NK1)=kw_qliq(islot,NK1)*kw_udr(islot,NK1)
                kw_detic(islot,NK1)=kw_qice(islot,NK1)*kw_udr(islot,NK1)
                kw_qdt(islot,NK1)=kw_qu(islot,NK1)
                kw_qu(islot,NK1)=(UPOLD*kw_qu(islot,NK1)+kw_uer(islot,NK1)*kw_q0(islot,NK1))/UPNEW
                kw_theteu(islot,NK1)=(kw_theteu(islot,NK1)*UPOLD+kw_thetee(islot,NK1)*kw_uer(islot,NK1))/UPNEW
                kw_qliq(islot,NK1)=kw_qliq(islot,NK1)*UPOLD/UPNEW
                kw_qice(islot,NK1)=kw_qice(islot,NK1)*UPOLD/UPNEW
!
!...PPTLIQ IS THE RATE OF GENERATION (FALLOUT) OF
!...LIQUID PRECIP AT A GIVEN MODEL LVL, PPTICE THE SAME FOR ICE,
!...TRPPT IS THE TOTAL RATE OF PRODUCTION OF PRECIP UP TO THE
!...CURRENT MODEL LEVEL...
!
                kw_pptliq(islot,NK1)=kw_qlqout(islot,NK1)*kw_umf(islot,NK)
                kw_pptice(islot,NK1)=kw_qicout(islot,NK1)*kw_umf(islot,NK)
!
                TRPPT=TRPPT+kw_pptliq(islot,NK1)+kw_pptice(islot,NK1)
                IF(NK1.LE.KPBL)kw_uer(islot,NK1)=kw_uer(islot,NK1)+VMFLCL*kw_dp(islot,NK1)/DPTHMX
              ENDIF
!
            END DO updraft
!
!...CHECK CLOUD DEPTH...IF CLOUD IS TALL ENOUGH, ESTIMATE THE EQUILIBRIUM
!   TEMPERATURE LEVEL (LET) AND ADJUST MASS FLUX PROFILE AT CLOUD TOP SO
!   THAT MASS FLUX DECREASES TO ZERO AS A LINEAR FUNCTION OF PRESSURE BETWEEN
!   THE LET AND CLOUD TOP...
!     
!...LTOP IS THE MODEL LEVEL JUST BELOW THE LEVEL AT WHICH VERTICAL VELOCITY
!   FIRST BECOMES NEGATIVE...
!     
            LTOP=NK
            kw_cldhgt(islot,LC)=kw_z0(islot,LTOP)-ZLCL 
!
!...Instead of using the same minimum cloud height (for deep convection)
!...everywhere, try specifying minimum cloud depth as a function of TLCL...
!
!   Kain (2004)  Eq. 7
!
            IF(TLCL.GT.293.)THEN
              CHMIN = 4.E3
            ELSEIF(TLCL.LE.293. .and. TLCL.GE.273)THEN
              CHMIN = 2.E3 + 100.*(TLCL-273.)
            ELSEIF(TLCL.LT.273.)THEN
              CHMIN = 2.E3
            ENDIF
!ckay
            DO NK=K,LTOP
              qc_KF(I,NK,J)=kw_qliq(islot,NK)
              qi_KF(I,NK,J)=kw_qice(islot,NK)
            END DO

!     
!...If cloud top height is less than the specified minimum for deep 
!...convection, save value to consider this level as source for 
!...shallow convection, go back up to check next level...
!     
!...Try specifying minimum cloud depth as a function of TLCL...
!
!
!...DO NOT ALLOW ANY CLOUD FROM THIS LAYER IF:
!
!...            1.) if there is no CAPE, or 
!...            2.) cloud top is at model level just above LCL, or
!...            3.) cloud top is within updraft source layer, or
!...            4.) cloud-top detrainment layer begins within 
!...                updraft source layer.
!
            IF(LTOP.LE.KLCL .or. LTOP.LE.KPBL .or. LET+1.LE.KPBL)THEN  ! No Convection Allowed
              kw_cldhgt(islot,LC)=0.
              DO NK=K,LTOP
                kw_umf(islot,NK)=0.
                kw_udr(islot,NK)=0.
                kw_uer(islot,NK)=0.
                kw_detlq(islot,NK)=0.
                kw_detic(islot,NK)=0.
                kw_pptliq(islot,NK)=0.
                kw_pptice(islot,NK)=0.
!ckay
                cldfra_dp_KF(I,NK,J)=0.
                cldfra_sh_KF(I,NK,J)=0.
                qc_KF(I,NK,J)=0.
                qi_KF(I,NK,J)=0.
              ENDDO
!        
            ELSEIF(kw_cldhgt(islot,LC).GT.CHMIN .and. ABE.GT.1)THEN      ! Deep Convection allowed
              ISHALL=0
!ckay
              DO NK=K,LTOP
                cldfra_sh_KF(I,NK,J)=0.
              ENDDO
              EXIT usl
            ELSE
!
!...TO DISALLOW SHALLOW CONVECTION, COMMENT OUT NEXT LINE !!!!!!!!
              ISHALL = 1
!ckay
              DO NK=K,LTOP
                cldfra_dp_KF(I,NK,J)=0.
              ENDDO
              IF(NU.EQ.NUCHM)THEN
                EXIT usl               ! Shallow Convection from this layer
              ELSE
! Remember this layer (by virtue of non-zero CLDHGT) as potential shallow-cloud layer
                DO NK=K,LTOP
                  kw_umf(islot,NK)=0.
                  kw_udr(islot,NK)=0.
                  kw_uer(islot,NK)=0.
                  kw_detlq(islot,NK)=0.
                  kw_detic(islot,NK)=0.
                  kw_pptliq(islot,NK)=0.
                  kw_pptice(islot,NK)=0.
!ckay
                  cldfra_dp_KF(I,NK,J)=0.
                  cldfra_sh_KF(I,NK,J)=0.
                  qc_KF(I,NK,J)=0.
                  qi_KF(I,NK,J)=0.
                ENDDO
              ENDIF
            ENDIF
          ENDIF trigger2
        END DO usl
    IF(ISHALL.EQ.1)THEN
      KSTART=MAX0(KPBL,KLCL)
      LET=KSTART
    endif
!     
!...IF THE LET AND LTOP ARE THE SAME, DETRAIN ALL OF THE UPDRAFT MASS FL
!   THIS LEVEL...
!     
    IF(LET.EQ.LTOP)THEN
      kw_udr(islot,LTOP)=kw_umf(islot,LTOP)+kw_udr(islot,LTOP)-kw_uer(islot,LTOP)
      kw_detlq(islot,LTOP)=kw_qliq(islot,LTOP)*kw_udr(islot,LTOP)*UPNEW/UPOLD
      kw_detic(islot,LTOP)=kw_qice(islot,LTOP)*kw_udr(islot,LTOP)*UPNEW/UPOLD
      kw_uer(islot,LTOP)=0.
      kw_umf(islot,LTOP)=0.
    ELSE 
!     
!   BEGIN TOTAL DETRAINMENT AT THE LEVEL ABOVE THE LET...
!     
      DPTT=0.
      DO NJ=LET+1,LTOP
        DPTT=DPTT+kw_dp(islot,NJ)
      ENDDO
      DUMFDP=kw_umf(islot,LET)/DPTT
!     
!...ADJUST MASS FLUX PROFILES, DETRAINMENT RATES, AND PRECIPITATION FALL
!   RATES TO REFLECT THE LINEAR DECREASE IN MASS FLX BETWEEN THE LET AND
!     
      DO NK=LET+1,LTOP
!
!...entrainment is allowed at every level except for LTOP, so disallow
!...entrainment at LTOP and adjust entrainment rates between LET and LTOP
!...so the the dilution factor due to entrainment is not changed but 
!...the actual entrainment rate will change due due forced total 
!...detrainment in this layer...
!
        IF(NK.EQ.LTOP)THEN
          kw_udr(islot,NK) = kw_umf(islot,NK-1)
          kw_uer(islot,NK) = 0.
          kw_detlq(islot,NK) = kw_udr(islot,NK)*kw_qliq(islot,NK)*kw_dilfrc(islot,NK)
          kw_detic(islot,NK) = kw_udr(islot,NK)*kw_qice(islot,NK)*kw_dilfrc(islot,NK)
        ELSE
          kw_umf(islot,NK)=kw_umf(islot,NK-1)-kw_dp(islot,NK)*DUMFDP
          kw_uer(islot,NK)=kw_umf(islot,NK)*(1.-1./kw_dilfrc(islot,NK))
          kw_udr(islot,NK)=kw_umf(islot,NK-1)-kw_umf(islot,NK)+kw_uer(islot,NK)
          kw_detlq(islot,NK)=kw_udr(islot,NK)*kw_qliq(islot,NK)*kw_dilfrc(islot,NK)
          kw_detic(islot,NK)=kw_udr(islot,NK)*kw_qice(islot,NK)*kw_dilfrc(islot,NK)
        ENDIF
        IF(NK.GE.LET+2)THEN
          TRPPT=TRPPT-kw_pptliq(islot,NK)-kw_pptice(islot,NK)
          kw_pptliq(islot,NK)=kw_umf(islot,NK-1)*kw_qlqout(islot,NK)
          kw_pptice(islot,NK)=kw_umf(islot,NK-1)*kw_qicout(islot,NK)
          TRPPT=TRPPT+kw_pptliq(islot,NK)+kw_pptice(islot,NK)
        ENDIF
      ENDDO
    ENDIF
!     
! Initialize some arrays below cloud base and above cloud top...
!
    DO NK=1,LTOP
      IF(kw_t0(islot,NK).GT.T00)ML=NK
    ENDDO
    DO NK=1,K
      IF(NK.GE.LC)THEN
        IF(NK.EQ.LC)THEN
          kw_umf(islot,NK)=VMFLCL*kw_dp(islot,NK)/DPTHMX
          kw_uer(islot,NK)=VMFLCL*kw_dp(islot,NK)/DPTHMX
        ELSEIF(NK.LE.KPBL)THEN
          kw_uer(islot,NK)=VMFLCL*kw_dp(islot,NK)/DPTHMX
          kw_umf(islot,NK)=kw_umf(islot,NK-1)+kw_uer(islot,NK)
        ELSE
          kw_umf(islot,NK)=VMFLCL
          kw_uer(islot,NK)=0.
        ENDIF
        kw_tu(islot,NK)=TMIX+(kw_z0(islot,NK)-ZMIX)*GDRY
        kw_qu(islot,NK)=QMIX
        kw_wu(islot,NK)=WLCL
      ELSE
        kw_tu(islot,NK)=0.
        kw_qu(islot,NK)=0.
        kw_umf(islot,NK)=0.
        kw_wu(islot,NK)=0.
        kw_uer(islot,NK)=0.
!ckay
        cldfra_dp_KF(I,NK,J)=0.
        cldfra_sh_KF(I,NK,J)=0.
        qc_KF(I,NK,J)=0.
        qi_KF(I,NK,J)=0.
      ENDIF
      kw_udr(islot,NK)=0.
      kw_qdt(islot,NK)=0.
      kw_qliq(islot,NK)=0.
      kw_qice(islot,NK)=0.
      kw_qlqout(islot,NK)=0.
      kw_qicout(islot,NK)=0.
      kw_pptliq(islot,NK)=0.
      kw_pptice(islot,NK)=0.
      kw_detlq(islot,NK)=0.
      kw_detic(islot,NK)=0.
      kw_ratio2(islot,NK)=0.
      CALL ENVIRTHT(kw_p0(islot,NK),kw_t0(islot,NK),kw_q0(islot,NK),kw_thetee(islot,NK),ALIQ,BLIQ,CLIQ,DLIQ)
      kw_eqfrc(islot,NK)=1.0
    ENDDO
!     
      LTOP1=LTOP+1
      LTOPM1=LTOP-1
!     
!...DEFINE VARIABLES ABOVE CLOUD TOP...
!     
      DO NK=LTOP1,KX
        kw_umf(islot,NK)=0.
        kw_udr(islot,NK)=0.
        kw_uer(islot,NK)=0.
        kw_qdt(islot,NK)=0.
        kw_qliq(islot,NK)=0.
        kw_qice(islot,NK)=0.
        kw_qlqout(islot,NK)=0.
        kw_qicout(islot,NK)=0.
        kw_detlq(islot,NK)=0.
        kw_detic(islot,NK)=0.
        kw_pptliq(islot,NK)=0.
        kw_pptice(islot,NK)=0.
        IF(NK.GT.LTOP1)THEN
          kw_tu(islot,NK)=0.
          kw_qu(islot,NK)=0.
          kw_wu(islot,NK)=0.
!ckay
          cldfra_dp_KF(I,NK,J)=0.
          cldfra_sh_KF(I,NK,J)=0.
          qc_KF(I,NK,J)=0.
          qi_KF(I,NK,J)=0.
        ENDIF
        kw_thta0(islot,NK)=0.
        kw_thtau(islot,NK)=0.
        kw_ems(islot,NK)=0.
        kw_emsd(islot,NK)=0.
        kw_tg(islot,NK)=kw_t0(islot,NK)
        kw_qg(islot,NK)=kw_q0(islot,NK)
        kw_qlg(islot,NK)=0.
        kw_qig(islot,NK)=0.
        kw_qrg(islot,NK)=0.
        kw_qsg(islot,NK)=0.
        kw_omg(islot,NK)=0.
      ENDDO
        kw_omg(islot,KX+1)=0.
        DO NK=1,LTOP
          kw_ems(islot,NK)=kw_dp(islot,NK)*DXSQ/G
          kw_emsd(islot,NK)=1./kw_ems(islot,NK)
!     
!...INITIALIZE SOME VARIABLES TO BE USED LATER IN THE VERT ADVECTION SCHEME
!     
          kw_exn(islot,NK)=(P00/kw_p0(islot,NK))**(0.2854*(1.-0.28*kw_qdt(islot,NK)))
          kw_thtau(islot,NK)=kw_tu(islot,NK)*kw_exn(islot,NK)
          kw_exn(islot,NK)=(P00/kw_p0(islot,NK))**(0.2854*(1.-0.28*kw_q0(islot,NK)))
          kw_thta0(islot,NK)=kw_t0(islot,NK)*kw_exn(islot,NK)
          kw_ddilfrc(islot,NK) = 1./kw_dilfrc(islot,NK)
          kw_omg(islot,NK)=0.
        ENDDO
!     IF (XTIME.LT.10.)THEN
!      WRITE(98,1025)KLCL,ZLCL,DTLCL,LTOP,P0(LTOP),IFLAG,
!    * TMIX-T00,PMIX,QMIX,ABE
!      WRITE(98,1030)P0(LET)/100.,P0(LTOP)/100.,VMFLCL,PLCL/100.,
!    * WLCL,CLDHGT
!     ENDIF
!     
!...COMPUTE CONVECTIVE TIME SCALE(TIMEC). THE MEAN WIND AT THE LCL
!...AND MIDTROPOSPHERE IS USED.
!     
        kw_wspd(islot,KLCL)=SQRT(kw_u0(islot,KLCL)*kw_u0(islot,KLCL)+kw_v0(islot,KLCL)*kw_v0(islot,KLCL))
        kw_wspd(islot,L5)=SQRT(kw_u0(islot,L5)*kw_u0(islot,L5)+kw_v0(islot,L5)*kw_v0(islot,L5))
        kw_wspd(islot,LTOP)=SQRT(kw_u0(islot,LTOP)*kw_u0(islot,LTOP)+kw_v0(islot,LTOP)*kw_v0(islot,LTOP))
        VCONV=.5*(kw_wspd(islot,KLCL)+kw_wspd(islot,L5))
!...for ETA model, DX is a function of location...
!       TIMEC=DX(I,J)/VCONV
        TIMEC=DX/VCONV
        TADVEC=TIMEC
        TIMEC=AMAX1(1800.,TIMEC)         ! 30 minutes  >= TIMEC <= 60 minutes
        TIMEC=AMIN1(3600.,TIMEC)
        IF(ISHALL.EQ.1)TIMEC=2400.       ! shallow convection TIMEC = 40 minutes
        NIC=NINT(TIMEC/DT)
        TIMEC=FLOAT(NIC)*DT
!     
!...COMPUTE WIND SHEAR AND PRECIPITATION EFFICIENCY.
!     
        IF(kw_wspd(islot,LTOP).GT.kw_wspd(islot,KLCL))THEN
          SHSIGN=1.
        ELSE
          SHSIGN=-1.
        ENDIF
        VWS=(kw_u0(islot,LTOP)-kw_u0(islot,KLCL))*(kw_u0(islot,LTOP)-kw_u0(islot,KLCL))+(kw_v0(islot,LTOP)-kw_v0(islot,KLCL))*   &
            (kw_v0(islot,LTOP)-kw_v0(islot,KLCL))
        VWS=1.E3*SHSIGN*SQRT(VWS)/(kw_z0(islot,LTOP)-kw_z0(islot,LCL))
        PEF=1.591+VWS*(-.639+VWS*(9.53E-2-VWS*4.96E-3))
        PEF=AMAX1(PEF,.2)
        PEF=AMIN1(PEF,.9)
!     
!...PRECIPITATION EFFICIENCY IS A FUNCTION OF THE HEIGHT OF CLOUD BASE.
!     
        CBH=(ZLCL-kw_z0(islot,1))*3.281E-3
        IF(CBH.LT.3.)THEN
          RCBH=.02
        ELSE
          RCBH=.96729352+CBH*(-.70034167+CBH*(.162179896+CBH*(-            &
               1.2569798E-2+CBH*(4.2772E-4-CBH*5.44E-6))))
        ENDIF
        IF(CBH.GT.25)RCBH=2.4
        PEFCBH=1./(1.+RCBH)
        PEFCBH=AMIN1(PEFCBH,.9)
!     
!... MEAN PEF. IS USED TO COMPUTE RAINFALL.
!     
        PEFF=.5*(PEF+PEFCBH)
        PEFF2 = PEFF                                ! JSK MODS
!         WRITE(98,1035)PEF,PEFCBH,LC,LET,WKL,VWS
!       flush(98)   
!        WRITE(98,1035)PEF,PEFCBH,LC,LET,WKL,VWS
!*****************************************************************
!                                                                *
!                  COMPUTE DOWNDRAFT PROPERTIES                  *
!                                                                *
!*****************************************************************
!     
!     
       TDER=0.
 devap:IF(ISHALL.EQ.1)THEN
         LFS = 1
       ELSE
!
!...start downdraft about 150 mb above cloud base...
!
!        KSTART=MAX0(KPBL,KLCL)
!        KSTART=KPBL                                  ! Changed 7/23/99
         KSTART=KPBL+1                                ! Changed 7/23/99
         KLFS = LET-1
         DO NK = KSTART+1,KL
           DPPP = kw_p0(islot,KSTART)-kw_p0(islot,NK)
!          IF(DPPP.GT.200.E2)THEN
           IF(DPPP.GT.150.E2)THEN
             KLFS = NK
             EXIT 
           ENDIF
         ENDDO
         KLFS = MIN0(KLFS,LET-1)
         LFS = KLFS
!
!...if LFS is not at least 50 mb above cloud base (implying that the 
!...level of equil temp, LET, is just above cloud base) do not allow a
!...downdraft...
!
        IF((kw_p0(islot,KSTART)-kw_p0(islot,LFS)).GT.50.E2)THEN
          kw_theted(islot,LFS) = kw_thetee(islot,LFS)
          kw_qd(islot,LFS) = kw_q0(islot,LFS)
!
!...call tpmix2dd to find wet-bulb temp, qv...
!
          call tpmix2dd(kw_p0(islot,lfs),kw_theted(islot,lfs),kw_tz(islot,lfs),qss,i,j)
          kw_thtad(islot,LFS)=kw_tz(islot,LFS)*(P00/kw_p0(islot,LFS))**(0.2854*(1.-0.28*QSS))
!     
!...TAKE A FIRST GUESS AT THE INITIAL DOWNDRAFT MASS FLUX...
!     
          kw_tvd(islot,LFS)=kw_tz(islot,LFS)*(1.+0.608*QSS)
          RDD=kw_p0(islot,LFS)/(R*kw_tvd(islot,LFS))
          A1=(1.-PEFF)*AU0
          kw_dmf(islot,LFS)=-A1*RDD
          kw_der(islot,LFS)=kw_dmf(islot,LFS)
          kw_ddr(islot,LFS)=0.
          RHBAR = kw_rh(islot,LFS)*kw_dp(islot,LFS)
          DPTT = kw_dp(islot,LFS)
          DO ND = LFS-1,KSTART,-1
            ND1 = ND+1
            kw_der(islot,ND)=kw_der(islot,LFS)*kw_ems(islot,ND)/kw_ems(islot,LFS)
            kw_ddr(islot,ND)=0.
            kw_dmf(islot,ND)=kw_dmf(islot,ND1)+kw_der(islot,ND)
            kw_theted(islot,ND)=(kw_theted(islot,ND1)*kw_dmf(islot,ND1)+kw_thetee(islot,ND)*kw_der(islot,ND))/kw_dmf(islot,ND)
            kw_qd(islot,ND)=(kw_qd(islot,ND1)*kw_dmf(islot,ND1)+kw_q0(islot,ND)*kw_der(islot,ND))/kw_dmf(islot,ND)    
            DPTT = DPTT+kw_dp(islot,ND)
            RHBAR = RHBAR+kw_rh(islot,ND)*kw_dp(islot,ND)
          ENDDO
          RHBAR = RHBAR/DPTT
          DMFFRC = 2.*(1.-RHBAR)    ! Kain (2004) eq. 11
          DPDD = 0.
!...Calculate melting effect
!... first, compute total frozen precipitation generated...
!
          pptmlt = 0.
          DO NK = KLCL,LTOP
            PPTMLT = PPTMLT+kw_pptice(islot,NK)
          ENDDO
          if(lc.lt.ml)then
!...For now, calculate melting effect as if DMF = -UMF at KLCL, i.e., as
!...if DMFFRC=1.  Otherwise, for small DMFFRC, DTMELT gets too large!
!...12/14/98 jsk...
            DTMELT = RLF*PPTMLT/(CP*kw_umf(islot,KLCL))
          else
            DTMELT = 0.
          endif
          LDT = MIN0(LFS-1,KSTART-1)
!
          call tpmix2dd(kw_p0(islot,kstart),kw_theted(islot,kstart),kw_tz(islot,kstart),qss,i,j)
!
          kw_tz(islot,kstart) = kw_tz(islot,kstart)-dtmelt
          ES=ALIQ*EXP((BLIQ*kw_tz(islot,KSTART)-CLIQ)/(kw_tz(islot,KSTART)-DLIQ))
          QSS=0.622*ES/(kw_p0(islot,KSTART)-ES)
          kw_theted(islot,KSTART)=kw_tz(islot,KSTART)*(1.E5/kw_p0(islot,KSTART))**(0.2854*(1.-0.28*QSS))*    &
                EXP((3374.6525/kw_tz(islot,KSTART)-2.5403)*QSS*(1.+0.81*QSS))
!....  
          LDT = MIN0(LFS-1,KSTART-1)
          DO ND = LDT,1,-1
            DPDD = DPDD+kw_dp(islot,ND)
            kw_theted(islot,ND) = kw_theted(islot,KSTART)
            kw_qd(islot,ND)     = kw_qd(islot,KSTART)       
!
!...call tpmix2dd to find wet bulb temp, saturation mixing ratio...
!
            call tpmix2dd(kw_p0(islot,nd),kw_theted(islot,nd),kw_tz(islot,nd),qss,i,j)
            kw_qsd(islot,nd) = qss
!
!...specify RH decrease of 20%/km in downdraft...
!
            RHH = 1.-0.2/1000.*(kw_z0(islot,KSTART)-kw_z0(islot,ND))
!
!...adjust downdraft TEMP, Q to specified RH:
!
            IF(RHH.LT.1.)THEN
              DSSDT=(CLIQ-BLIQ*DLIQ)/((kw_tz(islot,ND)-DLIQ)*(kw_tz(islot,ND)-DLIQ))
              RL=XLV0-XLV1*kw_tz(islot,ND)
              DTMP=RL*QSS*(1.-RHH)/(CP+RL*RHH*QSS*DSSDT)
              T1RH=kw_tz(islot,ND)+DTMP
              ES=RHH*ALIQ*EXP((BLIQ*T1RH-CLIQ)/(T1RH-DLIQ))
              QSRH=0.622*ES/(kw_p0(islot,ND)-ES)
!
!...CHECK TO SEE IF MIXING RATIO AT SPECIFIED RH IS LESS THAN ACTUAL
!...MIXING RATIO...IF SO, ADJUST TO GIVE ZERO EVAPORATION...
!
              IF(QSRH.LT.kw_qd(islot,ND))THEN
                QSRH=kw_qd(islot,ND)
                T1RH=kw_tz(islot,ND)+(QSS-QSRH)*RL/CP
              ENDIF
              kw_tz(islot,ND)=T1RH
              QSS=QSRH
              kw_qsd(islot,ND) = QSS
            ENDIF         
            kw_tvd(islot,nd) = kw_tz(islot,nd)*(1.+0.608*kw_qsd(islot,nd))
            IF(kw_tvd(islot,ND).GT.kw_tv0(islot,ND).OR.ND.EQ.1)THEN
              LDB=ND
              EXIT
            ENDIF
          ENDDO
          IF((kw_p0(islot,LDB)-kw_p0(islot,LFS)) .gt. 50.E2)THEN   ! minimum Downdraft depth! 
            DO ND=LDT,LDB,-1
              ND1 = ND+1
              kw_ddr(islot,ND) = -kw_dmf(islot,KSTART)*kw_dp(islot,ND)/DPDD
              kw_der(islot,ND) = 0.
              kw_dmf(islot,ND) = kw_dmf(islot,ND1)+kw_ddr(islot,ND)
              TDER=TDER+(kw_qsd(islot,nd)-kw_qd(islot,ND))*kw_ddr(islot,ND)
              kw_qd(islot,ND)=kw_qsd(islot,nd)
              kw_thtad(islot,ND)=kw_tz(islot,ND)*(P00/kw_p0(islot,ND))**(0.2854*(1.-0.28*kw_qd(islot,ND)))
            ENDDO
          ENDIF
        ENDIF
      ENDIF devap
!
!...IF DOWNDRAFT DOES NOT EVAPORATE ANY WATER FOR SPECIFIED RELATIVE
!...HUMIDITY, NO DOWNDRAFT IS ALLOWED...
!
d_mf:   IF(TDER.LT.1.)THEN
!           WRITE(98,3004)I,J 
!3004       FORMAT(' ','No Downdraft!;  I=',I3,2X,'J=',I3,'ISHALL =',I2)
          PPTFLX=TRPPT
          CPR=TRPPT
          TDER=0.
          CNDTNF=0.
          UPDINC=1.
          LDB=LFS
          DO NDK=1,LTOP
            kw_dmf(islot,NDK)=0.
            kw_der(islot,NDK)=0.
            kw_ddr(islot,NDK)=0.
            kw_thtad(islot,NDK)=0.
            kw_wd(islot,NDK)=0.
            kw_tz(islot,NDK)=0.
            kw_qd(islot,NDK)=0.
          ENDDO
          AINCM2=100.
        ELSE 
          DDINC = -DMFFRC*kw_umf(islot,KLCL)/kw_dmf(islot,KSTART)
          UPDINC=1.
          IF(TDER*DDINC.GT.TRPPT)THEN
            DDINC = TRPPT/TDER
          ENDIF
          TDER = TDER*DDINC
          DO NK=LDB,LFS
            kw_dmf(islot,NK)=kw_dmf(islot,NK)*DDINC
            kw_der(islot,NK)=kw_der(islot,NK)*DDINC
            kw_ddr(islot,NK)=kw_ddr(islot,NK)*DDINC
          ENDDO
         CPR=TRPPT
         PPTFLX = TRPPT-TDER
         PEFF=PPTFLX/TRPPT
!           write(98,*)'PRECIP EFFICIENCY =',PEFF
!          flush(98)   
!
!
!...ADJUST UPDRAFT MASS FLUX, MASS DETRAINMENT RATE, AND LIQUID WATER AN
!   DETRAINMENT RATES TO BE CONSISTENT WITH THE TRANSFER OF THE ESTIMATE
!   FROM THE UPDRAFT TO THE DOWNDRAFT AT THE LFS...
!     
!         DO NK=LC,LFS
!           UMF(NK)=UMF(NK)*UPDINC
!           UDR(NK)=UDR(NK)*UPDINC
!           UER(NK)=UER(NK)*UPDINC
!           PPTLIQ(NK)=PPTLIQ(NK)*UPDINC
!           PPTICE(NK)=PPTICE(NK)*UPDINC
!           DETLQ(NK)=DETLQ(NK)*UPDINC
!           DETIC(NK)=DETIC(NK)*UPDINC
!         ENDDO
!     
!...ZERO OUT THE ARRAYS FOR DOWNDRAFT DATA AT LEVELS ABOVE AND BELOW THE
!...DOWNDRAFT...
!     
         IF(LDB.GT.1)THEN
           DO NK=1,LDB-1
             kw_dmf(islot,NK)=0.
             kw_der(islot,NK)=0.
             kw_ddr(islot,NK)=0.
             kw_wd(islot,NK)=0.
             kw_tz(islot,NK)=0.
             kw_qd(islot,NK)=0.
             kw_thtad(islot,NK)=0.
           ENDDO
         ENDIF
         DO NK=LFS+1,KX
           kw_dmf(islot,NK)=0.
           kw_der(islot,NK)=0.
           kw_ddr(islot,NK)=0.
           kw_wd(islot,NK)=0.
           kw_tz(islot,NK)=0.
           kw_qd(islot,NK)=0.
           kw_thtad(islot,NK)=0.
         ENDDO
         DO NK=LDT+1,LFS-1
           kw_tz(islot,NK)=0.
           kw_qd(islot,NK)=0.
           kw_thtad(islot,NK)=0.
         ENDDO
       ENDIF d_mf
!
!...SET LIMITS ON THE UPDRAFT AND DOWNDRAFT MASS FLUXES SO THAT THE INFLOW
!   INTO CONVECTIVE DRAFTS FROM A GIVEN LAYER IS NO MORE THAN IS AVAILABLE
!   IN THAT LAYER INITIALLY...
!     
       AINCMX=1000.
       LMAX=MAX0(KLCL,LFS)
       DO NK=LC,LMAX
         IF((kw_uer(islot,NK)-kw_der(islot,NK)).GT.1.e-3)THEN
           AINCM1=kw_ems(islot,NK)/((kw_uer(islot,NK)-kw_der(islot,NK))*TIMEC)
           AINCMX=AMIN1(AINCMX,AINCM1)
         ENDIF
       ENDDO
       AINC=1.
       IF(AINCMX.LT.AINC)AINC=AINCMX
!     
!...SAVE THE RELEVENT VARIABLES FOR A UNIT UPDRAFT AND DOWNDRAFT...THEY WILL 
!...BE ITERATIVELY ADJUSTED BY THE FACTOR AINC TO SATISFY THE STABILIZATION
!...CLOSURE...
!     
       TDER2=TDER
       PPTFL2=PPTFLX
       DO NK=1,LTOP
         kw_detlq2(islot,NK)=kw_detlq(islot,NK)
         kw_detic2(islot,NK)=kw_detic(islot,NK)
         kw_udr2(islot,NK)=kw_udr(islot,NK)
         kw_uer2(islot,NK)=kw_uer(islot,NK)
         kw_ddr2(islot,NK)=kw_ddr(islot,NK)
         kw_der2(islot,NK)=kw_der(islot,NK)
         kw_umf2(islot,NK)=kw_umf(islot,NK)
         kw_dmf2(islot,NK)=kw_dmf(islot,NK)
       ENDDO
       FABE=1.
       STAB=0.95
       NOITR=0
       ISTOP=0
!
        IF(ISHALL.EQ.1)THEN                              ! First for shallow convection
!
! No iteration for shallow convection; if turbulent kinetic energy (TKE) is available
! from a turbulence parameterization, scale cloud-base updraft mass flux as a function
! of TKE, but for now, just specify shallow-cloud mass flux using TKEMAX = 5...
!
!...find the maximum TKE value between LC and KLCL...
!         TKEMAX = 0.
          TKEMAX = 5.
!          DO 173 K = LC,KLCL
!            NK = KX-K+1
!            TKEMAX = AMAX1(TKEMAX,Q2(I,J,NK))
! 173      CONTINUE
!          TKEMAX = AMIN1(TKEMAX,10.)
!          TKEMAX = AMAX1(TKEMAX,5.)
!c         TKEMAX = 10.
!c...3_24_99...DPMIN was changed for shallow convection so that it is the
!c...          the same as for deep convection (5.E3).  Since this doubles
!c...          (roughly) the value of DPTHMX, add a factor of 0.5 to calcu-
!c...          lation of EVAC...
!c         EVAC  = TKEMAX*0.1
          EVAC  = 0.5*TKEMAX*0.1
!         AINC = 0.1*DPTHMX*DXIJ*DXIJ/(VMFLCL*G*TIMEC)
!          AINC = EVAC*DPTHMX*DX(I,J)*DX(I,J)/(VMFLCL*G*TIMEC)
          AINC = EVAC*DPTHMX*DXSQ/(VMFLCL*G*TIMEC)
          TDER=TDER2*AINC
          PPTFLX=PPTFL2*AINC
          DO NK=1,LTOP
            kw_umf(islot,NK)=kw_umf2(islot,NK)*AINC
            kw_dmf(islot,NK)=kw_dmf2(islot,NK)*AINC
            kw_detlq(islot,NK)=kw_detlq2(islot,NK)*AINC
            kw_detic(islot,NK)=kw_detic2(islot,NK)*AINC
            kw_udr(islot,NK)=kw_udr2(islot,NK)*AINC
            kw_uer(islot,NK)=kw_uer2(islot,NK)*AINC
            kw_der(islot,NK)=kw_der2(islot,NK)*AINC
            kw_ddr(islot,NK)=kw_ddr2(islot,NK)*AINC
          ENDDO
        ENDIF                                           ! Otherwise for deep convection
! use iterative procedure to find mass fluxes...
iter:     DO NCOUNT=1,10
!     
!*****************************************************************
!                                                                *
!           COMPUTE PROPERTIES FOR COMPENSATIONAL SUBSIDENCE     *
!                                                                *
!*****************************************************************
!     
!...DETERMINE OMEGA VALUE NECESSARY AT TOP AND BOTTOM OF EACH LAYER TO
!...SATISFY MASS CONTINUITY...
!     
            DTT=TIMEC
            DO NK=1,LTOP
              kw_domgdp(islot,NK)=-(kw_uer(islot,NK)-kw_der(islot,NK)-kw_udr(islot,NK)-kw_ddr(islot,NK))*kw_emsd(islot,NK)
              IF(NK.GT.1)THEN
                kw_omg(islot,NK)=kw_omg(islot,NK-1)-kw_dp(islot,NK-1)*kw_domgdp(islot,NK-1)
                ABSOMG = ABS(kw_omg(islot,NK))
                ABSOMGTC = ABSOMG*TIMEC
                FRDP = 0.75*kw_dp(islot,NK-1)
                IF(ABSOMGTC.GT.FRDP)THEN
                  DTT1 = FRDP/ABSOMG
                  DTT=AMIN1(DTT,DTT1)
                ENDIF
              ENDIF
            ENDDO
            DO NK=1,LTOP
              kw_thpa(islot,NK)=kw_thta0(islot,NK)
              kw_qpa(islot,NK)=kw_q0(islot,NK)
              NSTEP=NINT(TIMEC/DTT+1)
              DTIME=TIMEC/FLOAT(NSTEP)
              kw_fxm(islot,NK)=kw_omg(islot,NK)*DXSQ/G
            ENDDO
!     
!...DO AN UPSTREAM/FORWARD-IN-TIME ADVECTION OF THETA, QV...
!     
        DO NTC=1,NSTEP
!     
!...ASSIGN THETA AND Q VALUES AT THE TOP AND BOTTOM OF EACH LAYER BASED ON
!...SIGN OF OMEGA...
!     
            DO  NK=1,LTOP
              kw_thfxin(islot,NK)=0.
              kw_thfxout(islot,NK)=0.
              kw_qfxin(islot,NK)=0.
              kw_qfxout(islot,NK)=0.
            ENDDO
            DO NK=2,LTOP
              IF(kw_omg(islot,NK).LE.0.)THEN
                kw_thfxin(islot,NK)=-kw_fxm(islot,NK)*kw_thpa(islot,NK-1)
                kw_qfxin(islot,NK)=-kw_fxm(islot,NK)*kw_qpa(islot,NK-1)
                kw_thfxout(islot,NK-1)=kw_thfxout(islot,NK-1)+kw_thfxin(islot,NK)
                kw_qfxout(islot,NK-1)=kw_qfxout(islot,NK-1)+kw_qfxin(islot,NK)
              ELSE
                kw_thfxout(islot,NK)=kw_fxm(islot,NK)*kw_thpa(islot,NK)
                kw_qfxout(islot,NK)=kw_fxm(islot,NK)*kw_qpa(islot,NK)
                kw_thfxin(islot,NK-1)=kw_thfxin(islot,NK-1)+kw_thfxout(islot,NK)
                kw_qfxin(islot,NK-1)=kw_qfxin(islot,NK-1)+kw_qfxout(islot,NK)
              ENDIF
            ENDDO
!     
!...UPDATE THE THETA AND QV VALUES AT EACH LEVEL...
!     
            DO NK=1,LTOP
              kw_thpa(islot,NK)=kw_thpa(islot,NK)+(kw_thfxin(islot,NK)+kw_udr(islot,NK)*kw_thtau(islot,NK)+kw_ddr(islot,NK)*      &
                       kw_thtad(islot,NK)-kw_thfxout(islot,NK)-(kw_uer(islot,NK)-kw_der(islot,NK))*kw_thta0(islot,NK))*  &
                       DTIME*kw_emsd(islot,NK)
              kw_qpa(islot,NK)=kw_qpa(islot,NK)+(kw_qfxin(islot,NK)+kw_udr(islot,NK)*kw_qdt(islot,NK)+kw_ddr(islot, &
                NK)*kw_qd(islot,NK)-    &
                      kw_qfxout(islot,NK)-(kw_uer(islot,NK)-kw_der(islot,NK))*kw_q0(islot,NK))*DTIME*kw_emsd(islot,NK)
            ENDDO   
          ENDDO   
          DO NK=1,LTOP
            kw_thtag(islot,NK)=kw_thpa(islot,NK)
            kw_qg(islot,NK)=kw_qpa(islot,NK)
          ENDDO
!     
!...CHECK TO SEE IF MIXING RATIO DIPS BELOW ZERO ANYWHERE;  IF SO, BORROW
!...MOISTURE FROM ADJACENT LAYERS TO BRING IT BACK UP ABOVE ZERO...
!     
        DO NK=1,LTOP
          IF(kw_qg(islot,NK).LT.0.)THEN
            IF(NK.EQ.1)THEN                             ! JSK MODS
!              PRINT *,' PROBLEM WITH KF SCHEME:  ' ! JSK MODS
!              PRINT *,'QG = 0 AT THE SURFACE!!!!!!!'    ! JSK MODS
              kferr = 1 ! JSK MODS
              RETURN
            ENDIF                                       ! JSK MODS
            NK1=NK+1
            IF(NK.EQ.LTOP)THEN
              NK1=KLCL
            ENDIF
            TMA=kw_qg(islot,NK1)*kw_ems(islot,NK1)
            TMB=kw_qg(islot,NK-1)*kw_ems(islot,NK-1)
            TMM=(kw_qg(islot,NK)-1.E-9)*kw_ems(islot,NK  )
            BCOEFF=-TMM/((TMA*TMA)/TMB+TMB)
            ACOEFF=BCOEFF*TMA/TMB
            TMB=TMB*(1.-BCOEFF)
            TMA=TMA*(1.-ACOEFF)
            IF(NK.EQ.LTOP)THEN
              QVDIFF=(kw_qg(islot,NK1)-TMA*kw_emsd(islot,NK1))*100./kw_qg(islot,NK1)
!              IF(ABS(QVDIFF).GT.1.)THEN
!             PRINT *,'!!!WARNING!!! CLOUD BASE WATER VAPOR CHANGES BY ',     &
!                      QVDIFF,                                                &
!                     '% WHEN MOISTURE IS BORROWED TO PREVENT NEGATIVE ',     &
!                     'VALUES IN KAIN-FRITSCH'
!              ENDIF
            ENDIF
            kw_qg(islot,NK)=1.E-9
            kw_qg(islot,NK1)=TMA*kw_emsd(islot,NK1)
            kw_qg(islot,NK-1)=TMB*kw_emsd(islot,NK-1)
          ENDIF
        ENDDO
        TOPOMG=(kw_udr(islot,LTOP)-kw_uer(islot,LTOP))*kw_dp(islot,LTOP)*kw_emsd(islot,LTOP)
        IF(ABS(TOPOMG-kw_omg(islot,LTOP)).GT.1.E-3)THEN
!       WRITE(99,*)'ERROR:  MASS DOES NOT BALANCE IN KF SCHEME;            &
!      TOPOMG, OMG =',TOPOMG,OMG(LTOP)
!      TOPOMG, OMG =',TOPOMG,OMG(LTOP)
          ISTOP=1
          IPRNT=.TRUE.
          EXIT iter
        ENDIF
!     
!...CONVERT THETA TO T...
!     
        DO NK=1,LTOP
          kw_exn(islot,NK)=(P00/kw_p0(islot,NK))**(0.2854*(1.-0.28*kw_qg(islot,NK)))
          kw_tg(islot,NK)=kw_thtag(islot,NK)/kw_exn(islot,NK)
          kw_tvg(islot,NK)=kw_tg(islot,NK)*(1.+0.608*kw_qg(islot,NK))
        ENDDO
        IF(ISHALL.EQ.1)THEN
          EXIT iter
        ENDIF
!     
!*******************************************************************
!                                                                  *
!     COMPUTE NEW CLOUD AND CHANGE IN AVAILABLE BUOYANT ENERGY.    *
!                                                                  *
!*******************************************************************
!     
!...THE FOLLOWING COMPUTATIONS ARE SIMILAR TO THAT FOR UPDRAFT
!     
!        THMIX=0.
          TMIX=0.
          QMIX=0.
!
!...FIND THE THERMODYNAMIC CHARACTERISTICS OF THE LAYER BY
!...MASS-WEIGHTING THE CHARACTERISTICS OF THE INDIVIDUAL MODEL
!...LAYERS...
!
          DO NK=LC,KPBL
            TMIX=TMIX+kw_dp(islot,NK)*kw_tg(islot,NK)
            QMIX=QMIX+kw_dp(islot,NK)*kw_qg(islot,NK)  
          ENDDO
          TMIX=TMIX/DPTHMX
          QMIX=QMIX/DPTHMX
          ES=ALIQ*EXP((TMIX*BLIQ-CLIQ)/(TMIX-DLIQ))
          QSS=0.622*ES/(PMIX-ES)
!     
!...REMOVE SUPERSATURATION FOR DIAGNOSTIC PURPOSES, IF NECESSARY...
!     
          IF(QMIX.GT.QSS)THEN
            RL=XLV0-XLV1*TMIX
            CPM=CP*(1.+0.887*QMIX)
            DSSDT=QSS*(CLIQ-BLIQ*DLIQ)/((TMIX-DLIQ)*(TMIX-DLIQ))
            DQ=(QMIX-QSS)/(1.+RL*DSSDT/CPM)
            TMIX=TMIX+RL/CP*DQ
            QMIX=QMIX-DQ
            TLCL=TMIX
          ELSE
            QMIX=AMAX1(QMIX,0.)
            EMIX=QMIX*PMIX/(0.622+QMIX)
            astrt=1.e-3
            binc=0.075
            a1=emix/aliq
            tp=(a1-astrt)/binc
            indlu=int(tp)+1
            value=(indlu-1)*binc+astrt
            aintrp=(a1-value)/binc
            tlog=aintrp*alu(indlu+1)+(1-aintrp)*alu(indlu)
            TDPT=(CLIQ-DLIQ*TLOG)/(BLIQ-TLOG)
            TLCL=TDPT-(.212+1.571E-3*(TDPT-T00)-4.36E-4*(TMIX-T00))*(TMIX-TDPT)
            TLCL=AMIN1(TLCL,TMIX)
          ENDIF
          TVLCL=TLCL*(1.+0.608*QMIX)
          ZLCL = ZMIX+(TLCL-TMIX)/GDRY
          DO NK = LC,KL
            KLCL=NK
            IF(ZLCL.LE.kw_z0(islot,NK))THEN
              EXIT 
            ENDIF
          ENDDO
          K=KLCL-1
          DLP=(ZLCL-kw_z0(islot,K))/(kw_z0(islot,KLCL)-kw_z0(islot,K))
!     
!...ESTIMATE ENVIRONMENTAL TEMPERATURE AND MIXING RATIO AT THE LCL...
!     
          TENV=kw_tg(islot,K)+(kw_tg(islot,KLCL)-kw_tg(islot,K))*DLP
          QENV=kw_qg(islot,K)+(kw_qg(islot,KLCL)-kw_qg(islot,K))*DLP
          TVEN=TENV*(1.+0.608*QENV)
          PLCL=kw_p0(islot,K)+(kw_p0(islot,KLCL)-kw_p0(islot,K))*DLP
          kw_theteu(islot,K)=TMIX*(1.E5/PMIX)**(0.2854*(1.-0.28*QMIX))*             &
                  EXP((3374.6525/TLCL-2.5403)*QMIX*(1.+0.81*QMIX))
!     
!...COMPUTE ADJUSTED ABE(ABEG).
!     
          ABEG=0.
          DO NK=K,LTOPM1
            NK1=NK+1
            kw_theteu(islot,NK1) = kw_theteu(islot,NK)
!
            call tpmix2dd(kw_p0(islot,nk1),kw_theteu(islot,nk1),kw_tgu(islot,nk1),kw_qgu(islot,nk1),i,j)
!
            kw_tvqu(islot,NK1)=kw_tgu(islot,NK1)*(1.+0.608*kw_qgu(islot,NK1)-kw_qliq(islot,NK1)-kw_qice(islot,NK1))
            IF(NK.EQ.K)THEN
              DZZ=kw_z0(islot,KLCL)-ZLCL
              DILBE=((TVLCL+kw_tvqu(islot,NK1))/(TVEN+kw_tvg(islot,NK1))-1.)*DZZ
            ELSE
              DZZ=kw_dza(islot,NK)
              DILBE=((kw_tvqu(islot,NK)+kw_tvqu(islot,NK1))/(kw_tvg(islot,NK)+kw_tvg(islot,NK1))-1.)*DZZ
            ENDIF
            IF(DILBE.GT.0.)ABEG=ABEG+DILBE*G
!
!...DILUTE BY ENTRAINMENT BY THE RATE AS ORIGINAL UPDRAFT...
!
            CALL ENVIRTHT(kw_p0(islot,NK1),kw_tg(islot,NK1),kw_qg(islot,NK1),kw_thteeg(islot,NK1),ALIQ,BLIQ,CLIQ,DLIQ)
            kw_theteu(islot,NK1)=kw_theteu(islot,NK1)*kw_ddilfrc(islot,NK1)+kw_thteeg(islot,NK1)*(1.-kw_ddilfrc(islot,NK1))
          ENDDO
!     
!...ASSUME AT LEAST 90% OF CAPE (ABE) IS REMOVED BY CONVECTION DURING
!...THE PERIOD TIMEC...
!     
          IF(NOITR.EQ.1)THEN
!         write(98,*)' '
!         write(98,*)'TAU, I, J, =',NTSD,I,J
!         WRITE(98,1060)FABE
!          GOTO 265
          EXIT iter
          ENDIF
          DABE=AMAX1(ABE-ABEG,0.1*ABE)
          FABE=ABEG/ABE
          IF(FABE.GT.1. .and. ISHALL.EQ.0)THEN
!          WRITE(98,*)'UPDRAFT/DOWNDRAFT COUPLET INCREASES CAPE AT THIS
!     *GRID POINT; NO CONVECTION ALLOWED!'
             !BSINGH - For WRFCuP scheme
             !BSINGH - Improvised based on the following reason
             !Before every "RETURN" statement assign ishall=2
             ! wig, 29-Aug-2006: Indicate no convection occurred in ishall.
             ishall = 2
             !BSINGH -ENDS
            RETURN  
          ENDIF
          IF(NCOUNT.NE.1)THEN
            IF(ABS(AINC-AINCOLD).LT.0.0001)THEN
              NOITR=1
              AINC=AINCOLD
              CYCLE iter
            ENDIF
            DFDA=(FABE-FABEOLD)/(AINC-AINCOLD)
            IF(DFDA.GT.0.)THEN
              NOITR=1
              AINC=AINCOLD
              CYCLE iter
            ENDIF
          ENDIF
          AINCOLD=AINC
          FABEOLD=FABE
          IF(AINC/AINCMX.GT.0.999.AND.FABE.GT.1.05-STAB)THEN
!           write(98,*)' '
!           write(98,*)'TAU, I, J, =',NTSD,I,J
!           WRITE(98,1055)FABE
!            GOTO 265
            EXIT
          ENDIF
          IF((FABE.LE.1.05-STAB.AND.FABE.GE.0.95-STAB) .or. NCOUNT.EQ.10)THEN
            EXIT iter
          ELSE
            IF(NCOUNT.GT.10)THEN
!             write(98,*)' '
!             write(98,*)'TAU, I, J, =',NTSD,I,J
!             WRITE(98,1060)FABE
!             GOTO 265
              EXIT
            ENDIF
!     
!...IF MORE THAN 10% OF THE ORIGINAL CAPE REMAINS, INCREASE THE CONVECTIVE
!...MASS FLUX BY THE FACTOR AINC:
!     
            IF(FABE.EQ.0.)THEN
              AINC=AINC*0.5
            ELSE
              IF(DABE.LT.1.e-4)THEN
                NOITR=1
                AINC=AINCOLD
                CYCLE iter
              ELSE
                AINC=AINC*STAB*ABE/DABE
              ENDIF
            ENDIF
!           AINC=AMIN1(AINCMX,AINC)
            AINC=AMIN1(AINCMX,AINC)
!...IF AINC BECOMES VERY SMALL, EFFECTS OF CONVECTION ! JSK MODS
!...WILL BE MINIMAL SO JUST IGNORE IT...              ! JSK MODS
            IF(AINC.LT.0.05)then
               !BSINGH - For WRFCuP scheme
               !BSINGH - Improvised based on the following reason
               !Before every "RETURN" statement assign ishall=2
               ! wig, 29-Aug-2006: Indicate no convection occurred in ishall.
               ishall = 2
               !BSINGH -ENDS

              RETURN                          ! JSK MODS
            ENDIF
!            AINC=AMAX1(AINC,0.05)                        ! JSK MODS
            TDER=TDER2*AINC
            PPTFLX=PPTFL2*AINC
!           IF (XTIME.LT.10.)THEN
!           WRITE(98,1080)LFS,LDB,LDT,TIMEC,TADVEC,NSTEP,NCOUNT,
!          *              FABEOLD,AINCOLD 
!           ENDIF
            DO NK=1,LTOP
              kw_umf(islot,NK)=kw_umf2(islot,NK)*AINC
              kw_dmf(islot,NK)=kw_dmf2(islot,NK)*AINC
              kw_detlq(islot,NK)=kw_detlq2(islot,NK)*AINC
              kw_detic(islot,NK)=kw_detic2(islot,NK)*AINC
              kw_udr(islot,NK)=kw_udr2(islot,NK)*AINC
              kw_uer(islot,NK)=kw_uer2(islot,NK)*AINC
              kw_der(islot,NK)=kw_der2(islot,NK)*AINC
              kw_ddr(islot,NK)=kw_ddr2(islot,NK)*AINC
            ENDDO
!     
!...GO BACK UP FOR ANOTHER ITERATION...
!     
          ENDIF
        ENDDO iter
!ckay
! get the cloud fraction for layer NK+1=NK1
        IF(ISHALL.EQ.1) THEN
          DO NK=KLCL-1, LTOP1
            UMF_new = kw_umf(islot,NK)/DXSQ
            xcldfra = 0.07*alog(1.+(500.*UMF_new))
            xcldfra = amax1(0.01,xcldfra)
            cldfra_sh_KF(I,NK,J) = amin1(0.2,xcldfra)
          ENDDO
        ELSE 
          DO NK=KLCL-1, LTOP1
            UMF_new = kw_umf(islot,NK)/DXSQ
            xcldfra = 0.14*alog(1.+(500.*UMF_new))
            xcldfra = amax1(0.01,xcldfra)
            cldfra_dp_KF(I,NK,J) = amin1(0.6,xcldfra)
          ENDDO
        ENDIF

!kf_edrates
!Save up/down entrainment/detrainment rates as 3D variables
        IF (KF_EDRATES == 1) THEN
           DO NK=1,LTOP
             UDR_KF(I,NK,J)=kw_udr(islot,NK)
             DDR_KF(I,NK,J)=kw_ddr(islot,NK)
             UER_KF(I,NK,J)=kw_uer(islot,NK)
             DER_KF(I,NK,J)=kw_der(islot,NK)
           ENDDO
        ENDIF
!     
!...COMPUTE HYDROMETEOR TENDENCIES AS IS DONE FOR T, QV...
!     
!...FRC2 IS THE FRACTION OF TOTAL CONDENSATE      !  PPT FB MODS
!...GENERATED THAT GOES INTO PRECIPITIATION       !  PPT FB MODS
!
!  Redistribute hydormeteors according to the final mass-flux values:
!
        IF(CPR.GT.0.)THEN 
          FRC2=PPTFLX/(CPR*AINC)                    !  PPT FB MODS
        ELSE
           FRC2=0.
        ENDIF
        DO NK=1,LTOP
          kw_qlpa(islot,NK)=kw_ql0(islot,NK)
          kw_qipa(islot,NK)=kw_qi0(islot,NK)
          kw_qrpa(islot,NK)=kw_qr0(islot,NK)
          kw_qspa(islot,NK)=kw_qs0(islot,NK)
          kw_rainfb(islot,NK)=kw_pptliq(islot,NK)*AINC*FBFRC*FRC2   !  PPT FB MODS
          kw_snowfb(islot,NK)=kw_pptice(islot,NK)*AINC*FBFRC*FRC2   !  PPT FB MODS
        ENDDO
        DO NTC=1,NSTEP
!     
!...ASSIGN HYDROMETEORS CONCENTRATIONS AT THE TOP AND BOTTOM OF EACH LAYER
!...BASED ON THE SIGN OF OMEGA...
!     
          DO NK=1,LTOP
            kw_qlfxin(islot,NK)=0.
            kw_qlfxout(islot,NK)=0.
            kw_qifxin(islot,NK)=0.
            kw_qifxout(islot,NK)=0.
            kw_qrfxin(islot,NK)=0.
            kw_qrfxout(islot,NK)=0.
            kw_qsfxin(islot,NK)=0.
            kw_qsfxout(islot,NK)=0.
          ENDDO   
          DO NK=2,LTOP
            IF(kw_omg(islot,NK).LE.0.)THEN
              kw_qlfxin(islot,NK)=-kw_fxm(islot,NK)*kw_qlpa(islot,NK-1)
              kw_qifxin(islot,NK)=-kw_fxm(islot,NK)*kw_qipa(islot,NK-1)
              kw_qrfxin(islot,NK)=-kw_fxm(islot,NK)*kw_qrpa(islot,NK-1)
              kw_qsfxin(islot,NK)=-kw_fxm(islot,NK)*kw_qspa(islot,NK-1)
              kw_qlfxout(islot,NK-1)=kw_qlfxout(islot,NK-1)+kw_qlfxin(islot,NK)
              kw_qifxout(islot,NK-1)=kw_qifxout(islot,NK-1)+kw_qifxin(islot,NK)
              kw_qrfxout(islot,NK-1)=kw_qrfxout(islot,NK-1)+kw_qrfxin(islot,NK)
              kw_qsfxout(islot,NK-1)=kw_qsfxout(islot,NK-1)+kw_qsfxin(islot,NK)
            ELSE
              kw_qlfxout(islot,NK)=kw_fxm(islot,NK)*kw_qlpa(islot,NK)
              kw_qifxout(islot,NK)=kw_fxm(islot,NK)*kw_qipa(islot,NK)
              kw_qrfxout(islot,NK)=kw_fxm(islot,NK)*kw_qrpa(islot,NK)
              kw_qsfxout(islot,NK)=kw_fxm(islot,NK)*kw_qspa(islot,NK)
              kw_qlfxin(islot,NK-1)=kw_qlfxin(islot,NK-1)+kw_qlfxout(islot,NK)
              kw_qifxin(islot,NK-1)=kw_qifxin(islot,NK-1)+kw_qifxout(islot,NK)
              kw_qrfxin(islot,NK-1)=kw_qrfxin(islot,NK-1)+kw_qrfxout(islot,NK)
              kw_qsfxin(islot,NK-1)=kw_qsfxin(islot,NK-1)+kw_qsfxout(islot,NK)
            ENDIF
          ENDDO   
!     
!...UPDATE THE HYDROMETEOR CONCENTRATION VALUES AT EACH LEVEL...
!     
          DO NK=1,LTOP
            kw_qlpa(islot,NK)=kw_qlpa(islot,NK)+(kw_qlfxin(islot,NK)+kw_detlq(islot,NK)-kw_qlfxout(islot, &
              NK))*DTIME*kw_emsd(islot,NK)
            kw_qipa(islot,NK)=kw_qipa(islot,NK)+(kw_qifxin(islot,NK)+kw_detic(islot,NK)-kw_qifxout(islot, &
              NK))*DTIME*kw_emsd(islot,NK)
            kw_qrpa(islot,NK)=kw_qrpa(islot,NK)+(kw_qrfxin(islot,NK)-kw_qrfxout(islot,NK)+kw_rainfb(islot, &
              NK))*DTIME*kw_emsd(islot,NK)         !  PPT FB MODS
            kw_qspa(islot,NK)=kw_qspa(islot,NK)+(kw_qsfxin(islot,NK)-kw_qsfxout(islot,NK)+kw_snowfb(islot, &
              NK))*DTIME*kw_emsd(islot,NK)         !  PPT FB MODS
          ENDDO     
        ENDDO
        DO NK=1,LTOP
          kw_qlg(islot,NK)=kw_qlpa(islot,NK)
          kw_qig(islot,NK)=kw_qipa(islot,NK)
          kw_qrg(islot,NK)=kw_qrpa(islot,NK)
          kw_qsg(islot,NK)=kw_qspa(islot,NK)
        ENDDO   

!kf_edrates
!Save convective timescale (TIMEC) as 2D variable
        IF (KF_EDRATES == 1) THEN
           TIMEC_KF(I,J)=TIMEC
        ENDIF
!
!...CLEAN THINGS UP, CALCULATE CONVECTIVE FEEDBACK TENDENCIES FOR THIS
!...GRID POINT...
!     
!     IF (XTIME.LT.10.)THEN
!     WRITE(98,1080)LFS,LDB,LDT,TIMEC,TADVEC,NSTEP,NCOUNT,FABE,AINC 
!     ENDIF
       IF (IPRNT) THEN
          kferr = 2
          RETURN
       ENDIF
!         WRITE(98,1080)LFS,LDB,LDT,TIMEC,TADVEC,NSTEP,NCOUNT,FABE,AINC
!        flush(98)   
!     
!...SEND FINAL PARAMETERIZED VALUES TO OUTPUT FILES...
!     
!297   IF(IPRNT)then 
!    if(I.eq.16 .and. J.eq.41)then
!      IF(ISTOP.EQ.1)THEN
!        write(98,*)'At t(h), I, J =',float(NTSD)*72./3600.,I,J
!      ENDIF
!!!!! HERE !!!!!!!
!          flush(98)
!     
!...IF CALCULATIONS ABOVE SHOW AN ERROR IN THE MASS BUDGET, PRINT OUT A
!...TO BE USED LATER FOR DIAGNOSTIC PURPOSES, THEN ABORT RUN...
!     
!         IF(ISTOP.EQ.1 .or. ISHALL.EQ.1)THEN

!         IF(ISHALL.NE.1)THEN
!            write(98,4421)i,j,iyr,imo,idy,ihr,imn
!           write(98)i,j,iyr,imo,idy,ihr,imn,kl
! 4421       format(7i4)
!            write(98,4422)kl
! 4422       format(i6) 
!             write(98) p0,t0,q0,u0,v0,w0,dp,tke
!           WRITE(98,1115)Z0(K),P0(K)/100.,T0(K)-273.16,Q0(K)*1000.,
!    *               U0(K),V0(K),DP(K)/100.,W0AVG(I,J,K)
!         ENDIF
        CNDTNF=(1.-kw_eqfrc(islot,LFS))*(kw_qliq(islot,LFS)+kw_qice(islot,LFS))*kw_dmf(islot,LFS)
        PRATEC(I,J)=PPTFLX*(1.-FBFRC)/DXSQ
        RAINCV(I,J)=DT*PRATEC(I,J)     !  PPT FB MODS
!        RAINCV(I,J)=.1*.5*DT*PPTFLX/DXSQ               !  PPT FB MODS
!         RNC=0.1*TIMEC*PPTFLX/DXSQ
        RNC=RAINCV(I,J)*NIC

!     WRITE(98,1095)CPR*AINC,TDER+PPTFLX+CNDTNF
!     
!  EVALUATE MOISTURE BUDGET...
!     

        QINIT=0.
        QFNL=0.
        DPT=0.
        DO 315 NK=1,LTOP
          DPT=DPT+kw_dp(islot,NK)
          QINIT=QINIT+kw_q0(islot,NK)*kw_ems(islot,NK)
          QFNL=QFNL+kw_qg(islot,NK)*kw_ems(islot,NK)
          QFNL=QFNL+(kw_qlg(islot,NK)+kw_qig(islot,NK)+kw_qrg(islot,NK)+kw_qsg(islot,NK))*kw_ems(islot,NK)
  315   CONTINUE
        QFNL=QFNL+PPTFLX*TIMEC*(1.-FBFRC)       !  PPT FB MODS
!        QFNL=QFNL+PPTFLX*TIMEC                 !  PPT FB MODS
        ERR2=(QFNL-QINIT)*100./QINIT
      IF(ABS(ERR2).GT.0.05 .AND. ISTOP.EQ.0)THEN 
!       write(99,*)'!!!!!!!! MOISTURE BUDGET ERROR IN KFPARA !!!'
!       WRITE(99,1110)QINIT,QFNL,ERR2
        IPRNT=.TRUE.
        ISTOP=1
!             write(99,4455) p0(k)/100.,t0(k)-273.16,q0(k)*1000.,       &
!                      u0(k),v0(k),W0AVG1D(K),dp(k)
!             write(98) p0,t0,q0,u0,v0,w0,dp,tke
!           WRITE(98,1115)P0(K)/100.,T0(K)-273.16,Q0(K)*1000.,          &
!                    U0(K),V0(K),W0AVG1D(K),dp(k)/100.,tke(k)
!           flush(98)

!        GOTO 297
!         STOP 'QVERR'
      ENDIF
        IF(PPTFLX.GT.0.)THEN
          RELERR=ERR2*QINIT/(PPTFLX*TIMEC)
        ELSE
          RELERR=0.
        ENDIF
!     
!...FEEDBACK TO RESOLVABLE SCALE TENDENCIES.
!     
!...IF THE ADVECTIVE TIME PERIOD (TADVEC) IS LESS THAN SPECIFIED MINIMUM
!...TIMEC, ALLOW FEEDBACK TO OCCUR ONLY DURING TADVEC...
!     
        IF(TADVEC.LT.TIMEC)NIC=NINT(TADVEC/DT)
        NCA(I,J) = REAL(NIC)*DT
        IF(ISHALL.EQ.1)THEN
           TIMEC = 2400.
           NCA(I,J) = CUDT*60.
           NSHALL = NSHALL+1
        ENDIF

        DO K=1,KX
!         IF(IMOIST(INEST).NE.2)THEN
!
!...IF HYDROMETEORS ARE NOT ALLOWED, THEY MUST BE EVAPORATED OR SUBLIMATED
!...AND FED BACK AS VAPOR, ALONG WITH ASSOCIATED CHANGES IN TEMPERATURE.
!...NOTE:  THIS WILL INTRODUCE CHANGES IN THE CONVECTIVE TEMPERATURE AND
!...WATER VAPOR FEEDBACK TENDENCIES AND MAY LEAD TO SUPERSATURATED VALUE
!...OF QG...
!
!           RLC=XLV0-XLV1*TG(K)
!           RLS=XLS0-XLS1*TG(K)
!           CPM=CP*(1.+0.887*QG(K))
!           TG(K)=TG(K)-(RLC*(QLG(K)+QRG(K))+RLS*(QIG(K)+QSG(K)))/CPM
!           QG(K)=QG(K)+(QLG(K)+QRG(K)+QIG(K)+QSG(K))
!           DQLDT(I,J,NK)=0.
!           DQIDT(I,J,NK)=0.
!           DQRDT(I,J,NK)=0.
!           DQSDT(I,J,NK)=0.
!         ELSE
!
!...IF ICE PHASE IS NOT ALLOWED, MELT ALL FROZEN HYDROMETEORS...
!
          IF(warm_rain)THEN

            CPM=CP*(1.+0.887*kw_qg(islot,K))
            kw_tg(islot,K)=kw_tg(islot,K)-(kw_qig(islot,K)+kw_qsg(islot,K))*RLF/CPM
            kw_dqcdt(islot,K)=(kw_qlg(islot,K)+kw_qig(islot,K)-kw_ql0(islot,K)-kw_qi0(islot,K))/TIMEC
            kw_dqidt(islot,K)=0.
            kw_dqrdt(islot,K)=(kw_qrg(islot,K)+kw_qsg(islot,K)-kw_qr0(islot,K)-kw_qs0(islot,K))/TIMEC
            kw_dqsdt(islot,K)=0.
          ELSEIF(.NOT. F_QS)THEN
!
!...IF ICE PHASE IS ALLOWED, BUT MIXED PHASE IS NOT, MELT FROZEN HYDROMETEORS
!...BELOW THE MELTING LEVEL, FREEZE LIQUID WATER ABOVE THE MELTING LEVEL
!
            CPM=CP*(1.+0.887*kw_qg(islot,K))
            IF(K.LE.ML)THEN
              kw_tg(islot,K)=kw_tg(islot,K)-(kw_qig(islot,K)+kw_qsg(islot,K))*RLF/CPM
            ELSEIF(K.GT.ML)THEN
              kw_tg(islot,K)=kw_tg(islot,K)+(kw_qlg(islot,K)+kw_qrg(islot,K))*RLF/CPM
            ENDIF
            kw_dqcdt(islot,K)=(kw_qlg(islot,K)+kw_qig(islot,K)-kw_ql0(islot,K)-kw_qi0(islot,K))/TIMEC
            kw_dqidt(islot,K)=0.
            kw_dqrdt(islot,K)=(kw_qrg(islot,K)+kw_qsg(islot,K)-kw_qr0(islot,K)-kw_qs0(islot,K))/TIMEC
            kw_dqsdt(islot,K)=0.
          ELSEIF(F_QS) THEN
!
!...IF MIXED PHASE HYDROMETEORS ARE ALLOWED, FEED BACK CONVECTIVE TENDENCIES
!...OF HYDROMETEORS DIRECTLY...
!
            kw_dqcdt(islot,K)=(kw_qlg(islot,K)-kw_ql0(islot,K))/TIMEC
            kw_dqsdt(islot,K)=(kw_qsg(islot,K)-kw_qs0(islot,K))/TIMEC
            kw_dqrdt(islot,K)=(kw_qrg(islot,K)-kw_qr0(islot,K))/TIMEC
            IF (F_QI) THEN
               kw_dqidt(islot,K)=(kw_qig(islot,K)-kw_qi0(islot,K))/TIMEC
            ELSE
               kw_dqsdt(islot,K)=kw_dqsdt(islot,K)+(kw_qig(islot,K)-kw_qi0(islot,K))/TIMEC
            ENDIF
          ELSE
!              PRINT *,'THIS COMBINATION OF IMOIST, IEXICE, IICE NOT ALLOWED!'
              kferr = 3
              RETURN
          ENDIF
          kw_dtdt(islot,K)=(kw_tg(islot,K)-kw_t0(islot,K))/TIMEC
          kw_dqdt(islot,K)=(kw_qg(islot,K)-kw_q0(islot,K))/TIMEC
        ENDDO
        PRATEC(I,J)=PPTFLX*(1.-FBFRC)/DXSQ
        RAINCV(I,J)=DT*PRATEC(I,J)
!        RAINCV(I,J)=.1*.5*DT*PPTFLX/DXSQ               !  PPT FB MODS
!         RNC=0.1*TIMEC*PPTFLX/DXSQ
        RNC=RAINCV(I,J)*NIC
!      write (98,909)I,J,RNC
!      write (6,909)I,J,RNC
!      WRITE(98,*)'at NTSD =',NTSD,',No. of KF points activated =',
!     *            NCCNT
!      flush(98)
!1055  FORMAT('*** DEGREE OF STABILIZATION =',F5.3,                  &
!      ', NO MORE MASS FLUX IS ALLOWED!')
!1060     FORMAT(' ITERATION DOES NOT CONVERGE TO GIVE THE SPECIFIED    &
!      &DEGREE OF STABILIZATION!  FABE= ',F6.4) 
! 1115 FORMAT (2X,F6.0,2X,F7.2,2X,F5.1,2X,F6.3,2(2X,F5.1),2X,F7.2,2X,F7.4)
!
!-----------------------------------------------------------------------
!--------------SAVE CLOUD TOP AND BOTTOM FOR RADIATION------------------
!-----------------------------------------------------------------------
!
      CUTOP(I,J)=REAL(LTOP)
      CUBOT(I,J)=REAL(LCL)
!
!-----------------------------------------------------------------------
   END SUBROUTINE  KF_eta_PARA
!********************************************************************
! ***********************************************************************
   SUBROUTINE TPMIX2(p,thes,tu,qu,qliq,qice,qnewlq,qnewic,XLV1,XLV0)
   !$acc routine seq
!
! Lookup table variables:
!     INTEGER, PARAMETER :: (KFNT=250,KFNP=220)
!     REAL, SAVE, DIMENSION(1:KFNT,1:KFNP) :: TTAB,QSTAB
!     REAL, SAVE, DIMENSION(1:KFNP) :: THE0K
!     REAL, SAVE, DIMENSION(1:200) :: ALU
!     REAL, SAVE :: RDPR,RDTHK,PLUTOP
! End of Lookup table variables:
!-----------------------------------------------------------------------
   IMPLICIT NONE
!-----------------------------------------------------------------------
   REAL,         INTENT(IN   )   :: P,THES,XLV1,XLV0
   REAL,         INTENT(OUT  )   :: QNEWLQ,QNEWIC
   REAL,         INTENT(INOUT)   :: TU,QU,QLIQ,QICE
   REAL    ::    TP,QQ,BTH,TTH,PP,T00,T10,T01,T11,Q00,Q10,Q01,Q11,          &
                 TEMP,QS,QNEW,DQ,QTOT,RLL,CPP
   INTEGER ::    IPTB,ITHTB
!-----------------------------------------------------------------------

!c******** LOOKUP TABLE VARIABLES... ****************************
!      parameter(kfnt=250,kfnp=220)
!c
!      COMMON/KFLUT/ ttab(kfnt,kfnp),qstab(kfnt,kfnp),the0k(kfnp),
!     *              alu(200),rdpr,rdthk,plutop 
!C*************************************************************** 
!c
!c***********************************************************************
!c     scaling pressure and tt table index                         
!c***********************************************************************
!c
      tp=(p-plutop)*rdpr
      qq=tp-aint(tp)
      iptb=int(tp)+1

!
!***********************************************************************
!              base and scaling factor for the                           
!***********************************************************************
!
!  scaling the and tt table index                                        
      bth=(the0k(iptb+1)-the0k(iptb))*qq+the0k(iptb)
      tth=(thes-bth)*rdthk
      pp   =tth-aint(tth)
      ithtb=int(tth)+1
!        flush(98)
!
      t00=ttab(ithtb  ,iptb  )
      t10=ttab(ithtb+1,iptb  )
      t01=ttab(ithtb  ,iptb+1)
      t11=ttab(ithtb+1,iptb+1)
!
      q00=qstab(ithtb  ,iptb  )
      q10=qstab(ithtb+1,iptb  )
      q01=qstab(ithtb  ,iptb+1)
      q11=qstab(ithtb+1,iptb+1)
!
!***********************************************************************
!              parcel temperature                                        
!***********************************************************************
!
      temp=(t00+(t10-t00)*pp+(t01-t00)*qq+(t00-t10-t01+t11)*pp*qq)
!
      qs=(q00+(q10-q00)*pp+(q01-q00)*qq+(q00-q10-q01+q11)*pp*qq)
!
      DQ=QS-QU
      IF(DQ.LE.0.)THEN
        QNEW=QU-QS
        QU=QS
      ELSE 
!
!   IF THE PARCEL IS SUBSATURATED, TEMPERATURE AND MIXING RATIO MUST BE
!   ADJUSTED...IF LIQUID WATER IS PRESENT, IT IS ALLOWED TO EVAPORATE
! 
        QNEW=0.
        QTOT=QLIQ+QICE
!
!   IF THERE IS ENOUGH LIQUID OR ICE TO SATURATE THE PARCEL, TEMP STAYS AT ITS
!   WET BULB VALUE, VAPOR MIXING RATIO IS AT SATURATED LEVEL, AND THE MIXING
!   RATIOS OF LIQUID AND ICE ARE ADJUSTED TO MAKE UP THE ORIGINAL SATURATION
!   DEFICIT... OTHERWISE, ANY AVAILABLE LIQ OR ICE VAPORIZES AND APPROPRIATE
!   ADJUSTMENTS TO PARCEL TEMP; VAPOR, LIQUID, AND ICE MIXING RATIOS ARE MADE.
!
!...subsaturated values only occur in calculations involving various mixtures of
!...updraft and environmental air for estimation of entrainment and detrainment.
!...For these purposes, assume that reasonable estimates can be given using 
!...liquid water saturation calculations only - i.e., ignore the effect of the
!...ice phase in this process only...will not affect conservative properties...
!
        IF(QTOT.GE.DQ)THEN
          qliq=qliq-dq*qliq/(qtot+1.e-10)
          qice=qice-dq*qice/(qtot+1.e-10)
          QU=QS
        ELSE
          RLL=XLV0-XLV1*TEMP
          CPP=1004.5*(1.+0.89*QU)
          IF(QTOT.LT.1.E-10)THEN
!
!...IF NO LIQUID WATER OR ICE IS AVAILABLE, TEMPERATURE IS GIVEN BY:
            TEMP=TEMP+RLL*(DQ/(1.+DQ))/CPP
          ELSE
!
!...IF SOME LIQ WATER/ICE IS AVAILABLE, BUT NOT ENOUGH TO ACHIEVE SATURATION,
!   THE TEMPERATURE IS GIVEN BY:
!
            TEMP=TEMP+RLL*((DQ-QTOT)/(1+DQ-QTOT))/CPP
            QU=QU+QTOT
            QTOT=0.
            QLIQ=0.
            QICE=0.
          ENDIF
        ENDIF
      ENDIF
      TU=TEMP
      qnewlq=qnew
      qnewic=0.
!
   END SUBROUTINE TPMIX2
!******************************************************************************
      SUBROUTINE DTFRZNEW(TU,P,THTEU,QU,QFRZ,QICE,ALIQ,BLIQ,CLIQ,DLIQ)
   !$acc routine seq
!-----------------------------------------------------------------------
   IMPLICIT NONE
!-----------------------------------------------------------------------
   REAL,         INTENT(IN   )   :: P,QFRZ,ALIQ,BLIQ,CLIQ,DLIQ
   REAL,         INTENT(INOUT)   :: TU,THTEU,QU,QICE
   REAL    ::    RLC,RLS,RLF,CPP,A,DTFRZ,ES,QS,DQEVAP,PII
!-----------------------------------------------------------------------
!
!...ALLOW THE FREEZING OF LIQUID WATER IN THE UPDRAFT TO PROCEED AS AN 
!...APPROXIMATELY LINEAR FUNCTION OF TEMPERATURE IN THE TEMPERATURE RANGE 
!...TTFRZ TO TBFRZ...
!...FOR COLDER TEMPERATURES, FREEZE ALL LIQUID WATER...
!...THERMODYNAMIC PROPERTIES ARE STILL CALCULATED WITH RESPECT TO LIQUID WATER
!...TO ALLOW THE USE OF LOOKUP TABLE TO EXTRACT TMP FROM THETAE...
!
      RLC=2.5E6-2369.276*(TU-273.16)
      RLS=2833922.-259.532*(TU-273.16)
      RLF=RLS-RLC
      CPP=1004.5*(1.+0.89*QU)
!
!  A = D(es)/DT IS THAT CALCULATED FROM BUCK (1981) EMPERICAL FORMULAS
!  FOR SATURATION VAPOR PRESSURE...
!
      A=(CLIQ-BLIQ*DLIQ)/((TU-DLIQ)*(TU-DLIQ))
      DTFRZ = RLF*QFRZ/(CPP+RLS*QU*A)
      TU = TU+DTFRZ
      
      ES = ALIQ*EXP((BLIQ*TU-CLIQ)/(TU-DLIQ))
      QS = ES*0.622/(P-ES)
!
!...FREEZING WARMS THE AIR AND IT BECOMES UNSATURATED...ASSUME THAT SOME OF THE 
!...LIQUID WATER THAT IS AVAILABLE FOR FREEZING EVAPORATES TO MAINTAIN SATURA-
!...TION...SINCE THIS WATER HAS ALREADY BEEN TRANSFERRED TO THE ICE CATEGORY,
!...SUBTRACT IT FROM ICE CONCENTRATION, THEN SET UPDRAFT MIXING RATIO AT THE NEW
!...TEMPERATURE TO THE SATURATION VALUE...
!
      DQEVAP = QS-QU
      QICE = QICE-DQEVAP
      QU = QU+DQEVAP
      PII=(1.E5/P)**(0.2854*(1.-0.28*QU))
      THTEU=TU*PII*EXP((3374.6525/TU-2.5403)*QU*(1.+0.81*QU))
!
   END SUBROUTINE DTFRZNEW
! --------------------------------------------------------------------------------

      SUBROUTINE CONDLOAD(QLIQ,QICE,WTW,DZ,BOTERM,ENTERM,RATE,QNEWLQ,           &
                          QNEWIC,QLQOUT,QICOUT,G)
   !$acc routine seq

!-----------------------------------------------------------------------
   IMPLICIT NONE
!-----------------------------------------------------------------------
!  9/18/88...THIS PRECIPITATION FALLOUT SCHEME IS BASED ON THE SCHEME US
!  BY OGURA AND CHO (1973).  LIQUID WATER FALLOUT FROM A PARCEL IS CAL-
!  CULATED USING THE EQUATION DQ=-RATE*Q*DT, BUT TO SIMULATE A QUASI-
!  CONTINUOUS PROCESS, AND TO ELIMINATE A DEPENDENCY ON VERTICAL
!  RESOLUTION THIS IS EXPRESSED AS Q=Q*EXP(-RATE*DZ).

      REAL, INTENT(IN   )   :: G
      REAL, INTENT(IN   )   :: DZ,BOTERM,ENTERM,RATE
      REAL, INTENT(INOUT)   :: QLQOUT,QICOUT,WTW,QLIQ,QICE,QNEWLQ,QNEWIC
      REAL :: QTOT,QNEW,QEST,G1,WAVG,CONV,RATIO3,OLDQ,RATIO4,DQ,PPTDRG
!
      QTOT=QLIQ+QICE                                                    
      QNEW=QNEWLQ+QNEWIC                                                
!                                                                       
!  ESTIMATE THE VERTICAL VELOCITY SO THAT AN AVERAGE VERTICAL VELOCITY 
!  BE CALCULATED TO ESTIMATE THE TIME REQUIRED FOR ASCENT BETWEEN MODEL 
!  LEVELS...                                                            
!                                                                       
      QEST=0.5*(QTOT+QNEW)                                              
      G1=WTW+BOTERM-ENTERM-2.*G*DZ*QEST/1.5                             
      IF(G1.LT.0.0)G1=0.                                                
      WAVG=0.5*(SQRT(WTW)+SQRT(G1))                                      
      CONV=RATE*DZ/WAVG               ! KF90  Eq. 9
!                                                                       
!  RATIO3 IS THE FRACTION OF LIQUID WATER IN FRESH CONDENSATE, RATIO4 IS
!  THE FRACTION OF LIQUID WATER IN THE TOTAL AMOUNT OF CONDENSATE INVOLV
!  IN THE PRECIPITATION PROCESS - NOTE THAT ONLY 60% OF THE FRESH CONDEN
!  SATE IS IS ALLOWED TO PARTICIPATE IN THE CONVERSION PROCESS...       
!                                                                       
      RATIO3=QNEWLQ/(QNEW+1.E-8)                                       
!     OLDQ=QTOT                                                         
      QTOT=QTOT+0.6*QNEW                                                
      OLDQ=QTOT                                                         
      RATIO4=(0.6*QNEWLQ+QLIQ)/(QTOT+1.E-8)                            
      QTOT=QTOT*EXP(-CONV)            ! KF90  Eq. 9                                              
!                                                                       
!  DETERMINE THE AMOUNT OF PRECIPITATION THAT FALLS OUT OF THE UPDRAFT  
!  PARCEL AT THIS LEVEL...                                              
!                                                                       
      DQ=OLDQ-QTOT                                                      
      QLQOUT=RATIO4*DQ                                                  
      QICOUT=(1.-RATIO4)*DQ                                             
!                                                                       
!  ESTIMATE THE MEAN LOAD OF CONDENSATE ON THE UPDRAFT IN THE LAYER, CAL
!  LATE VERTICAL VELOCITY                                               
!                                                                       
      PPTDRG=0.5*(OLDQ+QTOT-0.2*QNEW)                                   
      WTW=WTW+BOTERM-ENTERM-2.*G*DZ*PPTDRG/1.5                          
      IF(ABS(WTW).LT.1.E-4)WTW=1.E-4
!                                                                       
!  DETERMINE THE NEW LIQUID WATER AND ICE CONCENTRATIONS INCLUDING LOSSE
!  DUE TO PRECIPITATION AND GAINS FROM CONDENSATION...                  
!                                                                       
      QLIQ=RATIO4*QTOT+RATIO3*0.4*QNEW                                  
      QICE=(1.-RATIO4)*QTOT+(1.-RATIO3)*0.4*QNEW                        
      QNEWLQ=0.                                                         
      QNEWIC=0.                                                         

   END SUBROUTINE CONDLOAD

! ----------------------------------------------------------------------
   SUBROUTINE PROF5(EQ,EE,UD)                                        
   !$acc routine seq
!
!***********************************************************************
!*****    GAUSSIAN TYPE MIXING PROFILE....******************************
!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
!  THIS SUBROUTINE INTEGRATES THE AREA UNDER THE CURVE IN THE GAUSSIAN  
!  DISTRIBUTION...THE NUMERICAL APPROXIMATION TO THE INTEGRAL IS TAKEN FROM
!  "HANDBOOK OF MATHEMATICAL FUNCTIONS WITH FORMULAS, GRAPHS AND MATHEMATICS TABLES"
!  ED. BY ABRAMOWITZ AND STEGUN, NATL BUREAU OF STANDARDS APPLIED
!  MATHEMATICS SERIES.  JUNE, 1964., MAY, 1968.                         
!                                     JACK KAIN                         
!                                     7/6/89                            
!  Solves for KF90 Eq. 2
!
!CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
!-----------------------------------------------------------------------
   IMPLICIT NONE
!-----------------------------------------------------------------------
   REAL,         INTENT(IN   )   :: EQ
   REAL,         INTENT(INOUT)   :: EE,UD
   REAL ::       X,Y,EY,E45,T1,T2,C1,C2

      REAL, PARAMETER :: SQRT2P=2.506628, A1=0.4361836, A2=-0.1201676, &
                         A3=0.9372980, P=0.33267, SIGMA=0.166666667, FE=0.202765151
      X=(EQ-0.5)/SIGMA                                                  
      Y=6.*EQ-3.                                                        
      EY=EXP(Y*Y/(-2))                                                  
      E45=EXP(-4.5)                                                     
      T2=1./(1.+P*ABS(Y))                                               
      T1=0.500498                                                       
      C1=A1*T1+A2*T1*T1+A3*T1*T1*T1                                     
      C2=A1*T2+A2*T2*T2+A3*T2*T2*T2                                     
      IF(Y.GE.0.)THEN                                                   
        EE=SIGMA*(0.5*(SQRT2P-E45*C1-EY*C2)+SIGMA*(E45-EY))-E45*EQ*EQ/2.
        UD=SIGMA*(0.5*(EY*C2-E45*C1)+SIGMA*(E45-EY))-E45*(0.5+EQ*EQ/2.-    &
           EQ)                                                          
      ELSE                                                              
        EE=SIGMA*(0.5*(EY*C2-E45*C1)+SIGMA*(E45-EY))-E45*EQ*EQ/2.       
        UD=SIGMA*(0.5*(SQRT2P-E45*C1-EY*C2)+SIGMA*(E45-EY))-E45*(0.5+EQ*   &
           EQ/2.-EQ)                                                    
      ENDIF                                                             
      EE=EE/FE                                                          
      UD=UD/FE                                                          

   END SUBROUTINE PROF5

! ------------------------------------------------------------------------
   SUBROUTINE TPMIX2DD(p,thes,ts,qs,i,j)
   !$acc routine seq
!
! Lookup table variables:
!     INTEGER, PARAMETER :: (KFNT=250,KFNP=220)
!     REAL, SAVE, DIMENSION(1:KFNT,1:KFNP) :: TTAB,QSTAB
!     REAL, SAVE, DIMENSION(1:KFNP) :: THE0K
!     REAL, SAVE, DIMENSION(1:200) :: ALU
!     REAL, SAVE :: RDPR,RDTHK,PLUTOP
! End of Lookup table variables:
!-----------------------------------------------------------------------
   IMPLICIT NONE
!-----------------------------------------------------------------------
   REAL,         INTENT(IN   )   :: P,THES
   REAL,         INTENT(INOUT)   :: TS,QS
   INTEGER,      INTENT(IN   )   :: i,j     ! avail for debugging
   REAL    ::    TP,QQ,BTH,TTH,PP,T00,T10,T01,T11,Q00,Q10,Q01,Q11
   INTEGER ::    IPTB,ITHTB
!-----------------------------------------------------------------------

!
!******** LOOKUP TABLE VARIABLES (F77 format)... ****************************
!     parameter(kfnt=250,kfnp=220)
!
!     COMMON/KFLUT/ ttab(kfnt,kfnp),qstab(kfnt,kfnp),the0k(kfnp),        &
!                   alu(200),rdpr,rdthk,plutop 
!*************************************************************** 
!
!***********************************************************************
!     scaling pressure and tt table index                         
!***********************************************************************
!
      tp=(p-plutop)*rdpr
      qq=tp-aint(tp)
      iptb=int(tp)+1
!
!***********************************************************************
!              base and scaling factor for the                           
!***********************************************************************
!
!  scaling the and tt table index                                        
      bth=(the0k(iptb+1)-the0k(iptb))*qq+the0k(iptb)
      tth=(thes-bth)*rdthk
      pp   =tth-aint(tth)
      ithtb=int(tth)+1
!
      t00=ttab(ithtb  ,iptb  )
      t10=ttab(ithtb+1,iptb  )
      t01=ttab(ithtb  ,iptb+1)
      t11=ttab(ithtb+1,iptb+1)
!
      q00=qstab(ithtb  ,iptb  )
      q10=qstab(ithtb+1,iptb  )
      q01=qstab(ithtb  ,iptb+1)
      q11=qstab(ithtb+1,iptb+1)
!
!***********************************************************************
!              parcel temperature and saturation mixing ratio                                        
!***********************************************************************
!
      ts=(t00+(t10-t00)*pp+(t01-t00)*qq+(t00-t10-t01+t11)*pp*qq)
!
      qs=(q00+(q10-q00)*pp+(q01-q00)*qq+(q00-q10-q01+q11)*pp*qq)
!
   END SUBROUTINE TPMIX2DD

! -----------------------------------------------------------------------
  SUBROUTINE ENVIRTHT(P1,T1,Q1,THT1,ALIQ,BLIQ,CLIQ,DLIQ)                       
   !$acc routine seq
!
!-----------------------------------------------------------------------
   IMPLICIT NONE
!-----------------------------------------------------------------------
   REAL,         INTENT(IN   )   :: P1,T1,Q1,ALIQ,BLIQ,CLIQ,DLIQ
   REAL,         INTENT(INOUT)   :: THT1
   REAL    ::    EE,TLOG,ASTRT,AINC,A1,TP,VALUE,AINTRP,TDPT,TSAT,THT
   INTEGER ::    INDLU
!-----------------------------------------------------------------------
      REAL, PARAMETER :: T00=273.16, P00=1.E5, C1=3374.6525, C2=2.5403, C3=3114.834, &
                         C4=0.278296, C5=1.0723E-3
!                                                                       
!  CALCULATE ENVIRONMENTAL EQUIVALENT POTENTIAL TEMPERATURE...          
!                                                                       
! NOTE: Calculations for mixed/ice phase no longer used...jsk 8/00
!        For example, KF90 Eq. 10 no longer used
!
      EE=Q1*P1/(0.622+Q1)                                             
!     TLOG=ALOG(EE/ALIQ)                                              
! ...calculate LOG term using lookup table...
!
      astrt=1.e-3
      ainc=0.075
      a1=ee/aliq
      tp=(a1-astrt)/ainc
      indlu=int(tp)+1
      value=(indlu-1)*ainc+astrt
      aintrp=(a1-value)/ainc
      tlog=aintrp*alu(indlu+1)+(1-aintrp)*alu(indlu)
!
      TDPT=(CLIQ-DLIQ*TLOG)/(BLIQ-TLOG)                               
      TSAT=TDPT-(.212+1.571E-3*(TDPT-T00)-4.36E-4*(T1-T00))*(T1-TDPT) 
      THT=T1*(P00/P1)**(0.2854*(1.-0.28*Q1))                          
      THT1=THT*EXP((C1/TSAT-C2)*Q1*(1.+0.81*Q1))                      
!
  END SUBROUTINE ENVIRTHT                                                              
! ***********************************************************************
!====================================================================
   SUBROUTINE kf_eta_init(RTHCUTEN,RQVCUTEN,RQCCUTEN,RQRCUTEN,      &
                     RQICUTEN,RQSCUTEN,NCA,W0AVG,P_QI,P_QS,         &
                     SVP1,SVP2,SVP3,SVPT0,                          &
                     P_FIRST_SCALAR,restart,allowed_to_read,        &
                     ids, ide, jds, jde, kds, kde,                  &
                     ims, ime, jms, jme, kms, kme,                  &
                     its, ite, jts, jte, kts, kte                   )
!--------------------------------------------------------------------
   IMPLICIT NONE
!--------------------------------------------------------------------
   LOGICAL , INTENT(IN)           ::  restart,allowed_to_read
   INTEGER , INTENT(IN)           ::  ids, ide, jds, jde, kds, kde, &
                                      ims, ime, jms, jme, kms, kme, &
                                      its, ite, jts, jte, kts, kte
   INTEGER , INTENT(IN)           ::  P_QI,P_QS,P_FIRST_SCALAR

   REAL,     DIMENSION( ims:ime , kms:kme , jms:jme ) , INTENT(OUT) ::       &
                                                          RTHCUTEN, &
                                                          RQVCUTEN, &
                                                          RQCCUTEN, &
                                                          RQRCUTEN, &
                                                          RQICUTEN, &
                                                          RQSCUTEN

   REAL ,   DIMENSION( ims:ime , kms:kme , jms:jme ) , INTENT(OUT) :: W0AVG

   REAL, DIMENSION( ims:ime , jms:jme ), INTENT(INOUT):: NCA

   INTEGER :: i, j, k, itf, jtf, ktf
   REAL, INTENT(IN)    :: SVP1,SVP2,SVP3,SVPT0

   jtf=min0(jte,jde-1)
   ktf=min0(kte,kde-1)
   itf=min0(ite,ide-1)

   IF(.not.restart)THEN

      DO j=jts,jtf
      DO k=kts,ktf
      DO i=its,itf
         RTHCUTEN(i,k,j)=0.
         RQVCUTEN(i,k,j)=0.
         RQCCUTEN(i,k,j)=0.
         RQRCUTEN(i,k,j)=0.
      ENDDO
      ENDDO
      ENDDO

      IF (P_QI .ge. P_FIRST_SCALAR) THEN
         DO j=jts,jtf
         DO k=kts,ktf
         DO i=its,itf
            RQICUTEN(i,k,j)=0.
         ENDDO
         ENDDO
         ENDDO
      ENDIF

      IF (P_QS .ge. P_FIRST_SCALAR) THEN
         DO j=jts,jtf
         DO k=kts,ktf
         DO i=its,itf
            RQSCUTEN(i,k,j)=0.
         ENDDO
         ENDDO
         ENDDO
      ENDIF

      DO j=jts,jtf
      DO i=its,itf
         NCA(i,j)=-100.
      ENDDO
      ENDDO

      DO j=jts,jtf
      DO k=kts,ktf
      DO i=its,itf
         W0AVG(i,k,j)=0.
      ENDDO
      ENDDO
      ENDDO

   endif
 
   CALL KF_LUTAB(SVP1,SVP2,SVP3,SVPT0)
   !$acc update device(TTAB, QSTAB, THE0K, ALU, RDPR, RDTHK, PLUTOP)

   END SUBROUTINE kf_eta_init

!-------------------------------------------------------

      subroutine kf_lutab(SVP1,SVP2,SVP3,SVPT0)
!
!  This subroutine is a lookup table.
!  Given a series of series of saturation equivalent potential 
!  temperatures, the temperature is calculated.
!
!--------------------------------------------------------------------
   IMPLICIT NONE
!--------------------------------------------------------------------
! Lookup table variables
!     INTEGER, SAVE, PARAMETER :: KFNT=250,KFNP=220
!     REAL, SAVE, DIMENSION(1:KFNT,1:KFNP) :: TTAB,QSTAB
!     REAL, SAVE, DIMENSION(1:KFNP) :: THE0K
!     REAL, SAVE, DIMENSION(1:200) :: ALU
!     REAL, SAVE :: RDPR,RDTHK,PLUTOP
! End of Lookup table variables

     INTEGER :: KP,IT,ITCNT,I
     REAL :: DTH,TMIN,TOLER,PBOT,DPR,                               &
             TEMP,P,ES,QS,PI,THES,TGUES,THGUES,F0,T1,T0,THGS,F1,DT, &
             ASTRT,AINC,A1,THTGS
!    REAL    :: ALIQ,BLIQ,CLIQ,DLIQ,SVP1,SVP2,SVP3,SVPT0
     REAL    :: ALIQ,BLIQ,CLIQ,DLIQ
     REAL, INTENT(IN)    :: SVP1,SVP2,SVP3,SVPT0
!
! equivalent potential temperature increment
      data dth/1./
! minimum starting temp 
      data tmin/150./
! tolerance for accuracy of temperature 
      data toler/0.001/
! top pressure (pascals)
      plutop=5000.0
! bottom pressure (pascals)
      pbot=110000.0

      ALIQ = SVP1*1000.
      BLIQ = SVP2
      CLIQ = SVP2*SVPT0
      DLIQ = SVP3

!
! compute parameters
!
! 1._over_(sat. equiv. theta increment)
      rdthk=1./dth
! pressure increment
!
      DPR=(PBOT-PLUTOP)/REAL(KFNP-1)
!      dpr=(pbot-plutop)/REAL(kfnp-1)
! 1._over_(pressure increment)
      rdpr=1./dpr
! compute the spread of thes
!     thespd=dth*(kfnt-1)
!
! calculate the starting sat. equiv. theta
!
      temp=tmin 
      p=plutop-dpr
      do kp=1,kfnp
        p=p+dpr
        es=aliq*exp((bliq*temp-cliq)/(temp-dliq))
        qs=0.622*es/(p-es)
        pi=(1.e5/p)**(0.2854*(1.-0.28*qs))
        the0k(kp)=temp*pi*exp((3374.6525/temp-2.5403)*qs*        &
               (1.+0.81*qs))
      enddo   
!
! compute temperatures for each sat. equiv. potential temp.
!
      p=plutop-dpr
      do kp=1,kfnp
        thes=the0k(kp)-dth
        p=p+dpr
        do it=1,kfnt
! define sat. equiv. pot. temp.
          thes=thes+dth
! iterate to find temperature
! find initial guess
          if(it.eq.1) then
            tgues=tmin
          else
            tgues=ttab(it-1,kp)
          endif
          es=aliq*exp((bliq*tgues-cliq)/(tgues-dliq))
          qs=0.622*es/(p-es)
          pi=(1.e5/p)**(0.2854*(1.-0.28*qs))
          thgues=tgues*pi*exp((3374.6525/tgues-2.5403)*qs*      &
               (1.+0.81*qs))
          f0=thgues-thes
          t1=tgues-0.5*f0
          t0=tgues
          itcnt=0
! iteration loop
          do itcnt=1,11
            es=aliq*exp((bliq*t1-cliq)/(t1-dliq))
            qs=0.622*es/(p-es)
            pi=(1.e5/p)**(0.2854*(1.-0.28*qs))
            thtgs=t1*pi*exp((3374.6525/t1-2.5403)*qs*(1.+0.81*qs))
            f1=thtgs-thes
            if(abs(f1).lt.toler)then
              exit
            endif
!           itcnt=itcnt+1
            dt=f1*(t1-t0)/(f1-f0)
            t0=t1
            f0=f1
            t1=t1-dt
          enddo 
          ttab(it,kp)=t1 
          qstab(it,kp)=qs
        enddo
      enddo   
!
! lookup table for tlog(emix/aliq)
!
! set up intial values for lookup tables
!
       astrt=1.e-3
       ainc=0.075
!
       a1=astrt-ainc
       do i=1,200
         a1=a1+ainc
         alu(i)=alog(a1)
       enddo   
!
   END SUBROUTINE KF_LUTAB

END MODULE module_cu_kfeta
