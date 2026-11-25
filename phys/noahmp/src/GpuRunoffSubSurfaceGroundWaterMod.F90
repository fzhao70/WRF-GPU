module NoahmpGpuRunoffSubSurfaceGroundWaterMod

!!! Calculate subsurface runoff based on TOPMODEL with groundwater (Niu et al 2007)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuGroundWaterTopModelMod, only :  GroundWaterTopModel
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSubSurfaceGroundWater(noahmp)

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
              DischargeGw      => water_soa%flux%DischargeGw(soa_icol_)      ,& ! out, groundwater discharge [mm/s]
              RunoffSubsurface => water_soa%flux%RunoffSubsurface(soa_icol_)  & ! out, subsurface runoff [mm/s] 
             )
! ----------------------------------------------------------------------

    ! compute ground water
    call GroundWaterTopModel(noahmp)

    ! compute subsurface runoff as groundwater discharge
    RunoffSubsurface = DischargeGw

    end associate

  end subroutine RunoffSubSurfaceGroundWater

end module NoahmpGpuRunoffSubSurfaceGroundWaterMod
