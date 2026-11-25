module NoahmpGpuGroundAlbedoGlacierMod

!!! Compute glacier ground albedo based on snow and ice albedo

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GroundAlbedoGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: RADIATION_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndSwBnd      ! solar radiation band index
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                    &
              NumSwRadBand  => config_soa%domain%NumSwRadBand(soa_icol_) ,& ! in,  number of solar radiation wave bands
              SnowCoverFrac => water_soa%state%SnowCoverFrac(soa_icol_)  ,& ! in,  snow cover fraction
              AlbedoLandIce => energy_soa%param%AlbedoLandIce ,& ! in,  albedo land ice: 1=vis, 2=nir
              AlbedoSnowDir => energy_soa%state%AlbedoSnowDir ,& ! in,  snow albedo for direct(1=vis, 2=nir)
              AlbedoSnowDif => energy_soa%state%AlbedoSnowDif ,& ! in,  snow albedo for diffuse(1=vis, 2=nir)
              AlbedoGrdDir  => energy_soa%state%AlbedoGrdDir  ,& ! out, ground albedo (direct beam: vis, nir)
              AlbedoGrdDif  => energy_soa%state%AlbedoGrdDif   & ! out, ground albedo (diffuse: vis, nir)
             )
! ----------------------------------------------------------------------

    do IndSwBnd = 1, NumSwRadBand

       AlbedoGrdDir(soa_icol_, IndSwBnd) = AlbedoLandIce(soa_icol_, IndSwBnd)*(1.0-SnowCoverFrac) + AlbedoSnowDir(soa_icol_, IndSwBnd)*SnowCoverFrac
       AlbedoGrdDif(soa_icol_, IndSwBnd) = AlbedoLandIce(soa_icol_, IndSwBnd)*(1.0-SnowCoverFrac) + AlbedoSnowDif(soa_icol_, IndSwBnd)*SnowCoverFrac

    enddo

    end associate

  end subroutine GroundAlbedoGlacier

end module NoahmpGpuGroundAlbedoGlacierMod
