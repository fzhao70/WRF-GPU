module NoahmpGpuEnergyMainGlacierMod

!!! Main energy module for glacier points including all energy relevant processes
!!! snow thermal property -> radiation -> ground heat flux -> snow temperature solver -> snow/ice phase change

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusSet, NoahmpStatusFailed, &
    NOAHMP_STATUS_FATAL, NOAHMP_STAGE_ENERGY, NOAHMP_ERR_NONPOSITIVE_EMITTED_LONGWAVE
  use NoahmpGpuSnowCoverGlacierMod,                   only : SnowCoverGlacier
  use NoahmpGpuGroundRoughnessPropertyGlacierMod,     only : GroundRoughnessPropertyGlacier
  use NoahmpGpuGroundThermalPropertyGlacierMod,       only : GroundThermalPropertyGlacier
  use NoahmpGpuSurfaceAlbedoGlacierMod,               only : SurfaceAlbedoGlacier
  use NoahmpGpuSurfaceRadiationGlacierMod,            only : SurfaceRadiationGlacier
  use NoahmpGpuSurfaceEmissivityGlacierMod,           only : SurfaceEmissivityGlacier
  use NoahmpGpuResistanceGroundEvaporationGlacierMod, only : ResistanceGroundEvaporationGlacier
  use NoahmpGpuPsychrometricVariableGlacierMod,       only : PsychrometricVariableGlacier
  use NoahmpGpuSurfaceEnergyFluxGlacierMod,           only : SurfaceEnergyFluxGlacier
  use NoahmpGpuGlacierTemperatureMainMod,             only : GlacierTemperatureMain
  use NoahmpGpuGlacierPhaseChangeMod,                 only : GlacierPhaseChange
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine EnergyMainGlacier(noahmp, column_status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: ENERGY_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status
    integer :: soa_icol_

! local variable

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                    &
              RadLwDownRefHeight     => forcing_soa%RadLwDownRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,    downward longwave radiation [W/m2] at reference height
              RadSwDownRefHeight     => forcing_soa%RadSwDownRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,    downward shortwave radiation [W/m2] at reference height
              OptSnowSoilTempTime    => config_soa%nmlist%OptSnowSoilTempTime(soa_icol_) ,& ! in,    options for snow/soil temperature time scheme
              HeatPrecipAdvBareGrd   => energy_soa%flux%HeatPrecipAdvBareGrd(soa_icol_)  ,& ! in,    precipitation advected heat - bare ground net [W/m2]
              TemperatureSfc         => energy_soa%state%TemperatureSfc(soa_icol_)       ,& ! inout, surface temperature [K]
              TemperatureGrd         => energy_soa%state%TemperatureGrd(soa_icol_)       ,& ! inout, ground temperature [K]
              SpecHumiditySfc        => energy_soa%state%SpecHumiditySfc(soa_icol_)      ,& ! inout, specific humidity at bare surface
              SpecHumiditySfcMean    => energy_soa%state%SpecHumiditySfcMean(soa_icol_)  ,& ! inout, specific humidity at surface grid mean
              ExchCoeffMomSfc        => energy_soa%state%ExchCoeffMomSfc(soa_icol_)      ,& ! inout, exchange coefficient [m/s] for momentum, surface, grid mean
              ExchCoeffShSfc         => energy_soa%state%ExchCoeffShSfc(soa_icol_)       ,& ! inout, exchange coefficient [m/s] for heat, surface, grid mean
              SnowDepth              => water_soa%state%SnowDepth(soa_icol_)             ,& ! inout, snow depth [m]
              RoughLenMomSfcToAtm    => energy_soa%state%RoughLenMomSfcToAtm(soa_icol_)  ,& ! out,   roughness length, momentum, surface, sent to coupled model
              WindStressEwSfc        => energy_soa%state%WindStressEwSfc(soa_icol_)      ,& ! out,   wind stress: east-west [N/m2] grid mean
              WindStressNsSfc        => energy_soa%state%WindStressNsSfc(soa_icol_)      ,& ! out,   wind stress: north-south [N/m2] grid mean
              TemperatureRadSfc      => energy_soa%state%TemperatureRadSfc(soa_icol_)    ,& ! out,   radiative temperature [K]
              TemperatureAir2m       => energy_soa%state%TemperatureAir2m(soa_icol_)     ,& ! out,   grid mean 2-m air temperature [K]
              TemperatureAir2mBare   => energy_soa%state%TemperatureAir2mBare(soa_icol_) ,& ! out,   2 m height air temperature [K] bare ground
              EmissivitySfc          => energy_soa%state%EmissivitySfc(soa_icol_)        ,& ! out,   surface emissivity
              RoughLenMomGrd         => energy_soa%state%RoughLenMomGrd(soa_icol_)       ,& ! out,   roughness length, momentum, ground [m]
              WindStressEwBare       => energy_soa%state%WindStressEwBare(soa_icol_)     ,& ! out,   wind stress: east-west [N/m2] bare ground
              WindStressNsBare       => energy_soa%state%WindStressNsBare(soa_icol_)     ,& ! out,   wind stress: north-south [N/m2] bare ground
              SpecHumidity2mBare     => energy_soa%state%SpecHumidity2mBare(soa_icol_)   ,& ! out,   bare ground 2-m water vapor mixing ratio
              SpecHumidity2m         => energy_soa%state%SpecHumidity2m(soa_icol_)       ,& ! out,   grid mean 2-m water vapor mixing ratio
              TemperatureGrdBare     => energy_soa%state%TemperatureGrdBare(soa_icol_)   ,& ! out,   bare ground temperature [K]
              ExchCoeffMomBare       => energy_soa%state%ExchCoeffMomBare(soa_icol_)     ,& ! out,   exchange coeff [m/s] for momentum, above ZeroPlaneDisp, bare ground
              ExchCoeffShBare        => energy_soa%state%ExchCoeffShBare(soa_icol_)      ,& ! out,   exchange coeff [m/s] for heat, above ZeroPlaneDisp, bare ground
              AlbedoSfc              => energy_soa%state%AlbedoSfc(soa_icol_)            ,& ! out,   total shortwave surface albedo
              RadSwReflSfc           => energy_soa%flux%RadSwReflSfc(soa_icol_)          ,& ! out,   total reflected solar radiation [W/m2]
              RadLwNetSfc            => energy_soa%flux%RadLwNetSfc(soa_icol_)           ,& ! out,   total net longwave rad [W/m2] (+ to atm)
              HeatSensibleSfc        => energy_soa%flux%HeatSensibleSfc(soa_icol_)       ,& ! out,   total sensible heat [W/m2] (+ to atm)
              HeatLatentGrd          => energy_soa%flux%HeatLatentGrd(soa_icol_)         ,& ! out,   total ground latent heat [W/m2] (+ to atm)
              HeatGroundTot          => energy_soa%flux%HeatGroundTot(soa_icol_)         ,& ! out,   total ground heat flux [W/m2] (+ to soil/snow)
              HeatPrecipAdvSfc       => energy_soa%flux%HeatPrecipAdvSfc(soa_icol_)      ,& ! out,   precipitation advected heat - total [W/m2]
              RadLwEmitSfc           => energy_soa%flux%RadLwEmitSfc(soa_icol_)          ,& ! out,   emitted outgoing IR [W/m2]
              RadLwNetBareGrd        => energy_soa%flux%RadLwNetBareGrd(soa_icol_)       ,& ! out,   net longwave rad [W/m2] bare ground (+ to atm)
              HeatSensibleBareGrd    => energy_soa%flux%HeatSensibleBareGrd(soa_icol_)   ,& ! out,   sensible heat flux [W/m2] bare ground (+ to atm)
              HeatLatentBareGrd      => energy_soa%flux%HeatLatentBareGrd(soa_icol_)     ,& ! out,   latent heat flux [W/m2] bare ground (+ to atm)
              HeatGroundBareGrd      => energy_soa%flux%HeatGroundBareGrd(soa_icol_)      & ! out,   bare ground heat flux [W/m2] (+ to soil/snow)
             )
! ----------------------------------------------------------------------

    ! glaicer snow cover fraction
    call SnowCoverGlacier(noahmp)

    ! ground and surface roughness length and reference height
    call GroundRoughnessPropertyGlacier(noahmp)

    ! Thermal properties of snow and glacier ice
    call GroundThermalPropertyGlacier(noahmp)

    ! Glacier surface shortwave abeldo
    call SurfaceAlbedoGlacier(noahmp)

    ! Glacier surface shortwave radiation
    call SurfaceRadiationGlacier(noahmp)

    ! longwave emissivity for glacier surface
    call SurfaceEmissivityGlacier(noahmp)

    ! glacier surface resistance for ground evaporation/sublimation
    call ResistanceGroundEvaporationGlacier(noahmp)

    ! set psychrometric variable/constant
    call PsychrometricVariableGlacier(noahmp)

    ! temperatures and energy fluxes of glacier ground
    TemperatureGrdBare = TemperatureGrd
    ExchCoeffMomBare   = ExchCoeffMomSfc
    ExchCoeffShBare    = ExchCoeffShSfc
    call SurfaceEnergyFluxGlacier(noahmp, column_status)
    if (NoahmpStatusFailed(column_status)) return

    ! assign glacier bare ground quantity to grid-level quantity
    ! Energy balance at glacier (bare) ground: 
    ! RadSwAbsGrd + HeatPrecipAdvBareGrd = RadLwNetBareGrd + HeatSensibleBareGrd + HeatLatentBareGrd + HeatGroundBareGrd
    WindStressEwSfc     = WindStressEwBare
    WindStressNsSfc     = WindStressNsBare
    RadLwNetSfc         = RadLwNetBareGrd
    HeatSensibleSfc     = HeatSensibleBareGrd
    HeatLatentGrd       = HeatLatentBareGrd
    HeatGroundTot       = HeatGroundBareGrd
    TemperatureGrd      = TemperatureGrdBare
    TemperatureAir2m    = TemperatureAir2mBare
    HeatPrecipAdvSfc    = HeatPrecipAdvBareGrd
    TemperatureSfc      = TemperatureGrd
    ExchCoeffMomSfc     = ExchCoeffMomBare
    ExchCoeffShSfc      = ExchCoeffShBare
    SpecHumiditySfcMean = SpecHumiditySfc
    SpecHumidity2m      = SpecHumidity2mBare
    RoughLenMomSfcToAtm = RoughLenMomGrd

    ! emitted longwave radiation and physical check
    RadLwEmitSfc = RadLwDownRefHeight + RadLwNetSfc
    if ( RadLwEmitSfc <= 0.0 ) then
       call NoahmpStatusSet(column_status, NOAHMP_ERR_NONPOSITIVE_EMITTED_LONGWAVE, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_ENERGY, noahmp%config%domain%GridIndexI, &
         noahmp%config%domain%GridIndexJ, RadLwEmitSfc, SnowDepth)
       return
    endif

    ! radiative temperature: subtract from the emitted IR the
    ! reflected portion of the incoming longwave radiation, so just
    ! considering the IR originating/emitted in the ground system.
    ! Old TemperatureRadSfc calculation not taking into account Emissivity:
    ! TemperatureRadSfc = (RadLwEmitSfc/ConstStefanBoltzmann)**0.25
    TemperatureRadSfc = ((RadLwEmitSfc - (1.0 - EmissivitySfc)*RadLwDownRefHeight) / &
                         (EmissivitySfc * ConstStefanBoltzmann)) ** 0.25

    ! compute snow and glacier ice temperature
    call GlacierTemperatureMain(noahmp)

    ! adjusting suface temperature based on snow condition
    if ( OptSnowSoilTempTime == 2 ) then
       if ( (SnowDepth > 0.05) .and. (TemperatureGrd > ConstFreezePoint) ) then
          TemperatureGrdBare = ConstFreezePoint
          TemperatureGrd     = TemperatureGrdBare
          TemperatureSfc     = TemperatureGrdBare
       endif
    endif

    ! Phase change and Energy released or consumed by snow & glacier ice
    call GlacierPhaseChange(noahmp)

    ! update total surface albedo
    if ( RadSwDownRefHeight > 0.0 ) then
       AlbedoSfc = RadSwReflSfc / RadSwDownRefHeight
    else
       AlbedoSfc = undefined_real
    endif

    end associate

  end subroutine EnergyMainGlacier

end module NoahmpGpuEnergyMainGlacierMod
