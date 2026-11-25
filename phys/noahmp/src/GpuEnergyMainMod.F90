module NoahmpGpuEnergyMainMod

! S4 GENERATED DEFAULT-DISPATCH CLONE: unsupported callees are physically absent.
! Source file: EnergyMainMod.F90; regenerate with generate_s4_specialized.py.

!!! Main energy module including all energy relevant processes
!!! soil/snow thermal property -> radiation -> ground/vegtation heat flux -> snow/soil temperature solver -> soil/snow phase change
!
! --------------------------------------------------------------------------------------------------
! NoahMP uses different approaches to deal with subgrid features of radiation transfer and turbulent
! transfer. It uses 'tile' approach to compute turbulent fluxes, while it uses two-stream approx.
! to compute radiation transfer. Tile approach, assemblying vegetation canopies together,
! may expose too much ground surfaces (either covered by snow or grass) to solar radiation. The
! modified two-stream assumes vegetation covers fully the gridcell but with gaps between tree crowns.
! --------------------------------------------------------------------------------------------------
! turbulence transfer : 'tile' approach to compute energy fluxes in vegetated fraction and
!                         bare fraction separately and then sum them up weighted by fraction
!                     --------------------------------------
!                    / O  O  O  O  O  O  O  O  /          / 
!                   /  |  |  |  |  |  |  |  | /          /
!                  / O  O  O  O  O  O  O  O  /          /
!                 /  |  |  |tile1|  |  |  | /  tile2   /
!                / O  O  O  O  O  O  O  O  /  bare    /
!               /  |  |  | vegetated |  | /          /
!              / O  O  O  O  O  O  O  O  /          /
!             /  |  |  |  |  |  |  |  | /          /
!            --------------------------------------
! --------------------------------------------------------------------------------------------------
! radiation transfer : modified two-stream (Yang and Friedl, 2003, JGR; Niu ang Yang, 2004, JGR)
!                     --------------------------------------  two-stream treats leaves as
!                    /   O   O   O   O   O   O   O   O    /  cloud over the entire grid-cell,
!                   /    |   |   |   |   |   |   |   |   / while the modified two-stream 
!                  /   O   O   O   O   O   O   O   O    / aggregates cloudy leaves into  
!                 /    |   |   |   |   |   |   |   |   / tree crowns with gaps (as shown in
!                /   O   O   O   O   O   O   O   O    / the left figure). We assume these
!               /    |   |   |   |   |   |   |   |   / tree crowns are evenly distributed
!              /   O   O   O   O   O   O   O   O    / within the gridcell with 100% veg
!             /    |   |   |   |   |   |   |   |   / fraction, but with gaps. The 'tile'
!            -------------------------------------- approach overlaps too much shadows.
! --------------------------------------------------------------------------------------------------

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusSet, NoahmpStatusFailed, &
    NOAHMP_STATUS_FATAL, NOAHMP_STAGE_ENERGY, NOAHMP_ERR_NONPOSITIVE_EMITTED_LONGWAVE
  use NoahmpGpuSnowCoverGroundNiu07Mod,        only : SnowCoverGroundNiu07
  use NoahmpGpuGroundRoughnessPropertyMod,     only : GroundRoughnessProperty
  use NoahmpGpuGroundThermalPropertyMod,       only : GroundThermalProperty
  use NoahmpGpuSurfaceAlbedoMod,               only : SurfaceAlbedo
  use NoahmpGpuSurfaceRadiationMod,            only : SurfaceRadiation
  use NoahmpGpuSurfaceEmissivityMod,           only : SurfaceEmissivity
  use NoahmpGpuSoilWaterTranspirationMod,      only : SoilWaterTranspiration
  use NoahmpGpuResistanceGroundEvaporationMod, only : ResistanceGroundEvaporation
  use NoahmpGpuPsychrometricVariableMod,       only : PsychrometricVariable
  use NoahmpGpuSurfaceEnergyFluxVegetatedMod,  only : SurfaceEnergyFluxVegetated
  use NoahmpGpuSurfaceEnergyFluxBareGroundMod, only : SurfaceEnergyFluxBareGround
  use NoahmpGpuSoilSnowTemperatureMainMod,     only : SoilSnowTemperatureMain
  use NoahmpGpuSoilSnowWaterPhaseChangeMod,    only : SoilSnowWaterPhaseChange
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine EnergyMain(noahmp, status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: ENERGY
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: status

! local variable
    logical                          :: FlagVegSfc    ! flag: true if vegetated surface
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                        &
              PressureAirRefHeight    => forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)         ,& ! in,    air pressure [Pa] at reference height
              RadLwDownRefHeight      => forcing_soa%RadLwDownRefHeight(noahmp%config%domain%ColumnIndex)           ,& ! in,    downward longwave radiation [W/m2] at reference height
              RadSwDownRefHeight      => forcing_soa%RadSwDownRefHeight(noahmp%config%domain%ColumnIndex)           ,& ! in,    downward shortwave radiation [W/m2] at reference height
              OptSnowSoilTempTime     => config_soa%nmlist%OptSnowSoilTempTime(soa_icol_)    ,& ! in,    options for snow/soil temperature time scheme
              OptSnowCoverGround      => config_soa%nmlist%OptSnowCoverGround(soa_icol_)     ,& ! in,    options for ground snow cover
              FlagCropland            => config_soa%domain%FlagCropland(soa_icol_)           ,& ! in,    flag to identify croplands
              FlagSoilProcess         => config_soa%domain%FlagSoilProcess(soa_icol_)        ,& ! in,    flag to determine if calculating soil processes
              NumSoilTimeStep         => config_soa%domain%NumSoilTimeStep(soa_icol_)        ,& ! in,    number of time step for calculating soil processes
              SoilTimeStep            => config_soa%domain%SoilTimeStep(soa_icol_)           ,& ! in,    soil process timestep [s]
              IrriFracThreshold       => water_soa%param%IrriFracThreshold(soa_icol_)        ,& ! in,    irrigation fraction parameter
              IrrigationFracGrid      => water_soa%state%IrrigationFracGrid(soa_icol_)       ,& ! in,    total input irrigation fraction
              LeafAreaIndEff          => energy_soa%state%LeafAreaIndEff(soa_icol_)          ,& ! in,    leaf area index, after burying by snow
              StemAreaIndEff          => energy_soa%state%StemAreaIndEff(soa_icol_)          ,& ! in,    stem area index, after burying by snow
              VegFrac                 => energy_soa%state%VegFrac(soa_icol_)                 ,& ! in,    greeness vegetation fraction
              HeatLatentIrriEvap      => energy_soa%flux%HeatLatentIrriEvap(soa_icol_)       ,& ! in,    latent heating due to sprinkler evaporation [W/m2]
              HeatPrecipAdvCanopy     => energy_soa%flux%HeatPrecipAdvCanopy(soa_icol_)      ,& ! in,    precipitation advected heat - vegetation net [W/m2]
              HeatPrecipAdvVegGrd     => energy_soa%flux%HeatPrecipAdvVegGrd(soa_icol_)      ,& ! in,    precipitation advected heat - under canopy net [W/m2]
              HeatPrecipAdvBareGrd    => energy_soa%flux%HeatPrecipAdvBareGrd(soa_icol_)     ,& ! in,    precipitation advected heat - bare ground net [W/m2]
              TemperatureSfc          => energy_soa%state%TemperatureSfc(soa_icol_)          ,& ! inout, surface temperature [K]
              TemperatureGrd          => energy_soa%state%TemperatureGrd(soa_icol_)          ,& ! inout, ground temperature [K]
              TemperatureCanopy       => energy_soa%state%TemperatureCanopy(soa_icol_)       ,& ! inout, vegetation temperature [K]
              SpecHumiditySfc         => energy_soa%state%SpecHumiditySfc(soa_icol_)         ,& ! inout, specific humidity [kg/kg] at bare/veg/urban surface
              SpecHumiditySfcMean     => energy_soa%state%SpecHumiditySfcMean(soa_icol_)     ,& ! inout, specific humidity [kg/kg] at surface grid mean
              PressureVaporCanAir     => energy_soa%state%PressureVaporCanAir(soa_icol_)     ,& ! inout, canopy air vapor pressure [Pa]
              ExchCoeffMomSfc         => energy_soa%state%ExchCoeffMomSfc(soa_icol_)         ,& ! inout, exchange coefficient [m/s] for momentum, surface, grid mean
              ExchCoeffShSfc          => energy_soa%state%ExchCoeffShSfc(soa_icol_)          ,& ! inout, exchange coefficient [m/s] for heat, surface, grid mean
              HeatGroundTotAcc        => energy_soa%flux%HeatGroundTotAcc(soa_icol_)         ,& ! inout, accumulated total ground heat flux per soil timestep [W/m2 * dt_soil/dt_main]
              SnowDepth               => water_soa%state%SnowDepth(soa_icol_)                ,& ! inout, snow depth [m]
              RoughLenMomSfcToAtm     => energy_soa%state%RoughLenMomSfcToAtm(soa_icol_)     ,& ! out,   roughness length, momentum, surface, sent to coupled model
              WindStressEwSfc         => energy_soa%state%WindStressEwSfc(soa_icol_)         ,& ! out,   wind stress: east-west [N/m2] grid mean
              WindStressNsSfc         => energy_soa%state%WindStressNsSfc(soa_icol_)         ,& ! out,   wind stress: north-south [N/m2] grid mean
              TemperatureRadSfc       => energy_soa%state%TemperatureRadSfc(soa_icol_)       ,& ! out,   surface radiative temperature [K]
              TemperatureAir2m        => energy_soa%state%TemperatureAir2m(soa_icol_)        ,& ! out,   grid mean 2-m air temperature [K]
              ResistanceStomataSunlit => energy_soa%state%ResistanceStomataSunlit(soa_icol_) ,& ! out,   sunlit leaf stomatal resistance [s/m]
              ResistanceStomataShade  => energy_soa%state%ResistanceStomataShade(soa_icol_)  ,& ! out,   shaded leaf stomatal resistance [s/m]
              TemperatureAir2mVeg     => energy_soa%state%TemperatureAir2mVeg(soa_icol_)     ,& ! out,   2 m height air temperature [K], vegetated
              TemperatureAir2mBare    => energy_soa%state%TemperatureAir2mBare(soa_icol_)    ,& ! out,   2 m height air temperature [K] bare ground
              LeafAreaIndSunlit       => energy_soa%state%LeafAreaIndSunlit(soa_icol_)       ,& ! out,   sunlit leaf area index, one-sided [m2/m2]
              LeafAreaIndShade        => energy_soa%state%LeafAreaIndShade(soa_icol_)        ,& ! out,   shaded leaf area index, one-sided [m2/m2]
              EmissivitySfc           => energy_soa%state%EmissivitySfc(soa_icol_)           ,& ! out,   surface emissivity
              VegAreaIndEff           => energy_soa%state%VegAreaIndEff(soa_icol_)           ,& ! out,   one-sided leaf+stem area index [m2/m2]
              RoughLenMomSfc          => energy_soa%state%RoughLenMomSfc(soa_icol_)          ,& ! out,   roughness length [m], momentum, surface
              RoughLenMomGrd          => energy_soa%state%RoughLenMomGrd(soa_icol_)          ,& ! out,   roughness length [m], momentum, ground
              WindStressEwVeg         => energy_soa%state%WindStressEwVeg(soa_icol_)         ,& ! out,   wind stress: east-west [N/m2] above canopy
              WindStressNsVeg         => energy_soa%state%WindStressNsVeg(soa_icol_)         ,& ! out,   wind stress: north-south [N/m2] above canopy
              WindStressEwBare        => energy_soa%state%WindStressEwBare(soa_icol_)        ,& ! out,   wind stress: east-west [N/m2] bare ground
              WindStressNsBare        => energy_soa%state%WindStressNsBare(soa_icol_)        ,& ! out,   wind stress: north-south [N/m2] bare ground
              SpecHumidity2mVeg       => energy_soa%state%SpecHumidity2mVeg(soa_icol_)       ,& ! out,   water vapor mixing ratio at 2m vegetated
              SpecHumidity2mBare      => energy_soa%state%SpecHumidity2mBare(soa_icol_)      ,& ! out,   bare ground 2-m water vapor mixing ratio
              SpecHumidity2m          => energy_soa%state%SpecHumidity2m(soa_icol_)          ,& ! out,   grid mean 2-m water vapor mixing ratio
              TemperatureGrdVeg       => energy_soa%state%TemperatureGrdVeg(soa_icol_)       ,& ! out,   vegetated ground (below-canopy) temperature [K]
              TemperatureGrdBare      => energy_soa%state%TemperatureGrdBare(soa_icol_)      ,& ! out,   bare ground temperature [K]
              ExchCoeffMomAbvCan      => energy_soa%state%ExchCoeffMomAbvCan(soa_icol_)      ,& ! out,   exchange coeff [m/s] for momentum, above ZeroPlaneDisp, vegetated
              ExchCoeffMomBare        => energy_soa%state%ExchCoeffMomBare(soa_icol_)        ,& ! out,   exchange coeff [m/s] for momentum, above ZeroPlaneDisp, bare ground
              ExchCoeffShAbvCan       => energy_soa%state%ExchCoeffShAbvCan(soa_icol_)       ,& ! out,   exchange coeff [m/s] for heat, above ZeroPlaneDisp, vegetated
              ExchCoeffShBare         => energy_soa%state%ExchCoeffShBare(soa_icol_)         ,& ! out,   exchange coeff [m/s] for heat, above ZeroPlaneDisp, bare ground
              ExchCoeffShLeaf         => energy_soa%state%ExchCoeffShLeaf(soa_icol_)         ,& ! out,   leaf sensible heat exchange coeff [m/s], leaf to canopy air
              ExchCoeffShUndCan       => energy_soa%state%ExchCoeffShUndCan(soa_icol_)       ,& ! out,   under canopy sensible heat exchange coefficient [m/s]
              ExchCoeffSh2mVeg        => energy_soa%state%ExchCoeffSh2mVeg(soa_icol_)        ,& ! out,   2m sensible heat exchange coefficient [m/s] vegetated
              AlbedoSfc               => energy_soa%state%AlbedoSfc(soa_icol_)               ,& ! out,   total shortwave surface albedo
              RadSwReflSfc            => energy_soa%flux%RadSwReflSfc(soa_icol_)             ,& ! out,   total reflected solar radiation [W/m2]
              RadLwNetSfc             => energy_soa%flux%RadLwNetSfc(soa_icol_)              ,& ! out,   total net longwave rad [W/m2] (+ to atm)
              HeatSensibleSfc         => energy_soa%flux%HeatSensibleSfc(soa_icol_)          ,& ! out,   total sensible heat [W/m2] (+ to atm)
              HeatLatentGrd           => energy_soa%flux%HeatLatentGrd(soa_icol_)            ,& ! out,   total ground latent heat [W/m2] (+ to atm)
              HeatLatentCanopy        => energy_soa%flux%HeatLatentCanopy(soa_icol_)         ,& ! out,   canopy latent heat flux [W/m2] (+ to atm)
              HeatLatentTransp        => energy_soa%flux%HeatLatentTransp(soa_icol_)         ,& ! out,   latent heat flux from transpiration [W/m2] (+ to atm)
              RadPhotoActAbsCan       => energy_soa%flux%RadPhotoActAbsCan(soa_icol_)        ,& ! out,   total photosyn. active energy [W/m2) absorbed by canopy
              RadPhotoActAbsSunlit    => energy_soa%flux%RadPhotoActAbsSunlit(soa_icol_)     ,& ! out,   average absorbed par for sunlit leaves [W/m2]
              RadPhotoActAbsShade     => energy_soa%flux%RadPhotoActAbsShade(soa_icol_)      ,& ! out,   average absorbed par for shaded leaves [W/m2]
              HeatGroundTot           => energy_soa%flux%HeatGroundTot(soa_icol_)            ,& ! out,   total ground heat flux [W/m2] (+ to soil/snow)
              HeatPrecipAdvSfc        => energy_soa%flux%HeatPrecipAdvSfc(soa_icol_)         ,& ! out,   precipitation advected heat - total [W/m2]
              RadLwEmitSfc            => energy_soa%flux%RadLwEmitSfc(soa_icol_)             ,& ! out,   emitted outgoing IR [W/m2]
              RadLwNetCanopy          => energy_soa%flux%RadLwNetCanopy(soa_icol_)           ,& ! out,   canopy net longwave radiation [W/m2] (+ to atm)
              RadLwNetVegGrd          => energy_soa%flux%RadLwNetVegGrd(soa_icol_)           ,& ! out,   ground net longwave radiation [W/m2] (+ to atm)
              RadLwNetBareGrd         => energy_soa%flux%RadLwNetBareGrd(soa_icol_)          ,& ! out,   net longwave rad [W/m2] bare ground (+ to atm)
              HeatSensibleCanopy      => energy_soa%flux%HeatSensibleCanopy(soa_icol_)       ,& ! out,   canopy sensible heat flux [W/m2] (+ to atm)
              HeatSensibleVegGrd      => energy_soa%flux%HeatSensibleVegGrd(soa_icol_)       ,& ! out,   vegetated ground sensible heat flux [W/m2] (+ to atm)
              HeatSensibleBareGrd     => energy_soa%flux%HeatSensibleBareGrd(soa_icol_)      ,& ! out,   sensible heat flux [W/m2] bare ground (+ to atm)
              HeatLatentVegGrd        => energy_soa%flux%HeatLatentVegGrd(soa_icol_)         ,& ! out,   ground evaporation heat flux [W/m2] (+ to atm)
              HeatLatentBareGrd       => energy_soa%flux%HeatLatentBareGrd(soa_icol_)        ,& ! out,   latent heat flux [W/m2] bare ground (+ to atm)
              HeatLatentCanEvap       => energy_soa%flux%HeatLatentCanEvap(soa_icol_)        ,& ! out,   canopy evaporation heat flux [W/m2] (+ to atm)
              HeatLatentCanTransp     => energy_soa%flux%HeatLatentCanTransp(soa_icol_)      ,& ! out,   canopy transpiration heat flux [W/m2] (+ to atm)
              HeatGroundVegGrd        => energy_soa%flux%HeatGroundVegGrd(soa_icol_)         ,& ! out,   vegetated ground heat [W/m2] (+ to soil/snow)
              HeatGroundBareGrd       => energy_soa%flux%HeatGroundBareGrd(soa_icol_)        ,& ! out,   bare ground heat flux [W/m2] (+ to soil/snow)
              HeatCanStorageChg       => energy_soa%flux%HeatCanStorageChg(soa_icol_)        ,& ! out,   canopy heat storage change [W/m2]
              HeatFromSoilBot         => energy_soa%flux%HeatFromSoilBot(soa_icol_)          ,& ! out,   energy influx from soil bottom [J/m2] during soil timestep
              HeatGroundTotMean       => energy_soa%flux%HeatGroundTotMean(soa_icol_)        ,& ! out,   mean ground heat flux during soil timestep [W/m2]
              PhotosynTotal           => biochem_soa%flux%PhotosynTotal(noahmp%config%domain%ColumnIndex)           ,& ! out,   total leaf photosynthesis [umol co2 /m2 /s]
              PhotosynLeafSunlit      => biochem_soa%flux%PhotosynLeafSunlit(noahmp%config%domain%ColumnIndex)      ,& ! out,   sunlit leaf photosynthesis [umol co2 /m2 /s]
              PhotosynLeafShade       => biochem_soa%flux%PhotosynLeafShade(noahmp%config%domain%ColumnIndex)        & ! out,   shaded leaf photosynthesis [umol co2 /m2 /s]
             )
! ----------------------------------------------------------------------

    ! initialization
    WindStressEwVeg     = 0.0
    WindStressNsVeg     = 0.0
    RadLwNetCanopy      = 0.0
    HeatSensibleCanopy  = 0.0
    RadLwNetVegGrd      = 0.0
    HeatSensibleVegGrd  = 0.0
    HeatLatentVegGrd    = 0.0
    HeatLatentCanEvap   = 0.0
    HeatLatentCanTransp = 0.0
    HeatGroundVegGrd    = 0.0
    PhotosynLeafSunlit  = 0.0
    PhotosynLeafShade   = 0.0
    TemperatureAir2mVeg = 0.0
    SpecHumidity2mVeg   = 0.0
    ExchCoeffShAbvCan   = 0.0
    ExchCoeffShLeaf     = 0.0
    ExchCoeffShUndCan   = 0.0
    ExchCoeffSh2mVeg    = 0.0
    HeatPrecipAdvSfc    = 0.0
    HeatCanStorageChg   = 0.0

    ! vegetated or non-vegetated
    VegAreaIndEff = LeafAreaIndEff + StemAreaIndEff
    FlagVegSfc    = .false.
    if ( VegAreaIndEff > 0.0 ) FlagVegSfc = .true.

    ! ground snow cover fraction
    if ( OptSnowCoverGround == 1 ) call SnowCoverGroundNiu07(noahmp)

    ! ground and surface roughness length and reference height
    call GroundRoughnessProperty(noahmp, FlagVegSfc)

    ! Thermal properties of soil, snow, lake, and frozen soil
    call GroundThermalProperty(noahmp)

    ! Surface shortwave albedo: ground and canopy radiative transfer
    call SurfaceAlbedo(noahmp)

    ! Surface shortwave radiation: absorbed & reflected by the ground and canopy
    call SurfaceRadiation(noahmp)

    ! longwave emissivity for vegetation, ground, total net surface
    call SurfaceEmissivity(noahmp)

    ! soil water transpiration factor controlling stomatal resistance and evapotranspiration
    call SoilWaterTranspiration(noahmp)

    ! soil surface resistance for ground evaporation/sublimation
    call ResistanceGroundEvaporation(noahmp)

    ! set psychrometric variable/constant
    call PsychrometricVariable(noahmp)

    ! temperatures and energy fluxes of canopy and below-canopy ground
    if ( (FlagVegSfc .eqv. .true.) .and. (VegFrac > 0) ) then ! vegetated portion of the grid
       TemperatureGrdVeg  = TemperatureGrd
       ExchCoeffMomAbvCan = ExchCoeffMomSfc
       ExchCoeffShAbvCan  = ExchCoeffShSfc
       call SurfaceEnergyFluxVegetated(noahmp, status)
       if (NoahmpStatusFailed(status)) return
    endif

    ! temperatures and energy fluxes of bare ground
    TemperatureGrdBare = TemperatureGrd
    ExchCoeffMomBare   = ExchCoeffMomSfc
    ExchCoeffShBare    = ExchCoeffShSfc
    call SurfaceEnergyFluxBareGround(noahmp, status)
    if (NoahmpStatusFailed(status)) return

    ! compute grid mean quantities by weighting vegetated and bare portions
    ! Energy balance at vege canopy: 
    ! RadSwAbsVeg = (RadLwNetCanopy + HeatSensibleCanopy + HeatLatentCanEvap + HeatLatentCanTransp) * VegFrac at VegFrac 
    ! Energy balance at vege ground: 
    ! RadSwAbsGrd * VegFrac = (RadLwNetVegGrd + HeatSensibleVegGrd + HeatLatentVegGrd + HeatGroundVegGrd) * VegFrac at VegFrac
    ! Energy balance at bare ground: 
    ! RadSwAbsGrd * (1-VegFrac) = (RadLwNetBareGrd + HeatSensibleBareGrd + HeatLatentBareGrd + HeatGroundBareGrd) * (1-VegFrac) at 1-VegFrac
    if ( (FlagVegSfc .eqv. .true.) .and. (VegFrac > 0) ) then
       WindStressEwSfc     = VegFrac * WindStressEwVeg     + (1.0 - VegFrac) * WindStressEwBare
       WindStressNsSfc     = VegFrac * WindStressNsVeg     + (1.0 - VegFrac) * WindStressNsBare
       RadLwNetSfc         = VegFrac * RadLwNetVegGrd      + (1.0 - VegFrac) * RadLwNetBareGrd     + RadLwNetCanopy
       HeatSensibleSfc     = VegFrac * HeatSensibleVegGrd  + (1.0 - VegFrac) * HeatSensibleBareGrd + HeatSensibleCanopy
       HeatLatentGrd       = VegFrac * HeatLatentVegGrd    + (1.0 - VegFrac) * HeatLatentBareGrd
       HeatGroundTot       = VegFrac * HeatGroundVegGrd    + (1.0 - VegFrac) * HeatGroundBareGrd
       HeatLatentCanopy    = HeatLatentCanEvap
       HeatLatentTransp    = HeatLatentCanTransp
       HeatPrecipAdvSfc    = VegFrac * HeatPrecipAdvVegGrd + (1.0 - VegFrac) * HeatPrecipAdvBareGrd + HeatPrecipAdvCanopy
       TemperatureGrd      = VegFrac * TemperatureGrdVeg   + (1.0 - VegFrac) * TemperatureGrdBare
       TemperatureAir2m    = VegFrac * TemperatureAir2mVeg + (1.0 - VegFrac) * TemperatureAir2mBare
       TemperatureSfc      = VegFrac * TemperatureCanopy   + (1.0 - VegFrac) * TemperatureGrdBare
       ExchCoeffMomSfc     = VegFrac * ExchCoeffMomAbvCan  + (1.0 - VegFrac) * ExchCoeffMomBare     ! better way to average?
       ExchCoeffShSfc      = VegFrac * ExchCoeffShAbvCan   + (1.0 - VegFrac) * ExchCoeffShBare
       SpecHumidity2m      = VegFrac * SpecHumidity2mVeg   + (1.0 - VegFrac) * SpecHumidity2mBare 
       SpecHumiditySfcMean = VegFrac * (PressureVaporCanAir * 0.622 / &
                             (PressureAirRefHeight - 0.378*PressureVaporCanAir)) + (1.0 - VegFrac) * SpecHumiditySfc
       RoughLenMomSfcToAtm = RoughLenMomSfc
    else
       WindStressEwSfc         = WindStressEwBare
       WindStressNsSfc         = WindStressNsBare
       RadLwNetSfc             = RadLwNetBareGrd
       HeatSensibleSfc         = HeatSensibleBareGrd
       HeatLatentGrd           = HeatLatentBareGrd
       HeatGroundTot           = HeatGroundBareGrd
       TemperatureGrd          = TemperatureGrdBare
       TemperatureAir2m        = TemperatureAir2mBare
       HeatLatentCanopy        = 0.0
       HeatLatentTransp        = 0.0
       HeatPrecipAdvSfc        = HeatPrecipAdvBareGrd
       TemperatureSfc          = TemperatureGrd
       ExchCoeffMomSfc         = ExchCoeffMomBare
       ExchCoeffShSfc          = ExchCoeffShBare
       SpecHumiditySfcMean     = SpecHumiditySfc
       SpecHumidity2m          = SpecHumidity2mBare
       ResistanceStomataSunlit = 0.0
       ResistanceStomataShade  = 0.0
       TemperatureGrdVeg       = TemperatureGrdBare
       ExchCoeffShAbvCan       = ExchCoeffShBare
       RoughLenMomSfcToAtm     = RoughLenMomGrd
    endif

    ! emitted longwave radiation and physical check
    RadLwEmitSfc = RadLwDownRefHeight + RadLwNetSfc
    if ( RadLwEmitSfc <= 0.0 ) then
       call NoahmpStatusSet(status, NOAHMP_ERR_NONPOSITIVE_EMITTED_LONGWAVE, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_ENERGY, &
         noahmp%config%domain%GridIndexI, noahmp%config%domain%GridIndexJ, &
         RadLwEmitSfc, RadLwDownRefHeight)
       return
    endif

    ! radiative temperature: subtract from the emitted IR the
    ! reflected portion of the incoming longwave radiation, so just
    ! considering the IR originating/emitted in the canopy/ground system.
    ! Old TemperatureRadSfc calculation not taking into account Emissivity:
    ! TemperatureRadSfc = (RadLwEmitSfc/ConstStefanBoltzmann)**0.25
    TemperatureRadSfc = ((RadLwEmitSfc - (1.0-EmissivitySfc)*RadLwDownRefHeight) / (EmissivitySfc*ConstStefanBoltzmann))**0.25

    ! other photosynthesis related quantities for biochem process
    RadPhotoActAbsCan = RadPhotoActAbsSunlit * LeafAreaIndSunlit + RadPhotoActAbsShade * LeafAreaIndShade
    PhotosynTotal     = PhotosynLeafSunlit   * LeafAreaIndSunlit + PhotosynLeafShade   * LeafAreaIndShade

    ! compute snow and soil layer temperature at soil timestep
    HeatFromSoilBot = 0.0
    HeatGroundTotAcc = HeatGroundTotAcc + HeatGroundTot
    if ( FlagSoilProcess .eqv. .true. ) then
       HeatGroundTotMean = HeatGroundTotAcc / NumSoilTimeStep
       call SoilSnowTemperatureMain(noahmp)
    endif ! FlagSoilProcess

    ! adjusting suface temperature based on snow condition
    if ( OptSnowSoilTempTime == 2 ) then
       if ( (SnowDepth > 0.05) .and. (TemperatureGrd > ConstFreezePoint) ) then
          TemperatureGrdVeg  = ConstFreezePoint
          TemperatureGrdBare = ConstFreezePoint
          if ( (FlagVegSfc .eqv. .true.) .and. (VegFrac > 0) ) then
             TemperatureGrd  = VegFrac * TemperatureGrdVeg + (1.0 - VegFrac) * TemperatureGrdBare
             TemperatureSfc  = VegFrac * TemperatureCanopy + (1.0 - VegFrac) * TemperatureGrdBare
          else
             TemperatureGrd  = TemperatureGrdBare
             TemperatureSfc  = TemperatureGrdBare
          endif
       endif
    endif

    ! Phase change and Energy released or consumed by snow & frozen soil
    call SoilSnowWaterPhaseChange(noahmp)

    ! update sensible heat flux due to sprinkler irrigation evaporation
    if ( (FlagCropland .eqv. .true.) .and. (IrrigationFracGrid >= IrriFracThreshold) ) &
       HeatSensibleSfc = HeatSensibleSfc - HeatLatentIrriEvap

    ! update total surface albedo
    if ( RadSwDownRefHeight > 0.0 ) then
       AlbedoSfc = RadSwReflSfc / RadSwDownRefHeight
    else
       AlbedoSfc = undefined_real
    endif

    end associate

  end subroutine EnergyMain

end module NoahmpGpuEnergyMainMod
