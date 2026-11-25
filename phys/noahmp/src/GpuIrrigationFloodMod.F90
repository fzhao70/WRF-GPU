module NoahmpGpuIrrigationFloodMod

!!! Estimate irrigation water depth (m) based on surface flooding irrigation method
!!! Reference: chapter 4 of NRCS, Part 623 National Engineering Handbook
!!! Irrigation water is applied on the surface based on present soil moisture and
!!! infiltration rate of the soil. Flooding or overland flow is based on infiltration excess

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuIrrigationInfilPhilipMod, only : IrrigationInfilPhilip
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine IrrigationFlood(noahmp)

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: FLOOD_IRRIGATION
! Original code: P. Valayamkunnath (NCAR) <prasanth@ucar.edu> (08/06/2020)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp) :: InfilRateSfc     ! surface infiltration rate [m/s]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                               &
              SoilTimeStep        => config_soa%domain%SoilTimeStep(soa_icol_)      ,& ! in,    noahmp soil time step [s]
              NumSoilTimeStep     => config_soa%domain%NumSoilTimeStep(soa_icol_)   ,& ! in,    number of time step for calculating soil processes
              IrriFloodRateFac    => water_soa%param%IrriFloodRateFac(soa_icol_)    ,& ! in,    flood application rate factor
              IrrigationFracFlood => water_soa%state%IrrigationFracFlood(soa_icol_) ,& ! in,    fraction of grid under flood irrigation (0 to 1)
              IrrigationAmtFlood  => water_soa%state%IrrigationAmtFlood(soa_icol_)  ,& ! inout, flood irrigation water amount [m]
              SoilSfcInflowAcc    => water_soa%flux%SoilSfcInflowAcc(soa_icol_)     ,& ! inout, accumulated water flux into soil during soil timestep [m/s * dt_soil/dt_main]
              IrrigationRateFlood => water_soa%flux%IrrigationRateFlood(soa_icol_)   & ! inout, flood irrigation water rate [m/timestep]
             )
! ----------------------------------------------------------------------

    ! initialize local variables
    InfilRateSfc = 0.0

    ! estimate infiltration rate based on Philips Eq.
    call IrrigationInfilPhilip(noahmp, SoilTimeStep, InfilRateSfc)  

    ! irrigation rate of flood irrigation. It should be
    ! greater than infiltration rate to get infiltration
    ! excess runoff at the time of application
    IrrigationRateFlood = InfilRateSfc * SoilTimeStep * IrriFloodRateFac   ! Limit irrigation rate to fac*infiltration rate 
    IrrigationRateFlood = IrrigationRateFlood * IrrigationFracFlood

    if ( IrrigationRateFlood >= IrrigationAmtFlood ) then
       IrrigationRateFlood = IrrigationAmtFlood
       IrrigationAmtFlood  = 0.0
    else
       IrrigationAmtFlood  = IrrigationAmtFlood - IrrigationRateFlood
    endif

    ! update water flux going to surface soil
    SoilSfcInflowAcc = SoilSfcInflowAcc + (IrrigationRateFlood / SoilTimeStep * NumSoilTimeStep)  ! [m/s * dt_soil/dt_main]

    end associate

  end subroutine IrrigationFlood

end module NoahmpGpuIrrigationFloodMod
