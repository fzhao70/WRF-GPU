module NoahmpGpuPsychrometricVariableMod

!!! Compute psychrometric variables for canopy and ground

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine PsychrometricVariable(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in ENERGY subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                               &
              PressureAirRefHeight => forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)   ,& ! in,  air pressure [Pa] at reference height
              TemperatureCanopy    => energy_soa%state%TemperatureCanopy(soa_icol_) ,& ! in,  vegetation temperature [K]
              TemperatureGrd       => energy_soa%state%TemperatureGrd(soa_icol_)    ,& ! in,  ground temperature [K]
              LatHeatVapCanopy     => energy_soa%state%LatHeatVapCanopy(soa_icol_)  ,& ! out, latent heat of vaporization/subli [J/kg], canopy
              LatHeatVapGrd        => energy_soa%state%LatHeatVapGrd(soa_icol_)     ,& ! out, latent heat of vaporization/subli [J/kg], ground
              FlagFrozenCanopy     => energy_soa%state%FlagFrozenCanopy(soa_icol_)  ,& ! out, used to define latent heat pathway
              FlagFrozenGround     => energy_soa%state%FlagFrozenGround(soa_icol_)  ,& ! out, frozen ground (logical) to define latent heat pathway
              PsychConstCanopy     => energy_soa%state%PsychConstCanopy(soa_icol_)  ,& ! out, psychrometric constant [Pa/K], canopy
              PsychConstGrd        => energy_soa%state%PsychConstGrd(soa_icol_)      & ! out, psychrometric constant [Pa/K], ground
             )
! ----------------------------------------------------------------------

    ! for canopy  ! Barlage: add distinction between ground and vegetation in v3.6
    if ( TemperatureCanopy > ConstFreezePoint ) then
       LatHeatVapCanopy = ConstLatHeatEvap
       FlagFrozenCanopy = .false.
    else
       LatHeatVapCanopy = ConstLatHeatSublim
       FlagFrozenCanopy = .true.
    endif
    PsychConstCanopy    = ConstHeatCapacAir * PressureAirRefHeight / (0.622*LatHeatVapCanopy)

    ! for ground
    if ( TemperatureGrd > ConstFreezePoint ) then
       LatHeatVapGrd    = ConstLatHeatEvap
       FlagFrozenGround = .false.
    else
       LatHeatVapGrd    = ConstLatHeatSublim
       FlagFrozenGround = .true.
    endif
    PsychConstGrd       = ConstHeatCapacAir * PressureAirRefHeight / (0.622*LatHeatVapGrd)

    end associate

  end subroutine PsychrometricVariable

end module NoahmpGpuPsychrometricVariableMod
