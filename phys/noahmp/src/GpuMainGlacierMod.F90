module NoahmpGpuMainGlacierMod

!!! Main NoahMP glacier module including all glacier processes
!!! atmos forcing -> precip heat advect -> main energy -> main water -> balance check

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusFailed
  use NoahmpGpuAtmosForcingMod,                   only : ProcessAtmosForcing
  use NoahmpGpuGeneralInitGlacierMod,             only : GeneralInitGlacier
  use NoahmpGpuPrecipitationHeatAdvectGlacierMod, only : PrecipitationHeatAdvectGlacier
  use NoahmpGpuEnergyMainGlacierMod,              only : EnergyMainGlacier
  use NoahmpGpuWaterMainGlacierMod,               only : WaterMainGlacier
  use NoahmpGpuBalanceErrorCheckGlacierMod,       only : BalanceWaterInitGlacier, &
                                                BalanceWaterCheckGlacier, BalanceEnergyCheckGlacier 
 
  implicit none

contains

  subroutine NoahmpMainGlacier(noahmp, column_status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: NOAHMP_SFLX
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status

    !---------------------------------------------------------------------
    ! Atmospheric forcing processing
    !--------------------------------------------------------------------- 

    call ProcessAtmosForcing(noahmp)

    !---------------------------------------------------------------------
    ! General initialization to prepare key variables
    !--------------------------------------------------------------------- 

    call GeneralInitGlacier(noahmp)

    !---------------------------------------------------------------------
    ! Prepare for water balance check
    !--------------------------------------------------------------------- 

    call BalanceWaterInitGlacier(noahmp)

    !---------------------------------------------------------------------
    ! Energy processes
    !--------------------------------------------------------------------- 

    call PrecipitationHeatAdvectGlacier(noahmp)
    call EnergyMainGlacier(noahmp, column_status)
    if (NoahmpStatusFailed(column_status)) return

    !---------------------------------------------------------------------
    ! Water processes
    !--------------------------------------------------------------------- 

    call WaterMainGlacier(noahmp, column_status)
    if (NoahmpStatusFailed(column_status)) return

    !---------------------------------------------------------------------
    ! Error check for energy and water balance
    !--------------------------------------------------------------------- 

    call BalanceWaterCheckGlacier(noahmp, column_status)
    if (NoahmpStatusFailed(column_status)) return
    call BalanceEnergyCheckGlacier(noahmp, column_status)

    !---------------------------------------------------------------------
    ! End of all NoahMP glacier processes
    !--------------------------------------------------------------------- 

  end subroutine NoahmpMainGlacier

end module NoahmpGpuMainGlacierMod
