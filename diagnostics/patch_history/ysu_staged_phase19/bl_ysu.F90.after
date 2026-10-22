#define  NEED_B4B_DURING_CCPP_TESTING 1
!=================================================================================================================
 module bl_ysu
 use ccpp_kind_types,only: kind_phys
 use module_ysu_gpu_workspace

 implicit none
 private
 public:: bl_ysu_run,     &
          bl_ysu_col,     &
          bl_ysu_gpu_staged, &
          bl_ysu_init,    &
          bl_ysu_finalize


 contains


!=================================================================================================================
!>\section arg_table_bl_ysu_init
!!\html\include bl_ysu_init.html
!!
 subroutine bl_ysu_init(errmsg,errflg)
!=================================================================================================================

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!-----------------------------------------------------------------------------------------------------------------

 errmsg = 'bl_ysu_init OK'
 errflg = 0

 end subroutine bl_ysu_init

!=================================================================================================================
!>\section arg_table_bl_ysu_finalize
!!\html\include bl_ysu_finalize.html
!!
 subroutine bl_ysu_finalize(errmsg,errflg)
!=================================================================================================================

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!-----------------------------------------------------------------------------------------------------------------

 errmsg = 'bl_ysu_finalize OK'
 errflg = 0

 end subroutine bl_ysu_finalize

!=================================================================================================================
!>\section arg_table_bl_ysu_run
!!\html\include bl_ysu_run.html
!!
   subroutine bl_ysu_run(ux,vx,tx,qvx,qcx,qix,nmix,qmix,p2d,p2di,pi2d,     &
                         f_qc,f_qi,                                        &
                         utnp,vtnp,ttnp,qvtnp,qctnp,qitnp,qmixtnp,         &
                         cp,g,rovcp,rd,rovg,ep1,ep2,karman,xlv,rv,         &
                         dz8w2d,psfcpa,                                    &
                         znt,ust,hpbl,dusfc,dvsfc,dtsfc,dqsfc,psim,psih,   &
                         xland,hfx,qfx,wspd,br,                            &
                         dt,kpbl1d,                                        &
                         exch_hx,exch_mx,                                  &
                         wstar,delta,                                      &
                         u10,v10,                                          &
                         uox,vox,                                          &
                         rthraten,                                         &
                         ysu_topdown_pblmix,                               &
                         ctopo,ctopo2,                                     &
                         a_u,a_v,a_t,a_q,a_e,                              &
                         b_u,b_v,b_t,b_q,b_e,                              &
                         sfk,vlk,dlu,dlg,frcurb,                           &
                         flag_bep,                                         &
                         its,ite,kte,kme,                                  &
                         errmsg,errflg                                     &
                        )
!-------------------------------------------------------------------------------
! Host entry point: one call per independent column, following sf_sfclayrev_run.
! Optional arguments use explicit presence flags and per-column scratch values.
! All physics and vertical recursions are in bl_ysu_col; no row work is needed.
   implicit none
   integer, parameter :: kts=1, kms=1
   integer,  intent(in   )   ::     its,ite,kte,kme
   logical,  intent(in)      ::     ysu_topdown_pblmix
   integer,  intent(in)      ::     nmix
   real(kind=kind_phys),     intent(in   )   ::     dt,cp,g,rovcp,rovg,rd,xlv,rv
   real(kind=kind_phys),     intent(in )     ::     ep1,ep2,karman
   logical,  intent(in )     ::     f_qc, f_qi
   real(kind=kind_phys),     dimension( its:,: )                             , &
             intent(in)      ::                                        dz8w2d, &
                                                                         pi2d
   real(kind=kind_phys),     dimension( its:,: )                             , &
             intent(in   )   ::                                            tx, &
                                                                          qvx, &
                                                                          qcx, &
                                                                          qix
   real(kind=kind_phys),     dimension( its:,:,: )                           , &
             intent(in   )   ::                                          qmix
   real(kind=kind_phys),     dimension( its:,: )                             , &
             intent(out  )   ::                                          utnp, &
                                                                         vtnp, &
                                                                         ttnp, &
                                                                        qvtnp, &
                                                                        qctnp, &
                                                                        qitnp
   real(kind=kind_phys),     dimension( its:,:,: )                           , &
             intent(out  )   ::                                       qmixtnp
   real(kind=kind_phys),     dimension( its:,: )                             , &
             intent(in   )   ::                                          p2di
   real(kind=kind_phys),     dimension( its:,: )                             , &
             intent(in   )   ::                                           p2d
   real(kind=kind_phys),     dimension( its: )                               , &
             intent(out  )   ::                                          hpbl
   real(kind=kind_phys),     dimension( its: )                               , &
             intent(out  ), optional ::                                 dusfc, &
                                                                        dvsfc, &
                                                                        dtsfc, &
                                                                        dqsfc
   real(kind=kind_phys),     dimension( its: )                               , &
             intent(in   )   ::                                           ust, &
                                                                          znt
   real(kind=kind_phys),     dimension( its: )                               , &
             intent(in   )   ::                                         xland, &
                                                                          hfx, &
                                                                          qfx
   real(kind=kind_phys),     dimension( its: ), intent(in   )    ::      wspd
   real(kind=kind_phys),     dimension( its: ), intent(in   )    ::        br
   real(kind=kind_phys),     dimension( its: ), intent(in   )    ::      psim, &
                                                                         psih
   real(kind=kind_phys),     dimension( its: ), intent(in   )    ::    psfcpa
   integer,  dimension( its: ), intent(out  )   ::                     kpbl1d
   real(kind=kind_phys),     dimension( its:,: )                             , &
             intent(in   )   ::                                            ux, &
                                                                           vx, &
                                                                      rthraten
   real(kind=kind_phys),     dimension( its: )                               , &
             optional                                                        , &
             intent(in   )   ::                                         ctopo, &
                                                                       ctopo2
   logical,  intent(in   )   ::                                      flag_bep
   real(kind=kind_phys),     dimension( its:,: )                             , &
             optional                                                        , &
             intent(in   )   ::                                           a_u, &
                                                                          a_v, &
                                                                          a_t, &
                                                                          a_q, &
                                                                          a_e, &
                                                                          b_u, &
                                                                          b_v, &
                                                                          b_t, &
                                                                          b_q, &
                                                                          b_e, &
                                                                          sfk, &
                                                                          vlk, &
                                                                          dlu, &
                                                                          dlg
   real(kind=kind_phys),     dimension( its: )                               , &
             optional                                                        , &
             intent(in   )   ::                                        frcurb
   character(len=*), intent(out)   ::                                  errmsg
   integer,          intent(out)   ::                                  errflg
   real(kind=kind_phys),    dimension( its:ite, kts:kte )                    , &
            intent(out  )   ::                                        exch_hx, &
                                                                      exch_mx
   real(kind=kind_phys),    dimension( its:ite )                             , &
            intent(inout)    ::                                           u10, &
                                                                          v10
   real(kind=kind_phys),    dimension( its:ite ), optional                   , &
            intent(in  )    ::                                            uox, &
                                                                          vox
   real(kind=kind_phys), dimension( its:ite ), intent(out) ::           wstar, &
                                                                        delta
   integer :: i
   logical :: has_dusfc
   real(kind=kind_phys) :: s_dusfc
   logical :: has_dvsfc
   real(kind=kind_phys) :: s_dvsfc
   logical :: has_dtsfc
   real(kind=kind_phys) :: s_dtsfc
   logical :: has_dqsfc
   real(kind=kind_phys) :: s_dqsfc
   logical :: has_uox
   real(kind=kind_phys) :: s_uox
   logical :: has_vox
   real(kind=kind_phys) :: s_vox
   logical :: has_ctopo
   real(kind=kind_phys) :: s_ctopo
   logical :: has_ctopo2
   real(kind=kind_phys) :: s_ctopo2
   logical :: has_a_u
   real(kind=kind_phys), dimension(kts:kte) :: s_a_u
   logical :: has_a_v
   real(kind=kind_phys), dimension(kts:kte) :: s_a_v
   logical :: has_a_t
   real(kind=kind_phys), dimension(kts:kte) :: s_a_t
   logical :: has_a_q
   real(kind=kind_phys), dimension(kts:kte) :: s_a_q
   logical :: has_a_e
   real(kind=kind_phys), dimension(kts:kte) :: s_a_e
   logical :: has_b_u
   real(kind=kind_phys), dimension(kts:kte) :: s_b_u
   logical :: has_b_v
   real(kind=kind_phys), dimension(kts:kte) :: s_b_v
   logical :: has_b_t
   real(kind=kind_phys), dimension(kts:kte) :: s_b_t
   logical :: has_b_q
   real(kind=kind_phys), dimension(kts:kte) :: s_b_q
   logical :: has_b_e
   real(kind=kind_phys), dimension(kts:kte) :: s_b_e
   logical :: has_sfk
   real(kind=kind_phys), dimension(kts:kte) :: s_sfk
   logical :: has_vlk
   real(kind=kind_phys), dimension(kts:kte) :: s_vlk
   logical :: has_dlu
   real(kind=kind_phys), dimension(kts:kte) :: s_dlu
   logical :: has_dlg
   real(kind=kind_phys), dimension(kts:kte) :: s_dlg
   logical :: has_frcurb
   real(kind=kind_phys) :: s_frcurb

   ! P1b: kts=kms=1 here and in bl_ysu_col; pool levels use these bounds.
   ! Host slot 1 is safe with OMP disabled in configure.wrf (lines 129-131).
   ! Concurrent OpenMP host calls would race on slot 1; thread slots are not provided.
   call ysu_ws_alloc(kte-kts+1, kme-kms+1, 1)

   has_dusfc = present(dusfc)
   has_dvsfc = present(dvsfc)
   has_dtsfc = present(dtsfc)
   has_dqsfc = present(dqsfc)
   has_uox = present(uox)
   has_vox = present(vox)
   has_ctopo = present(ctopo)
   has_ctopo2 = present(ctopo2)
   has_a_u = present(a_u)
   has_a_v = present(a_v)
   has_a_t = present(a_t)
   has_a_q = present(a_q)
   has_a_e = present(a_e)
   has_b_u = present(b_u)
   has_b_v = present(b_v)
   has_b_t = present(b_t)
   has_b_q = present(b_q)
   has_b_e = present(b_e)
   has_sfk = present(sfk)
   has_vlk = present(vlk)
   has_dlu = present(dlu)
   has_dlg = present(dlg)
   has_frcurb = present(frcurb)

   do i = its,ite
      ! P1b: zero reused scratch before every host column, including BEP.
      call ysu_ws_zero_slot(1, kte-kts+1, kme-kms+1)
      s_uox = 0.
      if(has_uox) s_uox = uox(i)
      s_vox = 0.
      if(has_vox) s_vox = vox(i)
      s_ctopo = 0.
      if(has_ctopo) s_ctopo = ctopo(i)
      s_ctopo2 = 0.
      if(has_ctopo2) s_ctopo2 = ctopo2(i)
      s_a_u = 0.
      if(has_a_u) s_a_u = a_u(i,kts:kte)
      s_a_v = 0.
      if(has_a_v) s_a_v = a_v(i,kts:kte)
      s_a_t = 0.
      if(has_a_t) s_a_t = a_t(i,kts:kte)
      s_a_q = 0.
      if(has_a_q) s_a_q = a_q(i,kts:kte)
      s_a_e = 0.
      if(has_a_e) s_a_e = a_e(i,kts:kte)
      s_b_u = 0.
      if(has_b_u) s_b_u = b_u(i,kts:kte)
      s_b_v = 0.
      if(has_b_v) s_b_v = b_v(i,kts:kte)
      s_b_t = 0.
      if(has_b_t) s_b_t = b_t(i,kts:kte)
      s_b_q = 0.
      if(has_b_q) s_b_q = b_q(i,kts:kte)
      s_b_e = 0.
      if(has_b_e) s_b_e = b_e(i,kts:kte)
      s_sfk = 0.
      if(has_sfk) s_sfk = sfk(i,kts:kte)
      s_vlk = 0.
      if(has_vlk) s_vlk = vlk(i,kts:kte)
      s_dlu = 0.
      if(has_dlu) s_dlu = dlu(i,kts:kte)
      s_dlg = 0.
      if(has_dlg) s_dlg = dlg(i,kts:kte)
      s_frcurb = 0.
      if(has_frcurb) s_frcurb = frcurb(i)

      call bl_ysu_col(ux(i,kts:kte),vx(i,kts:kte),tx(i,kts:kte),qvx(i,kts:kte),qcx(i,kts:kte), &
                         qix(i,kts:kte),nmix,qmix(i,kts:kte,:),p2d(i,kts:kte),p2di(i,kms:kme), &
                         pi2d(i,kts:kte),f_qc,f_qi,utnp(i,kts:kte),vtnp(i,kts:kte),ttnp(i,kts:kte), &
                         qvtnp(i,kts:kte),qctnp(i,kts:kte),qitnp(i,kts:kte),qmixtnp(i,kts:kte,:),cp,g, &
                         rovcp,rd,rovg,ep1,ep2,karman,xlv,rv,dz8w2d(i,kts:kte),psfcpa(i),znt(i),ust(i), &
                         hpbl(i),s_dusfc,s_dvsfc,s_dtsfc,s_dqsfc,psim(i),psih(i),xland(i),hfx(i),qfx(i), &
                         wspd(i),br(i),dt,kpbl1d(i),exch_hx(i,kts:kte),exch_mx(i,kts:kte),wstar(i), &
                         delta(i),u10(i),v10(i),s_uox,s_vox,rthraten(i,kts:kte),ysu_topdown_pblmix, &
                         s_ctopo,s_ctopo2,s_a_u,s_a_v,s_a_t,s_a_q,s_a_e,s_b_u,s_b_v,s_b_t,s_b_q,s_b_e, &
                         s_sfk,s_vlk,s_dlu,s_dlg,s_frcurb,flag_bep,kte,kme,has_dusfc,has_dvsfc,has_dtsfc, &
                         has_dqsfc,has_uox,has_vox,has_ctopo,has_ctopo2,has_a_u,has_a_v,has_a_t,has_a_q, &
                         has_a_e,has_b_u,has_b_v,has_b_t,has_b_q,has_b_e,has_sfk,has_vlk,has_dlu,has_dlg, &
                         has_frcurb,1)
      if(has_dusfc) dusfc(i) = s_dusfc
      if(has_dvsfc) dvsfc(i) = s_dvsfc
      if(has_dtsfc) dtsfc(i) = s_dtsfc
      if(has_dqsfc) dqsfc(i) = s_dqsfc
   enddo

   errmsg = 'bl_ysu_run OK'
   errflg = 0
   end subroutine bl_ysu_run

!=================================================================================================================
! One YSU column. Horizontal work arrays become scalars or vertical arrays.
! P1b: caller allocates and zeros its unique pool slot; kts=kms=1 below.
! The tracer dimension in qmix/qmixtnp is retained. Solver calls have nt=1
! in the original; their column siblings therefore take one vertical RHS.
   subroutine bl_ysu_col(ux,vx,tx,qvx,qcx,qix,nmix,qmix,p2d,p2di,pi2d,f_qc,f_qi,utnp,vtnp,ttnp,qvtnp, &
                         qctnp,qitnp,qmixtnp,cp,g,rovcp,rd,rovg,ep1,ep2,karman,xlv,rv,dz8w2d,psfcpa,znt, &
                         ust,hpbl,dusfc,dvsfc,dtsfc,dqsfc,psim,psih,xland,hfx,qfx,wspd,br,dt,kpbl1d, &
                         exch_hx,exch_mx,wstar,delta,u10,v10,uox,vox,rthraten,ysu_topdown_pblmix,ctopo, &
                         ctopo2,a_u,a_v,a_t,a_q,a_e,b_u,b_v,b_t,b_q,b_e,sfk,vlk,dlu,dlg,frcurb,flag_bep, &
                         kte,kme,has_dusfc,has_dvsfc,has_dtsfc,has_dqsfc,has_uox,has_vox,has_ctopo, &
                         has_ctopo2,has_a_u,has_a_v,has_a_t,has_a_q,has_a_e,has_b_u,has_b_v,has_b_t, &
                         has_b_q,has_b_e,has_sfk,has_vlk,has_dlu,has_dlg,has_frcurb,islot)
!-------------------------------------------------------------------------------
   implicit none
   integer, intent(in) :: islot
!-------------------------------------------------------------------------------
!
!     this code is a revised vertical diffusion package ("ysupbl")
!     with a nonlocal turbulent mixing in the pbl after "mrfpbl".
!     the ysupbl (hong et al. 2006) is based on the study of noh
!     et al.(2003) and accumulated realism of the behavior of the
!     troen and mahrt (1986) concept implemented by hong and pan(1996).
!     the major ingredient of the ysupbl is the inclusion of an explicit
!     treatment of the entrainment processes at the entrainment layer.
!     this routine uses an implicit approach for vertical flux
!     divergence and does not require "miter" timesteps.
!     it includes vertical diffusion in the stable atmosphere
!     and moist vertical diffusion in clouds.
!
!     mrfpbl:
!     coded by song-you hong (ncep), implemented by jimy dudhia (ncar)
!              fall 1996
!
!     ysupbl:
!     coded by song-you hong (yonsei university) and implemented by
!              song-you hong (yonsei university) and jimy dudhia (ncar)
!              summer 2002
!
!     further modifications :
!              an enhanced stable layer mixing, april 2008
!              ==> increase pbl height when sfc is stable (hong 2010)
!              pressure-level diffusion, april 2009
!              ==> negligible differences
!              implicit forcing for momentum with clean up, july 2009
!              ==> prevents model blowup when sfc layer is too low
!              incresea of lamda, maximum (30, 0.1 x del z) feb 2010
!              ==> prevents model blowup when delz is extremely large
!              revised prandtl number at surface, peggy lemone, feb 2010
!              ==> increase kh, decrease mixing due to counter-gradient term
!              revised thermal, shin et al. mon. wea. rev. , songyou hong, aug 2011
!              ==> reduce the thermal strength when z1 < 0.1 h
!              revised prandtl number for free convection, dudhia, mar 2012
!              ==> pr0 = 1 + bke (=0.272) when neutral, kh is reduced
!              minimum kzo = 0.01, lo = min (30m,delz), hong, mar 2012
!              ==> weaker mixing when stable, and les resolution in vertical
!              gz1oz0 is removed, and psim psih are ln(z1/z0)-psim,h, hong, mar 2012
!              ==> consider thermal z0 when differs from mechanical z0
!              a bug fix in wscale computation in stable bl, sukanta basu, jun 2012
!              ==> wscale becomes small with height, and less mixing in stable bl
!              revision in background diffusion (kzo), jan 2016
!              ==> kzo = 0.1 for momentum and = 0.01 for mass to account for
!                  internal wave mixing of large et al. (1994), songyou hong, feb 2016
!              ==> alleviate superious excessive mixing when delz is large
!              add multilayer urban canopy models of BEP and BEP+BEM, jan 2021
!
!     references:
!
!        hendricks, knievel, and wang (2020), j. appl. meteor. clim.
!        hong (2010) quart. j. roy. met. soc
!        hong, noh, and dudhia (2006), mon. wea. rev.
!        hong and pan (1996), mon. wea. rev.
!        noh, chun, hong, and raasch (2003), boundary layer met.
!        troen and mahrt (1986), boundary layer met.
!
!-------------------------------------------------------------------------------
!
   real(kind=kind_phys),parameter    ::  xkzminm = 0.1,xkzminh = 0.01
   real(kind=kind_phys),parameter    ::  xkzmin = 0.01,xkzmax = 1000.,rimin = -100.
   real(kind=kind_phys),parameter    ::  rlam = 30.,prmin = 0.25,prmax = 4.
   real(kind=kind_phys),parameter    ::  brcr_ub = 0.0,brcr_sb = 0.25,cori = 1.e-4
   real(kind=kind_phys),parameter    ::  afac = 6.8,bfac = 6.8,pfac = 2.0,pfac_q = 2.0
   real(kind=kind_phys),parameter    ::  phifac = 8.,sfcfrac = 0.1
   real(kind=kind_phys),parameter    ::  d1 = 0.02, d2 = 0.05, d3 = 0.001
   real(kind=kind_phys),parameter    ::  h1 = 0.33333335, h2 = 0.6666667
   real(kind=kind_phys),parameter    ::  zfmin = 1.e-8,aphi5 = 5.,aphi16 = 16.
   real(kind=kind_phys),parameter    ::  tmin=1.e-2
   real(kind=kind_phys),parameter    ::  gamcrt = 3.,gamcrq = 2.e-3
   real(kind=kind_phys),parameter    ::  xka = 2.4e-5
   integer,parameter ::  imvdif = 1
   real(kind=kind_phys),parameter    ::  rcl = 1.0
   integer,parameter ::  kts=1, kms=1
!
   integer,  intent(in   )   ::     kte,kme

   logical,  intent(in)      ::     ysu_topdown_pblmix
!
   integer,  intent(in)      ::     nmix
!
   real(kind=kind_phys),     intent(in   )   ::     dt,cp,g,rovcp,rovg,rd,xlv,rv
!
   real(kind=kind_phys),     intent(in )     ::     ep1,ep2,karman
!
   logical,  intent(in )     ::     f_qc, f_qi
!
   real(kind=kind_phys),     dimension( kts:kte )                             , &
             intent(in)      ::                                        dz8w2d, &
                                                                         pi2d
!
   real(kind=kind_phys),     dimension( kts:kte )                             , &
             intent(in   )   ::                                            tx, &
                                                                          qvx, &
                                                                          qcx, &
                                                                          qix
!
   real(kind=kind_phys),     dimension( kts:kte,nmix )                           , &
             intent(in   )   ::                                          qmix
!
   real(kind=kind_phys),     dimension( kts:kte )                             , &
             intent(out  )   ::                                          utnp, &
                                                                         vtnp, &
                                                                         ttnp, &
                                                                        qvtnp
! Cloud tendencies are assigned only when enabled; preserve untouched storage.
   real(kind=kind_phys), dimension(kts:kte), intent(inout) :: qctnp,qitnp
!
   real(kind=kind_phys),     dimension( kts:kte,nmix )                           , &
             intent(out  )   ::                                       qmixtnp
!
   real(kind=kind_phys),     dimension( kms:kme )                             , &
             intent(in   )   ::                                          p2di
!
   real(kind=kind_phys),     dimension( kts:kte )                             , &
             intent(in   )   ::                                           p2d
!
   real(kind=kind_phys)                               , &
             intent(out  )   ::                                          hpbl
!
   real(kind=kind_phys)                               , &
             intent(out  ) ::                                 dusfc, &
                                                                        dvsfc, &
                                                                        dtsfc, &
                                                                        dqsfc
!
   real(kind=kind_phys)                               , &
             intent(in   )   ::                                           ust, &
                                                                          znt
   real(kind=kind_phys)                               , &
             intent(in   )   ::                                         xland, &
                                                                          hfx, &
                                                                          qfx
!
   real(kind=kind_phys), intent(in   )    ::      wspd
   real(kind=kind_phys), intent(in   )    ::        br
!
   real(kind=kind_phys), intent(in   )    ::      psim, &
                                                                         psih
!
   real(kind=kind_phys), intent(in   )    ::    psfcpa
   integer, intent(out  )   ::                     kpbl1d
!
   real(kind=kind_phys),     dimension( kts:kte )                             , &
             intent(in   )   ::                                            ux, &
                                                                           vx, &
                                                                      rthraten
   real(kind=kind_phys)                               , &
             intent(in   )   ::                                         ctopo, &
                                                                       ctopo2
!
   logical,  intent(in   )   ::                                      flag_bep
   real(kind=kind_phys),     dimension( kts:kte )                             , &
             intent(in   )   ::                                           a_u, &
                                                                          a_v, &
                                                                          a_t, &
                                                                          a_q, &
                                                                          a_e, &
                                                                          b_u, &
                                                                          b_v, &
                                                                          b_t, &
                                                                          b_q, &
                                                                          b_e, &
                                                                          sfk, &
                                                                          vlk, &
                                                                          dlu, &
                                                                          dlg
   real(kind=kind_phys)                               , &
             intent(in   )   ::                                        frcurb
!
!
! local vars
!
   real(kind=kind_phys)            ::           hol
!POOLED (phase13 P1b)    real(kind=kind_phys),     dimension( kms:kme )   ::            zq
!
!POOLED (phase13 P1b)    real(kind=kind_phys),     dimension( kts:kte )   ::                &
!POOLED (phase13 P1b)                                                                thx,thvx,thlix, &
!POOLED (phase13 P1b)                                                                           del, &
!POOLED (phase13 P1b)                                                                           dza, &
!POOLED (phase13 P1b)                                                                           dzq, &
!POOLED (phase13 P1b)                                                                         xkzom, &
!POOLED (phase13 P1b)                                                                         xkzoh, &
!POOLED (phase13 P1b)                                                                            za
!
   real(kind=kind_phys)             ::                &
                                                                         rhox, &
                                                                       govrth, &
                                                                  zl1,thermal, &
                                                                       wscale, &
                                                                  hgamt,hgamq, &
                                                                    brdn,brup, &
                                                                    phim,phih, &
                                                                        prpbl, &
                                                              wspd1,thermalli
!
!POOLED (phase13 P1b)    real(kind=kind_phys),    dimension( kts:kte )   :: xkzh,xkzm,xkzq, &
!POOLED (phase13 P1b)                                                                         f1,f2, &
!POOLED (phase13 P1b)                                                                         r1,r2, &
!POOLED (phase13 P1b)                                                                         ad,au, &
!POOLED (phase13 P1b)                                                                            cu, &
!POOLED (phase13 P1b)                                                                            al, &
!POOLED (phase13 P1b)                                                                          zfac, &
!POOLED (phase13 P1b)                                                                         rhox2, &
!POOLED (phase13 P1b)                                                                        hgamt2, &
!POOLED (phase13 P1b)                                                                   ad1,adm,adv
   ! adm remains an unpooled, unused local with its original type and bounds.
   real(kind=kind_phys), dimension( kts:kte ) :: adm
!
!jdf added exch_hx
!
   real(kind=kind_phys),    dimension( kts:kte )                    , &
            intent(out  )   ::                                        exch_hx, &
                                                                      exch_mx
!
   real(kind=kind_phys)                             , &
            intent(inout)    ::                                           u10, &
                                                                          v10
   real(kind=kind_phys)                   , &
            intent(in  )    ::                                            uox, &
                                                                          vox
   real(kind=kind_phys)    ::                   uoxl, &
                                                                         voxl
   real(kind=kind_phys)    ::                         &
                                                                         brcr, &
                                                                        sflux, &
                                                                         zol1, &
                                                                    brcr_sbro
!
   real(kind=kind_phys),    dimension( kts:kte)     ::         r3,f3
   integer             ::                  kpbl,kpblold
!
   logical             ::                        pblflg, &
                                                                       sfcflg, &
                                                                       stable, &
                                                                     cloudflg

   logical                                   ::                     definebrup
!
   integer ::  n,k,l,ic,is,kk
   integer ::  klpbl
!
!
   real(kind=kind_phys)    ::  dt2,rdt,spdk2,fm,fh,hol1,gamfac,vpert,prnum,prnum0
   real(kind=kind_phys)    ::  ss,ri,qmean,tmean,alph,chi,zk,rl2,dk,sri
   real(kind=kind_phys)    ::  brint,dtodsd,dtodsu,rdz,dsdzt,dsdzq,dsdz2,rlamdz
   real(kind=kind_phys)    ::  utend,vtend,ttend,qtend
   real(kind=kind_phys)    ::  dtstep,govrthv
   real(kind=kind_phys)    ::  cont, conq, conw, conwrc
!

!POOLED (phase13 P1b)    real(kind=kind_phys), dimension( kts:kte )    :: wscalek,wscalek2
   real(kind=kind_phys), intent(out) ::           wstar, &
                                                                        delta
!POOLED (phase13 P1b)    real(kind=kind_phys), dimension( kts:kte )     ::     xkzml,xkzhl, &
!POOLED (phase13 P1b)                                                                zfacent,entfac
!POOLED (phase13 P1b)    real(kind=kind_phys), dimension( kts:kte )     ::            qcxl, &
!POOLED (phase13 P1b)                                                                          qixl
   real(kind=kind_phys)              ::            ust3, &
                                                                       wstar3, &
                                                                     wstar3_2, &
                                                                  hgamu,hgamv, &
                                                                      wm2, we, &
                                                                       bfxpbl, &
                                                                hfxpbl,qfxpbl, &
                                                                ufxpbl,vfxpbl, &
                                                                        dthvx
   real(kind=kind_phys)    ::  prnumfac,bfx0,hfx0,qfx0,delb,dux,dvx,           &
               dsdzu,dsdzv,wm3,dthx,dqx,wspd10,ross,tem1,dsig,tvcon,conpr,     &
               prfac,prfac2,phim8z,radsum,tmp1,templ,rvls,temps,ent_eff,       &
               rcldb,bruptmp,radflux,vconvlim,vconvnew,fluxc,vconvc,vconv
!topo-corr
!POOLED (phase13 P1b)    real(kind=kind_phys),    dimension( kts:kte )    ::          fric, &
!POOLED (phase13 P1b)                                                                        tke_ysu,&
!POOLED (phase13 P1b)                                                                         el_ysu,&
!POOLED (phase13 P1b)                                                                      shear_ysu,&
!POOLED (phase13 P1b)                                                                       buoy_ysu
   real(kind=kind_phys) ::                    pblh_ysu,&
                                                                       vconvfx
!
   real(kind=kind_phys)      ::                                      bepswitch

!POOLED (phase13 P1b)    real(kind=kind_phys),    dimension( kts:kte )    ::                &
!POOLED (phase13 P1b)                a_u2d,a_v2d,a_t2d,a_q2d,a_e2d,b_u2d,b_v2d,b_t2d,b_q2d,b_e2d,    &
!POOLED (phase13 P1b)                sfk2d,vlk2d,dlu2d,dlg2d
   real(kind=kind_phys)             ::                &
               frc_urb1d

!POOLED (phase13 P1b)    real(kind=kind_phys),     dimension( kts:kte  ) :: thvx_1d,tke_1d,dzq_1d
!POOLED (phase13 P1b)    real(kind=kind_phys),     dimension( kts:kte+1) :: zq_1d

!
!-------------------------------------------------------------------------------
!
   logical, intent(in) :: has_dusfc
   logical, intent(in) :: has_dvsfc
   logical, intent(in) :: has_dtsfc
   logical, intent(in) :: has_dqsfc
   logical, intent(in) :: has_uox
   logical, intent(in) :: has_vox
   logical, intent(in) :: has_ctopo
   logical, intent(in) :: has_ctopo2
   logical, intent(in) :: has_a_u
   logical, intent(in) :: has_a_v
   logical, intent(in) :: has_a_t
   logical, intent(in) :: has_a_q
   logical, intent(in) :: has_a_e
   logical, intent(in) :: has_b_u
   logical, intent(in) :: has_b_v
   logical, intent(in) :: has_b_t
   logical, intent(in) :: has_b_q
   logical, intent(in) :: has_b_e
   logical, intent(in) :: has_sfk
   logical, intent(in) :: has_vlk
   logical, intent(in) :: has_dlu
   logical, intent(in) :: has_dlg
   logical, intent(in) :: has_frcurb
   !$acc routine seq

   klpbl = kte
!
   cont=cp/g
   conq=xlv/g
   conw=1./g
   conwrc = conw*sqrt(rcl)
   conpr = bfac*karman*sfcfrac
!
!  k-start index for tracer diffusion
!
   if(f_qc) then
      do k = kts,kte
           ws_qcxl(islot,k)  = qcx(k)
      enddo
   else
      do k = kts,kte
           ws_qcxl(islot,k) = 0.
      enddo
   endif
!
   if(f_qi) then
      do k = kts,kte
           ws_qixl(islot,k)  = qix(k)
      enddo
   else
      do k = kts,kte
           ws_qixl(islot,k) = 0.
      enddo
   endif
!
   do k = kts,kte
       ws_thx(islot,k) = tx(k)/pi2d(k)
       ws_thlix(islot,k) = (tx(k)-xlv*ws_qcxl(islot,k)/cp-2.834E6*ws_qixl(islot,k)/cp)/pi2d(k)
   enddo
!
   do k = kts,kte
       tvcon = (1.+ep1*qvx(k))
       ws_thvx(islot,k) = ws_thx(islot,k)*tvcon
   enddo
!
   if ( has_uox .and. has_vox ) then
         uoxl = uox
         voxl = vox
   else
         uoxl = 0
         voxl = 0
   endif
!
     tvcon = (1.+ep1*qvx(1))
     rhox = psfcpa/(rd*tx(1)*tvcon)
     govrth = g/ws_thx(islot,1)
!
   if(has_a_u .and. has_a_v .and. has_a_t .and. &
      has_a_q .and. has_a_t .and. has_a_e .and. &
      has_b_u .and. has_b_v .and. has_b_t .and. &
      has_b_q .and. has_b_e .and. has_dlg .and. &
      has_dlu .and. has_sfk .and. has_vlk .and. &
      has_frcurb .and. flag_bep) then

      bepswitch=1.0
      do k = kts, kte
            ws_a_u2d(islot,k) = a_u(k)
            ws_a_v2d(islot,k) = a_v(k)
            ws_a_t2d(islot,k) = a_t(k)
            ws_a_q2d(islot,k) = a_q(k)
            ws_a_e2d(islot,k) = a_e(k)
            ws_b_u2d(islot,k) = b_u(k)
            ws_b_v2d(islot,k) = b_v(k)
            ws_b_t2d(islot,k) = b_t(k)
            ws_b_q2d(islot,k) = b_q(k)
            ws_b_e2d(islot,k) = b_e(k)
            ws_dlg2d(islot,k) = dlg(k)
            ws_dlu2d(islot,k) = dlu(k)
            ws_vlk2d(islot,k) = vlk(k)
            ws_sfk2d(islot,k) = sfk(k)
      enddo
         frc_urb1d = frcurb
   else
      bepswitch=0.0
      do k = kts, kte
            ws_a_u2d(islot,k) = 0.0
            ws_a_v2d(islot,k) = 0.0
            ws_a_t2d(islot,k) = 0.0
            ws_a_q2d(islot,k) = 0.0
            ws_a_e2d(islot,k) = 0.0
            ws_b_u2d(islot,k) = 0.0
            ws_b_v2d(islot,k) = 0.0
            ws_b_t2d(islot,k) = 0.0
            ws_b_q2d(islot,k) = 0.0
            ws_b_e2d(islot,k) = 0.0
            ws_dlg2d(islot,k) = 0.0
            ws_dlu2d(islot,k) = 0.0
            ws_vlk2d(islot,k) = 1.0
            ws_sfk2d(islot,k) = 1.0
      enddo
         frc_urb1d = 0.0
   endif
!
!-----compute the height of full- and half-sigma levels above ground
!     level, and the layer thicknesses.
!
     ws_zq(islot,1) = 0.
!
   do k = kts,kte
       ws_zq(islot,k+1) = dz8w2d(k)+ws_zq(islot,k)
       tvcon = (1.+ep1*qvx(k))
       ws_rhox2(islot,k) = p2d(k)/(rd*tx(k)*tvcon)
   enddo
!
   do k = kts,kte
       ws_za(islot,k) = 0.5*(ws_zq(islot,k)+ws_zq(islot,k+1))
       ws_dzq(islot,k) = ws_zq(islot,k+1)-ws_zq(islot,k)
       ws_del(islot,k) = p2di(k)-p2di(k+1)
   enddo
!
     ws_dza(islot,1) = ws_za(islot,1)
!
   do k = kts+1,kte
       ws_dza(islot,k) = ws_za(islot,k)-ws_za(islot,k-1)
   enddo
!
!-----initialize output and local exchange coefficents:
   do k = kts,kte
       exch_hx(k) = 0.
       exch_mx(k) = 0.
       ws_xkzh(islot,k)    = 0.
       ws_xkzhl(islot,k)   = 0.
       ws_xkzm(islot,k)    = 0.
       ws_xkzml(islot,k)   = 0.
       ws_xkzq(islot,k)    = 0.
   enddo
!
     wspd1 = sqrt( (ux(1)-uoxl)*(ux(1)-uoxl) + (vx(1)-voxl)*(vx(1)-voxl) )+1.e-9
!
!---- compute vertical diffusion
!
! - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -
!     compute preliminary variables
!
   dtstep = dt
   dt2 = 2.*dtstep
   rdt = 1./dt2
!
     bfxpbl = 0.0
     hfxpbl = 0.0
     qfxpbl = 0.0
     ufxpbl = 0.0
     vfxpbl = 0.0
     hgamu  = 0.0
     hgamv  = 0.0
     delta  = 0.0
     wstar3_2 =  0.0
!
   do k = kts,klpbl
       ws_wscalek(islot,k) = 0.0
       ws_wscalek2(islot,k) = 0.0
   enddo
!
   do k = kts,klpbl
       ws_zfac(islot,k) = 0.0
   enddo
   do k = kts,klpbl-1
       ws_xkzom(islot,k) = xkzminm
       ws_xkzoh(islot,k) = xkzminh
   enddo
!
      if(has_dusfc) dusfc = 0.
      if(has_dvsfc) dvsfc = 0.
      if(has_dtsfc) dtsfc = 0.
      if(has_dqsfc) dqsfc = 0.
!
     hgamt  = 0.
     hgamq  = 0.
     wscale = 0.
     we     = 0.
     kpbl   = 1
     hpbl   = ws_zq(islot,1)
     zl1    = ws_za(islot,1)
     thermal= ws_thvx(islot,1)
     thermalli = ws_thlix(islot,1)
     pblflg = .true.
     sfcflg = .true.
     sflux = hfx/rhox/cp + qfx/rhox*ep1*ws_thx(islot,1)
     if(br.gt.0.0) sfcflg = .false.
!
!     compute the first guess of pbl height
!
     stable = .false.
     brup = br
     brcr = brcr_ub
!
   do k = 2,klpbl
       if(.not.stable)then
         brdn = brup
         spdk2   = max(ux(k)**2+vx(k)**2,1.)
         brup = (ws_thvx(islot,k)-thermal)*(g*ws_za(islot,k)/ws_thvx(islot,1))/spdk2
         kpbl = k
         stable = brup.gt.brcr
       endif
   enddo
!
     k = kpbl
     if(brdn.ge.brcr)then
       brint = 0.
     elseif(brup.le.brcr)then
       brint = 1.
     else
       brint = (brcr-brdn)/(brup-brdn)
     endif
     hpbl = ws_za(islot,k-1)+brint*(ws_za(islot,k)-ws_za(islot,k-1))
     if(hpbl.lt.ws_zq(islot,2)) kpbl = 1
     if(kpbl.le.1) pblflg = .false.
!
     fm = psim
     fh = psih
     zol1 = max(br*fm*fm/fh,rimin)
     if(sfcflg)then
       zol1 = min(zol1,-zfmin)
     else
       zol1 = max(zol1,zfmin)
     endif
     hol1 = zol1*hpbl/zl1*sfcfrac
     if(sfcflg)then
       phim = (1.-aphi16*hol1)**(-1./4.)
       phih = (1.-aphi16*hol1)**(-1./2.)
       bfx0 = max(sflux,0.)
       hfx0 = max(hfx/rhox/cp,0.)
       qfx0 = max(ep1*ws_thx(islot,1)*qfx/rhox,0.)
       wstar3 = (govrth*bfx0*hpbl)
       wstar = (wstar3)**h1
     else
       phim = (1.+aphi5*hol1)
       phih = phim
       wstar  = 0.
       wstar3 = 0.
     endif
     ust3   = ust**3.
     wscale = (ust3+phifac*karman*wstar3*0.5)**h1
     wscale = min(wscale,ust*aphi16)
     wscale = max(wscale,ust/aphi5)
!
!     compute the surface variables for pbl height estimation
!     under unstable conditions
!
     if(sfcflg.and.sflux.gt.0.0)then
       gamfac   = bfac/rhox/wscale
       hgamt = min(gamfac*hfx/cp,gamcrt)
       hgamq = min(gamfac*qfx,gamcrq)
       vpert = (hgamt+ep1*ws_thx(islot,1)*hgamq)/bfac*afac
       thermal = thermal+max(vpert,0.)*min(ws_za(islot,1)/(sfcfrac*hpbl),1.0)
       thermalli= thermalli+max(vpert,0.)*min(ws_za(islot,1)/(sfcfrac*hpbl),1.0)
       hgamt = max(hgamt,0.0)
       hgamq = max(hgamq,0.0)
       brint    = -15.9*ust*ust/wspd*wstar3/(wscale**4.)
       hgamu = brint*ux(1)
       hgamv = brint*vx(1)
     else
       pblflg = .false.
     endif
!
!     enhance the pbl height by considering the thermal
!
     if(pblflg)then
       kpbl = 1
       hpbl = ws_zq(islot,1)
     endif
!
     if(pblflg)then
       stable = .false.
       brup = br
       brcr = brcr_ub
     endif
!
   do k = 2,klpbl
       if(.not.stable.and.pblflg)then
         brdn = brup
         spdk2   = max(ux(k)**2+vx(k)**2,1.)
         brup = (ws_thvx(islot,k)-thermal)*(g*ws_za(islot,k)/ws_thvx(islot,1))/spdk2
         kpbl = k
         stable = brup.gt.brcr
       endif
   enddo
!
!     enhance pbl by theta-li
!
   if (ysu_topdown_pblmix)then
        kpblold = kpbl
        definebrup=.false.
        do k = kpblold, kte-1
           spdk2   = max(ux(k)**2+vx(k)**2,1.)
           bruptmp = (ws_thlix(islot,k)-thermalli)*(g*ws_za(islot,k)/ws_thlix(islot,1))/spdk2
           stable = bruptmp.ge.brcr
           if (definebrup) then
           kpbl = k
           brup = bruptmp
           definebrup=.false.
           endif
           if (.not.stable) then !overwrite brup brdn values
           brdn=bruptmp
           definebrup=.true.
           pblflg=.true.
           endif
        enddo
   endif

     if(pblflg) then
       k = kpbl
       if(brdn.ge.brcr)then
         brint = 0.
       elseif(brup.le.brcr)then
         brint = 1.
       else
         brint = (brcr-brdn)/(brup-brdn)
       endif
       hpbl = ws_za(islot,k-1)+brint*(ws_za(islot,k)-ws_za(islot,k-1))
       if(hpbl.lt.ws_zq(islot,2)) kpbl = 1
       if(kpbl.le.1) pblflg = .false.
     endif
!
!     stable boundary layer
!
     if((.not.sfcflg).and.hpbl.lt.ws_zq(islot,2)) then
       brup = br
       stable = .false.
     else
       stable = .true.
     endif
!
     if((.not.stable).and.((xland-1.5).ge.0))then
       wspd10 = u10*u10 + v10*v10
       wspd10 = sqrt(wspd10)
       ross = wspd10 / (cori*znt)
       brcr_sbro = min(0.16*(1.e-7*ross)**(-0.18),.3)
     endif
!
     if(.not.stable)then
       if((xland-1.5).ge.0)then
         brcr = brcr_sbro
       else
         brcr = brcr_sb
       endif
     endif
!
   do k = 2,klpbl
       if(.not.stable)then
         brdn = brup
         spdk2   = max(ux(k)**2+vx(k)**2,1.)
         brup = (ws_thvx(islot,k)-thermal)*(g*ws_za(islot,k)/ws_thvx(islot,1))/spdk2
         kpbl = k
         stable = brup.gt.brcr
       endif
   enddo
!
     if((.not.sfcflg).and.hpbl.lt.ws_zq(islot,2)) then
       k = kpbl
       if(brdn.ge.brcr)then
         brint = 0.
       elseif(brup.le.brcr)then
         brint = 1.
       else
         brint = (brcr-brdn)/(brup-brdn)
       endif
       hpbl = ws_za(islot,k-1)+brint*(ws_za(islot,k)-ws_za(islot,k-1))
       if(hpbl.lt.ws_zq(islot,2)) kpbl = 1
       if(kpbl.le.1) pblflg = .false.
     endif
!
!     estimate the entrainment parameters
!
     cloudflg=.false. 
     if(pblflg) then
       k = kpbl - 1
       wm3       = wstar3 + 5. * ust3
       wm2    = wm3**h2
       bfxpbl = -0.15*ws_thvx(islot,1)/g*wm3/hpbl
       dthvx  = max(ws_thvx(islot,k+1)-ws_thvx(islot,k),tmin)
       we = max(bfxpbl/dthvx,-sqrt(wm2))
       if((ws_qcxl(islot,k)+ws_qixl(islot,k)).gt.0.01e-3.and.ysu_topdown_pblmix)then
           if ( kpbl .ge. 2) then
                cloudflg=.true. 
                templ=ws_thlix(islot,k)*(p2di(k+1)/100000)**rovcp
                !rvls is ws at full level
                rvls=100.*6.112*EXP(17.67*(templ-273.16)/(templ-29.65))*(ep2/p2di(k+1))
                temps=templ + ((qvx(k)+ws_qcxl(islot,k))-rvls)/(cp/xlv  + &
                ep2*xlv*rvls/(rd*templ**2))
                rvls=100.*6.112*EXP(17.67*(temps-273.15)/(temps-29.65))*(ep2/p2di(k+1))
                rcldb=max((qvx(k)+ws_qcxl(islot,k))-rvls,0.)
                !entrainment efficiency
                dthvx  = (ws_thlix(islot,k+2)+ws_thx(islot,k+2)*ep1*(qvx(k+2)+ws_qcxl(islot,k+2))) &
                          - (ws_thlix(islot,k) + ws_thx(islot,k)  *ep1*(qvx(k)  +ws_qcxl(islot,k)))
                dthvx  = max(dthvx,0.1)
                tmp1      = xlv/cp * rcldb/(pi2d(k)*dthvx)
                ent_eff   = min(0.2 * 8. * tmp1, 0.4)

                radsum=0.
                do kk = 1,kpbl-1
                   radflux=rthraten(kk)*pi2d(kk) !converts theta/s to temp/s
                   radflux=radflux*cp/g*(p2di(kk)-p2di(kk+1)) ! converts temp/s to W/m^2
                   if (radflux < 0.0 ) radsum=abs(radflux)+radsum
                enddo
                radsum=max(radsum,0.0)

                !recompute entrainment from sfc thermals
                bfx0 = max(max(sflux,0.0)-radsum/ws_rhox2(islot,k)/cp,0.)
                bfx0 = max(sflux,0.0)
                wm3 = (govrth*bfx0*hpbl)+5. * ust3
                wm2    = wm3**h2
                bfxpbl = -0.15*ws_thvx(islot,1)/g*wm3/hpbl
                dthvx  = max(ws_thvx(islot,k+1)-ws_thvx(islot,k),tmin)
                we = max(bfxpbl/dthvx,-sqrt(wm2))

                !entrainment from PBL top thermals
                bfx0 = max(radsum/ws_rhox2(islot,k)/cp-max(sflux,0.0),0.)
                bfx0 = max(radsum/ws_rhox2(islot,k)/cp,0.)
                wm3       = (g/ws_thvx(islot,k)*bfx0*hpbl) ! this is wstar3
                wm2    = wm2+wm3**h2
                bfxpbl = - ent_eff * bfx0
                dthvx  = max(ws_thvx(islot,k+1)-ws_thvx(islot,k),0.1)
                we = we + max(bfxpbl/dthvx,-sqrt(wm3**h2))

                !wstar3_2
                bfx0 = max(radsum/ws_rhox2(islot,k)/cp,0.)
                wstar3_2 =  (g/ws_thvx(islot,k)*bfx0*hpbl)
                !recompute hgamt 
                wscale = (ust3+phifac*karman*(wstar3+wstar3_2)*0.5)**h1
                wscale = min(wscale,ust*aphi16)
                wscale = max(wscale,ust/aphi5)
                gamfac   = bfac/rhox/wscale
                hgamt = min(gamfac*hfx/cp,gamcrt)
                hgamq = min(gamfac*qfx,gamcrq)
                gamfac   = bfac/ws_rhox2(islot,k)/wscale
                ws_hgamt2(islot,k) = min(gamfac*radsum/cp,gamcrt)
                hgamt = max(hgamt,0.0) + max(ws_hgamt2(islot,k),0.0)
                brint    = -15.9*ust*ust/wspd*(wstar3+wstar3_2)/(wscale**4.)
                hgamu = brint*ux(1)
                hgamv = brint*vx(1)
           endif
       endif
       prpbl = 1.0
       dthx  = max(ws_thx(islot,k+1)-ws_thx(islot,k),tmin)
       dqx   = min(qvx(k+1)-qvx(k),0.0)
       hfxpbl = we*dthx
       qfxpbl = we*dqx
!
       dux = ux(k+1)-ux(k)
       dvx = vx(k+1)-vx(k)
       if(dux.gt.tmin) then
         ufxpbl = max(prpbl*we*dux,-ust*ust)
       elseif(dux.lt.-tmin) then
         ufxpbl = min(prpbl*we*dux,ust*ust)
       else
         ufxpbl = 0.0
       endif
       if(dvx.gt.tmin) then
         vfxpbl = max(prpbl*we*dvx,-ust*ust)
       elseif(dvx.lt.-tmin) then
         vfxpbl = min(prpbl*we*dvx,ust*ust)
       else
         vfxpbl = 0.0
       endif
       delb  = govrth*d3*hpbl
       delta = min(d1*hpbl + d2*wm2/delb,100.)
     endif
!
   do k = kts,klpbl
       if(pblflg.and.k.ge.kpbl)then
         ws_entfac(islot,k) = ((ws_zq(islot,k+1)-hpbl)/delta)**2.
       else
         ws_entfac(islot,k) = 1.e30
       endif
   enddo
!
!     compute diffusion coefficients below pbl
!
   do k = kts,klpbl
       if(k.lt.kpbl) then
         ws_zfac(islot,k) = min(max((1.-(ws_zq(islot,k+1)-zl1)/(hpbl-zl1)),zfmin),1.)
         ws_zfacent(islot,k) = (1.-ws_zfac(islot,k))**3.
         ws_wscalek(islot,k) = (ust3+phifac*karman*wstar3*(1.-ws_zfac(islot,k)))**h1
         ws_wscalek2(islot,k) = (phifac*karman*wstar3_2*(ws_zfac(islot,k)))**h1
         if(sfcflg) then
           prfac = conpr
           prfac2 = 15.9*(wstar3+wstar3_2)/ust3/(1.+4.*karman*(wstar3+wstar3_2)/ust3)
           prnumfac = -3.*(max(ws_zq(islot,k+1)-sfcfrac*hpbl,0.))**2./hpbl**2.
         else
           prfac = 0.
           prfac2 = 0.
           prnumfac = 0.
           phim8z = 1.+aphi5*zol1*ws_zq(islot,k+1)/zl1
           ws_wscalek(islot,k) = ust/phim8z
           ws_wscalek(islot,k) = max(ws_wscalek(islot,k),0.001)
         endif
         prnum0 = (phih/phim+prfac)
         prnum0 = max(min(prnum0,prmax),prmin)
           ws_xkzm(islot,k) = ws_wscalek(islot,k) *karman*    ws_zq(islot,k+1)      *    ws_zfac(islot,k)**pfac+ &
                       ws_wscalek2(islot,k)*karman*(hpbl-ws_zq(islot,k+1))*(1-ws_zfac(islot,k))**pfac
         !Do not include xkzm at kpbl-1 since it changes entrainment
         if (k.eq.kpbl-1.and.cloudflg.and.we.lt.0.0) then
           ws_xkzm(islot,k) = 0.0
         endif
         prnum =  1. + (prnum0-1.)*exp(prnumfac)
         ws_xkzq(islot,k) = ws_xkzm(islot,k)/prnum*ws_zfac(islot,k)**(pfac_q-pfac)
         prnum0 = prnum0/(1.+prfac2*karman*sfcfrac)
         prnum =  1. + (prnum0-1.)*exp(prnumfac)
         ws_xkzh(islot,k) = ws_xkzm(islot,k)/prnum
         ws_xkzm(islot,k) = ws_xkzm(islot,k)+ws_xkzom(islot,k)
         ws_xkzh(islot,k) = ws_xkzh(islot,k)+ws_xkzoh(islot,k)
         ws_xkzq(islot,k) = ws_xkzq(islot,k)+ws_xkzoh(islot,k)
         ws_xkzm(islot,k) = min(ws_xkzm(islot,k),xkzmax)
         ws_xkzh(islot,k) = min(ws_xkzh(islot,k),xkzmax)
         ws_xkzq(islot,k) = min(ws_xkzq(islot,k),xkzmax)
       endif
   enddo
!
!     compute diffusion coefficients over pbl (free atmosphere)
!
   do k = kts,kte-1
       if(k.ge.kpbl) then
         ss = ((ux(k+1)-ux(k))*(ux(k+1)-ux(k))                         &
              +(vx(k+1)-vx(k))*(vx(k+1)-vx(k)))                        &
              /(ws_dza(islot,k+1)*ws_dza(islot,k+1))+1.e-9
         govrthv = g/(0.5*(ws_thvx(islot,k+1)+ws_thvx(islot,k)))
         ri = govrthv*(ws_thvx(islot,k+1)-ws_thvx(islot,k))/(ss*ws_dza(islot,k+1))
         if(imvdif.eq.1)then
           if((ws_qcxl(islot,k)+ws_qixl(islot,k)).gt.0.01e-3.and. &
              (ws_qcxl(islot,k+1)+ws_qixl(islot,k+1)).gt.0.01e-3)then
!      in cloud
             qmean = 0.5*(qvx(k)+qvx(k+1))
             tmean = 0.5*(tx(k)+tx(k+1))
             alph  = xlv*qmean/rd/tmean
             chi   = xlv*xlv*qmean/cp/rv/tmean/tmean
             ri    = (1.+alph)*(ri-g*g/ss/tmean/cp*((chi-alph)/(1.+chi)))
           endif
         endif
         zk = karman*ws_zq(islot,k+1)
         rlamdz = min(max(0.1*ws_dza(islot,k+1),rlam),300.)
         rlamdz = min(ws_dza(islot,k+1),rlamdz)
         rl2 = (zk*rlamdz/(rlamdz+zk))**2
         dk = rl2*sqrt(ss)
         if(ri.lt.0.)then
! unstable regime
           ri = max(ri, rimin)
           sri = sqrt(-ri)
           ws_xkzm(islot,k) = dk*(1+8.*(-ri)/(1+1.746*sri))
           ws_xkzh(islot,k) = dk*(1+8.*(-ri)/(1+1.286*sri))
         else
! stable regime
           ws_xkzh(islot,k) = dk/(1+5.*ri)**2
           prnum = 1.0+2.1*ri
           prnum = min(prnum,prmax)
           ws_xkzm(islot,k) = ws_xkzh(islot,k)*prnum
         endif
!
         ws_xkzm(islot,k) = ws_xkzm(islot,k)+ws_xkzom(islot,k)
         ws_xkzh(islot,k) = ws_xkzh(islot,k)+ws_xkzoh(islot,k)
         ws_xkzm(islot,k) = min(ws_xkzm(islot,k),xkzmax)
         ws_xkzh(islot,k) = min(ws_xkzh(islot,k),xkzmax)
         ws_xkzml(islot,k) = ws_xkzm(islot,k)
         ws_xkzhl(islot,k) = ws_xkzh(islot,k)
       endif
   enddo
!
!     compute tridiagonal matrix elements for heat
!
   do k = kts,kte
       ws_au(islot,k) = 0.
       ws_al(islot,k) = 0.
       ws_ad(islot,k) = 0.
       ws_f1(islot,k) = 0.
   enddo
!
     ws_ad(islot,1) = 1.
     ws_f1(islot,1) = ws_thx(islot,1)-300.+(1.0-bepswitch)*hfx/cont/ws_del(islot,1)*dt2
!
   do k = kts,kte-1
       dtodsd = ws_sfk2d(islot,k)*dt2/ws_del(islot,k)
       dtodsu = ws_sfk2d(islot,k)*dt2/ws_del(islot,k+1)
       dsig   = p2d(k)-p2d(k+1)
       rdz    = 1./ws_dza(islot,k+1)
       tem1   = dsig*ws_xkzh(islot,k)*rdz
       if(pblflg.and.k.lt.kpbl) then
         dsdzt = tem1*(-hgamt/hpbl-hfxpbl*ws_zfacent(islot,k)/ws_xkzh(islot,k))
         ws_f1(islot,k)   = ws_f1(islot,k)+dtodsd*dsdzt
         ws_f1(islot,k+1) = ws_thx(islot,k+1)-300.-dtodsu*dsdzt
       elseif(pblflg.and.k.ge.kpbl.and.ws_entfac(islot,k).lt.4.6) then
         ws_xkzh(islot,k) = -we*ws_dza(islot,kpbl)*exp(-ws_entfac(islot,k))
         ws_xkzh(islot,k) = sqrt(ws_xkzh(islot,k)*ws_xkzhl(islot,k))
         ws_xkzh(islot,k) = max(ws_xkzh(islot,k),ws_xkzoh(islot,k))
         ws_xkzh(islot,k) = min(ws_xkzh(islot,k),xkzmax)
         ws_f1(islot,k+1) = ws_thx(islot,k+1)-300.
       else
         ws_f1(islot,k+1) = ws_thx(islot,k+1)-300.
       endif
       tem1   = dsig*ws_xkzh(islot,k)*rdz
       dsdz2     = tem1*rdz
       ws_au(islot,k)   = -dtodsd*dsdz2/ws_vlk2d(islot,k)
       ws_al(islot,k)   = -dtodsu*dsdz2/ws_vlk2d(islot,k)
       ws_ad(islot,k)   = ws_ad(islot,k)-ws_au(islot,k)
       ws_ad(islot,k+1) = 1.-ws_al(islot,k)
       exch_hx(k+1) = ws_xkzh(islot,k)
   enddo
!
! add bep/bep+bem forcing for heat if flag_bep=.true.
!
   do k = kts,kte
      ws_ad(islot,k) = ws_ad(islot,k) - ws_a_t2d(islot,k)*dt2
      ws_f1(islot,k) = ws_f1(islot,k) + ws_b_t2d(islot,k)*dt2
   enddo
!
! copies here to avoid duplicate input args for tridin
!
   do k = kts,kte
       ws_cu(islot,k) = ws_au(islot,k)
       ws_r1(islot,k) = ws_f1(islot,k)
   enddo
!
   call tridin_ysu_col_ws(size(ws_al,1),ws_al,ws_ad,ws_cu,ws_r1,ws_au,ws_f1,kts,kte,islot)
!
!     recover tendencies of heat
!
   do k = kte,kts,-1
#if (NEED_B4B_DURING_CCPP_TESTING == 1)
       ttend = (ws_f1(islot,k)-ws_thx(islot,k)+300.)*rdt*pi2d(k)
       ttnp(k) = ttend
       if(has_dtsfc) dtsfc = dtsfc+ttend*cont*ws_del(islot,k)/pi2d(k)
#elif (NEED_B4B_DURING_CCPP_TESTING != 1)
       ttend = (ws_f1(islot,k)-ws_thx(islot,k)+300.)*rdt
       ttnp(k) = ttend
       if(has_dtsfc) dtsfc = dtsfc+ttend*cont*ws_del(islot,k)
#endif
   enddo
!

!--- compute tridiagonal matrix elements for water vapor, cloud water, and cloud ice:
   !--- initialization of k-coefficient above the PBL.
      do k = kts,kte-1
         if(k .ge. kpbl) ws_xkzq(islot,k) = ws_xkzh(islot,k)
      enddo

   !--- water vapor:
      do k = kts,kte
         ws_au(islot,k) = 0.
         ws_al(islot,k) = 0.
         ws_ad(islot,k) = 0.
         ws_f1(islot,k) = 0.
         ws_r1(islot,k) = 0.
      enddo

      k = 1
      ws_ad(islot,1) = 1.
      ws_f1(islot,1) = qvx(1)+(1.0-bepswitch)*qfx*g/ws_del(islot,1)*dt2

      do k = kts,kte-1
         dtodsd = ws_sfk2d(islot,k)*dt2/ws_del(islot,k)
         dtodsu = ws_sfk2d(islot,k)*dt2/ws_del(islot,k+1)
         dsig   = p2d(k)-p2d(k+1)
         rdz    = 1./ws_dza(islot,k+1)
         tem1   = dsig*ws_xkzq(islot,k)*rdz
         if(pblflg.and.k.lt.kpbl) then
            dsdzq = tem1*(-qfxpbl*ws_zfacent(islot,k)/ws_xkzq(islot,k))
            ws_f1(islot,k) = ws_f1(islot,k)+dtodsd*dsdzq
            ws_f1(islot,k+1) = qvx(k+1)-dtodsu*dsdzq
         elseif(pblflg.and.k.ge.kpbl.and.ws_entfac(islot,k).lt.4.6) then
            ws_xkzq(islot,k) = -we*ws_dza(islot,kpbl)*exp(-ws_entfac(islot,k))
            ws_xkzq(islot,k) = sqrt(ws_xkzq(islot,k)*ws_xkzhl(islot,k))
            ws_xkzq(islot,k) = max(ws_xkzq(islot,k),ws_xkzoh(islot,k))
            ws_xkzq(islot,k) = min(ws_xkzq(islot,k),xkzmax)
            ws_f1(islot,k+1) = qvx(k+1)
         else
            ws_f1(islot,k+1) = qvx(k+1)
         endif
         tem1      = dsig*ws_xkzq(islot,k)*rdz
         dsdz2     = tem1*rdz
         ws_au(islot,k)   = -dtodsd*dsdz2/ws_vlk2d(islot,k)
         ws_al(islot,k)   = -dtodsu*dsdz2/ws_vlk2d(islot,k)
         ws_ad(islot,k)   = ws_ad(islot,k)-ws_au(islot,k)
         ws_ad(islot,k+1) = 1.-ws_al(islot,k)
      enddo
!
! add bep/bep+bem forcing for water vapor if flag_bep=.true.
!
      do k = kts,kte
         ws_adv(islot,k) = ws_ad(islot,k) - ws_a_q2d(islot,k)*dt2
         ws_f1(islot,k)  = ws_f1(islot,k) + ws_b_q2d(islot,k)*dt2
      enddo

      do k = kts,kte
         ws_cu(islot,k) = ws_au(islot,k)
         ws_r1(islot,k) = ws_f1(islot,k)
      enddo
   call tridin_ysu_col_ws(size(ws_al,1),ws_al,ws_adv,ws_cu,ws_r1,ws_au,ws_f1,kts,kte,islot)

      do k = kte,kts,-1
         qtend = (ws_f1(islot,k)-qvx(k))*rdt
         qvtnp(k) = qtend
         if(has_dqsfc) dqsfc   = dqsfc+qtend*conq*ws_del(islot,k)
      enddo

   !--- cloud water:
   if(f_qc) then
         do k = kts,kte
            ws_f1(islot,k) = ws_qcxl(islot,k)
            ws_r1(islot,k) = ws_f1(islot,k)
         enddo
      call tridin_ysu_col_ws(size(ws_al,1),ws_al,ws_ad,ws_cu,ws_r1,ws_au,ws_f1,kts,kte,islot)

         do k = kte,kts,-1
            qtend = (ws_f1(islot,k)-ws_qcxl(islot,k))*rdt
            qctnp(k) = qtend
         enddo
   endif

   !--- cloud ice:
   if(f_qi) then
         do k = kts,kte
            ws_f1(islot,k) = ws_qixl(islot,k)
            ws_r1(islot,k) = ws_f1(islot,k)
         enddo
      call tridin_ysu_col_ws(size(ws_al,1),ws_al,ws_ad,ws_cu,ws_r1,ws_au,ws_f1,kts,kte,islot)

         do k = kte,kts,-1
            qtend = (ws_f1(islot,k)-ws_qixl(islot,k))*rdt
            qitnp(k) = qtend
         enddo
   endif

   !--- chemical species and/or passive tracers, meaning all variables that we want to
   !    be vertically-mixed, if nmix=0 (number of tracers) then the loop is skipped
   do n = 1, nmix
         do k = kts,kte
            ws_f1(islot,k) = qmix(k,n)
            ws_r1(islot,k) = ws_f1(islot,k)
         enddo
      call tridin_ysu_col_ws(size(ws_al,1),ws_al,ws_ad,ws_cu,ws_r1,ws_au,ws_f1,kts,kte,islot)

         do k = kte,kts,-1
            qtend = (ws_f1(islot,k)-qmix(k,n))*rdt
            qmixtnp(k,n) = qtend
         enddo
   enddo

!
!  compute tridiagonal matrix elements for momentum
!
     do k = kts,kte
       ws_au(islot,k) = 0.
       ws_al(islot,k) = 0.
       ws_ad(islot,k) = 0.
       ws_f1(islot,k) = 0.
       ws_f2(islot,k) = 0.
     enddo
!
! paj: ctopo=1 if topo_wind=0 (default)
!raquel---paj tke code (could be replaced with shin-hong tke in future
      do k= kts, kte-1
        ws_shear_ysu(islot,k)=ws_xkzm(islot,k)*((-hgamu/hpbl+(ux(k+1)-ux(k))/ws_dza(islot,k+1))*(ux(k+1)-ux(k))/ws_dza(islot,k+1) &
        + (-hgamv/hpbl+(vx(k+1)-vx(k))/ws_dza(islot,k+1))*(vx(k+1)-vx(k))/ws_dza(islot,k+1))
         ws_buoy_ysu(islot,k)=ws_xkzh(islot,k)*g*(1.0/ws_thx(islot,k))*(-hgamt/hpbl+(ws_thx(islot,k+1)-ws_thx(islot, &
         & k))/ws_dza(islot,k+1))

       zk = karman*ws_zq(islot,k+1)
 !over pbl
       if (k.ge.kpbl) then
        rlamdz = min(max(0.1*ws_dza(islot,k+1),rlam),300.)
        rlamdz = min(ws_dza(islot,k+1),rlamdz)
       else
 !in pbl
        rlamdz = 150.0
       endif
       ws_el_ysu(islot,k) = zk*rlamdz/(rlamdz+zk)
       ws_tke_ysu(islot,k)=16.6*ws_el_ysu(islot,k)*(ws_shear_ysu(islot,k)-ws_buoy_ysu(islot,k))
 !q2 when q3 positive
       if(ws_tke_ysu(islot,k).le.0) then
        ws_tke_ysu(islot,k)=0.0
       else
        ws_tke_ysu(islot,k)=(ws_tke_ysu(islot,k))**0.66
       endif
      enddo
 !Hybrid pblh of MYNN
 !tke is q2
!     CALL GET_PBLH(KTS,KTE,pblh_ysu,thvx(kts:kte),&
!     &    tke_ysu(kts:kte),zq(kts:kte+1),dzq(kts:kte),xland)
      do k = kts,kte
         ws_thvx_1d(islot,k) = ws_thvx(islot,k)
         ws_tke_1d(islot,k)  = ws_tke_ysu(islot,k)
         ws_zq_1d(islot,k)   = ws_zq(islot,k)
         ws_dzq_1d(islot,k)  = ws_dzq(islot,k)
      enddo
      ws_zq_1d(islot,kte+1) = ws_zq(islot,kte+1)
      call get_pblh_ws(size(ws_thvx_1d,1),kts,kte,pblh_ysu,ws_thvx_1d,ws_tke_1d,ws_zq_1d,ws_dzq_1d,xland,islot)

!--- end of paj tke
! compute vconv
!      Use Beljaars over land
        if (xland.lt.1.5) then
        fluxc = max(sflux,0.0)
        vconvc=1.
        VCONV = vconvc*(g/ws_thvx(islot,1)*pblh_ysu*fluxc)**.33
        else
! for water there is no topo effect so vconv not needed
        VCONV = 0.
        endif
        vconvfx = vconv
!raquel
!ctopo stability correction
      ws_fric(islot,1)=ust**2/wspd1*rhox*g/ws_del(islot,1)*dt2         &
        *(wspd1/wspd)**2
      if(has_ctopo) then
        vconvnew=0.9*vconvfx+1.5*(max((pblh_ysu-500)/1000.0,0.0))
        vconvlim = min(vconvnew,1.0)
        ws_ad(islot,1) = 1.+ws_fric(islot,1)*vconvlim+ctopo*ws_fric(islot,1)*(1-vconvlim)
        ws_ad(islot,1) = ws_ad(islot,1) - bepswitch*frc_urb1d* &
                     (ws_fric(islot,1)*vconvlim+ctopo*ws_fric(islot,1)*(1-vconvlim))
!       ad(1) = 1.+(1.-bepswitch*frc_urb1d)* &
!                    (fric(1)*vconvlim+ctopo*fric(1)*(1-vconvlim))
      else
        ws_ad(islot,1) = 1.+ws_fric(islot,1)
      endif
     ws_f1(islot,1) = ux(1)+uoxl*ust**2*rhox*g/ws_del(islot,1)*dt2/wspd1*(wspd1/wspd)**2
     ws_f2(islot,1) = vx(1)+voxl*ust**2*rhox*g/ws_del(islot,1)*dt2/wspd1*(wspd1/wspd)**2
!
   do k = kts,kte-1
       dtodsd = ws_sfk2d(islot,k)*dt2/ws_del(islot,k)
       dtodsu = ws_sfk2d(islot,k)*dt2/ws_del(islot,k+1)
       dsig   = p2d(k)-p2d(k+1)
       rdz    = 1./ws_dza(islot,k+1)
       tem1   = dsig*ws_xkzm(islot,k)*rdz
       if(pblflg.and.k.lt.kpbl)then
         dsdzu     = tem1*(-hgamu/hpbl-ufxpbl*ws_zfacent(islot,k)/ws_xkzm(islot,k))
         dsdzv     = tem1*(-hgamv/hpbl-vfxpbl*ws_zfacent(islot,k)/ws_xkzm(islot,k))
         ws_f1(islot,k)   = ws_f1(islot,k)+dtodsd*dsdzu
         ws_f1(islot,k+1) = ux(k+1)-dtodsu*dsdzu
         ws_f2(islot,k)   = ws_f2(islot,k)+dtodsd*dsdzv
         ws_f2(islot,k+1) = vx(k+1)-dtodsu*dsdzv
       elseif(pblflg.and.k.ge.kpbl.and.ws_entfac(islot,k).lt.4.6) then
         ws_xkzm(islot,k) = prpbl*ws_xkzh(islot,k)
         ws_xkzm(islot,k) = sqrt(ws_xkzm(islot,k)*ws_xkzml(islot,k))
         ws_xkzm(islot,k) = max(ws_xkzm(islot,k),ws_xkzom(islot,k))
         ws_xkzm(islot,k) = min(ws_xkzm(islot,k),xkzmax)
         ws_f1(islot,k+1) = ux(k+1)
         ws_f2(islot,k+1) = vx(k+1)
       else
         ws_f1(islot,k+1) = ux(k+1)
         ws_f2(islot,k+1) = vx(k+1)
       endif
       tem1   = dsig*ws_xkzm(islot,k)*rdz
       dsdz2     = tem1*rdz
       ws_au(islot,k)   = -dtodsd*dsdz2/ws_vlk2d(islot,k)
       ws_al(islot,k)   = -dtodsu*dsdz2/ws_vlk2d(islot,k)
       ws_ad(islot,k)   = ws_ad(islot,k)-ws_au(islot,k)
       ws_ad(islot,k+1) = 1.-ws_al(islot,k)
       exch_mx(k+1) = ws_xkzm(islot,k)
   enddo
!
! add bep/bep+bem forcing for momentum if flag_bep=.true.
!
   do k = kts,kte
       ws_ad1(islot,k) = ws_ad(islot,k)
   end do
   do k = kts,kte
       ws_ad(islot,k) = ws_ad(islot,k) - ws_a_u2d(islot,k)*dt2
       ws_ad1(islot,k) = ws_ad1(islot,k) - ws_a_v2d(islot,k)*dt2
       ws_f1(islot,k) = ws_f1(islot,k) + ws_b_u2d(islot,k)*dt2
       ws_f2(islot,k) = ws_f2(islot,k) + ws_b_v2d(islot,k)*dt2
   enddo
!
! copies here to avoid duplicate input args for tridin
!
   do k = kts,kte
       ws_cu(islot,k) = ws_au(islot,k)
       ws_r1(islot,k) = ws_f1(islot,k)
       ws_r2(islot,k) = ws_f2(islot,k)
   enddo
!
!     solve tridiagonal problem for momentum
!
   call tridi2n_col_ws(size(ws_al,1),ws_al,ws_ad,ws_ad1,ws_cu,ws_r1,ws_r2,ws_au, &
         & ws_f1,ws_f2,kts,kte,islot)
!
!     recover tendencies of momentum
!
   do k = kte,kts,-1
       utend = (ws_f1(islot,k)-ux(k))*rdt
       vtend = (ws_f2(islot,k)-vx(k))*rdt
       utnp(k) = utend
       vtnp(k) = vtend
       if(has_dusfc) dusfc = dusfc + utend*conwrc*ws_del(islot,k)
       if(has_dvsfc) dvsfc = dvsfc + vtend*conwrc*ws_del(islot,k)
   enddo
!
! paj: ctopo2=1 if topo_wind=0 (default)
!
     if(has_ctopo.and.has_ctopo2) then ! mchen for NMM
       u10 = ctopo2*u10+(1-ctopo2)*ux(1)
       v10 = ctopo2*v10+(1-ctopo2)*vx(1)
     endif !mchen
!
!---- end of vertical diffusion
!
     kpbl1d = kpbl
!
   end subroutine bl_ysu_col

!=================================================================================================================
! Column solvers specialized to the original nt=1 call sites.
! cl retains its shifted lower bound: caller al(k) is callee cl(k+1).
   subroutine tridi2n_col(cl,cm,cm1,cu,r1,r2,au,f1,f2,kts,kte)
!-------------------------------------------------------------------------------
   implicit none
!-------------------------------------------------------------------------------
!
   integer, intent(in )      ::     kts,kte
!
   real(kind=kind_phys), dimension( kts+1:kte+1 )                   , &
         intent(in   )  ::                                                 cl
!
   real(kind=kind_phys), dimension( kts:kte )                       , &
         intent(in   )  ::                                                 cm, &
                                                                          cm1, &
                                                                           r1
   real(kind=kind_phys), dimension( kts:kte )                    , &
         intent(in   )  ::                                                 r2
!
   real(kind=kind_phys), dimension( kts:kte )                       , &
         intent(inout)  ::                                                 au, &
                                                                           cu, &
                                                                           f1
   real(kind=kind_phys), dimension( kts:kte )                    , &
         intent(inout)  ::                                                 f2
!
   real(kind=kind_phys) :: fk
   integer :: k,n
   !$acc routine seq
!
!-------------------------------------------------------------------------------
!
   n = kte
!
     fk = 1./cm(1)
     au(1) = fk*cu(1)
     f1(1) = fk*r1(1)
!
       fk = 1./cm1(1)
       f2(1) = fk*r2(1)

   do k = kts+1,n-1
       fk = 1./(cm(k)-cl(k)*au(k-1))
       au(k) = fk*cu(k)
       f1(k) = fk*(r1(k)-cl(k)*f1(k-1))
   enddo
!
     do k = kts+1,n-1
         fk = 1./(cm1(k)-cl(k)*au(k-1))
         f2(k) = fk*(r2(k)-cl(k)*f2(k-1))
     enddo
!
     fk = 1./(cm(n)-cl(n)*au(n-1))
     f1(n) = fk*(r1(n)-cl(n)*f1(n-1))
!
       fk = 1./(cm1(n)-cl(n)*au(n-1))
       f2(n) = fk*(r2(n)-cl(n)*f2(n-1))
!
   do k = n-1,kts,-1
       f1(k) = f1(k)-au(k)*f1(k+1)
   enddo
!
     do k = n-1,kts,-1
         f2(k) = f2(k)-au(k)*f2(k+1)
     enddo
!
   end subroutine tridi2n_col

   subroutine tridin_ysu_col(cl,cm,cu,r2,au,f2,kts,kte,islot)
!-------------------------------------------------------------------------------
   implicit none
   integer, intent(in) :: islot
!-------------------------------------------------------------------------------
!
   integer, intent(in )      ::     kts,kte
!
   real(kind=kind_phys), dimension( kts+1:kte+1 )                   , &
         intent(in   )  ::                                                 cl
!
   real(kind=kind_phys), dimension( kts:kte )                       , &
         intent(in   )  ::                                                 au, &
                                                                           cm, &
                                                                           cu
   real(kind=kind_phys), dimension( kts:kte )                    , &
         intent(in   )  ::                                                 r2

   real(kind=kind_phys), dimension( kts:kte )                    , &
         intent(inout)  ::                                                 f2
!
   real(kind=kind_phys) :: fk
!POOLED (phase13 P1b)    real(kind=kind_phys), dimension( kts:kte ) ::                 aul
   integer :: k,n
   !$acc routine seq
!
!-------------------------------------------------------------------------------
!
   n = kte
!
     do k = kts,kte
       ws_aul(islot,k) = 0.
     enddo
!
       fk = 1./cm(1)
       ws_aul(islot,1) = fk*cu(1)
       f2(1) = fk*r2(1)
!
     do k = kts+1,n-1
         fk = 1./(cm(k)-cl(k)*ws_aul(islot,k-1))
         ws_aul(islot,k) = fk*cu(k)
         f2(k) = fk*(r2(k)-cl(k)*f2(k-1))
     enddo
!
       fk = 1./(cm(n)-cl(n)*ws_aul(islot,n-1))
       f2(n) = fk*(r2(n)-cl(n)*f2(n-1))
!
     do k = n-1,kts,-1
         f2(k) = f2(k)-ws_aul(islot,k)*f2(k+1)
     enddo
!
   end subroutine tridin_ysu_col

! Original row solvers retained unchanged for reference.

!=================================================================================================================
   subroutine tridi2n(cl,cm,cm1,cu,r1,r2,au,f1,f2,its,ite,kts,kte,nt)
!-------------------------------------------------------------------------------
   implicit none
!-------------------------------------------------------------------------------
!
   integer, intent(in )      ::     its,ite, kts,kte, nt
!
   real(kind=kind_phys), dimension( its:ite, kts+1:kte+1 )                   , &
         intent(in   )  ::                                                 cl
!
   real(kind=kind_phys), dimension( its:ite, kts:kte )                       , &
         intent(in   )  ::                                                 cm, &
                                                                          cm1, &
                                                                           r1
   real(kind=kind_phys), dimension( its:ite, kts:kte,nt )                    , &
         intent(in   )  ::                                                 r2
!
   real(kind=kind_phys), dimension( its:ite, kts:kte )                       , &
         intent(inout)  ::                                                 au, &
                                                                           cu, &
                                                                           f1
   real(kind=kind_phys), dimension( its:ite, kts:kte,nt )                    , &
         intent(inout)  ::                                                 f2
!
   real(kind=kind_phys) :: fk
   integer :: i,k,l,n,it
!
!-------------------------------------------------------------------------------
!
   l = ite
   n = kte
!
   do i = its,l
     fk = 1./cm(i,1)
     au(i,1) = fk*cu(i,1)
     f1(i,1) = fk*r1(i,1)
   enddo
!
   do it = 1,nt
     do i = its,l
       fk = 1./cm1(i,1)
       f2(i,1,it) = fk*r2(i,1,it)
     enddo
   enddo

   do k = kts+1,n-1
     do i = its,l
       fk = 1./(cm(i,k)-cl(i,k)*au(i,k-1))
       au(i,k) = fk*cu(i,k)
       f1(i,k) = fk*(r1(i,k)-cl(i,k)*f1(i,k-1))
     enddo
   enddo
!
   do it = 1,nt
     do k = kts+1,n-1
       do i = its,l
         fk = 1./(cm1(i,k)-cl(i,k)*au(i,k-1))
         f2(i,k,it) = fk*(r2(i,k,it)-cl(i,k)*f2(i,k-1,it))
       enddo
     enddo
   enddo
!
   do i = its,l
     fk = 1./(cm(i,n)-cl(i,n)*au(i,n-1))
     f1(i,n) = fk*(r1(i,n)-cl(i,n)*f1(i,n-1))
   enddo
!
   do it = 1,nt
     do i = its,l
       fk = 1./(cm1(i,n)-cl(i,n)*au(i,n-1))
       f2(i,n,it) = fk*(r2(i,n,it)-cl(i,n)*f2(i,n-1,it))
     enddo
   enddo
!
   do k = n-1,kts,-1
     do i = its,l
       f1(i,k) = f1(i,k)-au(i,k)*f1(i,k+1)
     enddo
   enddo
!
   do it = 1,nt
     do k = n-1,kts,-1
       do i = its,l
         f2(i,k,it) = f2(i,k,it)-au(i,k)*f2(i,k+1,it)
       enddo
     enddo
   enddo
!
   end subroutine tridi2n
!-------------------------------------------------------------------------------
!
!-------------------------------------------------------------------------------
   subroutine tridin_ysu(cl,cm,cu,r2,au,f2,its,ite,kts,kte,nt)
!-------------------------------------------------------------------------------
   implicit none
!-------------------------------------------------------------------------------
!
   integer, intent(in )      ::     its,ite, kts,kte, nt
!
   real(kind=kind_phys), dimension( its:ite, kts+1:kte+1 )                   , &
         intent(in   )  ::                                                 cl
!
   real(kind=kind_phys), dimension( its:ite, kts:kte )                       , &
         intent(in   )  ::                                                 au, &
                                                                           cm, &
                                                                           cu
   real(kind=kind_phys), dimension( its:ite, kts:kte,nt )                    , &
         intent(in   )  ::                                                 r2

   real(kind=kind_phys), dimension( its:ite, kts:kte,nt )                    , &
         intent(inout)  ::                                                 f2
!
   real(kind=kind_phys) :: fk
   real(kind=kind_phys), dimension( its:ite, kts:kte ) ::                 aul
   integer :: i,k,l,n,it
!
!-------------------------------------------------------------------------------
!
   l = ite
   n = kte
!
   do  i = its,ite
     do k = kts,kte
       aul(i,k) = 0.
     enddo
   enddo
!
   do it = 1,nt
     do i = its,l
       fk = 1./cm(i,1)
       aul(i,1) = fk*cu(i,1)
       f2(i,1,it) = fk*r2(i,1,it)
     enddo
   enddo
!
   do it = 1,nt
     do k = kts+1,n-1
       do i = its,l
         fk = 1./(cm(i,k)-cl(i,k)*aul(i,k-1))
         aul(i,k) = fk*cu(i,k)
         f2(i,k,it) = fk*(r2(i,k,it)-cl(i,k)*f2(i,k-1,it))
       enddo
     enddo
   enddo
!
   do it = 1,nt
     do i = its,l
       fk = 1./(cm(i,n)-cl(i,n)*aul(i,n-1))
       f2(i,n,it) = fk*(r2(i,n,it)-cl(i,n)*f2(i,n-1,it))
     enddo
   enddo
!
   do it = 1,nt
     do k = n-1,kts,-1
       do i = its,l
         f2(i,k,it) = f2(i,k,it)-aul(i,k)*f2(i,k+1,it)
       enddo
     enddo
   enddo
!
   end subroutine tridin_ysu

!=================================================================================================================
      subroutine get_pblh(kts,kte,zi,thetav1d,qke1d,zw1d,dz1d,landsea)
! Copied from MYNN PBL

      !---------------------------------------------------------------
      !             NOTES ON THE PBLH FORMULATION
      !
      !The 1.5-theta-increase method defines PBL heights as the level at
      !which the potential temperature first exceeds the minimum potential
      !temperature within the boundary layer by 1.5 K. When applied to
      !observed temperatures, this method has been shown to produce PBL-
      !height estimates that are unbiased relative to profiler-based
      !estimates (Nielsen-Gammon et al. 2008). However, their study did not
      !include LLJs. Banta and Pichugina (2008) show that a TKE-based
      !threshold is a good estimate of the PBL height in LLJs. Therefore,
      !a hybrid definition is implemented that uses both methods, weighting
      !the TKE-method more during stable conditions (PBLH < 400 m).
      !A variable tke threshold (TKEeps) is used since no hard-wired
      !value could be found to work best in all conditions.
      !---------------------------------------------------------------

      integer,intent(in) :: kts,kte
      real(kind=kind_phys), intent(out) :: zi
      real(kind=kind_phys), intent(in) :: landsea
      real(kind=kind_phys), dimension(kts:kte), intent(in) :: thetav1d, qke1d, dz1d
      real(kind=kind_phys), dimension(kts:kte+1), intent(in) :: zw1d
      !local vars
      real(kind=kind_phys) ::  pblh_tke,qtke,qtkem1,wt,maxqke,tkeeps,minthv
      real(kind=kind_phys) :: delt_thv   !delta theta-v; dependent on land/sea point
      real(kind=kind_phys), parameter :: sbl_lim  = 200. !theta-v pbl lower limit of trust (m).
      real(kind=kind_phys), parameter :: sbl_damp = 400. !damping range for averaging with tke-based pblh (m).
      integer :: i,j,k,kthv,ktke
      !$acc routine seq

      !find max tke and min thetav in the lowest 500 m
      k = kts+1
      kthv = 1
      ktke = 1
      maxqke = 0.
      minthv = 9.e9

      do while (zw1d(k) .le. 500.)
        qtke  =max(qke1d(k),0.)   ! maximum qke
         if (maxqke < qtke) then
            maxqke = qtke
            ktke = k
         endif
         if (minthv > thetav1d(k)) then
             minthv = thetav1d(k)
             kthv = k
         endif
         if (k .ge. kte) exit ! upper bound for the lowest-500-m search
         k = k+1
      enddo
      !tkeeps = maxtke/20. = maxqke/40.
      tkeeps = maxqke/40.
      tkeeps = max(tkeeps,0.025)
      tkeeps = min(tkeeps,0.25)

      !find thetav-based pblh (best for daytime).
      zi=0.
      k = kthv+1
      if((landsea-1.5).ge.0)then
      ! water
          delt_thv = 0.75
      else
      ! land
          delt_thv = 1.5
      endif

      zi=0.
      k = kthv+1
      do while (zi .eq. 0.)
         if (thetav1d(k) .ge. (minthv + delt_thv))then
            zi = zw1d(k) - dz1d(k-1)* &
              & min((thetav1d(k)-(minthv + delt_thv))/max(thetav1d(k)-thetav1d(k-1),1e-6),1.0)
        endif
        k = k+1
         if (k .eq. kte-1) zi = zw1d(kts+1) !exit safeguard
      enddo

      !print*,"in get_pblh:",thsfc,zi
      !for stable boundary layers, use tke method to complement the
      !thetav-based definition (when the theta-v based pblh is below ~0.5 km).
      !the tanh weighting function will make the tke-based definition negligible
      !when the theta-v-based definition is above ~1 km.
      !find tke-based pblh (best for nocturnal/stable conditions).

      pblh_tke=0.
      k = ktke+1
     do while (pblh_tke .eq. 0.)
        !qke can be negative (if ckmod == 0)... make tke non-negative.
         qtke  =max(qke1d(k)/2.,0.)      ! maximum tke
         qtkem1=max(qke1d(k-1)/2.,0.)
         if (qtke .le. tkeeps) then
               pblh_tke = zw1d(k) - dz1d(k-1)* &
               & min((tkeeps-qtke)/max(qtkem1-qtke, 1e-6), 1.0)
             !in case of near zero tke, set pblh = lowest level.
             pblh_tke = max(pblh_tke,zw1d(kts+1))
             !print *,"pblh_tke:",i,j,pblh_tke, qke1d(k)/2., zw1d(kts+1)
         endif
         k = k+1
         if (k .eq. kte-1) pblh_tke = zw1d(kts+1) !exit safeguard
      enddo

    !blend the two pblh types here:

      wt=.5*tanh((zi - sbl_lim)/sbl_damp) + .5
      zi=pblh_tke*(1.-wt) + zi*wt

   end subroutine get_pblh

! Slot-first pool twin of tridi2n_col; must be kept in sync with it.
   subroutine tridi2n_col_ws(ns,cl,cm,cm1,cu,r1,r2,au,f1,f2,kts,kte,islot)
!-------------------------------------------------------------------------------
   implicit none
   integer, intent(in) :: ns
!-------------------------------------------------------------------------------
!
   integer, intent(in )      ::     kts,kte,islot
!
   real(kind=kind_phys), dimension( ns, kts+1:kte+1 )                   , &
         intent(in   )  ::                                                 cl
!
   real(kind=kind_phys), dimension( ns, kts:kte )                       , &
         intent(in   )  ::                                                 cm, &
                                                                          cm1, &
                                                                           r1
   real(kind=kind_phys), dimension( ns, kts:kte )                    , &
         intent(in   )  ::                                                 r2
!
   real(kind=kind_phys), dimension( ns, kts:kte )                       , &
         intent(inout)  ::                                                 au, &
                                                                           cu, &
                                                                           f1
   real(kind=kind_phys), dimension( ns, kts:kte )                    , &
         intent(inout)  ::                                                 f2
!
   real(kind=kind_phys) :: fk
   integer :: k,n
   !$acc routine seq
!
!-------------------------------------------------------------------------------
!
   n = kte
!
     fk = 1./cm(islot,1)
     au(islot,1) = fk*cu(islot,1)
     f1(islot,1) = fk*r1(islot,1)
!
       fk = 1./cm1(islot,1)
       f2(islot,1) = fk*r2(islot,1)

   do k = kts+1,n-1
       fk = 1./(cm(islot,k)-cl(islot,k)*au(islot,k-1))
       au(islot,k) = fk*cu(islot,k)
       f1(islot,k) = fk*(r1(islot,k)-cl(islot,k)*f1(islot,k-1))
   enddo
!
     do k = kts+1,n-1
         fk = 1./(cm1(islot,k)-cl(islot,k)*au(islot,k-1))
         f2(islot,k) = fk*(r2(islot,k)-cl(islot,k)*f2(islot,k-1))
     enddo
!
     fk = 1./(cm(islot,n)-cl(islot,n)*au(islot,n-1))
     f1(islot,n) = fk*(r1(islot,n)-cl(islot,n)*f1(islot,n-1))
!
       fk = 1./(cm1(islot,n)-cl(islot,n)*au(islot,n-1))
       f2(islot,n) = fk*(r2(islot,n)-cl(islot,n)*f2(islot,n-1))
!
   do k = n-1,kts,-1
       f1(islot,k) = f1(islot,k)-au(islot,k)*f1(islot,k+1)
   enddo
!
     do k = n-1,kts,-1
         f2(islot,k) = f2(islot,k)-au(islot,k)*f2(islot,k+1)
     enddo
!
   end subroutine tridi2n_col_ws

! Slot-first pool twin of tridin_ysu_col; must be kept in sync with it.
   subroutine tridin_ysu_col_ws(ns,cl,cm,cu,r2,au,f2,kts,kte,islot)
!-------------------------------------------------------------------------------
   implicit none
   integer, intent(in) :: ns
   integer, intent(in) :: islot
!-------------------------------------------------------------------------------
!
   integer, intent(in )      ::     kts,kte
!
   real(kind=kind_phys), dimension( ns, kts+1:kte+1 )                   , &
         intent(in   )  ::                                                 cl
!
   real(kind=kind_phys), dimension( ns, kts:kte )                       , &
         intent(in   )  ::                                                 au, &
                                                                           cm, &
                                                                           cu
   real(kind=kind_phys), dimension( ns, kts:kte )                    , &
         intent(in   )  ::                                                 r2

   real(kind=kind_phys), dimension( ns, kts:kte )                    , &
         intent(inout)  ::                                                 f2
!
   real(kind=kind_phys) :: fk
!POOLED (phase13 P1b)    real(kind=kind_phys), dimension( kts:kte ) ::                 aul
   integer :: k,n
   !$acc routine seq
!
!-------------------------------------------------------------------------------
!
   n = kte
!
     do k = kts,kte
       ws_aul(islot,k) = 0.
     enddo
!
       fk = 1./cm(islot,1)
       ws_aul(islot,1) = fk*cu(islot,1)
       f2(islot,1) = fk*r2(islot,1)
!
     do k = kts+1,n-1
         fk = 1./(cm(islot,k)-cl(islot,k)*ws_aul(islot,k-1))
         ws_aul(islot,k) = fk*cu(islot,k)
         f2(islot,k) = fk*(r2(islot,k)-cl(islot,k)*f2(islot,k-1))
     enddo
!
       fk = 1./(cm(islot,n)-cl(islot,n)*ws_aul(islot,n-1))
       f2(islot,n) = fk*(r2(islot,n)-cl(islot,n)*f2(islot,n-1))
!
     do k = n-1,kts,-1
         f2(islot,k) = f2(islot,k)-ws_aul(islot,k)*f2(islot,k+1)
     enddo
!
   end subroutine tridin_ysu_col_ws

! Slot-first pool twin of get_pblh; must be kept in sync with it.
      subroutine get_pblh_ws(ns,kts,kte,zi,thetav1d,qke1d,zw1d,dz1d,landsea,islot)
! Copied from MYNN PBL

      !---------------------------------------------------------------
      !             NOTES ON THE PBLH FORMULATION
      !
      !The 1.5-theta-increase method defines PBL heights as the level at
      !which the potential temperature first exceeds the minimum potential
      !temperature within the boundary layer by 1.5 K. When applied to
      !observed temperatures, this method has been shown to produce PBL-
      !height estimates that are unbiased relative to profiler-based
      !estimates (Nielsen-Gammon et al. 2008). However, their study did not
      !include LLJs. Banta and Pichugina (2008) show that a TKE-based
      !threshold is a good estimate of the PBL height in LLJs. Therefore,
      !a hybrid definition is implemented that uses both methods, weighting
      !the TKE-method more during stable conditions (PBLH < 400 m).
      !A variable tke threshold (TKEeps) is used since no hard-wired
      !value could be found to work best in all conditions.
      !---------------------------------------------------------------

      integer, intent(in) :: ns
      integer,intent(in) :: kts,kte,islot
      real(kind=kind_phys), intent(out) :: zi
      real(kind=kind_phys), intent(in) :: landsea
      real(kind=kind_phys), dimension(ns,kts:kte), intent(in) :: thetav1d, qke1d, dz1d
      real(kind=kind_phys), dimension(ns,kts:kte+1), intent(in) :: zw1d
      !local vars
      real(kind=kind_phys) ::  pblh_tke,qtke,qtkem1,wt,maxqke,tkeeps,minthv
      real(kind=kind_phys) :: delt_thv   !delta theta-v; dependent on land/sea point
      real(kind=kind_phys), parameter :: sbl_lim  = 200. !theta-v pbl lower limit of trust (m).
      real(kind=kind_phys), parameter :: sbl_damp = 400. !damping range for averaging with tke-based pblh (m).
      integer :: i,j,k,kthv,ktke
      !$acc routine seq

      !find max tke and min thetav in the lowest 500 m
      k = kts+1
      kthv = 1
      ktke = 1
      maxqke = 0.
      minthv = 9.e9

      do while (zw1d(islot,k) .le. 500.)
        qtke  =max(qke1d(islot,k),0.)   ! maximum qke
         if (maxqke < qtke) then
            maxqke = qtke
            ktke = k
         endif
         if (minthv > thetav1d(islot,k)) then
             minthv = thetav1d(islot,k)
             kthv = k
         endif
         if (k .ge. kte) exit ! upper bound for the lowest-500-m search
         k = k+1
      enddo
      !tkeeps = maxtke/20. = maxqke/40.
      tkeeps = maxqke/40.
      tkeeps = max(tkeeps,0.025)
      tkeeps = min(tkeeps,0.25)

      !find thetav-based pblh (best for daytime).
      zi=0.
      k = kthv+1
      if((landsea-1.5).ge.0)then
      ! water
          delt_thv = 0.75
      else
      ! land
          delt_thv = 1.5
      endif

      zi=0.
      k = kthv+1
      do while (zi .eq. 0.)
         if (thetav1d(islot,k) .ge. (minthv + delt_thv))then
            zi = zw1d(islot,k) - dz1d(islot,k-1)* &
              & min((thetav1d(islot,k)-(minthv + delt_thv))/max(thetav1d(islot,k)-thetav1d(islot,k-1),1e-6),1.0)
        endif
        k = k+1
         if (k .eq. kte-1) zi = zw1d(islot,kts+1) !exit safeguard
      enddo

      !print*,"in get_pblh:",thsfc,zi
      !for stable boundary layers, use tke method to complement the
      !thetav-based definition (when the theta-v based pblh is below ~0.5 km).
      !the tanh weighting function will make the tke-based definition negligible
      !when the theta-v-based definition is above ~1 km.
      !find tke-based pblh (best for nocturnal/stable conditions).

      pblh_tke=0.
      k = ktke+1
     do while (pblh_tke .eq. 0.)
        !qke can be negative (if ckmod == 0)... make tke non-negative.
         qtke  =max(qke1d(islot,k)/2.,0.)      ! maximum tke
         qtkem1=max(qke1d(islot,k-1)/2.,0.)
         if (qtke .le. tkeeps) then
               pblh_tke = zw1d(islot,k) - dz1d(islot,k-1)* &
               & min((tkeeps-qtke)/max(qtkem1-qtke, 1e-6), 1.0)
             !in case of near zero tke, set pblh = lowest level.
             pblh_tke = max(pblh_tke,zw1d(islot,kts+1))
             !print *,"pblh_tke:",i,j,pblh_tke, qke1d(k)/2., zw1d(kts+1)
         endif
         k = k+1
         if (k .eq. kte-1) pblh_tke = zw1d(islot,kts+1) !exit safeguard
      enddo

    !blend the two pblh types here:

      wt=.5*tanh((zi - sbl_lim)/sbl_damp) + .5
      zi=pblh_tke*(1.-wt) + zi*wt

   end subroutine get_pblh_ws

!=================================================================================================================
! Y-track (phase 18): the GPU path of bl_ysu_col spread over (column x level) and
! (column x tridiagonal system).  Seven kernels on queue 1 and one wait:
!   Y-A (col x lev)  level-local inputs: qcxl,qixl,thx,thlix,thvx,rhox2,del,zq,za,dzq,dza
!   Y-B (col)        pbl height, entrainment and surface scalars (bl_ysu_col 655-1117)
!   Y-C (col x lev)  entfac and diffusivities, the heat/vapour/momentum matrix rows, TKE
!   Y-D (col)        hybrid pblh (get_pblh_ws), vconv, momentum surface row, u10/v10
!   Y-E (col x lev)  row assembly: f(k)+dtodsd*dsdz, ad = 1-al(k-1)-au(k), bep terms, rhs
!   Y-F (col x sys)  the six tridiagonal solves (heat, qv, qc, qi, u, v), each unchanged
!   Y-G (col x lev)  tendencies and output scatter
! Every assignment is copied from bl_ysu_col (see gen_staged.py in the Y-track folder).  A
! statement of an original k loop runs in the thread owning that k; a matrix loop that wrote
! row k+1 at iteration k keeps doing so, and its f(k)+dtodsd*dsdz term (the only term that
! reads another iteration's store) is applied in Y-E from the stored dtodsd and dsdz.
! GPU path only: flag_bep=.false. (bepswitch=0, a_*=b_*=0, sfk=vlk=1, all kept as the runtime
! values bep_zero/bep_one, never literals), nmix=0, has_uox=has_vox, kts=kms=1, kme=kte+1.
! Caller: ysu_ws_alloc_staged(kte, kme, ncol) first.  Pool slots as in bl_ysu_col.
   subroutine bl_ysu_gpu_staged(u3d,v3d,t3d,qv3d,qc3d,qi3d,p3d,p3di,pi3d,dz8w,rthraten,       &
                  rublten,rvblten,rthblten,rqvblten,rqcblten,rqiblten,exch_h,exch_m,         &
                  psfc_2d,znt_2d,ust_2d,hpbl_2d,psim_2d,psih_2d,xland_2d,hfx_2d,qfx_2d,       &
                  wspd_2d,br_2d,kpbl_2d,wstar_2d,delta_2d,u10_2d,v10_2d,uoce_2d,voce_2d,      &
                  ctopo_2d,ctopo2_2d,has_ctopo,has_ctopo2,f_qc,f_qi,                          &
                  cp,g,rovcp,rd,rovg,xlv,rv,ep1,ep2,karman,dt,ysu_topdown_pblmix,            &
                  bep_zero,bep_one,ims,ime,jms,jme,kme,its,ite,jts,jte,kte)
!-------------------------------------------------------------------------------
   implicit none
!-------------------------------------------------------------------------------
   real(kind=kind_phys),parameter    ::  xkzminm = 0.1,xkzminh = 0.01
   real(kind=kind_phys),parameter    ::  xkzmin = 0.01,xkzmax = 1000.,rimin = -100.
   real(kind=kind_phys),parameter    ::  rlam = 30.,prmin = 0.25,prmax = 4.
   real(kind=kind_phys),parameter    ::  brcr_ub = 0.0,brcr_sb = 0.25,cori = 1.e-4
   real(kind=kind_phys),parameter    ::  afac = 6.8,bfac = 6.8,pfac = 2.0,pfac_q = 2.0
   real(kind=kind_phys),parameter    ::  phifac = 8.,sfcfrac = 0.1
   real(kind=kind_phys),parameter    ::  d1 = 0.02, d2 = 0.05, d3 = 0.001
   real(kind=kind_phys),parameter    ::  h1 = 0.33333335, h2 = 0.6666667
   real(kind=kind_phys),parameter    ::  zfmin = 1.e-8,aphi5 = 5.,aphi16 = 16.
   real(kind=kind_phys),parameter    ::  tmin=1.e-2
   real(kind=kind_phys),parameter    ::  gamcrt = 3.,gamcrq = 2.e-3
   real(kind=kind_phys),parameter    ::  xka = 2.4e-5
   integer,parameter ::  imvdif = 1
   real(kind=kind_phys),parameter    ::  rcl = 1.0
   integer,parameter ::  kts=1, kms=1
!
   integer, intent(in) :: ims,ime,jms,jme,kme,its,ite,jts,jte,kte
   real(kind=kind_phys), dimension(ims:ime,kms:kme,jms:jme), intent(in) ::                   &
      u3d,v3d,t3d,qv3d,qc3d,qi3d,p3d,p3di,pi3d,dz8w,rthraten
   real(kind=kind_phys), dimension(ims:ime,kms:kme,jms:jme), intent(inout) ::                &
      rublten,rvblten,rthblten,rqvblten,rqcblten,rqiblten,exch_h,exch_m
   real(kind=kind_phys), dimension(ims:ime,jms:jme), intent(in) ::                           &
      psfc_2d,znt_2d,ust_2d,psim_2d,psih_2d,xland_2d,hfx_2d,qfx_2d,wspd_2d,br_2d,             &
      uoce_2d,voce_2d
   real(kind=kind_phys), dimension(ims:ime,jms:jme), intent(inout) ::                        &
      hpbl_2d,wstar_2d,delta_2d,u10_2d,v10_2d
   integer, dimension(ims:ime,jms:jme), intent(inout) :: kpbl_2d
   real(kind=kind_phys), dimension(ims:ime,jms:jme), optional, intent(in) :: ctopo_2d,ctopo2_2d
   logical, intent(in) :: has_ctopo,has_ctopo2,f_qc,f_qi,ysu_topdown_pblmix
   real(kind=kind_phys), intent(in) :: cp,g,rovcp,rd,rovg,xlv,rv,ep1,ep2,karman,dt
   real(kind=kind_phys), intent(in) :: bep_zero,bep_one
!
! local vars (names and types of bl_ysu_col)
   integer :: i,j,k,kk,ns,ni,islot,isys
   integer :: klpbl,kpbl,kpblold
   logical :: pblflg,sfcflg,stable,cloudflg,definebrup
   real(kind=kind_phys) :: psfcpa,znt,ust,psim,psih,xland,hfx,qfx,wspd,br,u10,v10,uox,vox
   real(kind=kind_phys) :: hpbl,wstar,delta,ctopo,ctopo2
   real(kind=kind_phys) :: zq_km1,zq_k,zq_kp1
   real(kind=kind_phys) :: hol,rhox,govrth,zl1,thermal,wscale,hgamt,hgamq,brdn,brup,         &
                           phim,phih,prpbl,wspd1,thermalli,uoxl,voxl,brcr,sflux,zol1,brcr_sbro
   real(kind=kind_phys) :: dt2,rdt,spdk2,fm,fh,hol1,gamfac,vpert,prnum,prnum0
   real(kind=kind_phys) :: ss,ri,qmean,tmean,alph,chi,zk,rl2,dk,sri
   real(kind=kind_phys) :: brint,dtodsd,dtodsu,rdz,dsdzt,dsdzq,dsdz2,rlamdz
   real(kind=kind_phys) :: utend,vtend,ttend,qtend
   real(kind=kind_phys) :: dtstep,govrthv
   real(kind=kind_phys) :: cont, conq, conw, conwrc
   ! Phase 19: 5*ust3 must be rounded before the add, exactly as in bl_ysu_col (where the compiler
   ! computes it once with FMUL and reuses it). Here it fused one copy into an FFMA, which gave
   ! wm3/wm2/delta 1-3 ULP differences (oracle YSUORC 7624254; SASS of both kernels). The product
   ! comes from ysu_mul_rounded (module_ysu_gpu_workspace.F, a separate file, so it is not inlined
   ! and cannot be contracted into the add).
   real(kind=kind_phys) :: ust3x5
   real(kind=kind_phys) :: ust3,wstar3,wstar3_2,hgamu,hgamv,wm2,we,bfxpbl,hfxpbl,qfxpbl,      &
                           ufxpbl,vfxpbl,dthvx
   real(kind=kind_phys) :: prnumfac,bfx0,hfx0,qfx0,delb,dux,dvx,                              &
               dsdzu,dsdzv,wm3,dthx,dqx,wspd10,ross,tem1,dsig,tvcon,conpr,                    &
               prfac,prfac2,phim8z,radsum,tmp1,templ,rvls,temps,ent_eff,                      &
               rcldb,bruptmp,radflux,vconvlim,vconvnew,fluxc,vconvc,vconv
   real(kind=kind_phys) :: pblh_ysu,vconvfx,bepswitch,frc_urb1d
!
!-------------------------------------------------------------------------------
!
   ns = size(ws_thx,1)
   ni = ite-its+1
!
!==== Y-A: level-local inputs (bl_ysu_col 665-693, 756-774) =====================================
   !$acc parallel loop gang vector collapse(3) async(1) &
   !$acc& private(islot,kk,tvcon,zq_k,zq_km1,zq_kp1)
   do j = jts,jte
   do k = kts,kte
   do i = its,ite
      islot = (j-jts)*ni + (i-its) + 1
      if(f_qc) then
           ws_qcxl(islot,k)  = qc3d(i,k,j)
      else
           ws_qcxl(islot,k) = 0.
      endif
      if(f_qi) then
           ws_qixl(islot,k)  = qi3d(i,k,j)
      else
           ws_qixl(islot,k) = 0.
      endif
       ws_thx(islot,k) = t3d(i,k,j)/pi3d(i,k,j)
       ws_thlix(islot,k) = (t3d(i,k,j)-xlv*ws_qcxl(islot,k)/cp-2.834E6*ws_qixl(islot,k)/cp)/pi3d(i,k,j)
       tvcon = (1.+ep1*qv3d(i,k,j))
       ws_thvx(islot,k) = ws_thx(islot,k)*tvcon
!     zq by the original recurrence zq(1) = 0., zq(k+1) = dz8w2d(k)+zq(k), in the same order
       zq_km1 = 0.
       zq_k = 0.
       do kk = kts,k-1
          zq_km1 = zq_k
          zq_k = dz8w(i,kk,j)+zq_k
       enddo
       zq_kp1 = dz8w(i,k,j)+zq_k
       if(k.eq.kts) ws_zq(islot,1) = 0.
       ws_zq(islot,k+1) = zq_kp1
       tvcon = (1.+ep1*qv3d(i,k,j))
       ws_rhox2(islot,k) = p3d(i,k,j)/(rd*t3d(i,k,j)*tvcon)
       ws_za(islot,k) = 0.5*(zq_k+zq_kp1)
       ws_dzq(islot,k) = zq_kp1-zq_k
       ws_del(islot,k) = p3di(i,k,j)-p3di(i,k+1,j)
!     dza(k) = za(k)-za(k-1); za(k-1) = 0.5*(zq(k-1)+zq(k)) is an exact halving of the same sum
       if(k.eq.kts) then
         ws_dza(islot,1) = ws_za(islot,1)
       else
         ws_dza(islot,k) = ws_za(islot,k)-0.5*(zq_km1+zq_k)
       endif
   enddo
   enddo
   enddo
!
!==== Y-B: column scalars (bl_ysu_col 655-661, 695-705, 787, 794-806, 826-1117) ================
   !$acc parallel loop gang vector collapse(2) async(1) &
   !$acc& private(bfx0,bfxpbl,br,brcr,brcr_sbro,brdn,brint,brup,bruptmp,cloudflg, &
   !$acc&         conpr,conq,cont,conw,conwrc,definebrup,delb,delta,dqx,dt2, &
   !$acc&         dthvx,dthx,dtstep,dux,dvx,ent_eff,fh,fm,gamfac,govrth, &
   !$acc&         hfx,hfx0,hfxpbl,hgamq,hgamt,hgamu,hgamv,hol1,hpbl,islot, &
   !$acc&         k,kk,klpbl,kpbl,kpblold,pblflg,phih,phim,prpbl,psfcpa, &
   !$acc&         psih,psim,qfx,qfx0,qfxpbl,radflux,radsum,rcldb,rdt,rhox, &
   !$acc&         ross,rvls,sfcflg,sflux,spdk2,stable,templ,temps,thermal,thermalli, &
   !$acc&         tmp1,tvcon,u10,ufxpbl,uox,uoxl,ust,ust3,ust3x5,v10,vfxpbl, &
   !$acc&         vox,voxl,vpert,we,wm2,wm3,wscale,wspd,wspd1,wspd10, &
   !$acc&         wstar,wstar3,wstar3_2,xland,zl1,znt,zol1)
   do j = jts,jte
   do i = its,ite
      islot = (j-jts)*ni + (i-its) + 1
         psfcpa = psfc_2d(i,j)
         znt    = znt_2d(i,j)
         ust    = ust_2d(i,j)
         psim   = psim_2d(i,j)
         psih   = psih_2d(i,j)
         xland  = xland_2d(i,j)
         hfx    = hfx_2d(i,j)
         qfx    = qfx_2d(i,j)
         wspd   = wspd_2d(i,j)
         br     = br_2d(i,j)
         u10    = u10_2d(i,j)
         v10    = v10_2d(i,j)
         uox    = uoce_2d(i,j)
         vox    = voce_2d(i,j)
   klpbl = kte
!
   cont=cp/g
   conq=xlv/g
   conw=1./g
   conwrc = conw*sqrt(rcl)
   conpr = bfac*karman*sfcfrac
         uoxl = uox
         voxl = vox
     tvcon = (1.+ep1*qv3d(i,1,j))
     rhox = psfcpa/(rd*t3d(i,1,j)*tvcon)
     govrth = g/ws_thx(islot,1)
     wspd1 = sqrt( (u3d(i,1,j)-uoxl)*(u3d(i,1,j)-uoxl) + (v3d(i,1,j)-voxl)*(v3d(i,1,j)-voxl) )+1.e-9
   dtstep = dt
   dt2 = 2.*dtstep
   rdt = 1./dt2
!
     bfxpbl = 0.0
     hfxpbl = 0.0
     qfxpbl = 0.0
     ufxpbl = 0.0
     vfxpbl = 0.0
     hgamu  = 0.0
     hgamv  = 0.0
     delta  = 0.0
     wstar3_2 =  0.0
     hgamt  = 0.
     hgamq  = 0.
     wscale = 0.
     we     = 0.
     kpbl   = 1
     hpbl   = ws_zq(islot,1)
     zl1    = ws_za(islot,1)
     thermal= ws_thvx(islot,1)
     thermalli = ws_thlix(islot,1)
     pblflg = .true.
     sfcflg = .true.
     sflux = hfx/rhox/cp + qfx/rhox*ep1*ws_thx(islot,1)
     if(br.gt.0.0) sfcflg = .false.
!
!     compute the first guess of pbl height
!
     stable = .false.
     brup = br
     brcr = brcr_ub
!
   do k = 2,klpbl
       if(.not.stable)then
         brdn = brup
         spdk2   = max(u3d(i,k,j)**2+v3d(i,k,j)**2,1.)
         brup = (ws_thvx(islot,k)-thermal)*(g*ws_za(islot,k)/ws_thvx(islot,1))/spdk2
         kpbl = k
         stable = brup.gt.brcr
       endif
   enddo
!
     k = kpbl
     if(brdn.ge.brcr)then
       brint = 0.
     elseif(brup.le.brcr)then
       brint = 1.
     else
       brint = (brcr-brdn)/(brup-brdn)
     endif
     hpbl = ws_za(islot,k-1)+brint*(ws_za(islot,k)-ws_za(islot,k-1))
     if(hpbl.lt.ws_zq(islot,2)) kpbl = 1
     if(kpbl.le.1) pblflg = .false.
!
     fm = psim
     fh = psih
     zol1 = max(br*fm*fm/fh,rimin)
     if(sfcflg)then
       zol1 = min(zol1,-zfmin)
     else
       zol1 = max(zol1,zfmin)
     endif
     hol1 = zol1*hpbl/zl1*sfcfrac
     if(sfcflg)then
       phim = (1.-aphi16*hol1)**(-1./4.)
       phih = (1.-aphi16*hol1)**(-1./2.)
       bfx0 = max(sflux,0.)
       hfx0 = max(hfx/rhox/cp,0.)
       qfx0 = max(ep1*ws_thx(islot,1)*qfx/rhox,0.)
       wstar3 = (govrth*bfx0*hpbl)
       wstar = (wstar3)**h1
     else
       phim = (1.+aphi5*hol1)
       phih = phim
       wstar  = 0.
       wstar3 = 0.
     endif
     ust3   = ust**3.
     wscale = (ust3+phifac*karman*wstar3*0.5)**h1
     wscale = min(wscale,ust*aphi16)
     wscale = max(wscale,ust/aphi5)
!
!     compute the surface variables for pbl height estimation
!     under unstable conditions
!
     if(sfcflg.and.sflux.gt.0.0)then
       gamfac   = bfac/rhox/wscale
       hgamt = min(gamfac*hfx/cp,gamcrt)
       hgamq = min(gamfac*qfx,gamcrq)
       vpert = (hgamt+ep1*ws_thx(islot,1)*hgamq)/bfac*afac
       thermal = thermal+max(vpert,0.)*min(ws_za(islot,1)/(sfcfrac*hpbl),1.0)
       thermalli= thermalli+max(vpert,0.)*min(ws_za(islot,1)/(sfcfrac*hpbl),1.0)
       hgamt = max(hgamt,0.0)
       hgamq = max(hgamq,0.0)
       brint    = -15.9*ust*ust/wspd*wstar3/(wscale**4.)
       hgamu = brint*u3d(i,1,j)
       hgamv = brint*v3d(i,1,j)
     else
       pblflg = .false.
     endif
!
!     enhance the pbl height by considering the thermal
!
     if(pblflg)then
       kpbl = 1
       hpbl = ws_zq(islot,1)
     endif
!
     if(pblflg)then
       stable = .false.
       brup = br
       brcr = brcr_ub
     endif
!
   do k = 2,klpbl
       if(.not.stable.and.pblflg)then
         brdn = brup
         spdk2   = max(u3d(i,k,j)**2+v3d(i,k,j)**2,1.)
         brup = (ws_thvx(islot,k)-thermal)*(g*ws_za(islot,k)/ws_thvx(islot,1))/spdk2
         kpbl = k
         stable = brup.gt.brcr
       endif
   enddo
!
!     enhance pbl by theta-li
!
   if (ysu_topdown_pblmix)then
        kpblold = kpbl
        definebrup=.false.
        do k = kpblold, kte-1
           spdk2   = max(u3d(i,k,j)**2+v3d(i,k,j)**2,1.)
           bruptmp = (ws_thlix(islot,k)-thermalli)*(g*ws_za(islot,k)/ws_thlix(islot,1))/spdk2
           stable = bruptmp.ge.brcr
           if (definebrup) then
           kpbl = k
           brup = bruptmp
           definebrup=.false.
           endif
           if (.not.stable) then !overwrite brup brdn values
           brdn=bruptmp
           definebrup=.true.
           pblflg=.true.
           endif
        enddo
   endif

     if(pblflg) then
       k = kpbl
       if(brdn.ge.brcr)then
         brint = 0.
       elseif(brup.le.brcr)then
         brint = 1.
       else
         brint = (brcr-brdn)/(brup-brdn)
       endif
       hpbl = ws_za(islot,k-1)+brint*(ws_za(islot,k)-ws_za(islot,k-1))
       if(hpbl.lt.ws_zq(islot,2)) kpbl = 1
       if(kpbl.le.1) pblflg = .false.
     endif
!
!     stable boundary layer
!
     if((.not.sfcflg).and.hpbl.lt.ws_zq(islot,2)) then
       brup = br
       stable = .false.
     else
       stable = .true.
     endif
!
     if((.not.stable).and.((xland-1.5).ge.0))then
       wspd10 = u10*u10 + v10*v10
       wspd10 = sqrt(wspd10)
       ross = wspd10 / (cori*znt)
       brcr_sbro = min(0.16*(1.e-7*ross)**(-0.18),.3)
     endif
!
     if(.not.stable)then
       if((xland-1.5).ge.0)then
         brcr = brcr_sbro
       else
         brcr = brcr_sb
       endif
     endif
!
   do k = 2,klpbl
       if(.not.stable)then
         brdn = brup
         spdk2   = max(u3d(i,k,j)**2+v3d(i,k,j)**2,1.)
         brup = (ws_thvx(islot,k)-thermal)*(g*ws_za(islot,k)/ws_thvx(islot,1))/spdk2
         kpbl = k
         stable = brup.gt.brcr
       endif
   enddo
!
     if((.not.sfcflg).and.hpbl.lt.ws_zq(islot,2)) then
       k = kpbl
       if(brdn.ge.brcr)then
         brint = 0.
       elseif(brup.le.brcr)then
         brint = 1.
       else
         brint = (brcr-brdn)/(brup-brdn)
       endif
       hpbl = ws_za(islot,k-1)+brint*(ws_za(islot,k)-ws_za(islot,k-1))
       if(hpbl.lt.ws_zq(islot,2)) kpbl = 1
       if(kpbl.le.1) pblflg = .false.
     endif
!
!     estimate the entrainment parameters
!
     cloudflg=.false. 
     if(pblflg) then
       k = kpbl - 1
       ust3x5    = ysu_mul_rounded(5._kind_phys, ust3)
       wm3       = wstar3 + ust3x5
       wm2    = wm3**h2
       bfxpbl = -0.15*ws_thvx(islot,1)/g*wm3/hpbl
       dthvx  = max(ws_thvx(islot,k+1)-ws_thvx(islot,k),tmin)
       we = max(bfxpbl/dthvx,-sqrt(wm2))
       if((ws_qcxl(islot,k)+ws_qixl(islot,k)).gt.0.01e-3.and.ysu_topdown_pblmix)then
           if ( kpbl .ge. 2) then
                cloudflg=.true. 
                templ=ws_thlix(islot,k)*(p3di(i,k+1,j)/100000)**rovcp
                !rvls is ws at full level
                rvls=100.*6.112*EXP(17.67*(templ-273.16)/(templ-29.65))*(ep2/p3di(i,k+1,j))
                temps=templ + ((qv3d(i,k,j)+ws_qcxl(islot,k))-rvls)/(cp/xlv  + &
                ep2*xlv*rvls/(rd*templ**2))
                rvls=100.*6.112*EXP(17.67*(temps-273.15)/(temps-29.65))*(ep2/p3di(i,k+1,j))
                rcldb=max((qv3d(i,k,j)+ws_qcxl(islot,k))-rvls,0.)
                !entrainment efficiency
                dthvx  = (ws_thlix(islot,k+2)+ws_thx(islot,k+2)*ep1*(qv3d(i,k+2,j)+ws_qcxl(islot,k+2))) &
                          - (ws_thlix(islot,k) + ws_thx(islot,k)  *ep1*(qv3d(i,k,j)  +ws_qcxl(islot,k)))
                dthvx  = max(dthvx,0.1)
                tmp1      = xlv/cp * rcldb/(pi3d(i,k,j)*dthvx)
                ent_eff   = min(0.2 * 8. * tmp1, 0.4)

                radsum=0.
                do kk = 1,kpbl-1
                   radflux=rthraten(i,kk,j)*pi3d(i,kk,j) !converts theta/s to temp/s
                   radflux=radflux*cp/g*(p3di(i,kk,j)-p3di(i,kk+1,j)) ! converts temp/s to W/m^2
                   if (radflux < 0.0 ) radsum=abs(radflux)+radsum
                enddo
                radsum=max(radsum,0.0)

                !recompute entrainment from sfc thermals
                bfx0 = max(max(sflux,0.0)-radsum/ws_rhox2(islot,k)/cp,0.)
                bfx0 = max(sflux,0.0)
                wm3 = (govrth*bfx0*hpbl)+ust3x5
                wm2    = wm3**h2
                bfxpbl = -0.15*ws_thvx(islot,1)/g*wm3/hpbl
                dthvx  = max(ws_thvx(islot,k+1)-ws_thvx(islot,k),tmin)
                we = max(bfxpbl/dthvx,-sqrt(wm2))

                !entrainment from PBL top thermals
                bfx0 = max(radsum/ws_rhox2(islot,k)/cp-max(sflux,0.0),0.)
                bfx0 = max(radsum/ws_rhox2(islot,k)/cp,0.)
                wm3       = (g/ws_thvx(islot,k)*bfx0*hpbl) ! this is wstar3
                wm2    = wm2+wm3**h2
                bfxpbl = - ent_eff * bfx0
                dthvx  = max(ws_thvx(islot,k+1)-ws_thvx(islot,k),0.1)
                we = we + max(bfxpbl/dthvx,-sqrt(wm3**h2))

                !wstar3_2
                bfx0 = max(radsum/ws_rhox2(islot,k)/cp,0.)
                wstar3_2 =  (g/ws_thvx(islot,k)*bfx0*hpbl)
                !recompute hgamt 
                wscale = (ust3+phifac*karman*(wstar3+wstar3_2)*0.5)**h1
                wscale = min(wscale,ust*aphi16)
                wscale = max(wscale,ust/aphi5)
                gamfac   = bfac/rhox/wscale
                hgamt = min(gamfac*hfx/cp,gamcrt)
                hgamq = min(gamfac*qfx,gamcrq)
                gamfac   = bfac/ws_rhox2(islot,k)/wscale
                ws_hgamt2(islot,k) = min(gamfac*radsum/cp,gamcrt)
                hgamt = max(hgamt,0.0) + max(ws_hgamt2(islot,k),0.0)
                brint    = -15.9*ust*ust/wspd*(wstar3+wstar3_2)/(wscale**4.)
                hgamu = brint*u3d(i,1,j)
                hgamv = brint*v3d(i,1,j)
           endif
       endif
       prpbl = 1.0
       dthx  = max(ws_thx(islot,k+1)-ws_thx(islot,k),tmin)
       dqx   = min(qv3d(i,k+1,j)-qv3d(i,k,j),0.0)
       hfxpbl = we*dthx
       qfxpbl = we*dqx
!
       dux = u3d(i,k+1,j)-u3d(i,k,j)
       dvx = v3d(i,k+1,j)-v3d(i,k,j)
       if(dux.gt.tmin) then
         ufxpbl = max(prpbl*we*dux,-ust*ust)
       elseif(dux.lt.-tmin) then
         ufxpbl = min(prpbl*we*dux,ust*ust)
       else
         ufxpbl = 0.0
       endif
       if(dvx.gt.tmin) then
         vfxpbl = max(prpbl*we*dvx,-ust*ust)
       elseif(dvx.lt.-tmin) then
         vfxpbl = min(prpbl*we*dvx,ust*ust)
       else
         vfxpbl = 0.0
       endif
       delb  = govrth*d3*hpbl
       delta = min(d1*hpbl + d2*wm2/delb,100.)
     endif
         ws_s_kpbl(islot)     = kpbl
         ws_s_pblflg(islot)   = pblflg
         ws_s_sfcflg(islot)   = sfcflg
         ws_s_cloudflg(islot) = cloudflg
         ws_s_hpbl(islot)     = hpbl
         ws_s_delta(islot)    = delta
         ws_s_zl1(islot)      = zl1
         ws_s_ust3(islot)     = ust3
         ws_s_wstar3(islot)   = wstar3
         ws_s_wstar3_2(islot) = wstar3_2
         ws_s_zol1(islot)     = zol1
         ws_s_phih(islot)     = phih
         ws_s_phim(islot)     = phim
         ws_s_we(islot)       = we
         ws_s_hgamt(islot)    = hgamt
         ws_s_hgamu(islot)    = hgamu
         ws_s_hgamv(islot)    = hgamv
         ws_s_hfxpbl(islot)   = hfxpbl
         ws_s_qfxpbl(islot)   = qfxpbl
         ws_s_ufxpbl(islot)   = ufxpbl
         ws_s_vfxpbl(islot)   = vfxpbl
         ws_s_prpbl(islot)    = prpbl
         ws_s_sflux(islot)    = sflux
         ws_s_wspd1(islot)    = wspd1
         ws_s_rhox(islot)     = rhox
         ws_s_uoxl(islot)     = uoxl
         ws_s_voxl(islot)     = voxl
         hpbl_2d(i,j)  = hpbl
         wstar_2d(i,j) = wstar
         delta_2d(i,j) = delta
         kpbl_2d(i,j)  = kpbl
   enddo
   enddo
!
!==== Y-C: entfac, diffusivities, matrix rows, TKE (col x lev) ====================================
   !$acc parallel loop gang vector collapse(3) async(1) &
   !$acc& private(alph,bepswitch,chi,cloudflg,conpr,conq,cont,conw,conwrc,delta, &
   !$acc&         dk,dsdz2,dsdzq,dsdzt,dsdzu,dsdzv,dsig,dt2,dtodsd,dtodsu, &
   !$acc&         dtstep,govrthv,hfx,hfxpbl,hgamt,hgamu,hgamv,hpbl,islot,klpbl, &
   !$acc&         kpbl,pblflg,phih,phim,phim8z,prfac,prfac2,prnum,prnum0,prnumfac, &
   !$acc&         prpbl,qfx,qfxpbl,qmean,rdz,ri,rl2,rlamdz,sfcflg,sri, &
   !$acc&         ss,tem1,tmean,ufxpbl,ust,ust3,vfxpbl,we,wstar3,wstar3_2, &
   !$acc&         zk,zl1,zol1)
   do j = jts,jte
   do k = kts,kte
   do i = its,ite
      islot = (j-jts)*ni + (i-its) + 1
         ust    = ust_2d(i,j)
         hfx    = hfx_2d(i,j)
         qfx    = qfx_2d(i,j)
         kpbl     = ws_s_kpbl(islot)
         pblflg   = ws_s_pblflg(islot)
         sfcflg   = ws_s_sfcflg(islot)
         cloudflg = ws_s_cloudflg(islot)
         hpbl     = ws_s_hpbl(islot)
         delta    = ws_s_delta(islot)
         zl1      = ws_s_zl1(islot)
         ust3     = ws_s_ust3(islot)
         wstar3   = ws_s_wstar3(islot)
         wstar3_2 = ws_s_wstar3_2(islot)
         zol1     = ws_s_zol1(islot)
         phih     = ws_s_phih(islot)
         phim     = ws_s_phim(islot)
         we       = ws_s_we(islot)
         hgamt    = ws_s_hgamt(islot)
         hgamu    = ws_s_hgamu(islot)
         hgamv    = ws_s_hgamv(islot)
         hfxpbl   = ws_s_hfxpbl(islot)
         qfxpbl   = ws_s_qfxpbl(islot)
         ufxpbl   = ws_s_ufxpbl(islot)
         vfxpbl   = ws_s_vfxpbl(islot)
         prpbl    = ws_s_prpbl(islot)
   klpbl = kte
!
   cont=cp/g
   conq=xlv/g
   conw=1./g
   conwrc = conw*sqrt(rcl)
   conpr = bfac*karman*sfcfrac
   dtstep = dt
   dt2 = 2.*dtstep
   bepswitch = bep_zero
!-----initialize local exchange coefficents (bl_ysu_col 777-785, 808-819)
       ws_xkzh(islot,k)    = 0.
       ws_xkzhl(islot,k)   = 0.
       ws_xkzm(islot,k)    = 0.
       ws_xkzml(islot,k)   = 0.
       ws_xkzq(islot,k)    = 0.
       ws_wscalek(islot,k) = 0.0
       ws_wscalek2(islot,k) = 0.0
       ws_zfac(islot,k) = 0.0
       if(k.le.klpbl-1) then
       ws_xkzom(islot,k) = xkzminm
       ws_xkzoh(islot,k) = xkzminh
       endif
!-----entfac (1119-1125); k <= klpbl = kte
       if(pblflg.and.k.ge.kpbl)then
         ws_entfac(islot,k) = ((ws_zq(islot,k+1)-hpbl)/delta)**2.
       else
         ws_entfac(islot,k) = 1.e30
       endif
!-----diffusion coefficients below pbl (1129-1167)
       if(k.lt.kpbl) then
         ws_zfac(islot,k) = min(max((1.-(ws_zq(islot,k+1)-zl1)/(hpbl-zl1)),zfmin),1.)
         ws_zfacent(islot,k) = (1.-ws_zfac(islot,k))**3.
         ws_wscalek(islot,k) = (ust3+phifac*karman*wstar3*(1.-ws_zfac(islot,k)))**h1
         ws_wscalek2(islot,k) = (phifac*karman*wstar3_2*(ws_zfac(islot,k)))**h1
         if(sfcflg) then
           prfac = conpr
           prfac2 = 15.9*(wstar3+wstar3_2)/ust3/(1.+4.*karman*(wstar3+wstar3_2)/ust3)
           prnumfac = -3.*(max(ws_zq(islot,k+1)-sfcfrac*hpbl,0.))**2./hpbl**2.
         else
           prfac = 0.
           prfac2 = 0.
           prnumfac = 0.
           phim8z = 1.+aphi5*zol1*ws_zq(islot,k+1)/zl1
           ws_wscalek(islot,k) = ust/phim8z
           ws_wscalek(islot,k) = max(ws_wscalek(islot,k),0.001)
         endif
         prnum0 = (phih/phim+prfac)
         prnum0 = max(min(prnum0,prmax),prmin)
           ws_xkzm(islot,k) = ws_wscalek(islot,k) *karman*    ws_zq(islot,k+1)      *    ws_zfac(islot,k)**pfac+ &
                       ws_wscalek2(islot,k)*karman*(hpbl-ws_zq(islot,k+1))*(1-ws_zfac(islot,k))**pfac
         !Do not include xkzm at kpbl-1 since it changes entrainment
         if (k.eq.kpbl-1.and.cloudflg.and.we.lt.0.0) then
           ws_xkzm(islot,k) = 0.0
         endif
         prnum =  1. + (prnum0-1.)*exp(prnumfac)
         ws_xkzq(islot,k) = ws_xkzm(islot,k)/prnum*ws_zfac(islot,k)**(pfac_q-pfac)
         prnum0 = prnum0/(1.+prfac2*karman*sfcfrac)
         prnum =  1. + (prnum0-1.)*exp(prnumfac)
         ws_xkzh(islot,k) = ws_xkzm(islot,k)/prnum
         ws_xkzm(islot,k) = ws_xkzm(islot,k)+ws_xkzom(islot,k)
         ws_xkzh(islot,k) = ws_xkzh(islot,k)+ws_xkzoh(islot,k)
         ws_xkzq(islot,k) = ws_xkzq(islot,k)+ws_xkzoh(islot,k)
         ws_xkzm(islot,k) = min(ws_xkzm(islot,k),xkzmax)
         ws_xkzh(islot,k) = min(ws_xkzh(islot,k),xkzmax)
         ws_xkzq(islot,k) = min(ws_xkzq(islot,k),xkzmax)
       endif
!-----diffusion coefficients over pbl (1171-1215)
   if(k.le.kte-1) then
       if(k.ge.kpbl) then
         ss = ((u3d(i,k+1,j)-u3d(i,k,j))*(u3d(i,k+1,j)-u3d(i,k,j))                         &
              +(v3d(i,k+1,j)-v3d(i,k,j))*(v3d(i,k+1,j)-v3d(i,k,j)))                        &
              /(ws_dza(islot,k+1)*ws_dza(islot,k+1))+1.e-9
         govrthv = g/(0.5*(ws_thvx(islot,k+1)+ws_thvx(islot,k)))
         ri = govrthv*(ws_thvx(islot,k+1)-ws_thvx(islot,k))/(ss*ws_dza(islot,k+1))
         if(imvdif.eq.1)then
           if((ws_qcxl(islot,k)+ws_qixl(islot,k)).gt.0.01e-3.and. &
              (ws_qcxl(islot,k+1)+ws_qixl(islot,k+1)).gt.0.01e-3)then
!      in cloud
             qmean = 0.5*(qv3d(i,k,j)+qv3d(i,k+1,j))
             tmean = 0.5*(t3d(i,k,j)+t3d(i,k+1,j))
             alph  = xlv*qmean/rd/tmean
             chi   = xlv*xlv*qmean/cp/rv/tmean/tmean
             ri    = (1.+alph)*(ri-g*g/ss/tmean/cp*((chi-alph)/(1.+chi)))
           endif
         endif
         zk = karman*ws_zq(islot,k+1)
         rlamdz = min(max(0.1*ws_dza(islot,k+1),rlam),300.)
         rlamdz = min(ws_dza(islot,k+1),rlamdz)
         rl2 = (zk*rlamdz/(rlamdz+zk))**2
         dk = rl2*sqrt(ss)
         if(ri.lt.0.)then
! unstable regime
           ri = max(ri, rimin)
           sri = sqrt(-ri)
           ws_xkzm(islot,k) = dk*(1+8.*(-ri)/(1+1.746*sri))
           ws_xkzh(islot,k) = dk*(1+8.*(-ri)/(1+1.286*sri))
         else
! stable regime
           ws_xkzh(islot,k) = dk/(1+5.*ri)**2
           prnum = 1.0+2.1*ri
           prnum = min(prnum,prmax)
           ws_xkzm(islot,k) = ws_xkzh(islot,k)*prnum
         endif
!
         ws_xkzm(islot,k) = ws_xkzm(islot,k)+ws_xkzom(islot,k)
         ws_xkzh(islot,k) = ws_xkzh(islot,k)+ws_xkzoh(islot,k)
         ws_xkzm(islot,k) = min(ws_xkzm(islot,k),xkzmax)
         ws_xkzh(islot,k) = min(ws_xkzh(islot,k),xkzmax)
         ws_xkzml(islot,k) = ws_xkzm(islot,k)
         ws_xkzhl(islot,k) = ws_xkzh(islot,k)
       endif
   endif
!-----heat matrix row k (1219-1255); f(k)+dtodsd*dsdzt and ad(k) are assembled in Y-E
     if(k.eq.kts) ws_h_f(islot,1) = ws_thx(islot,1)-300.+(1.0-bepswitch)*hfx/cont/ws_del(islot,1)*dt2
     if(k.eq.kte) then
       ws_h_au(islot,k) = 0.
       ws_h_al(islot,k) = 0.
     endif
   if(k.le.kte-1) then
       dtodsd = bep_one*dt2/ws_del(islot,k)
       dtodsu = bep_one*dt2/ws_del(islot,k+1)
       dsig   = p3d(i,k,j)-p3d(i,k+1,j)
       rdz    = 1./ws_dza(islot,k+1)
       tem1   = dsig*ws_xkzh(islot,k)*rdz
       if(pblflg.and.k.lt.kpbl) then
         dsdzt = tem1*(-hgamt/hpbl-hfxpbl*ws_zfacent(islot,k)/ws_xkzh(islot,k))
         ws_h_dsdz(islot,k) = dsdzt
         ws_h_f(islot,k+1) = ws_thx(islot,k+1)-300.-dtodsu*dsdzt
       elseif(pblflg.and.k.ge.kpbl.and.ws_entfac(islot,k).lt.4.6) then
         ws_xkzh(islot,k) = -we*ws_dza(islot,kpbl)*exp(-ws_entfac(islot,k))
         ws_xkzh(islot,k) = sqrt(ws_xkzh(islot,k)*ws_xkzhl(islot,k))
         ws_xkzh(islot,k) = max(ws_xkzh(islot,k),ws_xkzoh(islot,k))
         ws_xkzh(islot,k) = min(ws_xkzh(islot,k),xkzmax)
         ws_h_f(islot,k+1) = ws_thx(islot,k+1)-300.
       else
         ws_h_f(islot,k+1) = ws_thx(islot,k+1)-300.
       endif
       tem1   = dsig*ws_xkzh(islot,k)*rdz
       dsdz2     = tem1*rdz
       ws_h_au(islot,k)   = -dtodsd*dsdz2/bep_one
       ws_h_al(islot,k)   = -dtodsu*dsdz2/bep_one
       ws_dtodsd(islot,k) = dtodsd
   endif
!-----vapour: k-coefficient above the pbl (1290-1292), matrix row k (1295-1332)
   if(k.le.kte-1) then
         if(k .ge. kpbl) ws_xkzq(islot,k) = ws_xkzh(islot,k)
   endif
      if(k.eq.kts) ws_q_f(islot,1) = qv3d(i,1,j)+(1.0-bepswitch)*qfx*g/ws_del(islot,1)*dt2
      if(k.eq.kte) then
         ws_q_au(islot,k) = 0.
         ws_q_al(islot,k) = 0.
      endif
   if(k.le.kte-1) then
         dtodsd = bep_one*dt2/ws_del(islot,k)
         dtodsu = bep_one*dt2/ws_del(islot,k+1)
         dsig   = p3d(i,k,j)-p3d(i,k+1,j)
         rdz    = 1./ws_dza(islot,k+1)
         tem1   = dsig*ws_xkzq(islot,k)*rdz
         if(pblflg.and.k.lt.kpbl) then
            dsdzq = tem1*(-qfxpbl*ws_zfacent(islot,k)/ws_xkzq(islot,k))
            ws_q_dsdz(islot,k) = dsdzq
            ws_q_f(islot,k+1) = qv3d(i,k+1,j)-dtodsu*dsdzq
         elseif(pblflg.and.k.ge.kpbl.and.ws_entfac(islot,k).lt.4.6) then
            ws_xkzq(islot,k) = -we*ws_dza(islot,kpbl)*exp(-ws_entfac(islot,k))
            ws_xkzq(islot,k) = sqrt(ws_xkzq(islot,k)*ws_xkzhl(islot,k))
            ws_xkzq(islot,k) = max(ws_xkzq(islot,k),ws_xkzoh(islot,k))
            ws_xkzq(islot,k) = min(ws_xkzq(islot,k),xkzmax)
            ws_q_f(islot,k+1) = qv3d(i,k+1,j)
         else
            ws_q_f(islot,k+1) = qv3d(i,k+1,j)
         endif
         tem1      = dsig*ws_xkzq(islot,k)*rdz
         dsdz2     = tem1*rdz
         ws_q_au(islot,k)   = -dtodsd*dsdz2/bep_one
         ws_q_al(islot,k)   = -dtodsu*dsdz2/bep_one
   endif
!-----TKE for the hybrid pblh (1409-1432); tke(kte) keeps the pool-zero value
   if(k.le.kte-1) then
        ws_shear_ysu(islot,k)=ws_xkzm(islot,k)*((-hgamu/hpbl+(u3d(i,k+1,j)-u3d(i,k,j))/ws_dza(islot,k+1))*(u3d(i,k+1,j)-u3d(i,k,j))/ws_dza(islot,k+1) &
        + (-hgamv/hpbl+(v3d(i,k+1,j)-v3d(i,k,j))/ws_dza(islot,k+1))*(v3d(i,k+1,j)-v3d(i,k,j))/ws_dza(islot,k+1))
         ws_buoy_ysu(islot,k)=ws_xkzh(islot,k)*g*(1.0/ws_thx(islot,k))*(-hgamt/hpbl+(ws_thx(islot,k+1)-ws_thx(islot, &
         & k))/ws_dza(islot,k+1))

       zk = karman*ws_zq(islot,k+1)
 !over pbl
       if (k.ge.kpbl) then
        rlamdz = min(max(0.1*ws_dza(islot,k+1),rlam),300.)
        rlamdz = min(ws_dza(islot,k+1),rlamdz)
       else
 !in pbl
        rlamdz = 150.0
       endif
       ws_el_ysu(islot,k) = zk*rlamdz/(rlamdz+zk)
       ws_tke_ysu(islot,k)=16.6*ws_el_ysu(islot,k)*(ws_shear_ysu(islot,k)-ws_buoy_ysu(islot,k))
 !q2 when q3 positive
       if(ws_tke_ysu(islot,k).le.0) then
        ws_tke_ysu(islot,k)=0.0
       else
        ws_tke_ysu(islot,k)=(ws_tke_ysu(islot,k))**0.66
       endif
   else
      ws_tke_ysu(islot,k) = 0.
   endif
!-----momentum matrix row k (1476-1507); rows 1 of ad/f1/f2 are set in Y-D
     if(k.eq.kte) then
       ws_m_au(islot,k) = 0.
       ws_m_al(islot,k) = 0.
     endif
   if(k.le.kte-1) then
       dtodsd = bep_one*dt2/ws_del(islot,k)
       dtodsu = bep_one*dt2/ws_del(islot,k+1)
       dsig   = p3d(i,k,j)-p3d(i,k+1,j)
       rdz    = 1./ws_dza(islot,k+1)
       tem1   = dsig*ws_xkzm(islot,k)*rdz
       if(pblflg.and.k.lt.kpbl)then
         dsdzu     = tem1*(-hgamu/hpbl-ufxpbl*ws_zfacent(islot,k)/ws_xkzm(islot,k))
         dsdzv     = tem1*(-hgamv/hpbl-vfxpbl*ws_zfacent(islot,k)/ws_xkzm(islot,k))
         ws_m_dsdzu(islot,k) = dsdzu
         ws_m_dsdzv(islot,k) = dsdzv
         ws_m_f1(islot,k+1) = u3d(i,k+1,j)-dtodsu*dsdzu
         ws_m_f2(islot,k+1) = v3d(i,k+1,j)-dtodsu*dsdzv
       elseif(pblflg.and.k.ge.kpbl.and.ws_entfac(islot,k).lt.4.6) then
         ws_xkzm(islot,k) = prpbl*ws_xkzh(islot,k)
         ws_xkzm(islot,k) = sqrt(ws_xkzm(islot,k)*ws_xkzml(islot,k))
         ws_xkzm(islot,k) = max(ws_xkzm(islot,k),ws_xkzom(islot,k))
         ws_xkzm(islot,k) = min(ws_xkzm(islot,k),xkzmax)
         ws_m_f1(islot,k+1) = u3d(i,k+1,j)
         ws_m_f2(islot,k+1) = v3d(i,k+1,j)
       else
         ws_m_f1(islot,k+1) = u3d(i,k+1,j)
         ws_m_f2(islot,k+1) = v3d(i,k+1,j)
       endif
       tem1   = dsig*ws_xkzm(islot,k)*rdz
       dsdz2     = tem1*rdz
       ws_m_au(islot,k)   = -dtodsd*dsdz2/bep_one
       ws_m_al(islot,k)   = -dtodsu*dsdz2/bep_one
   endif
   enddo
   enddo
   enddo
!
!==== Y-D: hybrid pblh, vconv, momentum surface row, u10/v10 (1437-1474, 1547-1550) =============
   !$acc parallel loop gang vector collapse(2) async(1) &
   !$acc& private(bepswitch,ctopo,ctopo2,dt2,dtstep,fluxc,frc_urb1d,islot,pblh_ysu,rhox, &
   !$acc&         sflux,u10,uoxl,ust,v10,vconv,vconvc,vconvfx,vconvlim,vconvnew, &
   !$acc&         voxl,wspd,wspd1,xland)
   do j = jts,jte
   do i = its,ite
      islot = (j-jts)*ni + (i-its) + 1
         ust    = ust_2d(i,j)
         wspd   = wspd_2d(i,j)
         xland  = xland_2d(i,j)
         u10    = u10_2d(i,j)
         v10    = v10_2d(i,j)
         ctopo = 0.
         if(has_ctopo) ctopo = ctopo_2d(i,j)
         ctopo2 = 0.
         if(has_ctopo2) ctopo2 = ctopo2_2d(i,j)
         sflux  = ws_s_sflux(islot)
         wspd1  = ws_s_wspd1(islot)
         rhox   = ws_s_rhox(islot)
         uoxl   = ws_s_uoxl(islot)
         voxl   = ws_s_voxl(islot)
   dtstep = dt
   dt2 = 2.*dtstep
   bepswitch = bep_zero
   frc_urb1d = bep_zero
      call get_pblh_ws(size(ws_thvx,1),kts,kte,pblh_ysu,ws_thvx,ws_tke_ysu,ws_zq,ws_dzq,xland,islot)
!--- end of paj tke
! compute vconv
!      Use Beljaars over land
        if (xland.lt.1.5) then
        fluxc = max(sflux,0.0)
        vconvc=1.
        VCONV = vconvc*(g/ws_thvx(islot,1)*pblh_ysu*fluxc)**.33
        else
! for water there is no topo effect so vconv not needed
        VCONV = 0.
        endif
        vconvfx = vconv
!raquel
!ctopo stability correction
      ws_fric(islot,1)=ust**2/wspd1*rhox*g/ws_del(islot,1)*dt2         &
        *(wspd1/wspd)**2
      if(has_ctopo) then
        vconvnew=0.9*vconvfx+1.5*(max((pblh_ysu-500)/1000.0,0.0))
        vconvlim = min(vconvnew,1.0)
        ws_m_ad(islot,1) = 1.+ws_fric(islot,1)*vconvlim+ctopo*ws_fric(islot,1)*(1-vconvlim)
        ws_m_ad(islot,1) = ws_m_ad(islot,1) - bepswitch*frc_urb1d* &
                     (ws_fric(islot,1)*vconvlim+ctopo*ws_fric(islot,1)*(1-vconvlim))
!       ad(1) = 1.+(1.-bepswitch*frc_urb1d)* &
!                    (fric(1)*vconvlim+ctopo*fric(1)*(1-vconvlim))
      else
        ws_m_ad(islot,1) = 1.+ws_fric(islot,1)
      endif
     ws_m_f1(islot,1) = u3d(i,1,j)+uoxl*ust**2*rhox*g/ws_del(islot,1)*dt2/wspd1*(wspd1/wspd)**2
     ws_m_f2(islot,1) = v3d(i,1,j)+voxl*ust**2*rhox*g/ws_del(islot,1)*dt2/wspd1*(wspd1/wspd)**2
     if(has_ctopo.and.has_ctopo2) then ! mchen for NMM
       u10 = ctopo2*u10+(1-ctopo2)*u3d(i,1,j)
       v10 = ctopo2*v10+(1-ctopo2)*v3d(i,1,j)
     endif !mchen
         u10_2d(i,j) = u10
         v10_2d(i,j) = v10
   enddo
   enddo
!
!==== Y-E: row assembly (col x lev) ===============================================================
   !$acc parallel loop gang vector collapse(3) async(1) &
   !$acc& private(dt2,dtstep,islot,kpbl,pblflg)
   do j = jts,jte
   do k = kts,kte
   do i = its,ite
      islot = (j-jts)*ni + (i-its) + 1
      kpbl   = ws_s_kpbl(islot)
      pblflg = ws_s_pblflg(islot)
   dtstep = dt
   dt2 = 2.*dtstep
!     heat: ad(1)=1., ad(k)=1.-al(k-1); iteration k: f(k)=f(k)+dtodsd*dsdzt, ad(k)=ad(k)-au(k)
      if(k.eq.kts) then
        ws_h_ad(islot,k) = 1.
      else
        ws_h_ad(islot,k) = 1.-ws_h_al(islot,k-1)
      endif
      if(k.le.kte-1) then
        if(pblflg.and.k.lt.kpbl) ws_h_f(islot,k) = ws_h_f(islot,k)+ws_dtodsd(islot,k)*ws_h_dsdz(islot,k)
        ws_h_ad(islot,k) = ws_h_ad(islot,k)-ws_h_au(islot,k)
      endif
      ws_h_ad(islot,k) = ws_h_ad(islot,k) - bep_zero*dt2
      ws_h_f(islot,k) = ws_h_f(islot,k) + bep_zero*dt2
      ws_h_r(islot,k) = ws_h_f(islot,k)
!     vapour (1307-1344)
      if(k.eq.kts) then
        ws_q_ad(islot,k) = 1.
      else
        ws_q_ad(islot,k) = 1.-ws_q_al(islot,k-1)
      endif
      if(k.le.kte-1) then
        if(pblflg.and.k.lt.kpbl) ws_q_f(islot,k) = ws_q_f(islot,k)+ws_dtodsd(islot,k)*ws_q_dsdz(islot,k)
        ws_q_ad(islot,k) = ws_q_ad(islot,k)-ws_q_au(islot,k)
      endif
      ws_q_adv(islot,k) = ws_q_ad(islot,k) - bep_zero*dt2
      ws_q_f(islot,k)  = ws_q_f(islot,k) + bep_zero*dt2
      ws_q_r(islot,k) = ws_q_f(islot,k)
!     momentum (1476-1527); ad(1), f1(1), f2(1) come from Y-D
      if(k.gt.kts) then
        ws_m_ad(islot,k) = 1.-ws_m_al(islot,k-1)
      endif
      if(k.le.kte-1) then
        if(pblflg.and.k.lt.kpbl) then
          ws_m_f1(islot,k) = ws_m_f1(islot,k)+ws_dtodsd(islot,k)*ws_m_dsdzu(islot,k)
          ws_m_f2(islot,k) = ws_m_f2(islot,k)+ws_dtodsd(islot,k)*ws_m_dsdzv(islot,k)
        endif
        ws_m_ad(islot,k) = ws_m_ad(islot,k)-ws_m_au(islot,k)
      endif
       ws_m_ad1(islot,k) = ws_m_ad(islot,k)
       ws_m_ad(islot,k) = ws_m_ad(islot,k) - bep_zero*dt2
       ws_m_ad1(islot,k) = ws_m_ad1(islot,k) - bep_zero*dt2
       ws_m_f1(islot,k) = ws_m_f1(islot,k) + bep_zero*dt2
       ws_m_f2(islot,k) = ws_m_f2(islot,k) + bep_zero*dt2
       ws_m_r1(islot,k) = ws_m_f1(islot,k)
       ws_m_r2(islot,k) = ws_m_f2(islot,k)
   enddo
   enddo
   enddo
!
!==== Y-F: the six tridiagonal solves (col x system) ==============================================
   !$acc parallel loop gang vector collapse(3) async(1) &
   !$acc& private(islot)
   do isys = 1,6
   do j = jts,jte
   do i = its,ite
      islot = (j-jts)*ni + (i-its) + 1
      if(isys.eq.1) then
        call tridin_ysu_col_ws2(ns,ws_h_al,ws_h_ad,ws_h_au,ws_h_r,ws_h_f,ws_h_aul,kts,kte,islot)
      elseif(isys.eq.2) then
        call tridin_ysu_col_ws2(ns,ws_q_al,ws_q_adv,ws_q_au,ws_q_r,ws_q_f,ws_q_aul,kts,kte,islot)
      elseif(isys.eq.3) then
        if(f_qc) call tridin_ysu_col_ws2(ns,ws_q_al,ws_q_ad,ws_q_au,ws_qcxl,ws_qc_f,ws_qc_aul,  &
                                         kts,kte,islot)
      elseif(isys.eq.4) then
        if(f_qi) call tridin_ysu_col_ws2(ns,ws_q_al,ws_q_ad,ws_q_au,ws_qixl,ws_qi_f,ws_qi_aul,  &
                                         kts,kte,islot)
      elseif(isys.eq.5) then
        call tridin_ysu_col_ws2(ns,ws_m_al,ws_m_ad,ws_m_au,ws_m_r1,ws_m_f1,ws_m_aulu,kts,kte,islot)
      else
        call tridi2n_v_col_ws(ns,ws_m_al,ws_m_ad,ws_m_ad1,ws_m_au,ws_m_r2,ws_m_f2,ws_m_aulv,      &
                              kts,kte,islot)
      endif
   enddo
   enddo
   enddo
!
!==== Y-G: tendencies and output (1275-1285, 1347-1378, 1536-1543, caller scatter) ===============
   !$acc parallel loop gang vector collapse(3) async(1) &
   !$acc& private(dt2,dtstep,islot,qtend,rdt,ttend,utend,vtend)
   do j = jts,jte
   do k = kts,kte
   do i = its,ite
      islot = (j-jts)*ni + (i-its) + 1
   dtstep = dt
   dt2 = 2.*dtstep
   rdt = 1./dt2
       ttend = (ws_h_f(islot,k)-ws_thx(islot,k)+300.)*rdt*pi3d(i,k,j)
       rthblten(i,k,j) = ttend/pi3d(i,k,j)
         qtend = (ws_q_f(islot,k)-qv3d(i,k,j))*rdt
         rqvblten(i,k,j) = qtend
      if(f_qc) then
            qtend = (ws_qc_f(islot,k)-ws_qcxl(islot,k))*rdt
            rqcblten(i,k,j) = qtend
      else
            rqcblten(i,k,j) = 0.
      endif
      if(f_qi) then
            qtend = (ws_qi_f(islot,k)-ws_qixl(islot,k))*rdt
            rqiblten(i,k,j) = qtend
      else
            rqiblten(i,k,j) = 0.
      endif
       utend = (ws_m_f1(islot,k)-u3d(i,k,j))*rdt
       vtend = (ws_m_f2(islot,k)-v3d(i,k,j))*rdt
       rublten(i,k,j) = utend
       rvblten(i,k,j) = vtend
      if(k.eq.kts) then
        exch_h(i,k,j) = 0.
        exch_m(i,k,j) = 0.
      else
        exch_h(i,k,j) = ws_xkzh(islot,k-1)
        exch_m(i,k,j) = ws_xkzm(islot,k-1)
      endif
   enddo
   enddo
   enddo
   !$acc wait(1)
!
   end subroutine bl_ysu_gpu_staged

! Y-track twin of tridin_ysu_col_ws with the elimination coefficients in a caller array (one
! per concurrently solved system).  Arithmetic unchanged; must be kept in sync with it.
   subroutine tridin_ysu_col_ws2(ns,cl,cm,cu,r2,f2,aul,kts,kte,islot)
!-------------------------------------------------------------------------------
   implicit none
   integer, intent(in) :: ns
   integer, intent(in) :: islot
   integer, intent(in )      ::     kts,kte
   real(kind=kind_phys), dimension( ns, kts+1:kte+1 )                   , &
         intent(in   )  ::                                                 cl
   real(kind=kind_phys), dimension( ns, kts:kte )                       , &
         intent(in   )  ::                                                 cm, &
                                                                           cu
   real(kind=kind_phys), dimension( ns, kts:kte )                    , &
         intent(in   )  ::                                                 r2
   real(kind=kind_phys), dimension( ns, kts:kte )                    , &
         intent(inout)  ::                                                 f2, &
                                                                          aul
   real(kind=kind_phys) :: fk
   integer :: k,n
   !$acc routine seq
!-------------------------------------------------------------------------------
   n = kte
!
     do k = kts,kte
       aul(islot,k) = 0.
     enddo
!
       fk = 1./cm(islot,1)
       aul(islot,1) = fk*cu(islot,1)
       f2(islot,1) = fk*r2(islot,1)
!
     do k = kts+1,n-1
         fk = 1./(cm(islot,k)-cl(islot,k)*aul(islot,k-1))
         aul(islot,k) = fk*cu(islot,k)
         f2(islot,k) = fk*(r2(islot,k)-cl(islot,k)*f2(islot,k-1))
     enddo
!
       fk = 1./(cm(islot,n)-cl(islot,n)*aul(islot,n-1))
       f2(islot,n) = fk*(r2(islot,n)-cl(islot,n)*f2(islot,n-1))
!
     do k = n-1,kts,-1
         f2(islot,k) = f2(islot,k)-aul(islot,k)*f2(islot,k+1)
     enddo
!
   end subroutine tridin_ysu_col_ws2

! Y-track: the v half of tridi2n_col_ws.  The u half is tridin_ysu_col_ws2 (identical to the
! f1 path of tridi2n_col_ws); this routine recomputes the same au(k) = fk*cu(k) recurrence into
! its own array, then solves f2 exactly as tridi2n_col_ws does.  Keep in sync with it.
   subroutine tridi2n_v_col_ws(ns,cl,cm,cm1,cu,r2,f2,au,kts,kte,islot)
!-------------------------------------------------------------------------------
   implicit none
   integer, intent(in) :: ns
   integer, intent(in )      ::     kts,kte,islot
   real(kind=kind_phys), dimension( ns, kts+1:kte+1 )                   , &
         intent(in   )  ::                                                 cl
   real(kind=kind_phys), dimension( ns, kts:kte )                       , &
         intent(in   )  ::                                                 cm, &
                                                                          cm1, &
                                                                           cu, &
                                                                           r2
   real(kind=kind_phys), dimension( ns, kts:kte )                       , &
         intent(inout)  ::                                                 au, &
                                                                           f2
   real(kind=kind_phys) :: fk
   integer :: k,n
   !$acc routine seq
!-------------------------------------------------------------------------------
   n = kte
!
     fk = 1./cm(islot,1)
     au(islot,1) = fk*cu(islot,1)
!
       fk = 1./cm1(islot,1)
       f2(islot,1) = fk*r2(islot,1)

   do k = kts+1,n-1
       fk = 1./(cm(islot,k)-cl(islot,k)*au(islot,k-1))
       au(islot,k) = fk*cu(islot,k)
   enddo
!
     do k = kts+1,n-1
         fk = 1./(cm1(islot,k)-cl(islot,k)*au(islot,k-1))
         f2(islot,k) = fk*(r2(islot,k)-cl(islot,k)*f2(islot,k-1))
     enddo
!
       fk = 1./(cm1(islot,n)-cl(islot,n)*au(islot,n-1))
       f2(islot,n) = fk*(r2(islot,n)-cl(islot,n)*f2(islot,n-1))
!
     do k = n-1,kts,-1
         f2(islot,k) = f2(islot,k)-au(islot,k)*f2(islot,k+1)
     enddo
!
   end subroutine tridi2n_v_col_ws

!=================================================================================================================
 end module bl_ysu
!=================================================================================================================
