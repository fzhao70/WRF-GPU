module NoahmpGpuSoilWaterSupercoolNiu06Mod

!!! Calculate amount of supercooled liquid soil water content if soil temperature < freezing point
!!! This solution does not use iteration (Niu and Yang, 2006 JHM).

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SoilWaterSupercoolNiu06(noahmp, IndSoil, SoilWatSupercool, SoilTemperature)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: embedded in PHASECHANGE
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type)     , intent(inout) :: noahmp
    integer               , intent(in   ) :: IndSoil              ! soil layer index
    real(kind=kind_noahmp), intent(in   ) :: SoilTemperature      ! soil temperature [K]
    real(kind=kind_noahmp), intent(out  ) :: SoilWatSupercool     ! soil supercooled liquid water content [m3/m3]

! local variable
    real(kind=kind_noahmp)                :: SoilWatPotFrz                  ! frozen water potential [mm]
    integer :: soa_icol_

! -----------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              SoilExpCoeffB       => water_soa%param%SoilExpCoeffB         ,& ! in,  soil B parameter
              SoilMatPotentialSat => water_soa%param%SoilMatPotentialSat   ,& ! in,  saturated soil matric potential [m]
              SoilMoistureSat     => water_soa%param%SoilMoistureSat        & ! in,  saturated value of soil moisture [m3/m3]
             )
! -----------------------------------------------------------------------------

    SoilWatPotFrz    = ConstLatHeatFusion * (ConstFreezePoint - SoilTemperature) / (ConstGravityAcc * SoilTemperature)
    SoilWatSupercool = SoilMoistureSat(soa_icol_, IndSoil) * (SoilWatPotFrz / SoilMatPotentialSat(soa_icol_, IndSoil))**(-1.0/SoilExpCoeffB(soa_icol_, IndSoil))

    end associate

  end subroutine SoilWaterSupercoolNiu06

end module NoahmpGpuSoilWaterSupercoolNiu06Mod
