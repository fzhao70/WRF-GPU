!=================================================================================================================
 module cu_ntiedtke_common
 use ccpp_kind_types,only: kind_phys


 implicit none
 save

 real(kind=kind_phys):: alf
 real(kind=kind_phys):: als
 real(kind=kind_phys):: alv
 real(kind=kind_phys):: cpd
 real(kind=kind_phys):: g
 real(kind=kind_phys):: rd
 real(kind=kind_phys):: rv

 real(kind=kind_phys),parameter:: t13   = 1.0/3.0
 real(kind=kind_phys),parameter:: tmelt = 273.16
 real(kind=kind_phys),parameter:: c1es  = 610.78
 real(kind=kind_phys),parameter:: c3les = 17.2693882
 real(kind=kind_phys),parameter:: c3ies = 21.875
 real(kind=kind_phys),parameter:: c4les = 35.86
 real(kind=kind_phys),parameter:: c4ies = 7.66

 real(kind=kind_phys),parameter:: rtwat = tmelt
 real(kind=kind_phys),parameter:: rtber = tmelt-5.
 real(kind=kind_phys),parameter:: rtice = tmelt-23.

 integer,parameter:: momtrans = 2
 real(kind=kind_phys),parameter:: entrdd  = 2.0e-4
 real(kind=kind_phys),parameter:: cmfcmax = 1.0
 real(kind=kind_phys),parameter:: cmfcmin = 1.e-10
 real(kind=kind_phys),parameter:: cmfdeps = 0.30
 real(kind=kind_phys),parameter:: zdnoprc = 2.0e4
 real(kind=kind_phys),parameter:: cprcon  = 1.4e-3
 real(kind=kind_phys),parameter:: pgcoef  = 0.7

 real(kind=kind_phys):: rcpd
 real(kind=kind_phys):: c2es
 real(kind=kind_phys):: c5les
 real(kind=kind_phys):: c5ies
 real(kind=kind_phys):: r5alvcp
 real(kind=kind_phys):: r5alscp
 real(kind=kind_phys):: ralvdcp
 real(kind=kind_phys):: ralsdcp
 real(kind=kind_phys):: ralfdcp
 real(kind=kind_phys):: vtmpc1
 real(kind=kind_phys):: zrg
!$acc declare create( &
!$acc& alf, als, alv, cpd, g, rd, &
!$acc& rv, rcpd, c2es, c5les, c5ies, r5alvcp, &
!$acc& r5alscp, ralvdcp, ralsdcp, ralfdcp, vtmpc1, zrg)

 logical,parameter:: nonequil = .true.
 logical,parameter:: lmfpen   = .true.
 logical,parameter:: lmfmid   = .true.
 logical,parameter:: lmfscv   = .true.
 logical,parameter:: lmfdd    = .true.
 logical,parameter:: lmfdudv  = .true.


!=================================================================================================================
 end module cu_ntiedtke_common
!=================================================================================================================

 module cu_ntiedtke
 use ccpp_kind_types,only: kind_phys
 use cu_ntiedtke_common


 implicit none
 private
      public:: cu_ntiedtke_run, cu_ntiedtke_run_b, cu_ntiedtke_run_c, cu_ntiedtke_run_d, cu_ntiedtke_run_e, &
     & cu_ntiedtke_run_f, cu_ntiedtke_run_lev, cu_ntiedtke_run_f_lev, &
     & cu_ntiedtke_ws_alloc, cu_ntiedtke_const_device, cu_ntiedtke_init, cu_ntiedtke_finalize

      LOGICAL, ALLOCATABLE, SAVE :: ntr_locum(:)
      INTEGER, ALLOCATABLE, SAVE :: ntr_icbot(:)
      INTEGER, ALLOCATABLE, SAVE :: ntr_ictop(:)
      INTEGER, ALLOCATABLE, SAVE :: ntr_ktype(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_phhfl(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pqhfl(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_prsfc(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pssfc(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zrain(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_scale_fac(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_scale_fac2(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pgeo(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pqte(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_ptte(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pum1(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pverv(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pvm1(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pvol(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pvom(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_ztt(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pcte(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zqq(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zlu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zlude(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zmfd(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zmfu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zqp1(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zqsat(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_zqu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_ztp1(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_ztu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntr_pgeoh(:,:)
      LOGICAL, ALLOCATABLE, SAVE :: ntm_llo2(:)
      LOGICAL, ALLOCATABLE, SAVE :: ntm_loddraf(:)
      INTEGER, ALLOCATABLE, SAVE :: ntm_ictop0(:)
      INTEGER, ALLOCATABLE, SAVE :: ntm_idtop(:)
      INTEGER, ALLOCATABLE, SAVE :: ntm_ilwmin(:)
      INTEGER, ALLOCATABLE, SAVE :: ntm_kdpl(:)
      INTEGER, ALLOCATABLE, SAVE :: ntm_ilab(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfs(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zcape(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zcape1(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zcape2(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zheat(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_ztaubl(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_ztauc(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_wup(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_wbase(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfuub(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_upbl(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zdhpbl(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zhcbase(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfub(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfub1(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zsum12(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zsum22(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zrfl(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_pmfdde_rate(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_pmfude_rate(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zdpmel(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfdus(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfuus(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_ztenu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_ztenv(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zuv2(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zqd(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zqenh(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zqsenh(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_ztd(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_ztenh(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zdmfdp(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zdmfup(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfdq(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfds(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmful(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfuq(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zmfus(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zlglac(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zud(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zuu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zvd(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_zvu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_pmflxr(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntm_pmflxs(:,:)
      LOGICAL, ALLOCATABLE, SAVE :: nti_loflag(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nti_zph(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nti_zwmax(:)
      LOGICAL, ALLOCATABLE, SAVE :: ntt_lldcum(:)
      LOGICAL, ALLOCATABLE, SAVE :: ntt_deepflag(:)
      LOGICAL, ALLOCATABLE, SAVE :: ntt_loflag(:)
      LOGICAL, ALLOCATABLE, SAVE :: ntt_resetflag(:)
      INTEGER, ALLOCATABLE, SAVE :: ntt_kcbot(:)
      INTEGER, ALLOCATABLE, SAVE :: ntt_kctop(:)
      INTEGER, ALLOCATABLE, SAVE :: ntt_itoppacel(:)
      INTEGER, ALLOCATABLE, SAVE :: ntt_zcbase(:)
      INTEGER, ALLOCATABLE, SAVE :: ntt_klab(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_coef(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_dz(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_eta(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_zph(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_zqold(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_dh(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_dhen(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_kup(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_vptu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_vten(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_plu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_pqu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_ptu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_abuoy(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntt_zbuo(:,:)
      LOGICAL, ALLOCATABLE, SAVE :: nta_llo1(:)
      LOGICAL, ALLOCATABLE, SAVE :: nta_loflag(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zdpmean(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zoentr(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zdmfde(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zdmfen(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zluold(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zph(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zprecip(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zqold(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_kup(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_pdmfen(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zbuo(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nta_zlrain(:,:)
      LOGICAL, ALLOCATABLE, SAVE :: ntl_llo2(:)
      INTEGER, ALLOCATABLE, SAVE :: ntl_ikhsmin(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntl_zcond(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntl_zhsmin(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntl_zph(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntl_zqenwb(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntl_ztenwb(:,:)
      LOGICAL, ALLOCATABLE, SAVE :: ntd_llo2(:)
      INTEGER, ALLOCATABLE, SAVE :: ntd_itopde(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntd_zbuoy(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntd_zcond(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntd_zdmfde(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntd_zdmfen(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntd_zoentr(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntd_zph(:)
      INTEGER, ALLOCATABLE, SAVE :: ntx_idbas(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntx_rhevap(:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntq_zdp(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntq_zdqdt(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntq_zdtdt(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zdp(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zdudt(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zdvdt(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zmfdu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zmfdv(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zmfuu(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zmfuv(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zuen(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: ntv_zven(:,:)
      REAL(kind=kind_phys), ALLOCATABLE, SAVE :: nte_zentr(:)
!$acc declare create( &
!$acc& ntr_locum, ntr_icbot, ntr_ictop, ntr_ktype, ntr_phhfl, ntr_pqhfl, &
!$acc& ntr_prsfc, ntr_pssfc, ntr_zrain, ntr_scale_fac, ntr_scale_fac2, ntr_pgeo, &
!$acc& ntr_pqte, ntr_ptte, ntr_pum1, ntr_pverv, ntr_pvm1, ntr_pvol, &
!$acc& ntr_pvom, ntr_ztt, ntr_pcte, ntr_zqq, ntr_zlu, ntr_zlude, &
!$acc& ntr_zmfd, ntr_zmfu, ntr_zqp1, ntr_zqsat, ntr_zqu, ntr_ztp1, &
!$acc& ntr_ztu, ntr_pgeoh, ntm_llo2, ntm_loddraf, ntm_ictop0, ntm_idtop, &
!$acc& ntm_ilwmin, ntm_kdpl, ntm_ilab, ntm_zmfs, ntm_zcape, ntm_zcape1, &
!$acc& ntm_zcape2, ntm_zheat, ntm_ztaubl, ntm_ztauc, ntm_wup, ntm_wbase, &
!$acc& ntm_zmfuub, ntm_upbl, ntm_zdhpbl, ntm_zhcbase, ntm_zmfub, ntm_zmfub1, &
!$acc& ntm_zsum12, ntm_zsum22, ntm_zrfl, ntm_pmfdde_rate, ntm_pmfude_rate, ntm_zdpmel, &
!$acc& ntm_zmfdus, ntm_zmfuus, ntm_ztenu, ntm_ztenv, ntm_zuv2, ntm_zqd, &
!$acc& ntm_zqenh, ntm_zqsenh, ntm_ztd, ntm_ztenh, ntm_zdmfdp, ntm_zdmfup, &
!$acc& ntm_zmfdq, ntm_zmfds, ntm_zmful, ntm_zmfuq, ntm_zmfus, ntm_zlglac, &
!$acc& ntm_zud, ntm_zuu, ntm_zvd, ntm_zvu, ntm_pmflxr, ntm_pmflxs, &
!$acc& nti_loflag, nti_zph, nti_zwmax, ntt_lldcum, ntt_deepflag, ntt_loflag, &
!$acc& ntt_resetflag, ntt_kcbot, ntt_kctop, ntt_itoppacel, ntt_zcbase, ntt_klab, &
!$acc& ntt_coef, ntt_dz, ntt_eta, ntt_zph, ntt_zqold, ntt_dh, &
!$acc& ntt_dhen, ntt_kup, ntt_vptu, ntt_vten, ntt_plu, ntt_pqu, &
!$acc& ntt_ptu, ntt_abuoy, ntt_zbuo, nta_llo1, nta_loflag, nta_zdpmean, &
!$acc& nta_zoentr, nta_zdmfde, nta_zdmfen, nta_zluold, nta_zph, nta_zprecip, &
!$acc& nta_zqold, nta_kup, nta_pdmfen, nta_zbuo, nta_zlrain, ntl_llo2, &
!$acc& ntl_ikhsmin, ntl_zcond, ntl_zhsmin, ntl_zph, ntl_zqenwb, ntl_ztenwb, &
!$acc& ntd_llo2, ntd_itopde, ntd_zbuoy, ntd_zcond, ntd_zdmfde, ntd_zdmfen, &
!$acc& ntd_zoentr, ntd_zph, ntx_idbas, ntx_rhevap, ntq_zdp, ntq_zdqdt, &
!$acc& ntq_zdtdt, ntv_zdp, ntv_zdudt, ntv_zdvdt, ntv_zmfdu, ntv_zmfdv, &
!$acc& ntv_zmfuu, ntv_zmfuv, ntv_zuen, ntv_zven, nte_zentr)
      integer,save:: ntk_ws_nslot = 0, ntk_ws_nkm = 0
      logical,save:: ntk_const_on_device = .false.
      real(kind=kind_phys),save:: ntk_last_const(7)


 contains

      subroutine cu_ntiedtke_ws_alloc(nslot, nkm)
      implicit none
      integer,intent(in):: nslot, nkm
      if (ntk_ws_nslot > 0 .and. nslot == ntk_ws_nslot .and. nkm == ntk_ws_nkm) return
      if (allocated(ntr_locum)) deallocate(ntr_locum)
      if (allocated(ntr_icbot)) deallocate(ntr_icbot)
      if (allocated(ntr_ictop)) deallocate(ntr_ictop)
      if (allocated(ntr_ktype)) deallocate(ntr_ktype)
      if (allocated(ntr_phhfl)) deallocate(ntr_phhfl)
      if (allocated(ntr_pqhfl)) deallocate(ntr_pqhfl)
      if (allocated(ntr_prsfc)) deallocate(ntr_prsfc)
      if (allocated(ntr_pssfc)) deallocate(ntr_pssfc)
      if (allocated(ntr_zrain)) deallocate(ntr_zrain)
      if (allocated(ntr_scale_fac)) deallocate(ntr_scale_fac)
      if (allocated(ntr_scale_fac2)) deallocate(ntr_scale_fac2)
      if (allocated(ntr_pgeo)) deallocate(ntr_pgeo)
      if (allocated(ntr_pqte)) deallocate(ntr_pqte)
      if (allocated(ntr_ptte)) deallocate(ntr_ptte)
      if (allocated(ntr_pum1)) deallocate(ntr_pum1)
      if (allocated(ntr_pverv)) deallocate(ntr_pverv)
      if (allocated(ntr_pvm1)) deallocate(ntr_pvm1)
      if (allocated(ntr_pvol)) deallocate(ntr_pvol)
      if (allocated(ntr_pvom)) deallocate(ntr_pvom)
      if (allocated(ntr_ztt)) deallocate(ntr_ztt)
      if (allocated(ntr_pcte)) deallocate(ntr_pcte)
      if (allocated(ntr_zqq)) deallocate(ntr_zqq)
      if (allocated(ntr_zlu)) deallocate(ntr_zlu)
      if (allocated(ntr_zlude)) deallocate(ntr_zlude)
      if (allocated(ntr_zmfd)) deallocate(ntr_zmfd)
      if (allocated(ntr_zmfu)) deallocate(ntr_zmfu)
      if (allocated(ntr_zqp1)) deallocate(ntr_zqp1)
      if (allocated(ntr_zqsat)) deallocate(ntr_zqsat)
      if (allocated(ntr_zqu)) deallocate(ntr_zqu)
      if (allocated(ntr_ztp1)) deallocate(ntr_ztp1)
      if (allocated(ntr_ztu)) deallocate(ntr_ztu)
      if (allocated(ntr_pgeoh)) deallocate(ntr_pgeoh)
      if (allocated(ntm_llo2)) deallocate(ntm_llo2)
      if (allocated(ntm_loddraf)) deallocate(ntm_loddraf)
      if (allocated(ntm_ictop0)) deallocate(ntm_ictop0)
      if (allocated(ntm_idtop)) deallocate(ntm_idtop)
      if (allocated(ntm_ilwmin)) deallocate(ntm_ilwmin)
      if (allocated(ntm_kdpl)) deallocate(ntm_kdpl)
      if (allocated(ntm_ilab)) deallocate(ntm_ilab)
      if (allocated(ntm_zmfs)) deallocate(ntm_zmfs)
      if (allocated(ntm_zcape)) deallocate(ntm_zcape)
      if (allocated(ntm_zcape1)) deallocate(ntm_zcape1)
      if (allocated(ntm_zcape2)) deallocate(ntm_zcape2)
      if (allocated(ntm_zheat)) deallocate(ntm_zheat)
      if (allocated(ntm_ztaubl)) deallocate(ntm_ztaubl)
      if (allocated(ntm_ztauc)) deallocate(ntm_ztauc)
      if (allocated(ntm_wup)) deallocate(ntm_wup)
      if (allocated(ntm_wbase)) deallocate(ntm_wbase)
      if (allocated(ntm_zmfuub)) deallocate(ntm_zmfuub)
      if (allocated(ntm_upbl)) deallocate(ntm_upbl)
      if (allocated(ntm_zdhpbl)) deallocate(ntm_zdhpbl)
      if (allocated(ntm_zhcbase)) deallocate(ntm_zhcbase)
      if (allocated(ntm_zmfub)) deallocate(ntm_zmfub)
      if (allocated(ntm_zmfub1)) deallocate(ntm_zmfub1)
      if (allocated(ntm_zsum12)) deallocate(ntm_zsum12)
      if (allocated(ntm_zsum22)) deallocate(ntm_zsum22)
      if (allocated(ntm_zrfl)) deallocate(ntm_zrfl)
      if (allocated(ntm_pmfdde_rate)) deallocate(ntm_pmfdde_rate)
      if (allocated(ntm_pmfude_rate)) deallocate(ntm_pmfude_rate)
      if (allocated(ntm_zdpmel)) deallocate(ntm_zdpmel)
      if (allocated(ntm_zmfdus)) deallocate(ntm_zmfdus)
      if (allocated(ntm_zmfuus)) deallocate(ntm_zmfuus)
      if (allocated(ntm_ztenu)) deallocate(ntm_ztenu)
      if (allocated(ntm_ztenv)) deallocate(ntm_ztenv)
      if (allocated(ntm_zuv2)) deallocate(ntm_zuv2)
      if (allocated(ntm_zqd)) deallocate(ntm_zqd)
      if (allocated(ntm_zqenh)) deallocate(ntm_zqenh)
      if (allocated(ntm_zqsenh)) deallocate(ntm_zqsenh)
      if (allocated(ntm_ztd)) deallocate(ntm_ztd)
      if (allocated(ntm_ztenh)) deallocate(ntm_ztenh)
      if (allocated(ntm_zdmfdp)) deallocate(ntm_zdmfdp)
      if (allocated(ntm_zdmfup)) deallocate(ntm_zdmfup)
      if (allocated(ntm_zmfdq)) deallocate(ntm_zmfdq)
      if (allocated(ntm_zmfds)) deallocate(ntm_zmfds)
      if (allocated(ntm_zmful)) deallocate(ntm_zmful)
      if (allocated(ntm_zmfuq)) deallocate(ntm_zmfuq)
      if (allocated(ntm_zmfus)) deallocate(ntm_zmfus)
      if (allocated(ntm_zlglac)) deallocate(ntm_zlglac)
      if (allocated(ntm_zud)) deallocate(ntm_zud)
      if (allocated(ntm_zuu)) deallocate(ntm_zuu)
      if (allocated(ntm_zvd)) deallocate(ntm_zvd)
      if (allocated(ntm_zvu)) deallocate(ntm_zvu)
      if (allocated(ntm_pmflxr)) deallocate(ntm_pmflxr)
      if (allocated(ntm_pmflxs)) deallocate(ntm_pmflxs)
      if (allocated(nti_loflag)) deallocate(nti_loflag)
      if (allocated(nti_zph)) deallocate(nti_zph)
      if (allocated(nti_zwmax)) deallocate(nti_zwmax)
      if (allocated(ntt_lldcum)) deallocate(ntt_lldcum)
      if (allocated(ntt_deepflag)) deallocate(ntt_deepflag)
      if (allocated(ntt_loflag)) deallocate(ntt_loflag)
      if (allocated(ntt_resetflag)) deallocate(ntt_resetflag)
      if (allocated(ntt_kcbot)) deallocate(ntt_kcbot)
      if (allocated(ntt_kctop)) deallocate(ntt_kctop)
      if (allocated(ntt_itoppacel)) deallocate(ntt_itoppacel)
      if (allocated(ntt_zcbase)) deallocate(ntt_zcbase)
      if (allocated(ntt_klab)) deallocate(ntt_klab)
      if (allocated(ntt_coef)) deallocate(ntt_coef)
      if (allocated(ntt_dz)) deallocate(ntt_dz)
      if (allocated(ntt_eta)) deallocate(ntt_eta)
      if (allocated(ntt_zph)) deallocate(ntt_zph)
      if (allocated(ntt_zqold)) deallocate(ntt_zqold)
      if (allocated(ntt_dh)) deallocate(ntt_dh)
      if (allocated(ntt_dhen)) deallocate(ntt_dhen)
      if (allocated(ntt_kup)) deallocate(ntt_kup)
      if (allocated(ntt_vptu)) deallocate(ntt_vptu)
      if (allocated(ntt_vten)) deallocate(ntt_vten)
      if (allocated(ntt_plu)) deallocate(ntt_plu)
      if (allocated(ntt_pqu)) deallocate(ntt_pqu)
      if (allocated(ntt_ptu)) deallocate(ntt_ptu)
      if (allocated(ntt_abuoy)) deallocate(ntt_abuoy)
      if (allocated(ntt_zbuo)) deallocate(ntt_zbuo)
      if (allocated(nta_llo1)) deallocate(nta_llo1)
      if (allocated(nta_loflag)) deallocate(nta_loflag)
      if (allocated(nta_zdpmean)) deallocate(nta_zdpmean)
      if (allocated(nta_zoentr)) deallocate(nta_zoentr)
      if (allocated(nta_zdmfde)) deallocate(nta_zdmfde)
      if (allocated(nta_zdmfen)) deallocate(nta_zdmfen)
      if (allocated(nta_zluold)) deallocate(nta_zluold)
      if (allocated(nta_zph)) deallocate(nta_zph)
      if (allocated(nta_zprecip)) deallocate(nta_zprecip)
      if (allocated(nta_zqold)) deallocate(nta_zqold)
      if (allocated(nta_kup)) deallocate(nta_kup)
      if (allocated(nta_pdmfen)) deallocate(nta_pdmfen)
      if (allocated(nta_zbuo)) deallocate(nta_zbuo)
      if (allocated(nta_zlrain)) deallocate(nta_zlrain)
      if (allocated(ntl_llo2)) deallocate(ntl_llo2)
      if (allocated(ntl_ikhsmin)) deallocate(ntl_ikhsmin)
      if (allocated(ntl_zcond)) deallocate(ntl_zcond)
      if (allocated(ntl_zhsmin)) deallocate(ntl_zhsmin)
      if (allocated(ntl_zph)) deallocate(ntl_zph)
      if (allocated(ntl_zqenwb)) deallocate(ntl_zqenwb)
      if (allocated(ntl_ztenwb)) deallocate(ntl_ztenwb)
      if (allocated(ntd_llo2)) deallocate(ntd_llo2)
      if (allocated(ntd_itopde)) deallocate(ntd_itopde)
      if (allocated(ntd_zbuoy)) deallocate(ntd_zbuoy)
      if (allocated(ntd_zcond)) deallocate(ntd_zcond)
      if (allocated(ntd_zdmfde)) deallocate(ntd_zdmfde)
      if (allocated(ntd_zdmfen)) deallocate(ntd_zdmfen)
      if (allocated(ntd_zoentr)) deallocate(ntd_zoentr)
      if (allocated(ntd_zph)) deallocate(ntd_zph)
      if (allocated(ntx_idbas)) deallocate(ntx_idbas)
      if (allocated(ntx_rhevap)) deallocate(ntx_rhevap)
      if (allocated(ntq_zdp)) deallocate(ntq_zdp)
      if (allocated(ntq_zdqdt)) deallocate(ntq_zdqdt)
      if (allocated(ntq_zdtdt)) deallocate(ntq_zdtdt)
      if (allocated(ntv_zdp)) deallocate(ntv_zdp)
      if (allocated(ntv_zdudt)) deallocate(ntv_zdudt)
      if (allocated(ntv_zdvdt)) deallocate(ntv_zdvdt)
      if (allocated(ntv_zmfdu)) deallocate(ntv_zmfdu)
      if (allocated(ntv_zmfdv)) deallocate(ntv_zmfdv)
      if (allocated(ntv_zmfuu)) deallocate(ntv_zmfuu)
      if (allocated(ntv_zmfuv)) deallocate(ntv_zmfuv)
      if (allocated(ntv_zuen)) deallocate(ntv_zuen)
      if (allocated(ntv_zven)) deallocate(ntv_zven)
      if (allocated(nte_zentr)) deallocate(nte_zentr)
      allocate(ntr_locum(nslot))
      allocate(ntr_icbot(nslot))
      allocate(ntr_ictop(nslot))
      allocate(ntr_ktype(nslot))
      allocate(ntr_phhfl(nslot))
      allocate(ntr_pqhfl(nslot))
      allocate(ntr_prsfc(nslot))
      allocate(ntr_pssfc(nslot))
      allocate(ntr_zrain(nslot))
      allocate(ntr_scale_fac(nslot))
      allocate(ntr_scale_fac2(nslot))
      allocate(ntr_pgeo(nslot,nkm))
      allocate(ntr_pqte(nslot,nkm))
      allocate(ntr_ptte(nslot,nkm))
      allocate(ntr_pum1(nslot,nkm))
      allocate(ntr_pverv(nslot,nkm))
      allocate(ntr_pvm1(nslot,nkm))
      allocate(ntr_pvol(nslot,nkm))
      allocate(ntr_pvom(nslot,nkm))
      allocate(ntr_ztt(nslot,nkm))
      allocate(ntr_pcte(nslot,nkm))
      allocate(ntr_zqq(nslot,nkm))
      allocate(ntr_zlu(nslot,nkm))
      allocate(ntr_zlude(nslot,nkm))
      allocate(ntr_zmfd(nslot,nkm))
      allocate(ntr_zmfu(nslot,nkm))
      allocate(ntr_zqp1(nslot,nkm))
      allocate(ntr_zqsat(nslot,nkm))
      allocate(ntr_zqu(nslot,nkm))
      allocate(ntr_ztp1(nslot,nkm))
      allocate(ntr_ztu(nslot,nkm))
      allocate(ntr_pgeoh(nslot,nkm+1))
      allocate(ntm_llo2(nslot))
      allocate(ntm_loddraf(nslot))
      allocate(ntm_ictop0(nslot))
      allocate(ntm_idtop(nslot))
      allocate(ntm_ilwmin(nslot))
      allocate(ntm_kdpl(nslot))
      allocate(ntm_ilab(nslot,nkm))
      allocate(ntm_zmfs(nslot))
      allocate(ntm_zcape(nslot))
      allocate(ntm_zcape1(nslot))
      allocate(ntm_zcape2(nslot))
      allocate(ntm_zheat(nslot))
      allocate(ntm_ztaubl(nslot))
      allocate(ntm_ztauc(nslot))
      allocate(ntm_wup(nslot))
      allocate(ntm_wbase(nslot))
      allocate(ntm_zmfuub(nslot))
      allocate(ntm_upbl(nslot))
      allocate(ntm_zdhpbl(nslot))
      allocate(ntm_zhcbase(nslot))
      allocate(ntm_zmfub(nslot))
      allocate(ntm_zmfub1(nslot))
      allocate(ntm_zsum12(nslot))
      allocate(ntm_zsum22(nslot))
      allocate(ntm_zrfl(nslot))
      allocate(ntm_pmfdde_rate(nslot,nkm))
      allocate(ntm_pmfude_rate(nslot,nkm))
      allocate(ntm_zdpmel(nslot,nkm))
      allocate(ntm_zmfdus(nslot,nkm))
      allocate(ntm_zmfuus(nslot,nkm))
      allocate(ntm_ztenu(nslot,nkm))
      allocate(ntm_ztenv(nslot,nkm))
      allocate(ntm_zuv2(nslot,nkm))
      allocate(ntm_zqd(nslot,nkm))
      allocate(ntm_zqenh(nslot,nkm))
      allocate(ntm_zqsenh(nslot,nkm))
      allocate(ntm_ztd(nslot,nkm))
      allocate(ntm_ztenh(nslot,nkm))
      allocate(ntm_zdmfdp(nslot,nkm))
      allocate(ntm_zdmfup(nslot,nkm))
      allocate(ntm_zmfdq(nslot,nkm))
      allocate(ntm_zmfds(nslot,nkm))
      allocate(ntm_zmful(nslot,nkm))
      allocate(ntm_zmfuq(nslot,nkm))
      allocate(ntm_zmfus(nslot,nkm))
      allocate(ntm_zlglac(nslot,nkm))
      allocate(ntm_zud(nslot,nkm))
      allocate(ntm_zuu(nslot,nkm))
      allocate(ntm_zvd(nslot,nkm))
      allocate(ntm_zvu(nslot,nkm))
      allocate(ntm_pmflxr(nslot,nkm+1))
      allocate(ntm_pmflxs(nslot,nkm+1))
      allocate(nti_loflag(nslot))
      allocate(nti_zph(nslot))
      allocate(nti_zwmax(nslot))
      allocate(ntt_lldcum(nslot))
      allocate(ntt_deepflag(nslot))
      allocate(ntt_loflag(nslot))
      allocate(ntt_resetflag(nslot))
      allocate(ntt_kcbot(nslot))
      allocate(ntt_kctop(nslot))
      allocate(ntt_itoppacel(nslot))
      allocate(ntt_zcbase(nslot))
      allocate(ntt_klab(nslot,nkm))
      allocate(ntt_coef(nslot))
      allocate(ntt_dz(nslot))
      allocate(ntt_eta(nslot))
      allocate(ntt_zph(nslot))
      allocate(ntt_zqold(nslot))
      allocate(ntt_dh(nslot,nkm))
      allocate(ntt_dhen(nslot,nkm))
      allocate(ntt_kup(nslot,nkm))
      allocate(ntt_vptu(nslot,nkm))
      allocate(ntt_vten(nslot,nkm))
      allocate(ntt_plu(nslot,nkm))
      allocate(ntt_pqu(nslot,nkm))
      allocate(ntt_ptu(nslot,nkm))
      allocate(ntt_abuoy(nslot,nkm))
      allocate(ntt_zbuo(nslot,nkm))
      allocate(nta_llo1(nslot))
      allocate(nta_loflag(nslot))
      allocate(nta_zdpmean(nslot))
      allocate(nta_zoentr(nslot))
      allocate(nta_zdmfde(nslot))
      allocate(nta_zdmfen(nslot))
      allocate(nta_zluold(nslot))
      allocate(nta_zph(nslot))
      allocate(nta_zprecip(nslot))
      allocate(nta_zqold(nslot))
      allocate(nta_kup(nslot,nkm))
      allocate(nta_pdmfen(nslot,nkm))
      allocate(nta_zbuo(nslot,nkm))
      allocate(nta_zlrain(nslot,nkm))
      allocate(ntl_llo2(nslot))
      allocate(ntl_ikhsmin(nslot))
      allocate(ntl_zcond(nslot))
      allocate(ntl_zhsmin(nslot))
      allocate(ntl_zph(nslot))
      allocate(ntl_zqenwb(nslot,nkm))
      allocate(ntl_ztenwb(nslot,nkm))
      allocate(ntd_llo2(nslot))
      allocate(ntd_itopde(nslot))
      allocate(ntd_zbuoy(nslot))
      allocate(ntd_zcond(nslot))
      allocate(ntd_zdmfde(nslot))
      allocate(ntd_zdmfen(nslot))
      allocate(ntd_zoentr(nslot))
      allocate(ntd_zph(nslot))
      allocate(ntx_idbas(nslot))
      allocate(ntx_rhevap(nslot))
      allocate(ntq_zdp(nslot,nkm))
      allocate(ntq_zdqdt(nslot,nkm))
      allocate(ntq_zdtdt(nslot,nkm))
      allocate(ntv_zdp(nslot,nkm))
      allocate(ntv_zdudt(nslot,nkm))
      allocate(ntv_zdvdt(nslot,nkm))
      allocate(ntv_zmfdu(nslot,nkm))
      allocate(ntv_zmfdv(nslot,nkm))
      allocate(ntv_zmfuu(nslot,nkm))
      allocate(ntv_zmfuv(nslot,nkm))
      allocate(ntv_zuen(nslot,nkm))
      allocate(ntv_zven(nslot,nkm))
      allocate(nte_zentr(nslot))
      ntk_ws_nslot = nslot
      ntk_ws_nkm = nkm
      end subroutine cu_ntiedtke_ws_alloc

      subroutine cu_ntiedtke_const_device(con_cp,con_rd,con_rv,con_xlv,con_xls,con_xlf,con_grav)
      real(kind=kind_phys),intent(in):: con_cp,con_rd,con_rv,con_xlv,con_xls,con_xlf,con_grav
      if (.not. ntk_const_on_device .or. &
          con_cp /= ntk_last_const(1) .or. &
          con_rd /= ntk_last_const(2) .or. &
          con_rv /= ntk_last_const(3) .or. &
          con_xlv /= ntk_last_const(4) .or. &
          con_xls /= ntk_last_const(5) .or. &
          con_xlf /= ntk_last_const(6) .or. &
          con_grav /= ntk_last_const(7)) then
!$acc update device( &
!$acc& alf, als, alv, cpd, g, rd, &
!$acc& rv, rcpd, c2es, c5les, c5ies, r5alvcp, &
!$acc& r5alscp, ralvdcp, ralsdcp, ralfdcp, vtmpc1, zrg)
        ntk_last_const(1) = con_cp
        ntk_last_const(2) = con_rd
        ntk_last_const(3) = con_rv
        ntk_last_const(4) = con_xlv
        ntk_last_const(5) = con_xls
        ntk_last_const(6) = con_xlf
        ntk_last_const(7) = con_grav
        ntk_const_on_device = .true.
      endif
      end subroutine cu_ntiedtke_const_device


!=================================================================================================================
!>\section arg_table_cu_ntiedtke_init
!!\html\include cu_ntiedtke_init.html
!!
 subroutine cu_ntiedtke_init(con_cp,con_rd,con_rv,con_xlv,con_xls,con_xlf,con_grav,errmsg,errflg)
!=================================================================================================================

!input arguments:
 real(kind=kind_phys),intent(in):: &
    con_cp,  &
    con_rd,  &
    con_rv,  &
    con_xlv, &
    con_xls, &
    con_xlf, &
    con_grav

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!-----------------------------------------------------------------------------------------------------------------

 alf = con_xlf
 als = con_xls
 alv = con_xlv
 cpd = con_cp
 g   = con_grav
 rd  = con_rd
 rv  = con_rv

 rcpd    = 1.0/con_cp
 c2es    = c1es*con_rd/con_rv
 c5les   = c3les*(tmelt-c4les)
 c5ies   = c3ies*(tmelt-c4ies)
 r5alvcp = c5les*con_xlv*rcpd
 r5alscp = c5ies*con_xls*rcpd
 ralvdcp = con_xlv*rcpd
 ralsdcp = con_xls*rcpd
 ralfdcp = con_xlf*rcpd
 vtmpc1  = con_rv/con_rd-1.0
 zrg     = 1.0/con_grav

 errmsg = 'cu_ntiedtke_init OK'
 errflg = 0

 end subroutine cu_ntiedtke_init

!=================================================================================================================
!>\section arg_table_cu_ntiedtke_finalize
!!\html\include cu_ntiedtke_finalize.html
!!
 subroutine cu_ntiedtke_finalize(errmsg,errflg)
!=================================================================================================================

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!-----------------------------------------------------------------------------------------------------------------

 errmsg = 'cu_ntiedtke_finalize OK'
 errflg = 0

 end subroutine cu_ntiedtke_finalize

!=================================================================================================================
!>\section arg_table_cu_ntiedtke_run
!!\html\include cu_ntiedtke_run.html
!!
!     level 1 subroutine 'cu_ntiedkte_run'
      subroutine cu_ntiedtke_run(pu, pv, pt, pqv, pqc, pqi, pqvf, ptf, poz, pzz, pomg, pap, paph, evap, hfx, zprecc, lndj, &
     & lq, km, km1, dt, dx, j)
!$acc routine seq
!=================================================================================================================
!     this is the interface between the model and the mass flux convection module
!     m.tiedtke      e.c.m.w.f.      1989
!     j.morcrette                    1992
!--------------------------------------------
!     modifications
!     C. zhang & Yuqing Wang         2011-2017
!
!     modified from IPRC IRAM - yuqing wang, university of hawaii (ICTP REGCM4.4).
!
!     The current version is stable.  There are many updates to the old Tiedtke scheme (cu_physics=6)
!     update notes:
!     the new Tiedtke scheme is similar to the Tiedtke scheme used in REGCM4 and ECMWF cy40r1.
!     the major differences to the old Tiedtke (cu_physics=6) scheme are,
!        (a) New trigger functions for deep and shallow convections (Jakob and Siebesma 2003;
!            Bechtold et al. 2004, 2008, 2014).
!        (b) Non-equilibrium situations are considered in the closure for deep convection
!            (Bechtold et al. 2014).
!        (c) New convection time scale for the deep convection closure (Bechtold et al. 2008).
!        (d) New entrainment and detrainment rates for all convection types (Bechtold et al. 2008).
!        (e) New formula for the conversion from cloud water/ice to rain/snow (Sundqvist 1978).
!        (f) Different way to include cloud scale pressure gradients (Gregory et al. 1997;
!            Wu and Yanai 1994)
!
!     other reference: tiedtke (1989, mwr, 117, 1779-1800)
!                      IFS documentation - cy33r1, cy37r2, cy38r1, cy40r1
!
!     Note for climate simulation of Tropical Cyclones
!     This version of Tiedtke scheme was tested with YSU PBL scheme, RRTMG radation
!     schemes, and WSM6 microphysics schemes, at horizontal resolution around 20 km
!     Set: momtrans = 2.
!     pgcoef   = 0.7 to 1.0 is good depends on the basin
!     nonequil = .false.

!     Note for the diurnal simulation of precipitaton
!     When nonequil = .true., the CAPE is relaxed toward to a value from PBL
!     It can improve the diurnal precipitation over land.

!--- input arguments:
      integer,intent(in):: lq,km,km1
      integer,intent(in),dimension(lq) :: lndj

      real(kind=kind_phys),intent(in):: dt
      real(kind=kind_phys),intent(in),dimension(lq) :: dx
      real(kind=kind_phys),intent(in),dimension(lq) :: evap, hfx
      real(kind=kind_phys),intent(in),dimension(lq,km) :: pqvf, ptf
      real(kind=kind_phys),intent(in),dimension(lq,km) :: poz, pomg, pap
      real(kind=kind_phys),intent(in),dimension(lq,km1) :: pzz, paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(lq) :: zprecc
      real(kind=kind_phys),intent(inout),dimension(lq,km) :: pu, pv, pt, pqv, pqc, pqi

!--- output arguments:

!--- local variables and arrays:
      integer :: i, k

      real(kind=kind_phys):: ztmst,fliq,fice,ztc,zalf,tt
      real(kind=kind_phys):: ztpp1,zew,zqs,zcor
      real(kind=kind_phys):: dxref


      integer,intent(in):: j

!-----------------------------------------------------------------------------------------------------------------
!
      ztmst=dt
!
!  set scale-dependency factor when dx is < 15 km
!
      dxref = 15000.
      if (dx(j).lt.dxref) then
          ntr_scale_fac(j) = (1.06133+log(dxref/dx(j)))**3
          ntr_scale_fac2(j) = ntr_scale_fac(j)**0.5
      else
          ntr_scale_fac(j) = 1.+1.33e-5*dx(j)
          ntr_scale_fac2(j) = 1.
      end if
!
!  masv flux diagnostics.
!
        ntr_zrain(j)=0.0
        ntr_locum(j)=.false.
        ntr_prsfc(j)=0.0
        ntr_pssfc(j)=0.0
        ntr_pqhfl(j)=evap(j)
        ntr_phhfl(j)=hfx(j)
        ntr_pgeoh(j,km1)=g*pzz(j,km1)
!
!     convert model variables for mflux scheme
!
! NTK_opt C9: the level loop is cu_ntiedtke_run_lev, called per (column, level) by its own kernel
      return
      end subroutine cu_ntiedtke_run

      subroutine cu_ntiedtke_run_lev(pu, pv, pt, pqv, pqc, pqi, pqvf, ptf, poz, pzz, pomg, pap, paph, evap, hfx, zprecc, lndj, &
     & lq, km, km1, dt, dx, j, k)
!$acc routine seq
!=================================================================================================================
!     this is the interface between the model and the mass flux convection module
!     m.tiedtke      e.c.m.w.f.      1989
!     j.morcrette                    1992
!--------------------------------------------
!     modifications
!     C. zhang & Yuqing Wang         2011-2017
!
!     modified from IPRC IRAM - yuqing wang, university of hawaii (ICTP REGCM4.4).
!
!     The current version is stable.  There are many updates to the old Tiedtke scheme (cu_physics=6)
!     update notes:
!     the new Tiedtke scheme is similar to the Tiedtke scheme used in REGCM4 and ECMWF cy40r1.
!     the major differences to the old Tiedtke (cu_physics=6) scheme are,
!        (a) New trigger functions for deep and shallow convections (Jakob and Siebesma 2003;
!            Bechtold et al. 2004, 2008, 2014).
!        (b) Non-equilibrium situations are considered in the closure for deep convection
!            (Bechtold et al. 2014).
!        (c) New convection time scale for the deep convection closure (Bechtold et al. 2008).
!        (d) New entrainment and detrainment rates for all convection types (Bechtold et al. 2008).
!        (e) New formula for the conversion from cloud water/ice to rain/snow (Sundqvist 1978).
!        (f) Different way to include cloud scale pressure gradients (Gregory et al. 1997;
!            Wu and Yanai 1994)
!
!     other reference: tiedtke (1989, mwr, 117, 1779-1800)
!                      IFS documentation - cy33r1, cy37r2, cy38r1, cy40r1
!
!     Note for climate simulation of Tropical Cyclones
!     This version of Tiedtke scheme was tested with YSU PBL scheme, RRTMG radation
!     schemes, and WSM6 microphysics schemes, at horizontal resolution around 20 km
!     Set: momtrans = 2.
!     pgcoef   = 0.7 to 1.0 is good depends on the basin
!     nonequil = .false.

!     Note for the diurnal simulation of precipitaton
!     When nonequil = .true., the CAPE is relaxed toward to a value from PBL
!     It can improve the diurnal precipitation over land.

!--- input arguments:
      integer,intent(in):: lq,km,km1
      integer,intent(in),dimension(lq) :: lndj

      real(kind=kind_phys),intent(in):: dt
      real(kind=kind_phys),intent(in),dimension(lq) :: dx
      real(kind=kind_phys),intent(in),dimension(lq) :: evap, hfx
      real(kind=kind_phys),intent(in),dimension(lq,km) :: pqvf, ptf
      real(kind=kind_phys),intent(in),dimension(lq,km) :: poz, pomg, pap
      real(kind=kind_phys),intent(in),dimension(lq,km1) :: pzz, paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(lq) :: zprecc
      real(kind=kind_phys),intent(inout),dimension(lq,km) :: pu, pv, pt, pqv, pqc, pqi

!--- output arguments:

!--- local variables and arrays:
      integer :: i

      real(kind=kind_phys):: ztmst,fliq,fice,ztc,zalf,tt
      real(kind=kind_phys):: ztpp1,zew,zqs,zcor
      real(kind=kind_phys):: dxref


      integer,intent(in):: j
      integer,intent(in):: k

!-----------------------------------------------------------------------------------------------------------------
!
! NTK_opt C9: body of the level loop of cu_ntiedtke_run (part a), unchanged
          ntr_pcte(j,k)=0.0
          ntr_pvom(j,k)=0.0
          ntr_pvol(j,k)=0.0
          ntr_ztp1(j,k)=pt(j,k)
          ntr_zqp1(j,k)=pqv(j,k)/(1.0+pqv(j,k))
          ntr_pum1(j,k)=pu(j,k)
          ntr_pvm1(j,k)=pv(j,k)
          ntr_pverv(j,k)=pomg(j,k)
          ntr_pgeo(j,k)=g*poz(j,k)
          ntr_pgeoh(j,k)=g*pzz(j,k)
          tt=ntr_ztp1(j,k)
          zew  = foeewm(tt)
          zqs  = zew/pap(j,k)
          zqs  = min(0.5,zqs)
          zcor = 1./(1.-vtmpc1*zqs)
          ntr_zqsat(j,k)=zqs*zcor
          ntr_pqte(j,k)=pqvf(j,k)
          ntr_zqq(j,k) =ntr_pqte(j,k)
          ntr_ptte(j,k)=ptf(j,k)
          ntr_ztt(j,k) =ntr_ptte(j,k)
      return
      end subroutine cu_ntiedtke_run_lev

      subroutine cu_ntiedtke_run_b(pu, pv, pt, pqv, pqc, pqi, pqvf, ptf, poz, pzz, pomg, pap, paph, evap, hfx, zprecc, lndj, &
     & lq, km, km1, dt, dx, j)
!$acc routine seq
!--- input arguments:
      integer,intent(in):: lq,km,km1
      integer,intent(in),dimension(lq) :: lndj

      real(kind=kind_phys),intent(in):: dt
      real(kind=kind_phys),intent(in),dimension(lq) :: dx
      real(kind=kind_phys),intent(in),dimension(lq) :: evap, hfx
      real(kind=kind_phys),intent(in),dimension(lq,km) :: pqvf, ptf
      real(kind=kind_phys),intent(in),dimension(lq,km) :: poz, pomg, pap
      real(kind=kind_phys),intent(in),dimension(lq,km1) :: pzz, paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(lq) :: zprecc
      real(kind=kind_phys),intent(inout),dimension(lq,km) :: pu, pv, pt, pqv, pqc, pqi

!--- output arguments:

!--- local variables and arrays:
      integer :: i, k

      real(kind=kind_phys):: ztmst,fliq,fice,ztc,zalf,tt
      real(kind=kind_phys):: ztpp1,zew,zqs,zcor
      real(kind=kind_phys):: dxref


      integer,intent(in):: j

!-----------------------------------------------------------------------------------------------------------------
!
      ztmst=dt
!
!-----------------------------------------------------------------------
!*    2.     call 'cumastrn'(master-routine for cumulus parameterization)
!
      call cumastrn(lq,       km,       km1,      km-1,    ntr_ztp1, ntr_zqp1,     ntr_pum1,     ntr_pvm1,     ntr_pverv, &
     & ntr_zqsat, ntr_pqhfl, &
      & ztmst,    pap,      paph,    ntr_pgeo, ntr_ptte,     ntr_pqte,     ntr_pvom,     ntr_pvol,    ntr_prsfc, ntr_pssfc, &
     & ntr_locum, ntr_ktype,    ntr_icbot, &
      & ntr_ictop,    ntr_ztu,     ntr_zqu, ntr_zlu,      ntr_zlude,    ntr_zmfu,     ntr_zmfd,    ntr_zrain, ntr_pcte, &
     & ntr_phhfl,    lndj,     ntr_pgeoh,   dx, &
     & ntr_scale_fac, ntr_scale_fac2, j)
!
      return
      end subroutine cu_ntiedtke_run_b

      subroutine cu_ntiedtke_run_c(pu, pv, pt, pqv, pqc, pqi, pqvf, ptf, poz, pzz, pomg, pap, paph, evap, hfx, zprecc, lndj, &
     & lq, km, km1, dt, dx, j)
!$acc routine seq
!--- input arguments:
      integer,intent(in):: lq,km,km1
      integer,intent(in),dimension(lq) :: lndj

      real(kind=kind_phys),intent(in):: dt
      real(kind=kind_phys),intent(in),dimension(lq) :: dx
      real(kind=kind_phys),intent(in),dimension(lq) :: evap, hfx
      real(kind=kind_phys),intent(in),dimension(lq,km) :: pqvf, ptf
      real(kind=kind_phys),intent(in),dimension(lq,km) :: poz, pomg, pap
      real(kind=kind_phys),intent(in),dimension(lq,km1) :: pzz, paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(lq) :: zprecc
      real(kind=kind_phys),intent(inout),dimension(lq,km) :: pu, pv, pt, pqv, pqc, pqi

!--- output arguments:

!--- local variables and arrays:
      integer :: i, k

      real(kind=kind_phys):: ztmst,fliq,fice,ztc,zalf,tt
      real(kind=kind_phys):: ztpp1,zew,zqs,zcor
      real(kind=kind_phys):: dxref


      integer,intent(in):: j

!-----------------------------------------------------------------------------------------------------------------
!
      ztmst=dt
!
!-----------------------------------------------------------------------
!*    2.     call 'cumastrn'(master-routine for cumulus parameterization)
!
      call cumastrn_b(lq,       km,       km1,      km-1,    ntr_ztp1, ntr_zqp1,     ntr_pum1,     ntr_pvm1,     ntr_pverv, &
     & ntr_zqsat, ntr_pqhfl, &
      & ztmst,    pap,      paph,    ntr_pgeo, ntr_ptte,     ntr_pqte,     ntr_pvom,     ntr_pvol,    ntr_prsfc, ntr_pssfc, &
     & ntr_locum, ntr_ktype,    ntr_icbot, &
      & ntr_ictop,    ntr_ztu,     ntr_zqu, ntr_zlu,      ntr_zlude,    ntr_zmfu,     ntr_zmfd,    ntr_zrain, ntr_pcte, &
     & ntr_phhfl,    lndj,     ntr_pgeoh,   dx, &
     & ntr_scale_fac, ntr_scale_fac2, j)
!
      return
      end subroutine cu_ntiedtke_run_c

      subroutine cu_ntiedtke_run_d(pu, pv, pt, pqv, pqc, pqi, pqvf, ptf, poz, pzz, pomg, pap, paph, evap, hfx, zprecc, lndj, &
     & lq, km, km1, dt, dx, j)
!$acc routine seq
!--- input arguments:
      integer,intent(in):: lq,km,km1
      integer,intent(in),dimension(lq) :: lndj

      real(kind=kind_phys),intent(in):: dt
      real(kind=kind_phys),intent(in),dimension(lq) :: dx
      real(kind=kind_phys),intent(in),dimension(lq) :: evap, hfx
      real(kind=kind_phys),intent(in),dimension(lq,km) :: pqvf, ptf
      real(kind=kind_phys),intent(in),dimension(lq,km) :: poz, pomg, pap
      real(kind=kind_phys),intent(in),dimension(lq,km1) :: pzz, paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(lq) :: zprecc
      real(kind=kind_phys),intent(inout),dimension(lq,km) :: pu, pv, pt, pqv, pqc, pqi

!--- output arguments:

!--- local variables and arrays:
      integer :: i, k

      real(kind=kind_phys):: ztmst,fliq,fice,ztc,zalf,tt
      real(kind=kind_phys):: ztpp1,zew,zqs,zcor
      real(kind=kind_phys):: dxref


      integer,intent(in):: j

!-----------------------------------------------------------------------------------------------------------------
!
      ztmst=dt
! NTK_opt C2: no convection in this column: cumastrn_c changes no output (see NTK_opt/ANALYSIS.md)
      if ( .not. ntr_locum(j) ) return
!
!-----------------------------------------------------------------------
!*    2.     call 'cumastrn'(master-routine for cumulus parameterization)
!
      call cumastrn_c(lq,       km,       km1,      km-1,    ntr_ztp1, ntr_zqp1,     ntr_pum1,     ntr_pvm1,     ntr_pverv, &
     & ntr_zqsat, ntr_pqhfl, &
      & ztmst,    pap,      paph,    ntr_pgeo, ntr_ptte,     ntr_pqte,     ntr_pvom,     ntr_pvol,    ntr_prsfc, ntr_pssfc, &
     & ntr_locum, ntr_ktype,    ntr_icbot, &
      & ntr_ictop,    ntr_ztu,     ntr_zqu, ntr_zlu,      ntr_zlude,    ntr_zmfu,     ntr_zmfd,    ntr_zrain, ntr_pcte, &
     & ntr_phhfl,    lndj,     ntr_pgeoh,   dx, &
     & ntr_scale_fac, ntr_scale_fac2, j)
!
      return
      end subroutine cu_ntiedtke_run_d

      subroutine cu_ntiedtke_run_e(pu, pv, pt, pqv, pqc, pqi, pqvf, ptf, poz, pzz, pomg, pap, paph, evap, hfx, zprecc, lndj, &
     & lq, km, km1, dt, dx, j)
!$acc routine seq
!--- input arguments:
      integer,intent(in):: lq,km,km1
      integer,intent(in),dimension(lq) :: lndj

      real(kind=kind_phys),intent(in):: dt
      real(kind=kind_phys),intent(in),dimension(lq) :: dx
      real(kind=kind_phys),intent(in),dimension(lq) :: evap, hfx
      real(kind=kind_phys),intent(in),dimension(lq,km) :: pqvf, ptf
      real(kind=kind_phys),intent(in),dimension(lq,km) :: poz, pomg, pap
      real(kind=kind_phys),intent(in),dimension(lq,km1) :: pzz, paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(lq) :: zprecc
      real(kind=kind_phys),intent(inout),dimension(lq,km) :: pu, pv, pt, pqv, pqc, pqi

!--- output arguments:

!--- local variables and arrays:
      integer :: i, k

      real(kind=kind_phys):: ztmst,fliq,fice,ztc,zalf,tt
      real(kind=kind_phys):: ztpp1,zew,zqs,zcor
      real(kind=kind_phys):: dxref


      integer,intent(in):: j

!-----------------------------------------------------------------------------------------------------------------
!
      ztmst=dt
! NTK_opt C2: no convection in this column: cumastrn_d changes no output (see NTK_opt/ANALYSIS.md)
      if ( .not. ntr_locum(j) ) return
!
!-----------------------------------------------------------------------
!*    2.     call 'cumastrn'(master-routine for cumulus parameterization)
!
      call cumastrn_d(lq,       km,       km1,      km-1,    ntr_ztp1, ntr_zqp1,     ntr_pum1,     ntr_pvm1,     ntr_pverv, &
     & ntr_zqsat, ntr_pqhfl, &
      & ztmst,    pap,      paph,    ntr_pgeo, ntr_ptte,     ntr_pqte,     ntr_pvom,     ntr_pvol,    ntr_prsfc, ntr_pssfc, &
     & ntr_locum, ntr_ktype,    ntr_icbot, &
      & ntr_ictop,    ntr_ztu,     ntr_zqu, ntr_zlu,      ntr_zlude,    ntr_zmfu,     ntr_zmfd,    ntr_zrain, ntr_pcte, &
     & ntr_phhfl,    lndj,     ntr_pgeoh,   dx, &
     & ntr_scale_fac, ntr_scale_fac2, j)
!
      return
      end subroutine cu_ntiedtke_run_e

      subroutine cu_ntiedtke_run_f(pu, pv, pt, pqv, pqc, pqi, pqvf, ptf, poz, pzz, pomg, pap, paph, evap, hfx, zprecc, lndj, &
     & lq, km, km1, dt, dx, j)
!$acc routine seq
!--- input arguments:
      integer,intent(in):: lq,km,km1
      integer,intent(in),dimension(lq) :: lndj

      real(kind=kind_phys),intent(in):: dt
      real(kind=kind_phys),intent(in),dimension(lq) :: dx
      real(kind=kind_phys),intent(in),dimension(lq) :: evap, hfx
      real(kind=kind_phys),intent(in),dimension(lq,km) :: pqvf, ptf
      real(kind=kind_phys),intent(in),dimension(lq,km) :: poz, pomg, pap
      real(kind=kind_phys),intent(in),dimension(lq,km1) :: pzz, paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(lq) :: zprecc
      real(kind=kind_phys),intent(inout),dimension(lq,km) :: pu, pv, pt, pqv, pqc, pqi

!--- output arguments:

!--- local variables and arrays:
      integer :: i, k

      real(kind=kind_phys):: ztmst,fliq,fice,ztc,zalf,tt
      real(kind=kind_phys):: ztpp1,zew,zqs,zcor
      real(kind=kind_phys):: dxref


      integer,intent(in):: j

!-----------------------------------------------------------------------------------------------------------------
!
      ztmst=dt
!     to include the cloud water and cloud ice detrained from convection
!
! NTK_opt C9: level loops moved to cu_ntiedtke_run_f_lev
!

        zprecc(j)=amax1(0.0,(ntr_prsfc(j)+ntr_pssfc(j))*ztmst)

!
!
      return
      end subroutine cu_ntiedtke_run_f

      subroutine cu_ntiedtke_run_f_lev(pu, pv, pt, pqv, pqc, pqi, pqvf, ptf, poz, pzz, pomg, pap, paph, evap, hfx, zprecc, lndj, &
     & lq, km, km1, dt, dx, j, k)
!$acc routine seq
!--- input arguments:
      integer,intent(in):: lq,km,km1
      integer,intent(in),dimension(lq) :: lndj

      real(kind=kind_phys),intent(in):: dt
      real(kind=kind_phys),intent(in),dimension(lq) :: dx
      real(kind=kind_phys),intent(in),dimension(lq) :: evap, hfx
      real(kind=kind_phys),intent(in),dimension(lq,km) :: pqvf, ptf
      real(kind=kind_phys),intent(in),dimension(lq,km) :: poz, pomg, pap
      real(kind=kind_phys),intent(in),dimension(lq,km1) :: pzz, paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(lq) :: zprecc
      real(kind=kind_phys),intent(inout),dimension(lq,km) :: pu, pv, pt, pqv, pqc, pqi

!--- output arguments:

!--- local variables and arrays:
      integer :: i

      real(kind=kind_phys):: ztmst,fliq,fice,ztc,zalf,tt
      real(kind=kind_phys):: ztpp1,zew,zqs,zcor
      real(kind=kind_phys):: dxref


      integer,intent(in):: j
      integer,intent(in):: k

!-----------------------------------------------------------------------------------------------------------------
!
      ztmst=dt
! NTK_opt C9: bodies of the three level loops of cu_ntiedtke_run_f, unchanged, for level k
      if(ntr_pcte(j,k).gt.0.) then
        fliq=foealfa(ntr_ztp1(j,k))
        fice=1.0-fliq
        pqc(j,k)=pqc(j,k)+fliq*ntr_pcte(j,k)*ztmst
        pqi(j,k)=pqi(j,k)+fice*ntr_pcte(j,k)*ztmst
      endif
          pt(j,k)=  ntr_ztp1(j,k)+(ntr_ptte(j,k)-ntr_ztt(j,k))*ztmst
          ntr_zqp1(j,k)=ntr_zqp1(j,k)+(ntr_pqte(j,k)-ntr_zqq(j,k))*ztmst
          pqv(j,k)=ntr_zqp1(j,k)/(1.0-ntr_zqp1(j,k))
      if (lmfdudv) then
            pu(j,k)=pu(j,k)+ntr_pvom(j,k)*ztmst
            pv(j,k)=pv(j,k)+ntr_pvol(j,k)*ztmst
      endif
      return
      end subroutine cu_ntiedtke_run_f_lev

!#############################################################
!
!             level 2 subroutines
!
!#############################################################
!***********************************************************
!           subroutine cumastrn
!***********************************************************
      subroutine cumastrn(klon, klev, klevp1, klevm1, pten, pqen, puen, pven, pverv, pqsen, pqhfl, ztmst, pap, paph, pgeo, &
     & ptte, pqte, pvom, pvol, prsfc, pssfc, ldcum, ktype, kcbot, kctop, ptu, pqu, plu, plude, pmfu, pmfd, prain, pcte, &
     & phhfl, lndj, zgeoh, dx, scale_fac, scale_fac2, jl)
!$acc routine seq
      implicit none
!
!***cumastrn*  master routine for cumulus massflux-scheme
!     m.tiedtke      e.c.m.w.f.      1986/1987/1989
!     modifications
!     y.wang         i.p.r.c         2001
!     c.zhang                        2012
!***purpose
!   -------
!          this routine computes the physical tendencies of the
!     prognostic variables t,q,u and v due to convective processes.
!     processes considered are: convective fluxes, formation of
!     precipitation, evaporation of falling rain below cloud base,
!     saturated cumulus downdrafts.
!***method
!   ------
!     parameterization is done using a massflux-scheme.
!        (1) define constants and parameters
!        (2) specify values (t,q,qs...) at half levels and
!            initialize updraft- and downdraft-values in 'cuinin'
!        (3) calculate cloud base in 'cutypen', calculate cloud types in cutypen,
!            and specify cloud base massflux
!        (4) do cloud ascent in 'cuascn' in absence of downdrafts
!        (5) do downdraft calculations:
!              (a) determine values at lfs in 'cudlfsn'
!              (b) determine moist descent in 'cuddrafn'
!              (c) recalculate cloud base massflux considering the
!                  effect of cu-downdrafts
!        (6) do final adjusments to convective fluxes in 'cuflxn',
!            do evaporation in subcloud layer
!        (7) calculate increments of t and q in 'cudtdqn'
!        (8) calculate increments of u and v in 'cududvn'
!***externals.
!   ----------
!       cuinin:  initializes values at vertical grid used in cu-parametr.
!       cutypen: cloud bypes, 1: deep cumulus 2: shallow cumulus
!       cuascn:  cloud ascent for entraining plume
!       cudlfsn: determines values at lfs for downdrafts
!       cuddrafn:does moist descent for cumulus downdrafts
!       cuflxn:  final adjustments to convective fluxes (also in pbl)
!       cudqdtn: updates tendencies for t and q
!       cududvn: updates tendencies for u and v
!***switches.
!   --------
!          lmfmid=.t.   midlevel convection is switched on
!          lmfdd=.t.    cumulus downdrafts switched on
!          lmfdudv=.t.  cumulus friction switched on
!***
!     model parameters (defined in subroutine cuparam)
!     ------------------------------------------------
!     entrdd     entrainment rate for cumulus downdrafts
!     cmfcmax    maximum massflux value allowed for
!     cmfcmin    minimum massflux value (for safety)
!     cmfdeps    fractional massflux for downdrafts at lfs
!     cprcon     coefficient for conversion from cloud water to rain
!***reference.
!   ----------
!          paper on massflux scheme (tiedtke,1989)
!-----------------------------------------------------------------

!--- input arguments:
      integer,intent(in):: klev,klon,klevp1,klevm1
      integer,intent(in),dimension(klon):: lndj

      real(kind=kind_phys),intent(in):: ztmst
      real(kind=kind_phys),intent(in),dimension(klon):: dx
      real(kind=kind_phys),intent(in),dimension(klon):: pqhfl,phhfl
      real(kind=kind_phys),intent(in),dimension(klon):: scale_fac,scale_fac2
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqen,puen,pven,pverv
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pap,pgeo
      real(kind=kind_phys),intent(in),dimension(klon,klevp1):: paph,zgeoh

!--- inout arguments:
      integer,intent(inout),dimension(klon):: ktype,kcbot,kctop
      logical,intent(inout),dimension(klon):: ldcum

      real(kind=kind_phys),intent(inout),dimension(klon):: pqsen
      real(kind=kind_phys),intent(inout),dimension(klon):: prsfc,pssfc,prain
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pcte,ptte,pqte,pvom,pvol
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptu,pqu,plu,plude,pmfu,pmfd

!--- local variables and arrays:
      logical:: llo1

      integer :: jk, ik
      integer:: ikb,ikt,icum,itopm2

      real(kind=kind_phys):: zcons,zcons2,zqumqe,zdqmin,zdh,zmfmax
      real(kind=kind_phys):: zalfaw,zalv,zqalv,zc5ldcp,zc4les,zhsat,zgam,zzz,zhhat
      real(kind=kind_phys):: zpbmpt,zro,zdz,zdp,zeps,zfac,wspeed
      real(kind=kind_phys):: zduten,zdvten,ztdis,pgf_u,pgf_v
      real(kind=kind_phys):: zlon
      real(kind=kind_phys):: ztau,zerate,zderate,zmfa
      integer,intent(in):: jl

!-------------------------------------------
!     1.    specify constants and parameters
!-------------------------------------------
      zcons=1./(g*ztmst)
      zcons2=3./(g*ztmst)

!--------------------------------------------------------------
!*    2.    initialize values at vertical grid points in 'cuini'
!--------------------------------------------------------------
      call cuinin(klon,     klev,     klevp1,   klevm1,   pten, pqen,     pqsen,    puen,     pven,     pverv, pgeo, &
      & paph,     zgeoh,    ntm_ztenh,    ntm_zqenh, ntm_zqsenh,   ntm_ilwmin,   ptu,      pqu,      ntm_ztd, ntm_zqd, &
     & ntm_zuu,      ntm_zvu,      ntm_zud, &
      & ntm_zvd, pmfu,     pmfd,     ntm_zmfus,    ntm_zmfds,    ntm_zmfuq, ntm_zmfdq,    ntm_zdmfup,   ntm_zdmfdp, &
     & ntm_zdpmel,   plu, plude,    ntm_ilab, jl)

!----------------------------------
!*    3.0   cloud base calculations
!----------------------------------
!*         (a) determine cloud base values in 'cutypen',
!              and the cumulus type 1 or 2
!          -------------------------------------------
      call cutypen( klon,     klev,     klevp1,   klevm1,     pqen, ntm_ztenh,    ntm_zqenh,     ntm_zqsenh,    zgeoh, &
     & paph, phhfl, &
     & pqhfl,       pgeo,    pqsen,      pap, pten,     lndj,        ptu,      pqu,     ntm_ilab, ldcum,    kcbot,     ntm_ictop0, &
     & ktype,    ntm_wbase, plu,    ntm_kdpl, jl)

      return
      end subroutine cumastrn

      subroutine cumastrn_b(klon, klev, klevp1, klevm1, pten, pqen, puen, pven, pverv, pqsen, pqhfl, ztmst, pap, paph, pgeo, &
     & ptte, pqte, pvom, pvol, prsfc, pssfc, ldcum, ktype, kcbot, kctop, ptu, pqu, plu, plude, pmfu, pmfd, prain, pcte, &
     & phhfl, lndj, zgeoh, dx, scale_fac, scale_fac2, jl)
!$acc routine seq
      implicit none
!
!***cumastrn*  master routine for cumulus massflux-scheme
!     m.tiedtke      e.c.m.w.f.      1986/1987/1989
!     modifications
!     y.wang         i.p.r.c         2001
!     c.zhang                        2012
!***purpose
!   -------
!          this routine computes the physical tendencies of the
!     prognostic variables t,q,u and v due to convective processes.
!     processes considered are: convective fluxes, formation of
!     precipitation, evaporation of falling rain below cloud base,
!     saturated cumulus downdrafts.
!***method
!   ------
!     parameterization is done using a massflux-scheme.
!        (1) define constants and parameters
!        (2) specify values (t,q,qs...) at half levels and
!            initialize updraft- and downdraft-values in 'cuinin'
!        (3) calculate cloud base in 'cutypen', calculate cloud types in cutypen,
!            and specify cloud base massflux
!        (4) do cloud ascent in 'cuascn' in absence of downdrafts
!        (5) do downdraft calculations:
!              (a) determine values at lfs in 'cudlfsn'
!              (b) determine moist descent in 'cuddrafn'
!              (c) recalculate cloud base massflux considering the
!                  effect of cu-downdrafts
!        (6) do final adjusments to convective fluxes in 'cuflxn',
!            do evaporation in subcloud layer
!        (7) calculate increments of t and q in 'cudtdqn'
!        (8) calculate increments of u and v in 'cududvn'
!***externals.
!   ----------
!       cuinin:  initializes values at vertical grid used in cu-parametr.
!       cutypen: cloud bypes, 1: deep cumulus 2: shallow cumulus
!       cuascn:  cloud ascent for entraining plume
!       cudlfsn: determines values at lfs for downdrafts
!       cuddrafn:does moist descent for cumulus downdrafts
!       cuflxn:  final adjustments to convective fluxes (also in pbl)
!       cudqdtn: updates tendencies for t and q
!       cududvn: updates tendencies for u and v
!***switches.
!   --------
!          lmfmid=.t.   midlevel convection is switched on
!          lmfdd=.t.    cumulus downdrafts switched on
!          lmfdudv=.t.  cumulus friction switched on
!***
!     model parameters (defined in subroutine cuparam)
!     ------------------------------------------------
!     entrdd     entrainment rate for cumulus downdrafts
!     cmfcmax    maximum massflux value allowed for
!     cmfcmin    minimum massflux value (for safety)
!     cmfdeps    fractional massflux for downdrafts at lfs
!     cprcon     coefficient for conversion from cloud water to rain
!***reference.
!   ----------
!          paper on massflux scheme (tiedtke,1989)
!-----------------------------------------------------------------

!--- input arguments:
      integer,intent(in):: klev,klon,klevp1,klevm1
      integer,intent(in),dimension(klon):: lndj

      real(kind=kind_phys),intent(in):: ztmst
      real(kind=kind_phys),intent(in),dimension(klon):: dx
      real(kind=kind_phys),intent(in),dimension(klon):: pqhfl,phhfl
      real(kind=kind_phys),intent(in),dimension(klon):: scale_fac,scale_fac2
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqen,puen,pven,pverv
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pap,pgeo
      real(kind=kind_phys),intent(in),dimension(klon,klevp1):: paph,zgeoh

!--- inout arguments:
      integer,intent(inout),dimension(klon):: ktype,kcbot,kctop
      logical,intent(inout),dimension(klon):: ldcum

      real(kind=kind_phys),intent(inout),dimension(klon):: pqsen
      real(kind=kind_phys),intent(inout),dimension(klon):: prsfc,pssfc,prain
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pcte,ptte,pqte,pvom,pvol
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptu,pqu,plu,plude,pmfu,pmfd

!--- local variables and arrays:
      logical:: llo1

      integer :: jk, ik
      integer:: ikb,ikt,icum,itopm2

      real(kind=kind_phys):: zcons,zcons2,zqumqe,zdqmin,zdh,zmfmax
      real(kind=kind_phys):: zalfaw,zalv,zqalv,zc5ldcp,zc4les,zhsat,zgam,zzz,zhhat
      real(kind=kind_phys):: zpbmpt,zro,zdz,zdp,zeps,zfac,wspeed
      real(kind=kind_phys):: zduten,zdvten,ztdis,pgf_u,pgf_v
      real(kind=kind_phys):: zlon
      real(kind=kind_phys):: ztau,zerate,zderate,zmfa
      integer,intent(in):: jl

!-------------------------------------------
!     1.    specify constants and parameters
!-------------------------------------------
      zcons2=3./(g*ztmst)
!*         (b) assign the first guess mass flux at cloud base
!              ------------------------------------------
         ntm_zdhpbl(jl)=0.0
         ntm_upbl(jl) = 0.0
         ntm_idtop(jl)=0

       do jk=2,klev
         if(jk.ge.kcbot(jl) .and. ldcum(jl)) then
            ntm_zdhpbl(jl)=ntm_zdhpbl(jl)+(alv*pqte(jl,jk)+cpd*ptte(jl,jk))&
     &                 *(paph(jl,jk+1)-paph(jl,jk))
            if(lndj(jl) .eq. 0) then
              wspeed = sqrt(puen(jl,jk)**2 + pven(jl,jk)**2)
              ntm_upbl(jl) = ntm_upbl(jl) + wspeed*(paph(jl,jk+1)-paph(jl,jk))
            end if
         end if
       end do

        if(ldcum(jl)) then
           ikb=kcbot(jl)
           zmfmax = (paph(jl,ikb)-paph(jl,ikb-1))*zcons2
           if(ktype(jl) == 1) then
             ntm_zmfub(jl)= 0.1*zmfmax
           else if ( ktype(jl) == 2 ) then
             zqumqe = pqu(jl,ikb) + plu(jl,ikb) - ntm_zqenh(jl,ikb)
             zdqmin = max(0.01*ntm_zqenh(jl,ikb),1.e-10)
             zdh = cpd*(ptu(jl,ikb)-ntm_ztenh(jl,ikb)) + alv*zqumqe
             zdh = g*max(zdh,1.e5*zdqmin)
             if ( ntm_zdhpbl(jl) > 0. ) then
               ntm_zmfub(jl) = ntm_zdhpbl(jl)/zdh
               ntm_zmfub(jl) = min(ntm_zmfub(jl),zmfmax)
             else
               ntm_zmfub(jl) = 0.1*zmfmax
               ldcum(jl) = .false.
             end if
            end if
        else
           ntm_zmfub(jl) = 0.
        end if
!------------------------------------------------------
!*    4.0   determine cloud ascent for entraining plume
!------------------------------------------------------
!*    (a) do ascent in 'cuasc'in absence of downdrafts
!----------------------------------------------------------
      call cuascn(klon,     klev,     klevp1,   klevm1,   ntm_ztenh, ntm_zqenh,    puen,     pven,     pten,     pqen, pqsen, &
     & pgeo,     zgeoh,    pap,      paph, pqte,     pverv,    ntm_ilwmin,   ldcum,    ntm_zhcbase, ktype,    ntm_ilab,     ptu, &
      & pqu,      plu, ntm_zuu,      ntm_zvu,      pmfu,     ntm_zmfub, ntm_zmfus,    ntm_zmfuq,    ntm_zmful,    plude, &
     & ntm_zdmfup, kcbot,    kctop, &
      & ntm_ictop0,   icum,     ztmst, ntm_zqsenh,   ntm_zlglac,   lndj,     ntm_wup,      ntm_wbase, ntm_kdpl, &
     & ntm_pmfude_rate, jl)

      return
      end subroutine cumastrn_b

      subroutine cumastrn_c(klon, klev, klevp1, klevm1, pten, pqen, puen, pven, pverv, pqsen, pqhfl, ztmst, pap, paph, pgeo, &
     & ptte, pqte, pvom, pvol, prsfc, pssfc, ldcum, ktype, kcbot, kctop, ptu, pqu, plu, plude, pmfu, pmfd, prain, pcte, &
     & phhfl, lndj, zgeoh, dx, scale_fac, scale_fac2, jl)
!$acc routine seq
      implicit none
!
!***cumastrn*  master routine for cumulus massflux-scheme
!     m.tiedtke      e.c.m.w.f.      1986/1987/1989
!     modifications
!     y.wang         i.p.r.c         2001
!     c.zhang                        2012
!***purpose
!   -------
!          this routine computes the physical tendencies of the
!     prognostic variables t,q,u and v due to convective processes.
!     processes considered are: convective fluxes, formation of
!     precipitation, evaporation of falling rain below cloud base,
!     saturated cumulus downdrafts.
!***method
!   ------
!     parameterization is done using a massflux-scheme.
!        (1) define constants and parameters
!        (2) specify values (t,q,qs...) at half levels and
!            initialize updraft- and downdraft-values in 'cuinin'
!        (3) calculate cloud base in 'cutypen', calculate cloud types in cutypen,
!            and specify cloud base massflux
!        (4) do cloud ascent in 'cuascn' in absence of downdrafts
!        (5) do downdraft calculations:
!              (a) determine values at lfs in 'cudlfsn'
!              (b) determine moist descent in 'cuddrafn'
!              (c) recalculate cloud base massflux considering the
!                  effect of cu-downdrafts
!        (6) do final adjusments to convective fluxes in 'cuflxn',
!            do evaporation in subcloud layer
!        (7) calculate increments of t and q in 'cudtdqn'
!        (8) calculate increments of u and v in 'cududvn'
!***externals.
!   ----------
!       cuinin:  initializes values at vertical grid used in cu-parametr.
!       cutypen: cloud bypes, 1: deep cumulus 2: shallow cumulus
!       cuascn:  cloud ascent for entraining plume
!       cudlfsn: determines values at lfs for downdrafts
!       cuddrafn:does moist descent for cumulus downdrafts
!       cuflxn:  final adjustments to convective fluxes (also in pbl)
!       cudqdtn: updates tendencies for t and q
!       cududvn: updates tendencies for u and v
!***switches.
!   --------
!          lmfmid=.t.   midlevel convection is switched on
!          lmfdd=.t.    cumulus downdrafts switched on
!          lmfdudv=.t.  cumulus friction switched on
!***
!     model parameters (defined in subroutine cuparam)
!     ------------------------------------------------
!     entrdd     entrainment rate for cumulus downdrafts
!     cmfcmax    maximum massflux value allowed for
!     cmfcmin    minimum massflux value (for safety)
!     cmfdeps    fractional massflux for downdrafts at lfs
!     cprcon     coefficient for conversion from cloud water to rain
!***reference.
!   ----------
!          paper on massflux scheme (tiedtke,1989)
!-----------------------------------------------------------------

!--- input arguments:
      integer,intent(in):: klev,klon,klevp1,klevm1
      integer,intent(in),dimension(klon):: lndj

      real(kind=kind_phys),intent(in):: ztmst
      real(kind=kind_phys),intent(in),dimension(klon):: dx
      real(kind=kind_phys),intent(in),dimension(klon):: pqhfl,phhfl
      real(kind=kind_phys),intent(in),dimension(klon):: scale_fac,scale_fac2
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqen,puen,pven,pverv
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pap,pgeo
      real(kind=kind_phys),intent(in),dimension(klon,klevp1):: paph,zgeoh

!--- inout arguments:
      integer,intent(inout),dimension(klon):: ktype,kcbot,kctop
      logical,intent(inout),dimension(klon):: ldcum

      real(kind=kind_phys),intent(inout),dimension(klon):: pqsen
      real(kind=kind_phys),intent(inout),dimension(klon):: prsfc,pssfc,prain
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pcte,ptte,pqte,pvom,pvol
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptu,pqu,plu,plude,pmfu,pmfd

!--- local variables and arrays:
      logical:: llo1

      integer :: jk, ik
      integer:: ikb,ikt,icum,itopm2

      real(kind=kind_phys):: zcons,zcons2,zqumqe,zdqmin,zdh,zmfmax
      real(kind=kind_phys):: zalfaw,zalv,zqalv,zc5ldcp,zc4les,zhsat,zgam,zzz,zhhat
      real(kind=kind_phys):: zpbmpt,zro,zdz,zdp,zeps,zfac,wspeed
      real(kind=kind_phys):: zduten,zdvten,ztdis,pgf_u,pgf_v
      real(kind=kind_phys):: zlon
      real(kind=kind_phys):: ztau,zerate,zderate,zmfa
      integer,intent(in):: jl

!-------------------------------------------
!     1.    specify constants and parameters
!-------------------------------------------
      zcons2=3./(g*ztmst)
!*     (b) check cloud depth and change entrainment rate accordingly
!          calculate precipitation rate (for downdraft calculation)
!------------------------------------------------------------------
        if ( ldcum(jl) ) then
          ikb = kcbot(jl)
          itopm2 = kctop(jl)
          zpbmpt = paph(jl,ikb) - paph(jl,itopm2)
          if ( ktype(jl) == 1 .and. zpbmpt <  zdnoprc ) ktype(jl) = 2
          if ( ktype(jl) == 2 .and. zpbmpt >= zdnoprc ) ktype(jl) = 1
          ntm_ictop0(jl) = kctop(jl)
        end if
        ntm_zrfl(jl)=ntm_zdmfup(jl,1)

      do jk=2,klev
          ntm_zrfl(jl)=ntm_zrfl(jl)+ntm_zdmfup(jl,jk)
      end do

      do jk = 1,klev
        pmfd(jl,jk) = 0.
        ntm_zmfds(jl,jk) = 0.
        ntm_zmfdq(jl,jk) = 0.
        ntm_zdmfdp(jl,jk) = 0.
        ntm_zdpmel(jl,jk) = 0.
      end do

!-----------------------------------------
!*    6.0   cumulus downdraft calculations
!-----------------------------------------
      if(lmfdd) then
!*      (a) determine lfs in 'cudlfsn'
!--------------------------------------
      call cudlfsn(klon,     klev, kcbot,    kctop,    lndj,   ldcum, ntm_ztenh,    ntm_zqenh,    puen,   pven, pten,     pqsen, &
      & pgeo, zgeoh,    paph,     ptu,    pqu,   plu, ntm_zuu,      ntm_zvu,      ntm_zmfub,  ntm_zrfl, ntm_ztd, &
     & ntm_zqd,      ntm_zud,    ntm_zvd, &
     & pmfd,     ntm_zmfds,    ntm_zmfdq,  ntm_zdmfdp, ntm_idtop,    ntm_loddraf, jl)
!*     (b)  determine downdraft t,q and fluxes in 'cuddrafn'
!------------------------------------------------------------
      call cuddrafn(klon,     klev,     ntm_loddraf, ntm_ztenh,    ntm_zqenh,    puen,     pven, pgeo,     zgeoh,    paph, &
     & ntm_zrfl, &
      & ntm_ztd,      ntm_zqd,      ntm_zud,      ntm_zvd,      pmfu, pmfd,     ntm_zmfds,    ntm_zmfdq,    ntm_zdmfdp, &
     & ntm_pmfdde_rate, jl)
!-----------------------------------------------------------
      end if
!
!-----------------------------------------------------------------------
!* 6.0          closure and clean work
! ------
!-- 6.1 recalculate cloud base massflux from a cape closure
!       for deep convection (ktype=1)
!
      if(ldcum(jl) .and. ktype(jl) .eq. 1) then
        ikb = kcbot(jl)
        ikt = kctop(jl)
        ntm_zheat(jl)=0.0
        ntm_zcape(jl)=0.0
        ntm_zcape1(jl)=0.0
        ntm_zcape2(jl)=0.0
        ntm_zmfub1(jl)=ntm_zmfub(jl)

        ntm_ztauc(jl)  = (zgeoh(jl,ikt)-zgeoh(jl,ikb)) / &
                   ((2.+ min(15.0,ntm_wup(jl)))*g)
        if(lndj(jl) .eq. 0) then
          ntm_upbl(jl) = 2.+ ntm_upbl(jl)/(paph(jl,klev+1)-paph(jl,ikb))
          ntm_ztaubl(jl) = (zgeoh(jl,ikb)-zgeoh(jl,klev+1))/(g*ntm_upbl(jl))
          ntm_ztaubl(jl) = min(300., ntm_ztaubl(jl))
        else
          ntm_ztaubl(jl) = ntm_ztauc(jl)
        end if
      end if
!
      do jk = 1 , klev
        llo1 = ldcum(jl) .and. ktype(jl) .eq. 1
        if ( llo1 .and. jk <= kcbot(jl) .and. jk > kctop(jl) ) then
          ikb = kcbot(jl)
          zdz = pgeo(jl,jk-1)-pgeo(jl,jk)
          zdp = pap(jl,jk)-pap(jl,jk-1)
          ntm_zheat(jl) = ntm_zheat(jl) + ((pten(jl,jk-1)-pten(jl,jk)+zdz*rcpd) / &
                      ntm_ztenh(jl,jk)+vtmpc1*(pqen(jl,jk-1)-pqen(jl,jk))) * &
                      (g*(pmfu(jl,jk)+pmfd(jl,jk)))
          ntm_zcape1(jl) = ntm_zcape1(jl) + ((ptu(jl,jk)-ntm_ztenh(jl,jk))/ntm_ztenh(jl,jk) + &
                      vtmpc1*(pqu(jl,jk)-ntm_zqenh(jl,jk))-plu(jl,jk))*zdp
        end if

        if ( llo1 .and. jk >= kcbot(jl) ) then
        if((paph(jl,klev+1)-paph(jl,ntm_kdpl(jl)))<50.e2) then
          zdp = paph(jl,jk+1)-paph(jl,jk)
          ntm_zcape2(jl) = ntm_zcape2(jl) + ntm_ztaubl(jl)* &
                     ((1.+vtmpc1*pqen(jl,jk))*ptte(jl,jk)+vtmpc1*pten(jl,jk)*pqte(jl,jk))*zdp
        end if
        end if
      end do

       if(ldcum(jl).and.ktype(jl).eq.1) then
           ikb = kcbot(jl)
           ikt = kctop(jl)
           ntm_ztauc(jl) = max(ztmst,ntm_ztauc(jl))
           ntm_ztauc(jl) = max(360.,ntm_ztauc(jl))
           ntm_ztauc(jl) = min(10800.,ntm_ztauc(jl))
           ztau = ntm_ztauc(jl) * scale_fac(jl)
           if(nonequil) then
             ntm_zcape2(jl)= max(0.,ntm_zcape2(jl))
             ntm_zcape(jl) = max(0.,min(ntm_zcape1(jl)-ntm_zcape2(jl),5000.))
           else
             ntm_zcape(jl) = max(0.,min(ntm_zcape1(jl),5000.))
           end if
           ntm_zheat(jl) = max(1.e-4,ntm_zheat(jl))
           ntm_zmfub1(jl) = (ntm_zcape(jl)*ntm_zmfub(jl))/(ntm_zheat(jl)*ztau)
           ntm_zmfub1(jl) = max(ntm_zmfub1(jl),0.001)
           zmfmax=(paph(jl,ikb)-paph(jl,ikb-1))*zcons2
           ntm_zmfub1(jl)=min(ntm_zmfub1(jl),zmfmax)
       end if
!
!*  6.2   recalculate convective fluxes due to effect of
!         downdrafts on boundary layer moist static energy budget (ktype=2)
!--------------------------------------------------------
         if(ldcum(jl) .and. ktype(jl) .eq. 2) then
           ikb=kcbot(jl)
           if(pmfd(jl,ikb).lt.0.0 .and. ntm_loddraf(jl)) then
              zeps=-pmfd(jl,ikb)/max(ntm_zmfub(jl),cmfcmin)
           else
              zeps=0.
           endif
           zqumqe=pqu(jl,ikb)+plu(jl,ikb)-  &
     &            zeps*ntm_zqd(jl,ikb)-(1.-zeps)*ntm_zqenh(jl,ikb)
           zdqmin=max(0.01*ntm_zqenh(jl,ikb),cmfcmin)
           zmfmax=(paph(jl,ikb)-paph(jl,ikb-1))*zcons2
!  using moist static engergy closure instead of moisture closure
           zdh=cpd*(ptu(jl,ikb)-zeps*ntm_ztd(jl,ikb)- &
     &       (1.-zeps)*ntm_ztenh(jl,ikb))+alv*zqumqe
           zdh=g*max(zdh,1.e5*zdqmin)
           if(ntm_zdhpbl(jl).gt.0.)then
             ntm_zmfub1(jl)=ntm_zdhpbl(jl)/zdh
           else
             ntm_zmfub1(jl) = ntm_zmfub(jl)
           end if
           ntm_zmfub1(jl) = ntm_zmfub1(jl)/scale_fac2(jl)
           ntm_zmfub1(jl) = min(ntm_zmfub1(jl),zmfmax)
         end if

!*  6.3   mid-level convection - nothing special
!---------------------------------------------------------
         if(ldcum(jl) .and. ktype(jl) .eq. 3 ) then
            ntm_zmfub1(jl) = ntm_zmfub(jl)
         end if


!*  6.4   scaling the downdraft mass flux
!---------------------------------------------------------
       do jk=1,klev
        if( ldcum(jl) ) then
           zfac=ntm_zmfub1(jl)/max(ntm_zmfub(jl),cmfcmin)
           pmfd(jl,jk)=pmfd(jl,jk)*zfac
           ntm_zmfds(jl,jk)=ntm_zmfds(jl,jk)*zfac
           ntm_zmfdq(jl,jk)=ntm_zmfdq(jl,jk)*zfac
           ntm_zdmfdp(jl,jk)=ntm_zdmfdp(jl,jk)*zfac
           ntm_pmfdde_rate(jl,jk) = ntm_pmfdde_rate(jl,jk)*zfac
        end if
       end do

!*  6.5   scaling the updraft mass flux
! --------------------------------------------------------
      if ( ldcum(jl) ) ntm_zmfs(jl) = ntm_zmfub1(jl)/max(cmfcmin,ntm_zmfub(jl))
    do jk = 2 , klev
        if ( ldcum(jl) .and. jk >= kctop(jl)-1 ) then
          ikb = kcbot(jl)
          if ( jk>ikb ) then
            zdz = ((paph(jl,klev+1)-paph(jl,jk))/(paph(jl,klev+1)-paph(jl,ikb)))
            pmfu(jl,jk) = pmfu(jl,ikb)*zdz
          end if
          zmfmax = (paph(jl,jk)-paph(jl,jk-1))*zcons2
          if ( pmfu(jl,jk)*ntm_zmfs(jl) > zmfmax ) then
            ntm_zmfs(jl) = min(ntm_zmfs(jl),zmfmax/pmfu(jl,jk))
          end if
        end if
    end do
    do jk = 2 , klev
        if ( ldcum(jl) .and. jk <= kcbot(jl) .and. jk >= kctop(jl)-1 ) then
          pmfu(jl,jk) = pmfu(jl,jk)*ntm_zmfs(jl)
          ntm_zmfus(jl,jk) = ntm_zmfus(jl,jk)*ntm_zmfs(jl)
          ntm_zmfuq(jl,jk) = ntm_zmfuq(jl,jk)*ntm_zmfs(jl)
          ntm_zmful(jl,jk) = ntm_zmful(jl,jk)*ntm_zmfs(jl)
          ntm_zdmfup(jl,jk) = ntm_zdmfup(jl,jk)*ntm_zmfs(jl)
          plude(jl,jk) = plude(jl,jk)*ntm_zmfs(jl)
          ntm_pmfude_rate(jl,jk) = ntm_pmfude_rate(jl,jk)*ntm_zmfs(jl)
        end if
    end do

!*    6.6  if ktype = 2, kcbot=kctop is not allowed
! ---------------------------------------------------
      if ( ktype(jl) == 2 .and. &
           kcbot(jl) == kctop(jl) .and. kcbot(jl) >= klev-1 ) then
        ldcum(jl) = .false.
        ktype(jl) = 0
      end if

    if ( .not. lmfscv .or. .not. lmfpen ) then
        ntm_llo2(jl) = .false.
        if ( (.not. lmfscv .and. ktype(jl) == 2) .or. &
             (.not. lmfpen .and. ktype(jl) == 1) ) then
          ntm_llo2(jl) = .true.
          ldcum(jl) = .false.
        end if
    end if

!*   6.7  set downdraft mass fluxes to zero above cloud top
!----------------------------------------------------
      if ( ntm_loddraf(jl) .and. ntm_idtop(jl) <= kctop(jl) ) then
        ntm_idtop(jl) = kctop(jl) + 1
      end if
    do jk = 2 , klev
        if ( ntm_loddraf(jl) ) then
          if ( jk < ntm_idtop(jl) ) then
            pmfd(jl,jk) = 0.
            ntm_zmfds(jl,jk) = 0.
            ntm_zmfdq(jl,jk) = 0.
            ntm_pmfdde_rate(jl,jk) = 0.
            ntm_zdmfdp(jl,jk) = 0.
          else if ( jk == ntm_idtop(jl) ) then
            ntm_pmfdde_rate(jl,jk) = 0.
          end if
        end if
    end do
      return
      end subroutine cumastrn_c

      subroutine cumastrn_d(klon, klev, klevp1, klevm1, pten, pqen, puen, pven, pverv, pqsen, pqhfl, ztmst, pap, paph, pgeo, &
     & ptte, pqte, pvom, pvol, prsfc, pssfc, ldcum, ktype, kcbot, kctop, ptu, pqu, plu, plude, pmfu, pmfd, prain, pcte, &
     & phhfl, lndj, zgeoh, dx, scale_fac, scale_fac2, jl)
!$acc routine seq
      implicit none
!
!***cumastrn*  master routine for cumulus massflux-scheme
!     m.tiedtke      e.c.m.w.f.      1986/1987/1989
!     modifications
!     y.wang         i.p.r.c         2001
!     c.zhang                        2012
!***purpose
!   -------
!          this routine computes the physical tendencies of the
!     prognostic variables t,q,u and v due to convective processes.
!     processes considered are: convective fluxes, formation of
!     precipitation, evaporation of falling rain below cloud base,
!     saturated cumulus downdrafts.
!***method
!   ------
!     parameterization is done using a massflux-scheme.
!        (1) define constants and parameters
!        (2) specify values (t,q,qs...) at half levels and
!            initialize updraft- and downdraft-values in 'cuinin'
!        (3) calculate cloud base in 'cutypen', calculate cloud types in cutypen,
!            and specify cloud base massflux
!        (4) do cloud ascent in 'cuascn' in absence of downdrafts
!        (5) do downdraft calculations:
!              (a) determine values at lfs in 'cudlfsn'
!              (b) determine moist descent in 'cuddrafn'
!              (c) recalculate cloud base massflux considering the
!                  effect of cu-downdrafts
!        (6) do final adjusments to convective fluxes in 'cuflxn',
!            do evaporation in subcloud layer
!        (7) calculate increments of t and q in 'cudtdqn'
!        (8) calculate increments of u and v in 'cududvn'
!***externals.
!   ----------
!       cuinin:  initializes values at vertical grid used in cu-parametr.
!       cutypen: cloud bypes, 1: deep cumulus 2: shallow cumulus
!       cuascn:  cloud ascent for entraining plume
!       cudlfsn: determines values at lfs for downdrafts
!       cuddrafn:does moist descent for cumulus downdrafts
!       cuflxn:  final adjustments to convective fluxes (also in pbl)
!       cudqdtn: updates tendencies for t and q
!       cududvn: updates tendencies for u and v
!***switches.
!   --------
!          lmfmid=.t.   midlevel convection is switched on
!          lmfdd=.t.    cumulus downdrafts switched on
!          lmfdudv=.t.  cumulus friction switched on
!***
!     model parameters (defined in subroutine cuparam)
!     ------------------------------------------------
!     entrdd     entrainment rate for cumulus downdrafts
!     cmfcmax    maximum massflux value allowed for
!     cmfcmin    minimum massflux value (for safety)
!     cmfdeps    fractional massflux for downdrafts at lfs
!     cprcon     coefficient for conversion from cloud water to rain
!***reference.
!   ----------
!          paper on massflux scheme (tiedtke,1989)
!-----------------------------------------------------------------

!--- input arguments:
      integer,intent(in):: klev,klon,klevp1,klevm1
      integer,intent(in),dimension(klon):: lndj

      real(kind=kind_phys),intent(in):: ztmst
      real(kind=kind_phys),intent(in),dimension(klon):: dx
      real(kind=kind_phys),intent(in),dimension(klon):: pqhfl,phhfl
      real(kind=kind_phys),intent(in),dimension(klon):: scale_fac,scale_fac2
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqen,puen,pven,pverv
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pap,pgeo
      real(kind=kind_phys),intent(in),dimension(klon,klevp1):: paph,zgeoh

!--- inout arguments:
      integer,intent(inout),dimension(klon):: ktype,kcbot,kctop
      logical,intent(inout),dimension(klon):: ldcum

      real(kind=kind_phys),intent(inout),dimension(klon):: pqsen
      real(kind=kind_phys),intent(inout),dimension(klon):: prsfc,pssfc,prain
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pcte,ptte,pqte,pvom,pvol
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptu,pqu,plu,plude,pmfu,pmfd

!--- local variables and arrays:
      logical:: llo1

      integer :: jk, ik
      integer:: ikb,ikt,icum,itopm2

      real(kind=kind_phys):: zcons,zcons2,zqumqe,zdqmin,zdh,zmfmax
      real(kind=kind_phys):: zalfaw,zalv,zqalv,zc5ldcp,zc4les,zhsat,zgam,zzz,zhhat
      real(kind=kind_phys):: zpbmpt,zro,zdz,zdp,zeps,zfac,wspeed
      real(kind=kind_phys):: zduten,zdvten,ztdis,pgf_u,pgf_v
      real(kind=kind_phys):: zlon
      real(kind=kind_phys):: ztau,zerate,zderate,zmfa
      integer,intent(in):: jl

!-------------------------------------------
!     1.    specify constants and parameters
!-------------------------------------------
      zcons=1./(g*ztmst)
!----------------------------------------------------------
!*    7.0      determine final convective fluxes in 'cuflx'
!----------------------------------------------------------
      call cuflxn(  klon,     klev,     ztmst ,  pten,     pqen,     pqsen,    ntm_ztenh,   ntm_zqenh ,  paph,     pap, &
     & zgeoh, &
      & lndj,    ldcum ,  kcbot,    kctop,    ntm_idtop,    itopm2 ,  ktype,    ntm_loddraf ,  pmfu,     pmfd, &
     & ntm_zmfus,    ntm_zmfds , &
      & ntm_zmfuq,    ntm_zmfdq,    ntm_zmful,    plude ,  ntm_zdmfup,   ntm_zdmfdp,   ntm_zdpmel,   ntm_zlglac ,  prain, &
     & ntm_pmfdde_rate, ntm_pmflxr, &
     & ntm_pmflxs , jl)

! some adjustments needed
      ntm_zmfs(jl) = 1.
      ntm_zmfuub(jl)=0.
    do jk = 2 , klev
        if ( ntm_loddraf(jl) .and. jk >= ntm_idtop(jl)-1 ) then
          zmfmax = pmfu(jl,jk)*0.98
          if ( pmfd(jl,jk)+zmfmax+1.e-15 < 0. ) then
            ntm_zmfs(jl) = min(ntm_zmfs(jl),-zmfmax/pmfd(jl,jk))
          end if
        end if
    end do

    do jk = 2 , klev
        if ( ntm_zmfs(jl) < 1. .and. jk >= ntm_idtop(jl)-1 ) then
          pmfd(jl,jk) = pmfd(jl,jk)*ntm_zmfs(jl)
          ntm_zmfds(jl,jk) = ntm_zmfds(jl,jk)*ntm_zmfs(jl)
          ntm_zmfdq(jl,jk) = ntm_zmfdq(jl,jk)*ntm_zmfs(jl)
          ntm_pmfdde_rate(jl,jk) = ntm_pmfdde_rate(jl,jk)*ntm_zmfs(jl)
          ntm_zmfuub(jl) = ntm_zmfuub(jl) - (1.-ntm_zmfs(jl))*ntm_zdmfdp(jl,jk)
          ntm_pmflxr(jl,jk+1) = ntm_pmflxr(jl,jk+1) + ntm_zmfuub(jl)
          ntm_zdmfdp(jl,jk) = ntm_zdmfdp(jl,jk)*ntm_zmfs(jl)
        end if
    end do

    do jk = 2 , klev - 1
        if ( ntm_loddraf(jl) .and. jk >= ntm_idtop(jl)-1 ) then
          zerate = -pmfd(jl,jk) + pmfd(jl,jk-1) + ntm_pmfdde_rate(jl,jk)
          if ( zerate < 0. ) then
            ntm_pmfdde_rate(jl,jk) = ntm_pmfdde_rate(jl,jk) - zerate
          end if
        end if
        if ( ldcum(jl) .and. jk >= kctop(jl)-1 ) then
          zerate = pmfu(jl,jk) - pmfu(jl,jk+1) + ntm_pmfude_rate(jl,jk)
          if ( zerate < 0. ) then
            ntm_pmfude_rate(jl,jk) = ntm_pmfude_rate(jl,jk) - zerate
          end if
          ntm_zdmfup(jl,jk) = ntm_pmflxr(jl,jk+1) + ntm_pmflxs(jl,jk+1) - &
                          ntm_pmflxr(jl,jk) - ntm_pmflxs(jl,jk)
          ntm_zdmfdp(jl,jk) = 0.
        end if
    end do

! avoid negative humidities at ddraught top
      if ( ntm_loddraf(jl) ) then
        jk = ntm_idtop(jl)
        ik = min(jk+1,klev)
        if ( ntm_zmfdq(jl,jk) < 0.3*ntm_zmfdq(jl,ik) ) then
            ntm_zmfdq(jl,jk) = 0.3*ntm_zmfdq(jl,ik)
        end if
      end if

! avoid negative humidities near cloud top because gradient of precip flux
! and detrainment / liquid water flux are too large
    do jk = 2 , klev
        if ( ldcum(jl) .and. jk >= kctop(jl)-1 .and. jk < kcbot(jl) ) then
          zdz = ztmst*g/(paph(jl,jk+1)-paph(jl,jk))
          zmfa = ntm_zmfuq(jl,jk+1) + ntm_zmfdq(jl,jk+1) - &
                 ntm_zmfuq(jl,jk) - ntm_zmfdq(jl,jk) + &
                 ntm_zmful(jl,jk+1) - ntm_zmful(jl,jk) + ntm_zdmfup(jl,jk)
          zmfa = (zmfa-plude(jl,jk))*zdz
          if ( pqen(jl,jk)+zmfa < 0. ) then
            plude(jl,jk) = plude(jl,jk) + 2.*(pqen(jl,jk)+zmfa)/zdz
          end if
          if ( plude(jl,jk) < 0. ) plude(jl,jk) = 0.
        end if
        if ( .not. ldcum(jl) ) ntm_pmfude_rate(jl,jk) = 0.
        if ( abs(pmfd(jl,jk-1)) < 1.0e-20 ) ntm_pmfdde_rate(jl,jk) = 0.
    end do

      prsfc(jl) = ntm_pmflxr(jl,klev+1)
      pssfc(jl) = ntm_pmflxs(jl,klev+1)

!----------------------------------------------------------------
!*    8.0      update tendencies for t and q in subroutine cudtdq
!----------------------------------------------------------------
      call cudtdqn(klon,klev,itopm2,kctop,ntm_idtop,ldcum,ntm_loddraf, ztmst,paph,zgeoh,pgeo,pten,ntm_ztenh,pqen,ntm_zqenh, &
     & pqsen, ntm_zlglac, &
     & plude,pmfu,pmfd,ntm_zmfus,ntm_zmfds,ntm_zmfuq,ntm_zmfdq,ntm_zmful, ntm_zdmfup,ntm_zdmfdp,ntm_zdpmel,ptte,pqte,pcte, jl)
!----------------------------------------------------------------
!*    9.0      update tendencies for u and u in subroutine cududv
!----------------------------------------------------------------
      if(lmfdudv) then
      do jk = klev-1 , 2 , -1
        ik = jk + 1
          if ( ldcum(jl) ) then
            if ( jk == kcbot(jl) .and. ktype(jl) < 3 ) then
              ikb = ntm_kdpl(jl)
              ntm_zuu(jl,jk) = puen(jl,ikb-1)
              ntm_zvu(jl,jk) = pven(jl,ikb-1)
            else if ( jk == kcbot(jl) .and. ktype(jl) == 3 ) then
              ntm_zuu(jl,jk) = puen(jl,jk-1)
              ntm_zvu(jl,jk) = pven(jl,jk-1)
            end if
            if ( jk < kcbot(jl) .and. jk >= kctop(jl) ) then
            if(momtrans .eq. 1)then
              zfac = 0.
              if ( ktype(jl) == 1 .or. ktype(jl) == 3 ) zfac = 2.
              if ( ktype(jl) == 1 .and. jk <= kctop(jl)+2 ) zfac = 3.
              zerate = pmfu(jl,jk) - pmfu(jl,ik) + &
                (1.+zfac)*ntm_pmfude_rate(jl,jk)
              zderate = (1.+zfac)*ntm_pmfude_rate(jl,jk)
              zmfa = 1./max(cmfcmin,pmfu(jl,jk))
              ntm_zuu(jl,jk) = (ntm_zuu(jl,ik)*pmfu(jl,ik) + &
                zerate*puen(jl,jk)-zderate*ntm_zuu(jl,ik))*zmfa
              ntm_zvu(jl,jk) = (ntm_zvu(jl,ik)*pmfu(jl,ik) + &
                zerate*pven(jl,jk)-zderate*ntm_zvu(jl,ik))*zmfa
            else
              pgf_u = -pgcoef*0.5*(pmfu(jl,ik)*(puen(jl,ik)-puen(jl,jk))+&
                                   pmfu(jl,jk)*(puen(jl,jk)-puen(jl,jk-1)))
              pgf_v = -pgcoef*0.5*(pmfu(jl,ik)*(pven(jl,ik)-pven(jl,jk))+&
                                   pmfu(jl,jk)*(pven(jl,jk)-pven(jl,jk-1)))
              zerate = pmfu(jl,jk) - pmfu(jl,ik) + ntm_pmfude_rate(jl,jk)
              zderate = ntm_pmfude_rate(jl,jk)
              zmfa = 1./max(cmfcmin,pmfu(jl,jk))
              ntm_zuu(jl,jk) = (ntm_zuu(jl,ik)*pmfu(jl,ik) + &
                zerate*puen(jl,jk)-zderate*ntm_zuu(jl,ik)+pgf_u)*zmfa
              ntm_zvu(jl,jk) = (ntm_zvu(jl,ik)*pmfu(jl,ik) + &
                zerate*pven(jl,jk)-zderate*ntm_zvu(jl,ik)+pgf_v)*zmfa
            end if
            end if
          end if
      end do

      if(lmfdd) then
      do jk = 3 , klev
        ik = jk - 1
          if ( ldcum(jl) ) then
            if ( jk == ntm_idtop(jl) ) then
              ntm_zud(jl,jk) = 0.5*(ntm_zuu(jl,jk)+puen(jl,ik))
              ntm_zvd(jl,jk) = 0.5*(ntm_zvu(jl,jk)+pven(jl,ik))
            else if ( jk > ntm_idtop(jl) ) then
              zerate = -pmfd(jl,jk) + pmfd(jl,ik) + ntm_pmfdde_rate(jl,jk)
              zmfa = 1./min(-cmfcmin,pmfd(jl,jk))
              ntm_zud(jl,jk) = (ntm_zud(jl,ik)*pmfd(jl,ik) - &
                zerate*puen(jl,ik)+ntm_pmfdde_rate(jl,jk)*ntm_zud(jl,ik))*zmfa
              ntm_zvd(jl,jk) = (ntm_zvd(jl,ik)*pmfd(jl,ik) - &
                zerate*pven(jl,ik)+ntm_pmfdde_rate(jl,jk)*ntm_zvd(jl,ik))*zmfa
            end if
          end if
      end do
      end if
!   --------------------------------------------------
!   rescale massfluxes for stability in Momentum
!------------------------------------------------------------------------
      ntm_zmfs(jl) = 1.
      do jk = 2 , klev
          if ( ldcum(jl) .and. jk >= kctop(jl)-1 ) then
            zmfmax = (paph(jl,jk)-paph(jl,jk-1))*zcons
            if ( pmfu(jl,jk) > zmfmax .and. jk >= kctop(jl) ) then
              ntm_zmfs(jl) = min(ntm_zmfs(jl),zmfmax/pmfu(jl,jk))
            end if
          end if
      end do
      do jk = 1 , klev
          ntm_zmfuus(jl,jk) = pmfu(jl,jk)
          ntm_zmfdus(jl,jk) = pmfd(jl,jk)
          if ( ldcum(jl) .and. jk >= kctop(jl)-1 ) then
            ntm_zmfuus(jl,jk) = pmfu(jl,jk)*ntm_zmfs(jl)
            ntm_zmfdus(jl,jk) = pmfd(jl,jk)*ntm_zmfs(jl)
          end if
      end do
!*  9.1          update u and v in subroutine cududvn
!-------------------------------------------------------------------
     do jk = 1 , klev
          ntm_ztenu(jl,jk) = pvom(jl,jk)
          ntm_ztenv(jl,jk) = pvol(jl,jk)
      end do

      call cududvn(klon,klev,itopm2,ktype,kcbot,kctop, ldcum,ztmst,paph,puen,pven,ntm_zmfuus,ntm_zmfdus,ntm_zuu, ntm_zud, &
     & ntm_zvu,ntm_zvd,pvom,pvol, &
     & jl)

!  calculate KE dissipation
        ntm_zsum12(jl) = 0.
        ntm_zsum22(jl) = 0.
        do jk = 1 , klev
            ntm_zuv2(jl,jk) = 0.
            if ( ldcum(jl) .and. jk >= kctop(jl)-1 ) then
              zdz = (paph(jl,jk+1)-paph(jl,jk))
              zduten = pvom(jl,jk) - ntm_ztenu(jl,jk)
              zdvten = pvol(jl,jk) - ntm_ztenv(jl,jk)
              ntm_zuv2(jl,jk) = sqrt(zduten**2+zdvten**2)
              ntm_zsum22(jl) = ntm_zsum22(jl) + ntm_zuv2(jl,jk)*zdz
              ntm_zsum12(jl) = ntm_zsum12(jl) - &
                (puen(jl,jk)*zduten+pven(jl,jk)*zdvten)*zdz
            end if
        end do
        do jk = 1 , klev
            if ( ldcum(jl) .and. jk>=kctop(jl)-1 ) then
              ztdis = rcpd*ntm_zsum12(jl)*ntm_zuv2(jl,jk)/max(1.e-15,ntm_zsum22(jl))
              ptte(jl,jk) = ptte(jl,jk) + ztdis
            end if
        end do

      end if

!----------------------------------------------------------------------
!*   10.           IN CASE THAT EITHER DEEP OR SHALLOW IS SWITCHED OFF
! NEED TO SET SOME VARIABLES A POSTERIORI TO ZERO
! ---------------------------------------------------
    if ( .not. lmfscv .or. .not. lmfpen ) then
      do jk = 2 , klev
          if ( ntm_llo2(jl) .and. jk >= kctop(jl)-1 ) then
            ptu(jl,jk) = pten(jl,jk)
            pqu(jl,jk) = pqen(jl,jk)
            plu(jl,jk) = 0.
            ntm_pmfude_rate(jl,jk) = 0.
            ntm_pmfdde_rate(jl,jk) = 0.
          end if
      end do
        if ( ntm_llo2(jl) ) then
          kctop(jl) = klev - 1
          kcbot(jl) = klev - 1
        end if
    end if

      return
      end subroutine cumastrn_d

!**********************************************
!    level 3  subroutine cuinin
!**********************************************
!
      subroutine cuinin(klon, klev, klevp1, klevm1, pten, pqen, pqsen, puen, pven, pverv, pgeo, paph, pgeoh, ptenh, pqenh, &
     & pqsenh, klwmin, ptu, pqu, ptd, pqd, puu, pvu, pud, pvd, pmfu, pmfd, pmfus, pmfds, pmfuq, pmfdq, pdmfup, pdmfdp, &
     & pdpmel, plu, plude, klab, jl)
!$acc routine seq
      implicit none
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

!--- input arguments:
      integer,intent(in):: klon,klev,klevp1,klevm1

      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqen,pqsen,puen,pven
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pgeo,pverv
      real(kind=kind_phys),intent(in),dimension(klon,klev+1):: paph,pgeoh

!--- output arguments:
      integer,intent(out),dimension(klon):: klwmin
      integer,intent(out),dimension(klon,klev):: klab

      real(kind=kind_phys),intent(out),dimension(klon,klev):: ptenh,pqenh,pqsenh
      real(kind=kind_phys),intent(out),dimension(klon,klev):: ptu,ptd,pqu,pqd,plu
      real(kind=kind_phys),intent(out),dimension(klon,klev):: puu,pud,pvu,pvd

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pmfu,pmfd,pmfus,pmfds,pmfuq,pmfdq
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pdmfup,pdmfdp,plude,pdpmel

!--- local variables and arrays:
      integer :: jk
      integer::  icall,ik
      real(kind=kind_phys):: zzs
      integer,intent(in):: jl

!------------------------------------------------------------
!*    1.       specify large scale parameters at half levels
!*             adjust temperature fields if staticly unstable
!*             find level of maximum vertical velocity
! -----------------------------------------------------------
      do jk=2,klev
        ptenh(jl,jk)=(max(cpd*pten(jl,jk-1)+pgeo(jl,jk-1), &
     &             cpd*pten(jl,jk)+pgeo(jl,jk))-pgeoh(jl,jk))*rcpd
        pqenh(jl,jk) = pqen(jl,jk-1)
        pqsenh(jl,jk)= pqsen(jl,jk-1)
        nti_zph(jl)=paph(jl,jk)
        nti_loflag(jl)=.true.

      if ( jk >= klev-1 .or. jk < 2 ) cycle
      ik=jk
      icall=0
      call cuadjtqn(klon,klev,ik,nti_zph,ptenh,pqsenh,nti_loflag,icall, jl)
        pqenh(jl,jk)=min(pqen(jl,jk-1),pqsen(jl,jk-1)) &
     &            +(pqsenh(jl,jk)-pqsen(jl,jk-1))
        pqenh(jl,jk)=max(pqenh(jl,jk),0.)
      end do

        ptenh(jl,klev)=(cpd*pten(jl,klev)+pgeo(jl,klev)- &
     &                pgeoh(jl,klev))*rcpd
        pqenh(jl,klev)=pqen(jl,klev)
        ptenh(jl,1)=pten(jl,1)
        pqenh(jl,1)=pqen(jl,1)
        klwmin(jl)=klev
        nti_zwmax(jl)=0.

      do jk=klevm1,2,-1
        zzs=max(cpd*ptenh(jl,jk)+pgeoh(jl,jk), &
     &        cpd*ptenh(jl,jk+1)+pgeoh(jl,jk+1))
        ptenh(jl,jk)=(zzs-pgeoh(jl,jk))*rcpd
      end do

      do jk=klev,3,-1
        if(pverv(jl,jk).lt.nti_zwmax(jl)) then
           nti_zwmax(jl)=pverv(jl,jk)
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
      klab(jl,jk)=0
      end do
      return
      end subroutine cuinin

!---------------------------------------------------------
!  level 3 subroutines
!--------------------------------------------------------
      subroutine cutypen(klon, klev, klevp1, klevm1, pqen, ptenh, pqenh, pqsenh, pgeoh, paph, hfx, qfx, pgeo, pqsen, pap, &
     & pten, lndj, cutu, cuqu, culab, ldcum, cubot, cutop, ktype, wbase, culu, kdpl, jl)
!$acc routine seq
!      zhang & wang      iprc           2011-2013
!***purpose.
!   --------
!          to produce first guess updraught for cu-parameterizations
!          calculates condensation level, and sets updraught base variables and
!          first guess cloud type
!***interface
!   ---------
!          this routine is called from *cumastr*.
!          input are environm. values of t,q,p,phi at half levels.
!          it returns cloud types as follows;
!                 ktype=1 for deep cumulus
!                 ktype=2 for shallow cumulus
!***method.
!  --------
!          based on a simplified updraught equation
!            partial(hup)/partial(z)=eta(h - hup)
!            eta is the entrainment rate for test parcel
!            h stands for dry static energy or the total water specific humidity
!            references: christian jakob, 2003: a new subcloud model for
!            mass-flux convection schemes
!                        influence on triggering, updraft properties, and model
!                        climate, mon.wea.rev.
!                        131, 2765-2778
!            and
!                        ifs documentation - cy36r1,cy38r1
!***input variables:
!       ptenh [ztenh] - environment temperature on half levels. (cuini)
!       pqenh [zqenh] - env. specific humidity on half levels. (cuini)
!       pgeoh [zgeoh] - geopotential on half levels, (mssflx)
!       paph - pressure of half levels. (mssflx)
!       rho  - density of the lowest model level
!       qfx  - net upward moisture flux at the surface (kg/m^2/s)
!       hfx  - net upward heat flux at the surface (w/m^2)
!***variables output by cutype:
!       ktype - convection type - 1: penetrative  (cumastr)
!                                 2: stratocumulus (cumastr)
!                                 3: mid-level  (cuasc)
!       information for updraft parcel (ptu,pqu,plu,kcbot,klab,kdpl...)
! ----------------------------------------------------------------
!-------------------------------------------------------------------
      implicit none
!-------------------------------------------------------------------

!--- input arguments:
      integer,intent(in):: klon,klev,klevp1,klevm1
      integer,intent(in),dimension(klon):: lndj

      real(kind=kind_phys),intent(in),dimension(klon):: qfx,hfx
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pap,pgeo
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqen,pqsen
      real(kind=kind_phys),intent(in),dimension(klon,klev):: ptenh,pqenh,pqsenh
      real(kind=kind_phys),intent(in),dimension(klon,klevp1):: paph,pgeoh

!--- output arguments:
      logical,intent(out),dimension(klon):: ldcum

      integer,intent(out),dimension(klon):: ktype
      integer,intent(out),dimension(klon):: cubot,cutop,kdpl
      integer,intent(out),dimension(klon,klev):: culab

      real(kind=kind_phys),intent(out),dimension(klon):: wbase
      real(kind=kind_phys),intent(out),dimension(klon,klev):: cutu,cuqu,culu

!--- local variables and arrays:
      logical:: needreset

      integer :: jk, ik, icall, levels
      integer:: nk,is,ikb,ikt
      integer:: nzlo,nzhi

      real(kind=kind_phys):: rho,part1,part2,root,conw,deltt,deltq
      real(kind=kind_phys):: zz,zdken,zdq
      real(kind=kind_phys):: fscale,crirh1,pp
      real(kind=kind_phys):: atop1,atop2,abot
      real(kind=kind_phys):: tmix,zmix,qmix,pmix
      real(kind=kind_phys):: zlglac,dp
      real(kind=kind_phys):: zqsu,zcor,zdp,zesdp,zalfaw,zfacw,zfaci,zfac,zdsdp,zdqsdt,zdtdp
      real(kind=kind_phys):: zpdifftop, zpdiffbot

      integer,intent(in):: jl

!--------------------------------------------------------------
        ntt_kcbot(jl)=klev
        ntt_kctop(jl)=klev
        kdpl(jl) =klev
        ktype(jl)=0
        wbase(jl)=0.
        ldcum(jl)=.false.

!-----------------------------------------------------------
! let's do test,and check the shallow convection first
! the first level is klev
! define deltat and deltaq
!-----------------------------------------------------------
      do jk=1,klev
          ntt_plu(jl,jk)=culu(jl,jk)  ! parcel liquid water
          ntt_ptu(jl,jk)=cutu(jl,jk)  ! parcel temperature
          ntt_pqu(jl,jk)=cuqu(jl,jk)  ! parcel specific humidity
          ntt_klab(jl,jk)=culab(jl,jk)
           ntt_dh(jl,jk)=0.0  ! parcel dry static energy
         ntt_dhen(jl,jk)=0.0  ! environment dry static energy
          ntt_kup(jl,jk)=0.0  ! updraught kinetic energy for parcel
         ntt_vptu(jl,jk)=0.0  ! parcel virtual temperature considering water-loading
         ntt_vten(jl,jk)=0.0  ! environment virtual temperature
         ntt_zbuo(jl,jk)=0.0  ! parcel buoyancy
         ntt_abuoy(jl,jk)=0.0
      end do

         ntt_zqold(jl) = 0.
         ntt_lldcum(jl) = .false.
         ntt_loflag(jl) = .true.

! check the levels from lowest level to second top level
      do jk=klevm1,2,-1

! define the variables at the first level
      if(jk .eq. klevm1) then
        rho=pap(jl,klev)/ &
     &         (rd*(pten(jl,klev)*(1.+vtmpc1*pqen(jl,klev))))
        part1 = 1.5*0.4*pgeo(jl,klev)/ &
     &              (rho*pten(jl,klev))
        part2 = -hfx(jl)*rcpd-vtmpc1*pten(jl,klev)*qfx(jl)
        root  = 0.001-part1*part2
        if(part2 .lt. 0.) then
           conw  = 1.2*(root)**t13
           deltt = max(1.5*hfx(jl)/(rho*cpd*conw),0.)
           deltq = max(1.5*qfx(jl)/(rho*conw),0.)
           ntt_kup(jl,klev) = 0.5*(conw**2)
           ntt_pqu(jl,klev)= pqenh(jl,klev) + deltq
          ntt_dhen(jl,klev)= pgeoh(jl,klev) + ptenh(jl,klev)*cpd
           ntt_dh(jl,klev) = ntt_dhen(jl,klev)  + deltt*cpd
          ntt_ptu(jl,klev) = (ntt_dh(jl,klev)-pgeoh(jl,klev))*rcpd
          ntt_vptu(jl,klev)=ntt_ptu(jl,klev)*(1.+vtmpc1*ntt_pqu(jl,klev))
          ntt_vten(jl,klev)=ptenh(jl,klev)*(1.+vtmpc1*pqenh(jl,klev))
          ntt_zbuo(jl,klev)=(ntt_vptu(jl,klev)-ntt_vten(jl,klev))/ntt_vten(jl,klev)
          ntt_klab(jl,klev) = 1
        else
          ntt_loflag(jl) = .false.
        end if
      end if

      is=0
         if(ntt_loflag(jl))then
            is=is+1
         endif
      if(is.eq.0) exit

! the next levels, we use the variables at the first level as initial values
      if(ntt_loflag(jl)) then
        ntt_eta(jl) = 0.8/(pgeo(jl,jk)*zrg)+2.e-4
        ntt_dz(jl)  = (pgeoh(jl,jk)-pgeoh(jl,jk+1))*zrg
        ntt_coef(jl)= 0.5*ntt_eta(jl)*ntt_dz(jl)
        ntt_dhen(jl,jk) = pgeoh(jl,jk) + cpd*ptenh(jl,jk)
        ntt_dh(jl,jk) = (ntt_coef(jl)*(ntt_dhen(jl,jk+1)+ntt_dhen(jl,jk))&
     &              +(1.-ntt_coef(jl))*ntt_dh(jl,jk+1))/(1.+ntt_coef(jl))
        ntt_pqu(jl,jk) =(ntt_coef(jl)*(pqenh(jl,jk+1)+pqenh(jl,jk))&
     &              +(1.-ntt_coef(jl))*ntt_pqu(jl,jk+1))/(1.+ntt_coef(jl))
        ntt_ptu(jl,jk) = (ntt_dh(jl,jk)-pgeoh(jl,jk))*rcpd
        ntt_zqold(jl) = ntt_pqu(jl,jk)
        ntt_zph(jl)=paph(jl,jk)
      end if
! check if the parcel is saturated
      ik=jk
      icall=1
      call cuadjtqn(klon,klev,ik,ntt_zph,ntt_ptu,ntt_pqu,ntt_loflag,icall, jl)
        if( ntt_loflag(jl) ) then
          zdq = max((ntt_zqold(jl) - ntt_pqu(jl,jk)),0.)
          ntt_plu(jl,jk) = ntt_plu(jl,jk+1) + zdq
          zlglac=zdq*((1.-foealfa(ntt_ptu(jl,jk))) - &
                      (1.-foealfa(ntt_ptu(jl,jk+1))))
          ntt_plu(jl,jk) = min(ntt_plu(jl,jk),5.e-3)
          ntt_dh(jl,jk) =  pgeoh(jl,jk) + cpd*(ntt_ptu(jl,jk)+ralfdcp*zlglac)
! compute the updraft speed
          ntt_vptu(jl,jk) = ntt_ptu(jl,jk)*(1.+vtmpc1*ntt_pqu(jl,jk)-ntt_plu(jl,jk))+&
                        ralfdcp*zlglac
          ntt_vten(jl,jk) = ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))
          ntt_zbuo(jl,jk) = (ntt_vptu(jl,jk) - ntt_vten(jl,jk))/ntt_vten(jl,jk)
          ntt_abuoy(jl,jk)=(ntt_zbuo(jl,jk)+ntt_zbuo(jl,jk+1))*0.5*g
          atop1 = 1.0 - 2.*ntt_coef(jl)
          atop2 = 2.0*ntt_dz(jl)*ntt_abuoy(jl,jk)
          abot =  1.0 + 2.*ntt_coef(jl)
          ntt_kup(jl,jk)  = (atop1*ntt_kup(jl,jk+1) + atop2) / abot

! let's find the exact cloud base
         if ( ntt_plu(jl,jk) > 0. .and. ntt_klab(jl,jk+1) == 1 ) then
              ik = jk + 1
              zqsu = foeewm(ntt_ptu(jl,ik))/paph(jl,ik)
              zqsu = min(0.5,zqsu)
              zcor = 1./(1.-vtmpc1*zqsu)
              zqsu = zqsu*zcor
              zdq = min(0.,ntt_pqu(jl,ik)-zqsu)
              zalfaw = foealfa(ntt_ptu(jl,ik))
              zfacw = c5les/((ntt_ptu(jl,ik)-c4les)**2)
              zfaci = c5ies/((ntt_ptu(jl,ik)-c4ies)**2)
              zfac = zalfaw*zfacw + (1.-zalfaw)*zfaci
              zesdp = foeewm(ntt_ptu(jl,ik))/paph(jl,ik)
              zcor = 1./(1.-vtmpc1*zesdp)
              zdqsdt = zfac*zcor*zqsu
              zdtdp = rd*ntt_ptu(jl,ik)/(cpd*paph(jl,ik))
              zdp = zdq/(zdqsdt*zdtdp)
              ntt_zcbase(jl) = paph(jl,ik) + zdp
! chose nearest half level as cloud base (jk or jk+1)
              zpdifftop = ntt_zcbase(jl) - paph(jl,jk)
              zpdiffbot = paph(jl,jk+1) - ntt_zcbase(jl)
              if ( zpdifftop > zpdiffbot .and. ntt_kup(jl,jk+1) > 0. ) then
                ikb = min(klev-1,jk+1)
                ntt_klab(jl,ikb) = 2
                ntt_klab(jl,jk) = 2
                ntt_kcbot(jl) = ikb
                ntt_plu(jl,jk+1) = 1.0e-8
              else if ( zpdifftop <= zpdiffbot .and.ntt_kup(jl,jk) > 0. ) then
                ntt_klab(jl,jk) = 2
                ntt_kcbot(jl) = jk
              end if
          end if

          if(ntt_kup(jl,jk) .lt. 0.)then
            ntt_loflag(jl) = .false.
            if(ntt_plu(jl,jk+1) .gt. 0.) then
              ntt_kctop(jl) = jk
              ntt_lldcum(jl) = .true.
            else
              ntt_lldcum(jl) = .false.
            end if
          else 
            if(ntt_plu(jl,jk) .gt. 0.)then
              ntt_klab(jl,jk)=2
            else
              ntt_klab(jl,jk)=1
            end if
          end if
        end if

      end do ! end all the levels

        ikb = ntt_kcbot(jl)
        ikt = ntt_kctop(jl)
        if(paph(jl,ikb) - paph(jl,ikt) > zdnoprc) ntt_lldcum(jl) = .false.
        if(ntt_lldcum(jl)) then
            ktype(jl) = 2
            ldcum(jl) = .true.
            wbase(jl) = sqrt(max(2.*ntt_kup(jl,ikb),0.))
            cubot(jl) = ikb
            cutop(jl) = ikt
            kdpl(jl)  = klev
        else
            cutop(jl) = -1
            cubot(jl) = -1
            kdpl(jl)  = klev - 1
            ldcum(jl) = .false.
            wbase(jl) = 0.
        end if

      do jk=klev,1,-1
           ikt = ntt_kctop(jl)
           if(jk .ge. ikt)then
             culab(jl,jk) = ntt_klab(jl,jk)
             cutu(jl,jk)  = ntt_ptu(jl,jk)
             cuqu(jl,jk)  = ntt_pqu(jl,jk)
             culu(jl,jk)  = ntt_plu(jl,jk)
           end if
      end do

!-----------------------------------------------------------
! next, let's check the deep convection
! the first level is klevm1-1
! define deltat and deltaq
!----------------------------------------------------------
! we check the parcel starting level by level
! assume the mix-layer is 60hPa
      deltt = 0.2
      deltq = 1.0e-4
        ntt_deepflag(jl) = .false.

      do jk=klev,1,-1
         if((paph(jl,klev+1)-paph(jl,jk)) .lt. 350.e2) ntt_itoppacel(jl) = jk
      end do

      do levels=klevm1-1,klev/2+1,-1 ! loop starts
! NTK_opt C1: loflag below is false from here on (deepflag is sticky, levels decreases); such an iteration exits its
! level loop at once and only rewrites cutypen locals that are dead at return, so leave the loop
        if ( ntt_deepflag(jl) .or. levels < ntt_itoppacel(jl) ) exit
! NTK_opt C1: exact-state lazy zeroing: all levels in the first iteration (the shallow test filled them), afterwards only
! the levels the previous iteration wrote ([jk at its exit, levels+1]); every other level is still 0 from before
        if ( levels == klevm1-1 ) then
          nzlo = 1
          nzhi = klev
        end if
        do jk=nzlo,nzhi
             ntt_plu(jl,jk)=0.0  ! parcel liquid water
             ntt_ptu(jl,jk)=0.0  ! parcel temperature
             ntt_pqu(jl,jk)=0.0  ! parcel specific humidity
             ntt_dh(jl,jk)=0.0   ! parcel dry static energy
             ntt_dhen(jl,jk)=0.0  ! environment dry static energy
             ntt_kup(jl,jk)=0.0   ! updraught kinetic energy for parcel
             ntt_vptu(jl,jk)=0.0  ! parcel virtual temperature consideringwater-loading
             ntt_vten(jl,jk)=0.0  ! environment virtual temperature
             ntt_abuoy(jl,jk)=0.0
             ntt_zbuo(jl,jk)=0.0
             ntt_klab(jl,jk)=0
        end do

           ntt_kcbot(jl)    =  levels
           ntt_kctop(jl)    =  levels
           ntt_zqold(jl)    = 0.
           ntt_lldcum(jl)   = .false.
           ntt_resetflag(jl)= .false.
           ntt_loflag(jl)   = (.not. ntt_deepflag(jl)) .and. (levels.ge.ntt_itoppacel(jl))

! start the inner loop to search the deep convection points
      do jk=levels,2,-1
        is=0
         if(ntt_loflag(jl))then
            is=is+1
         endif
        if(is.eq.0) exit

! define the variables at the departure level
        if(jk .eq. levels) then
          if(ntt_loflag(jl)) then
            if((paph(jl,klev+1)-paph(jl,jk)) < 60.e2) then
              tmix=0.
              qmix=0.
              zmix=0.
              pmix=0.
              do nk=jk+2,jk,-1
              if(pmix < 50.e2) then
                dp = paph(jl,nk) - paph(jl,nk-1)
                tmix=tmix+dp*ptenh(jl,nk)
                qmix=qmix+dp*pqenh(jl,nk)
                zmix=zmix+dp*pgeoh(jl,nk)
                pmix=pmix+dp
              end if
              end do
              tmix=tmix/pmix
              qmix=qmix/pmix
              zmix=zmix/pmix
            else
              tmix=ptenh(jl,jk+1)
              qmix=pqenh(jl,jk+1)
              zmix=pgeoh(jl,jk+1)
            end if

            ntt_pqu(jl,jk+1) = qmix + deltq
            ntt_dhen(jl,jk+1)= zmix + tmix*cpd
            ntt_dh(jl,jk+1)  = ntt_dhen(jl,jk+1) + deltt*cpd
            ntt_ptu(jl,jk+1) = (ntt_dh(jl,jk+1)-pgeoh(jl,jk+1))*rcpd
            ntt_kup(jl,jk+1) = 0.5
            ntt_klab(jl,jk+1)= 1
            ntt_vptu(jl,jk+1)=ntt_ptu(jl,jk+1)*(1.+vtmpc1*ntt_pqu(jl,jk+1))
            ntt_vten(jl,jk+1)=ptenh(jl,jk+1)*(1.+vtmpc1*pqenh(jl,jk+1))
            ntt_zbuo(jl,jk+1)=(ntt_vptu(jl,jk+1)-ntt_vten(jl,jk+1))/ntt_vten(jl,jk+1)
          end if
        end if

! the next levels, we use the variables at the first level as initial values
           if(ntt_loflag(jl)) then
! define the fscale
             fscale = min(1.,(pqsen(jl,jk)/pqsen(jl,levels))**3)
             ntt_eta(jl) = 1.75e-3*fscale
             ntt_dz(jl)  = (pgeoh(jl,jk)-pgeoh(jl,jk+1))*zrg
             ntt_coef(jl)= 0.5*ntt_eta(jl)*ntt_dz(jl)
             ntt_dhen(jl,jk) = pgeoh(jl,jk) + cpd*ptenh(jl,jk)
             ntt_dh(jl,jk) = (ntt_coef(jl)*(ntt_dhen(jl,jk+1)+ntt_dhen(jl,jk))&
     &              +(1.-ntt_coef(jl))*ntt_dh(jl,jk+1))/(1.+ntt_coef(jl))
             ntt_pqu(jl,jk) =(ntt_coef(jl)*(pqenh(jl,jk+1)+pqenh(jl,jk))&
     &              +(1.-ntt_coef(jl))*ntt_pqu(jl,jk+1))/(1.+ntt_coef(jl))
             ntt_ptu(jl,jk) = (ntt_dh(jl,jk)-pgeoh(jl,jk))*rcpd
             ntt_zqold(jl) = ntt_pqu(jl,jk)
             ntt_zph(jl)=paph(jl,jk)
           end if
! check if the parcel is saturated
        ik=jk
        icall=1
      call cuadjtqn(klon,klev,ik,ntt_zph,ntt_ptu,ntt_pqu,ntt_loflag,icall, jl)

        if( ntt_loflag(jl) ) then
          zdq = max((ntt_zqold(jl) - ntt_pqu(jl,jk)),0.)
          ntt_plu(jl,jk) = ntt_plu(jl,jk+1) + zdq
          zlglac=zdq*((1.-foealfa(ntt_ptu(jl,jk))) - &
                      (1.-foealfa(ntt_ptu(jl,jk+1))))
          ntt_plu(jl,jk) = 0.5*ntt_plu(jl,jk)
          ntt_dh(jl,jk) =  pgeoh(jl,jk) + cpd*(ntt_ptu(jl,jk)+ralfdcp*zlglac)
! compute the updraft speed
          ntt_vptu(jl,jk) = ntt_ptu(jl,jk)*(1.+vtmpc1*ntt_pqu(jl,jk)-ntt_plu(jl,jk))+&
                        ralfdcp*zlglac
          ntt_vten(jl,jk) = ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))
          ntt_zbuo(jl,jk) = (ntt_vptu(jl,jk) - ntt_vten(jl,jk))/ntt_vten(jl,jk)
          ntt_abuoy(jl,jk)=(ntt_zbuo(jl,jk)+ntt_zbuo(jl,jk+1))*0.5*g
          atop1 = 1.0 - 2.*ntt_coef(jl)
          atop2 = 2.0*ntt_dz(jl)*ntt_abuoy(jl,jk)
          abot =  1.0 + 2.*ntt_coef(jl)
          ntt_kup(jl,jk)  = (atop1*ntt_kup(jl,jk+1) + atop2) / abot
! let's find the exact cloud base
          if ( ntt_plu(jl,jk) > 0. .and. ntt_klab(jl,jk+1) == 1 ) then
              ik = jk + 1
              zqsu = foeewm(ntt_ptu(jl,ik))/paph(jl,ik)
              zqsu = min(0.5,zqsu)
              zcor = 1./(1.-vtmpc1*zqsu)
              zqsu = zqsu*zcor
              zdq = min(0.,ntt_pqu(jl,ik)-zqsu)
              zalfaw = foealfa(ntt_ptu(jl,ik))
              zfacw = c5les/((ntt_ptu(jl,ik)-c4les)**2)
              zfaci = c5ies/((ntt_ptu(jl,ik)-c4ies)**2)
              zfac = zalfaw*zfacw + (1.-zalfaw)*zfaci
              zesdp = foeewm(ntt_ptu(jl,ik))/paph(jl,ik)
              zcor = 1./(1.-vtmpc1*zesdp)
              zdqsdt = zfac*zcor*zqsu
              zdtdp = rd*ntt_ptu(jl,ik)/(cpd*paph(jl,ik))
              zdp = zdq/(zdqsdt*zdtdp)
              ntt_zcbase(jl) = paph(jl,ik) + zdp
! chose nearest half level as cloud base (jk or jk+1)
              zpdifftop = ntt_zcbase(jl) - paph(jl,jk)
              zpdiffbot = paph(jl,jk+1) - ntt_zcbase(jl)
              if ( zpdifftop > zpdiffbot .and. ntt_kup(jl,jk+1) > 0. ) then
                ikb = min(klev-1,jk+1)
                ntt_klab(jl,ikb) = 2
                ntt_klab(jl,jk) = 2
                ntt_kcbot(jl) = ikb
                ntt_plu(jl,jk+1) = 1.0e-8
              else if ( zpdifftop <= zpdiffbot .and.ntt_kup(jl,jk) > 0. ) then
                ntt_klab(jl,jk) = 2
                ntt_kcbot(jl) = jk
              end if
          end if

          if(ntt_kup(jl,jk) .lt. 0.)then
            ntt_loflag(jl) = .false.
            if(ntt_plu(jl,jk+1) .gt. 0.) then
              ntt_kctop(jl) = jk
              ntt_lldcum(jl) = .true.
            else
              ntt_lldcum(jl) = .false.
            end if
          else
            if(ntt_plu(jl,jk) .gt. 0.)then
              ntt_klab(jl,jk)=2
            else
              ntt_klab(jl,jk)=1
            end if
          end if
        end if

      end do ! end all the levels
! NTK_opt C1: this iteration wrote the 11 parcel arrays only at levels jk..levels+1 (jk = level where the loop exited)
      nzlo = max(1,jk)
      nzhi = min(klev,levels+1)

      needreset = .false.
        ikb = ntt_kcbot(jl)
        ikt = ntt_kctop(jl)
        if(paph(jl,ikb) - paph(jl,ikt) < zdnoprc) ntt_lldcum(jl) = .false.
        if(ntt_lldcum(jl)) then
         ktype(jl)    = 1
         ldcum(jl)    = .true.
         ntt_deepflag(jl) = .true.
         wbase(jl)    = sqrt(max(2.*ntt_kup(jl,ikb),0.))
         cubot(jl)    = ikb
         cutop(jl)    = ikt
         kdpl(jl)     = levels+1
         needreset    = .true.
         ntt_resetflag(jl)= .true.
        end if

      if(needreset) then
      do jk=klev,1,-1
          if(ntt_resetflag(jl)) then
            ikt = ntt_kctop(jl)
            ikb = kdpl(jl)
            if(jk .le. ikb .and. jk .ge. ikt )then
             culab(jl,jk) = ntt_klab(jl,jk)
             cutu(jl,jk)  = ntt_ptu(jl,jk)
             cuqu(jl,jk)  = ntt_pqu(jl,jk)
             culu(jl,jk)  = ntt_plu(jl,jk)
            else
             culab(jl,jk) = 1
             cutu(jl,jk)  = ptenh(jl,jk)
             cuqu(jl,jk)  = pqenh(jl,jk)
             culu(jl,jk)  = 0.
            end if
            if ( jk .lt. ikt ) culab(jl,jk) = 0
          end if
      end do
      end if

      end do ! end all cycles

      return
      end subroutine cutypen

!-----------------------------------------------------------------
!    level 3 subroutines 'cuascn'
!-----------------------------------------------------------------
      subroutine cuascn(klon, klev, klevp1, klevm1, ptenh, pqenh, puen, pven, pten, pqen, pqsen, pgeo, pgeoh, pap, paph, &
     & pqte, pverv, klwmin, ldcum, phcbase, ktype, klab, ptu, pqu, plu, puu, pvu, pmfu, pmfub, pmfus, pmfuq, pmful, plude, &
     & pdmfup, kcbot, kctop, kctop0, kcum, ztmst, pqsenh, plglac, lndj, wup, wbase, kdpl, pmfude_rate, jl)
!$acc routine seq

      implicit none
!     this routine does the calculations for cloud ascents
!     for cumulus parameterization
!     m.tiedtke         e.c.m.w.f.     7/86 modif.  12/89
!     y.wang            iprc           11/01 modif.
!     c.zhang           iprc           05/12 modif.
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
!          *cuadjtqn* adjust t and q due to condensation in ascent
!          *cuentrn*  calculate entrainment/detrainment rates
!          *cubasmcn* calculate cloud base values for midlevel convection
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
!       pmfus [zmfus] - updraft flux of dry static energy. (cubasmc)
!       pmfuq [zmfuq] - updraft flux of specific humidity.
!       pmful [zmful] - updraft flux of cloud liquid water.
!       plude - liquid water returned to environment by detrainment.
!       pdmfup [zmfup] -
!       kcbot - cloud base level. (cubase)
!       kctop - cloud top level
!       kctop0 [ictop0] - estimate of cloud top. (cumastr)
!       kcum [icum] - flag to control the call

!--- input arguments:
      integer,intent(in):: klev,klon,klevp1,klevm1
      integer,intent(in),dimension(klon):: lndj
      integer,intent(in),dimension(klon):: klwmin
      integer,intent(in),dimension(klon):: kdpl

      real(kind=kind_phys),intent(in):: ztmst
      real(kind=kind_phys),intent(in),dimension(klon):: wbase
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqen,pqsen,puen,pven,pqte,pverv
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pap,pgeo
      real(kind=kind_phys),intent(in),dimension(klon,klevp1):: paph,pgeoh

!--- inout arguments:
      logical,intent(inout),dimension(klon):: ldcum

      integer,intent(inout):: kcum
      integer,intent(inout),dimension(klon):: kcbot,kctop,kctop0
      integer,intent(inout),dimension(klon,klev):: klab

      real(kind=kind_phys),intent(inout),dimension(klon):: phcbase
      real(kind=kind_phys),intent(inout),dimension(klon):: pmfub
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptenh,pqenh,pqsenh
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptu,pqu,plu,puu,pvu
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pmfu,pmfus,pmfuq,pmful,plude,pdmfup

!--- output arguments:
      integer,intent(out),dimension(klon):: ktype

      real(kind=kind_phys),intent(out),dimension(klon):: wup
      real(kind=kind_phys),intent(out),dimension(klon,klev):: plglac,pmfude_rate

!--- local variables and arrays:
      logical:: llo2,llo3

      integer :: jk
      integer :: ikb, icum, itopm2, ik, icall, is, jlm

      real(kind=kind_phys):: zcons2,zfacbuo,zprcdgw,z_cwdrag,z_cldmax,z_cwifrac,z_cprc2
      real(kind=kind_phys):: zmftest,zmfmax,zqeen,zseen,zscde,zqude
      real(kind=kind_phys):: zmfusk,zmfuqk,zmfulk
      real(kind=kind_phys):: zbc,zbe,zkedke,zmfun,zwu,zprcon,zdt,zcbf,zzco
      real(kind=kind_phys):: zlcrit,zdfi,zc,zd,zint,zlnew,zvw,zvi,zalfaw,zrold
      real(kind=kind_phys):: zrnew,zz,zdmfeu,zdmfdu,dp
      real(kind=kind_phys):: zfac,zbuoc,zdkbuo,zdken,zvv,zarg,zchange,zxe,zxs,zdshrd
      real(kind=kind_phys):: atop1,atop2,abot

      integer,intent(in):: jl

!--------------------------------
!*    1.       specify parameters
!--------------------------------
      zcons2=3./(g*ztmst)
      zfacbuo = 0.5/(1.+0.5)
      zprcdgw = cprcon*zrg
      z_cldmax = 5.e-3
      z_cwifrac = 0.5
      z_cprc2 = 0.5
      z_cwdrag = (3.0/8.0)*0.506/0.2
!---------------------------------
!     2.        set default values
!---------------------------------
      llo3 = .false.
        nta_zluold(jl)=0.
        wup(jl)=0.
        nta_zdpmean(jl)=0.
        nta_zoentr(jl)=0.
        if(.not.ldcum(jl)) then
          ktype(jl)=0
          kcbot(jl) = -1
          pmfub(jl) = 0.
          pqu(jl,klev) = 0.
        end if

 ! initialize variout quantities
      do jk=1,klev
          if(jk.ne.kcbot(jl)) plu(jl,jk)=0.
          pmfu(jl,jk)=0.
          pmfus(jl,jk)=0.
          pmfuq(jl,jk)=0.
          pmful(jl,jk)=0.
          plude(jl,jk)=0.
          plglac(jl,jk)=0.
          pdmfup(jl,jk)=0.
          nta_zlrain(jl,jk)=0.
          nta_zbuo(jl,jk)=0.
          nta_kup(jl,jk)=0.
          nta_pdmfen(jl,jk) = 0.
          pmfude_rate(jl,jk) = 0.
          if(.not.ldcum(jl).or.ktype(jl).eq.3) klab(jl,jk)=0
          if(.not.ldcum(jl).and.paph(jl,jk).lt.4.e4) kctop0(jl)=jk
      end do

        if ( ktype(jl) == 3 ) ldcum(jl) = .false.
!------------------------------------------------
!     3.0      initialize values at cloud base level
!------------------------------------------------
        kctop(jl)=kcbot(jl)
        if(ldcum(jl)) then
          ikb = kcbot(jl)
          nta_kup(jl,ikb) = 0.5*wbase(jl)**2
          pmfu(jl,ikb) = pmfub(jl)
          pmfus(jl,ikb) = pmfub(jl)*(cpd*ptu(jl,ikb)+pgeoh(jl,ikb))
          pmfuq(jl,ikb) = pmfub(jl)*pqu(jl,ikb)
          pmful(jl,ikb) = pmfub(jl)*plu(jl,ikb)
        end if
!
!-----------------------------------------------------------------
!     4.       do ascent: subcloud layer (klab=1) ,clouds (klab=2)
!              by doing first dry-adiabatic ascent and then
!              by adjusting t,q and l accordingly in *cuadjtqn*,
!              then check for buoyancy and set flags accordingly
!-----------------------------------------------------------------
!
      do jk=klevm1,3,-1
!             specify cloud base values for midlevel convection
!             in *cubasmc* in case there is not already convection
! ---------------------------------------------------------------------
      ik=jk
      call cubasmcn(klon,     klev,     klevm1,   ik,      pten, pqen,     pqsen,    puen,     pven,    pverv, pgeo, &
     & pgeoh,    ldcum,    ktype,   klab,  nta_zlrain, pmfu,     pmfub,    kcbot,    ptu, pqu,      plu,      puu,      pvu, &
     & pmfus, pmfuq,    pmful,    pdmfup, jl)
      is = 0
      jlm = 0
        nta_loflag(jl) = .false.
        nta_zprecip(jl) = 0.
        nta_llo1(jl) = .false.
        is = is + klab(jl,jk+1)
        if ( klab(jl,jk+1) == 0 ) klab(jl,jk) = 0
        if ( (ldcum(jl) .and. klab(jl,jk+1) == 2) .or.   &
             (ktype(jl) == 3 .and. klab(jl,jk+1) == 1) ) then
          nta_loflag(jl) = .true.
          jlm = jlm + 1
        end if
        nta_zph(jl) = paph(jl,jk)
        if ( ktype(jl) == 3 .and. jk == kcbot(jl) ) then
          zmfmax = (paph(jl,jk)-paph(jl,jk-1))*zcons2
          if ( pmfub(jl) > zmfmax ) then
            zfac = zmfmax/pmfub(jl)
            pmfu(jl,jk+1) = pmfu(jl,jk+1)*zfac
            pmfus(jl,jk+1) = pmfus(jl,jk+1)*zfac
            pmfuq(jl,jk+1) = pmfuq(jl,jk+1)*zfac
            pmfub(jl) = zmfmax
          end if
          pmfub(jl)=min(pmfub(jl),zmfmax)
        end if

      if(is.gt.0) llo3 = .true.
!
!*     specify entrainment rates in *cuentr*
! -------------------------------------
      ik=jk
      call cuentrn(klon,klev,ik,kcbot,ldcum,llo3, pgeoh,pmfu,nta_zdmfen,nta_zdmfde, jl)
!
!      do adiabatic ascent for entraining/detraining plume
      if(llo3) then
! -------------------------------------------------------
!
          nta_zqold(jl) = 0.
      if ( jlm > 0 ) then
          nta_zdmfde(jl) = min(nta_zdmfde(jl),0.75*pmfu(jl,jk+1))
          if ( jk == kcbot(jl) ) then
            nta_zoentr(jl) = -1.75e-3*(min(1.,pqen(jl,jk)/pqsen(jl,jk)) - &
                         1.)*(pgeoh(jl,jk)-pgeoh(jl,jk+1))*zrg
            nta_zoentr(jl) = min(0.4,nta_zoentr(jl))*pmfu(jl,jk+1)
          end if
          if ( jk < kcbot(jl) ) then
            zmfmax = (paph(jl,jk)-paph(jl,jk-1))*zcons2
            zxs = max(pmfu(jl,jk+1)-zmfmax,0.)
            wup(jl) = wup(jl) + nta_kup(jl,jk+1)*(pap(jl,jk+1)-pap(jl,jk))
            nta_zdpmean(jl) = nta_zdpmean(jl) + pap(jl,jk+1) - pap(jl,jk)
            nta_zdmfen(jl) = nta_zoentr(jl)
            if ( ktype(jl) >= 2 ) then
              nta_zdmfen(jl) = 2.0*nta_zdmfen(jl)
              nta_zdmfde(jl) = nta_zdmfen(jl)
            end if
            nta_zdmfde(jl) = nta_zdmfde(jl) * &
                         (1.6-min(1.,pqen(jl,jk)/pqsen(jl,jk)))
            zmftest = pmfu(jl,jk+1) + nta_zdmfen(jl) - nta_zdmfde(jl)
            zchange = max(zmftest-zmfmax,0.)
            zxe = max(zchange-zxs,0.)
            nta_zdmfen(jl) = nta_zdmfen(jl) - zxe
            zchange = zchange - zxe
            nta_zdmfde(jl) = nta_zdmfde(jl) + zchange
          end if
          nta_pdmfen(jl,jk) = nta_zdmfen(jl) - nta_zdmfde(jl)
          pmfu(jl,jk) = pmfu(jl,jk+1) + nta_zdmfen(jl) - nta_zdmfde(jl)
          zqeen = pqenh(jl,jk+1)*nta_zdmfen(jl)
          zseen = (cpd*ptenh(jl,jk+1)+pgeoh(jl,jk+1))*nta_zdmfen(jl)
          zscde = (cpd*ptu(jl,jk+1)+pgeoh(jl,jk+1))*nta_zdmfde(jl)
          zqude = pqu(jl,jk+1)*nta_zdmfde(jl)
          plude(jl,jk) = plu(jl,jk+1)*nta_zdmfde(jl)
          zmfusk = pmfus(jl,jk+1) + zseen - zscde
          zmfuqk = pmfuq(jl,jk+1) + zqeen - zqude
          zmfulk = pmful(jl,jk+1) - plude(jl,jk)
          plu(jl,jk) = zmfulk*(1./max(cmfcmin,pmfu(jl,jk)))
          pqu(jl,jk) = zmfuqk*(1./max(cmfcmin,pmfu(jl,jk)))
          ptu(jl,jk) = (zmfusk * &
            (1./max(cmfcmin,pmfu(jl,jk)))-pgeoh(jl,jk))*rcpd
          ptu(jl,jk) = max(100.,ptu(jl,jk))
          ptu(jl,jk) = min(400.,ptu(jl,jk))
          nta_zqold(jl) = pqu(jl,jk)
          nta_zlrain(jl,jk) = nta_zlrain(jl,jk+1)*(pmfu(jl,jk+1)-nta_zdmfde(jl)) * &
                          (1./max(cmfcmin,pmfu(jl,jk)))
          nta_zluold(jl) = plu(jl,jk)
      end if
! reset to environmental values if below departure level
          if ( jk > kdpl(jl) ) then
            ptu(jl,jk) = ptenh(jl,jk)
            pqu(jl,jk) = pqenh(jl,jk)
            plu(jl,jk) = 0.
            nta_zluold(jl) = plu(jl,jk)
          end if
!*             do corrections for moist ascent
!*             by adjusting t,q and l in *cuadjtq*
!------------------------------------------------
      ik=jk
      icall=1
!
      if ( jlm > 0 ) then
      call cuadjtqn(klon,klev,ik,nta_zph,ptu,pqu,nta_loflag,icall, jl)
      end if
! compute the upfraft speed in cloud layer
      if ( jlm > 0 ) then
          if ( pqu(jl,jk) /= nta_zqold(jl) ) then
            plglac(jl,jk) = plu(jl,jk) * &
                           ((1.-foealfa(ptu(jl,jk)))- &
                            (1.-foealfa(ptu(jl,jk+1))))
            ptu(jl,jk) = ptu(jl,jk) + ralfdcp*plglac(jl,jk)
          end if
      end if
      if ( jlm > 0 ) then
          if ( pqu(jl,jk) /= nta_zqold(jl) ) then
            klab(jl,jk) = 2
            plu(jl,jk) = plu(jl,jk) + nta_zqold(jl) - pqu(jl,jk)
            zbc = ptu(jl,jk)*(1.+vtmpc1*pqu(jl,jk)-plu(jl,jk+1) - &
              nta_zlrain(jl,jk+1))
            zbe = ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))
            nta_zbuo(jl,jk) = zbc - zbe
! set flags for the case of midlevel convection
            if ( ktype(jl) == 3 .and. klab(jl,jk+1) == 1 ) then
              if ( nta_zbuo(jl,jk) > -0.5 ) then
                ldcum(jl) = .true.
                kctop(jl) = jk
                nta_kup(jl,jk) = 0.5
              else
                klab(jl,jk) = 0
                pmfu(jl,jk) = 0.
                plude(jl,jk) = 0.
                plu(jl,jk) = 0.
              end if
            end if
            if ( klab(jl,jk+1) == 2 ) then
              if ( nta_zbuo(jl,jk) < 0. ) then
                ptenh(jl,jk) = 0.5*(pten(jl,jk)+pten(jl,jk-1))
                pqenh(jl,jk) = 0.5*(pqen(jl,jk)+pqen(jl,jk-1))
                nta_zbuo(jl,jk) = zbc - ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk))
              end if
              zbuoc = (nta_zbuo(jl,jk) / &
                (ptenh(jl,jk)*(1.+vtmpc1*pqenh(jl,jk)))+nta_zbuo(jl,jk+1) / &
                (ptenh(jl,jk+1)*(1.+vtmpc1*pqenh(jl,jk+1))))*0.5
              zdkbuo = (pgeoh(jl,jk)-pgeoh(jl,jk+1))*zfacbuo*zbuoc
! mixing and "pressure" gradient term in upper troposphere
              if ( nta_zdmfen(jl) > 0. ) then
                zdken = min(1.,(1.+z_cwdrag)*nta_zdmfen(jl) / &
                        max(cmfcmin,pmfu(jl,jk+1)))
              else
                zdken = min(1.,(1.+z_cwdrag)*nta_zdmfde(jl) / &
                        max(cmfcmin,pmfu(jl,jk+1)))
              end if
              nta_kup(jl,jk) = (nta_kup(jl,jk+1)*(1.-zdken)+zdkbuo) / &
                           (1.+zdken)
              if ( nta_zbuo(jl,jk) < 0. ) then
                zkedke = nta_kup(jl,jk)/max(1.e-10,nta_kup(jl,jk+1))
                zkedke = max(0.,min(1.,zkedke))
                zmfun = sqrt(zkedke)*pmfu(jl,jk+1)
                nta_zdmfde(jl) = max(nta_zdmfde(jl),pmfu(jl,jk+1)-zmfun)
                plude(jl,jk) = plu(jl,jk+1)*nta_zdmfde(jl)
                pmfu(jl,jk) = pmfu(jl,jk+1) + nta_zdmfen(jl) - nta_zdmfde(jl)
              end if
              if ( nta_zbuo(jl,jk) > -0.2  ) then
                ikb = kcbot(jl)
                nta_zoentr(jl) = 1.75e-3*(0.3-(min(1.,pqen(jl,jk-1) /    &
                  pqsen(jl,jk-1))-1.))*(pgeoh(jl,jk-1)-pgeoh(jl,jk)) * &
                  zrg*min(1.,pqsen(jl,jk)/pqsen(jl,ikb))**3
                nta_zoentr(jl) = min(0.4,nta_zoentr(jl))*pmfu(jl,jk)
              else
                nta_zoentr(jl) = 0.
              end if
! erase values if below departure level
              if ( jk > kdpl(jl) ) then
                pmfu(jl,jk) = pmfu(jl,jk+1)
                nta_kup(jl,jk) = 0.5
              end if
              if ( nta_kup(jl,jk) > 0. .and. pmfu(jl,jk) > 0. ) then
                kctop(jl) = jk
                nta_llo1(jl) = .true.
              else
                klab(jl,jk) = 0
                pmfu(jl,jk) = 0.
                nta_kup(jl,jk) = 0.
                nta_zdmfde(jl) = pmfu(jl,jk+1)
                plude(jl,jk) = plu(jl,jk+1)*nta_zdmfde(jl)
              end if
! save detrainment rates for updraught
              if ( pmfu(jl,jk+1) > 0. ) pmfude_rate(jl,jk) = nta_zdmfde(jl)
            end if
          else if ( ktype(jl) == 2 .and. pqu(jl,jk) == nta_zqold(jl) ) then
            klab(jl,jk) = 0
            pmfu(jl,jk) = 0.
            nta_kup(jl,jk) = 0.
            nta_zdmfde(jl) = pmfu(jl,jk+1)
            plude(jl,jk) = plu(jl,jk+1)*nta_zdmfde(jl)
            pmfude_rate(jl,jk) = nta_zdmfde(jl)
          end if
      end if

          if ( nta_llo1(jl) ) then
! conversions only proceeds if plu is greater than a threshold liquid water
! content of 0.3 g/kg over water and 0.5 g/kg over land to prevent precipitation
! generation from small water contents.
            if ( lndj(jl).eq.1 ) then
              zdshrd = 5.e-4
            else
              zdshrd = 3.e-4
            end if
            ikb=kcbot(jl)
            if ( plu(jl,jk) > zdshrd )then
              zwu = min(15.0,sqrt(2.*max(0.1,nta_kup(jl,jk+1))))
              zprcon = zprcdgw/(0.75*zwu)
! PARAMETERS FOR BERGERON-FINDEISEN PROCESS (T < -5C)
              zdt = min(rtber-rtice,max(rtber-ptu(jl,jk),0.))
              zcbf = 1. + z_cprc2*sqrt(zdt)
              zzco = zprcon*zcbf
              zlcrit = zdshrd/zcbf
              zdfi = pgeoh(jl,jk) - pgeoh(jl,jk+1)
              zc = (plu(jl,jk)-nta_zluold(jl))
              zarg = (plu(jl,jk)/zlcrit)**2
              if ( zarg < 25.0 ) then
                zd = zzco*(1.-exp(-zarg))*zdfi
              else
                zd = zzco*zdfi
              end if
              zint = exp(-zd)
              zlnew = nta_zluold(jl)*zint + zc/zd*(1.-zint)
              zlnew = max(0.,min(plu(jl,jk),zlnew))
              zlnew = min(z_cldmax,zlnew)
              nta_zprecip(jl) = max(0.,nta_zluold(jl)+zc-zlnew)
              pdmfup(jl,jk) = nta_zprecip(jl)*pmfu(jl,jk)
              nta_zlrain(jl,jk) = nta_zlrain(jl,jk) + nta_zprecip(jl)
              plu(jl,jk) = zlnew
            end if
          end if
          if ( nta_llo1(jl) ) then
            if ( nta_zlrain(jl,jk) > 0. ) then
              zvw = 21.18*nta_zlrain(jl,jk)**0.2
              zvi = z_cwifrac*zvw
              zalfaw = foealfa(ptu(jl,jk))
              zvv = zalfaw*zvw + (1.-zalfaw)*zvi
              zrold = nta_zlrain(jl,jk) - nta_zprecip(jl)
              zc = nta_zprecip(jl)
              zwu = min(15.0,sqrt(2.*max(0.1,nta_kup(jl,jk))))
              zd = zvv/zwu
              zint = exp(-zd)
              zrnew = zrold*zint + zc/zd*(1.-zint)
              zrnew = max(0.,min(nta_zlrain(jl,jk),zrnew))
              nta_zlrain(jl,jk) = zrnew
            end if
          end if
      if ( jlm > 0 ) then
          pmful(jl,jk) = plu(jl,jk)*pmfu(jl,jk)
          pmfus(jl,jk) = (cpd*ptu(jl,jk)+pgeoh(jl,jk))*pmfu(jl,jk)
          pmfuq(jl,jk) = pqu(jl,jk)*pmfu(jl,jk)
      end if
      end if
    end do
!----------------------------------------------------------------------
! 5.       final calculations
! ------------------
       if ( kctop(jl) == -1 ) ldcum(jl) = .false.
        kcbot(jl) = max(kcbot(jl),kctop(jl))
        if ( ldcum(jl) ) then
          wup(jl) = max(1.e-2,wup(jl)/max(1.,nta_zdpmean(jl)))
          wup(jl) = sqrt(2.*wup(jl))
        end if

      return
      end subroutine cuascn
!---------------------------------------------------------
!  level 3 souroutines
!--------------------------------------------------------
      subroutine cudlfsn(klon, klev, kcbot, kctop, lndj, ldcum, ptenh, pqenh, puen, pven, pten, pqsen, pgeo, pgeoh, paph, &
     & ptu, pqu, plu, puu, pvu, pmfub, prfl, ptd, pqd, pud, pvd, pmfd, pmfds, pmfdq, pdmfdp, kdtop, lddraf, jl)
!$acc routine seq

!          this routine calculates level of free sinking for
!          cumulus downdrafts and specifies t,q,u and v values

!          m.tiedtke         e.c.m.w.f.    12/86 modif. 12/89

!          purpose.
!          --------
!          to produce lfs-values for cumulus downdrafts
!          for massflux cumulus parameterization

!          interface
!          ---------
!          this routine is called from *cumastr*.
!          input are environmental values of t,q,u,v,p,phi
!          and updraft values t,q,u and v and also
!          cloud base massflux and cu-precipitation rate.
!          it returns t,q,u and v values and massflux at lfs.
!          method.

!          check for negative buoyancy of air of equal parts of
!          moist environmental air and cloud air.

!     parameter     description                                   units
!     ---------     -----------                                   -----
!     input parameters (integer):

!    *klon*         number of grid points per packet
!    *klev*         number of levels
!    *kcbot*        cloud base level
!    *kctop*        cloud top level

!    input parameters (logical):

!    *lndj*       land sea mask (1 for land)
!    *ldcum*        flag: .true. for convective points

!    input parameters (real):

!    *ptenh*        env. temperature (t+1) on half levels          k
!    *pqenh*        env. spec. humidity (t+1) on half levels     kg/kg
!    *puen*         provisional environment u-velocity (t+1)      m/s
!    *pven*         provisional environment v-velocity (t+1)      m/s
!    *pten*         provisional environment temperature (t+1)       k
!    *pqsen*        environment spec. saturation humidity (t+1)   kg/kg
!    *pgeo*         geopotential                                  m2/s2
!    *pgeoh*        geopotential on half levels                  m2/s2
!    *paph*         provisional pressure on half levels           pa
!    *ptu*          temperature in updrafts                        k
!    *pqu*          spec. humidity in updrafts                   kg/kg
!    *plu*          liquid water content in updrafts             kg/kg
!    *puu*          u-velocity in updrafts                        m/s
!    *pvu*          v-velocity in updrafts                        m/s
!    *pmfub*        massflux in updrafts at cloud base           kg/(m2*s)

!    updated parameters (real):

!    *prfl*         precipitation rate                           kg/(m2*s)

!    output parameters (real):

!    *ptd*          temperature in downdrafts                      k
!    *pqd*          spec. humidity in downdrafts                 kg/kg
!    *pud*          u-velocity in downdrafts                      m/s
!    *pvd*          v-velocity in downdrafts                      m/s
!    *pmfd*         massflux in downdrafts                       kg/(m2*s)
!    *pmfds*        flux of dry static energy in downdrafts       j/(m2*s)
!    *pmfdq*        flux of spec. humidity in downdrafts         kg/(m2*s)
!    *pdmfdp*       flux difference of precip. in downdrafts     kg/(m2*s)

!    output parameters (integer):

!    *kdtop*        top level of downdrafts

!    output parameters (logical):

!    *lddraf*       .true. if downdrafts exist

!          externals
!          ---------
!          *cuadjtq* for calculating wet bulb t and q at lfs
!----------------------------------------------------------------------

      implicit none

!--- input arguments:
      integer,intent(in):: klon
      logical,intent(in),dimension(klon):: ldcum

      integer,intent(in):: klev
      integer,intent(in),dimension(klon):: lndj
      integer,intent(in),dimension(klon):: kcbot,kctop

      real(kind=kind_phys),intent(in),dimension(klon):: pmfub
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqsen,pgeo,puen,pven
      real(kind=kind_phys),intent(in),dimension(klon,klev):: ptenh,pqenh
      real(kind=kind_phys),intent(in),dimension(klon,klev):: ptu,pqu,puu,pvu,plu
      real(kind=kind_phys),intent(in),dimension(klon,klev+1):: pgeoh,paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(klon):: prfl
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pud,pvd

!--- output arguments:
      logical,intent(out),dimension(klon):: lddraf
      integer,intent(out),dimension(klon):: kdtop

      real(kind=kind_phys),intent(out),dimension(klon,klev):: ptd,pqd,pmfd,pmfds,pmfdq,pdmfdp

!--- local variables and arrays:
      integer :: jk
      integer:: is,ik,icall,ike

      real(kind=kind_phys):: zhsk,zttest,zqtest,zbuo,zmftop
      integer,intent(in):: jl

!----------------------------------------------------------------------

!     1.           set default values for downdrafts
!                  ---------------------------------
        lddraf(jl)=.false.
        kdtop(jl)=klev+1
        ntl_ikhsmin(jl)=klev+1
        ntl_zhsmin(jl)=1.e8
!----------------------------------------------------------------------

!     2.           determine level of free sinking:
!                  downdrafts shall start at model level of minimum
!                  of saturation moist static energy or below
!                  respectively

!                  for every point and proceed as follows:

!                    (1) determine level of minimum of hs
!                    (2) determine wet bulb environmental t and q
!                    (3) do mixing with cumulus cloud air
!                    (4) check for negative buoyancy
!                    (5) if buoyancy>0 repeat (2) to (4) for next
!                        level below

!                  the assumption is that air of downdrafts is mixture
!                  of 50% cloud air + 50% environmental air at wet bulb
!                  temperature (i.e. which became saturated due to
!                  evaporation of rain and cloud water)
!                  ----------------------------------------------------
      do jk=3,klev-2
           zhsk=cpd*pten(jl,jk)+pgeo(jl,jk) +  &
     &         foelhm(pten(jl,jk))*pqsen(jl,jk)
           if(zhsk .lt. ntl_zhsmin(jl)) then
              ntl_zhsmin(jl) = zhsk
              ntl_ikhsmin(jl)= jk
           end if
      end do


      ike=klev-3
      do jk=3,ike

!     2.1          calculate wet-bulb temperature and moisture
!                  for environmental air in *cuadjtq*
!                  -------------------------------------------
        is=0
          ntl_ztenwb(jl,jk)=ptenh(jl,jk)
          ntl_zqenwb(jl,jk)=pqenh(jl,jk)
          ntl_zph(jl)=paph(jl,jk)
          ntl_llo2(jl)=ldcum(jl).and.prfl(jl).gt.0..and..not.lddraf(jl).and.   &
     &     (jk.lt.kcbot(jl).and.jk.gt.kctop(jl)).and. jk.ge.ntl_ikhsmin(jl)
          if(ntl_llo2(jl))then
            is=is+1
          endif
        if(is.eq.0) cycle

        ik=jk
        icall=2
      call cuadjtqn( klon, klev, ik, ntl_zph, ntl_ztenwb, ntl_zqenwb, ntl_llo2, icall, jl)

!     2.2          do mixing of cumulus and environmental air
!                  and check for negative buoyancy.
!                  then set values for downdraft at lfs.
!                  ----------------------------------------
          if(ntl_llo2(jl)) then
            zttest=0.5*(ptu(jl,jk)+ntl_ztenwb(jl,jk))
            zqtest=0.5*(pqu(jl,jk)+ntl_zqenwb(jl,jk))
            zbuo=zttest*(1.+vtmpc1  *zqtest)-                    &
     &       ptenh(jl,jk)*(1.+vtmpc1  *pqenh(jl,jk))
            ntl_zcond(jl)=pqenh(jl,jk)-ntl_zqenwb(jl,jk)
            zmftop=-cmfdeps*pmfub(jl)
            if(zbuo.lt.0..and.prfl(jl).gt.10.*zmftop*ntl_zcond(jl)) then
              kdtop(jl)=jk
              lddraf(jl)=.true.
              ptd(jl,jk)=zttest
              pqd(jl,jk)=zqtest
              pmfd(jl,jk)=zmftop
              pmfds(jl,jk)=pmfd(jl,jk)*(cpd*ptd(jl,jk)+pgeoh(jl,jk))
              pmfdq(jl,jk)=pmfd(jl,jk)*pqd(jl,jk)
              pdmfdp(jl,jk-1)=-0.5*pmfd(jl,jk)*ntl_zcond(jl)
              prfl(jl)=prfl(jl)+pdmfdp(jl,jk-1)
            endif
          endif

      enddo

      return
      end subroutine cudlfsn

!---------------------------------------------------------
!  level 3 souroutines
!--------------------------------------------------------
!**********************************************
!       subroutine cuddrafn
!**********************************************
      subroutine cuddrafn(klon, klev, lddraf, ptenh, pqenh, puen, pven, pgeo, pgeoh, paph, prfl, ptd, pqd, pud, pvd, pmfu, &
     & pmfd, pmfds, pmfdq, pdmfdp, pmfdde_rate, jl)
!$acc routine seq

!          this routine calculates cumulus downdraft descent

!          m.tiedtke         e.c.m.w.f.    12/86 modif. 12/89

!          purpose.
!          --------
!          to produce the vertical profiles for cumulus downdrafts
!          (i.e. t,q,u and v and fluxes)

!          interface
!          ---------

!          this routine is called from *cumastr*.
!          input is t,q,p,phi,u,v at half levels.
!          it returns fluxes of s,q and evaporation rate
!          and u,v at levels where downdraft occurs

!          method.
!          --------
!          calculate moist descent for entraining/detraining plume by
!          a) moving air dry-adiabatically to next level below and
!          b) correcting for evaporation to obtain saturated state.

!     parameter     description                                   units
!     ---------     -----------                                   -----
!     input parameters (integer):

!    *klon*         number of grid points per packet
!    *klev*         number of levels

!    input parameters (logical):

!    *lddraf*       .true. if downdrafts exist

!    input parameters (real):

!    *ptenh*        env. temperature (t+1) on half levels          k
!    *pqenh*        env. spec. humidity (t+1) on half levels     kg/kg
!    *puen*         provisional environment u-velocity (t+1)      m/s
!    *pven*         provisional environment v-velocity (t+1)      m/s
!    *pgeo*         geopotential                                  m2/s2
!    *paph*         provisional pressure on half levels           pa
!    *pmfu*         massflux updrafts                           kg/(m2*s)

!    updated parameters (real):

!    *prfl*         precipitation rate                           kg/(m2*s)

!    output parameters (real):

!    *ptd*          temperature in downdrafts                      k
!    *pqd*          spec. humidity in downdrafts                 kg/kg
!    *pud*          u-velocity in downdrafts                      m/s
!    *pvd*          v-velocity in downdrafts                      m/s
!    *pmfd*         massflux in downdrafts                       kg/(m2*s)
!    *pmfds*        flux of dry static energy in downdrafts       j/(m2*s)
!    *pmfdq*        flux of spec. humidity in downdrafts         kg/(m2*s)
!    *pdmfdp*       flux difference of precip. in downdrafts     kg/(m2*s)

!          externals
!          ---------
!          *cuadjtq* for adjusting t and q due to evaporation in
!          saturated descent
!----------------------------------------------------------------------
      implicit none

!--- input arguments:
      integer,intent(in)::klon
      logical,intent(in),dimension(klon):: lddraf

      integer,intent(in)::klev

      real(kind=kind_phys),intent(in),dimension(klon,klev):: ptenh,pqenh,puen,pven
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pgeo,pmfu
      real(kind=kind_phys),intent(in),dimension(klon,klev+1):: pgeoh,paph

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(klon):: prfl
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptd,pqd,pud,pvd
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pmfd,pmfds,pmfdq,pdmfdp

!--- output arguments:
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pmfdde_rate

!--- local variables and arrays:
      logical:: llo1

      integer :: jk
      integer::  is,ik,icall,ike

      real(kind=kind_phys):: zentr,zdz,zzentr,zseen,zqeen,zsdde,zqdde,zdmfdp
      real(kind=kind_phys):: zmfdsk,zmfdqk,zbuo,zrain,zbuoyz,zmfduk,zmfdvk
      integer,intent(in):: jl

!----------------------------------------------------------------------
!     1.           calculate moist descent for cumulus downdraft by
!                     (a) calculating entrainment/detrainment rates,
!                         including organized entrainment dependent on
!                         negative buoyancy and assuming
!                         linear decrease of massflux in pbl
!                     (b) doing moist descent - evaporative cooling
!                         and moistening is calculated in *cuadjtq*
!                     (c) checking for negative buoyancy and
!                         specifying final t,q,u,v and downward fluxes
!                    -------------------------------------------------
        ntd_zoentr(jl)=0.
        ntd_zbuoy(jl)=0.
        ntd_zdmfen(jl)=0.
        ntd_zdmfde(jl)=0.

      do jk=klev,1,-1
         pmfdde_rate(jl,jk) = 0.
         if((paph(jl,klev+1)-paph(jl,jk)).lt. 60.e2) ntd_itopde(jl) = jk
      end do

      do jk=3,klev
        is=0
          ntd_zph(jl)=paph(jl,jk)
          ntd_llo2(jl)=lddraf(jl).and.pmfd(jl,jk-1).lt.0.
          if(ntd_llo2(jl)) then
            is=is+1
          endif
        if(is.eq.0) cycle

          if(ntd_llo2(jl)) then
            zentr = entrdd*pmfd(jl,jk-1)*(pgeoh(jl,jk-1)-pgeoh(jl,jk))*zrg
            ntd_zdmfen(jl)=zentr
            ntd_zdmfde(jl)=zentr
          endif
 
          if(ntd_llo2(jl)) then
          if(jk.gt.ntd_itopde(jl)) then
            ntd_zdmfen(jl)=0.
            ntd_zdmfde(jl)=pmfd(jl,ntd_itopde(jl))*                    &
     &       (paph(jl,jk)-paph(jl,jk-1))/                  &
     &       (paph(jl,klev+1)-paph(jl,ntd_itopde(jl)))
          endif
          endif

          if(ntd_llo2(jl)) then
          if(jk.le.ntd_itopde(jl)) then
            zdz=-(pgeoh(jl,jk-1)-pgeoh(jl,jk))*zrg
            zzentr=ntd_zoentr(jl)*zdz*pmfd(jl,jk-1)
            ntd_zdmfen(jl)=ntd_zdmfen(jl)+zzentr
            ntd_zdmfen(jl)=max(ntd_zdmfen(jl),0.3*pmfd(jl,jk-1))
            ntd_zdmfen(jl)=max(ntd_zdmfen(jl),-0.75*pmfu(jl,jk)-   &
   &         (pmfd(jl,jk-1)-ntd_zdmfde(jl)))
            ntd_zdmfen(jl)=min(ntd_zdmfen(jl),0.)
          endif
          endif

          if(ntd_llo2(jl)) then
            pmfd(jl,jk)=pmfd(jl,jk-1)+ntd_zdmfen(jl)-ntd_zdmfde(jl)
            zseen=(cpd*ptenh(jl,jk-1)+pgeoh(jl,jk-1))*ntd_zdmfen(jl)
            zqeen=pqenh(jl,jk-1)*ntd_zdmfen(jl)
            zsdde=(cpd*ptd(jl,jk-1)+pgeoh(jl,jk-1))*ntd_zdmfde(jl)
            zqdde=pqd(jl,jk-1)*ntd_zdmfde(jl)
            zmfdsk=pmfds(jl,jk-1)+zseen-zsdde
            zmfdqk=pmfdq(jl,jk-1)+zqeen-zqdde
            pqd(jl,jk)=zmfdqk*(1./min(-cmfcmin,pmfd(jl,jk)))
            ptd(jl,jk)=(zmfdsk*(1./min(-cmfcmin,pmfd(jl,jk)))-&
     &                  pgeoh(jl,jk))*rcpd
            ptd(jl,jk)=min(400.,ptd(jl,jk))
            ptd(jl,jk)=max(100.,ptd(jl,jk))
            ntd_zcond(jl)=pqd(jl,jk)
          endif

        ik=jk
        icall=2
      call cuadjtqn(klon, klev, ik, ntd_zph, ptd, pqd, ntd_llo2, icall , jl)
                                                                          
          if(ntd_llo2(jl)) then
            ntd_zcond(jl)=ntd_zcond(jl)-pqd(jl,jk)
            zbuo=ptd(jl,jk)*(1.+vtmpc1  *pqd(jl,jk))-          &
     &      ptenh(jl,jk)*(1.+vtmpc1  *pqenh(jl,jk))
            if(prfl(jl).gt.0..and.pmfu(jl,jk).gt.0.) then
              zrain=prfl(jl)/pmfu(jl,jk)
              zbuo=zbuo-ptd(jl,jk)*zrain
            endif
            if(zbuo.ge.0 .or. prfl(jl).le.(pmfd(jl,jk)*ntd_zcond(jl))) then
              pmfd(jl,jk)=0.
              zbuo=0.
            endif
            pmfds(jl,jk)=(cpd*ptd(jl,jk)+pgeoh(jl,jk))*pmfd(jl,jk)
            pmfdq(jl,jk)=pqd(jl,jk)*pmfd(jl,jk)
            zdmfdp=-pmfd(jl,jk)*ntd_zcond(jl)
            pdmfdp(jl,jk-1)=zdmfdp
            prfl(jl)=prfl(jl)+zdmfdp

! compute organized entrainment for use at next level
            zbuoyz=zbuo/ptenh(jl,jk)
            zbuoyz=min(zbuoyz,0.0)
            zdz=-(pgeo(jl,jk-1)-pgeo(jl,jk))
            ntd_zbuoy(jl)=ntd_zbuoy(jl)+zbuoyz*zdz
            ntd_zoentr(jl)=g*zbuoyz*0.5/(1.+ntd_zbuoy(jl))
            pmfdde_rate(jl,jk) = -ntd_zdmfde(jl)
          endif

      enddo

      return
      end subroutine cuddrafn
!---------------------------------------------------------
!  level 3 souroutines  
!--------------------------------------------------------
      subroutine cuflxn(klon, klev, ztmst, pten, pqen, pqsen, ptenh, pqenh, paph, pap, pgeoh, lndj, ldcum, kcbot, kctop, &
     & kdtop, ktopm2, ktype, lddraf, pmfu, pmfd, pmfus, pmfds, pmfuq, pmfdq, pmful, plude, pdmfup, pdmfdp, pdpmel, plglac, &
     & prain, pmfdde_rate, pmflxr, pmflxs, jl)
!$acc routine seq
                                                                               
!          m.tiedtke         e.c.m.w.f.     7/86 modif. 12/89                  
                                                                               
!          purpose                                                             
!          -------                                                             
                                                                               
!          this routine does the final calculation of convective               
!          fluxes in the cloud layer and in the subcloud layer                 
                                                                               
!          interface                                                           
!          ---------                                                           
!          this routine is called from *cumastr*.                              
                                                                               
                                                                               
!     parameter     description                                   units        
!     ---------     -----------                                   -----        
!     input parameters (integer):                                              
                                                                               
!    *klon*         number of grid points per packet                           
!    *klev*         number of levels                                           
!    *kcbot*        cloud base level                                           
!    *kctop*        cloud top level                                            
!    *kdtop*        top level of downdrafts                                    
                                                                               
!    input parameters (logical):                                               
                                                                               
!    *lndj*       land sea mask (1 for land)                            
!    *ldcum*        flag: .true. for convective points                         
                                                                               
!    input parameters (real):                                                  
                                                                               
!    *ptsphy*       time step for the physics                       s          
!    *pten*         provisional environment temperature (t+1)       k          
!    *pqen*         provisional environment spec. humidity (t+1)  kg/kg        
!    *pqsen*        environment spec. saturation humidity (t+1)   kg/kg        
!    *ptenh*        env. temperature (t+1) on half levels           k          
!    *pqenh*        env. spec. humidity (t+1) on half levels      kg/kg        
!    *paph*         provisional pressure on half levels            pa          
!    *pap*          provisional pressure on full levels            pa          
!    *pgeoh*        geopotential on half levels                   m2/s2        
                                                                               
!    updated parameters (integer):                                             
                                                                               
!    *ktype*        set to zero if ldcum=.false.                               
                                                                               
!    updated parameters (logical):                                             
                                                                               
!    *lddraf*       set to .false. if ldcum=.false. or kdtop<kctop             
                                                                               
!    updated parameters (real):                                                
                                                                               
!    *pmfu*         massflux in updrafts                          kg/(m2*s)    
!    *pmfd*         massflux in downdrafts                        kg/(m2*s)    
!    *pmfus*        flux of dry static energy in updrafts          j/(m2*s)    
!    *pmfds*        flux of dry static energy in downdrafts        j/(m2*s)    
!    *pmfuq*        flux of spec. humidity in updrafts            kg/(m2*s)    
!    *pmfdq*        flux of spec. humidity in downdrafts          kg/(m2*s)    
!    *pmful*        flux of liquid water in updrafts              kg/(m2*s)    
!    *plude*        detrained liquid water                        kg/(m3*s)    
!    *pdmfup*       flux difference of precip. in updrafts        kg/(m2*s)    
!    *pdmfdp*       flux difference of precip. in downdrafts      kg/(m2*s)    
                                                                               
!    output parameters (real):                                                 
                                                                               
!    *pdpmel*       change in precip.-fluxes due to melting       kg/(m2*s)    
!    *plglac*       flux of frozen cloud water in updrafts        kg/(m2*s)    
!    *pmflxr*       convective rain flux                          kg/(m2*s)    
!    *pmflxs*       convective snow flux                          kg/(m2*s)    
!    *prain*        total precip. produced in conv. updrafts      kg/(m2*s)    
!                   (no evaporation in downdrafts)                             
                                                                               
!          externals                                                           
!          ---------                                                           
!          none                                                                
!----------------------------------------------------------------------        
      implicit none

!--- input arguments:
      integer,intent(in):: klon
      logical,intent(in),dimension(klon):: ldcum

      integer,intent(in):: klev
      integer,intent(in),dimension(klon):: lndj
      integer,intent(in),dimension(klon):: kcbot,kctop,kdtop

      real(kind=kind_phys),intent(in):: ztmst
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,ptenh,pqen,pqenh
      real(kind=kind_phys),intent(in),dimension(klon,klev):: pap
      real(kind=kind_phys),intent(in),dimension(klon,klev+1):: paph,pgeoh

!--- inout arguments:
      logical,intent(inout),dimension(klon):: lddraf

      integer,intent(inout):: ktopm2
      integer,intent(inout),dimension(klon):: ktype

      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pmfu,pmfd,pmfus,pmfds
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pmfuq,pmfdq,pmful,plude
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pdmfup,pdmfdp
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pqsen

!--- output arguments:
      real(kind=kind_phys),dimension(klon):: prain
      real(kind=kind_phys),dimension(klon,klev):: pdpmel,plglac
      real(kind=kind_phys),dimension(klon,klev):: pmfdde_rate
      real(kind=kind_phys),dimension(klon,klev+1):: pmflxr,pmflxs

!--- local variables and arrays:
      logical:: llddraf

      integer :: jk
      integer:: is,ik,icall,ike,ikb

      real(kind=kind_phys):: ztaumel,zcons1a,zcons1,zcons2,zcucov,zcpecons
      real(kind=kind_phys):: zalfaw,zrfl,zdrfl1,zrnew,zrmin,zrfln,zdrfl,zdenom
      real(kind=kind_phys):: zpdr,zpds,zzp,zfac,zsnmlt
      integer,intent(in):: jl

!--------------------------------------------------------------------          
!*             specify constants  

      ztaumel=18000.
      zcons1a=cpd/(alf*g*ztaumel)
      zcons2=3./(g*ztmst)
      zcucov=0.05
      zcpecons=5.44e-4/g

!*    1.0          determine final convective fluxes                           
!                  ---------------------------------                           
        prain(jl)=0.
        if(.not.ldcum(jl).or.kdtop(jl).lt.kctop(jl)) lddraf(jl)=.false.
        if(.not.ldcum(jl)) ktype(jl)=0
        ntx_idbas(jl) = klev
        if(lndj(jl) .eq. 1) then
          ntx_rhevap(jl) = 0.7
        else
          ntx_rhevap(jl) = 0.9
        end if

      ktopm2= 2
      do jk=ktopm2,klev
        ikb = min(jk+1,klev)
          pmflxr(jl,jk) = 0.
          pmflxs(jl,jk) = 0.
          pdpmel(jl,jk) = 0.
          if(ldcum(jl).and.jk.ge.kctop(jl)) then
            pmfus(jl,jk)=pmfus(jl,jk)-pmfu(jl,jk)*           &
     &       (cpd*ptenh(jl,jk)+pgeoh(jl,jk))
            pmfuq(jl,jk)=pmfuq(jl,jk)-pmfu(jl,jk)*pqenh(jl,jk)
            plglac(jl,jk)=pmfu(jl,jk)*plglac(jl,jk)
            llddraf = lddraf(jl) .and. jk >= kdtop(jl)
            if ( llddraf .and.jk.ge.kdtop(jl)) then
              pmfds(jl,jk) = pmfds(jl,jk)-pmfd(jl,jk) * &
                           (cpd*ptenh(jl,jk)+pgeoh(jl,jk))
              pmfdq(jl,jk) = pmfdq(jl,jk)-pmfd(jl,jk)*pqenh(jl,jk)
            else
              pmfd(jl,jk) = 0.
              pmfds(jl,jk) = 0.
              pmfdq(jl,jk) = 0.
              pdmfdp(jl,jk-1) = 0.
            end if
            if ( llddraf .and. pmfd(jl,jk) < 0. .and. &
               abs(pmfd(jl,ikb)) < 1.e-20 ) then
               ntx_idbas(jl) = jk
            end if
          else
            pmfu(jl,jk)=0.
            pmfd(jl,jk)=0.
            pmfus(jl,jk)=0.
            pmfds(jl,jk)=0.
            pmfuq(jl,jk)=0.
            pmfdq(jl,jk)=0.
            pmful(jl,jk)=0.
            plglac(jl,jk)=0.
            pdmfup(jl,jk-1)=0.
            pdmfdp(jl,jk-1)=0.
            plude(jl,jk-1)=0.
          endif
      enddo

        pmflxr(jl,klev+1) = 0.
        pmflxs(jl,klev+1) = 0.
        if(ldcum(jl)) then
          ikb=kcbot(jl)
          ik=ikb+1
          zzp=((paph(jl,klev+1)-paph(jl,ik))/                  &
     &     (paph(jl,klev+1)-paph(jl,ikb)))
          if(ktype(jl).eq.3) then
            zzp=zzp**2
          endif
          pmfu(jl,ik)=pmfu(jl,ikb)*zzp
          pmfus(jl,ik)=(pmfus(jl,ikb)-                         &
     &         foelhm(ptenh(jl,ikb))*pmful(jl,ikb))*zzp
          pmfuq(jl,ik)=(pmfuq(jl,ikb)+pmful(jl,ikb))*zzp
          pmful(jl,ik)=0.
        endif

      do jk=ktopm2,klev
          if(ldcum(jl).and.jk.gt.kcbot(jl)+1) then
            ikb=kcbot(jl)+1
            zzp=((paph(jl,klev+1)-paph(jl,jk))/                &
     &       (paph(jl,klev+1)-paph(jl,ikb)))
            if(ktype(jl).eq.3) then
              zzp=zzp**2
            endif
            pmfu(jl,jk)=pmfu(jl,ikb)*zzp
            pmfus(jl,jk)=pmfus(jl,ikb)*zzp
            pmfuq(jl,jk)=pmfuq(jl,ikb)*zzp
            pmful(jl,jk)=0.
          endif
          ik = ntx_idbas(jl)
          llddraf = lddraf(jl) .and. jk > ik .and. ik < klev
          if ( llddraf .and. ik == kcbot(jl)+1 ) then
           zzp = ((paph(jl,klev+1)-paph(jl,jk))/(paph(jl,klev+1)-paph(jl,ik)))
           if ( ktype(jl) == 3 ) zzp = zzp*zzp
            pmfd(jl,jk) = pmfd(jl,ik)*zzp
            pmfds(jl,jk) = pmfds(jl,ik)*zzp
            pmfdq(jl,jk) = pmfdq(jl,ik)*zzp
            pmfdde_rate(jl,jk) = -(pmfd(jl,jk-1)-pmfd(jl,jk))
           else if ( llddraf .and. ik /= kcbot(jl)+1 .and. jk == ik+1 ) then
            pmfdde_rate(jl,jk) = -(pmfd(jl,jk-1)-pmfd(jl,jk))
           end if
      enddo
!*    2.            calculate rain/snow fall rates                             
!*                  calculate melting of snow                                  
!*                  calculate evaporation of precip                            
!                   -------------------------------                            

        do jk=ktopm2,klev
          if(ldcum(jl) .and. jk >=kctop(jl)-1 ) then
            prain(jl)=prain(jl)+pdmfup(jl,jk)
            if(pmflxs(jl,jk).gt.0..and.pten(jl,jk).gt.tmelt) then
              zcons1=zcons1a*(1.+0.5*(pten(jl,jk)-tmelt))
              zfac=zcons1*(paph(jl,jk+1)-paph(jl,jk))
              zsnmlt=min(pmflxs(jl,jk),zfac*(pten(jl,jk)-tmelt))
              pdpmel(jl,jk)=zsnmlt
              pqsen(jl,jk)=foeewm(pten(jl,jk)-zsnmlt/zfac)/pap(jl,jk)
            endif
            zalfaw=foealfa(pten(jl,jk))
          !
          ! No liquid precipitation above melting level
          !
            if ( pten(jl,jk) < tmelt .and. zalfaw > 0. ) then
              plglac(jl,jk) = plglac(jl,jk)+zalfaw*(pdmfup(jl,jk)+pdmfdp(jl,jk))
              zalfaw = 0.
            end if
            pmflxr(jl,jk+1)=pmflxr(jl,jk)+zalfaw*               &
     &       (pdmfup(jl,jk)+pdmfdp(jl,jk))+pdpmel(jl,jk)
            pmflxs(jl,jk+1)=pmflxs(jl,jk)+(1.-zalfaw)*          &
     &       (pdmfup(jl,jk)+pdmfdp(jl,jk))-pdpmel(jl,jk)
            if(pmflxr(jl,jk+1)+pmflxs(jl,jk+1).lt.0.0) then
              pdmfdp(jl,jk)=-(pmflxr(jl,jk)+pmflxs(jl,jk)+pdmfup(jl,jk))
              pmflxr(jl,jk+1)=0.0
              pmflxs(jl,jk+1)=0.0
              pdpmel(jl,jk)  =0.0
            else if ( pmflxr(jl,jk+1) < 0. ) then
              pmflxs(jl,jk+1) = pmflxs(jl,jk+1)+pmflxr(jl,jk+1)
              pmflxr(jl,jk+1) = 0.
            else if ( pmflxs(jl,jk+1) < 0. ) then
              pmflxr(jl,jk+1) = pmflxr(jl,jk+1)+pmflxs(jl,jk+1)
              pmflxs(jl,jk+1) = 0.
            end if
          endif
      enddo
      do jk=ktopm2,klev
          if(ldcum(jl).and.jk.ge.kcbot(jl)) then
            zrfl=pmflxr(jl,jk)+pmflxs(jl,jk)
            if(zrfl.gt.1.e-20) then
              zdrfl1=zcpecons*max(0.,pqsen(jl,jk)-pqen(jl,jk))*zcucov* &
     &         (sqrt(paph(jl,jk)/paph(jl,klev+1))/5.09e-3*             &
     &         zrfl/zcucov)**0.5777*                                   &
     &         (paph(jl,jk+1)-paph(jl,jk))
              zrnew=zrfl-zdrfl1
              zrmin=zrfl-zcucov*max(0.,ntx_rhevap(jl)*pqsen(jl,jk) &
     &              -pqen(jl,jk)) *zcons2*(paph(jl,jk+1)-paph(jl,jk))
              zrnew=max(zrnew,zrmin)
              zrfln=max(zrnew,0.)
              zdrfl=min(0.,zrfln-zrfl)
              zdenom=1./max(1.e-20,pmflxr(jl,jk)+pmflxs(jl,jk))
              zalfaw=foealfa(pten(jl,jk))
              if ( pten(jl,jk) < tmelt ) zalfaw = 0.
              zpdr=zalfaw*pdmfdp(jl,jk)
              zpds=(1.-zalfaw)*pdmfdp(jl,jk)
              pmflxr(jl,jk+1)=pmflxr(jl,jk)+zpdr         &
     &         +pdpmel(jl,jk)+zdrfl*pmflxr(jl,jk)*zdenom
              pmflxs(jl,jk+1)=pmflxs(jl,jk)+zpds         &
     &         -pdpmel(jl,jk)+zdrfl*pmflxs(jl,jk)*zdenom
              pdmfup(jl,jk)=pdmfup(jl,jk)+zdrfl
              if ( pmflxr(jl,jk+1)+pmflxs(jl,jk+1) < 0. ) then
                pdmfup(jl,jk) = pdmfup(jl,jk)-(pmflxr(jl,jk+1)+pmflxs(jl,jk+1))
                pmflxr(jl,jk+1) = 0.
                pmflxs(jl,jk+1) = 0.
                pdpmel(jl,jk)   = 0.
              else if ( pmflxr(jl,jk+1) < 0. ) then
                pmflxs(jl,jk+1) = pmflxs(jl,jk+1)+pmflxr(jl,jk+1)
                pmflxr(jl,jk+1) = 0.
              else if ( pmflxs(jl,jk+1) < 0. ) then
                pmflxr(jl,jk+1) = pmflxr(jl,jk+1)+pmflxs(jl,jk+1)
                pmflxs(jl,jk+1) = 0.
              end if
            else
              pmflxr(jl,jk+1)=0.0
              pmflxs(jl,jk+1)=0.0
              pdmfdp(jl,jk)=0.0
              pdpmel(jl,jk)=0.0
            endif
          endif
      enddo
                                      
      return
      end subroutine cuflxn 
!---------------------------------------------------------
!  level 3 subroutines  
!--------------------------------------------------------
      subroutine cudtdqn(klon, klev, ktopm2, kctop, kdtop, ldcum, lddraf, ztmst, paph, pgeoh, pgeo, pten, ptenh, pqen, &
     & pqenh, pqsen, plglac, plude, pmfu, pmfd, pmfus, pmfds, pmfuq, pmfdq, pmful, pdmfup, pdmfdp, pdpmel, ptent, ptenq, &
     & pcte, jl)
!$acc routine seq
    implicit none

!--- input arguments:
    integer,intent(in):: klon
    logical,intent(in),dimension(klon):: ldcum,lddraf

    integer,intent(in):: klev,ktopm2
    integer,intent(in),dimension(klon):: kctop,kdtop

    real(kind=kind_phys),intent(in):: ztmst
    real(kind=kind_phys),intent(in),dimension(klon,klev):: pgeo
    real(kind=kind_phys),intent(in),dimension(klon,klev):: pten
    real(kind=kind_phys),intent(in),dimension(klon,klev):: pmfu,pmfus,pmfd,pmfds
    real(kind=kind_phys),intent(in),dimension(klon,klev):: pmfuq,pmfdq,pmful
    real(kind=kind_phys),intent(in),dimension(klon,klev):: plglac,plude,pdpmel
    real(kind=kind_phys),intent(in),dimension(klon,klev):: pdmfup,pdmfdp
    real(kind=kind_phys),intent(in),dimension(klon,klev):: pqen, ptenh,pqenh,pqsen
    real(kind=kind_phys),intent(in),dimension(klon,klev+1):: paph,pgeoh

!--- inout arguments:
    real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptent,ptenq,pcte

!--- local variables and arrays:
      integer :: jk, ik
    real(kind=kind_phys):: zalv ,zzp
      integer,intent(in):: jl

    !*    1.0          SETUP AND INITIALIZATIONS
    ! -------------------------
    do jk = 1 , klev
        if ( ldcum(jl) ) then
          ntq_zdp(jl,jk) = g/(paph(jl,jk+1)-paph(jl,jk))
        end if
    end do
    !-----------------------------------------------------------------------
    !*    2.0          COMPUTE TENDENCIES
    ! ------------------
    do jk = ktopm2 , klev
      if ( jk < klev ) then
          if ( ldcum(jl) ) then
            zalv = foelhm(pten(jl,jk))
            ntq_zdtdt(jl,jk) = ntq_zdp(jl,jk)*rcpd * &
              (pmfus(jl,jk+1)-pmfus(jl,jk)+pmfds(jl,jk+1) - &
               pmfds(jl,jk)+alf*plglac(jl,jk)-alf*pdpmel(jl,jk) - &
               zalv*(pmful(jl,jk+1)-pmful(jl,jk)-plude(jl,jk)-pdmfup(jl,jk)-pdmfdp(jl,jk)))
            ntq_zdqdt(jl,jk) = ntq_zdp(jl,jk)*(pmfuq(jl,jk+1) - &
              pmfuq(jl,jk)+pmfdq(jl,jk+1)-pmfdq(jl,jk)+pmful(jl,jk+1) - &
              pmful(jl,jk)-plude(jl,jk)-pdmfup(jl,jk)-pdmfdp(jl,jk))
          end if
      else
          if ( ldcum(jl) ) then
            zalv = foelhm(pten(jl,jk))
            ntq_zdtdt(jl,jk) = -ntq_zdp(jl,jk)*rcpd * &
              (pmfus(jl,jk)+pmfds(jl,jk)+alf*pdpmel(jl,jk) - &
               zalv*(pmful(jl,jk)+pdmfup(jl,jk)+pdmfdp(jl,jk)+plude(jl,jk)))
            ntq_zdqdt(jl,jk) = -ntq_zdp(jl,jk)*(pmfuq(jl,jk) + plude(jl,jk) + &
              pmfdq(jl,jk)+(pmful(jl,jk)+pdmfup(jl,jk)+pdmfdp(jl,jk)))
          end if
      end if
    end do
  !---------------------------------------------------------------
  !*  3.0          UPDATE TENDENCIES
  !   -----------------
    do jk = ktopm2 , klev
       if ( ldcum(jl) ) then
         ptent(jl,jk) = ptent(jl,jk) + ntq_zdtdt(jl,jk)
         ptenq(jl,jk) = ptenq(jl,jk) + ntq_zdqdt(jl,jk)
         pcte(jl,jk)  = ntq_zdp(jl,jk)*plude(jl,jk)
       end if
    end do

    return
  end subroutine cudtdqn
!---------------------------------------------------------
!  level 3 subroutines  
!--------------------------------------------------------
      subroutine cududvn(klon, klev, ktopm2, ktype, kcbot, kctop, ldcum, ztmst, paph, puen, pven, pmfu, pmfd, puu, pud, pvu, &
     & pvd, ptenu, ptenv, jl)
!$acc routine seq
    implicit none

!--- input arguments:
    integer,intent(in):: klon
    logical,intent(in),dimension(klon):: ldcum
    integer,intent(in):: klev,ktopm2
    integer,intent(in),dimension(klon):: ktype,kcbot,kctop

    real(kind=kind_phys),intent(in):: ztmst
    real(kind=kind_phys),intent(in),dimension(klon,klev):: pmfu,pmfd,puen,pven
    real(kind=kind_phys),intent(in),dimension(klon,klev):: puu,pud,pvu,pvd
    real(kind=kind_phys),intent(in),dimension(klon,klev+1):: paph

!--- inout arguments:
    real(kind=kind_phys),intent(inout),dimension(klon,klev):: ptenu,ptenv

!--- local variables and arrays:
      integer :: ik, ikb, jk

    real(kind=kind_phys):: zzp,zdtdt
      integer,intent(in):: jl

!
    do jk = 1 , klev
        if ( ldcum(jl) ) then
          ntv_zuen(jl,jk) = puen(jl,jk)
          ntv_zven(jl,jk) = pven(jl,jk)
          ntv_zdp(jl,jk) = g/(paph(jl,jk+1)-paph(jl,jk))
        end if
    end do
!----------------------------------------------------------------------
!*    1.0          CALCULATE FLUXES AND UPDATE U AND V TENDENCIES
! ----------------------------------------------
    do jk = ktopm2 , klev
      ik = jk - 1
        if ( ldcum(jl) ) then
          ntv_zmfuu(jl,jk) = pmfu(jl,jk)*(puu(jl,jk)-ntv_zuen(jl,ik))
          ntv_zmfuv(jl,jk) = pmfu(jl,jk)*(pvu(jl,jk)-ntv_zven(jl,ik))
          ntv_zmfdu(jl,jk) = pmfd(jl,jk)*(pud(jl,jk)-ntv_zuen(jl,ik))
          ntv_zmfdv(jl,jk) = pmfd(jl,jk)*(pvd(jl,jk)-ntv_zven(jl,ik))
        end if
    end do
    ! linear fluxes below cloud
      do jk = ktopm2 , klev
          if ( ldcum(jl) .and. jk > kcbot(jl) ) then
            ikb = kcbot(jl)
            zzp = ((paph(jl,klev+1)-paph(jl,jk))/(paph(jl,klev+1)-paph(jl,ikb)))
            if ( ktype(jl) == 3 ) zzp = zzp*zzp
            ntv_zmfuu(jl,jk) = ntv_zmfuu(jl,ikb)*zzp
            ntv_zmfuv(jl,jk) = ntv_zmfuv(jl,ikb)*zzp
            ntv_zmfdu(jl,jk) = ntv_zmfdu(jl,ikb)*zzp
            ntv_zmfdv(jl,jk) = ntv_zmfdv(jl,ikb)*zzp
          end if
      end do
!----------------------------------------------------------------------
!*    2.0          COMPUTE TENDENCIES
! ------------------
    do jk = ktopm2 , klev
      if ( jk < klev ) then
        ik = jk + 1
          if ( ldcum(jl) ) then
            ntv_zdudt(jl,jk) = ntv_zdp(jl,jk) * &
                          (ntv_zmfuu(jl,ik)-ntv_zmfuu(jl,jk)+ntv_zmfdu(jl,ik)-ntv_zmfdu(jl,jk))
            ntv_zdvdt(jl,jk) = ntv_zdp(jl,jk) * &
                          (ntv_zmfuv(jl,ik)-ntv_zmfuv(jl,jk)+ntv_zmfdv(jl,ik)-ntv_zmfdv(jl,jk))
          end if
      else
          if ( ldcum(jl) ) then
            ntv_zdudt(jl,jk) = -ntv_zdp(jl,jk)*(ntv_zmfuu(jl,jk)+ntv_zmfdu(jl,jk))
            ntv_zdvdt(jl,jk) = -ntv_zdp(jl,jk)*(ntv_zmfuv(jl,jk)+ntv_zmfdv(jl,jk))
          end if
      end if
    end do
!---------------------------------------------------------------------
!*  3.0        UPDATE TENDENCIES
!   -----------------
    do jk = ktopm2 , klev
        if ( ldcum(jl) ) then
          ptenu(jl,jk) = ptenu(jl,jk) + ntv_zdudt(jl,jk)
          ptenv(jl,jk) = ptenv(jl,jk) + ntv_zdvdt(jl,jk)
        end if
    end do
!----------------------------------------------------------------------
    return
    end subroutine cududvn
!---------------------------------------------------------
!  level 3 subroutines
!--------------------------------------------------------
      subroutine cuadjtqn(klon, klev, kk, psp, pt, pq, ldflag, kcall, jl)
!$acc routine seq
!          m.tiedtke         e.c.m.w.f.     12/89
!          purpose.
!          --------
!          to produce t,q and l values for cloud ascent

!          interface
!          ---------
!          this routine is called from subroutines:
!              *cond*     (t and q at condensation level)
!              *cubase*   (t and q at condensation level)
!              *cuasc*    (t and q at cloud levels)
!              *cuini*    (environmental t and qs values at half levels)
!          input are unadjusted t and q values,
!          it returns adjusted values of t and q

!     parameter     description                                   units
!     ---------     -----------                                   -----
!     input parameters (integer):

!    *klon*         number of grid points per packet
!    *klev*         number of levels
!    *kk*           level
!    *kcall*        defines calculation as
!                      kcall=0  env. t and qs in*cuini*
!                      kcall=1  condensation in updrafts  (e.g. cubase, cuasc)
!                      kcall=2  evaporation in downdrafts (e.g. cudlfs,cuddraf)
!     input parameters (real):

!    *psp*          pressure                                        pa

!     updated parameters (real):

!    *pt*           temperature                                     k
!    *pq*           specific humidity                             kg/kg
!          externals
!          ---------
!          for condensation calculations.
!          the tables are initialised in *suphec*.

!----------------------------------------------------------------------             
                                                                                    
      implicit none   
                 
!--- input arguments:
      integer,intent(in):: klon
      logical,intent(in),dimension(klon):: ldflag
      integer,intent(in):: kcall,kk,klev

      real(kind=kind_phys),intent(in),dimension(klon):: psp

!--- inout arguments:
      real(kind=kind_phys),intent(inout),dimension(klon,klev):: pt,pq

!--- local variables and arrays:
      integer :: jk
      integer:: isum

      real(kind=kind_phys)::zqmax,zqsat,zcor,zqp,zcond,zcond1,zl,zi,zf
      integer,intent(in):: jl

!----------------------------------------------------------------------
!     1.           define constants
!                  ----------------
      zqmax=0.5

!     2.           calculate condensation and adjust t and q accordingly
!                  -----------------------------------------------------

      if ( kcall == 1 ) then
        if ( ldflag(jl) ) then
          zqp = 1./psp(jl)
          zl = 1./(pt(jl,kk)-c4les)
          zi = 1./(pt(jl,kk)-c4ies)
          zqsat = c2es*(foealfa(pt(jl,kk))*exp(c3les*(pt(jl,kk)-tmelt)*zl) + &
                (1.-foealfa(pt(jl,kk)))*exp(c3ies*(pt(jl,kk)-tmelt)*zi))
          zqsat = zqsat*zqp
          zqsat = min(0.5,zqsat)
          zcor = 1. - vtmpc1*zqsat
          zf = foealfa(pt(jl,kk))*r5alvcp*zl**2 + &
               (1.-foealfa(pt(jl,kk)))*r5alscp*zi**2
          zcond = (pq(jl,kk)*zcor**2-zqsat*zcor)/(zcor**2+zqsat*zf)
          if ( zcond > 0. ) then
            pt(jl,kk) = pt(jl,kk) + foeldcpm(pt(jl,kk))*zcond
            pq(jl,kk) = pq(jl,kk) - zcond
            zl = 1./(pt(jl,kk)-c4les)
            zi = 1./(pt(jl,kk)-c4ies)
            zqsat = c2es*(foealfa(pt(jl,kk)) * &
              exp(c3les*(pt(jl,kk)-tmelt)*zl)+(1.-foealfa(pt(jl,kk))) * &
              exp(c3ies*(pt(jl,kk)-tmelt)*zi))
            zqsat = zqsat*zqp
            zqsat = min(0.5,zqsat)
            zcor = 1. - vtmpc1*zqsat
            zf = foealfa(pt(jl,kk))*r5alvcp*zl**2 + &
                 (1.-foealfa(pt(jl,kk)))*r5alscp*zi**2
            zcond1 = (pq(jl,kk)*zcor**2-zqsat*zcor)/(zcor**2+zqsat*zf)
            if ( abs(zcond) < 1.e-20 ) zcond1 = 0.
            pt(jl,kk) = pt(jl,kk) + foeldcpm(pt(jl,kk))*zcond1
            pq(jl,kk) = pq(jl,kk) - zcond1
          end if
        end if
      elseif ( kcall == 2 ) then
        if ( ldflag(jl) ) then
          zqp = 1./psp(jl)
          zqsat = foeewm(pt(jl,kk))*zqp
          zqsat = min(0.5,zqsat)
          zcor = 1./(1.-vtmpc1*zqsat)
          zqsat = zqsat*zcor
          zcond = (pq(jl,kk)-zqsat)/(1.+zqsat*zcor*foedem(pt(jl,kk)))
          zcond = min(zcond,0.)
          pt(jl,kk) = pt(jl,kk) + foeldcpm(pt(jl,kk))*zcond
          pq(jl,kk) = pq(jl,kk) - zcond
          zqsat = foeewm(pt(jl,kk))*zqp
          zqsat = min(0.5,zqsat)
          zcor = 1./(1.-vtmpc1*zqsat)
          zqsat = zqsat*zcor
          zcond1 = (pq(jl,kk)-zqsat)/(1.+zqsat*zcor*foedem(pt(jl,kk)))
          if ( abs(zcond) < 1.e-20 ) zcond1 = min(zcond1,0.)
          pt(jl,kk) = pt(jl,kk) + foeldcpm(pt(jl,kk))*zcond1
          pq(jl,kk) = pq(jl,kk) - zcond1
        end if
      else if ( kcall == 0 ) then
        zqp = 1./psp(jl)
        zqsat = foeewm(pt(jl,kk))*zqp
        zqsat = min(0.5,zqsat)
        zcor = 1./(1.-vtmpc1*zqsat)
        zqsat = zqsat*zcor
        zcond1 = (pq(jl,kk)-zqsat)/(1.+zqsat*zcor*foedem(pt(jl,kk)))
        pt(jl,kk) = pt(jl,kk) + foeldcpm(pt(jl,kk))*zcond1
        pq(jl,kk) = pq(jl,kk) - zcond1
        zqsat = foeewm(pt(jl,kk))*zqp
        zqsat = min(0.5,zqsat)
        zcor = 1./(1.-vtmpc1*zqsat)
        zqsat = zqsat*zcor
        zcond1 = (pq(jl,kk)-zqsat)/(1.+zqsat*zcor*foedem(pt(jl,kk)))
        pt(jl,kk) = pt(jl,kk) + foeldcpm(pt(jl,kk))*zcond1
        pq(jl,kk) = pq(jl,kk) - zcond1
      end if

      return
      end subroutine cuadjtqn
!---------------------------------------------------------
!  level 4 subroutines
!--------------------------------------------------------
      subroutine cubasmcn(klon, klev, klevm1, kk, pten, pqen, pqsen, puen, pven, pverv, pgeo, pgeoh, ldcum, ktype, klab, &
     & plrain, pmfu, pmfub, kcbot, ptu, pqu, plu, puu, pvu, pmfus, pmfuq, pmful, pdmfup, jl)
!$acc routine seq
      implicit none
!      m.tiedtke         e.c.m.w.f.     12/89
!      c.zhang           iprc           05/2012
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

!--- input arguments:
      integer,intent(in):: klon
      logical,intent(in),dimension(klon):: ldcum
      integer,intent(in):: kk,klev,klevm1

      real(kind=kind_phys),intent(in),dimension(klon,klev):: pten,pqen,pqsen,pgeo,pverv
      real(kind=kind_phys),intent(in),dimension(klon,klev):: puen,pven ! not used.
      real(kind=kind_phys),intent(in),dimension(klon,klev):: puu,pvu   ! not used.
      real(kind=kind_phys),intent(in),dimension(klon,klev+1):: pgeoh

!--- output arguments:
      integer,intent(out),dimension(klon):: ktype,kcbot
      integer,intent(out),dimension(klon,klev):: klab

      real(kind=kind_phys),intent(out),dimension(klon):: pmfub
      real(kind=kind_phys),intent(out),dimension(klon,klev):: plrain
      real(kind=kind_phys),intent(out),dimension(klon,klev):: ptu,pqu,plu
      real(kind=kind_phys),intent(out),dimension(klon,klev):: pmfu,pmfus,pmfuq,pmful
      real(kind=kind_phys),intent(out),dimension(klon,klev):: pdmfup

!--- local variables and arrays:
      integer :: klevp1
      real(kind=kind_phys):: zzzmb
      integer,intent(in):: jl

!--------------------------------------------------------
!*    1.      calculate entrainment and detrainment rates
! -------------------------------------------------------
          if(.not.ldcum(jl) .and. klab(jl,kk+1).eq.0) then
            if(lmfmid .and. pqen(jl,kk) .gt. 0.80*pqsen(jl,kk).and. &
              pgeo(jl,kk)*zrg .gt. 5.0e2  .and.  &
     &        pgeo(jl,kk)*zrg .lt. 1.0e4 )  then
            ptu(jl,kk+1)=(cpd*pten(jl,kk)+pgeo(jl,kk)-pgeoh(jl,kk+1))&
     &                          *rcpd
            pqu(jl,kk+1)=pqen(jl,kk)
            plu(jl,kk+1)=0.
            zzzmb=max(cmfcmin,-pverv(jl,kk)*zrg)
            zzzmb=min(zzzmb,cmfcmax)
            pmfub(jl)=zzzmb
            pmfu(jl,kk+1)=pmfub(jl)
            pmfus(jl,kk+1)=pmfub(jl)*(cpd*ptu(jl,kk+1)+pgeoh(jl,kk+1))
            pmfuq(jl,kk+1)=pmfub(jl)*pqu(jl,kk+1)
            pmful(jl,kk+1)=0.
            pdmfup(jl,kk+1)=0.
            kcbot(jl)=kk
            klab(jl,kk+1)=1
            plrain(jl,kk+1)=0.0
            ktype(jl)=3
          end if
         end if
      return
      end subroutine cubasmcn
!---------------------------------------------------------
!  level 4 subroutines
!---------------------------------------------------------
      subroutine cuentrn(klon, klev, kk, kcbot, ldcum, ldwork, pgeoh, pmfu, pdmfen, pdmfde, jl)
!$acc routine seq
       implicit none

!--- input arguments:
       logical,intent(in):: ldwork
       integer,intent(in):: klon
       logical,intent(in),dimension(klon):: ldcum

       integer,intent(in):: klev,kk
       integer,intent(in),dimension(klon):: kcbot

       real(kind=kind_phys),intent(in),dimension(klon,klev):: pmfu
       real(kind=kind_phys),intent(in),dimension(klon,klev+1):: pgeoh

!--- output arguments:
       real(kind=kind_phys),intent(out),dimension(klon):: pdmfen
       real(kind=kind_phys),intent(out),dimension(klon):: pdmfde

!--- local variables and arrays:
       logical:: llo1
       real(kind=kind_phys):: zdz ,zmf
      integer,intent(in):: jl

    !
    !* 1. CALCULATE ENTRAINMENT AND DETRAINMENT RATES
    ! -------------------------------------------
    if ( ldwork ) then
        pdmfen(jl) = 0.
        pdmfde(jl) = 0.
        nte_zentr(jl) = 0.
      !
      !*  1.1 SPECIFY ENTRAINMENT RATES
      !   -------------------------
        if ( ldcum(jl) ) then
          zdz = (pgeoh(jl,kk)-pgeoh(jl,kk+1))*zrg
          zmf = pmfu(jl,kk+1)*zdz
          llo1 = kk < kcbot(jl)
          if ( llo1 ) then
            pdmfen(jl) = nte_zentr(jl)*zmf
            pdmfde(jl) = 0.75e-4*zmf
          end if
        end if
    end if
    end subroutine cuentrn
!--------------------------------------------------------
! external functions
!------------------------------------------------------
      real(kind=kind_phys) function foealfa(tt)
!$acc routine seq
!     foealfa is calculated to distinguish the three cases:
!
!                       foealfa=1            water phase
!                       foealfa=0            ice phase
!                       0 < foealfa < 1      mixed phase
!
!               input : tt = temperature
!
        implicit none
        real(kind=kind_phys),value:: tt
         foealfa = min(1.,((max(rtice,min(rtwat,tt))-rtice) &
     &  /(rtwat-rtice))**2)

        return
      end function foealfa

      real(kind=kind_phys) function foelhm(tt)
!$acc routine seq
        implicit none
        real(kind=kind_phys),value:: tt
        foelhm = foealfa(tt)*alv + (1.-foealfa(tt))*als
      return
      end function foelhm

      real(kind=kind_phys) function foeewm(tt)
!$acc routine seq
        implicit none
        real(kind=kind_phys),value:: tt
        foeewm  = c2es * &
     &     (foealfa(tt)*exp(c3les*(tt-tmelt)/(tt-c4les))+ &
     &     (1.-foealfa(tt))*exp(c3ies*(tt-tmelt)/(tt-c4ies)))
      return
      end function foeewm

      real(kind=kind_phys) function foedem(tt)
!$acc routine seq
        implicit none
        real(kind=kind_phys),value:: tt
        foedem  = foealfa(tt)*r5alvcp*(1./(tt-c4les)**2)+ &
     &              (1.-foealfa(tt))*r5alscp*(1./(tt-c4ies)**2)
      return
      end function foedem

      real(kind=kind_phys) function foeldcpm(tt)
!$acc routine seq
        implicit none
        real(kind=kind_phys),value:: tt
        foeldcpm = foealfa(tt)*ralvdcp+ &
     &        (1.-foealfa(tt))*ralsdcp
      return
      end function  foeldcpm

!=================================================================================================================
 end module cu_ntiedtke
!=================================================================================================================

