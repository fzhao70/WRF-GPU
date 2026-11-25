! W3 staged WRF dispatcher. Upstream regions retain their original CRLF bytes.
module NoahmpDriverMainMod
  use NoahmpIOVarType, only : NoahmpIO_type
  implicit none
  private
  public :: NoahmpDriverMain, NoahmpDriverInputMapInit
contains

  subroutine NoahmpDriverInputMapInit(NoahmpIO, inputs_on_device)
    use NoahmpGpuCapabilityMod, only : NoahmpGpuCapable
    use NoahmpGpuDriverMod, only : NoahmpGpuIOAllocated, NoahmpGpuResidencyInit
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    logical, intent(out) :: inputs_on_device

    inputs_on_device = NoahmpGpuCapable(NoahmpIO)
    if (.not. inputs_on_device) return
    inputs_on_device = NoahmpGpuIOAllocated(NoahmpIO)
    if (inputs_on_device) call NoahmpGpuResidencyInit(NoahmpIO)
  end subroutine NoahmpDriverInputMapInit

  subroutine NoahmpDriverMain(NoahmpIO, inputs_on_device)
    use NoahmpGpuCapabilityMod, only : NoahmpGpuCapable
    use NoahmpGpuDriverMod, only : NoahmpGpuRun, NoahmpGpuResidencyFinalize, NoahmpGpuInputsToHost
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    logical, optional, intent(in) :: inputs_on_device
    logical :: capable, handled, device_inputs

    ! Reuse the wrapper's decision; direct callers retain the capability check.
    device_inputs = .false.
    if (present(inputs_on_device)) then
      device_inputs = inputs_on_device
      capable = inputs_on_device
    else
      capable = NoahmpGpuCapable(NoahmpIO)
    end if
    if (.not. capable) then
      ! Forcing/state copies on this host tile are fresh; materialize only
      ! the surrounding device-owned rectangles before domain teardown.
      call NoahmpGpuInputsToHost(NoahmpIO, device_inputs)
      call NoahmpGpuResidencyFinalize(NoahmpIO, host_current=.true.)
    end if
    call NoahmpDriverPrepare(NoahmpIO, device_inputs)
    if (capable) then
      call NoahmpGpuRun(NoahmpIO, NoahmpDriverPrepareOcean, NoahmpDriverHostColumn, handled, device_inputs)
      if (.not. handled) then
        ! Rejected before HostMask: restore moved forcing/state for the host
        ! loop while preserving the accumulator zeros from preparation.
        call NoahmpGpuInputsToHost(NoahmpIO, device_inputs)
        call NoahmpGpuResidencyFinalize(NoahmpIO, host_current=.true.)
        call NoahmpDriverHostLoop(NoahmpIO)
      end if
    else
      call NoahmpDriverHostLoop(NoahmpIO)
    end if
  end subroutine NoahmpDriverMain

  subroutine NoahmpDriverPrepare(NoahmpIO, on_device)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    ! Phase 19: zero the ten accumulators on the device when the GPU inputs are resident, so these
    ! managed pages stop migrating host<->device every step (faults at the upstream lines below).
    logical, optional, intent(in) :: on_device
    integer :: I, J, K
    logical :: dev
    dev = .false.
    if (present(on_device)) dev = on_device
! W3_BEGIN_UPSTREAM_PREPARE
    !---------------------------------------------------------------------
    !  Treatment of Noah-MP soil timestep
    !---------------------------------------------------------------------
    NoahmpIO%CALCULATE_SOIL    = .false.
    NoahmpIO%SOIL_UPDATE_STEPS = nint(NoahmpIO%SOILTSTEP / NoahmpIO%DTBL)
    NoahmpIO%SOIL_UPDATE_STEPS = max(NoahmpIO%SOIL_UPDATE_STEPS,1)

    if ( NoahmpIO%SOIL_UPDATE_STEPS == 1 ) then
       !$acc parallel loop collapse(2) present(NoahmpIO) if(dev)
       do J = NoahmpIO%JTS, NoahmpIO%JTE
       do I = NoahmpIO%ITS, NoahmpIO%ITE
          NoahmpIO%ACC_SSOILXY(I,J)    = 0.0
          NoahmpIO%ACC_QINSURXY(I,J)   = 0.0
          NoahmpIO%ACC_QSEVAXY(I,J)    = 0.0
          NoahmpIO%ACC_ETRANIXY(I,:,J) = 0.0
          NoahmpIO%ACC_DWATERXY(I,J)   = 0.0
          NoahmpIO%ACC_PRCPXY(I,J)     = 0.0
          NoahmpIO%ACC_ECANXY(I,J)     = 0.0
          NoahmpIO%ACC_ETRANXY(I,J)    = 0.0
          NoahmpIO%ACC_EDIRXY(I,J)     = 0.0
          NoahmpIO%ACC_GLAFLWXY(I,J)   = 0.0
       enddo
       enddo
    endif

    if ( NoahmpIO%SOIL_UPDATE_STEPS > 1 ) then
       if ( mod(NoahmpIO%ITIMESTEP, NoahmpIO%SOIL_UPDATE_STEPS) == 1 ) then
          !$acc parallel loop collapse(2) present(NoahmpIO) if(dev)
          do J = NoahmpIO%JTS, NoahmpIO%JTE
          do I = NoahmpIO%ITS, NoahmpIO%ITE
             NoahmpIO%ACC_SSOILXY(I,J)    = 0.0
             NoahmpIO%ACC_QINSURXY(I,J)   = 0.0
             NoahmpIO%ACC_QSEVAXY(I,J)    = 0.0
             NoahmpIO%ACC_ETRANIXY(I,:,J) = 0.0
             NoahmpIO%ACC_DWATERXY(I,J)   = 0.0
             NoahmpIO%ACC_PRCPXY(I,J)     = 0.0
             NoahmpIO%ACC_ECANXY(I,J)     = 0.0
             NoahmpIO%ACC_ETRANXY(I,J)    = 0.0
             NoahmpIO%ACC_EDIRXY(I,J)     = 0.0
             NoahmpIO%ACC_GLAFLWXY(I,J)   = 0.0
          enddo
          enddo
       endif
    endif

    !if ( mod(NoahmpIO%ITIMESTEP, NoahmpIO%SOIL_UPDATE_STEPS) == 0 ) NoahmpIO%CALCULATE_SOIL = .true.
    ! Prevent stale values of calculate_soil from leaking across cpu threads in if-statement above
    NoahmpIO%CALCULATE_SOIL = mod(NoahmpIO%ITIMESTEP, NoahmpIO%SOIL_UPDATE_STEPS) == 0

    !---------------------------------------------------------------------
    !  Prepare Noah-MP driver
    !---------------------------------------------------------------------
    
    ! find length of year for phenology (also S Hemisphere)
    NoahmpIO%YEARLEN = 365
    if (mod(NoahmpIO%YR,4) == 0)then
       NoahmpIO%YEARLEN = 366
       if (mod(NoahmpIO%YR,100) == 0)then
          NoahmpIO%YEARLEN = 365
          if (mod(NoahmpIO%YR,400) == 0)then
             NoahmpIO%YEARLEN = 366
          endif
       endif
    endif

    ! depth to soil interfaces (<0) [m]
    NoahmpIO%ZSOIL(1) = -NoahmpIO%DZS(1)
    do K = 2, NoahmpIO%NSOIL
       NoahmpIO%ZSOIL(K) = -NoahmpIO%DZS(K) + NoahmpIO%ZSOIL(K-1)
    enddo
    
! W3_END_UPSTREAM_PREPARE
  end subroutine NoahmpDriverPrepare

  subroutine NoahmpDriverPrepareOcean(NoahmpIO)
    use NoahmpGpuCapabilityMod, only : NoahmpGpuResident
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer :: I, J, K
    integer :: nice
    ! S1 (phase 38 small): after the first step, when NoahmpIO is device resident, do the sea-ice
    ! test and the sea-ice SH2O/LAI writes on the device.  XICE was last written by the device input
    ! map, so the host ILOOP test faulted its pages back every step (~5 CPU faults/step).  Same
    ! stores (constants) at the same points; ICE and the I/J cursors end as the host loop leaves them.
    if ( NoahmpIO%ITIMESTEP /= 1 .and. NoahmpGpuResident(NoahmpIO) .and. &
         NoahmpIO%ITS <= NoahmpIO%ITE .and. NoahmpIO%JTS <= NoahmpIO%JTE ) then
       nice = 0
       !$acc parallel loop collapse(2) gang vector present(NoahmpIO) reduction(+:nice)
       do J = NoahmpIO%JTS, NoahmpIO%JTE
          do I = NoahmpIO%ITS, NoahmpIO%ITE
             if ( NoahmpIO%XICE(I,J) >= NoahmpIO%XICE_THRESHOLD ) then
                nice = nice + 1
                do K = 1, NoahmpIO%NSOIL
                   NoahmpIO%SH2O(I,K,J) = 1.0
                enddo
                NoahmpIO%LAI(I,J) = 0.01
             endif
          enddo
       enddo
       if ( nice > 0 ) NoahmpIO%ICE = 1
       NoahmpIO%I = NoahmpIO%ITE
       NoahmpIO%J = NoahmpIO%JTE
       return
    endif
    ! Called on the host before the GPU region. Sea-ice points are not in ColumnList; their
    ! SH2O/LAI writes below reach the device output map through managed memory.
    ! Retain the row-by-row ocean initialization and ILOOP skip/write order.
! W3_BEGIN_UPSTREAM_MASK
    JLOOP : do J = NoahmpIO%JTS, NoahmpIO%JTE

       NoahmpIO%J = J
       if ( NoahmpIO%ITIMESTEP == 1 ) then
          do I = NoahmpIO%ITS, NoahmpIO%ITE
             if ( (NoahmpIO%XLAND(I,J)-1.5) >= 0.0 ) then  ! Open water point
                if ( NoahmpIO%XICE(I,J) == 1.0 ) print*,' sea-ice at water point, I=',I,'J=',J
                NoahmpIO%SMSTAV(I,J) = 1.0
                NoahmpIO%SMSTOT(I,J) = 1.0
                do K = 1, NoahmpIO%NSOIL
                   NoahmpIO%SMOIS(I,K,J) = 1.0
                   NoahmpIO%TSLB(I,K,J)  = 273.16
                enddo
             else
                if ( NoahmpIO%XICE(I,J) == 1.0 ) then      ! Sea-ice case
                   NoahmpIO%SMSTAV(I,J) = 1.0
                   NoahmpIO%SMSTOT(I,J) = 1.0
                   do K = 1, NoahmpIO%NSOIL
                      NoahmpIO%SMOIS(I,K,J) = 1.0
                   enddo
                endif
             endif
          enddo
       endif  ! end of initialization over ocean

       ILOOP : do I = NoahmpIO%ITS, NoahmpIO%ITE

          NoahmpIO%I = I
          if ( NoahmpIO%XICE(I,J) >= NoahmpIO%XICE_THRESHOLD ) then  ! Sea-ice point
             NoahmpIO%ICE                        = 1
             NoahmpIO%SH2O(I,1:NoahmpIO%NSOIL,J) = 1.0
             NoahmpIO%LAI (I,J)                  = 0.01
             cycle ILOOP                                             ! Skip any sea-ice points
          else
             if ( (NoahmpIO%XLAND(I,J)-1.5) >= 0.0 ) cycle ILOOP     ! Skip any open water points

          endif     ! land-sea split ends

       enddo ILOOP  ! I loop
    enddo  JLOOP    ! J loop
! W3_END_UPSTREAM_MASK
  end subroutine NoahmpDriverPrepareOcean

  subroutine NoahmpDriverHostColumn(NoahmpIO, grid_i, grid_j)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer, intent(in) :: grid_i, grid_j
    integer :: bounds(4), saved_i, saved_j

    ! A failed device column has performed no IO output transfer. Replay the
    ! exact upstream loop against its unchanged input, restricted to this cell.
    bounds = [NoahmpIO%ITS, NoahmpIO%ITE, NoahmpIO%JTS, NoahmpIO%JTE]
    saved_i = NoahmpIO%I
    saved_j = NoahmpIO%J
    NoahmpIO%ITS = grid_i
    NoahmpIO%ITE = grid_i
    NoahmpIO%JTS = grid_j
    NoahmpIO%JTE = grid_j
    call NoahmpDriverHostLoop(NoahmpIO)
    NoahmpIO%ITS = bounds(1)
    NoahmpIO%ITE = bounds(2)
    NoahmpIO%JTS = bounds(3)
    NoahmpIO%JTE = bounds(4)
    NoahmpIO%I = saved_i
    NoahmpIO%J = saved_j
  end subroutine NoahmpDriverHostColumn

  subroutine NoahmpDriverHostLoop(NoahmpIO)
! W3_BEGIN_UPSTREAM_USES
  use Machine
  use NoahmpVarType
  use NoahmpIOVarType, only : NoahmpIO_type
  use ConfigVarInitMod
  use EnergyVarInitMod
  use ForcingVarInitMod
  use WaterVarInitMod
  use BiochemVarInitMod
  use ConfigVarInTransferMod
  use EnergyVarInTransferMod
  use ForcingVarInTransferMod
  use WaterVarInTransferMod
  use BiochemVarInTransferMod
  use ConfigVarOutTransferMod
  use ForcingVarOutTransferMod
  use EnergyVarOutTransferMod
  use WaterVarOutTransferMod
  use BiochemVarOutTransferMod
  use NoahmpMainMod
  use NoahmpMainGlacierMod
  use module_ra_gfdleta,  only: cal_mon_day

! W3_END_UPSTREAM_USES
    implicit none
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    ! local variables
    type(noahmp_type)                   :: noahmp
    integer                             :: I
    integer                             :: J
    integer                             :: K
    integer                             :: JMONTH, JDAY
    real(kind=kind_noahmp)              :: SOLAR_TIME 
    real(kind=kind_noahmp), dimension( 1:NoahmpIO%nsoil ) :: SAND
    real(kind=kind_noahmp), dimension( 1:NoahmpIO%nsoil ) :: CLAY
    real(kind=kind_noahmp), dimension( 1:NoahmpIO%nsoil ) :: ORGM
! ------------------------------------------------------------------------- 

! W3_BEGIN_UPSTREAM_LOOP
    JLOOP : do J = NoahmpIO%JTS, NoahmpIO%JTE

       NoahmpIO%J = J
       if ( NoahmpIO%ITIMESTEP == 1 ) then
          do I = NoahmpIO%ITS, NoahmpIO%ITE
             if ( (NoahmpIO%XLAND(I,J)-1.5) >= 0.0 ) then  ! Open water point
                if ( NoahmpIO%XICE(I,J) == 1.0 ) print*,' sea-ice at water point, I=',I,'J=',J
                NoahmpIO%SMSTAV(I,J) = 1.0
                NoahmpIO%SMSTOT(I,J) = 1.0
                do K = 1, NoahmpIO%NSOIL
                   NoahmpIO%SMOIS(I,K,J) = 1.0
                   NoahmpIO%TSLB(I,K,J)  = 273.16
                enddo
             else
                if ( NoahmpIO%XICE(I,J) == 1.0 ) then      ! Sea-ice case
                   NoahmpIO%SMSTAV(I,J) = 1.0
                   NoahmpIO%SMSTOT(I,J) = 1.0
                   do K = 1, NoahmpIO%NSOIL
                      NoahmpIO%SMOIS(I,K,J) = 1.0
                   enddo
                endif
             endif
          enddo
       endif  ! end of initialization over ocean

       ILOOP : do I = NoahmpIO%ITS, NoahmpIO%ITE

          NoahmpIO%I = I
          if ( NoahmpIO%XICE(I,J) >= NoahmpIO%XICE_THRESHOLD ) then  ! Sea-ice point
             NoahmpIO%ICE                        = 1
             NoahmpIO%SH2O(I,1:NoahmpIO%NSOIL,J) = 1.0
             NoahmpIO%LAI (I,J)                  = 0.01
             cycle ILOOP                                             ! Skip any sea-ice points
          else
             if ( (NoahmpIO%XLAND(I,J)-1.5) >= 0.0 ) cycle ILOOP     ! Skip any open water points

             !------------------------------------------------------------------------------------
             !  initialize Data Types and transfer all the inputs from 2-D to 1-D column variables
             !------------------------------------------------------------------------------------
             call ConfigVarInitDefault  (noahmp)
             call ConfigVarInTransfer   (noahmp, NoahmpIO)
             call ForcingVarInitDefault (noahmp)
             call ForcingVarInTransfer  (noahmp, NoahmpIO)
             call EnergyVarInitDefault  (noahmp)
             call EnergyVarInTransfer   (noahmp, NoahmpIO)
             call WaterVarInitDefault   (noahmp)
             call WaterVarInTransfer    (noahmp, NoahmpIO)
             call BiochemVarInitDefault (noahmp)
             call BiochemVarInTransfer  (noahmp, NoahmpIO)

             !---------------------------------------------------------------------
             !  hydrological processes for vegetation in urban model
             !  irrigate vegetaion only in urban area, MAY-SEP, 9-11pm
             ! need to be separated from Noah-MP into outside urban specific module 
             !---------------------------------------------------------------------
             if ( (NoahmpIO%IVGTYP(I,J) == NoahmpIO%ISURBAN_TABLE) .or. &
                  (NoahmpIO%IVGTYP(I,J) > NoahmpIO%URBTYPE_beg) ) then
                if ( (NoahmpIO%SF_URBAN_PHYSICS > 0) .and. (NoahmpIO%IRI_URBAN == 1) ) then
                   SOLAR_TIME = (NoahmpIO%JULIAN - int(NoahmpIO%JULIAN))*24 + NoahmpIO%XLONG(I,J)/15.0
                   if ( SOLAR_TIME < 0.0 ) SOLAR_TIME = SOLAR_TIME + 24.0
                   call CAL_MON_DAY(int(NoahmpIO%JULIAN), NoahmpIO%YR, JMONTH, JDAY)
                   if ( (SOLAR_TIME >= 21.0) .and. (SOLAR_TIME <= 23.0) .and. &
                        (JMONTH >= 5) .and. (JMONTH <= 9) ) then
                       noahmp%water%state%SoilMoisture(1) = &
                              max(noahmp%water%state%SoilMoisture(1),noahmp%water%param%SoilMoistureFieldCap(1))
                       noahmp%water%state%SoilMoisture(2) = &
                              max(noahmp%water%state%SoilMoisture(2),noahmp%water%param%SoilMoistureFieldCap(2))
                   endif
                endif
             endif

             !------------------------------------------------------------------------
             !  Call 1D Noah-MP LSM  
             !------------------------------------------------------------------------
         
             ! glacier ice
             if (noahmp%config%domain%VegType == noahmp%config%domain%IndexIcePoint ) then
                 noahmp%config%domain%IndicatorIceSfc = -1  ! Land-ice point      
                 noahmp%forcing%TemperatureSoilBottom = min(noahmp%forcing%TemperatureSoilBottom,263.15) ! set deep glaicer temp to >= -10C
                 call NoahmpMainGlacier(noahmp)
             ! non-glacier land
             else
                 noahmp%config%domain%IndicatorIceSfc = 0   ! land soil point.
                 call NoahmpMain(noahmp)
             endif ! glacial split ends

             !---------------------------------------------------------------------
             !  Transfer 1-D Noah-MP column variables to 2-D output variables
             !---------------------------------------------------------------------
             call ConfigVarOutTransfer (noahmp, NoahmpIO)
             call ForcingVarOutTransfer(noahmp, NoahmpIO)
             call EnergyVarOutTransfer (noahmp, NoahmpIO)
             call WaterVarOutTransfer  (noahmp, NoahmpIO)
             call BiochemVarOutTransfer(noahmp, NoahmpIO) 

          endif     ! land-sea split ends

       enddo ILOOP  ! I loop
    enddo  JLOOP    ! J loop
! W3_END_UPSTREAM_LOOP
  end subroutine NoahmpDriverHostLoop
end module NoahmpDriverMainMod
