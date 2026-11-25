module NoahmpGpuPrecipitationHeatAdvectGlacierMod

!!! Estimate heat flux advected from precipitation to glacier ground

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine PrecipitationHeatAdvectGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: none (adapted from PRECIP_HEAT)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: HeatPrcpAirToGrd    ! precipitation advected heat - air to ground [W/m2]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                    &
              TemperatureAirRefHeight => forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex)  ,& ! in,  air temperature [K] at reference height
              TemperatureGrd          => energy_soa%state%TemperatureGrd(soa_icol_)      ,& ! in,  ground temperature [K]
              RainfallRefHeight       => water_soa%flux%RainfallRefHeight(soa_icol_)     ,& ! in,  total liquid rainfall [mm/s] before interception
              SnowfallRefHeight       => water_soa%flux%SnowfallRefHeight(soa_icol_)     ,& ! in,  total snowfall [mm/s] before interception
              SnowfallGround          => water_soa%flux%SnowfallGround(soa_icol_)        ,& ! out, snowfall at ground surface [mm/s]
              RainfallGround          => water_soa%flux%RainfallGround(soa_icol_)        ,& ! out, rainfall at ground surface [mm/s]
              HeatPrecipAdvBareGrd    => energy_soa%flux%HeatPrecipAdvBareGrd(soa_icol_)  & ! out, precipitation advected heat - bare ground net [W/m2]
             )
! ----------------------------------------------------------------------

    ! initialization
    HeatPrcpAirToGrd     = 0.0
    HeatPrecipAdvBareGrd = 0.0
    RainfallGround       = RainfallRefHeight
    SnowfallGround       = SnowfallRefHeight

    ! Heat advection for liquid rainfall
    HeatPrcpAirToGrd     = RainfallGround * (ConstHeatCapacWater/1000.0) * (TemperatureAirRefHeight - TemperatureGrd)

    ! Heat advection for snowfall
    HeatPrcpAirToGrd     = HeatPrcpAirToGrd + &
                           SnowfallGround * (ConstHeatCapacIce/1000.0) * (TemperatureAirRefHeight - TemperatureGrd)

    ! net heat advection
    HeatPrecipAdvBareGrd = HeatPrcpAirToGrd

    ! Put some artificial limits here for stability
    HeatPrecipAdvBareGrd = max(HeatPrecipAdvBareGrd, -20.0)
    HeatPrecipAdvBareGrd = min(HeatPrecipAdvBareGrd,  20.0)

    end associate

  end subroutine PrecipitationHeatAdvectGlacier

end module NoahmpGpuPrecipitationHeatAdvectGlacierMod
