module NoahmpGpuGroundRoughnessPropertyGlacierMod

!!! Compute glacier ground roughness length, displacement height, and surface reference height

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GroundRoughnessPropertyGlacier(noahmp)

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
    associate(                                                             &
              RefHeightAboveSfc => config_soa%domain%RefHeightAboveSfc(soa_icol_) ,& ! in,  reference height [m] above surface zero plane
              SnowDepth         => water_soa%state%SnowDepth(soa_icol_)           ,& ! in,  snow depth [m]
              RoughLenMomSnow   => energy_soa%param%RoughLenMomSnow(soa_icol_)    ,& ! in,  snow surface roughness length [m]
              RoughLenMomSfc    => energy_soa%state%RoughLenMomSfc(soa_icol_)     ,& ! out, roughness length [m], momentum, surface
              RoughLenMomGrd    => energy_soa%state%RoughLenMomGrd(soa_icol_)     ,& ! out, roughness length [m], momentum, ground
              ZeroPlaneDispSfc  => energy_soa%state%ZeroPlaneDispSfc(soa_icol_)   ,& ! out, surface zero plane displacement [m]
              ZeroPlaneDispGrd  => energy_soa%state%ZeroPlaneDispGrd(soa_icol_)   ,& ! out, ground zero plane displacement [m]
              RefHeightAboveGrd => energy_soa%state%RefHeightAboveGrd(soa_icol_)   & ! out, reference height [m] above ground
             )
! ----------------------------------------------------------------------

    ! ground roughness length
    RoughLenMomGrd    = RoughLenMomSnow
    RoughLenMomSfc    = RoughLenMomGrd

    ! surface roughness length and displacement height
    ZeroPlaneDispGrd  = SnowDepth
    ZeroPlaneDispSfc  = ZeroPlaneDispGrd

    ! reference height above ground
    RefHeightAboveGrd = ZeroPlaneDispSfc + RefHeightAboveSfc

    end associate

  end subroutine GroundRoughnessPropertyGlacier

end module NoahmpGpuGroundRoughnessPropertyGlacierMod
