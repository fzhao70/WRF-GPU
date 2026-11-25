module NoahmpGpuEnergySoaVarType

  use Machine, only : kind_noahmp

  implicit none
  save
  private

! Structure-of-Arrays mirror of EnergyVarType.
! The leading dimension is always the column index.

  type :: soa_flux_type

    real(kind=kind_noahmp), allocatable :: HeatLatentCanopy(:)  ! canopy latent heat flux [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatLatentTransp(:)  ! latent heat flux from transpiration [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatLatentGrd(:)  ! total ground latent heat [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatLatentIrriEvap(:)  ! latent heating due to sprinkler irrigation evaporation [W/m2]
    real(kind=kind_noahmp), allocatable :: HeatPrecipAdvCanopy(:)  ! precipitation advected heat - canopy net [W/m2]
    real(kind=kind_noahmp), allocatable :: HeatPrecipAdvVegGrd(:)  ! precipitation advected heat - vegetated ground net [W/m2]
    real(kind=kind_noahmp), allocatable :: HeatPrecipAdvBareGrd(:)  ! precipitation advected heat - bare ground net [W/m2]
    real(kind=kind_noahmp), allocatable :: HeatPrecipAdvSfc(:)  ! precipitation advected heat - total [W/m2]
    real(kind=kind_noahmp), allocatable :: HeatSensibleCanopy(:)  ! canopy sensible heat flux [W/m2]     (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatLatentCanEvap(:)  ! canopy evaporation heat flux [W/m2]  (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatSensibleVegGrd(:)  ! vegetated ground sensible heat flux [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatSensibleSfc(:)  ! total sensible heat [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatLatentVegGrd(:)  ! vegetated ground latent heat flux [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatLatentCanTransp(:)  ! canopy transpiration latent heat flux [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatGroundVegGrd(:)  ! vegetated ground heat flux [W/m2] (+ to soil/snow)
    real(kind=kind_noahmp), allocatable :: HeatSensibleBareGrd(:)  ! bare ground sensible heat flux [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatLatentBareGrd(:)  ! bare ground latent heat flux [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: HeatGroundBareGrd(:)  ! bare ground heat flux [W/m2] (+ to soil/snow)
    real(kind=kind_noahmp), allocatable :: HeatGroundTot(:)  ! total ground heat flux [W/m2] (+ to soil/snow)
    real(kind=kind_noahmp), allocatable :: HeatGroundTotMean(:)  ! total ground heat flux [W/m2] averaged over soil timestep
    real(kind=kind_noahmp), allocatable :: HeatFromSoilBot(:)  ! energy influx from soil bottom [W/m2]
    real(kind=kind_noahmp), allocatable :: HeatCanStorageChg(:)  ! canopy heat storage change [W/m2]
    real(kind=kind_noahmp), allocatable :: HeatGroundTotAcc(:)  ! accumulated total ground heat flux per soil timestep [W/m2 * dt_soil/dt_main] (+ to soil/snow)
    real(kind=kind_noahmp), allocatable :: RadPhotoActAbsSunlit(:)  ! absorbed photosyn. active radiation for sunlit leaves [W/m2]
    real(kind=kind_noahmp), allocatable :: RadPhotoActAbsShade(:)  ! absorbed photosyn. active radiation  for shaded leaves [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwAbsVeg(:)  ! solar radiation absorbed by vegetation [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwAbsGrd(:)  ! solar radiation absorbed by ground [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwAbsSfc(:)  ! total absorbed solar radiation [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwReflSfc(:)  ! total reflected solar radiation [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwReflVeg(:)  ! reflected solar radiation by vegetation [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwReflGrd(:)  ! reflected solar radiation by ground [W/m2]
    real(kind=kind_noahmp), allocatable :: RadLwNetCanopy(:)  ! canopy net longwave radiation [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: RadLwNetSfc(:)  ! total net longwave radiation [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: RadPhotoActAbsCan(:)  ! total photosyn. active energy [W/m2] absorbed by canopy
    real(kind=kind_noahmp), allocatable :: RadLwEmitSfc(:)  ! emitted outgoing longwave radiation [W/m2]
    real(kind=kind_noahmp), allocatable :: RadLwNetVegGrd(:)  ! vegetated ground net longwave radiation [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: RadLwNetBareGrd(:)  ! bare ground net longwave rad [W/m2] (+ to atm)
    real(kind=kind_noahmp), allocatable :: RadSwAbsVegDir(:,:)  ! solar flux absorbed by veg per unit direct flux
    real(kind=kind_noahmp), allocatable :: RadSwAbsVegDif(:,:)  ! solar flux absorbed by veg per unit diffuse flux
    real(kind=kind_noahmp), allocatable :: RadSwDirTranGrdDir(:,:)  ! transmitted direct flux below veg per unit direct flux
    real(kind=kind_noahmp), allocatable :: RadSwDirTranGrdDif(:,:)  ! transmitted direct flux below veg per unit diffuse flux
    real(kind=kind_noahmp), allocatable :: RadSwDifTranGrdDir(:,:)  ! transmitted diffuse flux below veg per unit direct flux
    real(kind=kind_noahmp), allocatable :: RadSwDifTranGrdDif(:,:)  ! transmitted diffuse flux below veg per unit diffuse flux
    real(kind=kind_noahmp), allocatable :: RadSwReflVegDir(:,:)  ! solar flux reflected by veg layer per unit direct flux
    real(kind=kind_noahmp), allocatable :: RadSwReflVegDif(:,:)  ! solar flux reflected by veg layer per unit diffuse flux
    real(kind=kind_noahmp), allocatable :: RadSwReflGrdDir(:,:)  ! solar flux reflected by ground per unit direct flux
    real(kind=kind_noahmp), allocatable :: RadSwReflGrdDif(:,:)  ! solar flux reflected by ground per unit diffuse flux
    real(kind=kind_noahmp), allocatable :: RadSwDownDir(:,:)  ! incoming direct solar radiation [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwDownDif(:,:)  ! incoming diffuse solar radiation [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwPenetrateGrd(:,:)  ! light penetrating through soil/snow water [W/m2]
    real(kind=kind_noahmp), allocatable :: FracRadSwAbsSnowDir(:,:,:)  ! direct spectral solar flux absorbed by snow layer [frc]
    real(kind=kind_noahmp), allocatable :: FracRadSwAbsSnowDif(:,:,:)  ! diffuse spectral solar flux absorbed by snow layer [frc]
    real(kind=kind_noahmp), allocatable :: RadSwAbsSnowSoilLayer(:,:)  ! solar flux absorbed by snow/soil for each layer [W/m2]

  end type soa_flux_type

  type :: soa_state_type

    logical, allocatable :: FlagFrozenCanopy(:)  ! frozen canopy flag used to define latent heat pathway
    logical, allocatable :: FlagFrozenGround(:)  ! frozen ground flag used to define latent heat pathway
    real(kind=kind_noahmp), allocatable :: LeafAreaIndEff(:)  ! effective leaf area index, after burying by snow
    real(kind=kind_noahmp), allocatable :: StemAreaIndEff(:)  ! effective stem area index, after burying by snow
    real(kind=kind_noahmp), allocatable :: LeafAreaIndex(:)  ! leaf area index
    real(kind=kind_noahmp), allocatable :: StemAreaIndex(:)  ! stem area index
    real(kind=kind_noahmp), allocatable :: VegAreaIndEff(:)  ! one-sided leaf+stem area index [m2/m2], after burying by snow
    real(kind=kind_noahmp), allocatable :: VegFrac(:)  ! greeness vegetation fraction
    real(kind=kind_noahmp), allocatable :: TemperatureGrd(:)  ! ground temperature [K]
    real(kind=kind_noahmp), allocatable :: TemperatureCanopy(:)  ! vegetation/canopy temperature [K]
    real(kind=kind_noahmp), allocatable :: TemperatureSfc(:)  ! surface temperature [K]
    real(kind=kind_noahmp), allocatable :: TemperatureRootZone(:)  ! root-zone averaged temperature [K]
    real(kind=kind_noahmp), allocatable :: PressureVaporRefHeight(:)  ! vapor pressure air [Pa]
    real(kind=kind_noahmp), allocatable :: SnowAgeFac(:)  ! snow age factor
    real(kind=kind_noahmp), allocatable :: SnowAgeNondim(:)  ! non-dimensional snow age
    real(kind=kind_noahmp), allocatable :: AlbedoSnowPrev(:)  ! snow albedo at last time step
    real(kind=kind_noahmp), allocatable :: VegAreaProjDir(:)  ! projected leaf+stem area in solar direction
    real(kind=kind_noahmp), allocatable :: GapBtwCanopy(:)  ! between canopy gap fraction for beam
    real(kind=kind_noahmp), allocatable :: GapInCanopy(:)  ! within canopy gap fraction for beam
    real(kind=kind_noahmp), allocatable :: GapCanopyDif(:)  ! gap fraction for diffue light
    real(kind=kind_noahmp), allocatable :: GapCanopyDir(:)  ! total gap fraction for beam (<=1-shafac)
    real(kind=kind_noahmp), allocatable :: CanopySunlitFrac(:)  ! sunlit fraction of canopy
    real(kind=kind_noahmp), allocatable :: CanopyShadeFrac(:)  ! shaded fraction of canopy
    real(kind=kind_noahmp), allocatable :: LeafAreaIndSunlit(:)  ! sunlit leaf area
    real(kind=kind_noahmp), allocatable :: LeafAreaIndShade(:)  ! shaded leaf area
    real(kind=kind_noahmp), allocatable :: VapPresSatCanopy(:)  ! canopy saturation vapor pressure at veg temperature [Pa]
    real(kind=kind_noahmp), allocatable :: VapPresSatGrdVeg(:)  ! below-canopy saturation vapor pressure at ground temperature [Pa]
    real(kind=kind_noahmp), allocatable :: VapPresSatGrdBare(:)  ! bare ground saturation vapor pressure at ground temperature [Pa]
    real(kind=kind_noahmp), allocatable :: VapPresSatCanTempD(:)  ! canopy saturation vapor pressure derivative with temperature at veg temp. [Pa/K]
    real(kind=kind_noahmp), allocatable :: VapPresSatGrdVegTempD(:)  ! below-canopy saturation vapor pressure derivative with temperature at ground temp. [Pa/K]
    real(kind=kind_noahmp), allocatable :: VapPresSatGrdBareTempD(:)  ! bare ground saturation vapor pressure derivative with temperature at ground temp. [Pa/K]
    real(kind=kind_noahmp), allocatable :: PressureVaporCanAir(:)  ! canopy air vapor pressure [Pa]
    real(kind=kind_noahmp), allocatable :: PressureAtmosCO2(:)  ! atmospheric co2 partial pressure [Pa]
    real(kind=kind_noahmp), allocatable :: PressureAtmosO2(:)  ! atmospheric o2 partial pressure [Pa]
    real(kind=kind_noahmp), allocatable :: ResistanceStomataSunlit(:)  ! sunlit leaf stomatal resistance [s/m]
    real(kind=kind_noahmp), allocatable :: ResistanceStomataShade(:)  ! shaded leaf stomatal resistance [s/m]
    real(kind=kind_noahmp), allocatable :: DensityAirRefHeight(:)  ! density air [kg/m3] at reference height
    real(kind=kind_noahmp), allocatable :: TemperatureCanopyAir(:)  ! canopy air temperature [K]
    real(kind=kind_noahmp), allocatable :: ZeroPlaneDispSfc(:)  ! surface zero plane displacement [m]
    real(kind=kind_noahmp), allocatable :: ZeroPlaneDispGrd(:)  ! ground zero plane displacement [m]
    real(kind=kind_noahmp), allocatable :: RoughLenMomGrd(:)  ! roughness length, momentum, ground [m]
    real(kind=kind_noahmp), allocatable :: RoughLenMomSfc(:)  ! roughness length, momentum, surface [m]
    real(kind=kind_noahmp), allocatable :: RoughLenShCanopy(:)  ! roughness length, sensible heat, canopy [m]
    real(kind=kind_noahmp), allocatable :: RoughLenShVegGrd(:)  ! roughness length, sensible heat, ground, below canopy [m]
    real(kind=kind_noahmp), allocatable :: RoughLenShBareGrd(:)  ! roughness length, sensible heat, bare ground [m]
    real(kind=kind_noahmp), allocatable :: CanopyHeight(:)  ! canopy height [m]
    real(kind=kind_noahmp), allocatable :: WindSpdCanopyTop(:)  ! wind speed at top of canopy [m/s]
    real(kind=kind_noahmp), allocatable :: FrictionVelVeg(:)  ! friction velocity [m/s], vegetated
    real(kind=kind_noahmp), allocatable :: FrictionVelBare(:)  ! friction velocity [m/s], bare ground
    real(kind=kind_noahmp), allocatable :: WindExtCoeffCanopy(:)  ! canopy wind extinction coefficient
    real(kind=kind_noahmp), allocatable :: MoStabParaUndCan(:)  ! M-O stability parameter ground, below canopy
    real(kind=kind_noahmp), allocatable :: MoStabParaAbvCan(:)  ! M-O stability parameter (z/L), above ZeroPlaneDisp, vegetated
    real(kind=kind_noahmp), allocatable :: MoStabParaBare(:)  ! M-O stability parameter (z/L), above ZeroPlaneDisp, bare ground
    real(kind=kind_noahmp), allocatable :: MoStabParaVeg2m(:)  ! M-O stability parameter (2/L), 2m, vegetated
    real(kind=kind_noahmp), allocatable :: MoStabParaBare2m(:)  ! M-O stability parameter (2/L), 2m, bare ground
    real(kind=kind_noahmp), allocatable :: MoLengthUndCan(:)  ! M-O length [m], ground, below canopy
    real(kind=kind_noahmp), allocatable :: MoLengthAbvCan(:)  ! M-O length [m], above ZeroPlaneDisp, vegetated
    real(kind=kind_noahmp), allocatable :: MoLengthBare(:)  ! M-O length [m], above ZeroPlaneDisp, bare ground
    real(kind=kind_noahmp), allocatable :: MoStabCorrShUndCan(:)  ! M-O stability correction ground, below canopy
    real(kind=kind_noahmp), allocatable :: MoStabCorrMomAbvCan(:)  ! M-O momentum stability correction, above ZeroPlaneDisp, vegetated
    real(kind=kind_noahmp), allocatable :: MoStabCorrShAbvCan(:)  ! M-O sensible heat stability correction, above ZeroPlaneDisp, vegetated
    real(kind=kind_noahmp), allocatable :: MoStabCorrMomVeg2m(:)  ! M-O momentum stability correction, 2m, vegetated
    real(kind=kind_noahmp), allocatable :: MoStabCorrShVeg2m(:)  ! M-O sensible heat stability correction, 2m, vegetated
    real(kind=kind_noahmp), allocatable :: MoStabCorrShBare(:)  ! M-O sensible heat stability correction, above ZeroPlaneDisp, bare ground
    real(kind=kind_noahmp), allocatable :: MoStabCorrMomBare(:)  ! M-O momentum stability correction, above ZeroPlaneDisp, bare ground
    real(kind=kind_noahmp), allocatable :: MoStabCorrMomBare2m(:)  ! M-O momentum stability correction, 2m, bare ground
    real(kind=kind_noahmp), allocatable :: MoStabCorrShBare2m(:)  ! M-O sensible heat stability correction, 2m, bare ground
    real(kind=kind_noahmp), allocatable :: ExchCoeffMomSfc(:)  ! exchange coefficient [m/s] for momentum, surface, grid mean
    real(kind=kind_noahmp), allocatable :: ExchCoeffMomAbvCan(:)  ! exchange coefficient [m/s] for momentum, above ZeroPlaneDisp, vegetated
    real(kind=kind_noahmp), allocatable :: ExchCoeffMomBare(:)  ! exchange coefficient [m/s] for momentum, above ZeroPlaneDisp, bare ground
    real(kind=kind_noahmp), allocatable :: ExchCoeffShSfc(:)  ! exchange coefficient [m/s] for sensible heat, surface, grid mean
    real(kind=kind_noahmp), allocatable :: ExchCoeffShAbvCan(:)  ! exchange coefficient [m/s] for sensible heat, above ZeroPlaneDisp, vegetated
    real(kind=kind_noahmp), allocatable :: ExchCoeffShBare(:)  ! exchange coefficient [m/s] for sensible heat, above ZeroPlaneDisp, bare ground
    real(kind=kind_noahmp), allocatable :: ExchCoeffSh2mVegMo(:)  ! exchange coefficient [m/s] for sensible heat, 2m, vegetated (M-O)
    real(kind=kind_noahmp), allocatable :: ExchCoeffSh2mBareMo(:)  ! exchange coefficient [m/s] for sensible heat, 2m, bare ground (M-O)
    real(kind=kind_noahmp), allocatable :: ExchCoeffSh2mVeg(:)  ! exchange coefficient [m/s] for sensible heat, 2m, vegetated (diagnostic)
    real(kind=kind_noahmp), allocatable :: ExchCoeffLhAbvCan(:)  ! exchange coefficient [m/s] for latent heat, canopy air to ref height
    real(kind=kind_noahmp), allocatable :: ExchCoeffLhTransp(:)  ! exchange coefficient [m/s] for transpiration, leaf to canopy air
    real(kind=kind_noahmp), allocatable :: ExchCoeffLhEvap(:)  ! exchange coefficient [m/s] for leaf evaporation, leaf to canopy air
    real(kind=kind_noahmp), allocatable :: ExchCoeffLhUndCan(:)  ! exchange coefficient [m/s] for latent heat, ground to canopy air
    real(kind=kind_noahmp), allocatable :: ResistanceMomUndCan(:)  ! aerodynamic resistance [s/m] for momentum, ground, below canopy
    real(kind=kind_noahmp), allocatable :: ResistanceShUndCan(:)  ! aerodynamic resistance [s/m] for sensible heat, ground, below canopy
    real(kind=kind_noahmp), allocatable :: ResistanceLhUndCan(:)  ! aerodynamic resistance [s/m] for water vapor, ground, below canopy
    real(kind=kind_noahmp), allocatable :: ResistanceMomAbvCan(:)  ! aerodynamic resistance [s/m] for momentum, above canopy
    real(kind=kind_noahmp), allocatable :: ResistanceShAbvCan(:)  ! aerodynamic resistance [s/m] for sensible heat, above canopy
    real(kind=kind_noahmp), allocatable :: ResistanceLhAbvCan(:)  ! aerodynamic resistance [s/m] for water vapor, above canopy
    real(kind=kind_noahmp), allocatable :: ResistanceMomBareGrd(:)  ! aerodynamic resistance [s/m] for momentum, bare ground
    real(kind=kind_noahmp), allocatable :: ResistanceShBareGrd(:)  ! aerodynamic resistance [s/m] for sensible heat, bare ground
    real(kind=kind_noahmp), allocatable :: ResistanceLhBareGrd(:)  ! aerodynamic resistance [s/m] for water vapor, bare ground
    real(kind=kind_noahmp), allocatable :: ResistanceLeafBoundary(:)  ! bulk leaf boundary layer resistance [s/m]
    real(kind=kind_noahmp), allocatable :: TemperaturePotRefHeight(:)  ! potential temp at reference height [K]
    real(kind=kind_noahmp), allocatable :: WindSpdRefHeight(:)  ! wind speed [m/s] at reference height
    real(kind=kind_noahmp), allocatable :: FrictionVelVertVeg(:)  ! friction velocity in vertical direction [m/s], vegetated (only for Chen97)
    real(kind=kind_noahmp), allocatable :: FrictionVelVertBare(:)  ! friction velocity in vertical direction [m/s], bare ground (only for Chen97)
    real(kind=kind_noahmp), allocatable :: EmissivityVeg(:)  ! vegetation emissivity
    real(kind=kind_noahmp), allocatable :: EmissivityGrd(:)  ! ground emissivity
    real(kind=kind_noahmp), allocatable :: ResistanceGrdEvap(:)  ! ground surface resistance [s/m] to evaporation/sublimation
    real(kind=kind_noahmp), allocatable :: PsychConstCanopy(:)  ! psychrometric constant [Pa/K], canopy
    real(kind=kind_noahmp), allocatable :: LatHeatVapCanopy(:)  ! latent heat of vaporization/subli [J/kg], canopy
    real(kind=kind_noahmp), allocatable :: PsychConstGrd(:)  ! psychrometric constant [Pa/K], ground
    real(kind=kind_noahmp), allocatable :: LatHeatVapGrd(:)  ! latent heat of vaporization/subli [J/kg], ground
    real(kind=kind_noahmp), allocatable :: RelHumidityGrd(:)  ! raltive humidity in surface soil/snow air space (-)
    real(kind=kind_noahmp), allocatable :: SpecHumiditySfc(:)  ! specific humidity at surface (bare or vegetated or urban)
    real(kind=kind_noahmp), allocatable :: SpecHumiditySfcMean(:)  ! specific humidity at surface grid mean
    real(kind=kind_noahmp), allocatable :: SpecHumidity2mVeg(:)  ! specific humidity at 2m vegetated
    real(kind=kind_noahmp), allocatable :: SpecHumidity2mBare(:)  ! specific humidity at 2m bare ground
    real(kind=kind_noahmp), allocatable :: SpecHumidity2m(:)  ! specific humidity at 2m grid mean
    real(kind=kind_noahmp), allocatable :: TemperatureGrdVeg(:)  ! vegetated ground (below-canopy) temperature [K]
    real(kind=kind_noahmp), allocatable :: TemperatureGrdBare(:)  ! bare ground temperature [K]
    real(kind=kind_noahmp), allocatable :: WindStressEwVeg(:)  ! wind stress [N/m2]: east-west above canopy
    real(kind=kind_noahmp), allocatable :: WindStressNsVeg(:)  ! wind stress [N/m2]: north-south above canopy
    real(kind=kind_noahmp), allocatable :: WindStressEwBare(:)  ! wind stress [N/m2]: east-west bare ground
    real(kind=kind_noahmp), allocatable :: WindStressNsBare(:)  ! wind stress [N/m2]: north-south bare ground
    real(kind=kind_noahmp), allocatable :: WindStressEwSfc(:)  ! wind stress [N/m2]: east-west grid mean
    real(kind=kind_noahmp), allocatable :: WindStressNsSfc(:)  ! wind stress [N/m2]: north-south grid mean
    real(kind=kind_noahmp), allocatable :: TemperatureAir2mVeg(:)  ! 2 m height air temperature [K], vegetated
    real(kind=kind_noahmp), allocatable :: TemperatureAir2mBare(:)  ! 2 m height air temperature [K], bare ground
    real(kind=kind_noahmp), allocatable :: TemperatureAir2m(:)  ! 2 m height air temperature [K], grid mean
    real(kind=kind_noahmp), allocatable :: ExchCoeffShLeaf(:)  ! leaf sensible heat exchange coefficient [m/s]
    real(kind=kind_noahmp), allocatable :: ExchCoeffShUndCan(:)  ! under canopy sensible heat exchange coefficient [m/s]
    real(kind=kind_noahmp), allocatable :: ExchCoeffSh2mBare(:)  ! bare ground 2-m sensible heat exchange coefficient [m/s] (diagnostic)
    real(kind=kind_noahmp), allocatable :: RefHeightAboveGrd(:)  ! reference height [m] above ground
    real(kind=kind_noahmp), allocatable :: CanopyFracSnowBury(:)  ! fraction of canopy buried by snow
    real(kind=kind_noahmp), allocatable :: DepthSoilTempBotToSno(:)  ! depth of soil temperature lower boundary condition from snow surface [m]
    real(kind=kind_noahmp), allocatable :: RoughLenMomSfcToAtm(:)  ! roughness length, momentum, surface, sent to coupled atmos model
    real(kind=kind_noahmp), allocatable :: TemperatureRadSfc(:)  ! radiative temperature [K]
    real(kind=kind_noahmp), allocatable :: EmissivitySfc(:)  ! surface emissivity
    real(kind=kind_noahmp), allocatable :: AlbedoSfc(:)  ! total surface albedo
    real(kind=kind_noahmp), allocatable :: EnergyBalanceError(:)  ! error in surface energy balance [W/m2]
    real(kind=kind_noahmp), allocatable :: RadSwBalanceError(:)  ! error in shortwave radiation balance [W/m2]
    real(kind=kind_noahmp), allocatable :: TemperatureSoilSnow(:,:)  ! snow and soil layer temperature [K]
    real(kind=kind_noahmp), allocatable :: HeatCapacVolSnow(:,:)  ! snow layer volumetric specific heat capacity [J/m3/K]
    real(kind=kind_noahmp), allocatable :: ThermConductSnow(:,:)  ! snow layer thermal conductivity [W/m/K]
    real(kind=kind_noahmp), allocatable :: HeatCapacVolSoil(:,:)  ! soil layer volumetric specific heat capacity [J/m3/K]
    real(kind=kind_noahmp), allocatable :: ThermConductSoil(:,:)  ! soil layer thermal conductivity [W/m/K]
    real(kind=kind_noahmp), allocatable :: HeatCapacGlaIce(:,:)  ! glacier ice layer volumetric specific heat [J/m3/K]
    real(kind=kind_noahmp), allocatable :: ThermConductGlaIce(:,:)  ! glacier ice thermal conductivity [W/m/K]
    real(kind=kind_noahmp), allocatable :: ThermConductSoilSnow(:,:)  ! thermal conductivity for all soil and snow layers [W/m/K]
    real(kind=kind_noahmp), allocatable :: HeatCapacSoilSnow(:,:)  ! heat capacity for all snow and soil layers [J/m3/K]
    real(kind=kind_noahmp), allocatable :: PhaseChgFacSoilSnow(:,:)  ! energy factor for soil and snow phase change
    real(kind=kind_noahmp), allocatable :: AlbedoSnowDir(:,:)  ! snow albedo for direct(1=vis, 2=nir)
    real(kind=kind_noahmp), allocatable :: AlbedoSnowDif(:,:)  ! snow albedo for diffuse(1=vis, 2=nir)
    real(kind=kind_noahmp), allocatable :: AlbedoSoilDir(:,:)  ! soil albedo (direct)
    real(kind=kind_noahmp), allocatable :: AlbedoSoilDif(:,:)  ! soil albedo (diffuse)
    real(kind=kind_noahmp), allocatable :: AlbedoGrdDir(:,:)  ! ground albedo (direct beam: vis, nir)
    real(kind=kind_noahmp), allocatable :: AlbedoGrdDif(:,:)  ! ground albedo (diffuse: vis, nir)
    real(kind=kind_noahmp), allocatable :: ReflectanceVeg(:,:)  ! leaf/stem reflectance weighted by LeafAreaIndex and StemAreaIndex
    real(kind=kind_noahmp), allocatable :: TransmittanceVeg(:,:)  ! leaf/stem transmittance weighted by LeafAreaIndex and StemAreaIndex
    real(kind=kind_noahmp), allocatable :: AlbedoSfcDir(:,:)  ! surface albedo (direct)
    real(kind=kind_noahmp), allocatable :: AlbedoSfcDif(:,:)  ! surface albedo (diffuse)

  end type soa_state_type

  type :: soa_param_type

    real(kind=kind_noahmp), allocatable :: TreeCrownRadius(:)  ! tree crown radius [m]
    real(kind=kind_noahmp), allocatable :: HeightCanopyTop(:)  ! height of canopy top [m]
    real(kind=kind_noahmp), allocatable :: HeightCanopyBot(:)  ! height of canopy bottom [m]
    real(kind=kind_noahmp), allocatable :: RoughLenMomVeg(:)  ! momentum roughness length [m] vegetated
    real(kind=kind_noahmp), allocatable :: TreeDensity(:)  ! tree density [no. of trunks per m2]
    real(kind=kind_noahmp), allocatable :: CanopyOrientIndex(:)  ! leaf/stem orientation index
    real(kind=kind_noahmp), allocatable :: UpscatterCoeffSnowDir(:)  ! Upscattering parameters for snow for direct radiation
    real(kind=kind_noahmp), allocatable :: UpscatterCoeffSnowDif(:)  ! Upscattering parameters for snow for diffuse radiation
    real(kind=kind_noahmp), allocatable :: SoilHeatCapacity(:)  ! volumetric soil heat capacity [j/m3/K]
    real(kind=kind_noahmp), allocatable :: SnowAgeFacBats(:)  ! snow aging parameter for BATS snow albedo
    real(kind=kind_noahmp), allocatable :: SnowGrowVapFacBats(:)  ! vapor diffusion snow growth factor for BATS snow albedo
    real(kind=kind_noahmp), allocatable :: SnowSootFacBats(:)  ! dirt and soot effect factor for BATS snow albedo
    real(kind=kind_noahmp), allocatable :: SnowGrowFrzFacBats(:)  ! extra snow growth factor near freezing for BATS snow albedo
    real(kind=kind_noahmp), allocatable :: SolarZenithAdjBats(:)  ! zenith angle snow albedo adjustment
    real(kind=kind_noahmp), allocatable :: FreshSnoAlbVisBats(:)  ! new snow visible albedo for BATS
    real(kind=kind_noahmp), allocatable :: FreshSnoAlbNirBats(:)  ! new snow NIR albedo for BATS
    real(kind=kind_noahmp), allocatable :: SnoAgeFacDifVisBats(:)  ! age factor for diffuse visible snow albedo for BATS
    real(kind=kind_noahmp), allocatable :: SnoAgeFacDifNirBats(:)  ! age factor for diffuse NIR snow albedo for BATS
    real(kind=kind_noahmp), allocatable :: SzaFacDirVisBats(:)  ! cosz factor for direct visible snow albedo for BATS
    real(kind=kind_noahmp), allocatable :: SzaFacDirNirBats(:)  ! cosz factor for direct NIR snow albedo for BATS
    real(kind=kind_noahmp), allocatable :: SnowAlbRefClass(:)  ! reference snow albedo in CLASS scheme
    real(kind=kind_noahmp), allocatable :: SnowAgeFacClass(:)  ! snow aging e-folding time [s] in CLASS albedo scheme
    real(kind=kind_noahmp), allocatable :: SnowAlbFreshClass(:)  ! fresh snow albedo in CLASS albedo scheme
    real(kind=kind_noahmp), allocatable :: ConductanceLeafMin(:)  ! minimum leaf conductance [umol/m2/s]
    real(kind=kind_noahmp), allocatable :: Co2MmConst25C(:)  ! co2 michaelis-menten constant at 25c [Pa]
    real(kind=kind_noahmp), allocatable :: O2MmConst25C(:)  ! o2 michaelis-menten constant at 25c [Pa]
    real(kind=kind_noahmp), allocatable :: Co2MmConstQ10(:)  ! change in co2 Michaelis-Menten constant for every 10-deg C temperature change
    real(kind=kind_noahmp), allocatable :: O2MmConstQ10(:)  ! change in o2 michaelis-menten constant for every 10-deg C temperature change
    real(kind=kind_noahmp), allocatable :: RadiationStressFac(:)  ! Parameter used in radiation stress function in Jarvis scheme
    real(kind=kind_noahmp), allocatable :: ResistanceStomataMin(:)  ! Minimum stomatal resistance [s/m] in Jarvis scheme
    real(kind=kind_noahmp), allocatable :: ResistanceStomataMax(:)  ! Maximal stomatal resistance [s/m] in Jarvis scheme
    real(kind=kind_noahmp), allocatable :: AirTempOptimTransp(:)  ! Optimum transpiration air temperature [K] in Jarvis scheme
    real(kind=kind_noahmp), allocatable :: VaporPresDeficitFac(:)  ! Parameter used in vapor pressure deficit function in Jarvis scheme
    real(kind=kind_noahmp), allocatable :: LeafDimLength(:)  ! characteristic leaf dimension [m]
    real(kind=kind_noahmp), allocatable :: ZilitinkevichCoeff(:)  ! Zilitinkevich coefficient for heat exchange coefficient calculation
    real(kind=kind_noahmp), allocatable :: EmissivitySnow(:)  ! snow emissivity
    real(kind=kind_noahmp), allocatable :: CanopyWindExtFac(:)  ! empirical canopy wind extinction parameter
    real(kind=kind_noahmp), allocatable :: RoughLenMomSnow(:)  ! snow surface roughness length [m]
    real(kind=kind_noahmp), allocatable :: RoughLenMomSoil(:)  ! Bare-soil roughness length [m]
    real(kind=kind_noahmp), allocatable :: RoughLenMomLake(:)  ! lake surface roughness length [m]
    real(kind=kind_noahmp), allocatable :: EmissivityIceSfc(:)  ! ice surface emissivity
    real(kind=kind_noahmp), allocatable :: ResistanceSoilExp(:)  ! exponent in the shape parameter for soil resistance option 1
    real(kind=kind_noahmp), allocatable :: ResistanceSnowSfc(:)  ! surface resistance for snow [s/m]
    real(kind=kind_noahmp), allocatable :: VegFracGreen(:)  ! green vegetation fraction
    real(kind=kind_noahmp), allocatable :: VegFracAnnMax(:)  ! annual maximum vegetation fraction
    real(kind=kind_noahmp), allocatable :: HeatCapacCanFac(:)  ! canopy biomass heat capacity parameter [m]
    real(kind=kind_noahmp), allocatable :: LeafAreaIndexMon(:,:)  ! monthly leaf area index, one-sided
    real(kind=kind_noahmp), allocatable :: StemAreaIndexMon(:,:)  ! monthly stem area index, one-sided
    real(kind=kind_noahmp), allocatable :: SoilQuartzFrac(:,:)  ! soil quartz content
    real(kind=kind_noahmp), allocatable :: AlbedoSoilSat(:,:)  ! saturated soil albedos: 1=vis, 2=nir
    real(kind=kind_noahmp), allocatable :: AlbedoSoilDry(:,:)  ! dry soil albedos: 1=vis, 2=nir
    real(kind=kind_noahmp), allocatable :: AlbedoLakeFrz(:,:)  ! albedo frozen lakes: 1=vis, 2=nir
    real(kind=kind_noahmp), allocatable :: ScatterCoeffSnow(:,:)  ! Scattering coefficient for snow
    real(kind=kind_noahmp), allocatable :: ReflectanceLeaf(:,:)  ! leaf reflectance: 1=vis, 2=nir
    real(kind=kind_noahmp), allocatable :: ReflectanceStem(:,:)  ! stem reflectance: 1=vis, 2=nir
    real(kind=kind_noahmp), allocatable :: TransmittanceLeaf(:,:)  ! leaf transmittance: 1=vis, 2=nir
    real(kind=kind_noahmp), allocatable :: TransmittanceStem(:,:)  ! stem transmittance: 1=vis, 2=nir
    real(kind=kind_noahmp), allocatable :: EmissivitySoilLake(:,:)  ! emissivity soil surface: 1=soil, 2=lake
    real(kind=kind_noahmp), allocatable :: AlbedoLandIce(:,:)  ! land/glacier ice albedo: 1=vis, 2=nir
    real(kind=kind_noahmp), allocatable :: RadSwWgtDir(:,:)  ! downward solar radiation spectral weights (direct)
    real(kind=kind_noahmp), allocatable :: RadSwWgtDif(:,:)  ! downward solar radiation spectral weights (diffuse)
    real(kind=kind_noahmp), allocatable :: SsAlbSnwRadDir(:,:,:)  ! Mie single scatter albedos for direct-beam ice
    real(kind=kind_noahmp), allocatable :: AsyPrmSnwRadDir(:,:,:)  ! asymmetry parameter of direct-beam ice  
    real(kind=kind_noahmp), allocatable :: ExtCffMassSnwRadDir(:,:,:)  ! mass extinction coefficient for direct-beam ice [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbSnwRadDif(:,:,:)  ! Mie single scatter albedos for diffuse ice
    real(kind=kind_noahmp), allocatable :: AsyPrmSnwRadDif(:,:,:)  ! asymmetry parameter of diffuse ice 
    real(kind=kind_noahmp), allocatable :: ExtCffMassSnwRadDif(:,:,:)  ! mass extinction coefficient for diffuse ice [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbBCphi(:,:)  ! Mie single scatter albedos for hydrophillic BC
    real(kind=kind_noahmp), allocatable :: AsyPrmBCphi(:,:)  ! asymmetry parameter for hydrophillic BC
    real(kind=kind_noahmp), allocatable :: ExtCffMassBCphi(:,:)  ! mass extinction coefficient for hydrophillic BC [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbBCpho(:,:)  ! Mie single scatter albedos for hydrophobic BC
    real(kind=kind_noahmp), allocatable :: AsyPrmBCpho(:,:)  ! asymmetry parameter for hydrophobic BC
    real(kind=kind_noahmp), allocatable :: ExtCffMassBCpho(:,:)  ! mass extinction coefficient for hydrophobic BC [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbOCphi(:,:)  ! Mie single scatter albedos for hydrophillic OC
    real(kind=kind_noahmp), allocatable :: AsyPrmOCphi(:,:)  ! asymmetry parameter for hydrophillic OC
    real(kind=kind_noahmp), allocatable :: ExtCffMassOCphi(:,:)  ! mass extinction coefficient for hydrophillic OC [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbOCpho(:,:)  ! Mie single scatter albedos for hydrophobic OC
    real(kind=kind_noahmp), allocatable :: AsyPrmOCpho(:,:)  ! asymmetry parameter for hydrophobic OC
    real(kind=kind_noahmp), allocatable :: ExtCffMassOCpho(:,:)  ! mass extinction coefficient for hydrophobic OC [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbDustB1(:,:)  ! Mie single scatter albedos for dust species 1
    real(kind=kind_noahmp), allocatable :: AsyPrmDustB1(:,:)  ! asymmetry parameter for dust species 1
    real(kind=kind_noahmp), allocatable :: ExtCffMassDustB1(:,:)  ! mass extinction coefficient for dust species 1 [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbDustB2(:,:)  ! Mie single scatter albedos for dust species 2
    real(kind=kind_noahmp), allocatable :: AsyPrmDustB2(:,:)  ! asymmetry parameter for dust species 2
    real(kind=kind_noahmp), allocatable :: ExtCffMassDustB2(:,:)  ! mass extinction coefficient for dust species 3 [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbDustB3(:,:)  ! Mie single scatter albedos for dust species 3
    real(kind=kind_noahmp), allocatable :: AsyPrmDustB3(:,:)  ! asymmetry parameter for dust species 3
    real(kind=kind_noahmp), allocatable :: ExtCffMassDustB3(:,:)  ! mass extinction coefficient for dust species 3 [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbDustB4(:,:)  ! Mie single scatter albedos for dust species 4
    real(kind=kind_noahmp), allocatable :: AsyPrmDustB4(:,:)  ! asymmetry parameter for dust species 4
    real(kind=kind_noahmp), allocatable :: ExtCffMassDustB4(:,:)  ! mass extinction coefficient for dust species 4 [m2/kg]
    real(kind=kind_noahmp), allocatable :: SsAlbDustB5(:,:)  ! Mie single scatter albedos for dust species 5
    real(kind=kind_noahmp), allocatable :: AsyPrmDustB5(:,:)  ! asymmetry parameter for dust species 5
    real(kind=kind_noahmp), allocatable :: ExtCffMassDustB5(:,:)  ! mass extinction coefficient for dust species 5 [m2/kg]

  end type soa_param_type

  type, public :: energy_soa_type

    type(soa_flux_type) :: flux
    type(soa_state_type) :: state
    type(soa_param_type) :: param

  end type energy_soa_type

  type(energy_soa_type), save, public :: energy_soa
  !$acc declare create(energy_soa)

end module NoahmpGpuEnergySoaVarType

