module NoahmpGpuBiochemVarInitMod

!!! Initialize column (1-D) Noah-MP biochemistry (carbon,nitrogen,etc) variables
!!! Biochemistry variables should be first defined in BiochemVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpGpuVarType
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa

  implicit none

contains

!=== initialize with default values

  subroutine BiochemVarInitDefault(noahmp)

    !$acc routine seq

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate( NumCropGrowStage => config_soa%domain%NumCropGrowStage(soa_icol_) )

    ! biochem state variables
    biochem_soa%state%PlantGrowStage(noahmp%config%domain%ColumnIndex)             = undefined_int
    biochem_soa%state%IndexPlanting(noahmp%config%domain%ColumnIndex)              = undefined_int
    biochem_soa%state%IndexHarvest(noahmp%config%domain%ColumnIndex)               = undefined_int
    biochem_soa%state%IndexGrowSeason(noahmp%config%domain%ColumnIndex)            = undefined_real
    biochem_soa%state%NitrogenConcFoliage(noahmp%config%domain%ColumnIndex)        = undefined_real
    biochem_soa%state%LeafMass(noahmp%config%domain%ColumnIndex)                   = undefined_real
    biochem_soa%state%RootMass(noahmp%config%domain%ColumnIndex)                   = undefined_real
    biochem_soa%state%StemMass(noahmp%config%domain%ColumnIndex)                   = undefined_real
    biochem_soa%state%WoodMass(noahmp%config%domain%ColumnIndex)                   = undefined_real
    biochem_soa%state%CarbonMassDeepSoil(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%state%CarbonMassShallowSoil(noahmp%config%domain%ColumnIndex)      = undefined_real
    biochem_soa%state%CarbonMassSoilTot(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%state%CarbonMassLiveTot(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%state%LeafAreaPerMass(noahmp%config%domain%ColumnIndex)            = undefined_real
    biochem_soa%state%StemAreaPerMass(noahmp%config%domain%ColumnIndex)            = undefined_real
    biochem_soa%state%LeafMassMin(noahmp%config%domain%ColumnIndex)                = undefined_real
    biochem_soa%state%StemMassMin(noahmp%config%domain%ColumnIndex)                = undefined_real
    biochem_soa%state%CarbonFracToLeaf(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%state%CarbonFracToRoot(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%state%CarbonFracToWood(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%state%CarbonFracToStem(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%state%WoodCarbonFrac(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%state%CarbonFracToWoodRoot(noahmp%config%domain%ColumnIndex)       = undefined_real
    biochem_soa%state%MicroRespFactorSoilWater(noahmp%config%domain%ColumnIndex)   = undefined_real
    biochem_soa%state%MicroRespFactorSoilTemp(noahmp%config%domain%ColumnIndex)    = undefined_real
    biochem_soa%state%RespFacNitrogenFoliage(noahmp%config%domain%ColumnIndex)     = undefined_real
    biochem_soa%state%RespFacTemperature(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%state%RespReductionFac(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%state%GrainMass(noahmp%config%domain%ColumnIndex)                  = undefined_real
    biochem_soa%state%GrowDegreeDay(noahmp%config%domain%ColumnIndex)              = undefined_real

    ! biochem flux variables
    biochem_soa%flux%PhotosynLeafSunlit(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%flux%PhotosynLeafShade(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%flux%PhotosynCrop(noahmp%config%domain%ColumnIndex)                = undefined_real
    biochem_soa%flux%PhotosynTotal(noahmp%config%domain%ColumnIndex)               = undefined_real
    biochem_soa%flux%GrossPriProduction(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%flux%NetPriProductionTot(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%flux%NetEcoExchange(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%flux%RespirationPlantTot(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%flux%RespirationSoilOrg(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%flux%CarbonToAtmos(noahmp%config%domain%ColumnIndex)               = undefined_real
    biochem_soa%flux%NetPriProductionLeaf(noahmp%config%domain%ColumnIndex)        = undefined_real
    biochem_soa%flux%NetPriProductionRoot(noahmp%config%domain%ColumnIndex)        = undefined_real
    biochem_soa%flux%NetPriProductionWood(noahmp%config%domain%ColumnIndex)        = undefined_real
    biochem_soa%flux%NetPriProductionStem(noahmp%config%domain%ColumnIndex)        = undefined_real
    biochem_soa%flux%GrowthRespLeaf(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%flux%GrowthRespRoot(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%flux%GrowthRespWood(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%flux%GrowthRespStem(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%flux%LeafMassMaxChg(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%flux%StemMassMaxChg(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%flux%CarbonDecayToStable(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%flux%RespirationLeaf(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%RespirationStem(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%GrowthRespGrain(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%NetPriProductionGrain(noahmp%config%domain%ColumnIndex)       = undefined_real
    biochem_soa%flux%ConvRootToGrain(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%ConvStemToGrain(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%RespirationWood(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%RespirationLeafMaint(noahmp%config%domain%ColumnIndex)        = undefined_real
    biochem_soa%flux%RespirationRoot(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%DeathLeaf(noahmp%config%domain%ColumnIndex)                   = undefined_real
    biochem_soa%flux%DeathStem(noahmp%config%domain%ColumnIndex)                   = undefined_real
    biochem_soa%flux%CarbonAssim(noahmp%config%domain%ColumnIndex)                 = undefined_real
    biochem_soa%flux%TurnoverLeaf(noahmp%config%domain%ColumnIndex)                = undefined_real
    biochem_soa%flux%TurnoverStem(noahmp%config%domain%ColumnIndex)                = undefined_real
    biochem_soa%flux%TurnoverWood(noahmp%config%domain%ColumnIndex)                = undefined_real
    biochem_soa%flux%RespirationSoil(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%TurnoverRoot(noahmp%config%domain%ColumnIndex)                = undefined_real
    biochem_soa%flux%CarbohydrAssim(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%flux%TurnoverGrain(noahmp%config%domain%ColumnIndex)               = undefined_real
    biochem_soa%flux%ConvLeafToGrain(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%flux%RespirationGrain(noahmp%config%domain%ColumnIndex)            = undefined_real
 
    ! biochem parameter variables
    biochem_soa%param%DatePlanting(noahmp%config%domain%ColumnIndex)               = undefined_int
    biochem_soa%param%DateHarvest(noahmp%config%domain%ColumnIndex)                = undefined_int
    biochem_soa%param%QuantumEfficiency25C(noahmp%config%domain%ColumnIndex)       = undefined_real
    biochem_soa%param%CarboxylRateMax25C(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%param%CarboxylRateMaxQ10(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%param%PhotosynPathC3(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%param%SlopeConductToPhotosyn(noahmp%config%domain%ColumnIndex)     = undefined_real
    biochem_soa%param%TemperatureMinPhotosyn(noahmp%config%domain%ColumnIndex)     = undefined_real
    biochem_soa%param%LeafAreaPerMass1side(noahmp%config%domain%ColumnIndex)       = undefined_real
    biochem_soa%param%NitrogenConcFoliageMax(noahmp%config%domain%ColumnIndex)     = undefined_real
    biochem_soa%param%WoodToRootRatio(noahmp%config%domain%ColumnIndex)            = undefined_real
    biochem_soa%param%WoodPoolIndex(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%param%TurnoverCoeffLeafVeg(noahmp%config%domain%ColumnIndex)       = undefined_real
    biochem_soa%param%LeafDeathWaterCoeffVeg(noahmp%config%domain%ColumnIndex)     = undefined_real
    biochem_soa%param%LeafDeathTempCoeffVeg(noahmp%config%domain%ColumnIndex)      = undefined_real
    biochem_soa%param%MicroRespCoeff(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%param%RespMaintQ10(noahmp%config%domain%ColumnIndex)               = undefined_real
    biochem_soa%param%RespMaintLeaf25C(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%param%RespMaintStem25C(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%param%RespMaintRoot25C(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%param%RespMaintGrain25C(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%param%GrowthRespFrac(noahmp%config%domain%ColumnIndex)             = undefined_real
    biochem_soa%param%TemperaureLeafFreeze(noahmp%config%domain%ColumnIndex)       = undefined_real
    biochem_soa%param%LeafAreaPerBiomass(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%param%TempBaseGrowDegDay(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%param%TempMaxGrowDegDay(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%param%GrowDegDayEmerg(noahmp%config%domain%ColumnIndex)            = undefined_real
    biochem_soa%param%GrowDegDayInitVeg(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%param%GrowDegDayPostVeg(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%param%GrowDegDayInitReprod(noahmp%config%domain%ColumnIndex)       = undefined_real
    biochem_soa%param%GrowDegDayMature(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%param%PhotosynRadFrac(noahmp%config%domain%ColumnIndex)            = undefined_real
    biochem_soa%param%TempMinCarbonAssim(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%param%TempMaxCarbonAssim(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%param%TempMaxCarbonAssimMax(noahmp%config%domain%ColumnIndex)      = undefined_real
    biochem_soa%param%CarbonAssimRefMax(noahmp%config%domain%ColumnIndex)          = undefined_real
    biochem_soa%param%LightExtCoeff(noahmp%config%domain%ColumnIndex)              = undefined_real
    biochem_soa%param%LightUseEfficiency(noahmp%config%domain%ColumnIndex)         = undefined_real
    biochem_soa%param%CarbonAssimReducFac(noahmp%config%domain%ColumnIndex)        = undefined_real
    biochem_soa%param%StemAreaIndexMin(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%param%WoodAllocFac(noahmp%config%domain%ColumnIndex)               = undefined_real
    biochem_soa%param%WaterStressCoeff(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%param%LeafAreaIndexMin(noahmp%config%domain%ColumnIndex)           = undefined_real
    biochem_soa%param%TurnoverCoeffRootVeg(noahmp%config%domain%ColumnIndex)       = undefined_real
    biochem_soa%param%WoodRespCoeff(noahmp%config%domain%ColumnIndex)              = undefined_real


    biochem_soa%param%LeafDeathTempCoeffCrop (soa_icol_, :) = undefined_real
    biochem_soa%param%LeafDeathWaterCoeffCrop(soa_icol_, :) = undefined_real
    biochem_soa%param%CarbohydrLeafToGrain   (soa_icol_, :) = undefined_real
    biochem_soa%param%CarbohydrStemToGrain   (soa_icol_, :) = undefined_real
    biochem_soa%param%CarbohydrRootToGrain   (soa_icol_, :) = undefined_real
    biochem_soa%param%CarbohydrFracToLeaf    (soa_icol_, :) = undefined_real
    biochem_soa%param%CarbohydrFracToStem    (soa_icol_, :) = undefined_real
    biochem_soa%param%CarbohydrFracToRoot    (soa_icol_, :) = undefined_real
    biochem_soa%param%CarbohydrFracToGrain   (soa_icol_, :) = undefined_real
    biochem_soa%param%TurnoverCoeffLeafCrop  (soa_icol_, :) = undefined_real
    biochem_soa%param%TurnoverCoeffStemCrop  (soa_icol_, :) = undefined_real
    biochem_soa%param%TurnoverCoeffRootCrop  (soa_icol_, :) = undefined_real

    end associate

  end subroutine BiochemVarInitDefault

end module NoahmpGpuBiochemVarInitMod
