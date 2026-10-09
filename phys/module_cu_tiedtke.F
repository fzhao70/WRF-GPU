!-----------------------------------------------------------------------
!
!wrf:model_layer:physics
!
!####################tiedtke scheme#########################
!   taken from the IPRC IRAM - Yuqing Wang, university of hawaii
!   added by Chunxi Zhang and Yuqing Wang to wrf3.2, may, 2010
!   refenrence: Tiedtke (1989, mwr, 117, 1779-1800)
!               Nordeng, t.e., (1995), cape closure and organized entrainment/detrainment
!               Yuqing Wang et al. (2003,j. climate, 16, 1721-1738) for improvements 
!                                                  for cloud top detrainment 
!                       (2004, mon. wea. rev., 132, 274-296), improvements for pbl clouds
!                       (2007,mon. wea. rev., 135, 567-585), diurnal cycle of precipitation
!###########################################################
module module_cu_tiedtke
!
     use module_model_constants, only:rd=>r_d, rv=>r_v, &
   &       cpd=>cp, alv=>xlv, als=>xls, alf=>xlf, g

     implicit none

     real :: rcpd,vtmpc1,t000,hgfr,rhoh2o,tmelt, &
             c1es,c2es,c3les,c3ies,c4les,c4ies,c5les,c5ies,zrg 
    
     real :: entrpen,entrscv,entrmid,entrdd,cmfctop,rhm,rhc,    &
             cmfcmax,cmfcmin,cmfdeps,cprcon,crirh,zbuo0,  &
             fdbk,ztau
 
     real :: cevapcu1, cevapcu2, zdnoprc
    
     parameter(                     &
      rcpd=1.0/cpd,                 &
      rhoh2o=1.0e03,                & 
      tmelt=273.16,                 &
      t000= 273.15,                 &
      hgfr= 233.15,                 &
      zrg=1.0/g,                    &
      c1es=610.78,                  &
      c2es=c1es*rd/rv,              &
      c3les=17.269,                 &
      c4les=35.86,                  &
      c5les=c3les*(tmelt-c4les),    &
      c3ies=21.875,                 &
      c4ies=7.66,                   &
      c5ies=c3ies*(tmelt-c4ies),    &
      vtmpc1=rv/rd-1.0,             &
      cevapcu1=1.93e-6*261.0*0.5/g, & 
      cevapcu2=1.e3/(38.3*0.293) )

     
!                specify parameters for massflux-scheme
!                  --------------------------------------
!                   these are tunable parameters
!
!     entrpen: average entrainment rate for penetrative convection
!     -------
!
      parameter(entrpen=1.0e-4)
!
!     entrscv: average entrainment rate for shallow convection
!     -------
!
      parameter(entrscv=1.2e-3)
!
!     entrmid: average entrainment rate for midlevel convection
!     -------
!
      parameter(entrmid=1.0e-4)
!
!     entrdd: average entrainment rate for downdrafts
!     ------
!
      parameter(entrdd =2.0e-4)
!
!     cmfctop:   relative cloud massflux at level above nonbuoyancy level
!     -------
!
      parameter(cmfctop=0.30)
!
!     cmfcmax:   maximum massflux value allowed for updrafts etc
!     -------
!
      parameter(cmfcmax=1.0)
!
!     cmfcmin:   minimum massflux value (for safety)
!     -------
!
      parameter(cmfcmin=1.e-10)
!
!     cmfdeps:   fractional massflux for downdrafts at lfs
!     -------
!
      parameter(cmfdeps=0.30)
!
!     cprcon:  coefficients for determining conversion from cloud water
!
      parameter(cprcon = 1.1e-3/g)
!
!     zdnoprc: the pressure depth below which no precipitation
!
      parameter(zdnoprc = 1.5e4)
!--------------------
      parameter(rhc=0.80,rhm=1.0,zbuo0=0.50)
!--------------------
      parameter(crirh=0.70,fdbk = 1.0,ztau = 2400.0)
!--------------------
      logical :: lmfpen,lmfmid,lmfscv,lmfdd,lmfdudv
      parameter(lmfpen=.true.,lmfmid=.true.,lmfscv=.true.,lmfdd=.true.,lmfdudv=.true.)
!--------------------
!#################### end of variables definition##########################
!-----------------------------------------------------------------------
!

      REAL, ALLOCATABLE, SAVE :: tkc_pum1(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_pvm1(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_ptte(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_pqte(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_pvom(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_pvol(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_pverv(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_pgeo(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_zqq(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_pcte(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_ztp1(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_zqp1(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_ztu(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_zqu(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_zlu(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_zlude(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_zmfu(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_zmfd(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_zqsat(:,:)
      REAL, ALLOCATABLE, SAVE :: tkc_pqhfl(:)
      REAL, ALLOCATABLE, SAVE :: tkc_paprc(:)
      REAL, ALLOCATABLE, SAVE :: tkc_paprs(:)
      REAL, ALLOCATABLE, SAVE :: tkc_prsfc(:)
      REAL, ALLOCATABLE, SAVE :: tkc_pssfc(:)
      REAL, ALLOCATABLE, SAVE :: tkc_paprsm(:)
      REAL, ALLOCATABLE, SAVE :: tkc_zrain(:)
      INTEGER, ALLOCATABLE, SAVE :: tkc_icbot(:)
      INTEGER, ALLOCATABLE, SAVE :: tkc_ictop(:)
      LOGICAL, ALLOCATABLE, SAVE :: tkc_locum(:)
      REAL, ALLOCATABLE, SAVE :: tkm_ztenh(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zqenh(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zgeoh(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zqsenh(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_ztd(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zqd(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zmfus(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zmfds(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zmfuq(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zmfdq(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zdmfup(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zdmfdp(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zmful(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zuu(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zvu(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zud(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zvd(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zdpmel(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zhhatt(:,:)
      REAL, ALLOCATABLE, SAVE :: tkm_zrfl(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zentr(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zhcbase(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zmfub(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zmfub1(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zdqpbl(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zdqcv(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zsfl(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zcape(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zheat(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zhmin(:)
      REAL, ALLOCATABLE, SAVE :: tkm_zrelh(:)
      INTEGER, ALLOCATABLE, SAVE :: tkm_ilab(:,:)
      INTEGER, ALLOCATABLE, SAVE :: tkm_idtop(:)
      INTEGER, ALLOCATABLE, SAVE :: tkm_ictop0(:)
      INTEGER, ALLOCATABLE, SAVE :: tkm_ilwmin(:)
      INTEGER, ALLOCATABLE, SAVE :: tkm_ihmin(:)
      LOGICAL, ALLOCATABLE, SAVE :: tkm_loddraf(:)
      REAL, ALLOCATABLE, SAVE :: tki_zwmax(:)
      REAL, ALLOCATABLE, SAVE :: tki_zph(:)
      LOGICAL, ALLOCATABLE, SAVE :: tki_loflag(:)
      REAL, ALLOCATABLE, SAVE :: tkb_zqold(:,:)
      REAL, ALLOCATABLE, SAVE :: tkb_zph(:)
      LOGICAL, ALLOCATABLE, SAVE :: tkb_loflag(:)
      LOGICAL, ALLOCATABLE, SAVE :: tkb_ldbase(:)
      REAL, ALLOCATABLE, SAVE :: tka_zodetr(:,:)
      REAL, ALLOCATABLE, SAVE :: tka_zoentr(:,:)
      REAL, ALLOCATABLE, SAVE :: tka_zph(:)
      REAL, ALLOCATABLE, SAVE :: tka_zdmfen(:)
      REAL, ALLOCATABLE, SAVE :: tka_zdmfde(:)
      REAL, ALLOCATABLE, SAVE :: tka_zmfuu(:)
      REAL, ALLOCATABLE, SAVE :: tka_zmfuv(:)
      REAL, ALLOCATABLE, SAVE :: tka_zpbase(:)
      REAL, ALLOCATABLE, SAVE :: tka_zqold(:)
      REAL, ALLOCATABLE, SAVE :: tka_zbuoy(:)
      LOGICAL, ALLOCATABLE, SAVE :: tka_loflag(:)
      REAL, ALLOCATABLE, SAVE :: tkl_ztenwb(:,:)
      REAL, ALLOCATABLE, SAVE :: tkl_zqenwb(:,:)
      REAL, ALLOCATABLE, SAVE :: tkl_zcond(:)
      REAL, ALLOCATABLE, SAVE :: tkl_zph(:)
      LOGICAL, ALLOCATABLE, SAVE :: tkl_llo2(:)
      REAL, ALLOCATABLE, SAVE :: tkr_zdmfen(:)
      REAL, ALLOCATABLE, SAVE :: tkr_zdmfde(:)
      REAL, ALLOCATABLE, SAVE :: tkr_zcond(:)
      REAL, ALLOCATABLE, SAVE :: tkr_zph(:)
      LOGICAL, ALLOCATABLE, SAVE :: tkr_llo2(:)
      REAL, ALLOCATABLE, SAVE :: tkx_zpsubcl(:)
      REAL, ALLOCATABLE, SAVE :: tkv_zmfuu(:,:)
      REAL, ALLOCATABLE, SAVE :: tkv_zmfdu(:,:)
      REAL, ALLOCATABLE, SAVE :: tkv_zmfuv(:,:)
      REAL, ALLOCATABLE, SAVE :: tkv_zmfdv(:,:)
      REAL, ALLOCATABLE, SAVE :: tkj_zcond(:)
      REAL, ALLOCATABLE, SAVE :: tkj_zqp(:)
      REAL, ALLOCATABLE, SAVE :: tkd_dot(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_prsl(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_q1(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_q2(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_q3(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_q1b(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_q1bl(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_t1(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_u1(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_v1(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_zi(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_zl(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_omg(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_ght(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_prsi(:,:)
      REAL, ALLOCATABLE, SAVE :: tkd_rn(:)
      REAL, ALLOCATABLE, SAVE :: tkd_evap(:)
      INTEGER, ALLOCATABLE, SAVE :: tkd_slimsk(:)
      INTEGER, ALLOCATABLE, SAVE :: tkd_ktype(:)
      REAL, ALLOCATABLE, SAVE :: tkd_sig1(:)
      LOGICAL, ALLOCATABLE, SAVE :: tk_rowcum(:)
      INTEGER, ALLOCATABLE, SAVE :: tk_rowtop(:)
!$acc declare create( &
!$acc& tkc_pum1, tkc_pvm1, tkc_ptte, tkc_pqte, tkc_pvom, tkc_pvol, &
!$acc& tkc_pverv, tkc_pgeo, tkc_zqq, tkc_pcte, tkc_ztp1, tkc_zqp1, &
!$acc& tkc_ztu, tkc_zqu, tkc_zlu, tkc_zlude, tkc_zmfu, tkc_zmfd, &
!$acc& tkc_zqsat, tkc_pqhfl, tkc_paprc, tkc_paprs, tkc_prsfc, tkc_pssfc, &
!$acc& tkc_paprsm, tkc_zrain, tkc_icbot, tkc_ictop, tkc_locum, tkm_ztenh, &
!$acc& tkm_zqenh, tkm_zgeoh, tkm_zqsenh, tkm_ztd, tkm_zqd, tkm_zmfus, &
!$acc& tkm_zmfds, tkm_zmfuq, tkm_zmfdq, tkm_zdmfup, tkm_zdmfdp, tkm_zmful, &
!$acc& tkm_zuu, tkm_zvu, tkm_zud, tkm_zvd, tkm_zdpmel, tkm_zhhatt, &
!$acc& tkm_zrfl, tkm_zentr, tkm_zhcbase, tkm_zmfub, tkm_zmfub1, tkm_zdqpbl, &
!$acc& tkm_zdqcv, tkm_zsfl, tkm_zcape, tkm_zheat, tkm_zhmin, tkm_zrelh, &
!$acc& tkm_ilab, tkm_idtop, tkm_ictop0, tkm_ilwmin, tkm_ihmin, tkm_loddraf, &
!$acc& tki_zwmax, tki_zph, tki_loflag, tkb_zqold, tkb_zph, tkb_loflag, &
!$acc& tkb_ldbase, tka_zodetr, tka_zoentr, tka_zph, tka_zdmfen, tka_zdmfde, &
!$acc& tka_zmfuu, tka_zmfuv, tka_zpbase, tka_zqold, tka_zbuoy, tka_loflag, &
!$acc& tkl_ztenwb, tkl_zqenwb, tkl_zcond, tkl_zph, tkl_llo2, tkr_zdmfen, &
!$acc& tkr_zdmfde, tkr_zcond, tkr_zph, tkr_llo2, tkx_zpsubcl, tkv_zmfuu, &
!$acc& tkv_zmfdu, tkv_zmfuv, tkv_zmfdv, tkj_zcond, tkj_zqp, tkd_dot, &
!$acc& tkd_prsl, tkd_q1, tkd_q2, tkd_q3, tkd_q1b, tkd_q1bl, &
!$acc& tkd_t1, tkd_u1, tkd_v1, tkd_zi, tkd_zl, tkd_omg, &
!$acc& tkd_ght, tkd_prsi, tkd_rn, tkd_evap, tkd_slimsk, tkd_ktype, &
!$acc& tkd_sig1, tk_rowcum, tk_rowtop)
      INTEGER, SAVE :: tk_ws_nslot = 0, tk_ws_nrow = 0, tk_ws_kts = 0, tk_ws_kte = -1

contains
!-----------------------------------------------------------------------

      SUBROUTINE tk_ws_alloc(kts, kte, nslot, nrow)
      IMPLICIT NONE
      INTEGER, INTENT(IN) :: kts, kte, nslot, nrow
      INTEGER :: kx
      IF (tk_ws_nslot > 0 .AND. kts == tk_ws_kts .AND. kte == tk_ws_kte .AND. &
          nslot <= tk_ws_nslot .AND. nrow <= tk_ws_nrow) RETURN
      IF (ALLOCATED(tkc_pum1)) DEALLOCATE(tkc_pum1)
      IF (ALLOCATED(tkc_pvm1)) DEALLOCATE(tkc_pvm1)
      IF (ALLOCATED(tkc_ptte)) DEALLOCATE(tkc_ptte)
      IF (ALLOCATED(tkc_pqte)) DEALLOCATE(tkc_pqte)
      IF (ALLOCATED(tkc_pvom)) DEALLOCATE(tkc_pvom)
      IF (ALLOCATED(tkc_pvol)) DEALLOCATE(tkc_pvol)
      IF (ALLOCATED(tkc_pverv)) DEALLOCATE(tkc_pverv)
      IF (ALLOCATED(tkc_pgeo)) DEALLOCATE(tkc_pgeo)
      IF (ALLOCATED(tkc_zqq)) DEALLOCATE(tkc_zqq)
      IF (ALLOCATED(tkc_pcte)) DEALLOCATE(tkc_pcte)
      IF (ALLOCATED(tkc_ztp1)) DEALLOCATE(tkc_ztp1)
      IF (ALLOCATED(tkc_zqp1)) DEALLOCATE(tkc_zqp1)
      IF (ALLOCATED(tkc_ztu)) DEALLOCATE(tkc_ztu)
      IF (ALLOCATED(tkc_zqu)) DEALLOCATE(tkc_zqu)
      IF (ALLOCATED(tkc_zlu)) DEALLOCATE(tkc_zlu)
      IF (ALLOCATED(tkc_zlude)) DEALLOCATE(tkc_zlude)
      IF (ALLOCATED(tkc_zmfu)) DEALLOCATE(tkc_zmfu)
      IF (ALLOCATED(tkc_zmfd)) DEALLOCATE(tkc_zmfd)
      IF (ALLOCATED(tkc_zqsat)) DEALLOCATE(tkc_zqsat)
      IF (ALLOCATED(tkc_pqhfl)) DEALLOCATE(tkc_pqhfl)
      IF (ALLOCATED(tkc_paprc)) DEALLOCATE(tkc_paprc)
      IF (ALLOCATED(tkc_paprs)) DEALLOCATE(tkc_paprs)
      IF (ALLOCATED(tkc_prsfc)) DEALLOCATE(tkc_prsfc)
      IF (ALLOCATED(tkc_pssfc)) DEALLOCATE(tkc_pssfc)
      IF (ALLOCATED(tkc_paprsm)) DEALLOCATE(tkc_paprsm)
      IF (ALLOCATED(tkc_zrain)) DEALLOCATE(tkc_zrain)
      IF (ALLOCATED(tkc_icbot)) DEALLOCATE(tkc_icbot)
      IF (ALLOCATED(tkc_ictop)) DEALLOCATE(tkc_ictop)
      IF (ALLOCATED(tkc_locum)) DEALLOCATE(tkc_locum)
      IF (ALLOCATED(tkm_ztenh)) DEALLOCATE(tkm_ztenh)
      IF (ALLOCATED(tkm_zqenh)) DEALLOCATE(tkm_zqenh)
      IF (ALLOCATED(tkm_zgeoh)) DEALLOCATE(tkm_zgeoh)
      IF (ALLOCATED(tkm_zqsenh)) DEALLOCATE(tkm_zqsenh)
      IF (ALLOCATED(tkm_ztd)) DEALLOCATE(tkm_ztd)
      IF (ALLOCATED(tkm_zqd)) DEALLOCATE(tkm_zqd)
      IF (ALLOCATED(tkm_zmfus)) DEALLOCATE(tkm_zmfus)
      IF (ALLOCATED(tkm_zmfds)) DEALLOCATE(tkm_zmfds)
      IF (ALLOCATED(tkm_zmfuq)) DEALLOCATE(tkm_zmfuq)
      IF (ALLOCATED(tkm_zmfdq)) DEALLOCATE(tkm_zmfdq)
      IF (ALLOCATED(tkm_zdmfup)) DEALLOCATE(tkm_zdmfup)
      IF (ALLOCATED(tkm_zdmfdp)) DEALLOCATE(tkm_zdmfdp)
      IF (ALLOCATED(tkm_zmful)) DEALLOCATE(tkm_zmful)
      IF (ALLOCATED(tkm_zuu)) DEALLOCATE(tkm_zuu)
      IF (ALLOCATED(tkm_zvu)) DEALLOCATE(tkm_zvu)
      IF (ALLOCATED(tkm_zud)) DEALLOCATE(tkm_zud)
      IF (ALLOCATED(tkm_zvd)) DEALLOCATE(tkm_zvd)
      IF (ALLOCATED(tkm_zdpmel)) DEALLOCATE(tkm_zdpmel)
      IF (ALLOCATED(tkm_zhhatt)) DEALLOCATE(tkm_zhhatt)
      IF (ALLOCATED(tkm_zrfl)) DEALLOCATE(tkm_zrfl)
      IF (ALLOCATED(tkm_zentr)) DEALLOCATE(tkm_zentr)
      IF (ALLOCATED(tkm_zhcbase)) DEALLOCATE(tkm_zhcbase)
      IF (ALLOCATED(tkm_zmfub)) DEALLOCATE(tkm_zmfub)
      IF (ALLOCATED(tkm_zmfub1)) DEALLOCATE(tkm_zmfub1)
      IF (ALLOCATED(tkm_zdqpbl)) DEALLOCATE(tkm_zdqpbl)
      IF (ALLOCATED(tkm_zdqcv)) DEALLOCATE(tkm_zdqcv)
      IF (ALLOCATED(tkm_zsfl)) DEALLOCATE(tkm_zsfl)
      IF (ALLOCATED(tkm_zcape)) DEALLOCATE(tkm_zcape)
      IF (ALLOCATED(tkm_zheat)) DEALLOCATE(tkm_zheat)
      IF (ALLOCATED(tkm_zhmin)) DEALLOCATE(tkm_zhmin)
      IF (ALLOCATED(tkm_zrelh)) DEALLOCATE(tkm_zrelh)
      IF (ALLOCATED(tkm_ilab)) DEALLOCATE(tkm_ilab)
      IF (ALLOCATED(tkm_idtop)) DEALLOCATE(tkm_idtop)
      IF (ALLOCATED(tkm_ictop0)) DEALLOCATE(tkm_ictop0)
      IF (ALLOCATED(tkm_ilwmin)) DEALLOCATE(tkm_ilwmin)
      IF (ALLOCATED(tkm_ihmin)) DEALLOCATE(tkm_ihmin)
      IF (ALLOCATED(tkm_loddraf)) DEALLOCATE(tkm_loddraf)
      IF (ALLOCATED(tki_zwmax)) DEALLOCATE(tki_zwmax)
      IF (ALLOCATED(tki_zph)) DEALLOCATE(tki_zph)
      IF (ALLOCATED(tki_loflag)) DEALLOCATE(tki_loflag)
      IF (ALLOCATED(tkb_zqold)) DEALLOCATE(tkb_zqold)
      IF (ALLOCATED(tkb_zph)) DEALLOCATE(tkb_zph)
      IF (ALLOCATED(tkb_loflag)) DEALLOCATE(tkb_loflag)
      IF (ALLOCATED(tkb_ldbase)) DEALLOCATE(tkb_ldbase)
      IF (ALLOCATED(tka_zodetr)) DEALLOCATE(tka_zodetr)
      IF (ALLOCATED(tka_zoentr)) DEALLOCATE(tka_zoentr)
      IF (ALLOCATED(tka_zph)) DEALLOCATE(tka_zph)
      IF (ALLOCATED(tka_zdmfen)) DEALLOCATE(tka_zdmfen)
      IF (ALLOCATED(tka_zdmfde)) DEALLOCATE(tka_zdmfde)
      IF (ALLOCATED(tka_zmfuu)) DEALLOCATE(tka_zmfuu)
      IF (ALLOCATED(tka_zmfuv)) DEALLOCATE(tka_zmfuv)
      IF (ALLOCATED(tka_zpbase)) DEALLOCATE(tka_zpbase)
      IF (ALLOCATED(tka_zqold)) DEALLOCATE(tka_zqold)
      IF (ALLOCATED(tka_zbuoy)) DEALLOCATE(tka_zbuoy)
      IF (ALLOCATED(tka_loflag)) DEALLOCATE(tka_loflag)
      IF (ALLOCATED(tkl_ztenwb)) DEALLOCATE(tkl_ztenwb)
      IF (ALLOCATED(tkl_zqenwb)) DEALLOCATE(tkl_zqenwb)
      IF (ALLOCATED(tkl_zcond)) DEALLOCATE(tkl_zcond)
      IF (ALLOCATED(tkl_zph)) DEALLOCATE(tkl_zph)
      IF (ALLOCATED(tkl_llo2)) DEALLOCATE(tkl_llo2)
      IF (ALLOCATED(tkr_zdmfen)) DEALLOCATE(tkr_zdmfen)
      IF (ALLOCATED(tkr_zdmfde)) DEALLOCATE(tkr_zdmfde)
      IF (ALLOCATED(tkr_zcond)) DEALLOCATE(tkr_zcond)
      IF (ALLOCATED(tkr_zph)) DEALLOCATE(tkr_zph)
      IF (ALLOCATED(tkr_llo2)) DEALLOCATE(tkr_llo2)
      IF (ALLOCATED(tkx_zpsubcl)) DEALLOCATE(tkx_zpsubcl)
      IF (ALLOCATED(tkv_zmfuu)) DEALLOCATE(tkv_zmfuu)
      IF (ALLOCATED(tkv_zmfdu)) DEALLOCATE(tkv_zmfdu)
      IF (ALLOCATED(tkv_zmfuv)) DEALLOCATE(tkv_zmfuv)
      IF (ALLOCATED(tkv_zmfdv)) DEALLOCATE(tkv_zmfdv)
      IF (ALLOCATED(tkj_zcond)) DEALLOCATE(tkj_zcond)
      IF (ALLOCATED(tkj_zqp)) DEALLOCATE(tkj_zqp)
      IF (ALLOCATED(tkd_dot)) DEALLOCATE(tkd_dot)
      IF (ALLOCATED(tkd_prsl)) DEALLOCATE(tkd_prsl)
      IF (ALLOCATED(tkd_q1)) DEALLOCATE(tkd_q1)
      IF (ALLOCATED(tkd_q2)) DEALLOCATE(tkd_q2)
      IF (ALLOCATED(tkd_q3)) DEALLOCATE(tkd_q3)
      IF (ALLOCATED(tkd_q1b)) DEALLOCATE(tkd_q1b)
      IF (ALLOCATED(tkd_q1bl)) DEALLOCATE(tkd_q1bl)
      IF (ALLOCATED(tkd_t1)) DEALLOCATE(tkd_t1)
      IF (ALLOCATED(tkd_u1)) DEALLOCATE(tkd_u1)
      IF (ALLOCATED(tkd_v1)) DEALLOCATE(tkd_v1)
      IF (ALLOCATED(tkd_zi)) DEALLOCATE(tkd_zi)
      IF (ALLOCATED(tkd_zl)) DEALLOCATE(tkd_zl)
      IF (ALLOCATED(tkd_omg)) DEALLOCATE(tkd_omg)
      IF (ALLOCATED(tkd_ght)) DEALLOCATE(tkd_ght)
      IF (ALLOCATED(tkd_prsi)) DEALLOCATE(tkd_prsi)
      IF (ALLOCATED(tkd_rn)) DEALLOCATE(tkd_rn)
      IF (ALLOCATED(tkd_evap)) DEALLOCATE(tkd_evap)
      IF (ALLOCATED(tkd_slimsk)) DEALLOCATE(tkd_slimsk)
      IF (ALLOCATED(tkd_ktype)) DEALLOCATE(tkd_ktype)
      IF (ALLOCATED(tkd_sig1)) DEALLOCATE(tkd_sig1)
      IF (ALLOCATED(tk_rowcum)) DEALLOCATE(tk_rowcum)
      IF (ALLOCATED(tk_rowtop)) DEALLOCATE(tk_rowtop)
      kx = kte-kts+1
      ALLOCATE(tkc_pum1(nslot,kx))
      ALLOCATE(tkc_pvm1(nslot,kx))
      ALLOCATE(tkc_ptte(nslot,kx))
      ALLOCATE(tkc_pqte(nslot,kx))
      ALLOCATE(tkc_pvom(nslot,kx))
      ALLOCATE(tkc_pvol(nslot,kx))
      ALLOCATE(tkc_pverv(nslot,kx))
      ALLOCATE(tkc_pgeo(nslot,kx))
      ALLOCATE(tkc_zqq(nslot,kx))
      ALLOCATE(tkc_pcte(nslot,kx))
      ALLOCATE(tkc_ztp1(nslot,kx))
      ALLOCATE(tkc_zqp1(nslot,kx))
      ALLOCATE(tkc_ztu(nslot,kx))
      ALLOCATE(tkc_zqu(nslot,kx))
      ALLOCATE(tkc_zlu(nslot,kx))
      ALLOCATE(tkc_zlude(nslot,kx))
      ALLOCATE(tkc_zmfu(nslot,kx))
      ALLOCATE(tkc_zmfd(nslot,kx))
      ALLOCATE(tkc_zqsat(nslot,kx))
      ALLOCATE(tkc_pqhfl(nslot))
      ALLOCATE(tkc_paprc(nslot))
      ALLOCATE(tkc_paprs(nslot))
      ALLOCATE(tkc_prsfc(nslot))
      ALLOCATE(tkc_pssfc(nslot))
      ALLOCATE(tkc_paprsm(nslot))
      ALLOCATE(tkc_zrain(nslot))
      ALLOCATE(tkc_icbot(nslot))
      ALLOCATE(tkc_ictop(nslot))
      ALLOCATE(tkc_locum(nslot))
      ALLOCATE(tkm_ztenh(nslot,kx))
      ALLOCATE(tkm_zqenh(nslot,kx))
      ALLOCATE(tkm_zgeoh(nslot,kx))
      ALLOCATE(tkm_zqsenh(nslot,kx))
      ALLOCATE(tkm_ztd(nslot,kx))
      ALLOCATE(tkm_zqd(nslot,kx))
      ALLOCATE(tkm_zmfus(nslot,kx))
      ALLOCATE(tkm_zmfds(nslot,kx))
      ALLOCATE(tkm_zmfuq(nslot,kx))
      ALLOCATE(tkm_zmfdq(nslot,kx))
      ALLOCATE(tkm_zdmfup(nslot,kx))
      ALLOCATE(tkm_zdmfdp(nslot,kx))
      ALLOCATE(tkm_zmful(nslot,kx))
      ALLOCATE(tkm_zuu(nslot,kx))
      ALLOCATE(tkm_zvu(nslot,kx))
      ALLOCATE(tkm_zud(nslot,kx))
      ALLOCATE(tkm_zvd(nslot,kx))
      ALLOCATE(tkm_zdpmel(nslot,kx))
      ALLOCATE(tkm_zhhatt(nslot,kx))
      ALLOCATE(tkm_zrfl(nslot))
      ALLOCATE(tkm_zentr(nslot))
      ALLOCATE(tkm_zhcbase(nslot))
      ALLOCATE(tkm_zmfub(nslot))
      ALLOCATE(tkm_zmfub1(nslot))
      ALLOCATE(tkm_zdqpbl(nslot))
      ALLOCATE(tkm_zdqcv(nslot))
      ALLOCATE(tkm_zsfl(nslot))
      ALLOCATE(tkm_zcape(nslot))
      ALLOCATE(tkm_zheat(nslot))
      ALLOCATE(tkm_zhmin(nslot))
      ALLOCATE(tkm_zrelh(nslot))
      ALLOCATE(tkm_ilab(nslot,kx))
      ALLOCATE(tkm_idtop(nslot))
      ALLOCATE(tkm_ictop0(nslot))
      ALLOCATE(tkm_ilwmin(nslot))
      ALLOCATE(tkm_ihmin(nslot))
      ALLOCATE(tkm_loddraf(nslot))
      ALLOCATE(tki_zwmax(nslot))
      ALLOCATE(tki_zph(nslot))
      ALLOCATE(tki_loflag(nslot))
      ALLOCATE(tkb_zqold(nslot,kx))
      ALLOCATE(tkb_zph(nslot))
      ALLOCATE(tkb_loflag(nslot))
      ALLOCATE(tkb_ldbase(nslot))
      ALLOCATE(tka_zodetr(nslot,kx))
      ALLOCATE(tka_zoentr(nslot,kx))
      ALLOCATE(tka_zph(nslot))
      ALLOCATE(tka_zdmfen(nslot))
      ALLOCATE(tka_zdmfde(nslot))
      ALLOCATE(tka_zmfuu(nslot))
      ALLOCATE(tka_zmfuv(nslot))
      ALLOCATE(tka_zpbase(nslot))
      ALLOCATE(tka_zqold(nslot))
      ALLOCATE(tka_zbuoy(nslot))
      ALLOCATE(tka_loflag(nslot))
      ALLOCATE(tkl_ztenwb(nslot,kx))
      ALLOCATE(tkl_zqenwb(nslot,kx))
      ALLOCATE(tkl_zcond(nslot))
      ALLOCATE(tkl_zph(nslot))
      ALLOCATE(tkl_llo2(nslot))
      ALLOCATE(tkr_zdmfen(nslot))
      ALLOCATE(tkr_zdmfde(nslot))
      ALLOCATE(tkr_zcond(nslot))
      ALLOCATE(tkr_zph(nslot))
      ALLOCATE(tkr_llo2(nslot))
      ALLOCATE(tkx_zpsubcl(nslot))
      ALLOCATE(tkv_zmfuu(nslot,kx))
      ALLOCATE(tkv_zmfdu(nslot,kx))
      ALLOCATE(tkv_zmfuv(nslot,kx))
      ALLOCATE(tkv_zmfdv(nslot,kx))
      ALLOCATE(tkj_zcond(nslot))
      ALLOCATE(tkj_zqp(nslot))
      ALLOCATE(tkd_dot(nslot,kts:kte))
      ALLOCATE(tkd_prsl(nslot,kts:kte))
      ALLOCATE(tkd_q1(nslot,kts:kte))
      ALLOCATE(tkd_q2(nslot,kts:kte))
      ALLOCATE(tkd_q3(nslot,kts:kte))
      ALLOCATE(tkd_q1b(nslot,kts:kte))
      ALLOCATE(tkd_q1bl(nslot,kts:kte))
      ALLOCATE(tkd_t1(nslot,kts:kte))
      ALLOCATE(tkd_u1(nslot,kts:kte))
      ALLOCATE(tkd_v1(nslot,kts:kte))
      ALLOCATE(tkd_zi(nslot,kts:kte))
      ALLOCATE(tkd_zl(nslot,kts:kte))
      ALLOCATE(tkd_omg(nslot,kts:kte))
      ALLOCATE(tkd_ght(nslot,kts:kte))
      ALLOCATE(tkd_prsi(nslot,kts:kte+1))
      ALLOCATE(tkd_rn(nslot))
      ALLOCATE(tkd_evap(nslot))
      ALLOCATE(tkd_slimsk(nslot))
      ALLOCATE(tkd_ktype(nslot))
      ALLOCATE(tkd_sig1(kts:kte))
      ALLOCATE(tk_rowcum(nrow))
      ALLOCATE(tk_rowtop(nrow))
      tk_ws_nslot = nslot
      tk_ws_nrow = nrow
      tk_ws_kts = kts
      tk_ws_kte = kte
      END SUBROUTINE tk_ws_alloc
      subroutine cu_tiedtke(                                    &
                 dt,itimestep,stepcu                            &
                ,raincv,pratec,qfx,znu                          &
                ,u3d,v3d,w,t3d,qv3d,qc3d,qi3d,pi3d,rho3d        &
                ,qvften,qvpblten                                &
                ,dz8w,pcps,p8w,xland,cu_act_flag                &
                ,ids,ide, jds,jde, kds,kde                      &
                ,ims,ime, jms,jme, kms,kme                      &
                ,its,ite, jts,jte, kts,kte                      &
                ,rthcuten,rqvcuten,rqccuten,rqicuten            &
                ,rucuten, rvcuten                               &
                ,f_qv    ,f_qc    ,f_qr    ,f_qi    ,f_qs       &
                                                                )

!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
!-- u3d         3d u-velocity interpolated to theta points (m/s)
!-- v3d         3d v-velocity interpolated to theta points (m/s)
!-- th3d        3d potential temperature (k)
!-- t3d         temperature (k)
!-- qv3d        3d water vapor mixing ratio (kg/kg)
!-- qc3d        3d cloud mixing ratio (kg/kg)
!-- qi3d        3d ice mixing ratio (kg/kg)
!-- rho3d       3d air density (kg/m^3)
!-- p8w         3d hydrostatic pressure at full levels (pa)
!-- pcps        3d hydrostatic pressure at half levels (pa)
!-- pi3d        3d exner function (dimensionless)
!-- rthcuten      theta tendency due to 
!                 cumulus scheme precipitation (k/s)
!-- rucuten       u wind tendency due to 
!                 cumulus scheme precipitation (k/s)
!-- rvcuten       v wind tendency due to 
!                 cumulus scheme precipitation (k/s)
!-- rqvcuten      qv tendency due to 
!                 cumulus scheme precipitation (kg/kg/s)
!-- rqrcuten      qr tendency due to 
!                 cumulus scheme precipitation (kg/kg/s)
!-- rqccuten      qc tendency due to 
!                 cumulus scheme precipitation (kg/kg/s)
!-- rqscuten      qs tendency due to 
!                 cumulus scheme precipitation (kg/kg/s)
!-- rqicuten      qi tendency due to 
!                 cumulus scheme precipitation (kg/kg/s)
!-- rainc         accumulated total cumulus scheme precipitation (mm)
!-- raincv        cumulus scheme precipitation (mm)
!-- pratec        precipitiation rate from cumulus scheme (mm/s)
!-- dz8w        dz between full levels (m)
!-- qfx         upward moisture flux at the surface (kg/m^2/s)
!-- dt          time step (s)
!-- ids         start index for i in domain
!-- ide         end index for i in domain
!-- jds         start index for j in domain
!-- jde         end index for j in domain
!-- kds         start index for k in domain
!-- kde         end index for k in domain
!-- ims         start index for i in memory
!-- ime         end index for i in memory
!-- jms         start index for j in memory
!-- jme         end index for j in memory
!-- kms         start index for k in memory
!-- kme         end index for k in memory
!-- its         start index for i in tile
!-- ite         end index for i in tile
!-- jts         start index for j in tile
!-- jte         end index for j in tile
!-- kts         start index for k in tile
!-- kte         end index for k in tile
!-------------------------------------------------------------------
      integer, intent(in) ::            ids,ide, jds,jde, kds,kde,      &
                                        ims,ime, jms,jme, kms,kme,      &
                                        its,ite, jts,jte, kts,kte,      &
                                        itimestep,                      &
                                        stepcu

      real,    intent(in) ::                                            &
                                        dt


      real,    dimension(ims:ime, jms:jme), intent(in) ::               &
                                        xland

      real,    dimension(ims:ime, jms:jme), intent(inout) ::            &
                                        raincv, pratec

      logical, dimension(ims:ime,jms:jme), intent(inout) ::             &
                                        cu_act_flag


      real,    dimension(ims:ime, kms:kme, jms:jme), intent(in) ::      &
                                        dz8w,                           &
                                        p8w,                            &
                                        pcps,                           &
                                        pi3d,                           &
                                        qc3d,                           &
                                        qvften,                         &
                                        qvpblten,                       &
                                        qi3d,                           &
                                        qv3d,                           &
                                        rho3d,                          &
                                        t3d,                            &
                                        u3d,                            &
                                        v3d,                            &
                                        w                              

!--------------------------- optional vars ----------------------------
                                                                                                      
      real, dimension(ims:ime, kms:kme, jms:jme),                       &
               optional, intent(inout) ::                               &
                                        rqccuten,                       &
                                        rqicuten,                       &
                                        rqvcuten,                       &
                                        rthcuten,                       &
                                        rucuten,                        &
                                        rvcuten
                                                                                                      
!
! flags relating to the optional tendency arrays declared above
! models that carry the optional tendencies will provdide the
! optional arguments at compile time; these flags all the model
! to determine at run-time whether a particular tracer is in
! use or not.
!
     logical, optional ::                                    &
                                                   f_qv      &
                                                  ,f_qc      &
                                                  ,f_qr      &
                                                  ,f_qi      &
                                                  ,f_qs
 
!--------------------------- local vars ------------------------------

      real,    dimension(ims:ime, jms:jme) ::                           &
                                        qfx     

      real      ::                                      &
                                        delt,                           &
                                        rdelt                          

      




      integer ::                                                        &
                                        i,                              &
                                        im,                             &
                                        j,                              &
                                        k,                              &
                                        km,                             &
                                        kp,                             &
                                        kx


      logical :: run_param , doing_adapt_dt , decided

!-------other local variables----
      ! half sigma levels
      real, dimension( kms:kme )   :: znu
      integer                      :: zz 
!-----------------------------------------------------------------------

! F2: one batch per tile. TK_NSLOT_MAX caps the slot pool (about 15.1 KB per column at 59 levels:
!     131072 slots = 1.98 GB); tiles with more columns run in batches of whole rows.
      INTEGER, PARAMETER :: TK_NSLOT_MAX = 131072
      INTEGER :: islot, jb0, jb1, jr, nrb, nslot_a, itop_r
      LOGICAL :: l_qc, l_qi, lrow
 
      im=ite-its+1
      kx=kte-kts+1
      delt=dt*stepcu
      rdelt=1./delt
      nrb = MAX(1, TK_NSLOT_MAX/im)
      nrb = MIN(nrb, jte-jts+1)
      CALL tk_ws_alloc(kts, kte, nrb*im, nrb)
      nslot_a = tk_ws_nslot
      do k=kts,kte
         zz = kte+1-k
         tkd_sig1(zz) = znu(k)
      enddo
!$acc update device(tkd_sig1)
      l_qc = .false.
      if(present(rqccuten))then
        if ( f_qc ) l_qc = .true.
      endif
      l_qi = .false.
      if(present(rqicuten))then
        if ( f_qi ) l_qi = .true.
      endif

!-------------  j loop (outer) --------------------------------------------------

      DO jb0 = jts, jte, nrb
        jb1 = MIN(jte, jb0+nrb-1)
! K1 (F2: driver part + tiecnv prep only; K1 was split in three kernels to cut registers 208 -> 94/132/150)
!$acc parallel loop gang vector collapse(2) private(islot, k, km, kp, zz) async(1)
        do j=jb0,jb1
        do i=its,ite
          islot = (j-jb0)*im + (i-its) + 1
          cu_act_flag(i,j)=.true.

! --------------- compute zi and zl -----------------------------------------
        tkd_zi(islot,kts)=0.0

      do k=kts+1,kte
        km=k-1
          tkd_zi(islot,k)=tkd_zi(islot,km)+dz8w(i,km,j)
      enddo

      do k=kts+1,kte
        km=k-1
          tkd_zl(islot,km)=(tkd_zi(islot,k)+tkd_zi(islot,km))*0.5
      enddo

        tkd_zl(islot,kte)=2.*tkd_zi(islot,kte)-tkd_zl(islot,kte-1)

! --------------- end compute zi and zl -------------------------------------
        tkd_slimsk(islot)=int(abs(xland(i,j)-2.))

      do k=kts,kte
        kp=k+1
          tkd_dot(islot,k)=-0.5*g*rho3d(i,k,j)*(w(i,k,j)+w(i,kp,j))
      enddo

      do k=kts,kte
        zz = kte+1-k        
          tkd_u1(islot,zz)=u3d(i,k,j)
          tkd_v1(islot,zz)=v3d(i,k,j)
          tkd_t1(islot,zz)=t3d(i,k,j)
          tkd_q1(islot,zz)= qv3d(i,k,j)
          if(itimestep == 1) then
             tkd_q1b(islot,zz)=0.
             tkd_q1bl(islot,zz)=0.
          else
             tkd_q1b(islot,zz)=qvften(i,k,j)
             tkd_q1bl(islot,zz)=qvpblten(i,k,j)
          endif
          tkd_q2(islot,zz)=qc3d(i,k,j)
          tkd_q3(islot,zz)=qi3d(i,k,j)
          tkd_omg(islot,zz)=tkd_dot(islot,k)
          tkd_ght(islot,zz)=tkd_zl(islot,k)
          tkd_prsl(islot,zz) = pcps(i,k,j)
      enddo

      do k=kts,kte+1
        zz = kte+2-k
          tkd_prsi(islot,zz) = p8w(i,k,j)
      enddo 


!###############before call tiecnv, we need evap########################
!       evap is the vapor flux at the surface
!########################################################################
!
        tkd_evap(islot) = qfx(i,j)
!########################################################################
      call tiecnv(tkd_u1,tkd_v1,tkd_t1,tkd_q1,tkd_q2,tkd_q3,tkd_q1b,tkd_q1bl,tkd_ght,tkd_omg,tkd_prsl,tkd_prsi,tkd_evap, &
     & tkd_rn,tkd_slimsk,tkd_ktype,nslot_a,kx,kx+1,tkd_sig1,delt,islot)
        enddo
        enddo
! K1a (F2): cumastr_new part a up to cuasc_new, one column per thread
!$acc parallel loop gang vector collapse(2) private(islot) async(1)
        do j=jb0,jb1
        do i=its,ite
          islot = (j-jb0)*im + (i-its) + 1
      call tiecnv_a1(tkd_u1,tkd_v1,tkd_t1,tkd_q1,tkd_q2,tkd_q3,tkd_q1b,tkd_q1bl,tkd_ght,tkd_omg,tkd_prsl,tkd_prsi,tkd_evap, &
     & tkd_rn,tkd_slimsk,tkd_ktype,nslot_a,kx,kx+1,tkd_sig1,delt,islot)
        enddo
        enddo
! K1b (F2): first cloud ascent (cuasc_new) of cumastr_new part a, one column per thread
!$acc parallel loop gang vector collapse(2) private(islot) async(1)
        do j=jb0,jb1
        do i=its,ite
          islot = (j-jb0)*im + (i-its) + 1
      call tiecnv_a2(tkd_u1,tkd_v1,tkd_t1,tkd_q1,tkd_q2,tkd_q3,tkd_q1b,tkd_q1bl,tkd_ght,tkd_omg,tkd_prsl,tkd_prsi,tkd_evap, &
     & tkd_rn,tkd_slimsk,tkd_ktype,nslot_a,kx,kx+1,tkd_sig1,delt,islot)
        enddo
        enddo
! R1: row any(ldcum) after the first cuasc_new
!$acc parallel loop gang vector private(jr, islot, lrow) async(1)
        do j=jb0,jb1
          jr = j-jb0+1
          lrow = .false.
!$acc loop seq
          do i=its,ite
            islot = (j-jb0)*im + (i-its) + 1
            if (tkc_locum(islot)) lrow = .true.
          enddo
          tk_rowcum(jr) = lrow
        enddo
! K2
!$acc parallel loop gang vector collapse(2) private(islot, jr) async(1)
        do j=jb0,jb1
        do i=its,ite
          islot = (j-jb0)*im + (i-its) + 1
          jr = j-jb0+1
          if (tk_rowcum(jr)) then
      call tiecnv_b(tkd_u1,tkd_v1,tkd_t1,tkd_q1,tkd_q2,tkd_q3,tkd_q1b,tkd_q1bl,tkd_ght,tkd_omg,tkd_prsl,tkd_prsi,tkd_evap, &
     & tkd_rn,tkd_slimsk,tkd_ktype,nslot_a,kx,kx+1,tkd_sig1,delt,islot)
          endif
        enddo
        enddo
! R2: row min(kctop) after the second cuasc_new
!$acc parallel loop gang vector private(jr, islot, itop_r) async(1)
        do j=jb0,jb1
          jr = j-jb0+1
          itop_r = kx
!$acc loop seq
          do i=its,ite
            islot = (j-jb0)*im + (i-its) + 1
            itop_r = min(itop_r, tkc_ictop(islot))
          enddo
          tk_rowtop(jr) = itop_r
        enddo
! K3a (F2): cumastr_new part c (cuflx/cudtdq/cududv) for rows with R1 true, one column per thread
!$acc parallel loop gang vector collapse(2) private(islot, jr) async(1)
        do j=jb0,jb1
        do i=its,ite
          islot = (j-jb0)*im + (i-its) + 1
          jr = j-jb0+1
      call tiecnv_c0(tkd_u1,tkd_v1,tkd_t1,tkd_q1,tkd_q2,tkd_q3,tkd_q1b,tkd_q1bl,tkd_ght,tkd_omg,tkd_prsl,tkd_prsi,tkd_evap, &
     & tkd_rn,tkd_slimsk,tkd_ktype,nslot_a,kx,kx+1,tkd_sig1,delt,islot,tk_rowcum(jr),tk_rowtop(jr))
        enddo
        enddo
! K3 (F2: tiecnv tail + driver tail; cumastr_new part c moved to K3a)
!$acc parallel loop gang vector collapse(2) private(islot, jr, k, zz) async(1)
        do j=jb0,jb1
        do i=its,ite
          islot = (j-jb0)*im + (i-its) + 1
          jr = j-jb0+1
      call tiecnv_c(tkd_u1,tkd_v1,tkd_t1,tkd_q1,tkd_q2,tkd_q3,tkd_q1b,tkd_q1bl,tkd_ght,tkd_omg,tkd_prsl,tkd_prsi,tkd_evap, &
     & tkd_rn,tkd_slimsk,tkd_ktype,nslot_a,kx,kx+1,tkd_sig1,delt,islot,tk_rowcum(jr),tk_rowtop(jr))
         raincv(i,j)=tkd_rn(islot)/stepcu
         pratec(i,j)=tkd_rn(islot)/(stepcu * dt)

      do k=kts,kte
        zz = kte+1-k
          rthcuten(i,k,j)=(tkd_t1(islot,zz)-t3d(i,k,j))/pi3d(i,k,j)*rdelt
          rqvcuten(i,k,j)=(tkd_q1(islot,zz)-qv3d(i,k,j))*rdelt
          rucuten(i,k,j) =(tkd_u1(islot,zz)-u3d(i,k,j))*rdelt
          rvcuten(i,k,j) =(tkd_v1(islot,zz)-v3d(i,k,j))*rdelt 
      enddo

      if (l_qc) then
          do k=kts,kte
            zz = kte+1-k
              rqccuten(i,k,j)=(tkd_q2(islot,zz)-qc3d(i,k,j))*rdelt
          enddo
        endif

      if (l_qi) then
          do k=kts,kte
            zz = kte+1-k
              rqicuten(i,k,j)=(tkd_q3(islot,zz)-qi3d(i,k,j))*rdelt
          enddo
        endif


        enddo
        enddo
      ENDDO
! F2 (async): K1/K1a/K1b/R1/K2/R2/K3a/K3 of every batch run on queue 1 without host waits; this is the one drain of
!    queue 1 for the call, before any host code can read raincv/pratec/cu_act_flag/r*cuten (the driver
!    copies tmppratec back to pratec after the tile loop).
!$acc wait(1)

   end subroutine cu_tiedtke

!====================================================================
   subroutine tiedtkeinit(rthcuten,rqvcuten,rqccuten,rqicuten,          &
                     rucuten,rvcuten,                                   &
                     restart,p_qc,p_qi,p_first_scalar,                  &
                     allowed_to_read,                                   &
                     ids, ide, jds, jde, kds, kde,                      &
                     ims, ime, jms, jme, kms, kme,                      &
                     its, ite, jts, jte, kts, kte)
!--------------------------------------------------------------------
   implicit none
!--------------------------------------------------------------------
   logical , intent(in)           ::  allowed_to_read,restart
   integer , intent(in)           ::  ids, ide, jds, jde, kds, kde, &
                                      ims, ime, jms, jme, kms, kme, &
                                      its, ite, jts, jte, kts, kte
   integer , intent(in)           ::  p_first_scalar, p_qi, p_qc

   real,     dimension( ims:ime , kms:kme , jms:jme ) , intent(out) ::  &
                                                              rthcuten, &
                                                              rqvcuten, &
                                                              rqccuten, &
                                                              rqicuten, &
                                                              rucuten,rvcuten 

   integer :: i, j, k, itf, jtf, ktf

   jtf=min0(jte,jde-1)
   ktf=min0(kte,kde-1)
   itf=min0(ite,ide-1)

   if(.not.restart)then
     do j=jts,jtf
     do k=kts,ktf
     do i=its,itf
       rthcuten(i,k,j)=0.
       rqvcuten(i,k,j)=0.
       rucuten(i,k,j)=0.
       rvcuten(i,k,j)=0.
     enddo
     enddo
     enddo

     if (p_qc .ge. p_first_scalar) then
        do j=jts,jtf
        do k=kts,ktf
        do i=its,itf
           rqccuten(i,k,j)=0.
        enddo
        enddo
        enddo
     endif

     if (p_qi .ge. p_first_scalar) then
        do j=jts,jtf
        do k=kts,ktf
        do i=its,itf
           rqicuten(i,k,j)=0.
        enddo
        enddo
        enddo
     endif
   endif

      end subroutine tiedtkeinit

! ------------------------------------------------------------------------

!------------this is the combined version for tiedtke---------------
!----------------------------------------------------------------
!  in this module only the mass flux convection scheme of the ecmwf is included
!+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
!#############################################################
!
!             level 1 subroutines
!
!#############################################################
!********************************************************
!        subroutine tiecnv
!********************************************************
      subroutine tiecnv(pu, pv, pt, pqv, pqc, pqi, pqvf, pqvbl, poz, pomg, pap, paph, evap, zprecc, lndj, ktype, lq, km, &
     & km1, sig1, dt, j)
!$acc routine seq
!-----------------------------------------------------------------
!  this is the interface between the meso-scale model and the mass 
!  flux convection module
!-----------------------------------------------------------------
      implicit none

      real pu(lq,km),pv(lq,km),pt(lq,km),pqv(lq,km),pqvf(lq,km)
      real poz(lq,km),pomg(lq,km),evap(lq),zprecc(lq),pqvbl(lq,km)

      real pap(lq,km), paph(lq,km1)
      real pqc(lq,km), pqi(lq,km)

      real sig1(km)
      integer ktype(lq), lndj(lq)
      real  dt

      real tt
      real ztmst,ztpp1,fliq,fice,ztc,zalf
      integer i,j,k,lq,lp,km,km1
!     real tlucua
!     external tlucua

      ztmst=dt
!  masv flux diagnostics.

        tkc_zrain(j)=0.0
        tkc_locum(j)=.false.
        tkc_prsfc(j)=0.0
        tkc_pssfc(j)=0.0
        tkc_paprc(j)=0.0
        tkc_paprs(j)=0.0
        tkc_paprsm(j)=0.0
        tkc_pqhfl(j)=evap(j)

!     convert model variables for mflux scheme

      do  k=1,km
          tkc_ptte(j,k)=0.0
          tkc_pcte(j,k)=0.0
          tkc_pvom(j,k)=0.0
          tkc_pvol(j,k)=0.0
          tkc_ztp1(j,k)=pt(j,k)
          tkc_zqp1(j,k)=pqv(j,k)/(1.0+pqv(j,k))
          tkc_pum1(j,k)=pu(j,k)
          tkc_pvm1(j,k)=pv(j,k)
          tkc_pverv(j,k)=pomg(j,k)
          tkc_pgeo(j,k)=g*poz(j,k)
          tt=tkc_ztp1(j,k)
          tkc_zqsat(j,k)=tlucua(tt,j)/pap(j,k)
          tkc_zqsat(j,k)=min(0.5,tkc_zqsat(j,k))
          tkc_zqsat(j,k)=tkc_zqsat(j,k)/(1.-vtmpc1*tkc_zqsat(j,k))
          tkc_pqte(j,k)=pqvf(j,k)+pqvbl(j,k)
          tkc_zqq(j,k)=tkc_pqte(j,k)
      end do
!
!-----------------------------------------------------------------------
!*    2.     call 'cumastr'(master-routine for cumulus parameterization)
!
      return
      end subroutine tiecnv

      subroutine tiecnv_b(pu, pv, pt, pqv, pqc, pqi, pqvf, pqvbl, poz, pomg, pap, paph, evap, zprecc, lndj, ktype, lq, km, &
     & km1, sig1, dt, j)
!$acc routine seq
!-----------------------------------------------------------------
!  this is the interface between the meso-scale model and the mass 
!  flux convection module
!-----------------------------------------------------------------
      implicit none

      real pu(lq,km),pv(lq,km),pt(lq,km),pqv(lq,km),pqvf(lq,km)
      real poz(lq,km),pomg(lq,km),evap(lq),zprecc(lq),pqvbl(lq,km)

      real pap(lq,km), paph(lq,km1)
      real pqc(lq,km), pqi(lq,km)

      real sig1(km)
      integer ktype(lq), lndj(lq)
      real  dt

      real tt
      real ztmst,ztpp1,fliq,fice,ztc,zalf
      integer i,j,k,lq,lp,km,km1
!     real tlucua
!     external tlucua

      ztmst=dt
      call cumastr_new_b(lq, km, km1, km-1, tkc_ztp1, tkc_zqp1, tkc_pum1, tkc_pvm1, tkc_pverv, tkc_zqsat, tkc_pqhfl, ztmst, &
     & pap, paph, tkc_pgeo, tkc_ptte, tkc_pqte, &
      & tkc_pvom, tkc_pvol, tkc_prsfc, tkc_pssfc, tkc_paprc, tkc_paprsm, tkc_paprs, tkc_locum, ktype, tkc_icbot, tkc_ictop, &
     & tkc_ztu, tkc_zqu, tkc_zlu, tkc_zlude, tkc_zmfu, tkc_zmfd, tkc_zrain, &
     & tkc_pcte, sig1, lndj, j)
      return
      end subroutine tiecnv_b

      subroutine tiecnv_a1(pu, pv, pt, pqv, pqc, pqi, pqvf, pqvbl, poz, pomg, pap, paph, evap, zprecc, lndj, ktype, lq, km, &
     & km1, sig1, dt, j)
!$acc routine seq
!-----------------------------------------------------------------
!  this is the interface between the meso-scale model and the mass 
!  flux convection module
!-----------------------------------------------------------------
      implicit none

      real pu(lq,km),pv(lq,km),pt(lq,km),pqv(lq,km),pqvf(lq,km)
      real poz(lq,km),pomg(lq,km),evap(lq),zprecc(lq),pqvbl(lq,km)

      real pap(lq,km), paph(lq,km1)
      real pqc(lq,km), pqi(lq,km)

      real sig1(km)
      integer ktype(lq), lndj(lq)
      real  dt

      real tt
      real ztmst,ztpp1,fliq,fice,ztc,zalf
      integer i,j,k,lq,lp,km,km1
!     real tlucua
!     external tlucua

      ztmst=dt
      call cumastr_new(lq, km, km1, km-1, tkc_ztp1, tkc_zqp1, tkc_pum1, tkc_pvm1, tkc_pverv, tkc_zqsat, tkc_pqhfl, ztmst, &
     & pap, paph, tkc_pgeo, tkc_ptte, tkc_pqte, &
      & tkc_pvom, tkc_pvol, tkc_prsfc, tkc_pssfc, tkc_paprc, tkc_paprsm, tkc_paprs, tkc_locum, ktype, tkc_icbot, tkc_ictop, &
     & tkc_ztu, tkc_zqu, tkc_zlu, tkc_zlude, tkc_zmfu, tkc_zmfd, tkc_zrain, &
     & tkc_pcte, sig1, lndj, j)
      return
      end subroutine tiecnv_a1

      subroutine tiecnv_a2(pu, pv, pt, pqv, pqc, pqi, pqvf, pqvbl, poz, pomg, pap, paph, evap, zprecc, lndj, ktype, lq, km, &
     & km1, sig1, dt, j)
!$acc routine seq
!-----------------------------------------------------------------
!  this is the interface between the meso-scale model and the mass 
!  flux convection module
!-----------------------------------------------------------------
      implicit none

      real pu(lq,km),pv(lq,km),pt(lq,km),pqv(lq,km),pqvf(lq,km)
      real poz(lq,km),pomg(lq,km),evap(lq),zprecc(lq),pqvbl(lq,km)

      real pap(lq,km), paph(lq,km1)
      real pqc(lq,km), pqi(lq,km)

      real sig1(km)
      integer ktype(lq), lndj(lq)
      real  dt

      real tt
      real ztmst,ztpp1,fliq,fice,ztc,zalf
      integer i,j,k,lq,lp,km,km1
!     real tlucua
!     external tlucua

      ztmst=dt
      call cumastr_new_a2(lq, km, km1, km-1, tkc_ztp1, tkc_zqp1, tkc_pum1, tkc_pvm1, tkc_pverv, tkc_zqsat, tkc_pqhfl, ztmst, &
     & pap, paph, tkc_pgeo, tkc_ptte, tkc_pqte, &
      & tkc_pvom, tkc_pvol, tkc_prsfc, tkc_pssfc, tkc_paprc, tkc_paprsm, tkc_paprs, tkc_locum, ktype, tkc_icbot, tkc_ictop, &
     & tkc_ztu, tkc_zqu, tkc_zlu, tkc_zlude, tkc_zmfu, tkc_zmfd, tkc_zrain, &
     & tkc_pcte, sig1, lndj, j)
      return
      end subroutine tiecnv_a2

      subroutine tiecnv_c(pu, pv, pt, pqv, pqc, pqi, pqvf, pqvbl, poz, pomg, pap, paph, evap, zprecc, lndj, ktype, lq, km, &
     & km1, sig1, dt, j, krowcum, kitop)
!$acc routine seq
!-----------------------------------------------------------------
!  this is the interface between the meso-scale model and the mass 
!  flux convection module
!-----------------------------------------------------------------
      implicit none

      real pu(lq,km),pv(lq,km),pt(lq,km),pqv(lq,km),pqvf(lq,km)
      real poz(lq,km),pomg(lq,km),evap(lq),zprecc(lq),pqvbl(lq,km)

      real pap(lq,km), paph(lq,km1)
      real pqc(lq,km), pqi(lq,km)

      real sig1(km)
      integer ktype(lq), lndj(lq)
      real  dt

      real tt
      real ztmst,ztpp1,fliq,fice,ztc,zalf
      integer i,j,k,lq,lp,km,km1
!     real tlucua
!     external tlucua

      LOGICAL :: krowcum
      INTEGER :: kitop
      ztmst=dt
!
!     to include the cloud water and cloud ice detrained from convection
!
      if(fdbk.ge.1.0e-9) then
      do k=1,km
      if(tkc_pcte(j,k).gt.0.0) then
        ztpp1=pt(j,k)+tkc_ptte(j,k)*ztmst
        if(ztpp1.ge.t000) then
           fliq=1.0
           zalf=0.0
        else if(ztpp1.le.hgfr) then
           fliq=0.0
           zalf=alf
        else
           ztc=ztpp1-t000
           fliq=0.0059+0.9941*exp(-0.003102*ztc*ztc)
           zalf=alf
        endif
        fice=1.0-fliq
        pqc(j,k)=pqc(j,k)+fliq*tkc_pcte(j,k)*ztmst
        pqi(j,k)=pqi(j,k)+fice*tkc_pcte(j,k)*ztmst
        tkc_ptte(j,k)=tkc_ptte(j,k)-zalf*rcpd*fliq*tkc_pcte(j,k)
      endif
      end do
      endif
!
      do k=1,km
          pt(j,k)=tkc_ztp1(j,k)+tkc_ptte(j,k)*ztmst
          tkc_zqp1(j,k)=tkc_zqp1(j,k)+(tkc_pqte(j,k)-tkc_zqq(j,k))*ztmst
          pqv(j,k)=tkc_zqp1(j,k)/(1.0-tkc_zqp1(j,k))
      end do
        zprecc(j)=amax1(0.0,(tkc_prsfc(j)+tkc_pssfc(j))*ztmst)
      if (lmfdudv) then
        do  k=1,km
            pu(j,k)=pu(j,k)+tkc_pvom(j,k)*ztmst
            pv(j,k)=pv(j,k)+tkc_pvol(j,k)*ztmst
        end do
      endif
!
      return
      end subroutine tiecnv_c

      subroutine tiecnv_c0(pu, pv, pt, pqv, pqc, pqi, pqvf, pqvbl, poz, pomg, pap, paph, evap, zprecc, lndj, ktype, lq, km, &
     & km1, sig1, dt, j, krowcum, kitop)
!$acc routine seq
!-----------------------------------------------------------------
!  this is the interface between the meso-scale model and the mass 
!  flux convection module
!-----------------------------------------------------------------
      implicit none

      real pu(lq,km),pv(lq,km),pt(lq,km),pqv(lq,km),pqvf(lq,km)
      real poz(lq,km),pomg(lq,km),evap(lq),zprecc(lq),pqvbl(lq,km)

      real pap(lq,km), paph(lq,km1)
      real pqc(lq,km), pqi(lq,km)

      real sig1(km)
      integer ktype(lq), lndj(lq)
      real  dt

      real tt
      real ztmst,ztpp1,fliq,fice,ztc,zalf
      integer i,j,k,lq,lp,km,km1
!     real tlucua
!     external tlucua

      LOGICAL :: krowcum
      INTEGER :: kitop
      ztmst=dt
      if (krowcum) then
      call cumastr_new_c(lq, km, km1, km-1, tkc_ztp1, tkc_zqp1, tkc_pum1, tkc_pvm1, tkc_pverv, tkc_zqsat, tkc_pqhfl, ztmst, &
     & pap, paph, tkc_pgeo, tkc_ptte, tkc_pqte, &
      & tkc_pvom, tkc_pvol, tkc_prsfc, tkc_pssfc, tkc_paprc, tkc_paprsm, tkc_paprs, tkc_locum, ktype, tkc_icbot, tkc_ictop, &
     & tkc_ztu, tkc_zqu, tkc_zlu, tkc_zlude, tkc_zmfu, tkc_zmfd, tkc_zrain, &
     & tkc_pcte, sig1, lndj, j, kitop)
      endif
      return
      end subroutine tiecnv_c0


!#############################################################
!
!             level 2 subroutines
!
!#############################################################
!***********************************************************
!           subroutine cumastr_new
!***********************************************************
      subroutine cumastr_new(klon, klev, klevp1, klevm1, pten, pqen, puen, pven, pverv, pqsen, pqhfl, ztmst, pap, paph, &
     & pgeo, ptte, pqte, pvom, pvol, prsfc, pssfc, paprc, paprsm, paprs, ldcum, ktype, kcbot, kctop, ptu, pqu, plu, plude, &
     & pmfu, pmfd, prain, pcte, sig1, lndj, jl)
!$acc routine seq
!
!***cumastr*  master routine for cumulus massflux-scheme
!     m.tiedtke      e.c.m.w.f.     1986/1987/1989
!***purpose
!   -------
!          this routine computes the physical tendencies of the
!     prognostic variables t,q,u and v due to convective processes.
!     processes considered are: convective fluxes, formation of
!     precipitation, evaporation of falling rain below cloud base,
!     saturated cumulus downdrafts.
!***interface.
!   ----------
!          *cumastr* is called from *mssflx*
!     the routine takes its input from the long-term storage
!     t,q,u,v,phi and p and moisture tendencies.
!     it returns its output to the same space
!      1.modified tendencies of model variables
!      2.rates of convective precipitation
!        (used in subroutine surf)
!      3.cloud base, cloud top and precip for radiation
!        (used in subroutine cloud)
!***method
!   ------
!     parameterization is done using a massflux-scheme.
!        (1) define constants and parameters
!        (2) specify values (t,q,qs...) at half levels and
!            initialize updraft- and downdraft-values in 'cuini'
!        (3) calculate cloud base in 'cubase'
!            and specify cloud base massflux from pbl moisture budget
!        (4) do cloud ascent in 'cuasc' in absence of downdrafts
!        (5) do downdraft calculations:
!              (a) determine values at lfs in 'cudlfs'
!              (b) determine moist descent in 'cuddraf'
!              (c) recalculate cloud base massflux considering the
!                  effect of cu-downdrafts
!        (6) do final cloud ascent in 'cuasc'
!        (7) do final adjusments to convective fluxes in 'cuflx',
!            do evaporation in subcloud layer
!        (8) calculate increments of t and q in 'cudtdq'
!        (9) calculate increments of u and v in 'cududv'
!***externals.
!   ----------
!       cuini:  initializes values at vertical grid used in cu-parametr.
!       cubase: cloud base calculation for penetr.and shallow convection
!       cuasc:  cloud ascent for entraining plume
!       cudlfs: determines values at lfs for downdrafts
!       cuddraf:does moist descent for cumulus downdrafts
!       cuflx:  final adjustments to convective fluxes (also in pbl)
!       cudqdt: updates tendencies for t and q
!       cududv: updates tendencies for u and v
!***switches.
!   --------
!          lmfpen=.t.   penetrative convection is switched on
!          lmfscv=.t.   shallow convection is switched on
!          lmfmid=.t.   midlevel convection is switched on
!          lmfdd=.t.    cumulus downdrafts switched on
!          lmfdudv=.t.  cumulus friction switched on
!***
!     model parameters (defined in subroutine cuparam)
!     ------------------------------------------------
!     entrpen    entrainment rate for penetrative convection
!     entrscv    entrainment rate for shallow convection
!     entrmid    entrainment rate for midlevel convection
!     entrdd     entrainment rate for cumulus downdrafts
!     cmfctop    relative cloud massflux at level above nonbuoyancy
!                level
!     cmfcmax    maximum massflux value allowed for
!     cmfcmin    minimum massflux value (for safety)
!     cmfdeps    fractional massflux for downdrafts at lfs
!     cprcon     coefficient for conversion from cloud water to rain
!***reference.
!   ----------
!          paper on massflux scheme (tiedtke,1989)
!-----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   klevm1
      real      ztmst
      real zcons2
      integer   jk,jl,ikb
      real      zqumqe, zdqmin, zmfmax, zalvdcp, zqalv
      real      zhsat, zgam, zzz, zhhat, zbi, zro, zdz, zdhdz, zdepth
      real      zfac, zrh, zpbmpt, dept, zht, zeps
      integer   icum, itopm2
      real     pten(klon,klev),        pqen(klon,klev), &
              puen(klon,klev),        pven(klon,klev),  &
              ptte(klon,klev),        pqte(klon,klev),  &
              pvom(klon,klev),        pvol(klon,klev),  &
              pqsen(klon,klev),       pgeo(klon,klev),  &
              pap(klon,klev),         paph(klon,klevp1),& 
              pverv(klon,klev),       pqhfl(klon)
      real     ptu(klon,klev),         pqu(klon,klev),  &
              plu(klon,klev),         plude(klon,klev), &
              pmfu(klon,klev),        pmfd(klon,klev),  &
              paprc(klon),            paprs(klon),      &
              paprsm(klon),           prain(klon),      &
              prsfc(klon),            pssfc(klon)
      real pcte(klon,klev)
      real     sig1(klev)
      integer kcbot(klon), kctop(klon), ktype(klon), ktop0, lndj(klon)
      logical  ldcum(klon)
      logical llo1
!-------------------------------------------
!     1.    specify constants and parameters
!-------------------------------------------
      zcons2=1./(g*ztmst)
!--------------------------------------------------------------
!*    2.    initialize values at vertical grid points in 'cuini'
!--------------------------------------------------------------
      call cuini(klon, klev, klevp1, klevm1, pten, pqen, pqsen, puen, pven, pverv, pgeo, paph, tkm_zgeoh, tkm_ztenh, &
     & tkm_zqenh, tkm_zqsenh, &
      & tkm_ilwmin, ptu, pqu, tkm_ztd, tkm_zqd, tkm_zuu, tkm_zvu, tkm_zud, tkm_zvd, pmfu, pmfd, tkm_zmfus, tkm_zmfds, &
     & tkm_zmfuq, tkm_zmfdq, tkm_zdmfup, tkm_zdmfdp, tkm_zdpmel, plu, &
     & plude, tkm_ilab, jl)
!----------------------------------
!*    3.0   cloud base calculations
!----------------------------------
!*         (a) determine cloud base values in 'cubase'
!          -------------------------------------------
      call cubase(klon, klev, klevp1, klevm1, tkm_ztenh, tkm_zqenh, tkm_zgeoh, paph, ptu, pqu, plu, puen, pven, tkm_zuu, &
     & tkm_zvu, ldcum, kcbot, &
     & tkm_ilab, jl)
!*          (b) determine total moisture convergence and
!*              then decide on type of cumulus convection
!               -----------------------------------------
       jk=1
       tkm_zdqcv(jl) =pqte(jl,jk)*(paph(jl,jk+1)-paph(jl,jk))
       tkm_zdqpbl(jl)=0.0
       tkm_idtop(jl)=0

       do jk=2,klev
       tkm_zdqcv(jl)=tkm_zdqcv(jl)+pqte(jl,jk)*(paph(jl,jk+1)-paph(jl,jk))
       if(jk.ge.kcbot(jl)) tkm_zdqpbl(jl)=tkm_zdqpbl(jl)+pqte(jl,jk)  &
                                    *(paph(jl,jk+1)-paph(jl,jk))
       end do

         ktype(jl)=0
      if(tkm_zdqcv(jl).gt.max(0.,1.1*pqhfl(jl)*g)) then
         ktype(jl)=1
      else
         ktype(jl)=2
      endif

!*         (c) determine moisture supply for boundary layer
!*             and determine cloud base massflux ignoring
!*             the effects of downdrafts at this stage
!              ------------------------------------------
      ikb=kcbot(jl)
      zqumqe=pqu(jl,ikb)+plu(jl,ikb)-tkm_zqenh(jl,ikb)
      zdqmin=max(0.01*tkm_zqenh(jl,ikb),1.e-10)
      if(tkm_zdqpbl(jl).gt.0..and.zqumqe.gt.zdqmin.and.ldcum(jl)) then
         tkm_zmfub(jl)=tkm_zdqpbl(jl)/(g*max(zqumqe,zdqmin))
      else
         tkm_zmfub(jl)=0.01
         ldcum(jl)=.false.
      endif
      zmfmax=(paph(jl,ikb)-paph(jl,ikb-1))*zcons2
      tkm_zmfub(jl)=min(tkm_zmfub(jl),zmfmax)
!------------------------------------------------------
!*    4.0   determine cloud ascent for entraining plume
!------------------------------------------------------
!*         (a) estimate cloud height for entrainment/detrainment
!*             calculations in cuasc (max.possible cloud height
!*             for non-entraining plume, following a.-s.,1974)
! -------------------------------------------------------------
      ikb=kcbot(jl)
      tkm_zhcbase(jl)=cpd*ptu(jl,ikb)+tkm_zgeoh(jl,ikb)+alv*pqu(jl,ikb)
      tkm_ictop0(jl)=kcbot(jl)-1

      zalvdcp=alv/cpd
      zqalv=1./alv
      do jk=klevm1,3,-1
      zhsat=cpd*tkm_ztenh(jl,jk)+tkm_zgeoh(jl,jk)+alv*tkm_zqsenh(jl,jk)
      zgam=c5les*zalvdcp*tkm_zqsenh(jl,jk)/  &
          ((1.-vtmpc1*tkm_zqsenh(jl,jk))*(tkm_ztenh(jl,jk)-c4les)**2)
      zzz=cpd*tkm_ztenh(jl,jk)*0.608
      zhhat=zhsat-(zzz+zgam*zzz)/(1.+zgam*zzz*zqalv)* &
                 max(tkm_zqsenh(jl,jk)-tkm_zqenh(jl,jk),0.)
      tkm_zhhatt(jl,jk)=zhhat
      if(jk.lt.tkm_ictop0(jl).and.tkm_zhcbase(jl).gt.zhhat) tkm_ictop0(jl)=jk
      end do

      jk=kcbot(jl)
      zhsat=cpd*tkm_ztenh(jl,jk)+tkm_zgeoh(jl,jk)+alv*tkm_zqsenh(jl,jk)
      zgam=c5les*zalvdcp*tkm_zqsenh(jl,jk)/   &
          ((1.-vtmpc1*tkm_zqsenh(jl,jk))*(tkm_ztenh(jl,jk)-c4les)**2)
      zzz=cpd*tkm_ztenh(jl,jk)*0.608
      zhhat=zhsat-(zzz+zgam*zzz)/(1.+zgam*zzz*zqalv)* &
                 max(tkm_zqsenh(jl,jk)-tkm_zqenh(jl,jk),0.)
      tkm_zhhatt(jl,jk)=zhhat
!
! find lowest possible org. detrainment level
!
         tkm_zhmin(jl) = 0.
         if( ldcum(jl).and.ktype(jl).eq.1 ) then
            tkm_ihmin(jl) = kcbot(jl)
         else
            tkm_ihmin(jl) = -1
         end if
!
      zbi = 1./(25.*g)
      do jk = klev, 1, -1
      llo1 = ldcum(jl).and.ktype(jl).eq.1.and.tkm_ihmin(jl).eq.kcbot(jl)
      if (llo1.and.jk.lt.kcbot(jl).and.jk.ge.tkm_ictop0(jl)) then
        ikb = kcbot(jl)
        zro = rd*tkm_ztenh(jl,jk)/(g*paph(jl,jk))
        zdz = (paph(jl,jk)-paph(jl,jk-1))*zro
        zdhdz=(cpd*(pten(jl,jk-1)-pten(jl,jk))+alv*(pqen(jl,jk-1)-   &
          pqen(jl,jk))+(pgeo(jl,jk-1)-pgeo(jl,jk)))*g/(pgeo(jl,      &
          jk-1)-pgeo(jl,jk))
        zdepth = tkm_zgeoh(jl,jk) - tkm_zgeoh(jl,ikb)
        zfac = sqrt(1.+zdepth*zbi)
        tkm_zhmin(jl) = tkm_zhmin(jl) + zdhdz*zfac*zdz
        zrh = -alv*(tkm_zqsenh(jl,jk)-tkm_zqenh(jl,jk))*zfac
        if (tkm_zhmin(jl).gt.zrh) tkm_ihmin(jl) = jk
      end if
      end do
 
      if (ldcum(jl).and.ktype(jl).eq.1) then
        if (tkm_ihmin(jl).lt.tkm_ictop0(jl)) tkm_ihmin(jl) = tkm_ictop0(jl)
      end if
      if(ktype(jl).eq.1) then
        tkm_zentr(jl)=entrpen
      else
        tkm_zentr(jl)=entrscv
      endif
      if(lndj(jl).eq.1) tkm_zentr(jl)=tkm_zentr(jl)*1.1
!*         (b) do ascent in 'cuasc'in absence of downdrafts
!----------------------------------------------------------
      return
      end subroutine cumastr_new
      subroutine cumastr_new_a2(klon, klev, klevp1, klevm1, pten, pqen, puen, pven, pverv, pqsen, pqhfl, ztmst, pap, paph, &
     & pgeo, ptte, pqte, pvom, pvol, prsfc, pssfc, paprc, paprsm, paprs, ldcum, ktype, kcbot, kctop, ptu, pqu, plu, plude, &
     & pmfu, pmfd, prain, pcte, sig1, lndj, jl)
!$acc routine seq
!
!***cumastr*  master routine for cumulus massflux-scheme
!     m.tiedtke      e.c.m.w.f.     1986/1987/1989
!***purpose
!   -------
!          this routine computes the physical tendencies of the
!     prognostic variables t,q,u and v due to convective processes.
!     processes considered are: convective fluxes, formation of
!     precipitation, evaporation of falling rain below cloud base,
!     saturated cumulus downdrafts.
!***interface.
!   ----------
!          *cumastr* is called from *mssflx*
!     the routine takes its input from the long-term storage
!     t,q,u,v,phi and p and moisture tendencies.
!     it returns its output to the same space
!      1.modified tendencies of model variables
!      2.rates of convective precipitation
!        (used in subroutine surf)
!      3.cloud base, cloud top and precip for radiation
!        (used in subroutine cloud)
!***method
!   ------
!     parameterization is done using a massflux-scheme.
!        (1) define constants and parameters
!        (2) specify values (t,q,qs...) at half levels and
!            initialize updraft- and downdraft-values in 'cuini'
!        (3) calculate cloud base in 'cubase'
!            and specify cloud base massflux from pbl moisture budget
!        (4) do cloud ascent in 'cuasc' in absence of downdrafts
!        (5) do downdraft calculations:
!              (a) determine values at lfs in 'cudlfs'
!              (b) determine moist descent in 'cuddraf'
!              (c) recalculate cloud base massflux considering the
!                  effect of cu-downdrafts
!        (6) do final cloud ascent in 'cuasc'
!        (7) do final adjusments to convective fluxes in 'cuflx',
!            do evaporation in subcloud layer
!        (8) calculate increments of t and q in 'cudtdq'
!        (9) calculate increments of u and v in 'cududv'
!***externals.
!   ----------
!       cuini:  initializes values at vertical grid used in cu-parametr.
!       cubase: cloud base calculation for penetr.and shallow convection
!       cuasc:  cloud ascent for entraining plume
!       cudlfs: determines values at lfs for downdrafts
!       cuddraf:does moist descent for cumulus downdrafts
!       cuflx:  final adjustments to convective fluxes (also in pbl)
!       cudqdt: updates tendencies for t and q
!       cududv: updates tendencies for u and v
!***switches.
!   --------
!          lmfpen=.t.   penetrative convection is switched on
!          lmfscv=.t.   shallow convection is switched on
!          lmfmid=.t.   midlevel convection is switched on
!          lmfdd=.t.    cumulus downdrafts switched on
!          lmfdudv=.t.  cumulus friction switched on
!***
!     model parameters (defined in subroutine cuparam)
!     ------------------------------------------------
!     entrpen    entrainment rate for penetrative convection
!     entrscv    entrainment rate for shallow convection
!     entrmid    entrainment rate for midlevel convection
!     entrdd     entrainment rate for cumulus downdrafts
!     cmfctop    relative cloud massflux at level above nonbuoyancy
!                level
!     cmfcmax    maximum massflux value allowed for
!     cmfcmin    minimum massflux value (for safety)
!     cmfdeps    fractional massflux for downdrafts at lfs
!     cprcon     coefficient for conversion from cloud water to rain
!***reference.
!   ----------
!          paper on massflux scheme (tiedtke,1989)
!-----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   klevm1
      real      ztmst
      real zcons2
      integer   jk,jl,ikb
      real      zqumqe, zdqmin, zmfmax, zalvdcp, zqalv
      real      zhsat, zgam, zzz, zhhat, zbi, zro, zdz, zdhdz, zdepth
      real      zfac, zrh, zpbmpt, dept, zht, zeps
      integer   icum, itopm2
      real     pten(klon,klev),        pqen(klon,klev), &
              puen(klon,klev),        pven(klon,klev),  &
              ptte(klon,klev),        pqte(klon,klev),  &
              pvom(klon,klev),        pvol(klon,klev),  &
              pqsen(klon,klev),       pgeo(klon,klev),  &
              pap(klon,klev),         paph(klon,klevp1),& 
              pverv(klon,klev),       pqhfl(klon)
      real     ptu(klon,klev),         pqu(klon,klev),  &
              plu(klon,klev),         plude(klon,klev), &
              pmfu(klon,klev),        pmfd(klon,klev),  &
              paprc(klon),            paprs(klon),      &
              paprsm(klon),           prain(klon),      &
              prsfc(klon),            pssfc(klon)
      real pcte(klon,klev)
      real     sig1(klev)
      integer kcbot(klon), kctop(klon), ktype(klon), ktop0, lndj(klon)
      logical  ldcum(klon)
      logical llo1
!-------------------------------------------
!     1.    specify constants and parameters
!-------------------------------------------
!     F2 K1b: the first cloud ascent (moved out of cumastr_new; same actual list)
      call cuasc_new(klon, klev, klevp1, klevm1, tkm_ztenh, tkm_zqenh, puen, pven, pten, pqen, pqsen, pgeo, tkm_zgeoh, pap, &
     & paph, pqte, &
      & pverv, tkm_ilwmin, ldcum, tkm_zhcbase, ktype, tkm_ilab, ptu, pqu, plu, tkm_zuu, tkm_zvu, pmfu, tkm_zmfub, tkm_zentr, &
     & tkm_zmfus, tkm_zmfuq, tkm_zmful, plude, &
     & tkm_zdmfup, kcbot, kctop, tkm_ictop0, icum, ztmst, tkm_ihmin, tkm_zhhatt, tkm_zqsenh, jl)
      return
      end subroutine cumastr_new_a2


      subroutine cumastr_new_b(klon, klev, klevp1, klevm1, pten, pqen, puen, pven, pverv, pqsen, pqhfl, ztmst, pap, paph, &
     & pgeo, ptte, pqte, pvom, pvol, prsfc, pssfc, paprc, paprsm, paprs, ldcum, ktype, kcbot, kctop, ptu, pqu, plu, plude, &
     & pmfu, pmfd, prain, pcte, sig1, lndj, jl)
!$acc routine seq
!
!***cumastr*  master routine for cumulus massflux-scheme
!     m.tiedtke      e.c.m.w.f.     1986/1987/1989
!***purpose
!   -------
!          this routine computes the physical tendencies of the
!     prognostic variables t,q,u and v due to convective processes.
!     processes considered are: convective fluxes, formation of
!     precipitation, evaporation of falling rain below cloud base,
!     saturated cumulus downdrafts.
!***interface.
!   ----------
!          *cumastr* is called from *mssflx*
!     the routine takes its input from the long-term storage
!     t,q,u,v,phi and p and moisture tendencies.
!     it returns its output to the same space
!      1.modified tendencies of model variables
!      2.rates of convective precipitation
!        (used in subroutine surf)
!      3.cloud base, cloud top and precip for radiation
!        (used in subroutine cloud)
!***method
!   ------
!     parameterization is done using a massflux-scheme.
!        (1) define constants and parameters
!        (2) specify values (t,q,qs...) at half levels and
!            initialize updraft- and downdraft-values in 'cuini'
!        (3) calculate cloud base in 'cubase'
!            and specify cloud base massflux from pbl moisture budget
!        (4) do cloud ascent in 'cuasc' in absence of downdrafts
!        (5) do downdraft calculations:
!              (a) determine values at lfs in 'cudlfs'
!              (b) determine moist descent in 'cuddraf'
!              (c) recalculate cloud base massflux considering the
!                  effect of cu-downdrafts
!        (6) do final cloud ascent in 'cuasc'
!        (7) do final adjusments to convective fluxes in 'cuflx',
!            do evaporation in subcloud layer
!        (8) calculate increments of t and q in 'cudtdq'
!        (9) calculate increments of u and v in 'cududv'
!***externals.
!   ----------
!       cuini:  initializes values at vertical grid used in cu-parametr.
!       cubase: cloud base calculation for penetr.and shallow convection
!       cuasc:  cloud ascent for entraining plume
!       cudlfs: determines values at lfs for downdrafts
!       cuddraf:does moist descent for cumulus downdrafts
!       cuflx:  final adjustments to convective fluxes (also in pbl)
!       cudqdt: updates tendencies for t and q
!       cududv: updates tendencies for u and v
!***switches.
!   --------
!          lmfpen=.t.   penetrative convection is switched on
!          lmfscv=.t.   shallow convection is switched on
!          lmfmid=.t.   midlevel convection is switched on
!          lmfdd=.t.    cumulus downdrafts switched on
!          lmfdudv=.t.  cumulus friction switched on
!***
!     model parameters (defined in subroutine cuparam)
!     ------------------------------------------------
!     entrpen    entrainment rate for penetrative convection
!     entrscv    entrainment rate for shallow convection
!     entrmid    entrainment rate for midlevel convection
!     entrdd     entrainment rate for cumulus downdrafts
!     cmfctop    relative cloud massflux at level above nonbuoyancy
!                level
!     cmfcmax    maximum massflux value allowed for
!     cmfcmin    minimum massflux value (for safety)
!     cmfdeps    fractional massflux for downdrafts at lfs
!     cprcon     coefficient for conversion from cloud water to rain
!***reference.
!   ----------
!          paper on massflux scheme (tiedtke,1989)
!-----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   klevm1
      real      ztmst
      real zcons2
      integer   jk,jl,ikb
      real      zqumqe, zdqmin, zmfmax, zalvdcp, zqalv
      real      zhsat, zgam, zzz, zhhat, zbi, zro, zdz, zdhdz, zdepth
      real      zfac, zrh, zpbmpt, dept, zht, zeps
      integer   icum, itopm2
      real     pten(klon,klev),        pqen(klon,klev), &
              puen(klon,klev),        pven(klon,klev),  &
              ptte(klon,klev),        pqte(klon,klev),  &
              pvom(klon,klev),        pvol(klon,klev),  &
              pqsen(klon,klev),       pgeo(klon,klev),  &
              pap(klon,klev),         paph(klon,klevp1),& 
              pverv(klon,klev),       pqhfl(klon)
      real     ptu(klon,klev),         pqu(klon,klev),  &
              plu(klon,klev),         plude(klon,klev), &
              pmfu(klon,klev),        pmfd(klon,klev),  &
              paprc(klon),            paprs(klon),      &
              paprsm(klon),           prain(klon),      &
              prsfc(klon),            pssfc(klon)
      real pcte(klon,klev)
      real     sig1(klev)
      integer kcbot(klon), kctop(klon), ktype(klon), ktop0, lndj(klon)
      logical  ldcum(klon)
      logical llo1
!-------------------------------------------
!     1.    specify constants and parameters
!-------------------------------------------
      zcons2=1./(g*ztmst)
!*     (c) check cloud depth and change entrainment rate accordingly
!          calculate precipitation rate (for downdraft calculation)
!------------------------------------------------------------------
      zpbmpt=paph(jl,kcbot(jl))-paph(jl,kctop(jl))
      if(ldcum(jl)) tkm_ictop0(jl)=kctop(jl)
      if(ldcum(jl).and.ktype(jl).eq.1.and.zpbmpt.lt.zdnoprc) ktype(jl)=2
      if(ktype(jl).eq.2) then
        tkm_zentr(jl)=entrscv
        if(lndj(jl).eq.1) tkm_zentr(jl)=tkm_zentr(jl)*1.1
      endif
      tkm_zrfl(jl)=tkm_zdmfup(jl,1)

      do jk=2,klev
          tkm_zrfl(jl)=tkm_zrfl(jl)+tkm_zdmfup(jl,jk)
      end do
!-----------------------------------------
!*    5.0   cumulus downdraft calculations
!-----------------------------------------
      if(lmfdd) then
!*      (a) determine lfs in 'cudlfs'
!--------------------------------------
      call cudlfs(klon, klev, klevp1, tkm_ztenh, tkm_zqenh, puen, pven, tkm_zgeoh, paph, ptu, pqu, tkm_zuu, tkm_zvu, ldcum, &
     & kcbot, kctop, tkm_zmfub, &
     & tkm_zrfl, tkm_ztd, tkm_zqd, tkm_zud, tkm_zvd, pmfd, tkm_zmfds, tkm_zmfdq, tkm_zdmfdp, tkm_idtop, tkm_loddraf, jl)
!*     (b)  determine downdraft t,q and fluxes in 'cuddraf'
!------------------------------------------------------------
      call cuddraf(klon, klev, klevp1, tkm_ztenh, tkm_zqenh, puen, pven, tkm_zgeoh, paph, tkm_zrfl, tkm_loddraf, tkm_ztd, &
     & tkm_zqd, tkm_zud, tkm_zvd, pmfd, &
     & tkm_zmfds, tkm_zmfdq, tkm_zdmfdp, jl)
!*     (c)  recalculate convective fluxes due to effect of
!           downdrafts on boundary layer moisture budget
!-----------------------------------------------------------
      end if
!
!-- 5.1 recalculate cloud base massflux from a cape closure
!       for deep convection (ktype=1) and by pbl equilibrium
!       taking downdrafts into account for shallow convection
!       (ktype=2)
!       implemented by y. wang based on echam4 in nov. 2001.
!
        tkm_zheat(jl)=0.0
        tkm_zcape(jl)=0.0
        tkm_zrelh(jl)=0.0
        tkm_zmfub1(jl)=tkm_zmfub(jl)
!
      if(ldcum(jl).and.ktype(jl).eq.1) then
       ktop0=max(12,kctop(jl))
       ikb = kcbot(jl)
       do jk=2,klev
       if(jk.le.kcbot(jl).and.jk.gt.kctop(jl)) then
         zro=paph(jl,jk)/(rd*tkm_ztenh(jl,jk))
         zdz=(paph(jl,jk)-paph(jl,jk-1))/(g*zro)
         tkm_zheat(jl)=tkm_zheat(jl)+((pten(jl,jk-1)-pten(jl,jk)   &
           +g*zdz/cpd)/tkm_ztenh(jl,jk)+0.608*(pqen(jl,jk-1)-  &
           pqen(jl,jk)))*(pmfu(jl,jk)+pmfd(jl,jk))*g/zro
         tkm_zcape(jl)=tkm_zcape(jl)+g*((ptu(jl,jk)*(1.+.608*pqu(jl,jk) &
           -plu(jl,jk)))/(tkm_ztenh(jl,jk)*(1.+.608*tkm_zqenh(jl,jk))) &
           -1.0)*zdz
       endif
       if(jk.le.kcbot(jl).and.jk.gt.ktop0) then
         dept=(paph(jl,jk+1)-paph(jl,jk))/(paph(jl,ikb+1)-  &
            paph(jl,ktop0+1))
         tkm_zrelh(jl)=tkm_zrelh(jl)+dept*pqen(jl,jk)/pqsen(jl,jk)
       endif
       enddo
!
       if(tkm_zrelh(jl).ge.crirh) then
         zht=max(0.0,(tkm_zcape(jl)-0.0))/(ztau*tkm_zheat(jl))
         tkm_zmfub1(jl)=max(tkm_zmfub(jl)*zht,0.01)
         zmfmax=(paph(jl,ikb)-paph(jl,ikb-1))*zcons2
         tkm_zmfub1(jl)=min(tkm_zmfub1(jl),zmfmax)
       else
         tkm_zmfub1(jl)=0.01
         tkm_zmfub(jl)=0.01
         ldcum(jl)=.false.
        endif
       endif
!
!*  5.2   recalculate convective fluxes due to effect of
!         downdrafts on boundary layer moisture budget
!--------------------------------------------------------
        if(ktype(jl).ne.1) then
           ikb=kcbot(jl)
           if(pmfd(jl,ikb).lt.0.0.and.tkm_loddraf(jl)) then
              zeps=cmfdeps
           else
              zeps=0.
           endif
           zqumqe=pqu(jl,ikb)+plu(jl,ikb)-          &
                 zeps*tkm_zqd(jl,ikb)-(1.-zeps)*tkm_zqenh(jl,ikb)
           zdqmin=max(0.01*tkm_zqenh(jl,ikb),1.e-10)
           zmfmax=(paph(jl,ikb)-paph(jl,ikb-1))*zcons2
           if(tkm_zdqpbl(jl).gt.0..and.zqumqe.gt.zdqmin.and.ldcum(jl) &
             .and.tkm_zmfub(jl).lt.zmfmax) then
              tkm_zmfub1(jl)=tkm_zdqpbl(jl)/(g*max(zqumqe,zdqmin))
           else
              tkm_zmfub1(jl)=tkm_zmfub(jl)
           endif
           llo1=(ktype(jl).eq.2).and.abs(tkm_zmfub1(jl)  &
                -tkm_zmfub(jl)).lt.0.2*tkm_zmfub(jl)
           if(.not.llo1) tkm_zmfub1(jl)=tkm_zmfub(jl)
           tkm_zmfub1(jl)=min(tkm_zmfub1(jl),zmfmax)
        end if

        do jk=1,klev
        if(ldcum(jl)) then
           zfac=tkm_zmfub1(jl)/max(tkm_zmfub(jl),1.e-10)
           pmfd(jl,jk)=pmfd(jl,jk)*zfac
           tkm_zmfds(jl,jk)=tkm_zmfds(jl,jk)*zfac
           tkm_zmfdq(jl,jk)=tkm_zmfdq(jl,jk)*zfac
           tkm_zdmfdp(jl,jk)=tkm_zdmfdp(jl,jk)*zfac
        else
           pmfd(jl,jk)=0.0
           tkm_zmfds(jl,jk)=0.0
           tkm_zmfdq(jl,jk)=0.0
           tkm_zdmfdp(jl,jk)=0.0
        endif
        end do

           if(ldcum(jl)) then
              tkm_zmfub(jl)=tkm_zmfub1(jl)
           else
              tkm_zmfub(jl)=0.0
           endif
!
!---------------------------------------------------------------
!*    6.0      determine final cloud ascent for entraining plume
!*             for penetrative convection (type=1),
!*             for shallow to medium convection (type=2)
!*             and for mid-level convection (type=3).
!---------------------------------------------------------------
      call cuasc_new(klon, klev, klevp1, klevm1, tkm_ztenh, tkm_zqenh, puen, pven, pten, pqen, pqsen, pgeo, tkm_zgeoh, pap, &
     & paph, pqte, &
      & pverv, tkm_ilwmin, ldcum, tkm_zhcbase, ktype, tkm_ilab, ptu, pqu, plu, tkm_zuu, tkm_zvu, pmfu, tkm_zmfub, tkm_zentr, &
     & tkm_zmfus, tkm_zmfuq, tkm_zmful, plude, &
     & tkm_zdmfup, kcbot, kctop, tkm_ictop0, icum, ztmst, tkm_ihmin, tkm_zhhatt, tkm_zqsenh, jl)
      return
      end subroutine cumastr_new_b

      subroutine cumastr_new_c(klon, klev, klevp1, klevm1, pten, pqen, puen, pven, pverv, pqsen, pqhfl, ztmst, pap, paph, &
     & pgeo, ptte, pqte, pvom, pvol, prsfc, pssfc, paprc, paprsm, paprs, ldcum, ktype, kcbot, kctop, ptu, pqu, plu, plude, &
     & pmfu, pmfd, prain, pcte, sig1, lndj, jl, kitop)
!$acc routine seq
!
!***cumastr*  master routine for cumulus massflux-scheme
!     m.tiedtke      e.c.m.w.f.     1986/1987/1989
!***purpose
!   -------
!          this routine computes the physical tendencies of the
!     prognostic variables t,q,u and v due to convective processes.
!     processes considered are: convective fluxes, formation of
!     precipitation, evaporation of falling rain below cloud base,
!     saturated cumulus downdrafts.
!***interface.
!   ----------
!          *cumastr* is called from *mssflx*
!     the routine takes its input from the long-term storage
!     t,q,u,v,phi and p and moisture tendencies.
!     it returns its output to the same space
!      1.modified tendencies of model variables
!      2.rates of convective precipitation
!        (used in subroutine surf)
!      3.cloud base, cloud top and precip for radiation
!        (used in subroutine cloud)
!***method
!   ------
!     parameterization is done using a massflux-scheme.
!        (1) define constants and parameters
!        (2) specify values (t,q,qs...) at half levels and
!            initialize updraft- and downdraft-values in 'cuini'
!        (3) calculate cloud base in 'cubase'
!            and specify cloud base massflux from pbl moisture budget
!        (4) do cloud ascent in 'cuasc' in absence of downdrafts
!        (5) do downdraft calculations:
!              (a) determine values at lfs in 'cudlfs'
!              (b) determine moist descent in 'cuddraf'
!              (c) recalculate cloud base massflux considering the
!                  effect of cu-downdrafts
!        (6) do final cloud ascent in 'cuasc'
!        (7) do final adjusments to convective fluxes in 'cuflx',
!            do evaporation in subcloud layer
!        (8) calculate increments of t and q in 'cudtdq'
!        (9) calculate increments of u and v in 'cududv'
!***externals.
!   ----------
!       cuini:  initializes values at vertical grid used in cu-parametr.
!       cubase: cloud base calculation for penetr.and shallow convection
!       cuasc:  cloud ascent for entraining plume
!       cudlfs: determines values at lfs for downdrafts
!       cuddraf:does moist descent for cumulus downdrafts
!       cuflx:  final adjustments to convective fluxes (also in pbl)
!       cudqdt: updates tendencies for t and q
!       cududv: updates tendencies for u and v
!***switches.
!   --------
!          lmfpen=.t.   penetrative convection is switched on
!          lmfscv=.t.   shallow convection is switched on
!          lmfmid=.t.   midlevel convection is switched on
!          lmfdd=.t.    cumulus downdrafts switched on
!          lmfdudv=.t.  cumulus friction switched on
!***
!     model parameters (defined in subroutine cuparam)
!     ------------------------------------------------
!     entrpen    entrainment rate for penetrative convection
!     entrscv    entrainment rate for shallow convection
!     entrmid    entrainment rate for midlevel convection
!     entrdd     entrainment rate for cumulus downdrafts
!     cmfctop    relative cloud massflux at level above nonbuoyancy
!                level
!     cmfcmax    maximum massflux value allowed for
!     cmfcmin    minimum massflux value (for safety)
!     cmfdeps    fractional massflux for downdrafts at lfs
!     cprcon     coefficient for conversion from cloud water to rain
!***reference.
!   ----------
!          paper on massflux scheme (tiedtke,1989)
!-----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   klevm1
      real      ztmst
      real zcons2
      integer   jk,jl,ikb
      real      zqumqe, zdqmin, zmfmax, zalvdcp, zqalv
      real      zhsat, zgam, zzz, zhhat, zbi, zro, zdz, zdhdz, zdepth
      real      zfac, zrh, zpbmpt, dept, zht, zeps
      integer   icum, itopm2
      real     pten(klon,klev),        pqen(klon,klev), &
              puen(klon,klev),        pven(klon,klev),  &
              ptte(klon,klev),        pqte(klon,klev),  &
              pvom(klon,klev),        pvol(klon,klev),  &
              pqsen(klon,klev),       pgeo(klon,klev),  &
              pap(klon,klev),         paph(klon,klevp1),& 
              pverv(klon,klev),       pqhfl(klon)
      real     ptu(klon,klev),         pqu(klon,klev),  &
              plu(klon,klev),         plude(klon,klev), &
              pmfu(klon,klev),        pmfd(klon,klev),  &
              paprc(klon),            paprs(klon),      &
              paprsm(klon),           prain(klon),      &
              prsfc(klon),            pssfc(klon)
      real pcte(klon,klev)
      real     sig1(klev)
      integer kcbot(klon), kctop(klon), ktype(klon), ktop0, lndj(klon)
      logical  ldcum(klon)
      logical llo1
!-------------------------------------------
!     1.    specify constants and parameters
!-------------------------------------------
      INTEGER :: kitop
!----------------------------------------------------------
!*    7.0      determine final convective fluxes in 'cuflx'
!----------------------------------------------------------
      call cuflx(klon, klev, klevp1, pqen, pqsen, tkm_ztenh, tkm_zqenh, paph, tkm_zgeoh, kcbot, kctop, tkm_idtop, ktype, &
     & tkm_loddraf, ldcum, &
      & pmfu, pmfd, tkm_zmfus, tkm_zmfds, tkm_zmfuq, tkm_zmfdq, tkm_zmful, plude, tkm_zdmfup, tkm_zdmfdp, tkm_zrfl, prain, &
     & pten, tkm_zsfl, tkm_zdpmel, itopm2, ztmst, &
     & sig1, jl, kitop)
!----------------------------------------------------------------
!*    8.0      update tendencies for t and q in subroutine cudtdq
!----------------------------------------------------------------
      call cudtdq(klon, klev, klevp1, itopm2, paph, ldcum, pten, ptte, pqte, tkm_zmfus, tkm_zmfds, tkm_zmfuq, tkm_zmfdq, &
     & tkm_zmful, tkm_zdmfup, &
     & tkm_zdmfdp, ztmst, tkm_zdpmel, prain, tkm_zrfl, tkm_zsfl, prsfc, pssfc, paprc, paprsm, paprs, pqen, pqsen, plude, pcte, jl)
!----------------------------------------------------------------
!*    9.0      update tendencies for u and u in subroutine cududv
!----------------------------------------------------------------
      if(lmfdudv) then
      call cududv(klon, klev, klevp1, itopm2, ktype, kcbot, paph, ldcum, puen, pven, pvom, pvol, tkm_zuu, tkm_zud, tkm_zvu, &
     & tkm_zvd, pmfu, &
     & pmfd, jl)
      end if
      return
      end subroutine cumastr_new_c
!

!#############################################################
!
!             level 3 subroutines
!
!#############################################################
!**********************************************
!       subroutine cuini
!**********************************************
!
      subroutine cuini(klon, klev, klevp1, klevm1, pten, pqen, pqsen, puen, pven, pverv, pgeo, paph, pgeoh, ptenh, pqenh, &
     & pqsenh, klwmin, ptu, pqu, ptd, pqd, puu, pvu, pud, pvd, pmfu, pmfd, pmfus, pmfds, pmfuq, pmfdq, pdmfup, pdmfdp, &
     & pdpmel, plu, plude, klab, jl)
!$acc routine seq
!      m.tiedtke         e.c.m.w.f.     12/89
!***purpose
!   -------
!          this routine interpolates large-scale fields of t,q etc.
!          to half levels (i.e. grid for massflux scheme),
!          and initializes values for updrafts and downdrafts
!***interface
!   ---------
!          this routine is called from *cumastr*.
!***method.
!  --------
!          for extrapolation to half levels see tiedtke(1989)
!***externals
!   ---------
!          *cuadjtq* to specify qs at half levels
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   klevm1
      integer   jk,jl,ik, icall
      real      zdp, zzs
      real     pten(klon,klev),        pqen(klon,klev),    &
              puen(klon,klev),        pven(klon,klev),     &
              pqsen(klon,klev),       pverv(klon,klev),    &
              pgeo(klon,klev),        pgeoh(klon,klev),    &
              paph(klon,klevp1),      ptenh(klon,klev),    &
              pqenh(klon,klev),       pqsenh(klon,klev)
      real     ptu(klon,klev),         pqu(klon,klev),     &
              ptd(klon,klev),         pqd(klon,klev),      &
              puu(klon,klev),         pud(klon,klev),      &
              pvu(klon,klev),         pvd(klon,klev),      &
              pmfu(klon,klev),        pmfd(klon,klev),     &
              pmfus(klon,klev),       pmfds(klon,klev),    &
              pmfuq(klon,klev),       pmfdq(klon,klev),    &
              pdmfup(klon,klev),      pdmfdp(klon,klev),   & 
              plu(klon,klev),         plude(klon,klev)
      real pdpmel(klon,klev)
      integer  klab(klon,klev),        klwmin(klon)
!------------------------------------------------------------
!*    1.       specify large scale parameters at half levels
!*             adjust temperature fields if staticly unstable
!*             find level of maximum vertical velocity
! -----------------------------------------------------------
      zdp=0.5
      do jk=2,klev
      pgeoh(jl,jk)=pgeo(jl,jk)+(pgeo(jl,jk-1)-pgeo(jl,jk))*zdp
      ptenh(jl,jk)=(max(cpd*pten(jl,jk-1)+pgeo(jl,jk-1),   &
                  cpd*pten(jl,jk)+pgeo(jl,jk))-pgeoh(jl,jk))*rcpd
      pqsenh(jl,jk)=pqsen(jl,jk-1)
      tki_zph(jl)=paph(jl,jk)
      tki_loflag(jl)=.true.

      ik=jk
      icall=0
      call cuadjtq(klon, klev, ik, tki_zph, ptenh, pqsenh, tki_loflag, icall, jl)
      pqenh(jl,jk)=min(pqen(jl,jk-1),pqsen(jl,jk-1))    &
                 +(pqsenh(jl,jk)-pqsen(jl,jk-1))
      pqenh(jl,jk)=max(pqenh(jl,jk),0.)
      end do

      ptenh(jl,klev)=(cpd*pten(jl,klev)+pgeo(jl,klev)-   &
                     pgeoh(jl,klev))*rcpd
      pqenh(jl,klev)=pqen(jl,klev)
      ptenh(jl,1)=pten(jl,1)
      pqenh(jl,1)=pqen(jl,1)
      pgeoh(jl,1)=pgeo(jl,1)
      klwmin(jl)=klev
      tki_zwmax(jl)=0.

      do jk=klevm1,2,-1
      zzs=max(cpd*ptenh(jl,jk)+pgeoh(jl,jk),   &
             cpd*ptenh(jl,jk+1)+pgeoh(jl,jk+1))
      ptenh(jl,jk)=(zzs-pgeoh(jl,jk))*rcpd
      end do

      do jk=klev,3,-1
      if(pverv(jl,jk).lt.tki_zwmax(jl)) then
         tki_zwmax(jl)=pverv(jl,jk)
         klwmin(jl)=jk
      end if
      end do
!-----------------------------------------------------------
!*    2.0      initialize values for updrafts and downdrafts
!-----------------------------------------------------------
      do jk=1,klev
      ik=jk-1
      if(jk.eq.1) ik=1
      ptu(jl,jk)=ptenh(jl,jk)
      ptd(jl,jk)=ptenh(jl,jk)
      pqu(jl,jk)=pqenh(jl,jk)
      pqd(jl,jk)=pqenh(jl,jk)
      plu(jl,jk)=0.
      puu(jl,jk)=puen(jl,ik)
      pud(jl,jk)=puen(jl,ik)
      pvu(jl,jk)=pven(jl,ik)
      pvd(jl,jk)=pven(jl,ik)
      pmfu(jl,jk)=0.
      pmfd(jl,jk)=0.
      pmfus(jl,jk)=0.
      pmfds(jl,jk)=0.
      pmfuq(jl,jk)=0.
      pmfdq(jl,jk)=0.
      pdmfup(jl,jk)=0.
      pdmfdp(jl,jk)=0.
      pdpmel(jl,jk)=0.
      plude(jl,jk)=0.
      klab(jl,jk)=0
      end do
      return
      end subroutine cuini   

!**********************************************
!       subroutine cubase
!********************************************** 
      subroutine cubase(klon, klev, klevp1, klevm1, ptenh, pqenh, pgeoh, paph, ptu, pqu, plu, puen, pven, puu, pvu, ldcum, &
     & kcbot, klab, jl)
!$acc routine seq
!      this routine calculates cloud base values (t and q)
!      for cumulus parameterization
!      m.tiedtke         e.c.m.w.f.     7/86 modif.  12/89
!***purpose.
!   --------
!          to produce cloud base values for cu-parametrization
!***interface
!   ---------
!          this routine is called from *cumastr*.
!          input are environm. values of t,q,p,phi at half levels.
!          it returns cloud base values and flags as follows;
!                 klab=1 for subcloud levels
!                 klab=2 for condensation level
!***method.
!  --------
!          lift surface air dry-adiabatically to cloud base
!          (non entraining plume,i.e.constant massflux)
!***externals
!   ---------
!          *cuadjtq* for adjusting t and q due to condensation in ascent
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   klevm1
      integer   jl,jk,is,ik,icall,ikb
      real      zbuo,zz
      real     ptenh(klon,klev),       pqenh(klon,klev),  &
              pgeoh(klon,klev),       paph(klon,klevp1)
      real     ptu(klon,klev),         pqu(klon,klev),   &
              plu(klon,klev)
      real     puen(klon,klev),        pven(klon,klev),  &
              puu(klon,klev),         pvu(klon,klev) 
      integer  klab(klon,klev),        kcbot(klon)
      logical ldcum(klon)
      logical  llo1
!***input variables:
!       ptenh [ztenh] - environment temperature on half levels. (cuini)
!       pqenh [zqenh] - env. specific humidity on half levels. (cuini)
!       pgeoh [zgeoh] - geopotential on half levels, (mssflx)
!       paph - pressure of half levels. (mssflx)
!***variables modified by cubase:
!       ldcum - logical denoting profiles. (cubase)
!       ktype - convection type - 1: penetrative  (cumastr)
!                                 2: stratocumulus (cumastr)
!                                 3: mid-level  (cuasc)
!       ptu - cloud temperature.
!       pqu - cloud specific humidity.
!       plu - cloud liquid water (moisture condensed out)
!       kcbot - cloud base level. (cubase)
!       klab [ilab] - level label - 1: sub-cloud layer (cubase)
!------------------------------------------------
!     1.       initialize values at lifting level
!------------------------------------------------
        klab(jl,klev)=1
        kcbot(jl)=klevm1
        ldcum(jl)=.false.
        tkb_ldbase(jl)=.false.
        puu(jl,klev)=puen(jl,klev)*(paph(jl,klevp1)-paph(jl,klev))
        pvu(jl,klev)=pven(jl,klev)*(paph(jl,klevp1)-paph(jl,klev))
!-------------------------------------------------------
!     2.0      do ascent in subcloud layer,
!              check for existence of condensation level,
!              adjust t,q and l accordingly in *cuadjtq*,
!              check for buoyancy and set flags
!-------------------------------------------------------
      do jk=1,klev
        tkb_zqold(jl,jk)=0.0
      end do

      do jk=klevm1,2,-1
        is=0
          if(klab(jl,jk+1).eq.1 .or.(ldcum(jl).and.kcbot(jl).eq.jk+1)) then
             is=is+1
             tkb_loflag(jl)=.true.
          else
             tkb_loflag(jl)=.false.
          endif
          tkb_zph(jl)=paph(jl,jk)
        if(is.eq.0) cycle

!             calculate averages of u and v for subcloud area,
!             the values will be used to define cloud base values.
      
        if(lmfdudv) then
            if(.not.tkb_ldbase(jl)) then
              puu(jl,klev)=puu(jl,klev)+ &
                  puen(jl,jk)*(paph(jl,jk+1)-paph(jl,jk))
              pvu(jl,klev)=pvu(jl,klev)+ &
                  pven(jl,jk)*(paph(jl,jk+1)-paph(jl,jk))
            endif
        endif

          if(tkb_loflag(jl)) then
             pqu(jl,jk)=pqu(jl,jk+1)
             ptu(jl,jk)=(cpd*ptu(jl,jk+1)+pgeoh(jl,jk+1)  &
                       -pgeoh(jl,jk))*rcpd
             tkb_zqold(jl,jk)=pqu(jl,jk)
          end if

        ik=jk
        icall=1
      call cuadjtq(klon, klev, ik, tkb_zph, ptu, pqu, tkb_loflag, icall, jl)

          if(tkb_loflag(jl)) then
           if(pqu(jl,jk).eq.tkb_zqold(jl,jk)) then
             zbuo=ptu(jl,jk)*(1.+vtmpc1*pqu(jl,jk))-      &
                 ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))+zbuo0
             if(zbuo.gt.0.) klab(jl,jk)=1
           else 
             klab(jl,jk)=2
             plu(jl,jk)=plu(jl,jk)+tkb_zqold(jl,jk)-pqu(jl,jk)
             zbuo=ptu(jl,jk)*(1.+vtmpc1*pqu(jl,jk))-      &
                 ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))+zbuo0
             llo1=zbuo.gt.0..and.klab(jl,jk+1).eq.1
             if(llo1) then
                kcbot(jl)=jk
                ldcum(jl)=.true.
                tkb_ldbase(jl)=.true.
             end if
           end if
          end if
      end do

      if(lmfdudv) then
         if(ldcum(jl)) then
            ikb=kcbot(jl)
            zz=1./(paph(jl,klevp1)-paph(jl,ikb))
            puu(jl,klev)=puu(jl,klev)*zz
            pvu(jl,klev)=pvu(jl,klev)*zz
         else
            puu(jl,klev)=puen(jl,klevm1)
            pvu(jl,klev)=pven(jl,klevm1)
         end if
      end if
      return
      end subroutine cubase
!
!**********************************************
!       subroutine cuasc_new
!********************************************** 
      subroutine cuasc_new(klon, klev, klevp1, klevm1, ptenh, pqenh, puen, pven, pten, pqen, pqsen, pgeo, pgeoh, pap, paph, &
     & pqte, pverv, klwmin, ldcum, phcbase, ktype, klab, ptu, pqu, plu, puu, pvu, pmfu, pmfub, pentr, pmfus, pmfuq, pmful, &
     & plude, pdmfup, kcbot, kctop, kctop0, kcum, ztmst, khmin, phhatt, pqsenh, jl)
!$acc routine seq
!     this routine does the calculations for cloud ascents
!     for cumulus parameterization
!     m.tiedtke         e.c.m.w.f.     7/86 modif.  12/89
!     y.wang            iprc           11/01 modif.
!***purpose.
!   --------
!          to produce cloud ascents for cu-parametrization
!          (vertical profiles of t,q,l,u and v and corresponding
!           fluxes as well as precipitation rates)
!***interface
!   ---------
!          this routine is called from *cumastr*.
!***method.
!  --------
!          lift surface air dry-adiabatically to cloud base
!          and then calculate moist ascent for
!          entraining/detraining plume.
!          entrainment and detrainment rates differ for
!          shallow and deep cumulus convection.
!          in case there is no penetrative or shallow convection
!          check for possibility of mid level convection
!          (cloud base values calculated in *cubasmc*)
!***externals
!   ---------
!          *cuadjtq* adjust t and q due to condensation in ascent
!          *cuentr_new*  calculate entrainment/detrainment rates
!          *cubasmc* calculate cloud base values for midlevel convection
!***reference
!   ---------
!          (tiedtke,1989)
!***input variables:
!       ptenh [ztenh] - environ temperature on half levels. (cuini)
!       pqenh [zqenh] - env. specific humidity on half levels. (cuini)
!       puen - environment wind u-component. (mssflx)
!       pven - environment wind v-component. (mssflx)
!       pten - environment temperature. (mssflx)
!       pqen - environment specific humidity. (mssflx)
!       pqsen - environment saturation specific humidity. (mssflx)
!       pgeo - geopotential. (mssflx)
!       pgeoh [zgeoh] - geopotential on half levels, (mssflx)
!       pap - pressure in pa.  (mssflx)
!       paph - pressure of half levels. (mssflx)
!       pqte - moisture convergence (delta q/delta t). (mssflx)
!       pverv - large scale vertical velocity (omega). (mssflx)
!       klwmin [ilwmin] - level of minimum omega. (cuini)
!       klab [ilab] - level label - 1: sub-cloud layer.
!                                   2: condensation level (cloud base)
!       pmfub [zmfub] - updraft mass flux at cloud base. (cumastr)
!***variables modified by cuasc:
!       ldcum - logical denoting profiles. (cubase)
!       ktype - convection type - 1: penetrative  (cumastr)
!                                 2: stratocumulus (cumastr)
!                                 3: mid-level  (cuasc)
!       ptu - cloud temperature.
!       pqu - cloud specific humidity.
!       plu - cloud liquid water (moisture condensed out)
!       puu [zuu] - cloud momentum u-component.
!       pvu [zvu] - cloud momentum v-component.
!       pmfu - updraft mass flux.
!       pentr [zentr] - entrainment rate. (cumastr ) (cubasmc)
!       pmfus [zmfus] - updraft flux of dry static energy. (cubasmc)
!       pmfuq [zmfuq] - updraft flux of specific humidity.
!       pmful [zmful] - updraft flux of cloud liquid water.
!       plude - liquid water returned to environment by detrainment.
!       pdmfup [zmfup] -
!       kcbot - cloud base level. (cubase)
!       kctop -
!       kctop0 [ictop0] - estimate of cloud top. (cumastr)
!       kcum [icum] -
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   klevm1,kcum
      real      ztmst,zcons2,zdz,zdrodz
      integer   jl,jk,ikb,ik,is,ikt,icall
      real      zmfmax,zfac,zmftest,zdprho,zmse,znevn,zodmax
      real      zqeen,zseen,zscde,zga,zdt,zscod
      real      zqude,zqcod, zmfusk, zmfuqk,zmfulk
      real      zbuo, zprcon, zlnew, zz, zdmfeu, zdmfdu
      real      zbuoyz,zzdmf
      real     ptenh(klon,klev),       pqenh(klon,klev), &
              puen(klon,klev),        pven(klon,klev),   &
              pten(klon,klev),        pqen(klon,klev),   &
              pgeo(klon,klev),        pgeoh(klon,klev),  &
              pap(klon,klev),         paph(klon,klevp1), &
              pqsen(klon,klev),       pqte(klon,klev),   &
              pverv(klon,klev),       pqsenh(klon,klev)  
      real ptu(klon,klev), pqu(klon,klev), puu(klon,klev), pvu(klon,klev), pmfu(klon,klev), pmfub(klon), pentr(klon), &
     & pmfus(klon,klev), pmfuq(klon,klev), plu(klon,klev), plude(klon,klev), pmful(klon,klev), pdmfup(klon,klev)
      real phhatt(klon,klev)
      real     phcbase(klon)
      integer  klwmin(klon),           ktype(klon),      &
              klab(klon,klev),        kcbot(klon),       &
              kctop(klon),            kctop0(klon),      &
              khmin(klon)
      logical ldcum(klon)
!--------------------------------
!*    1.       specify parameters
!--------------------------------
      zcons2=1./(g*ztmst)
!---------------------------------
!     2.        set default values
!---------------------------------
        tka_zmfuu(jl)=0.
        tka_zmfuv(jl)=0.
        tka_zbuoy(jl)=0.
        if(.not.ldcum(jl)) ktype(jl)=0

      do jk=1,klev
          plu(jl,jk)=0.
          pmfu(jl,jk)=0.
          pmfus(jl,jk)=0.
          pmfuq(jl,jk)=0.
          pmful(jl,jk)=0.
          plude(jl,jk)=0.
          pdmfup(jl,jk)=0.
          tka_zoentr(jl,jk)=0.
          tka_zodetr(jl,jk)=0.
          if(.not.ldcum(jl).or.ktype(jl).eq.3) klab(jl,jk)=0
          if(.not.ldcum(jl).and.paph(jl,jk).lt.4.e4) kctop0(jl)=jk
      end do
!------------------------------------------------
!     3.0      initialize values at lifting level
!------------------------------------------------
        kctop(jl)=klevm1
        if(.not.ldcum(jl)) then
           kcbot(jl)=klevm1
           pmfub(jl)=0.
           pqu(jl,klev)=0.
        end if
        pmfu(jl,klev)=pmfub(jl)
        pmfus(jl,klev)=pmfub(jl)*(cpd*ptu(jl,klev)+pgeoh(jl,klev))
        pmfuq(jl,klev)=pmfub(jl)*pqu(jl,klev)
        if(lmfdudv) then
           tka_zmfuu(jl)=pmfub(jl)*puu(jl,klev)
           tka_zmfuv(jl)=pmfub(jl)*pvu(jl,klev)
        end if
!
!-- 3.1 find organized entrainment at cloud base
!
      ldcum(jl)=.false.
      if (ktype(jl).eq.1) then
      ikb = kcbot(jl)
      tka_zbuoy(jl)=g*((ptu(jl,ikb)-ptenh(jl,ikb))/ptenh(jl,ikb)+ &
               0.608*(pqu(jl,ikb)-pqenh(jl,ikb)))
       if (tka_zbuoy(jl).gt.0.) then
        zdz = (pgeo(jl,ikb-1)-pgeo(jl,ikb))*zrg
        zdrodz = -log(pten(jl,ikb-1)/pten(jl,ikb))/zdz -  &
                 g/(rd*ptenh(jl,ikb))
        tka_zoentr(jl,ikb-1)=tka_zbuoy(jl)*0.5/(1.+tka_zbuoy(jl)*zdz) &
                +zdrodz
        tka_zoentr(jl,ikb-1) = min(tka_zoentr(jl,ikb-1),1.e-3)
        tka_zoentr(jl,ikb-1) = max(tka_zoentr(jl,ikb-1),0.)
       end if
      end if
!
!-----------------------------------------------------------------
!     4.       do ascent: subcloud layer (klab=1) ,clouds (klab=2)
!              by doing first dry-adiabatic ascent and then
!              by adjusting t,q and l accordingly in *cuadjtq*,
!              then check for buoyancy and set flags accordingly
!-----------------------------------------------------------------
      do jk=klevm1,2,-1
!                  specify cloud base values for midlevel convection
!                  in *cubasmc* in case there is not already convection
! ---------------------------------------------------------------------
      ik=jk
      if(lmfmid.and.ik.lt.klevm1.and.ik.gt.klev-13) then
      call cubasmc(klon, klev, klevm1, ik, pten, pqen, pqsen, puen, pven, pverv, pgeo, pgeoh, ldcum, ktype, klab, pmfu, &
     & pmfub, pentr, kcbot, ptu, pqu, plu, puu, pvu, pmfus, pmfuq, pmful, pdmfup, tka_zmfuu, tka_zmfuv, jl)
      endif
      is=0
        tka_zqold(jl)=0.0
        is=is+klab(jl,jk+1)
        if(klab(jl,jk+1).eq.0) klab(jl,jk)=0
        tka_loflag(jl)=klab(jl,jk+1).gt.0
        tka_zph(jl)=paph(jl,jk)
        if(ktype(jl).eq.3.and.jk.eq.kcbot(jl)) then
           zmfmax=(paph(jl,jk)-paph(jl,jk-1))*zcons2
           if(pmfub(jl).gt.zmfmax) then
              zfac=zmfmax/pmfub(jl)
              pmfu(jl,jk+1)=pmfu(jl,jk+1)*zfac
              pmfus(jl,jk+1)=pmfus(jl,jk+1)*zfac
              pmfuq(jl,jk+1)=pmfuq(jl,jk+1)*zfac
              tka_zmfuu(jl)=tka_zmfuu(jl)*zfac
              tka_zmfuv(jl)=tka_zmfuv(jl)*zfac
              pmfub(jl)=zmfmax
           end if
        end if

      if(is.eq.0) cycle
!
!*     specify entrainment rates in *cuentr_new*
! -------------------------------------
      ik=jk
      call cuentr_new(klon, klev, klevp1, ik, ptenh, paph, pap, pgeoh, klwmin, ldcum, ktype, kcbot, kctop0, tka_zpbase, pmfu, &
     & pentr, tka_zdmfen, tka_zdmfde, tka_zodetr, khmin, jl)
!
!      do adiabatic ascent for entraining/detraining plume
! -------------------------------------------------------
! do adiabatic ascent for entraining/detraining plume
! the cloud ensemble entrains environmental values
! in turbulent detrainment cloud ensemble values are detrained
! in organized detrainment the dry static energy and
! moisture that are neutral compared to the
! environmental air are detrained
!
      if(tka_loflag(jl)) then
        if(jk.lt.kcbot(jl)) then
         zmftest=pmfu(jl,jk+1)+tka_zdmfen(jl)-tka_zdmfde(jl)
         zmfmax=min(zmftest,(paph(jl,jk)-paph(jl,jk-1))*zcons2)
         tka_zdmfen(jl)=max(tka_zdmfen(jl)-max(zmftest-zmfmax,0.),0.)
        end if
        tka_zdmfde(jl)=min(tka_zdmfde(jl),0.75*pmfu(jl,jk+1))
        pmfu(jl,jk)=pmfu(jl,jk+1)+tka_zdmfen(jl)-tka_zdmfde(jl)
        if (jk.lt.kcbot(jl)) then
          zdprho = (pgeoh(jl,jk)-pgeoh(jl,jk+1))*zrg
          tka_zoentr(jl,jk) = tka_zoentr(jl,jk)*zdprho*pmfu(jl,jk+1)
          zmftest = pmfu(jl,jk) + tka_zoentr(jl,jk)-tka_zodetr(jl,jk)
          zmfmax = min(zmftest,(paph(jl,jk)-paph(jl,jk-1))*zcons2)
          tka_zoentr(jl,jk) = max(tka_zoentr(jl,jk)-max(zmftest-zmfmax,0.),0.)
        end if
!
! limit organized detrainment to not allowing for too deep clouds
!
        if (ktype(jl).eq.1.and.jk.lt.kcbot(jl).and.jk.le.khmin(jl)) then
          zmse = cpd*ptu(jl,jk+1) + alv*pqu(jl,jk+1) + pgeoh(jl,jk+1)
          ikt = kctop0(jl)
          znevn=(pgeoh(jl,ikt)-pgeoh(jl,jk+1))*(zmse-phhatt(jl,  &
               jk+1))*zrg
          if (znevn.le.0.) znevn = 1.
          zdprho = (pgeoh(jl,jk)-pgeoh(jl,jk+1))*zrg
          zodmax = ((phcbase(jl)-zmse)/znevn)*zdprho*pmfu(jl,jk+1)
          zodmax = max(zodmax,0.)
          tka_zodetr(jl,jk) = min(tka_zodetr(jl,jk),zodmax)
        end if
        tka_zodetr(jl,jk) = min(tka_zodetr(jl,jk),0.75*pmfu(jl,jk))
        pmfu(jl,jk) = pmfu(jl,jk) + tka_zoentr(jl,jk) - tka_zodetr(jl,jk)
        zqeen=pqenh(jl,jk+1)*tka_zdmfen(jl)
        zqeen=zqeen + pqenh(jl,jk+1)*tka_zoentr(jl,jk)
        zseen=(cpd*ptenh(jl,jk+1)+pgeoh(jl,jk+1))*tka_zdmfen(jl)
        zseen=zseen+(cpd*ptenh(jl,jk+1)+pgeoh(jl,jk+1))*  &
             tka_zoentr(jl,jk)
        zscde=(cpd*ptu(jl,jk+1)+pgeoh(jl,jk+1))*tka_zdmfde(jl)
! find moist static energy that give nonbuoyant air
        zga = alv*pqsenh(jl,jk+1)/(rv*(ptenh(jl,jk+1)**2))
        zdt = (plu(jl,jk+1)-0.608*(pqsenh(jl,jk+1)-pqenh(jl, &
               jk+1)))/(1./ptenh(jl,jk+1)+0.608*zga)
        zscod = cpd*ptenh(jl,jk+1) + pgeoh(jl,jk+1) + cpd*zdt
        zscde = zscde + tka_zodetr(jl,jk)*zscod
        zqude = pqu(jl,jk+1)*tka_zdmfde(jl)
        zqcod = pqsenh(jl,jk+1) + zga*zdt
        zqude = zqude + tka_zodetr(jl,jk)*zqcod
        plude(jl,jk) = plu(jl,jk+1)*tka_zdmfde(jl)
        plude(jl,jk) = plude(jl,jk)+plu(jl,jk+1)*tka_zodetr(jl,jk)
        zmfusk = pmfus(jl,jk+1) + zseen - zscde
        zmfuqk = pmfuq(jl,jk+1) + zqeen - zqude
        zmfulk = pmful(jl,jk+1) - plude(jl,jk)
        plu(jl,jk) = zmfulk*(1./max(cmfcmin,pmfu(jl,jk)))
        pqu(jl,jk) = zmfuqk*(1./max(cmfcmin,pmfu(jl,jk)))
        ptu(jl,jk)=(zmfusk*(1./max(cmfcmin,pmfu(jl,jk)))-  &
            pgeoh(jl,jk))*rcpd
        ptu(jl,jk) = max(100.,ptu(jl,jk))
        ptu(jl,jk) = min(400.,ptu(jl,jk))
        tka_zqold(jl) = pqu(jl,jk)
      end if
!*             do corrections for moist ascent
!*             by adjusting t,q and l in *cuadjtq*
!------------------------------------------------
      ik=jk
      icall=1
!
      call cuadjtq(klon, klev, ik, tka_zph, ptu, pqu, tka_loflag, icall, jl)
!
      if(tka_loflag(jl).and.pqu(jl,jk).ne.tka_zqold(jl)) then
         klab(jl,jk)=2
         plu(jl,jk)=plu(jl,jk)+tka_zqold(jl)-pqu(jl,jk)
         zbuo=ptu(jl,jk)*(1.+vtmpc1*pqu(jl,jk)-plu(jl,jk))-  &
        ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))
         if(klab(jl,jk+1).eq.1) zbuo=zbuo+zbuo0
         if(zbuo.gt.0..and.pmfu(jl,jk).gt.0.01*pmfub(jl).and. &
                            jk.ge.kctop0(jl)) then
            kctop(jl)=jk
            ldcum(jl)=.true.
            if(tka_zpbase(jl)-paph(jl,jk).ge.zdnoprc) then
               zprcon=cprcon
            else
               zprcon=0.
            endif
            zlnew=plu(jl,jk)/(1.+zprcon*(pgeoh(jl,jk)-pgeoh(jl,jk+1)))
            pdmfup(jl,jk)=max(0.,(plu(jl,jk)-zlnew)*pmfu(jl,jk))
            plu(jl,jk)=zlnew
         else
            klab(jl,jk)=0
            pmfu(jl,jk)=0.
         end if
      end if
      if(tka_loflag(jl)) then
         pmful(jl,jk)=plu(jl,jk)*pmfu(jl,jk)
         pmfus(jl,jk)=(cpd*ptu(jl,jk)+pgeoh(jl,jk))*pmfu(jl,jk)
         pmfuq(jl,jk)=pqu(jl,jk)*pmfu(jl,jk)
      end if
!
      if(lmfdudv) then
!
        tka_zdmfen(jl) = tka_zdmfen(jl) + tka_zoentr(jl,jk)
        tka_zdmfde(jl) = tka_zdmfde(jl) + tka_zodetr(jl,jk)
           if(tka_loflag(jl)) then
              if(ktype(jl).eq.1.or.ktype(jl).eq.3) then
                 if(tka_zdmfen(jl).le.1.e-20) then
                    zz=3.
                 else
                    zz=2.
                 endif
              else
                 if(tka_zdmfen(jl).le.1.0e-20) then
                    zz=1.
                 else
                    zz=0.
                 endif
              end if
              zdmfeu=tka_zdmfen(jl)+zz*tka_zdmfde(jl)
              zdmfdu=tka_zdmfde(jl)+zz*tka_zdmfde(jl)
              zdmfdu=min(zdmfdu,0.75*pmfu(jl,jk+1))
              tka_zmfuu(jl)=tka_zmfuu(jl)+                              &
                       zdmfeu*puen(jl,jk)-zdmfdu*puu(jl,jk+1)   
              tka_zmfuv(jl)=tka_zmfuv(jl)+                              &
                       zdmfeu*pven(jl,jk)-zdmfdu*pvu(jl,jk+1)   
              if(pmfu(jl,jk).gt.0.) then
                 puu(jl,jk)=tka_zmfuu(jl)*(1./pmfu(jl,jk))
                 pvu(jl,jk)=tka_zmfuv(jl)*(1./pmfu(jl,jk))
              end if
           end if
!
        end if
!
! compute organized entrainment
! for use at next level
!
       if (tka_loflag(jl).and.ktype(jl).eq.1) then
        zbuoyz=g*((ptu(jl,jk)-ptenh(jl,jk))/ptenh(jl,jk)+  &
              0.608*(pqu(jl,jk)-pqenh(jl,jk))-plu(jl,jk))
        zbuoyz = max(zbuoyz,0.0)
        zdz = (pgeo(jl,jk-1)-pgeo(jl,jk))*zrg
        zdrodz = -log(pten(jl,jk-1)/pten(jl,jk))/zdz -  &
                 g/(rd*ptenh(jl,jk))
        tka_zbuoy(jl) = tka_zbuoy(jl) + zbuoyz*zdz
        tka_zoentr(jl,jk-1) = zbuoyz*0.5/(1.+tka_zbuoy(jl))+zdrodz
        tka_zoentr(jl,jk-1) = min(tka_zoentr(jl,jk-1),1.e-3)
        tka_zoentr(jl,jk-1) = max(tka_zoentr(jl,jk-1),0.)
       end if
!
    end do ! end outer cycle
! -----------------------------------------------------------------
!     5.       determine convective fluxes above non-buoyancy level
! -----------------------------------------------------------------
!                  (note: cloud variables like t,q and l are not
!                         affected by detrainment and are already known
!                         from previous calculations above)
      if(kctop(jl).eq.klevm1) ldcum(jl)=.false.
      kcbot(jl)=max(kcbot(jl),kctop(jl))

      is=0
      if(ldcum(jl)) then
         is=is+1
      endif
      kcum=is
      if(is.eq.0) return
      if(ldcum(jl)) then
         jk=kctop(jl)-1
         zzdmf=cmfctop
         tka_zdmfde(jl)=(1.-zzdmf)*pmfu(jl,jk+1)
         plude(jl,jk)=tka_zdmfde(jl)*plu(jl,jk+1)
         pmfu(jl,jk)=pmfu(jl,jk+1)-tka_zdmfde(jl)
         pmfus(jl,jk)=(cpd*ptu(jl,jk)+pgeoh(jl,jk))*pmfu(jl,jk)
         pmfuq(jl,jk)=pqu(jl,jk)*pmfu(jl,jk)
         pmful(jl,jk)=plu(jl,jk)*pmfu(jl,jk)
         plude(jl,jk-1)=pmful(jl,jk)
         pdmfup(jl,jk)=0.
      end if

      if(lmfdudv) then
         if(ldcum(jl)) then
            jk=kctop(jl)-1
            puu(jl,jk)=puu(jl,jk+1)
            pvu(jl,jk)=pvu(jl,jk+1)
         end if
      end if
      return
      end subroutine cuasc_new
!

!**********************************************
!       subroutine cudlfs
!********************************************** 
      subroutine cudlfs(klon, klev, klevp1, ptenh, pqenh, puen, pven, pgeoh, paph, ptu, pqu, puu, pvu, ldcum, kcbot, kctop, &
     & pmfub, prfl, ptd, pqd, pud, pvd, pmfd, pmfds, pmfdq, pdmfdp, kdtop, lddraf, jl)
!$acc routine seq
!      this routine calculates level of free sinking for
!      cumulus downdrafts and specifies t,q,u and v values
!      m.tiedtke         e.c.m.w.f.    12/86 modif.  12/89
!***purpose.
!   --------
!          to produce lfs-values for cumulus downdrafts
!          for massflux cumulus parameterization
!***interface
!   ---------
!          this routine is called from *cumastr*.
!          input are environmental values of t,q,u,v,p,phi
!          and updraft values t,q,u and v and also
!          cloud base massflux and cu-precipitation rate.
!          it returns t,q,u and v values and massflux at lfs.
!***method.
!  --------
!          check for negative buoyancy of air of equal parts of
!          moist environmental air and cloud air.
!***externals
!   ---------
!          *cuadjtq* for calculating wet bulb t and q at lfs
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   jl,ke,jk,is,ik,icall
      real      zttest, zqtest, zbuo, zmftop
      real     ptenh(klon,klev),       pqenh(klon,klev),   &
              puen(klon,klev),        pven(klon,klev),     &
              pgeoh(klon,klev),       paph(klon,klevp1),   &
              ptu(klon,klev),         pqu(klon,klev),      &
              puu(klon,klev),         pvu(klon,klev),      &
              pmfub(klon),            prfl(klon)
      real     ptd(klon,klev),         pqd(klon,klev),     &
              pud(klon,klev),         pvd(klon,klev),      &
              pmfd(klon,klev),        pmfds(klon,klev),    &
              pmfdq(klon,klev),       pdmfdp(klon,klev)    
      integer  kcbot(klon),            kctop(klon),        &
              kdtop(klon)
      logical ldcum(klon), lddraf(klon)
!-----------------------------------------------
!     1.       set default values for downdrafts
!-----------------------------------------------
      lddraf(jl)=.false.
      kdtop(jl)=klevp1
      if(.not.lmfdd) return
!------------------------------------------------------------
!     2.       determine level of free sinking by
!              doing a scan from top to base of cumulus clouds
!              for every point and proceed as follows:
!                (1) detemine wet bulb environmental t and q
!                (2) do mixing with cumulus cloud air
!                (3) check for negative buoyancy
!              the assumption is that air of downdrafts is mixture
!              of 50% cloud air + 50% environmental air at wet bulb
!              temperature (i.e. which became saturated due to
!              evaporation of rain and cloud water)
!------------------------------------------------------------------
      ke=klev-3
      do jk=3,ke
!   2.1      calculate wet-bulb temperature and moisture
!            for environmental air in *cuadjtq*
! -----------------------------------------------------
      is=0
      tkl_ztenwb(jl,jk)=ptenh(jl,jk)
      tkl_zqenwb(jl,jk)=pqenh(jl,jk)
      tkl_zph(jl)=paph(jl,jk)
      tkl_llo2(jl)=ldcum(jl).and.prfl(jl).gt.0..and..not.lddraf(jl).and. &
              (jk.lt.kcbot(jl).and.jk.gt.kctop(jl))
      if(tkl_llo2(jl))then
         is=is+1
      endif

      if(is.eq.0) cycle
      ik=jk
      icall=2
      call cuadjtq(klon, klev, ik, tkl_zph, tkl_ztenwb, tkl_zqenwb, tkl_llo2, icall, jl)
!   2.2      do mixing of cumulus and environmental air
!            and check for negative buoyancy.
!            then set values for downdraft at lfs.
! -----------------------------------------------------
      if(tkl_llo2(jl)) then
         zttest=0.5*(ptu(jl,jk)+tkl_ztenwb(jl,jk))
         zqtest=0.5*(pqu(jl,jk)+tkl_zqenwb(jl,jk))
         zbuo=zttest*(1.+vtmpc1*zqtest)-  &
             ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))
         tkl_zcond(jl)=pqenh(jl,jk)-tkl_zqenwb(jl,jk)
         zmftop=-cmfdeps*pmfub(jl)
         if(zbuo.lt.0..and.prfl(jl).gt.10.*zmftop*tkl_zcond(jl)) then
            kdtop(jl)=jk
            lddraf(jl)=.true.
            ptd(jl,jk)=zttest
            pqd(jl,jk)=zqtest
            pmfd(jl,jk)=zmftop
            pmfds(jl,jk)=pmfd(jl,jk)*(cpd*ptd(jl,jk)+pgeoh(jl,jk))
            pmfdq(jl,jk)=pmfd(jl,jk)*pqd(jl,jk)
            pdmfdp(jl,jk-1)=-0.5*pmfd(jl,jk)*tkl_zcond(jl)
            prfl(jl)=prfl(jl)+pdmfdp(jl,jk-1)
         end if
      end if

      if(lmfdudv) then
          if(pmfd(jl,jk).lt.0.) then
             pud(jl,jk)=0.5*(puu(jl,jk)+puen(jl,jk-1))
             pvd(jl,jk)=0.5*(pvu(jl,jk)+pven(jl,jk-1))
          end if
      end if
  
      end do
      return
      end subroutine cudlfs
!

!**********************************************
!       subroutine cuddraf
!********************************************** 
      subroutine cuddraf(klon, klev, klevp1, ptenh, pqenh, puen, pven, pgeoh, paph, prfl, lddraf, ptd, pqd, pud, pvd, pmfd, &
     & pmfds, pmfdq, pdmfdp, jl)
!$acc routine seq
!     this routine calculates cumulus downdraft descent
!     m.tiedtke         e.c.m.w.f.    12/86 modif.  12/89
!***purpose.
!   --------
!          to produce the vertical profiles for cumulus downdrafts
!          (i.e. t,q,u and v and fluxes)
!***interface
!   ---------
!          this routine is called from *cumastr*.
!          input is t,q,p,phi,u,v at half levels.
!          it returns fluxes of s,q and evaporation rate
!          and u,v at levels where downdraft occurs
!***method.
!  --------
!          calculate moist descent for entraining/detraining plume by
!          a) moving air dry-adiabatically to next level below and
!          b) correcting for evaporation to obtain saturated state.
!***externals
!   ---------
!          *cuadjtq* for adjusting t and q due to evaporation in
!          saturated descent
!***reference
!   ---------
!          (tiedtke,1989)
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   jk,is,jl,itopde, ik, icall
      real      zentr,zseen, zqeen, zsdde, zqdde,zmfdsk, zmfdqk
      real      zbuo, zdmfdp, zmfduk, zmfdvk
      real     ptenh(klon,klev),       pqenh(klon,klev),  &
              puen(klon,klev),        pven(klon,klev),    &
              pgeoh(klon,klev),       paph(klon,klevp1) 
      real     ptd(klon,klev),         pqd(klon,klev),    &
              pud(klon,klev),         pvd(klon,klev),     &
              pmfd(klon,klev),        pmfds(klon,klev),   &
              pmfdq(klon,klev),       pdmfdp(klon,klev),  &
              prfl(klon)
      logical lddraf(klon)
!--------------------------------------------------------------
!     1.       calculate moist descent for cumulus downdraft by
!                (a) calculating entrainment rates, assuming
!                     linear decrease of massflux in pbl
!                 (b) doing moist descent - evaporative cooling
!                     and moistening is calculated in *cuadjtq*
!                 (c) checking for negative buoyancy and
!                     specifying final t,q,u,v and downward fluxes
! ----------------------------------------------------------------
      do jk=3,klev
      is=0
      tkr_zph(jl)=paph(jl,jk)
      tkr_llo2(jl)=lddraf(jl).and.pmfd(jl,jk-1).lt.0.
      if(tkr_llo2(jl)) then
         is=is+1
      endif

      if(is.eq.0) cycle
      if(tkr_llo2(jl)) then
         zentr=entrdd*pmfd(jl,jk-1)*rd*ptenh(jl,jk-1)/   &
              (g*paph(jl,jk-1))*(paph(jl,jk)-paph(jl,jk-1))
         tkr_zdmfen(jl)=zentr
         tkr_zdmfde(jl)=zentr
      end if

      itopde=klev-2
      if(jk.gt.itopde) then
         if(tkr_llo2(jl)) then
            tkr_zdmfen(jl)=0.
            tkr_zdmfde(jl)=pmfd(jl,itopde)*      &
            (paph(jl,jk)-paph(jl,jk-1))/     &
            (paph(jl,klevp1)-paph(jl,itopde))
         end if
      end if

         if(tkr_llo2(jl)) then
            pmfd(jl,jk)=pmfd(jl,jk-1)+tkr_zdmfen(jl)-tkr_zdmfde(jl)
            zseen=(cpd*ptenh(jl,jk-1)+pgeoh(jl,jk-1))*tkr_zdmfen(jl)
            zqeen=pqenh(jl,jk-1)*tkr_zdmfen(jl)
            zsdde=(cpd*ptd(jl,jk-1)+pgeoh(jl,jk-1))*tkr_zdmfde(jl)
            zqdde=pqd(jl,jk-1)*tkr_zdmfde(jl)
            zmfdsk=pmfds(jl,jk-1)+zseen-zsdde
            zmfdqk=pmfdq(jl,jk-1)+zqeen-zqdde
            pqd(jl,jk)=zmfdqk*(1./min(-cmfcmin,pmfd(jl,jk)))
            ptd(jl,jk)=(zmfdsk*(1./min(-cmfcmin,pmfd(jl,jk)))- &
                       pgeoh(jl,jk))*rcpd
            ptd(jl,jk)=min(400.,ptd(jl,jk))
            ptd(jl,jk)=max(100.,ptd(jl,jk))
            tkr_zcond(jl)=pqd(jl,jk)
         end if

      ik=jk
      icall=2
      call cuadjtq(klon, klev, ik, tkr_zph, ptd, pqd, tkr_llo2, icall, jl)
         if(tkr_llo2(jl)) then
            tkr_zcond(jl)=tkr_zcond(jl)-pqd(jl,jk)
            zbuo=ptd(jl,jk)*(1.+vtmpc1*pqd(jl,jk))- &
           ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))
            if(zbuo.ge.0..or.prfl(jl).le.(pmfd(jl,jk)*tkr_zcond(jl))) then
               pmfd(jl,jk)=0.
            endif
            pmfds(jl,jk)=(cpd*ptd(jl,jk)+pgeoh(jl,jk))*pmfd(jl,jk)
            pmfdq(jl,jk)=pqd(jl,jk)*pmfd(jl,jk)
            zdmfdp=-pmfd(jl,jk)*tkr_zcond(jl)
            pdmfdp(jl,jk-1)=zdmfdp
            prfl(jl)=prfl(jl)+zdmfdp
         end if

      if(lmfdudv) then
             if(tkr_llo2(jl).and.pmfd(jl,jk).lt.0.) then
                zmfduk=pmfd(jl,jk-1)*pud(jl,jk-1)+   &
               tkr_zdmfen(jl)*puen(jl,jk-1)-tkr_zdmfde(jl)*pud(jl,jk-1)
                zmfdvk=pmfd(jl,jk-1)*pvd(jl,jk-1)+   &
               tkr_zdmfen(jl)*pven(jl,jk-1)-tkr_zdmfde(jl)*pvd(jl,jk-1)
                pud(jl,jk)=zmfduk*(1./min(-cmfcmin,pmfd(jl,jk)))
                pvd(jl,jk)=zmfdvk*(1./min(-cmfcmin,pmfd(jl,jk)))
             end if
       end if

      end do
      return
      end subroutine cuddraf
!

!**********************************************
!       subroutine cuflx
!********************************************** 
      subroutine cuflx(klon, klev, klevp1, pqen, pqsen, ptenh, pqenh, paph, pgeoh, kcbot, kctop, kdtop, ktype, lddraf, &
     & ldcum, pmfu, pmfd, pmfus, pmfds, pmfuq, pmfdq, pmful, plude, pdmfup, pdmfdp, prfl, prain, pten, psfl, pdpmel, ktopm2, &
     & ztmst, sig1, jl, kitop)
!$acc routine seq
!      m.tiedtke         e.c.m.w.f.     7/86 modif.  12/89
!***purpose
!   -------
!          this routine does the final calculation of convective
!          fluxes in the cloud layer and in the subcloud layer
!***interface
!   ---------
!          this routine is called from *cumastr*.
!***externals
!   ---------
!          none
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
      INTEGER :: kitop
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   ktopm2, itop, jl, jk, ikb
      real      ztmst, zcons1, zcons2, zcucov, ztmelp2
      real      zzp, zfac, zsnmlt, zrfl, cevapcu, zrnew
      real      zrmin, zrfln, zdrfl, zdpevap
      real     pqen(klon,klev),        pqsen(klon,klev),  &
              ptenh(klon,klev),       pqenh(klon,klev),   &
              paph(klon,klevp1),      pgeoh(klon,klev)    
      real     pmfu(klon,klev),        pmfd(klon,klev),   &
              pmfus(klon,klev),       pmfds(klon,klev),   &
              pmfuq(klon,klev),       pmfdq(klon,klev),   &
              pdmfup(klon,klev),      pdmfdp(klon,klev),  &
              pmful(klon,klev),       plude(klon,klev),   &
              prfl(klon),             prain(klon)
      real pten(klon,klev), pdpmel(klon,klev), psfl(klon)
      real     sig1(klev)
      integer  kcbot(klon),            kctop(klon),     &
              kdtop(klon),            ktype(klon)
      logical  lddraf(klon),           ldcum(klon)
!*       specify constants
      zcons1=cpd/(alf*g*ztmst)
      zcons2=1./(g*ztmst)
      zcucov=0.05
      ztmelp2=tmelt+2.
!*  1.0      determine final convective fluxes
!---------------------------------------------
      prfl(jl)=0.
      psfl(jl)=0.
      prain(jl)=0.
!     switch off shallow convection
      if(.not.lmfscv.and.ktype(jl).eq.2)then
        ldcum(jl)=.false.
        lddraf(jl)=.false.
      endif
      if(.not.ldcum(jl).or.kdtop(jl).lt.kctop(jl)) lddraf(jl)=.false.
      if(.not.ldcum(jl)) ktype(jl)=0

      ktopm2=kitop-2
      do jk=ktopm2,klev
      if(ldcum(jl).and.jk.ge.kctop(jl)-1) then
         pmfus(jl,jk)=pmfus(jl,jk)-pmfu(jl,jk)*  &
                     (cpd*ptenh(jl,jk)+pgeoh(jl,jk))
         pmfuq(jl,jk)=pmfuq(jl,jk)-pmfu(jl,jk)*pqenh(jl,jk)
         if(lddraf(jl).and.jk.ge.kdtop(jl)) then
            pmfds(jl,jk)=pmfds(jl,jk)-pmfd(jl,jk)*  &
                        (cpd*ptenh(jl,jk)+pgeoh(jl,jk))
            pmfdq(jl,jk)=pmfdq(jl,jk)-pmfd(jl,jk)*pqenh(jl,jk)
         else
            pmfd(jl,jk)=0.
            pmfds(jl,jk)=0.
            pmfdq(jl,jk)=0.
            pdmfdp(jl,jk-1)=0.
         end if
      else
         pmfu(jl,jk)=0.
         pmfd(jl,jk)=0.
         pmfus(jl,jk)=0.
         pmfds(jl,jk)=0.
         pmfuq(jl,jk)=0.
         pmfdq(jl,jk)=0.
         pmful(jl,jk)=0.
         pdmfup(jl,jk-1)=0.
         pdmfdp(jl,jk-1)=0.
         plude(jl,jk-1)=0.
      end if
      end do

      do jk=ktopm2,klev
      if(ldcum(jl).and.jk.gt.kcbot(jl)) then
         ikb=kcbot(jl)
         zzp=((paph(jl,klevp1)-paph(jl,jk))/  &
             (paph(jl,klevp1)-paph(jl,ikb)))
         if(ktype(jl).eq.3) then
            zzp=zzp**2
         endif
         pmfu(jl,jk)=pmfu(jl,ikb)*zzp
         pmfus(jl,jk)=pmfus(jl,ikb)*zzp
         pmfuq(jl,jk)=pmfuq(jl,ikb)*zzp
         pmful(jl,jk)=pmful(jl,ikb)*zzp
      end if
!*    2.        calculate rain/snow fall rates
!*              calculate melting of snow
!*              calculate evaporation of precip
!----------------------------------------------
      if(ldcum(jl)) then
         prain(jl)=prain(jl)+pdmfup(jl,jk)
         if(pten(jl,jk).gt.tmelt) then
            prfl(jl)=prfl(jl)+pdmfup(jl,jk)+pdmfdp(jl,jk)
            if(psfl(jl).gt.0..and.pten(jl,jk).gt.ztmelp2) then
               zfac=zcons1*(paph(jl,jk+1)-paph(jl,jk))
               zsnmlt=min(psfl(jl),zfac*(pten(jl,jk)-ztmelp2))
               pdpmel(jl,jk)=zsnmlt
               psfl(jl)=psfl(jl)-zsnmlt
               prfl(jl)=prfl(jl)+zsnmlt
            end if
         else
            psfl(jl)=psfl(jl)+pdmfup(jl,jk)+pdmfdp(jl,jk)
         end if
      end if
      end do

        prfl(jl)=max(prfl(jl),0.)
        psfl(jl)=max(psfl(jl),0.)
        tkx_zpsubcl(jl)=prfl(jl)+psfl(jl)

      do jk=ktopm2,klev
      if(ldcum(jl).and.jk.ge.kcbot(jl).and. &
             tkx_zpsubcl(jl).gt.1.e-20) then
          zrfl=tkx_zpsubcl(jl)
          cevapcu=cevapcu1*sqrt(cevapcu2*sqrt(sig1(jk)))
          zrnew=(max(0.,sqrt(zrfl/zcucov)-   &
                  cevapcu*(paph(jl,jk+1)-paph(jl,jk))* &
                max(0.,pqsen(jl,jk)-pqen(jl,jk))))**2*zcucov
          zrmin=zrfl-zcucov*max(0.,0.8*pqsen(jl,jk)-pqen(jl,jk)) &
               *zcons2*(paph(jl,jk+1)-paph(jl,jk))
          zrnew=max(zrnew,zrmin)
          zrfln=max(zrnew,0.)
          zdrfl=min(0.,zrfln-zrfl)
          pdmfup(jl,jk)=pdmfup(jl,jk)+zdrfl
          tkx_zpsubcl(jl)=zrfln
      end if
      end do

        zdpevap=tkx_zpsubcl(jl)-(prfl(jl)+psfl(jl))
        prfl(jl)=prfl(jl)+zdpevap*prfl(jl)*  &
                  (1./max(1.e-20,prfl(jl)+psfl(jl)))
        psfl(jl)=psfl(jl)+zdpevap*psfl(jl)*  &
                  (1./max(1.e-20,prfl(jl)+psfl(jl)))

      return
      end subroutine cuflx
!

!**********************************************
!       subroutine cudtdq
!********************************************** 
      subroutine cudtdq(klon, klev, klevp1, ktopm2, paph, ldcum, pten, ptte, pqte, pmfus, pmfds, pmfuq, pmfdq, pmful, &
     & pdmfup, pdmfdp, ztmst, pdpmel, prain, prfl, psfl, prsfc, pssfc, paprc, paprsm, paprs, pqen, pqsen, plude, pcte, jl)
!$acc routine seq
!**** *cudtdq* - updates t and q tendencies, precipitation rates
!                does global diagnostics
!      m.tiedtke         e.c.m.w.f.     7/86 modif.  12/89
!***interface.
!   ----------
!          *cudtdq* is called from *cumastr*
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   ktopm2,jl, jk
      real ztmst, zdiagt, zdiagw
      real      zalv, rhk, rhcoe, pldfd, zdtdt, zdqdt
      real ptte(klon,klev), pqte(klon,klev), pten(klon,klev), plude(klon,klev), paph(klon,klevp1), paprc(klon), paprs(klon), &
     & paprsm(klon), pcte(klon,klev), prsfc(klon), pssfc(klon)
      real     pmfus(klon,klev),       pmfds(klon,klev), &
              pmfuq(klon,klev),       pmfdq(klon,klev), &
              pmful(klon,klev),       pqsen(klon,klev), &
              pdmfup(klon,klev),      pdmfdp(klon,klev),& 
              prfl(klon),             prain(klon),      &
              pqen(klon,klev)
      real     pdpmel(klon,klev),      psfl(klon)
      logical  ldcum(klon)
!--------------------------------
!*    1.0      specify parameters
!--------------------------------
      zdiagt=ztmst
      zdiagw=zdiagt/rhoh2o
!--------------------------------------------------
!*    2.0      incrementation of t and q tendencies
!--------------------------------------------------

      do jk=ktopm2,klev
      if(jk.lt.klev) then
         if(ldcum(jl)) then
            if(pten(jl,jk).gt.tmelt) then
               zalv=alv
            else
               zalv=als
            endif
            rhk=min(1.0,pqen(jl,jk)/pqsen(jl,jk))
            rhcoe=max(0.0,(rhk-rhc)/(rhm-rhc))
            pldfd=max(0.0,rhcoe*fdbk*plude(jl,jk))
            zdtdt=(g/(paph(jl,jk+1)-paph(jl,jk)))*rcpd*      &
              (pmfus(jl,jk+1)-pmfus(jl,jk)+                  &
              pmfds(jl,jk+1)-pmfds(jl,jk)-alf*pdpmel(jl,jk)  &
              -zalv*(pmful(jl,jk+1)-pmful(jl,jk)-pldfd-      &
              (pdmfup(jl,jk)+pdmfdp(jl,jk))))
            ptte(jl,jk)=ptte(jl,jk)+zdtdt
            zdqdt=(g/(paph(jl,jk+1)-paph(jl,jk)))*& 
              (pmfuq(jl,jk+1)-pmfuq(jl,jk)+       &
              pmfdq(jl,jk+1)-pmfdq(jl,jk)+        &
              pmful(jl,jk+1)-pmful(jl,jk)-pldfd-  &
              (pdmfup(jl,jk)+pdmfdp(jl,jk)))
            pqte(jl,jk)=pqte(jl,jk)+zdqdt
            pcte(jl,jk)=(g/(paph(jl,jk+1)-paph(jl,jk)))*pldfd
         end if
      else
         if(ldcum(jl)) then
            if(pten(jl,jk).gt.tmelt) then
               zalv=alv
            else
               zalv=als
            endif
            rhk=min(1.0,pqen(jl,jk)/pqsen(jl,jk))
            rhcoe=max(0.0,(rhk-rhc)/(rhm-rhc))
            pldfd=max(0.0,rhcoe*fdbk*plude(jl,jk))
            zdtdt=-(g/(paph(jl,jk+1)-paph(jl,jk)))*rcpd*           &
                (pmfus(jl,jk)+pmfds(jl,jk)+alf*pdpmel(jl,jk)-zalv* &
                (pmful(jl,jk)+pdmfup(jl,jk)+pdmfdp(jl,jk)+pldfd))  
            ptte(jl,jk)=ptte(jl,jk)+zdtdt
            zdqdt=-(g/(paph(jl,jk+1)-paph(jl,jk)))*                &
                     (pmfuq(jl,jk)+pmfdq(jl,jk)+pldfd+             &
                     (pmful(jl,jk)+pdmfup(jl,jk)+pdmfdp(jl,jk)))   
            pqte(jl,jk)=pqte(jl,jk)+zdqdt
            pcte(jl,jk)=(g/(paph(jl,jk+1)-paph(jl,jk)))*pldfd
         end if
      end if
      end do
!---------------------------------------------------------
!      3.      update surface fields and do global budgets
!---------------------------------------------------------
      prsfc(jl)=prfl(jl)
      pssfc(jl)=psfl(jl)
      paprc(jl)=paprc(jl)+zdiagw*(prfl(jl)+psfl(jl))
      paprs(jl)=paprsm(jl)+zdiagw*psfl(jl)
      return
      end subroutine cudtdq

!
!**********************************************
!       subroutine cududv
!********************************************** 
      subroutine cududv(klon, klev, klevp1, ktopm2, ktype, kcbot, paph, ldcum, puen, pven, pvom, pvol, puu, pud, pvu, pvd, &
     & pmfu, pmfd, jl)
!$acc routine seq
!**** *cududv* - updates u and v tendencies,
!                does global diagnostic of dissipation
!      m.tiedtke         e.c.m.w.f.     7/86 modif.  12/89
!***interface.
!   ----------
!          *cududv* is called from *cumastr*
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   ktopm2, jk, ik, jl, ikb
      real zzp, zdudt, zdvdt
      real     puen(klon,klev),        pven(klon,klev),   &
              pvol(klon,klev),        pvom(klon,klev),    &
              paph(klon,klevp1)
      real     puu(klon,klev),         pud(klon,klev),    &
              pvu(klon,klev),         pvd(klon,klev),     &
              pmfu(klon,klev),        pmfd(klon,klev)
      integer  ktype(klon),            kcbot(klon)
      logical  ldcum(klon)
!------------------------------------------------------------
!*    1.0      calculate fluxes and update u and v tendencies
! -----------------------------------------------------------
      do jk=ktopm2,klev
      ik=jk-1
      if(ldcum(jl)) then
        tkv_zmfuu(jl,jk)=pmfu(jl,jk)*(puu(jl,jk)-puen(jl,ik))
        tkv_zmfuv(jl,jk)=pmfu(jl,jk)*(pvu(jl,jk)-pven(jl,ik))
        tkv_zmfdu(jl,jk)=pmfd(jl,jk)*(pud(jl,jk)-puen(jl,ik))
        tkv_zmfdv(jl,jk)=pmfd(jl,jk)*(pvd(jl,jk)-pven(jl,ik))
      end if
      end do

      do jk=ktopm2,klev
      if(ldcum(jl).and.jk.gt.kcbot(jl)) then
         ikb=kcbot(jl)
         zzp=((paph(jl,klevp1)-paph(jl,jk))/  &
             (paph(jl,klevp1)-paph(jl,ikb)))
         if(ktype(jl).eq.3) then
            zzp=zzp**2
         endif
         tkv_zmfuu(jl,jk)=tkv_zmfuu(jl,ikb)*zzp
         tkv_zmfuv(jl,jk)=tkv_zmfuv(jl,ikb)*zzp
         tkv_zmfdu(jl,jk)=tkv_zmfdu(jl,ikb)*zzp
         tkv_zmfdv(jl,jk)=tkv_zmfdv(jl,ikb)*zzp
      end if
      end do


      do jk=ktopm2,klev
      if(jk.lt.klev) then
            if(ldcum(jl)) then
               zdudt=(g/(paph(jl,jk+1)-paph(jl,jk)))* &
                    (tkv_zmfuu(jl,jk+1)-tkv_zmfuu(jl,jk)+     &
                     tkv_zmfdu(jl,jk+1)-tkv_zmfdu(jl,jk))
               zdvdt=(g/(paph(jl,jk+1)-paph(jl,jk)))* &
                    (tkv_zmfuv(jl,jk+1)-tkv_zmfuv(jl,jk)+     &
                     tkv_zmfdv(jl,jk+1)-tkv_zmfdv(jl,jk))
               pvom(jl,jk)=pvom(jl,jk)+zdudt
               pvol(jl,jk)=pvol(jl,jk)+zdvdt
            end if
      else
            if(ldcum(jl)) then
               zdudt=-(g/(paph(jl,jk+1)-paph(jl,jk)))* &
                        (tkv_zmfuu(jl,jk)+tkv_zmfdu(jl,jk))
               zdvdt=-(g/(paph(jl,jk+1)-paph(jl,jk)))* &
                        (tkv_zmfuv(jl,jk)+tkv_zmfdv(jl,jk))
               pvom(jl,jk)=pvom(jl,jk)+zdudt
               pvol(jl,jk)=pvol(jl,jk)+zdvdt
            end if
       end if
      end do
      return
      end subroutine cududv
!

!#################################################################
!
!                 level 4 subroutines
!
!#################################################################
!**************************************************************
!             subroutine cubasmc
!**************************************************************
      subroutine cubasmc(klon, klev, klevm1, kk, pten, pqen, pqsen, puen, pven, pverv, pgeo, pgeoh, ldcum, ktype, klab, &
     & pmfu, pmfub, pentr, kcbot, ptu, pqu, plu, puu, pvu, pmfus, pmfuq, pmful, pdmfup, pmfuu, pmfuv, jl)
!$acc routine seq
!      m.tiedtke         e.c.m.w.f.     12/89
!***purpose.
!   --------
!          this routine calculates cloud base values
!          for midlevel convection
!***interface
!   ---------
!          this routine is called from *cuasc*.
!          input are environmental values t,q etc
!          it returns cloudbase values for midlevel convection
!***method.
!   -------
!          s. tiedtke (1989)
!***externals
!   ---------
!          none
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   klevm1,kk, jl
      real      zzzmb
      real     pten(klon,klev),        pqen(klon,klev),  &
              puen(klon,klev),        pven(klon,klev),   &
              pqsen(klon,klev),       pverv(klon,klev),  & 
              pgeo(klon,klev),        pgeoh(klon,klev)
      real     ptu(klon,klev),         pqu(klon,klev),   &
              puu(klon,klev),         pvu(klon,klev),    &
              plu(klon,klev),         pmfu(klon,klev),   &
              pmfub(klon),            pentr(klon),       &
              pmfus(klon,klev),       pmfuq(klon,klev),  &
              pmful(klon,klev),       pdmfup(klon,klev), &
              pmfuu(klon),            pmfuv(klon)
      integer  ktype(klon),            kcbot(klon),      &
              klab(klon,klev)
      logical  ldcum(klon)
!--------------------------------------------------------
!*    1.      calculate entrainment and detrainment rates
! -------------------------------------------------------
          if( .not. ldcum(jl).and.klab(jl,kk+1).eq.0.0.and.  &
             pqen(jl,kk).gt.0.80*pqsen(jl,kk)) then
            ptu(jl,kk+1)=(cpd*pten(jl,kk)+pgeo(jl,kk)-pgeoh(jl,kk+1)) &
                               *rcpd
            pqu(jl,kk+1)=pqen(jl,kk)
            plu(jl,kk+1)=0.
            zzzmb=max(cmfcmin,-pverv(jl,kk)/g)
            zzzmb=min(zzzmb,cmfcmax)
            pmfub(jl)=zzzmb
            pmfu(jl,kk+1)=pmfub(jl)
            pmfus(jl,kk+1)=pmfub(jl)*(cpd*ptu(jl,kk+1)+pgeoh(jl,kk+1))
            pmfuq(jl,kk+1)=pmfub(jl)*pqu(jl,kk+1)
            pmful(jl,kk+1)=0.
            pdmfup(jl,kk+1)=0.
            kcbot(jl)=kk
            klab(jl,kk+1)=1
            ktype(jl)=3
            pentr(jl)=entrmid
               if(lmfdudv) then
                  puu(jl,kk+1)=puen(jl,kk)
                  pvu(jl,kk+1)=pven(jl,kk)
                  pmfuu(jl)=pmfub(jl)*puu(jl,kk+1)
                  pmfuv(jl)=pmfub(jl)*pvu(jl,kk+1)
               end if
         end if
      return
      end subroutine cubasmc

!
!**************************************************************
!             subroutine cuadjtq
!**************************************************************
      subroutine cuadjtq(klon, klev, kk, pp, pt, pq, ldflag, kcall, jl)
!$acc routine seq
!      m.tiedtke         e.c.m.w.f.     12/89
!      d.salmond         cray(uk))      12/8/91
!***purpose.
!   --------
!          to produce t,q and l values for cloud ascent
!***interface
!   ---------
!          this routine is called from subroutines:
!              *cubase*   (t and q at condenstion level)
!              *cuasc*    (t and q at cloud levels)
!              *cuini*    (environmental t and qs values at half levels)
!          input are unadjusted t and q values,
!          it returns adjusted values of t and q
!          note: input parameter kcall defines calculation as
!               kcall=0    env. t and qs in*cuini*
!               kcall=1  condensation in updrafts  (e.g.  cubase, cuasc)
!               kcall=2  evaporation in downdrafts (e.g.  cudlfs,cuddraf
!***externals
!   ---------
!          3 lookup tables ( tlucua, tlucub, tlucuc )
!          for condensation calculations.
!          the tables are initialised in *setphys*.
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev
      integer   kk, kcall, isum, jl
      real      zqsat, zcor, zcond1, tt
      real pt(klon,klev), pq(klon,klev), pp(klon)
      logical  ldflag(klon)
!------------------------------------------------------------------
!     2.      calculate condensation and adjust t and q accordingly
!------------------------------------------------------------------
      if (kcall.eq.1 ) then
         isum=0
         tkj_zcond(jl)=0.
         if(ldflag(jl)) then
            tkj_zqp(jl)=1./pp(jl)
            tt=pt(jl,kk)
            zqsat=tlucua(tt,jl)*tkj_zqp(jl)
            zqsat=min(0.5,zqsat)
            zcor=1./(1.-vtmpc1*zqsat)
            zqsat=zqsat*zcor
            tkj_zcond(jl)=(pq(jl,kk)-zqsat)/(1.+zqsat*zcor*tlucub(tt,jl))
            tkj_zcond(jl)=max(tkj_zcond(jl),0.)
            pt(jl,kk)=pt(jl,kk)+tlucuc(tt,jl)*tkj_zcond(jl)
            pq(jl,kk)=pq(jl,kk)-tkj_zcond(jl)
            if(tkj_zcond(jl).ne.0.0) isum=isum+1
         end if

         if(isum.eq.0) return
         if(ldflag(jl).and.tkj_zcond(jl).ne.0.) then
            tt=pt(jl,kk)
            zqsat=tlucua(tt,jl)*tkj_zqp(jl)
            zqsat=min(0.5,zqsat)
            zcor=1./(1.-vtmpc1*zqsat)
            zqsat=zqsat*zcor
            zcond1=(pq(jl,kk)-zqsat)/(1.+zqsat*zcor*tlucub(tt,jl))
            pt(jl,kk)=pt(jl,kk)+tlucuc(tt,jl)*zcond1
            pq(jl,kk)=pq(jl,kk)-zcond1
         end if
      end if
      if(kcall.eq.2) then
         isum=0
         tkj_zcond(jl)=0.
         if(ldflag(jl)) then
            tt=pt(jl,kk)
            tkj_zqp(jl)=1./pp(jl)
            zqsat=tlucua(tt,jl)*tkj_zqp(jl)
            zqsat=min(0.5,zqsat)
            zcor=1./(1.-vtmpc1*zqsat)
            zqsat=zqsat*zcor
            tkj_zcond(jl)=(pq(jl,kk)-zqsat)/(1.+zqsat*zcor*tlucub(tt,jl))
            tkj_zcond(jl)=min(tkj_zcond(jl),0.)
            pt(jl,kk)=pt(jl,kk)+tlucuc(tt,jl)*tkj_zcond(jl)
            pq(jl,kk)=pq(jl,kk)-tkj_zcond(jl)
            if(tkj_zcond(jl).ne.0.0) isum=isum+1
         end if

         if(isum.eq.0) return
         if(ldflag(jl).and.tkj_zcond(jl).ne.0.) then
            tt=pt(jl,kk)
            zqsat=tlucua(tt,jl)*tkj_zqp(jl)
            zqsat=min(0.5,zqsat)
            zcor=1./(1.-vtmpc1*zqsat)
            zqsat=zqsat*zcor
            zcond1=(pq(jl,kk)-zqsat)/(1.+zqsat*zcor*tlucub(tt,jl))
            pt(jl,kk)=pt(jl,kk)+tlucuc(tt,jl)*zcond1
            pq(jl,kk)=pq(jl,kk)-zcond1
         end if
      end if
      if(kcall.eq.0) then
         isum=0
           tt=pt(jl,kk)
           tkj_zqp(jl)=1./pp(jl)
           zqsat=tlucua(tt,jl)*tkj_zqp(jl)
           zqsat=min(0.5,zqsat)
           zcor=1./(1.-vtmpc1*zqsat)
           zqsat=zqsat*zcor
           tkj_zcond(jl)=(pq(jl,kk)-zqsat)/(1.+zqsat*zcor*tlucub(tt,jl))
           pt(jl,kk)=pt(jl,kk)+tlucuc(tt,jl)*tkj_zcond(jl)
           pq(jl,kk)=pq(jl,kk)-tkj_zcond(jl)
           if(tkj_zcond(jl).ne.0.0) isum=isum+1

         if(isum.eq.0) return
           tt=pt(jl,kk)
           zqsat=tlucua(tt,jl)*tkj_zqp(jl)
           zqsat=min(0.5,zqsat)
           zcor=1./(1.-vtmpc1*zqsat)
           zqsat=zqsat*zcor
           zcond1=(pq(jl,kk)-zqsat)/(1.+zqsat*zcor*tlucub(tt,jl))
           pt(jl,kk)=pt(jl,kk)+tlucuc(tt,jl)*zcond1
           pq(jl,kk)=pq(jl,kk)-zcond1
      end if
      if(kcall.eq.4) then
           tt=pt(jl,kk)
           tkj_zqp(jl)=1./pp(jl)
           zqsat=tlucua(tt,jl)*tkj_zqp(jl)
           zqsat=min(0.5,zqsat)
           zcor=1./(1.-vtmpc1*zqsat)
           zqsat=zqsat*zcor
           tkj_zcond(jl)=(pq(jl,kk)-zqsat)/(1.+zqsat*zcor*tlucub(tt,jl))
           pt(jl,kk)=pt(jl,kk)+tlucuc(tt,jl)*tkj_zcond(jl)
           pq(jl,kk)=pq(jl,kk)-tkj_zcond(jl)

           tt=pt(jl,kk)
           zqsat=tlucua(tt,jl)*tkj_zqp(jl)
           zqsat=min(0.5,zqsat)
           zcor=1./(1.-vtmpc1*zqsat)
           zqsat=zqsat*zcor
           zcond1=(pq(jl,kk)-zqsat)/(1.+zqsat*zcor*tlucub(tt,jl))
           pt(jl,kk)=pt(jl,kk)+tlucuc(tt,jl)*zcond1
           pq(jl,kk)=pq(jl,kk)-zcond1
      end if
      return
      end subroutine cuadjtq

!
!**********************************************************
!        subroutine cuentr_new
!**********************************************************
      subroutine cuentr_new(klon, klev, klevp1, kk, ptenh, paph, pap, pgeoh, klwmin, ldcum, ktype, kcbot, kctop0, zpbase, &
     & pmfu, pentr, zdmfen, zdmfde, zodetr, khmin, jl)
!$acc routine seq
!      m.tiedtke         e.c.m.w.f.     12/89
!      y.wang            iprc           11/01
!***purpose.
!   --------
!          this routine calculates entrainment/detrainment rates
!          for updrafts in cumulus parameterization
!***interface
!   ---------
!          this routine is called from *cuasc*.
!          input are environmental values t,q etc
!          and updraft values t,q etc
!          it returns entrainment/detrainment rates
!***method.
!  --------
!          s. tiedtke (1989), nordeng(1996)
!***externals
!   ---------
!          none
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------
      integer   klon, klev, klevp1
      integer   kk, jl, iklwmin,ikb, ikt, ikh
      real      zrrho, zdprho, zpmid, zentr, zzmzk, ztmzk, arg, zorgde
      real     ptenh(klon,klev),                           &
              pap(klon,klev),         paph(klon,klevp1),   &
              pmfu(klon,klev),        pgeoh(klon,klev),    &
              pentr(klon),            zpbase(klon),        &
              zdmfen(klon),           zdmfde(klon),        &
              zodetr(klon,klev)
      integer  klwmin(klon),           ktype(klon),        &
              kcbot(klon),            kctop0(klon),        &
              khmin(klon)
      logical  ldcum(klon),llo1,llo2
!---------------------------------------------------------
!*    1.       calculate entrainment and detrainment rates
!---------------------------------------------------------
!*    1.1      specify entrainment rates for shallow clouds
!----------------------------------------------------------
!*    1.2      specify entrainment rates for deep clouds
!-------------------------------------------------------
        zpbase(jl) = paph(jl,kcbot(jl))
        zrrho = (rd*ptenh(jl,kk+1))/paph(jl,kk+1)
        zdprho = (paph(jl,kk+1)-paph(jl,kk))*zrg
        zpmid = 0.5*(zpbase(jl)+paph(jl,kctop0(jl)))
        zentr = pentr(jl)*pmfu(jl,kk+1)*zdprho*zrrho
        llo1 = kk.lt.kcbot(jl).and.ldcum(jl)
        if(llo1) then
           zdmfde(jl) = zentr
        else
           zdmfde(jl) = 0.0
        endif
        llo2 = llo1.and.ktype(jl).eq.2.and.((zpbase(jl)-paph(jl,kk)) &
             .lt.zdnoprc.or.paph(jl,kk).gt.zpmid)
        if(llo2) then
            zdmfen(jl) = zentr
        else
            zdmfen(jl) = 0.0
        endif
        iklwmin = max(klwmin(jl),kctop0(jl)+2)
        llo2 = llo1.and.ktype(jl).eq.3.and.(kk.ge.iklwmin.or.pap(jl,kk) &
             .gt.zpmid)
        if (llo2) zdmfen(jl) = zentr
        llo2 = llo1.and.ktype(jl).eq.1
! turbulent entrainment
        if (llo2) zdmfen(jl) = zentr
! organized detrainment, detrainment starts at khmin
        ikb = kcbot(jl)
        zodetr(jl,kk) = 0.
        if (llo2.and.kk.le.khmin(jl).and.kk.ge.kctop0(jl)) then
          ikt = kctop0(jl)
          ikh = khmin(jl)
          if (ikh.gt.ikt) then
            zzmzk = -(pgeoh(jl,ikh)-pgeoh(jl,kk))*zrg
            ztmzk = -(pgeoh(jl,ikh)-pgeoh(jl,ikt))*zrg
            arg = 3.1415*(zzmzk/ztmzk)*0.5
#ifndef AARCH64_X86_CORRECTNESS_FIX
            zorgde = tan(arg)*3.1415*0.5/ztmzk
#else
            zorgde = real(tan(dble(arg))*3.1415*0.5/dble(ztmzk))
#endif
            zdprho = (paph(jl,kk+1)-paph(jl,kk))*(zrg*zrrho)
            zodetr(jl,kk) = min(zorgde,1.e-3)*pmfu(jl,kk+1)*zdprho
          end if
        end if
! 
      return
      end subroutine cuentr_new
!

!**********************************************************
!        function ssum, tlucua, tlucub, tlucuc
!**********************************************************
!
! computes ssum = sum of [x(i)]
!     for n elements of x with skip increment ix for vector x
!
!
!
!

      real function tlucua(tt, jl)
!$acc routine seq
!
!  set up lookup tables for cloud ascent calculations.
!
      implicit none
      INTEGER :: jl
      real zcvm3,zcvm4,tt !,tlucua
!
      if(tt-tmelt.gt.0.) then
         zcvm3=c3les
         zcvm4=c4les
      else
         zcvm3=c3ies
         zcvm4=c4ies
      end if
      tlucua=c2es*exp(zcvm3*(tt-tmelt)*(1./(tt-zcvm4)))
!
      return
      end function tlucua
!
      real function tlucub(tt, jl)
!$acc routine seq
!
!  set up lookup tables for cloud ascent calculations.
!
      implicit none
      INTEGER :: jl
      real z5alvcp,z5alscp,zcvm4,zcvm5,tt !,tlucub
!
      z5alvcp=c5les*alv/cpd
      z5alscp=c5ies*als/cpd
      if(tt-tmelt.gt.0.) then
         zcvm4=c4les
         zcvm5=z5alvcp
      else
         zcvm4=c4ies
         zcvm5=z5alscp
      end if
      tlucub=zcvm5*(1./(tt-zcvm4))**2
!
      return
      end function tlucub
!
      real function tlucuc(tt, jl)
!$acc routine seq
!
!  set up lookup tables for cloud ascent calculations.
!
      implicit none
      INTEGER :: jl
      real zalvdcp,zalsdcp,tt,zldcp !,tlucuc
!
      zalvdcp=alv/cpd
      zalsdcp=als/cpd
      if(tt-tmelt.gt.0.) then
         zldcp=zalvdcp
      else
         zldcp=zalsdcp
      end if
      tlucuc=zldcp
!
      return
      end function tlucuc
!

end module module_cu_tiedtke
