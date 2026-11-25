module NoahmpGpuSurfaceEmissivityGlacierMod

!!! Compute glacier surface longwave emissivity

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SurfaceEmissivityGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in ENERGY_GLACIER subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                          &
              EmissivitySnow   => energy_soa%param%EmissivitySnow(soa_icol_)   ,& ! in,  snow emissivity
              EmissivityIceSfc => energy_soa%param%EmissivityIceSfc(soa_icol_) ,& ! in,  emissivity ice surface
              SnowCoverFrac    => water_soa%state%SnowCoverFrac(soa_icol_)     ,& ! in,  snow cover fraction
              EmissivityGrd    => energy_soa%state%EmissivityGrd(soa_icol_)    ,& ! out, ground emissivity
              EmissivitySfc    => energy_soa%state%EmissivitySfc(soa_icol_)     & ! out, surface emissivity
             )
! ----------------------------------------------------------------------

    ! ground emissivity
    EmissivityGrd = EmissivityIceSfc * (1.0 - SnowCoverFrac) + EmissivitySnow * SnowCoverFrac

    ! surface emissivity
    EmissivitySfc = EmissivityGrd

    end associate

  end subroutine SurfaceEmissivityGlacier

end module NoahmpGpuSurfaceEmissivityGlacierMod
