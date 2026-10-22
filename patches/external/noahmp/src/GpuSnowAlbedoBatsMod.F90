module NoahmpGpuSnowAlbedoBatsMod

!!! Compute snow albedo based on BATS scheme (Yang et al. (1997) J.of Climate)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowAlbedoBats(noahmp)

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SNOWALB_BATS
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: ZenithAngFac        ! solar zenith angle correction factor
    real(kind=kind_noahmp)           :: ZenithAngFacTmp     ! temperary zenith angle correction factor
    real(kind=kind_noahmp)           :: SolarAngleFac2      ! 2.0 * SolarAngleFac
    real(kind=kind_noahmp)           :: SolarAngleFac1      ! 1 / SolarAngleFac
    real(kind=kind_noahmp)           :: SolarAngleFac       ! adjustable solar zenith angle factor
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSwRadBand        => config_soa%domain%NumSwRadBand(soa_icol_)        ,& ! in,  number of solar radiation wave bands
              CosSolarZenithAngle => config_soa%domain%CosSolarZenithAngle(soa_icol_) ,& ! in,  cosine solar zenith angle
              SolarZenithAdjBats  => energy_soa%param%SolarZenithAdjBats(soa_icol_)   ,& ! in,  zenith angle snow albedo adjustment
              FreshSnoAlbVisBats  => energy_soa%param%FreshSnoAlbVisBats(soa_icol_)   ,& ! in,  new snow visible albedo
              FreshSnoAlbNirBats  => energy_soa%param%FreshSnoAlbNirBats(soa_icol_)   ,& ! in,  new snow NIR albedo
              SnoAgeFacDifVisBats => energy_soa%param%SnoAgeFacDifVisBats(soa_icol_)  ,& ! in,  age factor for diffuse visible snow albedo
              SnoAgeFacDifNirBats => energy_soa%param%SnoAgeFacDifNirBats(soa_icol_)  ,& ! in,  age factor for diffuse NIR snow albedo
              SzaFacDirVisBats    => energy_soa%param%SzaFacDirVisBats(soa_icol_)     ,& ! in,  cosz factor for direct visible snow albedo
              SzaFacDirNirBats    => energy_soa%param%SzaFacDirNirBats(soa_icol_)     ,& ! in,  cosz factor for direct NIR snow albedo
              SnowAgeFac          => energy_soa%state%SnowAgeFac(soa_icol_)           ,& ! in,  snow age factor
              AlbedoSnowDir       => energy_soa%state%AlbedoSnowDir        ,& ! out, snow albedo for direct(1=vis, 2=nir)
              AlbedoSnowDif       => energy_soa%state%AlbedoSnowDif         & ! out, snow albedo for diffuse(1=vis, 2=nir)
             )
! ----------------------------------------------------------------------

    ! initialization
    AlbedoSnowDir(soa_icol_, 1:NumSwRadBand) = 0.0
    AlbedoSnowDif(soa_icol_, 1:NumSwRadBand) = 0.0

    ! when CosSolarZenithAngle > 0
    SolarAngleFac    = SolarZenithAdjBats
    SolarAngleFac1   = 1.0 / SolarAngleFac
    SolarAngleFac2   = 2.0 * SolarAngleFac
    ZenithAngFacTmp  = (1.0 + SolarAngleFac1) / (1.0 + SolarAngleFac2*CosSolarZenithAngle) - SolarAngleFac1
    ZenithAngFac     = amax1(ZenithAngFacTmp, 0.0)
    AlbedoSnowDif(soa_icol_, 1) = FreshSnoAlbVisBats * (1.0 - SnoAgeFacDifVisBats * SnowAgeFac)
    AlbedoSnowDif(soa_icol_, 2) = FreshSnoAlbNirBats * (1.0 - SnoAgeFacDifNirBats * SnowAgeFac)
    AlbedoSnowDir(soa_icol_, 1) = AlbedoSnowDif(soa_icol_, 1) + SzaFacDirVisBats * ZenithAngFac * (1.0 - AlbedoSnowDif(soa_icol_, 1))
    AlbedoSnowDir(soa_icol_, 2) = AlbedoSnowDif(soa_icol_, 2) + SzaFacDirNirBats * ZenithAngFac * (1.0 - AlbedoSnowDif(soa_icol_, 2))

    end associate

  end subroutine SnowAlbedoBats

end module NoahmpGpuSnowAlbedoBatsMod
