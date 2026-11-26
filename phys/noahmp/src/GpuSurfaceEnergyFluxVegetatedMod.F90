module NoahmpGpuSurfaceEnergyFluxVegetatedMod

! S4 GENERATED DEFAULT-DISPATCH CLONE: unsupported callees are physically absent.
! Source file: SurfaceEnergyFluxVegetatedMod.F90; regenerate with generate_s4_specialized.py.

!!! Compute surface energy fluxes and budget for vegetated surface
!!! Use newton-raphson iteration to solve for vegetation and ground temperatures
!!! Surface energy balance:
!!! Canopy level: -RadSwAbsVeg - HeatPrecipAdvCanopy + RadLwNetCanopy + HeatSensibleCanopy + HeatLatentCanEvap + HeatLatentCanTransp + HeatCanStorageChg = 0
!!! Ground level: -RadSwAbsGrd - HeatPrecipAdvVegGrd + RadLwNetVegGrd + HeatSensibleVegGrd + HeatLatentVegGrd + HeatGroundVegGrd = 0

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusSet, NoahmpStatusFailed, &
    NOAHMP_STATUS_FATAL, NOAHMP_STAGE_ENERGY, NOAHMP_ERR_CANOPY_DISPLACEMENT
  use NoahmpGpuVaporPressureSaturationMod,          only : VaporPressureSaturation
  use NoahmpGpuResistanceAboveCanopyMostMod,        only : ResistanceAboveCanopyMOST
  use NoahmpGpuResistanceLeafToGroundMod,           only : ResistanceLeafToGround
  use NoahmpGpuResistanceCanopyStomataBallBerryMod, only : ResistanceCanopyStomataBallBerry
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SurfaceEnergyFluxVegetated(noahmp, status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: VEGE_FLUX
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type)     , intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: status

! local variable
    integer                               :: IndIter                 ! iteration index
    integer                               :: LastIter                ! Last iteration
    integer                               :: MoStabParaSgn           ! number of times MoStabParaAbvCan changes sign
    integer                               :: IndexShade              ! index for sunlit/shaded (0=sunlit;1=shaded)
    integer, parameter                    :: NumIterC = 20           ! number of iterations for surface temperature (5~20)
    integer, parameter                    :: NumIterG = 5            ! number of iterations for ground temperature (3~5)
    real(kind=kind_noahmp)                :: ExchCoeffShAbvCanTmp    ! sensible heat conductance, canopy air to reference height air [m/s]
    real(kind=kind_noahmp)                :: TemperatureCanChg       ! change in tv, last iteration [K]
    real(kind=kind_noahmp)                :: TemperatureGrdChg       ! change in tg, last iteration [K]
    real(kind=kind_noahmp)                :: LwCoeffAir              ! coefficients for longwave emission as function of ts**4
    real(kind=kind_noahmp)                :: LwCoeffCan              ! coefficients for longwave emission as function of ts**4
    real(kind=kind_noahmp)                :: ShCoeff                 ! coefficients for sensible heat as function of ts
    real(kind=kind_noahmp)                :: LhCoeff                 ! coefficients for latent heat as function of ts
    real(kind=kind_noahmp)                :: GrdHeatCoeff            ! coefficients for ground heat as function of ts
    real(kind=kind_noahmp)                :: TranspHeatCoeff         ! coefficients for transpiration heat as function of ts
    real(kind=kind_noahmp)                :: TempShGhTmp             ! partial temperature by sensible and ground heat
    real(kind=kind_noahmp)                :: ExchCoeffShFrac         ! exchange coefficient fraction for sensible heat 
    real(kind=kind_noahmp)                :: VapPresLhTot            ! vapor pressure related to total latent heat
    real(kind=kind_noahmp)                :: ExchCoeffEtFrac         ! exchange coefficient fraction for evapotranspiration heat
    real(kind=kind_noahmp)                :: VapPresSatWatTmp        ! saturated vapor pressure for water
    real(kind=kind_noahmp)                :: VapPresSatIceTmp        ! saturated vapor pressure for ice
    real(kind=kind_noahmp)                :: VapPresSatWatTmpD       ! saturated vapor pressure gradient with ground temp. [Pa/K] for water
    real(kind=kind_noahmp)                :: VapPresSatIceTmpD       ! saturated vapor pressure gradient with ground temp. [Pa/K] for ice
    real(kind=kind_noahmp)                :: FluxTotCoeff            ! temporary total coefficients for all energy flux
    real(kind=kind_noahmp)                :: EnergyResTmp            ! temporary energy residual
    real(kind=kind_noahmp)                :: ExchCoeffShLeafTmp      ! sensible heat conductance, leaf surface to canopy air [m/s]
    real(kind=kind_noahmp)                :: ExchCoeffTot            ! sum of conductances [m/s]
    real(kind=kind_noahmp)                :: ShCanTmp                ! temporary sensible heat flux [W/m2]
    real(kind=kind_noahmp)                :: ShGrdTmp                ! temporary sensible heat flux [W/m2]
    real(kind=kind_noahmp)                :: MoistureFluxSfc         ! moisture flux
    real(kind=kind_noahmp)                :: VegAreaIndTmp           ! total leaf area index + stem area index,effective
    real(kind=kind_noahmp)                :: LeafAreaIndSunEff       ! sunlit leaf area index, one-sided [m2/m2],effective
    real(kind=kind_noahmp)                :: LeafAreaIndShdEff       ! shaded leaf area index, one-sided [m2/m2],effective
    real(kind=kind_noahmp)                :: TempTmp                 ! temporary temperature
    real(kind=kind_noahmp)                :: TempUnitConv            ! Kelvin to degree Celsius with limit -50 to +50
    real(kind=kind_noahmp)                :: HeatCapacCan            ! canopy heat capacity [J/m2/K]
    real(kind=kind_noahmp)                :: HeatLatentPotCanEvap    ! potential evaporation from wet foliage per unit wetted area [W/m2] (+ to atm)
! local statement function
    integer :: soa_icol_
    TempUnitConv(TempTmp) = min(50.0, max(-50.0, (TempTmp - ConstFreezePoint)))

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                        &
              MainTimeStep            => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    main noahmp timestep [s]
              GridIndexI              => noahmp%config%domain%GridIndexI             ,& ! in,    grid index in x-direction
              GridIndexJ              => noahmp%config%domain%GridIndexJ             ,& ! in,    grid index in y-direction
              NumSnowLayerNeg         => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,    actual number of snow layers (negative)
              ThicknessSnowSoilLayer  => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,    thickness of snow/soil layers [m]
              OptSurfaceDrag          => config_soa%nmlist%OptSurfaceDrag(soa_icol_)         ,& ! in,    options for surface layer drag/exchange coefficient
              OptStomataResistance    => config_soa%nmlist%OptStomataResistance(soa_icol_)   ,& ! in,    options for canopy stomatal resistance
              OptSnowSoilTempTime     => config_soa%nmlist%OptSnowSoilTempTime(soa_icol_)    ,& ! in,    options for snow/soil temperature time scheme (only layer 1)
              WindEastwardRefHeight   => forcing_soa%WindEastwardRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,    wind speed [m/s] in eastward direction at reference height
              WindNorthwardRefHeight  => forcing_soa%WindNorthwardRefHeight(noahmp%config%domain%ColumnIndex)       ,& ! in,    wind speed [m/s] in northward direction at reference height
              RadLwDownRefHeight      => forcing_soa%RadLwDownRefHeight(noahmp%config%domain%ColumnIndex)           ,& ! in,    downward longwave radiation [W/m2] at reference height
              TemperatureAirRefHeight => forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex)      ,& ! in,    air temperature [K] at reference height
              PressureAirRefHeight    => forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)         ,& ! in,    air pressure [Pa] at reference height
              PressureAirSurface      => forcing_soa%PressureAirSurface(noahmp%config%domain%ColumnIndex)           ,& ! in,    air pressure [Pa] at surface-atmos interface
              SnowDepth               => water_soa%state%SnowDepth(soa_icol_)                ,& ! in,    snow depth [m]
              SnowCoverFrac           => water_soa%state%SnowCoverFrac(soa_icol_)            ,& ! in,    snow cover fraction
              CanopyWetFrac           => water_soa%state%CanopyWetFrac(soa_icol_)            ,& ! in,    wetted or snowed fraction of the canopy
              CanopyLiqWater          => water_soa%state%CanopyLiqWater(soa_icol_)           ,& ! in,    canopy intercepted liquid water [mm]
              CanopyIce               => water_soa%state%CanopyIce(soa_icol_)                ,& ! in,    canopy intercepted ice [mm]
              HeightCanopyTop         => energy_soa%param%HeightCanopyTop(soa_icol_)         ,& ! in,    top of canopy [m]
              ZilitinkevichCoeff      => energy_soa%param%ZilitinkevichCoeff(soa_icol_)      ,& ! in,    Zilitinkevich Coefficient for exchange coefficient calculation
              HeatCapacCanFac         => energy_soa%param%HeatCapacCanFac(soa_icol_)         ,& ! in,    canopy biomass heat capacity parameter [m]
              RadSwAbsVeg             => energy_soa%flux%RadSwAbsVeg(soa_icol_)              ,& ! in,    solar radiation absorbed by vegetation [W/m2]
              RadSwAbsGrd             => energy_soa%flux%RadSwAbsGrd(soa_icol_)              ,& ! in,    solar radiation absorbed by ground [W/m2]
              HeatPrecipAdvCanopy     => energy_soa%flux%HeatPrecipAdvCanopy(soa_icol_)      ,& ! in,    precipitation advected heat - vegetation net [W/m2]
              HeatPrecipAdvVegGrd     => energy_soa%flux%HeatPrecipAdvVegGrd(soa_icol_)      ,& ! in,    precipitation advected heat - under canopy net [W/m2]
              RefHeightAboveGrd       => energy_soa%state%RefHeightAboveGrd(soa_icol_)       ,& ! in,    surface reference height [m]
              VegFrac                 => energy_soa%state%VegFrac(soa_icol_)                 ,& ! in,    greeness vegetation fraction
              WindSpdRefHeight        => energy_soa%state%WindSpdRefHeight(soa_icol_)        ,& ! in,    wind speed [m/s] at reference height
              PressureVaporRefHeight  => energy_soa%state%PressureVaporRefHeight(soa_icol_)  ,& ! in,    vapor pressure air [Pa] at reference height
              SpecHumidityRefHeight   => forcing_soa%SpecHumidityRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,    specific humidity [kg/kg] at reference height
              DensityAirRefHeight     => energy_soa%state%DensityAirRefHeight(soa_icol_)     ,& ! in,    density air [kg/m3]
              VegAreaIndEff           => energy_soa%state%VegAreaIndEff(soa_icol_)           ,& ! in,    one-sided leaf+stem area index [m2/m2]
              LeafAreaIndSunlit       => energy_soa%state%LeafAreaIndSunlit(soa_icol_)       ,& ! in,    sunlit leaf area index, one-sided [m2/m2]
              LeafAreaIndShade        => energy_soa%state%LeafAreaIndShade(soa_icol_)        ,& ! in,    shaded leaf area index, one-sided [m2/m2]
              ZeroPlaneDispSfc        => energy_soa%state%ZeroPlaneDispSfc(soa_icol_)        ,& ! in,    zero plane displacement [m]
              RoughLenMomSfc          => energy_soa%state%RoughLenMomSfc(soa_icol_)          ,& ! in,    roughness length [m], momentum, surface
              RoughLenMomGrd          => energy_soa%state%RoughLenMomGrd(soa_icol_)          ,& ! in,    roughness length [m], momentum, ground
              EmissivityVeg           => energy_soa%state%EmissivityVeg(soa_icol_)           ,& ! in,    vegetation emissivity
              EmissivityGrd           => energy_soa%state%EmissivityGrd(soa_icol_)           ,& ! in,    ground emissivity
              TemperatureSoilSnow     => energy_soa%state%TemperatureSoilSnow     ,& ! in,    snow and soil layer temperature [K]
              ThermConductSoilSnow    => energy_soa%state%ThermConductSoilSnow    ,& ! in,    thermal conductivity [W/m/K] for all soil & snow
              ResistanceGrdEvap       => energy_soa%state%ResistanceGrdEvap(soa_icol_)       ,& ! in,    ground surface resistance [s/m] to evaporation
              PsychConstCanopy        => energy_soa%state%PsychConstCanopy(soa_icol_)        ,& ! in,    psychrometric constant [Pa/K], canopy
              LatHeatVapCanopy        => energy_soa%state%LatHeatVapCanopy(soa_icol_)        ,& ! in,    latent heat of vaporization/subli [J/kg], canopy
              PsychConstGrd           => energy_soa%state%PsychConstGrd(soa_icol_)           ,& ! in,    psychrometric constant [Pa/K], ground
              RelHumidityGrd          => energy_soa%state%RelHumidityGrd(soa_icol_)          ,& ! in,    raltive humidity in surface soil/snow air space
              SpecHumiditySfc         => energy_soa%state%SpecHumiditySfc(soa_icol_)         ,& ! inout, specific humidity at vegetated surface
              PressureVaporCanAir     => energy_soa%state%PressureVaporCanAir(soa_icol_)     ,& ! inout, canopy air vapor pressure [Pa]
              TemperatureCanopyAir    => energy_soa%state%TemperatureCanopyAir(soa_icol_)    ,& ! inout, canopy air temperature [K]
              TemperatureCanopy       => energy_soa%state%TemperatureCanopy(soa_icol_)       ,& ! inout, vegetation temperature [K]
              TemperatureGrdVeg       => energy_soa%state%TemperatureGrdVeg(soa_icol_)       ,& ! inout, vegetated ground (below-canopy) temperature [K]
              ExchCoeffMomAbvCan      => energy_soa%state%ExchCoeffMomAbvCan(soa_icol_)      ,& ! inout, momentum exchange coeff [m/s], above ZeroPlaneDisp, vegetated
              ExchCoeffShAbvCan       => energy_soa%state%ExchCoeffShAbvCan(soa_icol_)       ,& ! inout, heat exchange coeff [m/s], above ZeroPlaneDisp, vegetated
              WindStressEwVeg         => energy_soa%state%WindStressEwVeg(soa_icol_)         ,& ! out,   wind stress: east-west [N/m2] above canopy
              WindStressNsVeg         => energy_soa%state%WindStressNsVeg(soa_icol_)         ,& ! out,   wind stress: north-south [N/m2] above canopy
              TemperatureAir2mVeg     => energy_soa%state%TemperatureAir2mVeg(soa_icol_)     ,& ! out,   2 m height air temperature [K], vegetated
              ExchCoeffShLeaf         => energy_soa%state%ExchCoeffShLeaf(soa_icol_)         ,& ! out,   sensible heat exchange coeff [m/s],leaf surface to canopy air
              ExchCoeffShUndCan       => energy_soa%state%ExchCoeffShUndCan(soa_icol_)       ,& ! out,   under canopy sensible heat exchange coefficient [m/s]
              ExchCoeffSh2mVeg        => energy_soa%state%ExchCoeffSh2mVeg(soa_icol_)        ,& ! out,   2m sensible heat exchange coefficient [m/s]
              SpecHumidity2mVeg       => energy_soa%state%SpecHumidity2mVeg(soa_icol_)       ,& ! out,   specific humidity [kg/kg] at 2m vegetated
              ResistanceStomataSunlit => energy_soa%state%ResistanceStomataSunlit(soa_icol_) ,& ! out,   sunlit leaf stomatal resistance [s/m]
              ResistanceStomataShade  => energy_soa%state%ResistanceStomataShade(soa_icol_)  ,& ! out,   shaded leaf stomatal resistance [s/m]
              FrictionVelVeg          => energy_soa%state%FrictionVelVeg(soa_icol_)          ,& ! out,   friction velocity [m/s], vegetated
              RoughLenShCanopy        => energy_soa%state%RoughLenShCanopy(soa_icol_)        ,& ! out,   roughness length [m], sensible heat, vegetated
              RoughLenShVegGrd        => energy_soa%state%RoughLenShVegGrd(soa_icol_)        ,& ! out,   roughness length [m], sensible heat ground, below canopy
              ResistanceLeafBoundary  => energy_soa%state%ResistanceLeafBoundary(soa_icol_)  ,& ! out,   bulk leaf boundary layer resistance [s/m]
              ResistanceShAbvCan      => energy_soa%state%ResistanceShAbvCan(soa_icol_)      ,& ! out,   aerodynamic resistance for sensible heat [s/m], above canopy
              ResistanceLhAbvCan      => energy_soa%state%ResistanceLhAbvCan(soa_icol_)      ,& ! out,   aerodynamic resistance for water vapor [s/m], above canopy
              ResistanceShUndCan      => energy_soa%state%ResistanceShUndCan(soa_icol_)      ,& ! out,   ground aerodynamic resistance for sensible heat [s/m]
              ResistanceLhUndCan      => energy_soa%state%ResistanceLhUndCan(soa_icol_)      ,& ! out,   ground aerodynamic resistance for water vapor [s/m]
              ExchCoeffLhAbvCan       => energy_soa%state%ExchCoeffLhAbvCan(soa_icol_)       ,& ! out,   latent heat conductance, canopy air to reference height [m/s]
              ExchCoeffLhTransp       => energy_soa%state%ExchCoeffLhTransp(soa_icol_)       ,& ! out,   transpiration conductance, leaf to canopy air [m/s]
              ExchCoeffLhEvap         => energy_soa%state%ExchCoeffLhEvap(soa_icol_)         ,& ! out,   evaporation conductance, leaf to canopy air [m/s]
              ExchCoeffLhUndCan       => energy_soa%state%ExchCoeffLhUndCan(soa_icol_)       ,& ! out,   latent heat conductance, ground to canopy air [m/s]
              VapPresSatCanopy        => energy_soa%state%VapPresSatCanopy(soa_icol_)        ,& ! out,   saturation vapor pressure at TemperatureCanopy [Pa]
              VapPresSatGrdVeg        => energy_soa%state%VapPresSatGrdVeg(soa_icol_)        ,& ! out,   saturation vapor pressure at TemperatureGrd [Pa]
              VapPresSatCanTempD      => energy_soa%state%VapPresSatCanTempD(soa_icol_)      ,& ! out,   d(VapPresSatCanopy)/dt at TemperatureCanopy [Pa/K]
              VapPresSatGrdVegTempD   => energy_soa%state%VapPresSatGrdVegTempD(soa_icol_)   ,& ! out,   d(VapPresSatGrdVeg)/dt at TemperatureGrd [Pa/K]
              CanopyHeight            => energy_soa%state%CanopyHeight(soa_icol_)            ,& ! out,   canopy height [m]
              WindSpdCanopyTop        => energy_soa%state%WindSpdCanopyTop(soa_icol_)        ,& ! out,   wind speed at top of canopy [m/s]
              MoStabParaAbvCan        => energy_soa%state%MoStabParaAbvCan(soa_icol_)        ,& ! out,   Monin-Obukhov stability (z/L), above ZeroPlaneDispSfc, vegetated
              MoStabCorrShVeg2m       => energy_soa%state%MoStabCorrShVeg2m(soa_icol_)       ,& ! out,   M-O sen heat stability correction, 2m, vegetated
              RadLwNetCanopy          => energy_soa%flux%RadLwNetCanopy(soa_icol_)           ,& ! out,   canopy net longwave radiation [W/m2] (+ to atm)
              HeatSensibleCanopy      => energy_soa%flux%HeatSensibleCanopy(soa_icol_)       ,& ! out,   canopy sensible heat flux [W/m2] (+ to atm)
              HeatLatentCanEvap       => energy_soa%flux%HeatLatentCanEvap(soa_icol_)        ,& ! out,   canopy evaporation heat flux [W/m2] (+ to atm)
              RadLwNetVegGrd          => energy_soa%flux%RadLwNetVegGrd(soa_icol_)           ,& ! out,   ground net longwave radiation [W/m2] (+ to atm)
              HeatSensibleVegGrd      => energy_soa%flux%HeatSensibleVegGrd(soa_icol_)       ,& ! out,   vegetated ground sensible heat flux [W/m2] (+ to atm)
              HeatLatentVegGrd        => energy_soa%flux%HeatLatentVegGrd(soa_icol_)         ,& ! out,   ground evaporation heat flux [W/m2] (+ to atm)
              HeatLatentCanTransp     => energy_soa%flux%HeatLatentCanTransp(soa_icol_)      ,& ! out,   canopy transpiration heat flux [W/m2] (+ to atm)
              HeatCanStorageChg       => energy_soa%flux%HeatCanStorageChg(soa_icol_)        ,& ! out,   canopy heat storage change [W/m2]
              HeatGroundVegGrd        => energy_soa%flux%HeatGroundVegGrd(soa_icol_)          & ! out,   vegetated ground heat [W/m2] (+ to soil/snow)
             )
! ----------------------------------------------------------------------

    ! initialization (including variables that do not depend on stability iteration)
    LastIter          = 0
    FrictionVelVeg    = 0.1
    TemperatureCanChg = 0.0
    TemperatureGrdChg = 0.0
    MoStabParaAbvCan  = 0.0
    MoStabParaSgn     = 0
    MoStabCorrShVeg2m = 0.0
    ShGrdTmp          = 0.0
    ShCanTmp          = 0.0
    MoistureFluxSfc   = 0.0
    ! limit LeafAreaIndex
    VegAreaIndTmp     = min(6.0, VegAreaIndEff)
    LeafAreaIndSunEff = min(6.0, LeafAreaIndSunlit)
    LeafAreaIndShdEff = min(6.0, LeafAreaIndShade)

    ! saturation vapor pressure at ground temperature
    TempTmp = TempUnitConv(TemperatureGrdVeg)
    call VaporPressureSaturation(TempTmp, VapPresSatWatTmp, VapPresSatIceTmp, VapPresSatWatTmpD, VapPresSatIceTmpD)
    if ( TempTmp > 0.0 ) then
       VapPresSatGrdVeg = VapPresSatWatTmp
    else
       VapPresSatGrdVeg = VapPresSatIceTmp
    endif

    ! canopy height
    CanopyHeight = HeightCanopyTop
    ! wind speed at canopy height
   !WindSpdCanopyTop = WindSpdRefHeight * log(CanopyHeight/RoughLenMomSfc) / log(RefHeightAboveGrd/RoughLenMomSfc)
    WindSpdCanopyTop = WindSpdRefHeight * log((CanopyHeight - ZeroPlaneDispSfc + RoughLenMomSfc)/RoughLenMomSfc) / &
                       log(RefHeightAboveGrd/RoughLenMomSfc)                                           ! MB: add ZeroPlaneDispSfc v3.7
    if ( (CanopyHeight-ZeroPlaneDispSfc) <= 0.0 ) then
       call NoahmpStatusSet(status, NOAHMP_ERR_CANOPY_DISPLACEMENT, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_ENERGY, GridIndexI, GridIndexJ, &
         CanopyHeight, ZeroPlaneDispSfc)
       return
    endif

    ! prepare for longwave rad.
    LwCoeffAir = -EmissivityVeg * (1.0 + (1.0-EmissivityVeg)*(1.0-EmissivityGrd)) * RadLwDownRefHeight - &
                  EmissivityVeg * EmissivityGrd * ConstStefanBoltzmann * TemperatureGrdVeg**4
    LwCoeffCan = (2.0 - EmissivityVeg * (1.0-EmissivityGrd)) * EmissivityVeg * ConstStefanBoltzmann

    ! begin stability iteration for canopy temperature and flux
    loop1: do IndIter = 1, NumIterC

       ! ground and surface roughness length
       if ( IndIter == 1 ) then
          RoughLenShCanopy = RoughLenMomSfc
          RoughLenShVegGrd = RoughLenMomGrd
       else
          RoughLenShCanopy = RoughLenMomSfc  !* exp(-ZilitinkevichCoeff*0.4*258.2*sqrt(FrictionVelVeg*RoughLenMomSfc))
          RoughLenShVegGrd = RoughLenMomGrd  !* exp(-ZilitinkevichCoeff*0.4*258.2*sqrt(FrictionVelVeg*RoughLenMomGrd))
       endif

       ! aerodyn resistances between RefHeightAboveGrd and d+z0v
       if ( OptSurfaceDrag == 1 ) then
          call ResistanceAboveCanopyMOST(noahmp, IndIter, ShCanTmp, MoStabParaSgn, status)
          if (NoahmpStatusFailed(status)) return
       endif

       ! aerodyn resistance between z0g and d+z0v, and leaf boundary layer resistance
       call ResistanceLeafToGround(noahmp, IndIter, VegAreaIndTmp, ShGrdTmp)

       ! ES and d(ES)/dt evaluated at TemperatureCanopy
       TempTmp = TempUnitConv(TemperatureCanopy)
       call VaporPressureSaturation(TempTmp, VapPresSatWatTmp, VapPresSatIceTmp, VapPresSatWatTmpD, VapPresSatIceTmpD)
       if ( TempTmp > 0.0 ) then
          VapPresSatCanopy   = VapPresSatWatTmp
          VapPresSatCanTempD = VapPresSatWatTmpD
       else
          VapPresSatCanopy   = VapPresSatIceTmp
          VapPresSatCanTempD = VapPresSatIceTmpD
       endif

       ! stomatal resistance
       if ( IndIter == 1 ) then
          if ( OptStomataResistance == 1 ) then  ! Ball-Berry
             IndexShade = 0 ! sunlit case
             call ResistanceCanopyStomataBallBerry(noahmp, IndexShade)
             IndexShade = 1 ! shaded case
             call ResistanceCanopyStomataBallBerry(noahmp, IndexShade)
          endif
          if ( OptStomataResistance == 2 ) then  ! Jarvis
             IndexShade = 0 ! sunlit case
             IndexShade = 1 ! shaded case
          endif
       endif

       ! sensible heat conductance and coeff above veg.
       ExchCoeffShAbvCanTmp = 1.0 / ResistanceShAbvCan
       ExchCoeffShLeafTmp   = 2.0 * VegAreaIndTmp / ResistanceLeafBoundary
       GrdHeatCoeff         = 1.0 / ResistanceShUndCan
       ExchCoeffTot         = ExchCoeffShAbvCanTmp + ExchCoeffShLeafTmp + GrdHeatCoeff
       TempShGhTmp          = (TemperatureAirRefHeight*ExchCoeffShAbvCanTmp + TemperatureGrdVeg*GrdHeatCoeff) / ExchCoeffTot
       ExchCoeffShFrac      = ExchCoeffShLeafTmp / ExchCoeffTot
       ShCoeff              = (1.0 - ExchCoeffShFrac) * DensityAirRefHeight * ConstHeatCapacAir * ExchCoeffShLeafTmp

       ! latent heat conductance and coeff above veg.
       ExchCoeffLhAbvCan = 1.0 / ResistanceLhAbvCan

       HeatLatentPotCanEvap = VegFrac * DensityAirRefHeight * ConstHeatCapacAir * VegAreaIndTmp / ResistanceLeafBoundary * &
                              (VapPresSatCanopy - PressureVaporCanAir) / PsychConstCanopy
        
       if( HeatLatentPotCanEvap > 0.0 .and. CanopyWetFrac > 0.0 ) then
          if ( TemperatureCanopy > ConstFreezePoint ) then
             ExchCoeffLhEvap = min( CanopyWetFrac, CanopyLiqWater*LatHeatVapCanopy/MainTimeStep/HeatLatentPotCanEvap ) * & 
                               VegAreaIndTmp / ResistanceLeafBoundary
          else 
             ExchCoeffLhEvap = min( CanopyWetFrac, CanopyIce*LatHeatVapCanopy/MainTimeStep/HeatLatentPotCanEvap ) * &
                               VegAreaIndTmp / ResistanceLeafBoundary
          endif
       else
          ExchCoeffLhEvap   = CanopyWetFrac * VegAreaIndTmp / ResistanceLeafBoundary
       endif

       ExchCoeffLhTransp = (1.0 - CanopyWetFrac) * (LeafAreaIndSunEff/(ResistanceLeafBoundary+ResistanceStomataSunlit) + &
                                                    LeafAreaIndShdEff/(ResistanceLeafBoundary+ResistanceStomataShade))
       ExchCoeffLhUndCan = 1.0 / (ResistanceLhUndCan + ResistanceGrdEvap)
       ExchCoeffTot      = ExchCoeffLhAbvCan + ExchCoeffLhEvap + ExchCoeffLhTransp + ExchCoeffLhUndCan
       VapPresLhTot      = (PressureVaporRefHeight*ExchCoeffLhAbvCan + VapPresSatGrdVeg*ExchCoeffLhUndCan ) / ExchCoeffTot
       ExchCoeffEtFrac   = (ExchCoeffLhEvap + ExchCoeffLhTransp) / ExchCoeffTot
       LhCoeff           = (1.0 - ExchCoeffEtFrac) * ExchCoeffLhEvap * DensityAirRefHeight * &
                           ConstHeatCapacAir / PsychConstCanopy                                        ! Barlage: change to vegetation v3.6
       TranspHeatCoeff   = (1.0 - ExchCoeffEtFrac) * ExchCoeffLhTransp * DensityAirRefHeight * &
                           ConstHeatCapacAir / PsychConstCanopy

       ! evaluate surface fluxes with current temperature and solve for temperature change
       TemperatureCanopyAir = TempShGhTmp + ExchCoeffShFrac * TemperatureCanopy                        ! canopy air T.
       PressureVaporCanAir  = VapPresLhTot + ExchCoeffEtFrac * VapPresSatCanopy                        ! canopy air e
       RadLwNetCanopy       = VegFrac * (LwCoeffAir + LwCoeffCan * TemperatureCanopy**4)
       HeatSensibleCanopy   = VegFrac * DensityAirRefHeight * ConstHeatCapacAir * &
                              ExchCoeffShLeafTmp * (TemperatureCanopy - TemperatureCanopyAir)
       HeatLatentCanEvap    = VegFrac * DensityAirRefHeight * ConstHeatCapacAir * ExchCoeffLhEvap * &
                              (VapPresSatCanopy - PressureVaporCanAir) / PsychConstCanopy              ! Barlage: change to v in v3.6
       HeatLatentCanTransp  = VegFrac * DensityAirRefHeight * ConstHeatCapacAir * ExchCoeffLhTransp * &
                              (VapPresSatCanopy - PressureVaporCanAir) / PsychConstCanopy
       if ( TemperatureCanopy > ConstFreezePoint ) then
          HeatLatentCanEvap = min(CanopyLiqWater*LatHeatVapCanopy/MainTimeStep, HeatLatentCanEvap)     ! Barlage: add if block for canopy ice in v3.6
       else
          HeatLatentCanEvap = min(CanopyIce*LatHeatVapCanopy/MainTimeStep, HeatLatentCanEvap)
       endif
       ! canopy heat capacity
       HeatCapacCan         = HeatCapacCanFac*VegAreaIndTmp*ConstHeatCapacWater + CanopyLiqWater*ConstHeatCapacWater/ConstDensityWater + &
                              CanopyIce*ConstHeatCapacIce/ConstDensityIce      ! [J/m2/K]
       ! compute vegetation temperature change
       EnergyResTmp         = RadSwAbsVeg - RadLwNetCanopy - HeatSensibleCanopy - &
                              HeatLatentCanEvap - HeatLatentCanTransp + HeatPrecipAdvCanopy
       FluxTotCoeff         = VegFrac * (4.0*LwCoeffCan*TemperatureCanopy**3 + ShCoeff + &
                                        (LhCoeff+TranspHeatCoeff)*VapPresSatCanTempD + HeatCapacCan/MainTimeStep)     ! volumetric heat capacity
       TemperatureCanChg    = EnergyResTmp / FluxTotCoeff
       ! update fluxes with temperature change
       RadLwNetCanopy       = RadLwNetCanopy      + VegFrac * 4.0 * LwCoeffCan * TemperatureCanopy**3 * TemperatureCanChg
       HeatSensibleCanopy   = HeatSensibleCanopy  + VegFrac * ShCoeff * TemperatureCanChg
       HeatLatentCanEvap    = HeatLatentCanEvap   + VegFrac * LhCoeff * VapPresSatCanTempD * TemperatureCanChg
       HeatLatentCanTransp  = HeatLatentCanTransp + VegFrac * TranspHeatCoeff * VapPresSatCanTempD * TemperatureCanChg
       HeatCanStorageChg    = VegFrac * HeatCapacCan / MainTimeStep * TemperatureCanChg  ! canopy heat storage change [W/m2]
       ! update vegetation temperature
       TemperatureCanopy    = TemperatureCanopy + TemperatureCanChg
      !TemperatureCanopyAir = TempShGhTmp + ExchCoeffShFrac * TemperatureCanopy                        ! canopy air T; update here for consistency

       ! for computing M-O length in the next iteration
       ShCanTmp = DensityAirRefHeight * ConstHeatCapacAir * (TemperatureCanopyAir-TemperatureAirRefHeight) / ResistanceShAbvCan
       ShGrdTmp = DensityAirRefHeight * ConstHeatCapacAir * (TemperatureGrdVeg-TemperatureCanopyAir) / ResistanceShUndCan

       ! consistent specific humidity from canopy air vapor pressure
       SpecHumiditySfc = (0.622 * PressureVaporCanAir) / (PressureAirRefHeight - 0.378 * PressureVaporCanAir)
       if ( LastIter == 1 ) then
          exit loop1
       endif
       if ( (IndIter >= 5) .and. (abs(TemperatureCanChg) <= 0.01) .and. (LastIter == 0) ) then
          LastIter = 1
       endif
    enddo loop1  ! end stability iteration

    ! under-canopy fluxes and ground temperature
    LwCoeffAir   = -EmissivityGrd * (1.0 - EmissivityVeg) * RadLwDownRefHeight - &
                    EmissivityGrd * EmissivityVeg * ConstStefanBoltzmann * TemperatureCanopy**4
    LwCoeffCan   = EmissivityGrd * ConstStefanBoltzmann
    ShCoeff      = DensityAirRefHeight * ConstHeatCapacAir / ResistanceShUndCan
    LhCoeff      = DensityAirRefHeight * ConstHeatCapacAir / (PsychConstGrd * (ResistanceLhUndCan+ResistanceGrdEvap))  ! Barlage: change to ground v3.6
    GrdHeatCoeff = 2.0 * ThermConductSoilSnow(soa_icol_, NumSnowLayerNeg+1) / ThicknessSnowSoilLayer(soa_icol_, NumSnowLayerNeg+1)
    ! begin stability iteration
    loop2: do IndIter = 1, NumIterG
       TempTmp = TempUnitConv(TemperatureGrdVeg)
       call VaporPressureSaturation(TempTmp, VapPresSatWatTmp, VapPresSatIceTmp, VapPresSatWatTmpD, VapPresSatIceTmpD)
       if ( TempTmp > 0.0 ) then
          VapPresSatGrdVeg      = VapPresSatWatTmp
          VapPresSatGrdVegTempD = VapPresSatWatTmpD
       else
          VapPresSatGrdVeg      = VapPresSatIceTmp
          VapPresSatGrdVegTempD = VapPresSatIceTmpD
       endif
       RadLwNetVegGrd     = LwCoeffCan * TemperatureGrdVeg**4 + LwCoeffAir
       HeatSensibleVegGrd = ShCoeff * (TemperatureGrdVeg - TemperatureCanopyAir)
       HeatLatentVegGrd   = LhCoeff * (VapPresSatGrdVeg*RelHumidityGrd - PressureVaporCanAir)
       HeatGroundVegGrd   = GrdHeatCoeff * (TemperatureGrdVeg - TemperatureSoilSnow(soa_icol_, NumSnowLayerNeg+1))
       EnergyResTmp       = RadSwAbsGrd - RadLwNetVegGrd - HeatSensibleVegGrd - &
                            HeatLatentVegGrd - HeatGroundVegGrd + HeatPrecipAdvVegGrd
       FluxTotCoeff       = 4.0 * LwCoeffCan * TemperatureGrdVeg**3 + ShCoeff + LhCoeff*VapPresSatGrdVegTempD + GrdHeatCoeff
       TemperatureGrdChg  = EnergyResTmp / FluxTotCoeff
       RadLwNetVegGrd     = RadLwNetVegGrd + 4.0 * LwCoeffCan * TemperatureGrdVeg**3 * TemperatureGrdChg
       HeatSensibleVegGrd = HeatSensibleVegGrd + ShCoeff * TemperatureGrdChg
       HeatLatentVegGrd   = HeatLatentVegGrd + LhCoeff * VapPresSatGrdVegTempD * TemperatureGrdChg
       HeatGroundVegGrd   = HeatGroundVegGrd + GrdHeatCoeff * TemperatureGrdChg
       TemperatureGrdVeg  = TemperatureGrdVeg + TemperatureGrdChg
    enddo loop2
    !TemperatureCanopyAir = (ExchCoeffShAbvCanTmp*TemperatureAirRefHeight + ExchCoeffShLeafTmp*TemperatureCanopy + &
    !                        GrdHeatCoeff*TemperatureGrdVeg)/(ExchCoeffShAbvCanTmp + ExchCoeffShLeafTmp + GrdHeatCoeff)

    ! if snow on ground and TemperatureGrdVeg > freezing point: reset TemperatureGrdVeg = freezing point. reevaluate ground fluxes.
    if ( (OptSnowSoilTempTime == 1) .or. (OptSnowSoilTempTime == 3) ) then
       if ( (SnowDepth > 0.05) .and. (TemperatureGrdVeg > ConstFreezePoint) ) then
          if ( OptSnowSoilTempTime == 1 ) &
             TemperatureGrdVeg = ConstFreezePoint
          if ( OptSnowSoilTempTime == 3 ) &
             TemperatureGrdVeg = (1.0 - SnowCoverFrac) * TemperatureGrdVeg + SnowCoverFrac * ConstFreezePoint   ! MB: allow TemperatureGrdVeg>0C during melt v3.7

          RadLwNetVegGrd     = LwCoeffCan * TemperatureGrdVeg**4 - EmissivityGrd * (1.0-EmissivityVeg) * RadLwDownRefHeight - &
                               EmissivityGrd * EmissivityVeg * ConstStefanBoltzmann * TemperatureCanopy**4
          HeatSensibleVegGrd = ShCoeff * (TemperatureGrdVeg - TemperatureCanopyAir)
          HeatLatentVegGrd   = LhCoeff * (VapPresSatGrdVeg*RelHumidityGrd - PressureVaporCanAir)
          HeatGroundVegGrd   = RadSwAbsGrd + HeatPrecipAdvVegGrd - (RadLwNetVegGrd + HeatSensibleVegGrd + HeatLatentVegGrd)
       endif
    endif

    ! wind stresses
    WindStressEwVeg = -DensityAirRefHeight * ExchCoeffMomAbvCan * WindSpdRefHeight * WindEastwardRefHeight
    WindStressNsVeg = -DensityAirRefHeight * ExchCoeffMomAbvCan * WindSpdRefHeight * WindNorthwardRefHeight

    ! consistent vegetation air temperature and vapor pressure 
    ! since TemperatureGrdVeg is not consistent with the TemperatureCanopyAir/PressureVaporCanAir calculation.
    !TemperatureCanopyAir = TemperatureAirRefHeight + (HeatSensibleVegGrd + HeatSensibleCanopy) / &
    !                       (DensityAirRefHeight*ConstHeatCapacAir*ExchCoeffShAbvCanTmp) 
    !TemperatureCanopyAir = TemperatureAirRefHeight + (HeatSensibleVegGrd * VegFrac + HeatSensibleCanopy) / &
    !                       (DensityAirRefHeight*ConstHeatCapacAir*ExchCoeffShAbvCanTmp)                     ! ground flux need fveg
    !PressureVaporCanAir  = PressureVaporRefHeight + (HeatLatentCanEvap+VegFrac*(HeatLatentCanTransp+HeatLatentVegGrd)) / &
    !                       (DensityAirRefHeight*ExchCoeffLhAbvCan*ConstHeatCapacAir/PsychConstGrd)
    !MoistureFluxSfc      = (SpecHumiditySfc - SpecHumidityRefHeight) * DensityAirRefHeight * ExchCoeffLhAbvCan !*ConstHeatCapacAir/PsychConstGrd

    ! 2m temperature over vegetation ( corrected for low LH exchange coeff values )
    if ( (OptSurfaceDrag == 1) .or. (OptSurfaceDrag == 2) ) then
      !ExchCoeffSh2mVeg = FrictionVelVeg * 1.0 / ConstVonKarman * log((2.0+RoughLenShCanopy)/RoughLenShCanopy)
      !ExchCoeffSh2mVeg = FrictionVelVeg * ConstVonKarman / log((2.0+RoughLenShCanopy)/RoughLenShCanopy)
       ExchCoeffSh2mVeg = FrictionVelVeg * ConstVonKarman / (log((2.0+RoughLenShCanopy)/RoughLenShCanopy) - MoStabCorrShVeg2m)
       if ( ExchCoeffSh2mVeg < 1.0e-5 ) then
          TemperatureAir2mVeg = TemperatureCanopyAir
         !SpecHumidity2mVeg   = (PressureVaporCanAir*0.622/(PressureAirRefHeight - 0.378*PressureVaporCanAir))
          SpecHumidity2mVeg   = SpecHumiditySfc
       else
          TemperatureAir2mVeg = TemperatureCanopyAir - (HeatSensibleVegGrd + HeatSensibleCanopy/VegFrac) / &
                                (DensityAirRefHeight * ConstHeatCapacAir) * 1.0 / ExchCoeffSh2mVeg
         !SpecHumidity2mVeg   = (PressureVaporCanAir*0.622/(PressureAirRefHeight - 0.378*PressureVaporCanAir)) - &
         !                      MoistureFluxSfc/(DensityAirRefHeight*FrictionVelVeg)* 1.0/ConstVonKarman * &
         !                      log((2.0+RoughLenShCanopy)/RoughLenShCanopy)
          SpecHumidity2mVeg   = SpecHumiditySfc - ((HeatLatentCanEvap+HeatLatentCanTransp)/VegFrac + HeatLatentVegGrd) / &
                                                  (LatHeatVapCanopy * DensityAirRefHeight) * 1.0 / ExchCoeffSh2mVeg
       endif
    endif

    ! update ExchCoeffSh for output
    ExchCoeffShAbvCan = ExchCoeffShAbvCanTmp
    ExchCoeffShLeaf   = ExchCoeffShLeafTmp
    ExchCoeffShUndCan = 1.0 / ResistanceShUndCan

    end associate

  end subroutine SurfaceEnergyFluxVegetated

end module NoahmpGpuSurfaceEnergyFluxVegetatedMod
