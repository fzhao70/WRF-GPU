module NoahmpGpuGeneralInitGlacierMod

!!! General initialization for glacier variables

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
 
  implicit none

contains

  subroutine GeneralInitGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in NOAHMP_GLACIER)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd   ! loop index
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,  number of soil layers
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,  actual number of snow layers (negative)
              DepthSnowSoilLayer     => config_soa%domain%DepthSnowSoilLayer     ,& ! in,  depth of snow/soil layer-bottom [m]
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer  & ! out, thickness of snow/soil layers [m]
             )
! ----------------------------------------------------------------------

    ! initialize snow/soil layer thickness
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       if ( LoopInd == (NumSnowLayerNeg+1) ) then
          ThicknessSnowSoilLayer(soa_icol_, LoopInd) = - DepthSnowSoilLayer(soa_icol_, LoopInd)
       else
          ThicknessSnowSoilLayer(soa_icol_, LoopInd) = DepthSnowSoilLayer(soa_icol_, LoopInd-1) - DepthSnowSoilLayer(soa_icol_, LoopInd)
       endif
    enddo

    end associate

  end subroutine GeneralInitGlacier

end module NoahmpGpuGeneralInitGlacierMod
