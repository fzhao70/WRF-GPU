module NoahmpGpuWetlandWaterZhang22Mod

!!! Calculate wetland water processes (Zhang et al., 2022), evaporation is estimated based on Priestley Taylor (P-T) Method

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine WetlandWaterZhang22(noahmp,TimeStep)

! ------------------------ Code history --------------------------------------------------
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! Implementation by Z. Zhang (Zhang et al. 2022)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type),      intent(inout) :: noahmp
    real(kind=kind_noahmp), intent(in)    :: TimeStep       ! timestep (may not be the same as main model timestep)

! local variables
    real(kind=kind_noahmp)                :: LatHeatSpec    ! latent heat vap./sublimation [J/kg]
    real(kind=kind_noahmp)                :: VapPresSlope   ! slope of saturation vapor pressure curve
    real(kind=kind_noahmp)                :: LatHeatPot     ! evaporation from P-T method, energy flux [W/m2]
    real(kind=kind_noahmp)                :: PsychroConst   ! gamma psychrometic constant
    real(kind=kind_noahmp)                :: EvapLatentHeat ! evaporation heat from surface [W/m2]
    real(kind=kind_noahmp)                :: EvapWaterFlux  ! evaporation water from surface [mm/s]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                &
              TemperatureSfc      => energy_soa%state%TemperatureSfc(soa_icol_)      ,& ! in,    surface air temperature [K]
              RadSwAbsSfc         => energy_soa%flux%RadSwAbsSfc(soa_icol_)          ,& ! in,    total absorbed solar radiation [W/m2]
              RadSwReflSfc        => energy_soa%flux%RadSwReflSfc(soa_icol_)         ,& ! in,    total reflected solar radiation [W/m2]
              RadLwNetSfc         => energy_soa%flux%RadLwNetSfc(soa_icol_)          ,& ! in,    total net longwave rad [W/m2] (+ to atm)
              HeatGroundTot       => energy_soa%flux%HeatGroundTot(soa_icol_)        ,& ! in,    total ground heat flux [W/m2] (+ to soil/snow)
              HeatSensibleSfc     => energy_soa%flux%HeatSensibleSfc(soa_icol_)      ,& ! in,    total sensible heat [W/m2] (+ to atm)
              SoilSaturateFrac    => water_soa%state%SoilSaturateFrac(soa_icol_)     ,& ! in,    fractional saturated area for soil moisture
              WetlandCapMax       => water_soa%param%WetlandCapMax(soa_icol_)        ,& ! in,    maximum wetland capacity [m]
              WaterStorageWetland => water_soa%state%WaterStorageWetland(soa_icol_)  ,& ! inout, wetland water storage [mm] 
              RunoffSurface       => water_soa%flux%RunoffSurface(soa_icol_)         ,& ! inout, surface runoff [mm] per soil timestep
              EvapGroundNet       => water_soa%flux%EvapGroundNet(soa_icol_)         ,& ! inout, accumulated net ground evaporation per soil timestep [mm]
              HeatLatentGrd       => energy_soa%flux%HeatLatentGrd(soa_icol_)         & ! inout, ground evaporation heat flux [W/m2] (+ to atm)
             )
! ----------------------------------------------------------------------

    ! set initial value
    EvapWaterFlux  = 0.0
    EvapLatentHeat = 0.0

    ! set psychrometric constant and VapPresSlope
    if ( TemperatureSfc > ConstFreezePoint ) then
       LatHeatSpec = ConstLatHeatEvap
    else
       LatHeatSpec = ConstLatHeatSublim
    endif

    ! determine psychrometic constant
    if ( TemperatureSfc < (273.15+26.85) ) then
       PsychroConst = 0.00040
    else 
       PsychroConst = 0.00041
    endif

    ! calculate slope VapPresSlope based on surface temperature
    if ( TemperatureSfc < (273.15+6.85) ) then
       VapPresSlope = 0.00022
    elseif ( TemperatureSfc < (273.15+16.85) ) then
       VapPresSlope = 0.00042
    elseif ( TemperatureSfc < (273.15+26.85) ) then
       VapPresSlope = 0.00078 
    else 
       VapPresSlope = 0.00132
    endif 

    ! compute wetland water balance
    LatHeatPot = 1.26 * VapPresSlope * (RadSwAbsSfc - RadLwNetSfc - HeatGroundTot) / &
                 (VapPresSlope + PsychroConst)                                           ! LatHeatPot Potential latent heat W/m2 P-T method
    WaterStorageWetland = WaterStorageWetland + RunoffSurface     
    if ( WaterStorageWetland > (LatHeatPot*TimeStep/LatHeatSpec*SoilSaturateFrac) ) then ! if current wetland storage is larger than PET rate 
       EvapWaterFlux = max(LatHeatPot / LatHeatSpec * SoilSaturateFrac, 0.0)             ! evaporation rate mm/s
    else                                                                                 ! if current wetland storage is less than PET rate
       EvapWaterFlux = max(WaterStorageWetland/TimeStep, 0.0)                            ! use all of it
    endif 
    WaterStorageWetland = max(WaterStorageWetland-EvapWaterFlux*TimeStep,0.0)            ! adjust surface wetland storage

    ! adjuest energy and water balance 
    EvapLatentHeat      = EvapWaterFlux * LatHeatSpec                                    ! convert evaporation to latent heat flux 
    HeatSensibleSfc     = HeatSensibleSfc - EvapLatentHeat                               ! reduce sensible heat flux
    HeatLatentGrd       = HeatLatentGrd + EvapLatentHeat                                 ! increase direct evaporation
    RunoffSurface       = max(WaterStorageWetland - WetlandCapMax*1000.0, 0.0)           ! excessive storage becomes runoff
    EvapGroundNet       = EvapGroundNet + EvapWaterFlux                                  ! increase direct evaporation
    WaterStorageWetland = min(WetlandCapMax*1000.0, WaterStorageWetland)

    end associate

  end subroutine WetlandWaterZhang22

end module NoahmpGpuWetlandWaterZhang22Mod
