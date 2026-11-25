module NoahmpGpuForcingVarOutTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: ForcingVarOutTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! Transfer column (1-D) Noah-MP forcing variables to 2D NoahmpIO for output

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpGpuForcingSoaVarType, only : forcing_soa

  implicit none

contains

!=== Transfer model states to output =====

  subroutine ForcingVarOutTransfer(noahmp, NoahmpIO)

    !$acc routine seq

    implicit none

    type(noahmp_type),   intent(inout) :: noahmp
    type(NoahmpIO_type), intent(inout) :: NoahmpIO

! -------------------------------------------------------------------------
    associate(                                      &
              I => noahmp%config%domain%GridIndexI ,&
              J => noahmp%config%domain%GridIndexJ  &
             )
! -------------------------------------------------------------------------

    NoahmpIO%FORCTLSM  (I,J) = forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex)
    NoahmpIO%FORCQLSM  (I,J) = forcing_soa%SpecHumidityRefHeight(noahmp%config%domain%ColumnIndex)
    NoahmpIO%FORCPLSM  (I,J) = forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)
    NoahmpIO%FORCWLSM  (I,J) = sqrt(forcing_soa%WindEastwardRefHeight(noahmp%config%domain%ColumnIndex)**2 + &
                                    forcing_soa%WindNorthwardRefHeight(noahmp%config%domain%ColumnIndex)**2)
    NoahmpIO%RadSwDirFrac(I,J) = forcing_soa%RadSwDirFrac(noahmp%config%domain%ColumnIndex)
    NoahmpIO%RadSwVisFrac(I,J) = forcing_soa%RadSwVisFrac(noahmp%config%domain%ColumnIndex)

    end associate

  end subroutine ForcingVarOutTransfer

end module NoahmpGpuForcingVarOutTransferMod
