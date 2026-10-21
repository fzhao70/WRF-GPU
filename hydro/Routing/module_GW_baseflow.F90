module module_GW_baseflow

!   use overland_data
#ifdef MPP_LAND
   use module_mpp_land
   use MODULE_mpp_GWBUCKET, only: gw_sum_real, gw_write_io_real
   use MODULE_mpp_ReachLS, only : updatelinkv
#endif
   use iso_fortran_env, only: int64
   implicit none

!#include "rt_include.inc"
!yw #include "namelist.inc"

! phase 49 (H6LAKE): persistent state of simp_gw_buck_dev (managed under -gpu=mem:managed).
! Per-basin CSR list of the LSM cells of each GW basin in the host loop order of simp_gw_buck
! (i outer, j inner), built once from the static GWSUBBASMSK; basin partial sums (real*8).
   integer, save :: gwd_ix = -1, gwd_jx = -1, gwd_nb = -1, gwd_ncell = 0
   integer, allocatable, dimension(:), save :: gwd_start, gwd_ci, gwd_cj
   real*8,  allocatable, dimension(:), save :: gwd_sum8, gwd_sum8s, gwd_ct8

contains

!------------------------------------------------------------------------------
!DJG   Simple GW Bucket Model
!      for NHDPLUS mapping
!------------------------------------------------------------------------------

   subroutine simp_gw_buck_nhd(           &
        ix,            jx,                &
        ixrt,          jxrt,              &
        numbasns,      AGGFACTRT,         &
        DT,            INFXSWGT,          &
        runoff1x_in,   runoff2x_in,       &
        cellArea,      area_lsm,          &
        c,             ex,                &
        loss_fraction,                    &
        z_mx,          z_gwsubbas_tmp,    &
        qout_gwsubbas, qin_gwsubbas,      &
        qloss_gwsubbas,                   &
        GWBASESWCRT,   OVRTSWCRT,         &
        LNLINKSL,                         &
        basns_area,                       &
        nhdBuckMask,   bucket_loss,       &
        channelBucket_only )

   use module_UDMAP, only: LNUMRSL, LUDRSL

   implicit none

!!!Declarations...
   integer, intent(in)                               :: ix,jx,ixrt,jxrt
   integer, intent(in)                               :: numbasns, lnlinksl
   real, intent(in), dimension(ix,jx)                :: runoff2x_in
   real, dimension(ixrt,jxrt)                            :: runoff2x , runoff1x
   real, intent(in), dimension(ix,jx)                :: runoff1x_in, area_lsm
   real, intent(in)                                  :: cellArea(ixrt,jxrt),DT
   real, intent(in),dimension(numbasns)              :: C,ex,loss_fraction
   real, intent(inout),dimension(numbasns)              :: z_mx
   real, intent(out),dimension(numbasns)             :: qout_gwsubbas
   !! intent inout for channelBucket_only .eq. 1
   real, intent(inout),dimension(numbasns)           :: qin_gwsubbas
   real, intent(out),dimension(numbasns)             :: qloss_gwsubbas
   real*8                                            :: z_gwsubbas(numbasns)
   real                                              :: qout_max, qout_spill, z_gw_spill
   real, intent(inout),dimension(:)                  :: z_gwsubbas_tmp
   real, intent(in),dimension(ixrt,jxrt)             :: INFXSWGT
   integer, intent(in)                               :: GWBASESWCRT
   integer, intent(in)                               :: OVRTSWCRT
   real, intent(in), dimension(numbasns)             :: basns_area
   integer, intent(in)                               :: channelBucket_only
   integer, intent(in)                               :: bucket_loss

   real, dimension(numbasns)                         :: net_perc
   integer, dimension(numbasns)                      :: nhdBuckMask

   integer                                           :: i,j,bas, k, m, ii,jj

   integer :: AGGFACYRT, AGGFACTRT, AGGFACXRT, IXXRT, JYYRT
   real*8,  dimension(LNLINKSL) :: LQLateral

   real, parameter :: one         = 1.000000000000000
   real, parameter :: m_to_mm     = 1000.000000000000
   real, parameter :: mm_to_m     = one/m_to_mm
   real, parameter :: sqm_to_sqkm = one/1000000.0000000000


!!!Initialize variables...
   net_perc = 0.
   qout_gwsubbas = 0.
   if (bucket_loss .eq. 1) then
      qloss_gwsubbas = 0.
   endif
   z_gwsubbas(1:numbasns) = z_gwsubbas_tmp(1:numbasns)

   if(channelBucket_only .eq. 0) then

      !! Initialize if not passed in
      qin_gwsubbas = 0.

!Assign local value of runoff2 (drainage) for flux caluclation to buckets...

        do J=1,JX
        do I=1,IX
             do AGGFACYRT=AGGFACTRT-1,0,-1
             do AGGFACXRT=AGGFACTRT-1,0,-1
               IXXRT=I*AGGFACTRT-AGGFACXRT
               JYYRT=J*AGGFACTRT-AGGFACYRT
#ifdef MPP_LAND
       if(left_id.ge.0) IXXRT=IXXRT+1
       if(down_id.ge.0) JYYRT=JYYRT+1
!              if(AGGFACTRT .eq. 1) then
!                  IXXRT=I
!                  JYYRT=J
!             endif
#endif
!DJG Implement subgrid weighting routine...
               if( (runoff1x_in(i,j) .lt. 0) .or. (runoff1x_in(i,j) .gt. 1000) ) then
                    runoff1x(IXXRT,JYYRT) = 0
               else
                    runoff1x(IXXRT,JYYRT)=runoff1x_in(i,j)*area_lsm(I,J)     &
                        *INFXSWGT(IXXRT,JYYRT)/cellArea(IXXRT,JYYRT)
               endif

               if( (runoff2x_in(i,j) .lt. 0) .or. (runoff2x_in(i,j) .gt. 1000) ) then
                    runoff2x(IXXRT,JYYRT) = 0
               else
                  runoff2x(IXXRT,JYYRT)=runoff2x_in(i,j)*area_lsm(I,J)     &
                      *INFXSWGT(IXXRT,JYYRT)/cellArea(IXXRT,JYYRT)
               endif
             enddo
             enddo
        enddo
        enddo


       LQLateral = 0
       do k = 1, LNUMRSL
              ! get from land grid runoff
               do m = 1, LUDRSL(k)%ncell
                   ii =  LUDRSL(k)%cell_i(m)
                   jj =  LUDRSL(k)%cell_j(m)
                   if(ii .gt. 0 .and. jj .gt. 0) then
                           LQLateral(k) = LQLateral(k)+runoff2x(ii,jj)*LUDRSL(k)%cellWeight(m) * mm_to_m &
                               *cellArea(ii,jj)
                   endif
               end do
       end do


#ifdef MPP_LAND
       call updateLinkV(LQLateral, net_perc)      ! m^3

#else
       net_perc = LQLateral        ! m^3
#endif

    endif !! if channelBucket_only .eq. 0 else

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!!!Loop through GW basins to adjust for inflow/outflow
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!



   DO bas=1,numbasns     ! Loop for GW bucket calcs...
      if(nhdBuckMask(bas) .eq. 1) then     ! if the basn is masked

         if(channelBucket_only .eq. 0) then
            !! If not using channelBucket_only, save qin_gwsubbas
            qin_gwsubbas(bas) = net_perc(bas)             !units (m^3)
         else
            !! If using channelBucket_only, get net_perc from the passed qin_gwsubbas
            net_perc(bas)     = qin_gwsubbas(bas)         !units (m^3)
         end if

         ! !Adjust level of GW depth...(conceptual GW bucket units (mm))
         z_gwsubbas(bas) = z_gwsubbas(bas) + net_perc(bas) / basns_area(bas)   ! m

         ! !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
         !Calculate baseflow as a function of GW bucket depth...
         ! !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
         if( (GWBASESWCRT.eq.1) .or. (GWBASESWCRT.eq.4) ) then  !active bucket model

            !DJG...Estimation of bucket 'overflow' (qout_spill) if/when bucket gets filled...
            qout_spill = 0.
            z_gw_spill = 0.

            !!DJG...convert z_mx to millimeters...for v2 and later...
            !yw  added by Wei Yu...If block is to accomodate old parameter file...
            !                    if(z_mx(bas) .gt. 5) then
            !                         z_mx(bas) = z_mx(bas) * mm_to_m    ! change from mm to meters
            !                    endif

               if (z_gwsubbas(bas).gt.z_mx(bas) * mm_to_m) then  !If/then for bucket overflow case...

                    z_gw_spill = z_gwsubbas(bas) - z_mx(bas) * mm_to_m    ! meters
                    z_gwsubbas(bas) = z_mx(bas) * mm_to_m    ! meters

               else
                      z_gw_spill = 0.
               end if   ! End if for bucket overflow case...

               qout_spill = z_gw_spill*(basns_area(bas))/DT  !amount spilled from bucket overflow...units (m^3/s)

!DJG...Maximum estimation of bucket outlfow that is limited by total quantity in bucket...
               qout_max = z_gwsubbas(bas)*(basns_area(bas))/DT   ! (m^3/s)   ! Estimate max bucket disharge limit to total volume in bucket...(m^3/s)


! Assume exponential relation between z/zmax and Q...
!DJG force asymptote to zero to prevent 'overdraft'...
               if(GWBASESWCRT.eq.1) then ! Exponential model
                   qout_gwsubbas(bas) = C(bas)*(exp(ex(bas)*z_gwsubbas(bas)/(z_mx(bas) * mm_to_m))-1) ! q_out (m^3/s)

               elseif(GWBASESWCRT.eq.4) then ! Updated exponential model normalized by area
                   qout_gwsubbas(bas) = C(bas)*(basns_area(bas)*sqm_to_sqkm)*(exp(ex(bas)*z_gwsubbas(bas)/(z_mx(bas)*mm_to_m))-1) ! q_out (m^3/s)

               end if

!DJG...Calculation of max bucket outlfow that is limited by total quantity in bucket...
               qout_gwsubbas(bas) = MIN(qout_max,qout_gwsubbas(bas))   ! Limit bucket discharge to max. bucket limit   (m^3/s)

               if (bucket_loss .eq. 1) then
                    qloss_gwsubbas(bas) = qout_gwsubbas(bas)*loss_fraction(bas)
                    qout_gwsubbas(bas) = qout_gwsubbas(bas)-qloss_gwsubbas(bas)
               endif

          elseif (GWBASESWCRT.eq.2) then  !Pass through/steady-state bucket

! Assuming a steady-state (inflow=outflow) model...
!DJG convert input and output units to cms...       qout_gwsubbas(bas) = qin_gwsubbas(bas)  !steady-state model...(m^3)
               qout_gwsubbas(bas) = qin_gwsubbas(bas)/DT  !steady-state model...(m^3/s)

          end if    ! End if for bucket model discharge type....


!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!Adjust level of GW depth in bucket...
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

          if (bucket_loss .eq. 1) then
             z_gwsubbas(bas) = z_gwsubbas(bas) - (qout_gwsubbas(bas)+qloss_gwsubbas(bas))*DT/( basns_area(bas) )   ! units (meters)
          else
             z_gwsubbas(bas) = z_gwsubbas(bas) - (qout_gwsubbas(bas))*DT/( basns_area(bas) )   ! units (meters)
          endif

!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
!Combine calculated bucket discharge and amount spilled from bucket...
!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!

          qout_gwsubbas(bas) = qout_gwsubbas(bas) + qout_spill   ! units (m^3/s)
      else
          qout_gwsubbas(bas) = 0.0
      endif   ! the basns is masked


   END DO                 ! End loop for GW bucket calcs...

   z_gwsubbas_tmp(1:numbasns) = z_gwsubbas(1:numbasns)     ! units (meters)


!------------------------------------------------------------------------------
   End subroutine simp_gw_buck_nhd
!------------------------------------------------------------------------------
!------------------------------------------------------------------------------
!DJG   Simple GW Bucket Model
!------------------------------------------------------------------------------

   subroutine simp_gw_buck(ix,jx,ixrt,jxrt,numbasns,gnumbasns,basns_area,basnsInd,gw_strm_msk_lind,&
                            gwsubbasmsk, runoff1x_in, runoff2x_in, z_gwsubbas_tmp, qin_gwsubbas,&
                            qout_gwsubbas,qinflowbase,gw_strm_msk,gwbas_pix_ct,dist,DT,&
                            C,ex,z_mx,GWBASESWCRT,OVRTSWCRT)
   implicit none

!!!Declarations...
   integer, intent(in)                               :: ix,jx,ixrt,jxrt
   integer, intent(in)                               :: numbasns, gnumbasns
   integer, intent(in), dimension(ix,jx)             :: gwsubbasmsk
   real, intent(in), dimension(ix,jx)                :: runoff2x_in
   real, dimension(ix,jx)                            :: runoff2x
   real, intent(in), dimension(ix,jx)                :: runoff1x_in
   real, dimension(ix,jx)                            :: runoff1x
   real, intent(in)                                  :: basns_area(numbasns),dist(ixrt,jxrt,9),DT
   integer(kind=int64), intent(in)                   :: basnsInd(numbasns)
   real, intent(in),dimension(numbasns)              :: C,ex,z_mx
   real, intent(out),dimension(numbasns)             :: qout_gwsubbas
   real, intent(out),dimension(numbasns)             :: qin_gwsubbas
   real, dimension(numbasns)                         :: qin_gwsubbas_surf
   real*8                                            :: z_gwsubbas(numbasns)
   real                                              :: qout_max, qout_spill, z_gw_spill
   real, intent(inout),dimension(numbasns)           :: z_gwsubbas_tmp
   real, intent(out),dimension(ixrt,jxrt)            :: qinflowbase
   integer, intent(in),dimension(ixrt,jxrt)          :: gw_strm_msk, gw_strm_msk_lind
   integer, intent(in)                               :: GWBASESWCRT
   integer, intent(in)                               :: OVRTSWCRT


   real*8, dimension(numbasns)                      :: sum_perc8, ct_bas8, sum_perc8_surf
   real, dimension(numbasns)                        :: sum_perc, sum_perc_surf
   real, dimension(numbasns)                        :: net_perc, net_perc_surf

   real, dimension(numbasns)                        :: ct_bas
   real, dimension(numbasns)                        :: gwbas_pix_ct
   integer                                          :: i,j,bas, k
   character(len=19)				    :: header
   character(len=1)				    :: jnk


!!!Initialize variables...
! phase 49 (H6LAKE) upstream fix: qout_spill is read below for every GWBASESWCRT but assigned only
! in the GWBASESWCRT=1 branch (uninitialised read for =2 and >=4); intended value 0.
   qout_spill = 0.
   ct_bas8 = 0
   sum_perc8 = 0.
   sum_perc8_surf = 0.
   net_perc = 0.
   net_perc_surf = 0.
   qout_gwsubbas = 0.
   qin_gwsubbas = 0.
   qin_gwsubbas_surf = 0.
   z_gwsubbas = z_gwsubbas_tmp

!Assign local value of runoff2 (drainage) for flux caluclation to buckets...
   runoff2x = runoff2x_in
   runoff1x = runoff1x_in




!!!Calculate aggregated percolation from deep runoff into GW basins...
   do i=1,ix
     do j=1,jx

!!DJG 4/15/2015...reset runoff2x, runoff1x, values to 0 where extreme values exist...(<0 or
!> 1000)
       if((runoff2x(i,j).lt.0.).OR.(runoff2x(i,j).gt.1000.)) then
         runoff2x(i,j)=0.
       end if
       if((runoff1x(i,j).lt.0.).OR.(runoff1x(i,j).gt.1000.)) then
         runoff1x(i,j)=0.
       end if

       do bas=1,numbasns
         if(gwsubbasmsk(i,j).eq.basnsInd(bas) ) then
           !ADCHANGE: Separate surface input from subsurface
           if(OVRTSWCRT.eq.0) then
             sum_perc8_surf(bas) = sum_perc8_surf(bas)+runoff1x(i,j)
           end if
           sum_perc8(bas) = sum_perc8(bas)+runoff2x(i,j)  !Add only drainage to bucket...runoff2x in (mm)
           ct_bas8(bas) = ct_bas8(bas) + 1
         end if
       end do
     end do
   end do

#ifdef MPP_LAND
    call gw_sum_real(sum_perc8,numbasns,gnumbasns,basnsInd)
    call gw_sum_real(sum_perc8_surf,numbasns,gnumbasns,basnsInd)
    call gw_sum_real(ct_bas8,numbasns,gnumbasns,basnsInd)
#endif
   sum_perc = sum_perc8
   sum_perc_surf = sum_perc8_surf
   ct_bas = ct_bas8




!!!Loop through GW basins to adjust for inflow/outflow

   DO bas=1,numbasns     ! Loop for GW bucket calcs...
! #ifdef MPP_LAND
!      if(ct_bas(bas) .gt. 0) then
! #endif

     net_perc(bas) = sum_perc(bas) / ct_bas(bas)   !units (mm)
!DJG...old change to cms     qin_gwsubbas(bas) = net_perc(bas)/1000. * ct_bas(bas) * basns_area(bas) !units (m^3)
     qin_gwsubbas(bas) = net_perc(bas)/1000.* &
                         ct_bas(bas)*basns_area(bas)/DT    !units (m^3/s)

!ADCHANGE: Separate tracking for surface runoff term to push straight to pass-through
     net_perc_surf(bas) = sum_perc_surf(bas) / ct_bas(bas)   !units (mm)
     qin_gwsubbas_surf(bas) = net_perc_surf(bas)/1000.* &
                         ct_bas(bas)*basns_area(bas)/DT    !units (m^3/s)

!Adjust level of GW depth...(conceptual GW bucket units (mm))
!DJG...old change to cms inflow...     z_gwsubbas(bas) = z_gwsubbas(bas) + net_perc(bas) / 1000.0   ! (m)

!DJG...debug    write (6,*) "DJG...before",C(bas),ex(bas),z_gwsubbas(bas),z_mx(bas),z_gwsubbas(bas)/z_mx(bas)

     z_gwsubbas(bas) = z_gwsubbas(bas) + qin_gwsubbas(bas)*DT/( &
                       ct_bas(bas)*basns_area(bas))*1000.   !  units (mm)





!Calculate baseflow as a function of GW bucket depth...

     if(GWBASESWCRT.eq.1) then  !active exponential bucket... if/then for bucket model discharge type...

!DJG...Estimation of bucket 'overflow' (qout_spill) if/when bucket gets filled...
     qout_spill = 0.
     z_gw_spill = 0.
     if (z_gwsubbas(bas).gt.z_mx(bas)) then  !If/then for bucket overflow case...
       z_gw_spill = z_gwsubbas(bas) - z_mx(bas)
       z_gwsubbas(bas) = z_mx(bas)
#ifdef HYDRO_D
       write (6,*) "Bucket spilling...", bas, z_gwsubbas(bas), z_mx(bas), z_gw_spill
#endif
     else
       z_gw_spill = 0.
     end if   ! End if for bucket overflow case...

     qout_spill = z_gw_spill/1000.*(ct_bas(bas)*basns_area(bas))/DT  !amount spilled from bucket overflow...units (cms)


!DJG...Maximum estimation of bucket outlfow that is limited by total quantity in bucket...
     qout_max = z_gwsubbas(bas)/1000.*(ct_bas(bas)*basns_area(bas))/DT   ! Estimate max bucket disharge limit to total volume in bucket...(m^3/s)


! Assume exponential relation between z/zmax and Q...
!DJG...old...creates non-asymptotic flow...   qout_gwsubbas(bas) = C(bas)*EXP(ex(bas)*z_gwsubbas(bas)/z_mx(bas)) !Exp.model. q_out (m^3/s)
!DJG force asymptote to zero to prevent 'overdraft'...
!DJG debug hardwire test...       qout_gwsubbas(bas) = 1*(EXP(7.0*10./100.)-1) !Exp.model. q_out (m^3/s)
     qout_gwsubbas(bas) = C(bas)*(EXP(ex(bas)*z_gwsubbas(bas)/z_mx(bas))-1) !Exp.model. q_out (m^3/s)

!DJG...Calculation of max bucket outlfow that is limited by total quantity in bucket...
     qout_gwsubbas(bas) = MIN(qout_max,qout_gwsubbas(bas))   ! Limit bucket discharge to max. bucket limit

!DJG...debug...     write (6,*) "DJG-exp bucket...during",C(bas),ex(bas),z_gwsubbas(bas),qin_gwsubbas(bas),z_mx(bas),z_gwsubbas(bas)/z_mx(bas), qout_gwsubbas(bas), qout_max, qout_spill



     elseif (GWBASESWCRT.eq.2) then  !Pass through/steady-state bucket

! Assuming a steady-state (inflow=outflow) model...
!DJG convert input and output units to cms...       qout_gwsubbas(bas) = qin_gwsubbas(bas)  !steady-state model...(m^3)
       qout_gwsubbas(bas) = qin_gwsubbas(bas)  !steady-state model...(m^3/s)

!DJG...debug       write (6,*) "DJG-pass through...during",C(bas),ex(bas),qin_gwsubbas(bas), z_gwsubbas(bas),z_mx(bas),z_gwsubbas(bas)/z_mx(bas), qout_gwsubbas(bas), qout_max

     end if    ! End if for bucket model discharge type....




!Adjust level of GW depth...
!DJG bug adjust output to be mm and correct area bug...       z_gwsubbas(bas) = z_gwsubbas(bas) - qout_gwsubbas(bas)*DT &
!DJG bug adjust output to be mm and correct area bug...                       / (ct_bas(bas)*basns_area(bas))   !units(m)

     z_gwsubbas(bas) = z_gwsubbas(bas) - qout_gwsubbas(bas)*DT/( &
                       ct_bas(bas)*basns_area(bas))*1000.   ! units (mm)

!DJG...Combine calculated bucket discharge and amount spilled from bucket...
!ADCHANGE: Add in surface runoff as direct pass-through
     qout_gwsubbas(bas) = qout_gwsubbas(bas) + qout_spill + qin_gwsubbas_surf(bas)  ! units (cms)


!DJG...debug     write (6,*) "DJG...after",C(bas),ex(bas),z_gwsubbas(bas),z_mx(bas),z_gwsubbas(bas)/z_mx(bas), qout_gwsubbas(bas), qout_spill
!DJG...debug     write (6,*) "DJG...after...calc",bas,ct_bas(bas),ct_bas(bas)*basns_area(bas),basns_area(bas),DT




! #ifdef MPP_LAND
!      endif
! #endif
   END DO                 ! End loop for GW bucket calcs...

   z_gwsubbas_tmp = z_gwsubbas


!!!Distribute basin integrated baseflow to stream pixels as stream 'inflow'...

      qinflowbase = 0.


      do i=1,ixrt
        do j=1,jxrt
!!!    -simple uniform disaggregation (8.31.06)
           if (gw_strm_msk_lind(i,j).gt.0) then

             qinflowbase(i,j) = qout_gwsubbas(gw_strm_msk_lind(i,j))*1000.*DT/ &
                gwbas_pix_ct(gw_strm_msk_lind(i,j))/dist(i,j,9)     ! units (mm) that gets passed into chan routing as stream inflow

           end if
        end do
      end do


!!!    - weighted redistribution...(need to pass accum weights (slope) in...)
!        NOT FINISHED just BASIC framework...
!         do bas=1,numbasns
!           do k=1,gwbas_pix_ct(bas)
!             qinflowbase(i,j) = k*slope
!           end do
!         end do

        z_gwsubbas = z_gwsubbas_tmp


!------------------------------------------------------------------------------
   End subroutine simp_gw_buck
!------------------------------------------------------------------------------

#ifdef MPP_LAND
!------------------------------------------------------------------------------
! phase 49 (H6LAKE): device version of simp_gw_buck (same argument list, same results).
!  1. basin sums: one device thread per basin walks its CSR cell list in the host order
!     (i outer, j inner) -> sum_perc8 / sum_perc8_surf / ct_bas8 bitwise equal to the
!     O(cells x basins) host search; clamping (<0 or >1000 -> 0) applied on read as in the original.
!  2. gw_sum_real (MPI, host) unchanged, after !$acc wait(1).
!  3. bucket update: one device thread per basin, statements of the original basin loop
!     (real*8 depth, EXP for GWBASESWCRT=1 = device libm, the only transcendental).
!  4. qinflowbase: one device thread per routing cell.
! Ends with !$acc wait(1): host readers (channel routing, output, MPI) see completed data.
!------------------------------------------------------------------------------
   subroutine simp_gw_buck_dev(ix,jx,ixrt,jxrt,numbasns,gnumbasns,basns_area,basnsInd,gw_strm_msk_lind,&
                            gwsubbasmsk, runoff1x_in, runoff2x_in, z_gwsubbas_tmp, qin_gwsubbas,&
                            qout_gwsubbas,qinflowbase,gw_strm_msk,gwbas_pix_ct,dist,DT,&
                            C,ex,z_mx,GWBASESWCRT,OVRTSWCRT)
   implicit none
   integer, intent(in)                               :: ix,jx,ixrt,jxrt
   integer, intent(in)                               :: numbasns, gnumbasns
   integer, intent(in), dimension(ix,jx)             :: gwsubbasmsk
   real, intent(in), dimension(ix,jx)                :: runoff2x_in
   real, intent(in), dimension(ix,jx)                :: runoff1x_in
   real, intent(in)                                  :: basns_area(numbasns),dist(ixrt,jxrt,9),DT
   integer(kind=int64), intent(in)                   :: basnsInd(numbasns)
   real, intent(in),dimension(numbasns)              :: C,ex,z_mx
   real, intent(out),dimension(numbasns)             :: qout_gwsubbas
   real, intent(out),dimension(numbasns)             :: qin_gwsubbas
   real, intent(inout),dimension(numbasns)           :: z_gwsubbas_tmp
   real, intent(out),dimension(ixrt,jxrt)            :: qinflowbase
   integer, intent(in),dimension(ixrt,jxrt)          :: gw_strm_msk, gw_strm_msk_lind
   integer, intent(in)                               :: GWBASESWCRT
   integer, intent(in)                               :: OVRTSWCRT
   real, dimension(numbasns)                         :: gwbas_pix_ct

   integer :: nb

   nb = max(numbasns, 1)
   if (gwd_ix /= ix .or. gwd_jx /= jx .or. gwd_nb /= numbasns) then
      call gwd_build(ix, jx, numbasns, gwsubbasmsk, basnsInd)
   endif

!!!Calculate aggregated percolation from deep runoff into GW basins (ordered per-basin gather)...
   if (numbasns > 0) then
      call gwd_basin_sums_k(ix, jx, numbasns, nb, gwd_ncell, gwd_start, gwd_ci, gwd_cj, &
           runoff1x_in, runoff2x_in, OVRTSWCRT, gwd_sum8, gwd_sum8s, gwd_ct8)
      !$acc wait(1)
   endif

   call gw_sum_real(gwd_sum8,numbasns,gnumbasns,basnsInd)
   call gw_sum_real(gwd_sum8s,numbasns,gnumbasns,basnsInd)
   call gw_sum_real(gwd_ct8,numbasns,gnumbasns,basnsInd)

!!!Loop through GW basins to adjust for inflow/outflow
!!!Distribute basin integrated baseflow to stream pixels as stream 'inflow'...
!   (numbasns = 0: no basin on this rank, gw_strm_msk_lind <= 0 everywhere -> qinflowbase = 0)
   if (numbasns > 0) then
      call gwd_bucket_k(numbasns, nb, gwd_sum8, gwd_sum8s, gwd_ct8, basns_area, C, ex, z_mx, DT, &
           GWBASESWCRT, z_gwsubbas_tmp, qin_gwsubbas, qout_gwsubbas)
      call gwd_qinflow_k(ixrt, jxrt, numbasns, gw_strm_msk_lind, qout_gwsubbas, gwbas_pix_ct, dist, DT, &
           qinflowbase)
   else
      call gwd_zero2_k(ixrt, jxrt, qinflowbase)
   endif
   !$acc wait(1)

   end subroutine simp_gw_buck_dev


! Host, once (GWSUBBASMSK is static after READ_SIMP_GW): CSR cell lists per basin in the order in
! which simp_gw_buck adds them (do i=1,ix; do j=1,jx; do bas=1,numbasns; if mask == basnsInd(bas)).
   subroutine gwd_build(ix, jx, numbasns, gwsubbasmsk, basnsInd)
   implicit none
   integer, intent(in) :: ix, jx, numbasns
   integer, intent(in) :: gwsubbasmsk(ix,jx)
   integer(kind=int64), intent(in) :: basnsInd(numbasns)
   integer :: i, j, bas, ntot, nb
   integer, allocatable :: fill(:)

   nb = max(numbasns, 1)
   if (allocated(gwd_start)) deallocate(gwd_start)
   if (allocated(gwd_ci)) deallocate(gwd_ci)
   if (allocated(gwd_cj)) deallocate(gwd_cj)
   if (allocated(gwd_sum8)) deallocate(gwd_sum8)
   if (allocated(gwd_sum8s)) deallocate(gwd_sum8s)
   if (allocated(gwd_ct8)) deallocate(gwd_ct8)
   allocate(gwd_start(nb+1), gwd_sum8(nb), gwd_sum8s(nb), gwd_ct8(nb), fill(nb))
   gwd_start = 0
   gwd_sum8 = 0.d0
   gwd_sum8s = 0.d0
   gwd_ct8 = 0.d0
   fill = 0

   ntot = 0
   do i=1,ix
     do j=1,jx
       do bas=1,numbasns
         if(gwsubbasmsk(i,j).eq.basnsInd(bas) ) then
           gwd_start(bas+1) = gwd_start(bas+1) + 1
           ntot = ntot + 1
         end if
       end do
     end do
   end do
   gwd_start(1) = 1
   do bas = 1, nb
     gwd_start(bas+1) = gwd_start(bas+1) + gwd_start(bas)
   end do

   allocate(gwd_ci(max(ntot,1)), gwd_cj(max(ntot,1)))
   gwd_ci = 1
   gwd_cj = 1
   do i=1,ix
     do j=1,jx
       do bas=1,numbasns
         if(gwsubbasmsk(i,j).eq.basnsInd(bas) ) then
           gwd_ci(gwd_start(bas) + fill(bas)) = i
           gwd_cj(gwd_start(bas) + fill(bas)) = j
           fill(bas) = fill(bas) + 1
         end if
       end do
     end do
   end do
   deallocate(fill)

   gwd_ncell = max(ntot,1)
   gwd_ix = ix
   gwd_jx = jx
   gwd_nb = numbasns
   end subroutine gwd_build


   subroutine gwd_basin_sums_k(ix, jx, numbasns, nb, ncell, start, ci, cj, runoff1x_in, runoff2x_in, &
        OVRTSWCRT, sum_perc8, sum_perc8_surf, ct_bas8)
   implicit none
   integer, intent(in) :: ix, jx, numbasns, nb, ncell, OVRTSWCRT
   integer, intent(in) :: start(nb+1), ci(ncell), cj(ncell)
   real, intent(in) :: runoff1x_in(ix,jx), runoff2x_in(ix,jx)
   real*8, intent(out) :: sum_perc8(nb), sum_perc8_surf(nb), ct_bas8(nb)
   integer :: bas, k, i, j
   real :: runoff1x, runoff2x

   !$acc parallel loop gang vector default(present) async(1) private(runoff1x, runoff2x, i, j)
   do bas = 1, numbasns
     ct_bas8(bas) = 0
     sum_perc8(bas) = 0.
     sum_perc8_surf(bas) = 0.
     !$acc loop seq
     do k = start(bas), start(bas+1) - 1
       i = ci(k)
       j = cj(k)
       runoff2x = runoff2x_in(i,j)
       runoff1x = runoff1x_in(i,j)
       if((runoff2x.lt.0.).OR.(runoff2x.gt.1000.)) then
         runoff2x=0.
       end if
       if((runoff1x.lt.0.).OR.(runoff1x.gt.1000.)) then
         runoff1x=0.
       end if
       if(OVRTSWCRT.eq.0) then
         sum_perc8_surf(bas) = sum_perc8_surf(bas)+runoff1x
       end if
       sum_perc8(bas) = sum_perc8(bas)+runoff2x
       ct_bas8(bas) = ct_bas8(bas) + 1
     end do
   end do
   end subroutine gwd_basin_sums_k


! Statements of the simp_gw_buck basin loop; per-basin arrays of the original (net_perc,
! net_perc_surf, qin_gwsubbas_surf, sum_perc, sum_perc_surf, ct_bas, z_gwsubbas) are thread locals.
! qout_spill starts at 0 for every basin (= the host value after the upstream fix: it is either
! assigned before use (GWBASESWCRT=1) or never assigned).
   subroutine gwd_bucket_k(numbasns, nb, sum_perc8, sum_perc8_surf, ct_bas8, basns_area, C, ex, z_mx, DT, &
        GWBASESWCRT, z_gwsubbas_tmp, qin_gwsubbas, qout_gwsubbas)
   implicit none
   integer, intent(in) :: numbasns, nb, GWBASESWCRT
   real*8, intent(in) :: sum_perc8(nb), sum_perc8_surf(nb), ct_bas8(nb)
   real, intent(in) :: basns_area(numbasns), C(numbasns), ex(numbasns), z_mx(numbasns), DT
   real, intent(inout) :: z_gwsubbas_tmp(numbasns)
   real, intent(out) :: qin_gwsubbas(numbasns), qout_gwsubbas(numbasns)
   integer :: bas
   real*8 :: z_gwsubbas
   real :: sum_perc, sum_perc_surf, ct_bas, net_perc, net_perc_surf, qin_gwsubbas_surf
   real :: qout_max, qout_spill, z_gw_spill

   !$acc parallel loop gang vector default(present) async(1) &
   !$acc   private(z_gwsubbas, sum_perc, sum_perc_surf, ct_bas, net_perc, net_perc_surf, qin_gwsubbas_surf, &
   !$acc           qout_max, qout_spill, z_gw_spill)
   DO bas=1,numbasns
     qout_spill = 0.
     qout_gwsubbas(bas) = 0.
     z_gwsubbas = z_gwsubbas_tmp(bas)
     sum_perc = sum_perc8(bas)
     sum_perc_surf = sum_perc8_surf(bas)
     ct_bas = ct_bas8(bas)

     net_perc = sum_perc / ct_bas   !units (mm)
     qin_gwsubbas(bas) = net_perc/1000.* &
                         ct_bas*basns_area(bas)/DT    !units (m^3/s)

     net_perc_surf = sum_perc_surf / ct_bas   !units (mm)
     qin_gwsubbas_surf = net_perc_surf/1000.* &
                         ct_bas*basns_area(bas)/DT    !units (m^3/s)

     z_gwsubbas = z_gwsubbas + qin_gwsubbas(bas)*DT/( &
                       ct_bas*basns_area(bas))*1000.   !  units (mm)

     if(GWBASESWCRT.eq.1) then

     qout_spill = 0.
     z_gw_spill = 0.
     if (z_gwsubbas.gt.z_mx(bas)) then
       z_gw_spill = z_gwsubbas - z_mx(bas)
       z_gwsubbas = z_mx(bas)
     else
       z_gw_spill = 0.
     end if

     qout_spill = z_gw_spill/1000.*(ct_bas*basns_area(bas))/DT

     qout_max = z_gwsubbas/1000.*(ct_bas*basns_area(bas))/DT

     qout_gwsubbas(bas) = C(bas)*(EXP(ex(bas)*z_gwsubbas/z_mx(bas))-1)

     qout_gwsubbas(bas) = MIN(qout_max,qout_gwsubbas(bas))

     elseif (GWBASESWCRT.eq.2) then

       qout_gwsubbas(bas) = qin_gwsubbas(bas)

     end if

     z_gwsubbas = z_gwsubbas - qout_gwsubbas(bas)*DT/( &
                       ct_bas*basns_area(bas))*1000.   ! units (mm)

     qout_gwsubbas(bas) = qout_gwsubbas(bas) + qout_spill + qin_gwsubbas_surf  ! units (cms)

     z_gwsubbas_tmp(bas) = z_gwsubbas
   END DO
   end subroutine gwd_bucket_k


   subroutine gwd_qinflow_k(ixrt, jxrt, numbasns, gw_strm_msk_lind, qout_gwsubbas, gwbas_pix_ct, dist, DT, &
        qinflowbase)
   implicit none
   integer, intent(in) :: ixrt, jxrt, numbasns
   integer, intent(in) :: gw_strm_msk_lind(ixrt,jxrt)
   real, intent(in) :: qout_gwsubbas(numbasns), gwbas_pix_ct(numbasns), dist(ixrt,jxrt,9), DT
   real, intent(out) :: qinflowbase(ixrt,jxrt)
   integer :: i, j

   !$acc parallel loop gang vector collapse(2) default(present) async(1)
   do j=1,jxrt
     do i=1,ixrt
       qinflowbase(i,j) = 0.
       if (gw_strm_msk_lind(i,j).gt.0) then
         qinflowbase(i,j) = qout_gwsubbas(gw_strm_msk_lind(i,j))*1000.*DT/ &
            gwbas_pix_ct(gw_strm_msk_lind(i,j))/dist(i,j,9)     ! units (mm)
       end if
     end do
   end do
   end subroutine gwd_qinflow_k


   subroutine gwd_zero2_k(ixrt, jxrt, a)
   implicit none
   integer, intent(in) :: ixrt, jxrt
   real, intent(out) :: a(ixrt,jxrt)
   integer :: i, j
   !$acc parallel loop gang vector collapse(2) default(present) async(1)
   do j=1,jxrt
     do i=1,ixrt
       a(i,j) = 0.
     end do
   end do
   end subroutine gwd_zero2_k
#endif




#ifdef MPP_LAND
   subroutine pix_ct_1(in_gw_strm_msk,ixrt,jxrt,gwbas_pix_ct,numbasns,gnumbasns,basnsInd)
      USE module_mpp_land
      implicit none
      integer ::    i,j,ixrt,jxrt,numbasns, bas, gnumbasns, k
      integer,dimension(ixrt,jxrt) :: in_gw_strm_msk
      integer,dimension(global_rt_nx,global_rt_ny) :: gw_strm_msk
      real,dimension(numbasns) :: gwbas_pix_ct
      real,dimension(gnumbasns) :: tmp_gwbas_pix_ct
      integer(kind=int64), intent(in), dimension(:) :: basnsInd

      gw_strm_msk = 0


      call write_IO_rt_int(in_gw_strm_msk, gw_strm_msk)

      call mpp_land_sync()

      if(my_id .eq. IO_id) then
!        tmp_gwbas_pix_ct = 0.0
!         do bas = 1,gnumbasns
!         do i=1,global_rt_nx
!           do j=1,global_rt_ny
!             if(gw_strm_msk(i,j) .eq. bas) then
!                tmp_gwbas_pix_ct(bas) = tmp_gwbas_pix_ct(bas) + 1.0
!             endif
!           end do
!         end do
!         end do

            tmp_gwbas_pix_ct = 0.0
            do i=1,global_rt_nx
              do j=1,global_rt_ny
                if(gw_strm_msk(i,j) .gt. 0) then
                   bas = gw_strm_msk(i,j)
                   tmp_gwbas_pix_ct(bas) = tmp_gwbas_pix_ct(bas) + 1.0
               endif
              end do
            end do
      end if

      call mpp_land_sync()

      if(gnumbasns .gt. 0) then
         call mpp_land_bcast_real(gnumbasns,tmp_gwbas_pix_ct)
      endif
      do k = 1, numbasns
         bas = basnsInd(k)
         gwbas_pix_ct(k) = tmp_gwbas_pix_ct(bas)
      end do


   end subroutine pix_ct_1
#endif





end module module_GW_baseflow
