module NoahmpGpuCanopyWaterInterceptMod

!!! Canopy water processes for snow and rain interception
!!! Subsequent hydrological process for intercepted water is done in CanopyHydrologyMod.F90

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine CanopyWaterIntercept(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: PRECIP_HEAT
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! The water and heat portions of PRECIP_HEAT are separated in refactored code
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    real(kind=kind_noahmp)           :: IceDripFacTemp         ! temperature factor for unloading rate
    real(kind=kind_noahmp)           :: IceDripFacWind         ! wind factor for unloading rate
    real(kind=kind_noahmp)           :: CanopySnowDrip         ! canopy snow/ice unloading 
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              SurfaceType            => config_soa%domain%SurfaceType(soa_icol_)      ,& ! in,    surface type 1-soil; 2-lake
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)     ,& ! in,    noahmp main time step [s]
              WindEastwardRefHeight  => forcing_soa%WindEastwardRefHeight(noahmp%config%domain%ColumnIndex)  ,& ! in,    wind speed [m/s] in eastward direction at reference height
              WindNorthwardRefHeight => forcing_soa%WindNorthwardRefHeight(noahmp%config%domain%ColumnIndex) ,& ! in,    wind speed [m/s] in northward direction at reference height
              LeafAreaIndEff         => energy_soa%state%LeafAreaIndEff(soa_icol_)    ,& ! in,    leaf area index, after burying by snow
              StemAreaIndEff         => energy_soa%state%StemAreaIndEff(soa_icol_)    ,& ! in,    stem area index, after burying by snow
              VegFrac                => energy_soa%state%VegFrac(soa_icol_)           ,& ! in,    greeness vegetation fraction
              TemperatureCanopy      => energy_soa%state%TemperatureCanopy(soa_icol_) ,& ! in,    vegetation temperature [K]
              TemperatureGrd         => energy_soa%state%TemperatureGrd(soa_icol_)    ,& ! in,    ground temperature [K]
              CanopyLiqHoldCap       => water_soa%param%CanopyLiqHoldCap(soa_icol_)   ,& ! in,    maximum intercepted liquid water per unit veg area index [mm]
              RainfallRefHeight      => water_soa%flux%RainfallRefHeight(soa_icol_)   ,& ! in,    total liquid rainfall [mm/s] before interception
              SnowfallRefHeight      => water_soa%flux%SnowfallRefHeight(soa_icol_)   ,& ! in,    total snowfall [mm/s] before interception
              SnowfallDensity        => water_soa%state%SnowfallDensity(soa_icol_)    ,& ! in,    bulk density of snowfall [kg/m3]
              PrecipAreaFrac         => water_soa%state%PrecipAreaFrac(soa_icol_)     ,& ! in,    fraction of the gridcell that receives precipitation
              CanopyLiqWater         => water_soa%state%CanopyLiqWater(soa_icol_)     ,& ! inout, intercepted canopy liquid water [mm]
              CanopyIce              => water_soa%state%CanopyIce(soa_icol_)          ,& ! inout, intercepted canopy ice [mm]
              CanopyWetFrac          => water_soa%state%CanopyWetFrac(soa_icol_)      ,& ! out,   wetted or snowed fraction of the canopy
              CanopyTotalWater       => water_soa%state%CanopyTotalWater(soa_icol_)   ,& ! out,   total canopy intercepted water [mm]
              CanopyIceMax           => water_soa%state%CanopyIceMax(soa_icol_)       ,& ! out,   canopy capacity for snow interception [mm]
              CanopyLiqWaterMax      => water_soa%state%CanopyLiqWaterMax(soa_icol_)  ,& ! out,   canopy capacity for rain interception [mm]
              InterceptCanopyRain    => water_soa%flux%InterceptCanopyRain(soa_icol_) ,& ! out,   interception rate for rain [mm/s]
              DripCanopyRain         => water_soa%flux%DripCanopyRain(soa_icol_)      ,& ! out,   drip rate for intercepted rain [mm/s]
              ThroughfallRain        => water_soa%flux%ThroughfallRain(soa_icol_)     ,& ! out,   throughfall for rain [mm/s]
              InterceptCanopySnow    => water_soa%flux%InterceptCanopySnow(soa_icol_) ,& ! out,   interception (loading) rate for snowfall [mm/s]
              DripCanopySnow         => water_soa%flux%DripCanopySnow(soa_icol_)      ,& ! out,   drip (unloading) rate for intercepted snow [mm/s]
              ThroughfallSnow        => water_soa%flux%ThroughfallSnow(soa_icol_)     ,& ! out,   throughfall of snowfall [mm/s]
              RainfallGround         => water_soa%flux%RainfallGround(soa_icol_)      ,& ! out,   rainfall at ground surface [mm/s]
              SnowfallGround         => water_soa%flux%SnowfallGround(soa_icol_)      ,& ! out,   snowfall at ground surface [mm/s]
              SnowDepthIncr          => water_soa%flux%SnowDepthIncr(soa_icol_)        & ! out,   snow depth increasing rate [m/s] due to snowfall
             )
! ----------------------------------------------------------------------

    ! initialization
    InterceptCanopyRain = 0.0
    DripCanopyRain      = 0.0
    ThroughfallRain     = 0.0
    InterceptCanopySnow = 0.0
    DripCanopySnow      = 0.0
    ThroughfallSnow     = 0.0
    RainfallGround      = 0.0
    SnowfallGround      = 0.0
    SnowDepthIncr       = 0.0
    CanopySnowDrip      = 0.0
    IceDripFacTemp      = 0.0
    IceDripFacWind      = 0.0

    ! ----------------------- canopy liquid water ------------------------------
    ! maximum canopy water
    CanopyLiqWaterMax =  VegFrac * CanopyLiqHoldCap * (LeafAreaIndEff + StemAreaIndEff)

    ! average rain interception and throughfall
    if ( (LeafAreaIndEff+StemAreaIndEff) > 0.0 ) then
       InterceptCanopyRain = VegFrac * RainfallRefHeight * PrecipAreaFrac  ! max interception capability
       InterceptCanopyRain = min( InterceptCanopyRain, (CanopyLiqWaterMax-CanopyLiqWater)/MainTimeStep * &
                                  (1.0-exp(-RainfallRefHeight*MainTimeStep/CanopyLiqWaterMax)) )
       InterceptCanopyRain = max( InterceptCanopyRain, 0.0 )
       DripCanopyRain      = VegFrac * RainfallRefHeight - InterceptCanopyRain
       ThroughfallRain     = (1.0 - VegFrac) * RainfallRefHeight
       CanopyLiqWater      = max( 0.0, CanopyLiqWater + InterceptCanopyRain*MainTimeStep )
    else
       InterceptCanopyRain = 0.0
       DripCanopyRain      = 0.0
       ThroughfallRain     = RainfallRefHeight
       if ( CanopyLiqWater > 0.0 ) then   ! canopy gets buried by rain
          DripCanopyRain   = DripCanopyRain + CanopyLiqWater / MainTimeStep
          CanopyLiqWater   = 0.0
       endif
    endif

    ! ----------------------- canopy ice ------------------------------
    ! maximum canopy ice
    CanopyIceMax = VegFrac * 6.6 * (0.27 + 46.0/SnowfallDensity) * (LeafAreaIndEff + StemAreaIndEff)

    ! average snow interception and throughfall
    if ( (LeafAreaIndEff+StemAreaIndEff) > 0.0 ) then
       InterceptCanopySnow = VegFrac * SnowfallRefHeight * PrecipAreaFrac
       InterceptCanopySnow = min( InterceptCanopySnow, (CanopyIceMax-CanopyIce)/MainTimeStep * &
                                  (1.0-exp(-SnowfallRefHeight*MainTimeStep/CanopyIceMax)) )
       InterceptCanopySnow = max( InterceptCanopySnow, 0.0 )
       IceDripFacTemp      = max( 0.0, (TemperatureCanopy - 270.15) / 1.87e5 )
       IceDripFacWind      = sqrt(WindEastwardRefHeight**2.0 + WindNorthwardRefHeight**2.0) / 1.56e5
       ! MB: changed below to reflect the rain assumption that all precip gets intercepted 
       CanopySnowDrip      = max( 0.0, CanopyIce ) * (IceDripFacWind + IceDripFacTemp)
       CanopySnowDrip      = min( CanopyIce/MainTimeStep + InterceptCanopySnow, CanopySnowDrip) ! add constraint to keep water balance
       DripCanopySnow      = (VegFrac * SnowfallRefHeight - InterceptCanopySnow) + CanopySnowDrip
       ThroughfallSnow     = (1.0 - VegFrac) * SnowfallRefHeight
       CanopyIce           = max( 0.0, CanopyIce + (InterceptCanopySnow-CanopySnowDrip)*MainTimeStep )
    else
       InterceptCanopySnow = 0.0
       DripCanopySnow      = 0.0
       ThroughfallSnow     = SnowfallRefHeight
       if ( CanopyIce > 0.0 ) then   ! canopy gets buried by snow
          DripCanopySnow   = DripCanopySnow + CanopyIce / MainTimeStep
          CanopyIce        = 0.0
       endif
    endif

    ! wetted fraction of canopy
    if ( CanopyIce > 0.0 ) then
       CanopyWetFrac  = max( 0.0, CanopyIce ) / max( CanopyIceMax, 1.0e-06 )
    else
       CanopyWetFrac  = max( 0.0, CanopyLiqWater ) / max( CanopyLiqWaterMax, 1.0e-06 )
    endif
    CanopyWetFrac     = min( CanopyWetFrac, 1.0 ) ** 0.667

    ! total canopy water
    CanopyTotalWater  = CanopyLiqWater + CanopyIce

    ! rain or snow on the ground
    RainfallGround    = DripCanopyRain + ThroughfallRain
    SnowfallGround    = DripCanopySnow + ThroughfallSnow
    SnowDepthIncr     = SnowfallGround / SnowfallDensity
    if ( (SurfaceType == 2) .and. (TemperatureGrd > ConstFreezePoint) ) then
       SnowfallGround = 0.0
       SnowDepthIncr  = 0.0
    endif

    end associate

  end subroutine CanopyWaterIntercept

end module NoahmpGpuCanopyWaterInterceptMod
