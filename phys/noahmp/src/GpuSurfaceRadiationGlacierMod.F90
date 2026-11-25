module NoahmpGpuSurfaceRadiationGlacierMod

!!! Compute glacier surface radiative fluxes (absorption and reflection)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SurfaceRadiationGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: RADIATION_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! Fixed glacier scratch bounds: capability requires NSNOW=3 and NSOIL=4.
! local variable
    integer                                             :: IndBand                 ! waveband indices (1=vis, 2=nir)
    integer                                             :: IndLoop                 ! snow and soil layer loop
    real(kind=kind_noahmp)                              :: RadSwAbsGrdTmp          ! ground absorbed solar radiation [W/m2]
    real(kind=kind_noahmp)                              :: RadSwReflGrdTmp         ! ground reflected solar radiation [W/m2]
    real(kind=kind_noahmp), dimension(-2:1,1:2) :: FracRadSwAbsSnowDirMean ! direct solar flux factor absorbed by snow [frc] scaling
    real(kind=kind_noahmp), dimension(-2:1,1:2) :: FracRadSwAbsSnowDifMean ! diffuse solar flux factor absorbed by snow [frc] scaling
    integer :: soa_icol_

! -----------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                  &
              NumSwRadBand          => config_soa%domain%NumSwRadBand(soa_icol_)       ,& ! in,  number of solar radiation wave bands
              NumSnowLayerMax       => config_soa%domain%NumSnowLayerMax(soa_icol_)    ,& ! in,  maximum number of snow layers
              NumSnowLayerNeg       => config_soa%domain%NumSnowLayerNeg(soa_icol_)    ,& ! in,  actual number of snow layers (negative)
              OptSnowAlbedo         => config_soa%nmlist%OptSnowAlbedo(soa_icol_)      ,& ! in,  options for ground snow surface albedo
              RadSwDownDir          => energy_soa%flux%RadSwDownDir         ,& ! in,  incoming direct solar radiation [W/m2]
              RadSwDownDif          => energy_soa%flux%RadSwDownDif         ,& ! in,  incoming diffuse solar radiation [W/m2]
              FracRadSwAbsSnowDir   => energy_soa%flux%FracRadSwAbsSnowDir  ,& ! in,  direct solar flux factor absorbed by snow [frc]
              FracRadSwAbsSnowDif   => energy_soa%flux%FracRadSwAbsSnowDif  ,& ! in,  diffuse solar flux factor absorbed by snow [frc]
              AlbedoGrdDir          => energy_soa%state%AlbedoGrdDir        ,& ! in,  ground albedo (direct beam: vis, nir)
              AlbedoGrdDif          => energy_soa%state%AlbedoGrdDif        ,& ! in,  ground albedo (diffuse: vis, nir)
              AlbedoSnowDir         => energy_soa%state%AlbedoSnowDir       ,& ! in,  snow albedo for direct(1=vis, 2=nir)
              AlbedoSnowDif         => energy_soa%state%AlbedoSnowDif       ,& ! in,  snow albedo for diffuse(1=vis, 2=nir)
              SnowCoverFrac         => water_soa%state%SnowCoverFrac(soa_icol_)        ,& ! in,  snow cover fraction
              AlbedoLandIce         => energy_soa%param%AlbedoLandIce       ,& ! in,  albedo land ice: 1=vis, 2=nir
              RadSwAbsGrd           => energy_soa%flux%RadSwAbsGrd(soa_icol_)          ,& ! out, solar radiation absorbed by ground [W/m2]
              RadSwAbsSfc           => energy_soa%flux%RadSwAbsSfc(soa_icol_)          ,& ! out, total absorbed solar radiation [W/m2]
              RadSwReflSfc          => energy_soa%flux%RadSwReflSfc(soa_icol_)         ,& ! out, total reflected solar radiation [W/m2]
              RadSwAbsSnowSoilLayer => energy_soa%flux%RadSwAbsSnowSoilLayer & ! out, total absorbed solar radiation by snow for each layer [W/m2]
             )
! ----------------------------------------------------------------------

    ! initialization
    RadSwAbsGrd  = 0.0
    RadSwAbsSfc  = 0.0
    RadSwReflSfc = 0.0
    if ( OptSnowAlbedo == 3 ) then
       FracRadSwAbsSnowDirMean(:,:) = 0.0
       FracRadSwAbsSnowDifMean(:,:) = 0.0
       RadSwAbsSnowSoilLayer(soa_icol_, :)     = 0.0
    endif

    ! aggretate radiative flux
    do IndBand = 1, NumSwRadBand
       ! solar radiation absorbed by glacier surface
       RadSwAbsGrdTmp  = RadSwDownDir(soa_icol_, IndBand) * (1.0 - AlbedoGrdDir(soa_icol_, IndBand)) + &
                         RadSwDownDif(soa_icol_, IndBand) * (1.0 - AlbedoGrdDif(soa_icol_, IndBand))
       RadSwAbsGrd     = RadSwAbsGrd + RadSwAbsGrdTmp
       RadSwAbsSfc     = RadSwAbsSfc + RadSwAbsGrdTmp
      
       ! solar radiation reflected by glacier surface
       RadSwReflGrdTmp = RadSwDownDir(soa_icol_, IndBand) * AlbedoGrdDir(soa_icol_, IndBand) + &
                         RadSwDownDif(soa_icol_, IndBand) * AlbedoGrdDif(soa_icol_, IndBand)
       RadSwReflSfc    = RadSwReflSfc + RadSwReflGrdTmp

       if ( OptSnowAlbedo == 3 ) then
          do IndLoop = -NumSnowLayerMax+1, 1, 1
             FracRadSwAbsSnowDirMean(IndLoop,IndBand) = FracRadSwAbsSnowDir(soa_icol_, IndLoop,IndBand) * SnowCoverFrac +    &
                                                        ((1.0 - SnowCoverFrac) * (1.0 - AlbedoLandIce(soa_icol_, IndBand)) * &
                                                        (FracRadSwAbsSnowDir(soa_icol_, IndLoop,IndBand)/(1.0-AlbedoSnowDir(soa_icol_, IndBand))))
             FracRadSwAbsSnowDifMean(IndLoop,IndBand) = FracRadSwAbsSnowDif(soa_icol_, IndLoop,IndBand) * SnowCoverFrac +    &
                                                        ((1.0 - SnowCoverFrac) * (1.0 - AlbedoLandIce(soa_icol_, IndBand)) * &
                                                        (FracRadSwAbsSnowDif(soa_icol_, IndLoop,IndBand)/(1.0-AlbedoSnowDif(soa_icol_, IndBand))))
             RadSwAbsSnowSoilLayer(soa_icol_, IndLoop) = RadSwAbsSnowSoilLayer(soa_icol_, IndLoop) + &
                                              RadSwDownDir(soa_icol_, IndBand) * FracRadSwAbsSnowDirMean(IndLoop,IndBand) +  &
                                              RadSwDownDif(soa_icol_, IndBand) * FracRadSwAbsSnowDifMean(IndLoop,IndBand)
          enddo
       endif
    enddo

    if (OptSnowAlbedo == 3 .and. NumSnowLayerNeg == 0) then
       RadSwAbsSnowSoilLayer(soa_icol_, :) = 0.0
       RadSwAbsSnowSoilLayer(soa_icol_, 1) = RadSwAbsGrd
    endif


    end associate

  end subroutine SurfaceRadiationGlacier

end module NoahmpGpuSurfaceRadiationGlacierMod
