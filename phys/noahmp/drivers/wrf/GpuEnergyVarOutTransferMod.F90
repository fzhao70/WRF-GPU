module NoahmpGpuEnergyVarOutTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: EnergyVarOutTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! Transfer column (1-D) Noah-MP Energy variables to 2D NoahmpIO for output

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

!=== Transfer model states to output =====

  subroutine EnergyVarOutTransfer(noahmp, NoahmpIO)

    !$acc routine seq

    implicit none

    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    type(noahmp_type),   intent(inout) :: noahmp

    ! local variables
    integer                          :: LoopInd                   ! snow/soil layer loop index
    real(kind=kind_noahmp)           :: LeafAreaIndSunlit         ! sunlit leaf area index [m2/m2]
    real(kind=kind_noahmp)           :: LeafAreaIndShade          ! shaded leaf area index [m2/m2]
    real(kind=kind_noahmp)           :: ResistanceLeafBoundary    ! leaf boundary layer resistance [s/m]
    real(kind=kind_noahmp)           :: ThicknessSnowSoilLayer    ! temporary snow/soil layer thickness [m]
    integer :: soa_icol_

!-----------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                         &
              I               => noahmp%config%domain%GridIndexI      ,&
              J               => noahmp%config%domain%GridIndexJ      ,&
              NumSoilLayer    => config_soa%domain%NumSoilLayer(soa_icol_)    ,&
              NumSnowLayerMax => config_soa%domain%NumSnowLayerMax(soa_icol_) ,&
              NumSnowLayerNeg => config_soa%domain%NumSnowLayerNeg(soa_icol_) ,&
              NumSwRadBand    => config_soa%domain%NumSwRadBand(soa_icol_)    ,&
              IndicatorIceSfc => config_soa%domain%IndicatorIceSfc(soa_icol_)  &
             )
!-----------------------------------------------------------------------

    ! special treatment for glacier point output
    if ( IndicatorIceSfc == -1 ) then ! land ice point
       energy_soa%state%VegFrac(soa_icol_)             = 0.0
       energy_soa%state%RoughLenMomSfcToAtm(soa_icol_) = 0.002
       energy_soa%flux%RadSwAbsVeg(soa_icol_)          = 0.0
       energy_soa%flux%RadLwNetCanopy(soa_icol_)       = 0.0
       energy_soa%flux%RadLwNetVegGrd(soa_icol_)       = 0.0
       energy_soa%flux%HeatSensibleCanopy(soa_icol_)   = 0.0
       energy_soa%flux%HeatSensibleVegGrd(soa_icol_)   = 0.0
       energy_soa%flux%HeatLatentVegGrd(soa_icol_)     = 0.0
       energy_soa%flux%HeatGroundVegGrd(soa_icol_)     = 0.0
       energy_soa%flux%HeatCanStorageChg(soa_icol_)    = 0.0
       energy_soa%flux%HeatLatentCanTransp(soa_icol_)  = 0.0
       energy_soa%flux%HeatLatentCanEvap(soa_icol_)    = 0.0
       energy_soa%flux%HeatPrecipAdvCanopy(soa_icol_)  = 0.0
       energy_soa%flux%HeatPrecipAdvVegGrd(soa_icol_)  = 0.0
       energy_soa%flux%HeatLatentCanopy(soa_icol_)     = 0.0
       energy_soa%flux%HeatLatentTransp(soa_icol_)     = 0.0
       energy_soa%flux%RadLwNetBareGrd(soa_icol_)      = energy_soa%flux%RadLwNetSfc(soa_icol_)
       energy_soa%flux%HeatSensibleBareGrd(soa_icol_)  = energy_soa%flux%HeatSensibleSfc(soa_icol_)
       energy_soa%flux%HeatLatentBareGrd(soa_icol_)    = energy_soa%flux%HeatLatentGrd(soa_icol_)
       energy_soa%flux%HeatGroundBareGrd(soa_icol_)    = energy_soa%flux%HeatGroundTot(soa_icol_)
       energy_soa%state%TemperatureGrdBare(soa_icol_)  = energy_soa%state%TemperatureGrd(soa_icol_)
       energy_soa%state%ExchCoeffShBare(soa_icol_)     = energy_soa%state%ExchCoeffShSfc(soa_icol_)
       NoahmpIO%LH(I,J)                        = energy_soa%flux%HeatLatentGrd(soa_icol_)
    endif

    if ( IndicatorIceSfc == 0 ) then ! land soil point
       NoahmpIO%LH(I,J) = energy_soa%flux%HeatLatentGrd(soa_icol_) + energy_soa%flux%HeatLatentCanopy(soa_icol_) + &
                          energy_soa%flux%HeatLatentTransp(soa_icol_) + energy_soa%flux%HeatLatentIrriEvap(soa_icol_) 
    endif

    ! energy flux variables
    NoahmpIO%HFX        (I,J) = energy_soa%flux%HeatSensibleSfc(soa_icol_)
    NoahmpIO%GRDFLX     (I,J) = energy_soa%flux%HeatGroundTot(soa_icol_)
    NoahmpIO%FSAXY      (I,J) = energy_soa%flux%RadSwAbsSfc(soa_icol_)
    NoahmpIO%FIRAXY     (I,J) = energy_soa%flux%RadLwNetSfc(soa_icol_)
    NoahmpIO%APARXY     (I,J) = energy_soa%flux%RadPhotoActAbsCan(soa_icol_)
    NoahmpIO%SAVXY      (I,J) = energy_soa%flux%RadSwAbsVeg(soa_icol_)
    NoahmpIO%SAGXY      (I,J) = energy_soa%flux%RadSwAbsGrd(soa_icol_)
    NoahmpIO%IRCXY      (I,J) = energy_soa%flux%RadLwNetCanopy(soa_icol_)
    NoahmpIO%IRGXY      (I,J) = energy_soa%flux%RadLwNetVegGrd(soa_icol_)
    NoahmpIO%SHCXY      (I,J) = energy_soa%flux%HeatSensibleCanopy(soa_icol_)
    NoahmpIO%SHGXY      (I,J) = energy_soa%flux%HeatSensibleVegGrd(soa_icol_)
    NoahmpIO%EVGXY      (I,J) = energy_soa%flux%HeatLatentVegGrd(soa_icol_)
    NoahmpIO%GHVXY      (I,J) = energy_soa%flux%HeatGroundVegGrd(soa_icol_)
    NoahmpIO%IRBXY      (I,J) = energy_soa%flux%RadLwNetBareGrd(soa_icol_)
    NoahmpIO%SHBXY      (I,J) = energy_soa%flux%HeatSensibleBareGrd(soa_icol_)
    NoahmpIO%EVBXY      (I,J) = energy_soa%flux%HeatLatentBareGrd(soa_icol_)
    NoahmpIO%GHBXY      (I,J) = energy_soa%flux%HeatGroundBareGrd(soa_icol_)
    NoahmpIO%TRXY       (I,J) = energy_soa%flux%HeatLatentCanTransp(soa_icol_)
    NoahmpIO%EVCXY      (I,J) = energy_soa%flux%HeatLatentCanEvap(soa_icol_)
    NoahmpIO%CANHSXY    (I,J) = energy_soa%flux%HeatCanStorageChg(soa_icol_)
    NoahmpIO%PAHXY      (I,J) = energy_soa%flux%HeatPrecipAdvSfc(soa_icol_)
    NoahmpIO%PAHGXY     (I,J) = energy_soa%flux%HeatPrecipAdvVegGrd(soa_icol_)
    NoahmpIO%PAHVXY     (I,J) = energy_soa%flux%HeatPrecipAdvCanopy(soa_icol_)
    NoahmpIO%PAHBXY     (I,J) = energy_soa%flux%HeatPrecipAdvBareGrd(soa_icol_)
    NoahmpIO%ACC_SSOILXY(I,J) = energy_soa%flux%HeatGroundTotAcc(soa_icol_)
    NoahmpIO%EFLXBXY    (I,J) = energy_soa%flux%HeatFromSoilBot(soa_icol_)

    ! energy state variables
    NoahmpIO%TSK     (I,J) = energy_soa%state%TemperatureRadSfc(soa_icol_)
    NoahmpIO%EMISS   (I,J) = energy_soa%state%EmissivitySfc(soa_icol_)
    NoahmpIO%QSFC    (I,J) = energy_soa%state%SpecHumiditySfcMean(soa_icol_)
    NoahmpIO%TVXY    (I,J) = energy_soa%state%TemperatureCanopy(soa_icol_)
    NoahmpIO%TGXY    (I,J) = energy_soa%state%TemperatureGrd(soa_icol_)
    NoahmpIO%EAHXY   (I,J) = energy_soa%state%PressureVaporCanAir(soa_icol_)
    NoahmpIO%TAHXY   (I,J) = energy_soa%state%TemperatureCanopyAir(soa_icol_)
    NoahmpIO%CMXY    (I,J) = energy_soa%state%ExchCoeffMomSfc(soa_icol_)
    NoahmpIO%CHXY    (I,J) = energy_soa%state%ExchCoeffShSfc(soa_icol_)
    NoahmpIO%ALBOLDXY(I,J) = energy_soa%state%AlbedoSnowPrev(soa_icol_)
    NoahmpIO%LAI     (I,J) = energy_soa%state%LeafAreaIndex(soa_icol_)
    NoahmpIO%XSAIXY  (I,J) = energy_soa%state%StemAreaIndex(soa_icol_)
    NoahmpIO%TAUSSXY (I,J) = energy_soa%state%SnowAgeNondim(soa_icol_)
    NoahmpIO%Z0      (I,J) = energy_soa%state%RoughLenMomSfcToAtm(soa_icol_)
    NoahmpIO%ZNT     (I,J) = energy_soa%state%RoughLenMomSfcToAtm(soa_icol_)
    NoahmpIO%T2MVXY  (I,J) = energy_soa%state%TemperatureAir2mVeg(soa_icol_)
    NoahmpIO%T2MBXY  (I,J) = energy_soa%state%TemperatureAir2mBare(soa_icol_)
    NoahmpIO%TRADXY  (I,J) = energy_soa%state%TemperatureRadSfc(soa_icol_)
    NoahmpIO%FVEGXY  (I,J) = energy_soa%state%VegFrac(soa_icol_)
    NoahmpIO%RSSUNXY (I,J) = energy_soa%state%ResistanceStomataSunlit(soa_icol_)
    NoahmpIO%RSSHAXY (I,J) = energy_soa%state%ResistanceStomataShade(soa_icol_)
    NoahmpIO%BGAPXY  (I,J) = energy_soa%state%GapBtwCanopy(soa_icol_)
    NoahmpIO%WGAPXY  (I,J) = energy_soa%state%GapInCanopy(soa_icol_)
    NoahmpIO%TGVXY   (I,J) = energy_soa%state%TemperatureGrdVeg(soa_icol_)
    NoahmpIO%TGBXY   (I,J) = energy_soa%state%TemperatureGrdBare(soa_icol_)
    NoahmpIO%CHVXY   (I,J) = energy_soa%state%ExchCoeffShAbvCan(soa_icol_)
    NoahmpIO%CHBXY   (I,J) = energy_soa%state%ExchCoeffShBare(soa_icol_)
    NoahmpIO%CHLEAFXY(I,J) = energy_soa%state%ExchCoeffShLeaf(soa_icol_)
    NoahmpIO%CHUCXY  (I,J) = energy_soa%state%ExchCoeffShUndCan(soa_icol_)
    NoahmpIO%CHV2XY  (I,J) = energy_soa%state%ExchCoeffSh2mVeg(soa_icol_)
    NoahmpIO%CHB2XY  (I,J) = energy_soa%state%ExchCoeffSh2mBare(soa_icol_)
    NoahmpIO%Q2MVXY  (I,J) = energy_soa%state%SpecHumidity2mVeg(soa_icol_) /(1.0-energy_soa%state%SpecHumidity2mVeg(soa_icol_))  ! spec humidity to mixing ratio
    NoahmpIO%Q2MBXY  (I,J) = energy_soa%state%SpecHumidity2mBare(soa_icol_)/(1.0-energy_soa%state%SpecHumidity2mBare(soa_icol_))
    if ( (energy_soa%state%AlbedoSfc(soa_icol_) >= 0.0) .and. (energy_soa%state%AlbedoSfc(soa_icol_) <= 1.0) ) then
       NoahmpIO%ALBEDO  (I,J) = energy_soa%state%AlbedoSfc(soa_icol_)
    endif
    NoahmpIO%IRRSPLH (I,J) = NoahmpIO%IRRSPLH(I,J) + &
                             (energy_soa%flux%HeatLatentIrriEvap(soa_icol_) * config_soa%domain%MainTimeStep(soa_icol_))
    NoahmpIO%TSLB    (I,1:NumSoilLayer,J)       = energy_soa%state%TemperatureSoilSnow(soa_icol_, 1:NumSoilLayer)
    NoahmpIO%TSNOXY  (I,-NumSnowLayerMax+1:0,J) = energy_soa%state%TemperatureSoilSnow(soa_icol_, -NumSnowLayerMax+1:0)

    NoahmpIO%ALBSOILDIRXY(I,1:NumSwRadBand,J) = energy_soa%state%AlbedoSoilDir(soa_icol_, 1:NumSwRadBand)
    NoahmpIO%ALBSOILDIFXY(I,1:NumSwRadBand,J) = energy_soa%state%AlbedoSoilDif(soa_icol_, 1:NumSwRadBand)
    NoahmpIO%ALBSFCDIRXY (I,1:NumSwRadBand,J) = energy_soa%state%AlbedoSfcDir (soa_icol_, 1:NumSwRadBand)
    NoahmpIO%ALBSFCDIFXY (I,1:NumSwRadBand,J) = energy_soa%state%AlbedoSfcDif (soa_icol_, 1:NumSwRadBand)
    NoahmpIO%ALBSNOWDIRXY(I,1:NumSwRadBand,J) = energy_soa%state%AlbedoSnowDir(soa_icol_, 1:NumSwRadBand)
    NoahmpIO%ALBSNOWDIFXY(I,1:NumSwRadBand,J) = energy_soa%state%AlbedoSnowDif(soa_icol_, 1:NumSwRadBand)

    ! New Calculation of total Canopy/Stomatal Conductance Based on Bonan et al. (2011), Inverse of Canopy Resistance (below)
    LeafAreaIndSunlit      = max(energy_soa%state%LeafAreaIndSunlit(soa_icol_), 0.0)
    LeafAreaIndShade       = max(energy_soa%state%LeafAreaIndShade(soa_icol_), 0.0)
    ResistanceLeafBoundary = max(energy_soa%state%ResistanceLeafBoundary(soa_icol_), 0.0)
    if ( (energy_soa%state%ResistanceStomataSunlit(soa_icol_) <= 0.0) .or. (energy_soa%state%ResistanceStomataShade(soa_icol_) <= 0.0) .or. &
         (LeafAreaIndSunlit == 0.0) .or. (LeafAreaIndShade == 0.0)       .or. &
         (energy_soa%state%ResistanceStomataSunlit(soa_icol_) == undefined_real) .or. &
         (energy_soa%state%ResistanceStomataShade(soa_icol_) == undefined_real) ) then
       NoahmpIO%RS   (I,J) = 0.0
    else
       NoahmpIO%RS   (I,J) = ((1.0 / (energy_soa%state%ResistanceStomataSunlit(soa_icol_) + ResistanceLeafBoundary) * &
                              energy_soa%state%LeafAreaIndSunlit(soa_icol_)) + &
                             ((1.0 / (energy_soa%state%ResistanceStomataShade(soa_icol_) + ResistanceLeafBoundary)) * &
                              energy_soa%state%LeafAreaIndShade(soa_icol_)))
       NoahmpIO%RS   (I,J) = 1.0 / NoahmpIO%RS (I,J) ! Resistance
    endif

    ! calculation of snow and soil energy storage
    NoahmpIO%SNOWENERGY(I,J) = 0.0
    NoahmpIO%SOILENERGY(I,J) = 0.0
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       if ( LoopInd == NumSnowLayerNeg+1 ) then
          ThicknessSnowSoilLayer = -config_soa%domain%DepthSnowSoilLayer(soa_icol_, LoopInd)
       else
          ThicknessSnowSoilLayer = config_soa%domain%DepthSnowSoilLayer(soa_icol_, LoopInd-1) - &
                                   config_soa%domain%DepthSnowSoilLayer(soa_icol_, LoopInd)
       endif
       if ( LoopInd >= 1 ) then
          NoahmpIO%SOILENERGY(I,J) = NoahmpIO%SOILENERGY(I,J) + ThicknessSnowSoilLayer * &
                                     energy_soa%state%HeatCapacSoilSnow(soa_icol_, LoopInd) * &
                                     (energy_soa%state%TemperatureSoilSnow(soa_icol_, LoopInd) - 273.16) * 0.001
       else
          NoahmpIO%SNOWENERGY(I,J) = NoahmpIO%SNOWENERGY(I,J) + ThicknessSnowSoilLayer * &
                                     energy_soa%state%HeatCapacSoilSnow(soa_icol_, LoopInd) * &
                                     (energy_soa%state%TemperatureSoilSnow(soa_icol_, LoopInd) - 273.16) * 0.001
       endif
    enddo

    end associate

  end subroutine EnergyVarOutTransfer

end module NoahmpGpuEnergyVarOutTransferMod
