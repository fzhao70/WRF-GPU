module NoahmpGpuWaterVarInitMod

!!! Initialize column (1-D) Noah-MP water variables
!!! Water variables should be first defined in WaterVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpGpuVarType
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

!=== initialize with default values
  subroutine WaterVarInitDefault(noahmp)
    !$acc routine seq

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                         &
              NumSnowLayerMax         => config_soa%domain%NumSnowLayerMax(soa_icol_)         ,&
              NumSoilLayer            => config_soa%domain%NumSoilLayer(soa_icol_)            ,&
              NumDensitySnwAgeSnicar  => config_soa%domain%NumDensitySnwAgeSnicar(soa_icol_)  ,&
              NumTempGradSnwAgeSnicar => config_soa%domain%NumTempGradSnwAgeSnicar(soa_icol_) ,&
              NumTempSnwAgeSnicar     => config_soa%domain%NumTempSnwAgeSnicar(soa_icol_)      &
             )

    ! water state variables
    water_soa%state%IrrigationCntSprinkler(soa_icol_)      = undefined_int
    water_soa%state%IrrigationCntMicro(soa_icol_)          = undefined_int
    water_soa%state%IrrigationCntFlood(soa_icol_)          = undefined_int
    water_soa%state%IrrigationFracFlood(soa_icol_)         = undefined_real
    water_soa%state%IrrigationAmtFlood(soa_icol_)          = undefined_real
    water_soa%state%IrrigationFracMicro(soa_icol_)         = undefined_real
    water_soa%state%IrrigationAmtMicro(soa_icol_)          = undefined_real
    water_soa%state%IrrigationFracSprinkler(soa_icol_)     = undefined_real
    water_soa%state%IrrigationAmtSprinkler(soa_icol_)      = undefined_real
    water_soa%state%IrrigationFracGrid(soa_icol_)          = undefined_real
    water_soa%state%CanopyLiqWater(soa_icol_)              = undefined_real
    water_soa%state%CanopyIce(soa_icol_)                   = undefined_real
    water_soa%state%CanopyTotalWater(soa_icol_)            = undefined_real
    water_soa%state%CanopyWetFrac(soa_icol_)               = undefined_real
    water_soa%state%CanopyIceMax(soa_icol_)                = undefined_real
    water_soa%state%CanopyLiqWaterMax(soa_icol_)           = undefined_real
    water_soa%state%SnowfallDensity(soa_icol_)             = undefined_real
    water_soa%state%SnowDepth(soa_icol_)                   = undefined_real
    water_soa%state%SnowWaterEquiv(soa_icol_)              = undefined_real
    water_soa%state%SnowWaterEquivPrev(soa_icol_)          = undefined_real
    water_soa%state%SnowCoverFrac(soa_icol_)               = undefined_real
    water_soa%state%PondSfcThinSnwMelt(soa_icol_)          = undefined_real
    water_soa%state%PondSfcThinSnwComb(soa_icol_)          = undefined_real
    water_soa%state%PondSfcThinSnwTrans(soa_icol_)         = undefined_real
    water_soa%state%SoilIceMax(soa_icol_)                  = undefined_real
    water_soa%state%SoilLiqWaterMin(soa_icol_)             = undefined_real
    water_soa%state%SoilSaturateFrac(soa_icol_)            = undefined_real
    water_soa%state%SoilImpervFracMax(soa_icol_)           = undefined_real
    water_soa%state%SoilMoistureToWT(soa_icol_)            = undefined_real
    water_soa%state%SoilTranspFacAcc(soa_icol_)            = undefined_real
    water_soa%state%SoilWaterRootZone(soa_icol_)           = undefined_real
    water_soa%state%SoilWaterStress(soa_icol_)             = undefined_real
    water_soa%state%SoilSaturationExcess(soa_icol_)        = undefined_real
    water_soa%state%RechargeGwDeepWT(soa_icol_)            = undefined_real
    water_soa%state%RechargeGwShallowWT(soa_icol_)         = undefined_real
    water_soa%state%WaterTableHydro(soa_icol_)             = undefined_real
    water_soa%state%WaterTableDepth(soa_icol_)             = undefined_real
    water_soa%state%WaterStorageAquifer(soa_icol_)         = undefined_real
    water_soa%state%WaterStorageSoilAqf(soa_icol_)         = undefined_real
    water_soa%state%WaterStorageLake(soa_icol_)            = undefined_real
    water_soa%state%WaterStorageTotBeg(soa_icol_)          = undefined_real
    water_soa%state%WaterBalanceError(soa_icol_)           = undefined_real
    water_soa%state%WaterStorageTotEnd(soa_icol_)          = undefined_real
    water_soa%state%WaterHeadSfc(soa_icol_)                = undefined_real
    water_soa%state%PrecipAreaFrac(soa_icol_)              = undefined_real
    water_soa%state%TileDrainFrac(soa_icol_)               = undefined_real
    water_soa%state%FrozenPrecipFrac(soa_icol_)            = undefined_real
    water_soa%state%WaterStorageWetland(soa_icol_)         = undefined_real


    water_soa%state%IndexPhaseChange   (soa_icol_, :)      = undefined_int
    water_soa%state%SoilSupercoolWater (soa_icol_, :)      = undefined_real
    water_soa%state%SnowIce            (soa_icol_, :)      = undefined_real
    water_soa%state%SnowLiqWater       (soa_icol_, :)      = undefined_real
    water_soa%state%SnowIceVol         (soa_icol_, :)      = undefined_real
    water_soa%state%SnowLiqWaterVol    (soa_icol_, :)      = undefined_real
    water_soa%state%SnowIceFracPrev    (soa_icol_, :)      = undefined_real
    water_soa%state%SnowIceFrac        (soa_icol_, :)      = undefined_real
    water_soa%state%SoilIceFrac        (soa_icol_, :)      = undefined_real
    water_soa%state%SnowEffPorosity    (soa_icol_, :)      = undefined_real
    water_soa%state%SoilLiqWater       (soa_icol_, :)      = undefined_real
    water_soa%state%SoilIce            (soa_icol_, :)      = undefined_real
    water_soa%state%SoilMoisture       (soa_icol_, :)      = undefined_real
    water_soa%state%SoilImpervFrac     (soa_icol_, :)      = undefined_real
    water_soa%state%SoilWatConductivity(soa_icol_, :)      = undefined_real
    water_soa%state%SoilWatDiffusivity (soa_icol_, :)      = undefined_real
    water_soa%state%SoilEffPorosity    (soa_icol_, :)      = undefined_real
    water_soa%state%SoilMoistureEqui   (soa_icol_, :)      = undefined_real
    water_soa%state%SoilTranspFac      (soa_icol_, :)      = undefined_real
    water_soa%state%SoilMatPotential   (soa_icol_, :)      = undefined_real

    ! SNICAR
    if ( config_soa%nmlist%OptSnowAlbedo(soa_icol_) == 3 )then

       water_soa%state%SnowRadiusFresh(soa_icol_)          = undefined_real
       water_soa%state%SnowRadius        (soa_icol_, :)    = undefined_real
       water_soa%state%MassBChydropho    (soa_icol_, :)    = undefined_real
       water_soa%state%MassBChydrophi    (soa_icol_, :)    = undefined_real
       water_soa%state%MassOChydropho    (soa_icol_, :)    = undefined_real
       water_soa%state%MassOChydrophi    (soa_icol_, :)    = undefined_real
       water_soa%state%MassDust1         (soa_icol_, :)    = undefined_real
       water_soa%state%MassDust2         (soa_icol_, :)    = undefined_real
       water_soa%state%MassDust3         (soa_icol_, :)    = undefined_real
       water_soa%state%MassDust4         (soa_icol_, :)    = undefined_real
       water_soa%state%MassDust5         (soa_icol_, :)    = undefined_real
       water_soa%state%MassConcBChydropho(soa_icol_, :)    = undefined_real
       water_soa%state%MassConcBChydrophi(soa_icol_, :)    = undefined_real
       water_soa%state%MassConcOChydropho(soa_icol_, :)    = undefined_real
       water_soa%state%MassConcOChydrophi(soa_icol_, :)    = undefined_real
       water_soa%state%MassConcDust1     (soa_icol_, :)    = undefined_real
       water_soa%state%MassConcDust2     (soa_icol_, :)    = undefined_real
       water_soa%state%MassConcDust3     (soa_icol_, :)    = undefined_real
       water_soa%state%MassConcDust4     (soa_icol_, :)    = undefined_real
       water_soa%state%MassConcDust5     (soa_icol_, :)    = undefined_real
    endif

    ! water flux variables
    water_soa%flux%PrecipTotRefHeight(soa_icol_)           = undefined_real
    water_soa%flux%RainfallRefHeight(soa_icol_)            = undefined_real
    water_soa%flux%SnowfallRefHeight(soa_icol_)            = undefined_real
    water_soa%flux%PrecipConvTotRefHeight(soa_icol_)       = undefined_real
    water_soa%flux%PrecipLargeSclRefHeight(soa_icol_)      = undefined_real
    water_soa%flux%EvapCanopyNet(soa_icol_)                = undefined_real
    water_soa%flux%Transpiration(soa_icol_)                = undefined_real
    water_soa%flux%EvapCanopyLiq(soa_icol_)                = undefined_real
    water_soa%flux%DewCanopyLiq(soa_icol_)                 = undefined_real
    water_soa%flux%FrostCanopyIce(soa_icol_)               = undefined_real
    water_soa%flux%SublimCanopyIce(soa_icol_)              = undefined_real
    water_soa%flux%MeltCanopyIce(soa_icol_)                = undefined_real
    water_soa%flux%FreezeCanopyLiq(soa_icol_)              = undefined_real
    water_soa%flux%SnowfallGround(soa_icol_)               = undefined_real
    water_soa%flux%SnowDepthIncr(soa_icol_)                = undefined_real
    water_soa%flux%FrostSnowSfcIce(soa_icol_)              = undefined_real
    water_soa%flux%SublimSnowSfcIce(soa_icol_)             = undefined_real
    water_soa%flux%RainfallGround(soa_icol_)               = undefined_real
    water_soa%flux%SnowBotOutflow(soa_icol_)               = undefined_real
    water_soa%flux%GlacierExcessFlow(soa_icol_)            = undefined_real
    water_soa%flux%SoilSfcInflow(soa_icol_)                = undefined_real
    water_soa%flux%RunoffSurface(soa_icol_)                = undefined_real
    water_soa%flux%RunoffSubsurface(soa_icol_)             = undefined_real
    water_soa%flux%InfilRateSfc(soa_icol_)                 = undefined_real
    water_soa%flux%EvapSoilSfcLiq(soa_icol_)               = undefined_real
    water_soa%flux%DrainSoilBot(soa_icol_)                 = undefined_real
    water_soa%flux%RechargeGw(soa_icol_)                   = undefined_real
    water_soa%flux%DischargeGw(soa_icol_)                  = undefined_real
    water_soa%flux%VaporizeGrd(soa_icol_)                  = undefined_real
    water_soa%flux%CondenseVapGrd(soa_icol_)               = undefined_real
    water_soa%flux%DewSoilSfcLiq(soa_icol_)                = undefined_real
    water_soa%flux%InterceptCanopyRain(soa_icol_)          = undefined_real
    water_soa%flux%DripCanopyRain(soa_icol_)               = undefined_real
    water_soa%flux%ThroughfallRain(soa_icol_)              = undefined_real
    water_soa%flux%InterceptCanopySnow(soa_icol_)          = undefined_real
    water_soa%flux%DripCanopySnow(soa_icol_)               = undefined_real
    water_soa%flux%ThroughfallSnow(soa_icol_)              = undefined_real
    water_soa%flux%EvapGroundNet(soa_icol_)                = undefined_real
    water_soa%flux%MeltGroundSnow(soa_icol_)               = undefined_real
    water_soa%flux%WaterToAtmosTotal(soa_icol_)            = undefined_real
    water_soa%flux%EvapSoilSfcLiqAcc(soa_icol_)            = undefined_real
    water_soa%flux%SoilSfcInflowAcc(soa_icol_)             = undefined_real
    water_soa%flux%GlacierExcessFlowAcc(soa_icol_)         = undefined_real
    water_soa%flux%SfcWaterTotChgAcc(soa_icol_)            = undefined_real
    water_soa%flux%PrecipTotAcc(soa_icol_)                 = undefined_real
    water_soa%flux%EvapCanopyNetAcc(soa_icol_)             = undefined_real
    water_soa%flux%TranspirationAcc(soa_icol_)             = undefined_real
    water_soa%flux%EvapGroundNetAcc(soa_icol_)             = undefined_real
    water_soa%flux%EvapSoilSfcLiqMean(soa_icol_)           = undefined_real
    water_soa%flux%SoilSfcInflowMean(soa_icol_)            = undefined_real
    water_soa%flux%IrrigationRateFlood(soa_icol_)          = 0.0
    water_soa%flux%IrrigationRateMicro(soa_icol_)          = 0.0
    water_soa%flux%IrrigationRateSprinkler(soa_icol_)      = 0.0
    water_soa%flux%IrriEvapLossSprinkler(soa_icol_)        = 0.0
    water_soa%flux%EvapIrriSprinkler(soa_icol_)            = 0.0
    water_soa%flux%TileDrain(soa_icol_)                    = 0.0


    water_soa%flux%CompactionSnowAging  (soa_icol_, :)     = undefined_real
    water_soa%flux%CompactionSnowBurden (soa_icol_, :)     = undefined_real
    water_soa%flux%CompactionSnowMelt   (soa_icol_, :)     = undefined_real
    water_soa%flux%CompactionSnowTot    (soa_icol_, :)     = undefined_real
    water_soa%flux%TranspWatLossSoil    (soa_icol_, :)     = undefined_real
    water_soa%flux%TranspWatLossSoilAcc (soa_icol_, :)     = undefined_real
    water_soa%flux%TranspWatLossSoilMean(soa_icol_, :)     = undefined_real
    water_soa%flux%OutflowSnowLayer     (soa_icol_, :)     = undefined_real

    ! SNICAR
    if ( config_soa%nmlist%OptSnowAlbedo(soa_icol_) == 3 )then

       water_soa%flux%SnowFreezeRate(soa_icol_, :)         = undefined_real
    endif

    ! water parameter variables
    water_soa%param%DrainSoilLayerInd(soa_icol_)           = undefined_int
    water_soa%param%TileDrainTubeDepth(soa_icol_)          = undefined_int
    water_soa%param%NumSoilLayerRoot(soa_icol_)            = undefined_int
    water_soa%param%IrriStopDayBfHarvest(soa_icol_)        = undefined_int
    water_soa%param%CanopyLiqHoldCap(soa_icol_)            = undefined_real
    water_soa%param%SnowCompactBurdenFac(soa_icol_)        = undefined_real
    water_soa%param%SnowCompactAgingFac1(soa_icol_)        = undefined_real
    water_soa%param%SnowCompactAgingFac2(soa_icol_)        = undefined_real
    water_soa%param%SnowCompactAgingFac3(soa_icol_)        = undefined_real
    water_soa%param%SnowCompactAgingMax(soa_icol_)         = undefined_real
    water_soa%param%SnowViscosityCoeff(soa_icol_)          = undefined_real
    water_soa%param%SnowCompactmAR24(soa_icol_)            = undefined_real
    water_soa%param%SnowCompactbAR24(soa_icol_)            = undefined_real
    water_soa%param%SnowCompactP1AR24(soa_icol_)           = undefined_real
    water_soa%param%SnowCompactP2AR24(soa_icol_)           = undefined_real
    water_soa%param%SnowCompactP3AR24(soa_icol_)           = undefined_real
    water_soa%param%SnowCoverM1AR25(soa_icol_)             = undefined_real
    water_soa%param%SnowCoverM2AR25(soa_icol_)             = undefined_real
    water_soa%param%SnowCoverFac1AR25(soa_icol_)           = undefined_real
    water_soa%param%SnowCoverFac2AR25(soa_icol_)           = undefined_real
    water_soa%param%BurdenFacUpAR24(soa_icol_)             = undefined_real
    water_soa%param%SnowLiqFracMax(soa_icol_)              = undefined_real
    water_soa%param%SnowLiqHoldCap(soa_icol_)              = undefined_real
    water_soa%param%SnowLiqReleaseFac(soa_icol_)           = undefined_real
    water_soa%param%IrriFloodRateFac(soa_icol_)            = undefined_real
    water_soa%param%IrriMicroRate(soa_icol_)               = undefined_real
    water_soa%param%SoilInfilMaxCoeff(soa_icol_)           = undefined_real
    water_soa%param%SoilImpervFracCoeff(soa_icol_)         = undefined_real
    water_soa%param%InfilFacVic(soa_icol_)                 = undefined_real
    water_soa%param%TensionWatDistrInfl(soa_icol_)         = undefined_real
    water_soa%param%TensionWatDistrShp(soa_icol_)          = undefined_real
    water_soa%param%FreeWatDistrShp(soa_icol_)             = undefined_real
    water_soa%param%InfilHeteroDynVic(soa_icol_)           = undefined_real
    water_soa%param%InfilCapillaryDynVic(soa_icol_)        = undefined_real
    water_soa%param%InfilFacDynVic(soa_icol_)              = undefined_real
    water_soa%param%SoilDrainSlope(soa_icol_)              = undefined_real
    water_soa%param%TileDrainCoeffSp(soa_icol_)            = undefined_real
    water_soa%param%DrainFacSoilWat(soa_icol_)             = undefined_real
    water_soa%param%TileDrainCoeff(soa_icol_)              = undefined_real
    water_soa%param%DrainDepthToImperv(soa_icol_)          = undefined_real
    water_soa%param%LateralWatCondFac(soa_icol_)           = undefined_real
    water_soa%param%TileDrainDepth(soa_icol_)              = undefined_real
    water_soa%param%DrainTubeDist(soa_icol_)               = undefined_real
    water_soa%param%DrainTubeRadius(soa_icol_)             = undefined_real
    water_soa%param%DrainWatDepToImperv(soa_icol_)         = undefined_real
    water_soa%param%RunoffDecayFac(soa_icol_)              = undefined_real
    water_soa%param%BaseflowCoeff(soa_icol_)               = undefined_real
    water_soa%param%GridTopoIndex(soa_icol_)               = undefined_real
    water_soa%param%SoilSfcSatFracMax(soa_icol_)           = undefined_real
    water_soa%param%SpecYieldGw(soa_icol_)                 = undefined_real
    water_soa%param%MicroPoreContent(soa_icol_)            = undefined_real
    water_soa%param%WaterStorageLakeMax(soa_icol_)         = undefined_real
    water_soa%param%SnoWatEqvMaxGlacier(soa_icol_)         = undefined_real
    water_soa%param%SoilConductivityRef(soa_icol_)         = undefined_real
    water_soa%param%SoilInfilFacRef(soa_icol_)             = undefined_real
    water_soa%param%GroundFrzCoeff(soa_icol_)              = undefined_real
    water_soa%param%IrriTriggerLaiMin(soa_icol_)           = undefined_real
    water_soa%param%SoilWatDeficitAllow(soa_icol_)         = undefined_real
    water_soa%param%IrriFloodLossFrac(soa_icol_)           = undefined_real
    water_soa%param%IrriSprinklerRate(soa_icol_)           = undefined_real
    water_soa%param%IrriFracThreshold(soa_icol_)           = undefined_real
    water_soa%param%IrriStopPrecipThr(soa_icol_)           = undefined_real
    water_soa%param%SnowfallDensityMax(soa_icol_)          = undefined_real
    water_soa%param%SnowMassFullCoverOld(soa_icol_)        = undefined_real
    water_soa%param%SoilMatPotentialWilt(soa_icol_)        = undefined_real
    water_soa%param%SnowMeltFac(soa_icol_)                 = undefined_real
    water_soa%param%SnowCoverFac(soa_icol_)                = undefined_real
    water_soa%param%WetlandCapMax(soa_icol_)               = undefined_real


    water_soa%param%SoilMoistureSat       (soa_icol_, :)   = undefined_real
    water_soa%param%SoilMoistureWilt      (soa_icol_, :)   = undefined_real
    water_soa%param%SoilMoistureFieldCap  (soa_icol_, :)   = undefined_real
    water_soa%param%SoilMoistureDry       (soa_icol_, :)   = undefined_real
    water_soa%param%SoilWatDiffusivitySat (soa_icol_, :)   = undefined_real
    water_soa%param%SoilWatConductivitySat(soa_icol_, :)   = undefined_real
    water_soa%param%SoilExpCoeffB         (soa_icol_, :)   = undefined_real
    water_soa%param%SoilMatPotentialSat   (soa_icol_, :)   = undefined_real

    ! SNICAR
    if ( config_soa%nmlist%OptSnowAlbedo(soa_icol_) == 3 )then

       water_soa%param%snowage_tau  (soa_icol_, :,:,:)     = undefined_real
       water_soa%param%snowage_kappa(soa_icol_, :,:,:)     = undefined_real
       water_soa%param%snowage_drdt0(soa_icol_, :,:,:)     = undefined_real
       water_soa%param%SnowRadiusMin(soa_icol_)            = undefined_real
       water_soa%param%FreshSnowRadiusMax(soa_icol_)       = undefined_real
       water_soa%param%SnowRadiusRefrz(soa_icol_)          = undefined_real
       water_soa%param%ScavEffMeltScale(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltBCphi(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltBCpho(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltOCphi(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltOCpho(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltDust1(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltDust2(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltDust3(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltDust4(soa_icol_)         = undefined_real
       water_soa%param%ScavEffMeltDust5(soa_icol_)         = undefined_real
       water_soa%param%SnowRadiusMax(soa_icol_)            = undefined_real
       water_soa%param%SnowWetAgeC1Brun89(soa_icol_)       = undefined_real
       water_soa%param%SnowWetAgeC2Brun89(soa_icol_)       = undefined_real
       water_soa%param%SnowAgeScaleFac(soa_icol_)          = undefined_real
    endif

    end associate

  end subroutine WaterVarInitDefault

end module NoahmpGpuWaterVarInitMod
