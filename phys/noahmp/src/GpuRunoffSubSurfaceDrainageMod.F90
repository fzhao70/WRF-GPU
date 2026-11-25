module NoahmpGpuRunoffSubSurfaceDrainageMod

!!! Calculate subsurface runoff using derived soil water drainage rate

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSubSurfaceDrainage(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Originally embeded in WATER subroutine instead of as a separate subroutine
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                        &
              DrainSoilBot     => water_soa%flux%DrainSoilBot(soa_icol_)     ,& ! in,    soil bottom drainage [mm/s]
              RunoffSubsurface => water_soa%flux%RunoffSubsurface(soa_icol_)  & ! inout, subsurface runoff [mm/s] 
             )
! ----------------------------------------------------------------------

    ! compuate subsurface runoff mm/s
    RunoffSubsurface = RunoffSubsurface + DrainSoilBot

    end associate

  end subroutine RunoffSubSurfaceDrainage

end module NoahmpGpuRunoffSubSurfaceDrainageMod
