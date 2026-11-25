module NoahmpGpuSoaAllocMod

  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuWaterSoaAllocMod, only : WaterSoaAllocate, WaterSoaDeallocate

  implicit none
  private

  public :: SoaAllocateAll
  public :: SoaDeallocateAll

contains

  subroutine SoaAllocateAll(ncol)

    integer, intent(in) :: ncol

    if (ncol < 1) error stop 'SoaAllocateAll: ncol must be positive'

    allocate(forcing_soa%SpecHumidityRefHeight(ncol))
    allocate(forcing_soa%TemperatureAirRefHeight(ncol))
    allocate(forcing_soa%WindEastwardRefHeight(ncol))
    allocate(forcing_soa%WindNorthwardRefHeight(ncol))
    allocate(forcing_soa%RadSwDownRefHeight(ncol))
    allocate(forcing_soa%RadLwDownRefHeight(ncol))
    allocate(forcing_soa%PressureAirRefHeight(ncol))
    allocate(forcing_soa%PressureAirSurface(ncol))
    allocate(forcing_soa%PrecipConvRefHeight(ncol))
    allocate(forcing_soa%PrecipNonConvRefHeight(ncol))
    allocate(forcing_soa%PrecipShConvRefHeight(ncol))
    allocate(forcing_soa%PrecipSnowRefHeight(ncol))
    allocate(forcing_soa%PrecipGraupelRefHeight(ncol))
    allocate(forcing_soa%PrecipHailRefHeight(ncol))
    allocate(forcing_soa%TemperatureSoilBottom(ncol))
    allocate(forcing_soa%DepBChydropho(ncol))
    allocate(forcing_soa%DepBChydrophi(ncol))
    allocate(forcing_soa%DepOChydropho(ncol))
    allocate(forcing_soa%DepOChydrophi(ncol))
    allocate(forcing_soa%DepDust1(ncol))
    allocate(forcing_soa%DepDust2(ncol))
    allocate(forcing_soa%DepDust3(ncol))
    allocate(forcing_soa%DepDust4(ncol))
    allocate(forcing_soa%DepDust5(ncol))
    allocate(forcing_soa%RadSwVisFrac(ncol))
    allocate(forcing_soa%RadSwDirFrac(ncol))

    allocate(config_soa%nmlist%OptDynamicVeg(ncol))
    allocate(config_soa%nmlist%OptRainSnowPartition(ncol))
    allocate(config_soa%nmlist%OptSoilWaterTranspiration(ncol))
    allocate(config_soa%nmlist%OptGroundResistanceEvap(ncol))
    allocate(config_soa%nmlist%OptSurfaceDrag(ncol))
    allocate(config_soa%nmlist%OptStomataResistance(ncol))
    allocate(config_soa%nmlist%OptSnowAlbedo(ncol))
    allocate(config_soa%nmlist%OptCanopyRadiationTransfer(ncol))
    allocate(config_soa%nmlist%OptSnowSoilTempTime(ncol))
    allocate(config_soa%nmlist%OptSnowThermConduct(ncol))
    allocate(config_soa%nmlist%OptSoilTemperatureBottom(ncol))
    allocate(config_soa%nmlist%OptSoilSupercoolWater(ncol))
    allocate(config_soa%nmlist%OptRunoffSurface(ncol))
    allocate(config_soa%nmlist%OptRunoffSubsurface(ncol))
    allocate(config_soa%nmlist%OptSoilPermeabilityFrozen(ncol))
    allocate(config_soa%nmlist%OptDynVicInfiltration(ncol))
    allocate(config_soa%nmlist%OptTileDrainage(ncol))
    allocate(config_soa%nmlist%OptIrrigation(ncol))
    allocate(config_soa%nmlist%OptIrrigationMethod(ncol))
    allocate(config_soa%nmlist%OptCropModel(ncol))
    allocate(config_soa%nmlist%OptSoilProperty(ncol))
    allocate(config_soa%nmlist%OptPedotransfer(ncol))
    allocate(config_soa%nmlist%OptGlacierTreatment(ncol))
    allocate(config_soa%nmlist%OptSnowCompaction(ncol))
    allocate(config_soa%nmlist%OptSnowCoverGround(ncol))
    allocate(config_soa%nmlist%OptWetlandModel(ncol))
    allocate(config_soa%nmlist%OptSnicarSnowShape(ncol))
    allocate(config_soa%nmlist%OptSnicarRTSolver(ncol))
    allocate(config_soa%nmlist%OptSnicarBandNum(ncol))
    allocate(config_soa%nmlist%OptSnicarSolarSpec(ncol))
    allocate(config_soa%nmlist%OptSnicarSnwOptic(ncol))
    allocate(config_soa%nmlist%OptSnicarDustOptic(ncol))
    allocate(config_soa%nmlist%FlagSnicarSnowBCIntmix(ncol))
    allocate(config_soa%nmlist%FlagSnicarSnowDustIntmix(ncol))
    allocate(config_soa%nmlist%FlagSnicarUseAerosol(ncol))
    allocate(config_soa%nmlist%FlagSnicarUseOC(ncol))
    allocate(config_soa%nmlist%FlagSnicarAerosolReadTable(ncol))

    allocate(config_soa%domain%LandUseDataName(ncol))
    allocate(config_soa%domain%FlagUrban(ncol))
    allocate(config_soa%domain%FlagCropland(ncol))
    allocate(config_soa%domain%FlagWetland(ncol))
    allocate(config_soa%domain%FlagDynamicCrop(ncol))
    allocate(config_soa%domain%FlagDynamicVeg(ncol))
    allocate(config_soa%domain%FlagSoilProcess(ncol))
    allocate(config_soa%domain%ColumnIndex(ncol))
    allocate(config_soa%domain%VegType(ncol))
    allocate(config_soa%domain%CropType(ncol))
    allocate(config_soa%domain%NumSoilLayer(ncol))
    allocate(config_soa%domain%NumSnowLayerMax(ncol))
    allocate(config_soa%domain%NumSnowLayerNeg(ncol))
    allocate(config_soa%domain%SurfaceType(ncol))
    allocate(config_soa%domain%NumSwRadBand(ncol))
    allocate(config_soa%domain%SoilColor(ncol))
    allocate(config_soa%domain%IndicatorIceSfc(ncol))
    allocate(config_soa%domain%IndexWaterPoint(ncol))
    allocate(config_soa%domain%IndexBarrenPoint(ncol))
    allocate(config_soa%domain%IndexIcePoint(ncol))
    allocate(config_soa%domain%IndexCropPoint(ncol))
    allocate(config_soa%domain%IndexEBLForest(ncol))
    allocate(config_soa%domain%NumCropGrowStage(ncol))
    allocate(config_soa%domain%NumDayInYear(ncol))
    allocate(config_soa%domain%RunoffSlopeType(ncol))
    allocate(config_soa%domain%NumSoilTimeStep(ncol))
    allocate(config_soa%domain%NumTempSnwAgeSnicar(ncol))
    allocate(config_soa%domain%NumTempGradSnwAgeSnicar(ncol))
    allocate(config_soa%domain%NumDensitySnwAgeSnicar(ncol))
    allocate(config_soa%domain%NumSnicarRadBand(ncol))
    allocate(config_soa%domain%NumRadiusSnwMieSnicar(ncol))
    allocate(config_soa%domain%MainTimeStep(ncol))
    allocate(config_soa%domain%SoilTimeStep(ncol))
    allocate(config_soa%domain%GridSize(ncol))
    allocate(config_soa%domain%DayJulianInYear(ncol))
    allocate(config_soa%domain%CosSolarZenithAngle(ncol))
    allocate(config_soa%domain%RefHeightAboveSfc(ncol))
    allocate(config_soa%domain%ThicknessAtmosBotLayer(ncol))
    allocate(config_soa%domain%Latitude(ncol))
    allocate(config_soa%domain%DepthSoilTempBottom(ncol))
    allocate(config_soa%domain%SoilType(ncol, 1:4))
    allocate(config_soa%domain%DepthSoilLayer(ncol, 1:4))
    allocate(config_soa%domain%ThicknessSnowSoilLayer(ncol, -2:4))
    allocate(config_soa%domain%DepthSnowSoilLayer(ncol, -2:4))
    allocate(config_soa%domain%ThicknessSoilLayer(ncol, 1:4))

    allocate(energy_soa%flux%HeatLatentCanopy(ncol))
    allocate(energy_soa%flux%HeatLatentTransp(ncol))
    allocate(energy_soa%flux%HeatLatentGrd(ncol))
    allocate(energy_soa%flux%HeatLatentIrriEvap(ncol))
    allocate(energy_soa%flux%HeatPrecipAdvCanopy(ncol))
    allocate(energy_soa%flux%HeatPrecipAdvVegGrd(ncol))
    allocate(energy_soa%flux%HeatPrecipAdvBareGrd(ncol))
    allocate(energy_soa%flux%HeatPrecipAdvSfc(ncol))
    allocate(energy_soa%flux%HeatSensibleCanopy(ncol))
    allocate(energy_soa%flux%HeatLatentCanEvap(ncol))
    allocate(energy_soa%flux%HeatSensibleVegGrd(ncol))
    allocate(energy_soa%flux%HeatSensibleSfc(ncol))
    allocate(energy_soa%flux%HeatLatentVegGrd(ncol))
    allocate(energy_soa%flux%HeatLatentCanTransp(ncol))
    allocate(energy_soa%flux%HeatGroundVegGrd(ncol))
    allocate(energy_soa%flux%HeatSensibleBareGrd(ncol))
    allocate(energy_soa%flux%HeatLatentBareGrd(ncol))
    allocate(energy_soa%flux%HeatGroundBareGrd(ncol))
    allocate(energy_soa%flux%HeatGroundTot(ncol))
    allocate(energy_soa%flux%HeatGroundTotMean(ncol))
    allocate(energy_soa%flux%HeatFromSoilBot(ncol))
    allocate(energy_soa%flux%HeatCanStorageChg(ncol))
    allocate(energy_soa%flux%HeatGroundTotAcc(ncol))
    allocate(energy_soa%flux%RadPhotoActAbsSunlit(ncol))
    allocate(energy_soa%flux%RadPhotoActAbsShade(ncol))
    allocate(energy_soa%flux%RadSwAbsVeg(ncol))
    allocate(energy_soa%flux%RadSwAbsGrd(ncol))
    allocate(energy_soa%flux%RadSwAbsSfc(ncol))
    allocate(energy_soa%flux%RadSwReflSfc(ncol))
    allocate(energy_soa%flux%RadSwReflVeg(ncol))
    allocate(energy_soa%flux%RadSwReflGrd(ncol))
    allocate(energy_soa%flux%RadLwNetCanopy(ncol))
    allocate(energy_soa%flux%RadLwNetSfc(ncol))
    allocate(energy_soa%flux%RadPhotoActAbsCan(ncol))
    allocate(energy_soa%flux%RadLwEmitSfc(ncol))
    allocate(energy_soa%flux%RadLwNetVegGrd(ncol))
    allocate(energy_soa%flux%RadLwNetBareGrd(ncol))
    allocate(energy_soa%flux%RadSwAbsVegDir(ncol, 1:2))
    allocate(energy_soa%flux%RadSwAbsVegDif(ncol, 1:2))
    allocate(energy_soa%flux%RadSwDirTranGrdDir(ncol, 1:2))
    allocate(energy_soa%flux%RadSwDirTranGrdDif(ncol, 1:2))
    allocate(energy_soa%flux%RadSwDifTranGrdDir(ncol, 1:2))
    allocate(energy_soa%flux%RadSwDifTranGrdDif(ncol, 1:2))
    allocate(energy_soa%flux%RadSwReflVegDir(ncol, 1:2))
    allocate(energy_soa%flux%RadSwReflVegDif(ncol, 1:2))
    allocate(energy_soa%flux%RadSwReflGrdDir(ncol, 1:2))
    allocate(energy_soa%flux%RadSwReflGrdDif(ncol, 1:2))
    allocate(energy_soa%flux%RadSwDownDir(ncol, 1:2))
    allocate(energy_soa%flux%RadSwDownDif(ncol, 1:2))
    allocate(energy_soa%flux%RadSwPenetrateGrd(ncol, -2:4))
    allocate(energy_soa%flux%FracRadSwAbsSnowDir(ncol, -2:1, 1:2))
    allocate(energy_soa%flux%FracRadSwAbsSnowDif(ncol, -2:1, 1:2))
    allocate(energy_soa%flux%RadSwAbsSnowSoilLayer(ncol, -2:1))

    allocate(energy_soa%state%FlagFrozenCanopy(ncol))
    allocate(energy_soa%state%FlagFrozenGround(ncol))
    allocate(energy_soa%state%LeafAreaIndEff(ncol))
    allocate(energy_soa%state%StemAreaIndEff(ncol))
    allocate(energy_soa%state%LeafAreaIndex(ncol))
    allocate(energy_soa%state%StemAreaIndex(ncol))
    allocate(energy_soa%state%VegAreaIndEff(ncol))
    allocate(energy_soa%state%VegFrac(ncol))
    allocate(energy_soa%state%TemperatureGrd(ncol))
    allocate(energy_soa%state%TemperatureCanopy(ncol))
    allocate(energy_soa%state%TemperatureSfc(ncol))
    allocate(energy_soa%state%TemperatureRootZone(ncol))
    allocate(energy_soa%state%PressureVaporRefHeight(ncol))
    allocate(energy_soa%state%SnowAgeFac(ncol))
    allocate(energy_soa%state%SnowAgeNondim(ncol))
    allocate(energy_soa%state%AlbedoSnowPrev(ncol))
    allocate(energy_soa%state%VegAreaProjDir(ncol))
    allocate(energy_soa%state%GapBtwCanopy(ncol))
    allocate(energy_soa%state%GapInCanopy(ncol))
    allocate(energy_soa%state%GapCanopyDif(ncol))
    allocate(energy_soa%state%GapCanopyDir(ncol))
    allocate(energy_soa%state%CanopySunlitFrac(ncol))
    allocate(energy_soa%state%CanopyShadeFrac(ncol))
    allocate(energy_soa%state%LeafAreaIndSunlit(ncol))
    allocate(energy_soa%state%LeafAreaIndShade(ncol))
    allocate(energy_soa%state%VapPresSatCanopy(ncol))
    allocate(energy_soa%state%VapPresSatGrdVeg(ncol))
    allocate(energy_soa%state%VapPresSatGrdBare(ncol))
    allocate(energy_soa%state%VapPresSatCanTempD(ncol))
    allocate(energy_soa%state%VapPresSatGrdVegTempD(ncol))
    allocate(energy_soa%state%VapPresSatGrdBareTempD(ncol))
    allocate(energy_soa%state%PressureVaporCanAir(ncol))
    allocate(energy_soa%state%PressureAtmosCO2(ncol))
    allocate(energy_soa%state%PressureAtmosO2(ncol))
    allocate(energy_soa%state%ResistanceStomataSunlit(ncol))
    allocate(energy_soa%state%ResistanceStomataShade(ncol))
    allocate(energy_soa%state%DensityAirRefHeight(ncol))
    allocate(energy_soa%state%TemperatureCanopyAir(ncol))
    allocate(energy_soa%state%ZeroPlaneDispSfc(ncol))
    allocate(energy_soa%state%ZeroPlaneDispGrd(ncol))
    allocate(energy_soa%state%RoughLenMomGrd(ncol))
    allocate(energy_soa%state%RoughLenMomSfc(ncol))
    allocate(energy_soa%state%RoughLenShCanopy(ncol))
    allocate(energy_soa%state%RoughLenShVegGrd(ncol))
    allocate(energy_soa%state%RoughLenShBareGrd(ncol))
    allocate(energy_soa%state%CanopyHeight(ncol))
    allocate(energy_soa%state%WindSpdCanopyTop(ncol))
    allocate(energy_soa%state%FrictionVelVeg(ncol))
    allocate(energy_soa%state%FrictionVelBare(ncol))
    allocate(energy_soa%state%WindExtCoeffCanopy(ncol))
    allocate(energy_soa%state%MoStabParaUndCan(ncol))
    allocate(energy_soa%state%MoStabParaAbvCan(ncol))
    allocate(energy_soa%state%MoStabParaBare(ncol))
    allocate(energy_soa%state%MoStabParaVeg2m(ncol))
    allocate(energy_soa%state%MoStabParaBare2m(ncol))
    allocate(energy_soa%state%MoLengthUndCan(ncol))
    allocate(energy_soa%state%MoLengthAbvCan(ncol))
    allocate(energy_soa%state%MoLengthBare(ncol))
    allocate(energy_soa%state%MoStabCorrShUndCan(ncol))
    allocate(energy_soa%state%MoStabCorrMomAbvCan(ncol))
    allocate(energy_soa%state%MoStabCorrShAbvCan(ncol))
    allocate(energy_soa%state%MoStabCorrMomVeg2m(ncol))
    allocate(energy_soa%state%MoStabCorrShVeg2m(ncol))
    allocate(energy_soa%state%MoStabCorrShBare(ncol))
    allocate(energy_soa%state%MoStabCorrMomBare(ncol))
    allocate(energy_soa%state%MoStabCorrMomBare2m(ncol))
    allocate(energy_soa%state%MoStabCorrShBare2m(ncol))
    allocate(energy_soa%state%ExchCoeffMomSfc(ncol))
    allocate(energy_soa%state%ExchCoeffMomAbvCan(ncol))
    allocate(energy_soa%state%ExchCoeffMomBare(ncol))
    allocate(energy_soa%state%ExchCoeffShSfc(ncol))
    allocate(energy_soa%state%ExchCoeffShAbvCan(ncol))
    allocate(energy_soa%state%ExchCoeffShBare(ncol))
    allocate(energy_soa%state%ExchCoeffSh2mVegMo(ncol))
    allocate(energy_soa%state%ExchCoeffSh2mBareMo(ncol))
    allocate(energy_soa%state%ExchCoeffSh2mVeg(ncol))
    allocate(energy_soa%state%ExchCoeffLhAbvCan(ncol))
    allocate(energy_soa%state%ExchCoeffLhTransp(ncol))
    allocate(energy_soa%state%ExchCoeffLhEvap(ncol))
    allocate(energy_soa%state%ExchCoeffLhUndCan(ncol))
    allocate(energy_soa%state%ResistanceMomUndCan(ncol))
    allocate(energy_soa%state%ResistanceShUndCan(ncol))
    allocate(energy_soa%state%ResistanceLhUndCan(ncol))
    allocate(energy_soa%state%ResistanceMomAbvCan(ncol))
    allocate(energy_soa%state%ResistanceShAbvCan(ncol))
    allocate(energy_soa%state%ResistanceLhAbvCan(ncol))
    allocate(energy_soa%state%ResistanceMomBareGrd(ncol))
    allocate(energy_soa%state%ResistanceShBareGrd(ncol))
    allocate(energy_soa%state%ResistanceLhBareGrd(ncol))
    allocate(energy_soa%state%ResistanceLeafBoundary(ncol))
    allocate(energy_soa%state%TemperaturePotRefHeight(ncol))
    allocate(energy_soa%state%WindSpdRefHeight(ncol))
    allocate(energy_soa%state%FrictionVelVertVeg(ncol))
    allocate(energy_soa%state%FrictionVelVertBare(ncol))
    allocate(energy_soa%state%EmissivityVeg(ncol))
    allocate(energy_soa%state%EmissivityGrd(ncol))
    allocate(energy_soa%state%ResistanceGrdEvap(ncol))
    allocate(energy_soa%state%PsychConstCanopy(ncol))
    allocate(energy_soa%state%LatHeatVapCanopy(ncol))
    allocate(energy_soa%state%PsychConstGrd(ncol))
    allocate(energy_soa%state%LatHeatVapGrd(ncol))
    allocate(energy_soa%state%RelHumidityGrd(ncol))
    allocate(energy_soa%state%SpecHumiditySfc(ncol))
    allocate(energy_soa%state%SpecHumiditySfcMean(ncol))
    allocate(energy_soa%state%SpecHumidity2mVeg(ncol))
    allocate(energy_soa%state%SpecHumidity2mBare(ncol))
    allocate(energy_soa%state%SpecHumidity2m(ncol))
    allocate(energy_soa%state%TemperatureGrdVeg(ncol))
    allocate(energy_soa%state%TemperatureGrdBare(ncol))
    allocate(energy_soa%state%WindStressEwVeg(ncol))
    allocate(energy_soa%state%WindStressNsVeg(ncol))
    allocate(energy_soa%state%WindStressEwBare(ncol))
    allocate(energy_soa%state%WindStressNsBare(ncol))
    allocate(energy_soa%state%WindStressEwSfc(ncol))
    allocate(energy_soa%state%WindStressNsSfc(ncol))
    allocate(energy_soa%state%TemperatureAir2mVeg(ncol))
    allocate(energy_soa%state%TemperatureAir2mBare(ncol))
    allocate(energy_soa%state%TemperatureAir2m(ncol))
    allocate(energy_soa%state%ExchCoeffShLeaf(ncol))
    allocate(energy_soa%state%ExchCoeffShUndCan(ncol))
    allocate(energy_soa%state%ExchCoeffSh2mBare(ncol))
    allocate(energy_soa%state%RefHeightAboveGrd(ncol))
    allocate(energy_soa%state%CanopyFracSnowBury(ncol))
    allocate(energy_soa%state%DepthSoilTempBotToSno(ncol))
    allocate(energy_soa%state%RoughLenMomSfcToAtm(ncol))
    allocate(energy_soa%state%TemperatureRadSfc(ncol))
    allocate(energy_soa%state%EmissivitySfc(ncol))
    allocate(energy_soa%state%AlbedoSfc(ncol))
    allocate(energy_soa%state%EnergyBalanceError(ncol))
    allocate(energy_soa%state%RadSwBalanceError(ncol))
    allocate(energy_soa%state%TemperatureSoilSnow(ncol, -2:4))
    allocate(energy_soa%state%HeatCapacVolSnow(ncol, -2:0))
    allocate(energy_soa%state%ThermConductSnow(ncol, -2:0))
    allocate(energy_soa%state%HeatCapacVolSoil(ncol, 1:4))
    allocate(energy_soa%state%ThermConductSoil(ncol, 1:4))
    allocate(energy_soa%state%HeatCapacGlaIce(ncol, 1:4))
    allocate(energy_soa%state%ThermConductGlaIce(ncol, 1:4))
    allocate(energy_soa%state%ThermConductSoilSnow(ncol, -2:4))
    allocate(energy_soa%state%HeatCapacSoilSnow(ncol, -2:4))
    allocate(energy_soa%state%PhaseChgFacSoilSnow(ncol, -2:4))
    allocate(energy_soa%state%AlbedoSnowDir(ncol, 1:2))
    allocate(energy_soa%state%AlbedoSnowDif(ncol, 1:2))
    allocate(energy_soa%state%AlbedoSoilDir(ncol, 1:2))
    allocate(energy_soa%state%AlbedoSoilDif(ncol, 1:2))
    allocate(energy_soa%state%AlbedoGrdDir(ncol, 1:2))
    allocate(energy_soa%state%AlbedoGrdDif(ncol, 1:2))
    allocate(energy_soa%state%ReflectanceVeg(ncol, 1:2))
    allocate(energy_soa%state%TransmittanceVeg(ncol, 1:2))
    allocate(energy_soa%state%AlbedoSfcDir(ncol, 1:2))
    allocate(energy_soa%state%AlbedoSfcDif(ncol, 1:2))

    allocate(energy_soa%param%TreeCrownRadius(ncol))
    allocate(energy_soa%param%HeightCanopyTop(ncol))
    allocate(energy_soa%param%HeightCanopyBot(ncol))
    allocate(energy_soa%param%RoughLenMomVeg(ncol))
    allocate(energy_soa%param%TreeDensity(ncol))
    allocate(energy_soa%param%CanopyOrientIndex(ncol))
    allocate(energy_soa%param%UpscatterCoeffSnowDir(ncol))
    allocate(energy_soa%param%UpscatterCoeffSnowDif(ncol))
    allocate(energy_soa%param%SoilHeatCapacity(ncol))
    allocate(energy_soa%param%SnowAgeFacBats(ncol))
    allocate(energy_soa%param%SnowGrowVapFacBats(ncol))
    allocate(energy_soa%param%SnowSootFacBats(ncol))
    allocate(energy_soa%param%SnowGrowFrzFacBats(ncol))
    allocate(energy_soa%param%SolarZenithAdjBats(ncol))
    allocate(energy_soa%param%FreshSnoAlbVisBats(ncol))
    allocate(energy_soa%param%FreshSnoAlbNirBats(ncol))
    allocate(energy_soa%param%SnoAgeFacDifVisBats(ncol))
    allocate(energy_soa%param%SnoAgeFacDifNirBats(ncol))
    allocate(energy_soa%param%SzaFacDirVisBats(ncol))
    allocate(energy_soa%param%SzaFacDirNirBats(ncol))
    allocate(energy_soa%param%SnowAlbRefClass(ncol))
    allocate(energy_soa%param%SnowAgeFacClass(ncol))
    allocate(energy_soa%param%SnowAlbFreshClass(ncol))
    allocate(energy_soa%param%ConductanceLeafMin(ncol))
    allocate(energy_soa%param%Co2MmConst25C(ncol))
    allocate(energy_soa%param%O2MmConst25C(ncol))
    allocate(energy_soa%param%Co2MmConstQ10(ncol))
    allocate(energy_soa%param%O2MmConstQ10(ncol))
    allocate(energy_soa%param%RadiationStressFac(ncol))
    allocate(energy_soa%param%ResistanceStomataMin(ncol))
    allocate(energy_soa%param%ResistanceStomataMax(ncol))
    allocate(energy_soa%param%AirTempOptimTransp(ncol))
    allocate(energy_soa%param%VaporPresDeficitFac(ncol))
    allocate(energy_soa%param%LeafDimLength(ncol))
    allocate(energy_soa%param%ZilitinkevichCoeff(ncol))
    allocate(energy_soa%param%EmissivitySnow(ncol))
    allocate(energy_soa%param%CanopyWindExtFac(ncol))
    allocate(energy_soa%param%RoughLenMomSnow(ncol))
    allocate(energy_soa%param%RoughLenMomSoil(ncol))
    allocate(energy_soa%param%RoughLenMomLake(ncol))
    allocate(energy_soa%param%EmissivityIceSfc(ncol))
    allocate(energy_soa%param%ResistanceSoilExp(ncol))
    allocate(energy_soa%param%ResistanceSnowSfc(ncol))
    allocate(energy_soa%param%VegFracGreen(ncol))
    allocate(energy_soa%param%VegFracAnnMax(ncol))
    allocate(energy_soa%param%HeatCapacCanFac(ncol))
    allocate(energy_soa%param%LeafAreaIndexMon(ncol, 1:12))
    allocate(energy_soa%param%StemAreaIndexMon(ncol, 1:12))
    allocate(energy_soa%param%SoilQuartzFrac(ncol, 1:4))
    allocate(energy_soa%param%AlbedoSoilSat(ncol, 1:2))
    allocate(energy_soa%param%AlbedoSoilDry(ncol, 1:2))
    allocate(energy_soa%param%AlbedoLakeFrz(ncol, 1:2))
    allocate(energy_soa%param%ScatterCoeffSnow(ncol, 1:2))
    allocate(energy_soa%param%ReflectanceLeaf(ncol, 1:2))
    allocate(energy_soa%param%ReflectanceStem(ncol, 1:2))
    allocate(energy_soa%param%TransmittanceLeaf(ncol, 1:2))
    allocate(energy_soa%param%TransmittanceStem(ncol, 1:2))
    allocate(energy_soa%param%EmissivitySoilLake(ncol, 1:2))
    allocate(energy_soa%param%AlbedoLandIce(ncol, 1:2))
    allocate(energy_soa%param%RadSwWgtDir(ncol, 1:1))
    allocate(energy_soa%param%RadSwWgtDif(ncol, 1:1))
    allocate(energy_soa%param%SsAlbSnwRadDir(ncol, 1:1, 1:1))
    allocate(energy_soa%param%AsyPrmSnwRadDir(ncol, 1:1, 1:1))
    allocate(energy_soa%param%ExtCffMassSnwRadDir(ncol, 1:1, 1:1))
    allocate(energy_soa%param%SsAlbSnwRadDif(ncol, 1:1, 1:1))
    allocate(energy_soa%param%AsyPrmSnwRadDif(ncol, 1:1, 1:1))
    allocate(energy_soa%param%ExtCffMassSnwRadDif(ncol, 1:1, 1:1))
    allocate(energy_soa%param%SsAlbBCphi(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmBCphi(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassBCphi(ncol, 1:1))
    allocate(energy_soa%param%SsAlbBCpho(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmBCpho(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassBCpho(ncol, 1:1))
    allocate(energy_soa%param%SsAlbOCphi(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmOCphi(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassOCphi(ncol, 1:1))
    allocate(energy_soa%param%SsAlbOCpho(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmOCpho(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassOCpho(ncol, 1:1))
    allocate(energy_soa%param%SsAlbDustB1(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmDustB1(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassDustB1(ncol, 1:1))
    allocate(energy_soa%param%SsAlbDustB2(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmDustB2(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassDustB2(ncol, 1:1))
    allocate(energy_soa%param%SsAlbDustB3(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmDustB3(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassDustB3(ncol, 1:1))
    allocate(energy_soa%param%SsAlbDustB4(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmDustB4(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassDustB4(ncol, 1:1))
    allocate(energy_soa%param%SsAlbDustB5(ncol, 1:1))
    allocate(energy_soa%param%AsyPrmDustB5(ncol, 1:1))
    allocate(energy_soa%param%ExtCffMassDustB5(ncol, 1:1))

    allocate(biochem_soa%flux%PhotosynTotal(ncol))
    allocate(biochem_soa%flux%PhotosynLeafSunlit(ncol))
    allocate(biochem_soa%flux%PhotosynLeafShade(ncol))
    allocate(biochem_soa%flux%PhotosynCrop(ncol))
    allocate(biochem_soa%flux%GrossPriProduction(ncol))
    allocate(biochem_soa%flux%NetEcoExchange(ncol))
    allocate(biochem_soa%flux%NetPriProductionTot(ncol))
    allocate(biochem_soa%flux%NetPriProductionLeaf(ncol))
    allocate(biochem_soa%flux%NetPriProductionRoot(ncol))
    allocate(biochem_soa%flux%NetPriProductionWood(ncol))
    allocate(biochem_soa%flux%NetPriProductionStem(ncol))
    allocate(biochem_soa%flux%NetPriProductionGrain(ncol))
    allocate(biochem_soa%flux%RespirationPlantTot(ncol))
    allocate(biochem_soa%flux%RespirationSoilOrg(ncol))
    allocate(biochem_soa%flux%CarbonToAtmos(ncol))
    allocate(biochem_soa%flux%GrowthRespLeaf(ncol))
    allocate(biochem_soa%flux%GrowthRespRoot(ncol))
    allocate(biochem_soa%flux%GrowthRespWood(ncol))
    allocate(biochem_soa%flux%GrowthRespStem(ncol))
    allocate(biochem_soa%flux%GrowthRespGrain(ncol))
    allocate(biochem_soa%flux%LeafMassMaxChg(ncol))
    allocate(biochem_soa%flux%StemMassMaxChg(ncol))
    allocate(biochem_soa%flux%CarbonDecayToStable(ncol))
    allocate(biochem_soa%flux%RespirationLeaf(ncol))
    allocate(biochem_soa%flux%RespirationStem(ncol))
    allocate(biochem_soa%flux%RespirationWood(ncol))
    allocate(biochem_soa%flux%RespirationLeafMaint(ncol))
    allocate(biochem_soa%flux%RespirationRoot(ncol))
    allocate(biochem_soa%flux%RespirationSoil(ncol))
    allocate(biochem_soa%flux%RespirationGrain(ncol))
    allocate(biochem_soa%flux%ConvRootToGrain(ncol))
    allocate(biochem_soa%flux%ConvStemToGrain(ncol))
    allocate(biochem_soa%flux%ConvLeafToGrain(ncol))
    allocate(biochem_soa%flux%TurnoverLeaf(ncol))
    allocate(biochem_soa%flux%TurnoverStem(ncol))
    allocate(biochem_soa%flux%TurnoverWood(ncol))
    allocate(biochem_soa%flux%TurnoverRoot(ncol))
    allocate(biochem_soa%flux%TurnoverGrain(ncol))
    allocate(biochem_soa%flux%DeathLeaf(ncol))
    allocate(biochem_soa%flux%DeathStem(ncol))
    allocate(biochem_soa%flux%CarbonAssim(ncol))
    allocate(biochem_soa%flux%CarbohydrAssim(ncol))

    allocate(biochem_soa%state%PlantGrowStage(ncol))
    allocate(biochem_soa%state%IndexPlanting(ncol))
    allocate(biochem_soa%state%IndexHarvest(ncol))
    allocate(biochem_soa%state%IndexGrowSeason(ncol))
    allocate(biochem_soa%state%NitrogenConcFoliage(ncol))
    allocate(biochem_soa%state%LeafMass(ncol))
    allocate(biochem_soa%state%RootMass(ncol))
    allocate(biochem_soa%state%StemMass(ncol))
    allocate(biochem_soa%state%WoodMass(ncol))
    allocate(biochem_soa%state%GrainMass(ncol))
    allocate(biochem_soa%state%CarbonMassDeepSoil(ncol))
    allocate(biochem_soa%state%CarbonMassShallowSoil(ncol))
    allocate(biochem_soa%state%CarbonMassSoilTot(ncol))
    allocate(biochem_soa%state%CarbonMassLiveTot(ncol))
    allocate(biochem_soa%state%LeafAreaPerMass(ncol))
    allocate(biochem_soa%state%StemAreaPerMass(ncol))
    allocate(biochem_soa%state%LeafMassMin(ncol))
    allocate(biochem_soa%state%StemMassMin(ncol))
    allocate(biochem_soa%state%CarbonFracToLeaf(ncol))
    allocate(biochem_soa%state%CarbonFracToRoot(ncol))
    allocate(biochem_soa%state%CarbonFracToWood(ncol))
    allocate(biochem_soa%state%CarbonFracToStem(ncol))
    allocate(biochem_soa%state%WoodCarbonFrac(ncol))
    allocate(biochem_soa%state%CarbonFracToWoodRoot(ncol))
    allocate(biochem_soa%state%MicroRespFactorSoilWater(ncol))
    allocate(biochem_soa%state%MicroRespFactorSoilTemp(ncol))
    allocate(biochem_soa%state%RespFacNitrogenFoliage(ncol))
    allocate(biochem_soa%state%RespFacTemperature(ncol))
    allocate(biochem_soa%state%RespReductionFac(ncol))
    allocate(biochem_soa%state%GrowDegreeDay(ncol))

    allocate(biochem_soa%param%DatePlanting(ncol))
    allocate(biochem_soa%param%DateHarvest(ncol))
    allocate(biochem_soa%param%QuantumEfficiency25C(ncol))
    allocate(biochem_soa%param%CarboxylRateMax25C(ncol))
    allocate(biochem_soa%param%CarboxylRateMaxQ10(ncol))
    allocate(biochem_soa%param%PhotosynPathC3(ncol))
    allocate(biochem_soa%param%SlopeConductToPhotosyn(ncol))
    allocate(biochem_soa%param%TemperatureMinPhotosyn(ncol))
    allocate(biochem_soa%param%LeafAreaPerMass1side(ncol))
    allocate(biochem_soa%param%NitrogenConcFoliageMax(ncol))
    allocate(biochem_soa%param%WoodToRootRatio(ncol))
    allocate(biochem_soa%param%WoodPoolIndex(ncol))
    allocate(biochem_soa%param%TurnoverCoeffLeafVeg(ncol))
    allocate(biochem_soa%param%LeafDeathWaterCoeffVeg(ncol))
    allocate(biochem_soa%param%LeafDeathTempCoeffVeg(ncol))
    allocate(biochem_soa%param%MicroRespCoeff(ncol))
    allocate(biochem_soa%param%RespMaintQ10(ncol))
    allocate(biochem_soa%param%RespMaintLeaf25C(ncol))
    allocate(biochem_soa%param%RespMaintStem25C(ncol))
    allocate(biochem_soa%param%RespMaintRoot25C(ncol))
    allocate(biochem_soa%param%RespMaintGrain25C(ncol))
    allocate(biochem_soa%param%GrowthRespFrac(ncol))
    allocate(biochem_soa%param%TemperaureLeafFreeze(ncol))
    allocate(biochem_soa%param%LeafAreaPerBiomass(ncol))
    allocate(biochem_soa%param%TempBaseGrowDegDay(ncol))
    allocate(biochem_soa%param%TempMaxGrowDegDay(ncol))
    allocate(biochem_soa%param%GrowDegDayEmerg(ncol))
    allocate(biochem_soa%param%GrowDegDayInitVeg(ncol))
    allocate(biochem_soa%param%GrowDegDayPostVeg(ncol))
    allocate(biochem_soa%param%GrowDegDayInitReprod(ncol))
    allocate(biochem_soa%param%GrowDegDayMature(ncol))
    allocate(biochem_soa%param%PhotosynRadFrac(ncol))
    allocate(biochem_soa%param%TempMinCarbonAssim(ncol))
    allocate(biochem_soa%param%TempMaxCarbonAssim(ncol))
    allocate(biochem_soa%param%TempMaxCarbonAssimMax(ncol))
    allocate(biochem_soa%param%CarbonAssimRefMax(ncol))
    allocate(biochem_soa%param%LightExtCoeff(ncol))
    allocate(biochem_soa%param%LightUseEfficiency(ncol))
    allocate(biochem_soa%param%CarbonAssimReducFac(ncol))
    allocate(biochem_soa%param%StemAreaIndexMin(ncol))
    allocate(biochem_soa%param%WoodAllocFac(ncol))
    allocate(biochem_soa%param%WaterStressCoeff(ncol))
    allocate(biochem_soa%param%LeafAreaIndexMin(ncol))
    allocate(biochem_soa%param%TurnoverCoeffRootVeg(ncol))
    allocate(biochem_soa%param%WoodRespCoeff(ncol))
    allocate(biochem_soa%param%LeafDeathTempCoeffCrop(ncol, 1:8))
    allocate(biochem_soa%param%LeafDeathWaterCoeffCrop(ncol, 1:8))
    allocate(biochem_soa%param%CarbohydrLeafToGrain(ncol, 1:8))
    allocate(biochem_soa%param%CarbohydrStemToGrain(ncol, 1:8))
    allocate(biochem_soa%param%CarbohydrRootToGrain(ncol, 1:8))
    allocate(biochem_soa%param%CarbohydrFracToLeaf(ncol, 1:8))
    allocate(biochem_soa%param%CarbohydrFracToStem(ncol, 1:8))
    allocate(biochem_soa%param%CarbohydrFracToRoot(ncol, 1:8))
    allocate(biochem_soa%param%CarbohydrFracToGrain(ncol, 1:8))
    allocate(biochem_soa%param%TurnoverCoeffLeafCrop(ncol, 1:8))
    allocate(biochem_soa%param%TurnoverCoeffStemCrop(ncol, 1:8))
    allocate(biochem_soa%param%TurnoverCoeffRootCrop(ncol, 1:8))

    call WaterSoaAllocate(ncol)

    ! The `!$acc declare create(...)` device copies were made at program start, when every
    ! allocatable component was still unallocated. Without refreshing the device descriptors
    ! here, a kernel dereferences null device pointers (CUDA_ERROR_ILLEGAL_ADDRESS).
    !$acc update device(forcing_soa)
    !$acc update device(config_soa)
    !$acc update device(energy_soa)
    !$acc update device(biochem_soa)

  end subroutine SoaAllocateAll

  subroutine SoaDeallocateAll()

    if (allocated(forcing_soa%SpecHumidityRefHeight)) then
      deallocate(forcing_soa%SpecHumidityRefHeight)
    end if
    if (allocated(forcing_soa%TemperatureAirRefHeight)) then
      deallocate(forcing_soa%TemperatureAirRefHeight)
    end if
    if (allocated(forcing_soa%WindEastwardRefHeight)) then
      deallocate(forcing_soa%WindEastwardRefHeight)
    end if
    if (allocated(forcing_soa%WindNorthwardRefHeight)) then
      deallocate(forcing_soa%WindNorthwardRefHeight)
    end if
    if (allocated(forcing_soa%RadSwDownRefHeight)) then
      deallocate(forcing_soa%RadSwDownRefHeight)
    end if
    if (allocated(forcing_soa%RadLwDownRefHeight)) then
      deallocate(forcing_soa%RadLwDownRefHeight)
    end if
    if (allocated(forcing_soa%PressureAirRefHeight)) then
      deallocate(forcing_soa%PressureAirRefHeight)
    end if
    if (allocated(forcing_soa%PressureAirSurface)) then
      deallocate(forcing_soa%PressureAirSurface)
    end if
    if (allocated(forcing_soa%PrecipConvRefHeight)) then
      deallocate(forcing_soa%PrecipConvRefHeight)
    end if
    if (allocated(forcing_soa%PrecipNonConvRefHeight)) then
      deallocate(forcing_soa%PrecipNonConvRefHeight)
    end if
    if (allocated(forcing_soa%PrecipShConvRefHeight)) then
      deallocate(forcing_soa%PrecipShConvRefHeight)
    end if
    if (allocated(forcing_soa%PrecipSnowRefHeight)) then
      deallocate(forcing_soa%PrecipSnowRefHeight)
    end if
    if (allocated(forcing_soa%PrecipGraupelRefHeight)) then
      deallocate(forcing_soa%PrecipGraupelRefHeight)
    end if
    if (allocated(forcing_soa%PrecipHailRefHeight)) then
      deallocate(forcing_soa%PrecipHailRefHeight)
    end if
    if (allocated(forcing_soa%TemperatureSoilBottom)) then
      deallocate(forcing_soa%TemperatureSoilBottom)
    end if
    if (allocated(forcing_soa%DepBChydropho)) then
      deallocate(forcing_soa%DepBChydropho)
    end if
    if (allocated(forcing_soa%DepBChydrophi)) then
      deallocate(forcing_soa%DepBChydrophi)
    end if
    if (allocated(forcing_soa%DepOChydropho)) then
      deallocate(forcing_soa%DepOChydropho)
    end if
    if (allocated(forcing_soa%DepOChydrophi)) then
      deallocate(forcing_soa%DepOChydrophi)
    end if
    if (allocated(forcing_soa%DepDust1)) then
      deallocate(forcing_soa%DepDust1)
    end if
    if (allocated(forcing_soa%DepDust2)) then
      deallocate(forcing_soa%DepDust2)
    end if
    if (allocated(forcing_soa%DepDust3)) then
      deallocate(forcing_soa%DepDust3)
    end if
    if (allocated(forcing_soa%DepDust4)) then
      deallocate(forcing_soa%DepDust4)
    end if
    if (allocated(forcing_soa%DepDust5)) then
      deallocate(forcing_soa%DepDust5)
    end if
    if (allocated(forcing_soa%RadSwVisFrac)) then
      deallocate(forcing_soa%RadSwVisFrac)
    end if
    if (allocated(forcing_soa%RadSwDirFrac)) then
      deallocate(forcing_soa%RadSwDirFrac)
    end if

    if (allocated(config_soa%nmlist%OptDynamicVeg)) then
      deallocate(config_soa%nmlist%OptDynamicVeg)
    end if
    if (allocated(config_soa%nmlist%OptRainSnowPartition)) then
      deallocate(config_soa%nmlist%OptRainSnowPartition)
    end if
    if (allocated(config_soa%nmlist%OptSoilWaterTranspiration)) then
      deallocate(config_soa%nmlist%OptSoilWaterTranspiration)
    end if
    if (allocated(config_soa%nmlist%OptGroundResistanceEvap)) then
      deallocate(config_soa%nmlist%OptGroundResistanceEvap)
    end if
    if (allocated(config_soa%nmlist%OptSurfaceDrag)) then
      deallocate(config_soa%nmlist%OptSurfaceDrag)
    end if
    if (allocated(config_soa%nmlist%OptStomataResistance)) then
      deallocate(config_soa%nmlist%OptStomataResistance)
    end if
    if (allocated(config_soa%nmlist%OptSnowAlbedo)) then
      deallocate(config_soa%nmlist%OptSnowAlbedo)
    end if
    if (allocated(config_soa%nmlist%OptCanopyRadiationTransfer)) then
      deallocate(config_soa%nmlist%OptCanopyRadiationTransfer)
    end if
    if (allocated(config_soa%nmlist%OptSnowSoilTempTime)) then
      deallocate(config_soa%nmlist%OptSnowSoilTempTime)
    end if
    if (allocated(config_soa%nmlist%OptSnowThermConduct)) then
      deallocate(config_soa%nmlist%OptSnowThermConduct)
    end if
    if (allocated(config_soa%nmlist%OptSoilTemperatureBottom)) then
      deallocate(config_soa%nmlist%OptSoilTemperatureBottom)
    end if
    if (allocated(config_soa%nmlist%OptSoilSupercoolWater)) then
      deallocate(config_soa%nmlist%OptSoilSupercoolWater)
    end if
    if (allocated(config_soa%nmlist%OptRunoffSurface)) then
      deallocate(config_soa%nmlist%OptRunoffSurface)
    end if
    if (allocated(config_soa%nmlist%OptRunoffSubsurface)) then
      deallocate(config_soa%nmlist%OptRunoffSubsurface)
    end if
    if (allocated(config_soa%nmlist%OptSoilPermeabilityFrozen)) then
      deallocate(config_soa%nmlist%OptSoilPermeabilityFrozen)
    end if
    if (allocated(config_soa%nmlist%OptDynVicInfiltration)) then
      deallocate(config_soa%nmlist%OptDynVicInfiltration)
    end if
    if (allocated(config_soa%nmlist%OptTileDrainage)) then
      deallocate(config_soa%nmlist%OptTileDrainage)
    end if
    if (allocated(config_soa%nmlist%OptIrrigation)) then
      deallocate(config_soa%nmlist%OptIrrigation)
    end if
    if (allocated(config_soa%nmlist%OptIrrigationMethod)) then
      deallocate(config_soa%nmlist%OptIrrigationMethod)
    end if
    if (allocated(config_soa%nmlist%OptCropModel)) then
      deallocate(config_soa%nmlist%OptCropModel)
    end if
    if (allocated(config_soa%nmlist%OptSoilProperty)) then
      deallocate(config_soa%nmlist%OptSoilProperty)
    end if
    if (allocated(config_soa%nmlist%OptPedotransfer)) then
      deallocate(config_soa%nmlist%OptPedotransfer)
    end if
    if (allocated(config_soa%nmlist%OptGlacierTreatment)) then
      deallocate(config_soa%nmlist%OptGlacierTreatment)
    end if
    if (allocated(config_soa%nmlist%OptSnowCompaction)) then
      deallocate(config_soa%nmlist%OptSnowCompaction)
    end if
    if (allocated(config_soa%nmlist%OptSnowCoverGround)) then
      deallocate(config_soa%nmlist%OptSnowCoverGround)
    end if
    if (allocated(config_soa%nmlist%OptWetlandModel)) then
      deallocate(config_soa%nmlist%OptWetlandModel)
    end if
    if (allocated(config_soa%nmlist%OptSnicarSnowShape)) then
      deallocate(config_soa%nmlist%OptSnicarSnowShape)
    end if
    if (allocated(config_soa%nmlist%OptSnicarRTSolver)) then
      deallocate(config_soa%nmlist%OptSnicarRTSolver)
    end if
    if (allocated(config_soa%nmlist%OptSnicarBandNum)) then
      deallocate(config_soa%nmlist%OptSnicarBandNum)
    end if
    if (allocated(config_soa%nmlist%OptSnicarSolarSpec)) then
      deallocate(config_soa%nmlist%OptSnicarSolarSpec)
    end if
    if (allocated(config_soa%nmlist%OptSnicarSnwOptic)) then
      deallocate(config_soa%nmlist%OptSnicarSnwOptic)
    end if
    if (allocated(config_soa%nmlist%OptSnicarDustOptic)) then
      deallocate(config_soa%nmlist%OptSnicarDustOptic)
    end if
    if (allocated(config_soa%nmlist%FlagSnicarSnowBCIntmix)) then
      deallocate(config_soa%nmlist%FlagSnicarSnowBCIntmix)
    end if
    if (allocated(config_soa%nmlist%FlagSnicarSnowDustIntmix)) then
      deallocate(config_soa%nmlist%FlagSnicarSnowDustIntmix)
    end if
    if (allocated(config_soa%nmlist%FlagSnicarUseAerosol)) then
      deallocate(config_soa%nmlist%FlagSnicarUseAerosol)
    end if
    if (allocated(config_soa%nmlist%FlagSnicarUseOC)) then
      deallocate(config_soa%nmlist%FlagSnicarUseOC)
    end if
    if (allocated(config_soa%nmlist%FlagSnicarAerosolReadTable)) then
      deallocate(config_soa%nmlist%FlagSnicarAerosolReadTable)
    end if

    if (allocated(config_soa%domain%LandUseDataName)) then
      deallocate(config_soa%domain%LandUseDataName)
    end if
    if (allocated(config_soa%domain%FlagUrban)) then
      deallocate(config_soa%domain%FlagUrban)
    end if
    if (allocated(config_soa%domain%FlagCropland)) then
      deallocate(config_soa%domain%FlagCropland)
    end if
    if (allocated(config_soa%domain%FlagWetland)) then
      deallocate(config_soa%domain%FlagWetland)
    end if
    if (allocated(config_soa%domain%FlagDynamicCrop)) then
      deallocate(config_soa%domain%FlagDynamicCrop)
    end if
    if (allocated(config_soa%domain%FlagDynamicVeg)) then
      deallocate(config_soa%domain%FlagDynamicVeg)
    end if
    if (allocated(config_soa%domain%FlagSoilProcess)) then
      deallocate(config_soa%domain%FlagSoilProcess)
    end if
    if (allocated(config_soa%domain%ColumnIndex)) then
      deallocate(config_soa%domain%ColumnIndex)
    end if
    if (allocated(config_soa%domain%VegType)) then
      deallocate(config_soa%domain%VegType)
    end if
    if (allocated(config_soa%domain%CropType)) then
      deallocate(config_soa%domain%CropType)
    end if
    if (allocated(config_soa%domain%NumSoilLayer)) then
      deallocate(config_soa%domain%NumSoilLayer)
    end if
    if (allocated(config_soa%domain%NumSnowLayerMax)) then
      deallocate(config_soa%domain%NumSnowLayerMax)
    end if
    if (allocated(config_soa%domain%NumSnowLayerNeg)) then
      deallocate(config_soa%domain%NumSnowLayerNeg)
    end if
    if (allocated(config_soa%domain%SurfaceType)) then
      deallocate(config_soa%domain%SurfaceType)
    end if
    if (allocated(config_soa%domain%NumSwRadBand)) then
      deallocate(config_soa%domain%NumSwRadBand)
    end if
    if (allocated(config_soa%domain%SoilColor)) then
      deallocate(config_soa%domain%SoilColor)
    end if
    if (allocated(config_soa%domain%IndicatorIceSfc)) then
      deallocate(config_soa%domain%IndicatorIceSfc)
    end if
    if (allocated(config_soa%domain%IndexWaterPoint)) then
      deallocate(config_soa%domain%IndexWaterPoint)
    end if
    if (allocated(config_soa%domain%IndexBarrenPoint)) then
      deallocate(config_soa%domain%IndexBarrenPoint)
    end if
    if (allocated(config_soa%domain%IndexIcePoint)) then
      deallocate(config_soa%domain%IndexIcePoint)
    end if
    if (allocated(config_soa%domain%IndexCropPoint)) then
      deallocate(config_soa%domain%IndexCropPoint)
    end if
    if (allocated(config_soa%domain%IndexEBLForest)) then
      deallocate(config_soa%domain%IndexEBLForest)
    end if
    if (allocated(config_soa%domain%NumCropGrowStage)) then
      deallocate(config_soa%domain%NumCropGrowStage)
    end if
    if (allocated(config_soa%domain%NumDayInYear)) then
      deallocate(config_soa%domain%NumDayInYear)
    end if
    if (allocated(config_soa%domain%RunoffSlopeType)) then
      deallocate(config_soa%domain%RunoffSlopeType)
    end if
    if (allocated(config_soa%domain%NumSoilTimeStep)) then
      deallocate(config_soa%domain%NumSoilTimeStep)
    end if
    if (allocated(config_soa%domain%NumTempSnwAgeSnicar)) then
      deallocate(config_soa%domain%NumTempSnwAgeSnicar)
    end if
    if (allocated(config_soa%domain%NumTempGradSnwAgeSnicar)) then
      deallocate(config_soa%domain%NumTempGradSnwAgeSnicar)
    end if
    if (allocated(config_soa%domain%NumDensitySnwAgeSnicar)) then
      deallocate(config_soa%domain%NumDensitySnwAgeSnicar)
    end if
    if (allocated(config_soa%domain%NumSnicarRadBand)) then
      deallocate(config_soa%domain%NumSnicarRadBand)
    end if
    if (allocated(config_soa%domain%NumRadiusSnwMieSnicar)) then
      deallocate(config_soa%domain%NumRadiusSnwMieSnicar)
    end if
    if (allocated(config_soa%domain%MainTimeStep)) then
      deallocate(config_soa%domain%MainTimeStep)
    end if
    if (allocated(config_soa%domain%SoilTimeStep)) then
      deallocate(config_soa%domain%SoilTimeStep)
    end if
    if (allocated(config_soa%domain%GridSize)) then
      deallocate(config_soa%domain%GridSize)
    end if
    if (allocated(config_soa%domain%DayJulianInYear)) then
      deallocate(config_soa%domain%DayJulianInYear)
    end if
    if (allocated(config_soa%domain%CosSolarZenithAngle)) then
      deallocate(config_soa%domain%CosSolarZenithAngle)
    end if
    if (allocated(config_soa%domain%RefHeightAboveSfc)) then
      deallocate(config_soa%domain%RefHeightAboveSfc)
    end if
    if (allocated(config_soa%domain%ThicknessAtmosBotLayer)) then
      deallocate(config_soa%domain%ThicknessAtmosBotLayer)
    end if
    if (allocated(config_soa%domain%Latitude)) then
      deallocate(config_soa%domain%Latitude)
    end if
    if (allocated(config_soa%domain%DepthSoilTempBottom)) then
      deallocate(config_soa%domain%DepthSoilTempBottom)
    end if
    if (allocated(config_soa%domain%SoilType)) then
      deallocate(config_soa%domain%SoilType)
    end if
    if (allocated(config_soa%domain%DepthSoilLayer)) then
      deallocate(config_soa%domain%DepthSoilLayer)
    end if
    if (allocated(config_soa%domain%ThicknessSnowSoilLayer)) then
      deallocate(config_soa%domain%ThicknessSnowSoilLayer)
    end if
    if (allocated(config_soa%domain%DepthSnowSoilLayer)) then
      deallocate(config_soa%domain%DepthSnowSoilLayer)
    end if
    if (allocated(config_soa%domain%ThicknessSoilLayer)) then
      deallocate(config_soa%domain%ThicknessSoilLayer)
    end if

    if (allocated(energy_soa%flux%HeatLatentCanopy)) then
      deallocate(energy_soa%flux%HeatLatentCanopy)
    end if
    if (allocated(energy_soa%flux%HeatLatentTransp)) then
      deallocate(energy_soa%flux%HeatLatentTransp)
    end if
    if (allocated(energy_soa%flux%HeatLatentGrd)) then
      deallocate(energy_soa%flux%HeatLatentGrd)
    end if
    if (allocated(energy_soa%flux%HeatLatentIrriEvap)) then
      deallocate(energy_soa%flux%HeatLatentIrriEvap)
    end if
    if (allocated(energy_soa%flux%HeatPrecipAdvCanopy)) then
      deallocate(energy_soa%flux%HeatPrecipAdvCanopy)
    end if
    if (allocated(energy_soa%flux%HeatPrecipAdvVegGrd)) then
      deallocate(energy_soa%flux%HeatPrecipAdvVegGrd)
    end if
    if (allocated(energy_soa%flux%HeatPrecipAdvBareGrd)) then
      deallocate(energy_soa%flux%HeatPrecipAdvBareGrd)
    end if
    if (allocated(energy_soa%flux%HeatPrecipAdvSfc)) then
      deallocate(energy_soa%flux%HeatPrecipAdvSfc)
    end if
    if (allocated(energy_soa%flux%HeatSensibleCanopy)) then
      deallocate(energy_soa%flux%HeatSensibleCanopy)
    end if
    if (allocated(energy_soa%flux%HeatLatentCanEvap)) then
      deallocate(energy_soa%flux%HeatLatentCanEvap)
    end if
    if (allocated(energy_soa%flux%HeatSensibleVegGrd)) then
      deallocate(energy_soa%flux%HeatSensibleVegGrd)
    end if
    if (allocated(energy_soa%flux%HeatSensibleSfc)) then
      deallocate(energy_soa%flux%HeatSensibleSfc)
    end if
    if (allocated(energy_soa%flux%HeatLatentVegGrd)) then
      deallocate(energy_soa%flux%HeatLatentVegGrd)
    end if
    if (allocated(energy_soa%flux%HeatLatentCanTransp)) then
      deallocate(energy_soa%flux%HeatLatentCanTransp)
    end if
    if (allocated(energy_soa%flux%HeatGroundVegGrd)) then
      deallocate(energy_soa%flux%HeatGroundVegGrd)
    end if
    if (allocated(energy_soa%flux%HeatSensibleBareGrd)) then
      deallocate(energy_soa%flux%HeatSensibleBareGrd)
    end if
    if (allocated(energy_soa%flux%HeatLatentBareGrd)) then
      deallocate(energy_soa%flux%HeatLatentBareGrd)
    end if
    if (allocated(energy_soa%flux%HeatGroundBareGrd)) then
      deallocate(energy_soa%flux%HeatGroundBareGrd)
    end if
    if (allocated(energy_soa%flux%HeatGroundTot)) then
      deallocate(energy_soa%flux%HeatGroundTot)
    end if
    if (allocated(energy_soa%flux%HeatGroundTotMean)) then
      deallocate(energy_soa%flux%HeatGroundTotMean)
    end if
    if (allocated(energy_soa%flux%HeatFromSoilBot)) then
      deallocate(energy_soa%flux%HeatFromSoilBot)
    end if
    if (allocated(energy_soa%flux%HeatCanStorageChg)) then
      deallocate(energy_soa%flux%HeatCanStorageChg)
    end if
    if (allocated(energy_soa%flux%HeatGroundTotAcc)) then
      deallocate(energy_soa%flux%HeatGroundTotAcc)
    end if
    if (allocated(energy_soa%flux%RadPhotoActAbsSunlit)) then
      deallocate(energy_soa%flux%RadPhotoActAbsSunlit)
    end if
    if (allocated(energy_soa%flux%RadPhotoActAbsShade)) then
      deallocate(energy_soa%flux%RadPhotoActAbsShade)
    end if
    if (allocated(energy_soa%flux%RadSwAbsVeg)) then
      deallocate(energy_soa%flux%RadSwAbsVeg)
    end if
    if (allocated(energy_soa%flux%RadSwAbsGrd)) then
      deallocate(energy_soa%flux%RadSwAbsGrd)
    end if
    if (allocated(energy_soa%flux%RadSwAbsSfc)) then
      deallocate(energy_soa%flux%RadSwAbsSfc)
    end if
    if (allocated(energy_soa%flux%RadSwReflSfc)) then
      deallocate(energy_soa%flux%RadSwReflSfc)
    end if
    if (allocated(energy_soa%flux%RadSwReflVeg)) then
      deallocate(energy_soa%flux%RadSwReflVeg)
    end if
    if (allocated(energy_soa%flux%RadSwReflGrd)) then
      deallocate(energy_soa%flux%RadSwReflGrd)
    end if
    if (allocated(energy_soa%flux%RadLwNetCanopy)) then
      deallocate(energy_soa%flux%RadLwNetCanopy)
    end if
    if (allocated(energy_soa%flux%RadLwNetSfc)) then
      deallocate(energy_soa%flux%RadLwNetSfc)
    end if
    if (allocated(energy_soa%flux%RadPhotoActAbsCan)) then
      deallocate(energy_soa%flux%RadPhotoActAbsCan)
    end if
    if (allocated(energy_soa%flux%RadLwEmitSfc)) then
      deallocate(energy_soa%flux%RadLwEmitSfc)
    end if
    if (allocated(energy_soa%flux%RadLwNetVegGrd)) then
      deallocate(energy_soa%flux%RadLwNetVegGrd)
    end if
    if (allocated(energy_soa%flux%RadLwNetBareGrd)) then
      deallocate(energy_soa%flux%RadLwNetBareGrd)
    end if
    if (allocated(energy_soa%flux%RadSwAbsVegDir)) then
      deallocate(energy_soa%flux%RadSwAbsVegDir)
    end if
    if (allocated(energy_soa%flux%RadSwAbsVegDif)) then
      deallocate(energy_soa%flux%RadSwAbsVegDif)
    end if
    if (allocated(energy_soa%flux%RadSwDirTranGrdDir)) then
      deallocate(energy_soa%flux%RadSwDirTranGrdDir)
    end if
    if (allocated(energy_soa%flux%RadSwDirTranGrdDif)) then
      deallocate(energy_soa%flux%RadSwDirTranGrdDif)
    end if
    if (allocated(energy_soa%flux%RadSwDifTranGrdDir)) then
      deallocate(energy_soa%flux%RadSwDifTranGrdDir)
    end if
    if (allocated(energy_soa%flux%RadSwDifTranGrdDif)) then
      deallocate(energy_soa%flux%RadSwDifTranGrdDif)
    end if
    if (allocated(energy_soa%flux%RadSwReflVegDir)) then
      deallocate(energy_soa%flux%RadSwReflVegDir)
    end if
    if (allocated(energy_soa%flux%RadSwReflVegDif)) then
      deallocate(energy_soa%flux%RadSwReflVegDif)
    end if
    if (allocated(energy_soa%flux%RadSwReflGrdDir)) then
      deallocate(energy_soa%flux%RadSwReflGrdDir)
    end if
    if (allocated(energy_soa%flux%RadSwReflGrdDif)) then
      deallocate(energy_soa%flux%RadSwReflGrdDif)
    end if
    if (allocated(energy_soa%flux%RadSwDownDir)) then
      deallocate(energy_soa%flux%RadSwDownDir)
    end if
    if (allocated(energy_soa%flux%RadSwDownDif)) then
      deallocate(energy_soa%flux%RadSwDownDif)
    end if
    if (allocated(energy_soa%flux%RadSwPenetrateGrd)) then
      deallocate(energy_soa%flux%RadSwPenetrateGrd)
    end if
    if (allocated(energy_soa%flux%FracRadSwAbsSnowDir)) then
      deallocate(energy_soa%flux%FracRadSwAbsSnowDir)
    end if
    if (allocated(energy_soa%flux%FracRadSwAbsSnowDif)) then
      deallocate(energy_soa%flux%FracRadSwAbsSnowDif)
    end if
    if (allocated(energy_soa%flux%RadSwAbsSnowSoilLayer)) then
      deallocate(energy_soa%flux%RadSwAbsSnowSoilLayer)
    end if

    if (allocated(energy_soa%state%FlagFrozenCanopy)) then
      deallocate(energy_soa%state%FlagFrozenCanopy)
    end if
    if (allocated(energy_soa%state%FlagFrozenGround)) then
      deallocate(energy_soa%state%FlagFrozenGround)
    end if
    if (allocated(energy_soa%state%LeafAreaIndEff)) then
      deallocate(energy_soa%state%LeafAreaIndEff)
    end if
    if (allocated(energy_soa%state%StemAreaIndEff)) then
      deallocate(energy_soa%state%StemAreaIndEff)
    end if
    if (allocated(energy_soa%state%LeafAreaIndex)) then
      deallocate(energy_soa%state%LeafAreaIndex)
    end if
    if (allocated(energy_soa%state%StemAreaIndex)) then
      deallocate(energy_soa%state%StemAreaIndex)
    end if
    if (allocated(energy_soa%state%VegAreaIndEff)) then
      deallocate(energy_soa%state%VegAreaIndEff)
    end if
    if (allocated(energy_soa%state%VegFrac)) then
      deallocate(energy_soa%state%VegFrac)
    end if
    if (allocated(energy_soa%state%TemperatureGrd)) then
      deallocate(energy_soa%state%TemperatureGrd)
    end if
    if (allocated(energy_soa%state%TemperatureCanopy)) then
      deallocate(energy_soa%state%TemperatureCanopy)
    end if
    if (allocated(energy_soa%state%TemperatureSfc)) then
      deallocate(energy_soa%state%TemperatureSfc)
    end if
    if (allocated(energy_soa%state%TemperatureRootZone)) then
      deallocate(energy_soa%state%TemperatureRootZone)
    end if
    if (allocated(energy_soa%state%PressureVaporRefHeight)) then
      deallocate(energy_soa%state%PressureVaporRefHeight)
    end if
    if (allocated(energy_soa%state%SnowAgeFac)) then
      deallocate(energy_soa%state%SnowAgeFac)
    end if
    if (allocated(energy_soa%state%SnowAgeNondim)) then
      deallocate(energy_soa%state%SnowAgeNondim)
    end if
    if (allocated(energy_soa%state%AlbedoSnowPrev)) then
      deallocate(energy_soa%state%AlbedoSnowPrev)
    end if
    if (allocated(energy_soa%state%VegAreaProjDir)) then
      deallocate(energy_soa%state%VegAreaProjDir)
    end if
    if (allocated(energy_soa%state%GapBtwCanopy)) then
      deallocate(energy_soa%state%GapBtwCanopy)
    end if
    if (allocated(energy_soa%state%GapInCanopy)) then
      deallocate(energy_soa%state%GapInCanopy)
    end if
    if (allocated(energy_soa%state%GapCanopyDif)) then
      deallocate(energy_soa%state%GapCanopyDif)
    end if
    if (allocated(energy_soa%state%GapCanopyDir)) then
      deallocate(energy_soa%state%GapCanopyDir)
    end if
    if (allocated(energy_soa%state%CanopySunlitFrac)) then
      deallocate(energy_soa%state%CanopySunlitFrac)
    end if
    if (allocated(energy_soa%state%CanopyShadeFrac)) then
      deallocate(energy_soa%state%CanopyShadeFrac)
    end if
    if (allocated(energy_soa%state%LeafAreaIndSunlit)) then
      deallocate(energy_soa%state%LeafAreaIndSunlit)
    end if
    if (allocated(energy_soa%state%LeafAreaIndShade)) then
      deallocate(energy_soa%state%LeafAreaIndShade)
    end if
    if (allocated(energy_soa%state%VapPresSatCanopy)) then
      deallocate(energy_soa%state%VapPresSatCanopy)
    end if
    if (allocated(energy_soa%state%VapPresSatGrdVeg)) then
      deallocate(energy_soa%state%VapPresSatGrdVeg)
    end if
    if (allocated(energy_soa%state%VapPresSatGrdBare)) then
      deallocate(energy_soa%state%VapPresSatGrdBare)
    end if
    if (allocated(energy_soa%state%VapPresSatCanTempD)) then
      deallocate(energy_soa%state%VapPresSatCanTempD)
    end if
    if (allocated(energy_soa%state%VapPresSatGrdVegTempD)) then
      deallocate(energy_soa%state%VapPresSatGrdVegTempD)
    end if
    if (allocated(energy_soa%state%VapPresSatGrdBareTempD)) then
      deallocate(energy_soa%state%VapPresSatGrdBareTempD)
    end if
    if (allocated(energy_soa%state%PressureVaporCanAir)) then
      deallocate(energy_soa%state%PressureVaporCanAir)
    end if
    if (allocated(energy_soa%state%PressureAtmosCO2)) then
      deallocate(energy_soa%state%PressureAtmosCO2)
    end if
    if (allocated(energy_soa%state%PressureAtmosO2)) then
      deallocate(energy_soa%state%PressureAtmosO2)
    end if
    if (allocated(energy_soa%state%ResistanceStomataSunlit)) then
      deallocate(energy_soa%state%ResistanceStomataSunlit)
    end if
    if (allocated(energy_soa%state%ResistanceStomataShade)) then
      deallocate(energy_soa%state%ResistanceStomataShade)
    end if
    if (allocated(energy_soa%state%DensityAirRefHeight)) then
      deallocate(energy_soa%state%DensityAirRefHeight)
    end if
    if (allocated(energy_soa%state%TemperatureCanopyAir)) then
      deallocate(energy_soa%state%TemperatureCanopyAir)
    end if
    if (allocated(energy_soa%state%ZeroPlaneDispSfc)) then
      deallocate(energy_soa%state%ZeroPlaneDispSfc)
    end if
    if (allocated(energy_soa%state%ZeroPlaneDispGrd)) then
      deallocate(energy_soa%state%ZeroPlaneDispGrd)
    end if
    if (allocated(energy_soa%state%RoughLenMomGrd)) then
      deallocate(energy_soa%state%RoughLenMomGrd)
    end if
    if (allocated(energy_soa%state%RoughLenMomSfc)) then
      deallocate(energy_soa%state%RoughLenMomSfc)
    end if
    if (allocated(energy_soa%state%RoughLenShCanopy)) then
      deallocate(energy_soa%state%RoughLenShCanopy)
    end if
    if (allocated(energy_soa%state%RoughLenShVegGrd)) then
      deallocate(energy_soa%state%RoughLenShVegGrd)
    end if
    if (allocated(energy_soa%state%RoughLenShBareGrd)) then
      deallocate(energy_soa%state%RoughLenShBareGrd)
    end if
    if (allocated(energy_soa%state%CanopyHeight)) then
      deallocate(energy_soa%state%CanopyHeight)
    end if
    if (allocated(energy_soa%state%WindSpdCanopyTop)) then
      deallocate(energy_soa%state%WindSpdCanopyTop)
    end if
    if (allocated(energy_soa%state%FrictionVelVeg)) then
      deallocate(energy_soa%state%FrictionVelVeg)
    end if
    if (allocated(energy_soa%state%FrictionVelBare)) then
      deallocate(energy_soa%state%FrictionVelBare)
    end if
    if (allocated(energy_soa%state%WindExtCoeffCanopy)) then
      deallocate(energy_soa%state%WindExtCoeffCanopy)
    end if
    if (allocated(energy_soa%state%MoStabParaUndCan)) then
      deallocate(energy_soa%state%MoStabParaUndCan)
    end if
    if (allocated(energy_soa%state%MoStabParaAbvCan)) then
      deallocate(energy_soa%state%MoStabParaAbvCan)
    end if
    if (allocated(energy_soa%state%MoStabParaBare)) then
      deallocate(energy_soa%state%MoStabParaBare)
    end if
    if (allocated(energy_soa%state%MoStabParaVeg2m)) then
      deallocate(energy_soa%state%MoStabParaVeg2m)
    end if
    if (allocated(energy_soa%state%MoStabParaBare2m)) then
      deallocate(energy_soa%state%MoStabParaBare2m)
    end if
    if (allocated(energy_soa%state%MoLengthUndCan)) then
      deallocate(energy_soa%state%MoLengthUndCan)
    end if
    if (allocated(energy_soa%state%MoLengthAbvCan)) then
      deallocate(energy_soa%state%MoLengthAbvCan)
    end if
    if (allocated(energy_soa%state%MoLengthBare)) then
      deallocate(energy_soa%state%MoLengthBare)
    end if
    if (allocated(energy_soa%state%MoStabCorrShUndCan)) then
      deallocate(energy_soa%state%MoStabCorrShUndCan)
    end if
    if (allocated(energy_soa%state%MoStabCorrMomAbvCan)) then
      deallocate(energy_soa%state%MoStabCorrMomAbvCan)
    end if
    if (allocated(energy_soa%state%MoStabCorrShAbvCan)) then
      deallocate(energy_soa%state%MoStabCorrShAbvCan)
    end if
    if (allocated(energy_soa%state%MoStabCorrMomVeg2m)) then
      deallocate(energy_soa%state%MoStabCorrMomVeg2m)
    end if
    if (allocated(energy_soa%state%MoStabCorrShVeg2m)) then
      deallocate(energy_soa%state%MoStabCorrShVeg2m)
    end if
    if (allocated(energy_soa%state%MoStabCorrShBare)) then
      deallocate(energy_soa%state%MoStabCorrShBare)
    end if
    if (allocated(energy_soa%state%MoStabCorrMomBare)) then
      deallocate(energy_soa%state%MoStabCorrMomBare)
    end if
    if (allocated(energy_soa%state%MoStabCorrMomBare2m)) then
      deallocate(energy_soa%state%MoStabCorrMomBare2m)
    end if
    if (allocated(energy_soa%state%MoStabCorrShBare2m)) then
      deallocate(energy_soa%state%MoStabCorrShBare2m)
    end if
    if (allocated(energy_soa%state%ExchCoeffMomSfc)) then
      deallocate(energy_soa%state%ExchCoeffMomSfc)
    end if
    if (allocated(energy_soa%state%ExchCoeffMomAbvCan)) then
      deallocate(energy_soa%state%ExchCoeffMomAbvCan)
    end if
    if (allocated(energy_soa%state%ExchCoeffMomBare)) then
      deallocate(energy_soa%state%ExchCoeffMomBare)
    end if
    if (allocated(energy_soa%state%ExchCoeffShSfc)) then
      deallocate(energy_soa%state%ExchCoeffShSfc)
    end if
    if (allocated(energy_soa%state%ExchCoeffShAbvCan)) then
      deallocate(energy_soa%state%ExchCoeffShAbvCan)
    end if
    if (allocated(energy_soa%state%ExchCoeffShBare)) then
      deallocate(energy_soa%state%ExchCoeffShBare)
    end if
    if (allocated(energy_soa%state%ExchCoeffSh2mVegMo)) then
      deallocate(energy_soa%state%ExchCoeffSh2mVegMo)
    end if
    if (allocated(energy_soa%state%ExchCoeffSh2mBareMo)) then
      deallocate(energy_soa%state%ExchCoeffSh2mBareMo)
    end if
    if (allocated(energy_soa%state%ExchCoeffSh2mVeg)) then
      deallocate(energy_soa%state%ExchCoeffSh2mVeg)
    end if
    if (allocated(energy_soa%state%ExchCoeffLhAbvCan)) then
      deallocate(energy_soa%state%ExchCoeffLhAbvCan)
    end if
    if (allocated(energy_soa%state%ExchCoeffLhTransp)) then
      deallocate(energy_soa%state%ExchCoeffLhTransp)
    end if
    if (allocated(energy_soa%state%ExchCoeffLhEvap)) then
      deallocate(energy_soa%state%ExchCoeffLhEvap)
    end if
    if (allocated(energy_soa%state%ExchCoeffLhUndCan)) then
      deallocate(energy_soa%state%ExchCoeffLhUndCan)
    end if
    if (allocated(energy_soa%state%ResistanceMomUndCan)) then
      deallocate(energy_soa%state%ResistanceMomUndCan)
    end if
    if (allocated(energy_soa%state%ResistanceShUndCan)) then
      deallocate(energy_soa%state%ResistanceShUndCan)
    end if
    if (allocated(energy_soa%state%ResistanceLhUndCan)) then
      deallocate(energy_soa%state%ResistanceLhUndCan)
    end if
    if (allocated(energy_soa%state%ResistanceMomAbvCan)) then
      deallocate(energy_soa%state%ResistanceMomAbvCan)
    end if
    if (allocated(energy_soa%state%ResistanceShAbvCan)) then
      deallocate(energy_soa%state%ResistanceShAbvCan)
    end if
    if (allocated(energy_soa%state%ResistanceLhAbvCan)) then
      deallocate(energy_soa%state%ResistanceLhAbvCan)
    end if
    if (allocated(energy_soa%state%ResistanceMomBareGrd)) then
      deallocate(energy_soa%state%ResistanceMomBareGrd)
    end if
    if (allocated(energy_soa%state%ResistanceShBareGrd)) then
      deallocate(energy_soa%state%ResistanceShBareGrd)
    end if
    if (allocated(energy_soa%state%ResistanceLhBareGrd)) then
      deallocate(energy_soa%state%ResistanceLhBareGrd)
    end if
    if (allocated(energy_soa%state%ResistanceLeafBoundary)) then
      deallocate(energy_soa%state%ResistanceLeafBoundary)
    end if
    if (allocated(energy_soa%state%TemperaturePotRefHeight)) then
      deallocate(energy_soa%state%TemperaturePotRefHeight)
    end if
    if (allocated(energy_soa%state%WindSpdRefHeight)) then
      deallocate(energy_soa%state%WindSpdRefHeight)
    end if
    if (allocated(energy_soa%state%FrictionVelVertVeg)) then
      deallocate(energy_soa%state%FrictionVelVertVeg)
    end if
    if (allocated(energy_soa%state%FrictionVelVertBare)) then
      deallocate(energy_soa%state%FrictionVelVertBare)
    end if
    if (allocated(energy_soa%state%EmissivityVeg)) then
      deallocate(energy_soa%state%EmissivityVeg)
    end if
    if (allocated(energy_soa%state%EmissivityGrd)) then
      deallocate(energy_soa%state%EmissivityGrd)
    end if
    if (allocated(energy_soa%state%ResistanceGrdEvap)) then
      deallocate(energy_soa%state%ResistanceGrdEvap)
    end if
    if (allocated(energy_soa%state%PsychConstCanopy)) then
      deallocate(energy_soa%state%PsychConstCanopy)
    end if
    if (allocated(energy_soa%state%LatHeatVapCanopy)) then
      deallocate(energy_soa%state%LatHeatVapCanopy)
    end if
    if (allocated(energy_soa%state%PsychConstGrd)) then
      deallocate(energy_soa%state%PsychConstGrd)
    end if
    if (allocated(energy_soa%state%LatHeatVapGrd)) then
      deallocate(energy_soa%state%LatHeatVapGrd)
    end if
    if (allocated(energy_soa%state%RelHumidityGrd)) then
      deallocate(energy_soa%state%RelHumidityGrd)
    end if
    if (allocated(energy_soa%state%SpecHumiditySfc)) then
      deallocate(energy_soa%state%SpecHumiditySfc)
    end if
    if (allocated(energy_soa%state%SpecHumiditySfcMean)) then
      deallocate(energy_soa%state%SpecHumiditySfcMean)
    end if
    if (allocated(energy_soa%state%SpecHumidity2mVeg)) then
      deallocate(energy_soa%state%SpecHumidity2mVeg)
    end if
    if (allocated(energy_soa%state%SpecHumidity2mBare)) then
      deallocate(energy_soa%state%SpecHumidity2mBare)
    end if
    if (allocated(energy_soa%state%SpecHumidity2m)) then
      deallocate(energy_soa%state%SpecHumidity2m)
    end if
    if (allocated(energy_soa%state%TemperatureGrdVeg)) then
      deallocate(energy_soa%state%TemperatureGrdVeg)
    end if
    if (allocated(energy_soa%state%TemperatureGrdBare)) then
      deallocate(energy_soa%state%TemperatureGrdBare)
    end if
    if (allocated(energy_soa%state%WindStressEwVeg)) then
      deallocate(energy_soa%state%WindStressEwVeg)
    end if
    if (allocated(energy_soa%state%WindStressNsVeg)) then
      deallocate(energy_soa%state%WindStressNsVeg)
    end if
    if (allocated(energy_soa%state%WindStressEwBare)) then
      deallocate(energy_soa%state%WindStressEwBare)
    end if
    if (allocated(energy_soa%state%WindStressNsBare)) then
      deallocate(energy_soa%state%WindStressNsBare)
    end if
    if (allocated(energy_soa%state%WindStressEwSfc)) then
      deallocate(energy_soa%state%WindStressEwSfc)
    end if
    if (allocated(energy_soa%state%WindStressNsSfc)) then
      deallocate(energy_soa%state%WindStressNsSfc)
    end if
    if (allocated(energy_soa%state%TemperatureAir2mVeg)) then
      deallocate(energy_soa%state%TemperatureAir2mVeg)
    end if
    if (allocated(energy_soa%state%TemperatureAir2mBare)) then
      deallocate(energy_soa%state%TemperatureAir2mBare)
    end if
    if (allocated(energy_soa%state%TemperatureAir2m)) then
      deallocate(energy_soa%state%TemperatureAir2m)
    end if
    if (allocated(energy_soa%state%ExchCoeffShLeaf)) then
      deallocate(energy_soa%state%ExchCoeffShLeaf)
    end if
    if (allocated(energy_soa%state%ExchCoeffShUndCan)) then
      deallocate(energy_soa%state%ExchCoeffShUndCan)
    end if
    if (allocated(energy_soa%state%ExchCoeffSh2mBare)) then
      deallocate(energy_soa%state%ExchCoeffSh2mBare)
    end if
    if (allocated(energy_soa%state%RefHeightAboveGrd)) then
      deallocate(energy_soa%state%RefHeightAboveGrd)
    end if
    if (allocated(energy_soa%state%CanopyFracSnowBury)) then
      deallocate(energy_soa%state%CanopyFracSnowBury)
    end if
    if (allocated(energy_soa%state%DepthSoilTempBotToSno)) then
      deallocate(energy_soa%state%DepthSoilTempBotToSno)
    end if
    if (allocated(energy_soa%state%RoughLenMomSfcToAtm)) then
      deallocate(energy_soa%state%RoughLenMomSfcToAtm)
    end if
    if (allocated(energy_soa%state%TemperatureRadSfc)) then
      deallocate(energy_soa%state%TemperatureRadSfc)
    end if
    if (allocated(energy_soa%state%EmissivitySfc)) then
      deallocate(energy_soa%state%EmissivitySfc)
    end if
    if (allocated(energy_soa%state%AlbedoSfc)) then
      deallocate(energy_soa%state%AlbedoSfc)
    end if
    if (allocated(energy_soa%state%EnergyBalanceError)) then
      deallocate(energy_soa%state%EnergyBalanceError)
    end if
    if (allocated(energy_soa%state%RadSwBalanceError)) then
      deallocate(energy_soa%state%RadSwBalanceError)
    end if
    if (allocated(energy_soa%state%TemperatureSoilSnow)) then
      deallocate(energy_soa%state%TemperatureSoilSnow)
    end if
    if (allocated(energy_soa%state%HeatCapacVolSnow)) then
      deallocate(energy_soa%state%HeatCapacVolSnow)
    end if
    if (allocated(energy_soa%state%ThermConductSnow)) then
      deallocate(energy_soa%state%ThermConductSnow)
    end if
    if (allocated(energy_soa%state%HeatCapacVolSoil)) then
      deallocate(energy_soa%state%HeatCapacVolSoil)
    end if
    if (allocated(energy_soa%state%ThermConductSoil)) then
      deallocate(energy_soa%state%ThermConductSoil)
    end if
    if (allocated(energy_soa%state%HeatCapacGlaIce)) then
      deallocate(energy_soa%state%HeatCapacGlaIce)
    end if
    if (allocated(energy_soa%state%ThermConductGlaIce)) then
      deallocate(energy_soa%state%ThermConductGlaIce)
    end if
    if (allocated(energy_soa%state%ThermConductSoilSnow)) then
      deallocate(energy_soa%state%ThermConductSoilSnow)
    end if
    if (allocated(energy_soa%state%HeatCapacSoilSnow)) then
      deallocate(energy_soa%state%HeatCapacSoilSnow)
    end if
    if (allocated(energy_soa%state%PhaseChgFacSoilSnow)) then
      deallocate(energy_soa%state%PhaseChgFacSoilSnow)
    end if
    if (allocated(energy_soa%state%AlbedoSnowDir)) then
      deallocate(energy_soa%state%AlbedoSnowDir)
    end if
    if (allocated(energy_soa%state%AlbedoSnowDif)) then
      deallocate(energy_soa%state%AlbedoSnowDif)
    end if
    if (allocated(energy_soa%state%AlbedoSoilDir)) then
      deallocate(energy_soa%state%AlbedoSoilDir)
    end if
    if (allocated(energy_soa%state%AlbedoSoilDif)) then
      deallocate(energy_soa%state%AlbedoSoilDif)
    end if
    if (allocated(energy_soa%state%AlbedoGrdDir)) then
      deallocate(energy_soa%state%AlbedoGrdDir)
    end if
    if (allocated(energy_soa%state%AlbedoGrdDif)) then
      deallocate(energy_soa%state%AlbedoGrdDif)
    end if
    if (allocated(energy_soa%state%ReflectanceVeg)) then
      deallocate(energy_soa%state%ReflectanceVeg)
    end if
    if (allocated(energy_soa%state%TransmittanceVeg)) then
      deallocate(energy_soa%state%TransmittanceVeg)
    end if
    if (allocated(energy_soa%state%AlbedoSfcDir)) then
      deallocate(energy_soa%state%AlbedoSfcDir)
    end if
    if (allocated(energy_soa%state%AlbedoSfcDif)) then
      deallocate(energy_soa%state%AlbedoSfcDif)
    end if

    if (allocated(energy_soa%param%TreeCrownRadius)) then
      deallocate(energy_soa%param%TreeCrownRadius)
    end if
    if (allocated(energy_soa%param%HeightCanopyTop)) then
      deallocate(energy_soa%param%HeightCanopyTop)
    end if
    if (allocated(energy_soa%param%HeightCanopyBot)) then
      deallocate(energy_soa%param%HeightCanopyBot)
    end if
    if (allocated(energy_soa%param%RoughLenMomVeg)) then
      deallocate(energy_soa%param%RoughLenMomVeg)
    end if
    if (allocated(energy_soa%param%TreeDensity)) then
      deallocate(energy_soa%param%TreeDensity)
    end if
    if (allocated(energy_soa%param%CanopyOrientIndex)) then
      deallocate(energy_soa%param%CanopyOrientIndex)
    end if
    if (allocated(energy_soa%param%UpscatterCoeffSnowDir)) then
      deallocate(energy_soa%param%UpscatterCoeffSnowDir)
    end if
    if (allocated(energy_soa%param%UpscatterCoeffSnowDif)) then
      deallocate(energy_soa%param%UpscatterCoeffSnowDif)
    end if
    if (allocated(energy_soa%param%SoilHeatCapacity)) then
      deallocate(energy_soa%param%SoilHeatCapacity)
    end if
    if (allocated(energy_soa%param%SnowAgeFacBats)) then
      deallocate(energy_soa%param%SnowAgeFacBats)
    end if
    if (allocated(energy_soa%param%SnowGrowVapFacBats)) then
      deallocate(energy_soa%param%SnowGrowVapFacBats)
    end if
    if (allocated(energy_soa%param%SnowSootFacBats)) then
      deallocate(energy_soa%param%SnowSootFacBats)
    end if
    if (allocated(energy_soa%param%SnowGrowFrzFacBats)) then
      deallocate(energy_soa%param%SnowGrowFrzFacBats)
    end if
    if (allocated(energy_soa%param%SolarZenithAdjBats)) then
      deallocate(energy_soa%param%SolarZenithAdjBats)
    end if
    if (allocated(energy_soa%param%FreshSnoAlbVisBats)) then
      deallocate(energy_soa%param%FreshSnoAlbVisBats)
    end if
    if (allocated(energy_soa%param%FreshSnoAlbNirBats)) then
      deallocate(energy_soa%param%FreshSnoAlbNirBats)
    end if
    if (allocated(energy_soa%param%SnoAgeFacDifVisBats)) then
      deallocate(energy_soa%param%SnoAgeFacDifVisBats)
    end if
    if (allocated(energy_soa%param%SnoAgeFacDifNirBats)) then
      deallocate(energy_soa%param%SnoAgeFacDifNirBats)
    end if
    if (allocated(energy_soa%param%SzaFacDirVisBats)) then
      deallocate(energy_soa%param%SzaFacDirVisBats)
    end if
    if (allocated(energy_soa%param%SzaFacDirNirBats)) then
      deallocate(energy_soa%param%SzaFacDirNirBats)
    end if
    if (allocated(energy_soa%param%SnowAlbRefClass)) then
      deallocate(energy_soa%param%SnowAlbRefClass)
    end if
    if (allocated(energy_soa%param%SnowAgeFacClass)) then
      deallocate(energy_soa%param%SnowAgeFacClass)
    end if
    if (allocated(energy_soa%param%SnowAlbFreshClass)) then
      deallocate(energy_soa%param%SnowAlbFreshClass)
    end if
    if (allocated(energy_soa%param%ConductanceLeafMin)) then
      deallocate(energy_soa%param%ConductanceLeafMin)
    end if
    if (allocated(energy_soa%param%Co2MmConst25C)) then
      deallocate(energy_soa%param%Co2MmConst25C)
    end if
    if (allocated(energy_soa%param%O2MmConst25C)) then
      deallocate(energy_soa%param%O2MmConst25C)
    end if
    if (allocated(energy_soa%param%Co2MmConstQ10)) then
      deallocate(energy_soa%param%Co2MmConstQ10)
    end if
    if (allocated(energy_soa%param%O2MmConstQ10)) then
      deallocate(energy_soa%param%O2MmConstQ10)
    end if
    if (allocated(energy_soa%param%RadiationStressFac)) then
      deallocate(energy_soa%param%RadiationStressFac)
    end if
    if (allocated(energy_soa%param%ResistanceStomataMin)) then
      deallocate(energy_soa%param%ResistanceStomataMin)
    end if
    if (allocated(energy_soa%param%ResistanceStomataMax)) then
      deallocate(energy_soa%param%ResistanceStomataMax)
    end if
    if (allocated(energy_soa%param%AirTempOptimTransp)) then
      deallocate(energy_soa%param%AirTempOptimTransp)
    end if
    if (allocated(energy_soa%param%VaporPresDeficitFac)) then
      deallocate(energy_soa%param%VaporPresDeficitFac)
    end if
    if (allocated(energy_soa%param%LeafDimLength)) then
      deallocate(energy_soa%param%LeafDimLength)
    end if
    if (allocated(energy_soa%param%ZilitinkevichCoeff)) then
      deallocate(energy_soa%param%ZilitinkevichCoeff)
    end if
    if (allocated(energy_soa%param%EmissivitySnow)) then
      deallocate(energy_soa%param%EmissivitySnow)
    end if
    if (allocated(energy_soa%param%CanopyWindExtFac)) then
      deallocate(energy_soa%param%CanopyWindExtFac)
    end if
    if (allocated(energy_soa%param%RoughLenMomSnow)) then
      deallocate(energy_soa%param%RoughLenMomSnow)
    end if
    if (allocated(energy_soa%param%RoughLenMomSoil)) then
      deallocate(energy_soa%param%RoughLenMomSoil)
    end if
    if (allocated(energy_soa%param%RoughLenMomLake)) then
      deallocate(energy_soa%param%RoughLenMomLake)
    end if
    if (allocated(energy_soa%param%EmissivityIceSfc)) then
      deallocate(energy_soa%param%EmissivityIceSfc)
    end if
    if (allocated(energy_soa%param%ResistanceSoilExp)) then
      deallocate(energy_soa%param%ResistanceSoilExp)
    end if
    if (allocated(energy_soa%param%ResistanceSnowSfc)) then
      deallocate(energy_soa%param%ResistanceSnowSfc)
    end if
    if (allocated(energy_soa%param%VegFracGreen)) then
      deallocate(energy_soa%param%VegFracGreen)
    end if
    if (allocated(energy_soa%param%VegFracAnnMax)) then
      deallocate(energy_soa%param%VegFracAnnMax)
    end if
    if (allocated(energy_soa%param%HeatCapacCanFac)) then
      deallocate(energy_soa%param%HeatCapacCanFac)
    end if
    if (allocated(energy_soa%param%LeafAreaIndexMon)) then
      deallocate(energy_soa%param%LeafAreaIndexMon)
    end if
    if (allocated(energy_soa%param%StemAreaIndexMon)) then
      deallocate(energy_soa%param%StemAreaIndexMon)
    end if
    if (allocated(energy_soa%param%SoilQuartzFrac)) then
      deallocate(energy_soa%param%SoilQuartzFrac)
    end if
    if (allocated(energy_soa%param%AlbedoSoilSat)) then
      deallocate(energy_soa%param%AlbedoSoilSat)
    end if
    if (allocated(energy_soa%param%AlbedoSoilDry)) then
      deallocate(energy_soa%param%AlbedoSoilDry)
    end if
    if (allocated(energy_soa%param%AlbedoLakeFrz)) then
      deallocate(energy_soa%param%AlbedoLakeFrz)
    end if
    if (allocated(energy_soa%param%ScatterCoeffSnow)) then
      deallocate(energy_soa%param%ScatterCoeffSnow)
    end if
    if (allocated(energy_soa%param%ReflectanceLeaf)) then
      deallocate(energy_soa%param%ReflectanceLeaf)
    end if
    if (allocated(energy_soa%param%ReflectanceStem)) then
      deallocate(energy_soa%param%ReflectanceStem)
    end if
    if (allocated(energy_soa%param%TransmittanceLeaf)) then
      deallocate(energy_soa%param%TransmittanceLeaf)
    end if
    if (allocated(energy_soa%param%TransmittanceStem)) then
      deallocate(energy_soa%param%TransmittanceStem)
    end if
    if (allocated(energy_soa%param%EmissivitySoilLake)) then
      deallocate(energy_soa%param%EmissivitySoilLake)
    end if
    if (allocated(energy_soa%param%AlbedoLandIce)) then
      deallocate(energy_soa%param%AlbedoLandIce)
    end if
    if (allocated(energy_soa%param%RadSwWgtDir)) then
      deallocate(energy_soa%param%RadSwWgtDir)
    end if
    if (allocated(energy_soa%param%RadSwWgtDif)) then
      deallocate(energy_soa%param%RadSwWgtDif)
    end if
    if (allocated(energy_soa%param%SsAlbSnwRadDir)) then
      deallocate(energy_soa%param%SsAlbSnwRadDir)
    end if
    if (allocated(energy_soa%param%AsyPrmSnwRadDir)) then
      deallocate(energy_soa%param%AsyPrmSnwRadDir)
    end if
    if (allocated(energy_soa%param%ExtCffMassSnwRadDir)) then
      deallocate(energy_soa%param%ExtCffMassSnwRadDir)
    end if
    if (allocated(energy_soa%param%SsAlbSnwRadDif)) then
      deallocate(energy_soa%param%SsAlbSnwRadDif)
    end if
    if (allocated(energy_soa%param%AsyPrmSnwRadDif)) then
      deallocate(energy_soa%param%AsyPrmSnwRadDif)
    end if
    if (allocated(energy_soa%param%ExtCffMassSnwRadDif)) then
      deallocate(energy_soa%param%ExtCffMassSnwRadDif)
    end if
    if (allocated(energy_soa%param%SsAlbBCphi)) then
      deallocate(energy_soa%param%SsAlbBCphi)
    end if
    if (allocated(energy_soa%param%AsyPrmBCphi)) then
      deallocate(energy_soa%param%AsyPrmBCphi)
    end if
    if (allocated(energy_soa%param%ExtCffMassBCphi)) then
      deallocate(energy_soa%param%ExtCffMassBCphi)
    end if
    if (allocated(energy_soa%param%SsAlbBCpho)) then
      deallocate(energy_soa%param%SsAlbBCpho)
    end if
    if (allocated(energy_soa%param%AsyPrmBCpho)) then
      deallocate(energy_soa%param%AsyPrmBCpho)
    end if
    if (allocated(energy_soa%param%ExtCffMassBCpho)) then
      deallocate(energy_soa%param%ExtCffMassBCpho)
    end if
    if (allocated(energy_soa%param%SsAlbOCphi)) then
      deallocate(energy_soa%param%SsAlbOCphi)
    end if
    if (allocated(energy_soa%param%AsyPrmOCphi)) then
      deallocate(energy_soa%param%AsyPrmOCphi)
    end if
    if (allocated(energy_soa%param%ExtCffMassOCphi)) then
      deallocate(energy_soa%param%ExtCffMassOCphi)
    end if
    if (allocated(energy_soa%param%SsAlbOCpho)) then
      deallocate(energy_soa%param%SsAlbOCpho)
    end if
    if (allocated(energy_soa%param%AsyPrmOCpho)) then
      deallocate(energy_soa%param%AsyPrmOCpho)
    end if
    if (allocated(energy_soa%param%ExtCffMassOCpho)) then
      deallocate(energy_soa%param%ExtCffMassOCpho)
    end if
    if (allocated(energy_soa%param%SsAlbDustB1)) then
      deallocate(energy_soa%param%SsAlbDustB1)
    end if
    if (allocated(energy_soa%param%AsyPrmDustB1)) then
      deallocate(energy_soa%param%AsyPrmDustB1)
    end if
    if (allocated(energy_soa%param%ExtCffMassDustB1)) then
      deallocate(energy_soa%param%ExtCffMassDustB1)
    end if
    if (allocated(energy_soa%param%SsAlbDustB2)) then
      deallocate(energy_soa%param%SsAlbDustB2)
    end if
    if (allocated(energy_soa%param%AsyPrmDustB2)) then
      deallocate(energy_soa%param%AsyPrmDustB2)
    end if
    if (allocated(energy_soa%param%ExtCffMassDustB2)) then
      deallocate(energy_soa%param%ExtCffMassDustB2)
    end if
    if (allocated(energy_soa%param%SsAlbDustB3)) then
      deallocate(energy_soa%param%SsAlbDustB3)
    end if
    if (allocated(energy_soa%param%AsyPrmDustB3)) then
      deallocate(energy_soa%param%AsyPrmDustB3)
    end if
    if (allocated(energy_soa%param%ExtCffMassDustB3)) then
      deallocate(energy_soa%param%ExtCffMassDustB3)
    end if
    if (allocated(energy_soa%param%SsAlbDustB4)) then
      deallocate(energy_soa%param%SsAlbDustB4)
    end if
    if (allocated(energy_soa%param%AsyPrmDustB4)) then
      deallocate(energy_soa%param%AsyPrmDustB4)
    end if
    if (allocated(energy_soa%param%ExtCffMassDustB4)) then
      deallocate(energy_soa%param%ExtCffMassDustB4)
    end if
    if (allocated(energy_soa%param%SsAlbDustB5)) then
      deallocate(energy_soa%param%SsAlbDustB5)
    end if
    if (allocated(energy_soa%param%AsyPrmDustB5)) then
      deallocate(energy_soa%param%AsyPrmDustB5)
    end if
    if (allocated(energy_soa%param%ExtCffMassDustB5)) then
      deallocate(energy_soa%param%ExtCffMassDustB5)
    end if

    if (allocated(biochem_soa%flux%PhotosynTotal)) then
      deallocate(biochem_soa%flux%PhotosynTotal)
    end if
    if (allocated(biochem_soa%flux%PhotosynLeafSunlit)) then
      deallocate(biochem_soa%flux%PhotosynLeafSunlit)
    end if
    if (allocated(biochem_soa%flux%PhotosynLeafShade)) then
      deallocate(biochem_soa%flux%PhotosynLeafShade)
    end if
    if (allocated(biochem_soa%flux%PhotosynCrop)) then
      deallocate(biochem_soa%flux%PhotosynCrop)
    end if
    if (allocated(biochem_soa%flux%GrossPriProduction)) then
      deallocate(biochem_soa%flux%GrossPriProduction)
    end if
    if (allocated(biochem_soa%flux%NetEcoExchange)) then
      deallocate(biochem_soa%flux%NetEcoExchange)
    end if
    if (allocated(biochem_soa%flux%NetPriProductionTot)) then
      deallocate(biochem_soa%flux%NetPriProductionTot)
    end if
    if (allocated(biochem_soa%flux%NetPriProductionLeaf)) then
      deallocate(biochem_soa%flux%NetPriProductionLeaf)
    end if
    if (allocated(biochem_soa%flux%NetPriProductionRoot)) then
      deallocate(biochem_soa%flux%NetPriProductionRoot)
    end if
    if (allocated(biochem_soa%flux%NetPriProductionWood)) then
      deallocate(biochem_soa%flux%NetPriProductionWood)
    end if
    if (allocated(biochem_soa%flux%NetPriProductionStem)) then
      deallocate(biochem_soa%flux%NetPriProductionStem)
    end if
    if (allocated(biochem_soa%flux%NetPriProductionGrain)) then
      deallocate(biochem_soa%flux%NetPriProductionGrain)
    end if
    if (allocated(biochem_soa%flux%RespirationPlantTot)) then
      deallocate(biochem_soa%flux%RespirationPlantTot)
    end if
    if (allocated(biochem_soa%flux%RespirationSoilOrg)) then
      deallocate(biochem_soa%flux%RespirationSoilOrg)
    end if
    if (allocated(biochem_soa%flux%CarbonToAtmos)) then
      deallocate(biochem_soa%flux%CarbonToAtmos)
    end if
    if (allocated(biochem_soa%flux%GrowthRespLeaf)) then
      deallocate(biochem_soa%flux%GrowthRespLeaf)
    end if
    if (allocated(biochem_soa%flux%GrowthRespRoot)) then
      deallocate(biochem_soa%flux%GrowthRespRoot)
    end if
    if (allocated(biochem_soa%flux%GrowthRespWood)) then
      deallocate(biochem_soa%flux%GrowthRespWood)
    end if
    if (allocated(biochem_soa%flux%GrowthRespStem)) then
      deallocate(biochem_soa%flux%GrowthRespStem)
    end if
    if (allocated(biochem_soa%flux%GrowthRespGrain)) then
      deallocate(biochem_soa%flux%GrowthRespGrain)
    end if
    if (allocated(biochem_soa%flux%LeafMassMaxChg)) then
      deallocate(biochem_soa%flux%LeafMassMaxChg)
    end if
    if (allocated(biochem_soa%flux%StemMassMaxChg)) then
      deallocate(biochem_soa%flux%StemMassMaxChg)
    end if
    if (allocated(biochem_soa%flux%CarbonDecayToStable)) then
      deallocate(biochem_soa%flux%CarbonDecayToStable)
    end if
    if (allocated(biochem_soa%flux%RespirationLeaf)) then
      deallocate(biochem_soa%flux%RespirationLeaf)
    end if
    if (allocated(biochem_soa%flux%RespirationStem)) then
      deallocate(biochem_soa%flux%RespirationStem)
    end if
    if (allocated(biochem_soa%flux%RespirationWood)) then
      deallocate(biochem_soa%flux%RespirationWood)
    end if
    if (allocated(biochem_soa%flux%RespirationLeafMaint)) then
      deallocate(biochem_soa%flux%RespirationLeafMaint)
    end if
    if (allocated(biochem_soa%flux%RespirationRoot)) then
      deallocate(biochem_soa%flux%RespirationRoot)
    end if
    if (allocated(biochem_soa%flux%RespirationSoil)) then
      deallocate(biochem_soa%flux%RespirationSoil)
    end if
    if (allocated(biochem_soa%flux%RespirationGrain)) then
      deallocate(biochem_soa%flux%RespirationGrain)
    end if
    if (allocated(biochem_soa%flux%ConvRootToGrain)) then
      deallocate(biochem_soa%flux%ConvRootToGrain)
    end if
    if (allocated(biochem_soa%flux%ConvStemToGrain)) then
      deallocate(biochem_soa%flux%ConvStemToGrain)
    end if
    if (allocated(biochem_soa%flux%ConvLeafToGrain)) then
      deallocate(biochem_soa%flux%ConvLeafToGrain)
    end if
    if (allocated(biochem_soa%flux%TurnoverLeaf)) then
      deallocate(biochem_soa%flux%TurnoverLeaf)
    end if
    if (allocated(biochem_soa%flux%TurnoverStem)) then
      deallocate(biochem_soa%flux%TurnoverStem)
    end if
    if (allocated(biochem_soa%flux%TurnoverWood)) then
      deallocate(biochem_soa%flux%TurnoverWood)
    end if
    if (allocated(biochem_soa%flux%TurnoverRoot)) then
      deallocate(biochem_soa%flux%TurnoverRoot)
    end if
    if (allocated(biochem_soa%flux%TurnoverGrain)) then
      deallocate(biochem_soa%flux%TurnoverGrain)
    end if
    if (allocated(biochem_soa%flux%DeathLeaf)) then
      deallocate(biochem_soa%flux%DeathLeaf)
    end if
    if (allocated(biochem_soa%flux%DeathStem)) then
      deallocate(biochem_soa%flux%DeathStem)
    end if
    if (allocated(biochem_soa%flux%CarbonAssim)) then
      deallocate(biochem_soa%flux%CarbonAssim)
    end if
    if (allocated(biochem_soa%flux%CarbohydrAssim)) then
      deallocate(biochem_soa%flux%CarbohydrAssim)
    end if

    if (allocated(biochem_soa%state%PlantGrowStage)) then
      deallocate(biochem_soa%state%PlantGrowStage)
    end if
    if (allocated(biochem_soa%state%IndexPlanting)) then
      deallocate(biochem_soa%state%IndexPlanting)
    end if
    if (allocated(biochem_soa%state%IndexHarvest)) then
      deallocate(biochem_soa%state%IndexHarvest)
    end if
    if (allocated(biochem_soa%state%IndexGrowSeason)) then
      deallocate(biochem_soa%state%IndexGrowSeason)
    end if
    if (allocated(biochem_soa%state%NitrogenConcFoliage)) then
      deallocate(biochem_soa%state%NitrogenConcFoliage)
    end if
    if (allocated(biochem_soa%state%LeafMass)) then
      deallocate(biochem_soa%state%LeafMass)
    end if
    if (allocated(biochem_soa%state%RootMass)) then
      deallocate(biochem_soa%state%RootMass)
    end if
    if (allocated(biochem_soa%state%StemMass)) then
      deallocate(biochem_soa%state%StemMass)
    end if
    if (allocated(biochem_soa%state%WoodMass)) then
      deallocate(biochem_soa%state%WoodMass)
    end if
    if (allocated(biochem_soa%state%GrainMass)) then
      deallocate(biochem_soa%state%GrainMass)
    end if
    if (allocated(biochem_soa%state%CarbonMassDeepSoil)) then
      deallocate(biochem_soa%state%CarbonMassDeepSoil)
    end if
    if (allocated(biochem_soa%state%CarbonMassShallowSoil)) then
      deallocate(biochem_soa%state%CarbonMassShallowSoil)
    end if
    if (allocated(biochem_soa%state%CarbonMassSoilTot)) then
      deallocate(biochem_soa%state%CarbonMassSoilTot)
    end if
    if (allocated(biochem_soa%state%CarbonMassLiveTot)) then
      deallocate(biochem_soa%state%CarbonMassLiveTot)
    end if
    if (allocated(biochem_soa%state%LeafAreaPerMass)) then
      deallocate(biochem_soa%state%LeafAreaPerMass)
    end if
    if (allocated(biochem_soa%state%StemAreaPerMass)) then
      deallocate(biochem_soa%state%StemAreaPerMass)
    end if
    if (allocated(biochem_soa%state%LeafMassMin)) then
      deallocate(biochem_soa%state%LeafMassMin)
    end if
    if (allocated(biochem_soa%state%StemMassMin)) then
      deallocate(biochem_soa%state%StemMassMin)
    end if
    if (allocated(biochem_soa%state%CarbonFracToLeaf)) then
      deallocate(biochem_soa%state%CarbonFracToLeaf)
    end if
    if (allocated(biochem_soa%state%CarbonFracToRoot)) then
      deallocate(biochem_soa%state%CarbonFracToRoot)
    end if
    if (allocated(biochem_soa%state%CarbonFracToWood)) then
      deallocate(biochem_soa%state%CarbonFracToWood)
    end if
    if (allocated(biochem_soa%state%CarbonFracToStem)) then
      deallocate(biochem_soa%state%CarbonFracToStem)
    end if
    if (allocated(biochem_soa%state%WoodCarbonFrac)) then
      deallocate(biochem_soa%state%WoodCarbonFrac)
    end if
    if (allocated(biochem_soa%state%CarbonFracToWoodRoot)) then
      deallocate(biochem_soa%state%CarbonFracToWoodRoot)
    end if
    if (allocated(biochem_soa%state%MicroRespFactorSoilWater)) then
      deallocate(biochem_soa%state%MicroRespFactorSoilWater)
    end if
    if (allocated(biochem_soa%state%MicroRespFactorSoilTemp)) then
      deallocate(biochem_soa%state%MicroRespFactorSoilTemp)
    end if
    if (allocated(biochem_soa%state%RespFacNitrogenFoliage)) then
      deallocate(biochem_soa%state%RespFacNitrogenFoliage)
    end if
    if (allocated(biochem_soa%state%RespFacTemperature)) then
      deallocate(biochem_soa%state%RespFacTemperature)
    end if
    if (allocated(biochem_soa%state%RespReductionFac)) then
      deallocate(biochem_soa%state%RespReductionFac)
    end if
    if (allocated(biochem_soa%state%GrowDegreeDay)) then
      deallocate(biochem_soa%state%GrowDegreeDay)
    end if

    if (allocated(biochem_soa%param%DatePlanting)) then
      deallocate(biochem_soa%param%DatePlanting)
    end if
    if (allocated(biochem_soa%param%DateHarvest)) then
      deallocate(biochem_soa%param%DateHarvest)
    end if
    if (allocated(biochem_soa%param%QuantumEfficiency25C)) then
      deallocate(biochem_soa%param%QuantumEfficiency25C)
    end if
    if (allocated(biochem_soa%param%CarboxylRateMax25C)) then
      deallocate(biochem_soa%param%CarboxylRateMax25C)
    end if
    if (allocated(biochem_soa%param%CarboxylRateMaxQ10)) then
      deallocate(biochem_soa%param%CarboxylRateMaxQ10)
    end if
    if (allocated(biochem_soa%param%PhotosynPathC3)) then
      deallocate(biochem_soa%param%PhotosynPathC3)
    end if
    if (allocated(biochem_soa%param%SlopeConductToPhotosyn)) then
      deallocate(biochem_soa%param%SlopeConductToPhotosyn)
    end if
    if (allocated(biochem_soa%param%TemperatureMinPhotosyn)) then
      deallocate(biochem_soa%param%TemperatureMinPhotosyn)
    end if
    if (allocated(biochem_soa%param%LeafAreaPerMass1side)) then
      deallocate(biochem_soa%param%LeafAreaPerMass1side)
    end if
    if (allocated(biochem_soa%param%NitrogenConcFoliageMax)) then
      deallocate(biochem_soa%param%NitrogenConcFoliageMax)
    end if
    if (allocated(biochem_soa%param%WoodToRootRatio)) then
      deallocate(biochem_soa%param%WoodToRootRatio)
    end if
    if (allocated(biochem_soa%param%WoodPoolIndex)) then
      deallocate(biochem_soa%param%WoodPoolIndex)
    end if
    if (allocated(biochem_soa%param%TurnoverCoeffLeafVeg)) then
      deallocate(biochem_soa%param%TurnoverCoeffLeafVeg)
    end if
    if (allocated(biochem_soa%param%LeafDeathWaterCoeffVeg)) then
      deallocate(biochem_soa%param%LeafDeathWaterCoeffVeg)
    end if
    if (allocated(biochem_soa%param%LeafDeathTempCoeffVeg)) then
      deallocate(biochem_soa%param%LeafDeathTempCoeffVeg)
    end if
    if (allocated(biochem_soa%param%MicroRespCoeff)) then
      deallocate(biochem_soa%param%MicroRespCoeff)
    end if
    if (allocated(biochem_soa%param%RespMaintQ10)) then
      deallocate(biochem_soa%param%RespMaintQ10)
    end if
    if (allocated(biochem_soa%param%RespMaintLeaf25C)) then
      deallocate(biochem_soa%param%RespMaintLeaf25C)
    end if
    if (allocated(biochem_soa%param%RespMaintStem25C)) then
      deallocate(biochem_soa%param%RespMaintStem25C)
    end if
    if (allocated(biochem_soa%param%RespMaintRoot25C)) then
      deallocate(biochem_soa%param%RespMaintRoot25C)
    end if
    if (allocated(biochem_soa%param%RespMaintGrain25C)) then
      deallocate(biochem_soa%param%RespMaintGrain25C)
    end if
    if (allocated(biochem_soa%param%GrowthRespFrac)) then
      deallocate(biochem_soa%param%GrowthRespFrac)
    end if
    if (allocated(biochem_soa%param%TemperaureLeafFreeze)) then
      deallocate(biochem_soa%param%TemperaureLeafFreeze)
    end if
    if (allocated(biochem_soa%param%LeafAreaPerBiomass)) then
      deallocate(biochem_soa%param%LeafAreaPerBiomass)
    end if
    if (allocated(biochem_soa%param%TempBaseGrowDegDay)) then
      deallocate(biochem_soa%param%TempBaseGrowDegDay)
    end if
    if (allocated(biochem_soa%param%TempMaxGrowDegDay)) then
      deallocate(biochem_soa%param%TempMaxGrowDegDay)
    end if
    if (allocated(biochem_soa%param%GrowDegDayEmerg)) then
      deallocate(biochem_soa%param%GrowDegDayEmerg)
    end if
    if (allocated(biochem_soa%param%GrowDegDayInitVeg)) then
      deallocate(biochem_soa%param%GrowDegDayInitVeg)
    end if
    if (allocated(biochem_soa%param%GrowDegDayPostVeg)) then
      deallocate(biochem_soa%param%GrowDegDayPostVeg)
    end if
    if (allocated(biochem_soa%param%GrowDegDayInitReprod)) then
      deallocate(biochem_soa%param%GrowDegDayInitReprod)
    end if
    if (allocated(biochem_soa%param%GrowDegDayMature)) then
      deallocate(biochem_soa%param%GrowDegDayMature)
    end if
    if (allocated(biochem_soa%param%PhotosynRadFrac)) then
      deallocate(biochem_soa%param%PhotosynRadFrac)
    end if
    if (allocated(biochem_soa%param%TempMinCarbonAssim)) then
      deallocate(biochem_soa%param%TempMinCarbonAssim)
    end if
    if (allocated(biochem_soa%param%TempMaxCarbonAssim)) then
      deallocate(biochem_soa%param%TempMaxCarbonAssim)
    end if
    if (allocated(biochem_soa%param%TempMaxCarbonAssimMax)) then
      deallocate(biochem_soa%param%TempMaxCarbonAssimMax)
    end if
    if (allocated(biochem_soa%param%CarbonAssimRefMax)) then
      deallocate(biochem_soa%param%CarbonAssimRefMax)
    end if
    if (allocated(biochem_soa%param%LightExtCoeff)) then
      deallocate(biochem_soa%param%LightExtCoeff)
    end if
    if (allocated(biochem_soa%param%LightUseEfficiency)) then
      deallocate(biochem_soa%param%LightUseEfficiency)
    end if
    if (allocated(biochem_soa%param%CarbonAssimReducFac)) then
      deallocate(biochem_soa%param%CarbonAssimReducFac)
    end if
    if (allocated(biochem_soa%param%StemAreaIndexMin)) then
      deallocate(biochem_soa%param%StemAreaIndexMin)
    end if
    if (allocated(biochem_soa%param%WoodAllocFac)) then
      deallocate(biochem_soa%param%WoodAllocFac)
    end if
    if (allocated(biochem_soa%param%WaterStressCoeff)) then
      deallocate(biochem_soa%param%WaterStressCoeff)
    end if
    if (allocated(biochem_soa%param%LeafAreaIndexMin)) then
      deallocate(biochem_soa%param%LeafAreaIndexMin)
    end if
    if (allocated(biochem_soa%param%TurnoverCoeffRootVeg)) then
      deallocate(biochem_soa%param%TurnoverCoeffRootVeg)
    end if
    if (allocated(biochem_soa%param%WoodRespCoeff)) then
      deallocate(biochem_soa%param%WoodRespCoeff)
    end if
    if (allocated(biochem_soa%param%LeafDeathTempCoeffCrop)) then
      deallocate(biochem_soa%param%LeafDeathTempCoeffCrop)
    end if
    if (allocated(biochem_soa%param%LeafDeathWaterCoeffCrop)) then
      deallocate(biochem_soa%param%LeafDeathWaterCoeffCrop)
    end if
    if (allocated(biochem_soa%param%CarbohydrLeafToGrain)) then
      deallocate(biochem_soa%param%CarbohydrLeafToGrain)
    end if
    if (allocated(biochem_soa%param%CarbohydrStemToGrain)) then
      deallocate(biochem_soa%param%CarbohydrStemToGrain)
    end if
    if (allocated(biochem_soa%param%CarbohydrRootToGrain)) then
      deallocate(biochem_soa%param%CarbohydrRootToGrain)
    end if
    if (allocated(biochem_soa%param%CarbohydrFracToLeaf)) then
      deallocate(biochem_soa%param%CarbohydrFracToLeaf)
    end if
    if (allocated(biochem_soa%param%CarbohydrFracToStem)) then
      deallocate(biochem_soa%param%CarbohydrFracToStem)
    end if
    if (allocated(biochem_soa%param%CarbohydrFracToRoot)) then
      deallocate(biochem_soa%param%CarbohydrFracToRoot)
    end if
    if (allocated(biochem_soa%param%CarbohydrFracToGrain)) then
      deallocate(biochem_soa%param%CarbohydrFracToGrain)
    end if
    if (allocated(biochem_soa%param%TurnoverCoeffLeafCrop)) then
      deallocate(biochem_soa%param%TurnoverCoeffLeafCrop)
    end if
    if (allocated(biochem_soa%param%TurnoverCoeffStemCrop)) then
      deallocate(biochem_soa%param%TurnoverCoeffStemCrop)
    end if
    if (allocated(biochem_soa%param%TurnoverCoeffRootCrop)) then
      deallocate(biochem_soa%param%TurnoverCoeffRootCrop)
    end if

    call WaterSoaDeallocate()

  end subroutine SoaDeallocateAll

end module NoahmpGpuSoaAllocMod

