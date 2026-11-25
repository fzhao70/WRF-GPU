module NoahmpGpuRunoffSubSurfaceEquiWaterTableMod

!!! Calculate subsurface runoff using equilibrium water table depth (Niu et al., 2005)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterTableEquilibriumMod, only : WaterTableEquilibrium
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSubSurfaceEquiWaterTable(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Originally embeded in SOILWATER subroutine instead of as a separate subroutine
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                           &
              SoilImpervFracMax => water_soa%state%SoilImpervFracMax(soa_icol_) ,& ! in,    maximum soil imperviousness fraction
              GridTopoIndex     => water_soa%param%GridTopoIndex(soa_icol_)     ,& ! in,    gridcell mean topgraphic index (global mean)
              RunoffDecayFac    => water_soa%param%RunoffDecayFac(soa_icol_)    ,& ! in,    runoff decay factor [m-1]
              BaseflowCoeff     => water_soa%param%BaseflowCoeff(soa_icol_)     ,& ! inout, baseflow coefficient [mm/s]
              WaterTableDepth   => water_soa%state%WaterTableDepth(soa_icol_)   ,& ! out,   water table depth [m]
              RunoffSubsurface  => water_soa%flux%RunoffSubsurface(soa_icol_)    & ! out,   subsurface runoff [mm/s] 
             )
! ----------------------------------------------------------------------

    ! set parameter values specific for this scheme
    RunoffDecayFac = 2.0
    BaseflowCoeff  = 4.0

    ! compute equilibrium water table depth
    call WaterTableEquilibrium(noahmp)

    ! compuate subsurface runoff mm/s
    RunoffSubsurface = (1.0 - SoilImpervFracMax) * BaseflowCoeff * &
                       exp(-GridTopoIndex) * exp(-RunoffDecayFac * WaterTableDepth)

    end associate

  end subroutine RunoffSubSurfaceEquiWaterTable

end module NoahmpGpuRunoffSubSurfaceEquiWaterTableMod
