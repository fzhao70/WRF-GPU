module NoahmpGpuResistanceGroundEvaporationGlacierMod

!!! Compute glacier surface resistance to ground evaporation/sublimation
!!! It represents the resistance imposed by the molecular diffusion in 
!!! surface (as opposed to aerodynamic resistance computed elsewhere in the model)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine ResistanceGroundEvaporationGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in ENERGY_GLACIER subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! local variables

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                            &
              ResistanceGrdEvap => energy_soa%state%ResistanceGrdEvap(soa_icol_) ,& ! out, ground surface resistance [s/m] to evaporation
              RelHumidityGrd    => energy_soa%state%RelHumidityGrd(soa_icol_)     & ! out, raltive humidity in surface glacier/snow air space
             )
! ----------------------------------------------------------------------

    ResistanceGrdEvap = 1.0
    RelHumidityGrd    = 1.0

    end associate

  end subroutine ResistanceGroundEvaporationGlacier

end module NoahmpGpuResistanceGroundEvaporationGlacierMod
