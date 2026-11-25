module NoahmpGpuBiochemCropMainMod

!!! Main Biogeochemistry module for dynamic crop (as opposed to natural vegetation)
!!! currently only include carbon processes (RE Dickinson et al.(1998) and Liu et al., 2014))
 
  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuCarbonFluxCropMod,     only : CarbonFluxCrop
  use NoahmpGpuCropGrowDegreeDayMod,  only : CropGrowDegreeDay
  use NoahmpGpuCropPhotosynthesisMod, only : CropPhotosynthesis
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa
        
  implicit none
        
contains
     
  subroutine BiochemCropMain(noahmp)

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: CARBON_CROP
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Modified by Xing Liu, 2014
! Refactered code: C. He, P. Valayamkunnath & refactor team (He et al. 2023)
! -------------------------------------------------------------------------
        
    implicit none
        
    type(noahmp_type), intent(inout) :: noahmp
    
! local variables
    integer                          :: LoopInd      ! loop index
    integer :: soa_icol_
    
!-------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              VegType                => config_soa%domain%VegType(soa_icol_)                ,& ! in,    vegetation type
              DepthSoilLayer         => config_soa%domain%DepthSoilLayer         ,& ! in,    depth [m] of layer-bottom from soil surface
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,    snow/soil layer thickness [m]
              IndexWaterPoint        => config_soa%domain%IndexWaterPoint(soa_icol_)        ,& ! in,    water point flag
              IndexIcePoint          => config_soa%domain%IndexIcePoint(soa_icol_)          ,& ! in,    land ice flag
              IndexBarrenPoint       => config_soa%domain%IndexBarrenPoint(soa_icol_)       ,& ! in,    bare soil flag
              FlagUrban              => config_soa%domain%FlagUrban(soa_icol_)              ,& ! in,    urban point flag
              NumSoilLayerRoot       => water_soa%param%NumSoilLayerRoot(soa_icol_)         ,& ! in,    number of soil layers with root present
              SoilMoistureSat        => water_soa%param%SoilMoistureSat          ,& ! in,    saturated value of soil moisture [m3/m3]
              SoilMoisture           => water_soa%state%SoilMoisture             ,& ! in,    soil moisture (ice + liq.) [m3/m3]
              SoilTranspFacAcc       => water_soa%state%SoilTranspFacAcc(soa_icol_)         ,& ! in,    accumulated soil water transpiration factor (0 to 1)
              LeafMass               => biochem_soa%state%LeafMass(noahmp%config%domain%ColumnIndex)               ,& ! inout, leaf mass [g/m2]
              RootMass               => biochem_soa%state%RootMass(noahmp%config%domain%ColumnIndex)               ,& ! inout, mass of fine roots [g/m2]
              StemMass               => biochem_soa%state%StemMass(noahmp%config%domain%ColumnIndex)               ,& ! inout, stem mass [g/m2]
              WoodMass               => biochem_soa%state%WoodMass(noahmp%config%domain%ColumnIndex)               ,& ! inout, mass of wood (incl. woody roots) [g/m2]
              CarbonMassDeepSoil     => biochem_soa%state%CarbonMassDeepSoil(noahmp%config%domain%ColumnIndex)     ,& ! inout, stable carbon in deep soil [g/m2]
              CarbonMassShallowSoil  => biochem_soa%state%CarbonMassShallowSoil(noahmp%config%domain%ColumnIndex)  ,& ! inout, short-lived carbon in shallow soil [g/m2]
              LeafAreaIndex          => energy_soa%state%LeafAreaIndex(soa_icol_)           ,& ! inout, leaf area index
              StemAreaIndex          => energy_soa%state%StemAreaIndex(soa_icol_)           ,& ! inout, stem area index
              GrossPriProduction     => biochem_soa%flux%GrossPriProduction(noahmp%config%domain%ColumnIndex)      ,& ! out,   net instantaneous assimilation [g/m2/s C]
              NetPriProductionTot    => biochem_soa%flux%NetPriProductionTot(noahmp%config%domain%ColumnIndex)     ,& ! out,   net primary productivity [g/m2/s C]
              NetEcoExchange         => biochem_soa%flux%NetEcoExchange(noahmp%config%domain%ColumnIndex)          ,& ! out,   net ecosystem exchange [g/m2/s CO2]
              RespirationPlantTot    => biochem_soa%flux%RespirationPlantTot(noahmp%config%domain%ColumnIndex)     ,& ! out,   total plant respiration [g/m2/s C]
              RespirationSoilOrg     => biochem_soa%flux%RespirationSoilOrg(noahmp%config%domain%ColumnIndex)      ,& ! out,   soil organic respiration [g/m2/s C]
              CarbonMassSoilTot      => biochem_soa%state%CarbonMassSoilTot(noahmp%config%domain%ColumnIndex)      ,& ! out,   total soil carbon [g/m2 C]
              CarbonMassLiveTot      => biochem_soa%state%CarbonMassLiveTot(noahmp%config%domain%ColumnIndex)      ,& ! out,   total living carbon ([g/m2 C]
              GrainMass              => biochem_soa%state%GrainMass(noahmp%config%domain%ColumnIndex)              ,& ! out,   mass of grain [g/m2] 
              SoilWaterRootZone      => water_soa%state%SoilWaterRootZone(soa_icol_)        ,& ! out,   root zone soil water
              SoilWaterStress        => water_soa%state%SoilWaterStress(soa_icol_)           & ! out,   water stress coeficient (1.0 for wilting)
             ) 
!------------------------------------------------------------------------

    ! initialize
    NetEcoExchange      = 0.0
    NetPriProductionTot = 0.0
    GrossPriProduction  = 0.0

    ! no biogeochemistry in non-vegetated points
    if ( (VegType == IndexWaterPoint) .or. (VegType == IndexBarrenPoint) .or. &
         (VegType == IndexIcePoint  ) .or. (FlagUrban .eqv. .true.) ) then
       LeafAreaIndex         = 0.0
       StemAreaIndex         = 0.0
       GrossPriProduction    = 0.0
       NetPriProductionTot   = 0.0
       NetEcoExchange        = 0.0
       RespirationPlantTot   = 0.0
       RespirationSoilOrg    = 0.0
       CarbonMassSoilTot     = 0.0
       CarbonMassLiveTot     = 0.0
       LeafMass              = 0.0
       RootMass              = 0.0
       StemMass              = 0.0
       WoodMass              = 0.0
       CarbonMassDeepSoil    = 0.0
       CarbonMassShallowSoil = 0.0
       GrainMass             = 0.0
       return
    endif
    
    ! start biogeochemistry process
    ! water stress
    SoilWaterStress   = 1.0 - SoilTranspFacAcc
    SoilWaterRootZone = 0.0
    do LoopInd = 1, NumSoilLayerRoot
       SoilWaterRootZone = SoilWaterRootZone + SoilMoisture(soa_icol_, LoopInd) / SoilMoistureSat(soa_icol_, LoopInd) * &
                                               ThicknessSnowSoilLayer(soa_icol_, LoopInd) / (-DepthSoilLayer(soa_icol_, NumSoilLayerRoot))
    enddo

    ! start crop carbon process
    ! Note: The following CropPhotosynthesis is not used currently. 
    ! Photosynthesis rate is directly from calculations in the energy part (similar to the treatment in CARBON subroutine)    

    !call CropPhotosynthesis(noahmp)
    call CropGrowDegreeDay(noahmp)
    call CarbonFluxCrop(noahmp)
    
    end associate
    
  end subroutine BiochemCropMain
    
end module NoahmpGpuBiochemCropMainMod
