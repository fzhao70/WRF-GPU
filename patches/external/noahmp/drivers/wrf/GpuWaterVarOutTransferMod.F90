module NoahmpGpuWaterVarOutTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: WaterVarOutTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! Transfer column (1-D) Noah-MP water variables to 2D NoahmpIO for output

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

!=== Transfer model states to output =====

  subroutine WaterVarOutTransfer(noahmp, NoahmpIO)

    !$acc routine seq

    implicit none

    type(noahmp_type),   intent(inout) :: noahmp
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer :: soa_icol_

! -------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                         &
              I               => noahmp%config%domain%GridIndexI      ,&
              J               => noahmp%config%domain%GridIndexJ      ,&
              NumSnowLayerMax => config_soa%domain%NumSnowLayerMax(soa_icol_) ,&
              NumSoilLayer    => config_soa%domain%NumSoilLayer(soa_icol_)    ,&
              IndicatorIceSfc => config_soa%domain%IndicatorIceSfc(soa_icol_)  &
             )
! -------------------------------------------------------------------------

    ! special treatment for glacier point output
    if ( IndicatorIceSfc == -1 ) then ! land ice point
       water_soa%state%SnowCoverFrac(soa_icol_)      = 1.0
       water_soa%flux%EvapCanopyNet(soa_icol_)       = 0.0
       water_soa%flux%Transpiration(soa_icol_)       = 0.0
       water_soa%flux%InterceptCanopySnow(soa_icol_) = 0.0
       water_soa%flux%InterceptCanopyRain(soa_icol_) = 0.0
       water_soa%flux%DripCanopySnow(soa_icol_)      = 0.0
       water_soa%flux%DripCanopyRain(soa_icol_)      = 0.0
       water_soa%flux%ThroughfallSnow(soa_icol_)     = water_soa%flux%SnowfallRefHeight(soa_icol_)
       water_soa%flux%ThroughfallRain(soa_icol_)     = water_soa%flux%RainfallRefHeight(soa_icol_)
       water_soa%flux%SublimCanopyIce(soa_icol_)     = 0.0
       water_soa%flux%FrostCanopyIce(soa_icol_)      = 0.0
       water_soa%flux%FreezeCanopyLiq(soa_icol_)     = 0.0
       water_soa%flux%MeltCanopyIce(soa_icol_)       = 0.0
       water_soa%flux%EvapCanopyLiq(soa_icol_)       = 0.0
       water_soa%flux%DewCanopyLiq(soa_icol_)        = 0.0
       water_soa%state%CanopyIce(soa_icol_)          = 0.0
       water_soa%state%CanopyLiqWater(soa_icol_)     = 0.0
       water_soa%flux%TileDrain(soa_icol_)           = 0.0
       water_soa%flux%RunoffSurface(soa_icol_)       = water_soa%flux%RunoffSurface(soa_icol_) * config_soa%domain%MainTimeStep(soa_icol_)
       water_soa%flux%RunoffSubsurface(soa_icol_)    = water_soa%flux%RunoffSubsurface(soa_icol_) * config_soa%domain%MainTimeStep(soa_icol_)
       NoahmpIO%QFX(I,J)                     = water_soa%flux%EvapGroundNet(soa_icol_)
    endif

    if ( IndicatorIceSfc == 0 ) then ! land soil point
       NoahmpIO%QFX(I,J) = water_soa%flux%EvapCanopyNet(soa_icol_) + water_soa%flux%EvapGroundNet(soa_icol_) + &
                           water_soa%flux%Transpiration(soa_icol_) + water_soa%flux%EvapIrriSprinkler(soa_icol_)
    endif

    NoahmpIO%SMSTAV      (I,J) = 0.0  ! [maintained as Noah consistency] water
    NoahmpIO%SMSTOT      (I,J) = 0.0  ! [maintained as Noah consistency] water
    NoahmpIO%SFCRUNOFF   (I,J) = NoahmpIO%SFCRUNOFF(I,J) + water_soa%flux%RunoffSurface(soa_icol_)
    NoahmpIO%UDRUNOFF    (I,J) = NoahmpIO%UDRUNOFF (I,J) + water_soa%flux%RunoffSubsurface(soa_icol_)
    NoahmpIO%QTDRAIN     (I,J) = NoahmpIO%QTDRAIN  (I,J) + water_soa%flux%TileDrain(soa_icol_)
    NoahmpIO%SNOWC       (I,J) = water_soa%state%SnowCoverFrac(soa_icol_)
    NoahmpIO%SNOW        (I,J) = water_soa%state%SnowWaterEquiv(soa_icol_)
    NoahmpIO%SNOWH       (I,J) = water_soa%state%SnowDepth(soa_icol_)
    NoahmpIO%CANWAT      (I,J) = water_soa%state%CanopyLiqWater(soa_icol_) + water_soa%state%CanopyIce(soa_icol_)
    NoahmpIO%ACSNOW      (I,J) = NoahmpIO%ACSNOW(I,J) + NoahmpIO%RAINBL (I,J) * water_soa%state%FrozenPrecipFrac(soa_icol_)
    NoahmpIO%ACSNOM      (I,J) = NoahmpIO%ACSNOM(I,J) + water_soa%flux%MeltGroundSnow(soa_icol_) * NoahmpIO%DTBL
    NoahmpIO%CANLIQXY    (I,J) = water_soa%state%CanopyLiqWater(soa_icol_)
    NoahmpIO%CANICEXY    (I,J) = water_soa%state%CanopyIce(soa_icol_)
    NoahmpIO%FWETXY      (I,J) = water_soa%state%CanopyWetFrac(soa_icol_)
    NoahmpIO%SNEQVOXY    (I,J) = water_soa%state%SnowWaterEquivPrev(soa_icol_)
    NoahmpIO%QSNOWXY     (I,J) = water_soa%flux%SnowfallGround(soa_icol_)
    NoahmpIO%QRAINXY     (I,J) = water_soa%flux%RainfallGround(soa_icol_)
    NoahmpIO%WSLAKEXY    (I,J) = water_soa%state%WaterStorageLake(soa_icol_)
    NoahmpIO%ZWTXY       (I,J) = water_soa%state%WaterTableDepth(soa_icol_)
    NoahmpIO%WAXY        (I,J) = water_soa%state%WaterStorageAquifer(soa_icol_)
    NoahmpIO%WTXY        (I,J) = water_soa%state%WaterStorageSoilAqf(soa_icol_)
    NoahmpIO%RUNSFXY     (I,J) = water_soa%flux%RunoffSurface(soa_icol_)
    NoahmpIO%RUNSBXY     (I,J) = water_soa%flux%RunoffSubsurface(soa_icol_)
    NoahmpIO%ECANXY      (I,J) = water_soa%flux%EvapCanopyNet(soa_icol_)
    NoahmpIO%EDIRXY      (I,J) = water_soa%flux%EvapGroundNet(soa_icol_)
    NoahmpIO%ETRANXY     (I,J) = water_soa%flux%Transpiration(soa_icol_)
    NoahmpIO%QINTSXY     (I,J) = water_soa%flux%InterceptCanopySnow(soa_icol_)
    NoahmpIO%QINTRXY     (I,J) = water_soa%flux%InterceptCanopyRain(soa_icol_)
    NoahmpIO%QDRIPSXY    (I,J) = water_soa%flux%DripCanopySnow(soa_icol_)
    NoahmpIO%QDRIPRXY    (I,J) = water_soa%flux%DripCanopyRain(soa_icol_)
    NoahmpIO%QTHROSXY    (I,J) = water_soa%flux%ThroughfallSnow(soa_icol_)
    NoahmpIO%QTHRORXY    (I,J) = water_soa%flux%ThroughfallRain(soa_icol_)
    NoahmpIO%QSNSUBXY    (I,J) = water_soa%flux%SublimSnowSfcIce(soa_icol_)
    NoahmpIO%QSNFROXY    (I,J) = water_soa%flux%FrostSnowSfcIce(soa_icol_)
    NoahmpIO%QSUBCXY     (I,J) = water_soa%flux%SublimCanopyIce(soa_icol_)
    NoahmpIO%QFROCXY     (I,J) = water_soa%flux%FrostCanopyIce(soa_icol_)
    NoahmpIO%QEVACXY     (I,J) = water_soa%flux%EvapCanopyLiq(soa_icol_)
    NoahmpIO%QDEWCXY     (I,J) = water_soa%flux%DewCanopyLiq(soa_icol_)
    NoahmpIO%QFRZCXY     (I,J) = water_soa%flux%FreezeCanopyLiq(soa_icol_)
    NoahmpIO%QMELTCXY    (I,J) = water_soa%flux%MeltCanopyIce(soa_icol_)
    NoahmpIO%QSNBOTXY    (I,J) = water_soa%flux%SnowBotOutflow(soa_icol_)
    NoahmpIO%QMELTXY     (I,J) = water_soa%flux%MeltGroundSnow(soa_icol_)
    NoahmpIO%PONDINGXY   (I,J) = water_soa%state%PondSfcThinSnwTrans(soa_icol_) + &
                                 water_soa%state%PondSfcThinSnwComb(soa_icol_) + water_soa%state%PondSfcThinSnwMelt(soa_icol_)
    NoahmpIO%FPICEXY     (I,J) = water_soa%state%FrozenPrecipFrac(soa_icol_)
    NoahmpIO%RAINLSM     (I,J) = water_soa%flux%RainfallRefHeight(soa_icol_)
    NoahmpIO%SNOWLSM     (I,J) = water_soa%flux%SnowfallRefHeight(soa_icol_)
    NoahmpIO%ACC_QINSURXY(I,J) = water_soa%flux%SoilSfcInflowAcc(soa_icol_)
    NoahmpIO%ACC_QSEVAXY (I,J) = water_soa%flux%EvapSoilSfcLiqAcc(soa_icol_)
    NoahmpIO%ACC_DWATERXY(I,J) = water_soa%flux%SfcWaterTotChgAcc(soa_icol_)
    NoahmpIO%ACC_PRCPXY  (I,J) = water_soa%flux%PrecipTotAcc(soa_icol_)
    NoahmpIO%ACC_ECANXY  (I,J) = water_soa%flux%EvapCanopyNetAcc(soa_icol_)
    NoahmpIO%ACC_ETRANXY (I,J) = water_soa%flux%TranspirationAcc(soa_icol_)
    NoahmpIO%ACC_EDIRXY  (I,J) = water_soa%flux%EvapGroundNetAcc(soa_icol_)
    NoahmpIO%ACC_GLAFLWXY(I,J) = water_soa%flux%GlacierExcessFlowAcc(soa_icol_)
    NoahmpIO%RECHXY      (I,J) = NoahmpIO%RECHXY(I,J) + (water_soa%state%RechargeGwShallowWT(soa_icol_)*1.0e3)
    NoahmpIO%DEEPRECHXY  (I,J) = NoahmpIO%DEEPRECHXY(I,J) + water_soa%state%RechargeGwDeepWT(soa_icol_)
    NoahmpIO%SMCWTDXY    (I,J) = water_soa%state%SoilMoistureToWT(soa_icol_)
    NoahmpIO%SMOIS       (I,1:NumSoilLayer,J)       = water_soa%state%SoilMoisture(soa_icol_, 1:NumSoilLayer)
    NoahmpIO%SH2O        (I,1:NumSoilLayer,J)       = water_soa%state%SoilLiqWater(soa_icol_, 1:NumSoilLayer)
    NoahmpIO%ACC_ETRANIXY(I,1:NumSoilLayer,J)       = water_soa%flux%TranspWatLossSoilAcc(soa_icol_, 1:NumSoilLayer)
    NoahmpIO%SNICEXY     (I,-NumSnowLayerMax+1:0,J) = water_soa%state%SnowIce(soa_icol_, -NumSnowLayerMax+1:0)
    NoahmpIO%SNLIQXY     (I,-NumSnowLayerMax+1:0,J) = water_soa%state%SnowLiqWater(soa_icol_, -NumSnowLayerMax+1:0)

    !SNICAR

    ! irrigation
    NoahmpIO%IRNUMSI(I,J) = water_soa%state%IrrigationCntSprinkler(soa_icol_)
    NoahmpIO%IRNUMMI(I,J) = water_soa%state%IrrigationCntMicro(soa_icol_)
    NoahmpIO%IRNUMFI(I,J) = water_soa%state%IrrigationCntFlood(soa_icol_)
    NoahmpIO%IRWATSI(I,J) = water_soa%state%IrrigationAmtSprinkler(soa_icol_)
    NoahmpIO%IRWATMI(I,J) = water_soa%state%IrrigationAmtMicro(soa_icol_)
    NoahmpIO%IRWATFI(I,J) = water_soa%state%IrrigationAmtFlood(soa_icol_)
    NoahmpIO%IRSIVOL(I,J) = NoahmpIO%IRSIVOL(I,J) + (water_soa%flux%IrrigationRateSprinkler(soa_icol_)*1000.0)
    NoahmpIO%IRMIVOL(I,J) = NoahmpIO%IRMIVOL(I,J) + (water_soa%flux%IrrigationRateMicro(soa_icol_)*1000.0)
    NoahmpIO%IRFIVOL(I,J) = NoahmpIO%IRFIVOL(I,J) + (water_soa%flux%IrrigationRateFlood(soa_icol_)*1000.0)
    NoahmpIO%IRELOSS(I,J) = NoahmpIO%IRELOSS(I,J) + (water_soa%flux%EvapIrriSprinkler(soa_icol_)*NoahmpIO%DTBL)

    ! wetland (Zhang2022)

#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): WRF-Hydro exchange, WaterVarOutTransferMod.F90:173-177.
    NoahmpIO%infxsrt   (I,J) = max(water_soa%flux%RunoffSurface(soa_icol_), 0.0)               ! mm, surface runoff
    NoahmpIO%soldrain  (I,J) = max(water_soa%flux%RunoffSubsurface(soa_icol_), 0.0)            ! mm, underground runoff
    NoahmpIO%qtiledrain(I,J) = max(water_soa%flux%TileDrain(soa_icol_), 0.0)                   ! mm, tile drainage
#endif

    end associate

  end subroutine WaterVarOutTransfer

end module NoahmpGpuWaterVarOutTransferMod
