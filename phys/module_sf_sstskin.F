!WRF:MODEL_LAYER:PHYSICS
!
MODULE module_sf_sstskin

CONTAINS

   SUBROUTINE sst_skin_update(xland,glw,gsw,hfx,qfx,tsk,ust,emiss,  &
                dtw1,sstsk,dt,stbolt,                                &
                ids, ide, jds, jde, kds, kde,                       &
                ims, ime, jms, jme, kms, kme,                       &
                its, ite, jts, jte, kts, kte                       )


   USE module_wrf_error
   IMPLICIT NONE


!---------------------------------------------------------------------
   INTEGER , INTENT(IN)           :: ids, ide, jds, jde, kds, kde,   &
                                     ims, ime, jms, jme, kms, kme,   &
                                     its, ite, jts, jte, kts, kte


   REAL,     DIMENSION( ims:ime , jms:jme ) , INTENT(IN   ) :: xland, glw, gsw
   REAL,     DIMENSION( ims:ime , jms:jme ) , INTENT(IN   ) :: hfx, qfx, tsk
   REAL,     DIMENSION( ims:ime , jms:jme ) , INTENT(IN   ) :: ust, emiss
   REAL,     DIMENSION( ims:ime , jms:jme ) , INTENT(INOUT  ) :: dtw1         ! warm temp difference (C)
   REAL,     DIMENSION( ims:ime , jms:jme ) , INTENT(INOUT  ) :: sstsk        ! skin sst (K)
   REAL,                                      INTENT(IN )   ::   DT           ! model time step
   REAL,                                      INTENT(IN )   ::   STBOLT       ! Stefan-Boltzmann constant (W/m^2/K^4)
!---------------------------------------------------------------------
! Local
   REAL :: lw, sw, q, qn, zeta, dep, dtw3
   REAL :: fs, con1, con2, con3, con4, con5, zlan, q2, ts, phi, qn1
   REAL :: usw, qo, swo, us, tb, dtc, dtw, alw, dtwo, delt, f1
   INTEGER :: i, j, k
!---------------------------------------------------------------------
   INTEGER , PARAMETER :: n=1152
   REAL , PARAMETER :: z1=3.,an=.3,zk=.4,rho=1.2,rhow=1025.,cw=4190.
   REAL , PARAMETER :: g=9.8,znuw=1.e-6,zkw=1.4e-7,sdate=1201.6667
!     parameter(g=9.8,delt=900.,znuw=1.e-6,zkw=1.4e-7)
!
!     Input arguments
!     (all fluxes are positive downwards)
!     real qo      ! LH + SH + LW (W/m^2), + down
!     real swo      ! Net shortwave flux (W/m^2), + down
!     real u       ! Wind speed (m/s)
!     real us      ! Atmospheric friction velocity (m/s)
!     real tb      ! Bulk temperature (deg C)
!     real dtwo    ! Warm layer temp. diff. from previous time (deg C)
!     Local variables
!     real lw
!     real sw
!     real q       ! LH + SH + LW
!     real qn      ! Q + R_s - R(-d)
!     real zeta    ! -z / L
!     real dep     ! Skin layer depth (m)
!     real dtw3
!     Output variables
!     real dtw     ! Warm layer temp. diff. (deg C)
!     real dtc     ! Cool skin temp. diff. (deg C)
!     real ts      ! Skin temperature (deg C)
!      q=lh+sh+lwo
!
!=================================================================================================
!  GPU PORT (2026-09-15).  sst_skin_update is point-local: every (i,j) reads only its own
!  column of glw/gsw/hfx/qfx/tsk/ust/emiss/xland and read-modify-writes only its own dtw1 and
!  sstsk.  There is no k dimension, no halo and no cross-point dependence, so the whole scheme
!  is one collapse(2) kernel.  The arithmetic below is untouched.
!
!  Two changes, both provably output-neutral:
!
!  (a) skinmax / skinmin are GONE.  They accumulated amax1/amin1 over the tile, but their only
!      consumer was the commented-out `print` that used to sit after the nest -- they were
!      never returned, never stored and never read.  They were also the ONLY sequential
!      dependence in the nest; leaving them would have forced reduction(max:)/reduction(min:)
!      clauses on a quantity nothing uses.  Deleting them changes no output.
!
!  (b) the nest is now j-outer / i-inner (it was i-outer / j-inner).  With no cross-point
!      dependence this is a pure loop interchange, and it matches the project's collapse(2)
!      convention so the fastest-varying index is the contiguous one.
!
!  Every local is listed in private() explicitly rather than relying on the compiler's
!  assigned-before-read analysis.  lw and dtw3 are declared but dead in the original and are
!  not referenced here.
!=================================================================================================
      !$acc parallel loop gang vector collapse(2)                                              &
      !$acc   private(qo,swo,us,tb,dtwo,delt,q,sw,f1,dtc,alw,con4,usw,con5,q2,zlan,dep,fs,     &
      !$acc           con1,con2,qn,qn1,zeta,phi,con3,dtw,ts)
      do j=jts,jte
      do i=its,ite
!
      if(xland(i,j).ge.1.5) then
      qo=glw(i,j)-emiss(i,j)*stbolt*(sstsk(i,j)**4)-2.5e6*qfx(i,j)-hfx(i,j)
      swo=gsw(i,j)
      us=MAX(ust(i,j), 0.01)
      tb=tsk(i,j)-273.15
      dtwo=dtw1(i,j)
      delt=dt
!
      q=qo/(rhow*cw)
      sw=swo/(rhow*cw)
! TEMPORARY KLUDGE
!     f1=1.-0.28*exp(-71.5*z1)-0.27*exp(-2.8*z1)-0.45*exp(-0.07*z1)
      f1=1.                   -0.27*exp(-2.8*z1)-0.45*exp(-0.07*z1)
! cool skin
      dtc=0.0
! tb in C
      alw=1.e-5*max(tb,1.)
      con4=16.*g*alw*znuw**3/zkw**2
      usw=sqrt(rho/rhow)*us
      con5=con4/usw**4
! otherwise, iterations would be needed for the computation of fs
! iteration impact is less than 0.03C
      q2=max(1./(rhow*cw),-q)
      zlan=6./(1.+(con5*q2)**0.75)**0.333
      dep=zlan*znuw/usw                    ! skin layer depth (m)
      fs=0.065+11.*dep-(6.6e-5/dep)*(1.-exp(-dep/8.e-4))
      fs=max(fs,0.01)          ! fract. of solar rad. absorbed in sublayer
      dtc=dep*(q+sw*fs)/zkw            ! cool skin temp. diff (deg C)
      dtc=min(dtc,0.)
! warm layer (X. Zeng)
      dtw=0.0
! tb in C
      alw=1.e-5*max(tb,1.)
      con1=sqrt(5.*z1*g*alw/an)
      con2=zk*g*alw
      qn=q+sw*f1
      usw=sqrt(rho/rhow)*us
!  does not change when qn is positive
      if(dtwo.gt.0..and.qn.lt.0.) then
         qn1=sqrt(dtwo)*usw**2/con1
         qn=max(qn,qn1)
      endif
      zeta=z1*con2*qn/usw**3
      if(zeta.gt.0.) then
         phi=1.+5.*zeta
      else
         phi=1./sqrt(1.-16.*zeta)
      endif
      con3=zk*usw/(z1*phi)
! use all SW flux
      dtw=(dtwo+(an+1.)/an*(q+sw*f1)*                             &
                          delt/z1)/(1.+(an+1.)*con3*delt)
      dtw=max(0.,dtw)
      dtwo=dtw
      ts = tb + dtw + dtc
!
      sstsk(i,j)=ts+273.15      ! convert ts (in C) to sstsk (in K)
      dtw1(i,j)=dtw              ! dtw always in C
      endif
!
      end do
      end do
!
      return

   END SUBROUTINE sst_skin_update


END MODULE module_sf_sstskin
