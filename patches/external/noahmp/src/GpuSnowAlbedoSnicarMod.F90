module NoahmpGpuSnowAlbedoSnicarMod

!!! Compute snow albedo based on SNICAR scheme (Flanner et al. (2021) GMD)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowRadiationSnicarMod, only : SnowRadiationSnicar
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowAlbedoSnicar(noahmp)

! ------------------------ Code history -----------------------------------
! Implementation: T.-S. Lin, C. He, et al. (2025, JHM)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: FlagSwRadType  ! flag: 1 for direct-beam incident flux, 2 for diffuse incident flux
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                          &
              NumSwRadBand  => config_soa%domain%NumSwRadBand(soa_icol_) ,& ! in,  number of solar radiation wave bands
              AlbedoSnowDir => energy_soa%state%AlbedoSnowDir ,& ! out, snow albedo for direct (1=vis, 2=nir)
              AlbedoSnowDif => energy_soa%state%AlbedoSnowDif  & ! out, snow albedo for diffuse (1=vis, 2=nir)
             )
! ----------------------------------------------------------------------

    ! initialization
    AlbedoSnowDir(soa_icol_, 1:NumSwRadBand) = 0.0
    AlbedoSnowDif(soa_icol_, 1:NumSwRadBand) = 0.0

    FlagSwRadType = 1 ! Direct
    call SnowRadiationSnicar(noahmp,FlagSwRadType) 

    FlagSwRadType = 2 ! Diffuse
    call SnowRadiationSnicar(noahmp,FlagSwRadType)
    
    end associate

  end subroutine SnowAlbedoSnicar

end module NoahmpGpuSnowAlbedoSnicarMod
