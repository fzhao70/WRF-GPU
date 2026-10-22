module NoahmpGpuGroundAlbedoMod

!!! Compute ground albedo based on soil and snow albedo

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GroundAlbedo(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: GROUNDALB
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndSwBnd             ! solar radiation band index
    real(kind=kind_noahmp)           :: AlbedoSoilAdjWet     ! soil water correction factor for soil albedo
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSwRadBand        => config_soa%domain%NumSwRadBand(soa_icol_)        ,& ! in,  number of solar radiation wave bands
              SurfaceType         => config_soa%domain%SurfaceType(soa_icol_)         ,& ! in,  surface type 1-soil; 2-lake
              CosSolarZenithAngle => config_soa%domain%CosSolarZenithAngle(soa_icol_) ,& ! in,  cosine solar zenith angle
              SnowCoverFrac       => water_soa%state%SnowCoverFrac(soa_icol_)         ,& ! in,  snow cover fraction
              SoilMoisture        => water_soa%state%SoilMoisture          ,& ! in,  total soil moisture [m3/m3]
              AlbedoSoilSat       => energy_soa%param%AlbedoSoilSat        ,& ! in,  saturated soil albedos: 1=vis, 2=nir
              AlbedoSoilDry       => energy_soa%param%AlbedoSoilDry        ,& ! in,  dry soil albedos: 1=vis, 2=nir
              AlbedoLakeFrz       => energy_soa%param%AlbedoLakeFrz        ,& ! in,  albedo frozen lakes: 1=vis, 2=nir
              TemperatureGrd      => energy_soa%state%TemperatureGrd(soa_icol_)       ,& ! in,  ground temperature [K]
              AlbedoSnowDir       => energy_soa%state%AlbedoSnowDir        ,& ! in,  snow albedo for direct(1=vis, 2=nir)
              AlbedoSnowDif       => energy_soa%state%AlbedoSnowDif        ,& ! in,  snow albedo for diffuse(1=vis, 2=nir)
              AlbedoSoilDir       => energy_soa%state%AlbedoSoilDir        ,& ! out, soil albedo (direct)
              AlbedoSoilDif       => energy_soa%state%AlbedoSoilDif        ,& ! out, soil albedo (diffuse)
              AlbedoGrdDir        => energy_soa%state%AlbedoGrdDir         ,& ! out, ground albedo (direct beam: vis, nir)
              AlbedoGrdDif        => energy_soa%state%AlbedoGrdDif          & ! out, ground albedo (diffuse: vis, nir)
             )
! ----------------------------------------------------------------------

    do IndSwBnd = 1, NumSwRadBand

       AlbedoSoilAdjWet = max(0.11-0.40*SoilMoisture(soa_icol_, 1), 0.0)

       if ( SurfaceType == 1 )  then                      ! soil
          AlbedoSoilDir(soa_icol_, IndSwBnd) = min(AlbedoSoilSat(soa_icol_, IndSwBnd)+AlbedoSoilAdjWet, AlbedoSoilDry(soa_icol_, IndSwBnd))
          AlbedoSoilDif(soa_icol_, IndSwBnd) = AlbedoSoilDir(soa_icol_, IndSwBnd)
       elseif ( TemperatureGrd > ConstFreezePoint ) then  ! unfrozen lake, wetland
          AlbedoSoilDir(soa_icol_, IndSwBnd) = 0.06 / (max(0.01, CosSolarZenithAngle)**1.7+0.15)
          AlbedoSoilDif(soa_icol_, IndSwBnd) = 0.06
       else                                               ! frozen lake, wetland
          AlbedoSoilDir(soa_icol_, IndSwBnd) = AlbedoLakeFrz(soa_icol_, IndSwBnd)
          AlbedoSoilDif(soa_icol_, IndSwBnd) = AlbedoSoilDir(soa_icol_, IndSwBnd)
       endif

       AlbedoGrdDir(soa_icol_, IndSwBnd) = AlbedoSoilDir(soa_icol_, IndSwBnd)*(1.0-SnowCoverFrac) + AlbedoSnowDir(soa_icol_, IndSwBnd)*SnowCoverFrac
       AlbedoGrdDif(soa_icol_, IndSwBnd) = AlbedoSoilDif(soa_icol_, IndSwBnd)*(1.0-SnowCoverFrac) + AlbedoSnowDif(soa_icol_, IndSwBnd)*SnowCoverFrac

    enddo

    end associate

  end subroutine GroundAlbedo

end module NoahmpGpuGroundAlbedoMod
