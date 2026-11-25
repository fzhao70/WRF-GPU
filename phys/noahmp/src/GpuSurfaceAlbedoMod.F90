module NoahmpGpuSurfaceAlbedoMod

! S4 GENERATED DEFAULT-DISPATCH CLONE: unsupported callees are physically absent.
! Source file: SurfaceAlbedoMod.F90; regenerate with generate_s4_specialized.py.

!!! Compute total surface albedo and vegetation radiative fluxes 
!!! per unit incoming direct and diffuse radiation and sunlit fraction of canopy

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowAlbedoClassMod,          only : SnowAlbedoClass
  use NoahmpGpuGroundAlbedoMod,             only : GroundAlbedo
  use NoahmpGpuCanopyRadiationTwoStreamMod, only : CanopyRadiationTwoStream
  use NoahmpGpuSnowFreshRadiusMod,          only : SnowFreshRadius
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SurfaceAlbedo(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: ALBEDO
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndBand         ! waveband indices
    integer                          :: IndDif          ! direct beam: IndDif=0; diffuse: IndDif=1
    real(kind=kind_noahmp)           :: LeafWgt         ! fraction of LeafAreaIndex+StemAreaIndex that is LeafAreaIndex
    real(kind=kind_noahmp)           :: StemWgt         ! fraction of LeafAreaIndex+StemAreaIndex that is StemAreaIndex
    real(kind=kind_noahmp)           :: MinThr          ! prevents overflow for division by zero
    real(kind=kind_noahmp)           :: LightExtDir     ! optical depth direct beam per unit leaf + stem area
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSwRadBand        => config_soa%domain%NumSwRadBand(soa_icol_)        ,& ! in,  number of solar radiation wave bands
              CosSolarZenithAngle => config_soa%domain%CosSolarZenithAngle(soa_icol_) ,& ! in,  cosine solar zenith angle
              OptSnowAlbedo       => config_soa%nmlist%OptSnowAlbedo(soa_icol_)       ,& ! in,  options for ground snow surface albedo
              ReflectanceLeaf     => energy_soa%param%ReflectanceLeaf      ,& ! in,  leaf reflectance: 1=vis, 2=nir
              ReflectanceStem     => energy_soa%param%ReflectanceStem      ,& ! in,  stem reflectance: 1=vis, 2=nir
              TransmittanceLeaf   => energy_soa%param%TransmittanceLeaf    ,& ! in,  leaf transmittance: 1=vis, 2=nir
              TransmittanceStem   => energy_soa%param%TransmittanceStem    ,& ! in,  stem transmittance: 1=vis, 2=nir
              LeafAreaIndEff      => energy_soa%state%LeafAreaIndEff(soa_icol_)       ,& ! in,  leaf area index, after burying by snow
              StemAreaIndEff      => energy_soa%state%StemAreaIndEff(soa_icol_)       ,& ! in,  stem area index, after burying by snow
              AlbedoGrdDir        => energy_soa%state%AlbedoGrdDir         ,& ! out, ground albedo (direct beam: vis, nir)
              AlbedoGrdDif        => energy_soa%state%AlbedoGrdDif         ,& ! out, ground albedo (diffuse: vis, nir)
              AlbedoSnowDir       => energy_soa%state%AlbedoSnowDir        ,& ! out, snow albedo for direct(1=vis, 2=nir)
              AlbedoSnowDif       => energy_soa%state%AlbedoSnowDif        ,& ! out, snow albedo for diffuse(1=vis, 2=nir)
              AlbedoSfcDir        => energy_soa%state%AlbedoSfcDir         ,& ! out, surface albedo (direct)
              AlbedoSfcDif        => energy_soa%state%AlbedoSfcDif         ,& ! out, surface albedo (diffuse)
              CanopySunlitFrac    => energy_soa%state%CanopySunlitFrac(soa_icol_)     ,& ! out, sunlit fraction of canopy
              CanopyShadeFrac     => energy_soa%state%CanopyShadeFrac(soa_icol_)      ,& ! out, shaded fraction of canopy
              LeafAreaIndSunlit   => energy_soa%state%LeafAreaIndSunlit(soa_icol_)    ,& ! out, sunlit leaf area
              LeafAreaIndShade    => energy_soa%state%LeafAreaIndShade(soa_icol_)     ,& ! out, shaded leaf area
              GapBtwCanopy        => energy_soa%state%GapBtwCanopy(soa_icol_)         ,& ! out, between canopy gap fraction for beam
              GapInCanopy         => energy_soa%state%GapInCanopy(soa_icol_)          ,& ! out, within canopy gap fraction for beam
              ReflectanceVeg      => energy_soa%state%ReflectanceVeg       ,& ! out, leaf/stem reflectance weighted by fraction LAI and SAI
              TransmittanceVeg    => energy_soa%state%TransmittanceVeg     ,& ! out, leaf/stem transmittance weighted by fraction LAI and SAI
              VegAreaIndEff       => energy_soa%state%VegAreaIndEff(soa_icol_)        ,& ! out, one-sided leaf+stem area index [m2/m2]
              VegAreaProjDir      => energy_soa%state%VegAreaProjDir(soa_icol_)       ,& ! out, projected leaf+stem area in solar direction
              FracRadSwAbsSnowDir => energy_soa%flux%FracRadSwAbsSnowDir   ,& ! out, direct solar flux factor absorbed by snow [frc]
              FracRadSwAbsSnowDif => energy_soa%flux%FracRadSwAbsSnowDif   ,& ! out, diffuse solar flux factor absorbed by snow [frc]
              RadSwAbsVegDir      => energy_soa%flux%RadSwAbsVegDir        ,& ! out, flux abs by veg (per unit direct flux)
              RadSwAbsVegDif      => energy_soa%flux%RadSwAbsVegDif        ,& ! out, flux abs by veg (per unit diffuse flux)
              RadSwDirTranGrdDir  => energy_soa%flux%RadSwDirTranGrdDir    ,& ! out, down direct flux below veg (per unit dir flux)
              RadSwDifTranGrdDir  => energy_soa%flux%RadSwDifTranGrdDir    ,& ! out, down diffuse flux below veg (per unit dir flux)
              RadSwDifTranGrdDif  => energy_soa%flux%RadSwDifTranGrdDif    ,& ! out, down diffuse flux below veg (per unit dif flux)
              RadSwDirTranGrdDif  => energy_soa%flux%RadSwDirTranGrdDif    ,& ! out, down direct flux below veg per unit dif flux (= 0)
              RadSwReflVegDir     => energy_soa%flux%RadSwReflVegDir       ,& ! out, flux reflected by veg layer (per unit direct flux)
              RadSwReflVegDif     => energy_soa%flux%RadSwReflVegDif       ,& ! out, flux reflected by veg layer (per unit diffuse flux)
              RadSwReflGrdDir     => energy_soa%flux%RadSwReflGrdDir       ,& ! out, flux reflected by ground (per unit direct flux)
              RadSwReflGrdDif     => energy_soa%flux%RadSwReflGrdDif        & ! out, flux reflected by ground (per unit diffuse flux)
             )
! ----------------------------------------------------------------------

    ! initialization
    MinThr           = 1.0e-06
    GapBtwCanopy     = 0.0
    GapInCanopy      = 0.0
    VegAreaProjDir   = 0.0
    ReflectanceVeg(soa_icol_, :)   = 0.0
    TransmittanceVeg(soa_icol_, :) = 0.0
    CanopySunlitFrac = 0.0
    do IndBand = 1, NumSwRadBand
       AlbedoSfcDir      (soa_icol_, IndBand) = 0.0
       AlbedoSfcDif      (soa_icol_, IndBand) = 0.0
       AlbedoGrdDir      (soa_icol_, IndBand) = 0.0
       AlbedoGrdDif      (soa_icol_, IndBand) = 0.0
       AlbedoSnowDir     (soa_icol_, IndBand) = 0.0
       AlbedoSnowDif     (soa_icol_, IndBand) = 0.0
       RadSwAbsVegDir    (soa_icol_, IndBand) = 0.0
       RadSwAbsVegDif    (soa_icol_, IndBand) = 0.0
       RadSwDirTranGrdDir(soa_icol_, IndBand) = 0.0
       RadSwDirTranGrdDif(soa_icol_, IndBand) = 0.0
       RadSwDifTranGrdDir(soa_icol_, IndBand) = 0.0
       RadSwDifTranGrdDif(soa_icol_, IndBand) = 0.0
       RadSwReflVegDir   (soa_icol_, IndBand) = 0.0
       RadSwReflVegDif   (soa_icol_, IndBand) = 0.0
       RadSwReflGrdDir   (soa_icol_, IndBand) = 0.0
       RadSwReflGrdDif   (soa_icol_, IndBand) = 0.0
    enddo
    VegAreaIndEff = LeafAreaIndEff + StemAreaIndEff

    ! snow aging (allow nighttime BATS snow albedo aging)

    ! snow grain size and aging for SNICAR
    if ( OptSnowAlbedo == 3 ) then
       FracRadSwAbsSnowDir(soa_icol_, :, :) = 0.0
       FracRadSwAbsSnowDif(soa_icol_, :, :) = 0.0
       call SnowFreshRadius(noahmp)
    endif

    ! solar radiation process is only done if there is light
    if ( CosSolarZenithAngle > 0 ) then

       ! weight reflectance/transmittance by LeafAreaIndex and StemAreaIndex
       LeafWgt = LeafAreaIndEff / max(VegAreaIndEff, MinThr)
       StemWgt = StemAreaIndEff / max(VegAreaIndEff, MinThr)
       do IndBand = 1, NumSwRadBand
          ReflectanceVeg(soa_icol_, IndBand)   = max(ReflectanceLeaf(soa_icol_, IndBand)*LeafWgt+ReflectanceStem(soa_icol_, IndBand)*StemWgt, MinThr)
          TransmittanceVeg(soa_icol_, IndBand) = max(TransmittanceLeaf(soa_icol_, IndBand)*LeafWgt+TransmittanceStem(soa_icol_, IndBand)*StemWgt, MinThr)
       enddo

       ! snow albedos
       if ( OptSnowAlbedo == 2 ) call SnowAlbedoClass(noahmp)

       ! ground surface albedo
       call GroundAlbedo(noahmp)

       ! loop over shortwave bands to calculate surface albedos and solar
       ! fluxes for unit incoming direct (IndDif=0) and diffuse flux (IndDif=1)
       do IndBand = 1, NumSwRadBand
          IndDif = 0      ! direct
          call CanopyRadiationTwoStream(noahmp, IndBand, IndDif)
          IndDif = 1      ! diffuse
          call CanopyRadiationTwoStream(noahmp, IndBand, IndDif)
       enddo

       ! sunlit fraction of canopy. set CanopySunlitFrac = 0 if CanopySunlitFrac < 0.01.
       LightExtDir      = VegAreaProjDir / CosSolarZenithAngle * sqrt(1.0-ReflectanceVeg(soa_icol_, 1)-TransmittanceVeg(soa_icol_, 1))
       CanopySunlitFrac = (1.0 - exp(-LightExtDir*VegAreaIndEff)) / max(LightExtDir*VegAreaIndEff, MinThr)
       LightExtDir      = CanopySunlitFrac
       if ( LightExtDir < 0.01 ) then
          LeafWgt = 0.0
       else
          LeafWgt = LightExtDir
       endif
       CanopySunlitFrac = LeafWgt

    endif  ! CosSolarZenithAngle > 0

    ! shaded canopy fraction
    CanopyShadeFrac   = 1.0 - CanopySunlitFrac
    LeafAreaIndSunlit = LeafAreaIndEff * CanopySunlitFrac
    LeafAreaIndShade  = LeafAreaIndEff * CanopyShadeFrac

    end associate

  end subroutine SurfaceAlbedo

end module NoahmpGpuSurfaceAlbedoMod
