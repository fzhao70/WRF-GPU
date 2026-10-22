module NoahmpGpuCarbonFluxNatureVegMod

!!! Main Carbon assimilation for natural/generic vegetation
!!! based on RE Dickinson et al.(1998), modifed by Guo-Yue Niu, 2004

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa
        
  implicit none
        
contains

  subroutine CarbonFluxNatureVeg(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: CO2FLUX
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath & refactor team (He et al. 2023)
! -------------------------------------------------------------------------
        
    implicit none
        
    type(noahmp_type), intent(inout) :: noahmp

! local variables
    real(kind=kind_noahmp)           :: DeathCoeffTemp       ! temperature stress death coefficient
    real(kind=kind_noahmp)           :: DeathCoeffWater      ! water stress death coefficient
    real(kind=kind_noahmp)           :: NetPriProdLeafAdd    ! leaf assimil after resp. losses removed [gC/m2/s] 
    real(kind=kind_noahmp)           :: NetPriProdStemAdd    ! stem assimil after resp. losses removed [gC/m2/s]
    real(kind=kind_noahmp)           :: RespTmp, Temp0       ! temperary vars for function below
    integer :: soa_icol_
    RespTmp(Temp0) = exp(0.08 * (Temp0 - 298.16))            ! Respiration as a function of temperature

!------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                           &
              VegType                  => config_soa%domain%VegType(soa_icol_)                  ,& ! in,    vegetation type
              MainTimeStep             => config_soa%domain%MainTimeStep(soa_icol_)             ,& ! in,    main noahmp timestep [s]
              IndexEBLForest           => config_soa%domain%IndexEBLForest(soa_icol_)           ,& ! in,    flag for Evergreen Broadleaf Forest
              WoodToRootRatio          => biochem_soa%param%WoodToRootRatio(noahmp%config%domain%ColumnIndex)          ,& ! in,    wood to root ratio
              TurnoverCoeffLeafVeg     => biochem_soa%param%TurnoverCoeffLeafVeg(noahmp%config%domain%ColumnIndex)     ,& ! in,    leaf turnover coefficient [1/s] for generic vegetation
              TemperaureLeafFreeze     => biochem_soa%param%TemperaureLeafFreeze(noahmp%config%domain%ColumnIndex)     ,& ! in,    characteristic temperature for leaf freezing [K]
              LeafDeathWaterCoeffVeg   => biochem_soa%param%LeafDeathWaterCoeffVeg(noahmp%config%domain%ColumnIndex)   ,& ! in,    coeficient for leaf water stress death [1/s] for generic veg
              LeafDeathTempCoeffVeg    => biochem_soa%param%LeafDeathTempCoeffVeg(noahmp%config%domain%ColumnIndex)    ,& ! in,    coeficient for leaf temp. stress death [1/s] for generic veg
              GrowthRespFrac           => biochem_soa%param%GrowthRespFrac(noahmp%config%domain%ColumnIndex)           ,& ! in,    fraction of growth respiration
              TemperatureMinPhotosyn   => biochem_soa%param%TemperatureMinPhotosyn(noahmp%config%domain%ColumnIndex)   ,& ! in,    minimum temperature for photosynthesis [K]
              MicroRespCoeff           => biochem_soa%param%MicroRespCoeff(noahmp%config%domain%ColumnIndex)           ,& ! in,    microbial respiration parameter [umol CO2/kgC/s]
              NitrogenConcFoliageMax   => biochem_soa%param%NitrogenConcFoliageMax(noahmp%config%domain%ColumnIndex)   ,& ! in,    foliage nitrogen concentration when f(n)=1 (%)
              RespMaintQ10             => biochem_soa%param%RespMaintQ10(noahmp%config%domain%ColumnIndex)             ,& ! in,    q10 for maintenance respiration
              RespMaintLeaf25C         => biochem_soa%param%RespMaintLeaf25C(noahmp%config%domain%ColumnIndex)         ,& ! in,    leaf maintenance respiration at 25c [umol CO2/m2/s]
              RespMaintRoot25C         => biochem_soa%param%RespMaintRoot25C(noahmp%config%domain%ColumnIndex)         ,& ! in,    root maintenance respiration at 25c [umol CO2/kgC/s]
              RespMaintStem25C         => biochem_soa%param%RespMaintStem25C(noahmp%config%domain%ColumnIndex)         ,& ! in,    stem maintenance respiration at 25c [umol CO2/kgC/s]
              WoodPoolIndex            => biochem_soa%param%WoodPoolIndex(noahmp%config%domain%ColumnIndex)            ,& ! in,    wood pool index (0~1) depending on woody or not
              TurnoverCoeffRootVeg     => biochem_soa%param%TurnoverCoeffRootVeg(noahmp%config%domain%ColumnIndex)     ,& ! in,    root turnover coefficient [1/s] for generic vegetation
              WoodRespCoeff            => biochem_soa%param%WoodRespCoeff(noahmp%config%domain%ColumnIndex)            ,& ! in,    wood respiration coeficient [1/s]
              WoodAllocFac             => biochem_soa%param%WoodAllocFac(noahmp%config%domain%ColumnIndex)             ,& ! in,    parameter for present wood allocation
              WaterStressCoeff         => biochem_soa%param%WaterStressCoeff(noahmp%config%domain%ColumnIndex)         ,& ! in,    water stress coeficient
              LeafAreaIndexMin         => biochem_soa%param%LeafAreaIndexMin(noahmp%config%domain%ColumnIndex)         ,& ! in,    minimum leaf area index [m2/m2]
              StemAreaIndexMin         => biochem_soa%param%StemAreaIndexMin(noahmp%config%domain%ColumnIndex)         ,& ! in,    minimum stem area index [m2/m2]
              IndexGrowSeason          => biochem_soa%state%IndexGrowSeason(noahmp%config%domain%ColumnIndex)          ,& ! in,    growing season index (0=off, 1=on)
              NitrogenConcFoliage      => biochem_soa%state%NitrogenConcFoliage(noahmp%config%domain%ColumnIndex)      ,& ! in,    foliage nitrogen concentration [%]
              LeafAreaPerMass          => biochem_soa%state%LeafAreaPerMass(noahmp%config%domain%ColumnIndex)          ,& ! in,    leaf area per unit mass [m2/g]
              PhotosynTotal            => biochem_soa%flux%PhotosynTotal(noahmp%config%domain%ColumnIndex)             ,& ! in,    total leaf photosynthesis [umolCO2/m2/s]
              SoilWaterRootZone        => water_soa%state%SoilWaterRootZone(soa_icol_)          ,& ! in,    root zone soil water
              SoilWaterStress          => water_soa%state%SoilWaterStress(soa_icol_)            ,& ! in,    water stress coeficient (1.0 for wilting)
              TemperatureSoilSnow      => energy_soa%state%TemperatureSoilSnow       ,& ! in,    snow and soil layer temperature [K]
              TemperatureCanopy        => energy_soa%state%TemperatureCanopy(soa_icol_)         ,& ! in,    vegetation temperature [K]
              LeafAreaIndex            => energy_soa%state%LeafAreaIndex(soa_icol_)             ,& ! inout, leaf area index
              StemAreaIndex            => energy_soa%state%StemAreaIndex(soa_icol_)             ,& ! inout, stem area index
              LeafMass                 => biochem_soa%state%LeafMass(noahmp%config%domain%ColumnIndex)                 ,& ! inout, leaf mass [gC/m2]
              RootMass                 => biochem_soa%state%RootMass(noahmp%config%domain%ColumnIndex)                 ,& ! inout, mass of fine roots [gC/m2]
              StemMass                 => biochem_soa%state%StemMass(noahmp%config%domain%ColumnIndex)                 ,& ! inout, stem mass [gC/m2]
              WoodMass                 => biochem_soa%state%WoodMass(noahmp%config%domain%ColumnIndex)                 ,& ! inout, mass of wood (incl. woody roots) [gC/m2]
              CarbonMassDeepSoil       => biochem_soa%state%CarbonMassDeepSoil(noahmp%config%domain%ColumnIndex)       ,& ! inout, stable carbon in deep soil [gC/m2]
              CarbonMassShallowSoil    => biochem_soa%state%CarbonMassShallowSoil(noahmp%config%domain%ColumnIndex)    ,& ! inout, short-lived carbon in shallow soil [gC/m2]
              CarbonMassSoilTot        => biochem_soa%state%CarbonMassSoilTot(noahmp%config%domain%ColumnIndex)        ,& ! out,   total soil carbon [gC/m2]
              CarbonMassLiveTot        => biochem_soa%state%CarbonMassLiveTot(noahmp%config%domain%ColumnIndex)        ,& ! out,   total living carbon ([gC/m2]
              LeafMassMin              => biochem_soa%state%LeafMassMin(noahmp%config%domain%ColumnIndex)              ,& ! out,   minimum leaf mass [gC/m2]
              CarbonFracToLeaf         => biochem_soa%state%CarbonFracToLeaf(noahmp%config%domain%ColumnIndex)         ,& ! out,   fraction of carbon allocated to leaves
              WoodCarbonFrac           => biochem_soa%state%WoodCarbonFrac(noahmp%config%domain%ColumnIndex)           ,& ! out,   calculated wood to root ratio
              CarbonFracToWoodRoot     => biochem_soa%state%CarbonFracToWoodRoot(noahmp%config%domain%ColumnIndex)     ,& ! out,   fraction of carbon to root and wood
              CarbonFracToRoot         => biochem_soa%state%CarbonFracToRoot(noahmp%config%domain%ColumnIndex)         ,& ! out,   fraction of carbon flux to roots
              CarbonFracToWood         => biochem_soa%state%CarbonFracToWood(noahmp%config%domain%ColumnIndex)         ,& ! out,   fraction of carbon flux to wood
              CarbonFracToStem         => biochem_soa%state%CarbonFracToStem(noahmp%config%domain%ColumnIndex)         ,& ! out,   fraction of carbon flux to stem
              MicroRespFactorSoilWater => biochem_soa%state%MicroRespFactorSoilWater(noahmp%config%domain%ColumnIndex) ,& ! out,   soil water factor for microbial respiration
              MicroRespFactorSoilTemp  => biochem_soa%state%MicroRespFactorSoilTemp(noahmp%config%domain%ColumnIndex)  ,& ! out,   soil temperature factor for microbial respiration
              RespFacNitrogenFoliage   => biochem_soa%state%RespFacNitrogenFoliage(noahmp%config%domain%ColumnIndex)   ,& ! out,   foliage nitrogen adjustemt to respiration (<= 1)
              RespFacTemperature       => biochem_soa%state%RespFacTemperature(noahmp%config%domain%ColumnIndex)       ,& ! out,   temperature factor
              RespReductionFac         => biochem_soa%state%RespReductionFac(noahmp%config%domain%ColumnIndex)         ,& ! out,   respiration reduction factor (<= 1)
              StemMassMin              => biochem_soa%state%StemMassMin(noahmp%config%domain%ColumnIndex)              ,& ! out,   minimum stem mass [gC/m2]
              StemAreaPerMass          => biochem_soa%state%StemAreaPerMass(noahmp%config%domain%ColumnIndex)          ,& ! out,   stem area per unit mass [m2/g]
              CarbonAssim              => biochem_soa%flux%CarbonAssim(noahmp%config%domain%ColumnIndex)               ,& ! out,   carbon assimilated rate [gC/m2/s]
              GrossPriProduction       => biochem_soa%flux%GrossPriProduction(noahmp%config%domain%ColumnIndex)        ,& ! out,   gross primary production [gC/m2/s]
              NetPriProductionTot      => biochem_soa%flux%NetPriProductionTot(noahmp%config%domain%ColumnIndex)       ,& ! out,   total net primary productivity [gC/m2/s]
              NetEcoExchange           => biochem_soa%flux%NetEcoExchange(noahmp%config%domain%ColumnIndex)            ,& ! out,   net ecosystem exchange [gCO2/m2/s]
              RespirationPlantTot      => biochem_soa%flux%RespirationPlantTot(noahmp%config%domain%ColumnIndex)       ,& ! out,   total plant respiration [gC/m2/s]
              RespirationSoilOrg       => biochem_soa%flux%RespirationSoilOrg(noahmp%config%domain%ColumnIndex)        ,& ! out,   soil organic respiration [gC/m2/s]
              CarbonToAtmos            => biochem_soa%flux%CarbonToAtmos(noahmp%config%domain%ColumnIndex)             ,& ! out,   carbon flux to atmosphere [gC/m2/s]
              NetPriProductionLeaf     => biochem_soa%flux%NetPriProductionLeaf(noahmp%config%domain%ColumnIndex)      ,& ! out,   leaf net primary productivity [gC/m2/s]
              NetPriProductionRoot     => biochem_soa%flux%NetPriProductionRoot(noahmp%config%domain%ColumnIndex)      ,& ! out,   root net primary productivity [gC/m2/s]
              NetPriProductionWood     => biochem_soa%flux%NetPriProductionWood(noahmp%config%domain%ColumnIndex)      ,& ! out,   wood net primary productivity [gC/m2/s]
              NetPriProductionStem     => biochem_soa%flux%NetPriProductionStem(noahmp%config%domain%ColumnIndex)      ,& ! out,   stem net primary productivity [gC/m2/s]
              GrowthRespLeaf           => biochem_soa%flux%GrowthRespLeaf(noahmp%config%domain%ColumnIndex)            ,& ! out,   growth respiration rate for leaf [gC/m2/s]
              GrowthRespRoot           => biochem_soa%flux%GrowthRespRoot(noahmp%config%domain%ColumnIndex)            ,& ! out,   growth respiration rate for root [gC/m2/s]
              GrowthRespWood           => biochem_soa%flux%GrowthRespWood(noahmp%config%domain%ColumnIndex)            ,& ! out,   growth respiration rate for wood [gC/m2/s]
              GrowthRespStem           => biochem_soa%flux%GrowthRespStem(noahmp%config%domain%ColumnIndex)            ,& ! out,   growth respiration rate for stem [gC/m2/s]
              LeafMassMaxChg           => biochem_soa%flux%LeafMassMaxChg(noahmp%config%domain%ColumnIndex)            ,& ! out,   maximum leaf mass available to change [gC/m2/s]
              CarbonDecayToStable      => biochem_soa%flux%CarbonDecayToStable(noahmp%config%domain%ColumnIndex)       ,& ! out,   decay rate of fast carbon to slow carbon [gC/m2/s]
              RespirationLeaf          => biochem_soa%flux%RespirationLeaf(noahmp%config%domain%ColumnIndex)           ,& ! out,   leaf respiration rate [umol CO2/m2/s]
              RespirationStem          => biochem_soa%flux%RespirationStem(noahmp%config%domain%ColumnIndex)           ,& ! out,   stem respiration rate [gC/m2/s]
              RespirationWood          => biochem_soa%flux%RespirationWood(noahmp%config%domain%ColumnIndex)           ,& ! out,   wood respiration rate [gC/m2/s]
              RespirationLeafMaint     => biochem_soa%flux%RespirationLeafMaint(noahmp%config%domain%ColumnIndex)      ,& ! out,   leaf maintenance respiration rate [gC/m2/s]
              RespirationRoot          => biochem_soa%flux%RespirationRoot(noahmp%config%domain%ColumnIndex)           ,& ! out,   fine root respiration rate [gC/m2/s]
              RespirationSoil          => biochem_soa%flux%RespirationSoil(noahmp%config%domain%ColumnIndex)           ,& ! out,   soil respiration rate [gC/m2/s]
              DeathLeaf                => biochem_soa%flux%DeathLeaf(noahmp%config%domain%ColumnIndex)                 ,& ! out,   death rate of leaf mass [gC/m2/s]
              DeathStem                => biochem_soa%flux%DeathStem(noahmp%config%domain%ColumnIndex)                 ,& ! out,   death rate of stem mass [gC/m2/s]
              TurnoverLeaf             => biochem_soa%flux%TurnoverLeaf(noahmp%config%domain%ColumnIndex)              ,& ! out,   leaf turnover rate [gC/m2/s]
              TurnoverStem             => biochem_soa%flux%TurnoverStem(noahmp%config%domain%ColumnIndex)              ,& ! out,   stem turnover rate [gC/m2/s]
              TurnoverWood             => biochem_soa%flux%TurnoverWood(noahmp%config%domain%ColumnIndex)              ,& ! out,   wood turnover rate [gC/m2/s]
              TurnoverRoot             => biochem_soa%flux%TurnoverRoot(noahmp%config%domain%ColumnIndex)              ,& ! out,   root turnover rate [gC/m2/s]
              StemMassMaxChg           => biochem_soa%flux%StemMassMaxChg(noahmp%config%domain%ColumnIndex)             & ! out,   maximum steam mass available to change [gC/m2/s]
             )
!-----------------------------------------------------------------------

    ! initialization
    StemAreaPerMass = 3.0 * 0.001      ! m2/kg -->m2/g
    LeafMassMin     = LeafAreaIndexMin / LeafAreaPerMass   ! gC/m2
    StemMassMin     = StemAreaIndexMin / StemAreaPerMass   ! gC/m2
        
    ! respiration
    if ( IndexGrowSeason == 0.0 ) then
       RespReductionFac = 0.5
    else
       RespReductionFac = 1.0
    endif             
    RespFacNitrogenFoliage = min(NitrogenConcFoliage / max(1.0e-06,NitrogenConcFoliageMax), 1.0)
    RespFacTemperature     = RespMaintQ10**((TemperatureCanopy - 298.16) / 10.0)
    RespirationLeaf        = RespMaintLeaf25C * RespFacTemperature * RespFacNitrogenFoliage * &
                             LeafAreaIndex * RespReductionFac * (1.0 - SoilWaterStress)                               ! umol CO2/m2/s
    RespirationLeafMaint   = min((LeafMass-LeafMassMin)/MainTimeStep, RespirationLeaf*12.0e-6)                        ! gC/m2/s
    RespirationRoot        = RespMaintRoot25C * (RootMass*1.0e-3) * RespFacTemperature * RespReductionFac * 12.0e-6   ! gC/m2/s
    RespirationStem        = RespMaintStem25C * ((StemMass-StemMassMin) * 1.0e-3) * &
                             RespFacTemperature * RespReductionFac * 12.0e-6                                          ! gC/m2/s
    RespirationWood        = WoodRespCoeff * RespTmp(TemperatureCanopy) * WoodMass * WoodPoolIndex                    ! gC/m2/s
    
    !!! carbon assimilation start
    ! 1 mole -> 12 g carbon or 44 g CO2; 1 umol -> 12.e-6 g carbon;   
    CarbonAssim = PhotosynTotal * 12.0e-6      ! umol CO2/m2/s -> gC/m2/s

    ! fraction of carbon into leaf versus nonleaf
    CarbonFracToLeaf     = exp(0.01 * (1.0 - exp(0.75*LeafAreaIndex)) * LeafAreaIndex)
    if ( VegType == IndexEBLForest ) CarbonFracToLeaf = exp(0.01 * (1.0 - exp(0.50*LeafAreaIndex)) * LeafAreaIndex)
    CarbonFracToWoodRoot = 1.0 - CarbonFracToLeaf
    CarbonFracToStem     = LeafAreaIndex / 10.0 * CarbonFracToLeaf
    CarbonFracToLeaf     = CarbonFracToLeaf - CarbonFracToStem
      
    !  fraction of carbon into wood versus root 
    if ( WoodMass > 1.0e-6 ) then
       WoodCarbonFrac = (1.0 - exp(-WoodAllocFac * (WoodToRootRatio*RootMass/WoodMass)) / WoodAllocFac) * WoodPoolIndex
    else
       WoodCarbonFrac = WoodPoolIndex
    endif   
    CarbonFracToRoot  = CarbonFracToWoodRoot * (1.0 - WoodCarbonFrac)
    CarbonFracToWood  = CarbonFracToWoodRoot * WoodCarbonFrac

    ! leaf and root turnover per time step  
    TurnoverLeaf = TurnoverCoeffLeafVeg * 5.0e-7 * LeafMass   ! gC/m2/s
    TurnoverStem = TurnoverCoeffLeafVeg * 5.0e-7 * StemMass   ! gC/m2/s
    TurnoverRoot = TurnoverCoeffRootVeg * RootMass            ! gC/m2/s
    TurnoverWood = 9.5e-10 * WoodMass                         ! gC/m2/s
       
    ! seasonal leaf die rate dependent on temp and water stress
    ! water stress is set to 1 at permanent wilting point      
    DeathCoeffTemp  = exp(-0.3 * max(0.0, TemperatureCanopy-TemperaureLeafFreeze)) * (LeafMass / 120.0) 
    DeathCoeffWater = exp((SoilWaterStress - 1.0) * WaterStressCoeff)
    DeathLeaf       = LeafMass * 1.0e-6 * (LeafDeathWaterCoeffVeg * DeathCoeffWater + LeafDeathTempCoeffVeg * DeathCoeffTemp)  ! gC/m2/s
    DeathStem       = StemMass * 1.0e-6 * (LeafDeathWaterCoeffVeg * DeathCoeffWater + LeafDeathTempCoeffVeg * DeathCoeffTemp)  ! gC/m2/s
     
    ! calculate growth respiration for leaf, root and wood 
    GrowthRespLeaf = max(0.0, GrowthRespFrac * (CarbonFracToLeaf*CarbonAssim - RespirationLeafMaint))  ! gC/m2/s
    GrowthRespStem = max(0.0, GrowthRespFrac * (CarbonFracToStem*CarbonAssim - RespirationStem))       ! gC/m2/s
    GrowthRespRoot = max(0.0, GrowthRespFrac * (CarbonFracToRoot*CarbonAssim - RespirationRoot))       ! gC/m2/s
    GrowthRespWood = max(0.0, GrowthRespFrac * (CarbonFracToWood*CarbonAssim - RespirationWood))       ! gC/m2/s
        
    ! Impose lower T limit for photosynthesis
    NetPriProdLeafAdd = max(0.0, CarbonFracToLeaf*CarbonAssim - GrowthRespLeaf - RespirationLeafMaint) ! gC/m2/s
    NetPriProdStemAdd = max(0.0, CarbonFracToStem*CarbonAssim - GrowthRespStem - RespirationStem)      ! gC/m2/s
   !NetPriProdLeafAdd = CarbonFracToLeaf*CarbonAssim - GrowthRespLeaf - RespirationLeafMaint  ! MB: test Kjetil 
   !NetPriProdStemAdd = CarbonFracToStem*CarbonAssim - GrowthRespStem - RespirationStem       ! MB: test Kjetil 
    if ( TemperatureCanopy < TemperatureMinPhotosyn ) NetPriProdLeafAdd = 0.0
    if ( TemperatureCanopy < TemperatureMinPhotosyn ) NetPriProdStemAdd = 0.0
     
    ! update leaf, root, and wood carbon
    ! avoid reducing leaf mass below its minimum value but conserve mass
    LeafMassMaxChg = (LeafMass - LeafMassMin) / MainTimeStep                        ! gC/m2/s
    StemMassMaxChg = (StemMass - StemMassMin) / MainTimeStep                        ! gC/m2/s
    DeathLeaf      = min(DeathLeaf, LeafMassMaxChg+NetPriProdLeafAdd-TurnoverLeaf)  ! gC/m2/s
    DeathStem      = min(DeathStem, StemMassMaxChg+NetPriProdStemAdd-TurnoverStem)  ! gC/m2/s
      
    ! net primary productivities
    NetPriProductionLeaf = max(NetPriProdLeafAdd, -LeafMassMaxChg)                             ! gC/m2/s
    NetPriProductionStem = max(NetPriProdStemAdd, -StemMassMaxChg)                             ! gC/m2/s
    NetPriProductionRoot = CarbonFracToRoot * CarbonAssim - RespirationRoot - GrowthRespRoot   ! gC/m2/s
    NetPriProductionWood = CarbonFracToWood * CarbonAssim - RespirationWood - GrowthRespWood   ! gC/m2/s
       
    ! masses of plant components
    LeafMass = LeafMass + (NetPriProductionLeaf - TurnoverLeaf - DeathLeaf) * MainTimeStep   ! gC/m2
    StemMass = StemMass + (NetPriProductionStem - TurnoverStem - DeathStem) * MainTimeStep   ! gC/m2
    RootMass = RootMass + (NetPriProductionRoot - TurnoverRoot) * MainTimeStep               ! gC/m2
    if ( RootMass < 0.0 ) then
       TurnoverRoot = NetPriProductionRoot
       RootMass     = 0.0
    endif 
    WoodMass = (WoodMass + (NetPriProductionWood - TurnoverWood) * MainTimeStep ) * WoodPoolIndex  ! gC/m2

    ! soil carbon budgets 
    CarbonMassShallowSoil    = CarbonMassShallowSoil + &
                               (TurnoverRoot+TurnoverLeaf+TurnoverStem+TurnoverWood+DeathLeaf+DeathStem) * MainTimeStep  ! gC/m2, MB: add DeathStem v3.7
    MicroRespFactorSoilTemp  = 2.0**( (TemperatureSoilSnow(soa_icol_, 1) - 283.16) / 10.0 ) 
    MicroRespFactorSoilWater = SoilWaterRootZone / (0.20 + SoilWaterRootZone) * 0.23 / (0.23 + SoilWaterRootZone)
    RespirationSoil          = MicroRespFactorSoilWater * MicroRespFactorSoilTemp * &
                               MicroRespCoeff * max(0.0, CarbonMassShallowSoil*1.0e-3) * 12.0e-6              ! gC/m2/s
    CarbonDecayToStable      = 0.1 * RespirationSoil                                                          ! gC/m2/s
    CarbonMassShallowSoil    = CarbonMassShallowSoil - (RespirationSoil + CarbonDecayToStable) * MainTimeStep ! gC/m2
    CarbonMassDeepSoil       = CarbonMassDeepSoil + CarbonDecayToStable * MainTimeStep                        ! gC/m2
     
    !  total carbon flux ! MB: add RespirationStem,GrowthRespStem,0.9*RespirationSoil v3.7    
    CarbonToAtmos       = - CarbonAssim + RespirationLeafMaint + RespirationRoot + RespirationWood + RespirationStem + &
                          0.9*RespirationSoil + GrowthRespLeaf + GrowthRespRoot + GrowthRespWood + GrowthRespStem        ! gC/m2/s

    ! for outputs ! MB: add RespirationStem, GrowthRespStem in RespirationPlantTot v3.7
    GrossPriProduction  = CarbonAssim                                                                                 ! gC/m2/s
    NetPriProductionTot = NetPriProductionLeaf + NetPriProductionWood + NetPriProductionRoot + NetPriProductionStem   ! gC/m2/s
    RespirationPlantTot = RespirationRoot + RespirationWood + RespirationLeafMaint + RespirationStem + &
                          GrowthRespLeaf + GrowthRespRoot + GrowthRespWood + GrowthRespStem                           ! gC/m2/s
    RespirationSoilOrg  = 0.9 * RespirationSoil                                                                       ! gC/m2/s MB: add 0.9* v3.7
    NetEcoExchange      = (RespirationPlantTot + RespirationSoilOrg - GrossPriProduction) * 44.0 / 12.0               ! gCO2/m2/s
    CarbonMassSoilTot   = CarbonMassShallowSoil + CarbonMassDeepSoil                                                  ! gC/m2
    CarbonMassLiveTot   = LeafMass + RootMass + StemMass + WoodMass                                                   ! gC/m2   MB: add StemMass v3.7
    
    ! leaf area index and stem area index
    LeafAreaIndex       = max(LeafMass*LeafAreaPerMass, LeafAreaIndexMin)
    StemAreaIndex       = max(StemMass*StemAreaPerMass, StemAreaIndexMin)

    end associate

  end subroutine CarbonFluxNatureVeg

end module NoahmpGpuCarbonFluxNatureVegMod
