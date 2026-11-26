module NoahmpGpuSnowAgingSnicarMod

!!! Compute snow effective grain size (radius) based on SNICAR scheme (Flanner et al. (2021) GMD)
!!! Description: SNICAR snow aging process, contributions to grain size evolution are from:
!!! 1. vapor redistribution (dry snow) 
!!! 2. liquid water redistribution (wet snow)
!!! 3. re-freezing of liquid water
!!! Vapor redistribution: Method is to retrieve 3 best-bit parameters that
!!! depend on snow temperature, temperature gradient, and density,
!!! that are derived from the microphysical model described in: 
!!! Flanner and Zender (2006), Linking snowpack microphysics and albedo
!!! evolution, J. Geophys. Res., 111, D12208, doi:10.1029/2005JD006834. 
!!! The parametric equation has the form: 
!!! dr/dt = drdt_0*(tau/(dr_fresh+tau))^(1/kappa), where: r is the effective radius,
!!! tau and kappa are best-fit parameters,
!!! drdt_0 is the initial rate of change of effective radius, and
!!! dr_fresh is the difference between the current and fresh snow states (r_current - r_fresh).
!!! Liquid water redistribution: Apply the grain growth function from:
!!! Brun, E. (1989), Investigation of wet-snow metamorphism in respect of 
!!! liquid-water content, Annals of Glaciology, 13, 22-26.
!!! There are two parameters that describe the grain growth rate as 
!!! a function of snow liquid water content (LWC). The "LWC=0" parameter
!!! is zeroed here because we are accounting for dry snowing with a different representation
!!! Re-freezing of liquid water: Assume that re-frozen liquid water clumps
!!! into an arbitrarily large effective grain size (SnowRadiusRefrz). 
!!! The phenomenon is observed (Grenfell), but so far not well quantified.

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowAgingSnicar(noahmp)

! ------------------------ Code history -----------------------------------
! Implementation: T.-S. Lin, C. He, et al. (2025, JHM)
! Adapted from Flanner and Zender (2006) in CTSM, SnowAge_grain module
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: SnowLayerTop                         ! top snow layer index [idx]
    integer                          :: SnowLayerBottom                      ! bottom snow layer index [idx]
    integer                          :: TemperatureInd                       ! snow aging lookup table temperature index [idx]
    integer                          :: TemperatureGradientInd               ! snow aging lookup table temperature gradient index [idx]
    integer                          :: SnowDensityInd                       ! snow aging lookup table snow density index [idx]
    integer                          :: LoopInd                              ! do loop/array indices
    integer, parameter               :: IndTempSnwAgeMin     = 1             ! minimum temperature index used in aging lookup table [idx]
    integer, parameter               :: IndTempGradSnwAgeMin = 1             ! minimum temperature gradient index used in aging lookup table [idx]
    integer, parameter               :: IndDensitySnwAgeMin  = 1             ! minimum snow density index used in aging lookup table [idx]
    real(kind=kind_noahmp)           :: bst_tau                              ! best fit snow aging parameter retrieved from lookup table [hour]
    real(kind=kind_noahmp)           :: bst_kappa                            ! best fit snow aging parameter retrieved from lookup table [unitless]
    real(kind=kind_noahmp)           :: bst_drdt0                            ! best fit snow aging parameter retrieved from lookup table [um hr-1]
    real(kind=kind_noahmp)           :: SnowMassLayer                        ! liquid + solid H2O in snow layer [kg m-2]
    real(kind=kind_noahmp)           :: TemperatureSnowLayerTop              ! temperature at upper layer boundary [K]
    real(kind=kind_noahmp)           :: TemperatureSnowLayerBottom           ! temperature at lower layer boundary [K]
    real(kind=kind_noahmp)           :: SnowDensity                          ! snow density [kg m-3]
    real(kind=kind_noahmp)           :: SnowRadiusChgTot                     ! incremental change in snow effective radius [um]
    real(kind=kind_noahmp)           :: SnowRadiusChgWet                     ! incremental change in snow effective radius from wet growth [um]
    real(kind=kind_noahmp)           :: SnowRadiusChgFresh                   ! difference between fresh snow r_e and current r_e [um]
    real(kind=kind_noahmp)           :: NewSnow                              ! fresh snowfall [kg m-2]
    real(kind=kind_noahmp)           :: RefrzSnow                            ! re-frozen snow [kg m-2]
    real(kind=kind_noahmp)           :: FracRefrz                            ! fraction of layer mass that is re-frozen snow [frc]
    real(kind=kind_noahmp)           :: FracNewSnow                          ! fraction of layer mass that is new snow [frc]
    real(kind=kind_noahmp)           :: FracOldSnow                          ! fraction of layer mass that is old snow [frc]
    real(kind=kind_noahmp)           :: FracLiqWater                         ! fraction of layer mass that is liquid water[frc]    
    real(kind=kind_noahmp), allocatable, dimension(:) :: TemperatureGradient ! snow temperature gradient (lyr) [K m-1]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                         &
              MainTimeStep            => config_soa%domain%MainTimeStep(soa_icol_)            ,& ! in,  noahmp main time step [s]
              NumSnowLayerMax         => config_soa%domain%NumSnowLayerMax(soa_icol_)         ,& ! in,  maximum number of snow layers
              NumSnowLayerNeg         => config_soa%domain%NumSnowLayerNeg(soa_icol_)         ,& ! in,  actual number of snow layers (negative)
              ThicknessSnowSoilLayer  => config_soa%domain%ThicknessSnowSoilLayer  ,& ! in,  thickness of snow/soil layers [m]
              NumTempSnwAgeSnicar     => config_soa%domain%NumTempSnwAgeSnicar(soa_icol_)     ,& ! in,  maxiumum temperature index used in aging lookup table [idx]
              NumTempGradSnwAgeSnicar => config_soa%domain%NumTempGradSnwAgeSnicar(soa_icol_) ,& ! in,  maxiumum temperature gradient index used in aging lookup table [idx]   
              NumDensitySnwAgeSnicar  => config_soa%domain%NumDensitySnwAgeSnicar(soa_icol_)  ,& ! in,  maxiumum snow density index used in aging lookup table [idx]
              TemperatureSoilSnow     => energy_soa%state%TemperatureSoilSnow      ,& ! in,  snow and soil layer temperature [K] 
              SnowIce                 => water_soa%state%SnowIce                   ,& ! in,  snow layer ice [mm]
              SnowLiqWater            => water_soa%state%SnowLiqWater              ,& ! in,  snow layer liquid water [mm]
              SnowRadiusFresh         => water_soa%state%SnowRadiusFresh(soa_icol_)           ,& ! in,  fresh snow radius [microns]
              SnowWaterEquiv          => water_soa%state%SnowWaterEquiv(soa_icol_)            ,& ! in,  snow water equivalent [mm]
              SnowDepth               => water_soa%state%SnowDepth(soa_icol_)                 ,& ! in,  snow depth [m]
              SnowfallGround          => water_soa%flux%SnowfallGround(soa_icol_)             ,& ! in,  snowfall at ground surface [mm/s]
              SnowFreezeRate          => water_soa%flux%SnowFreezeRate             ,& ! in,  rate of snow freezing [mm/s]
              SnowRadiusMin           => water_soa%param%SnowRadiusMin(soa_icol_)             ,& ! in,  minimum allowed snow effective radius (also cold "fresh snow" value) [microns]
              SnowRadiusMax           => water_soa%param%SnowRadiusMax(soa_icol_)             ,& ! in,  maximum allowed snow effective radius [microns]
              SnowWetAgeC1Brun89      => water_soa%param%SnowWetAgeC1Brun89(soa_icol_)        ,& ! in,  constant for liquid water grain growth [m3 s-1], from Brun89
              SnowWetAgeC2Brun89      => water_soa%param%SnowWetAgeC2Brun89(soa_icol_)        ,& ! in,  constant for liquid water grain growth [m3 s-1], from Brun89 corrected for LWC
              SnowAgeScaleFac         => water_soa%param%SnowAgeScaleFac(soa_icol_)           ,& ! in,  arbitrary tuning/scaling factor applied to snow aging rate (-)
              SnowRadiusRefrz         => water_soa%param%SnowRadiusRefrz(soa_icol_)           ,& ! in,  effective radius of re-frozen snow [microns]
              snowage_tau             => water_soa%param%snowage_tau               ,& ! in,  snowage tau from table [hours]
              snowage_kappa           => water_soa%param%snowage_kappa             ,& ! in,  snowage kappa from table [unitless]
              snowage_drdt0           => water_soa%param%snowage_drdt0             ,& ! in,  snowage dr/dt_0 from table [m2 kg-1 hr-1]
              SnowRadius              => water_soa%state%SnowRadius                 & ! out, effective grain radius [microns, m-6]
             )
! ----------------------------------------------------------------------

    ! initialize
    if (.not. allocated(TemperatureGradient)) allocate(TemperatureGradient(-NumSnowLayerMax:0))
    SnowLayerBottom = 0
    SnowLayerTop = NumSnowLayerNeg + 1

    ! loop over snow layers
    do LoopInd = SnowLayerTop, SnowLayerBottom, 1
     
      !**********  1. DRY SNOW AGING  ***********
      SnowMassLayer = SnowLiqWater(soa_icol_, LoopInd) + SnowIce(soa_icol_, LoopInd)
 
      ! temperature gradient
      if (LoopInd == SnowLayerTop) then ! top layer
         TemperatureSnowLayerTop    = TemperatureSoilSnow(soa_icol_, SnowLayerTop)
         TemperatureSnowLayerBottom = (TemperatureSoilSnow(soa_icol_, LoopInd+1) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) &
                                      + TemperatureSoilSnow(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd+1)) &
                                      / (ThicknessSnowSoilLayer(soa_icol_, LoopInd) + ThicknessSnowSoilLayer(soa_icol_, LoopInd+1))
      else
         TemperatureSnowLayerTop    = (TemperatureSoilSnow(soa_icol_, LoopInd-1) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) &
                                      + TemperatureSoilSnow(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd-1)) &
                                      / (ThicknessSnowSoilLayer(soa_icol_, LoopInd) + ThicknessSnowSoilLayer(soa_icol_, LoopInd-1))
         TemperatureSnowLayerBottom = (TemperatureSoilSnow(soa_icol_, LoopInd+1) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) &
                                      + TemperatureSoilSnow(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd+1)) &
                                      / (ThicknessSnowSoilLayer(soa_icol_, LoopInd) + ThicknessSnowSoilLayer(soa_icol_, LoopInd+1))
      endif
      TemperatureGradient(LoopInd) = abs((TemperatureSnowLayerTop - TemperatureSnowLayerBottom) / &
                                         ThicknessSnowSoilLayer(soa_icol_, LoopInd))

      ! snow density
      SnowDensity = SnowMassLayer / ThicknessSnowSoilLayer(soa_icol_, LoopInd)

      ! make sure snow density doesn't drop below 50 (see SnowDensityInd below)
      SnowDensity = max(50.0, SnowDensity)

      ! best-fit table indices
      TemperatureInd         = nint((TemperatureSoilSnow(soa_icol_, LoopInd)-223.15) / 5) + 1
      TemperatureGradientInd = nint(TemperatureGradient(LoopInd) / 10) + 1
      SnowDensityInd         = nint((SnowDensity-50.0) / 50.0) + 1

      ! boundary check:
      if (TemperatureInd < IndTempSnwAgeMin) then
         TemperatureInd = IndTempSnwAgeMin
      endif
      if (TemperatureInd > NumTempSnwAgeSnicar) then
         TemperatureInd = NumTempSnwAgeSnicar
      endif
      if (TemperatureGradientInd < IndTempGradSnwAgeMin) then
         TemperatureGradientInd = IndTempGradSnwAgeMin
      endif
      if (TemperatureGradientInd > NumTempGradSnwAgeSnicar) then
         TemperatureGradientInd = NumTempGradSnwAgeSnicar
      endif
      if (SnowDensityInd < IndDensitySnwAgeMin) then
         SnowDensityInd = IndDensitySnwAgeMin
      endif
      if (SnowDensityInd > NumDensitySnwAgeSnicar) then
         SnowDensityInd = NumDensitySnwAgeSnicar
      endif

      ! best-fit parameters
      bst_tau   = snowage_tau(soa_icol_, SnowDensityInd,TemperatureGradientInd,TemperatureInd)
      bst_kappa = snowage_kappa(soa_icol_, SnowDensityInd,TemperatureGradientInd,TemperatureInd)
      bst_drdt0 = snowage_drdt0(soa_icol_, SnowDensityInd,TemperatureGradientInd,TemperatureInd)

      ! extra boundary check, to prevent when using old restart file with lower SnowRadiusMin than current run
      if (SnowRadius(soa_icol_, LoopInd) < SnowRadiusMin) then
         SnowRadius(soa_icol_, LoopInd) = SnowRadiusMin
      endif
      if (SnowRadius(soa_icol_, LoopInd) < SnowRadiusFresh) then
         SnowRadius(soa_icol_, LoopInd) = SnowRadiusFresh
      endif

      ! change in snow effective radius, using best-fit parameters
      SnowRadiusChgFresh = SnowRadius(soa_icol_, LoopInd) - SnowRadiusMin
      SnowRadiusChgTot   = (bst_drdt0 * (bst_tau/(SnowRadiusChgFresh+bst_tau))**(1.0/bst_kappa)) * &
                           (MainTimeStep/3600.0)


      !**********  2. WET SNOW AGING  ***********
      ! We are assuming wet and dry evolution occur simultaneously, and 
      ! the contributions from both can be summed. 
      ! This is justified by setting the linear offset constant SnowWetAgeC1Brun89 to zero [Brun, 1989]

      ! liquid water faction
      FracLiqWater = min(0.1, (SnowLiqWater(soa_icol_, LoopInd)/SnowMassLayer))
      SnowRadiusChgWet = 1.0e18 * ( MainTimeStep*(SnowWetAgeC1Brun89 + SnowWetAgeC2Brun89*(FracLiqWater**(3))) / &
                         (4.0 * ConstPI * SnowRadius(soa_icol_, LoopInd)**(2)) )
      SnowRadiusChgTot = SnowRadiusChgTot + SnowRadiusChgWet


      !**********  3. SNOWAGE SCALING (TUNING OPTION)              ***********
      ! Multiply rate of change of effective radius by some constant, SnowAgeScaleFac

      SnowRadiusChgTot = SnowRadiusChgTot * SnowAgeScaleFac


      !**********  4. INCREMENT EFFECTIVE RADIUS, ACCOUNTING FOR:  ***********
      ! DRY AGING, WET AGING, FRESH SNOW, RE-FREEZING

      ! new snowfall [kg/m2]
      NewSnow = max(0.0, (SnowfallGround*MainTimeStep))

      ! snow that has re-frozen [kg/m2]
      RefrzSnow = max(0.0, (SnowFreezeRate(soa_icol_, LoopInd)*MainTimeStep)) 

      ! fraction of layer mass that is re-frozen
      FracRefrz = RefrzSnow / SnowMassLayer

      ! fraction of layer mass that is new snow
      if (LoopInd == SnowLayerTop) then
         FracNewSnow = NewSnow / SnowMassLayer
      else
         FracNewSnow = 0.0
      endif

      if ((FracRefrz + FracNewSnow) > 1.0) then
         FracRefrz = FracRefrz / (FracRefrz + FracNewSnow)
         FracNewSnow = 1.0 - FracRefrz
         FracOldSnow = 0.0
      else
         FracOldSnow = 1.0 - FracRefrz - FracNewSnow
      endif

      ! mass-weighted mean of fresh snow, old snow, and re-frozen snow effective radius
      SnowRadius(soa_icol_, LoopInd) = (SnowRadius(soa_icol_, LoopInd) + SnowRadiusChgTot)*FracOldSnow + &
                            SnowRadiusFresh*FracNewSnow + SnowRadiusRefrz*FracRefrz


      !**********  5. CHECK BOUNDARIES   ***********
      ! boundary check

      if (SnowRadius(soa_icol_, LoopInd) < SnowRadiusMin) then
         SnowRadius(soa_icol_, LoopInd) = SnowRadiusMin
      endif

      if (SnowRadius(soa_icol_, LoopInd) > SnowRadiusMax) then
         SnowRadius(soa_icol_, LoopInd) = SnowRadiusMax
      end if

    enddo ! layer loop

    ! sanity check for snow layer
    if (-NumSnowLayerMax /= NumSnowLayerNeg) then
       SnowRadius(soa_icol_, -NumSnowLayerMax+1:NumSnowLayerNeg) = 0.0
    endif

    if (NumSnowLayerNeg == 0) then
       SnowRadius(soa_icol_, :) = 0.0
    endif

    ! special case: snow on ground, but not enough to have defined a snow layer:
    ! set SnowRadius(soa_icol_, :) to fresh snow grain size
    if (NumSnowLayerNeg == 0 .and. &
        ((SnowfallGround > 0.0) .or. (SnowWaterEquiv > 0.0) .or. (SnowDepth > 0.0))) then
       SnowRadius(soa_icol_, SnowLayerBottom) = SnowRadiusFresh  !SnowRadiusMin
    endif

    deallocate(TemperatureGradient)

    end associate

  end subroutine SnowAgingSnicar

end module NoahmpGpuSnowAgingSnicarMod
