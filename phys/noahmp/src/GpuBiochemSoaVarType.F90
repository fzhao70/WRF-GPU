module NoahmpGpuBiochemSoaVarType

  use Machine, only : kind_noahmp

  implicit none
  save
  private

! Structure-of-Arrays mirror of BiochemVarType.
! The leading dimension is always the column index.

  type :: soa_flux_type

    real(kind=kind_noahmp), allocatable :: PhotosynTotal(:)  ! total leaf photosynthesis [umol co2/m2/s]
    real(kind=kind_noahmp), allocatable :: PhotosynLeafSunlit(:)  ! sunlit leaf photosynthesis [umol co2/m2/s]
    real(kind=kind_noahmp), allocatable :: PhotosynLeafShade(:)  ! shaded leaf photosynthesis [umol co2/m2/s]
    real(kind=kind_noahmp), allocatable :: PhotosynCrop(:)  ! crop photosynthesis rate [umol co2/m2/s]
    real(kind=kind_noahmp), allocatable :: GrossPriProduction(:)  ! gross primary production [g/m2/s C]
    real(kind=kind_noahmp), allocatable :: NetEcoExchange(:)  ! net ecosystem exchange [g/m2/s CO2]
    real(kind=kind_noahmp), allocatable :: NetPriProductionTot(:)  ! total net primary production [g/m2/s C]
    real(kind=kind_noahmp), allocatable :: NetPriProductionLeaf(:)  ! leaf net primary production [g/m2/s]
    real(kind=kind_noahmp), allocatable :: NetPriProductionRoot(:)  ! root net primary production [g/m2/s]
    real(kind=kind_noahmp), allocatable :: NetPriProductionWood(:)  ! wood net primary production [g/m2/s]
    real(kind=kind_noahmp), allocatable :: NetPriProductionStem(:)  ! stem net primary production [g/m2/s]
    real(kind=kind_noahmp), allocatable :: NetPriProductionGrain(:)  ! grain net primary production [g/m2/s] 
    real(kind=kind_noahmp), allocatable :: RespirationPlantTot(:)  ! total plant respiration (leaf,stem,root,wood,grain) [g/m2/s C]
    real(kind=kind_noahmp), allocatable :: RespirationSoilOrg(:)  ! soil heterotrophic (organic) respiration [g/m2/s C]
    real(kind=kind_noahmp), allocatable :: CarbonToAtmos(:)  ! carbon flux to atmosphere [g/m2/s]
    real(kind=kind_noahmp), allocatable :: GrowthRespLeaf(:)  ! growth respiration rate for leaf [g/m2/s]
    real(kind=kind_noahmp), allocatable :: GrowthRespRoot(:)  ! growth respiration rate for root [g/m2/s]
    real(kind=kind_noahmp), allocatable :: GrowthRespWood(:)  ! growth respiration rate for wood [g/m2/s]
    real(kind=kind_noahmp), allocatable :: GrowthRespStem(:)  ! growth respiration rate for stem [g/m2/s]
    real(kind=kind_noahmp), allocatable :: GrowthRespGrain(:)  ! growth respiration rate for grain [g/m2/s]
    real(kind=kind_noahmp), allocatable :: LeafMassMaxChg(:)  ! maximum leaf mass available to change [g/m2/s]
    real(kind=kind_noahmp), allocatable :: StemMassMaxChg(:)  ! maximum stem mass available to change [g/m2/s]
    real(kind=kind_noahmp), allocatable :: CarbonDecayToStable(:)  ! decay rate of fast carbon to slow carbon [g/m2/s]
    real(kind=kind_noahmp), allocatable :: RespirationLeaf(:)  ! leaf respiration [umol CO2/m2/s]
    real(kind=kind_noahmp), allocatable :: RespirationStem(:)  ! stem respiration [g/m2/s]
    real(kind=kind_noahmp), allocatable :: RespirationWood(:)  ! wood respiration rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: RespirationLeafMaint(:)  ! leaf maintenance respiration rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: RespirationRoot(:)  ! fine root respiration rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: RespirationSoil(:)  ! soil respiration rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: RespirationGrain(:)  ! grain respiration rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: ConvRootToGrain(:)  ! root to grain conversion [g/m2/s]
    real(kind=kind_noahmp), allocatable :: ConvStemToGrain(:)  ! stem to grain conversion [g/m2/s]
    real(kind=kind_noahmp), allocatable :: ConvLeafToGrain(:)  ! leaf to grain conversion [g/m2/s]
    real(kind=kind_noahmp), allocatable :: TurnoverLeaf(:)  ! leaf turnover rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: TurnoverStem(:)  ! stem turnover rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: TurnoverWood(:)  ! wood turnover rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: TurnoverRoot(:)  ! root turnover rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: TurnoverGrain(:)  ! grain turnover rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: DeathLeaf(:)  ! death rate of leaf mass [g/m2/s]
    real(kind=kind_noahmp), allocatable :: DeathStem(:)  ! death rate of stem mass [g/m2/s]
    real(kind=kind_noahmp), allocatable :: CarbonAssim(:)  ! carbon assimilated rate [g/m2/s]
    real(kind=kind_noahmp), allocatable :: CarbohydrAssim(:)  ! carbohydrate assimilated rate [g/m2/s]

  end type soa_flux_type

  type :: soa_state_type

    integer, allocatable :: PlantGrowStage(:)  ! plant growing stage
    integer, allocatable :: IndexPlanting(:)  ! Planting index (0=off, 1=on)
    integer, allocatable :: IndexHarvest(:)  ! Harvest index (0=on,1=off)
    real(kind=kind_noahmp), allocatable :: IndexGrowSeason(:)  ! growing season index (0=off, 1=on)    
    real(kind=kind_noahmp), allocatable :: NitrogenConcFoliage(:)  ! foliage nitrogen concentration [%]
    real(kind=kind_noahmp), allocatable :: LeafMass(:)  ! leaf mass [g/m2]
    real(kind=kind_noahmp), allocatable :: RootMass(:)  ! mass of fine roots [g/m2]
    real(kind=kind_noahmp), allocatable :: StemMass(:)  ! stem mass [g/m2]
    real(kind=kind_noahmp), allocatable :: WoodMass(:)  ! mass of wood (include woody roots) [g/m2]
    real(kind=kind_noahmp), allocatable :: GrainMass(:)  ! mass of grain [g/m2]
    real(kind=kind_noahmp), allocatable :: CarbonMassDeepSoil(:)  ! stable carbon in deep soil [g/m2]
    real(kind=kind_noahmp), allocatable :: CarbonMassShallowSoil(:)  ! short-lived carbon in shallow soil [g/m2]
    real(kind=kind_noahmp), allocatable :: CarbonMassSoilTot(:)  ! total soil carbon mass [g/m2 C]
    real(kind=kind_noahmp), allocatable :: CarbonMassLiveTot(:)  ! total living carbon mass ([g/m2 C]
    real(kind=kind_noahmp), allocatable :: LeafAreaPerMass(:)  ! leaf area per unit mass [m2/g]
    real(kind=kind_noahmp), allocatable :: StemAreaPerMass(:)  ! stem area per unit mass (m2/g)
    real(kind=kind_noahmp), allocatable :: LeafMassMin(:)  ! minimum leaf mass [g/m2]
    real(kind=kind_noahmp), allocatable :: StemMassMin(:)  ! minimum stem mass [g/m2]
    real(kind=kind_noahmp), allocatable :: CarbonFracToLeaf(:)  ! fraction of carbon flux allocated to leaves
    real(kind=kind_noahmp), allocatable :: CarbonFracToRoot(:)  ! fraction of carbon flux allocated to roots
    real(kind=kind_noahmp), allocatable :: CarbonFracToWood(:)  ! fraction of carbon flux allocated to wood
    real(kind=kind_noahmp), allocatable :: CarbonFracToStem(:)  ! fraction of carbon flux allocated to stem
    real(kind=kind_noahmp), allocatable :: WoodCarbonFrac(:)  ! wood carbon fraction in (root + wood) carbon
    real(kind=kind_noahmp), allocatable :: CarbonFracToWoodRoot(:)  ! fraction of carbon to root and wood
    real(kind=kind_noahmp), allocatable :: MicroRespFactorSoilWater(:)  ! soil water factor for microbial respiration
    real(kind=kind_noahmp), allocatable :: MicroRespFactorSoilTemp(:)  ! soil temperature factor for microbial respiration
    real(kind=kind_noahmp), allocatable :: RespFacNitrogenFoliage(:)  ! foliage nitrogen adjustemt factor to respiration (<= 1)
    real(kind=kind_noahmp), allocatable :: RespFacTemperature(:)  ! temperature factor for respiration
    real(kind=kind_noahmp), allocatable :: RespReductionFac(:)  ! respiration reduction factor (<= 1)
    real(kind=kind_noahmp), allocatable :: GrowDegreeDay(:)  ! growing degree days

  end type soa_state_type

  type :: soa_param_type

    integer, allocatable :: DatePlanting(:)  ! planting date
    integer, allocatable :: DateHarvest(:)  ! harvest date
    real(kind=kind_noahmp), allocatable :: QuantumEfficiency25C(:)  ! quantum efficiency at 25c [umol CO2/umol photon]
    real(kind=kind_noahmp), allocatable :: CarboxylRateMax25C(:)  ! maximum rate of carboxylation at 25c [umol CO2/m2/s]
    real(kind=kind_noahmp), allocatable :: CarboxylRateMaxQ10(:)  ! change in maximum rate of carboxylation for every 10-deg C temperature change
    real(kind=kind_noahmp), allocatable :: PhotosynPathC3(:)  ! C3 photosynthetic pathway indicator: 0.0 = c4, 1.0 = c3
    real(kind=kind_noahmp), allocatable :: SlopeConductToPhotosyn(:)  ! slope of conductance-to-photosynthesis relationship
    real(kind=kind_noahmp), allocatable :: TemperatureMinPhotosyn(:)  ! minimum temperature for photosynthesis [K]
    real(kind=kind_noahmp), allocatable :: LeafAreaPerMass1side(:)  ! single-side leaf area per mass [m2/kg] 
    real(kind=kind_noahmp), allocatable :: NitrogenConcFoliageMax(:)  ! foliage nitrogen concentration when f(n)=1 (%)
    real(kind=kind_noahmp), allocatable :: WoodToRootRatio(:)  ! wood to root ratio
    real(kind=kind_noahmp), allocatable :: WoodPoolIndex(:)  ! wood pool index (0~1) depending on woody or not
    real(kind=kind_noahmp), allocatable :: TurnoverCoeffLeafVeg(:)  ! leaf turnover coefficient [1/s] for generic vegetation
    real(kind=kind_noahmp), allocatable :: LeafDeathWaterCoeffVeg(:)  ! coeficient for leaf water stress death [1/s] for generic vegetation
    real(kind=kind_noahmp), allocatable :: LeafDeathTempCoeffVeg(:)  ! coeficient for leaf temperature stress death [1/s] for generic vegetation
    real(kind=kind_noahmp), allocatable :: MicroRespCoeff(:)  ! microbial respiration coefficient [umol co2 /kg c/ s]
    real(kind=kind_noahmp), allocatable :: RespMaintQ10(:)  ! change in maintenance respiration for every 10-deg C temperature change
    real(kind=kind_noahmp), allocatable :: RespMaintLeaf25C(:)  ! leaf maintenance respiration at 25C [umol CO2/m2  /s]
    real(kind=kind_noahmp), allocatable :: RespMaintStem25C(:)  ! stem maintenance respiration at 25C [umol CO2/kg bio/s], bio: C or CH2O
    real(kind=kind_noahmp), allocatable :: RespMaintRoot25C(:)  ! root maintenance respiration at 25C [umol CO2/kg bio/s], bio: C or CH2O
    real(kind=kind_noahmp), allocatable :: RespMaintGrain25C(:)  ! grain maintenance respiration at 25C [umol CO2/kg bio/s], bio: C or CH2O
    real(kind=kind_noahmp), allocatable :: GrowthRespFrac(:)  ! fraction of growth respiration 
    real(kind=kind_noahmp), allocatable :: TemperaureLeafFreeze(:)  ! characteristic temperature for leaf freezing [K]
    real(kind=kind_noahmp), allocatable :: LeafAreaPerBiomass(:)  ! leaf area per living leaf biomass [m2/g]
    real(kind=kind_noahmp), allocatable :: TempBaseGrowDegDay(:)  ! Base temperature for growing degree day (GDD) accumulation [C]
    real(kind=kind_noahmp), allocatable :: TempMaxGrowDegDay(:)  ! Maximum temperature for growing degree day (GDD) accumulation [C]
    real(kind=kind_noahmp), allocatable :: GrowDegDayEmerg(:)  ! growing degree day (GDD) from seeding to emergence
    real(kind=kind_noahmp), allocatable :: GrowDegDayInitVeg(:)  ! growing degree day (GDD) from seeding to initial vegetative 
    real(kind=kind_noahmp), allocatable :: GrowDegDayPostVeg(:)  ! growing degree day (GDD) from seeding to post vegetative 
    real(kind=kind_noahmp), allocatable :: GrowDegDayInitReprod(:)  ! growing degree day (GDD) from seeding to intial reproductive
    real(kind=kind_noahmp), allocatable :: GrowDegDayMature(:)  ! growing degree day (GDD) from seeding to pysical maturity 
    real(kind=kind_noahmp), allocatable :: PhotosynRadFrac(:)  ! Fraction of incoming solar radiation to photosynthetically active radiation 
    real(kind=kind_noahmp), allocatable :: TempMinCarbonAssim(:)  ! Minimum temperature for CO2 assimulation [C]
    real(kind=kind_noahmp), allocatable :: TempMaxCarbonAssim(:)  ! CO2 assimulation linearly increasing until reaching this temperature [C]
    real(kind=kind_noahmp), allocatable :: TempMaxCarbonAssimMax(:)  ! CO2 assmilation rate remain at CarbonAssimRefMax until reaching this temperature [C]
    real(kind=kind_noahmp), allocatable :: CarbonAssimRefMax(:)  ! reference maximum CO2 assimilation rate [g co2/m2/s] 
    real(kind=kind_noahmp), allocatable :: LightExtCoeff(:)  ! light extinction coefficient 
    real(kind=kind_noahmp), allocatable :: LightUseEfficiency(:)  ! initial light use efficiency 
    real(kind=kind_noahmp), allocatable :: CarbonAssimReducFac(:)  ! CO2 assimilation reduction factor(0-1) (caused by non-modeling part,e.g.pest,weeds)
    real(kind=kind_noahmp), allocatable :: StemAreaIndexMin(:)  ! minimum stem area index [m2/m2]
    real(kind=kind_noahmp), allocatable :: WoodAllocFac(:)  ! present wood allocation factor
    real(kind=kind_noahmp), allocatable :: WaterStressCoeff(:)  ! water stress coeficient
    real(kind=kind_noahmp), allocatable :: LeafAreaIndexMin(:)  ! minimum leaf area index [m2/m2] 
    real(kind=kind_noahmp), allocatable :: TurnoverCoeffRootVeg(:)  ! root turnover coefficient [1/s] for generic vegetation
    real(kind=kind_noahmp), allocatable :: WoodRespCoeff(:)  ! wood respiration coeficient [1/s]
    real(kind=kind_noahmp), allocatable :: LeafDeathTempCoeffCrop(:,:)  ! coeficient for leaf temperature stress death [1/s] for crop
    real(kind=kind_noahmp), allocatable :: LeafDeathWaterCoeffCrop(:,:)  ! coeficient for leaf water stress death [1/s] for crop
    real(kind=kind_noahmp), allocatable :: CarbohydrLeafToGrain(:,:)  ! fraction of carbohydrate flux transallocate from leaf to grain
    real(kind=kind_noahmp), allocatable :: CarbohydrStemToGrain(:,:)  ! fraction of carbohydrate flux transallocate from stem to grain
    real(kind=kind_noahmp), allocatable :: CarbohydrRootToGrain(:,:)  ! fraction of carbohydrate flux transallocate from root to grain
    real(kind=kind_noahmp), allocatable :: CarbohydrFracToLeaf(:,:)  ! fraction of carbohydrate flux to leaf for crop
    real(kind=kind_noahmp), allocatable :: CarbohydrFracToStem(:,:)  ! fraction of carbohydrate flux to stem for crop
    real(kind=kind_noahmp), allocatable :: CarbohydrFracToRoot(:,:)  ! fraction of carbohydrate flux to root for crop
    real(kind=kind_noahmp), allocatable :: CarbohydrFracToGrain(:,:)  ! fraction of carbohydrate flux to grain for crop
    real(kind=kind_noahmp), allocatable :: TurnoverCoeffLeafCrop(:,:)  ! leaf turnover coefficient [1/s] for crop
    real(kind=kind_noahmp), allocatable :: TurnoverCoeffStemCrop(:,:)  ! stem turnover coefficient [1/s] for crop
    real(kind=kind_noahmp), allocatable :: TurnoverCoeffRootCrop(:,:)  ! root tunrover coefficient [1/s] for crop

  end type soa_param_type

  type, public :: biochem_soa_type

    type(soa_flux_type) :: flux
    type(soa_state_type) :: state
    type(soa_param_type) :: param

  end type biochem_soa_type

  type(biochem_soa_type), save, public :: biochem_soa
  !$acc declare create(biochem_soa)

end module NoahmpGpuBiochemSoaVarType

