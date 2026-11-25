module NoahmpGpuConfigSoaVarType

  use Machine, only : kind_noahmp

  implicit none
  save
  private

! Structure-of-Arrays mirror of ConfigVarType.
! The leading dimension is always the column index.

  type :: soa_namelist_type

    integer, allocatable :: OptDynamicVeg(:)  ! options for dynamic vegetation
    integer, allocatable :: OptRainSnowPartition(:)  ! options for partitioning  precipitation into rainfall & snowfall
    integer, allocatable :: OptSoilWaterTranspiration(:)  ! options for soil moisture factor for stomatal resistance & evapotranspiration
    integer, allocatable :: OptGroundResistanceEvap(:)  ! options for ground resistent to evaporation/sublimation
    integer, allocatable :: OptSurfaceDrag(:)  ! options for surface layer drag/exchange coefficient
    integer, allocatable :: OptStomataResistance(:)  ! options for canopy stomatal resistance
    integer, allocatable :: OptSnowAlbedo(:)  ! options for ground snow surface albedo
    integer, allocatable :: OptCanopyRadiationTransfer(:)  ! options for canopy radiation transfer
    integer, allocatable :: OptSnowSoilTempTime(:)  ! options for snow/soil temperature time scheme (only layer 1)
    integer, allocatable :: OptSnowThermConduct(:)  ! options for snow thermal conductivity
    integer, allocatable :: OptSoilTemperatureBottom(:)  ! options for lower boundary condition of soil temperature
    integer, allocatable :: OptSoilSupercoolWater(:)  ! options for soil supercooled liquid water
    integer, allocatable :: OptRunoffSurface(:)  ! options for surface runoff
    integer, allocatable :: OptRunoffSubsurface(:)  ! options for drainage & subsurface runoff 
    integer, allocatable :: OptSoilPermeabilityFrozen(:)  ! options for frozen soil permeability
    integer, allocatable :: OptDynVicInfiltration(:)  ! options for infiltration in dynamic VIC runoff scheme
    integer, allocatable :: OptTileDrainage(:)  ! options for tile drainage 
    integer, allocatable :: OptIrrigation(:)  ! options for irrigation
    integer, allocatable :: OptIrrigationMethod(:)  ! options for irrigation method
    integer, allocatable :: OptCropModel(:)  ! options for crop model
    integer, allocatable :: OptSoilProperty(:)  ! options for defining soil properties
    integer, allocatable :: OptPedotransfer(:)  ! options for pedotransfer functions 
    integer, allocatable :: OptGlacierTreatment(:)  ! options for glacier treatment
    integer, allocatable :: OptSnowCompaction(:)  ! options for ground snow compaction
    integer, allocatable :: OptSnowCoverGround(:)  ! options for ground snow cover fraction
    integer, allocatable :: OptWetlandModel(:)  ! option for wetland model
    integer, allocatable :: OptSnicarSnowShape(:)  ! options for snow grain shape in SNICAR (He et al. 2017 JC)
    integer, allocatable :: OptSnicarRTSolver(:)  ! option for two different SNICAR radiative transfer solver
    integer, allocatable :: OptSnicarBandNum(:)  ! option for SNICAR number of solar bands in RT solver
    integer, allocatable :: OptSnicarSolarSpec(:)  ! option for SNICAR downward solar spectrum 
    integer, allocatable :: OptSnicarSnwOptic(:)  ! option for snow optics using different refractive index databases in SNICAR
    integer, allocatable :: OptSnicarDustOptic(:)  ! option for dust optics for SNICAR snow albedo calculation
    logical, allocatable :: FlagSnicarSnowBCIntmix(:)  ! flag to determine SNICAR BC-snow mixing state
    logical, allocatable :: FlagSnicarSnowDustIntmix(:)  ! flag to determine SNICAR dust-snow mixing state
    logical, allocatable :: FlagSnicarUseAerosol(:)  ! option to turn on/off aerosol deposition flux effect in snow in SNICAR
    logical, allocatable :: FlagSnicarUseOC(:)  ! option to activate OC in snow in SNICAR
    logical, allocatable :: FlagSnicarAerosolReadTable(:)  ! option to read aerosol deposition fluxes from table or not

  end type soa_namelist_type

  type :: soa_domain_type

    integer, allocatable :: LandUseDataName(:)  ! landuse dataset name (USGS or MODIFIED_IGBP_MODIS_NOAH)
    logical, allocatable :: FlagUrban(:)  ! flag for urban grid
    logical, allocatable :: FlagCropland(:)  ! flag to identify croplands
    logical, allocatable :: FlagWetland(:)  ! flag to identify wetlands
    logical, allocatable :: FlagDynamicCrop(:)  ! flag to activate dynamic crop model
    logical, allocatable :: FlagDynamicVeg(:)  ! flag to activate dynamic vegetation scheme
    logical, allocatable :: FlagSoilProcess(:)  ! flag to determine if calculating soil processes
    integer, allocatable :: ColumnIndex(:)  ! packed Structure-of-Arrays column index
    integer, allocatable :: VegType(:)  ! vegetation type
    integer, allocatable :: CropType(:)  ! crop type
    integer, allocatable :: NumSoilLayer(:)  ! number of soil layers
    integer, allocatable :: NumSnowLayerMax(:)  ! maximum number of snow layers
    integer, allocatable :: NumSnowLayerNeg(:)  ! actual number of snow layers (negative)
    integer, allocatable :: SurfaceType(:)  ! surface type (1=soil; 2=lake)
    integer, allocatable :: NumSwRadBand(:)  ! number of shortwave radiation bands
    integer, allocatable :: SoilColor(:)  ! soil color type for albedo
    integer, allocatable :: IndicatorIceSfc(:)  ! indicator for ice surface/point (1=sea ice, 0=non-ice, -1=land ice)
    integer, allocatable :: IndexWaterPoint(:)  ! land type index for water point
    integer, allocatable :: IndexBarrenPoint(:)  ! land type index for barren land point
    integer, allocatable :: IndexIcePoint(:)  ! land type index for  ice point
    integer, allocatable :: IndexCropPoint(:)  ! land type index for cropland point
    integer, allocatable :: IndexEBLForest(:)  ! land type index for evergreen broadleaf (EBL) Forest
    integer, allocatable :: NumCropGrowStage(:)  ! number of crop growth stages
    integer, allocatable :: NumDayInYear(:)  ! Number of days in the particular year
    integer, allocatable :: RunoffSlopeType(:)  ! underground runoff slope term type
    integer, allocatable :: NumSoilTimeStep(:)  ! number of timesteps to calculate soil processes
    integer, allocatable :: NumTempSnwAgeSnicar(:)  ! maxiumum temperature index used in aging lookup table [idx]
    integer, allocatable :: NumTempGradSnwAgeSnicar(:)  ! maxiumum temperature gradient index used in aging lookup table [idx]
    integer, allocatable :: NumDensitySnwAgeSnicar(:)  ! maxiumum snow density index used in aging lookup table [idx]
    integer, allocatable :: NumSnicarRadBand(:)  ! wavelength bands used in SNICAR snow albedo calculation
    integer, allocatable :: NumRadiusSnwMieSnicar(:)  ! number of effective radius indices used in Mie lookup table [idx] 
    real(kind=kind_noahmp), allocatable :: MainTimeStep(:)  ! noahmp main timestep [sec]
    real(kind=kind_noahmp), allocatable :: SoilTimeStep(:)  ! soil timestep [sec]
    real(kind=kind_noahmp), allocatable :: GridSize(:)  ! noahmp model grid spacing [m]
    real(kind=kind_noahmp), allocatable :: DayJulianInYear(:)  ! julian day of the year
    real(kind=kind_noahmp), allocatable :: CosSolarZenithAngle(:)  ! cosine solar zenith angle
    real(kind=kind_noahmp), allocatable :: RefHeightAboveSfc(:)  ! reference height [m] above surface zero plane (including vegetation)
    real(kind=kind_noahmp), allocatable :: ThicknessAtmosBotLayer(:)  ! thickness of atmospheric bottom layers [m]
    real(kind=kind_noahmp), allocatable :: Latitude(:)  ! latitude [degree]
    real(kind=kind_noahmp), allocatable :: DepthSoilTempBottom(:)  ! depth [m, negative] from soil surface for lower boundary soil temperature forcing
    integer, allocatable :: SoilType(:,:)  ! soil type for each soil layer
    real(kind=kind_noahmp), allocatable :: DepthSoilLayer(:,:)  ! depth [m] of layer-bottom from soil surface
    real(kind=kind_noahmp), allocatable :: ThicknessSnowSoilLayer(:,:)  ! snow and soil layer thickness [m]
    real(kind=kind_noahmp), allocatable :: DepthSnowSoilLayer(:,:)  ! snow and soil layer-bottom depth [m]
    real(kind=kind_noahmp), allocatable :: ThicknessSoilLayer(:,:)  ! soil layer thickness [m]

  end type soa_domain_type

  type, public :: config_soa_type

    type(soa_namelist_type) :: nmlist
    type(soa_domain_type) :: domain

  end type config_soa_type

  type(config_soa_type), save, public :: config_soa
  !$acc declare create(config_soa)

end module NoahmpGpuConfigSoaVarType

