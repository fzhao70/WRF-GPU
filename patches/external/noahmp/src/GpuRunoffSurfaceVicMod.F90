module NoahmpGpuRunoffSurfaceVicMod

!!! Compute saturated area, surface infiltration, and surface runoff based on VIC runoff scheme
!!! This scheme is adopted from VIC model

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSurfaceVIC(noahmp, TimeStep)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: COMPUTE_VIC_SURFRUNOFF
! Original code: Prasanth Valayamkunnath <prasanth@ucar.edu>
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! IN & OUT variabls
    type(noahmp_type)     , intent(inout) :: noahmp
    real(kind=kind_noahmp), intent(in)    :: TimeStep          ! timestep (may not be the same as model timestep)

! local variable
    integer                               :: LoopInd           ! do-loop index
    real(kind=kind_noahmp)                :: InfilExpFac       ! infitration exponential factor
    real(kind=kind_noahmp)                :: WaterDepthInit    ! initial water depth [m]
    real(kind=kind_noahmp)                :: WaterDepthMax     ! Maximum water depth [m]
    real(kind=kind_noahmp)                :: InfilVarTmp       ! temporary infiltration variable
    real(kind=kind_noahmp)                :: SoilMoistTop      ! top layer soil moisture [m]
    real(kind=kind_noahmp)                :: SoilMoistTopMax   ! top layer max soil moisture [m]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                          &
              NumSoilLayer      => config_soa%domain%NumSoilLayer(soa_icol_)   ,& ! in,  number of soil layers
              DepthSoilLayer    => config_soa%domain%DepthSoilLayer ,& ! in,  depth [m] of layer-bottom from soil surface
              SoilMoisture      => water_soa%state%SoilMoisture     ,& ! in,  total soil moisture [m3/m3]
              SoilSfcInflowMean => water_soa%flux%SoilSfcInflowMean(soa_icol_) ,& ! in,  mean water input on soil surface [m/s]
              SoilMoistureSat   => water_soa%param%SoilMoistureSat  ,& ! in,  saturated value of soil moisture [m3/m3]
              InfilFacVic       => water_soa%param%InfilFacVic(soa_icol_)      ,& ! in,  VIC model infiltration parameter
              RunoffSurface     => water_soa%flux%RunoffSurface(soa_icol_)     ,& ! out, surface runoff [m/s]
              InfilRateSfc      => water_soa%flux%InfilRateSfc(soa_icol_)      ,& ! out, infiltration rate at surface [m/s]
              SoilSaturateFrac  => water_soa%state%SoilSaturateFrac(soa_icol_)  & ! out, fractional saturated area for soil moisture
             )
! ----------------------------------------------------------------------

    ! Initialization
    InfilExpFac      = 0.0
    SoilSaturateFrac = 0.0
    WaterDepthMax    = 0.0
    WaterDepthInit   = 0.0
    InfilVarTmp      = 0.0
    SoilMoistTop     = 0.0
    SoilMoistTopMax  = 0.0
    RunoffSurface    = 0.0
    InfilRateSfc     = 0.0

    do LoopInd = 1, NumSoilLayer-2
       SoilMoistTop    = SoilMoistTop + SoilMoisture(soa_icol_, LoopInd) * (-1.0) * DepthSoilLayer(soa_icol_, LoopInd)
       SoilMoistTopMax = SoilMoistTopMax + SoilMoistureSat(soa_icol_, LoopInd) * (-1.0) * DepthSoilLayer(soa_icol_, LoopInd)
    enddo

    ! fractional saturated area from soil moisture
    InfilExpFac      = InfilFacVic / ( 1.0 + InfilFacVic )
    SoilSaturateFrac = 1.0 - (max(0.0, (1.0-(SoilMoistTop/SoilMoistTopMax))))**InfilExpFac
    SoilSaturateFrac = max(0.0, SoilSaturateFrac)
    SoilSaturateFrac = min(1.0, SoilSaturateFrac)

    ! Infiltration for the previous time-step soil moisture based on SoilSaturateFrac
    WaterDepthMax  = (1.0 + InfilFacVic) * SoilMoistTopMax
    WaterDepthInit = WaterDepthMax * (1.0 - (1.0 - SoilSaturateFrac)**(1.0/InfilFacVic))

    ! Solve for surface runoff
    if ( SoilSfcInflowMean == 0.0 ) then
       RunoffSurface = 0.0
    else if ( WaterDepthMax == 0.0 ) then
       RunoffSurface = SoilSfcInflowMean * TimeStep
    else if ( (WaterDepthInit + (SoilSfcInflowMean*TimeStep)) > WaterDepthMax ) then
       RunoffSurface = SoilSfcInflowMean * TimeStep - SoilMoistTopMax + SoilMoistTop
    else
       InfilVarTmp  = 1.0 - ((WaterDepthInit + (SoilSfcInflowMean * TimeStep) ) / WaterDepthMax)
       RunoffSurface = SoilSfcInflowMean * TimeStep - SoilMoistTopMax + SoilMoistTop + &
                       SoilMoistTopMax * (InfilVarTmp**(1.0+InfilFacVic))
    endif

    RunoffSurface = RunoffSurface / TimeStep
    if ( RunoffSurface < 0.0 ) RunoffSurface = 0.0
    if ( RunoffSurface > SoilSfcInflowMean) RunoffSurface = SoilSfcInflowMean

    InfilRateSfc = SoilSfcInflowMean - RunoffSurface

    end associate

  end subroutine RunoffSurfaceVIC

end module NoahmpGpuRunoffSurfaceVicMod
