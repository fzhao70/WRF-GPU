module NoahmpGpuEnergyVarInitMod

!!! Initialize column (1-D) Noah-MP energy variables
!!! Energy variables should be first defined in EnergyVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpGpuVarType
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

!=== initialize with default values
  subroutine EnergyVarInitDefault(noahmp)
    !$acc routine seq

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                    &
              NumSnowLayerMax       => config_soa%domain%NumSnowLayerMax(soa_icol_)      ,&
              NumSoilLayer          => config_soa%domain%NumSoilLayer(soa_icol_)         ,&
              NumSwRadBand          => config_soa%domain%NumSwRadBand(soa_icol_)         ,&
              NumSnicarRadBand      => config_soa%domain%NumSnicarRadBand(soa_icol_)     ,&
              NumRadiusSnwMieSnicar => config_soa%domain%NumRadiusSnwMieSnicar(soa_icol_) &
             )
    
    ! energy state variables
    energy_soa%state%FlagFrozenCanopy(soa_icol_)            = .false.
    energy_soa%state%FlagFrozenGround(soa_icol_)            = .false.
    energy_soa%state%LeafAreaIndEff(soa_icol_)              = undefined_real 
    energy_soa%state%StemAreaIndEff(soa_icol_)              = undefined_real
    energy_soa%state%LeafAreaIndex(soa_icol_)               = undefined_real
    energy_soa%state%StemAreaIndex(soa_icol_)               = undefined_real
    energy_soa%state%VegAreaIndEff(soa_icol_)               = undefined_real
    energy_soa%state%VegFrac(soa_icol_)                     = undefined_real
    energy_soa%state%PressureVaporRefHeight(soa_icol_)      = undefined_real
    energy_soa%state%SnowAgeFac(soa_icol_)                  = undefined_real
    energy_soa%state%SnowAgeNondim(soa_icol_)               = undefined_real
    energy_soa%state%AlbedoSnowPrev(soa_icol_)              = undefined_real
    energy_soa%state%VegAreaProjDir(soa_icol_)              = undefined_real
    energy_soa%state%GapBtwCanopy(soa_icol_)                = undefined_real
    energy_soa%state%GapInCanopy(soa_icol_)                 = undefined_real
    energy_soa%state%GapCanopyDif(soa_icol_)                = undefined_real
    energy_soa%state%GapCanopyDir(soa_icol_)                = undefined_real
    energy_soa%state%CanopySunlitFrac(soa_icol_)            = undefined_real
    energy_soa%state%CanopyShadeFrac(soa_icol_)             = undefined_real
    energy_soa%state%LeafAreaIndSunlit(soa_icol_)           = undefined_real
    energy_soa%state%LeafAreaIndShade(soa_icol_)            = undefined_real
    energy_soa%state%VapPresSatCanopy(soa_icol_)            = undefined_real
    energy_soa%state%VapPresSatGrdVeg(soa_icol_)            = undefined_real
    energy_soa%state%VapPresSatGrdBare(soa_icol_)           = undefined_real
    energy_soa%state%VapPresSatCanTempD(soa_icol_)          = undefined_real
    energy_soa%state%VapPresSatGrdVegTempD(soa_icol_)       = undefined_real
    energy_soa%state%VapPresSatGrdBareTempD(soa_icol_)      = undefined_real
    energy_soa%state%PressureVaporCanAir(soa_icol_)         = undefined_real
    energy_soa%state%PressureAtmosCO2(soa_icol_)            = undefined_real
    energy_soa%state%PressureAtmosO2(soa_icol_)             = undefined_real
    energy_soa%state%ResistanceStomataSunlit(soa_icol_)     = undefined_real
    energy_soa%state%ResistanceStomataShade(soa_icol_)      = undefined_real
    energy_soa%state%DensityAirRefHeight(soa_icol_)         = undefined_real
    energy_soa%state%TemperatureCanopyAir(soa_icol_)        = undefined_real
    energy_soa%state%ZeroPlaneDispSfc(soa_icol_)            = undefined_real
    energy_soa%state%ZeroPlaneDispGrd(soa_icol_)            = undefined_real
    energy_soa%state%RoughLenMomGrd(soa_icol_)              = undefined_real
    energy_soa%state%RoughLenMomSfc(soa_icol_)              = undefined_real
    energy_soa%state%CanopyHeight(soa_icol_)                = undefined_real
    energy_soa%state%WindSpdCanopyTop(soa_icol_)            = undefined_real
    energy_soa%state%RoughLenShCanopy(soa_icol_)            = undefined_real
    energy_soa%state%RoughLenShVegGrd(soa_icol_)            = undefined_real
    energy_soa%state%RoughLenShBareGrd(soa_icol_)           = undefined_real
    energy_soa%state%FrictionVelVeg(soa_icol_)              = undefined_real
    energy_soa%state%FrictionVelBare(soa_icol_)             = undefined_real
    energy_soa%state%WindExtCoeffCanopy(soa_icol_)          = undefined_real
    energy_soa%state%MoStabParaUndCan(soa_icol_)            = undefined_real
    energy_soa%state%MoStabParaAbvCan(soa_icol_)            = undefined_real
    energy_soa%state%MoStabParaBare(soa_icol_)              = undefined_real
    energy_soa%state%MoStabParaVeg2m(soa_icol_)             = undefined_real
    energy_soa%state%MoStabParaBare2m(soa_icol_)            = undefined_real
    energy_soa%state%MoLengthUndCan(soa_icol_)              = undefined_real
    energy_soa%state%MoLengthAbvCan(soa_icol_)              = undefined_real
    energy_soa%state%MoLengthBare(soa_icol_)                = undefined_real
    energy_soa%state%MoStabCorrShUndCan(soa_icol_)          = undefined_real
    energy_soa%state%MoStabCorrMomAbvCan(soa_icol_)         = undefined_real
    energy_soa%state%MoStabCorrShAbvCan(soa_icol_)          = undefined_real
    energy_soa%state%MoStabCorrMomVeg2m(soa_icol_)          = undefined_real
    energy_soa%state%MoStabCorrShVeg2m(soa_icol_)           = undefined_real
    energy_soa%state%MoStabCorrShBare(soa_icol_)            = undefined_real
    energy_soa%state%MoStabCorrMomBare(soa_icol_)           = undefined_real
    energy_soa%state%MoStabCorrMomBare2m(soa_icol_)         = undefined_real
    energy_soa%state%MoStabCorrShBare2m(soa_icol_)          = undefined_real
    energy_soa%state%ExchCoeffMomSfc(soa_icol_)             = undefined_real
    energy_soa%state%ExchCoeffMomAbvCan(soa_icol_)          = undefined_real
    energy_soa%state%ExchCoeffMomBare(soa_icol_)            = undefined_real
    energy_soa%state%ExchCoeffShSfc(soa_icol_)              = undefined_real
    energy_soa%state%ExchCoeffShBare(soa_icol_)             = undefined_real
    energy_soa%state%ExchCoeffShAbvCan(soa_icol_)           = undefined_real
    energy_soa%state%ExchCoeffShLeaf(soa_icol_)             = undefined_real
    energy_soa%state%ExchCoeffShUndCan(soa_icol_)           = undefined_real
    energy_soa%state%ExchCoeffSh2mVegMo(soa_icol_)          = undefined_real
    energy_soa%state%ExchCoeffSh2mBareMo(soa_icol_)         = undefined_real
    energy_soa%state%ExchCoeffSh2mVeg(soa_icol_)            = undefined_real
    energy_soa%state%ExchCoeffSh2mBare(soa_icol_)           = undefined_real
    energy_soa%state%ExchCoeffLhAbvCan(soa_icol_)           = undefined_real
    energy_soa%state%ExchCoeffLhTransp(soa_icol_)           = undefined_real
    energy_soa%state%ExchCoeffLhEvap(soa_icol_)             = undefined_real
    energy_soa%state%ExchCoeffLhUndCan(soa_icol_)           = undefined_real
    energy_soa%state%ResistanceMomUndCan(soa_icol_)         = undefined_real
    energy_soa%state%ResistanceShUndCan(soa_icol_)          = undefined_real
    energy_soa%state%ResistanceLhUndCan(soa_icol_)          = undefined_real
    energy_soa%state%ResistanceMomAbvCan(soa_icol_)         = undefined_real
    energy_soa%state%ResistanceShAbvCan(soa_icol_)          = undefined_real
    energy_soa%state%ResistanceLhAbvCan(soa_icol_)          = undefined_real
    energy_soa%state%ResistanceMomBareGrd(soa_icol_)        = undefined_real
    energy_soa%state%ResistanceShBareGrd(soa_icol_)         = undefined_real
    energy_soa%state%ResistanceLhBareGrd(soa_icol_)         = undefined_real
    energy_soa%state%ResistanceLeafBoundary(soa_icol_)      = undefined_real
    energy_soa%state%TemperaturePotRefHeight(soa_icol_)     = undefined_real
    energy_soa%state%WindSpdRefHeight(soa_icol_)            = undefined_real
    energy_soa%state%FrictionVelVertVeg(soa_icol_)          = undefined_real
    energy_soa%state%FrictionVelVertBare(soa_icol_)         = undefined_real
    energy_soa%state%EmissivityVeg(soa_icol_)               = undefined_real
    energy_soa%state%EmissivityGrd(soa_icol_)               = undefined_real
    energy_soa%state%ResistanceGrdEvap(soa_icol_)           = undefined_real
    energy_soa%state%PsychConstCanopy(soa_icol_)            = undefined_real
    energy_soa%state%LatHeatVapCanopy(soa_icol_)            = undefined_real
    energy_soa%state%PsychConstGrd(soa_icol_)               = undefined_real
    energy_soa%state%LatHeatVapGrd(soa_icol_)               = undefined_real
    energy_soa%state%RelHumidityGrd(soa_icol_)              = undefined_real
    energy_soa%state%SpecHumiditySfcMean(soa_icol_)         = undefined_real
    energy_soa%state%SpecHumiditySfc(soa_icol_)             = undefined_real
    energy_soa%state%SpecHumidity2mVeg(soa_icol_)           = undefined_real
    energy_soa%state%SpecHumidity2mBare(soa_icol_)          = undefined_real
    energy_soa%state%SpecHumidity2m(soa_icol_)              = undefined_real
    energy_soa%state%TemperatureSfc(soa_icol_)              = undefined_real
    energy_soa%state%TemperatureGrd(soa_icol_)              = undefined_real
    energy_soa%state%TemperatureCanopy(soa_icol_)           = undefined_real
    energy_soa%state%TemperatureGrdVeg(soa_icol_)           = undefined_real
    energy_soa%state%TemperatureGrdBare(soa_icol_)          = undefined_real
    energy_soa%state%TemperatureRootZone(soa_icol_)         = undefined_real
    energy_soa%state%WindStressEwVeg(soa_icol_)             = undefined_real
    energy_soa%state%WindStressNsVeg(soa_icol_)             = undefined_real
    energy_soa%state%WindStressEwBare(soa_icol_)            = undefined_real
    energy_soa%state%WindStressNsBare(soa_icol_)            = undefined_real
    energy_soa%state%WindStressEwSfc(soa_icol_)             = undefined_real
    energy_soa%state%WindStressNsSfc(soa_icol_)             = undefined_real
    energy_soa%state%TemperatureAir2mVeg(soa_icol_)         = undefined_real
    energy_soa%state%TemperatureAir2mBare(soa_icol_)        = undefined_real
    energy_soa%state%TemperatureAir2m(soa_icol_)            = undefined_real
    energy_soa%state%CanopyFracSnowBury(soa_icol_)          = undefined_real
    energy_soa%state%DepthSoilTempBotToSno(soa_icol_)       = undefined_real
    energy_soa%state%RoughLenMomSfcToAtm(soa_icol_)         = undefined_real
    energy_soa%state%TemperatureRadSfc(soa_icol_)           = undefined_real
    energy_soa%state%EmissivitySfc(soa_icol_)               = undefined_real
    energy_soa%state%AlbedoSfc(soa_icol_)                   = undefined_real
    energy_soa%state%EnergyBalanceError(soa_icol_)          = undefined_real
    energy_soa%state%RadSwBalanceError(soa_icol_)           = undefined_real
    energy_soa%state%RefHeightAboveGrd(soa_icol_)           = undefined_real
 
 
    energy_soa%state%TemperatureSoilSnow (soa_icol_, :)     = undefined_real
    energy_soa%state%ThermConductSoilSnow(soa_icol_, :)     = undefined_real
    energy_soa%state%HeatCapacSoilSnow   (soa_icol_, :)     = undefined_real
    energy_soa%state%PhaseChgFacSoilSnow (soa_icol_, :)     = undefined_real
    energy_soa%state%HeatCapacVolSnow    (soa_icol_, :)     = undefined_real
    energy_soa%state%ThermConductSnow    (soa_icol_, :)     = undefined_real
    energy_soa%state%HeatCapacVolSoil    (soa_icol_, :)     = undefined_real
    energy_soa%state%ThermConductSoil    (soa_icol_, :)     = undefined_real
    energy_soa%state%HeatCapacGlaIce     (soa_icol_, :)     = undefined_real
    energy_soa%state%ThermConductGlaIce  (soa_icol_, :)     = undefined_real
    energy_soa%state%AlbedoSnowDir       (soa_icol_, :)     = undefined_real
    energy_soa%state%AlbedoSnowDif       (soa_icol_, :)     = undefined_real
    energy_soa%state%AlbedoSoilDir       (soa_icol_, :)     = 0.0
    energy_soa%state%AlbedoSoilDif       (soa_icol_, :)     = 0.0
    energy_soa%state%AlbedoGrdDir        (soa_icol_, :)     = undefined_real
    energy_soa%state%AlbedoGrdDif        (soa_icol_, :)     = undefined_real
    energy_soa%state%ReflectanceVeg      (soa_icol_, :)     = undefined_real
    energy_soa%state%TransmittanceVeg    (soa_icol_, :)     = undefined_real
    energy_soa%state%AlbedoSfcDir        (soa_icol_, :)     = undefined_real
    energy_soa%state%AlbedoSfcDif        (soa_icol_, :)     = undefined_real
    

    ! energy flux variables
    energy_soa%flux%HeatLatentCanopy(soa_icol_)             = undefined_real
    energy_soa%flux%HeatLatentTransp(soa_icol_)             = undefined_real
    energy_soa%flux%HeatLatentGrd(soa_icol_)                = undefined_real
    energy_soa%flux%HeatPrecipAdvCanopy(soa_icol_)          = undefined_real
    energy_soa%flux%HeatPrecipAdvVegGrd(soa_icol_)          = undefined_real
    energy_soa%flux%HeatPrecipAdvBareGrd(soa_icol_)         = undefined_real
    energy_soa%flux%HeatPrecipAdvSfc(soa_icol_)             = undefined_real
    energy_soa%flux%RadPhotoActAbsSunlit(soa_icol_)         = undefined_real
    energy_soa%flux%RadPhotoActAbsShade(soa_icol_)          = undefined_real
    energy_soa%flux%RadSwAbsVeg(soa_icol_)                  = undefined_real
    energy_soa%flux%RadSwAbsGrd(soa_icol_)                  = undefined_real
    energy_soa%flux%RadSwAbsSfc(soa_icol_)                  = undefined_real
    energy_soa%flux%RadSwReflSfc(soa_icol_)                 = undefined_real
    energy_soa%flux%RadSwReflVeg(soa_icol_)                 = undefined_real
    energy_soa%flux%RadSwReflGrd(soa_icol_)                 = undefined_real
    energy_soa%flux%RadLwNetCanopy(soa_icol_)               = undefined_real
    energy_soa%flux%HeatSensibleCanopy(soa_icol_)           = undefined_real
    energy_soa%flux%HeatLatentCanEvap(soa_icol_)            = undefined_real
    energy_soa%flux%RadLwNetVegGrd(soa_icol_)               = undefined_real
    energy_soa%flux%HeatSensibleVegGrd(soa_icol_)           = undefined_real
    energy_soa%flux%HeatLatentVegGrd(soa_icol_)             = undefined_real
    energy_soa%flux%HeatLatentCanTransp(soa_icol_)          = undefined_real
    energy_soa%flux%HeatGroundVegGrd(soa_icol_)             = undefined_real
    energy_soa%flux%RadLwNetBareGrd(soa_icol_)              = undefined_real
    energy_soa%flux%HeatSensibleBareGrd(soa_icol_)          = undefined_real
    energy_soa%flux%HeatLatentBareGrd(soa_icol_)            = undefined_real
    energy_soa%flux%HeatGroundBareGrd(soa_icol_)            = undefined_real
    energy_soa%flux%HeatGroundTot(soa_icol_)                = undefined_real
    energy_soa%flux%HeatFromSoilBot(soa_icol_)              = undefined_real
    energy_soa%flux%RadLwNetSfc(soa_icol_)                  = undefined_real
    energy_soa%flux%HeatSensibleSfc(soa_icol_)              = undefined_real
    energy_soa%flux%RadPhotoActAbsCan(soa_icol_)            = undefined_real
    energy_soa%flux%RadLwEmitSfc(soa_icol_)                 = undefined_real
    energy_soa%flux%HeatCanStorageChg(soa_icol_)            = undefined_real
    energy_soa%flux%HeatGroundTotAcc(soa_icol_)             = undefined_real
    energy_soa%flux%HeatGroundTotMean(soa_icol_)            = undefined_real
    energy_soa%flux%HeatLatentIrriEvap(soa_icol_)           = 0.0
 

    energy_soa%flux%RadSwAbsVegDir    (soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwAbsVegDif    (soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwDirTranGrdDir(soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwDirTranGrdDif(soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwDifTranGrdDir(soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwDifTranGrdDif(soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwReflVegDir   (soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwReflVegDif   (soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwReflGrdDir   (soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwReflGrdDif   (soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwDownDir      (soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwDownDif      (soa_icol_, :)        = undefined_real
    energy_soa%flux%RadSwPenetrateGrd (soa_icol_, :)        = undefined_real

    ! SNICAR
    if ( config_soa%nmlist%OptSnowAlbedo(soa_icol_) == 3 ) then

       energy_soa%flux%FracRadSwAbsSnowDir (soa_icol_, :,:) = undefined_real
       energy_soa%flux%FracRadSwAbsSnowDif (soa_icol_, :,:) = undefined_real
       energy_soa%flux%RadSwAbsSnowSoilLayer (soa_icol_, :) = undefined_real
    endif


    ! energy parameter variables
    energy_soa%param%TreeCrownRadius(soa_icol_)             = undefined_real
    energy_soa%param%HeightCanopyTop(soa_icol_)             = undefined_real
    energy_soa%param%HeightCanopyBot(soa_icol_)             = undefined_real
    energy_soa%param%RoughLenMomVeg(soa_icol_)              = undefined_real
    energy_soa%param%TreeDensity(soa_icol_)                 = undefined_real
    energy_soa%param%CanopyOrientIndex(soa_icol_)           = undefined_real
    energy_soa%param%UpscatterCoeffSnowDir(soa_icol_)       = undefined_real
    energy_soa%param%UpscatterCoeffSnowDif(soa_icol_)       = undefined_real
    energy_soa%param%SoilHeatCapacity(soa_icol_)            = undefined_real
    energy_soa%param%SnowAgeFacBats(soa_icol_)              = undefined_real
    energy_soa%param%SnowGrowVapFacBats(soa_icol_)          = undefined_real
    energy_soa%param%SnowSootFacBats(soa_icol_)             = undefined_real
    energy_soa%param%SnowGrowFrzFacBats(soa_icol_)          = undefined_real
    energy_soa%param%SolarZenithAdjBats(soa_icol_)          = undefined_real
    energy_soa%param%FreshSnoAlbVisBats(soa_icol_)          = undefined_real
    energy_soa%param%FreshSnoAlbNirBats(soa_icol_)          = undefined_real
    energy_soa%param%SnoAgeFacDifVisBats(soa_icol_)         = undefined_real
    energy_soa%param%SnoAgeFacDifNirBats(soa_icol_)         = undefined_real
    energy_soa%param%SzaFacDirVisBats(soa_icol_)            = undefined_real
    energy_soa%param%SzaFacDirNirBats(soa_icol_)            = undefined_real
    energy_soa%param%SnowAlbRefClass(soa_icol_)             = undefined_real
    energy_soa%param%SnowAgeFacClass(soa_icol_)             = undefined_real
    energy_soa%param%SnowAlbFreshClass(soa_icol_)           = undefined_real
    energy_soa%param%ConductanceLeafMin(soa_icol_)          = undefined_real
    energy_soa%param%Co2MmConst25C(soa_icol_)               = undefined_real
    energy_soa%param%O2MmConst25C(soa_icol_)                = undefined_real
    energy_soa%param%Co2MmConstQ10(soa_icol_)               = undefined_real
    energy_soa%param%O2MmConstQ10(soa_icol_)                = undefined_real
    energy_soa%param%RadiationStressFac(soa_icol_)          = undefined_real
    energy_soa%param%ResistanceStomataMin(soa_icol_)        = undefined_real
    energy_soa%param%ResistanceStomataMax(soa_icol_)        = undefined_real
    energy_soa%param%AirTempOptimTransp(soa_icol_)          = undefined_real
    energy_soa%param%VaporPresDeficitFac(soa_icol_)         = undefined_real
    energy_soa%param%LeafDimLength(soa_icol_)               = undefined_real
    energy_soa%param%ZilitinkevichCoeff(soa_icol_)          = undefined_real
    energy_soa%param%EmissivitySnow(soa_icol_)              = undefined_real
    energy_soa%param%CanopyWindExtFac(soa_icol_)            = undefined_real
    energy_soa%param%RoughLenMomSnow(soa_icol_)             = undefined_real
    energy_soa%param%RoughLenMomSoil(soa_icol_)             = undefined_real
    energy_soa%param%RoughLenMomLake(soa_icol_)             = undefined_real
    energy_soa%param%EmissivityIceSfc(soa_icol_)            = undefined_real
    energy_soa%param%ResistanceSoilExp(soa_icol_)           = undefined_real
    energy_soa%param%ResistanceSnowSfc(soa_icol_)           = undefined_real
    energy_soa%param%VegFracAnnMax(soa_icol_)               = undefined_real
    energy_soa%param%VegFracGreen(soa_icol_)                = undefined_real
    energy_soa%param%HeatCapacCanFac(soa_icol_)             = undefined_real
    
 
    energy_soa%param%LeafAreaIndexMon  (soa_icol_, :)       = undefined_real
    energy_soa%param%StemAreaIndexMon  (soa_icol_, :)       = undefined_real
    energy_soa%param%SoilQuartzFrac    (soa_icol_, :)       = undefined_real
    energy_soa%param%AlbedoSoilSat     (soa_icol_, :)       = undefined_real
    energy_soa%param%AlbedoSoilDry     (soa_icol_, :)       = undefined_real
    energy_soa%param%AlbedoLakeFrz     (soa_icol_, :)       = undefined_real
    energy_soa%param%ScatterCoeffSnow  (soa_icol_, :)       = undefined_real
    energy_soa%param%ReflectanceLeaf   (soa_icol_, :)       = undefined_real
    energy_soa%param%ReflectanceStem   (soa_icol_, :)       = undefined_real
    energy_soa%param%TransmittanceLeaf (soa_icol_, :)       = undefined_real
    energy_soa%param%TransmittanceStem (soa_icol_, :)       = undefined_real
    energy_soa%param%EmissivitySoilLake(soa_icol_, :)       = undefined_real
    energy_soa%param%AlbedoLandIce     (soa_icol_, :)       = undefined_real

    ! SNICAR
    if ( config_soa%nmlist%OptSnowAlbedo(soa_icol_) == 3 ) then

       energy_soa%param%RadSwWgtDir           (soa_icol_, :)       = undefined_real
       energy_soa%param%RadSwWgtDif           (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbSnwRadDir        (soa_icol_, :,:)     = undefined_real
       energy_soa%param%AsyPrmSnwRadDir       (soa_icol_, :,:)     = undefined_real
       energy_soa%param%ExtCffMassSnwRadDir   (soa_icol_, :,:)     = undefined_real
       energy_soa%param%SsAlbSnwRadDif        (soa_icol_, :,:)     = undefined_real
       energy_soa%param%AsyPrmSnwRadDif       (soa_icol_, :,:)     = undefined_real
       energy_soa%param%ExtCffMassSnwRadDif   (soa_icol_, :,:)     = undefined_real
       energy_soa%param%SsAlbBCphi            (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmBCphi           (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassBCphi       (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbBCpho            (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmBCpho           (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassBCpho       (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbOCphi            (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmOCphi           (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassOCphi       (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbOCpho            (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmOCpho           (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassOCpho       (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbDustB1           (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmDustB1          (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassDustB1      (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbDustB2           (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmDustB2          (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassDustB2      (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbDustB3           (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmDustB3          (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassDustB3      (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbDustB4           (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmDustB4          (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassDustB4      (soa_icol_, :)       = undefined_real
       energy_soa%param%SsAlbDustB5           (soa_icol_, :)       = undefined_real
       energy_soa%param%AsyPrmDustB5          (soa_icol_, :)       = undefined_real
       energy_soa%param%ExtCffMassDustB5      (soa_icol_, :)       = undefined_real
    endif

    end associate

  end subroutine EnergyVarInitDefault

end module NoahmpGpuEnergyVarInitMod
