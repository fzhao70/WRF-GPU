module NoahmpGpuSurfaceRadiationMod

!!! Compute surface (ground and vegetation) radiative fluxes (absorption and reflection)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SurfaceRadiation(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SURRAD
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                                             :: IndBand                 ! waveband indices (1=vis, 2=nir)
    integer                                             :: IndLoop                 ! snow and soil layer loop
    real(kind=kind_noahmp)                              :: MinThr                  ! prevents overflow for division by zero
    real(kind=kind_noahmp)                              :: RadSwAbsGrdTmp          ! ground absorbed solar radiation [W/m2]
    real(kind=kind_noahmp)                              :: RadSwReflSfcNir         ! surface reflected solar radiation NIR [W/m2]
    real(kind=kind_noahmp)                              :: RadSwReflSfcVis         ! surface reflected solar radiation VIS [W/m2]
    real(kind=kind_noahmp)                              :: LeafAreaIndFrac         ! leaf area fraction of canopy
    real(kind=kind_noahmp)                              :: RadSwTranGrdDir         ! transmitted solar radiation at ground: direct [W/m2]
    real(kind=kind_noahmp)                              :: RadSwTranGrdDif         ! transmitted solar radiation at ground: diffuse [W/m2]
    real(kind=kind_noahmp), dimension(1:2)   :: RadSwAbsCanDir ! direct beam absorbed by canopy [W/m2]
    real(kind=kind_noahmp), dimension(1:2)   :: RadSwAbsCanDif ! diffuse radiation absorbed by canopy [W/m2]
    real(kind=kind_noahmp), dimension(-2:1,1:2) :: FracRadSwAbsSnowDirMean ! direct solar flux factor absorbed by snow [frc] scaling
    real(kind=kind_noahmp), dimension(-2:1,1:2) :: FracRadSwAbsSnowDifMean ! diffuse solar flux factor absorbed by snow [frc] scaling
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                   &
              NumSwRadBand          => config_soa%domain%NumSwRadBand(soa_icol_)        ,& ! in,  number of solar radiation wave bands
              OptSnowAlbedo         => config_soa%nmlist%OptSnowAlbedo(soa_icol_)       ,& ! in,  options for ground snow surface albedo
              NumSnowLayerMax       => config_soa%domain%NumSnowLayerMax(soa_icol_)     ,& ! in,  maximum number of snow layers 
              NumSnowLayerNeg       => config_soa%domain%NumSnowLayerNeg(soa_icol_)     ,& ! in,  actual number of snow layers (negative)
              SnowCoverFrac         => water_soa%state%SnowCoverFrac(soa_icol_)         ,& ! in,  snow cover fraction
              LeafAreaIndEff        => energy_soa%state%LeafAreaIndEff(soa_icol_)       ,& ! in,  leaf area index, after burying by snow
              VegAreaIndEff         => energy_soa%state%VegAreaIndEff(soa_icol_)        ,& ! in,  one-sided leaf+stem area index [m2/m2]
              CanopySunlitFrac      => energy_soa%state%CanopySunlitFrac(soa_icol_)     ,& ! in,  sunlit fraction of canopy
              CanopyShadeFrac       => energy_soa%state%CanopyShadeFrac(soa_icol_)      ,& ! in,  shaded fraction of canopy
              LeafAreaIndSunlit     => energy_soa%state%LeafAreaIndSunlit(soa_icol_)    ,& ! in,  sunlit leaf area
              LeafAreaIndShade      => energy_soa%state%LeafAreaIndShade(soa_icol_)     ,& ! in,  shaded leaf area
              AlbedoGrdDir          => energy_soa%state%AlbedoGrdDir         ,& ! in,  ground albedo (direct beam: vis, nir)
              AlbedoGrdDif          => energy_soa%state%AlbedoGrdDif         ,& ! in,  ground albedo (diffuse: vis, nir)
              AlbedoSfcDir          => energy_soa%state%AlbedoSfcDir         ,& ! in,  surface albedo (direct)
              AlbedoSfcDif          => energy_soa%state%AlbedoSfcDif         ,& ! in,  surface albedo (diffuse)
              AlbedoSnowDir         => energy_soa%state%AlbedoSnowDir        ,& ! in,  snow albedo for direct(1=vis, 2=nir)
              AlbedoSnowDif         => energy_soa%state%AlbedoSnowDif        ,& ! in,  snow albedo for diffuse(1=vis, 2=nir)
              AlbedoSoilDir         => energy_soa%state%AlbedoSoilDir        ,& ! in,  soil albedo (direct)
              AlbedoSoilDif         => energy_soa%state%AlbedoSoilDif        ,& ! in,  soil albedo (diffuse)
              RadSwDownDir          => energy_soa%flux%RadSwDownDir          ,& ! in,  incoming direct solar radiation [W/m2]
              RadSwDownDif          => energy_soa%flux%RadSwDownDif          ,& ! in,  incoming diffuse solar radiation [W/m2]
              RadSwAbsVegDir        => energy_soa%flux%RadSwAbsVegDir        ,& ! in,  flux abs by veg (per unit direct flux)
              RadSwAbsVegDif        => energy_soa%flux%RadSwAbsVegDif        ,& ! in,  flux abs by veg (per unit diffuse flux)
              RadSwDirTranGrdDir    => energy_soa%flux%RadSwDirTranGrdDir    ,& ! in,  down direct flux below veg (per unit dir flux)
              RadSwDifTranGrdDir    => energy_soa%flux%RadSwDifTranGrdDir    ,& ! in,  down diffuse flux below veg (per unit dir flux)
              RadSwDifTranGrdDif    => energy_soa%flux%RadSwDifTranGrdDif    ,& ! in,  down diffuse flux below veg (per unit dif flux)
              RadSwReflVegDir       => energy_soa%flux%RadSwReflVegDir       ,& ! in,  flux reflected by veg layer (per unit direct flux)
              RadSwReflVegDif       => energy_soa%flux%RadSwReflVegDif       ,& ! in,  flux reflected by veg layer (per unit diffuse flux)
              RadSwReflGrdDir       => energy_soa%flux%RadSwReflGrdDir       ,& ! in,  flux reflected by ground (per unit direct flux)
              RadSwReflGrdDif       => energy_soa%flux%RadSwReflGrdDif       ,& ! in,  flux reflected by ground (per unit diffuse flux)
              FracRadSwAbsSnowDir   => energy_soa%flux%FracRadSwAbsSnowDir   ,& ! in,  direct solar flux factor absorbed by snow [frc]
              FracRadSwAbsSnowDif   => energy_soa%flux%FracRadSwAbsSnowDif   ,& ! in,  diffuse solar flux factor absorbed by snow [frc]
              RadPhotoActAbsSunlit  => energy_soa%flux%RadPhotoActAbsSunlit(soa_icol_)  ,& ! out, average absorbed par for sunlit leaves [W/m2]
              RadPhotoActAbsShade   => energy_soa%flux%RadPhotoActAbsShade(soa_icol_)   ,& ! out, average absorbed par for shaded leaves [W/m2]
              RadSwAbsVeg           => energy_soa%flux%RadSwAbsVeg(soa_icol_)           ,& ! out, solar radiation absorbed by vegetation [W/m2]
              RadSwAbsGrd           => energy_soa%flux%RadSwAbsGrd(soa_icol_)           ,& ! out, solar radiation absorbed by ground [W/m2]
              RadSwAbsSfc           => energy_soa%flux%RadSwAbsSfc(soa_icol_)           ,& ! out, total absorbed solar radiation [W/m2]
              RadSwAbsSnowSoilLayer => energy_soa%flux%RadSwAbsSnowSoilLayer ,& ! out, total absorbed solar radiation by snow for each layer [W/m2]
              RadSwReflSfc          => energy_soa%flux%RadSwReflSfc(soa_icol_)          ,& ! out, total reflected solar radiation [W/m2]
              RadSwReflVeg          => energy_soa%flux%RadSwReflVeg(soa_icol_)          ,& ! out, reflected solar radiation by vegetation [W/m2]
              RadSwReflGrd          => energy_soa%flux%RadSwReflGrd(soa_icol_)           & ! out, reflected solar radiation by ground [W/m2]
             )
! ----------------------------------------------------------------------

    ! initialization
    if ( OptSnowAlbedo == 3 ) then
       FracRadSwAbsSnowDirMean(:,:) = 0.0
       FracRadSwAbsSnowDifMean(:,:) = 0.0
       RadSwAbsSnowSoilLayer(soa_icol_, :)     = 0.0
    endif

    MinThr               = 1.0e-6
    RadSwAbsCanDir       = 0.0
    RadSwAbsCanDif       = 0.0
    RadSwAbsGrd          = 0.0
    RadSwAbsVeg          = 0.0
    RadSwAbsSfc          = 0.0
    RadSwReflSfc         = 0.0
    RadSwReflVeg         = 0.0
    RadSwReflGrd         = 0.0
    RadPhotoActAbsSunlit = 0.0
    RadPhotoActAbsShade  = 0.0

    ! aggregate radiative flux
    do IndBand = 1, NumSwRadBand
       ! absorbed by canopy
       RadSwAbsCanDir(IndBand) = RadSwDownDir(soa_icol_, IndBand) * RadSwAbsVegDir(soa_icol_, IndBand)
       RadSwAbsCanDif(IndBand) = RadSwDownDif(soa_icol_, IndBand) * RadSwAbsVegDif(soa_icol_, IndBand)
       RadSwAbsVeg             = RadSwAbsVeg + RadSwAbsCanDir(IndBand) + RadSwAbsCanDif(IndBand)
       RadSwAbsSfc             = RadSwAbsSfc + RadSwAbsCanDir(IndBand) + RadSwAbsCanDif(IndBand)
       ! transmitted solar fluxes incident on ground
       RadSwTranGrdDir         = RadSwDownDir(soa_icol_, IndBand) * RadSwDirTranGrdDir(soa_icol_, IndBand)
       RadSwTranGrdDif         = RadSwDownDir(soa_icol_, IndBand) * RadSwDifTranGrdDir(soa_icol_, IndBand) + &
                                 RadSwDownDif(soa_icol_, IndBand) * RadSwDifTranGrdDif(soa_icol_, IndBand)

       ! solar radiation absorbed by ground surface
       RadSwAbsGrdTmp          = RadSwTranGrdDir * (1.0 - AlbedoGrdDir(soa_icol_, IndBand)) + &
                                 RadSwTranGrdDif * (1.0 - AlbedoGrdDif(soa_icol_, IndBand))
       RadSwAbsGrd             = RadSwAbsGrd + RadSwAbsGrdTmp
       RadSwAbsSfc             = RadSwAbsSfc + RadSwAbsGrdTmp

       ! SNICAR snow layer absorption
       if ( OptSnowAlbedo == 3 ) then
          do IndLoop = -NumSnowLayerMax+1, 1, 1
             FracRadSwAbsSnowDirMean(IndLoop,IndBand) = FracRadSwAbsSnowDir(soa_icol_, IndLoop,IndBand) * SnowCoverFrac +    &
                                                        ((1.0 - SnowCoverFrac) * (1.0 - AlbedoSoilDir(soa_icol_, IndBand)) * &
                                                        (FracRadSwAbsSnowDir(soa_icol_, IndLoop,IndBand)/(1.0 - AlbedoSnowDir(soa_icol_, IndBand))))
             FracRadSwAbsSnowDifMean(IndLoop,IndBand) = FracRadSwAbsSnowDif(soa_icol_, IndLoop,IndBand) * SnowCoverFrac +    &
                                                        ((1.0 - SnowCoverFrac) * (1.0 - AlbedoSoilDif(soa_icol_, IndBand))*  &
                                                        (FracRadSwAbsSnowDif(soa_icol_, IndLoop,IndBand)/(1.0 - AlbedoSnowDif(soa_icol_, IndBand))))
             RadSwAbsSnowSoilLayer(soa_icol_, IndLoop) = RadSwAbsSnowSoilLayer(soa_icol_, IndLoop) + &
                                              RadSwTranGrdDir * FracRadSwAbsSnowDirMean(IndLoop,IndBand) + &
                                              RadSwTranGrdDif * FracRadSwAbsSnowDifMean(IndLoop,IndBand) 
          enddo
       endif
    enddo

    if (OptSnowAlbedo == 3 .and. NumSnowLayerNeg == 0) then
       RadSwAbsSnowSoilLayer(soa_icol_, :) = 0.0
       RadSwAbsSnowSoilLayer(soa_icol_, 1) = RadSwAbsGrd
    endif

    ! partition visible canopy absorption to sunlit and shaded fractions
    ! to get average absorbed par for sunlit and shaded leaves
    LeafAreaIndFrac = LeafAreaIndEff / max(VegAreaIndEff, MinThr)
    if ( CanopySunlitFrac > 0.0 ) then
       RadPhotoActAbsSunlit = (RadSwAbsCanDir(1) + CanopySunlitFrac * RadSwAbsCanDif(1)) * &
                              LeafAreaIndFrac / max(LeafAreaIndSunlit, MinThr)
       RadPhotoActAbsShade  = (CanopyShadeFrac * RadSwAbsCanDif(1)) * &
                              LeafAreaIndFrac / max(LeafAreaIndShade, MinThr)
    else
       RadPhotoActAbsSunlit = 0.0
       RadPhotoActAbsShade  = (RadSwAbsCanDir(1) + RadSwAbsCanDif(1)) * &
                              LeafAreaIndFrac / max(LeafAreaIndShade, MinThr)
    endif

    ! reflected solar radiation
    RadSwReflSfcVis = AlbedoSfcDir(soa_icol_, 1) * RadSwDownDir(soa_icol_, 1) + AlbedoSfcDif(soa_icol_, 1) * RadSwDownDif(soa_icol_, 1)
    RadSwReflSfcNir = AlbedoSfcDir(soa_icol_, 2) * RadSwDownDir(soa_icol_, 2) + AlbedoSfcDif(soa_icol_, 2) * RadSwDownDif(soa_icol_, 2)
    RadSwReflSfc    = RadSwReflSfcVis + RadSwReflSfcNir

    ! reflected solar radiation of veg. and ground (combined ground)
    RadSwReflVeg = RadSwReflVegDir(soa_icol_, 1)*RadSwDownDir(soa_icol_, 1) + RadSwReflVegDif(soa_icol_, 1)*RadSwDownDif(soa_icol_, 1) + &
                   RadSwReflVegDir(soa_icol_, 2)*RadSwDownDir(soa_icol_, 2) + RadSwReflVegDif(soa_icol_, 2)*RadSwDownDif(soa_icol_, 2)
    RadSwReflGrd = RadSwReflGrdDir(soa_icol_, 1)*RadSwDownDir(soa_icol_, 1) + RadSwReflGrdDif(soa_icol_, 1)*RadSwDownDif(soa_icol_, 1) + &
                   RadSwReflGrdDir(soa_icol_, 2)*RadSwDownDir(soa_icol_, 2) + RadSwReflGrdDif(soa_icol_, 2)*RadSwDownDif(soa_icol_, 2)

    ! deallocate local arrays to avoid memory leaks

    if ( OptSnowAlbedo == 3 ) then
    endif

    end associate

  end subroutine SurfaceRadiation

end module NoahmpGpuSurfaceRadiationMod
