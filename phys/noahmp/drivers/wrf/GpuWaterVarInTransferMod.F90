module NoahmpGpuWaterVarInTransferMod

! S4c TRANSFER CLONE: runoff parameter copies restored; other excluded branches remain absent.
! Source file: WaterVarInTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! Transfer input 2-D NoahmpIO Water variables to 1-D column variable
!!! 1-D variables should be first defined in /src/WaterVarType.F90
!!! 2-D variables should be first defined in NoahmpIOVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpC4ParameterTypeMod, only : noahmp_c4_parameter_payload_type
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

!=== initialize with input data or table values

  subroutine WaterVarInTransfer(noahmp, NoahmpIO, parameters)

    !$acc routine seq

    implicit none

    type(noahmp_type),   intent(inout) :: noahmp
    type(noahmp_c4_parameter_payload_type), intent(in) :: parameters
    type(NoahmpIO_type), intent(inout) :: NoahmpIO

    ! local variables 
    integer                            :: IndexSoilLayer
    integer :: soa_icol_

! -------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                         &
              I               => noahmp%config%domain%GridIndexI      ,&
              J               => noahmp%config%domain%GridIndexJ      ,&
              NumSnowLayerMax => config_soa%domain%NumSnowLayerMax(soa_icol_) ,&
              NumSoilLayer    => config_soa%domain%NumSoilLayer(soa_icol_)    ,&
              VegType         => config_soa%domain%VegType(soa_icol_)         ,&
              SoilType        => config_soa%domain%SoilType        ,&
              FlagUrban       => config_soa%domain%FlagUrban(soa_icol_)       ,&
              RunoffSlopeType => config_soa%domain%RunoffSlopeType(soa_icol_) ,&
              NumSnowLayerNeg => config_soa%domain%NumSnowLayerNeg(soa_icol_)  &
             )
! -------------------------------------------------------------------------

    ! water state variables
    water_soa%state%CanopyLiqWater(soa_icol_)                     = NoahmpIO%CANLIQXY   (I,J)
    water_soa%state%CanopyIce(soa_icol_)                          = NoahmpIO%CANICEXY   (I,J)
    water_soa%state%CanopyWetFrac(soa_icol_)                      = NoahmpIO%FWETXY     (I,J)
    water_soa%state%SnowWaterEquiv(soa_icol_)                     = NoahmpIO%SNOW       (I,J)
    water_soa%state%SnowWaterEquivPrev(soa_icol_)                 = NoahmpIO%SNEQVOXY   (I,J) 
    water_soa%state%SnowDepth(soa_icol_)                          = NoahmpIO%SNOWH      (I,J)
    water_soa%state%IrrigationFracFlood(soa_icol_)                = NoahmpIO%FIFRACT    (I,J)
    water_soa%state%IrrigationAmtFlood(soa_icol_)                 = NoahmpIO%IRWATFI    (I,J)
    water_soa%state%IrrigationFracMicro(soa_icol_)                = NoahmpIO%MIFRACT    (I,J)
    water_soa%state%IrrigationAmtMicro(soa_icol_)                 = NoahmpIO%IRWATMI    (I,J) 
    water_soa%state%IrrigationFracSprinkler(soa_icol_)            = NoahmpIO%SIFRACT    (I,J)
    water_soa%state%IrrigationAmtSprinkler(soa_icol_)             = NoahmpIO%IRWATSI    (I,J)  
    water_soa%state%WaterTableDepth(soa_icol_)                    = NoahmpIO%ZWTXY      (I,J) 
    water_soa%state%SoilMoistureToWT(soa_icol_)                   = NoahmpIO%SMCWTDXY   (I,J)
    water_soa%state%TileDrainFrac(soa_icol_)                      = NoahmpIO%TD_FRACTION(I,J)
    water_soa%state%WaterStorageAquifer(soa_icol_)                = NoahmpIO%WAXY       (I,J)
    water_soa%state%WaterStorageSoilAqf(soa_icol_)                = NoahmpIO%WTXY       (I,J)
    water_soa%state%WaterStorageLake(soa_icol_)                   = NoahmpIO%WSLAKEXY   (I,J)
    water_soa%state%IrrigationFracGrid(soa_icol_)                 = NoahmpIO%IRFRACT    (I,J)
    water_soa%state%IrrigationCntSprinkler(soa_icol_)             = NoahmpIO%IRNUMSI    (I,J)     
    water_soa%state%IrrigationCntMicro(soa_icol_)                 = NoahmpIO%IRNUMMI    (I,J)
    water_soa%state%IrrigationCntFlood(soa_icol_)                 = NoahmpIO%IRNUMFI    (I,J)
    water_soa%state%SnowIce     (soa_icol_, -NumSnowLayerMax+1:0) = NoahmpIO%SNICEXY    (I,-NumSnowLayerMax+1:0,J)
    water_soa%state%SnowLiqWater(soa_icol_, -NumSnowLayerMax+1:0) = NoahmpIO%SNLIQXY    (I,-NumSnowLayerMax+1:0,J)
    water_soa%state%SoilLiqWater      (soa_icol_, 1:NumSoilLayer) = NoahmpIO%SH2O       (I,1:NumSoilLayer,J)
    water_soa%state%SoilMoisture      (soa_icol_, 1:NumSoilLayer) = NoahmpIO%SMOIS      (I,1:NumSoilLayer,J)    
    water_soa%state%SoilMoistureEqui  (soa_icol_, 1:NumSoilLayer) = NoahmpIO%SMOISEQ    (I,1:NumSoilLayer,J)
    water_soa%state%RechargeGwDeepWT(soa_icol_)                   = 0.0
    water_soa%state%RechargeGwShallowWT(soa_icol_)                = 0.0
#ifdef WRF_HYDRO
    ! Phase 49 H1 (carrier stage 15): WRF-Hydro exchange, WaterVarInTransferMod.F90:84-87.
    water_soa%state%WaterTableHydro(soa_icol_)                    = NoahmpIO%ZWATBLE2D  (I,J)
    water_soa%state%WaterHeadSfc(soa_icol_)                       = NoahmpIO%sfcheadrt  (I,J)
#endif
    ! SNICAR


    ! water flux variables
    water_soa%flux%EvapSoilSfcLiqAcc(soa_icol_)                   = NoahmpIO%ACC_QSEVAXY (I,J)
    water_soa%flux%SoilSfcInflowAcc(soa_icol_)                    = NoahmpIO%ACC_QINSURXY(I,J)
    water_soa%flux%SfcWaterTotChgAcc(soa_icol_)                   = NoahmpIO%ACC_DWATERXY(I,J)
    water_soa%flux%PrecipTotAcc(soa_icol_)                        = NoahmpIO%ACC_PRCPXY  (I,J)
    water_soa%flux%EvapCanopyNetAcc(soa_icol_)                    = NoahmpIO%ACC_ECANXY  (I,J)
    water_soa%flux%TranspirationAcc(soa_icol_)                    = NoahmpIO%ACC_ETRANXY (I,J)
    water_soa%flux%EvapGroundNetAcc(soa_icol_)                    = NoahmpIO%ACC_EDIRXY  (I,J)
    water_soa%flux%TranspWatLossSoilAcc(soa_icol_, 1:NumSoilLayer)= NoahmpIO%ACC_ETRANIXY(I,1:NumSoilLayer,J)
    water_soa%flux%GlacierExcessFlowAcc(soa_icol_)                = NoahmpIO%ACC_GLAFLWXY(I,J)
    ! SNICAR


    ! water parameter variables
    water_soa%param%DrainSoilLayerInd(soa_icol_)                  = parameters%drain_layer_opt_table
    water_soa%param%CanopyLiqHoldCap(soa_icol_)                   = parameters%ch2op_table(VegType)
    water_soa%param%SnowCompactAgingFac1(soa_icol_)               = parameters%c3_snowcompact_table
    water_soa%param%SnowCompactAgingFac2(soa_icol_)               = parameters%c4_snowcompact_table
    water_soa%param%SnowCompactAgingFac3(soa_icol_)               = parameters%c5_snowcompact_table
    water_soa%param%SnowCompactAgingMax(soa_icol_)                = parameters%dm_snowcompact_table
    water_soa%param%SnowViscosityCoeff(soa_icol_)                 = parameters%eta0_snowcompact_table
    water_soa%param%SnowCompactmAR24(soa_icol_)                   = parameters%snowcompactm_ar24_table
    water_soa%param%SnowCompactbAR24(soa_icol_)                   = parameters%snowcompactb_ar24_table
    water_soa%param%SnowCompactP1AR24(soa_icol_)                  = parameters%snowcompact_p1_ar24_table
    water_soa%param%SnowCompactP2AR24(soa_icol_)                  = parameters%snowcompact_p2_ar24_table
    water_soa%param%SnowCompactP3AR24(soa_icol_)                  = parameters%snowcompact_p3_ar24_table
    water_soa%param%BurdenFacUpAR24(soa_icol_)                    = parameters%snowcompact_up_ar24_table
    water_soa%param%SnowLiqFracMax(soa_icol_)                     = parameters%snliqmaxfrac_table
    water_soa%param%SnowLiqHoldCap(soa_icol_)                     = parameters%ssi_table
    water_soa%param%SnowLiqReleaseFac(soa_icol_)                  = parameters%snow_ret_fac_table
    water_soa%param%SoilConductivityRef(soa_icol_)                = parameters%refdk_table
    water_soa%param%SoilInfilFacRef(soa_icol_)                    = parameters%refkdt_table
    water_soa%param%GroundFrzCoeff(soa_icol_)                     = parameters%frzk_table
    water_soa%param%GridTopoIndex(soa_icol_)                      = parameters%timean_table
    water_soa%param%SoilSfcSatFracMax(soa_icol_)                  = parameters%fsatmx_table
    water_soa%param%SpecYieldGw(soa_icol_)                        = parameters%rous_table
    water_soa%param%MicroPoreContent(soa_icol_)                   = parameters%cmic_table
    water_soa%param%WaterStorageLakeMax(soa_icol_)                = parameters%wslmax_table
    water_soa%param%SnoWatEqvMaxGlacier(soa_icol_)                = parameters%swemaxgla_table
    water_soa%param%IrriFracThreshold(soa_icol_)                  = parameters%irr_frac_table
    water_soa%param%SnowfallDensityMax(soa_icol_)                 = parameters%snowden_max_table
    water_soa%param%SnowMassFullCoverOld(soa_icol_)               = parameters%swemx_table
    water_soa%param%SoilMatPotentialWilt(soa_icol_)               = parameters%psiwlt_table
    water_soa%param%SnowMeltFac(soa_icol_)                        = parameters%mfsno_table(VegType)
    water_soa%param%SnowCoverFac(soa_icol_)                       = parameters%scffac_table(VegType)
    water_soa%param%InfilFacVic(soa_icol_)                        = parameters%bvic_table(SoilType(soa_icol_, 1))
    water_soa%param%TensionWatDistrInfl(soa_icol_)                = parameters%axaj_table(SoilType(soa_icol_, 1))
    water_soa%param%TensionWatDistrShp(soa_icol_)                 = parameters%bxaj_table(SoilType(soa_icol_, 1))
    water_soa%param%FreeWatDistrShp(soa_icol_)                    = parameters%xxaj_table(SoilType(soa_icol_, 1))
    water_soa%param%InfilHeteroDynVic(soa_icol_)                  = parameters%bbvic_table(SoilType(soa_icol_, 1))
    water_soa%param%InfilCapillaryDynVic(soa_icol_)               = parameters%gdvic_table(SoilType(soa_icol_, 1))
    water_soa%param%InfilFacDynVic(soa_icol_)                     = parameters%bdvic_table(SoilType(soa_icol_, 1))
    water_soa%param%LateralWatCondFac(soa_icol_)                  = parameters%klat_fac_table(SoilType(soa_icol_, 1))
    water_soa%param%NumSoilLayerRoot(soa_icol_)                   = parameters%nroot_table(VegType)
    water_soa%param%SoilDrainSlope(soa_icol_)                     = parameters%slope_table(RunoffSlopeType)

    ! SNICAR

    ! soil properties
    do IndexSoilLayer = 1, size(SoilType(soa_icol_, :))
       water_soa%param%SoilMoistureSat       (soa_icol_, IndexSoilLayer) = parameters%smcmax_table(SoilType(soa_icol_, IndexSoilLayer))
       water_soa%param%SoilMoistureWilt      (soa_icol_, IndexSoilLayer) = parameters%smcwlt_table(SoilType(soa_icol_, IndexSoilLayer))
       water_soa%param%SoilMoistureFieldCap  (soa_icol_, IndexSoilLayer) = parameters%smcref_table(SoilType(soa_icol_, IndexSoilLayer))
       water_soa%param%SoilWatDiffusivitySat (soa_icol_, IndexSoilLayer) = parameters%dwsat_table (SoilType(soa_icol_, IndexSoilLayer))
       water_soa%param%SoilWatConductivitySat(soa_icol_, IndexSoilLayer) = parameters%dksat_table (SoilType(soa_icol_, IndexSoilLayer))
       water_soa%param%SoilExpCoeffB         (soa_icol_, IndexSoilLayer) = parameters%bexp_table  (SoilType(soa_icol_, IndexSoilLayer))
       water_soa%param%SoilMatPotentialSat   (soa_icol_, IndexSoilLayer) = parameters%psisat_table(SoilType(soa_icol_, IndexSoilLayer))
    enddo
   
    ! spatial varying soil texture and properties directly from input

    ! spatial varying wetland parameters from input

    ! derived water parameters
    water_soa%param%SoilInfilMaxCoeff(soa_icol_)  = water_soa%param%SoilInfilFacRef(soa_icol_) *           &
                                            water_soa%param%SoilWatConductivitySat(soa_icol_, 1) / &
                                            water_soa%param%SoilConductivityRef(soa_icol_)
    if ( FlagUrban .eqv. .true. ) then
       water_soa%param%SoilMoistureSat     (soa_icol_, :) = 0.45
       water_soa%param%SoilMoistureFieldCap(soa_icol_, :) = 0.42
       water_soa%param%SoilMoistureWilt    (soa_icol_, :) = 0.40
       water_soa%param%SoilMoistureDry     (soa_icol_, :) = 0.40
    endif

    if ( SoilType(soa_icol_, 1) /= 14 ) then
       water_soa%param%SoilImpervFracCoeff(soa_icol_) = water_soa%param%GroundFrzCoeff(soa_icol_) *       &
                                                ((water_soa%param%SoilMoistureSat(soa_icol_, 1) / &
                                                 water_soa%param%SoilMoistureFieldCap(soa_icol_, 1)) * (0.412/0.468))
    endif

    water_soa%state%SnowIceFracPrev(soa_icol_, :) = 0.0
    water_soa%state%SnowIceFracPrev(soa_icol_, NumSnowLayerNeg+1:0) = NoahmpIO%SNICEXY(I,NumSnowLayerNeg+1:0,J) /  & 
                                                              (NoahmpIO%SNICEXY(I,NumSnowLayerNeg+1:0,J) + &
                                                               NoahmpIO%SNLIQXY(I,NumSnowLayerNeg+1:0,J))


    end associate

  end subroutine WaterVarInTransfer

end module NoahmpGpuWaterVarInTransferMod
