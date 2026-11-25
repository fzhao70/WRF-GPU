!=================================================================================================================
 module sf_sfclayrev
 use ccpp_kind_types,only: kind_phys

 implicit none
 private
 public:: sf_sfclayrev_run,     &
          sf_sfclayrev_col,     &
          sf_sfclayrev_init,    &
          sf_sfclayrev_finalize


 real(kind=kind_phys),parameter:: vconvc= 1.
 real(kind=kind_phys),parameter:: czo   = 0.0185
 real(kind=kind_phys),parameter:: ozo   = 1.59e-5
 real(kind=kind_phys),parameter:: varf_min = 5.
 real(kind=kind_phys),parameter:: ca_square       = 0.4 * 0.4

 real(kind=kind_phys),dimension(0:1000 ),save:: psim_stab,psim_unstab,psih_stab,psih_unstab
!$acc declare create(psim_stab,psim_unstab,psih_stab,psih_unstab)


 contains


!=================================================================================================================
!>\section arg_table_sf_sfclayrev_init
!!\html\include sf_sfclayrev_init.html
!!
 subroutine sf_sfclayrev_init(errmsg,errflg)
!=================================================================================================================

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!local variables:
 integer:: n
 real(kind=kind_phys):: zolf

!-----------------------------------------------------------------------------------------------------------------

 do n = 0,1000
! stable function tables
    zolf = float(n)*0.01
    psim_stab(n)=psim_stable_full(zolf)
    psih_stab(n)=psih_stable_full(zolf)

! unstable function tables
    zolf = -float(n)*0.01
    psim_unstab(n)=psim_unstable_full(zolf)
    psih_unstab(n)=psih_unstable_full(zolf)
 enddo

!--- the four look-up tables are the only module state read by the per-column device
!--- routine sf_sfclayrev_col.  They are static (SAVE) storage, not managed heap, so they
!--- must be copied to the device explicitly, once, right after they are filled.
!$acc update device(psim_stab,psim_unstab,psih_stab,psih_unstab)

 errmsg = 'sf_sfclayrev_init OK'
 errflg = 0

 end subroutine sf_sfclayrev_init

!=================================================================================================================
!>\section arg_table_sf_sfclayrev_finalize
!!\html\include sf_sfclayrev_finalize.html
!!
 subroutine sf_sfclayrev_finalize(errmsg,errflg)
!=================================================================================================================

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

!-----------------------------------------------------------------------------------------------------------------

 errmsg = 'sf_sfclayrev_finalize OK'
 errflg = 0

 end subroutine sf_sfclayrev_finalize

!=================================================================================================================
!>\section arg_table_sf_sfclayrev_run
!!\html\include sf_sfclayrev_run.html
!!
 subroutine sf_sfclayrev_run(ux,vx,t1d,qv1d,p1d,dz8w1d,                &
                             cp,g,rovcp,r,xlv,psfcpa,chs,chs2,cqs2,    &
                             cpm,pblh,rmol,znt,ust,mavail,zol,mol,     &
                             regime,psim,psih,fm,fh,                   &
                             xland,hfx,qfx,tsk,                        &
                             varf,if_kim_tofd,tofd_factor,             &
                             u10,v10,th2,t2,q2,flhc,flqc,qgh,          &
                             qsfc,lh,gz1oz0,wspd,br,isfflx,dx,         &
                             svp1,svp2,svp3,svpt0,ep1,ep2,             &
                             karman,p1000mb,lakemask,                  &
                             shalwater_z0,water_depth,                 &
                             isftcflx,iz0tlnd,scm_force_flux,          &
                             ustm,ck,cka,cd,cda,                       &
                             its,ite,errmsg,errflg                     &
                            )
!=================================================================================================================
!
! GPU PORT NOTE (2026-07-26).  The body of this routine used to be ~750 lines of straight-line
! physics wrapped in ~20 successive `do i = its,ite` loops, with 26 rank-1 (its:ite) automatics
! carrying values from one loop to the next.  Not one of those loops has any cross-i dependence,
! so all 26 automatics were pure per-column temporaries.
!
! The body has therefore been moved verbatim into sf_sfclayrev_col below, which handles ONE
! column and is marked `!$acc routine seq`: every (its:ite) automatic collapses into a
! thread-local scalar and every `do i` loop disappears (this is step 2 of the fuse-and-inline
! pattern in phase0/SESSION_2026-07-26_HANDOFF.md §2).  The caller in module_sf_sfclayrev.F now
! drives it from a single `!$acc parallel loop collapse(2)` over (j,i).
!
! This routine is kept as the CCPP entry point and as the host fall-back: it is now a thin loop
! over i that calls sf_sfclayrev_col once per column.  The arithmetic, the order of operations
! and the branch structure are unchanged, so it is bit-identical to the pre-port version.
!
! `present()` cannot be evaluated inside a device routine, so sf_sfclayrev_col takes explicit
! has_* logical flags instead of optional arguments, and the caller supplies scratch scalars for
! the optionals that are absent.
!=================================================================================================================

!--- input arguments:
 logical,intent(in):: isfflx
 logical,intent(in):: if_kim_tofd
 logical,intent(in):: shalwater_z0
 logical,intent(in),optional:: scm_force_flux

 integer,intent(in):: its,ite
 integer,intent(in),optional:: isftcflx, iz0tlnd

 real(kind=kind_phys),intent(in):: svp1,svp2,svp3,svpt0
 real(kind=kind_phys),intent(in):: ep1,ep2,karman
 real(kind=kind_phys),intent(in):: p1000mb
 real(kind=kind_phys),intent(in):: cp,g,rovcp,r,xlv
 real(kind=kind_phys),intent(in):: tofd_factor

 real(kind=kind_phys),intent(in),dimension(its:):: &
    mavail,     &
    pblh,       &
    psfcpa,     &
    tsk,        &
    xland,      &
    lakemask,   &
    water_depth

 real(kind=kind_phys),intent(in),dimension(its:):: &
    dx,         &
    dz8w1d,     &
    varf,       &
    ux,         &
    vx,         &
    qv1d,       &
    p1d,        &
    t1d

!--- output arguments:
 character(len=*),intent(out):: errmsg
 integer,intent(out):: errflg

 real(kind=kind_phys),intent(out),dimension(its:):: &
    lh,         &
    u10,        &
    v10,        &
    th2,        &
    t2,         &
    q2

 real(kind=kind_phys),intent(out),dimension(its:),optional:: &
    ck,         &
    cka,        &
    cd,         &
    cda

!--- inout arguments:
 real(kind=kind_phys),intent(inout),dimension(its:):: &
    regime,     &
    hfx,        &
    qfx,        &
    qsfc,       &
    mol,        &
    rmol,       &
    gz1oz0,     &
    wspd,       &
    br,         &
    psim,       &
    psih,       &
    fm,         &
    fh,         &
    znt,        &
    zol,        &
    ust,        &
    cpm,        &
    chs2,       &
    cqs2,       &
    chs,        &
    flhc,       &
    flqc,       &
    qgh

 real(kind=kind_phys),intent(inout),dimension(its:),optional:: &
    ustm

!--- local variables:
 integer:: i
 integer:: l_isftcflx,l_iz0tlnd
 logical:: has_isftcflx,has_iz0tlnd,has_scm_force_flux,has_ustm,has_ckcd
 logical:: l_scm_force_flux
 real(kind=kind_phys):: s_ustm,s_ck,s_cka,s_cd,s_cda

!-----------------------------------------------------------------------------------------------------------------

 has_isftcflx       = present(isftcflx)
 has_iz0tlnd        = present(iz0tlnd)
 has_scm_force_flux = present(scm_force_flux)
 has_ustm           = present(ustm)
 has_ckcd           = present(ck) .and. present(cka) .and. present(cd) .and. present(cda)

 l_isftcflx = 0
 l_iz0tlnd  = 0
 l_scm_force_flux = .false.
 if(has_isftcflx)       l_isftcflx       = isftcflx
 if(has_iz0tlnd)        l_iz0tlnd        = iz0tlnd
 if(has_scm_force_flux) l_scm_force_flux = scm_force_flux

 s_ustm = 0.
 s_ck   = 0.
 s_cka  = 0.
 s_cd   = 0.
 s_cda  = 0.

 do i = its,ite
    if(has_ustm) s_ustm = ustm(i)

    call sf_sfclayrev_col(ux(i),vx(i),t1d(i),qv1d(i),p1d(i),dz8w1d(i),                     &
                          cp,g,rovcp,r,xlv,psfcpa(i),chs(i),chs2(i),cqs2(i),               &
                          cpm(i),pblh(i),rmol(i),znt(i),ust(i),mavail(i),zol(i),mol(i),    &
                          regime(i),psim(i),psih(i),fm(i),fh(i),                           &
                          xland(i),hfx(i),qfx(i),tsk(i),                                   &
                          varf(i),if_kim_tofd,tofd_factor,                                 &
                          u10(i),v10(i),th2(i),t2(i),q2(i),flhc(i),flqc(i),qgh(i),         &
                          qsfc(i),lh(i),gz1oz0(i),wspd(i),br(i),isfflx,dx(i),              &
                          svp1,svp2,svp3,svpt0,ep1,ep2,                                    &
                          karman,p1000mb,lakemask(i),                                      &
                          shalwater_z0,water_depth(i),                                     &
                          has_isftcflx,l_isftcflx,has_iz0tlnd,l_iz0tlnd,                   &
                          has_scm_force_flux,l_scm_force_flux,                             &
                          has_ustm,s_ustm,has_ckcd,s_ck,s_cka,s_cd,s_cda)

    if(has_ustm) ustm(i) = s_ustm
    if(has_ckcd) then
       ck(i)  = s_ck
       cka(i) = s_cka
       cd(i)  = s_cd
       cda(i) = s_cda
    endif
 enddo

 errmsg = 'sf_sfclayrev_run OK'
 errflg = 0

 end subroutine sf_sfclayrev_run

!=================================================================================================================
!--- One surface-layer column.  Device-callable (`!$acc routine seq`); see the note in
!--- sf_sfclayrev_run above for why the i loops were removed.  All arguments are scalars.
!--- has_isftcflx / has_iz0tlnd / has_scm_force_flux / has_ustm / has_ckcd replace the
!--- present() tests of the original, which cannot be evaluated on the device.
 subroutine sf_sfclayrev_col(ux,vx,t1d,qv1d,p1d,dz8w1d,                &
                             cp,g,rovcp,r,xlv,psfcpa,chs,chs2,cqs2,    &
                             cpm,pblh,rmol,znt,ust,mavail,zol,mol,     &
                             regime,psim,psih,fm,fh,                   &
                             xland,hfx,qfx,tsk,                        &
                             varf,if_kim_tofd,tofd_factor,             &
                             u10,v10,th2,t2,q2,flhc,flqc,qgh,          &
                             qsfc,lh,gz1oz0,wspd,br,isfflx,dx,         &
                             svp1,svp2,svp3,svpt0,ep1,ep2,             &
                             karman,p1000mb,lakemask,                  &
                             shalwater_z0,water_depth,                 &
                             has_isftcflx,isftcflx,                    &
                             has_iz0tlnd,iz0tlnd,                      &
                             has_scm_force_flux,scm_force_flux,        &
                             has_ustm,ustm,                            &
                             has_ckcd,ck,cka,cd,cda                    &
                            )
!=================================================================================================================
!$acc routine seq

!--- input arguments:
 logical,intent(in):: isfflx
 logical,intent(in):: if_kim_tofd
 logical,intent(in):: shalwater_z0
 logical,intent(in):: scm_force_flux
 logical,intent(in):: has_isftcflx,has_iz0tlnd,has_scm_force_flux,has_ustm,has_ckcd

 integer,intent(in):: isftcflx,iz0tlnd

 real(kind=kind_phys),intent(in):: svp1,svp2,svp3,svpt0
 real(kind=kind_phys),intent(in):: ep1,ep2,karman
 real(kind=kind_phys),intent(in):: p1000mb
 real(kind=kind_phys),intent(in):: cp,g,rovcp,r,xlv
 real(kind=kind_phys),intent(in):: tofd_factor

 real(kind=kind_phys),intent(in):: mavail,pblh,psfcpa,tsk,xland,lakemask,water_depth
 real(kind=kind_phys),intent(in):: dx,dz8w1d,varf,ux,vx,qv1d,p1d,t1d

!--- output arguments:
 real(kind=kind_phys),intent(out):: u10,v10,th2,t2,q2
!--- lh and ck/cka/cd/cda are assigned only on some branches (as in the original array
!--- version), so they must not be declared intent(out):
 real(kind=kind_phys),intent(inout):: lh
 real(kind=kind_phys),intent(inout):: ck,cka,cd,cda

!--- inout arguments:
 real(kind=kind_phys),intent(inout):: regime,hfx,qfx,qsfc,mol,rmol,gz1oz0,wspd,br, &
                                      psim,psih,fm,fh,znt,zol,ust,cpm,chs2,cqs2,   &
                                      chs,flhc,flqc,qgh
 real(kind=kind_phys),intent(inout):: ustm

!--- local variables:
 real(kind=kind_phys),parameter:: xka = 2.4e-5
 real(kind=kind_phys),parameter:: prt = 1.
 real(kind=kind_phys),parameter:: salinity_factor = 0.98

 real(kind=kind_phys):: pl,thcon,tvcon,e1
 real(kind=kind_phys):: zl,tskv,dthvdz,dthvm,vconv,zol2,zol10
 real(kind=kind_phys):: dtg,psix,dtthx,psix10,psit,psit2,psiq,psiq2,psiq10
 real(kind=kind_phys):: fluxc,vsgd,z0q,visc,restar,czil,gz0ozq,gz0ozt
 real(kind=kind_phys):: zw,zn1,zn2
 real(kind=kind_phys):: zolzz,zol0
 real(kind=kind_phys):: zl2,zl10,z0t

!--- the 26 (its:ite) automatics of the original, now thread-local scalars:
 real(kind=kind_phys):: za,thvx,zqkl,zqklp1,thx,qx,psih2,psim2,psih10,psim10, &
                        denomq,denomq2,denomt2,wspdi,gz2oz0,gz10oz0,rhox,     &
                        govrth,tgdsa,scr3,scr4,thgb,psfc
 real(kind=kind_phys):: pq,pq2,pq10,cf
 real(kind=kind_phys):: zf, fri, ff, dx_factor
!
    cf = 0.
!-----------------------------------------------------------------------------------------------------------------

!PSFC cb
    psfc=psfcpa/1000.
!
!----CONVERT GROUND TEMPERATURE TO POTENTIAL TEMPERATURE:
!
    tgdsa=tsk
!PSFC cb
!   thgb=tsk*(100./psfc)**rovcp
    thgb=tsk*(p1000mb/psfcpa)**rovcp
!
!-----DECOUPLE FLUX-FORM VARIABLES TO GIVE U,V,T,THETA,THETA-VIR.,
!     T-VIR., QV, AND QC AT CROSS POINTS AND AT KTAU-1.
!
!     *** NOTE ***
!         THE BOUNDARY WINDS MAY NOT BE ADEQUATELY AFFECTED BY FRICTION,
!         SO USE ONLY INTERIOR VALUES OF UX AND VX TO CALCULATE
!         TENDENCIES.
!

!.....SCR3 STORE TEMPERATURE,
!     SCR4 STORE VIRTUAL TEMPERATURE.

!PL cb
    pl=p1d/1000.
    scr3=t1d
!   thcon=(100./pl)**rovcp
    thcon=(p1000mb*0.001/pl)**rovcp
    thx=scr3*thcon
    scr4=scr3
    thvx=thx
    qx=0.
!
    qgh=0.
    flhc=0.
    flqc=0.
    cpm=cp
!
!if(idry.eq.1)goto 80
    qx=qv1d
    tvcon=(1.+ep1*qx)
    thvx=thx*tvcon
    scr4=scr3*tvcon
!
    e1=svp1*exp(svp2*(tgdsa-svpt0)/(tgdsa-svp3))
    !the saturation vapor pressure for salty water is on average 2% lower
    if(xland.gt.1.5 .and. lakemask.eq.0.) e1=e1*salinity_factor
    !for land points qsfc can come from previous time step
    if(xland.gt.1.5.or.qsfc.le.0.0)qsfc=ep2*e1/(psfc-e1)
!QGH CHANGED TO USE LOWEST-LEVEL AIR TEMP CONSISTENT WITH MYJSFC CHANGE
!Q2SAT = QGH IN LSM
    e1=svp1*exp(svp2*(t1d-svpt0)/(t1d-svp3))
    pl=p1d/1000.
    qgh=ep2*e1/(pl-e1)
    cpm=cp*(1.+0.8*qx)

!-----COMPUTE THE HEIGHT OF FULL- AND HALF-SIGMA LEVELS ABOVE GROUND
!     LEVEL, AND THE LAYER THICKNESSES.

    zqklp1=0.
    rhox=psfc*1000./(r*scr4)
!
    zqkl=dz8w1d+zqklp1
!
    za=0.5*(zqkl+zqklp1)
!
    govrth=g/thx

!-----CALCULATE BULK RICHARDSON NO. OF SURFACE LAYER, ACCORDING TO
!     AKB(1976), EQ(12).
    gz1oz0=alog((za+znt)/znt)   ! log((z+z0)/z0)
    gz2oz0=alog((2.+znt)/znt)      ! log((2+z0)/z0)
    gz10oz0=alog((10.+znt)/znt)    ! log((10+z0)z0)
    if((xland-1.5).ge.0)then
       zl=znt
    else
       zl=0.01
    endif
    wspd=sqrt(ux*ux+vx*vx)

    tskv=thgb*(1.+ep1*qsfc)
    dthvdz=(thvx-tskv)
!-----CONVECTIVE VELOCITY SCALE VC AND SUBGRID-SCALE VELOCITY VSG
!     FOLLOWING BELJAARS (1994, QJRMS) AND MAHRT AND SUN (1995, MWR)
!                         ... HONG AUG. 2001
!
!   vconv = 0.25*sqrt(g/tskv*pblh*dthvm)
!   USE BELJAARS OVER LAND, OLD MM5 (WYNGAARD) FORMULA OVER WATER
    if(xland.lt.1.5) then
       fluxc = max(hfx/rhox/cp                    &
             + ep1*tskv*qfx/rhox,0.)
       vconv = vconvc*(g/tgdsa*pblh*fluxc)**.33
    else
       if(-dthvdz.ge.0)then
          dthvm=-dthvdz
       else
          dthvm=0.
       endif
!      vconv = 2.*sqrt(dthvm)
! V3.7: REDUCING CONTRIBUTION IN CALM CONDITIONS
       vconv = sqrt(dthvm)
    endif
! MAHRT AND SUN LOW-RES CORRECTION
    vsgd = 0.32 * (max(dx/5000.-1.,0.))**.33
    wspd=sqrt(wspd*wspd+vconv*vconv+vsgd*vsgd)
    wspd=amax1(wspd,0.1)
    br=govrth*za*dthvdz/(wspd*wspd)
!-----IF PREVIOUSLY UNSTABLE, DO NOT LET INTO REGIMES 1 AND 2
    if(mol.lt.0.)br=amin1(br,0.0)
    rmol=-govrth*dthvdz*za*karman

!
!-----DIAGNOSE BASIC PARAMETERS FOR THE APPROPRIATED STABILITY CLASS:
!
!
!     THE STABILITY CLASSES ARE DETERMINED BY BR (BULK RICHARDSON NO.)
!     AND HOL (HEIGHT OF PBL/MONIN-OBUKHOV LENGTH).
!
!     CRITERIA FOR THE CLASSES ARE AS FOLLOWS:
!
!        1. BR .GE. 0.0;
!               REPRESENTS NIGHTTIME STABLE CONDITIONS (REGIME=1),
!
!        3. BR .EQ. 0.0
!               REPRESENTS FORCED CONVECTION CONDITIONS (REGIME=3),
!
!        4. BR .LT. 0.0
!               REPRESENTS FREE CONVECTION CONDITIONS (REGIME=4).
!

!
    if(br.gt.0) then
       if(br.gt.250.0) then
          zol=zolri(250.0,za,znt)
       else
          zol=zolri(br,za,znt)
       endif
    endif
!
    if(br.lt.0) then
       if(ust.lt.0.001)then
          zol=br*gz1oz0
       else
          if(br.lt.-250.0) then
             zol=zolri(-250.0,za,znt)
           else
              zol=zolri(br,za,znt)
           endif
       endif
    endif
!
! ... paj: compute integrated similarity functions.
!
    zolzz=zol*(za+znt)/za ! (z+z0/L
    zol10=zol*(10.+znt)/za   ! (10+z0)/L
    zol2=zol*(2.+znt)/za     ! (2+z0)/L
    zol0=zol*znt/za          ! z0/L
    zl2=(2.)/za*zol             ! 2/L
    zl10=(10.)/za*zol           ! 10/L

    if((xland-1.5).lt.0.)then
       zl=(0.01)/za*zol         ! (0.01)/L
    else
       zl=zol0                        ! z0/L
    endif

    if(br.lt.0.)goto 310  ! go to unstable regime (class 4)
    if(br.eq.0.)goto 280  ! go to neutral regime (class 3)
!
!-----CLASS 1; STABLE (NIGHTTIME) CONDITIONS:
!
    regime=1.
!
! ... paj: psim and psih. follows cheng and brutsaert 2005 (cb05).
!
    psim=psim_stable(zolzz)-psim_stable(zol0)
    psih=psih_stable(zolzz)-psih_stable(zol0)
!
    psim10=psim_stable(zol10)-psim_stable(zol0)
    psih10=psih_stable(zol10)-psih_stable(zol0)
!
    psim2=psim_stable(zol2)-psim_stable(zol0)
    psih2=psih_stable(zol2)-psih_stable(zol0)
!
! ... paj: preparations to compute psiq. follows cb05+carlson boland jam 1978.
!
    pq=psih_stable(zol)-psih_stable(zl)
    pq2=psih_stable(zl2)-psih_stable(zl)
    pq10=psih_stable(zl10)-psih_stable(zl)
!
!   1.0 over monin-obukhov length
    rmol=zol/za
!
    goto 320
!
!-----CLASS 3; FORCED CONVECTION:
!
 280 regime=3.
     psim=0.0
     psih=psim
     psim10=0.
     psih10=psim10
     psim2=0.
     psih2=psim2
!
! paj: preparations to compute PSIQ.
!
     pq=psih
     pq2=psih2
     pq10=0.
!
     zol=0.
     rmol = zol/za

     goto 320
!
!-----CLASS 4; FREE CONVECTION:
!
 310 continue
     regime=4.
!
! ... paj: PSIM and PSIH ...
!
     psim=psim_unstable(zolzz)-psim_unstable(zol0)
     psih=psih_unstable(zolzz)-psih_unstable(zol0)
!
     psim10=psim_unstable(zol10)-psim_unstable(zol0)
     psih10=psih_unstable(zol10)-psih_unstable(zol0)
!
     psim2=psim_unstable(zol2)-psim_unstable(zol0)
     psih2=psih_unstable(zol2)-psih_unstable(zol0)
!
! ... paj: preparations to compute PSIQ
!
     pq=psih_unstable(zol)-psih_unstable(zl)
     pq2=psih_unstable(zl2)-psih_unstable(zl)
     pq10=psih_unstable(zl10)-psih_unstable(zl)
!
!-----LIMIT PSIH AND PSIM IN THE CASE OF THIN LAYERS AND HIGH ROUGHNESS
!-----THIS PREVENTS DENOMINATOR IN FLUXES FROM GETTING TOO SMALL
     psih=amin1(psih,0.9*gz1oz0)
     psim=amin1(psim,0.9*gz1oz0)
     psih2=amin1(psih2,0.9*gz2oz0)
     psim10=amin1(psim10,0.9*gz10oz0)
!
! AHW: mods to compute ck, cd
     psih10=amin1(psih10,0.9*gz10oz0)
     rmol = zol/za

 320 continue
!
!-----COMPUTE THE FRICTIONAL VELOCITY:
!     ZA(1982) EQS(2.60),(2.61).
!
    dtg=thx-thgb
    psix=gz1oz0-psim
    psix10=gz10oz0-psim10

!   LOWER LIMIT ADDED TO PREVENT LARGE FLHC IN SOIL MODEL
!   ACTIVATES IN UNSTABLE CONDITIONS WITH THIN LAYERS OR HIGH Z0
!   PSIT=AMAX1(GZ1OZ0-PSIH,2.)
    psit=gz1oz0-psih
    psit2=gz2oz0-psih2
!
    if((xland-1.5).ge.0)then
       zl=znt
    else
       zl=0.01
    endif
!
    psiq=alog(karman*ust*za/xka+za/zl)-pq
    psiq2=alog(karman*ust*2./xka+2./zl)-pq2

! AHW: mods to compute ck, cd
    psiq10=alog(karman*ust*10./xka+10./zl)-pq10

! v3.7: using fairall 2003 to compute z0q and z0t over water:
!       adapted from module_sf_mynn.f
    if((xland-1.5).ge.0.) then
       visc=(1.32+0.009*(scr3-273.15))*1.e-5
       restar=ust*znt/visc
       z0t = (5.5e-5)*(restar**(-0.60))
       z0t = min(z0t,1.0e-4)
       z0t = max(z0t,2.0e-9)
       z0q = z0t

! following paj:
       zolzz=zol*(za+z0t)/za ! (z+z0t)/L
       zol10=zol*(10.+z0t)/za   ! (10+z0t)/L
       zol2=zol*(2.+z0t)/za     ! (2+z0t)/L
       zol0=zol*z0t/za          ! z0t/L
!
       if(zol.gt.0.) then
          psih=psih_stable(zolzz)-psih_stable(zol0)
          psih10=psih_stable(zol10)-psih_stable(zol0)
          psih2=psih_stable(zol2)-psih_stable(zol0)
       else
          if(zol.eq.0) then
             psih=0.
             psih10=0.
             psih2=0.
          else
             psih=psih_unstable(zolzz)-psih_unstable(zol0)
             psih10=psih_unstable(zol10)-psih_unstable(zol0)
             psih2=psih_unstable(zol2)-psih_unstable(zol0)
          endif
       endif
       psit=alog((za+z0t)/z0t)-psih
       psit2=alog((2.+z0t)/z0t)-psih2

       zolzz=zol*(za+z0q)/za    ! (z+z0q)/L
       zol10=zol*(10.+z0q)/za   ! (10+z0q)/L
       zol2=zol*(2.+z0q)/za     ! (2+z0q)/L
       zol0=zol*z0q/za          ! z0q/L
!
       if(zol.gt.0.) then
          psih=psih_stable(zolzz)-psih_stable(zol0)
          psih10=psih_stable(zol10)-psih_stable(zol0)
          psih2=psih_stable(zol2)-psih_stable(zol0)
       else
          if(zol.eq.0) then
             psih=0.
             psih10=0.
             psih2=0.
          else
             psih=psih_unstable(zolzz)-psih_unstable(zol0)
             psih10=psih_unstable(zol10)-psih_unstable(zol0)
             psih2=psih_unstable(zol2)-psih_unstable(zol0)
             endif
          endif
!
          psiq=alog((za+z0q)/z0q)-psih
          psiq2=alog((2.+z0q)/z0q)-psih2
          psiq10=alog((10.+z0q)/z0q)-psih10
       endif

       if(has_isftcflx) then
          if(isftcflx.eq.1 .and. (xland-1.5).ge.0.) then
! v3.1
!            z0q = 1.e-4 + 1.e-3*(max(0.,ust-1.))**2
! hfip1
!            z0q = 0.62*2.0e-5/ust + 1.e-3*(max(0.,ust-1.5))**2
! v3.2
             z0q = 1.e-4
!
! ... paj: recompute psih for z0q
!
          zolzz=zol*(za+z0q)/za ! (z+z0q)/L
          zol10=zol*(10.+z0q)/za   ! (10+z0q)/L
          zol2=zol*(2.+z0q)/za     ! (2+z0q)/L
          zol0=zol*z0q/za          ! z0q/L
!
          if(zol.gt.0.) then
             psih=psih_stable(zolzz)-psih_stable(zol0)
             psih10=psih_stable(zol10)-psih_stable(zol0)
             psih2=psih_stable(zol2)-psih_stable(zol0)
          else
             if(zol.eq.0) then
                psih=0.
                psih10=0.
                psih2=0.
             else
                psih=psih_unstable(zolzz)-psih_unstable(zol0)
                psih10=psih_unstable(zol10)-psih_unstable(zol0)
                psih2=psih_unstable(zol2)-psih_unstable(zol0)
             endif
          endif
!
          psiq=alog((za+z0q)/z0q)-psih
          psit=psiq
          psiq2=alog((2.+z0q)/z0q)-psih2
          psiq10=alog((10.+z0q)/z0q)-psih10
          psit2=psiq2
       endif
       if(isftcflx.eq.2 .and. (xland-1.5).ge.0.) then
! AHW: Garratt formula: Calculate roughness Reynolds number
!        Kinematic viscosity of air (linear approc to
!        temp dependence at sea level)
! GZ0OZT and GZ0OZQ are based off formulas from Brutsaert (1975), which
! Garratt (1992) used with values of k = 0.40, Pr = 0.71, and Sc = 0.60
          visc=(1.32+0.009*(scr3-273.15))*1.e-5
!         visc=1.5e-5
          restar=ust*znt/visc
          gz0ozt=0.40*(7.3*sqrt(sqrt(restar))*sqrt(0.71)-5.)
!
! ... paj: compute psih for z0t for temperature ...
!
          z0t=znt/exp(gz0ozt)
!
          zolzz=zol*(za+z0t)/za ! (z+z0t)/L
          zol10=zol*(10.+z0t)/za   ! (10+z0t)/L
          zol2=zol*(2.+z0t)/za     ! (2+z0t)/L
          zol0=zol*z0t/za          ! z0t/L
!
          if(zol.gt.0.) then
             psih=psih_stable(zolzz)-psih_stable(zol0)
             psih10=psih_stable(zol10)-psih_stable(zol0)
             psih2=psih_stable(zol2)-psih_stable(zol0)
          else
             if(zol.eq.0) then
                psih=0.
                psih10=0.
                psih2=0.
             else
                psih=psih_unstable(zolzz)-psih_unstable(zol0)
                psih10=psih_unstable(zol10)-psih_unstable(zol0)
                psih2=psih_unstable(zol2)-psih_unstable(zol0)
             endif
          endif
!
!         psit=gz1oz0-psih+restar2
!         psit2=gz2oz0-psih2+restar2
          psit=alog((za+z0t)/z0t)-psih
          psit2=alog((2.+z0t)/z0t)-psih2
!
          gz0ozq=0.40*(7.3*sqrt(sqrt(restar))*sqrt(0.60)-5.)
          z0q=znt/exp(gz0ozq)
!
          zolzz=zol*(za+z0q)/za ! (z+z0q)/L
          zol10=zol*(10.+z0q)/za   ! (10+z0q)/L
          zol2=zol*(2.+z0q)/za     ! (2+z0q)/L
          zol0=zol*z0q/za          ! z0q/L
!
          if(zol.gt.0.) then
             psih=psih_stable(zolzz)-psih_stable(zol0)
             psih10=psih_stable(zol10)-psih_stable(zol0)
             psih2=psih_stable(zol2)-psih_stable(zol0)
          else
             if(zol.eq.0) then
                psih=0.
                psih10=0.
                psih2=0.
             else
                psih=psih_unstable(zolzz)-psih_unstable(zol0)
                psih10=psih_unstable(zol10)-psih_unstable(zol0)
                psih2=psih_unstable(zol2)-psih_unstable(zol0)
             endif
          endif
!
          psiq=alog((za+z0q)/z0q)-psih
          psiq2=alog((2.+z0q)/z0q)-psih2
          psiq10=alog((10.+z0q)/z0q)-psih10
!         psiq=gz1oz0-psih+2.28*sqrt(sqrt(restar))-2.
!         psiq2=gz2oz0-psih2+2.28*sqrt(sqrt(restar))-2.
!         psiq10=gz10oz0-psih+2.28*sqrt(sqrt(restar))-2.
       endif
    endif
!
!   option for tofd as in kim model (koo et. al. 2018, koo and hong 2025)
!   24 August 25 (hong@ucar.edu)
!
    if ( (if_kim_tofd) .and. varf.gt.varf_min ) then
      dx_factor = varf/(dx*dx_factor/32000.+7./8.)    ! < about the same at 4 km
      zf    = min( varf*tofd_factor,za )
      fri   = min( max( 1.-br,0. ), 1.)
      ff    = log( ( za + zf) / zf )
      cf = ca_square / (ff*ff) * fri
    else
      cf = 0.
    endif
    if(has_ckcd) then

       ck=(karman/psix10)*(karman/psiq10)
       cka=(karman/psix)*(karman/psiq)
       cd=(karman/psix10)*(karman/psix10) + cf
       cda=(karman/psix)*(karman/psix) + cf
    endif
    if(has_iz0tlnd) then
       if(iz0tlnd.ge.1 .and. (xland-1.5).le.0.) then
          zl=znt
!         CZIL RELATED CHANGES FOR LAND
          visc=(1.32+0.009*(scr3-273.15))*1.e-5
          restar=ust*zl/visc
!         Modify CZIL according to Chen & Zhang, 2009 if iz0tlnd = 1
!         If iz0tlnd = 2, use traditional value

          if(iz0tlnd.eq.1) then
             czil = 10.0 ** ( -0.40 * ( zl / 0.07 ) )
          elseif(iz0tlnd.eq.2) then
             czil = 0.1
          endif
!
! ... paj: compute phish for z0t over land
!
          z0t=znt/exp(czil*karman*sqrt(restar))
!
          zolzz=zol*(za+z0t)/za ! (z+z0t)/L
          zol10=zol*(10.+z0t)/za   ! (10+z0t)/L
          zol2=zol*(2.+z0t)/za     ! (2+z0t)/L
          zol0=zol*z0t/za          ! z0t/L
!
          if(zol.gt.0.) then
             psih=psih_stable(zolzz)-psih_stable(zol0)
             psih10=psih_stable(zol10)-psih_stable(zol0)
             psih2=psih_stable(zol2)-psih_stable(zol0)
          else
             if(zol.eq.0) then
                psih=0.
                psih10=0.
                psih2=0.
             else
                psih=psih_unstable(zolzz)-psih_unstable(zol0)
                psih10=psih_unstable(zol10)-psih_unstable(zol0)
                psih2=psih_unstable(zol2)-psih_unstable(zol0)
             endif
          endif
!
          psiq=alog((za+z0t)/z0t)-psih
          psiq2=alog((2.+z0t)/z0t)-psih2
          psit=psiq
          psit2=psiq2
!
!         psit=gz1oz0-psih+czil*karman*sqrt(restar)
!         psiq=gz1oz0-psih+czil*karman*sqrt(restar)
!         psit2=gz2oz0-psih2+czil*karman*sqrt(restar)
!         psiq2=gz2oz0-psih2+czil*karman*sqrt(restar)
       endif
    endif
! TO PREVENT OSCILLATIONS AVERAGE WITH OLD VALUE
    if ( (if_kim_tofd) .and. (cf.gt.1.e-20) ) then
      ust=0.5*ust+0.5*karman*wspd/psix+0.5*sqrt(cf)*wspd
    else
      ust=0.5*ust+0.5*karman*wspd/psix
    endif
! TKE coupling: compute ust without vconv for use in tke scheme
    wspdi=sqrt(ux*ux+vx*vx)
    if(has_ustm) then
       ustm=0.5*ustm+0.5*karman*wspdi/psix
    endif

    u10=ux*psix10/psix
    v10=vx*psix10/psix
    th2=thgb+dtg*psit2/psit
    q2=qsfc+(qx-qsfc)*psiq2/psiq
    t2 = th2*(psfcpa/p1000mb)**rovcp
!
    if((xland-1.5).lt.0.)then
       ust=amax1(ust,0.001)
    endif
    mol=karman*dtg/psit/prt
    denomq=psiq
    denomq2=psiq2
    denomt2=psit2
    fm=psix
    fh=psit
!

!-----COMPUTE THE SURFACE SENSIBLE AND LATENT HEAT FLUXES:
 if(has_scm_force_flux ) then
    if(scm_force_flux) goto 350
    endif
       qfx=0.
       hfx=0.
 350 continue

 if(.not. isfflx) goto 410

!-----OVER WATER, ALTER ROUGHNESS LENGTH (ZNT) ACCORDING TO WIND (UST).
    if((xland-1.5).ge.0)then
!      znt=czo*ust*ust/g+ozo
       ! PSH - formulation for depth-dependent roughness from
       ! ... Jimenez and Dudhia, 2018
       if(shalwater_z0) then
          znt = depth_dependent_z0(water_depth,znt,ust)
       else
          !Since V3.7 (ref: EC Physics document for Cy36r1)
          znt=czo*ust*ust/g+0.11*1.5e-5/ust
          ! v3.9: add limit as in isftcflx = 1,2
          znt=min(znt,2.85e-3)
       endif
! COARE 3.5 (Edson et al. 2013)
!      czc = 0.0017*wspd-0.005
!      czc = min(czc,0.028)
!      znt=czc*ust*ust/g+0.11*1.5e-5/ust
! AHW: change roughness length, and hence the drag coefficients Ck and Cd
       if(has_isftcflx) then
          if(isftcflx.ne.0) then
!            znt=10.*exp(-9.*ust**(-.3333))
!            znt=10.*exp(-9.5*ust**(-.3333))
!            znt=znt + 0.11*1.5e-5/amax1(ust,0.01)
!            znt=0.011*ust*ust/g+ozo
!            znt=max(znt,3.50e-5)
! AHW 2012:
             zw  = min((ust/1.06)**(0.3),1.0)
             zn1 = 0.011*ust*ust/g + ozo
             zn2 = 10.*exp(-9.5*ust**(-.3333)) + &
                   0.11*1.5e-5/amax1(ust,0.01)
             znt=(1.0-zw) * zn1 + zw * zn2
             znt=min(znt,2.85e-3)
             znt=max(znt,1.27e-7)
          endif
       endif
       zl = znt
    else
       zl = 0.01
    endif
    flqc=rhox*mavail*ust*karman/denomq
!   flqc=rhox*mavail*ust*karman/(   &
!           alog(karman*ust*za/xka+za/zl)-psih)
    dtthx=abs(thx-thgb)
    if(dtthx.gt.1.e-5)then
       flhc=cpm*rhox*ust*mol/(thx-thgb)
    else
       flhc=0.
    endif

!
!-----COMPUTE SURFACE MOIST FLUX:
!
!IF(IDRY.EQ.1)GOTO 390
!
 if(has_scm_force_flux) then
    if(scm_force_flux) goto 405
    endif

       qfx=flqc*(qsfc-qx)
!      qfx=amax1(qfx,0.)
       lh=xlv*qfx

!-----COMPUTE SURFACE HEAT FLUX:
!
       if(xland-1.5.gt.0.)then
          hfx=flhc*(thgb-thx)
       elseif(xland-1.5.lt.0.)then
          hfx=flhc*(thgb-thx)
!         hfx=amax1(hfx,-250.)
       endif

   405 continue

      if((xland-1.5).ge.0)then
         zl=znt
      else
         zl=0.01
      endif
!v3.1.1
!     chs=ust*karman/(alog(karman*ust*za &
!           /xka+za/zl)-psih)
      chs=ust*karman/denomq
!     gz2oz0=alog(2./znt)
!     psim2=-10.*gz2oz0
!     psim2=amax1(psim2,-10.)
!     psih2=psim2
! v3.1.1
!     cqs2=ust*karman/(alog(karman*ust*2.0  &
!            /xka+2.0/zl)-psih2)
!     chs2=ust*karman/(gz2oz0-psih2)
      cqs2=ust*karman/denomq2
         chs2=ust*karman/denomt2

   410 continue

!jdf
!  if(ust.ge.0.1) then
!     rmol=rmol*(-flhc)/(ust*ust*ust)
!  else
!     rmol=rmol*(-flhc)/(0.1*0.1*0.1)
!  endif
!jdf

 end subroutine sf_sfclayrev_col

!=================================================================================================================
 real(kind=kind_phys) function zolri(ri,z,z0)
!$acc routine seq
 real(kind=kind_phys),intent(in):: ri,z,z0

 integer:: iter
 real(kind=kind_phys):: fx1,fx2,x1,x2


 if(ri.lt.0.)then
    x1=-5.
    x2=0.
 else
    x1=0.
    x2=5.
 endif

 fx1=zolri2(x1,ri,z,z0)
 fx2=zolri2(x2,ri,z,z0)
 iter = 0
 do while (abs(x1 - x2) > 0.01)
 if (iter .eq. 10) return
!check added for potential divide by zero (2019/11)
    if(fx1.eq.fx2)return
    if(abs(fx2).lt.abs(fx1))then
       x1=x1-fx1/(fx2-fx1)*(x2-x1)
       fx1=zolri2(x1,ri,z,z0)
       zolri=x1
    else
       x2=x2-fx2/(fx2-fx1)*(x2-x1)
       fx2=zolri2(x2,ri,z,z0)
       zolri=x2
    endif
    iter = iter + 1
 enddo

 return
 end function zolri

!=================================================================================================================
 real(kind=kind_phys) function zolri2(zol2,ri2,z,z0)
!$acc routine seq
 real(kind=kind_phys),intent(in):: ri2,z,z0
 real(kind=kind_phys),intent(inout):: zol2
 real(kind=kind_phys):: psih2,psix2,zol20,zol3

 if(zol2*ri2 .lt. 0.)zol2=0.  ! limit zol2 - must be same sign as ri2

 zol20=zol2*z0/z ! z0/L
 zol3=zol2+zol20 ! (z+z0)/L

 if(ri2.lt.0) then
    psix2=log((z+z0)/z0)-(psim_unstable(zol3)-psim_unstable(zol20))
    psih2=log((z+z0)/z0)-(psih_unstable(zol3)-psih_unstable(zol20))
 else
    psix2=log((z+z0)/z0)-(psim_stable(zol3)-psim_stable(zol20))
    psih2=log((z+z0)/z0)-(psih_stable(zol3)-psih_stable(zol20))
 endif

 zolri2=zol2*psih2/psix2**2-ri2

 return
 end function zolri2

!=================================================================================================================
!
! ... integrated similarity functions ...
!
 real(kind=kind_phys) function psim_stable_full(zolf)
!$acc routine seq
 real(kind=kind_phys),intent(in):: zolf
 psim_stable_full=-6.1*log(zolf+(1+zolf**2.5)**(1./2.5))

 return
 end function psim_stable_full

!=================================================================================================================
 real(kind=kind_phys) function psih_stable_full(zolf)
!$acc routine seq
 real(kind=kind_phys),intent(in):: zolf
 psih_stable_full=-5.3*log(zolf+(1+zolf**1.1)**(1./1.1))

 return
 end function psih_stable_full

!=================================================================================================================
 real(kind=kind_phys) function psim_unstable_full(zolf)
!$acc routine seq
 real(kind=kind_phys),intent(in):: zolf
 real(kind=kind_phys):: psimc,psimk,x,y,ym
 x=(1.-16.*zolf)**.25
 psimk=2*ALOG(0.5*(1+X))+ALOG(0.5*(1+X*X))-2.*ATAN(X)+2.*ATAN(1.)

 ym=(1.-10.*zolf)**0.33
 psimc=(3./2.)*log((ym**2.+ym+1.)/3.)-sqrt(3.)*ATAN((2.*ym+1)/sqrt(3.))+4.*ATAN(1.)/sqrt(3.)

 psim_unstable_full=(psimk+zolf**2*(psimc))/(1+zolf**2.)

 return
 end function psim_unstable_full

!=================================================================================================================
 real(kind=kind_phys) function psih_unstable_full(zolf)
!$acc routine seq
 real(kind=kind_phys),intent(in):: zolf
 real(kind=kind_phys):: psihc,psihk,y,yh
 y=(1.-16.*zolf)**.5
 psihk=2.*log((1+y)/2.)

 yh=(1.-34.*zolf)**0.33
 psihc=(3./2.)*log((yh**2.+yh+1.)/3.)-sqrt(3.)*ATAN((2.*yh+1)/sqrt(3.))+4.*ATAN(1.)/sqrt(3.)

 psih_unstable_full=(psihk+zolf**2*(psihc))/(1+zolf**2.)

 return
 end function psih_unstable_full

!=================================================================================================================
! ... look-up table functions ...
 real(kind=kind_phys) function psim_stable(zolf)
!$acc routine seq
 real(kind=kind_phys),intent(in):: zolf
 integer:: nzol
 real(kind=kind_phys):: rzol
 nzol = int(zolf*100.)
 rzol = zolf*100. - nzol
 if(nzol+1 .lt. 1000)then
    psim_stable = psim_stab(nzol) + rzol*(psim_stab(nzol+1)-psim_stab(nzol))
 else
    psim_stable = psim_stable_full(zolf)
 endif

 return
 end function psim_stable

!=================================================================================================================
 real(kind=kind_phys) function psih_stable(zolf)
!$acc routine seq
 real(kind=kind_phys),intent(in):: zolf
 integer:: nzol
 real(kind=kind_phys):: rzol
 nzol = int(zolf*100.)
 rzol = zolf*100. - nzol
 if(nzol+1 .lt. 1000)then
    psih_stable = psih_stab(nzol) + rzol*(psih_stab(nzol+1)-psih_stab(nzol))
 else
    psih_stable = psih_stable_full(zolf)
 endif

 return
 end function psih_stable

!=================================================================================================================
 real(kind=kind_phys) function psim_unstable(zolf)
!$acc routine seq
 real(kind=kind_phys),intent(in):: zolf
 integer:: nzol
 real(kind=kind_phys):: rzol
 nzol = int(-zolf*100.)
 rzol = -zolf*100. - nzol
 if(nzol+1 .lt. 1000)then
    psim_unstable = psim_unstab(nzol) + rzol*(psim_unstab(nzol+1)-psim_unstab(nzol))
 else
    psim_unstable = psim_unstable_full(zolf)
 endif

 return
 end function psim_unstable

!=================================================================================================================
 real(kind=kind_phys) function psih_unstable(zolf)
!$acc routine seq
 real(kind=kind_phys),intent(in):: zolf
 integer:: nzol
 real(kind=kind_phys):: rzol
 nzol = int(-zolf*100.)
 rzol = -zolf*100. - nzol
 if(nzol+1 .lt. 1000)then
    psih_unstable = psih_unstab(nzol) + rzol*(psih_unstab(nzol+1)-psih_unstab(nzol))
 else
    psih_unstable = psih_unstable_full(zolf)
 endif

 return
 end function psih_unstable

!=================================================================================================================
 real(kind=kind_phys) function depth_dependent_z0(water_depth,z0,ust)
!$acc routine seq
 real(kind=kind_phys),intent(in):: water_depth,z0,ust
 real(kind=kind_phys):: depth_b
 real(kind=kind_phys):: effective_depth
 if(water_depth .lt. 10.0) then
    effective_depth = 10.0
 elseif(water_depth .gt. 100.0) then
    effective_depth = 100.0
 else
    effective_depth = water_depth
 endif
 
 depth_b = 1 / 30.0 * log (1260.0 / effective_depth)
 depth_dependent_z0 = exp((2.7 * ust - 1.8 / depth_b) / (ust + 0.17 / depth_b) )
 depth_dependent_z0 = MIN(depth_dependent_z0,0.1)

 return
 end function depth_dependent_z0

!=================================================================================================================
 end module sf_sfclayrev
!=================================================================================================================
