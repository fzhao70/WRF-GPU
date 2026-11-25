module NoahmpGpuPrecipitationHeatAdvectMod

!!! Estimate heat flux advected from precipitation to vegetation and ground

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine PrecipitationHeatAdvect(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: PRECIP_HEAT
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! The water and heat portions of PRECIP_HEAT are separated in refactored code
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: HeatPrcpAirToCan    ! precipitation advected heat - air to canopy [W/m2]
    real(kind=kind_noahmp)           :: HeatPrcpCanToGrd    ! precipitation advected heat - canopy to ground [W/m2]
    real(kind=kind_noahmp)           :: HeatPrcpAirToGrd    ! precipitation advected heat - air to ground [W/m2]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                    &
              TemperatureAirRefHeight => forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex)  ,& ! in,  air temperature [K] at reference height
              TemperatureCanopy       => energy_soa%state%TemperatureCanopy(soa_icol_)   ,& ! in,  vegetation temperature [K]
              TemperatureGrd          => energy_soa%state%TemperatureGrd(soa_icol_)      ,& ! in,  ground temperature [K]
              VegFrac                 => energy_soa%state%VegFrac(soa_icol_)             ,& ! in,  greeness vegetation fraction
              RainfallRefHeight       => water_soa%flux%RainfallRefHeight(soa_icol_)     ,& ! in,  total liquid rainfall [mm/s] before interception
              SnowfallRefHeight       => water_soa%flux%SnowfallRefHeight(soa_icol_)     ,& ! in,  total snowfall [mm/s] before interception
              DripCanopyRain          => water_soa%flux%DripCanopyRain(soa_icol_)        ,& ! in,  drip rate for intercepted rain [mm/s]
              ThroughfallRain         => water_soa%flux%ThroughfallRain(soa_icol_)       ,& ! in,  throughfall for rain [mm/s]
              DripCanopySnow          => water_soa%flux%DripCanopySnow(soa_icol_)        ,& ! in,  drip (unloading) rate for intercepted snow [mm/s]
              ThroughfallSnow         => water_soa%flux%ThroughfallSnow(soa_icol_)       ,& ! in,  throughfall of snowfall [mm/s]
              HeatPrecipAdvCanopy     => energy_soa%flux%HeatPrecipAdvCanopy(soa_icol_)  ,& ! out, precipitation advected heat - vegetation net [W/m2]
              HeatPrecipAdvVegGrd     => energy_soa%flux%HeatPrecipAdvVegGrd(soa_icol_)  ,& ! out, precipitation advected heat - under canopy net [W/m2]
              HeatPrecipAdvBareGrd    => energy_soa%flux%HeatPrecipAdvBareGrd(soa_icol_)  & ! out, precipitation advected heat - bare ground net [W/m2]
             )
! ----------------------------------------------------------------------

    ! initialization
    HeatPrcpAirToCan     = 0.0
    HeatPrcpCanToGrd     = 0.0
    HeatPrcpAirToGrd     = 0.0
    HeatPrecipAdvCanopy  = 0.0
    HeatPrecipAdvVegGrd  = 0.0
    HeatPrecipAdvBareGrd = 0.0

    ! Heat advection for liquid rainfall
    HeatPrcpAirToCan = VegFrac * RainfallRefHeight * (ConstHeatCapacWater/1000.0) * (TemperatureAirRefHeight-TemperatureCanopy)
    HeatPrcpCanToGrd = DripCanopyRain * (ConstHeatCapacWater/1000.0) * (TemperatureCanopy-TemperatureGrd)
    HeatPrcpAirToGrd = ThroughfallRain * (ConstHeatCapacWater/1000.0) * (TemperatureAirRefHeight-TemperatureGrd)

    ! Heat advection for snowfall
    HeatPrcpAirToCan = HeatPrcpAirToCan + &
                       VegFrac * SnowfallRefHeight * (ConstHeatCapacIce/1000.0) * (TemperatureAirRefHeight-TemperatureCanopy)
    HeatPrcpCanToGrd = HeatPrcpCanToGrd + &
                       DripCanopySnow * (ConstHeatCapacIce/1000.0) * (TemperatureCanopy-TemperatureGrd)
    HeatPrcpAirToGrd = HeatPrcpAirToGrd + &
                       ThroughfallSnow * (ConstHeatCapacIce/1000.0) * (TemperatureAirRefHeight-TemperatureGrd)

    ! net heat advection
    HeatPrecipAdvCanopy  = HeatPrcpAirToCan - HeatPrcpCanToGrd
    HeatPrecipAdvVegGrd  = HeatPrcpCanToGrd
    HeatPrecipAdvBareGrd = HeatPrcpAirToGrd

    ! adjust for VegFrac
    if ( (VegFrac > 0.0) .and. (VegFrac < 1.0) ) then
       HeatPrecipAdvVegGrd  = HeatPrecipAdvVegGrd / VegFrac                  ! these will be multiplied by fraction later
       HeatPrecipAdvBareGrd = HeatPrecipAdvBareGrd / (1.0-VegFrac)
    elseif ( VegFrac <= 0.0 ) then
       HeatPrecipAdvBareGrd = HeatPrecipAdvVegGrd + HeatPrecipAdvBareGrd     ! for case of canopy getting buried
       HeatPrecipAdvVegGrd  = 0.0
       HeatPrecipAdvCanopy  = 0.0
    elseif ( VegFrac >= 1.0 ) then
       HeatPrecipAdvBareGrd = 0.0
    endif

    ! Put some artificial limits here for stability
    HeatPrecipAdvCanopy  = max(HeatPrecipAdvCanopy , -20.0)
    HeatPrecipAdvCanopy  = min(HeatPrecipAdvCanopy ,  20.0)
    HeatPrecipAdvVegGrd  = max(HeatPrecipAdvVegGrd , -20.0)
    HeatPrecipAdvVegGrd  = min(HeatPrecipAdvVegGrd ,  20.0)
    HeatPrecipAdvBareGrd = max(HeatPrecipAdvBareGrd, -20.0)
    HeatPrecipAdvBareGrd = min(HeatPrecipAdvBareGrd,  20.0)

    end associate

  end subroutine PrecipitationHeatAdvect

end module NoahmpGpuPrecipitationHeatAdvectMod
