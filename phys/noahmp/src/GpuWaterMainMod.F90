module NoahmpGpuWaterMainMod

! S4 GENERATED DEFAULT-DISPATCH CLONE: unsupported callees are physically absent.
! Source file: WaterMainMod.F90; regenerate with generate_s4_specialized.py.

!!! Main water module including all water relevant processes
!!! canopy water -> snowpack water -> soil water -> ground water

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuCanopyHydrologyMod,     only : CanopyHydrology
  use NoahmpGpuSnowWaterMainMod,       only : SnowWaterMain
  use NoahmpGpuSoilWaterMainMod,       only : SoilWaterMain
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine WaterMain(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: WATER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd      ! loop index
    integer :: soa_icol_
    integer :: nmp_k

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    noahmp main time step [s]
              SoilTimeStep           => config_soa%domain%SoilTimeStep(soa_icol_)           ,& ! in,    soil process timestep [s]
              SurfaceType            => config_soa%domain%SurfaceType(soa_icol_)            ,& ! in,    surface type 1-soil; 2-lake 
              FlagCropland           => config_soa%domain%FlagCropland(soa_icol_)           ,& ! in,    flag to identify croplands
              FlagWetland            => config_soa%domain%FlagWetland(soa_icol_)            ,& ! in,    flag to identify wetlands
              FlagUrban              => config_soa%domain%FlagUrban(soa_icol_)              ,& ! in,    urban point flag
              FlagSoilProcess        => config_soa%domain%FlagSoilProcess(soa_icol_)        ,& ! in,    flag to calculate soil processes
              NumSoilTimeStep        => config_soa%domain%NumSoilTimeStep(soa_icol_)        ,& ! in,    number of timesteps for soil process calculation
              OptWetlandModel        => config_soa%nmlist%OptWetlandModel(soa_icol_)        ,& ! in,    options for wetland model
              VaporizeGrd            => water_soa%flux%VaporizeGrd(soa_icol_)               ,& ! in,    ground vaporize rate total (evap+sublim) [mm/s]
              CondenseVapGrd         => water_soa%flux%CondenseVapGrd(soa_icol_)            ,& ! in,    ground vapor condense rate total (dew+frost) [mm/s]
              RainfallGround         => water_soa%flux%RainfallGround(soa_icol_)            ,& ! in,    ground surface rain rate [mm/s]
              SoilTranspFac          => water_soa%state%SoilTranspFac            ,& ! in,    soil water transpiration factor (0 to 1)
              WaterStorageLakeMax    => water_soa%param%WaterStorageLakeMax(soa_icol_)      ,& ! in,    maximum lake water storage [mm]
              NumSoilLayerRoot       => water_soa%param%NumSoilLayerRoot(soa_icol_)         ,& ! in,    number of soil layers with root present
              FlagFrozenGround       => energy_soa%state%FlagFrozenGround(soa_icol_)        ,& ! in,    frozen ground (logical) to define latent heat pathway
              LatHeatVapGrd          => energy_soa%state%LatHeatVapGrd(soa_icol_)           ,& ! in,    latent heat of vaporization/subli [J/kg], ground
              DensityAirRefHeight    => energy_soa%state%DensityAirRefHeight(soa_icol_)     ,& ! in,    density air [kg/m3]
              ExchCoeffShSfc         => energy_soa%state%ExchCoeffShSfc(soa_icol_)          ,& ! in,    exchange coefficient [m/s] for heat, surface, grid mean
              SpecHumidityRefHeight  => forcing_soa%SpecHumidityRefHeight(noahmp%config%domain%ColumnIndex)        ,& ! in,    specific humidity [kg/kg] at reference height
              HeatLatentGrd          => energy_soa%flux%HeatLatentGrd(soa_icol_)            ,& ! in,    total ground latent heat [W/m2] (+ to atm)
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! inout, actual number of snow layers (negative)
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! inout, thickness of snow/soil layers [m]
              SnowWaterEquiv         => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! inout, snow water equivalent [mm]
              SnowWaterEquivPrev     => water_soa%state%SnowWaterEquivPrev(soa_icol_)       ,& ! inout, snow water equivalent at last time step [mm]
              SoilLiqWater           => water_soa%state%SoilLiqWater             ,& ! inout, soil water content [m3/m3]
              SoilIce                => water_soa%state%SoilIce                  ,& ! inout, soil ice moisture [m3/m3]
              SoilMoisture           => water_soa%state%SoilMoisture             ,& ! inout, total soil moisture [m3/m3]
              WaterStorageLake       => water_soa%state%WaterStorageLake(soa_icol_)         ,& ! inout, water storage in lake (can be negative) [mm]
              PondSfcThinSnwMelt     => water_soa%state%PondSfcThinSnwMelt(soa_icol_)       ,& ! inout, surface ponding [mm] from snowmelt when thin snow has no layer
              WaterHeadSfc           => water_soa%state%WaterHeadSfc(soa_icol_)             ,& ! inout, surface water head (mm) 
              IrrigationAmtFlood     => water_soa%state%IrrigationAmtFlood(soa_icol_)       ,& ! inout, flood irrigation water amount [m]
              IrrigationAmtMicro     => water_soa%state%IrrigationAmtMicro(soa_icol_)       ,& ! inout, micro irrigation water amount [m]
              SoilSfcInflow          => water_soa%flux%SoilSfcInflow(soa_icol_)             ,& ! inout, water input on soil surface [m/s]
              EvapSoilSfcLiq         => water_soa%flux%EvapSoilSfcLiq(soa_icol_)            ,& ! inout, evaporation from soil surface [m/s]
              DewSoilSfcLiq          => water_soa%flux%DewSoilSfcLiq(soa_icol_)             ,& ! inout, soil surface dew rate [mm/s]
              FrostSnowSfcIce        => water_soa%flux%FrostSnowSfcIce(soa_icol_)           ,& ! inout, snow surface frost rate[mm/s]
              SublimSnowSfcIce       => water_soa%flux%SublimSnowSfcIce(soa_icol_)          ,& ! inout, snow surface sublimation rate[mm/s]
              TranspWatLossSoil      => water_soa%flux%TranspWatLossSoil         ,& ! inout, transpiration water loss from soil layers [m/s]
              GlacierExcessFlow      => water_soa%flux%GlacierExcessFlow(soa_icol_)         ,& ! inout, glacier excess flow [mm/s]
              GlacierExcessFlowAcc   => water_soa%flux%GlacierExcessFlowAcc(soa_icol_)      ,& ! inout, accumulated glacier excess flow [mm]
              SoilSfcInflowAcc       => water_soa%flux%SoilSfcInflowAcc(soa_icol_)          ,& ! inout, accumulated water flux into soil during soil timestep [m/s * dt_soil/dt_main]
              EvapSoilSfcLiqAcc      => water_soa%flux%EvapSoilSfcLiqAcc(soa_icol_)         ,& ! inout, accumulated soil surface evaporation during soil timestep [m/s * dt_soil/dt_main]
              TranspWatLossSoilAcc   => water_soa%flux%TranspWatLossSoilAcc      ,& ! inout, accumualted transpiration water loss during soil timestep [m/s * dt_soil/dt_main]
              SpecHumidity2mBare     => energy_soa%state%SpecHumidity2mBare(soa_icol_)      ,& ! out,   bare ground 2-m specific humidity [kg/kg]
              SpecHumiditySfc        => energy_soa%state%SpecHumiditySfc(soa_icol_)         ,& ! out,   specific humidity at surface [kg/kg]
              EvapGroundNet          => water_soa%flux%EvapGroundNet(soa_icol_)             ,& ! out,   net ground (soil/snow) evaporation [mm/s]
              Transpiration          => water_soa%flux%Transpiration(soa_icol_)             ,& ! out,   transpiration rate [mm/s]
              EvapCanopyNet          => water_soa%flux%EvapCanopyNet(soa_icol_)             ,& ! out,   evaporation of intercepted water [mm/s]
              RunoffSurface          => water_soa%flux%RunoffSurface(soa_icol_)             ,& ! out,   surface runoff [mm/dt_soil] per soil timestep
              RunoffSubsurface       => water_soa%flux%RunoffSubsurface(soa_icol_)          ,& ! out,   subsurface runoff [mm/dt_soil] per soil timestep
              TileDrain              => water_soa%flux%TileDrain(soa_icol_)                 ,& ! out,   tile drainage per soil timestep [mm/dt_soil]
              SnowBotOutflow         => water_soa%flux%SnowBotOutflow(soa_icol_)            ,& ! out,   total water (snowmelt+rain through pack) out of snow bottom [mm/s]
              WaterToAtmosTotal      => water_soa%flux%WaterToAtmosTotal(soa_icol_)         ,& ! out,   total water vapor flux to atmosphere [mm/s]
              SoilSfcInflowMean      => water_soa%flux%SoilSfcInflowMean(soa_icol_)         ,& ! out,   mean water flux into soil during soil timestep [m/s]
              EvapSoilSfcLiqMean     => water_soa%flux%EvapSoilSfcLiqMean(soa_icol_)        ,& ! out,   mean soil surface evaporation during soil timestep [m/s]
              TranspWatLossSoilMean  => water_soa%flux%TranspWatLossSoilMean     ,& ! out,   mean transpiration water loss during soil timestep [m/s]
              PondSfcThinSnwComb     => water_soa%state%PondSfcThinSnwComb(soa_icol_)       ,& ! out,   surface ponding [mm] from liquid in thin snow layer combination
              PondSfcThinSnwTrans    => water_soa%state%PondSfcThinSnwTrans(soa_icol_)       & ! out,   surface ponding [mm] from thin snow liquid during transition from multilayer to no layer
             )
! ----------------------------------------------------------------------

    ! initialize
    TranspWatLossSoil(soa_icol_, :)  = 0.0
    SoilSfcInflow      = 0.0
    RunoffSurface      = 0.0
    RunoffSubsurface   = 0.0
    TileDrain          = 0.0

    ! prepare for water process
    ! phase22/05: explicit loop; the strided-section expression made a device-heap temporary (malloc/free)
    do nmp_k = lbound(SoilIce,2), ubound(SoilIce,2)
       SoilIce(soa_icol_, nmp_k) = max(0.0, SoilMoisture(soa_icol_, nmp_k)-SoilLiqWater(soa_icol_, nmp_k))
    enddo
    SnowWaterEquivPrev = SnowWaterEquiv
    ! compute soil/snow surface evap/dew rate based on energy flux
    VaporizeGrd        = max(HeatLatentGrd/LatHeatVapGrd, 0.0)       ! positive part of ground latent heat; Barlage change to ground v3.6
    CondenseVapGrd     = abs(min(HeatLatentGrd/LatHeatVapGrd, 0.0))  ! negative part of ground latent heat
    EvapGroundNet      = VaporizeGrd - CondenseVapGrd

    ! canopy-intercepted snowfall/rainfall, drips, and throughfall
    call CanopyHydrology(noahmp)

    ! ground sublimation and evaporation
    SublimSnowSfcIce    = 0.0
    if ( SnowWaterEquiv > 0.0 ) then
       SublimSnowSfcIce = min(VaporizeGrd, SnowWaterEquiv/MainTimeStep)
    endif
    EvapSoilSfcLiq      = VaporizeGrd - SublimSnowSfcIce

    ! ground frost and dew
    FrostSnowSfcIce     = 0.0
    if ( SnowWaterEquiv > 0.0 ) then
       FrostSnowSfcIce  = CondenseVapGrd
    endif
    DewSoilSfcLiq       = CondenseVapGrd - FrostSnowSfcIce

    ! snowpack water processs
    call SnowWaterMain(noahmp)

    ! accumulate glacier excessive flow [mm]
    GlacierExcessFlowAcc = GlacierExcessFlowAcc + GlacierExcessFlow * MainTimeStep

    ! treat frozen ground/soil
    if ( FlagFrozenGround .eqv. .true. ) then
       SoilIce(soa_icol_, 1)     = SoilIce(soa_icol_, 1) + (DewSoilSfcLiq-EvapSoilSfcLiq) * MainTimeStep / &
                                     (ThicknessSnowSoilLayer(soa_icol_, 1)*1000.0)
       DewSoilSfcLiq  = 0.0
       EvapSoilSfcLiq = 0.0
       if ( SoilIce(soa_icol_, 1) < 0.0 ) then
          SoilLiqWater(soa_icol_, 1) = SoilLiqWater(soa_icol_, 1) + SoilIce(soa_icol_, 1)
          SoilIce(soa_icol_, 1)      = 0.0
       endif
       SoilMoisture(soa_icol_, 1) = SoilLiqWater(soa_icol_, 1) + SoilIce(soa_icol_, 1)
    endif
    EvapSoilSfcLiq = EvapSoilSfcLiq * 0.001 ! mm/s -> m/s

    ! transpiration mm/s -> m/s
    do LoopInd = 1, NumSoilLayerRoot
       TranspWatLossSoil(soa_icol_, LoopInd) = Transpiration * SoilTranspFac(soa_icol_, LoopInd) * 0.001
    enddo

    ! total surface input water to soil mm/s -> m/s
    SoilSfcInflow    = (PondSfcThinSnwMelt + PondSfcThinSnwComb + PondSfcThinSnwTrans) / &
                       MainTimeStep * 0.001  ! convert units (mm/s -> m/s)
    if ( NumSnowLayerNeg == 0 ) then
       SoilSfcInflow = SoilSfcInflow + (SnowBotOutflow + DewSoilSfcLiq + RainfallGround) * 0.001
    else
       SoilSfcInflow = SoilSfcInflow + (SnowBotOutflow + DewSoilSfcLiq) * 0.001
    endif

#ifdef WRF_HYDRO
    SoilSfcInflow    = SoilSfcInflow + WaterHeadSfc / MainTimeStep * 0.001
#endif

    ! calculate soil process only at soil timestep
    SoilSfcInflowAcc     = SoilSfcInflowAcc     + SoilSfcInflow
    EvapSoilSfcLiqAcc    = EvapSoilSfcLiqAcc    + EvapSoilSfcLiq
    do nmp_k = lbound(TranspWatLossSoilAcc,2), ubound(TranspWatLossSoilAcc,2)
       TranspWatLossSoilAcc(soa_icol_, nmp_k) = TranspWatLossSoilAcc(soa_icol_, nmp_k) + TranspWatLossSoil(soa_icol_, nmp_k)
    enddo

    ! start soil water processes
    if ( FlagSoilProcess .eqv. .true. ) then

       ! irrigation: call flood irrigation and add to SoilSfcInflowAcc

       ! irrigation: call micro irrigation assuming we implement drip in first layer
       ! of the Noah-MP. Change layer 1 moisture wrt to MI rate

       ! compute mean water flux during soil timestep
       SoilSfcInflowMean     = SoilSfcInflowAcc / NumSoilTimeStep
       EvapSoilSfcLiqMean    = EvapSoilSfcLiqAcc / NumSoilTimeStep
       do nmp_k = lbound(TranspWatLossSoilMean,2), ubound(TranspWatLossSoilMean,2)
          TranspWatLossSoilMean(soa_icol_, nmp_k) = TranspWatLossSoilAcc(soa_icol_, nmp_k) / NumSoilTimeStep
       enddo

       ! lake/soil water balances
       if ( SurfaceType == 2 ) then   ! lake
          RunoffSurface = 0.0
          if ( WaterStorageLake >= WaterStorageLakeMax ) RunoffSurface = SoilSfcInflowMean*1000.0*SoilTimeStep             ! mm per soil timestep
          WaterStorageLake = WaterStorageLake + (SoilSfcInflowMean-EvapSoilSfcLiqMean)*1000.0*SoilTimeStep - RunoffSurface ! mm per soil timestep
       else                           ! soil
          ! soil water processes (including Top model groundwater and shallow water MMF groundwater)
          call SoilWaterMain(noahmp)
       endif

       ! merge excess glacier snow flow to subsurface runoff
       RunoffSubsurface = RunoffSubsurface + GlacierExcessFlowAcc  ! mm per soil timestep

    endif ! FlagSoilProcess soil timestep

    ! update surface water vapor flux ! urban - jref
    WaterToAtmosTotal = Transpiration + EvapCanopyNet + EvapGroundNet
    if ( (FlagUrban .eqv. .true.) ) then
       SpecHumiditySfc    = WaterToAtmosTotal / (DensityAirRefHeight*ExchCoeffShSfc) + SpecHumidityRefHeight
       SpecHumidity2mBare = SpecHumiditySfc
    endif

    ! call surface wetland scheme (due to subgrid wetland treatment, currently no flag control)
    !if ( (FlagWetland .eqv. .true.) .and. (OptWetlandModel > 0) ) then
    if ( OptWetlandModel > 0 ) then
    endif 

    end associate

  end subroutine WaterMain

end module NoahmpGpuWaterMainMod
