module NoahmpGpuBiochemVarOutTransferMod

! S4c GENERATED TRANSFER CLONE: capability-false branches and dead parameter copies are absent.
! Source file: BiochemVarOutTransferMod.F90; regenerate with generate_s4c_specialized.py.

!!! Transfer column (1-D) biochemistry variables to 2D NoahmpIO for output

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpIOVarType, only : NoahmpIO_type
  use NoahmpGpuVarType
  use NoahmpGpuBiochemSoaVarType, only : biochem_soa

  implicit none

contains

!=== Transfer model states to output =====

  subroutine BiochemVarOutTransfer(noahmp, NoahmpIO)

    !$acc routine seq

    implicit none

    type(noahmp_type),   intent(inout) :: noahmp
    type(NoahmpIO_type), intent(inout) :: NoahmpIO

! ---------------------------------------------------------------------
    associate(                                         &
              I    => noahmp%config%domain%GridIndexI ,&
              J    => noahmp%config%domain%GridIndexJ  &
             )
! ---------------------------------------------------------------------

    ! biochem state variables
    NoahmpIO%LFMASSXY(I,J) = biochem_soa%state%LeafMass(noahmp%config%domain%ColumnIndex)
    NoahmpIO%RTMASSXY(I,J) = biochem_soa%state%RootMass(noahmp%config%domain%ColumnIndex)
    NoahmpIO%STMASSXY(I,J) = biochem_soa%state%StemMass(noahmp%config%domain%ColumnIndex)
    NoahmpIO%WOODXY  (I,J) = biochem_soa%state%WoodMass(noahmp%config%domain%ColumnIndex)
    NoahmpIO%STBLCPXY(I,J) = biochem_soa%state%CarbonMassDeepSoil(noahmp%config%domain%ColumnIndex)
    NoahmpIO%FASTCPXY(I,J) = biochem_soa%state%CarbonMassShallowSoil(noahmp%config%domain%ColumnIndex)
    NoahmpIO%GDDXY   (I,J) = biochem_soa%state%GrowDegreeDay(noahmp%config%domain%ColumnIndex)
    NoahmpIO%PGSXY   (I,J) = biochem_soa%state%PlantGrowStage(noahmp%config%domain%ColumnIndex)
    NoahmpIO%GRAINXY (I,J) = biochem_soa%state%GrainMass(noahmp%config%domain%ColumnIndex)

    ! biochem flux variables
    NoahmpIO%NEEXY   (I,J) = biochem_soa%flux%NetEcoExchange(noahmp%config%domain%ColumnIndex)
    NoahmpIO%GPPXY   (I,J) = biochem_soa%flux%GrossPriProduction(noahmp%config%domain%ColumnIndex)
    NoahmpIO%NPPXY   (I,J) = biochem_soa%flux%NetPriProductionTot(noahmp%config%domain%ColumnIndex)
    NoahmpIO%PSNXY   (I,J) = biochem_soa%flux%PhotosynTotal(noahmp%config%domain%ColumnIndex)

    end associate

  end subroutine BiochemVarOutTransfer

end module NoahmpGpuBiochemVarOutTransferMod
