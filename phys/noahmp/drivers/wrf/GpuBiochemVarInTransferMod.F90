module NoahmpGpuBiochemVarInTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: BiochemVarInTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! Transfer input 2-D NoahmpIO Biochemistry variables to 1-D column variable
!!! 1-D variables should be first defined in /src/BiochemVarType.F90
!!! 2-D variables should be first defined in NoahmpIOVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpC4ParameterTypeMod, only : noahmp_c4_parameter_payload_type
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa

  implicit none

contains

!=== initialize with input data or table values

  subroutine BiochemVarInTransfer(noahmp, NoahmpIO, parameters)

    !$acc routine seq

    implicit none

    type(noahmp_type),   intent(inout) :: noahmp
    type(noahmp_c4_parameter_payload_type), intent(in) :: parameters
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer :: soa_icol_

! -------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                   &
              I            => noahmp%config%domain%GridIndexI   ,&
              J            => noahmp%config%domain%GridIndexJ   ,&
              VegType      => config_soa%domain%VegType(soa_icol_)      ,&
              CropType     => config_soa%domain%CropType(soa_icol_)     ,&
              OptCropModel => config_soa%nmlist%OptCropModel(soa_icol_)  &
             )
! -------------------------------------------------------------------------

    ! biochem state variables
    biochem_soa%state%PlantGrowStage(noahmp%config%domain%ColumnIndex)             = NoahmpIO%PGSXY   (I,J)   
    biochem_soa%state%LeafMass(noahmp%config%domain%ColumnIndex)                   = NoahmpIO%LFMASSXY(I,J)
    biochem_soa%state%RootMass(noahmp%config%domain%ColumnIndex)                   = NoahmpIO%RTMASSXY(I,J)
    biochem_soa%state%StemMass(noahmp%config%domain%ColumnIndex)                   = NoahmpIO%STMASSXY(I,J) 
    biochem_soa%state%WoodMass(noahmp%config%domain%ColumnIndex)                   = NoahmpIO%WOODXY  (I,J) 
    biochem_soa%state%CarbonMassDeepSoil(noahmp%config%domain%ColumnIndex)         = NoahmpIO%STBLCPXY(I,J) 
    biochem_soa%state%CarbonMassShallowSoil(noahmp%config%domain%ColumnIndex)      = NoahmpIO%FASTCPXY(I,J)
    biochem_soa%state%GrainMass(noahmp%config%domain%ColumnIndex)                  = NoahmpIO%GRAINXY (I,J)  
    biochem_soa%state%GrowDegreeDay(noahmp%config%domain%ColumnIndex)              = NoahmpIO%GDDXY   (I,J)  
    biochem_soa%state%NitrogenConcFoliage(noahmp%config%domain%ColumnIndex)        = 1.0  ! for now, set to nitrogen saturation

    ! biochem parameter variables
    biochem_soa%param%NitrogenConcFoliageMax(noahmp%config%domain%ColumnIndex)     = parameters%folnmx_table (VegType)
    biochem_soa%param%QuantumEfficiency25C(noahmp%config%domain%ColumnIndex)       = parameters%qe25_table   (VegType)
    biochem_soa%param%CarboxylRateMax25C(noahmp%config%domain%ColumnIndex)         = parameters%vcmx25_table (VegType)
    biochem_soa%param%CarboxylRateMaxQ10(noahmp%config%domain%ColumnIndex)         = parameters%avcmx_table  (VegType)
    biochem_soa%param%PhotosynPathC3(noahmp%config%domain%ColumnIndex)             = parameters%c3psn_table  (VegType)
    biochem_soa%param%SlopeConductToPhotosyn(noahmp%config%domain%ColumnIndex)     = parameters%mp_table     (VegType)
    biochem_soa%param%RespMaintQ10(noahmp%config%domain%ColumnIndex)               = parameters%arm_table    (VegType)
    biochem_soa%param%RespMaintLeaf25C(noahmp%config%domain%ColumnIndex)           = parameters%rmf25_table  (VegType)
    biochem_soa%param%RespMaintStem25C(noahmp%config%domain%ColumnIndex)           = parameters%rms25_table  (VegType)
    biochem_soa%param%RespMaintRoot25C(noahmp%config%domain%ColumnIndex)           = parameters%rmr25_table  (VegType)
    biochem_soa%param%WoodToRootRatio(noahmp%config%domain%ColumnIndex)            = parameters%wrrat_table  (VegType)
    biochem_soa%param%WoodPoolIndex(noahmp%config%domain%ColumnIndex)              = parameters%wdpool_table (VegType)
    biochem_soa%param%TurnoverCoeffLeafVeg(noahmp%config%domain%ColumnIndex)       = parameters%ltovrc_table (VegType)
    biochem_soa%param%TemperaureLeafFreeze(noahmp%config%domain%ColumnIndex)       = parameters%tdlef_table  (VegType)
    biochem_soa%param%LeafDeathWaterCoeffVeg(noahmp%config%domain%ColumnIndex)     = parameters%dilefw_table (VegType)
    biochem_soa%param%LeafDeathTempCoeffVeg(noahmp%config%domain%ColumnIndex)      = parameters%dilefc_table (VegType)
    biochem_soa%param%GrowthRespFrac(noahmp%config%domain%ColumnIndex)             = parameters%fragr_table  (VegType)
    biochem_soa%param%MicroRespCoeff(noahmp%config%domain%ColumnIndex)             = parameters%mrp_table    (VegType)
    biochem_soa%param%TemperatureMinPhotosyn(noahmp%config%domain%ColumnIndex)     = parameters%tmin_table   (VegType)
    biochem_soa%param%LeafAreaPerMass1side(noahmp%config%domain%ColumnIndex)       = parameters%sla_table    (VegType)
    biochem_soa%param%StemAreaIndexMin(noahmp%config%domain%ColumnIndex)           = parameters%xsamin_table (VegType)
    biochem_soa%param%WoodAllocFac(noahmp%config%domain%ColumnIndex)               = parameters%bf_table     (VegType)
    biochem_soa%param%WaterStressCoeff(noahmp%config%domain%ColumnIndex)           = parameters%wstrc_table  (VegType)
    biochem_soa%param%LeafAreaIndexMin(noahmp%config%domain%ColumnIndex)           = parameters%laimin_table (VegType)
    biochem_soa%param%TurnoverCoeffRootVeg(noahmp%config%domain%ColumnIndex)       = parameters%rtovrc_table (VegType)
    biochem_soa%param%WoodRespCoeff(noahmp%config%domain%ColumnIndex)              = parameters%rswoodc_table(VegType)
    ! crop model specific parameters

    
    end associate

  end subroutine BiochemVarInTransfer

end module NoahmpGpuBiochemVarInTransferMod
