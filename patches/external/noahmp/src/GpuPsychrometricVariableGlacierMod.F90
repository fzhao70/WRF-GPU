module NoahmpGpuPsychrometricVariableGlacierMod

!!! Compute psychrometric variables for glacier ground

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine PsychrometricVariableGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in ENERGY_GLACIER subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                             &
              PressureAirRefHeight => forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex) ,& ! in,  air pressure [Pa] at reference height
              LatHeatVapGrd        => energy_soa%state%LatHeatVapGrd(soa_icol_)   ,& ! out, latent heat of vaporization/subli [J/kg], ground
              PsychConstGrd        => energy_soa%state%PsychConstGrd(soa_icol_)    & ! out, psychrometric constant [Pa/K], ground
             )
! ----------------------------------------------------------------------

    LatHeatVapGrd = ConstLatHeatSublim
    PsychConstGrd = ConstHeatCapacAir * PressureAirRefHeight / (0.622 * LatHeatVapGrd)

    end associate

  end subroutine PsychrometricVariableGlacier

end module NoahmpGpuPsychrometricVariableGlacierMod
