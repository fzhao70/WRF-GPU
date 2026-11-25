module NoahmpGpuGroundRoughnessPropertyMod

!!! Compute ground roughness length, displacement height, and surface reference height

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GroundRoughnessProperty(noahmp, FlagVegSfc)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in ENERGY subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type), intent(inout) :: noahmp
    logical          , intent(in   ) :: FlagVegSfc          ! flag: true if vegetated surface
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                             &
              SurfaceType       => config_soa%domain%SurfaceType(soa_icol_)       ,& ! in,  surface type 1-soil; 2-lake
              RefHeightAboveSfc => config_soa%domain%RefHeightAboveSfc(soa_icol_) ,& ! in,  reference height [m] above surface zero plane
              FlagUrban         => config_soa%domain%FlagUrban(soa_icol_)         ,& ! in,  logical flag for urban grid
              SnowCoverFrac     => water_soa%state%SnowCoverFrac(soa_icol_)       ,& ! in,  snow cover fraction
              SnowDepth         => water_soa%state%SnowDepth(soa_icol_)           ,& ! in,  snow depth [m]
              HeightCanopyTop   => energy_soa%param%HeightCanopyTop(soa_icol_)    ,& ! in,  top of canopy [m]
              RoughLenMomVeg    => energy_soa%param%RoughLenMomVeg(soa_icol_)     ,& ! in,  momentum roughness length vegetated [m]
              RoughLenMomSnow   => energy_soa%param%RoughLenMomSnow(soa_icol_)    ,& ! in,  snow surface roughness length [m]
              RoughLenMomSoil   => energy_soa%param%RoughLenMomSoil(soa_icol_)    ,& ! in,  bare-soil roughness length [m]
              RoughLenMomLake   => energy_soa%param%RoughLenMomLake(soa_icol_)    ,& ! in,  lake surface roughness length [m]
              TemperatureGrd    => energy_soa%state%TemperatureGrd(soa_icol_)     ,& ! in,  ground temperature [K]
              RoughLenMomSfc    => energy_soa%state%RoughLenMomSfc(soa_icol_)     ,& ! out, roughness length [m], momentum, surface
              RoughLenMomGrd    => energy_soa%state%RoughLenMomGrd(soa_icol_)     ,& ! out, roughness length [m], momentum, ground
              ZeroPlaneDispSfc  => energy_soa%state%ZeroPlaneDispSfc(soa_icol_)   ,& ! out, surface zero plane displacement [m]
              ZeroPlaneDispGrd  => energy_soa%state%ZeroPlaneDispGrd(soa_icol_)   ,& ! out, ground zero plane displacement [m]
              RefHeightAboveGrd => energy_soa%state%RefHeightAboveGrd(soa_icol_)   & ! out, reference height [m] above ground
             )
! ----------------------------------------------------------------------

    ! ground roughness length
    if ( SurfaceType == 2 ) then ! Lake 
       if ( TemperatureGrd <= ConstFreezePoint ) then
          RoughLenMomGrd = RoughLenMomLake * (1.0-SnowCoverFrac) + SnowCoverFrac * RoughLenMomSnow
       else
          RoughLenMomGrd = RoughLenMomLake
       endif
    else                         ! soil
       RoughLenMomGrd    = RoughLenMomSoil * (1.0-SnowCoverFrac) + SnowCoverFrac * RoughLenMomSnow
    endif

    ! surface roughness length and displacement height
    ZeroPlaneDispGrd     = SnowDepth
    if ( FlagVegSfc .eqv. .true. ) then
       RoughLenMomSfc    = RoughLenMomVeg
       ZeroPlaneDispSfc  = 0.65 * HeightCanopyTop
       if ( SnowDepth > ZeroPlaneDispSfc ) ZeroPlaneDispSfc = SnowDepth
    else
       RoughLenMomSfc    = RoughLenMomGrd
       ZeroPlaneDispSfc  = ZeroPlaneDispGrd
    endif

    ! special case for urban
    if ( FlagUrban .eqv. .true. ) then
       RoughLenMomGrd    = RoughLenMomVeg
       ZeroPlaneDispGrd  = 0.65 * HeightCanopyTop
       RoughLenMomSfc    = RoughLenMomGrd
       ZeroPlaneDispSfc  = ZeroPlaneDispGrd
    endif

    ! reference height above ground
    RefHeightAboveGrd    = ZeroPlaneDispSfc + RefHeightAboveSfc
    if ( ZeroPlaneDispGrd >= RefHeightAboveGrd ) RefHeightAboveGrd = ZeroPlaneDispGrd + RefHeightAboveSfc

    end associate

  end subroutine GroundRoughnessProperty

end module NoahmpGpuGroundRoughnessPropertyMod
