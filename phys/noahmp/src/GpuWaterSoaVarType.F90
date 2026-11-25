module NoahmpGpuWaterSoaVarType

  use Machine, only : kind_noahmp

  implicit none
  save
  private

! Structure-of-Arrays mirror of WaterVarType.
! The leading dimension is always the column index.

  type :: soa_flux_type

    real(kind=kind_noahmp), allocatable :: RainfallRefHeight(:)  ! liquid rainfall rate [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: SnowfallRefHeight(:)  ! snowfall rate [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: PrecipTotRefHeight(:)  ! total precipitation [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: PrecipConvTotRefHeight(:)  ! total convective precipitation [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: PrecipLargeSclRefHeight(:)  ! large-scale precipitation [mm/s] at reference height
    real(kind=kind_noahmp), allocatable :: EvapCanopyNet(:)  ! net evaporation of canopy intercepted total water [mm/s]
    real(kind=kind_noahmp), allocatable :: Transpiration(:)  ! transpiration rate [mm/s]
    real(kind=kind_noahmp), allocatable :: EvapCanopyLiq(:)  ! canopy liquid water evaporation rate [mm/s]
    real(kind=kind_noahmp), allocatable :: DewCanopyLiq(:)  ! canopy water dew rate [mm/s]
    real(kind=kind_noahmp), allocatable :: FrostCanopyIce(:)  ! canopy ice frost rate [mm/s]
    real(kind=kind_noahmp), allocatable :: SublimCanopyIce(:)  ! canopy ice sublimation rate [mm/s]
    real(kind=kind_noahmp), allocatable :: MeltCanopyIce(:)  ! canopy ice melting rate [mm/s]
    real(kind=kind_noahmp), allocatable :: FreezeCanopyLiq(:)  ! canopy water freezing rate [mm/s]
    real(kind=kind_noahmp), allocatable :: SnowfallGround(:)  ! snowfall on the ground (below canopy) [mm/s]
    real(kind=kind_noahmp), allocatable :: SnowDepthIncr(:)  ! snow depth increasing rate [m/s] due to snowfall
    real(kind=kind_noahmp), allocatable :: FrostSnowSfcIce(:)  ! snow surface ice frost rate[mm/s]
    real(kind=kind_noahmp), allocatable :: SublimSnowSfcIce(:)  ! snow surface ice sublimation rate[mm/s]
    real(kind=kind_noahmp), allocatable :: RainfallGround(:)  ! ground surface rain rate [mm/s]
    real(kind=kind_noahmp), allocatable :: SnowBotOutflow(:)  ! total water (snowmelt + rain through pack) out of snowpack bottom [mm/s]
    real(kind=kind_noahmp), allocatable :: GlacierExcessFlow(:)  ! glacier excess flow [mm/s]
    real(kind=kind_noahmp), allocatable :: IrrigationRateFlood(:)  ! flood irrigation water rate [m/timestep]
    real(kind=kind_noahmp), allocatable :: IrrigationRateMicro(:)  ! micro irrigation water rate [m/timestep]
    real(kind=kind_noahmp), allocatable :: IrrigationRateSprinkler(:)  ! sprinkler irrigation water rate [m/timestep]
    real(kind=kind_noahmp), allocatable :: IrriEvapLossSprinkler(:)  ! loss of irrigation water to evaporation,sprinkler [m/timestep]
    real(kind=kind_noahmp), allocatable :: SoilSfcInflow(:)  ! water input on soil surface [m/s]
    real(kind=kind_noahmp), allocatable :: RunoffSurface(:)  ! surface runoff [mm/s]
    real(kind=kind_noahmp), allocatable :: RunoffSubsurface(:)  ! subsurface runoff [mm/s]
    real(kind=kind_noahmp), allocatable :: InfilRateSfc(:)  ! infiltration rate at surface [m/s]
    real(kind=kind_noahmp), allocatable :: EvapSoilSfcLiq(:)  ! soil surface water evaporation [m/s]
    real(kind=kind_noahmp), allocatable :: DrainSoilBot(:)  ! soil bottom drainage [mm/s]
    real(kind=kind_noahmp), allocatable :: TileDrain(:)  ! tile drainage [mm/s]
    real(kind=kind_noahmp), allocatable :: RechargeGw(:)  ! groundwater recharge rate [mm/s]
    real(kind=kind_noahmp), allocatable :: DischargeGw(:)  ! groundwater discharge rate [mm/s]
    real(kind=kind_noahmp), allocatable :: VaporizeGrd(:)  ! ground vaporize rate total (evap+sublim) [mm/s]
    real(kind=kind_noahmp), allocatable :: CondenseVapGrd(:)  ! ground vapor condense rate total (dew+frost) [mm/s]
    real(kind=kind_noahmp), allocatable :: DewSoilSfcLiq(:)  ! soil surface water dew rate [mm/s]
    real(kind=kind_noahmp), allocatable :: EvapIrriSprinkler(:)  ! evaporation of irrigation water, sprinkler [mm/s]
    real(kind=kind_noahmp), allocatable :: InterceptCanopyRain(:)  ! interception rate for rain [mm/s]
    real(kind=kind_noahmp), allocatable :: DripCanopyRain(:)  ! drip rate for intercepted rain [mm/s]
    real(kind=kind_noahmp), allocatable :: ThroughfallRain(:)  ! throughfall for rain [mm/s]
    real(kind=kind_noahmp), allocatable :: InterceptCanopySnow(:)  ! interception (loading) rate for snowfall [mm/s]
    real(kind=kind_noahmp), allocatable :: DripCanopySnow(:)  ! drip (unloading) rate for intercepted snow [mm/s]
    real(kind=kind_noahmp), allocatable :: ThroughfallSnow(:)  ! throughfall of snowfall [mm/s]
    real(kind=kind_noahmp), allocatable :: EvapGroundNet(:)  ! net ground (soil/snow) evaporation [mm/s]
    real(kind=kind_noahmp), allocatable :: MeltGroundSnow(:)  ! ground snow melting rate [mm/s]
    real(kind=kind_noahmp), allocatable :: WaterToAtmosTotal(:)  ! total surface water vapor flux to atmosphere [mm/s]
    real(kind=kind_noahmp), allocatable :: EvapSoilSfcLiqAcc(:)  ! accumulated soil surface water evaporation per soil timestep [m/s * dt_soil/dt_main]
    real(kind=kind_noahmp), allocatable :: SoilSfcInflowAcc(:)  ! accumulated water input on soil surface per soil timestep [m/s * dt_soil/dt_main]
    real(kind=kind_noahmp), allocatable :: SfcWaterTotChgAcc(:)  ! accumulated snow,soil,canopy water change per soil timestep [mm]
    real(kind=kind_noahmp), allocatable :: PrecipTotAcc(:)  ! accumulated precipitation per soil timestep [mm]
    real(kind=kind_noahmp), allocatable :: EvapCanopyNetAcc(:)  ! accumulated net evaporation of canopy intercepted water per soil timestep [mm]
    real(kind=kind_noahmp), allocatable :: TranspirationAcc(:)  ! accumulated transpiration per soil timestep [mm]
    real(kind=kind_noahmp), allocatable :: EvapGroundNetAcc(:)  ! accumulated net ground (soil/snow) evaporation per soil timestep [mm]
    real(kind=kind_noahmp), allocatable :: GlacierExcessFlowAcc(:)  ! accumulated glacier excessive flow [mm] per soil timestep
    real(kind=kind_noahmp), allocatable :: EvapSoilSfcLiqMean(:)  ! mean soil surface water evaporation during soil timestep [m/s]
    real(kind=kind_noahmp), allocatable :: SoilSfcInflowMean(:)  ! mean water input on soil surface during soil timestep [m/s]
    real(kind=kind_noahmp), allocatable :: TranspWatLossSoil(:,:)  ! transpiration water loss from soil layers [m/s]
    real(kind=kind_noahmp), allocatable :: TranspWatLossSoilAcc(:,:)  ! accumulated transpiration water loss from soil per soil timestep [m/s * dt_soil/dt_main]
    real(kind=kind_noahmp), allocatable :: TranspWatLossSoilMean(:,:)  ! mean transpiration water loss from soil during soil timestep [m/s]
    real(kind=kind_noahmp), allocatable :: CompactionSnowAging(:,:)  ! rate of snow compaction due to destructive metamorphism/aging [1/s]
    real(kind=kind_noahmp), allocatable :: CompactionSnowBurden(:,:)  ! rate of snow compaction due to overburden [1/s]
    real(kind=kind_noahmp), allocatable :: CompactionSnowMelt(:,:)  ! rate of snow compaction due to melt [1/s]
    real(kind=kind_noahmp), allocatable :: CompactionSnowTot(:,:)  ! rate of total snow compaction [fraction/timestep]
    real(kind=kind_noahmp), allocatable :: OutflowSnowLayer(:,:)  ! water flow out of each snow layer [mm/s]
    real(kind=kind_noahmp), allocatable :: SnowFreezeRate(:,:)  ! rate of snow freezing [mm/s]

  end type soa_flux_type

  type :: soa_state_type

    integer, allocatable :: IrrigationCntSprinkler(:)  ! irrigation event number, Sprinkler
    integer, allocatable :: IrrigationCntMicro(:)  ! irrigation event number, Micro
    integer, allocatable :: IrrigationCntFlood(:)  ! irrigation event number, Flood
    real(kind=kind_noahmp), allocatable :: CanopyTotalWater(:)  ! total (liquid+ice) canopy intercepted water [mm]
    real(kind=kind_noahmp), allocatable :: CanopyWetFrac(:)  ! wetted or snowed fraction of the canopy
    real(kind=kind_noahmp), allocatable :: SnowfallDensity(:)  ! bulk density of snowfall (kg/m3)
    real(kind=kind_noahmp), allocatable :: CanopyLiqWater(:)  ! intercepted canopy liquid water [mm]
    real(kind=kind_noahmp), allocatable :: CanopyIce(:)  ! intercepted canopy ice [mm]
    real(kind=kind_noahmp), allocatable :: CanopyIceMax(:)  ! canopy capacity for snow interception [mm]
    real(kind=kind_noahmp), allocatable :: CanopyLiqWaterMax(:)  ! canopy capacity for rain interception [mm]
    real(kind=kind_noahmp), allocatable :: SnowDepth(:)  ! snow depth [m]
    real(kind=kind_noahmp), allocatable :: SnowWaterEquiv(:)  ! snow water equivalent (ice+liquid) [mm]
    real(kind=kind_noahmp), allocatable :: SnowWaterEquivPrev(:)  ! snow water equivalent at previous time step (mm)
    real(kind=kind_noahmp), allocatable :: PondSfcThinSnwMelt(:)  ! surface ponding [mm] from snowmelt when snow has no layer
    real(kind=kind_noahmp), allocatable :: PondSfcThinSnwComb(:)  ! surface ponding [mm] from liquid in thin snow layer combination
    real(kind=kind_noahmp), allocatable :: PondSfcThinSnwTrans(:)  ! surface ponding [mm] from thin snow liquid during transition from multilayer to no layer
    real(kind=kind_noahmp), allocatable :: IrrigationFracFlood(:)  ! fraction of grid under flood irrigation (0 to 1)
    real(kind=kind_noahmp), allocatable :: IrrigationAmtFlood(:)  ! flood irrigation water amount [m]
    real(kind=kind_noahmp), allocatable :: IrrigationFracMicro(:)  ! fraction of grid under micro irrigation (0 to 1)
    real(kind=kind_noahmp), allocatable :: IrrigationAmtMicro(:)  ! micro irrigation water amount [m]
    real(kind=kind_noahmp), allocatable :: IrrigationFracSprinkler(:)  ! fraction of grid under sprinkler irrigation (0 to 1)
    real(kind=kind_noahmp), allocatable :: IrrigationAmtSprinkler(:)  ! sprinkler irrigation water amount [m]
    real(kind=kind_noahmp), allocatable :: WaterTableDepth(:)  ! water table depth [m]
    real(kind=kind_noahmp), allocatable :: SoilIceMax(:)  ! maximum soil ice content [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilLiqWaterMin(:)  ! minimum soil liquid water content [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilSaturateFrac(:)  ! fractional saturated area for soil moisture
    real(kind=kind_noahmp), allocatable :: SoilImpervFracMax(:)  ! maximum soil imperviousness fraction
    real(kind=kind_noahmp), allocatable :: SoilMoistureToWT(:)  ! soil moisture between bottom of the soil and the water table
    real(kind=kind_noahmp), allocatable :: RechargeGwDeepWT(:)  ! groundwater recharge to or from the water table when deep [m]
    real(kind=kind_noahmp), allocatable :: RechargeGwShallowWT(:)  ! groundwater recharge to or from shallow water table [m]
    real(kind=kind_noahmp), allocatable :: SoilSaturationExcess(:)  ! saturation excess of the total soil [m]
    real(kind=kind_noahmp), allocatable :: WaterTableHydro(:)  ! water table depth estimated in WRF-Hydro fine grids [m]
    real(kind=kind_noahmp), allocatable :: TileDrainFrac(:)  ! tile drainage fraction
    real(kind=kind_noahmp), allocatable :: WaterStorageAquifer(:)  ! water storage in aquifer [mm]
    real(kind=kind_noahmp), allocatable :: WaterStorageSoilAqf(:)  ! water storage in aquifer + saturated soil [mm]
    real(kind=kind_noahmp), allocatable :: WaterStorageLake(:)  ! water storage in lake (can be negative) [mm] 
    real(kind=kind_noahmp), allocatable :: WaterStorageWetland(:)  ! water storage in wetland [mm]
    real(kind=kind_noahmp), allocatable :: WaterHeadSfc(:)  ! surface water head [mm]
    real(kind=kind_noahmp), allocatable :: IrrigationFracGrid(:)  ! total irrigation fraction from input for a grid
    real(kind=kind_noahmp), allocatable :: PrecipAreaFrac(:)  ! fraction of the gridcell that receives precipitation
    real(kind=kind_noahmp), allocatable :: SnowCoverFrac(:)  ! snow cover fraction
    real(kind=kind_noahmp), allocatable :: SoilTranspFacAcc(:)  ! accumulated soil water transpiration factor (0 to 1)
    real(kind=kind_noahmp), allocatable :: FrozenPrecipFrac(:)  ! fraction of frozen precip in total precipitation
    real(kind=kind_noahmp), allocatable :: SoilWaterRootZone(:)  ! root zone soil water
    real(kind=kind_noahmp), allocatable :: SoilWaterStress(:)  ! soil water stress
    real(kind=kind_noahmp), allocatable :: WaterStorageTotBeg(:)  ! total water storage [mm] at the begining before NoahMP process
    real(kind=kind_noahmp), allocatable :: WaterBalanceError(:)  ! water balance error [mm]
    real(kind=kind_noahmp), allocatable :: WaterStorageTotEnd(:)  ! total water storage [mm] at the end of NoahMP process
    real(kind=kind_noahmp), allocatable :: SnowRadiusFresh(:)  ! fresh snow radius [microns]
    integer, allocatable :: IndexPhaseChange(:,:)  ! phase change index (0-none;1-melt;2-refreeze)
    real(kind=kind_noahmp), allocatable :: SnowIce(:,:)  ! snow layer ice [mm]
    real(kind=kind_noahmp), allocatable :: SnowLiqWater(:,:)  ! snow layer liquid water [mm]
    real(kind=kind_noahmp), allocatable :: SnowIceFracPrev(:,:)  ! ice fraction in snow layers at previous timestep
    real(kind=kind_noahmp), allocatable :: SnowIceFrac(:,:)  ! ice fraction in snow layers at current timestep
    real(kind=kind_noahmp), allocatable :: SoilIceFrac(:,:)  ! ice fraction in soil layers at current timestep
    real(kind=kind_noahmp), allocatable :: SnowEffPorosity(:,:)  ! snow effective porosity [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilLiqWater(:,:)  ! soil liquid moisture [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilIce(:,:)  ! soil ice moisture [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilMoisture(:,:)  ! total soil moisture [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilImpervFrac(:,:)  ! fraction of imperviousness due to frozen soil
    real(kind=kind_noahmp), allocatable :: SoilWatConductivity(:,:)  ! soil hydraulic/water conductivity [m/s]
    real(kind=kind_noahmp), allocatable :: SoilWatDiffusivity(:,:)  ! soil water diffusivity [m2/s]
    real(kind=kind_noahmp), allocatable :: SoilEffPorosity(:,:)  ! soil effective porosity [m3/m3] 
    real(kind=kind_noahmp), allocatable :: SoilMoistureEqui(:,:)  ! equilibrium soil water  content [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilTranspFac(:,:)  ! soil water transpiration factor (0 to 1)
    real(kind=kind_noahmp), allocatable :: SnowIceVol(:,:)  ! partial volume of snow ice [m3/m3]
    real(kind=kind_noahmp), allocatable :: SnowLiqWaterVol(:,:)  ! partial volume of snow liquid water [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilSupercoolWater(:,:)  ! supercooled water in soil [kg/m2]
    real(kind=kind_noahmp), allocatable :: SoilMatPotential(:,:)  ! soil matric potential [m]
    real(kind=kind_noahmp), allocatable :: SnowRadius(:,:)  ! snow effective grain radius [microns, m-6]
    real(kind=kind_noahmp), allocatable :: MassBChydropho(:,:)  ! mass of hydrophobic Black Carbon in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassBChydrophi(:,:)  ! mass of hydrophillic Black Carbon in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassOChydropho(:,:)  ! mass of hydrophobic Organic Carbon in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassOChydrophi(:,:)  ! mass of hydrophillic Organic Carbon in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassDust1(:,:)  ! mass of dust species 1 in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassDust2(:,:)  ! mass of dust species 2 in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassDust3(:,:)  ! mass of dust species 3 in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassDust4(:,:)  ! mass of dust species 4 in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassDust5(:,:)  ! mass of dust species 5 in snow [kg m-2]
    real(kind=kind_noahmp), allocatable :: MassConcBChydropho(:,:)  ! mass concentration of hydrophobic Black Carbon in snow [kg/kg]
    real(kind=kind_noahmp), allocatable :: MassConcBChydrophi(:,:)  ! mass concentration of hydrophillic Black Carbon in snow [kg/kg]
    real(kind=kind_noahmp), allocatable :: MassConcOChydropho(:,:)  ! mass concentration of hydrophobic Organic Carbon in snow [kg/kg]
    real(kind=kind_noahmp), allocatable :: MassConcOChydrophi(:,:)  ! mass concentration of hydrophillic Organic Carbon in snow [kg/kg]
    real(kind=kind_noahmp), allocatable :: MassConcDust1(:,:)  ! mass concentration of dust species 1 in snow [kg/kg]
    real(kind=kind_noahmp), allocatable :: MassConcDust2(:,:)  ! mass concentration of dust species 2 in snow [kg/kg]
    real(kind=kind_noahmp), allocatable :: MassConcDust3(:,:)  ! mass concentration of dust species 3 in snow [kg/kg]
    real(kind=kind_noahmp), allocatable :: MassConcDust4(:,:)  ! mass concentration of dust species 4 in snow [kg/kg]
    real(kind=kind_noahmp), allocatable :: MassConcDust5(:,:)  ! mass concentration of dust species 5 in snow [kg/kg]

  end type soa_state_type

  type :: soa_param_type

    integer, allocatable :: DrainSoilLayerInd(:)  ! starting soil layer for drainage
    integer, allocatable :: TileDrainTubeDepth(:)  ! depth [m] of drain tube from the soil surface for simple scheme
    integer, allocatable :: NumSoilLayerRoot(:)  ! number of soil layers with root present
    integer, allocatable :: IrriStopDayBfHarvest(:)  ! number of days before harvest date to stop irrigation
    real(kind=kind_noahmp), allocatable :: CanopyLiqHoldCap(:)  ! maximum canopy intercepted liquid water per unit veg area index [mm]
    real(kind=kind_noahmp), allocatable :: SnowCompactBurdenFac(:)  ! overburden snow compaction parameter [m3/kg]
    real(kind=kind_noahmp), allocatable :: SnowCompactAgingFac1(:)  ! snow desctructive metamorphism compaction parameter1 [1/s]
    real(kind=kind_noahmp), allocatable :: SnowCompactAgingFac2(:)  ! snow desctructive metamorphism compaction parameter2 [1/k]
    real(kind=kind_noahmp), allocatable :: SnowCompactAgingFac3(:)  ! snow desctructive metamorphism compaction parameter3 
    real(kind=kind_noahmp), allocatable :: SnowCompactAgingMax(:)  ! upper Limit on destructive metamorphism compaction [kg/m3]
    real(kind=kind_noahmp), allocatable :: SnowViscosityCoeff(:)  ! snow viscosity coefficient [kg-s/m2], Anderson1979: 0.52e6~1.38e6
    real(kind=kind_noahmp), allocatable :: SnowCompactmAR24(:)  ! snow compaction m parameter for linear sfc temp fitting from AR24
    real(kind=kind_noahmp), allocatable :: SnowCompactbAR24(:)  ! snow compaction b parameter for linear sfc temp fitting from AR24
    real(kind=kind_noahmp), allocatable :: SnowCompactP1AR24(:)  ! lower constraint for SnowCompactBurdenFac for high pressure bin from AR24
    real(kind=kind_noahmp), allocatable :: SnowCompactP2AR24(:)  ! lower constraint for SnowCompactBurdenFac for mid pressure bin from AR24
    real(kind=kind_noahmp), allocatable :: SnowCompactP3AR24(:)  ! lower constraint for SnowCompactBurdenFac for low pressure bin from AR24
    real(kind=kind_noahmp), allocatable :: BurdenFacUpAR24(:)  ! upper constraint on SnowCompactBurdenFac from AR24
    real(kind=kind_noahmp), allocatable :: SnowCoverM1AR25(:)  ! SCFm1 ground SCF parameter from AR2025
    real(kind=kind_noahmp), allocatable :: SnowCoverM2AR25(:)  ! SCFm2 ground SCF parameter from AR2025
    real(kind=kind_noahmp), allocatable :: SnowCoverFac1AR25(:)  ! SCfac1 ground SCF parameter from AR2025
    real(kind=kind_noahmp), allocatable :: SnowCoverFac2AR25(:)  ! SCfac2 ground SCF parameter from AR2025
    real(kind=kind_noahmp), allocatable :: SnowLiqFracMax(:)  ! maximum liquid water fraction in snow
    real(kind=kind_noahmp), allocatable :: SnowLiqHoldCap(:)  ! liquid water holding capacity for snowpack [m3/m3]
    real(kind=kind_noahmp), allocatable :: SnowLiqReleaseFac(:)  ! snowpack water release timescale factor [1/s]
    real(kind=kind_noahmp), allocatable :: IrriFloodRateFac(:)  ! flood irrigation application rate factor
    real(kind=kind_noahmp), allocatable :: IrriMicroRate(:)  ! micro irrigation rate [mm/hr]
    real(kind=kind_noahmp), allocatable :: SoilInfilMaxCoeff(:)  ! parameter to calculate maximum soil infiltration rate
    real(kind=kind_noahmp), allocatable :: SoilImpervFracCoeff(:)  ! parameter to calculate frozen soil impermeable fraction
    real(kind=kind_noahmp), allocatable :: InfilFacVic(:)  ! VIC model infiltration parameter
    real(kind=kind_noahmp), allocatable :: TensionWatDistrInfl(:)  ! Tension water distribution inflection parameter
    real(kind=kind_noahmp), allocatable :: TensionWatDistrShp(:)  ! Tension water distribution shape parameter
    real(kind=kind_noahmp), allocatable :: FreeWatDistrShp(:)  ! Free water distribution shape parameter
    real(kind=kind_noahmp), allocatable :: InfilHeteroDynVic(:)  ! DVIC heterogeniety parameter for infiltration
    real(kind=kind_noahmp), allocatable :: InfilCapillaryDynVic(:)  ! DVIC Mean Capillary Drive (m) for infiltration models
    real(kind=kind_noahmp), allocatable :: InfilFacDynVic(:)  ! DVIC model infiltration parameter
    real(kind=kind_noahmp), allocatable :: SoilDrainSlope(:)  ! slope index for soil drainage
    real(kind=kind_noahmp), allocatable :: TileDrainCoeffSp(:)  ! drainage coefficient [mm d^-1] for simple scheme
    real(kind=kind_noahmp), allocatable :: DrainFacSoilWat(:)  ! drainage factor for soil moisture
    real(kind=kind_noahmp), allocatable :: TileDrainCoeff(:)  ! drainage coefficent [m d^-1] for Hooghoudt scheme
    real(kind=kind_noahmp), allocatable :: DrainDepthToImperv(:)  ! actual depth of tile drainage to impermeable layer form surface
    real(kind=kind_noahmp), allocatable :: LateralWatCondFac(:)  ! multiplication factor to determine lateral hydraulic conductivity
    real(kind=kind_noahmp), allocatable :: TileDrainDepth(:)  ! Depth of drain [m] for Hooghoudt scheme
    real(kind=kind_noahmp), allocatable :: DrainTubeDist(:)  ! distance between two drain tubes or tiles [m]
    real(kind=kind_noahmp), allocatable :: DrainTubeRadius(:)  ! effective radius of drain tubes [m]
    real(kind=kind_noahmp), allocatable :: DrainWatDepToImperv(:)  ! depth to impervious layer from drain water level [m]
    real(kind=kind_noahmp), allocatable :: RunoffDecayFac(:)  ! runoff decay factor [m^-1]
    real(kind=kind_noahmp), allocatable :: BaseflowCoeff(:)  ! baseflow coefficient [mm/s]
    real(kind=kind_noahmp), allocatable :: GridTopoIndex(:)  ! gridcell mean topgraphic index (global mean)
    real(kind=kind_noahmp), allocatable :: SoilSfcSatFracMax(:)  ! maximum surface soil saturated fraction (global mean)
    real(kind=kind_noahmp), allocatable :: SpecYieldGw(:)  ! specific yield [-] for Niu et al. 2007 groundwater scheme
    real(kind=kind_noahmp), allocatable :: MicroPoreContent(:)  ! microprore content (0.0-1.0), 0.0: close to free drainage
    real(kind=kind_noahmp), allocatable :: WaterStorageLakeMax(:)  ! maximum lake water storage [mm]
    real(kind=kind_noahmp), allocatable :: SnoWatEqvMaxGlacier(:)  ! Maximum SWE allowed at glaciers [mm]
    real(kind=kind_noahmp), allocatable :: SoilConductivityRef(:)  ! reference Soil Conductivity parameter (used in runoff formulation)
    real(kind=kind_noahmp), allocatable :: SoilInfilFacRef(:)  ! reference Soil Infiltration Parameter (used in runoff formulation)
    real(kind=kind_noahmp), allocatable :: GroundFrzCoeff(:)  ! frozen ground parameter to compute frozen soil impervious fraction
    real(kind=kind_noahmp), allocatable :: IrriTriggerLaiMin(:)  ! minimum lai to trigger irrigation
    real(kind=kind_noahmp), allocatable :: SoilWatDeficitAllow(:)  ! management allowable deficit (0-1)
    real(kind=kind_noahmp), allocatable :: IrriFloodLossFrac(:)  ! factor of flood irrigation loss
    real(kind=kind_noahmp), allocatable :: IrriSprinklerRate(:)  ! sprinkler irrigation rate [mm/h]
    real(kind=kind_noahmp), allocatable :: IrriFracThreshold(:)  ! irrigation Fraction threshold in a grid
    real(kind=kind_noahmp), allocatable :: IrriStopPrecipThr(:)  ! precipitation threshold [mm/hr] to stop irrigation trigger
    real(kind=kind_noahmp), allocatable :: SnowfallDensityMax(:)  ! maximum fresh snowfall density [kg/m3]
    real(kind=kind_noahmp), allocatable :: SnowMassFullCoverOld(:)  ! new snow mass to fully cover old snow [mm]
    real(kind=kind_noahmp), allocatable :: SoilMatPotentialWilt(:)  ! soil metric potential for wilting point [m]
    real(kind=kind_noahmp), allocatable :: SnowMeltFac(:)  ! snowmelt m parameter in snow cover fraction calculation
    real(kind=kind_noahmp), allocatable :: SnowCoverFac(:)  ! snow cover factor [m] (originally hard-coded 2.5*z0 in SCF formulation)
    real(kind=kind_noahmp), allocatable :: WetlandCapMax(:)  ! maximum wetland capacity [m]
    real(kind=kind_noahmp), allocatable :: SnowRadiusMin(:)  ! minimum allowed snow effective radius for SNICAR (also cold "fresh snow" value) [microns]
    real(kind=kind_noahmp), allocatable :: FreshSnowRadiusMax(:)  ! maximum warm fresh snow effective radius [microns]
    real(kind=kind_noahmp), allocatable :: SnowRadiusRefrz(:)  ! Effective radius of re-frozen snow [microns]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltScale(:)  ! Scaling factor modifying scavenging factors for aerosol in meltwater (-)
    real(kind=kind_noahmp), allocatable :: ScavEffMeltBCphi(:)  ! scavenging factor for hydrophillic BC inclusion in meltwater [frc]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltBCpho(:)  ! scavenging factor for hydrophobic BC inclusion in meltwater  [frc]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltOCphi(:)  ! scavenging factor for hydrophillic OC inclusion in meltwater [frc]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltOCpho(:)  ! scavenging factor for hydrophobic OC inclusion in meltwater  [frc]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltDust1(:)  ! scavenging factor for dust species 1 inclusion in meltwater  [frc]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltDust2(:)  ! scavenging factor for dust species 2 inclusion in meltwater  [frc]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltDust3(:)  ! scavenging factor for dust species 3 inclusion in meltwater  [frc]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltDust4(:)  ! scavenging factor for dust species 4 inclusion in meltwater  [frc]
    real(kind=kind_noahmp), allocatable :: ScavEffMeltDust5(:)  ! scavenging factor for dust species 5 inclusion in meltwater  [frc]
    real(kind=kind_noahmp), allocatable :: SnowRadiusMax(:)  ! maximum allowed snow effective radius [microns]
    real(kind=kind_noahmp), allocatable :: SnowWetAgeC1Brun89(:)  ! constant for liquid water grain growth [m3 s-1], from Brun89
    real(kind=kind_noahmp), allocatable :: SnowWetAgeC2Brun89(:)  ! constant for liquid water grain growth [m3 s-1], from Brun89: corrected for LWC
    real(kind=kind_noahmp), allocatable :: SnowAgeScaleFac(:)  ! arbitrary tuning/scaling factor applied to snow aging rate (-)
    real(kind=kind_noahmp), allocatable :: SoilMoistureSat(:,:)  ! saturated value of soil moisture [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilMoistureWilt(:,:)  ! wilting point soil moisture [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilMoistureFieldCap(:,:)  ! reference soil moisture (field capacity) [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilMoistureDry(:,:)  ! dry soil moisture threshold [m3/m3]
    real(kind=kind_noahmp), allocatable :: SoilWatDiffusivitySat(:,:)  ! saturated soil hydraulic diffusivity [m2/s]
    real(kind=kind_noahmp), allocatable :: SoilWatConductivitySat(:,:)  ! saturated soil hydraulic conductivity [m/s]
    real(kind=kind_noahmp), allocatable :: SoilExpCoeffB(:,:)  ! soil exponent B paramete
    real(kind=kind_noahmp), allocatable :: SoilMatPotentialSat(:,:)  ! saturated soil matric potential [m]
    real(kind=kind_noahmp), allocatable :: snowage_tau(:,:,:,:)  ! snowage tau from table [hours]
    real(kind=kind_noahmp), allocatable :: snowage_kappa(:,:,:,:)  ! snowage kappa from table [unitless]
    real(kind=kind_noahmp), allocatable :: snowage_drdt0(:,:,:,:)  ! snowage dr/dt_0 from table [m2/kg/hr]

  end type soa_param_type

  type, public :: water_soa_type

    type(soa_flux_type) :: flux
    type(soa_state_type) :: state
    type(soa_param_type) :: param

  end type water_soa_type

  type(water_soa_type), save, public :: water_soa
  !$acc declare create(water_soa)

end module NoahmpGpuWaterSoaVarType
