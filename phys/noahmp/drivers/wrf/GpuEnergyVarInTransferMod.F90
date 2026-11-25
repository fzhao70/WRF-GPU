module NoahmpGpuEnergyVarInTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: EnergyVarInTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! Transfer input 2-D NoahmpIO Energy variables to 1-D column variable
!!! 1-D variables should be first defined in /src/EnergyVarType.F90
!!! 2-D variables should be first defined in NoahmpIOVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpC4ParameterTypeMod, only : noahmp_c4_parameter_payload_type
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

!=== initialize with input data or table values

  subroutine EnergyVarInTransfer(noahmp, NoahmpIO, parameters)

    !$acc routine seq

    implicit none

    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    type(noahmp_type),   intent(inout) :: noahmp
    type(noahmp_c4_parameter_payload_type), intent(in) :: parameters

    ! local loop index
    integer                          :: SoilLayerIndex
    integer :: soa_icol_

! -------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                    &
              I                     => noahmp%config%domain%GridIndexI           ,&
              J                     => noahmp%config%domain%GridIndexJ           ,&
              VegType               => config_soa%domain%VegType(soa_icol_)              ,&
              SoilType              => config_soa%domain%SoilType             ,&
              CropType              => config_soa%domain%CropType(soa_icol_)             ,&
              SoilColor             => config_soa%domain%SoilColor(soa_icol_)            ,&
              FlagUrban             => config_soa%domain%FlagUrban(soa_icol_)            ,&
              NumSnowLayerMax       => config_soa%domain%NumSnowLayerMax(soa_icol_)      ,&
              NumSoilLayer          => config_soa%domain%NumSoilLayer(soa_icol_)         ,&
              NumSwRadBand          => config_soa%domain%NumSwRadBand(soa_icol_)         ,&
              NumSnicarRadBand      => config_soa%domain%NumSnicarRadBand(soa_icol_)     ,&
              NumRadiusSnwMieSnicar => config_soa%domain%NumRadiusSnwMieSnicar(soa_icol_) &
             )
! -------------------------------------------------------------------------

    ! energy state variables
    energy_soa%state%LeafAreaIndex(soa_icol_)                             = NoahmpIO%LAI     (I,J)
    energy_soa%state%StemAreaIndex(soa_icol_)                             = NoahmpIO%XSAIXY  (I,J)
    energy_soa%state%SpecHumiditySfcMean(soa_icol_)                       = NoahmpIO%QSFC    (I,J)
    energy_soa%state%TemperatureGrd(soa_icol_)                            = NoahmpIO%TGXY    (I,J)
    energy_soa%state%TemperatureCanopy(soa_icol_)                         = NoahmpIO%TVXY    (I,J)
    energy_soa%state%SnowAgeNondim(soa_icol_)                             = NoahmpIO%TAUSSXY (I,J)
    energy_soa%state%AlbedoSnowPrev(soa_icol_)                            = NoahmpIO%ALBOLDXY(I,J)
    energy_soa%state%PressureVaporCanAir(soa_icol_)                       = NoahmpIO%EAHXY   (I,J)
    energy_soa%state%TemperatureCanopyAir(soa_icol_)                      = NoahmpIO%TAHXY   (I,J)
    energy_soa%state%ExchCoeffShSfc(soa_icol_)                            = NoahmpIO%CHXY    (I,J) 
    energy_soa%state%ExchCoeffMomSfc(soa_icol_)                           = NoahmpIO%CMXY    (I,J)
    energy_soa%state%TemperatureSoilSnow(soa_icol_, -NumSnowLayerMax+1:0) = NoahmpIO%TSNOXY  (I,-NumSnowLayerMax+1:0,J)
    energy_soa%state%TemperatureSoilSnow(soa_icol_, 1:NumSoilLayer)       = NoahmpIO%TSLB    (I,1:NumSoilLayer,J)
    energy_soa%state%PressureAtmosCO2(soa_icol_)                          = parameters%co2_table * forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)
    energy_soa%state%PressureAtmosO2(soa_icol_)                           = parameters%o2_table  * forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)
    energy_soa%state%AlbedoSoilDir(soa_icol_, 1:NumSwRadBand)             = NoahmpIO%ALBSOILDIRXY(I,1:NumSwRadBand,J)
    energy_soa%state%AlbedoSoilDif(soa_icol_, 1:NumSwRadBand)             = NoahmpIO%ALBSOILDIFXY(I,1:NumSwRadBand,J)
    ! vegetation treatment for USGS land types (playa, lava, sand to bare)
    if ( (VegType == 25) .or. (VegType == 26) .or. (VegType == 27) ) then
       energy_soa%state%VegFrac(soa_icol_)       = 0.0
       energy_soa%state%LeafAreaIndex(soa_icol_) = 0.0
    endif

    ! energy flux variables
    energy_soa%flux%HeatGroundTotAcc(soa_icol_)                           = NoahmpIO%ACC_SSOILXY(I,J)

    ! energy parameter variables
    energy_soa%param%SoilHeatCapacity(soa_icol_)                          = parameters%csoil_table
    energy_soa%param%SnowAlbRefClass(soa_icol_)                           = parameters%class_alb_ref_table
    energy_soa%param%SnowAgeFacClass(soa_icol_)                           = parameters%class_sno_age_table
    energy_soa%param%SnowAlbFreshClass(soa_icol_)                         = parameters%class_alb_new_table
    energy_soa%param%UpscatterCoeffSnowDir(soa_icol_)                     = parameters%betads_table
    energy_soa%param%UpscatterCoeffSnowDif(soa_icol_)                     = parameters%betais_table
    energy_soa%param%ZilitinkevichCoeff(soa_icol_)                        = parameters%czil_table
    energy_soa%param%EmissivitySnow(soa_icol_)                            = parameters%snow_emis_table
    energy_soa%param%EmissivitySoilLake(soa_icol_, :)                        = parameters%eg_table
    if ( VegType == config_soa%domain%IndexIcePoint(soa_icol_) ) then
       energy_soa%param%AlbedoLandIce(soa_icol_, :) = parameters%albice_table
    endif
    energy_soa%param%RoughLenMomSnow(soa_icol_)                           = parameters%z0sno_table
    energy_soa%param%RoughLenMomSoil(soa_icol_)                           = parameters%z0soil_table
    energy_soa%param%RoughLenMomLake(soa_icol_)                           = parameters%z0lake_table
    energy_soa%param%EmissivityIceSfc(soa_icol_)                          = parameters%eice_table
    energy_soa%param%ResistanceSoilExp(soa_icol_)                         = parameters%rsurf_exp_table
    energy_soa%param%ResistanceSnowSfc(soa_icol_)                         = parameters%rsurf_snow_table
    energy_soa%param%VegFracAnnMax(soa_icol_)                             = NoahmpIO%GVFMAX(I,J) / 100.0
    energy_soa%param%VegFracGreen(soa_icol_)                              = NoahmpIO%VEGFRA(I,J) / 100.0
    energy_soa%param%TreeCrownRadius(soa_icol_)                           = parameters%rc_table    (VegType)
    energy_soa%param%HeightCanopyTop(soa_icol_)                           = parameters%hvt_table   (VegType)
    energy_soa%param%HeightCanopyBot(soa_icol_)                           = parameters%hvb_table   (VegType)
    energy_soa%param%RoughLenMomVeg(soa_icol_)                            = parameters%z0mvt_table (VegType)
    energy_soa%param%CanopyWindExtFac(soa_icol_)                          = parameters%cwpvt_table (VegType)
    energy_soa%param%TreeDensity(soa_icol_)                               = parameters%den_table   (VegType)
    energy_soa%param%CanopyOrientIndex(soa_icol_)                         = parameters%xl_table    (VegType)
    energy_soa%param%ConductanceLeafMin(soa_icol_)                        = parameters%bp_table    (VegType)
    energy_soa%param%Co2MmConst25C(soa_icol_)                             = parameters%kc25_table  (VegType)
    energy_soa%param%O2MmConst25C(soa_icol_)                              = parameters%ko25_table  (VegType)
    energy_soa%param%Co2MmConstQ10(soa_icol_)                             = parameters%akc_table   (VegType)
    energy_soa%param%O2MmConstQ10(soa_icol_)                              = parameters%ako_table   (VegType)
    energy_soa%param%LeafDimLength(soa_icol_)                             = parameters%dleaf_table (VegType)
    energy_soa%param%HeatCapacCanFac(soa_icol_)                           = parameters%cbiom_table (VegType)
    energy_soa%param%LeafAreaIndexMon (soa_icol_, 1:12)                   = parameters%laim_table  (VegType,1:12)
    energy_soa%param%StemAreaIndexMon (soa_icol_, 1:12)                   = parameters%saim_table  (VegType,1:12)
    energy_soa%param%ReflectanceLeaf  (soa_icol_, 1:NumSwRadBand)         = parameters%rhol_table  (VegType,1:NumSwRadBand)
    energy_soa%param%ReflectanceStem  (soa_icol_, 1:NumSwRadBand)         = parameters%rhos_table  (VegType,1:NumSwRadBand)
    energy_soa%param%TransmittanceLeaf(soa_icol_, 1:NumSwRadBand)         = parameters%taul_table  (VegType,1:NumSwRadBand)
    energy_soa%param%TransmittanceStem(soa_icol_, 1:NumSwRadBand)         = parameters%taus_table  (VegType,1:NumSwRadBand)
    energy_soa%param%AlbedoSoilSat    (soa_icol_, 1:NumSwRadBand)         = parameters%albsat_table(SoilColor,1:NumSwRadBand)
    energy_soa%param%AlbedoSoilDry    (soa_icol_, 1:NumSwRadBand)         = parameters%albdry_table(SoilColor,1:NumSwRadBand)
    energy_soa%param%AlbedoLakeFrz    (soa_icol_, 1:NumSwRadBand)         = parameters%alblak_table(1:NumSwRadBand)
    energy_soa%param%ScatterCoeffSnow (soa_icol_, 1:NumSwRadBand)         = parameters%omegas_table(1:NumSwRadBand)


    do SoilLayerIndex = 1, size(SoilType(soa_icol_, :))
       energy_soa%param%SoilQuartzFrac(soa_icol_, SoilLayerIndex) = parameters%quartz_table(SoilType(soa_icol_, SoilLayerIndex))
    enddo

    ! spatial varying soil input

    if ( FlagUrban .eqv. .true. ) energy_soa%param%SoilHeatCapacity(soa_icol_) = 3.0e6


    end associate

  end subroutine EnergyVarInTransfer

end module NoahmpGpuEnergyVarInTransferMod
