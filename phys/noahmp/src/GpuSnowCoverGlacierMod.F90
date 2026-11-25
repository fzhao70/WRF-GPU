module NoahmpGpuSnowCoverGlacierMod

!!! Compute glacier ground snow cover fraction

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SnowCoverGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in RADIATION_GLACIER subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! local variable

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                     &
              SnowWaterEquiv => water_soa%state%SnowWaterEquiv(soa_icol_) ,& ! in,  snow water equivalent [mm]
              SnowCoverFrac  => water_soa%state%SnowCoverFrac(soa_icol_)   & ! out, snow cover fraction
             )
! ----------------------------------------------------------------------

    SnowCoverFrac = 0.0
    if ( SnowWaterEquiv > 0.0 ) SnowCoverFrac = 1.0

    end associate

  end subroutine SnowCoverGlacier

end module NoahmpGpuSnowCoverGlacierMod
