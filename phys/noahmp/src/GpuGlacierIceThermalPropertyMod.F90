module NoahmpGpuGlacierIceThermalPropertyMod

!!! Compute glacier ice thermal conductivity based on Noah scheme

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GlacierIceThermalProperty(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: none (embedded in ENERGY_GLACIER)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                :: LoopInd1, LoopInd2  ! loop index
    real(kind=kind_noahmp) :: DepthIceLayerMid    ! mid-point ice layer depth
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,  number of soil layers
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,  thickness of snow/soil layers [m]
              HeatCapacGlaIce        => energy_soa%state%HeatCapacGlaIce         ,& ! out, glacier ice layer volumetric specific heat [J/m3/K]
              ThermConductGlaIce     => energy_soa%state%ThermConductGlaIce       & ! out, glacier ice layer thermal conductivity [W/m/K]
             )
! ----------------------------------------------------------------------

    do LoopInd1 = 1, NumSoilLayer
       DepthIceLayerMid = 0.5 * ThicknessSnowSoilLayer(soa_icol_, LoopInd1)
       do LoopInd2 = 1, LoopInd1-1
          DepthIceLayerMid = DepthIceLayerMid + ThicknessSnowSoilLayer(soa_icol_, LoopInd2)
       enddo
       HeatCapacGlaIce(soa_icol_, LoopInd1)    = 1.0e6 * (0.8194 + 0.1309 * DepthIceLayerMid)
       ThermConductGlaIce(soa_icol_, LoopInd1) = 0.32333 + (0.10073 * DepthIceLayerMid)
    enddo

    end associate

  end subroutine GlacierIceThermalProperty

end module NoahmpGpuGlacierIceThermalPropertyMod
