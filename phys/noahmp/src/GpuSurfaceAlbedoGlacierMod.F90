module NoahmpGpuSurfaceAlbedoGlacierMod

!!! Compute glacier surface albedo

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowAlbedoClassMod,     only : SnowAlbedoClass
  use NoahmpGpuGroundAlbedoGlacierMod, only : GroundAlbedoGlacier
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SurfaceAlbedoGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: RADIATION_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndBand       ! solar band index
    integer :: soa_icol_
    integer :: nmp_k

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSwRadBand        => config_soa%domain%NumSwRadBand(soa_icol_)        ,& ! in,  number of solar radiation wave bands
              CosSolarZenithAngle => config_soa%domain%CosSolarZenithAngle(soa_icol_) ,& ! in,  cosine solar zenith angle
              OptSnowAlbedo       => config_soa%nmlist%OptSnowAlbedo(soa_icol_)       ,& ! in,  options for ground snow surface albedo
              AlbedoGrdDir        => energy_soa%state%AlbedoGrdDir         ,& ! out, ground albedo (direct beam: vis, nir)
              AlbedoGrdDif        => energy_soa%state%AlbedoGrdDif         ,& ! out, ground albedo (diffuse: vis, nir)
              AlbedoSnowDir       => energy_soa%state%AlbedoSnowDir        ,& ! out, snow albedo for direct(1=vis, 2=nir)
              AlbedoSnowDif       => energy_soa%state%AlbedoSnowDif        ,& ! out, snow albedo for diffuse(1=vis, 2=nir)
              AlbedoSfcDir        => energy_soa%state%AlbedoSfcDir         ,& ! out, surface albedo (direct)
              AlbedoSfcDif        => energy_soa%state%AlbedoSfcDif         ,& ! out, surface albedo (diffuse)              
              FracRadSwAbsSnowDir => energy_soa%flux%FracRadSwAbsSnowDir   ,& ! out, direct solar flux factor absorbed by snow [frc]
              FracRadSwAbsSnowDif => energy_soa%flux%FracRadSwAbsSnowDif    & ! out, diffuse solar flux factor absorbed by snow [frc]
             )
! ----------------------------------------------------------------------

    ! initialization
    do IndBand = 1, NumSwRadBand
       AlbedoSfcDir (soa_icol_, IndBand) = 0.0
       AlbedoSfcDif (soa_icol_, IndBand) = 0.0
       AlbedoGrdDir (soa_icol_, IndBand) = 0.0
       AlbedoGrdDif (soa_icol_, IndBand) = 0.0
       AlbedoSnowDir(soa_icol_, IndBand) = 0.0
       AlbedoSnowDif(soa_icol_, IndBand) = 0.0
    enddo

    ! Capability requires CLASS albedo (IOPT_ALB=2); BATS and SNICAR stay on the host.

    ! solar radiation process is only done if there is light
    if ( CosSolarZenithAngle > 0 ) then

       ! snow albedo
       if ( OptSnowAlbedo == 2 ) call SnowAlbedoClass(noahmp)

       ! ground albedo
       call GroundAlbedoGlacier(noahmp)

       ! surface albedo
       ! phase22/06: explicit loops; the strided-section copies made device-heap temporaries (malloc/free)
       do nmp_k = lbound(AlbedoSfcDir,2), ubound(AlbedoSfcDir,2)
          AlbedoSfcDir(soa_icol_, nmp_k) = AlbedoGrdDir(soa_icol_, nmp_k)
       enddo
       do nmp_k = lbound(AlbedoSfcDif,2), ubound(AlbedoSfcDif,2)
          AlbedoSfcDif(soa_icol_, nmp_k) = AlbedoGrdDif(soa_icol_, nmp_k)
       enddo

    endif  ! CosSolarZenithAngle > 0

    end associate

  end subroutine SurfaceAlbedoGlacier

end module NoahmpGpuSurfaceAlbedoGlacierMod
