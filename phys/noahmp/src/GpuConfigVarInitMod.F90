module NoahmpGpuConfigVarInitMod

!!! Initialize column (1-D) Noah-MP configuration variables
!!! Configuration variables should be first defined in ConfigVarType.F90

! ------------------------ Code history ------------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! --------------------------------------------------------------------------

  use Machine
  use NoahmpGpuVarType
  use NoahmpGpuConfigSoaVarType, only : config_soa

  implicit none

contains

!=== initialize with default values
  subroutine ConfigVarInitDefault(noahmp)
    !$acc routine seq

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

    ! config namelist variable
    soa_icol_ = noahmp%config%domain%ColumnIndex
    config_soa%nmlist%OptDynamicVeg(soa_icol_)               = undefined_int
    config_soa%nmlist%OptRainSnowPartition(soa_icol_)        = undefined_int
    config_soa%nmlist%OptSoilWaterTranspiration(soa_icol_)   = undefined_int
    config_soa%nmlist%OptGroundResistanceEvap(soa_icol_)     = undefined_int
    config_soa%nmlist%OptSurfaceDrag(soa_icol_)              = undefined_int
    config_soa%nmlist%OptStomataResistance(soa_icol_)        = undefined_int
    config_soa%nmlist%OptSnowAlbedo(soa_icol_)               = undefined_int
    config_soa%nmlist%OptSnowCoverGround(soa_icol_)          = undefined_int
    config_soa%nmlist%OptCanopyRadiationTransfer(soa_icol_)  = undefined_int
    config_soa%nmlist%OptSnowSoilTempTime(soa_icol_)         = undefined_int
    config_soa%nmlist%OptSnowThermConduct(soa_icol_)         = undefined_int
    config_soa%nmlist%OptSoilTemperatureBottom(soa_icol_)    = undefined_int
    config_soa%nmlist%OptSoilSupercoolWater(soa_icol_)       = undefined_int
    config_soa%nmlist%OptRunoffSurface(soa_icol_)            = undefined_int
    config_soa%nmlist%OptRunoffSubsurface(soa_icol_)         = undefined_int
    config_soa%nmlist%OptSoilPermeabilityFrozen(soa_icol_)   = undefined_int
    config_soa%nmlist%OptDynVicInfiltration(soa_icol_)       = undefined_int
    config_soa%nmlist%OptTileDrainage(soa_icol_)             = undefined_int
    config_soa%nmlist%OptIrrigation(soa_icol_)               = undefined_int
    config_soa%nmlist%OptIrrigationMethod(soa_icol_)         = undefined_int
    config_soa%nmlist%OptCropModel(soa_icol_)                = undefined_int
    config_soa%nmlist%OptSoilProperty(soa_icol_)             = undefined_int
    config_soa%nmlist%OptPedotransfer(soa_icol_)             = undefined_int
    config_soa%nmlist%OptGlacierTreatment(soa_icol_)         = undefined_int
    config_soa%nmlist%OptSnowCompaction(soa_icol_)           = undefined_int 
    config_soa%nmlist%OptWetlandModel(soa_icol_)             = undefined_int
    config_soa%nmlist%OptSnicarSnowShape(soa_icol_)          = undefined_int
    config_soa%nmlist%OptSnicarRTSolver(soa_icol_)           = undefined_int
    config_soa%nmlist%OptSnicarBandNum(soa_icol_)            = undefined_int
    config_soa%nmlist%OptSnicarSolarSpec(soa_icol_)          = undefined_int
    config_soa%nmlist%OptSnicarSnwOptic(soa_icol_)           = undefined_int
    config_soa%nmlist%OptSnicarDustOptic(soa_icol_)          = undefined_int
    config_soa%nmlist%FlagSnicarSnowBCIntmix(soa_icol_)      = .false.
    config_soa%nmlist%FlagSnicarSnowDustIntmix(soa_icol_)    = .false.
    config_soa%nmlist%FlagSnicarUseAerosol(soa_icol_)        = .false.
    config_soa%nmlist%FlagSnicarUseOC(soa_icol_)             = .false.
    config_soa%nmlist%FlagSnicarAerosolReadTable(soa_icol_)  = .false.

    ! config domain variable
    config_soa%domain%LandUseDataName(soa_icol_)             = 0  ! C5 enum: unset/MODIS placeholder; capability requires USGS=1
    config_soa%domain%FlagUrban(soa_icol_)                   = .false.
    config_soa%domain%FlagCropland(soa_icol_)                = .false.
    config_soa%domain%FlagWetland(soa_icol_)                 = .false.
    config_soa%domain%FlagDynamicCrop(soa_icol_)             = .false.
    config_soa%domain%FlagDynamicVeg(soa_icol_)              = .false.
    config_soa%domain%FlagSoilProcess(soa_icol_)             = .false.
    config_soa%domain%NumSoilTimeStep(soa_icol_)             = undefined_int
    config_soa%domain%NumSnowLayerMax(soa_icol_)             = undefined_int
    config_soa%domain%NumSnowLayerNeg(soa_icol_)             = undefined_int
    config_soa%domain%NumSoilLayer(soa_icol_)                = undefined_int
    noahmp%config%domain%GridIndexI                  = undefined_int
    noahmp%config%domain%GridIndexJ                  = undefined_int
    config_soa%domain%VegType(soa_icol_)                     = undefined_int
    config_soa%domain%CropType(soa_icol_)                    = undefined_int
    config_soa%domain%SurfaceType(soa_icol_)                 = undefined_int
    config_soa%domain%NumSwRadBand(soa_icol_)                = undefined_int
    config_soa%domain%SoilColor(soa_icol_)                   = undefined_int
    config_soa%domain%IndicatorIceSfc(soa_icol_)             = undefined_int
    config_soa%domain%NumCropGrowStage(soa_icol_)            = undefined_int
    config_soa%domain%IndexWaterPoint(soa_icol_)             = undefined_int
    config_soa%domain%IndexBarrenPoint(soa_icol_)            = undefined_int
    config_soa%domain%IndexIcePoint(soa_icol_)               = undefined_int
    config_soa%domain%IndexCropPoint(soa_icol_)              = undefined_int
    config_soa%domain%IndexEBLForest(soa_icol_)              = undefined_int
    config_soa%domain%NumDayInYear(soa_icol_)                = undefined_int
    config_soa%domain%RunoffSlopeType(soa_icol_)             = undefined_int
    config_soa%domain%MainTimeStep(soa_icol_)                = undefined_real
    config_soa%domain%SoilTimeStep(soa_icol_)                = undefined_real
    config_soa%domain%GridSize(soa_icol_)                    = undefined_real
    config_soa%domain%DayJulianInYear(soa_icol_)             = undefined_real
    config_soa%domain%CosSolarZenithAngle(soa_icol_)         = undefined_real
    config_soa%domain%RefHeightAboveSfc(soa_icol_)           = undefined_real
    config_soa%domain%ThicknessAtmosBotLayer(soa_icol_)      = undefined_real
    config_soa%domain%Latitude(soa_icol_)                    = undefined_real
    config_soa%domain%DepthSoilTempBottom(soa_icol_)         = undefined_real
    config_soa%domain%NumTempSnwAgeSnicar(soa_icol_)         = undefined_int
    config_soa%domain%NumTempGradSnwAgeSnicar(soa_icol_)     = undefined_int
    config_soa%domain%NumDensitySnwAgeSnicar(soa_icol_)      = undefined_int
    config_soa%domain%NumSnicarRadBand(soa_icol_)            = undefined_int
    config_soa%domain%NumRadiusSnwMieSnicar(soa_icol_)       = undefined_int

  end subroutine ConfigVarInitDefault

end module NoahmpGpuConfigVarInitMod
