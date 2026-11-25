module NoahmpGpuSurfaceEnergyFluxBareGroundMod

! S4 GENERATED DEFAULT-DISPATCH CLONE: unsupported callees are physically absent.
! Source file: SurfaceEnergyFluxBareGroundMod.F90; regenerate with generate_s4_specialized.py.

!!! Compute surface energy fluxes and budget for bare ground
!!! Use newton-raphson iteration to solve for ground temperatures
!!! Surface energy balance (bare soil):
!!! Ground level: -RadSwAbsGrd - HeatPrecipAdvBareGrd + RadLwNetBareGrd + HeatSensibleBareGrd + HeatLatentBareGrd + HeatGroundBareGrd = 0

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusFailed
  use NoahmpGpuVaporPressureSaturationMod,    only : VaporPressureSaturation
  use NoahmpGpuResistanceBareGroundMostMod,   only : ResistanceBareGroundMOST
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SurfaceEnergyFluxBareGround(noahmp, status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: BARE_FLUX
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type)     , intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: status

! local variable
    integer                               :: IndIter              ! iteration index
    integer                               :: MoStabParaSgn        ! number of times MoStabParaBare changes sign
    integer, parameter                    :: NumIter = 5          ! number of iterations for surface temperature
    real(kind=kind_noahmp)                :: TemperatureGrdChg    ! change in ground temperature, last iteration [K]
    real(kind=kind_noahmp)                :: LwRadCoeff           ! coefficients for LW radiation as function of ts**4
    real(kind=kind_noahmp)                :: ShCoeff              ! coefficients for sensible heat as function of ts
    real(kind=kind_noahmp)                :: LhCoeff              ! coefficients for latent heat as function of ts
    real(kind=kind_noahmp)                :: GrdHeatCoeff         ! coefficients for ground heat as function of ts
    real(kind=kind_noahmp)                :: ExchCoeffShTmp       ! temporary sensible heat exchange coefficient [m/s]
    real(kind=kind_noahmp)                :: ExchCoeffMomTmp      ! temporary momentum heat exchange coefficient [m/s]
    real(kind=kind_noahmp)                :: MoistureFluxSfc      ! moisture flux
    real(kind=kind_noahmp)                :: VapPresSatWatTmp     ! saturated vapor pressure for water [Pa]
    real(kind=kind_noahmp)                :: VapPresSatIceTmp     ! saturated vapor pressure for ice [Pa]
    real(kind=kind_noahmp)                :: VapPresSatWatTmpD    ! saturated vapor pressure gradient with ground temp. [Pa/K] for water
    real(kind=kind_noahmp)                :: VapPresSatIceTmpD    ! saturated vapor pressure gradient with ground temp. [Pa/K] for ice
    real(kind=kind_noahmp)                :: FluxTotCoeff         ! temporary total coefficients for all energy flux
    real(kind=kind_noahmp)                :: EnergyResTmp         ! temporary energy residual
    real(kind=kind_noahmp)                :: HeatSensibleTmp      ! temporary sensible heat flux [W/m2]
    real(kind=kind_noahmp)                :: TempTmp              ! temporary temperature
    real(kind=kind_noahmp)                :: TempUnitConv         ! Kelvin to degree Celsius with limit -50 to +50
! local statement function
    integer :: soa_icol_
    TempUnitConv(TempTmp) = min(50.0, max(-50.0, (TempTmp-ConstFreezePoint)))

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                        &
              NumSnowLayerNeg         => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,    actual number of snow layers (negative)
              ThicknessSnowSoilLayer  => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,    thickness of snow/soil layers [m]
              FlagUrban               => config_soa%domain%FlagUrban(soa_icol_)              ,& ! in,    logical flag for urban grid
              OptSurfaceDrag          => config_soa%nmlist%OptSurfaceDrag(soa_icol_)         ,& ! in,    options for surface layer drag/exchange coefficient
              OptSnowSoilTempTime     => config_soa%nmlist%OptSnowSoilTempTime(soa_icol_)    ,& ! in,    options for snow/soil temperature time scheme (only layer 1)
              RadLwDownRefHeight      => forcing_soa%RadLwDownRefHeight(noahmp%config%domain%ColumnIndex)           ,& ! in,    downward longwave radiation [W/m2] at reference height
              WindEastwardRefHeight   => forcing_soa%WindEastwardRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,    wind speed [m/s] in eastward direction at reference height
              WindNorthwardRefHeight  => forcing_soa%WindNorthwardRefHeight(noahmp%config%domain%ColumnIndex)       ,& ! in,    wind speed [m/s] in northward direction at reference height
              TemperatureAirRefHeight => forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex)      ,& ! in,    air temperature [K] at reference height
              PressureAirRefHeight    => forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)         ,& ! in,    air pressure [Pa] at surface reference height
              ZilitinkevichCoeff      => energy_soa%param%ZilitinkevichCoeff(soa_icol_)      ,& ! in,    Zilitinkevich Coefficient for exchange coefficient calculation
              SnowDepth               => water_soa%state%SnowDepth(soa_icol_)                ,& ! in,    snow depth [m]
              SnowCoverFrac           => water_soa%state%SnowCoverFrac(soa_icol_)            ,& ! in,    snow cover fraction
              RadSwAbsGrd             => energy_soa%flux%RadSwAbsGrd(soa_icol_)              ,& ! in,    solar radiation absorbed by ground [W/m2]
              HeatPrecipAdvBareGrd    => energy_soa%flux%HeatPrecipAdvBareGrd(soa_icol_)     ,& ! in,    precipitation advected heat - bare ground net [W/m2]
              WindSpdRefHeight        => energy_soa%state%WindSpdRefHeight(soa_icol_)        ,& ! in,    wind speed [m/s] at reference height
              PressureVaporRefHeight  => energy_soa%state%PressureVaporRefHeight(soa_icol_)  ,& ! in,    vapor pressure air [Pa] at reference height
              SpecHumidityRefHeight   => forcing_soa%SpecHumidityRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,    specific humidity [kg/kg] at reference height
              DensityAirRefHeight     => energy_soa%state%DensityAirRefHeight(soa_icol_)     ,& ! in,    density air [kg/m3]
              RelHumidityGrd          => energy_soa%state%RelHumidityGrd(soa_icol_)          ,& ! in,    raltive humidity in surface soil/snow air space
              EmissivityGrd           => energy_soa%state%EmissivityGrd(soa_icol_)           ,& ! in,    ground emissivity
              TemperatureSoilSnow     => energy_soa%state%TemperatureSoilSnow     ,& ! in,    snow and soil layer temperature [K]
              ThermConductSoilSnow    => energy_soa%state%ThermConductSoilSnow    ,& ! in,    thermal conductivity [W/m/K] for all soil & snow
              ResistanceGrdEvap       => energy_soa%state%ResistanceGrdEvap(soa_icol_)       ,& ! in,    ground surface resistance [s/m] to evaporation
              RoughLenMomGrd          => energy_soa%state%RoughLenMomGrd(soa_icol_)          ,& ! in,    roughness length, momentum, ground [m]
              LatHeatVapGrd           => energy_soa%state%LatHeatVapGrd(soa_icol_)           ,& ! in,    latent heat of vaporization/subli [J/kg], ground
              PsychConstGrd           => energy_soa%state%PsychConstGrd(soa_icol_)           ,& ! in,    psychrometric constant [Pa/K], ground
              SpecHumiditySfc         => energy_soa%state%SpecHumiditySfc(soa_icol_)         ,& ! inout, specific humidity [kg/kg] at bare surface
              TemperatureGrdBare      => energy_soa%state%TemperatureGrdBare(soa_icol_)      ,& ! inout, bare ground temperature (K)
              ExchCoeffMomBare        => energy_soa%state%ExchCoeffMomBare(soa_icol_)        ,& ! inout, momentum exchange coeff [m/s)], above ZeroPlaneDisp, bare ground
              ExchCoeffShBare         => energy_soa%state%ExchCoeffShBare(soa_icol_)         ,& ! inout, heat exchange coeff [m/s], above ZeroPlaneDisp, bare ground
              WindStressEwBare        => energy_soa%state%WindStressEwBare(soa_icol_)        ,& ! out,   wind stress: east-west [N/m2] bare ground
              WindStressNsBare        => energy_soa%state%WindStressNsBare(soa_icol_)        ,& ! out,   wind stress: north-south [N/m2] bare ground
              TemperatureAir2mBare    => energy_soa%state%TemperatureAir2mBare(soa_icol_)    ,& ! out,   2 m height air temperature [K] bare ground
              SpecHumidity2mBare      => energy_soa%state%SpecHumidity2mBare(soa_icol_)      ,& ! out,   bare ground 2-m specific humidity [kg/kg]
              ExchCoeffSh2mBare       => energy_soa%state%ExchCoeffSh2mBare(soa_icol_)       ,& ! out,   bare ground 2-m sensible heat exchange coefficient [m/s]
              FrictionVelBare         => energy_soa%state%FrictionVelBare(soa_icol_)         ,& ! out,   friction velocity [m/s], vegetated
              RoughLenShBareGrd       => energy_soa%state%RoughLenShBareGrd(soa_icol_)       ,& ! out,   roughness length [m], sensible heat, bare ground
              ResistanceLhBareGrd     => energy_soa%state%ResistanceLhBareGrd(soa_icol_)     ,& ! out,   aerodynamic resistance for water vapor [s/m], bare ground
              ResistanceShBareGrd     => energy_soa%state%ResistanceShBareGrd(soa_icol_)     ,& ! out,   aerodynamic resistance for sensible heat [s/m], bare ground
              ResistanceMomBareGrd    => energy_soa%state%ResistanceMomBareGrd(soa_icol_)    ,& ! out,   aerodynamic resistance for momentum [s/m], bare ground
              VapPresSatGrdBare       => energy_soa%state%VapPresSatGrdBare(soa_icol_)       ,& ! out,   bare ground saturation vapor pressure [Pa]
              VapPresSatGrdBareTempD  => energy_soa%state%VapPresSatGrdBareTempD(soa_icol_)  ,& ! out,   bare ground d(VapPresSat)/dt [Pa/K]
              MoStabParaBare          => energy_soa%state%MoStabParaBare(soa_icol_)          ,& ! out,   Monin-Obukhov stability (z/L), above ZeroPlaneDisp, bare ground
              MoStabCorrShBare2m      => energy_soa%state%MoStabCorrShBare2m(soa_icol_)      ,& ! out,   M-O sen heat stability correction, 2m, bare ground
              RadLwNetBareGrd         => energy_soa%flux%RadLwNetBareGrd(soa_icol_)          ,& ! out,   net longwave rad [W/m2] bare ground (+ to atm)
              HeatSensibleBareGrd     => energy_soa%flux%HeatSensibleBareGrd(soa_icol_)      ,& ! out,   sensible heat flux [W/m2] bare ground (+ to atm)
              HeatLatentBareGrd       => energy_soa%flux%HeatLatentBareGrd(soa_icol_)        ,& ! out,   latent heat flux [W/m2] bare ground (+ to atm)
              HeatGroundBareGrd       => energy_soa%flux%HeatGroundBareGrd(soa_icol_)         & ! out,   bare ground heat flux [W/m2] (+ to soil/snow)
             )
! ----------------------------------------------------------------------

    ! initialization (including variables that do not depend on stability iteration)
    TemperatureGrdChg  = 0.0
    MoStabParaBare     = 0.0
    MoStabParaSgn      = 0
    MoStabCorrShBare2m = 0.0
    MoistureFluxSfc    = 0.0
    FrictionVelBare    = 0.1
    HeatSensibleTmp    = 0.0
    LwRadCoeff         = EmissivityGrd * ConstStefanBoltzmann
    GrdHeatCoeff       = 2.0*ThermConductSoilSnow(soa_icol_, NumSnowLayerNeg+1)/ThicknessSnowSoilLayer(soa_icol_, NumSnowLayerNeg+1)

    ! begin stability iteration for ground temperature and flux
    loop3: do IndIter = 1, NumIter

       ! ground roughness length
       if ( IndIter == 1 ) then
          RoughLenShBareGrd = RoughLenMomGrd
       else
          RoughLenShBareGrd = RoughLenMomGrd !* exp(-ZilitinkevichCoeff*0.4*258.2*sqrt(FrictionVelBare*RoughLenMomGrd))
       endif

       ! aerodyn resistances between reference heigths and d+z0v
       if ( OptSurfaceDrag == 1 ) then
          call ResistanceBareGroundMOST(noahmp, IndIter, HeatSensibleTmp, MoStabParaSgn, status)
          if (NoahmpStatusFailed(status)) return
       endif

       ! conductance variables for diagnostics         
       ExchCoeffMomTmp = 1.0 / ResistanceMomBareGrd
       ExchCoeffShTmp  = 1.0 / ResistanceShBareGrd

       ! ES and d(ES)/dt evaluated at ground temperatue
       TempTmp = TempUnitConv(TemperatureGrdBare)
       call VaporPressureSaturation(TempTmp, VapPresSatWatTmp, VapPresSatIceTmp, VapPresSatWatTmpD, VapPresSatIceTmpD)
       if ( TempTmp > 0.0 ) then
          VapPresSatGrdBare      = VapPresSatWatTmp
          VapPresSatGrdBareTempD = VapPresSatWatTmpD
       else
          VapPresSatGrdBare      = VapPresSatIceTmp
          VapPresSatGrdBareTempD = VapPresSatIceTmpD
       endif

       ! ground fluxes and temperature change
       ShCoeff             = DensityAirRefHeight * ConstHeatCapacAir / ResistanceShBareGrd
       LhCoeff             = DensityAirRefHeight * ConstHeatCapacAir / PsychConstGrd / (ResistanceGrdEvap+ResistanceLhBareGrd)
       RadLwNetBareGrd     = LwRadCoeff * TemperatureGrdBare**4 - EmissivityGrd * RadLwDownRefHeight
       HeatSensibleBareGrd = ShCoeff * (TemperatureGrdBare - TemperatureAirRefHeight)
       HeatLatentBareGrd   = LhCoeff * (VapPresSatGrdBare*RelHumidityGrd - PressureVaporRefHeight)
       HeatGroundBareGrd   = GrdHeatCoeff * (TemperatureGrdBare - TemperatureSoilSnow(soa_icol_, NumSnowLayerNeg+1))
       EnergyResTmp        = RadSwAbsGrd - RadLwNetBareGrd - HeatSensibleBareGrd - HeatLatentBareGrd - &
                             HeatGroundBareGrd + HeatPrecipAdvBareGrd
       FluxTotCoeff        = 4.0*LwRadCoeff*TemperatureGrdBare**3 + ShCoeff + LhCoeff*VapPresSatGrdBareTempD + GrdHeatCoeff
       TemperatureGrdChg   = EnergyResTmp / FluxTotCoeff
       RadLwNetBareGrd     = RadLwNetBareGrd + 4.0 * LwRadCoeff * TemperatureGrdBare**3 * TemperatureGrdChg
       HeatSensibleBareGrd = HeatSensibleBareGrd + ShCoeff * TemperatureGrdChg
       HeatLatentBareGrd   = HeatLatentBareGrd + LhCoeff * VapPresSatGrdBareTempD * TemperatureGrdChg
       HeatGroundBareGrd   = HeatGroundBareGrd + GrdHeatCoeff * TemperatureGrdChg
       TemperatureGrdBare  = TemperatureGrdBare + TemperatureGrdChg

       ! for computing M-O length
       HeatSensibleTmp = ShCoeff * (TemperatureGrdBare - TemperatureAirRefHeight)

       ! update specific humidity
       TempTmp = TempUnitConv(TemperatureGrdBare)
       call VaporPressureSaturation(TempTmp, VapPresSatWatTmp, VapPresSatIceTmp, VapPresSatWatTmpD, VapPresSatIceTmpD)
       if ( TempTmp > 0.0 ) then
          VapPresSatGrdBare = VapPresSatWatTmp
       else
          VapPresSatGrdBare = VapPresSatIceTmp
       endif
       SpecHumiditySfc      = 0.622 * (VapPresSatGrdBare*RelHumidityGrd) / &
                              (PressureAirRefHeight - 0.378 * (VapPresSatGrdBare*RelHumidityGrd))
       MoistureFluxSfc      = (SpecHumiditySfc - SpecHumidityRefHeight) * LhCoeff * PsychConstGrd / ConstHeatCapacAir

    enddo loop3 ! end stability iteration

    ! if snow on ground and TemperatureGrdBare > freezing point: reset TemperatureGrdBare = freezing point. reevaluate ground fluxes.
    if ( (OptSnowSoilTempTime == 1) .or. (OptSnowSoilTempTime == 3) ) then
       if ( (SnowDepth > 0.05) .and. (TemperatureGrdBare > ConstFreezePoint) ) then
          if ( OptSnowSoilTempTime == 1 ) &
             TemperatureGrdBare = ConstFreezePoint
          if ( OptSnowSoilTempTime == 3 ) &
             TemperatureGrdBare = (1.0-SnowCoverFrac) * TemperatureGrdBare + SnowCoverFrac * ConstFreezePoint  ! MB: allow TemperatureGrd>0C during melt v3.7

          RadLwNetBareGrd     = LwRadCoeff * TemperatureGrdBare**4 - EmissivityGrd * RadLwDownRefHeight
          HeatSensibleBareGrd = ShCoeff * (TemperatureGrdBare - TemperatureAirRefHeight)
          HeatLatentBareGrd   = LhCoeff * (VapPresSatGrdBare*RelHumidityGrd - PressureVaporRefHeight)
          HeatGroundBareGrd   = RadSwAbsGrd + HeatPrecipAdvBareGrd - &
                                (RadLwNetBareGrd + HeatSensibleBareGrd + HeatLatentBareGrd)
       endif
    endif

    ! wind stresses
    WindStressEwBare = -DensityAirRefHeight * ExchCoeffMomBare * WindSpdRefHeight * WindEastwardRefHeight
    WindStressNsBare = -DensityAirRefHeight * ExchCoeffMomBare * WindSpdRefHeight * WindNorthwardRefHeight

    ! 2m air temperature
    if ( (OptSurfaceDrag == 1) .or. (OptSurfaceDrag == 2) ) then
      !ExchCoeffSh2mBare = FrictionVelBare * ConstVonKarman / log((2.0+RoughLenShBareGrd)/RoughLenShBareGrd)
       ExchCoeffSh2mBare = FrictionVelBare * ConstVonKarman / &
                           (log((2.0+RoughLenShBareGrd)/RoughLenShBareGrd) - MoStabCorrShBare2m)
       if ( ExchCoeffSh2mBare < 1.0e-5 ) then
          TemperatureAir2mBare = TemperatureGrdBare
          SpecHumidity2mBare   = SpecHumiditySfc
       else
          TemperatureAir2mBare = TemperatureGrdBare - HeatSensibleBareGrd / &
                                 (DensityAirRefHeight*ConstHeatCapacAir) * 1.0 / ExchCoeffSh2mBare
          SpecHumidity2mBare   = SpecHumiditySfc - HeatLatentBareGrd /  &
                                 (LatHeatVapGrd*DensityAirRefHeight) * (1.0/ExchCoeffSh2mBare + ResistanceGrdEvap)
       endif
       if ( FlagUrban .eqv. .true. ) SpecHumidity2mBare = SpecHumiditySfc
    endif

    ! update ExchCoeffShBare 
    ExchCoeffShBare = ExchCoeffShTmp

    end associate

  end subroutine SurfaceEnergyFluxBareGround

end module NoahmpGpuSurfaceEnergyFluxBareGroundMod
