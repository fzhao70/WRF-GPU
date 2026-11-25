module NoahmpGpuCarbonFluxCropMod

!!! Main Carbon assimilation for crops
!!! based on RE Dickinson et al.(1998), modifed by Guo-Yue Niu, 2004
!!! Modified by Xing Liu, 2014
        
  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none
        
contains

  subroutine CarbonFluxCrop(noahmp)

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: CO2FLUX_CROP
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath & refactor team (He et al. 2023)
! -------------------------------------------------------------------------
 
    implicit none
        
    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: DeathCoeffTemp       ! temperature stress death coefficient
    real(kind=kind_noahmp)           :: DeathCoeffWater      ! water stress death coefficient
    real(kind=kind_noahmp)           :: NetPriProdLeafAdd    ! leaf assimil after resp. losses removed [gCH2O/m2/s] 
    real(kind=kind_noahmp)           :: NetPriProdStemAdd    ! stem assimil after resp. losses removed [gCH2O/m2/s]
    integer :: soa_icol_
   !real(kind=kind_noahmp)           :: RespTmp, Temp0       ! temperary vars for function below
   !RespTmp(Temp0) = exp(0.08 * (Temp0 - 298.16))            ! Respiration as a function of temperature

!------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                           &
              MainTimeStep             => config_soa%domain%MainTimeStep(soa_icol_)             ,& ! in,    main noahmp timestep [s]
              WaterStressCoeff         => biochem_soa%param%WaterStressCoeff(noahmp%config%domain%ColumnIndex)         ,& ! in,    water stress coeficient
              LeafAreaIndexMin         => biochem_soa%param%LeafAreaIndexMin(noahmp%config%domain%ColumnIndex)         ,& ! in,    minimum leaf area index [m2/m2]
              StemAreaIndexMin         => biochem_soa%param%StemAreaIndexMin(noahmp%config%domain%ColumnIndex)         ,& ! in,    minimum stem area index [m2/m2]
              NitrogenConcFoliageMax   => biochem_soa%param%NitrogenConcFoliageMax(noahmp%config%domain%ColumnIndex)   ,& ! in,    foliage nitrogen concentration when f(n)=1 [%]
              RespMaintQ10             => biochem_soa%param%RespMaintQ10(noahmp%config%domain%ColumnIndex)             ,& ! in,    change in maintenance respiration for each 10C temp. change
              RespMaintLeaf25C         => biochem_soa%param%RespMaintLeaf25C(noahmp%config%domain%ColumnIndex)         ,& ! in,    leaf maintenance respiration at 25C [umol CO2/m2/s]
              RespMaintRoot25C         => biochem_soa%param%RespMaintRoot25C(noahmp%config%domain%ColumnIndex)         ,& ! in,    root maintenance respiration at 25C [umol CO2/kgCH2O/s]
              RespMaintStem25C         => biochem_soa%param%RespMaintStem25C(noahmp%config%domain%ColumnIndex)         ,& ! in,    stem maintenance respiration at 25C [umol CO2/kgCH2O/s]
              RespMaintGrain25C        => biochem_soa%param%RespMaintGrain25C(noahmp%config%domain%ColumnIndex)        ,& ! in,    grain maintenance respiration at 25C [umol CO2/kgCH2O/s]
              GrowthRespFrac           => biochem_soa%param%GrowthRespFrac(noahmp%config%domain%ColumnIndex)           ,& ! in,    fraction of growth respiration
              CarbohydrFracToLeaf      => biochem_soa%param%CarbohydrFracToLeaf      ,& ! in,    fraction of carbohydrate flux to leaf
              CarbohydrFracToStem      => biochem_soa%param%CarbohydrFracToStem      ,& ! in,    fraction of carbohydrate flux to stem
              CarbohydrFracToRoot      => biochem_soa%param%CarbohydrFracToRoot      ,& ! in,    fraction of carbohydrate flux to root
              CarbohydrFracToGrain     => biochem_soa%param%CarbohydrFracToGrain     ,& ! in,    fraction of carbohydrate flux to grain
              TurnoverCoeffLeafCrop    => biochem_soa%param%TurnoverCoeffLeafCrop    ,& ! in,    leaf turnover coefficient [1/s] for crop
              TurnoverCoeffRootCrop    => biochem_soa%param%TurnoverCoeffRootCrop    ,& ! in,    root tunrover coefficient [1/s] for crop
              TurnoverCoeffStemCrop    => biochem_soa%param%TurnoverCoeffStemCrop    ,& ! in,    stem turnover coefficient [1/s] for crop
              TemperaureLeafFreeze     => biochem_soa%param%TemperaureLeafFreeze(noahmp%config%domain%ColumnIndex)     ,& ! in,    characteristic temperature for leaf freezing [K]
              LeafDeathWaterCoeffCrop  => biochem_soa%param%LeafDeathWaterCoeffCrop  ,& ! in,    coeficient for water leaf stress death [1/s] for crop
              LeafDeathTempCoeffCrop   => biochem_soa%param%LeafDeathTempCoeffCrop   ,& ! in,    coeficient for temperature leaf stress death [1/s] for crop
              CarbohydrLeafToGrain     => biochem_soa%param%CarbohydrLeafToGrain     ,& ! in,    fraction of carbohydrate translocation from leaf to grain
              CarbohydrStemToGrain     => biochem_soa%param%CarbohydrStemToGrain     ,& ! in,    fraction of carbohydrate translocation from stem to grain
              CarbohydrRootToGrain     => biochem_soa%param%CarbohydrRootToGrain     ,& ! in,    fraction of carbohydrate translocation from root to grain
              MicroRespCoeff           => biochem_soa%param%MicroRespCoeff(noahmp%config%domain%ColumnIndex)           ,& ! in,    microbial respiration parameter [umol CO2/kgC/s]
              LeafAreaPerBiomass       => biochem_soa%param%LeafAreaPerBiomass(noahmp%config%domain%ColumnIndex)       ,& ! in,    leaf area per living leaf biomass [m2/g]
              SoilWaterRootZone        => water_soa%state%SoilWaterRootZone(soa_icol_)          ,& ! in,    root zone soil water
              SoilWaterStress          => water_soa%state%SoilWaterStress(soa_icol_)            ,& ! in,    water stress coeficient (1.0 for wilting)
              PhotosynTotal            => biochem_soa%flux%PhotosynTotal(noahmp%config%domain%ColumnIndex)             ,& ! in,    total leaf photosynthesis [umol CO2/m2/s]
              NitrogenConcFoliage      => biochem_soa%state%NitrogenConcFoliage(noahmp%config%domain%ColumnIndex)      ,& ! in,    foliage nitrogen concentration [%]
              IndexPlanting            => biochem_soa%state%IndexPlanting(noahmp%config%domain%ColumnIndex)            ,& ! in,    Planting index
              PlantGrowStage           => biochem_soa%state%PlantGrowStage(noahmp%config%domain%ColumnIndex)           ,& ! in,    plant growing stage
              TemperatureSoilSnow      => energy_soa%state%TemperatureSoilSnow       ,& ! in,    snow and soil layer temperature [K]
              TemperatureCanopy        => energy_soa%state%TemperatureCanopy(soa_icol_)         ,& ! in,    vegetation temperature [K]
              LeafAreaIndex            => energy_soa%state%LeafAreaIndex(soa_icol_)             ,& ! inout, leaf area index
              StemAreaIndex            => energy_soa%state%StemAreaIndex(soa_icol_)             ,& ! inout, stem area index
              LeafMass                 => biochem_soa%state%LeafMass(noahmp%config%domain%ColumnIndex)                 ,& ! inout, leaf mass [gCH2O/m2]
              RootMass                 => biochem_soa%state%RootMass(noahmp%config%domain%ColumnIndex)                 ,& ! inout, mass of fine roots [gCH2O/m2]
              StemMass                 => biochem_soa%state%StemMass(noahmp%config%domain%ColumnIndex)                 ,& ! inout, stem mass [gCH2O/m2]
              CarbonMassDeepSoil       => biochem_soa%state%CarbonMassDeepSoil(noahmp%config%domain%ColumnIndex)       ,& ! inout, stable carbon in deep soil [gC/m2]
              CarbonMassShallowSoil    => biochem_soa%state%CarbonMassShallowSoil(noahmp%config%domain%ColumnIndex)    ,& ! inout, short-lived carbon in shallow soil [gC/m2]
              GrainMass                => biochem_soa%state%GrainMass(noahmp%config%domain%ColumnIndex)                ,& ! inout, mass of grain [gCH2O/m2]
              RespFacNitrogenFoliage   => biochem_soa%state%RespFacNitrogenFoliage(noahmp%config%domain%ColumnIndex)   ,& ! out,   foliage nitrogen adjustemt to respiration (<= 1)
              MicroRespFactorSoilWater => biochem_soa%state%MicroRespFactorSoilWater(noahmp%config%domain%ColumnIndex) ,& ! out,   soil water factor for microbial respiration
              MicroRespFactorSoilTemp  => biochem_soa%state%MicroRespFactorSoilTemp(noahmp%config%domain%ColumnIndex)  ,& ! out,   soil temperature factor for microbial respiration
              LeafMassMin              => biochem_soa%state%LeafMassMin(noahmp%config%domain%ColumnIndex)              ,& ! out,   minimum leaf mass [gCH2O/m2]
              StemMassMin              => biochem_soa%state%StemMassMin(noahmp%config%domain%ColumnIndex)              ,& ! out,   minimum stem mass [gCH2O/m2]
              StemAreaPerMass          => biochem_soa%state%StemAreaPerMass(noahmp%config%domain%ColumnIndex)          ,& ! out,   stem area per unit mass [m2/g]
              RespFacTemperature       => biochem_soa%state%RespFacTemperature(noahmp%config%domain%ColumnIndex)       ,& ! out,   temperature factor
              CarbonMassSoilTot        => biochem_soa%state%CarbonMassSoilTot(noahmp%config%domain%ColumnIndex)        ,& ! out,   total soil carbon [gC/m2]
              CarbonMassLiveTot        => biochem_soa%state%CarbonMassLiveTot(noahmp%config%domain%ColumnIndex)        ,& ! out,   total living carbon [gC/m2]
              CarbonAssim              => biochem_soa%flux%CarbonAssim(noahmp%config%domain%ColumnIndex)               ,& ! out,   carbon assimilated rate [gC/m2/s]
              CarbohydrAssim           => biochem_soa%flux%CarbohydrAssim(noahmp%config%domain%ColumnIndex)            ,& ! out,   carbohydrate assimilated rate [gCH2O/m2/s]
              TurnoverLeaf             => biochem_soa%flux%TurnoverLeaf(noahmp%config%domain%ColumnIndex)              ,& ! out,   leaf turnover rate [gCH2O/m2/s]
              TurnoverStem             => biochem_soa%flux%TurnoverStem(noahmp%config%domain%ColumnIndex)              ,& ! out,   stem turnover rate [gCH2O/m2/s]
              TurnoverRoot             => biochem_soa%flux%TurnoverRoot(noahmp%config%domain%ColumnIndex)              ,& ! out,   root carbon loss rate by turnover [gCH2O/m2/s]
              ConvLeafToGrain          => biochem_soa%flux%ConvLeafToGrain(noahmp%config%domain%ColumnIndex)           ,& ! out,   leaf to grain conversion [gCH2O/m2]
              ConvRootToGrain          => biochem_soa%flux%ConvRootToGrain(noahmp%config%domain%ColumnIndex)           ,& ! out,   root to grain conversion [gCH2O/m2]
              ConvStemToGrain          => biochem_soa%flux%ConvStemToGrain(noahmp%config%domain%ColumnIndex)           ,& ! out,   stem to grain conversion [gCH2O/m2]
              RespirationPlantTot      => biochem_soa%flux%RespirationPlantTot(noahmp%config%domain%ColumnIndex)       ,& ! out,   total plant respiration [gC/m2/s C]
              CarbonToAtmos            => biochem_soa%flux%CarbonToAtmos(noahmp%config%domain%ColumnIndex)             ,& ! out,   carbon flux to atmosphere [gC/m2/s]
              GrossPriProduction       => biochem_soa%flux%GrossPriProduction(noahmp%config%domain%ColumnIndex)        ,& ! out,   gross primary production [gC/m2/s]
              NetPriProductionTot      => biochem_soa%flux%NetPriProductionTot(noahmp%config%domain%ColumnIndex)       ,& ! out,   total net primary productivity [gC/m2/s]
              NetPriProductionLeaf     => biochem_soa%flux%NetPriProductionLeaf(noahmp%config%domain%ColumnIndex)      ,& ! out,   leaf net primary productivity [gCH2O/m2/s]
              NetPriProductionRoot     => biochem_soa%flux%NetPriProductionRoot(noahmp%config%domain%ColumnIndex)      ,& ! out,   root net primary productivity [gCH2O/m2/s]
              NetPriProductionStem     => biochem_soa%flux%NetPriProductionStem(noahmp%config%domain%ColumnIndex)      ,& ! out,   stem net primary productivity [gCH2O/m2/s]
              NetPriProductionGrain    => biochem_soa%flux%NetPriProductionGrain(noahmp%config%domain%ColumnIndex)     ,& ! out,   grain net primary productivity [gCH2O/m2/s]
              NetEcoExchange           => biochem_soa%flux%NetEcoExchange(noahmp%config%domain%ColumnIndex)            ,& ! out,   net ecosystem exchange [gCO2/m2/s]
              GrowthRespGrain          => biochem_soa%flux%GrowthRespGrain(noahmp%config%domain%ColumnIndex)           ,& ! out,   growth respiration rate for grain [gCH2O/m2/s]
              GrowthRespLeaf           => biochem_soa%flux%GrowthRespLeaf(noahmp%config%domain%ColumnIndex)            ,& ! out,   growth respiration rate for leaf [gCH2O/m2/s]
              GrowthRespRoot           => biochem_soa%flux%GrowthRespRoot(noahmp%config%domain%ColumnIndex)            ,& ! out,   growth respiration rate for root [gCH2O/m2/s]
              GrowthRespStem           => biochem_soa%flux%GrowthRespStem(noahmp%config%domain%ColumnIndex)            ,& ! out,   growth respiration rate for stem [gCH2O/m2/s]
              RespirationSoilOrg       => biochem_soa%flux%RespirationSoilOrg(noahmp%config%domain%ColumnIndex)        ,& ! out,   soil organic respiration rate [gC/m2/s]
              LeafMassMaxChg           => biochem_soa%flux%LeafMassMaxChg(noahmp%config%domain%ColumnIndex)            ,& ! out,   maximum leaf mass available to change [gCH2O/m2/s]
              StemMassMaxChg           => biochem_soa%flux%StemMassMaxChg(noahmp%config%domain%ColumnIndex)            ,& ! out,   maximum steam  mass available to change [gCH2O/m2/s]
              RespirationLeaf          => biochem_soa%flux%RespirationLeaf(noahmp%config%domain%ColumnIndex)           ,& ! out,   leaf respiration rate [umol CO2/m2/s]
              RespirationStem          => biochem_soa%flux%RespirationStem(noahmp%config%domain%ColumnIndex)           ,& ! out,   stem respiration rate [gCH2O/m2/s]
              RespirationLeafMaint     => biochem_soa%flux%RespirationLeafMaint(noahmp%config%domain%ColumnIndex)      ,& ! out,   leaf maintenance respiration rate [gCH2O/m2/s]
              RespirationRoot          => biochem_soa%flux%RespirationRoot(noahmp%config%domain%ColumnIndex)           ,& ! out,   fine root respiration rate [gCH2O/m2/s]
              RespirationSoil          => biochem_soa%flux%RespirationSoil(noahmp%config%domain%ColumnIndex)           ,& ! out,   soil respiration rate [gCH2O/m2/s]
              RespirationGrain         => biochem_soa%flux%RespirationGrain(noahmp%config%domain%ColumnIndex)          ,& ! out,   grain respiration rate [gCH2O/m2/s]
              DeathLeaf                => biochem_soa%flux%DeathLeaf(noahmp%config%domain%ColumnIndex)                 ,& ! out,   death rate of leaf mass [gCH2O/m2/s]
              CarbonDecayToStable      => biochem_soa%flux%CarbonDecayToStable(noahmp%config%domain%ColumnIndex)        & ! out,   decay rate of fast carbon to slow carbon [gCH2O/m2/s]
             )
!----------------------------------------------------------------------

    ! initialization
    StemAreaPerMass = 3.0 * 0.001         ! m2/kg -->m2/g
    LeafMassMin     = LeafAreaIndexMin / 0.035
    StemMassMin     = StemAreaIndexMin / StemAreaPerMass

    !!! carbon assimilation starts
    ! 1 mole -> 12 g carbon or 44 g CO2 or 30 g CH20
    CarbonAssim     = PhotosynTotal * 12.0e-6   !*IndexPlanting   !umol co2 /m2/ s -> g/m2/s C
    CarbohydrAssim  = PhotosynTotal * 30.0e-6   !*IndexPlanting   !umol co2 /m2/ s -> g/m2/s CH2O

    ! mainteinance respiration
    RespFacNitrogenFoliage = min(NitrogenConcFoliage / max(1.0e-06, NitrogenConcFoliageMax), 1.0)
    RespFacTemperature     = RespMaintQ10**((TemperatureCanopy - 298.16) / 10.0)
    RespirationLeaf        = RespMaintLeaf25C * RespFacTemperature * RespFacNitrogenFoliage * &
                             LeafAreaIndex * (1.0 - SoilWaterStress)                                       ! umolCO2/m2/s
    RespirationLeafMaint   = min((LeafMass - LeafMassMin) / MainTimeStep, RespirationLeaf*30.0e-6)         ! gCH2O/m2/s
    RespirationRoot        = RespMaintRoot25C * (RootMass * 1.0e-3) * RespFacTemperature * 30.0e-6         ! gCH2O/m2/s
    RespirationStem        = RespMaintStem25C * (StemMass * 1.0e-3) * RespFacTemperature * 30.0e-6         ! gCH2O/m2/s
    RespirationGrain       = RespMaintGrain25C * (GrainMass * 1.0e-3) * RespFacTemperature * 30.0e-6       ! gCH2O/m2/s

    ! calculate growth respiration for leaf, root and grain
    GrowthRespLeaf  = max(0.0, GrowthRespFrac * (CarbohydrFracToLeaf(soa_icol_, PlantGrowStage)*CarbohydrAssim - RespirationLeafMaint))  ! gCH2O/m2/s
    GrowthRespStem  = max(0.0, GrowthRespFrac * (CarbohydrFracToStem(soa_icol_, PlantGrowStage)*CarbohydrAssim - RespirationStem))       ! gCH2O/m2/s
    GrowthRespRoot  = max(0.0, GrowthRespFrac * (CarbohydrFracToRoot(soa_icol_, PlantGrowStage)*CarbohydrAssim - RespirationRoot))       ! gCH2O/m2/s
    GrowthRespGrain = max(0.0, GrowthRespFrac * (CarbohydrFracToGrain(soa_icol_, PlantGrowStage)*CarbohydrAssim - RespirationGrain))     ! gCH2O/m2/s

    ! leaf turnover, stem turnover, root turnover and leaf death caused by soil water and soil temperature stress
    TurnoverLeaf    = TurnoverCoeffLeafCrop(soa_icol_, PlantGrowStage) * 1.0e-6 * LeafMass     ! gCH2O/m2/s
    TurnoverRoot    = TurnoverCoeffRootCrop(soa_icol_, PlantGrowStage) * 1.0e-6 * RootMass     ! gCH2O/m2/s
    TurnoverStem    = TurnoverCoeffStemCrop(soa_icol_, PlantGrowStage) * 1.0e-6 * StemMass     ! gCH2O/m2/s
    DeathCoeffTemp  = exp(-0.3 * max(0.0, TemperatureCanopy-TemperaureLeafFreeze)) * (LeafMass/120.0)
    DeathCoeffWater = exp((SoilWaterStress - 1.0) * WaterStressCoeff)
    DeathLeaf       = LeafMass * 1.0e-6 * (LeafDeathWaterCoeffCrop(soa_icol_, PlantGrowStage) * DeathCoeffWater + &
                                           LeafDeathTempCoeffCrop(soa_icol_, PlantGrowStage) * DeathCoeffTemp)      ! gCH2O/m2/s

    ! Allocation of CarbohydrAssim to leaf, stem, root and grain at each growth stage
    !NetPriProdLeafAdd = max(0.0, CarbohydrFracToLeaf(soa_icol_, PlantGrowStage)*CarbohydrAssim - GrowthRespLeaf - RespirationLeafMaint) ! gCH2O/m2/s
    NetPriProdLeafAdd = CarbohydrFracToLeaf(soa_icol_, PlantGrowStage)*CarbohydrAssim - GrowthRespLeaf - RespirationLeafMaint            ! gCH2O/m2/s
    !NetPriProdStemAdd = max(0.0, CarbohydrFracToStem(soa_icol_, PlantGrowStage)*CarbohydrAssim - GrowthRespStem - RespirationStem)      ! gCH2O/m2/s
    NetPriProdStemAdd = CarbohydrFracToStem(soa_icol_, PlantGrowStage)*CarbohydrAssim - GrowthRespStem - RespirationStem                 ! gCH2O/m2/s
    
    ! avoid reducing leaf mass below its minimum value but conserve mass
    LeafMassMaxChg = (LeafMass - LeafMassMin) / MainTimeStep                         ! gCH2O/m2/s
    StemMassMaxChg = (StemMass - StemMassMin) / MainTimeStep                         ! gCH2O/m2/s
    TurnoverLeaf   = min(TurnoverLeaf, LeafMassMaxChg+NetPriProdLeafAdd)             ! gCH2O/m2/s
    TurnoverStem   = min(TurnoverStem, StemMassMaxChg+NetPriProdStemAdd)             ! gCH2O/m2/s
    DeathLeaf      = min(DeathLeaf, LeafMassMaxChg+NetPriProdLeafAdd-TurnoverLeaf)   ! gCH2O/m2/s

    ! net primary productivities
    !NetPriProductionLeaf  = max(NetPriProdLeafAdd, -LeafMassMaxChg)    ! gCH2O/m2/s
    NetPriProductionLeaf  = NetPriProdLeafAdd                           ! gCH2O/m2/s
    !NetPriProductionStem  = max(NetPriProdStemAdd, -StemMassMaxChg)    ! gCH2O/m2/s
    NetPriProductionStem  = NetPriProdStemAdd                           ! gCH2O/m2/s
    NetPriProductionRoot  = CarbohydrFracToRoot(soa_icol_, PlantGrowStage) * CarbohydrAssim - RespirationRoot - GrowthRespRoot     ! gCH2O/m2/s
    NetPriProductionGrain = CarbohydrFracToGrain(soa_icol_, PlantGrowStage) * CarbohydrAssim - RespirationGrain - GrowthRespGrain  ! gCH2O/m2/s

    ! masses of plant components
    LeafMass           = LeafMass + (NetPriProductionLeaf - TurnoverLeaf - DeathLeaf) * MainTimeStep ! gCH2O/m2
    StemMass           = StemMass + (NetPriProductionStem - TurnoverStem) * MainTimeStep             ! gCH2O/m2
    RootMass           = RootMass + (NetPriProductionRoot - TurnoverRoot) * MainTimeStep             ! gCH2O/m2
    GrainMass          = GrainMass + NetPriProductionGrain * MainTimeStep                            ! gCH2O/m2
    GrossPriProduction = CarbohydrAssim * 0.4    ! gC/m2/s  0.4=12/30, CH20 to C

    ! carbon convert to grain ! Zhe Zhang 2020-07-13
    ConvLeafToGrain = 0.0
    ConvStemToGrain = 0.0
    ConvRootToGrain = 0.0
    ConvLeafToGrain = LeafMass * (CarbohydrLeafToGrain(soa_icol_, PlantGrowStage) * MainTimeStep / 3600.0)      ! gCH2O/m2
    ConvStemToGrain = StemMass * (CarbohydrStemToGrain(soa_icol_, PlantGrowStage) * MainTimeStep / 3600.0)      ! gCH2O/m2
    ConvRootToGrain = RootMass * (CarbohydrRootToGrain(soa_icol_, PlantGrowStage) * MainTimeStep / 3600.0)      ! gCH2O/m2
    LeafMass        = LeafMass - ConvLeafToGrain                                                     ! gCH2O/m2
    StemMass        = StemMass - ConvStemToGrain                                                     ! gCH2O/m2
    RootMass        = RootMass - ConvRootToGrain                                                     ! gCH2O/m2
    GrainMass       = GrainMass + ConvStemToGrain + ConvRootToGrain + ConvLeafToGrain                ! gCH2O/m2
    !if ( PlantGrowStage==6 ) then
    !   ConvStemToGrain = StemMass * (0.00005 * MainTimeStep / 3600.0)    ! gCH2O/m2
    !   StemMass        = StemMass - ConvStemToGrain                      ! gCH2O/m2
    !   ConvRootToGrain = RootMass * (0.0005 * MainTimeStep / 3600.0)     ! gCH2O/m2
    !   RootMass        = RootMass - ConvRootToGrain                      ! gCH2O/m2
    !   GrainMass       = GrainMass + ConvStemToGrain + ConvRootToGrain   ! gCH2O/m2
    !endif
    
    if ( RootMass < 0.0 ) then
       TurnoverRoot = NetPriProductionRoot
       RootMass     = 0.0
    endif
    if ( GrainMass < 0.0 ) then
       GrainMass    = 0.0
    endif

    ! soil carbon budgets
    !if ( (PlantGrowStage == 1) .or. (PlantGrowStage == 2) .or. (PlantGrowStage == 8) ) then
    !   CarbonMassShallowSoil = 1000
    !else
    CarbonMassShallowSoil = CarbonMassShallowSoil + &
                            (TurnoverRoot+TurnoverLeaf+TurnoverStem+DeathLeaf) * MainTimeStep * 0.4  ! 0.4: gCH2O/m2 -> gC/m2 
    !endif
    MicroRespFactorSoilTemp  = 2.0**((TemperatureSoilSnow(soa_icol_, 1) - 283.16) / 10.0)
    MicroRespFactorSoilWater = SoilWaterRootZone / (0.20 + SoilWaterRootZone) * 0.23 / (0.23 + SoilWaterRootZone)
    RespirationSoil          = MicroRespFactorSoilWater * MicroRespFactorSoilTemp * &
                               MicroRespCoeff * max(0.0, CarbonMassShallowSoil*1.0e-3) * 30.0e-6     ! gCH2O/m2/s
    CarbonDecayToStable      = 0.1 * RespirationSoil                                                 ! gCH2O/m2/s
    CarbonMassShallowSoil    = CarbonMassShallowSoil - (RespirationSoil + CarbonDecayToStable) * MainTimeStep * 0.4    ! 0.4: gCH2O/m2 -> gC/m2
    CarbonMassDeepSoil       = CarbonMassDeepSoil + CarbonDecayToStable * MainTimeStep * 0.4                           ! 0.4: gCH2O/m2 -> gC/m2
 
    !  total carbon flux
    CarbonToAtmos  = - CarbonAssim + (RespirationLeafMaint + RespirationRoot + RespirationStem + RespirationGrain + &
                       0.9*RespirationSoil + GrowthRespLeaf + GrowthRespRoot + GrowthRespStem + GrowthRespGrain) * 0.4 ! gC/m2/s 0.4=12/30, CH20 to C

    ! for outputs
    NetPriProductionTot = (NetPriProductionLeaf + NetPriProductionStem + &
                           NetPriProductionRoot + NetPriProductionGrain) * 0.4                              ! gC/m2/s  0.4=12/30, CH20 to C 
    RespirationPlantTot = (RespirationRoot + RespirationGrain + RespirationLeafMaint + RespirationStem + &
                           GrowthRespLeaf + GrowthRespRoot + GrowthRespGrain + GrowthRespStem) * 0.4        ! gC/m2/s  0.4=12/30, CH20 to C
    RespirationSoilOrg  = 0.9 * RespirationSoil * 0.4                                                       ! gC/m2/s  0.4=12/30, CH20 to C
    NetEcoExchange      = (RespirationPlantTot + RespirationSoilOrg - GrossPriProduction) * 44.0 / 12.0     ! gCO2/m2/s
    CarbonMassSoilTot   = CarbonMassShallowSoil + CarbonMassDeepSoil                                        ! gC/m2
    CarbonMassLiveTot   = (LeafMass + RootMass + StemMass + GrainMass) * 0.4                                ! gC/m2 0.4=12/30, CH20 to C
 
    ! leaf area index and stem area index
    LeafAreaIndex = max(LeafMass*LeafAreaPerBiomass, LeafAreaIndexMin)
    StemAreaIndex = max(StemMass*StemAreaPerMass, StemAreaIndexMin)
   
    ! After harversting
    !if ( PlantGrowStage == 8 ) then
    !   LeafMass  = 0.62
    !   StemMass  = 0.0
    !   GrainMass = 0.0
    !endif

    !if ( (PlantGrowStage == 1) .or. (PlantGrowStage == 2) .or. (PlantGrowStage == 8) ) then
    if ( (PlantGrowStage == 8) .and. &
         ((GrainMass > 0) .or. (LeafMass > 0) .or. (StemMass > 0) .or. (RootMass > 0)) ) then
       LeafAreaIndex = 0.05
       StemAreaIndex = 0.05
       LeafMass      = LeafMassMin
       StemMass      = StemMassMin
       RootMass      = 0.0
       GrainMass     = 0.0
    endif 
        
    end associate

  end subroutine CarbonFluxCrop

end module NoahmpGpuCarbonFluxCropMod
