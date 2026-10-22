MODULE module_channel_routing
#ifdef MPP_LAND
use module_mpp_land
use MODULE_mpp_ReachLS, only : updatelinkv,                   &
                               ReachLS_write_io, gbcastvalue, &
                               gbcastreal2,      linkls_s,    &
                               gbcastReal2_2col   ! phase 49 (H5CHAN)


use module_reservoir, only: reservoir
use module_RT_data, only: rt_domain
use module_hydro_stop, only: HYDRO_stop

use iso_fortran_env, only: int64

#endif
implicit none

#if defined(MPP_LAND) && !defined(HYDRO_D)
! phase 49 (H5CHAN): device-path state and scratch for channel routing. ALLOCATE = managed memory under
! -gpu=mem:managed; kernels only see these as explicit-shape dummy arguments. States: 0 = not checked,
! 1 = device path, -1 = host path (decided once, collectively, see chn_diff_ready / chn_reach_ready).
integer, private, save :: chd_diff_state = 0, chd_reach_state = 0, chd_rsl_state = 0, chd_lat_state = 0
integer, private, save :: chd_nlkn = 0, chd_nlki = 0, chd_nres = 0
real,    allocatable, dimension(:),     private, save :: chd_hlt, chd_cvt, chd_cd, chd_qsum, chd_tmpq
real*8,  allocatable, dimension(:),     private, save :: chd_qsum8, chd_qllake8, chd_qlakei8, chd_lql8
real,    allocatable, dimension(:,:),   private, save :: chd_gq
real,    allocatable, dimension(:,:,:), private, save :: chd_g4
real*8,  allocatable, dimension(:,:,:), private, save :: chd_g8
integer, allocatable, dimension(:),     private, save :: chd_to_ptr, chd_to_idx, chd_fr_ptr, chd_fr_idx
integer, allocatable, dimension(:),     private, save :: chd_lkn, chd_lki, chd_res
integer, allocatable, dimension(:),     private, save :: chd_la_ptr, chd_la_idx, chd_la_typ
! lakes (H6LAKE interface): device-path copies of the drive_CHANNEL automatics QLAKEIP, QLLAKE (QLLAKE8,
! QLAKEI8 above) as persistent managed allocatables; chd_err = error flag of the serial reservoir kernel.
real,    allocatable, dimension(:),     private, save :: chd_qlakeip, chd_qllake
real,    allocatable, dimension(:),     private, save :: chd_qlph   ! qloss placeholder (rt_domain%qloss exists only for channel_option 2)
integer, allocatable, dimension(:),     private, save :: chd_err
integer, private, save :: chd_resdev_state = 0   ! reach reservoirs: 1 device (level pool), -1 host loop
#endif

contains

! ------------------------------------------------
!   FUNCTION MUSKING
! ------------------------------------------------
real function MUSKING(idx,qup,quc,qdp,dt,Km,X)

implicit none

!--local variables
real    :: C1, C2, C3
real    :: Km         !K travel time in hrs in reach
real    :: X          !weighting factors 0<=X<=0.5
real    :: dt         !routing period in hrs
real    :: avgbf      !average base flow for initial condition
real    :: qup        !inflow from previous timestep
real    :: quc        !inflow  of current timestep
real    :: qdp        !outflow of previous timestep
real    :: dth        !timestep in hours
integer :: idx        ! index

dth = dt/3600.    !hours in timestep
C1 = (dth - 2.0 *Km*X)/(2.0*Km*(1.0-X)+dth)
C2 = (dth+2.0*Km*X)/(2.0*Km*(1.0-X)+dth)
C3 = (2.0*Km*(1.0-X)-dth)/(2.0*Km*(1.0-X)+dth)
MUSKING = (C1*quc)+(C2*qup)+(C3*qdp)

! ----------------------------------------------------------------
end function MUSKING
! ----------------------------------------------------------------


! ------------------------------------------------
!   FUNCTION Diffusive wave
! ------------------------------------------------
real function DIFFUSION(nod,z1,z20,h1,h2,dx,n, &
     Bw, Cs)
implicit none
!-- channel geometry and characteristics
real    :: Bw         !-bottom width (meters)
real    :: Cs         !-Channel side slope slope
real    :: dx         !-channel lngth (m)
real,intent(in)    :: n          !-mannings coefficient
real    :: R          !-Hydraulic radius
real    :: AREA       !- wetted area
real    :: h1,h2      !-tmp height variables
real    :: z1,z2      !-z1 is 'from', z2 is 'to' elevations
real    :: z          !-channel side distance
real    :: w          !-upstream weight
real    :: Ku,Kd      !-upstream and downstream conveyance
real    :: Kf         !-final face conveyance
real    :: Sf         !-friction slope
real    :: sgn        !-0 or 1
integer :: nod         !- node
real ::  z20, dzx

! added by Wei Yu for bad data.

dzx = (z1 - z20)/dx
if(dzx .lt. 0.002) then
   z2 = z1 - dx*0.002
else
   z2 = z20
endif
!end

if (n.le.0.0.or.Cs.le.0.or.Bw.le.0) then
   print *, "Error in Diffusion function ->channel coefficients"
   print *, "nod, n, Cs, Bw", nod, n, Cs, Bw
   call hydro_stop("In DIFFUSION() - Error channel coefficients.")
endif

!        Sf = ((z1+h1)-(z2+h2))/dx  !-- compute the friction slope
!if(z1 .eq. z2) then
! Sf = ((z1-(z2-0.01))+(h1-h2))/dx  !-- compute the friction slope
!else
!         Sf = ((z1-z2)+(h1-h2))/dx  !-- compute the friction slope
!endif

!modifieed by Wei Yu for false geography data
if(abs(z1-z2) .gt. 1.0E5) then
#ifdef HYDRO_D
   print*, "WARNING: huge slope rest to 0 for channel grid.", z1,z2
#endif
   Sf = ((h1-h2))/dx  !-- compute the friction slope
else
   Sf = ((z1-z2)+(h1-h2))/dx  !-- compute the friction slope
endif
!end  modfication

sgn = SGNf(Sf)             !-- establish sign

w = 0.5*(sgn + 1.)         !-- compute upstream or downstream weighting

z = 1.0/Cs                   !--channel side distance (m)
R = ((Bw + z*h1)*h1) / (Bw+ 2.0*h1*sqrt(1.0 + z*z)) !-- Hyd Radius
AREA = (Bw + z*h1)*h1        !-- Flow area
Ku = (1.0/n)*(R**(2./3.))*AREA     !-- convenyance

R = ((Bw + z*h2)*h2)/(Bw + 2.0*h2*sqrt(1.0 + z*z)) !-- Hyd Radius
AREA = (Bw + z*h2)*h2        !-- Flow area
Kd = (1.0/n)*(R**(2.0/3.0))*AREA     !-- convenyance

Kf =  (1.0-w)*Kd + w*Ku      !-- conveyance
DIFFUSION = Kf * sqrt(abs(Sf))*sgn


100 format('z1,z2,h1,h2,kf,Dif, Sf, sgn  ',f8.3,2x,f8.3,2x,f8.4,2x,f8.4,2x,f8.3,2x,f8.3,2x,f8.3,2x,f8.0)

end function DIFFUSION
! ----------------------------------------------------------------

subroutine SUBMUSKINGCUNGE(    &
     qdc, vel, qloss, idx, qup,  quc, &
     qdp, ql,   dt,  So,   dx, &
     n,   Cs,   Bw,  Tw, TwCC, &
     nCC, depth, ChannK        )

#ifdef HYDRO_D
use module_RT_data, only: rt_domain  !! JLM: this is only used in a c3 paramter diagnostic print
#endif

        IMPLICIT NONE

        REAL, intent(IN)       :: dt         ! routing period in  seconds
        REAL, intent(IN)       :: qup        ! flow upstream previous timestep
        REAL, intent(IN)       :: quc        ! flow upstream current timestep
        REAL, intent(IN)       :: qdp        ! flow downstream previous timestep
        REAL, intent(INOUT)    :: qdc        ! flow downstream current timestep
        REAL, intent(IN)       :: ql         ! lateral inflow through reach (m^3/sec)
        REAL, intent(IN)       :: Bw         ! bottom width (meters)
        REAL, intent(IN)       :: Tw         ! top width before bankfull (meters)
        REAL, intent(IN)       :: TwCC       ! top width of Compund (meters)
        REAL, intent(IN)       :: nCC        ! mannings of compund
        REAL, intent(IN)       :: ChannK     ! Channel conductivity (m/s)
        REAL, intent(IN)       :: Cs         ! Channel side slope slope
        REAL, intent(IN)       :: So         ! Channel bottom slope %
        REAL, intent(IN)       :: dx         ! channel lngth (m)
        REAL, intent(IN)       :: n          ! mannings coefficient
        REAL, intent(INOUT)    :: vel        ! velocity (m/s)
        REAL, intent(INOUT)    :: qloss      ! channel infiltration (m^3/sec)
        integer(kind=int64), intent(IN)    :: idx        ! channel id
        REAL, intent(INOUT)    :: depth      ! depth of flow in channel

!--local variables
        REAL    :: C1, C2, C3, C4
        REAL    :: Km             !K travel time in hrs in reach
        REAL    :: X              !weighting factors 0<=X<=0.5
        REAL    :: Ck             ! wave celerity (m/s)

!-- channel geometry and characteristics, local variables
        REAL    :: Twl            ! top width at simulated flow (m)
        REAL    :: AREA,AREAC     ! Cross sectional area channel and compound m^2
        REAL    :: Z              ! trapezoid distance (m)
        REAL    :: R,RC           ! Hydraulic radius of channel and compound
        REAL    :: WP,WPC         ! wetted perimmeter of channel and compound
        REAL    :: h              ! depth of flow in channel
        REAL    :: h_0,h_1        ! secant method estimates
        REAL    :: bfd            ! bankfull depth (m)
        REAL    :: Qj_0           ! secant method estimates
        REAL    :: Qj             ! intermediate flow estimate
        REAL    :: D,D1           ! diffusion coeff
        REAL    :: dtr            ! required timestep, minutes
        REAL    :: aerror,rerror  ! absolute and relative error
        REAL    :: hp             ! courant, previous height
        INTEGER :: iter, maxiter  ! maximum number of iterations

!-- additional channel infiltration parameters
        REAL    :: WPk        ! KINEROS2 modified wetted perimeter
        REAL    :: modK       ! KINEROS2 constant (set to 0.15, line )

!-- local variables.. needed if channel is sub-divded
        REAL    :: a,b,c,F
        REAL    :: mindepth   !  minimum depth in channel
        INTEGER :: i,tries    !-- channel segment counter

        !TML-- Hard code KINEROS2 Modification Parameter
        !TML-- Set to 0.15, consistent with USDA-ARS
        modK = 0.15

        c = 0.52           !-- coefficnets for finding dx/Ckdt
        b = 1.15
        a = 0.0
        maxiter  = 100
        mindepth = 0.01
        aerror = 0.01
        rerror = 1.0
        tries = 0
        ! phase 49 (H5CHAN) upstream fix: the no-flow branch below reads WPk, D and C4 (qloss) without
        ! setting them (undefined values); give them defined values. Every flowing link sets all three
        ! in the first secant iteration, so results with flow are unchanged.
        WPk = 0.0
        C4 = 0.0
        D = dt

!-------------  locals
        if(Cs .eq. 0.00000000) then
         z = 1.0
        else
         z = 1.0/Cs          !channel side distance (m)
        endif

        if(Bw .gt. Tw) then   !effectively infinite deep bankful
           bfd = Bw/0.00001
        elseif (Bw .eq. Tw) then
          bfd =  Bw/(2.0*z)  !bankfull depth is effectively
        else
          bfd =  (Tw - Bw)/(2.0*z)  !bankfull depth (m)
        endif
        !qC = quc + ql !current upstream in reach

        if (n .le. 0.0 .or. So .le. 0.0 .or. z .le. 0.0 .or. Bw .le. 0.0) then
          print*, "Error in channel coefficients -> Muskingum cunge", n, So, z, Bw
          call hydro_stop("In MUSKINGCUNGE() - Error in channel coefficients")
        end if

!-------------  Secant Method
        depth = max(depth, 0.0)
        h     = (depth * 1.33) + mindepth !1.50 of  depth
        h_0   = (depth * 0.67)            !0.50 of depth

        if(ql .gt. 0.0 .or. qup .gt. 0.0 .or. qdp .gt. 0.0) then  !only solve if there's water to flux

110     continue

        Qj_0  = 0.0                       !- initial flow of lower interval
        iter   = 0

        do while (rerror .gt. 0.01 .and. aerror .ge. mindepth .and. iter .le. maxiter)

           WPC    = 0.0
           AREAC  = 0.0

          !----- lower interval  --------------------

           Twl = Bw + 2.0*z*h_0      !--top surface water width of the channel inflow

            if ( (h_0 .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) ) then !water outside of defined channel
             AREA =  (Bw + bfd * z) * bfd
             AREAC = (TwCC * (h_0 -bfd)) !assume compound component is rect. chan, that's 3 times the Tw
             WP = (Bw + 2.0 * bfd * sqrt(1.0 + z*z))
             WPC = TwCC + (2.0 * (h_0-bfd)) !WPC is 2 times the Tw
             WPk = WP + WPC*MIN((h_0/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod.
             R   = (AREA + AREAC)/(WP +WPC)  ! hydraulic radius
            else
              AREA = (Bw + h_0 * z ) * h_0
              WP = (Bw + 2.0 * h_0 * sqrt(1.0 + z*z))
              WPk = WP*MIN((h_0/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod.
              if(WP .gt. 0.0) then
               R = AREA/ WP
              else
               R = 0.0
              endif

            endif

          if ( (h_0 .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) ) then !water outside of defined channel
            !weight the celerity by the contributing area, and assume that the mannings
            !of the spills is 2x the manning of the channel
                Ck = max(0.0,((sqrt(So)/n)*((5./3.)*R**(2./3.) - &
                ((2./3.)*R**(5./3.)*(2.0*sqrt(1.0 + z*z)/(Bw+2.0*bfd*z))))*AREA &
                + ((sqrt(So)/(nCC))*(5./3.)*(h_0-bfd)**(2./3.))*AREAC)/(AREA+AREAC))
          else
               if(h_0 .gt. 0.0) then
                 Ck = max(0.0,(sqrt(So)/n)*((5./3.)*R**(2./3.) - &
                 ((2./3.)*R**(5./3.)*(2.0*sqrt(1.0 + z*z)/(Bw+2.0*h_0*z)))))
                else
                 Ck = 0.0
                endif
          endif

          if(Ck .gt. 0.000000) then
            Km = max(dt,dx/Ck)
          else
            Km = dt
          endif

          if ( (h_0 .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) .and. (Ck .gt. 0.0) ) then
          !water outside of defined channel
             X = min(0.5,max(0.0,0.5*(1-(Qj_0/(2.0*TwCC*So*Ck*dx)))))
          else
            if(Ck .gt. 0.0) then
              X = min(0.5,max(0.0,0.5*(1-(Qj_0/(2.0*Twl*So*Ck*dx)))))
            else
              X = 0.5
            endif
          endif

           D = (Km*(1.000 - X) + dt/2.0000)              !--seconds
            if(D .eq. 0.0) then
              print *, "FATAL ERROR: D is 0 in MUSKINGCUNGE", Km, X, dt,D
              call hydro_stop("In MUSKINGCUNGE() - D is 0.")
           endif

           C1 =  (Km*X + dt/2.000000)/D
           C2 =  (dt/2.0000 - Km*X)/D
           C3 =  (Km*(1.00000000-X)-dt/2.000000)/D
!          C1 =  max(0.0,min(1.0,1.0-C3))
           if(ChannK .le. 0.0) then ! Disable channel loss for zero ChannK
             C4 =  (ql*dt)/D
           else
             !C4 =  (ql*dt)/D - (ChannK * dx * WPk)  !-- DY & LKR lat inflow + channel loss
             C4 =  ((ql - (ChannK * dx * WPk))*dt)/D  !-- TML: Loss adjusted by dt/D, closes water balance
           endif

           if((WP+WPC) .gt. 0.0) then  !avoid divide by zero
! Another sanity check, prevent channel loss from exceeding flow
             if( (C4 .lt. 0.0) .and. (abs(C4) .gt. (C1*qup)+(C2*quc)+(C3*qdp)) )  then
              C4 = -((C1*qup)+(C2*quc)+(C3*qdp))
             endif
             Qj_0 =  ((C1*qup)+(C2*quc)+(C3*qdp) + C4) - ((1/(((WP*n)+(WPC*nCC))/(WP+WPC))) * &
                    (AREA+AREAC) * (R**(2./3.)) * sqrt(So)) !f0(x)
           endif
!           WPk = WP*MIN((h/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod. This shouldn't be HERE.

           !--upper interval -----------
           WPC    = 0.0
           AREAC  = 0.0

           Twl = Bw + 2.0*z*h                    !--top width of the channel inflow

           if ( (h .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) ) then !water outside of defined channel
             AREA =  (Bw + bfd * z) * bfd
             AREAC = (TwCC * (h-bfd)) !assume compound component is rect. chan, that's 3 times the Tw
             WP = (Bw + 2.0 * bfd * sqrt(1.0 + z*z))
             WPC = TwCC + (2.0*(h-bfd)) !the additional wetted perimeter
             WPk = WP + WPC*MIN((h/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod.
             R   = (AREA + AREAC)/(WP +WPC)
            ! RC  = AREAC/WPC
           else
              AREA = (Bw + h * z ) * h
              WP = (Bw + 2.0 * h * sqrt(1.000000 + z*z))
              WPk = WP*MIN((h/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod.
              if(WP .gt. 0.0) then
               R = AREA/WP
              else
               R = 0.0
              endif
           endif

          if ( (h .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) ) then
          !water outside of defined channel, assumed rectangular, 3x TW and n = 3x
                Ck = max(0.0,((sqrt(So)/n)*((5./3.)*R**(2./3.) - &
                ((2./3.)*R**(5./3.)*(2.0*sqrt(1.0 + z*z)/(Bw + 2.0*bfd*z))))*AREA &
                + ((sqrt(So)/(nCC))*(5./3.)*(h-bfd)**(2./3.))*AREAC)/(AREA+AREAC))
          else
               if(h .gt. 0.0) then !avoid divide by zero
                 Ck = max(0.0,(sqrt(So)/n)*((5./3.)*R**(2./3.) - &
                 ((2./3.)*R**(5./3.)*(2.0 * sqrt(1.0 + z*z)/(Bw + 2.0*h*z)))))
               else
                 Ck = 0.0
               endif
          endif

           if(Ck .gt. 0.0) then
            Km = max(dt,dx/Ck)
           else
            Km = dt
           endif

          if ( (h .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) .and. (Ck .gt. 0.0) ) then
          !water outside of defined channel
            X = min(0.5,max(0.25,0.5*(1-(((C1*qup)+(C2*quc)+(C3*qdp) + C4)/(2.0*TwCC*So*Ck*dx)))))
          else
            if(Ck .gt. 0.0) then
             X = min(0.5,max(0.25,0.5*(1-(((C1*qup)+(C2*quc)+(C3*qdp) + C4)/(2.0*Twl*So*Ck*dx)))))
            else
             X = 0.5
            endif
          endif

           D = (Km*(1 - X) + dt/2)              !--seconds
            if(D .eq. 0.0) then
              print *, "FATAL ERROR: D is 0 in MUSKINGCUNGE", Km, X, dt,D
              call hydro_stop("In MUSKINGCUNGE() - D is 0.")
           endif

           C1 =  (Km*X + dt/2.000000)/D
           C2 =  (dt/2.000000 - Km*X)/D
           C3 =  (Km*(1.000000-X)-dt/2.000000)/D
!          C1 =  max(0.0,min(1.0,1.0-C3)) !! eliminate influence of upstream current
           if(ChannK .le. 0.0) then ! Disable channel loss for zero ChannK
             C4 =  (ql*dt)/D
           else
             !C4 =  (ql*dt)/D  - (ChannK * dx * WPk)  !-- (loss units: m/s * m * m)
             C4 =  ((ql - (ChannK * dx * WPk))*dt)/D  !-- TML: Loss adjusted by dt/D, closes water balance
           endif

           if( (C4 .lt. 0.0) .and. (abs(C4) .gt. (C1*qup)+(C2*quc)+(C3*qdp)))  then
            C4 = -((C1*qup)+(C2*quc)+(C3*qdp))
           endif

           if((WP+WPC) .gt. 0.0) then
            if( (C4 .lt. 0.0) .and. (abs(C4) .gt. (C1*qup)+(C2*quc)+(C3*qdp)))  then
               C4 = -((C1*qup)+(C2*quc)+(C3*qdp))
            endif
            Qj =  ((C1*qup)+(C2*quc)+(C3*qdp) + C4) - ((1.0000000/(((WP*n)+(WPC*nCC))/(WP+WPC))) * &
                    (AREA+AREAC) * (R**(2./3.)) * sqrt(So)) !f(x)
           endif

           if(Qj_0-Qj .ne. 0.0) then
             h_1 = h - ((Qj * (h_0 - h))/(Qj_0 - Qj)) !update h, 3rd estimate
              if(h_1 .lt. 0.0) then
                h_1 = h
              endif
           else
             h_1 = h
           endif

           if(h .gt. 0.0) then
             rerror = abs((h_1 - h)/h) !relative error is new estatimate and 2nd estimate
             aerror = abs(h_1 -h)      !absolute error
           else
             rerror = 0.0
             aerror = 0.9
           endif

!          if(idx .eq. 6276407) then
!            print*, "err,itr,hs", rerror, iter, depth, h_0, h, h_1
!          endif

           h_0  = max(0.0,h)
           h    = max(0.0,h_1)
           iter = iter + 1

           if( h .lt. mindepth) then  ! exit loop if depth is very small
             goto 111
           endif

         end do

!          if(idx .eq.  6276407) then
!            print*, "id,itr,err,h", idx, iter, rerror, h
!          endif

111      continue

         if(iter .ge. maxiter) then

           tries = tries + 1
           if(tries .le. 4) then  ! expand the search space
             h     =  h * 1.33
             h_0   =  h_0 * 0.67
             maxiter = maxiter + 25 !and increase the number of allowable iterations
            goto 110
           endif

           print*, "Musk Cunge WARNING: Failure to converge"
           print*, 'RouteLink index:', idx + linkls_s(my_id+1) - 1
           print*, "id,err,iters,tries", idx, rerror, iter, tries
           print*, "Ck,X,dt,Km",Ck,X,dt,Km
           print*, "So,dx,h",So,dx,h
           print*, "qup,quc,qdp,ql", qup,quc,qdp,ql
           print*, "bfd,Bw,Tw,Twl", bfd,Bw,Tw,Twl
           print*, "Qmc,Qmn", (C1*qup)+(C2*quc)+(C3*qdp) + C4,((1/(((WP*n)+(WPC*nCC))/(WP+WPC))) * &
                    (AREA+AREAC) * (R**(2./3.)) * sqrt(So))
         endif


#ifdef HYDRO_D
      !! Getting information on c3.
      !if(rt_domain(1)%gages(idx + linkls_s(my_id+1) - 1) .ne. rt_domain(1)%gageMiss) then
      !   print*, rt_domain(1)%gages(idx+linkls_s(my_id+1)-1)
!     if(rt_domain(1)%gages(idx) .ne. rt_domain(1)%gageMiss) then
!        print*, rt_domain(1)%gages(idx)
!        print*,'JLM submuskcunge idx, C3, C, D:', idx + linkls_s(my_id+1) - 1, C3, dt/(2*Km), X
!     end if
#endif

!yw added for test
      !DY and LKR Added to update for channel loss
        if(((C1*qup)+(C2*quc)+(C3*qdp) + C4) .lt. 0.0) then
!       MUSKINGCUNGE =  MAX( ( (C1*qup)+(C2*quc) + C4),((C1*qup)+(C3*qdp) + C4) )
           if( (C4 .lt. 0.0) .and. (abs(C4) .gt. (C1*qup)+(C2*quc)+(C3*qdp)) )  then ! channel loss greater than water in chan
             qdc = 0.0
           else
             qdc = MAX( ( (C1*qup)+(C2*quc) + C4),((C1*qup)+(C3*qdp) + C4) )
           endif
        else
!       MUSKINGCUNGE =  ((C1*qup)+(C2*quc)+(C3*qdp) + C4) !-- pg 295 Bedient huber
          qdc =  ((C1*qup)+(C2*quc)+(C3*qdp) + C4) !-- pg 295 Bedient huber

        endif

        Twl = Bw + (2.0*z*h)
        R = (h*(Bw + Twl) / 2.0) / (Bw + 2.0*(((Twl - Bw) / 2.0)**2.0 + h**2)**0.5)
        vel =  (1./n) * (R **(2.0/3.0)) * sqrt(So)  ! average velocity in m/s
        depth = h

      else   ! no flow to route
       qdc = 0.0
       depth = 0.0
     endif

      qloss = (ChannK * dx * WPk) ! TML -- Compute qloss to pass

      !TML:Added print statement to test qlos function;
      !comment out to prevent excessive file sizes when running model
      !print*, "qloss,dx,WP,WPk,depth,ChannK,qdc,ql,dt,D", qloss,dx,WP,WPk,depth,ChannK,qdc,ql,dt,D
      if((qloss*dt)/D > ((ql*dt)/D - C4)) then
         qloss = ql - C4*(D/dt)
         if ((qloss < 0) .and. (ChannK /= 0)) then
            print*, 'WARNING CHANNEL LOSS IS NEGATIVE',qloss
         endif
      endif

! ----------------------------------------------------------------
END SUBROUTINE SUBMUSKINGCUNGE
! ----------------------------------------------------------------

! ------------------------------------------------
!   FUNCTION KINEMATIC
! ------------------------------------------------
	REAL FUNCTION KINEMATIC()

	IMPLICIT NONE

! -------- DECLARATIONS -----------------------

!	REAL, INTENT(OUT), DIMENSION(IXRT,JXRT)	:: OVRGH

        KINEMATIC = 1
!----------------------------------------------------------------
  END FUNCTION KINEMATIC
!----------------------------------------------------------------


! ------------------------------------------------
!   SUBROUTINE drive_CHANNEL
! ------------------------------------------------
! ------------------------------------------------
     Subroutine drive_CHANNEL(did, latval,lonval,KT, IXRT,JXRT, SUBRTSWCRT, &
       QSUBRT, LAKEINFLORT, QSTRMVOLRT, TO_NODE, FROM_NODE, &
       TYPEL, ORDER, MAXORDER, NLINKS, CH_NETLNK, CH_NETRT, CH_LNKRT, &
       LAKE_MSKRT, DT, DTCT, DTRT_CH,MUSK, MUSX, QLINK, &
       QLateral, &
       HLINK, ELRT, CHANLEN, MannN, So, ChSSlp, Bw, Tw, Tw_CC, n_CC,  &
       ChannK, RESHT, HRZAREA, LAKEMAXH, WEIRH, WEIRC, WEIRL, ORIFICEC, ORIFICEA, ORIFICEE, &
       ZELEV, CVOL, NLAKES, QLAKEI, QLAKEO, LAKENODE, &
       dist, QINFLOWBASE, CHANXI, CHANYJ, channel_option, RETDEP_CHAN, &
       NLINKSL, LINKID, node_area, lake_lookup  &
#ifdef MPP_LAND
       , lake_index,link_location,mpp_nlinks,nlinks_index,yw_mpp_nlinks  &
       , LNLINKSL, LLINKID  &
       , gtoNode,toNodeInd,nToNodeInd &
#endif
       , CH_LNKRT_SL &
       ,gwBaseSwCRT, gwHead, qgw_chanrt, gwChanCondSw, gwChanCondConstIn, &
       gwChanCondConstOut, velocity, qloss)


       IMPLICIT NONE

        ! -------- DECLARATIONS ------------------------
        INTEGER, INTENT(IN) :: did, IXRT,JXRT,channel_option
        INTEGER, INTENT(IN) :: NLINKS,NLAKES, NLINKSL
        integer, INTENT(INOUT) :: KT   ! flag of cold start (1) or continue run.
        REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: QSUBRT
        REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: QSTRMVOLRT
        REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: LAKEINFLORT
        REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: ELRT
        REAL, INTENT(IN), DIMENSION(IXRT,JXRT)    :: QINFLOWBASE
        INTEGER(kind=int64), INTENT(IN), DIMENSION(IXRT,JXRT) :: CH_NETLNK

        INTEGER, INTENT(IN), DIMENSION(IXRT,JXRT) :: CH_NETRT
        INTEGER(kind=int64), INTENT(IN), DIMENSION(IXRT,JXRT) :: CH_LNKRT
        INTEGER(kind=int64), INTENT(IN), DIMENSION(IXRT,JXRT) :: CH_LNKRT_SL

       real , dimension(ixrt,jxrt):: latval,lonval

        INTEGER, INTENT(IN), DIMENSION(IXRT,JXRT) :: LAKE_MSKRT
        INTEGER, INTENT(IN), DIMENSION(NLINKS)    :: ORDER, TYPEL !--link
        INTEGER(kind=int64), INTENT(IN), DIMENSION(NLINKS)    :: TO_NODE, FROM_NODE
        INTEGER, INTENT(IN), DIMENSION(NLINKS)    :: CHANXI, CHANYJ
        REAL,    INTENT(IN), DIMENSION(NLINKS)    :: ZELEV  !--elevation of nodes
        REAL, INTENT(INOUT), DIMENSION(NLINKS)    :: CVOL
        REAL, INTENT(IN), DIMENSION(NLINKS)       :: MUSK, MUSX
        REAL, INTENT(IN), DIMENSION(NLINKS)       :: CHANLEN
        REAL, INTENT(IN), DIMENSION(NLINKS)       :: So, MannN
        REAL, INTENT(IN), DIMENSION(NLINKS)       :: ChSSlp,Bw,Tw  !--properties of nodes or links
        REAL, INTENT(IN), DIMENSION(NLINKS)       :: Tw_CC, n_CC  !properties of compund channel
        REAL, INTENT(IN), DIMENSION(NLINKS)       :: ChannK  !--Channel Infiltration
        REAL                                      :: Km, X
        REAL , INTENT(INOUT), DIMENSION(:,:) :: QLINK
        REAL ,  DIMENSION(NLINKS,2) :: tmpQLINK
        REAL , INTENT(INOUT), DIMENSION(NLINKS)   :: HLINK
        REAL, dimension(NLINKS), intent(inout)    :: QLateral !--lateral flow
        REAL, INTENT(IN)                          :: DT    !-- model timestep
        REAL, INTENT(IN)                          :: DTRT_CH  !-- routing timestep
        REAL, INTENT(INOUT)                       :: DTCT
        real                                      :: minDTCT !BF minimum routing timestep
        REAL                                      :: dist(ixrt,jxrt,9)
        REAL                                      :: RETDEP_CHAN
        INTEGER, INTENT(IN)                       :: MAXORDER, SUBRTSWCRT, &
                                                     gwBaseSwCRT, gwChanCondSw
        real, intent(in)                          :: gwChanCondConstIn, gwChanCondConstOut ! aquifer-channel conductivity constant from namelist
        REAL , INTENT(IN), DIMENSION(NLINKS)      :: node_area
        real, dimension(:), INTENT(inout)         :: velocity, qloss


!DJG GW-chan coupling variables...
        REAL, DIMENSION(NLINKS)                   :: dzGwChanHead
        REAL, DIMENSION(NLINKS)                   :: Q_GW_CHAN_FLUX     !DJG !!! Change 'INTENT' to 'OUT' when ready to update groundwater state...
        REAL, DIMENSION(IXRT,JXRT)                :: ZWATTBLRT          !DJG !!! Match with subsfce/gw routing & Change 'INTENT' to 'INOUT' when ready to update groundwater state...
        REAL, INTENT(INOUT), DIMENSION(:,:), allocatable :: gwHead      !DJG !!! groundwater head from Fersch-2d gw implementation...units (m ASL)
        REAL, INTENT(INOUT), DIMENSION(:,:), allocatable :: qgw_chanrt  !DJG !!! Channel-gw flux as used in Fersch 2d gw implementation...units (m^3/s)...Change 'INTENT' to 'OUT' when ready to update groundwater state...



        !-- lake params
        REAL, INTENT(IN), DIMENSION(NLAKES)       :: HRZAREA  !-- horizontal area (km^2)
        REAL, INTENT(IN), DIMENSION(NLAKES)       :: LAKEMAXH !-- maximum lake depth  (m^2)
        REAL, INTENT(IN), DIMENSION(NLAKES)       :: WEIRH    !-- lake depth  (m^2)
        REAL, INTENT(IN), DIMENSION(NLAKES)       :: WEIRC    !-- weir coefficient
        REAL, INTENT(IN), DIMENSION(NLAKES)       :: WEIRL    !-- weir length (m)
        REAL, INTENT(IN), DIMENSION(NLAKES)       :: ORIFICEC !-- orrifice coefficient
        REAL, INTENT(IN), DIMENSION(NLAKES)       :: ORIFICEA !-- orrifice area (m^2)
        REAL, INTENT(IN), DIMENSION(NLAKES)       :: ORIFICEE !-- orrifce elevation (m)

        REAL, INTENT(INOUT), DIMENSION(NLAKES)    :: RESHT    !-- reservoir height (m)
        REAL*8,  DIMENSION(NLAKES)    :: QLAKEI8   !-- lake inflow (cms)
        REAL, INTENT(INOUT), DIMENSION(NLAKES)    :: QLAKEI   !-- lake inflow (cms)
        REAL,                DIMENSION(NLAKES)    :: QLAKEIP  !-- lake inflow previous timestep (cms)
        REAL, INTENT(INOUT), DIMENSION(NLAKES)    :: QLAKEO   !-- outflow from lake used in diffusion scheme
        INTEGER(kind=int64), INTENT(IN), DIMENSION(NLINKS)    :: LAKENODE !-- outflow from lake used in diffusion scheme
        INTEGER(kind=int64), INTENT(IN), DIMENSION(NLINKS)    :: LINKID   !--  id of channel elements for linked scheme
        !REAL, DIMENSION(NLINKS)                   :: QLateral !--lateral flow
        REAL, DIMENSION(NLINKS)                   :: QSUM     !--mass bal of node
        REAL*8, DIMENSION(NLINKS)                   :: QSUM8     !--mass bal of node
        REAL, DIMENSION(NLAKES)                   :: QLLAKE   !-- lateral inflow to lake in diffusion scheme
        REAL*8, DIMENSION(NLAKES)                   :: QLLAKE8   !-- lateral inflow to lake in diffusion scheme

        integer, intent(in), dimension(:)     :: lake_lookup  !-- inverse lake index for k->lake mapping

!-- Local Variables
        INTEGER                     :: i,j,k,t,m,jj,kk,KRT,node,l_idx, lakeid
        INTEGER                     :: DT_STEPS               !-- number of timestep in routing
        REAL                        :: Qup,Quc                !--Q upstream Previous, Q Upstream Current, downstream Previous
        REAL                        :: bo                     !--critical depth, bnd outflow just for testing
        REAL                        :: AREA,WP                !--wetted area and perimiter for MuskingC. routing

        REAL ,DIMENSION(NLINKS)     :: HLINKTMP,CVOLTMP       !-- temporarily store head values and volume values
        REAL ,DIMENSION(NLINKS)     :: CD                     !-- critical depth
        real, DIMENSION(IXRT,JXRT)  :: tmp
        real, dimension(nlinks)     :: tmp2

#ifdef MPP_LAND
        integer lake_index(nlakes)
        integer nlinks_index(nlinks)
        integer mpp_nlinks, iyw, yw_mpp_nlinks
        integer(kind=int64) link_location(ixrt,jxrt)
        real     ywtmp(ixrt,jxrt)
        integer LNLINKSL
        integer(kind=int64), dimension(LNLINKSL) :: LLINKID
        real(kind=8),  dimension(LNLINKSL) :: LQLateral
        integer, dimension(:) ::  toNodeInd
        integer(kind=int64), dimension(:,:) ::  gtoNode
        integer  :: nToNodeInd
        real, dimension(nToNodeInd,2) :: gQLINK
        real, allocatable,dimension(:) :: tmpQLAKEO, tmpQLAKEI, tmpRESHT
#else
        real(kind=8), dimension(NLINKS)                   :: LQLateral !--lateral flow
#endif
        integer flag

        integer :: n, kk2, nt, nsteps  ! tmp
        logical :: chn_dev   ! phase 49 (H5CHAN): channel routing on the device

#ifdef MPP_LAND
       if(my_id == io_id) then
#endif
           allocate(tmpQLAKEO(NLAKES))
           allocate(tmpQLAKEI(NLAKES))
           allocate(tmpRESHT(NLAKES))
#ifdef MPP_LAND
        endif
#endif
        QLAKEIP = 0
        QLAKEI8 = 0
        HLINKTMP = 0
        CVOLTMP = 0
        CD = 0
        node = 1
        QLateral = 0
        QSUM     = 0
        QLLAKE   = 0


!yw      print *, "DRIVE_channel,option,nlinkl,nlinks!!", channel_option,NLINKSL,NLINKS
!      print *, "DRIVE_channel, RESHT", RESHT


      dzGwChanHead = 0.

!-- phase 49 (H5CHAN) begin: device path selector (single domain, MPP, no HYDRO_D; .false. = host path below)
      chn_dev = .false.
#if defined(MPP_LAND) && !defined(HYDRO_D)
      if (did .eq. 1) then
         if (hydro_gpu_enabled()) then
            if (channel_option .eq. 3) then
               if (gwBaseSwCRT .ne. 3) chn_dev = chn_diff_ready(NLINKS, NLAKES, IXRT, JXRT, yw_mpp_nlinks, &
                  nlinks_index, TYPEL, TO_NODE, FROM_NODE, LAKENODE, CHANXI, CHANYJ, CH_NETRT, CH_NETLNK, &
                  LAKE_MSKRT, link_location, node_area, MannN, ChSSlp, Bw)
            else if (channel_option .eq. 1 .or. channel_option .eq. 2) then
               chn_dev = chn_reach_ready(.false., .false., channel_option, NLINKSL, nToNodeInd, &
                  size(gtoNode,1), size(gtoNode,2), gtoNode, TYPEL, MannN, So, ChSSlp, Bw)
               if (chn_dev) chn_dev = chn_lat_ready(yw_mpp_nlinks, NLINKS, IXRT, JXRT, LNLINKSL, nlinks_index, &
                  CHANXI, CHANYJ, CH_LNKRT_SL, LAKE_MSKRT)
            end if
         end if
      end if
#endif
!-- phase 49 (H5CHAN) end

   IF(channel_option .ne. 3) then   !--muskingum methods ROUTE ON DT timestep, not DTRT!!

         nsteps = (DT+0.5)/DTRT_CH

#ifdef MPP_LAND
!-- phase 49 (H5CHAN) begin
      if (chn_dev) then
#ifndef HYDRO_D
         call chn_reach_lat_dev(LNLINKSL, NLINKSL, NLINKS, IXRT, JXRT, CHANXI, CHANYJ, QSTRMVOLRT, LAKEINFLORT, &
                                QINFLOWBASE, node_area, DT, QLateral)
#endif
      else
!-- phase 49 (H5CHAN) end
         LQLateral = 0          !-- initial lateral flow to 0 for this reach
         DO iyw = 1,yw_MPP_NLINKS
         jj = nlinks_index(iyw)
          !--------river grid points, convert depth in mm to rate across reach in m^3/sec
              if( .not. (  (CHANXI(jj) .eq. 1 .and. left_id .ge. 0) .or. &
                           (CHANXI(jj) .eq. ixrt .and. right_id .ge. 0) .or. &
                           (CHANYJ(jj) .eq. 1 .and. down_id .ge. 0) .or. &
                           (CHANYJ(jj) .eq. jxrt .and. up_id .ge. 0)      &
                   ) ) then
                  if (CH_LNKRT_SL(CHANXI(jj),CHANYJ(jj)) .gt. 0) then
                     k = CH_LNKRT_SL(CHANXI(jj),CHANYJ(jj))
                     LQLateral(k) = LQLateral(k)+((QSTRMVOLRT(CHANXI(jj),CHANYJ(jj))+QINFLOWBASE(CHANXI(jj),CHANYJ(jj)))/1000 &
                            *node_area(jj)/DT)
                  elseif ( (LAKE_MSKRT(CHANXI(jj),CHANYJ(jj)) .gt. 0)) then !-lake grid
                      k = LAKE_MSKRT(CHANXI(jj),CHANYJ(jj))
                      LQLateral(k) = LQLateral(k) +((LAKEINFLORT(CHANXI(jj),CHANYJ(jj))+QINFLOWBASE(CHANXI(jj),CHANYJ(jj)))/1000 &
                               *node_area(jj)/DT)
                  endif
              endif
         end do  ! jj


!   assign LQLATERAL to QLATERAL
       call updateLinkV(LQLateral, QLateral(1:NLINKSL))
      endif   ! phase 49 (H5CHAN)

#else

         LQLateral = 0          !-- initial lateral flow to 0 for this reach
         do jj = 1, NLINKS
          !--------river grid points, convert depth in mm to rate across reach in m^3/sec

                  if (CH_LNKRT_SL(CHANXI(jj),CHANYJ(jj)) .gt. 0 ) then
                     k = CH_LNKRT_SL(CHANXI(jj),CHANYJ(jj))
                     LQLateral(k) = LQLateral(k)+((QSTRMVOLRT(CHANXI(jj),CHANYJ(jj))+QINFLOWBASE(CHANXI(jj),CHANYJ(jj)))/1000 &
                            *node_area(jj)/DT)
                  elseif ( (LAKE_MSKRT(CHANXI(jj),CHANYJ(jj)) .gt. 0)) then !-lake grid
                      k = LAKE_MSKRT(CHANXI(jj),CHANYJ(jj))
                      LQLateral(k) = LQLateral(k) +((LAKEINFLORT(CHANXI(jj),CHANYJ(jj))+QINFLOWBASE(CHANXI(jj),CHANYJ(jj)))/1000 &
                               *node_area(jj)/DT)
                  endif

          end do  ! jj
          QLateral = LQLateral

#endif

!       QLateral = QLateral / nsteps

   do nt = 1, nsteps

!Per Yates, this check is not needed. Commenting out for now.
!----------  route order 1 reaches which have no upstream inflow
!        do k=1, NLINKSL
!           if (ORDER(k) .eq. 1) then  !-- first order stream has no headflow


!              if(TYPEL(k) .eq. 1) then    !-- level pool route of reservoir
!                  !CALL LEVELPOOL(1,0.0, 0.0, qd, QLINK(k,2), QLateral(k), &
!                  ! DT, RESHT(k), HRZAREA(k), LAKEMAXH(k), &
!                  ! WEIRC(k), WEIRL(k), ORIFICEE(i), ORIFICEC(k), ORIFICEA(k) )
!              elseif (channel_option .eq. 1) then
!                   Km  = MUSK(k)
!                   X   = MUSX(k)
!                   QLINK(k,2) = MUSKING(k,0.0, QLateral(k), QLINK(k,1), DTRT_CH, Km, X) !--current outflow
!              elseif (channel_option .eq. 2) then !-- upstream is assumed constant initial condition

!                   call SUBMUSKINGCUNGE(QLINK(k,2), velocity(k), k,  &
!                    0.0,0.0, QLINK(k,1), QLateral(k),   DTRT_CH, So(k), &
!                    CHANLEN(k), MannN(k), ChSSlp(k), Bw(k), Tw(k) )

!              else
!                  print *, "FATAL ERROR: No channel option selected"
!                  call hydro_stop("In drive_CHANNEL() -No channel option selected ")
!              endif
!           endif
!        end do

#ifdef MPP_LAND
      if (chn_dev) then   ! phase 49 (H5CHAN)
#ifndef HYDRO_D
       call chn_reach_bcast_dev(NLINKSL, size(QLINK,1), QLINK, toNodeInd, nToNodeInd)
#endif
      else
       gQLINK = 0.000
       call gbcastReal2(toNodeInd,nToNodeInd,QLINK(1:NLINKSL,2), NLINKSL, gQLINK(:,2))
       call gbcastReal2(toNodeInd,nToNodeInd,QLINK(1:NLINKSL,1), NLINKSL, gQLINK(:,1))
      endif   ! phase 49 (H5CHAN)
#endif

      !---------- route other reaches, with upstream inflow
       tmpQlink = 0.0
#ifdef MPP_LAND
       if(my_id .eq. io_id) then
#endif
            tmpQLAKEO = QLAKEO
            tmpQLAKEI = QLAKEI
            tmpRESHT = RESHT
#ifdef MPP_LAND
       endif
#endif
!-- phase 49 (H5CHAN) begin
      if (chn_dev) then
#if defined(MPP_LAND) && !defined(HYDRO_D)
         call chn_reach_links_dev(.false., did, channel_option, NLINKSL, size(QLINK,1), QLINK, QLateral, HLINK, &
            velocity, qloss, TYPEL, LINKID, MUSK, MUSX, So, CHANLEN, MannN, ChSSlp, Bw, Tw, Tw_CC, n_CC, ChannK, &
            DTRT_CH, gtoNode, nToNodeInd, lake_lookup, NLAKES, RESHT, QLAKEO, QLAKEI)
#endif
      else
!-- phase 49 (H5CHAN) end
       do k = 1,NLINKSL
!          if (ORDER(k) .gt. 1 ) then  !-- exclude first order stream
             Quc  = 0.0
             Qup  = 0.0

#ifdef MPP_LAND
!using mapping index
               do n = 1, gtoNODE(k,1)
                  m = gtoNODE(k,n+1)
!yw                  if (LINKID(k) .eq. m) then
                    Quc = Quc + gQLINK(m,2)  !--accum of upstream inflow of current timestep (2)
                    Qup = Qup + gQLINK(m,1)  !--accum of upstream inflow of previous timestep (1)

                      !     if(LINKID(k) .eq. 3259 .or. LINKID(k) .eq. 3316 .or. LINKID(k) .eq. 3219) then
                      !       write(6,*) "id,Uc,Up",LINKID(k),Quc,Qup
                      !       call flush(6)
                      !     endif

!yw                  endif
                end do ! do i

#else
               do m = 1, NLINKSL
                  if (LINKID(k) .eq. TO_NODE(m)) then
                    Quc = Quc + QLINK(m,2)  !--accum of upstream inflow of current timestep (2)
                    Qup = Qup + QLINK(m,1)  !--accum of upstream inflow of previous timestep (1)
                  endif
               end do ! do m
#endif

                if(TYPEL(k) == 1) then   !--link is a reservoir
                    l_idx = lake_lookup(k)
                    if (l_idx >= 0) then     !-- -999 if not a reservoir in the lookup table (belt-and-suspenders check)
                        call rt_domain(did)%reservoirs(l_idx)%ptr%run(Qup, Quc, 0.0, &
                              RESHT(l_idx), QLINK(k,2), DTRT_CH, rt_domain(did)%final_reservoir_type(l_idx), &
                              rt_domain(did)%reservoir_assimilated_value(l_idx), rt_domain(did)%reservoir_assimilated_source_file(l_idx))

                        QLAKEO(l_idx)  = QLINK(k,2)     !save outflow to lake
                        QLAKEI(l_idx)  = Quc            !save inflow to lake
                    end if
                elseif (channel_option .eq. 1) then  !muskingum routing
                       Km = MUSK(k)
                       X = MUSX(k)
                       tmpQLINK(k,2) = MUSKING(k,Qup,(Quc+QLateral(k)),QLINK(k,1),DTRT_CH,Km,X) !upstream plus lateral inflow
                   elseif (channel_option .eq. 2) then ! muskingum cunge

                   call SUBMUSKINGCUNGE(tmpQLINK(k,2), velocity(k), qloss(k), LINKID(k),  &
                    Qup,Quc, QLINK(k,1), QLateral(k),   DTRT_CH, So(k), &
                    CHANLEN(k), MannN(k), ChSSlp(k), Bw(k), Tw(k),Tw_CC(k), n_CC(k),  HLINK(k), ChannK(k) )

                else
                    print *, "FATAL ERROR: no channel option selected"
                    call hydro_stop("In drive_CHANNEL() - no channel option selected")
                   endif
!            endif !!! order(1) .ne. 1
         end do       !--k links
      endif   ! phase 49 (H5CHAN)

#ifdef MPP_LAND
         call updateLake_seq(RESHT,nlakes,tmpRESHT)
         call updateLake_seq(QLAKEO,nlakes,tmpQLAKEO)
         call updateLake_seq(QLAKEI,nlakes,tmpQLAKEI)
#endif

!yw check
!        gQLINK = 0.0
!        call ReachLS_write_io(tmpQLINK(:,2), gQLINK(:,2))
!        call ReachLS_write_io(tmpQLINK(:,1), gQLINK(:,1))
!        write(6,*) " io_id = ", io_id
!        if(my_id .eq. io_id) then
!            write(71,*) gQLINK(:,1)
!            call flush(71)
!            call flush(72)
!        endif

      if (chn_dev) then   ! phase 49 (H5CHAN)
#if defined(MPP_LAND) && !defined(HYDRO_D)
         call chn_reach_copy_dev(.false., NLINKSL, size(QLINK,1), QLINK, TYPEL)
#endif
      else
          do k = 1, NLINKSL
            if(TYPEL(k) .ne. 1) then
               QLINK(k,2) = tmpQLINK(k,2)
            endif
            QLINK(k,1) = QLINK(k,2)    !assing link flow of current to be previous for next time step
         end do
      endif   ! phase 49 (H5CHAN)

   end do ! nsteps

#ifdef HYDRO_D
          print *, "END OF ALL REACHES...",KRT,DT_STEPS
#endif

!    END DO !-- krt timestep for muksingumcunge routing

   elseif(channel_option .eq. 3) then   !--- route using the diffusion scheme on nodes not links

!-- phase 49 (H5CHAN) begin
      if (chn_dev) then
#if defined(MPP_LAND) && !defined(HYDRO_D)
         call chn_diff_dev(did, IXRT, JXRT, NLINKS, NLAKES, yw_mpp_nlinks, nlinks_index, link_location, &
            CHANXI, CHANYJ, CH_NETRT, CH_NETLNK, LAKE_MSKRT, QSTRMVOLRT, QINFLOWBASE, LAKEINFLORT, node_area, &
            TYPEL, TO_NODE, FROM_NODE, LAKENODE, ZELEV, CHANLEN, MannN, So, ChSSlp, Bw, RETDEP_CHAN, &
            DT, DTRT_CH, DTCT, size(QLINK,1), QLINK, QLateral, HLINK, CVOL, RESHT, QLAKEI, QLAKEO, &
            lake_index, gwChanCondSw)
#endif
      else
!-- phase 49 (H5CHAN) end
#ifdef MPP_LAND
         call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,HLINK,NLINKS,99)
         call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,CVOL,NLINKS,99)
#endif

         KRT = 0                  !-- initialize the time counter
         minDTCT = 0.01           ! define minimum routing sub-timestep (s), simulation will end with smaller timestep
         DTCT = min(max(DTCT*2.0, minDTCT),DTRT_CH)

         HLINKTMP = HLINK         !-- temporary storage of the water elevations (m)
         CVOLTMP = CVOL           !-- temporary storage of the volume of water in channel (m^3)
         QLAKEIP = QLAKEI         !-- temporary lake inflow from previous timestep  (cms)

!        call check_channel(77,HLINKTMP,1,nlinks)
!        call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,ZELEV,NLINKS,99)
 crnt:   DO                      !-- loop on the courant condition
          QSUM     = 0.              !-- initialize the total flow out of each cell to zero
          QSUM8     = 0.              !-- initialize the total flow out of each cell to zero
          QLAKEI8  = 0.              !-- set the lake inflow as zero
          QLAKEI   = 0.              !-- set the lake inflow as zero
          QLLAKE   = 0.              !-- initialize each lake's lateral inflow to zero
          QLLAKE8   = 0.              !-- initialize each lake's lateral inflow to zero
          DT_STEPS = INT(DT/DTCT)   !-- fix the timestep
          QLateral = 0.
!DJG GW-chan coupling variables...
          if(gwBaseSwCRT == 3) then
	  Q_GW_CHAN_FLUX = 0.
	  qgw_chanrt     = 0.
          end if

!         ZWATTBLRT=1.0   !--HARDWIRE, remove this and pass in from subsfc/gw routing routines...


!-- vectorize
!---------------------
#ifdef MPP_LAND
         DO iyw = 1,yw_MPP_NLINKS
         i = nlinks_index(iyw)
#else
         DO i = 1,NLINKS
#endif

           if(node_area(i) .eq. 0) then
               write(6,*) "FATAL ERROR: node_area(i) is zero. i=", i
               call hydro_stop("In drive_CHANNEL() - Error node_area")
           endif



nodeType:if((CH_NETRT(CHANXI(i), CHANYJ(i) ) .eq. 0) .and. &
              (LAKE_MSKRT(CHANXI(i),CHANYJ(i)) .lt.0) ) then !--a reg. node

gwOption:   if(gwBaseSwCRT == 3) then

             ! determine potential gradient between groundwater head and channel stage
             ! units in (m)
             dzGwChanHead(i) = gwHead(CHANXI(i),CHANYJ(i)) - (HLINK(i)+ZELEV(i))

             if(gwChanCondSw .eq. 0) then

                qgw_chanrt(CHANXI(i),CHANYJ(i)) = 0.

             else if(gwChanCondSw .eq. 1 .and. dzGwChanHead(i) > 0) then

	       ! channel bed interface, units in (m^3/s), flux into channel...
	       ! BF todo: consider channel width
                qgw_chanrt(CHANXI(i),CHANYJ(i)) = gwChanCondConstIn * dzGwChanHead(i) &
                                                * CHANLEN(i) * 2.

             else if(gwChanCondSw .eq. 1 .and. dzGwChanHead(i) < 0) then

	       ! channel bed interface, units in (m^3/s), flux out of channel...
	       ! BF todo: consider channel width
                qgw_chanrt(CHANXI(i),CHANYJ(i)) = max(-0.005, gwChanCondConstOut * dzGwChanHead(i) &
                                                * CHANLEN(i) * 2.)
!              else if(gwChanCondSw .eq. 2 .and. dzGwChanHead(i) > 0) then  TBD: exponential dependency
!              else if(gwChanCondSw .eq. 2 .and. dzGwChanHead(i) > 0) then

             else

	        qgw_chanrt(CHANXI(i),CHANYJ(i)) = 0.

             end if

             Q_GW_CHAN_FLUX(i) = qgw_chanrt(CHANXI(i),CHANYJ(i))
!             if ( i .eq. 1001 ) then
!                print *, Q_GW_CHAN_FLUX(i), dzGwChanHead(i), ELRT(CHANXI(i),CHANYJ(i)), HLINK(i), ZELEV(i)
!             end if
!              if ( Q_GW_CHAN_FLUX(i) .lt. 0. ) then   !-- temporary hardwire for only allowing flux into channel...REMOVE later...
!                 Q_GW_CHAN_FLUX(i) = 0.
! 	        qgw_chanrt(CHANXI(i),CHANYJ(i)) = 0.
!              end if

            else
	      Q_GW_CHAN_FLUX(i) = 0.
	    end if gwOption


              QLateral(CH_NETLNK(CHANXI(i),CHANYJ(i))) =  &
!DJG  awaiting gw-channel exchg...  Q_GW_CHAN_FLUX(i)+& ...obsolete-> ((QSUBRT(CHANXI(i),CHANYJ(i))+&
                Q_GW_CHAN_FLUX(i)+&
                ((QSTRMVOLRT(CHANXI(i),CHANYJ(i))+&
                 QINFLOWBASE(CHANXI(i),CHANYJ(i))) &
                   /DT_STEPS*node_area(i)/1000/DTCT)
	       if((QLateral(CH_NETLNK(CHANXI(i),CHANYJ(i))).lt.0.) .and. (gwChanCondSw == 0)) then
#ifdef HYDRO_D
               print*, "i, CHANXI(i),CHANYJ(i) = ", i, CHANXI(i),CHANYJ(i)
               print *, "NEGATIVE Lat inflow...",QLateral(CH_NETLNK(CHANXI(i),CHANYJ(i))), &
                         QSUBRT(CHANXI(i),CHANYJ(i)),QSTRMVOLRT(CHANXI(i),CHANYJ(i)), &
                         QINFLOWBASE(CHANXI(i),CHANYJ(i))
#endif
               elseif (QLateral(CH_NETLNK(CHANXI(i),CHANYJ(i))) .gt. 1.0) then
!#ifdef HYDRO_D
!               print *, "LatIn(Ql,Qsub,Qstrmvol)..",i,QLateral(CH_NETLNK(CHANXI(i),CHANYJ(i))), &
!                          QSUBRT(CHANXI(i),CHANYJ(i)),QSTRMVOLRT(CHANXI(i),CHANYJ(i))
!#endif
               end if

         elseif(LAKE_MSKRT(CHANXI(i),CHANYJ(i)) .gt. 0 .and. &
!               (LAKE_MSKRT(CHANXI(i),CHANYJ(i)) .ne. -9999)) then !--a lake node
                (CH_NETRT(CHANXI(i),CHANYJ(i)) .le. 0)) then !--a lake node
              QLLAKE8(LAKE_MSKRT(CHANXI(i),CHANYJ(i))) = &
                 QLLAKE8(LAKE_MSKRT(CHANXI(i),CHANYJ(i))) + &
                 (LAKEINFLORT(CHANXI(i),CHANYJ(i))+ &
                 QINFLOWBASE(CHANXI(i),CHANYJ(i))) &
                 /DT_STEPS*node_area(i)/1000/DTCT
         elseif(CH_NETRT(CHANXI(i),CHANYJ(i)) .gt. 0) then  !pour out of lake
                 QLateral(CH_NETLNK(CHANXI(i),CHANYJ(i))) =  &
                   QLAKEO(CH_NETRT(CHANXI(i),CHANYJ(i)))  !-- previous timestep
         endif nodeType

        ENDDO


#ifdef MPP_LAND
    call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,QLateral,NLINKS,99)
    if(NLAKES .gt. 0) then
       !yw call MPP_CHANNEL_COM_REAL(LAKE_MSKRT   ,ixrt,jxrt,QLLAKE,NLAKES,99)
       call sum_real8(QLLAKE8,NLAKES)
       QLLAKE = QLLAKE8
    endif
#endif

          !-- compute conveyances, with known depths (just assign to QLINK(,1)
          !--QLINK(,2) will not be used), QLINK is the flow across the node face
          !-- units should be m3/second.. consistent with QL (lateral flow)

#ifdef MPP_LAND
         DO iyw = 1,yw_MPP_NLINKS
         i = nlinks_index(iyw)
#else
           DO i = 1,NLINKS
#endif
           if (TYPEL(i) .eq. 0 .AND. HLINKTMP(FROM_NODE(i)) .gt. RETDEP_CHAN) then
               if(from_node(i) .ne. to_node(i) .and. (to_node(i) .gt. 0) .and.(from_node(i) .gt. 0) ) &  ! added by Wei Yu
                   QLINK(i,1)=DIFFUSION(i,ZELEV(FROM_NODE(i)),ZELEV(TO_NODE(i)), &
                     HLINKTMP(FROM_NODE(i)),HLINKTMP(TO_NODE(i)), &
                     CHANLEN(i), MannN(i), Bw(i), ChSSlp(i))
            else !--  we are just computing critical depth for outflow points
               QLINK(i,1) =0.
            endif
          ENDDO

#ifdef MPP_LAND
    call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,QLINK(:,1),NLINKS,99)
#endif


          !-- compute total flow across face, into node
#ifdef MPP_LAND
         DO iyw = 1,yw_mpp_nlinks
         i = nlinks_index(iyw)
#else
          DO i = 1,NLINKS                                                 !-- inflow to node across each face
#endif
           if(TYPEL(i) .eq. 0) then                                       !-- only regular nodes have to attribute
              QSUM8(TO_NODE(i)) = QSUM8(TO_NODE(i)) + QLINK(i,1)
           endif
          END DO

#ifdef MPP_LAND
    call MPP_CHANNEL_COM_REAL8(Link_location,ixrt,jxrt,qsum8,NLINKS,0)
#endif
    qsum = qsum8



#ifdef MPP_LAND
         do iyw = 1,yw_mpp_nlinks
         i = nlinks_index(iyw)
#else
         do i = 1,NLINKS                                                 !-- outflow from node across each face
#endif
            QSUM(FROM_NODE(i)) = QSUM(FROM_NODE(i)) - QLINK(i,1)
         end do
#ifdef MPP_LAND
    call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,qsum,NLINKS,99)
#endif


         flag = 99


#ifdef MPP_LAND
         do iyw = 1,yw_MPP_NLINKS
             i = nlinks_index(iyw)
#else
         do i = 1, NLINKS                                                !--- compute volume and depth at each node
#endif

           if( TYPEL(i).eq.0 .and. CVOLTMP(i) .ge. 0.001 .and.(CVOLTMP(i)-QSUM(i)*DTCT)/CVOLTMP(i) .le. -0.01 ) then
            flag = -99
#ifdef HYDRO_D
            write(6,*) "******* start diag ***************"
            write(6,*) "Unstable at node ",i, "i=",CHANXI(i),"j=",CHANYJ(i)
            write(6,*) "Unstatble at node ",i, "lat=",latval(CHANXI(i),CHANYJ(i)), "lon=",lonval(CHANXI(i),CHANYJ(i))
            write(6,*) "TYPEL, CVOLTMP, QSUM, QSUM*DTCT",TYPEL(i), CVOLTMP(i), QSUM(i), QSUM(i)*DTCT
            write(6,*) "qsubrt, qstrmvolrt,qlink",QSUBRT(CHANXI(i),CHANYJ(i)),QSTRMVOLRT(CHANXI(i),CHANYJ(i)),qlink(i,1),qlink(i,2)
!              write(6,*) "current nodes, z, h", ZELEV(FROM_NODE(i)),HLINKTMP(FROM_NODE(i))
!           if(TO_NODE(i) .gt. 0) then
!              write(6,*) "to nodes, z, h", ZELEV(TO_NODE(i)), HLINKTMP(TO_NODE(i))
!           else
!              write(6,*) "no to nodes   "
!           endif
               write(6,*) "CHANLEN(i), MannN(i), Bw(i), ChSSlp(i) ", CHANLEN(i), MannN(i), Bw(i), ChSSlp(i)
            write(6,*) "*******end of  diag ***************"
#endif

            goto 999
            endif
          enddo

999 continue
#ifdef MPP_LAND
        call mpp_same_int1(flag)
#endif


        if(flag < 0  .and. DTCT >0.1)   then

             ! call smoth121(HLINK,nlinks,maxv_p,pnode,to_node)

             if(DTCT .gt. minDTCT) then                !-- timestep in seconds
              DTCT = max(DTCT/2 , minDTCT)             !-- 1/2 timestep
              KRT = 0                                  !-- restart counter
              HLINKTMP = HLINK                         !-- set head and vol to start value of timestep
              CVOLTMP = CVOL
              CYCLE crnt                               !-- start cycle over with smaller timestep
             else
              write(6,*) "Courant error with smallest routing timestep DTCT: ",DTCT
!              call hydro_stop("drive_CHANNEL")
              DTCT = 0.1
              HLINKTMP = HLINK                          !-- set head and volume to start values of timestep
              CVOLTMP  = CVOL
              goto 998
             end if
        endif

998 continue


#ifdef MPP_LAND
        do iyw = 1,yw_MPP_NLINKS
            i = nlinks_index(iyw)
#else
        do i = 1, NLINKS                                                !--- compute volume and depth at each node
#endif

           if(TYPEL(i) .eq. 0) then                   !--  regular channel grid point, compute volume
              CVOLTMP(i) = CVOLTMP(i) + (QSUM(i) + QLateral(i) )* DTCT
              if((CVOLTMP(i) .lt. 0) .and. (gwChanCondSw == 0)) then
#ifdef HYDRO_D
                print *, "WARNING! channel volume less than 0:i,CVOL,QSUM,QLat", &
                               i, CVOLTMP(i),QSUM(i),QLateral(i),HLINK(i)
#endif
                CVOLTMP(i) =0
              endif

           elseif(TYPEL(i) .eq. 1) then               !-- pour point, critical depth downstream

              if (QSUM(i)+QLateral(i) .lt. 0) then
              else

!DJG remove to have const. flux b.c....   CD(i) =CRITICALDEPTH(i,abs(QSUM(i)+QLateral(i)), Bw(i), 1./ChSSlp(i))
                  CD(i) = HLINKTMP(i)  !This is a temp hardwire for flow depth for the pour point...
              endif

               ! change in volume is inflow, lateral flow, and outflow
               !yw DIFFUSION(i,ZELEV(i),ZELEV(i)-(So(i)*DXRT),HLINKTMP(i), &
                   CVOLTMP(i) = CVOLTMP(i) + (QSUM(i) + QLateral(i) - &
                       DIFFUSION(i,ZELEV(i),ZELEV(i)-(So(i)*CHANLEN(i)),HLINKTMP(i), &
                       CD(i),CHANLEN(i), MannN(i), Bw(i), ChSSlp(i)) ) * DTCT
          elseif (TYPEL(i) .eq. 2) then              !--- into a reservoir, assume critical depth
              if ((QSUM(i)+QLateral(i) .lt. 0) .and. (gwChanCondSw == 0)) then
#ifdef HYDRO_D
               print *, i, 'CrtDpth Qsum+QLat into lake< 0',QSUM(i), QLateral(i)
#endif
             else
!DJG remove to have const. flux b.c....    CD(i) =CRITICALDEPTH(i,abs(QSUM(i)+QLateral(i)), Bw(i), 1./ChSSlp(i))
               CD(i) = HLINKTMP(i)  !This is a temp hardwire for flow depth for the pour point...
             endif

              !-- compute volume in reach (m^3)
                   CVOLTMP(i) = CVOLTMP(i) + (QSUM(i) + QLateral(i) - &
                          DIFFUSION(i,ZELEV(i),ZELEV(i)-(So(i)*CHANLEN(i)),HLINKTMP(i), &
                             CD(i) ,CHANLEN(i), MannN(i), Bw(i), ChSSlp(i)) ) * DTCT
          else
              print *, "FATAL ERROR: This node does not have a type.. error TYPEL =", TYPEL(i)
              call hydro_stop("In drive_CHANNEL() - error TYPEL")
          endif

          if(TYPEL(i) == 0) then !-- regular channel node, finalize head and flow
              HLINKTMP(i) = HEAD(i, CVOLTMP(i)/CHANLEN(i),Bw(i),1/ChSSlp(i))  !--updated depth
          else
              HLINKTMP(i) = CD(i)  !!!   CRITICALDEPTH(i,QSUM(i)+QLateral(i), Bw(i), 1./ChSSlp(i)) !--critical depth is head
          endif

          if(TO_NODE(i) .gt. 0) then
             if(LAKENODE(TO_NODE(i)) .gt. 0) then
                  QLAKEI8(LAKENODE(TO_NODE(i))) = QLAKEI8(LAKENODE(TO_NODE(i))) + QLINK(i,1)
             endif
          endif

        END DO  !--- done processing all the links

#ifdef MPP_LAND
    call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,CVOLTMP,NLINKS,99)
    call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,CD,NLINKS,99)
    if(NLAKES .gt. 0) then
!       call MPP_CHANNEL_COM_REAL(LAKE_MSKRT,ixrt,jxrt,QLAKEI,NLAKES,99)
        call sum_real8(QLAKEI8,NLAKES)
        QLAKEI = QLAKEI8
    endif
    call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,HLINKTMP,NLINKS,99)
#endif
!   call check_channel(83,CVOLTMP,1,nlinks)
!   call check_channel(84,CD,1,nlinks)
!   call check_channel(85,HLINKTMP,1,nlinks)
!   call check_lake(86,QLAKEI,lake_index,nlakes)

           do i = 1, NLAKES !-- mass balances of lakes
#ifdef MPP_LAND
            if(lake_index(i) .gt. 0)  then
#endif

              ! Calls run for a single reservoir depending on its type as
              ! in whether it uses level pool, machine learning, or persistence.
              ! Inflow, lateral inflow, water elevation, and the routing period
              ! are passed in. Updated outflow and water elevation are returned.
              call rt_domain(did)%reservoirs(i)%ptr%run(QLAKEIP(i), QLAKEI(i), &
                   QLLAKE(i), RESHT(i), QLAKEO(i), DTCT, rt_domain(did)%final_reservoir_type(i), &
                   rt_domain(did)%reservoir_assimilated_value(i), rt_domain(did)%reservoir_assimilated_source_file(i))

              ! TODO: Encapsulate the lake state variable for water elevation (RESHT(i))
              !       inside the reservoir module, but it requires a redesign of the lake
              !       MPI communication model.

              QLAKEIP(i) = QLAKEI(i)  !-- store total lake inflow for this timestep


#ifdef MPP_LAND
            endif
#endif
           enddo
#ifdef MPP_LAND
    if(NLAKES .gt. 0) then
!yw       call MPP_CHANNEL_COM_REAL(LAKE_MSKRT,ixrt,jxrt,QLLAKE,NLAKES,99)
!yw       call MPP_CHANNEL_COM_REAL(LAKE_MSKRT,ixrt,jxrt,RESHT,NLAKES,99)
!yw      call MPP_CHANNEL_COM_REAL(LAKE_MSKRT,ixrt,jxrt,QLAKEO,NLAKES,99)
!yw      call MPP_CHANNEL_COM_REAL(LAKE_MSKRT,ixrt,jxrt,QLAKEI,NLAKES,99)
!yw      call MPP_CHANNEL_COM_REAL(LAKE_MSKRT,ixrt,jxrt,QLAKEIP,NLAKES,99)

         ! TODO: Change updateLake_grid calls below to updated distributed reservoir
         !       objects and not arrays as currently implemented.
         call updateLake_grid(QLLAKE, nlakes,lake_index)
         call updateLake_grid(RESHT,  nlakes,lake_index)
         call updateLake_grid(QLAKEO, nlakes,lake_index)
         call updateLake_grid(QLAKEI, nlakes,lake_index)
         call updateLake_grid(QLAKEIP,nlakes,lake_index)
    endif
#endif


#ifdef MPP_LAND
         do iyw = 1,yw_MPP_NLINKS
            i = nlinks_index(iyw)
#else
         do i = 1, NLINKS                                                !--- compute volume and depth at each node
#endif
            if(TYPEL(i) == 0) then !-- regular channel node, finalize head and flow
                   QLINK(i,1)=DIFFUSION(i,ZELEV(FROM_NODE(i)),ZELEV(TO_NODE(i)), &
                      HLINKTMP(FROM_NODE(i)),HLINKTMP(TO_NODE(i)), &
                      CHANLEN(i), MannN(i), Bw(i), ChSSlp(i))
            endif
         enddo

#ifdef MPP_LAND
          call MPP_CHANNEL_COM_REAL(Link_location,ixrt,jxrt,QLINK(:,1),NLINKS,99)
#endif

           KRT = KRT + 1                     !-- iterate on the timestep
           if(KRT .eq. DT_STEPS) exit crnt   !-- up to the maximum time in interval

          end do crnt   !--- DTCT timestep of DT_STEPS

           HLINK = HLINKTMP                 !-- update head based on final solution in timestep
           CVOL  = CVOLTMP                  !-- update volume
      endif   ! phase 49 (H5CHAN)
        else                                !-- no channel option apparently selected
         print *, "FATAL ERROR: no channel option selected"
         call hydro_stop("In drive_CHANNEL() - no channel option selected")
        endif

#ifdef HYDRO_D
         write(6,*) "finished call drive_CHANNEL"
#endif

        if (KT .eq. 1) KT = KT + 1

#ifdef MPP_LAND
       if (my_id == io_id) then
           if(allocated(tmpRESHT))  deallocate(tmpRESHT)
           if(allocated(tmpQLAKEO))  deallocate(tmpQLAKEO)
           if(allocated(tmpQLAKEI))  deallocate(tmpQLAKEI)
       endif
#endif
end subroutine drive_CHANNEL
! ----------------------------------------------------------------

!-=======================================
     REAL FUNCTION AREAf(AREA,Bw,h,z)
     REAL :: AREA, Bw, z, h
       AREAf = (Bw+z*h)*h-AREA       !-- Flow area
     END FUNCTION AREAf

!-====critical depth function  ==========
     REAL FUNCTION CDf(Q,Bw,h,z)
     REAL :: Q, Bw, z, h
       if(h .le. 0) then
         print *, "FATAL ERROR: head is zero, will get division by zero error"
         call hydro_stop("In CDf() - head is zero")
       else
       CDf = (Q/((Bw+z*h)*h))/(sqrt(9.81*(((Bw+z*h)*h)/(Bw + 2.0*z*h)))) - 1.0  !--critical depth function
       endif
     END FUNCTION CDf

!=======find flow depth in channel with bisection Chapra pg. 131
    REAL FUNCTION HEAD(idx,AREA,Bw,z)  !-- find the water elevation given wetted area,
                                         !--bottom widith and side channel.. index was for debuggin
     REAL :: Bw,z,AREA,test
     REAL :: hl, hu, hr, hrold
     REAL :: fl, fr,error                !-- function evaluation
     INTEGER :: maxiter, idx

     error = 1.0
     maxiter = 0
     hl = 0.00001   !-- minimum depth is small
     hu = 30.  !-- assume maximum depth is 30 meters

    if (AREA .lt. 0.00001) then
     hr = 0.
    else
       ! JLM: .gt. "0" is somewhat alarming. We really should have a constant like zero_r4
      do while ((AREAf(AREA,BW,hl,z)*AREAf(AREA,BW,hu,z)) .gt. 0.0 .and. maxiter .lt. 100)
       !-- allows for larger , smaller heads
       if(AREA .lt. 1.) then
        hl=hl/2
       else
        hu = hu * 2
       endif
       maxiter = maxiter + 1

      end do

      maxiter =0
      hr = 0
      fl = AREAf(AREA,Bw,hl,z)
      do while (error .gt. 0.0001 .and. maxiter < 1000)
        hrold = hr
        hr = (hl+hu)/2
        fr =  AREAf(AREA,Bw,hr,z)
        maxiter = maxiter + 1
         if (hr .ne. 0) then
          error = abs((hr - hrold)/hr)
         endif
        test = fl * fr
         if (test.lt.0) then
           hu = hr
         elseif (test.gt.0) then
           hl=hr
           fl = fr
         else
           error = 0.0
         endif
      end do
     endif
     HEAD = hr

22   format("i,hl,hu,Area",i5,2x,f12.8,2x,f6.3,2x,f6.3,2x,f6.3,2x,f9.1,2x,i5)

    END FUNCTION HEAD
!=================================
     REAL FUNCTION MANNING(h1,n,Bw,Cs)

     REAL :: Bw,h1,Cs,n
     REAL :: z, AREA,R,Kd

     z = 1.0/Cs
     R = ((Bw + z*h1)*h1)/(Bw + 2.0*h1*sqrt(1.0 + z*z)) !-- Hyd Radius
     AREA = (Bw + z*h1)*h1        !-- Flow area
     Kd = (1.0/n) * (R**(2.0/3.0))*AREA     !-- convenyance
#ifdef HYDRO_D
     print *,"head, kd",  h1,Kd
#endif
     MANNING = Kd

     END FUNCTION MANNING

!=======find flow depth in channel with bisection Chapra pg. 131
     REAL FUNCTION CRITICALDEPTH(lnk, Q, Bw, z)  !-- find the critical depth
     REAL :: Bw, z, Q, test
     REAL :: hl, hu, hr, hrold
     REAL :: fl, fr, error   !-- function evaluation
     INTEGER :: maxiter
     INTEGER :: lnk

     error = 1.0
     maxiter = 0
     hl = 1.0e-5   !-- minimum depth is 0.00001 meters
!    hu = 35.       !-- assume maximum  critical depth 25 m
     hu = 100.       !-- assume maximum  critical depth 25 m

     if(CDf(Q, BW, hl, z) * CDf(Q, BW, hu, z) .gt. 0.0) then
      if(Q .gt. 0.001) then
#ifdef HYDRO_D
        print *, "interval won't work to find CD of lnk ", lnk
        print *, "Q, hl, hu", Q, hl, hu
        print *, "cd lwr, upr", CDf(Q, BW, hl, z), CDf(Q, BW, hu, z)
        ! call hydro_stop("In CRITICALDEPTH()")
        CRITICALDEPTH = -9999
        return
#endif
      else
        Q = 0.0
      endif
     endif

     hr = 0.
     fl = CDf(Q, Bw, hl, z)

     if (Q .eq. 0.0) then
       hr = 0.
     else
      do while (error .gt. 0.0001 .and. maxiter < 1000)
        hrold = hr
        hr = (hl+hu)/2.0
        fr =  CDf(Q, Bw, hr, z)
        maxiter = maxiter + 1
         if (hr .ne. 0.0) then
          error = abs((hr - hrold)/hr)
         endif
        test = fl * fr
         if (test .lt. 0) then
           hu = hr
         elseif (test .gt. 0) then
           hl=hr
           fl = fr
         else
           error = 0.0
         endif

       end do
      endif

     CRITICALDEPTH = hr
     END FUNCTION CRITICALDEPTH


     REAL FUNCTION SGNf(val)  !-- function to return the sign of a number
     REAL:: val

     if (val .lt. 0) then
       SGNf= -1.
     elseif (val.gt.0) then
       SGNf= 1.
     else
       SGNf= 0.
     endif

     END FUNCTION SGNf
!================================================

     REAL FUNCTION fnDX(qp,Tw,So,Ck,dx,dt) !-- find channel sub-length for MK method
     REAL    :: qp,Tw,So,Ck,dx, dt,test
     REAL    :: dxl, dxu, dxr, dxrold
     REAL    :: fl, fr, error
     REAL    :: X
     INTEGER :: maxiter

     error = 1.0
     maxiter =0
     dxl = dx*0.9  !-- how to choose dxl???
     dxu = dx
     dxr=0

     do while (fnDXCDT(qp,Tw,So,Ck,dxl,dt)*fnDXCDT(qp,Tw,So,Ck,dxu,dt) .gt. 0 &
               .and. dxl .gt. 10)  !-- don't let dxl get too small
      dxl = dxl/1.1
     end do


     fl = fnDXCDT(qp,Tw,So,Ck,dxl,dt)
     do while (error .gt. 0.0001 .and. maxiter < 1000)
        dxrold = dxr
        dxr = (dxl+dxu)/2
        fr =  fnDXCDT(qp,Tw,So,Ck,dxr,dt)
        maxiter = maxiter + 1
         if (dxr .ne. 0) then
          error = abs((dxr - dxrold)/dxr)
         endif
        test = fl * fr
         if (test.lt.0) then
           dxu = dxr
         elseif (test.gt.0) then
           dxl=dxr
           fl = fr
         else
           error = 0.0
         endif
      end do
     FnDX = dxr

    END FUNCTION fnDX
!================================================
     REAL FUNCTION fnDXCDT(qp,Tw,So,Ck,dx,dt) !-- function to help find sub-length for MK method
     REAL    :: qp,Tw,So,Ck,dx,dt,X
     REAL    :: c,b  !-- coefficients on dx/cdt log approximation function

     c = 0.2407
     b = 1.16065
     X = 0.5-(qp/(2.0*Tw*So*Ck*dx))
     if (X .le. 0.0) then
      fnDXCDT = -1.0 !0.115
     else
      fnDXCDT = (dx/(Ck*dt)) - (c*LOG(X)+b)  !-- this function needs to converge to 0
     endif
     END FUNCTION fnDXCDT
! ----------------------------------------------------------------------

    subroutine check_lake(unit,cd,lake_index,nlakes)
         use module_RT_data, only: rt_domain
         implicit none
         integer :: unit,nlakes,i,lake_index(nlakes)
         real cd(nlakes)
#ifdef MPP_LAND
         call write_lake_real(cd,lake_index,nlakes)
#endif
         write(unit,*) cd
          call flush(unit)
    end subroutine check_lake

    subroutine check_channel(unit,cd,did,nlinks)
         use module_RT_data, only: rt_domain
#ifdef MPP_LAND
  USE module_mpp_land
#endif
         implicit none
         integer :: unit,nlinks,i, did
         real cd(nlinks)
#ifdef MPP_LAND
         real g_cd(rt_domain(did)%gnlinks)
         call write_chanel_real(cd,rt_domain(did)%map_l2g,rt_domain(did)%gnlinks,nlinks,g_cd)
         if(my_id .eq. IO_id) then
            write(unit,*) "rt_domain(did)%gnlinks = ",rt_domain(did)%gnlinks
           write(unit,*) g_cd
         endif
#else
           write(unit,*) cd
#endif
          call flush(unit)
          close(unit)
    end subroutine check_channel
    subroutine smoth121(var,nlinks,maxv_p,from_node,to_node)
        implicit none
        integer,intent(in) ::  nlinks, maxv_p
        integer, intent(in), dimension(nlinks):: to_node
        integer, intent(in), dimension(nlinks):: from_node(nlinks,maxv_p)
        real, intent(inout), dimension(nlinks) :: var
        real, dimension(nlinks) :: vartmp
        integer :: i,j  , k, from,to
        integer :: plen
              vartmp = 0
              do i = 1, nlinks
                 to = to_node(i)
                 plen = from_node(i,1)
                 if(plen .gt. 1) then
                     do k = 1, plen-1
                         from = from_node(i,k+1)
                         if(to .gt. 0) then
                            vartmp(i) = vartmp(i)+0.25*(var(from)+2.*var(i)+var(to))
                         else
                            vartmp(i) = vartmp(i)+(2.*var(i)+var(from))/3.0
                         endif
                     end do
                     vartmp(i) = vartmp(i) /(plen-1)
                 else
                         if(to .gt. 0) then
                            vartmp(i) = vartmp(i)+(2.*var(i)+var(to)/3.0)
                         else
                            vartmp(i) = var(i)
                         endif
                 endif
              end do
              var = vartmp
    end subroutine smoth121

!   SUBROUTINE drive_CHANNEL for NHDPLUS
! ------------------------------------------------

     subroutine drive_CHANNEL_RSL(did, UDMP_OPT,KT, IXRT,JXRT,  &
        LAKEINFLORT, QSTRMVOLRT, TO_NODE, FROM_NODE, &
        TYPEL, ORDER, MAXORDER,   CH_LNKRT, &
        LAKE_MSKRT, DT, DTCT, DTRT_CH,MUSK, MUSX, QLINK, &
        CHANLEN, MannN, So, ChSSlp, Bw, Tw, Tw_CC, n_CC, &
        ChannK, RESHT, CVOL, QLAKEI, QLAKEO, LAKENODE, &
        QINFLOWBASE, CHANXI, CHANYJ, channel_option,  &
        nlinks,NLINKSL, LINKID, node_area, qout_gwsubbas, &
        LAKEIDA, LAKEIDM, NLAKES, LAKEIDX, &
#ifdef MPP_LAND
        nlinks_index,mpp_nlinks,yw_mpp_nlinks, &
        LNLINKSL, &
        gtoNode,toNodeInd,nToNodeInd,   &
#endif
         CH_LNKRT_SL, landRunOff  &
#ifdef WRF_HYDRO_NUDGING
       , nudge &
#endif
       , accSfcLatRunoff, accBucket                  &
       , qSfcLatRunoff,     qBucket                  &
       , QLateral, velocity, qloss                   &
       , HLINK                                       &
       , nsize , OVRTSWCRT, SUBRTSWCRT, channel_only, channelBucket_only, &
       channel_bypass)

       use module_UDMAP, only: LNUMRSL, LUDRSL
       use config_base, only: nlst

#ifdef WRF_HYDRO_NUDGING
       use module_RT_data, only: rt_domain
       use module_stream_nudging,  only: setup_stream_nudging,               &
                                         nudge_term_all,                     &
                                         nudgeWAdvance,                      &
                                         nudge_apply_upstream_muskingumCunge
#endif
      use module_channel_diversions, only: calculate_diversion, diversions_active  ! phase 49 (H5CHAN): + diversions_active
      use ieee_arithmetic, only: ieee_is_nan

       implicit none

! -------- DECLARATIONS ------------------------
       integer, intent(IN) :: did, IXRT,JXRT,channel_option, OVRTSWCRT, SUBRTSWCRT
       integer, intent(IN) :: NLAKES, NLINKSL, nlinks
       integer, intent(INOUT) :: KT   ! flag of cold start (1) or continue run.
       real, intent(IN), dimension(IXRT,JXRT)    :: QSTRMVOLRT
       real, intent(IN), dimension(IXRT,JXRT)    :: LAKEINFLORT
       real, intent(IN), dimension(IXRT,JXRT)    :: QINFLOWBASE
       real, dimension(ixrt,jxrt) :: landRunOff

       integer(kind=int64), intent(IN), dimension(IXRT,JXRT) :: CH_LNKRT
       integer(kind=int64), intent(IN), dimension(IXRT,JXRT) :: CH_LNKRT_SL

       integer, intent(IN), dimension(IXRT,JXRT) :: LAKE_MSKRT
       integer, intent(IN), dimension(:)         :: ORDER, TYPEL !--link
       integer(kind=int64), intent(in), dimension(:)     :: TO_NODE, FROM_NODE
       integer, intent(IN), dimension(:)     :: CHANXI, CHANYJ
       real, intent(IN), dimension(:)        :: MUSK, MUSX
       real, intent(IN), dimension(:)        :: CHANLEN
       real, intent(IN), dimension(:)        :: So, MannN
       real, intent(IN), dimension(:)        :: ChSSlp,Bw,Tw  !--properties of nodes or links
       real, intent(IN), dimension(:)        :: Tw_CC, n_CC   ! properties of compound channel
       real, intent(IN), dimension(:)        :: ChannK  !--channel infiltration
       real                                      :: Km, X
       real , intent(INOUT), dimension(:,:)  :: QLINK
       real , intent(INOUT), dimension(:)    :: HLINK

       logical, intent(in) :: channel_bypass

#ifdef WRF_HYDRO_NUDGING
       !! inout for applying previous nudge to upstream components of flow at gages
       real, intent(inout),    dimension(:)    :: nudge
#endif

       real, dimension(:), intent(inout)     :: QLateral !--lateral flow
       real, dimension(:), intent(out)       :: velocity, qloss
       real*8, dimension(:), intent(inout)     :: accSfcLatRunoff, accBucket
       real  , dimension(:), intent(out)     :: qSfcLatRunoff  ,   qBucket

       real ,  dimension(NLINKSL,2) :: tmpQLINK
       real, intent(IN)                          :: DT    !-- model timestep
       real, intent(IN)                          :: DTRT_CH  !-- routing timestep
       real, intent(INOUT)                       :: DTCT
       real                                      :: minDTCT !BF minimum routing timestep
       integer, intent(IN)                       :: MAXORDER
       real , intent(IN), dimension(:)   :: node_area

       !DJG GW-chan coupling variables...
       real, dimension(NLINKS)                   :: dzGwChanHead
       real, dimension(NLINKS)                   :: Q_GW_CHAN_FLUX     !DJG !!! Change 'INTENT' to 'OUT' when ready to update groundwater state...
       real, dimension(IXRT,JXRT)                :: ZWATTBLRT          !DJG !!! Match with subsfce/gw routing & Change 'INTENT' to 'INOUT' when ready to update groundwater state...

       !-- lake params
       integer(kind=int64), intent(IN), dimension(:)    :: LAKEIDM  !-- NHDPLUS lakeid for lakes to be modeled

       real, intent(INOUT), dimension(:)    :: RESHT    !-- reservoir height (m)
       real, intent(INOUT), dimension(:)    :: QLAKEI   !-- lake inflow (cms)
       real,                dimension(NLAKES)    :: QLAKEIP  !-- lake inflow previous timestep (cms)
       real, intent(INOUT), dimension(NLAKES)    :: QLAKEO   !-- outflow from lake used in diffusion scheme

       integer(kind=int64), intent(IN), dimension(:)    :: LAKENODE !-- outflow from lake used in diffusion scheme
       integer(kind=int64), intent(IN), dimension(:)   :: LINKID   !--  id of channel elements for linked scheme
       integer(kind=int64), intent(IN), dimension(:)   :: LAKEIDA  !--  (don't need) NHDPLUS lakeid for all lakes in domain
       integer, intent(IN), dimension(:)   :: LAKEIDX  !--  the sequential index of the lakes id by com id

       real, dimension(NLINKS)                   :: QSUM     !--mass bal of node
       real, dimension(NLAKES)                   :: QLLAKE   !-- lateral inflow to lake in diffusion scheme
       integer :: nsize

       !-- Local Variables
       integer                      :: i,j,k,t,m,jj,ii,lakeid, kk,KRT,node, UDMP_OPT
       integer                      :: DT_STEPS               !-- number of timestep in routing
       real                         :: Qup,Quc                !--Q upstream Previous, Q Upstream Current, downstream Previous
       real                         :: bo                     !--critical depth, bnd outflow just for testing

       real ,dimension(NLINKS)                          :: CD    !-- critical depth
       real, dimension(IXRT,JXRT)                       :: tmp
       real, dimension(nlinks)                          :: tmp2
       real, intent(INOUT), dimension(:)           :: CVOL

#ifdef MPP_LAND
       real*8,  dimension(LNLINKSL) :: LQLateral
       real*8,  dimension(LNLINKSL) :: tmpLQLateral
       real,  dimension(NLINKSL)    :: tmpQLateral

       integer nlinks_index(:)
       integer  iyw, yw_mpp_nlinks, mpp_nlinks
       real     ywtmp(ixrt,jxrt)
       integer LNLINKSL
       integer, dimension(:)         ::  toNodeInd
       integer(kind=int64), dimension(:,:)       ::  gtoNode
       integer  :: nToNodeInd
       real, dimension(nToNodeInd,2) :: gQLINK
#else
       real*8,  dimension(NLINKS) :: tmpLQLateral
       real,  dimension(NLINKSL) :: tmpQLateral
       real,  dimension(NLINKSL) :: LQLateral
#endif
       integer flag
       integer, intent(in) :: channel_only, channelBucket_only

       integer :: n, kk2, nt, nsteps  ! tmp
       real, intent(in), dimension(:) :: qout_gwsubbas
       real, allocatable,dimension(:) :: tmpQLAKEO, tmpQLAKEI, tmpRESHT
       integer, allocatable, dimension(:) :: tmpFinalResType
       real, allocatable,dimension(:) :: tmpAssimilatedValue
       character(len=256), allocatable,dimension(:) :: tmpAssimilatedSourceFile

       ! diversions
       real :: div_src, div_dst
       character(*), parameter :: free = '(*(g0,1x))'
       logical :: chn_dev   ! phase 49 (H5CHAN): reach routing sub-steps on the device

#ifdef MPP_LAND
       if(my_id .eq. io_id) then
#endif
            allocate(tmpQLAKEO(NLAKES))
            allocate(tmpQLAKEI(NLAKES))
            allocate(tmpRESHT(NLAKES))
            allocate(tmpFinalResType(nlakes))
#ifdef MPP_LAND
        endif
#endif

        QLAKEIP = 0
        CD = 0
        node = 1
        QSUM     = 0
        QLLAKE   = 0
        dzGwChanHead = 0.
        nsteps = (DT+0.5)/DTRT_CH

#ifdef WRF_HYDRO_NUDGING
         !! Initialize nudging for the current timestep.
         !! This establishes the data structure used to solve the nudges.
         call setup_stream_nudging(0)  !! always zero b/c at beginning of hydro timestep
#endif /* WRF_HYDRO_NUDGING */

!---------------------------------------------
if(channel_only .eq. 1 .or. channelBucket_only .eq. 1) then
#ifdef HYDRO_D
   write(6,*)  "channel_only or channelBucket_only is not zero. Special flux calculations."
   call flush(6)
#endif /* HYDRO_D */

!   if(nlst_rt(1)%output_channelBucket_influx .eq. 1 .or. &
!        nlst_rt(1)%output_channelBucket_influx .eq. 2       ) &
!        !! qScfLatRunoff = qLateral - qBucket
!        qSfcLatRunoff(1:NLINKSL) = qLateral(1:NLINKSL) - qout_gwsubbas(1:NLINKSL)

   if(nlst(1)%output_channelBucket_influx .eq. 1 .or. &
      nlst(1)%output_channelBucket_influx .eq. 2       ) then

      if(channel_only .eq. 1) &
        !! qScfLatRunoff = qLateral - qBucket
        qSfcLatRunoff(1:NLINKSL) = qLateral(1:NLINKSL) - qout_gwsubbas(1:NLINKSL)

      if(channelBucket_only .eq. 1) &
        !! qScfLatRunoff = qLateral - qBucket
        qSfcLatRunoff(1:NLINKSL) = qLateral(1:NLINKSL)

   end if

   if(nlst(1)%output_channelBucket_influx .eq. 3) &
        accSfcLatRunoff(1:NLINKSL) = qSfcLatRunoff * DT

else

   QLateral = 0 !! the variable solved in this section. Channel only knows this already.
   LQLateral = 0          !-- initial lateral flow to 0 for this reach

   tmpQLateral = 0  !! WHY DOES THIS tmp variable EXIST?? Only for accumulations??
   tmpLQLateral = 0

   ! NHDPLUS maping
   if(OVRTSWCRT .eq. 0)      then
      do k = 1, LNUMRSL
         ! get from land grid runoff
         do m = 1, LUDRSL(k)%ncell
            ii =  LUDRSL(k)%cell_i(m)
            jj =  LUDRSL(k)%cell_j(m)
            LQLateral(k) = LQLateral(k)+landRunOff(ii,jj)*LUDRSL(k)%cellweight(m)/1000 &
                 *LUDRSL(k)%cellArea(m)/DT
            tmpLQLateral(k) = tmpLQLateral(k)+landRunOff(ii,jj)*LUDRSL(k)%cellweight(m)/1000 &
                 *LUDRSL(k)%cellArea(m)/DT
         end do
      end do

#ifdef MPP_LAND
      call updateLinkV(tmpLQLateral, tmpQLateral)
#endif
      if(NLINKSL .gt. 0) then
         if (nlst(1)%output_channelBucket_influx .eq. 1 .or. &
             nlst(1)%output_channelBucket_influx .eq. 2      ) &
               qSfcLatRunoff(1:NLINKSL) = tmpQLateral(1:NLINKSL)
         if (nlst(1)%output_channelBucket_influx .eq. 3) &
              accSfcLatRunoff(1:NLINKSL) = accSfcLatRunoff(1:NLINKSL) + tmpQLateral(1:NLINKSL) * DT
      endif
      tmpLQLateral = 0  !! JLM:: These lines imply that squeege runoff does not count towards
      tmpQLateral = 0   !! JLM:: accumulated runoff to be output but it does for internal QLateral?
      !! JLM: But then the next accumulation is added to the amt before zeroing? result
      !! JLM: should be identical to LQLateral.... I'm totally mystified.
   endif

   !! JLM:: if ovrtswcrt=0 and subrtswcrt=1, then this accumulation is calculated twice for LQLateral???
   !! This impiles that if overland routing is off and subsurface routing is on, that
   !! qstrmvolrt represents only the subsurface contribution to the channel.
   if(OVRTSWCRT .ne. 0 .or. SUBRTSWCRT .ne. 0 ) then
      do k = 1, LNUMRSL
         ! get from channel grid
         do m = 1, LUDRSL(k)%ngrids
            ii =  LUDRSL(k)%grid_i(m)
            jj =  LUDRSL(k)%grid_j(m)
            LQLateral(k) = LQLateral(k) + QSTRMVOLRT(ii,jj)*LUDRSL(k)%weight(m)/1000 &
                 *LUDRSL(k)%nodeArea(m)/DT
            tmpLQLateral(k) = tmpLQLateral(k) + QSTRMVOLRT(ii,jj)*LUDRSL(k)%weight(m)/1000 &
                 *LUDRSL(k)%nodeArea(m)/DT
         end do
      end do

#ifdef MPP_LAND
      call updateLinkV(tmpLQLateral, tmpQLateral)
#endif

      !! JLM:: again why output in this conditional ?? why not just output QLateral
      !! after this section ????
      if(NLINKSL .gt. 0) then
         if(nlst(1)%output_channelBucket_influx .eq. 1 .OR. &
            nlst(1)%output_channelBucket_influx .eq. 2       ) &
              qSfcLatRunoff(1:NLINKSL) = tmpQLateral(1:NLINKSL)
         if(nlst(1)%output_channelBucket_influx .eq. 3) &
              accSfcLatRunoff(1:NLINKSL) = accSfcLatRunoff(1:NLINKSL) + tmpQLateral(1:NLINKSL) * DT
      end if

   endif

#ifdef MPP_LAND
   call updateLinkV(LQLateral, QLateral(1:NLINKSL))
#else
   call hydro_stop("fatal error: NHDPlus only works for parallel now.")
   QLateral = LQLateral
#endif
endif !! (channel_only .eq. 1 .or. channelBucket_only .eq. 1) then; else; endif


!---------------------------------------------
!! If not running channelOnly, here is where the bucket model is picked up
if(channel_only .eq. 1) then
#ifdef HYDRO_D
   write(6,*)  "channel_only is not zero. No bucket."
   call flush(6)
#endif /* HYDRO_D */
else
   !! REQUIRE BUCKET MODEL ON HERE?
   if(NLINKSL .gt. 0) QLateral(1:NLINKSL) = QLateral(1:NLINKSL) + qout_gwsubbas(1:NLINKSL)
endif  !! if(channel_only .eq. 1) then; else; endif

if(nlst(1)%output_channelBucket_influx .eq. 1 .or. &
   nlst(1)%output_channelBucket_influx .eq. 2       ) &
      qBucket(1:NLINKSL) = qout_gwsubbas(1:NLINKSL)

if(nlst(1)%output_channelBucket_influx .eq. 3) &
     accBucket(1:NLINKSL) = accBucket(1:NLINKSL) + qout_gwsubbas(1:NLINKSL) * DT

! Skip this section if we are NOT running any actual channel routing
if (.not. channel_bypass) then

!-- phase 49 (H5CHAN) begin: device path selector (.false. = host statements below)
chn_dev = .false.
#if defined(MPP_LAND) && !defined(HYDRO_D) && !defined(WRF_HYDRO_NUDGING)
if (did .eq. 1) then
   if (hydro_gpu_enabled()) then
      if (channel_option .eq. 1 .or. channel_option .eq. 2) then
         chn_dev = chn_reach_ready(.true., diversions_active, channel_option, NLINKSL, nToNodeInd, &
            size(gtoNode,1), size(gtoNode,2), gtoNode, TYPEL, MannN, So, ChSSlp, Bw)
      end if
   end if
end if
#endif
!-- phase 49 (H5CHAN) end

!---------------------------------------------
!       QLateral = QLateral / nsteps
do nt = 1, nsteps

#ifdef MPP_LAND
  if (chn_dev) then   ! phase 49 (H5CHAN)
#if !defined(HYDRO_D) && !defined(WRF_HYDRO_NUDGING)
   call chn_reach_bcast_dev(NLINKSL, size(QLINK,1), QLINK, toNodeInd, nToNodeInd)
#endif
  else
   gQLINK = 0
   call gbcastReal2(toNodeInd,nToNodeInd,QLINK(1:NLINKSL,2), NLINKSL, gQLINK(:,2))
   call gbcastReal2(toNodeInd,nToNodeInd,QLINK(1:NLINKSL,1), NLINKSL, gQLINK(:,1))
  endif   ! phase 49 (H5CHAN)
   !---------- route other reaches, with upstream inflow
#endif

   tmpQlink = 0
#ifdef MPP_LAND
   if(my_id .eq. io_id) then
#endif
      tmpQLAKEO = QLAKEO
      tmpQLAKEI = QLAKEI
      tmpRESHT = RESHT
      tmpFinalResType = rt_domain(did)%final_reservoir_type
      tmpAssimilatedValue = rt_domain(did)%reservoir_assimilated_value
      tmpAssimilatedSourceFile = rt_domain(did)%reservoir_assimilated_source_file

#ifdef MPP_LAND
   endif
#endif

!-- phase 49 (H5CHAN) begin
  if (chn_dev) then
#if defined(MPP_LAND) && !defined(HYDRO_D) && !defined(WRF_HYDRO_NUDGING)
   call chn_reach_links_dev(.true., did, channel_option, NLINKSL, size(QLINK,1), QLINK, QLateral, HLINK, &
      velocity, qloss, TYPEL, LINKID, MUSK, MUSX, So, CHANLEN, MannN, ChSSlp, Bw, Tw, Tw_CC, n_CC, ChannK, &
      DTRT_CH, gtoNode, nToNodeInd, LAKEIDX, NLAKES, RESHT, QLAKEO, QLAKEI)
#endif
  else
!-- phase 49 (H5CHAN) end
   do k = 1,NLINKSL

      Quc  = 0
      Qup  = 0

      !process as standard link or a lake inflow link, or lake outflow link
      ! link flowing out of lake, accumulate all the inflows with the revised TO_NODEs
      ! TYPEL = -999 stnd; TYPEL=1 outflow from lake; TYPEL = 3 inflow to a lake

      if(TYPEL(k) .ne. 2) then ! don't process internal lake links only

#ifdef MPP_LAND
         !using mapping index
         do n = 1, gtoNODE(k,1)
            m = gtoNODE(k,n+1)
            !! JLM - I think gQLINK(,2) is actually previous. Global array never sees current. Seeing
            !! current would require global communication at the end of each loop through k
            !! (=kth reach). Additionally, how do you synchronize to make sure the upstream are all
            !! done before doing the downstream?
            if(gQLINK(m,2) .gt. 0)   Quc = Quc + gQLINK(m,2)  !--accum of upstream inflow of current timestep (2)
            if(gQLINK(m,1) .gt. 0)   Qup = Qup + gQLINK(m,1)  !--accum of upstream inflow of previous timestep (1)
         end do ! do i
#else
         do m = 1, NLINKSL
            if (LINKID(k) .eq. TO_NODE(m)) then
               Quc = Quc + QLINK(m,2)  !--accum of upstream inflow of current timestep (2)
               Qup = Qup + QLINK(m,1)  !--accum of upstream inflow of previous timestep (1)
            endif
         end do ! do m
#endif
      endif !note that we won't process type 2 links, since they are internal to a lake


      !yw ### process each link k,
      !       There is a situation that different k point to the same LAKEIDX
      !        if(TYPEL(k) .eq. 1 .and. LAKEIDX(k) .gt. 0) then   !--link is a reservoir
      if(TYPEL(k) .eq. 1 ) then   !--link is a reservoir

         lakeid = LAKEIDX(k)
         if(lakeid .ge. 0) then

            ! Calls run for a single reservoir depending on its type as
            ! in whether it uses level pool, machine learning, or persistence.
            ! Inflow, lateral inflow, water elevation, and the routing period
            ! are passed in. Updated outflow and water elevation are returned.
            call rt_domain(did)%reservoirs(lakeid)%ptr%run(Qup, Quc, 0.0, &
                 RESHT(lakeid), tmpQLINK(k,2), DTRT_CH, rt_domain(did)%final_reservoir_type(lakeid), &
                 rt_domain(did)%reservoir_assimilated_value(lakeid), rt_domain(did)%reservoir_assimilated_source_file(lakeid))

            ! TODO: Encapsulate the lake state variable for water elevation (RESHT(lakeid))
            !       inside the reservoir module, but it requires a redesign of the lake
            !       MPI communication model.

            QLAKEO(lakeid)  = tmpQLINK(k,2) !save outflow to lake
            QLAKEI(lakeid)  = Quc           !save inflow to lake
         endif
105      continue


      elseif (channel_option .eq. 1) then  !muskingum routing
         Km = MUSK(k)
         X = MUSX(k)
         tmpQLINK(k,2) = MUSKING(k,Qup,(Quc+QLateral(k)),QLINK(k,1),DTRT_CH,Km,X) !upstream plust lateral inflow

      elseif (channel_option .eq. 2) then ! muskingum cunge, don't process internal lake nodes TYP=2
         !              tmpQLINK(k,2) = MUSKINGCUNGE(k,Qup, Quc, QLINK(k,1), &
         !                  QLateral(k), DTRT_CH, So(k),  CHANLEN(k), &
         !                  MannN(k), ChSSlp(k), Bw(k), Tw(k) )

         ! HANDLE DIVERSIONS

         call calculate_diversion(LINKID(k), Quc, div_src, div_dst)

         if (div_src /= 0) then
            ! remove from upstream
#ifdef HYDRO_D
            print free, "DEBUG: diverting", div_src, "of", Quc, "from link id =", LINKID(k) !, "on processor", my_id
            if (div_src > Quc) &
               print free, "DEBUG WARNING: diverted flow (", div_src, ") exceeds total flow, zeroing."
#endif
            Quc = max(0.0, Quc - div_src)
            Qup = max(0.0, Qup - div_src)
         end if

         if (div_dst /= 0) then
            ! apply observed value to downstream
#ifdef HYDRO_D
            print free, "DEBUG: diverting", div_dst, "to link id =", LINKID(k) !, "on processor", my_id
#endif
            Qup = div_dst
            Quc = div_dst
            tmpQLINK(k,2) = div_dst

            ! reset any NaNs that got through
            if (ieee_is_nan(div_dst)) then
               ! fallback to zero if div_dst is NaN
               if (ieee_is_nan(QLINK(k,1))) QLINK(k,1) = 0.0
               if (ieee_is_nan(QLINK(k,2))) QLINK(k,2) = 0.0
            else
               if (ieee_is_nan(QLINK(k,1))) QLINK(k,1) = tmpQLINK(k,2)
               if (ieee_is_nan(QLINK(k,2))) QLINK(k,2) = tmpQLINK(k,2)
            end if
         end if

#ifdef WRF_HYDRO_NUDGING
         call nudge_apply_upstream_muskingumCunge( Qup,  Quc,  nudge(k),  k )
#endif

         call SUBMUSKINGCUNGE(&
              tmpQLINK(k,2), velocity(k), qloss(k), LINKID(k),     Qup,        Quc, QLINK(k,1), &
              QLateral(k),   DTRT_CH,     So(k), CHANLEN(k),                  &
              MannN(k),      ChSSlp(k),   Bw(k), Tw(k), Tw_CC(k), n_CC(k), HLINK(k), ChannK(k) )

      else
#ifdef HYDRO_D
         print *, " no channel option selected"
#endif
         call hydro_stop("drive_CHANNEL")
      endif

   end do  !--k links
  endif   ! phase 49 (H5CHAN)


#ifdef MPP_LAND
   call updateLake_seq(QLAKEO,nlakes,tmpQLAKEO)
   call updateLake_seq(QLAKEI,nlakes,tmpQLAKEI)
   call updateLake_seq(RESHT,nlakes,tmpRESHT)
   call updateLake_seqInt(rt_domain(did)%final_reservoir_type, nlakes, tmpFinalResType)
   call updateLake_seq(rt_domain(did)%reservoir_assimilated_value, nlakes, tmpAssimilatedValue)
   !call updateLake_seq_char(rt_domain(did)%reservoir_assimilated_source_file, nlakes, tmpAssimilatedSourceFile)
#endif

  if (chn_dev) then   ! phase 49 (H5CHAN)
#if defined(MPP_LAND) && !defined(HYDRO_D) && !defined(WRF_HYDRO_NUDGING)
   call chn_reach_copy_dev(.true., NLINKSL, size(QLINK,1), QLINK, TYPEL)
#endif
  else
   do k = 1, NLINKSL !tmpQLINK?
      if(TYPEL(k) .ne. 2) then   !only the internal lake nodes don't have info.. but need to save QLINK of lake out too
         QLINK(k,2) = tmpQLINK(k,2)
      endif
      QLINK(k,1) = QLINK(k,2)    !assigng link flow of current to be previous for next time step
   end do
  endif   ! phase 49 (H5CHAN)


#ifdef WRF_HYDRO_NUDGING
   if(.not. nudgeWAdvance) call nudge_term_all(qlink, nudge, int(nt*dtrt_ch))
#endif /* WRF_HYDRO_NUDGING */


!#ifdef HYDRO_D
!   print *, "END OF ALL REACHES...",KRT,DT_STEPS
!#endif

end do  ! nsteps

endif ! channel_bypass

if (KT .eq. 1) KT = KT + 1

#ifdef MPP_LAND
if(my_id .eq. io_id)      then
   if(allocated(tmpQLAKEO))  deallocate(tmpQLAKEO)
   if(allocated(tmpQLAKEI))  deallocate(tmpQLAKEI)
   if(allocated(tmpRESHT))  deallocate(tmpRESHT)
   if(allocated(tmpFinalResType)) deallocate(tmpFinalResType)
endif
#endif

if (KT .eq. 1) KT = KT + 1  ! redundant?

end subroutine drive_CHANNEL_RSL

! ----------------------------------------------------------------

#if defined(MPP_LAND) && !defined(HYDRO_D)
!===================================================================================================
! phase 49 (H5CHAN): channel routing on the GPU (selected by hydro_gpu_enabled(); HYDRO_GPU_FORCE_HOST=1
! keeps the unchanged host statements). Two parts:
!  (a) gridded diffusive wave (channel_option 3): chn_diff_ready (one-time host checks + CSR lists) and
!      chn_diff_dev (the DTCT/Courant loop of drive_CHANNEL; node loops = kernels, scatter-adds = ordered
!      gathers, halos = device channel halos via MPP_LAND_COM_GRP_DEV, lakes = host calls).
!  (b) reach routing (channel_option 1/2, drive_CHANNEL and drive_CHANNEL_RSL): within one routing
!      sub-step every link only reads the previous sub-step values broadcast in gQLINK (Jacobi), so the
!      links are independent: one thread per link, upstream inflows summed in the gtoNode order of the
!      host; reservoirs (TYPEL 1) stay host calls after the kernel; MPI gathers/broadcasts stay host.
! Device functions are statement-preserving copies (chd_*): scalars by VALUE, loop-carried locals
! VOLATILE, error STOPs replaced by host checks of static data (done once) or error codes.
! Every routine that launches kernels ends with !$acc wait(1) (host/MPI readers follow).
!===================================================================================================

   real function chd_sgnf(val)
!$acc routine seq
      implicit none
      real, value :: val
      if (val .lt. 0) then
         chd_sgnf= -1.
      elseif (val.gt.0) then
         chd_sgnf= 1.
      else
         chd_sgnf= 0.
      endif
   end function chd_sgnf

   real function chd_areaf(AREA,Bw,h,z)
!$acc routine seq
      implicit none
      real, value :: AREA, Bw, z, h
      chd_areaf = (Bw+z*h)*h-AREA       !-- Flow area
   end function chd_areaf

   ! DIFFUSION(nod,z1,z20,h1,h2,dx,n,Bw,Cs) without the coefficient check (checked once on the host in
   ! chn_diff_ready: every node of the loop reaches DIFFUSION in the first call, so the host path stops there).
   real function chd_diffusion(z1,z20,h1,h2,dx,n,Bw,Cs)
!$acc routine seq
      implicit none
      real, value :: z1, z20, h1, h2, dx, n, Bw, Cs
      real    :: R, AREA, z2, z, w, Ku, Kd, Kf, Sf, sgn, dzx

      dzx = (z1 - z20)/dx
      if(dzx .lt. 0.002) then
         z2 = z1 - dx*0.002
      else
         z2 = z20
      endif

      if(abs(z1-z2) .gt. 1.0E5) then
         Sf = ((h1-h2))/dx  !-- compute the friction slope
      else
         Sf = ((z1-z2)+(h1-h2))/dx  !-- compute the friction slope
      endif

      sgn = chd_sgnf(Sf)             !-- establish sign

      w = 0.5*(sgn + 1.)         !-- compute upstream or downstream weighting

      z = 1.0/Cs                   !--channel side distance (m)
      R = ((Bw + z*h1)*h1) / (Bw+ 2.0*h1*sqrt(1.0 + z*z)) !-- Hyd Radius
      AREA = (Bw + z*h1)*h1        !-- Flow area
      Ku = (1.0/n)*(R**(2./3.))*AREA     !-- convenyance

      R = ((Bw + z*h2)*h2)/(Bw + 2.0*h2*sqrt(1.0 + z*z)) !-- Hyd Radius
      AREA = (Bw + z*h2)*h2        !-- Flow area
      Kd = (1.0/n)*(R**(2.0/3.0))*AREA     !-- convenyance

      Kf =  (1.0-w)*Kd + w*Ku      !-- conveyance
      chd_diffusion = Kf * sqrt(abs(Sf))*sgn
   end function chd_diffusion

   ! HEAD(idx,AREA,Bw,z): bisection for the depth (no transcendental).
   real function chd_head(AREA,Bw,z)
!$acc routine seq
      implicit none
      real, value :: AREA, Bw, z
      real :: test
      real, volatile :: hl, hu, hr, hrold, fl, fr, error
      integer, volatile :: maxiter

      error = 1.0
      maxiter = 0
      hl = 0.00001   !-- minimum depth is small
      hu = 30.  !-- assume maximum depth is 30 meters

      if (AREA .lt. 0.00001) then
         hr = 0.
      else
         do while ((chd_areaf(AREA,BW,hl,z)*chd_areaf(AREA,BW,hu,z)) .gt. 0.0 .and. maxiter .lt. 100)
            !-- allows for larger , smaller heads
            if(AREA .lt. 1.) then
               hl=hl/2
            else
               hu = hu * 2
            endif
            maxiter = maxiter + 1
         end do

         maxiter =0
         hr = 0
         fl = chd_areaf(AREA,Bw,hl,z)
         do while (error .gt. 0.0001 .and. maxiter < 1000)
            hrold = hr
            hr = (hl+hu)/2
            fr =  chd_areaf(AREA,Bw,hr,z)
            maxiter = maxiter + 1
            if (hr .ne. 0) then
               error = abs((hr - hrold)/hr)
            endif
            test = fl * fr
            if (test.lt.0) then
               hu = hr
            elseif (test.gt.0) then
               hl=hr
               fl = fr
            else
               error = 0.0
            endif
         end do
      endif
      chd_head = hr
   end function chd_head

   real function chd_musking(qup,quc,qdp,dt,Km,X)
!$acc routine seq
      implicit none
      real, value :: qup, quc, qdp, dt, Km, X
      real :: C1, C2, C3, dth
      dth = dt/3600.    !hours in timestep
      C1 = (dth - 2.0 *Km*X)/(2.0*Km*(1.0-X)+dth)
      C2 = (dth+2.0*Km*X)/(2.0*Km*(1.0-X)+dth)
      C3 = (2.0*Km*(1.0-X)-dth)/(2.0*Km*(1.0-X)+dth)
      chd_musking = (C1*quc)+(C2*qup)+(C3*qdp)
   end function chd_musking

   ! SUBMUSKINGCUNGE copy. Outputs (qdc, vel, qloss, depth) are the caller's local scalars. ierr: 1 =
   ! channel-coefficient error (checked on the host before, unreachable), 2 = D is 0; iwconv/iwloss = the
   ! two host WARNING prints (counted by the caller, reported on the host).
   subroutine chd_submc(qdc, vel, qloss, depth, ierr, iwconv, iwloss, &
                        qup, quc, qdp, ql, dt, So, dx, n, Cs, Bw, Tw, TwCC, nCC, ChannK)
!$acc routine seq
      implicit none
      real, intent(inout) :: qdc, vel, qloss, depth
      integer, intent(out) :: ierr, iwconv, iwloss
      real, value :: qup, quc, qdp, ql, dt, So, dx, n, Cs, Bw, Tw, TwCC, nCC, ChannK

      real, volatile :: C1, C2, C3, C4, Km, X, Ck, Twl, AREA, AREAC, R, WP, WPC
      real, volatile :: h, h_0, h_1, Qj_0, Qj, D, aerror, rerror, WPk
      integer, volatile :: iter, maxiter, tries
      real    :: Z, bfd, modK, a, b, c, mindepth

      ierr = 0
      iwconv = 0
      iwloss = 0

      modK = 0.15

      c = 0.52           !-- coefficnets for finding dx/Ckdt
      b = 1.15
      a = 0.0
      maxiter  = 100
      mindepth = 0.01
      aerror = 0.01
      rerror = 1.0
      tries = 0
      ! phase 49 (H5CHAN) upstream fix (also in SUBMUSKINGCUNGE): the no-flow branch reads WPk, D, C4
      ! (qloss) without setting them; give them defined values (no effect on any flowing link).
      WPk = 0.0
      C4 = 0.0
      D = dt

!-------------  locals
      if(Cs .eq. 0.00000000) then
         z = 1.0
      else
         z = 1.0/Cs          !channel side distance (m)
      endif

      if(Bw .gt. Tw) then   !effectively infinite deep bankful
         bfd = Bw/0.00001
      elseif (Bw .eq. Tw) then
         bfd =  Bw/(2.0*z)  !bankfull depth is effectively
      else
         bfd =  (Tw - Bw)/(2.0*z)  !bankfull depth (m)
      endif

      if (n .le. 0.0 .or. So .le. 0.0 .or. z .le. 0.0 .or. Bw .le. 0.0) then
         ierr = 1
         return
      end if

!-------------  Secant Method
      depth = max(depth, 0.0)
      h     = (depth * 1.33) + mindepth !1.50 of  depth
      h_0   = (depth * 0.67)            !0.50 of depth

      if(ql .gt. 0.0 .or. qup .gt. 0.0 .or. qdp .gt. 0.0) then  !only solve if there's water to flux

110      continue

         Qj_0  = 0.0                       !- initial flow of lower interval
         iter   = 0

         do while (rerror .gt. 0.01 .and. aerror .ge. mindepth .and. iter .le. maxiter)

            WPC    = 0.0
            AREAC  = 0.0

            !----- lower interval  --------------------

            Twl = Bw + 2.0*z*h_0      !--top surface water width of the channel inflow

            if ( (h_0 .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) ) then !water outside of defined channel
               AREA =  (Bw + bfd * z) * bfd
               AREAC = (TwCC * (h_0 -bfd)) !assume compound component is rect. chan, that's 3 times the Tw
               WP = (Bw + 2.0 * bfd * sqrt(1.0 + z*z))
               WPC = TwCC + (2.0 * (h_0-bfd)) !WPC is 2 times the Tw
               WPk = WP + WPC*MIN((h_0/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod.
               R   = (AREA + AREAC)/(WP +WPC)  ! hydraulic radius
            else
               AREA = (Bw + h_0 * z ) * h_0
               WP = (Bw + 2.0 * h_0 * sqrt(1.0 + z*z))
               WPk = WP*MIN((h_0/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod.
               if(WP .gt. 0.0) then
                  R = AREA/ WP
               else
                  R = 0.0
               endif

            endif

            if ( (h_0 .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) ) then !water outside of defined channel
               !weight the celerity by the contributing area, and assume that the mannings
               !of the spills is 2x the manning of the channel
               Ck = max(0.0,((sqrt(So)/n)*((5./3.)*R**(2./3.) - &
                  ((2./3.)*R**(5./3.)*(2.0*sqrt(1.0 + z*z)/(Bw+2.0*bfd*z))))*AREA &
                  + ((sqrt(So)/(nCC))*(5./3.)*(h_0-bfd)**(2./3.))*AREAC)/(AREA+AREAC))
            else
               if(h_0 .gt. 0.0) then
                  Ck = max(0.0,(sqrt(So)/n)*((5./3.)*R**(2./3.) - &
                     ((2./3.)*R**(5./3.)*(2.0*sqrt(1.0 + z*z)/(Bw+2.0*h_0*z)))))
               else
                  Ck = 0.0
               endif
            endif

            if(Ck .gt. 0.000000) then
               Km = max(dt,dx/Ck)
            else
               Km = dt
            endif

            if ( (h_0 .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) .and. (Ck .gt. 0.0) ) then
               !water outside of defined channel
               X = min(0.5,max(0.0,0.5*(1-(Qj_0/(2.0*TwCC*So*Ck*dx)))))
            else
               if(Ck .gt. 0.0) then
                  X = min(0.5,max(0.0,0.5*(1-(Qj_0/(2.0*Twl*So*Ck*dx)))))
               else
                  X = 0.5
               endif
            endif

            D = (Km*(1.000 - X) + dt/2.0000)              !--seconds
            if(D .eq. 0.0) then
               ierr = 2
               return
            endif

            C1 =  (Km*X + dt/2.000000)/D
            C2 =  (dt/2.0000 - Km*X)/D
            C3 =  (Km*(1.00000000-X)-dt/2.000000)/D
            if(ChannK .le. 0.0) then ! Disable channel loss for zero ChannK
               C4 =  (ql*dt)/D
            else
               C4 =  ((ql - (ChannK * dx * WPk))*dt)/D  !-- TML: Loss adjusted by dt/D, closes water balance
            endif

            if((WP+WPC) .gt. 0.0) then  !avoid divide by zero
               ! Another sanity check, prevent channel loss from exceeding flow
               if( (C4 .lt. 0.0) .and. (abs(C4) .gt. (C1*qup)+(C2*quc)+(C3*qdp)) )  then
                  C4 = -((C1*qup)+(C2*quc)+(C3*qdp))
               endif
               Qj_0 =  ((C1*qup)+(C2*quc)+(C3*qdp) + C4) - ((1/(((WP*n)+(WPC*nCC))/(WP+WPC))) * &
                  (AREA+AREAC) * (R**(2./3.)) * sqrt(So)) !f0(x)
            endif

            !--upper interval -----------
            WPC    = 0.0
            AREAC  = 0.0

            Twl = Bw + 2.0*z*h                    !--top width of the channel inflow

            if ( (h .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) ) then !water outside of defined channel
               AREA =  (Bw + bfd * z) * bfd
               AREAC = (TwCC * (h-bfd)) !assume compound component is rect. chan, that's 3 times the Tw
               WP = (Bw + 2.0 * bfd * sqrt(1.0 + z*z))
               WPC = TwCC + (2.0*(h-bfd)) !the additional wetted perimeter
               WPk = WP + WPC*MIN((h/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod.
               R   = (AREA + AREAC)/(WP +WPC)
            else
               AREA = (Bw + h * z ) * h
               WP = (Bw + 2.0 * h * sqrt(1.000000 + z*z))
               WPk = WP*MIN((h/(modK*SQRT(Bw))),1.0)  ! KINEROS2 Mod.
               if(WP .gt. 0.0) then
                  R = AREA/WP
               else
                  R = 0.0
               endif
            endif

            if ( (h .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) ) then
               !water outside of defined channel, assumed rectangular, 3x TW and n = 3x
               Ck = max(0.0,((sqrt(So)/n)*((5./3.)*R**(2./3.) - &
                  ((2./3.)*R**(5./3.)*(2.0*sqrt(1.0 + z*z)/(Bw + 2.0*bfd*z))))*AREA &
                  + ((sqrt(So)/(nCC))*(5./3.)*(h-bfd)**(2./3.))*AREAC)/(AREA+AREAC))
            else
               if(h .gt. 0.0) then !avoid divide by zero
                  Ck = max(0.0,(sqrt(So)/n)*((5./3.)*R**(2./3.) - &
                     ((2./3.)*R**(5./3.)*(2.0 * sqrt(1.0 + z*z)/(Bw + 2.0*h*z)))))
               else
                  Ck = 0.0
               endif
            endif

            if(Ck .gt. 0.0) then
               Km = max(dt,dx/Ck)
            else
               Km = dt
            endif

            if ( (h .gt. bfd) .and. (TwCC .gt. 0.0) .and. (nCC .gt. 0.0) .and. (Ck .gt. 0.0) ) then
               !water outside of defined channel
               X = min(0.5,max(0.25,0.5*(1-(((C1*qup)+(C2*quc)+(C3*qdp) + C4)/(2.0*TwCC*So*Ck*dx)))))
            else
               if(Ck .gt. 0.0) then
                  X = min(0.5,max(0.25,0.5*(1-(((C1*qup)+(C2*quc)+(C3*qdp) + C4)/(2.0*Twl*So*Ck*dx)))))
               else
                  X = 0.5
               endif
            endif

            D = (Km*(1 - X) + dt/2)              !--seconds
            if(D .eq. 0.0) then
               ierr = 2
               return
            endif

            C1 =  (Km*X + dt/2.000000)/D
            C2 =  (dt/2.000000 - Km*X)/D
            C3 =  (Km*(1.000000-X)-dt/2.000000)/D
            if(ChannK .le. 0.0) then ! Disable channel loss for zero ChannK
               C4 =  (ql*dt)/D
            else
               C4 =  ((ql - (ChannK * dx * WPk))*dt)/D  !-- TML: Loss adjusted by dt/D, closes water balance
            endif

            if( (C4 .lt. 0.0) .and. (abs(C4) .gt. (C1*qup)+(C2*quc)+(C3*qdp)))  then
               C4 = -((C1*qup)+(C2*quc)+(C3*qdp))
            endif

            if((WP+WPC) .gt. 0.0) then
               if( (C4 .lt. 0.0) .and. (abs(C4) .gt. (C1*qup)+(C2*quc)+(C3*qdp)))  then
                  C4 = -((C1*qup)+(C2*quc)+(C3*qdp))
               endif
               Qj =  ((C1*qup)+(C2*quc)+(C3*qdp) + C4) - ((1.0000000/(((WP*n)+(WPC*nCC))/(WP+WPC))) * &
                  (AREA+AREAC) * (R**(2./3.)) * sqrt(So)) !f(x)
            endif

            if(Qj_0-Qj .ne. 0.0) then
               h_1 = h - ((Qj * (h_0 - h))/(Qj_0 - Qj)) !update h, 3rd estimate
               if(h_1 .lt. 0.0) then
                  h_1 = h
               endif
            else
               h_1 = h
            endif

            if(h .gt. 0.0) then
               rerror = abs((h_1 - h)/h) !relative error is new estatimate and 2nd estimate
               aerror = abs(h_1 -h)      !absolute error
            else
               rerror = 0.0
               aerror = 0.9
            endif

            h_0  = max(0.0,h)
            h    = max(0.0,h_1)
            iter = iter + 1

            if( h .lt. mindepth) then  ! exit loop if depth is very small
               goto 111
            endif

         end do

111      continue

         if(iter .ge. maxiter) then

            tries = tries + 1
            if(tries .le. 4) then  ! expand the search space
               h     =  h * 1.33
               h_0   =  h_0 * 0.67
               maxiter = maxiter + 25 !and increase the number of allowable iterations
               goto 110
            endif

            iwconv = 1      ! host: "Musk Cunge WARNING: Failure to converge" (+ diagnostics)
         endif

         if(((C1*qup)+(C2*quc)+(C3*qdp) + C4) .lt. 0.0) then
            if( (C4 .lt. 0.0) .and. (abs(C4) .gt. (C1*qup)+(C2*quc)+(C3*qdp)) )  then ! channel loss greater than water in chan
               qdc = 0.0
            else
               qdc = MAX( ( (C1*qup)+(C2*quc) + C4),((C1*qup)+(C3*qdp) + C4) )
            endif
         else
            qdc =  ((C1*qup)+(C2*quc)+(C3*qdp) + C4) !-- pg 295 Bedient huber

         endif

         Twl = Bw + (2.0*z*h)
         R = (h*(Bw + Twl) / 2.0) / (Bw + 2.0*(((Twl - Bw) / 2.0)**2.0 + h**2)**0.5)
         vel =  (1./n) * (R **(2.0/3.0)) * sqrt(So)  ! average velocity in m/s
         depth = h

      else   ! no flow to route
         qdc = 0.0
         depth = 0.0
      endif

      qloss = (ChannK * dx * WPk) ! TML -- Compute qloss to pass

      if((qloss*dt)/D > ((ql*dt)/D - C4)) then
         qloss = ql - C4*(D/dt)
         if ((qloss < 0) .and. (ChannK /= 0)) then
            iwloss = 1      ! host: 'WARNING CHANNEL LOSS IS NEGATIVE'
         endif
      endif
   end subroutine chd_submc

!---------------------------------------------------------------------------------------------------
! small device kernels (explicit-shape dummies only, default(present): managed arrays)
!---------------------------------------------------------------------------------------------------
   subroutine chk_cp(n, dst, src)
      implicit none
      integer, intent(in) :: n
      real :: dst(n)
      real, intent(in) :: src(n)
      integer :: k
!$acc parallel loop gang vector default(present) async(1)
      do k = 1, n
         dst(k) = src(k)
      end do
   end subroutine chk_cp

   subroutine chk_set(n, a, v)
      implicit none
      integer, intent(in) :: n
      real :: a(n)
      real, value :: v
      integer :: k
!$acc parallel loop gang vector default(present) async(1)
      do k = 1, n
         a(k) = v
      end do
   end subroutine chk_set

   subroutine chk_set8(n, a)
      implicit none
      integer, intent(in) :: n
      real*8 :: a(n)
      integer :: k
!$acc parallel loop gang vector default(present) async(1)
      do k = 1, n
         a(k) = 0.
      end do
   end subroutine chk_set8

   ! channel-node halo, pack: tmp_inout = -999 everywhere, then the node values on the 4-line frame
   ! (the host fills the same cells with the same values; order is irrelevant).
   subroutine chk_chpack(ix, jy, n, ll, v, g)
      implicit none
      integer, intent(in) :: ix, jy, n
      integer(kind=int64), intent(in) :: ll(ix,jy)
      real, intent(in) :: v(n)
      real :: g(ix,jy)
      integer :: i, j
!$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = 1, jy
         do i = 1, ix
            g(i,j) = -999
            if (n .gt. 0) then
               if (i .le. 2 .or. i .ge. ix-1 .or. j .le. 2 .or. j .ge. jy-1) then
                  if (ll(i,j) .gt. 0) g(i,j) = v(ll(i,j))
               end if
            end if
         end do
      end do
   end subroutine chk_chpack

   ! unpack: Link_V(Link_location) = tmp_inout on the frame where both are valid. Link_location is
   ! injective on the frame (checked in chn_diff_ready), so threads never write the same node.
   subroutine chk_chunpack(ix, jy, n, ll, v, g)
      implicit none
      integer, intent(in) :: ix, jy, n
      integer(kind=int64), intent(in) :: ll(ix,jy)
      real :: v(n)
      real, intent(in) :: g(ix,jy)
      integer :: i, j
!$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = 1, jy
         do i = 1, ix
            if (i .le. 2 .or. i .ge. ix-1 .or. j .le. 2 .or. j .ge. jy-1) then
               if ((ll(i,j) .gt. 0) .and. (g(i,j) .ne. -999)) v(ll(i,j)) = g(i,j)
            end if
         end do
      end do
   end subroutine chk_chunpack

   subroutine chk_chpack8(ix, jy, n, ll, v, g)
      implicit none
      integer, intent(in) :: ix, jy, n
      integer(kind=int64), intent(in) :: ll(ix,jy)
      real*8, intent(in) :: v(n)
      real*8 :: g(ix,jy)
      integer :: i, j
!$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = 1, jy
         do i = 1, ix
            g(i,j) = -999
            if (n .gt. 0) then
               if (i .le. 2 .or. i .ge. ix-1 .or. j .le. 2 .or. j .ge. jy-1) then
                  if (ll(i,j) .gt. 0) g(i,j) = v(ll(i,j))
               end if
            end if
         end do
      end do
   end subroutine chk_chpack8

   subroutine chk_chunpack8(ix, jy, n, ll, v, g)
      implicit none
      integer, intent(in) :: ix, jy, n
      integer(kind=int64), intent(in) :: ll(ix,jy)
      real*8 :: v(n)
      real*8, intent(in) :: g(ix,jy)
      integer :: i, j
!$acc parallel loop gang vector collapse(2) default(present) async(1)
      do j = 1, jy
         do i = 1, ix
            if (i .le. 2 .or. i .ge. ix-1 .or. j .le. 2 .or. j .ge. jy-1) then
               if ((ll(i,j) .gt. 0) .and. (g(i,j) .ne. -999)) v(ll(i,j)) = g(i,j)
            end if
         end do
      end do
   end subroutine chk_chunpack8

   ! device MPP_CHANNEL_COM_REAL for 1..3 node arrays (one coalesced message per neighbour): the arrays are
   ! distinct, so this equals calling MPP_CHANNEL_COM_REAL on each of them in turn.
   subroutine chn_com_dev(ll, ix, jy, n, flag, nv, v1, v2, v3)
      implicit none
      integer, intent(in) :: ix, jy, n, flag, nv
      integer(kind=int64), intent(in) :: ll(ix,jy)
      real :: v1(n)
      real, optional :: v2(n), v3(n)

      call hdv_nil_ensure()
      call chk_chpack(ix, jy, n, ll, v1, chd_g4(:,:,1))
      if (nv .ge. 2) call chk_chpack(ix, jy, n, ll, v2, chd_g4(:,:,2))
      if (nv .ge. 3) call chk_chpack(ix, jy, n, ll, v3, chd_g4(:,:,3))
      call MPP_LAND_COM_GRP_DEV(ix, jy, flag, nv,chd_g4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                                0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil8, 0,hdv_nil8, 0,hdv_nili)
      if (n .gt. 0) then
         call chk_chunpack(ix, jy, n, ll, v1, chd_g4(:,:,1))
         if (nv .ge. 2) call chk_chunpack(ix, jy, n, ll, v2, chd_g4(:,:,2))
         if (nv .ge. 3) call chk_chunpack(ix, jy, n, ll, v3, chd_g4(:,:,3))
      end if
!$acc wait(1)
   end subroutine chn_com_dev

   ! device MPP_CHANNEL_COM_REAL8 (one array)
   subroutine chn_com8_dev(ll, ix, jy, n, flag, v)
      implicit none
      integer, intent(in) :: ix, jy, n, flag
      integer(kind=int64), intent(in) :: ll(ix,jy)
      real*8 :: v(n)

      call hdv_nil_ensure()
      call chk_chpack8(ix, jy, n, ll, v, chd_g8(:,:,1))
      call MPP_LAND_COM_GRP_DEV(ix, jy, flag, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, 0,hdv_nil4, &
                                0,hdv_nil4, 0,hdv_nil4, 1,chd_g8, 0,hdv_nil8, 0,hdv_nili)
      if (n .gt. 0) call chk_chunpack8(ix, jy, n, ll, v, chd_g8(:,:,1))
!$acc wait(1)
   end subroutine chn_com8_dev

!---------------------------------------------------------------------------------------------------
! (a) gridded diffusive wave (channel_option 3)
!---------------------------------------------------------------------------------------------------
   ! One-time setup (collective: every rank calls it from drive_CHANNEL at the same point).
   ! 1) Fatal host errors that the host path always hits in its first call (all static data): node_area 0
   !    (loop over all nodes), TYPEL not 0/1/2 (volume loop), DIFFUSION channel coefficients (every node
   !    reaches DIFFUSION: TYPEL 0 in the final QLINK loop, TYPEL 1/2 in the volume loop) -> same message,
   !    same stop. 2) Index checks that make the parallel version exact (otherwise the host path is used on
   !    all ranks): node/target/lake indices in range, CH_NETLNK(CHANXI(i),CHANYJ(i)) = i (lateral writes own
   !    node), link_location injective on the halo frame. 3) Ordered gather lists (CSR, serial loop order):
   !    QSUM8(TO_NODE(i)) += (TYPEL 0) and QSUM(FROM_NODE(i)) -= ; lake nodes (QLLAKE8) and lake-inflow
   !    nodes (QLAKEI8) in serial order. 4) Scratch arrays.
   logical function chn_diff_ready(NLINKS, NLAKES, IXRT, JXRT, yw, nlinks_index, TYPEL, TO_NODE, FROM_NODE, &
        LAKENODE, CHANXI, CHANYJ, CH_NETRT, CH_NETLNK, LAKE_MSKRT, link_location, node_area, MannN, ChSSlp, Bw)
      implicit none
      integer, intent(in) :: NLINKS, NLAKES, IXRT, JXRT, yw
      integer, intent(in) :: nlinks_index(NLINKS), TYPEL(NLINKS), CHANXI(NLINKS), CHANYJ(NLINKS)
      integer(kind=int64), intent(in) :: TO_NODE(NLINKS), FROM_NODE(NLINKS), LAKENODE(NLINKS)
      integer, intent(in) :: CH_NETRT(IXRT,JXRT), LAKE_MSKRT(IXRT,JXRT)
      integer(kind=int64), intent(in) :: CH_NETLNK(IXRT,JXRT), link_location(IXRT,JXRT)
      real, intent(in) :: node_area(NLINKS), MannN(NLINKS), ChSSlp(NLINKS), Bw(NLINKS)
      integer :: bad, iyw, i, j, t, x, y, nto, nfr, p
      integer, allocatable :: cnt(:), seen(:)

      if (chd_diff_state .ne. 0) then
         chn_diff_ready = (chd_diff_state .gt. 0)
         return
      end if

      bad = 0
      if (yw .lt. 0 .or. yw .gt. NLINKS) bad = 1
      if (bad .eq. 0) then
         do iyw = 1, yw
            i = nlinks_index(iyw)
            if (i .lt. 1 .or. i .gt. NLINKS) then
               bad = 1
               exit
            end if
         end do
      end if
      if (bad .eq. 0) then
         ! fatal checks, host messages and order of drive_CHANNEL
         do iyw = 1, yw
            i = nlinks_index(iyw)
            if(node_area(i) .eq. 0) then
               write(6,*) "FATAL ERROR: node_area(i) is zero. i=", i
               call hydro_stop("In drive_CHANNEL() - Error node_area")
            endif
         end do
         do iyw = 1, yw
            i = nlinks_index(iyw)
            if (MannN(i).le.0.0.or.ChSSlp(i).le.0.or.Bw(i).le.0) then
               print *, "Error in Diffusion function ->channel coefficients"
               print *, "nod, n, Cs, Bw", i, MannN(i), ChSSlp(i), Bw(i)
               call hydro_stop("In DIFFUSION() - Error channel coefficients.")
            endif
            if (TYPEL(i) .lt. 0 .or. TYPEL(i) .gt. 2) then
               print *, "FATAL ERROR: This node does not have a type.. error TYPEL =", TYPEL(i)
               call hydro_stop("In drive_CHANNEL() - error TYPEL")
            endif
         end do
         ! exactness checks
         do iyw = 1, yw
            i = nlinks_index(iyw)
            if (FROM_NODE(i) .lt. 1 .or. FROM_NODE(i) .gt. NLINKS) bad = 1
            if (TO_NODE(i) .gt. NLINKS) bad = 1
            if (TYPEL(i) .eq. 0 .and. TO_NODE(i) .lt. 1) bad = 1
            if (TO_NODE(i) .ge. 1 .and. TO_NODE(i) .le. NLINKS) then
               if (LAKENODE(TO_NODE(i)) .gt. NLAKES) bad = 1
            end if
            x = CHANXI(i)
            y = CHANYJ(i)
            if (x .lt. 1 .or. x .gt. IXRT .or. y .lt. 1 .or. y .gt. JXRT) then
               bad = 1
               cycle
            end if
            if ((CH_NETRT(x,y) .eq. 0) .and. (LAKE_MSKRT(x,y) .lt. 0)) then
               if (CH_NETLNK(x,y) .ne. i) bad = 1
            elseif (LAKE_MSKRT(x,y) .gt. 0 .and. CH_NETRT(x,y) .le. 0) then
               if (LAKE_MSKRT(x,y) .gt. NLAKES) bad = 1
            elseif (CH_NETRT(x,y) .gt. 0) then
               if (CH_NETLNK(x,y) .ne. i .or. CH_NETRT(x,y) .gt. NLAKES) bad = 1
            endif
         end do
         if (NLINKS .gt. 0) then
            allocate(seen(NLINKS))
            seen = 0
            do j = 1, JXRT
               do i = 1, IXRT
                  if (i .le. 2 .or. i .ge. IXRT-1 .or. j .le. 2 .or. j .ge. JXRT-1) then
                     if (link_location(i,j) .gt. 0) then
                        if (link_location(i,j) .gt. NLINKS) then
                           bad = 1
                        else
                           if (seen(link_location(i,j)) .ne. 0) bad = 1
                           seen(link_location(i,j)) = 1
                        end if
                     end if
                  end if
               end do
            end do
            deallocate(seen)
         end if
      end if

      call mpp_land_max_int1(bad)
      if (bad .ne. 0) then
         chd_diff_state = -1
         if (my_id .eq. IO_id) write(6,*) 'phase 49 H5CHAN: channel network check failed, gridded channel routing stays on the host'
         chn_diff_ready = .false.
         return
      end if

      ! ordered gather lists (serial loop order iyw)
      if (allocated(chd_to_ptr)) deallocate(chd_to_ptr, chd_to_idx, chd_fr_ptr, chd_fr_idx, chd_lkn, chd_lki)
      allocate(cnt(max(1,NLINKS)))
      allocate(chd_to_ptr(NLINKS+1), chd_fr_ptr(NLINKS+1))
      cnt = 0
      nto = 0
      do iyw = 1, yw
         i = nlinks_index(iyw)
         if (TYPEL(i) .eq. 0) then
            t = TO_NODE(i)
            cnt(t) = cnt(t) + 1
            nto = nto + 1
         end if
      end do
      chd_to_ptr(1) = 1
      do t = 1, NLINKS
         chd_to_ptr(t+1) = chd_to_ptr(t) + cnt(t)
      end do
      allocate(chd_to_idx(max(1,nto)))
      cnt = 0
      do iyw = 1, yw
         i = nlinks_index(iyw)
         if (TYPEL(i) .eq. 0) then
            t = TO_NODE(i)
            chd_to_idx(chd_to_ptr(t) + cnt(t)) = i
            cnt(t) = cnt(t) + 1
         end if
      end do
      cnt = 0
      nfr = 0
      do iyw = 1, yw
         i = nlinks_index(iyw)
         t = FROM_NODE(i)
         cnt(t) = cnt(t) + 1
         nfr = nfr + 1
      end do
      chd_fr_ptr(1) = 1
      do t = 1, NLINKS
         chd_fr_ptr(t+1) = chd_fr_ptr(t) + cnt(t)
      end do
      allocate(chd_fr_idx(max(1,nfr)))
      cnt = 0
      do iyw = 1, yw
         i = nlinks_index(iyw)
         t = FROM_NODE(i)
         chd_fr_idx(chd_fr_ptr(t) + cnt(t)) = i
         cnt(t) = cnt(t) + 1
      end do
      deallocate(cnt)
      ! lake lists (serial order)
      chd_nlkn = 0
      chd_nlki = 0
      do iyw = 1, yw
         i = nlinks_index(iyw)
         x = CHANXI(i)
         y = CHANYJ(i)
         if (.not. ((CH_NETRT(x,y) .eq. 0) .and. (LAKE_MSKRT(x,y) .lt. 0))) then
            if (LAKE_MSKRT(x,y) .gt. 0 .and. CH_NETRT(x,y) .le. 0) chd_nlkn = chd_nlkn + 1
         end if
         if (TO_NODE(i) .gt. 0) then
            if (LAKENODE(TO_NODE(i)) .gt. 0) chd_nlki = chd_nlki + 1
         end if
      end do
      allocate(chd_lkn(max(1,chd_nlkn)), chd_lki(max(1,chd_nlki)))
      p = 0
      t = 0
      do iyw = 1, yw
         i = nlinks_index(iyw)
         x = CHANXI(i)
         y = CHANYJ(i)
         if (.not. ((CH_NETRT(x,y) .eq. 0) .and. (LAKE_MSKRT(x,y) .lt. 0))) then
            if (LAKE_MSKRT(x,y) .gt. 0 .and. CH_NETRT(x,y) .le. 0) then
               p = p + 1
               chd_lkn(p) = i
            end if
         end if
         if (TO_NODE(i) .gt. 0) then
            if (LAKENODE(TO_NODE(i)) .gt. 0) then
               t = t + 1
               chd_lki(t) = i
            end if
         end if
      end do

      ! scratch (managed, grow-only)
      if (allocated(chd_hlt)) deallocate(chd_hlt, chd_cvt, chd_cd, chd_qsum, chd_qsum8)
      allocate(chd_hlt(max(1,NLINKS)), chd_cvt(max(1,NLINKS)), chd_cd(max(1,NLINKS)), chd_qsum(max(1,NLINKS)))
      allocate(chd_qsum8(max(1,NLINKS)))
      if (allocated(chd_qllake8)) deallocate(chd_qllake8, chd_qlakei8)
      allocate(chd_qllake8(max(1,NLAKES)), chd_qlakei8(max(1,NLAKES)))
      chd_qllake8 = 0.
      chd_qlakei8 = 0.
      if (allocated(chd_qlakeip)) deallocate(chd_qlakeip, chd_qllake)
      allocate(chd_qlakeip(max(1,NLAKES)), chd_qllake(max(1,NLAKES)))
      chd_qlakeip = 0.
      chd_qllake = 0.
      call chn_grid_ensure(IXRT, JXRT)

      chd_diff_state = 1
      if (my_id .eq. IO_id) write(6,*) 'phase 49 H5CHAN: gridded channel routing (channel_option 3) on the GPU'
      chn_diff_ready = .true.
   end function chn_diff_ready

   subroutine chn_grid_ensure(ix, jy)
      implicit none
      integer, intent(in) :: ix, jy
      if (allocated(chd_g4)) then
         if (size(chd_g4,1) .ne. ix .or. size(chd_g4,2) .ne. jy) deallocate(chd_g4, chd_g8)
      end if
      if (.not. allocated(chd_g4)) allocate(chd_g4(ix,jy,3), chd_g8(ix,jy,1))
   end subroutine chn_grid_ensure

   ! loop 1 of the Courant loop: lateral inflow of regular nodes and pour-out-of-lake nodes (one thread per
   ! node; QLateral(CH_NETLNK(CHANXI(i),CHANYJ(i))) is node i, checked). Lake nodes: chk_lake_lat (serial).
   ! gwBaseSwCRT /= 3 (selector): Q_GW_CHAN_FLUX(i) = 0. is kept as the first term of the sum.
   subroutine chk_lat(yw, NLINKS, nlk, IXRT, JXRT, nidx, CHANXI, CHANYJ, CH_NETRT, LAKE_MSKRT, CH_NETLNK, &
                      QSTRMVOLRT, QINFLOWBASE, node_area, QLAKEO, QLateral, DT_STEPS, DTCT)
      implicit none
      integer, intent(in) :: yw, NLINKS, nlk, IXRT, JXRT, DT_STEPS
      integer, intent(in) :: nidx(NLINKS), CHANXI(NLINKS), CHANYJ(NLINKS)
      integer, intent(in) :: CH_NETRT(IXRT,JXRT), LAKE_MSKRT(IXRT,JXRT)
      integer(kind=int64), intent(in) :: CH_NETLNK(IXRT,JXRT)
      real, intent(in) :: QSTRMVOLRT(IXRT,JXRT), QINFLOWBASE(IXRT,JXRT), node_area(NLINKS), QLAKEO(nlk)
      real :: QLateral(NLINKS)
      real, value :: DTCT
      integer :: iyw, i, x, y
      real :: qgwf
!$acc parallel loop gang vector default(present) async(1) private(i, x, y, qgwf)
      do iyw = 1, yw
         i = nidx(iyw)
         x = CHANXI(i)
         y = CHANYJ(i)
         if((CH_NETRT(x, y ) .eq. 0) .and. (LAKE_MSKRT(x,y) .lt.0) ) then !--a reg. node
            qgwf = 0.
            QLateral(CH_NETLNK(x,y)) =  &
               qgwf+&
               ((QSTRMVOLRT(x,y)+&
               QINFLOWBASE(x,y)) &
               /DT_STEPS*node_area(i)/1000/DTCT)
         elseif(LAKE_MSKRT(x,y) .gt. 0 .and. &
                (CH_NETRT(x,y) .le. 0)) then !--a lake node: chk_lake_lat
         elseif(CH_NETRT(x,y) .gt. 0) then  !pour out of lake
            QLateral(CH_NETLNK(x,y)) =  &
               QLAKEO(CH_NETRT(x,y))  !-- previous timestep
         endif
      end do
   end subroutine chk_lat

   ! QLLAKE8 accumulation over the lake nodes in serial order (one device thread, short list)
   subroutine chk_lake_lat(nl, lkn, NLINKS, IXRT, JXRT, CHANXI, CHANYJ, LAKE_MSKRT, LAKEINFLORT, QINFLOWBASE, &
                           node_area, QLLAKE8, nlk8, DT_STEPS, DTCT)
      implicit none
      integer, intent(in) :: nl, NLINKS, IXRT, JXRT, nlk8, DT_STEPS
      integer, intent(in) :: lkn(nl), CHANXI(NLINKS), CHANYJ(NLINKS), LAKE_MSKRT(IXRT,JXRT)
      real, intent(in) :: LAKEINFLORT(IXRT,JXRT), QINFLOWBASE(IXRT,JXRT), node_area(NLINKS)
      real*8 :: QLLAKE8(nlk8)
      real, value :: DTCT
      integer :: p, i, x, y
!$acc serial default(present) async(1)
!$acc loop seq
      do p = 1, nl
         i = lkn(p)
         x = CHANXI(i)
         y = CHANYJ(i)
         QLLAKE8(LAKE_MSKRT(x,y)) = &
            QLLAKE8(LAKE_MSKRT(x,y)) + &
            (LAKEINFLORT(x,y)+ &
            QINFLOWBASE(x,y)) &
            /DT_STEPS*node_area(i)/1000/DTCT
      end do
!$acc end serial
   end subroutine chk_lake_lat

   ! loop 2: face flows QLINK(i,1) with the known depths
   subroutine chk_diff2(yw, NLINKS, nq, nidx, TYPEL, FROM_NODE, TO_NODE, HLINKTMP, ZELEV, CHANLEN, MannN, Bw, &
                        ChSSlp, QLINK, RETDEP_CHAN)
      implicit none
      integer, intent(in) :: yw, NLINKS, nq
      integer, intent(in) :: nidx(NLINKS), TYPEL(NLINKS)
      integer(kind=int64), intent(in) :: FROM_NODE(NLINKS), TO_NODE(NLINKS)
      real, intent(in) :: HLINKTMP(NLINKS), ZELEV(NLINKS), CHANLEN(NLINKS), MannN(NLINKS), Bw(NLINKS), ChSSlp(NLINKS)
      real :: QLINK(nq,2)
      real, value :: RETDEP_CHAN
      integer :: iyw, i
      logical :: wet
!$acc parallel loop gang vector default(present) async(1) private(i, wet)
      do iyw = 1, yw
         i = nidx(iyw)
         wet = .false.
         if (TYPEL(i) .eq. 0) then
            if (HLINKTMP(FROM_NODE(i)) .gt. RETDEP_CHAN) wet = .true.
         end if
         if (wet) then
            if(from_node(i) .ne. to_node(i) .and. (to_node(i) .gt. 0) .and.(from_node(i) .gt. 0) ) &  ! added by Wei Yu
               QLINK(i,1)=chd_diffusion(ZELEV(FROM_NODE(i)),ZELEV(TO_NODE(i)), &
               HLINKTMP(FROM_NODE(i)),HLINKTMP(TO_NODE(i)), &
               CHANLEN(i), MannN(i), Bw(i), ChSSlp(i))
         else !--  we are just computing critical depth for outflow points
            QLINK(i,1) =0.
         endif
      end do
   end subroutine chk_diff2

   ! QSUM8(TO_NODE(i)) = QSUM8(TO_NODE(i)) + QLINK(i,1) (TYPEL 0) as an ordered gather: every node starts
   ! from QSUM8 = 0. and adds its contributors in the serial loop order -> the serial sums bitwise.
   subroutine chk_to_gather(NLINKS, nq, nt, tptr, tidx, QLINK, QSUM8)
      implicit none
      integer, intent(in) :: NLINKS, nq, nt
      integer, intent(in) :: tptr(NLINKS+1), tidx(nt)
      real, intent(in) :: QLINK(nq,2)
      real*8 :: QSUM8(NLINKS)
      integer :: t, p
      real*8 :: s
!$acc parallel loop gang vector default(present) async(1) private(s)
      do t = 1, NLINKS
         s = 0.
!$acc loop seq
         do p = tptr(t), tptr(t+1)-1
            s = s + QLINK(tidx(p),1)
         end do
         QSUM8(t) = s
      end do
   end subroutine chk_to_gather

   ! qsum = qsum8, then QSUM(FROM_NODE(i)) = QSUM(FROM_NODE(i)) - QLINK(i,1) as an ordered gather
   subroutine chk_fr_gather(NLINKS, nq, nf, fptr, fidx, QLINK, QSUM8, QSUM)
      implicit none
      integer, intent(in) :: NLINKS, nq, nf
      integer, intent(in) :: fptr(NLINKS+1), fidx(nf)
      real, intent(in) :: QLINK(nq,2)
      real*8, intent(in) :: QSUM8(NLINKS)
      real :: QSUM(NLINKS)
      integer :: t, p
      real :: s
!$acc parallel loop gang vector default(present) async(1) private(s)
      do t = 1, NLINKS
         s = QSUM8(t)
!$acc loop seq
         do p = fptr(t), fptr(t+1)-1
            s = s - QLINK(fidx(p),1)
         end do
         QSUM(t) = s
      end do
   end subroutine chk_fr_gather

   ! loop 5: Courant (instability) check; flag = -99 if any node fails (host: first failing node, then exit)
   subroutine chk_unstable(yw, NLINKS, nidx, TYPEL, CVOLTMP, QSUM, DTCT, flag)
      implicit none
      integer, intent(in) :: yw, NLINKS
      integer, intent(in) :: nidx(NLINKS), TYPEL(NLINKS)
      real, intent(in) :: CVOLTMP(NLINKS), QSUM(NLINKS)
      real, value :: DTCT
      integer, intent(out) :: flag
      integer :: iyw, i, f
      f = 99
!$acc parallel loop gang vector default(present) reduction(min:f) private(i) async(1)
      do iyw = 1, yw
         i = nidx(iyw)
         if( TYPEL(i).eq.0 ) then
            if ( CVOLTMP(i) .ge. 0.001 ) then
               if ( (CVOLTMP(i)-QSUM(i)*DTCT)/CVOLTMP(i) .le. -0.01 ) f = -99
            end if
         end if
      end do
!$acc wait(1)
      flag = f
   end subroutine chk_unstable

   ! loop 8: volume and depth of every node (own node only)
   subroutine chk_vol(yw, NLINKS, nidx, TYPEL, QSUM, QLateral, CVOLTMP, CD, HLINKTMP, ZELEV, So, CHANLEN, &
                      MannN, Bw, ChSSlp, DTCT, gwChanCondSw)
      implicit none
      integer, intent(in) :: yw, NLINKS, gwChanCondSw
      integer, intent(in) :: nidx(NLINKS), TYPEL(NLINKS)
      real, intent(in) :: QSUM(NLINKS), QLateral(NLINKS), ZELEV(NLINKS), So(NLINKS), CHANLEN(NLINKS)
      real, intent(in) :: MannN(NLINKS), Bw(NLINKS), ChSSlp(NLINKS)
      real :: CVOLTMP(NLINKS), CD(NLINKS), HLINKTMP(NLINKS)
      real, value :: DTCT
      integer :: iyw, i
!$acc parallel loop gang vector default(present) async(1) private(i)
      do iyw = 1, yw
         i = nidx(iyw)
         if(TYPEL(i) .eq. 0) then                   !--  regular channel grid point, compute volume
            CVOLTMP(i) = CVOLTMP(i) + (QSUM(i) + QLateral(i) )* DTCT
            if((CVOLTMP(i) .lt. 0) .and. (gwChanCondSw == 0)) then
               CVOLTMP(i) =0
            endif

         elseif(TYPEL(i) .eq. 1) then               !-- pour point, critical depth downstream

            if (QSUM(i)+QLateral(i) .lt. 0) then
            else
               CD(i) = HLINKTMP(i)  !This is a temp hardwire for flow depth for the pour point...
            endif

            CVOLTMP(i) = CVOLTMP(i) + (QSUM(i) + QLateral(i) - &
               chd_diffusion(ZELEV(i),ZELEV(i)-(So(i)*CHANLEN(i)),HLINKTMP(i), &
               CD(i),CHANLEN(i), MannN(i), Bw(i), ChSSlp(i)) ) * DTCT
         elseif (TYPEL(i) .eq. 2) then              !--- into a reservoir, assume critical depth
            if ((QSUM(i)+QLateral(i) .lt. 0) .and. (gwChanCondSw == 0)) then
            else
               CD(i) = HLINKTMP(i)  !This is a temp hardwire for flow depth for the pour point...
            endif

            CVOLTMP(i) = CVOLTMP(i) + (QSUM(i) + QLateral(i) - &
               chd_diffusion(ZELEV(i),ZELEV(i)-(So(i)*CHANLEN(i)),HLINKTMP(i), &
               CD(i) ,CHANLEN(i), MannN(i), Bw(i), ChSSlp(i)) ) * DTCT
         endif   ! other TYPEL: fatal, checked in chn_diff_ready

         if(TYPEL(i) == 0) then !-- regular channel node, finalize head and flow
            HLINKTMP(i) = chd_head(CVOLTMP(i)/CHANLEN(i),Bw(i),1/ChSSlp(i))  !--updated depth
         else
            HLINKTMP(i) = CD(i)
         endif
      end do
   end subroutine chk_vol

   ! QLAKEI8(LAKENODE(TO_NODE(i))) += QLINK(i,1) over the lake-inflow nodes in serial order (one thread)
   subroutine chk_lake_in(nl, lki, NLINKS, nq, TO_NODE, LAKENODE, QLINK, QLAKEI8, nlk8)
      implicit none
      integer, intent(in) :: nl, NLINKS, nq, nlk8
      integer, intent(in) :: lki(nl)
      integer(kind=int64), intent(in) :: TO_NODE(NLINKS), LAKENODE(NLINKS)
      real, intent(in) :: QLINK(nq,2)
      real*8 :: QLAKEI8(nlk8)
      integer :: p, i
!$acc serial default(present) async(1)
!$acc loop seq
      do p = 1, nl
         i = lki(p)
         QLAKEI8(LAKENODE(TO_NODE(i))) = QLAKEI8(LAKENODE(TO_NODE(i))) + QLINK(i,1)
      end do
!$acc end serial
   end subroutine chk_lake_in

   ! loop 11: final face flows of the regular nodes
   subroutine chk_diff11(yw, NLINKS, nq, nidx, TYPEL, FROM_NODE, TO_NODE, HLINKTMP, ZELEV, CHANLEN, MannN, Bw, &
                         ChSSlp, QLINK)
      implicit none
      integer, intent(in) :: yw, NLINKS, nq
      integer, intent(in) :: nidx(NLINKS), TYPEL(NLINKS)
      integer(kind=int64), intent(in) :: FROM_NODE(NLINKS), TO_NODE(NLINKS)
      real, intent(in) :: HLINKTMP(NLINKS), ZELEV(NLINKS), CHANLEN(NLINKS), MannN(NLINKS), Bw(NLINKS), ChSSlp(NLINKS)
      real :: QLINK(nq,2)
      integer :: iyw, i
!$acc parallel loop gang vector default(present) async(1) private(i)
      do iyw = 1, yw
         i = nidx(iyw)
         if(TYPEL(i) == 0) then !-- regular channel node, finalize head and flow
            QLINK(i,1)=chd_diffusion(ZELEV(FROM_NODE(i)),ZELEV(TO_NODE(i)), &
               HLINKTMP(FROM_NODE(i)),HLINKTMP(TO_NODE(i)), &
               CHANLEN(i), MannN(i), Bw(i), ChSSlp(i))
         endif
      end do
   end subroutine chk_diff11

   ! The channel_option 3 branch of drive_CHANNEL (from the HLINK/CVOL halo to CVOL = CVOLTMP) with the
   ! node loops on the device. Host: the DTCT/KRT control flow, mpp_same_int1, lakes (sum_real8, the
   ! reservoir run calls, updateLake_grid), DT_STEPS. Lake interface (phase 49 H6LAKE): the reservoir
   ! objects are called exactly as in the host path (same arguments, same order, lake_index(i) > 0), after
   ! !$acc wait(1); QLAKEO/RESHT written by the lake code are read by the next device loop.
   subroutine chn_diff_dev(did, IXRT, JXRT, NLINKS, NLAKES, yw, nlinks_index, link_location, &
        CHANXI, CHANYJ, CH_NETRT, CH_NETLNK, LAKE_MSKRT, QSTRMVOLRT, QINFLOWBASE, LAKEINFLORT, node_area, &
        TYPEL, TO_NODE, FROM_NODE, LAKENODE, ZELEV, CHANLEN, MannN, So, ChSSlp, Bw, RETDEP_CHAN, &
        DT, DTRT_CH, DTCT, nq, QLINK, QLateral, HLINK, CVOL, RESHT, QLAKEI, QLAKEO, &
        lake_index, gwChanCondSw)
      use module_levelpool, only: levelpool_dev_setup, levelpool_lakes_run_dev
      implicit none
      integer, intent(in) :: did, IXRT, JXRT, NLINKS, NLAKES, yw, nq, gwChanCondSw
      integer, intent(in) :: nlinks_index(NLINKS), CHANXI(NLINKS), CHANYJ(NLINKS), TYPEL(NLINKS)
      integer(kind=int64), intent(in) :: link_location(IXRT,JXRT), CH_NETLNK(IXRT,JXRT)
      integer, intent(in) :: CH_NETRT(IXRT,JXRT), LAKE_MSKRT(IXRT,JXRT)
      real, intent(in) :: QSTRMVOLRT(IXRT,JXRT), QINFLOWBASE(IXRT,JXRT), LAKEINFLORT(IXRT,JXRT)
      real, intent(in) :: node_area(NLINKS), ZELEV(NLINKS), CHANLEN(NLINKS), MannN(NLINKS), So(NLINKS)
      real, intent(in) :: ChSSlp(NLINKS), Bw(NLINKS)
      integer(kind=int64), intent(in) :: TO_NODE(NLINKS), FROM_NODE(NLINKS), LAKENODE(NLINKS)
      real, intent(in) :: RETDEP_CHAN, DT, DTRT_CH
      real, intent(inout) :: DTCT
      real :: QLINK(nq,2), QLateral(NLINKS), HLINK(NLINKS), CVOL(NLINKS)
      real :: RESHT(NLAKES), QLAKEI(NLAKES), QLAKEO(NLAKES)
      integer :: lake_index(NLAKES)
      integer :: KRT, DT_STEPS, flag, i, nlk8
      real :: minDTCT
      logical :: all_lp

      nlk8 = max(1,NLAKES)
      call chn_com_dev(link_location, ixrt, jxrt, NLINKS, 99, 2, HLINK, CVOL)

      KRT = 0                  !-- initialize the time counter
      minDTCT = 0.01           ! define minimum routing sub-timestep (s), simulation will end with smaller timestep
      DTCT = min(max(DTCT*2.0, minDTCT),DTRT_CH)

      call chk_set(NLINKS, chd_cd, 0.)                 ! CD = 0 (drive_CHANNEL start)
      call chk_cp(NLINKS, chd_hlt, HLINK)             ! HLINKTMP = HLINK
      call chk_cp(NLINKS, chd_cvt, CVOL)              ! CVOLTMP = CVOL
      ! lakes: drive_CHANNEL's automatic QLAKEIP / QLLAKE -> managed chd_qlakeip / chd_qllake (same values:
      ! both are reset at the start of every call). Level pool lakes run on the device (H6LAKE) when all
      ! lakes are level pool, else the polymorphic host loop.
      all_lp = .false.
      if (NLAKES .gt. 0) call levelpool_dev_setup(rt_domain(did)%reservoirs, NLAKES, all_lp)
      if (NLAKES .gt. 0) chd_qlakeip(1:NLAKES) = QLAKEI         !-- temporary lake inflow from previous timestep  (cms)

 crnt: DO                      !-- loop on the courant condition
         QLAKEI   = 0.              !-- set the lake inflow as zero
         if (NLAKES .gt. 0) chd_qllake(1:NLAKES) = 0.   !-- initialize each lake's lateral inflow to zero
         DT_STEPS = INT(DT/DTCT)   !-- fix the timestep
         call chk_set(NLINKS, QLateral, 0.)           ! QLateral = 0.
         if (NLAKES .gt. 0) then
            call chk_set8(nlk8, chd_qllake8)          ! QLLAKE8 = 0.
            call chk_set8(nlk8, chd_qlakei8)          ! QLAKEI8 = 0.
         end if

         call chk_lat(yw, NLINKS, nlk8, IXRT, JXRT, nlinks_index, CHANXI, CHANYJ, CH_NETRT, LAKE_MSKRT, &
                      CH_NETLNK, QSTRMVOLRT, QINFLOWBASE, node_area, QLAKEO, QLateral, DT_STEPS, DTCT)
         if (chd_nlkn .gt. 0) call chk_lake_lat(chd_nlkn, chd_lkn, NLINKS, IXRT, JXRT, CHANXI, CHANYJ, &
                      LAKE_MSKRT, LAKEINFLORT, QINFLOWBASE, node_area, chd_qllake8, nlk8, DT_STEPS, DTCT)

         call chn_com_dev(link_location, ixrt, jxrt, NLINKS, 99, 1, QLateral)
         if(NLAKES .gt. 0) then
!$acc wait(1)
            call sum_real8(chd_qllake8,NLAKES)
            chd_qllake(1:NLAKES) = chd_qllake8(1:NLAKES)
         endif

         call chk_diff2(yw, NLINKS, nq, nlinks_index, TYPEL, FROM_NODE, TO_NODE, chd_hlt, ZELEV, CHANLEN, &
                        MannN, Bw, ChSSlp, QLINK, RETDEP_CHAN)
         call chn_com_dev(link_location, ixrt, jxrt, NLINKS, 99, 1, QLINK(:,1))

         call chk_to_gather(NLINKS, nq, size(chd_to_idx), chd_to_ptr, chd_to_idx, QLINK, chd_qsum8)
         call chn_com8_dev(link_location, ixrt, jxrt, NLINKS, 0, chd_qsum8)

         call chk_fr_gather(NLINKS, nq, size(chd_fr_idx), chd_fr_ptr, chd_fr_idx, QLINK, chd_qsum8, chd_qsum)
         call chn_com_dev(link_location, ixrt, jxrt, NLINKS, 99, 1, chd_qsum)

         call chk_unstable(yw, NLINKS, nlinks_index, TYPEL, chd_cvt, chd_qsum, DTCT, flag)
         call mpp_same_int1(flag)

         if(flag < 0  .and. DTCT >0.1)   then
            if(DTCT .gt. minDTCT) then                !-- timestep in seconds
               DTCT = max(DTCT/2 , minDTCT)             !-- 1/2 timestep
               KRT = 0                                  !-- restart counter
               call chk_cp(NLINKS, chd_hlt, HLINK)      !-- set head and vol to start value of timestep
               call chk_cp(NLINKS, chd_cvt, CVOL)
               CYCLE crnt                               !-- start cycle over with smaller timestep
            else
               write(6,*) "Courant error with smallest routing timestep DTCT: ",DTCT
               DTCT = 0.1
               call chk_cp(NLINKS, chd_hlt, HLINK)      !-- set head and volume to start values of timestep
               call chk_cp(NLINKS, chd_cvt, CVOL)
            end if
         endif

         call chk_vol(yw, NLINKS, nlinks_index, TYPEL, chd_qsum, QLateral, chd_cvt, chd_cd, chd_hlt, ZELEV, &
                      So, CHANLEN, MannN, Bw, ChSSlp, DTCT, gwChanCondSw)
         if (chd_nlki .gt. 0) call chk_lake_in(chd_nlki, chd_lki, NLINKS, nq, TO_NODE, LAKENODE, QLINK, &
                      chd_qlakei8, nlk8)

         ! CVOLTMP, CD (host: before the lake sum) and HLINKTMP (host: after it) in one exchange
         call chn_com_dev(link_location, ixrt, jxrt, NLINKS, 99, 3, chd_cvt, chd_cd, chd_hlt)
         if(NLAKES .gt. 0) then
!$acc wait(1)
            call sum_real8(chd_qlakei8,NLAKES)
            QLAKEI = chd_qlakei8(1:NLAKES)
         endif

         if (all_lp) then   ! H6LAKE device level pool driver (one thread per lake, ends with wait(1))
            call levelpool_lakes_run_dev(NLAKES, lake_index, chd_qlakeip, QLAKEI, chd_qllake, RESHT, QLAKEO, DTCT, &
               rt_domain(did)%final_reservoir_type, rt_domain(did)%reservoir_assimilated_value, &
               rt_domain(did)%reservoir_assimilated_source_file)
         else
         do i = 1, NLAKES !-- mass balances of lakes
            if(lake_index(i) .gt. 0)  then
               call rt_domain(did)%reservoirs(i)%ptr%run(chd_qlakeip(i), QLAKEI(i), &
                  chd_qllake(i), RESHT(i), QLAKEO(i), DTCT, rt_domain(did)%final_reservoir_type(i), &
                  rt_domain(did)%reservoir_assimilated_value(i), rt_domain(did)%reservoir_assimilated_source_file(i))
               chd_qlakeip(i) = QLAKEI(i)  !-- store total lake inflow for this timestep
            endif
         enddo
         end if
         if(NLAKES .gt. 0) then
            call updateLake_grid(chd_qllake, nlakes,lake_index)
            call updateLake_grid(RESHT,  nlakes,lake_index)
            call updateLake_grid(QLAKEO, nlakes,lake_index)
            call updateLake_grid(QLAKEI, nlakes,lake_index)
            call updateLake_grid(chd_qlakeip,nlakes,lake_index)
         endif

         call chk_diff11(yw, NLINKS, nq, nlinks_index, TYPEL, FROM_NODE, TO_NODE, chd_hlt, ZELEV, CHANLEN, &
                         MannN, Bw, ChSSlp, QLINK)
         call chn_com_dev(link_location, ixrt, jxrt, NLINKS, 99, 1, QLINK(:,1))

         KRT = KRT + 1                     !-- iterate on the timestep
         if(KRT .eq. DT_STEPS) exit crnt   !-- up to the maximum time in interval

      end do crnt   !--- DTCT timestep of DT_STEPS

      call chk_cp(NLINKS, HLINK, chd_hlt)              !-- update head based on final solution in timestep
      call chk_cp(NLINKS, CVOL, chd_cvt)               !-- update volume
!$acc wait(1)
   end subroutine chn_diff_dev

!---------------------------------------------------------------------------------------------------
! (b) reach routing (channel_option 1/2): drive_CHANNEL (rsl = .false.) and drive_CHANNEL_RSL (rsl = .true.)
!---------------------------------------------------------------------------------------------------
   ! One-time setup (collective). blocked: a configuration the device path does not cover on this rank
   ! (RSL: diversions active). Fatal host error that the host path always hits in its first sub-step:
   ! SUBMUSKINGCUNGE channel coefficients of a non-reservoir link (channel_option 2) -> same message/stop.
   ! Exactness checks: gtoNode upstream indices inside gQLINK. Reservoir links (TYPEL 1) -> host list.
   logical function chn_reach_ready(rsl, blocked, channel_option, NLINKSL, nToNodeInd, ng1, ng2, gtoNode, &
                                    TYPEL, MannN, So, ChSSlp, Bw)
      implicit none
      logical, intent(in) :: rsl, blocked
      integer, intent(in) :: channel_option, NLINKSL, nToNodeInd, ng1, ng2
      integer(kind=int64), intent(in) :: gtoNode(ng1,ng2)
      integer, intent(in) :: TYPEL(*)
      real, intent(in) :: MannN(*), So(*), ChSSlp(*), Bw(*)
      integer :: bad, k, n, nup
      real :: z

      if (rsl) then
         if (chd_rsl_state .ne. 0) then
            chn_reach_ready = (chd_rsl_state .gt. 0)
            return
         end if
      else
         if (chd_reach_state .ne. 0) then
            chn_reach_ready = (chd_reach_state .gt. 0)
            return
         end if
      end if

      bad = 0
      if (blocked) bad = 1
      if (NLINKSL .gt. 0 .and. NLINKSL .gt. ng1) bad = 1
      if (bad .eq. 0) then
         if (channel_option .eq. 2) then
            do k = 1, NLINKSL
               if (TYPEL(k) .ne. 1) then
                  if(ChSSlp(k) .eq. 0.00000000) then
                     z = 1.0
                  else
                     z = 1.0/ChSSlp(k)
                  endif
                  if (MannN(k) .le. 0.0 .or. So(k) .le. 0.0 .or. z .le. 0.0 .or. Bw(k) .le. 0.0) then
                     print*, "Error in channel coefficients -> Muskingum cunge", MannN(k), So(k), z, Bw(k)
                     call hydro_stop("In MUSKINGCUNGE() - Error in channel coefficients")
                  end if
               end if
            end do
         end if
         do k = 1, NLINKSL
            nup = gtoNode(k,1)
            if (nup .gt. ng2-1) then
               bad = 1
               exit
            end if
            do n = 1, nup
               if (gtoNode(k,n+1) .lt. 1 .or. gtoNode(k,n+1) .gt. nToNodeInd) bad = 1
            end do
         end do
      end if

      call mpp_land_max_int1(bad)
      if (bad .ne. 0) then
         if (rsl) then
            chd_rsl_state = -1
         else
            chd_reach_state = -1
         end if
         if (my_id .eq. IO_id) write(6,*) 'phase 49 H5CHAN: reach routing stays on the host (diversions or index check)'
         chn_reach_ready = .false.
         return
      end if

      if (allocated(chd_res)) deallocate(chd_res)
      chd_nres = 0
      do k = 1, NLINKSL
         if (TYPEL(k) .eq. 1) chd_nres = chd_nres + 1
      end do
      allocate(chd_res(max(1,chd_nres)))
      n = 0
      do k = 1, NLINKSL
         if (TYPEL(k) .eq. 1) then
            n = n + 1
            chd_res(n) = k
         end if
      end do
      if (allocated(chd_gq)) deallocate(chd_gq)
      allocate(chd_gq(max(1,nToNodeInd),2))
      chd_gq = 0.
      if (allocated(chd_tmpq)) deallocate(chd_tmpq, chd_qlph)
      allocate(chd_tmpq(max(1,NLINKSL)), chd_qlph(max(1,NLINKSL)))
      chd_tmpq = 0.
      chd_qlph = 0.

      if (rsl) then
         chd_rsl_state = 1
      else
         chd_reach_state = 1
      end if
      if (my_id .eq. IO_id) write(6,*) 'phase 49 H5CHAN: reach routing (channel_option', channel_option, ') on the GPU'
      chn_reach_ready = .true.
   end function chn_reach_ready

   ! drive_CHANNEL (channel_option 1/2) lateral inflow: LQLateral(k) += over the grid channel nodes, as an
   ! ordered gather per reach k (serial node order). One-time list build (collective validity).
   logical function chn_lat_ready(yw, NLINKS, IXRT, JXRT, LNLINKSL, nlinks_index, CHANXI, CHANYJ, &
                                  CH_LNKRT_SL, LAKE_MSKRT)
      implicit none
      integer, intent(in) :: yw, NLINKS, IXRT, JXRT, LNLINKSL
      integer, intent(in) :: nlinks_index(NLINKS), CHANXI(NLINKS), CHANYJ(NLINKS), LAKE_MSKRT(IXRT,JXRT)
      integer(kind=int64), intent(in) :: CH_LNKRT_SL(IXRT,JXRT)
      integer :: bad, iyw, jj, x, y, k, typ, pass, nla
      integer, allocatable :: cnt(:)

      if (chd_lat_state .ne. 0) then
         chn_lat_ready = (chd_lat_state .gt. 0)
         return
      end if
      bad = 0
      if (yw .lt. 0 .or. yw .gt. NLINKS) bad = 1
      allocate(cnt(max(1,LNLINKSL)))
      if (allocated(chd_la_ptr)) deallocate(chd_la_ptr, chd_la_idx, chd_la_typ)
      allocate(chd_la_ptr(LNLINKSL+1))
      nla = 0
      do pass = 1, 2
         if (bad .ne. 0) exit
         cnt = 0
         do iyw = 1, yw
            jj = nlinks_index(iyw)
            if (jj .lt. 1 .or. jj .gt. NLINKS) then
               bad = 1
               exit
            end if
            x = CHANXI(jj)
            y = CHANYJ(jj)
            if (x .lt. 1 .or. x .gt. IXRT .or. y .lt. 1 .or. y .gt. JXRT) then
               bad = 1
               exit
            end if
            if( .not. (  (x .eq. 1 .and. left_id .ge. 0) .or. &
                         (x .eq. ixrt .and. right_id .ge. 0) .or. &
                         (y .eq. 1 .and. down_id .ge. 0) .or. &
                         (y .eq. jxrt .and. up_id .ge. 0)      &
                 ) ) then
               typ = 0
               if (CH_LNKRT_SL(x,y) .gt. 0) then
                  k = CH_LNKRT_SL(x,y)
                  typ = 1
               elseif ( (LAKE_MSKRT(x,y) .gt. 0)) then !-lake grid
                  k = LAKE_MSKRT(x,y)
                  typ = 2
               endif
               if (typ .gt. 0) then
                  if (k .gt. LNLINKSL) then
                     bad = 1
                     exit
                  end if
                  if (pass .eq. 1) then
                     nla = nla + 1
                  else
                     chd_la_idx(chd_la_ptr(k) + cnt(k)) = jj
                     chd_la_typ(chd_la_ptr(k) + cnt(k)) = typ
                  end if
                  cnt(k) = cnt(k) + 1
               end if
            end if
         end do
         if (pass .eq. 1 .and. bad .eq. 0) then
            chd_la_ptr(1) = 1
            do k = 1, LNLINKSL
               chd_la_ptr(k+1) = chd_la_ptr(k) + cnt(k)
            end do
            allocate(chd_la_idx(max(1,nla)), chd_la_typ(max(1,nla)))
         end if
      end do
      deallocate(cnt)
      call mpp_land_max_int1(bad)
      if (bad .ne. 0) then
         chd_lat_state = -1
         if (my_id .eq. IO_id) write(6,*) 'phase 49 H5CHAN: reach lateral-inflow check failed, reach routing stays on the host'
         chn_lat_ready = .false.
         return
      end if
      if (allocated(chd_lql8)) deallocate(chd_lql8)
      allocate(chd_lql8(max(1,LNLINKSL)))
      chd_lat_state = 1
      chn_lat_ready = .true.
   end function chn_lat_ready

   subroutine chk_reach_lat(LNLINKSL, NLINKS, IXRT, JXRT, na, nl8, lptr, lidx, ltyp, CHANXI, CHANYJ, QSTRMVOLRT, &
                            LAKEINFLORT, QINFLOWBASE, node_area, DT, LQLateral)
      implicit none
      integer, intent(in) :: LNLINKSL, NLINKS, IXRT, JXRT, na, nl8
      integer, intent(in) :: lptr(LNLINKSL+1), lidx(na), ltyp(na), CHANXI(NLINKS), CHANYJ(NLINKS)
      real, intent(in) :: QSTRMVOLRT(IXRT,JXRT), LAKEINFLORT(IXRT,JXRT), QINFLOWBASE(IXRT,JXRT), node_area(NLINKS)
      real, value :: DT
      real(kind=8) :: LQLateral(nl8)
      integer :: k, p, jj
      real(kind=8) :: s
!$acc parallel loop gang vector default(present) async(1) private(s, jj)
      do k = 1, LNLINKSL
         s = 0          !-- initial lateral flow to 0 for this reach
!$acc loop seq
         do p = lptr(k), lptr(k+1)-1
            jj = lidx(p)
            if (ltyp(p) .eq. 1) then
               s = s+((QSTRMVOLRT(CHANXI(jj),CHANYJ(jj))+QINFLOWBASE(CHANXI(jj),CHANYJ(jj)))/1000 &
                  *node_area(jj)/DT)
            else
               s = s +((LAKEINFLORT(CHANXI(jj),CHANYJ(jj))+QINFLOWBASE(CHANXI(jj),CHANYJ(jj)))/1000 &
                  *node_area(jj)/DT)
            end if
         end do
         LQLateral(k) = s
      end do
   end subroutine chk_reach_lat

   ! drive_CHANNEL channel_option 1/2: LQLateral on the device, then the host gather updateLinkV
   subroutine chn_reach_lat_dev(LNLINKSL, NLINKSL, NLINKS, IXRT, JXRT, CHANXI, CHANYJ, QSTRMVOLRT, LAKEINFLORT, &
                                QINFLOWBASE, node_area, DT, QLateral)
      implicit none
      integer, intent(in) :: LNLINKSL, NLINKSL, NLINKS, IXRT, JXRT
      integer, intent(in) :: CHANXI(NLINKS), CHANYJ(NLINKS)
      real, intent(in) :: QSTRMVOLRT(IXRT,JXRT), LAKEINFLORT(IXRT,JXRT), QINFLOWBASE(IXRT,JXRT), node_area(NLINKS)
      real, intent(in) :: DT
      real :: QLateral(*)
      call chk_reach_lat(LNLINKSL, NLINKS, IXRT, JXRT, size(chd_la_idx), size(chd_lql8), chd_la_ptr, chd_la_idx, &
                         chd_la_typ, CHANXI, CHANYJ, &
                         QSTRMVOLRT, LAKEINFLORT, QINFLOWBASE, node_area, DT, chd_lql8)
!$acc wait(1)
      call updateLinkV(chd_lql8(1:LNLINKSL), QLateral(1:NLINKSL))
   end subroutine chn_reach_lat_dev

   ! gQLINK(:,2) and gQLINK(:,1) for the sub-step (host MPI; one gather + one broadcast for both columns)
   subroutine chn_reach_bcast_dev(NLINKSL, nq, QLINK, toNodeInd, nToNodeInd)
      implicit none
      integer, intent(in) :: NLINKSL, nq, nToNodeInd
      real :: QLINK(nq,2)
      integer, dimension(:) :: toNodeInd
!$acc wait(1)
      call gbcastReal2_2col(toNodeInd, nToNodeInd, QLINK(1:NLINKSL,2), QLINK(1:NLINKSL,1), NLINKSL, &
                            chd_gq(:,2), chd_gq(:,1))
   end subroutine chn_reach_bcast_dev

   ! one thread per link: tmpQLINK(k,2) = 0, upstream sums in the gtoNode order (RSL: positive values only,
   ! not for TYPEL 2), MUSKING / SUBMUSKINGCUNGE for the non-reservoir links (reservoirs: host, after).
   subroutine chk_links(rsl, channel_option, NLINKSL, nq, ng1, ng2, nTo, gtoNode, gq, TYPEL, MUSK, MUSX, QLINK, &
                        QLateral, So, CHANLEN, MannN, ChSSlp, Bw, Tw, Tw_CC, n_CC, ChannK, HLINK, velocity, qloss, &
                        tmpq, DTRT_CH, firstbad, nconv, firstconv, nloss, firstloss)
      implicit none
      logical, value :: rsl
      integer, intent(in) :: channel_option, NLINKSL, nq, ng1, ng2, nTo
      integer(kind=int64), intent(in) :: gtoNode(ng1,ng2)
      real, intent(in) :: gq(nTo,2)
      integer, intent(in) :: TYPEL(NLINKSL)
      real, intent(in) :: MUSK(NLINKSL), MUSX(NLINKSL), QLateral(NLINKSL), So(NLINKSL), CHANLEN(NLINKSL)
      real, intent(in) :: MannN(NLINKSL), ChSSlp(NLINKSL), Bw(NLINKSL), Tw(NLINKSL), Tw_CC(NLINKSL)
      real, intent(in) :: n_CC(NLINKSL), ChannK(NLINKSL)
      real, intent(in) :: QLINK(nq,2)
      real :: HLINK(NLINKSL), velocity(NLINKSL), qloss(NLINKSL), tmpq(NLINKSL)
      real, value :: DTRT_CH
      integer, intent(out) :: firstbad, nconv, firstconv, nloss, firstloss
      integer :: k, n, m, ierr, iwc, iwl, fb, nc, fc, nl, fl
      real :: Quc, Qup, Km, X, qdc, vel, ql, dep
      fb = huge(fb)
      nc = 0
      fc = huge(fc)
      nl = 0
      fl = huge(fl)
!$acc parallel loop gang vector default(present) &
!$acc   private(n, m, ierr, iwc, iwl, Quc, Qup, Km, X, qdc, vel, ql, dep) &
!$acc   reduction(min:fb) reduction(+:nc) reduction(min:fc) reduction(+:nl) reduction(min:fl) async(1)
      do k = 1, NLINKSL
         tmpq(k) = 0.0
         Quc  = 0.0
         Qup  = 0.0
         if (rsl) then
            if(TYPEL(k) .ne. 2) then ! don't process internal lake links only
!$acc loop seq
               do n = 1, gtoNODE(k,1)
                  m = gtoNODE(k,n+1)
                  if(gq(m,2) .gt. 0)   Quc = Quc + gq(m,2)  !--accum of upstream inflow of current timestep (2)
                  if(gq(m,1) .gt. 0)   Qup = Qup + gq(m,1)  !--accum of upstream inflow of previous timestep (1)
               end do
            endif
         else
!$acc loop seq
            do n = 1, gtoNODE(k,1)
               m = gtoNODE(k,n+1)
               Quc = Quc + gq(m,2)  !--accum of upstream inflow of current timestep (2)
               Qup = Qup + gq(m,1)  !--accum of upstream inflow of previous timestep (1)
            end do
         end if

         if(TYPEL(k) .eq. 1) then   !--link is a reservoir: host (chn_reach_links_dev)
         elseif (channel_option .eq. 1) then  !muskingum routing
            Km = MUSK(k)
            X = MUSX(k)
            tmpq(k) = chd_musking(Qup,(Quc+QLateral(k)),QLINK(k,1),DTRT_CH,Km,X) !upstream plus lateral inflow
         elseif (channel_option .eq. 2) then ! muskingum cunge (RSL: diversions inactive, checked)
            qdc = tmpq(k)
            vel = velocity(k)
            ql = qloss(k)
            dep = HLINK(k)
            call chd_submc(qdc, vel, ql, dep, ierr, iwc, iwl, &
               Qup,Quc, QLINK(k,1), QLateral(k),   DTRT_CH, So(k), &
               CHANLEN(k), MannN(k), ChSSlp(k), Bw(k), Tw(k),Tw_CC(k), n_CC(k), ChannK(k) )
            tmpq(k) = qdc
            velocity(k) = vel
            qloss(k) = ql
            HLINK(k) = dep
            if (ierr .ne. 0) fb = min(fb, 4*k + ierr)
            if (iwc .ne. 0) then
               nc = nc + 1
               fc = min(fc, k)
            end if
            if (iwl .ne. 0) then
               nl = nl + 1
               fl = min(fl, k)
            end if
         endif
      end do
!$acc wait(1)
      firstbad = fb
      nconv = nc
      firstconv = fc
      nloss = nl
      firstloss = fl
   end subroutine chk_links

   ! the link loop of one routing sub-step: device kernel, then the reservoir links on the host in link
   ! order (independent of the channel links: they only write their own QLINK/tmpQLINK, RESHT, QLAKEO,
   ! QLAKEI). Lake interface (phase 49 H6LAKE): reservoirs(l)%ptr%run is called with the same arguments
   ! as the host path, after !$acc wait(1) (all channel kernels complete).
   subroutine chn_reach_links_dev(rsl, did, channel_option, NLINKSL, nq, QLINK, QLateral, HLINK, velocity, qloss, &
                                  TYPEL, LINKID, MUSK, MUSX, So, CHANLEN, MannN, ChSSlp, Bw, Tw, Tw_CC, n_CC, ChannK, &
                                  DTRT_CH, gtoNode, nToNodeInd, lkidx, NLAKES, RESHT, QLAKEO, QLAKEI)
      use module_levelpool, only: levelpool_dev_setup, lpd_ar, lpd_we, lpd_maxh, lpd_wc, lpd_wl, lpd_dl, &
                                  lpd_oe, lpd_oc, lpd_oa, lpd_opt
      implicit none
      logical, intent(in) :: rsl
      integer, intent(in) :: did, channel_option, NLINKSL, nq, nToNodeInd, NLAKES
      real :: QLINK(nq,2)
      real :: QLateral(NLINKSL), HLINK(NLINKSL), velocity(NLINKSL)
      real, dimension(:) :: qloss   ! not allocated unless channel_option 2 (module_RT): never touched then
      integer, intent(in) :: TYPEL(NLINKSL)
      integer(kind=int64), intent(in) :: LINKID(NLINKSL)
      real, intent(in) :: MUSK(NLINKSL), MUSX(NLINKSL), So(NLINKSL), CHANLEN(NLINKSL), MannN(NLINKSL)
      real, intent(in) :: ChSSlp(NLINKSL), Bw(NLINKSL), Tw(NLINKSL), Tw_CC(NLINKSL), n_CC(NLINKSL), ChannK(NLINKSL)
      real, intent(in) :: DTRT_CH
      integer(kind=int64), dimension(:,:) :: gtoNode
      integer, dimension(:) :: lkidx
      real, dimension(:) :: RESHT, QLAKEO, QLAKEI
      integer :: firstbad, nconv, firstconv, nloss, firstloss, k, kk, p, n, m, l_idx, ntq
      real :: Quc, Qup
      logical :: all_lp

      ntq = max(1,nToNodeInd)
      if (channel_option .eq. 2) then
      call chk_links(rsl, channel_option, NLINKSL, nq, size(gtoNode,1), size(gtoNode,2), ntq, gtoNode, chd_gq, &
                     TYPEL, MUSK, MUSX, QLINK, QLateral, So, CHANLEN, MannN, ChSSlp, Bw, Tw, Tw_CC, n_CC, ChannK, &
                     HLINK, velocity, qloss, chd_tmpq, DTRT_CH, firstbad, nconv, firstconv, nloss, firstloss)
      else   ! channel_option 1: qloss is not allocated and not used (MUSKING) -> placeholder
      call chk_links(rsl, channel_option, NLINKSL, nq, size(gtoNode,1), size(gtoNode,2), ntq, gtoNode, chd_gq, &
                     TYPEL, MUSK, MUSX, QLINK, QLateral, So, CHANLEN, MannN, ChSSlp, Bw, Tw, Tw_CC, n_CC, ChannK, &
                     HLINK, velocity, chd_qlph, chd_tmpq, DTRT_CH, firstbad, nconv, firstconv, nloss, firstloss)
      end if
!$acc wait(1)
      if (firstbad .ne. huge(firstbad)) then
         k = firstbad / 4
         if (mod(firstbad,4) .eq. 2) then
            print *, "FATAL ERROR: D is 0 in MUSKINGCUNGE (GPU path), link", k
            call hydro_stop("In MUSKINGCUNGE() - D is 0.")
         else
            print*, "Error in channel coefficients -> Muskingum cunge (GPU path), link", k
            call hydro_stop("In MUSKINGCUNGE() - Error in channel coefficients")
         end if
      end if
      if (nconv .gt. 0) then
         print*, "Musk Cunge WARNING: Failure to converge (GPU path,", nconv, "links); first RouteLink index:", &
            LINKID(firstconv) + linkls_s(my_id+1) - 1
      end if
      if (nloss .gt. 0) then
         print*, 'WARNING CHANNEL LOSS IS NEGATIVE (GPU path,', nloss, 'links); first link', firstloss, qloss(firstloss)
      end if

      ! reservoir links in link order. Level pool lakes (H6LAKE levelpool_run_one_dev) in one ordered device
      ! thread (several links may feed one lake: serial order kept); else the polymorphic host calls.
      if (chd_nres .gt. 0 .and. chd_resdev_state .eq. 0) then
         chd_resdev_state = -1
         if (NLAKES .gt. 0) then
            call levelpool_dev_setup(rt_domain(did)%reservoirs, NLAKES, all_lp)
            if (all_lp) then
               chd_resdev_state = 1
               do p = 1, chd_nres     ! host UB (lake index 0 / > NLAKES) stays on the host path
                  if (lkidx(chd_res(p)) .eq. 0 .or. lkidx(chd_res(p)) .gt. NLAKES) chd_resdev_state = -1
               end do
            end if
         end if
         if (.not. allocated(chd_err)) allocate(chd_err(1))
      end if
      if (chd_nres .gt. 0 .and. chd_resdev_state .eq. 1) then
         chd_err(1) = 0
         call chk_res_links(rsl, chd_nres, chd_res, NLINKSL, nq, size(gtoNode,1), size(gtoNode,2), ntq, gtoNode, &
                            chd_gq, size(lkidx), lkidx, QLINK, chd_tmpq, NLAKES, RESHT, QLAKEO, QLAKEI, DTRT_CH, &
                            lpd_ar, lpd_we, lpd_maxh, lpd_wc, lpd_wl, lpd_dl, lpd_oe, lpd_oc, lpd_oa, lpd_opt, chd_err)
!$acc wait(1)
         if (chd_err(1) .ne. 0) call hydro_stop("Invalid lake option supplied to LEVELPOOL_PHYSICS()")
         do p = 1, chd_nres   ! constant outputs of run_levelpool_reservoir (host arrays)
            l_idx = lkidx(chd_res(p))
            if (l_idx .ge. 0) then
               rt_domain(did)%final_reservoir_type(l_idx) = 1
               rt_domain(did)%reservoir_assimilated_value(l_idx) = -9999.0
               rt_domain(did)%reservoir_assimilated_source_file(l_idx) = ""
            end if
         end do
         return
      end if
      ! reservoir links, host, link order
      do p = 1, chd_nres
         k = chd_res(p)
         Quc  = 0.0
         Qup  = 0.0
         if (rsl) then
            do n = 1, gtoNODE(k,1)
               m = gtoNODE(k,n+1)
               if(chd_gq(m,2) .gt. 0)   Quc = Quc + chd_gq(m,2)
               if(chd_gq(m,1) .gt. 0)   Qup = Qup + chd_gq(m,1)
            end do
            l_idx = lkidx(k)
            if(l_idx .ge. 0) then
               call rt_domain(did)%reservoirs(l_idx)%ptr%run(Qup, Quc, 0.0, &
                  RESHT(l_idx), chd_tmpq(k), DTRT_CH, rt_domain(did)%final_reservoir_type(l_idx), &
                  rt_domain(did)%reservoir_assimilated_value(l_idx), rt_domain(did)%reservoir_assimilated_source_file(l_idx))
               QLAKEO(l_idx)  = chd_tmpq(k) !save outflow to lake
               QLAKEI(l_idx)  = Quc           !save inflow to lake
            endif
         else
            do n = 1, gtoNODE(k,1)
               m = gtoNODE(k,n+1)
               Quc = Quc + chd_gq(m,2)
               Qup = Qup + chd_gq(m,1)
            end do
            l_idx = lkidx(k)
            if (l_idx >= 0) then     !-- -999 if not a reservoir in the lookup table (belt-and-suspenders check)
               call rt_domain(did)%reservoirs(l_idx)%ptr%run(Qup, Quc, 0.0, &
                  RESHT(l_idx), QLINK(k,2), DTRT_CH, rt_domain(did)%final_reservoir_type(l_idx), &
                  rt_domain(did)%reservoir_assimilated_value(l_idx), rt_domain(did)%reservoir_assimilated_source_file(l_idx))
               QLAKEO(l_idx)  = QLINK(k,2)     !save outflow to lake
               QLAKEI(l_idx)  = Quc            !save inflow to lake
            end if
         end if
      end do
   end subroutine chn_reach_links_dev

   ! reach-path reservoir links on the device: one thread, link order (statements of the host loop above;
   ! reservoirs(l)%ptr%run(Qup, Quc, 0.0, RESHT(l), outflow, DTRT_CH, ...) = levelpool_run_one_dev).
   subroutine chk_res_links(rsl, nres, res, NLINKSL, nq, ng1, ng2, nTo, gtoNode, gq, nlx, lkidx, QLINK, tmpq, &
                            NLAKES, RESHT, QLAKEO, QLAKEI, DTRT_CH, ar, we, maxh, wc, wl, dl, oe, oc, oa, opt, err)
      use module_levelpool, only: levelpool_run_one_dev
      implicit none
      logical, value :: rsl
      integer, intent(in) :: nres, NLINKSL, nq, ng1, ng2, nTo, nlx, NLAKES
      integer, intent(in) :: res(nres), lkidx(nlx)
      integer(kind=int64), intent(in) :: gtoNode(ng1,ng2)
      real, intent(in) :: gq(nTo,2)
      real :: QLINK(nq,2), tmpq(NLINKSL), RESHT(NLAKES), QLAKEO(NLAKES), QLAKEI(NLAKES)
      real, value :: DTRT_CH
      real, intent(in) :: ar(NLAKES), we(NLAKES), maxh(NLAKES), wc(NLAKES), wl(NLAKES), dl(NLAKES)
      real, intent(in) :: oe(NLAKES), oc(NLAKES), oa(NLAKES)
      integer, intent(in) :: opt(NLAKES)
      integer :: err(1)
      integer :: p, k, n, m, l, ierr
      real :: Quc, Qup, hnew, qo
!$acc serial default(present) async(1)
!$acc loop seq
      do p = 1, nres
         k = res(p)
         Quc  = 0.0
         Qup  = 0.0
         if (rsl) then
!$acc loop seq
            do n = 1, gtoNODE(k,1)
               m = gtoNODE(k,n+1)
               if(gq(m,2) .gt. 0)   Quc = Quc + gq(m,2)
               if(gq(m,1) .gt. 0)   Qup = Qup + gq(m,1)
            end do
         else
!$acc loop seq
            do n = 1, gtoNODE(k,1)
               m = gtoNODE(k,n+1)
               Quc = Quc + gq(m,2)
               Qup = Qup + gq(m,1)
            end do
         end if
         l = lkidx(k)
         if (l .ge. 0) then
            call levelpool_run_one_dev(l, Qup, Quc, 0.0, DTRT_CH, RESHT(l), hnew, qo, ierr, NLAKES, &
                                       ar, we, maxh, wc, wl, dl, oe, oc, oa, opt)
            if (ierr .ne. 0) err(1) = 1
            RESHT(l) = hnew
            if (rsl) then
               tmpq(k) = qo
               QLAKEO(l)  = tmpq(k) !save outflow to lake
            else
               QLINK(k,2) = qo
               QLAKEO(l)  = QLINK(k,2)     !save outflow to lake
            end if
            QLAKEI(l)  = Quc            !save inflow to lake
         end if
      end do
!$acc end serial
   end subroutine chk_res_links

   ! end of the sub-step: QLINK(k,2) = tmpQLINK(k,2) (not for TYPEL 1, RSL: not for TYPEL 2); QLINK(k,1) = QLINK(k,2)
   subroutine chn_reach_copy_dev(rsl, NLINKSL, nq, QLINK, TYPEL)
      implicit none
      logical, intent(in) :: rsl
      integer, intent(in) :: NLINKSL, nq
      real :: QLINK(nq,2)
      integer, intent(in) :: TYPEL(NLINKSL)
      call chk_copyback(rsl, NLINKSL, nq, QLINK, TYPEL, chd_tmpq)
!$acc wait(1)
   end subroutine chn_reach_copy_dev

   subroutine chk_copyback(rsl, NLINKSL, nq, QLINK, TYPEL, tmpq)
      implicit none
      logical, value :: rsl
      integer, intent(in) :: NLINKSL, nq
      real :: QLINK(nq,2)
      integer, intent(in) :: TYPEL(NLINKSL)
      real, intent(in) :: tmpq(NLINKSL)
      integer :: k, tskip
      tskip = 1
      if (rsl) tskip = 2
!$acc parallel loop gang vector default(present) async(1)
      do k = 1, NLINKSL
         if(TYPEL(k) .ne. tskip) then
            QLINK(k,2) = tmpq(k)
         endif
         QLINK(k,1) = QLINK(k,2)    !assing link flow of current to be previous for next time step
      end do
   end subroutine chk_copyback
#endif

end module module_channel_routing

!! Is this outside the module scope on purpose?
#ifdef MPP_LAND
 subroutine checkReach(ii,  inVar)
   use module_mpp_land
   use module_RT_data, only: rt_domain
   use MODULE_mpp_ReachLS, only : updatelinkv,                   &
                                 ReachLS_write_io, gbcastvalue, &
                                 gbcastreal2
   implicit none
   integer :: ii
   real,dimension(rt_domain(1)%nlinksl) :: inVar
   real:: g_var(rt_domain(1)%gnlinksl)
   call ReachLS_write_io(inVar, g_var)
   if(my_id .eq. io_id) then
      write(ii,*) g_var
      call flush(ii)
   endif
 end subroutine checkReach
#endif
