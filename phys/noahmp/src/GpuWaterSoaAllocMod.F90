module NoahmpGpuWaterSoaAllocMod

  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none
  private

  public :: WaterSoaAllocate
  public :: WaterSoaDeallocate

contains

  subroutine WaterSoaAllocate(ncol)

    integer, intent(in) :: ncol

    if (ncol < 1) error stop 'WaterSoaAllocate: ncol must be positive'

    allocate(water_soa%flux%RainfallRefHeight(ncol))
    allocate(water_soa%flux%SnowfallRefHeight(ncol))
    allocate(water_soa%flux%PrecipTotRefHeight(ncol))
    allocate(water_soa%flux%PrecipConvTotRefHeight(ncol))
    allocate(water_soa%flux%PrecipLargeSclRefHeight(ncol))
    allocate(water_soa%flux%EvapCanopyNet(ncol))
    allocate(water_soa%flux%Transpiration(ncol))
    allocate(water_soa%flux%EvapCanopyLiq(ncol))
    allocate(water_soa%flux%DewCanopyLiq(ncol))
    allocate(water_soa%flux%FrostCanopyIce(ncol))
    allocate(water_soa%flux%SublimCanopyIce(ncol))
    allocate(water_soa%flux%MeltCanopyIce(ncol))
    allocate(water_soa%flux%FreezeCanopyLiq(ncol))
    allocate(water_soa%flux%SnowfallGround(ncol))
    allocate(water_soa%flux%SnowDepthIncr(ncol))
    allocate(water_soa%flux%FrostSnowSfcIce(ncol))
    allocate(water_soa%flux%SublimSnowSfcIce(ncol))
    allocate(water_soa%flux%RainfallGround(ncol))
    allocate(water_soa%flux%SnowBotOutflow(ncol))
    allocate(water_soa%flux%GlacierExcessFlow(ncol))
    allocate(water_soa%flux%IrrigationRateFlood(ncol))
    allocate(water_soa%flux%IrrigationRateMicro(ncol))
    allocate(water_soa%flux%IrrigationRateSprinkler(ncol))
    allocate(water_soa%flux%IrriEvapLossSprinkler(ncol))
    allocate(water_soa%flux%SoilSfcInflow(ncol))
    allocate(water_soa%flux%RunoffSurface(ncol))
    allocate(water_soa%flux%RunoffSubsurface(ncol))
    allocate(water_soa%flux%InfilRateSfc(ncol))
    allocate(water_soa%flux%EvapSoilSfcLiq(ncol))
    allocate(water_soa%flux%DrainSoilBot(ncol))
    allocate(water_soa%flux%TileDrain(ncol))
    allocate(water_soa%flux%RechargeGw(ncol))
    allocate(water_soa%flux%DischargeGw(ncol))
    allocate(water_soa%flux%VaporizeGrd(ncol))
    allocate(water_soa%flux%CondenseVapGrd(ncol))
    allocate(water_soa%flux%DewSoilSfcLiq(ncol))
    allocate(water_soa%flux%EvapIrriSprinkler(ncol))
    allocate(water_soa%flux%InterceptCanopyRain(ncol))
    allocate(water_soa%flux%DripCanopyRain(ncol))
    allocate(water_soa%flux%ThroughfallRain(ncol))
    allocate(water_soa%flux%InterceptCanopySnow(ncol))
    allocate(water_soa%flux%DripCanopySnow(ncol))
    allocate(water_soa%flux%ThroughfallSnow(ncol))
    allocate(water_soa%flux%EvapGroundNet(ncol))
    allocate(water_soa%flux%MeltGroundSnow(ncol))
    allocate(water_soa%flux%WaterToAtmosTotal(ncol))
    allocate(water_soa%flux%EvapSoilSfcLiqAcc(ncol))
    allocate(water_soa%flux%SoilSfcInflowAcc(ncol))
    allocate(water_soa%flux%SfcWaterTotChgAcc(ncol))
    allocate(water_soa%flux%PrecipTotAcc(ncol))
    allocate(water_soa%flux%EvapCanopyNetAcc(ncol))
    allocate(water_soa%flux%TranspirationAcc(ncol))
    allocate(water_soa%flux%EvapGroundNetAcc(ncol))
    allocate(water_soa%flux%GlacierExcessFlowAcc(ncol))
    allocate(water_soa%flux%EvapSoilSfcLiqMean(ncol))
    allocate(water_soa%flux%SoilSfcInflowMean(ncol))
    allocate(water_soa%flux%TranspWatLossSoil(ncol, 1:4))
    allocate(water_soa%flux%TranspWatLossSoilAcc(ncol, 1:4))
    allocate(water_soa%flux%TranspWatLossSoilMean(ncol, 1:4))
    allocate(water_soa%flux%CompactionSnowAging(ncol, -2:0))
    allocate(water_soa%flux%CompactionSnowBurden(ncol, -2:0))
    allocate(water_soa%flux%CompactionSnowMelt(ncol, -2:0))
    allocate(water_soa%flux%CompactionSnowTot(ncol, -2:0))
    allocate(water_soa%flux%OutflowSnowLayer(ncol, -2:0))
    allocate(water_soa%flux%SnowFreezeRate(ncol, -2:0))

    allocate(water_soa%state%IrrigationCntSprinkler(ncol))
    allocate(water_soa%state%IrrigationCntMicro(ncol))
    allocate(water_soa%state%IrrigationCntFlood(ncol))
    allocate(water_soa%state%CanopyTotalWater(ncol))
    allocate(water_soa%state%CanopyWetFrac(ncol))
    allocate(water_soa%state%SnowfallDensity(ncol))
    allocate(water_soa%state%CanopyLiqWater(ncol))
    allocate(water_soa%state%CanopyIce(ncol))
    allocate(water_soa%state%CanopyIceMax(ncol))
    allocate(water_soa%state%CanopyLiqWaterMax(ncol))
    allocate(water_soa%state%SnowDepth(ncol))
    allocate(water_soa%state%SnowWaterEquiv(ncol))
    allocate(water_soa%state%SnowWaterEquivPrev(ncol))
    allocate(water_soa%state%PondSfcThinSnwMelt(ncol))
    allocate(water_soa%state%PondSfcThinSnwComb(ncol))
    allocate(water_soa%state%PondSfcThinSnwTrans(ncol))
    allocate(water_soa%state%IrrigationFracFlood(ncol))
    allocate(water_soa%state%IrrigationAmtFlood(ncol))
    allocate(water_soa%state%IrrigationFracMicro(ncol))
    allocate(water_soa%state%IrrigationAmtMicro(ncol))
    allocate(water_soa%state%IrrigationFracSprinkler(ncol))
    allocate(water_soa%state%IrrigationAmtSprinkler(ncol))
    allocate(water_soa%state%WaterTableDepth(ncol))
    allocate(water_soa%state%SoilIceMax(ncol))
    allocate(water_soa%state%SoilLiqWaterMin(ncol))
    allocate(water_soa%state%SoilSaturateFrac(ncol))
    allocate(water_soa%state%SoilImpervFracMax(ncol))
    allocate(water_soa%state%SoilMoistureToWT(ncol))
    allocate(water_soa%state%RechargeGwDeepWT(ncol))
    allocate(water_soa%state%RechargeGwShallowWT(ncol))
    allocate(water_soa%state%SoilSaturationExcess(ncol))
    allocate(water_soa%state%WaterTableHydro(ncol))
    allocate(water_soa%state%TileDrainFrac(ncol))
    allocate(water_soa%state%WaterStorageAquifer(ncol))
    allocate(water_soa%state%WaterStorageSoilAqf(ncol))
    allocate(water_soa%state%WaterStorageLake(ncol))
    allocate(water_soa%state%WaterStorageWetland(ncol))
    allocate(water_soa%state%WaterHeadSfc(ncol))
    allocate(water_soa%state%IrrigationFracGrid(ncol))
    allocate(water_soa%state%PrecipAreaFrac(ncol))
    allocate(water_soa%state%SnowCoverFrac(ncol))
    allocate(water_soa%state%SoilTranspFacAcc(ncol))
    allocate(water_soa%state%FrozenPrecipFrac(ncol))
    allocate(water_soa%state%SoilWaterRootZone(ncol))
    allocate(water_soa%state%SoilWaterStress(ncol))
    allocate(water_soa%state%WaterStorageTotBeg(ncol))
    allocate(water_soa%state%WaterBalanceError(ncol))
    allocate(water_soa%state%WaterStorageTotEnd(ncol))
    allocate(water_soa%state%SnowRadiusFresh(ncol))
    allocate(water_soa%state%IndexPhaseChange(ncol, -2:4))
    allocate(water_soa%state%SnowIce(ncol, -2:0))
    allocate(water_soa%state%SnowLiqWater(ncol, -2:0))
    allocate(water_soa%state%SnowIceFracPrev(ncol, -2:0))
    allocate(water_soa%state%SnowIceFrac(ncol, -2:0))
    allocate(water_soa%state%SoilIceFrac(ncol, 1:4))
    allocate(water_soa%state%SnowEffPorosity(ncol, -2:0))
    allocate(water_soa%state%SoilLiqWater(ncol, 1:4))
    allocate(water_soa%state%SoilIce(ncol, 1:4))
    allocate(water_soa%state%SoilMoisture(ncol, 1:4))
    allocate(water_soa%state%SoilImpervFrac(ncol, 1:4))
    allocate(water_soa%state%SoilWatConductivity(ncol, 1:4))
    allocate(water_soa%state%SoilWatDiffusivity(ncol, 1:4))
    allocate(water_soa%state%SoilEffPorosity(ncol, 1:4))
    allocate(water_soa%state%SoilMoistureEqui(ncol, 1:4))
    allocate(water_soa%state%SoilTranspFac(ncol, 1:4))
    allocate(water_soa%state%SnowIceVol(ncol, -2:0))
    allocate(water_soa%state%SnowLiqWaterVol(ncol, -2:0))
    allocate(water_soa%state%SoilSupercoolWater(ncol, -2:4))
    allocate(water_soa%state%SoilMatPotential(ncol, 1:4))
    allocate(water_soa%state%SnowRadius(ncol, -2:0))
    allocate(water_soa%state%MassBChydropho(ncol, -2:0))
    allocate(water_soa%state%MassBChydrophi(ncol, -2:0))
    allocate(water_soa%state%MassOChydropho(ncol, -2:0))
    allocate(water_soa%state%MassOChydrophi(ncol, -2:0))
    allocate(water_soa%state%MassDust1(ncol, -2:0))
    allocate(water_soa%state%MassDust2(ncol, -2:0))
    allocate(water_soa%state%MassDust3(ncol, -2:0))
    allocate(water_soa%state%MassDust4(ncol, -2:0))
    allocate(water_soa%state%MassDust5(ncol, -2:0))
    allocate(water_soa%state%MassConcBChydropho(ncol, -2:0))
    allocate(water_soa%state%MassConcBChydrophi(ncol, -2:0))
    allocate(water_soa%state%MassConcOChydropho(ncol, -2:0))
    allocate(water_soa%state%MassConcOChydrophi(ncol, -2:0))
    allocate(water_soa%state%MassConcDust1(ncol, -2:0))
    allocate(water_soa%state%MassConcDust2(ncol, -2:0))
    allocate(water_soa%state%MassConcDust3(ncol, -2:0))
    allocate(water_soa%state%MassConcDust4(ncol, -2:0))
    allocate(water_soa%state%MassConcDust5(ncol, -2:0))

    allocate(water_soa%param%DrainSoilLayerInd(ncol))
    allocate(water_soa%param%TileDrainTubeDepth(ncol))
    allocate(water_soa%param%NumSoilLayerRoot(ncol))
    allocate(water_soa%param%IrriStopDayBfHarvest(ncol))
    allocate(water_soa%param%CanopyLiqHoldCap(ncol))
    allocate(water_soa%param%SnowCompactBurdenFac(ncol))
    allocate(water_soa%param%SnowCompactAgingFac1(ncol))
    allocate(water_soa%param%SnowCompactAgingFac2(ncol))
    allocate(water_soa%param%SnowCompactAgingFac3(ncol))
    allocate(water_soa%param%SnowCompactAgingMax(ncol))
    allocate(water_soa%param%SnowViscosityCoeff(ncol))
    allocate(water_soa%param%SnowCompactmAR24(ncol))
    allocate(water_soa%param%SnowCompactbAR24(ncol))
    allocate(water_soa%param%SnowCompactP1AR24(ncol))
    allocate(water_soa%param%SnowCompactP2AR24(ncol))
    allocate(water_soa%param%SnowCompactP3AR24(ncol))
    allocate(water_soa%param%BurdenFacUpAR24(ncol))
    allocate(water_soa%param%SnowCoverM1AR25(ncol))
    allocate(water_soa%param%SnowCoverM2AR25(ncol))
    allocate(water_soa%param%SnowCoverFac1AR25(ncol))
    allocate(water_soa%param%SnowCoverFac2AR25(ncol))
    allocate(water_soa%param%SnowLiqFracMax(ncol))
    allocate(water_soa%param%SnowLiqHoldCap(ncol))
    allocate(water_soa%param%SnowLiqReleaseFac(ncol))
    allocate(water_soa%param%IrriFloodRateFac(ncol))
    allocate(water_soa%param%IrriMicroRate(ncol))
    allocate(water_soa%param%SoilInfilMaxCoeff(ncol))
    allocate(water_soa%param%SoilImpervFracCoeff(ncol))
    allocate(water_soa%param%InfilFacVic(ncol))
    allocate(water_soa%param%TensionWatDistrInfl(ncol))
    allocate(water_soa%param%TensionWatDistrShp(ncol))
    allocate(water_soa%param%FreeWatDistrShp(ncol))
    allocate(water_soa%param%InfilHeteroDynVic(ncol))
    allocate(water_soa%param%InfilCapillaryDynVic(ncol))
    allocate(water_soa%param%InfilFacDynVic(ncol))
    allocate(water_soa%param%SoilDrainSlope(ncol))
    allocate(water_soa%param%TileDrainCoeffSp(ncol))
    allocate(water_soa%param%DrainFacSoilWat(ncol))
    allocate(water_soa%param%TileDrainCoeff(ncol))
    allocate(water_soa%param%DrainDepthToImperv(ncol))
    allocate(water_soa%param%LateralWatCondFac(ncol))
    allocate(water_soa%param%TileDrainDepth(ncol))
    allocate(water_soa%param%DrainTubeDist(ncol))
    allocate(water_soa%param%DrainTubeRadius(ncol))
    allocate(water_soa%param%DrainWatDepToImperv(ncol))
    allocate(water_soa%param%RunoffDecayFac(ncol))
    allocate(water_soa%param%BaseflowCoeff(ncol))
    allocate(water_soa%param%GridTopoIndex(ncol))
    allocate(water_soa%param%SoilSfcSatFracMax(ncol))
    allocate(water_soa%param%SpecYieldGw(ncol))
    allocate(water_soa%param%MicroPoreContent(ncol))
    allocate(water_soa%param%WaterStorageLakeMax(ncol))
    allocate(water_soa%param%SnoWatEqvMaxGlacier(ncol))
    allocate(water_soa%param%SoilConductivityRef(ncol))
    allocate(water_soa%param%SoilInfilFacRef(ncol))
    allocate(water_soa%param%GroundFrzCoeff(ncol))
    allocate(water_soa%param%IrriTriggerLaiMin(ncol))
    allocate(water_soa%param%SoilWatDeficitAllow(ncol))
    allocate(water_soa%param%IrriFloodLossFrac(ncol))
    allocate(water_soa%param%IrriSprinklerRate(ncol))
    allocate(water_soa%param%IrriFracThreshold(ncol))
    allocate(water_soa%param%IrriStopPrecipThr(ncol))
    allocate(water_soa%param%SnowfallDensityMax(ncol))
    allocate(water_soa%param%SnowMassFullCoverOld(ncol))
    allocate(water_soa%param%SoilMatPotentialWilt(ncol))
    allocate(water_soa%param%SnowMeltFac(ncol))
    allocate(water_soa%param%SnowCoverFac(ncol))
    allocate(water_soa%param%WetlandCapMax(ncol))
    allocate(water_soa%param%SnowRadiusMin(ncol))
    allocate(water_soa%param%FreshSnowRadiusMax(ncol))
    allocate(water_soa%param%SnowRadiusRefrz(ncol))
    allocate(water_soa%param%ScavEffMeltScale(ncol))
    allocate(water_soa%param%ScavEffMeltBCphi(ncol))
    allocate(water_soa%param%ScavEffMeltBCpho(ncol))
    allocate(water_soa%param%ScavEffMeltOCphi(ncol))
    allocate(water_soa%param%ScavEffMeltOCpho(ncol))
    allocate(water_soa%param%ScavEffMeltDust1(ncol))
    allocate(water_soa%param%ScavEffMeltDust2(ncol))
    allocate(water_soa%param%ScavEffMeltDust3(ncol))
    allocate(water_soa%param%ScavEffMeltDust4(ncol))
    allocate(water_soa%param%ScavEffMeltDust5(ncol))
    allocate(water_soa%param%SnowRadiusMax(ncol))
    allocate(water_soa%param%SnowWetAgeC1Brun89(ncol))
    allocate(water_soa%param%SnowWetAgeC2Brun89(ncol))
    allocate(water_soa%param%SnowAgeScaleFac(ncol))
    allocate(water_soa%param%SoilMoistureSat(ncol, 1:4))
    allocate(water_soa%param%SoilMoistureWilt(ncol, 1:4))
    allocate(water_soa%param%SoilMoistureFieldCap(ncol, 1:4))
    allocate(water_soa%param%SoilMoistureDry(ncol, 1:4))
    allocate(water_soa%param%SoilWatDiffusivitySat(ncol, 1:4))
    allocate(water_soa%param%SoilWatConductivitySat(ncol, 1:4))
    allocate(water_soa%param%SoilExpCoeffB(ncol, 1:4))
    allocate(water_soa%param%SoilMatPotentialSat(ncol, 1:4))
    allocate(water_soa%param%snowage_tau(ncol, 1:1, 1:1, 1:1))
    allocate(water_soa%param%snowage_kappa(ncol, 1:1, 1:1, 1:1))
    allocate(water_soa%param%snowage_drdt0(ncol, 1:1, 1:1, 1:1))


    !$acc update device(water_soa)

  end subroutine WaterSoaAllocate

  subroutine WaterSoaDeallocate()

    if (allocated(water_soa%flux%RainfallRefHeight)) then
      deallocate(water_soa%flux%RainfallRefHeight)
    end if
    if (allocated(water_soa%flux%SnowfallRefHeight)) then
      deallocate(water_soa%flux%SnowfallRefHeight)
    end if
    if (allocated(water_soa%flux%PrecipTotRefHeight)) then
      deallocate(water_soa%flux%PrecipTotRefHeight)
    end if
    if (allocated(water_soa%flux%PrecipConvTotRefHeight)) then
      deallocate(water_soa%flux%PrecipConvTotRefHeight)
    end if
    if (allocated(water_soa%flux%PrecipLargeSclRefHeight)) then
      deallocate(water_soa%flux%PrecipLargeSclRefHeight)
    end if
    if (allocated(water_soa%flux%EvapCanopyNet)) then
      deallocate(water_soa%flux%EvapCanopyNet)
    end if
    if (allocated(water_soa%flux%Transpiration)) then
      deallocate(water_soa%flux%Transpiration)
    end if
    if (allocated(water_soa%flux%EvapCanopyLiq)) then
      deallocate(water_soa%flux%EvapCanopyLiq)
    end if
    if (allocated(water_soa%flux%DewCanopyLiq)) then
      deallocate(water_soa%flux%DewCanopyLiq)
    end if
    if (allocated(water_soa%flux%FrostCanopyIce)) then
      deallocate(water_soa%flux%FrostCanopyIce)
    end if
    if (allocated(water_soa%flux%SublimCanopyIce)) then
      deallocate(water_soa%flux%SublimCanopyIce)
    end if
    if (allocated(water_soa%flux%MeltCanopyIce)) then
      deallocate(water_soa%flux%MeltCanopyIce)
    end if
    if (allocated(water_soa%flux%FreezeCanopyLiq)) then
      deallocate(water_soa%flux%FreezeCanopyLiq)
    end if
    if (allocated(water_soa%flux%SnowfallGround)) then
      deallocate(water_soa%flux%SnowfallGround)
    end if
    if (allocated(water_soa%flux%SnowDepthIncr)) then
      deallocate(water_soa%flux%SnowDepthIncr)
    end if
    if (allocated(water_soa%flux%FrostSnowSfcIce)) then
      deallocate(water_soa%flux%FrostSnowSfcIce)
    end if
    if (allocated(water_soa%flux%SublimSnowSfcIce)) then
      deallocate(water_soa%flux%SublimSnowSfcIce)
    end if
    if (allocated(water_soa%flux%RainfallGround)) then
      deallocate(water_soa%flux%RainfallGround)
    end if
    if (allocated(water_soa%flux%SnowBotOutflow)) then
      deallocate(water_soa%flux%SnowBotOutflow)
    end if
    if (allocated(water_soa%flux%GlacierExcessFlow)) then
      deallocate(water_soa%flux%GlacierExcessFlow)
    end if
    if (allocated(water_soa%flux%IrrigationRateFlood)) then
      deallocate(water_soa%flux%IrrigationRateFlood)
    end if
    if (allocated(water_soa%flux%IrrigationRateMicro)) then
      deallocate(water_soa%flux%IrrigationRateMicro)
    end if
    if (allocated(water_soa%flux%IrrigationRateSprinkler)) then
      deallocate(water_soa%flux%IrrigationRateSprinkler)
    end if
    if (allocated(water_soa%flux%IrriEvapLossSprinkler)) then
      deallocate(water_soa%flux%IrriEvapLossSprinkler)
    end if
    if (allocated(water_soa%flux%SoilSfcInflow)) then
      deallocate(water_soa%flux%SoilSfcInflow)
    end if
    if (allocated(water_soa%flux%RunoffSurface)) then
      deallocate(water_soa%flux%RunoffSurface)
    end if
    if (allocated(water_soa%flux%RunoffSubsurface)) then
      deallocate(water_soa%flux%RunoffSubsurface)
    end if
    if (allocated(water_soa%flux%InfilRateSfc)) then
      deallocate(water_soa%flux%InfilRateSfc)
    end if
    if (allocated(water_soa%flux%EvapSoilSfcLiq)) then
      deallocate(water_soa%flux%EvapSoilSfcLiq)
    end if
    if (allocated(water_soa%flux%DrainSoilBot)) then
      deallocate(water_soa%flux%DrainSoilBot)
    end if
    if (allocated(water_soa%flux%TileDrain)) then
      deallocate(water_soa%flux%TileDrain)
    end if
    if (allocated(water_soa%flux%RechargeGw)) then
      deallocate(water_soa%flux%RechargeGw)
    end if
    if (allocated(water_soa%flux%DischargeGw)) then
      deallocate(water_soa%flux%DischargeGw)
    end if
    if (allocated(water_soa%flux%VaporizeGrd)) then
      deallocate(water_soa%flux%VaporizeGrd)
    end if
    if (allocated(water_soa%flux%CondenseVapGrd)) then
      deallocate(water_soa%flux%CondenseVapGrd)
    end if
    if (allocated(water_soa%flux%DewSoilSfcLiq)) then
      deallocate(water_soa%flux%DewSoilSfcLiq)
    end if
    if (allocated(water_soa%flux%EvapIrriSprinkler)) then
      deallocate(water_soa%flux%EvapIrriSprinkler)
    end if
    if (allocated(water_soa%flux%InterceptCanopyRain)) then
      deallocate(water_soa%flux%InterceptCanopyRain)
    end if
    if (allocated(water_soa%flux%DripCanopyRain)) then
      deallocate(water_soa%flux%DripCanopyRain)
    end if
    if (allocated(water_soa%flux%ThroughfallRain)) then
      deallocate(water_soa%flux%ThroughfallRain)
    end if
    if (allocated(water_soa%flux%InterceptCanopySnow)) then
      deallocate(water_soa%flux%InterceptCanopySnow)
    end if
    if (allocated(water_soa%flux%DripCanopySnow)) then
      deallocate(water_soa%flux%DripCanopySnow)
    end if
    if (allocated(water_soa%flux%ThroughfallSnow)) then
      deallocate(water_soa%flux%ThroughfallSnow)
    end if
    if (allocated(water_soa%flux%EvapGroundNet)) then
      deallocate(water_soa%flux%EvapGroundNet)
    end if
    if (allocated(water_soa%flux%MeltGroundSnow)) then
      deallocate(water_soa%flux%MeltGroundSnow)
    end if
    if (allocated(water_soa%flux%WaterToAtmosTotal)) then
      deallocate(water_soa%flux%WaterToAtmosTotal)
    end if
    if (allocated(water_soa%flux%EvapSoilSfcLiqAcc)) then
      deallocate(water_soa%flux%EvapSoilSfcLiqAcc)
    end if
    if (allocated(water_soa%flux%SoilSfcInflowAcc)) then
      deallocate(water_soa%flux%SoilSfcInflowAcc)
    end if
    if (allocated(water_soa%flux%SfcWaterTotChgAcc)) then
      deallocate(water_soa%flux%SfcWaterTotChgAcc)
    end if
    if (allocated(water_soa%flux%PrecipTotAcc)) then
      deallocate(water_soa%flux%PrecipTotAcc)
    end if
    if (allocated(water_soa%flux%EvapCanopyNetAcc)) then
      deallocate(water_soa%flux%EvapCanopyNetAcc)
    end if
    if (allocated(water_soa%flux%TranspirationAcc)) then
      deallocate(water_soa%flux%TranspirationAcc)
    end if
    if (allocated(water_soa%flux%EvapGroundNetAcc)) then
      deallocate(water_soa%flux%EvapGroundNetAcc)
    end if
    if (allocated(water_soa%flux%GlacierExcessFlowAcc)) then
      deallocate(water_soa%flux%GlacierExcessFlowAcc)
    end if
    if (allocated(water_soa%flux%EvapSoilSfcLiqMean)) then
      deallocate(water_soa%flux%EvapSoilSfcLiqMean)
    end if
    if (allocated(water_soa%flux%SoilSfcInflowMean)) then
      deallocate(water_soa%flux%SoilSfcInflowMean)
    end if
    if (allocated(water_soa%flux%TranspWatLossSoil)) then
      deallocate(water_soa%flux%TranspWatLossSoil)
    end if
    if (allocated(water_soa%flux%TranspWatLossSoilAcc)) then
      deallocate(water_soa%flux%TranspWatLossSoilAcc)
    end if
    if (allocated(water_soa%flux%TranspWatLossSoilMean)) then
      deallocate(water_soa%flux%TranspWatLossSoilMean)
    end if
    if (allocated(water_soa%flux%CompactionSnowAging)) then
      deallocate(water_soa%flux%CompactionSnowAging)
    end if
    if (allocated(water_soa%flux%CompactionSnowBurden)) then
      deallocate(water_soa%flux%CompactionSnowBurden)
    end if
    if (allocated(water_soa%flux%CompactionSnowMelt)) then
      deallocate(water_soa%flux%CompactionSnowMelt)
    end if
    if (allocated(water_soa%flux%CompactionSnowTot)) then
      deallocate(water_soa%flux%CompactionSnowTot)
    end if
    if (allocated(water_soa%flux%OutflowSnowLayer)) then
      deallocate(water_soa%flux%OutflowSnowLayer)
    end if
    if (allocated(water_soa%flux%SnowFreezeRate)) then
      deallocate(water_soa%flux%SnowFreezeRate)
    end if

    if (allocated(water_soa%state%IrrigationCntSprinkler)) then
      deallocate(water_soa%state%IrrigationCntSprinkler)
    end if
    if (allocated(water_soa%state%IrrigationCntMicro)) then
      deallocate(water_soa%state%IrrigationCntMicro)
    end if
    if (allocated(water_soa%state%IrrigationCntFlood)) then
      deallocate(water_soa%state%IrrigationCntFlood)
    end if
    if (allocated(water_soa%state%CanopyTotalWater)) then
      deallocate(water_soa%state%CanopyTotalWater)
    end if
    if (allocated(water_soa%state%CanopyWetFrac)) then
      deallocate(water_soa%state%CanopyWetFrac)
    end if
    if (allocated(water_soa%state%SnowfallDensity)) then
      deallocate(water_soa%state%SnowfallDensity)
    end if
    if (allocated(water_soa%state%CanopyLiqWater)) then
      deallocate(water_soa%state%CanopyLiqWater)
    end if
    if (allocated(water_soa%state%CanopyIce)) then
      deallocate(water_soa%state%CanopyIce)
    end if
    if (allocated(water_soa%state%CanopyIceMax)) then
      deallocate(water_soa%state%CanopyIceMax)
    end if
    if (allocated(water_soa%state%CanopyLiqWaterMax)) then
      deallocate(water_soa%state%CanopyLiqWaterMax)
    end if
    if (allocated(water_soa%state%SnowDepth)) then
      deallocate(water_soa%state%SnowDepth)
    end if
    if (allocated(water_soa%state%SnowWaterEquiv)) then
      deallocate(water_soa%state%SnowWaterEquiv)
    end if
    if (allocated(water_soa%state%SnowWaterEquivPrev)) then
      deallocate(water_soa%state%SnowWaterEquivPrev)
    end if
    if (allocated(water_soa%state%PondSfcThinSnwMelt)) then
      deallocate(water_soa%state%PondSfcThinSnwMelt)
    end if
    if (allocated(water_soa%state%PondSfcThinSnwComb)) then
      deallocate(water_soa%state%PondSfcThinSnwComb)
    end if
    if (allocated(water_soa%state%PondSfcThinSnwTrans)) then
      deallocate(water_soa%state%PondSfcThinSnwTrans)
    end if
    if (allocated(water_soa%state%IrrigationFracFlood)) then
      deallocate(water_soa%state%IrrigationFracFlood)
    end if
    if (allocated(water_soa%state%IrrigationAmtFlood)) then
      deallocate(water_soa%state%IrrigationAmtFlood)
    end if
    if (allocated(water_soa%state%IrrigationFracMicro)) then
      deallocate(water_soa%state%IrrigationFracMicro)
    end if
    if (allocated(water_soa%state%IrrigationAmtMicro)) then
      deallocate(water_soa%state%IrrigationAmtMicro)
    end if
    if (allocated(water_soa%state%IrrigationFracSprinkler)) then
      deallocate(water_soa%state%IrrigationFracSprinkler)
    end if
    if (allocated(water_soa%state%IrrigationAmtSprinkler)) then
      deallocate(water_soa%state%IrrigationAmtSprinkler)
    end if
    if (allocated(water_soa%state%WaterTableDepth)) then
      deallocate(water_soa%state%WaterTableDepth)
    end if
    if (allocated(water_soa%state%SoilIceMax)) then
      deallocate(water_soa%state%SoilIceMax)
    end if
    if (allocated(water_soa%state%SoilLiqWaterMin)) then
      deallocate(water_soa%state%SoilLiqWaterMin)
    end if
    if (allocated(water_soa%state%SoilSaturateFrac)) then
      deallocate(water_soa%state%SoilSaturateFrac)
    end if
    if (allocated(water_soa%state%SoilImpervFracMax)) then
      deallocate(water_soa%state%SoilImpervFracMax)
    end if
    if (allocated(water_soa%state%SoilMoistureToWT)) then
      deallocate(water_soa%state%SoilMoistureToWT)
    end if
    if (allocated(water_soa%state%RechargeGwDeepWT)) then
      deallocate(water_soa%state%RechargeGwDeepWT)
    end if
    if (allocated(water_soa%state%RechargeGwShallowWT)) then
      deallocate(water_soa%state%RechargeGwShallowWT)
    end if
    if (allocated(water_soa%state%SoilSaturationExcess)) then
      deallocate(water_soa%state%SoilSaturationExcess)
    end if
    if (allocated(water_soa%state%WaterTableHydro)) then
      deallocate(water_soa%state%WaterTableHydro)
    end if
    if (allocated(water_soa%state%TileDrainFrac)) then
      deallocate(water_soa%state%TileDrainFrac)
    end if
    if (allocated(water_soa%state%WaterStorageAquifer)) then
      deallocate(water_soa%state%WaterStorageAquifer)
    end if
    if (allocated(water_soa%state%WaterStorageSoilAqf)) then
      deallocate(water_soa%state%WaterStorageSoilAqf)
    end if
    if (allocated(water_soa%state%WaterStorageLake)) then
      deallocate(water_soa%state%WaterStorageLake)
    end if
    if (allocated(water_soa%state%WaterStorageWetland)) then
      deallocate(water_soa%state%WaterStorageWetland)
    end if
    if (allocated(water_soa%state%WaterHeadSfc)) then
      deallocate(water_soa%state%WaterHeadSfc)
    end if
    if (allocated(water_soa%state%IrrigationFracGrid)) then
      deallocate(water_soa%state%IrrigationFracGrid)
    end if
    if (allocated(water_soa%state%PrecipAreaFrac)) then
      deallocate(water_soa%state%PrecipAreaFrac)
    end if
    if (allocated(water_soa%state%SnowCoverFrac)) then
      deallocate(water_soa%state%SnowCoverFrac)
    end if
    if (allocated(water_soa%state%SoilTranspFacAcc)) then
      deallocate(water_soa%state%SoilTranspFacAcc)
    end if
    if (allocated(water_soa%state%FrozenPrecipFrac)) then
      deallocate(water_soa%state%FrozenPrecipFrac)
    end if
    if (allocated(water_soa%state%SoilWaterRootZone)) then
      deallocate(water_soa%state%SoilWaterRootZone)
    end if
    if (allocated(water_soa%state%SoilWaterStress)) then
      deallocate(water_soa%state%SoilWaterStress)
    end if
    if (allocated(water_soa%state%WaterStorageTotBeg)) then
      deallocate(water_soa%state%WaterStorageTotBeg)
    end if
    if (allocated(water_soa%state%WaterBalanceError)) then
      deallocate(water_soa%state%WaterBalanceError)
    end if
    if (allocated(water_soa%state%WaterStorageTotEnd)) then
      deallocate(water_soa%state%WaterStorageTotEnd)
    end if
    if (allocated(water_soa%state%SnowRadiusFresh)) then
      deallocate(water_soa%state%SnowRadiusFresh)
    end if
    if (allocated(water_soa%state%IndexPhaseChange)) then
      deallocate(water_soa%state%IndexPhaseChange)
    end if
    if (allocated(water_soa%state%SnowIce)) then
      deallocate(water_soa%state%SnowIce)
    end if
    if (allocated(water_soa%state%SnowLiqWater)) then
      deallocate(water_soa%state%SnowLiqWater)
    end if
    if (allocated(water_soa%state%SnowIceFracPrev)) then
      deallocate(water_soa%state%SnowIceFracPrev)
    end if
    if (allocated(water_soa%state%SnowIceFrac)) then
      deallocate(water_soa%state%SnowIceFrac)
    end if
    if (allocated(water_soa%state%SoilIceFrac)) then
      deallocate(water_soa%state%SoilIceFrac)
    end if
    if (allocated(water_soa%state%SnowEffPorosity)) then
      deallocate(water_soa%state%SnowEffPorosity)
    end if
    if (allocated(water_soa%state%SoilLiqWater)) then
      deallocate(water_soa%state%SoilLiqWater)
    end if
    if (allocated(water_soa%state%SoilIce)) then
      deallocate(water_soa%state%SoilIce)
    end if
    if (allocated(water_soa%state%SoilMoisture)) then
      deallocate(water_soa%state%SoilMoisture)
    end if
    if (allocated(water_soa%state%SoilImpervFrac)) then
      deallocate(water_soa%state%SoilImpervFrac)
    end if
    if (allocated(water_soa%state%SoilWatConductivity)) then
      deallocate(water_soa%state%SoilWatConductivity)
    end if
    if (allocated(water_soa%state%SoilWatDiffusivity)) then
      deallocate(water_soa%state%SoilWatDiffusivity)
    end if
    if (allocated(water_soa%state%SoilEffPorosity)) then
      deallocate(water_soa%state%SoilEffPorosity)
    end if
    if (allocated(water_soa%state%SoilMoistureEqui)) then
      deallocate(water_soa%state%SoilMoistureEqui)
    end if
    if (allocated(water_soa%state%SoilTranspFac)) then
      deallocate(water_soa%state%SoilTranspFac)
    end if
    if (allocated(water_soa%state%SnowIceVol)) then
      deallocate(water_soa%state%SnowIceVol)
    end if
    if (allocated(water_soa%state%SnowLiqWaterVol)) then
      deallocate(water_soa%state%SnowLiqWaterVol)
    end if
    if (allocated(water_soa%state%SoilSupercoolWater)) then
      deallocate(water_soa%state%SoilSupercoolWater)
    end if
    if (allocated(water_soa%state%SoilMatPotential)) then
      deallocate(water_soa%state%SoilMatPotential)
    end if
    if (allocated(water_soa%state%SnowRadius)) then
      deallocate(water_soa%state%SnowRadius)
    end if
    if (allocated(water_soa%state%MassBChydropho)) then
      deallocate(water_soa%state%MassBChydropho)
    end if
    if (allocated(water_soa%state%MassBChydrophi)) then
      deallocate(water_soa%state%MassBChydrophi)
    end if
    if (allocated(water_soa%state%MassOChydropho)) then
      deallocate(water_soa%state%MassOChydropho)
    end if
    if (allocated(water_soa%state%MassOChydrophi)) then
      deallocate(water_soa%state%MassOChydrophi)
    end if
    if (allocated(water_soa%state%MassDust1)) then
      deallocate(water_soa%state%MassDust1)
    end if
    if (allocated(water_soa%state%MassDust2)) then
      deallocate(water_soa%state%MassDust2)
    end if
    if (allocated(water_soa%state%MassDust3)) then
      deallocate(water_soa%state%MassDust3)
    end if
    if (allocated(water_soa%state%MassDust4)) then
      deallocate(water_soa%state%MassDust4)
    end if
    if (allocated(water_soa%state%MassDust5)) then
      deallocate(water_soa%state%MassDust5)
    end if
    if (allocated(water_soa%state%MassConcBChydropho)) then
      deallocate(water_soa%state%MassConcBChydropho)
    end if
    if (allocated(water_soa%state%MassConcBChydrophi)) then
      deallocate(water_soa%state%MassConcBChydrophi)
    end if
    if (allocated(water_soa%state%MassConcOChydropho)) then
      deallocate(water_soa%state%MassConcOChydropho)
    end if
    if (allocated(water_soa%state%MassConcOChydrophi)) then
      deallocate(water_soa%state%MassConcOChydrophi)
    end if
    if (allocated(water_soa%state%MassConcDust1)) then
      deallocate(water_soa%state%MassConcDust1)
    end if
    if (allocated(water_soa%state%MassConcDust2)) then
      deallocate(water_soa%state%MassConcDust2)
    end if
    if (allocated(water_soa%state%MassConcDust3)) then
      deallocate(water_soa%state%MassConcDust3)
    end if
    if (allocated(water_soa%state%MassConcDust4)) then
      deallocate(water_soa%state%MassConcDust4)
    end if
    if (allocated(water_soa%state%MassConcDust5)) then
      deallocate(water_soa%state%MassConcDust5)
    end if

    if (allocated(water_soa%param%DrainSoilLayerInd)) then
      deallocate(water_soa%param%DrainSoilLayerInd)
    end if
    if (allocated(water_soa%param%TileDrainTubeDepth)) then
      deallocate(water_soa%param%TileDrainTubeDepth)
    end if
    if (allocated(water_soa%param%NumSoilLayerRoot)) then
      deallocate(water_soa%param%NumSoilLayerRoot)
    end if
    if (allocated(water_soa%param%IrriStopDayBfHarvest)) then
      deallocate(water_soa%param%IrriStopDayBfHarvest)
    end if
    if (allocated(water_soa%param%CanopyLiqHoldCap)) then
      deallocate(water_soa%param%CanopyLiqHoldCap)
    end if
    if (allocated(water_soa%param%SnowCompactBurdenFac)) then
      deallocate(water_soa%param%SnowCompactBurdenFac)
    end if
    if (allocated(water_soa%param%SnowCompactAgingFac1)) then
      deallocate(water_soa%param%SnowCompactAgingFac1)
    end if
    if (allocated(water_soa%param%SnowCompactAgingFac2)) then
      deallocate(water_soa%param%SnowCompactAgingFac2)
    end if
    if (allocated(water_soa%param%SnowCompactAgingFac3)) then
      deallocate(water_soa%param%SnowCompactAgingFac3)
    end if
    if (allocated(water_soa%param%SnowCompactAgingMax)) then
      deallocate(water_soa%param%SnowCompactAgingMax)
    end if
    if (allocated(water_soa%param%SnowViscosityCoeff)) then
      deallocate(water_soa%param%SnowViscosityCoeff)
    end if
    if (allocated(water_soa%param%SnowCompactmAR24)) then
      deallocate(water_soa%param%SnowCompactmAR24)
    end if
    if (allocated(water_soa%param%SnowCompactbAR24)) then
      deallocate(water_soa%param%SnowCompactbAR24)
    end if
    if (allocated(water_soa%param%SnowCompactP1AR24)) then
      deallocate(water_soa%param%SnowCompactP1AR24)
    end if
    if (allocated(water_soa%param%SnowCompactP2AR24)) then
      deallocate(water_soa%param%SnowCompactP2AR24)
    end if
    if (allocated(water_soa%param%SnowCompactP3AR24)) then
      deallocate(water_soa%param%SnowCompactP3AR24)
    end if
    if (allocated(water_soa%param%BurdenFacUpAR24)) then
      deallocate(water_soa%param%BurdenFacUpAR24)
    end if
    if (allocated(water_soa%param%SnowCoverM1AR25)) then
      deallocate(water_soa%param%SnowCoverM1AR25)
    end if
    if (allocated(water_soa%param%SnowCoverM2AR25)) then
      deallocate(water_soa%param%SnowCoverM2AR25)
    end if
    if (allocated(water_soa%param%SnowCoverFac1AR25)) then
      deallocate(water_soa%param%SnowCoverFac1AR25)
    end if
    if (allocated(water_soa%param%SnowCoverFac2AR25)) then
      deallocate(water_soa%param%SnowCoverFac2AR25)
    end if
    if (allocated(water_soa%param%SnowLiqFracMax)) then
      deallocate(water_soa%param%SnowLiqFracMax)
    end if
    if (allocated(water_soa%param%SnowLiqHoldCap)) then
      deallocate(water_soa%param%SnowLiqHoldCap)
    end if
    if (allocated(water_soa%param%SnowLiqReleaseFac)) then
      deallocate(water_soa%param%SnowLiqReleaseFac)
    end if
    if (allocated(water_soa%param%IrriFloodRateFac)) then
      deallocate(water_soa%param%IrriFloodRateFac)
    end if
    if (allocated(water_soa%param%IrriMicroRate)) then
      deallocate(water_soa%param%IrriMicroRate)
    end if
    if (allocated(water_soa%param%SoilInfilMaxCoeff)) then
      deallocate(water_soa%param%SoilInfilMaxCoeff)
    end if
    if (allocated(water_soa%param%SoilImpervFracCoeff)) then
      deallocate(water_soa%param%SoilImpervFracCoeff)
    end if
    if (allocated(water_soa%param%InfilFacVic)) then
      deallocate(water_soa%param%InfilFacVic)
    end if
    if (allocated(water_soa%param%TensionWatDistrInfl)) then
      deallocate(water_soa%param%TensionWatDistrInfl)
    end if
    if (allocated(water_soa%param%TensionWatDistrShp)) then
      deallocate(water_soa%param%TensionWatDistrShp)
    end if
    if (allocated(water_soa%param%FreeWatDistrShp)) then
      deallocate(water_soa%param%FreeWatDistrShp)
    end if
    if (allocated(water_soa%param%InfilHeteroDynVic)) then
      deallocate(water_soa%param%InfilHeteroDynVic)
    end if
    if (allocated(water_soa%param%InfilCapillaryDynVic)) then
      deallocate(water_soa%param%InfilCapillaryDynVic)
    end if
    if (allocated(water_soa%param%InfilFacDynVic)) then
      deallocate(water_soa%param%InfilFacDynVic)
    end if
    if (allocated(water_soa%param%SoilDrainSlope)) then
      deallocate(water_soa%param%SoilDrainSlope)
    end if
    if (allocated(water_soa%param%TileDrainCoeffSp)) then
      deallocate(water_soa%param%TileDrainCoeffSp)
    end if
    if (allocated(water_soa%param%DrainFacSoilWat)) then
      deallocate(water_soa%param%DrainFacSoilWat)
    end if
    if (allocated(water_soa%param%TileDrainCoeff)) then
      deallocate(water_soa%param%TileDrainCoeff)
    end if
    if (allocated(water_soa%param%DrainDepthToImperv)) then
      deallocate(water_soa%param%DrainDepthToImperv)
    end if
    if (allocated(water_soa%param%LateralWatCondFac)) then
      deallocate(water_soa%param%LateralWatCondFac)
    end if
    if (allocated(water_soa%param%TileDrainDepth)) then
      deallocate(water_soa%param%TileDrainDepth)
    end if
    if (allocated(water_soa%param%DrainTubeDist)) then
      deallocate(water_soa%param%DrainTubeDist)
    end if
    if (allocated(water_soa%param%DrainTubeRadius)) then
      deallocate(water_soa%param%DrainTubeRadius)
    end if
    if (allocated(water_soa%param%DrainWatDepToImperv)) then
      deallocate(water_soa%param%DrainWatDepToImperv)
    end if
    if (allocated(water_soa%param%RunoffDecayFac)) then
      deallocate(water_soa%param%RunoffDecayFac)
    end if
    if (allocated(water_soa%param%BaseflowCoeff)) then
      deallocate(water_soa%param%BaseflowCoeff)
    end if
    if (allocated(water_soa%param%GridTopoIndex)) then
      deallocate(water_soa%param%GridTopoIndex)
    end if
    if (allocated(water_soa%param%SoilSfcSatFracMax)) then
      deallocate(water_soa%param%SoilSfcSatFracMax)
    end if
    if (allocated(water_soa%param%SpecYieldGw)) then
      deallocate(water_soa%param%SpecYieldGw)
    end if
    if (allocated(water_soa%param%MicroPoreContent)) then
      deallocate(water_soa%param%MicroPoreContent)
    end if
    if (allocated(water_soa%param%WaterStorageLakeMax)) then
      deallocate(water_soa%param%WaterStorageLakeMax)
    end if
    if (allocated(water_soa%param%SnoWatEqvMaxGlacier)) then
      deallocate(water_soa%param%SnoWatEqvMaxGlacier)
    end if
    if (allocated(water_soa%param%SoilConductivityRef)) then
      deallocate(water_soa%param%SoilConductivityRef)
    end if
    if (allocated(water_soa%param%SoilInfilFacRef)) then
      deallocate(water_soa%param%SoilInfilFacRef)
    end if
    if (allocated(water_soa%param%GroundFrzCoeff)) then
      deallocate(water_soa%param%GroundFrzCoeff)
    end if
    if (allocated(water_soa%param%IrriTriggerLaiMin)) then
      deallocate(water_soa%param%IrriTriggerLaiMin)
    end if
    if (allocated(water_soa%param%SoilWatDeficitAllow)) then
      deallocate(water_soa%param%SoilWatDeficitAllow)
    end if
    if (allocated(water_soa%param%IrriFloodLossFrac)) then
      deallocate(water_soa%param%IrriFloodLossFrac)
    end if
    if (allocated(water_soa%param%IrriSprinklerRate)) then
      deallocate(water_soa%param%IrriSprinklerRate)
    end if
    if (allocated(water_soa%param%IrriFracThreshold)) then
      deallocate(water_soa%param%IrriFracThreshold)
    end if
    if (allocated(water_soa%param%IrriStopPrecipThr)) then
      deallocate(water_soa%param%IrriStopPrecipThr)
    end if
    if (allocated(water_soa%param%SnowfallDensityMax)) then
      deallocate(water_soa%param%SnowfallDensityMax)
    end if
    if (allocated(water_soa%param%SnowMassFullCoverOld)) then
      deallocate(water_soa%param%SnowMassFullCoverOld)
    end if
    if (allocated(water_soa%param%SoilMatPotentialWilt)) then
      deallocate(water_soa%param%SoilMatPotentialWilt)
    end if
    if (allocated(water_soa%param%SnowMeltFac)) then
      deallocate(water_soa%param%SnowMeltFac)
    end if
    if (allocated(water_soa%param%SnowCoverFac)) then
      deallocate(water_soa%param%SnowCoverFac)
    end if
    if (allocated(water_soa%param%WetlandCapMax)) then
      deallocate(water_soa%param%WetlandCapMax)
    end if
    if (allocated(water_soa%param%SnowRadiusMin)) then
      deallocate(water_soa%param%SnowRadiusMin)
    end if
    if (allocated(water_soa%param%FreshSnowRadiusMax)) then
      deallocate(water_soa%param%FreshSnowRadiusMax)
    end if
    if (allocated(water_soa%param%SnowRadiusRefrz)) then
      deallocate(water_soa%param%SnowRadiusRefrz)
    end if
    if (allocated(water_soa%param%ScavEffMeltScale)) then
      deallocate(water_soa%param%ScavEffMeltScale)
    end if
    if (allocated(water_soa%param%ScavEffMeltBCphi)) then
      deallocate(water_soa%param%ScavEffMeltBCphi)
    end if
    if (allocated(water_soa%param%ScavEffMeltBCpho)) then
      deallocate(water_soa%param%ScavEffMeltBCpho)
    end if
    if (allocated(water_soa%param%ScavEffMeltOCphi)) then
      deallocate(water_soa%param%ScavEffMeltOCphi)
    end if
    if (allocated(water_soa%param%ScavEffMeltOCpho)) then
      deallocate(water_soa%param%ScavEffMeltOCpho)
    end if
    if (allocated(water_soa%param%ScavEffMeltDust1)) then
      deallocate(water_soa%param%ScavEffMeltDust1)
    end if
    if (allocated(water_soa%param%ScavEffMeltDust2)) then
      deallocate(water_soa%param%ScavEffMeltDust2)
    end if
    if (allocated(water_soa%param%ScavEffMeltDust3)) then
      deallocate(water_soa%param%ScavEffMeltDust3)
    end if
    if (allocated(water_soa%param%ScavEffMeltDust4)) then
      deallocate(water_soa%param%ScavEffMeltDust4)
    end if
    if (allocated(water_soa%param%ScavEffMeltDust5)) then
      deallocate(water_soa%param%ScavEffMeltDust5)
    end if
    if (allocated(water_soa%param%SnowRadiusMax)) then
      deallocate(water_soa%param%SnowRadiusMax)
    end if
    if (allocated(water_soa%param%SnowWetAgeC1Brun89)) then
      deallocate(water_soa%param%SnowWetAgeC1Brun89)
    end if
    if (allocated(water_soa%param%SnowWetAgeC2Brun89)) then
      deallocate(water_soa%param%SnowWetAgeC2Brun89)
    end if
    if (allocated(water_soa%param%SnowAgeScaleFac)) then
      deallocate(water_soa%param%SnowAgeScaleFac)
    end if
    if (allocated(water_soa%param%SoilMoistureSat)) then
      deallocate(water_soa%param%SoilMoistureSat)
    end if
    if (allocated(water_soa%param%SoilMoistureWilt)) then
      deallocate(water_soa%param%SoilMoistureWilt)
    end if
    if (allocated(water_soa%param%SoilMoistureFieldCap)) then
      deallocate(water_soa%param%SoilMoistureFieldCap)
    end if
    if (allocated(water_soa%param%SoilMoistureDry)) then
      deallocate(water_soa%param%SoilMoistureDry)
    end if
    if (allocated(water_soa%param%SoilWatDiffusivitySat)) then
      deallocate(water_soa%param%SoilWatDiffusivitySat)
    end if
    if (allocated(water_soa%param%SoilWatConductivitySat)) then
      deallocate(water_soa%param%SoilWatConductivitySat)
    end if
    if (allocated(water_soa%param%SoilExpCoeffB)) then
      deallocate(water_soa%param%SoilExpCoeffB)
    end if
    if (allocated(water_soa%param%SoilMatPotentialSat)) then
      deallocate(water_soa%param%SoilMatPotentialSat)
    end if
    if (allocated(water_soa%param%snowage_tau)) then
      deallocate(water_soa%param%snowage_tau)
    end if
    if (allocated(water_soa%param%snowage_kappa)) then
      deallocate(water_soa%param%snowage_kappa)
    end if
    if (allocated(water_soa%param%snowage_drdt0)) then
      deallocate(water_soa%param%snowage_drdt0)
    end if

  end subroutine WaterSoaDeallocate

end module NoahmpGpuWaterSoaAllocMod
