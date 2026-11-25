module NoahmpGpuVarType

!!! Define column (1-D) Noah-MP model variable data types

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use NoahmpGpuForcingVarType
  use NoahmpGpuConfigVarType
  use NoahmpGpuEnergyVarType
  use NoahmpGpuWaterVarType
  use NoahmpGpuBiochemVarType

  implicit none
  save
  private

  type, public :: noahmp_type

    ! define specific variable types for Noah-MP
    type(config_type)   :: config

  end type noahmp_type

end module NoahmpGpuVarType
