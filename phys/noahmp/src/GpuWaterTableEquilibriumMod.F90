module NoahmpGpuWaterTableEquilibriumMod

!!! Calculate equilibrium water table depth (Niu et al., 2005)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine WaterTableEquilibrium(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: ZWTEQ
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndSoil                           ! do-loop index
    integer, parameter               :: NumSoilFineLy = 100               ! no. of fine soil layers of 6m soil
    real(kind=kind_noahmp)           :: WatDeficitCoarse                  ! water deficit from coarse (4-L) soil moisture profile
    real(kind=kind_noahmp)           :: WatDeficitFine                    ! water deficit from fine (100-L) soil moisture profile
    real(kind=kind_noahmp)           :: ThickSoilFineLy                   ! layer thickness of the 100-L soil layers to 6.0 m
    real(kind=kind_noahmp)           :: TmpVar                            ! temporary variable
    real(kind=kind_noahmp), dimension(1:NumSoilFineLy) :: DepthSoilFineLy ! layer-bottom depth of the 100-L soil layers to 6.0 m
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,  number of soil layers
              DepthSoilLayer         => config_soa%domain%DepthSoilLayer         ,& ! in,  depth [m] of layer-bottom from soil surface
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,  thickness of snow/soil layers [m]
              SoilLiqWater           => water_soa%state%SoilLiqWater             ,& ! in,  soil water content [m3/m3]
              SoilMoistureSat        => water_soa%param%SoilMoistureSat          ,& ! in,  saturated value of soil moisture [m3/m3]
              SoilMatPotentialSat    => water_soa%param%SoilMatPotentialSat      ,& ! in,  saturated soil matric potential [m]
              SoilExpCoeffB          => water_soa%param%SoilExpCoeffB            ,& ! in,  soil B parameter
              WaterTableDepth        => water_soa%state%WaterTableDepth(soa_icol_)           & ! out, water table depth [m]
             )
! ----------------------------------------------------------------------

    DepthSoilFineLy(1:NumSoilFineLy) = 0.0
    WatDeficitCoarse                 = 0.0
    do IndSoil = 1, NumSoilLayer
       WatDeficitCoarse = WatDeficitCoarse + (SoilMoistureSat(soa_icol_, 1) - SoilLiqWater(soa_icol_, IndSoil)) * &
                                             ThicknessSnowSoilLayer(soa_icol_, IndSoil)   ! [m]
    enddo

    ThickSoilFineLy = 3.0 * (-DepthSoilLayer(soa_icol_, NumSoilLayer)) / NumSoilFineLy
    do IndSoil = 1, NumSoilFineLy
       DepthSoilFineLy(IndSoil) = float(IndSoil) * ThickSoilFineLy
    enddo

    WaterTableDepth = -3.0 * DepthSoilLayer(soa_icol_, NumSoilLayer) - 0.001              ! initial value [m]

    WatDeficitFine = 0.0
    do IndSoil = 1, NumSoilFineLy
       TmpVar         = 1.0 + (WaterTableDepth - DepthSoilFineLy(IndSoil)) / SoilMatPotentialSat(soa_icol_, 1)
       WatDeficitFine = WatDeficitFine + SoilMoistureSat(soa_icol_, 1) * &
                                         (1.0 - TmpVar**(-1.0/SoilExpCoeffB(soa_icol_, 1))) * ThickSoilFineLy
       if ( abs(WatDeficitFine-WatDeficitCoarse) <= 0.01 ) then
          WaterTableDepth = DepthSoilFineLy(IndSoil)
          exit
       endif
    enddo

    end associate

  end subroutine WaterTableEquilibrium

end module NoahmpGpuWaterTableEquilibriumMod
