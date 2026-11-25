module NoahmpGpuSnowAlbedoClassMod

!!! Compute snow albedo based on the CLASS scheme (Verseghy, 1991)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowAlbedoClass(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SNOWALB_CLASS
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: SnowAlbedoTmp         ! temporary snow albedo
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSwRadBand         => config_soa%domain%NumSwRadBand(soa_icol_)       ,& ! in,  number of solar radiation wave bands
              MainTimeStep         => config_soa%domain%MainTimeStep(soa_icol_)       ,& ! in,  noahmp main time step [s]
              SnowfallGround       => water_soa%flux%SnowfallGround(soa_icol_)        ,& ! in,  snowfall at ground [mm/s]
              SnowMassFullCoverOld => water_soa%param%SnowMassFullCoverOld(soa_icol_) ,& ! in,  new snow mass to fully cover old snow [mm]
              SnowAlbRefClass      => energy_soa%param%SnowAlbRefClass(soa_icol_)     ,& ! in,  reference snow albedo in CLASS scheme
              SnowAgeFacClass      => energy_soa%param%SnowAgeFacClass(soa_icol_)     ,& ! in,  snow aging e-folding time [s]
              SnowAlbFreshClass    => energy_soa%param%SnowAlbFreshClass(soa_icol_)   ,& ! in,  fresh snow albedo
              AlbedoSnowPrev       => energy_soa%state%AlbedoSnowPrev(soa_icol_)      ,& ! in,  snow albedo at last time step
              AlbedoSnowDir        => energy_soa%state%AlbedoSnowDir       ,& ! out, snow albedo for direct (1=vis, 2=nir)
              AlbedoSnowDif        => energy_soa%state%AlbedoSnowDif        & ! out, snow albedo for diffuse (1=vis, 2=nir)
             )
! ----------------------------------------------------------------------

    ! initialization
    AlbedoSnowDir(soa_icol_, 1:NumSwRadBand) = 0.0
    AlbedoSnowDif(soa_icol_, 1:NumSwRadBand) = 0.0

    ! when CosSolarZenithAngle > 0
    SnowAlbedoTmp = SnowAlbRefClass + (AlbedoSnowPrev-SnowAlbRefClass) * exp(-0.01*MainTimeStep/SnowAgeFacClass)

    ! 1 mm fresh snow(SWE) -- 10mm snow depth, assumed the fresh snow density 100kg/m3
    ! here assume 1cm snow depth will fully cover the old snow
    if ( SnowfallGround > 0.0 ) then
       SnowAlbedoTmp = SnowAlbedoTmp + min(SnowfallGround, SnowMassFullCoverOld/MainTimeStep) * &
                                       (SnowAlbFreshClass-SnowAlbedoTmp) / (SnowMassFullCoverOld/MainTimeStep)
    endif

    AlbedoSnowDif(soa_icol_, 1) = SnowAlbedoTmp
    AlbedoSnowDif(soa_icol_, 2) = SnowAlbedoTmp
    AlbedoSnowDir(soa_icol_, 1) = SnowAlbedoTmp
    AlbedoSnowDir(soa_icol_, 2) = SnowAlbedoTmp

    AlbedoSnowPrev   = SnowAlbedoTmp

    end associate

  end subroutine SnowAlbedoClass

end module NoahmpGpuSnowAlbedoClassMod
