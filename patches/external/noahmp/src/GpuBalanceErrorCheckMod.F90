module NoahmpGpuBalanceErrorCheckMod

!!! Check water and energy balance and report error

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusSet, &
    NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, NOAHMP_ERR_WATER_BALANCE, &
    NOAHMP_ERR_SHORTWAVE_BALANCE, NOAHMP_ERR_SNICAR_BALANCE, NOAHMP_ERR_ENERGY_BALANCE
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

!!!! Water balance check initialization
  subroutine BalanceWaterInit(noahmp)
    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in NOAHMP_SFLX)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd      ! loop index
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,  number of soil layers
              SurfaceType            => config_soa%domain%SurfaceType(soa_icol_)            ,& ! in,  surface type 1-soil; 2-lake
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,  thickness of snow/soil layers [m]
              CanopyLiqWater         => water_soa%state%CanopyLiqWater(soa_icol_)           ,& ! in,  canopy intercepted liquid water [mm]
              CanopyIce              => water_soa%state%CanopyIce(soa_icol_)                ,& ! in,  canopy intercepted ice [mm]
              SnowWaterEquiv         => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! in,  snow water equivalent [mm]
              SoilMoisture           => water_soa%state%SoilMoisture             ,& ! in,  total soil moisture [m3/m3]
              WaterStorageAquifer    => water_soa%state%WaterStorageAquifer(soa_icol_)      ,& ! in,  water storage in aquifer [mm]
              WaterStorageWetland    => water_soa%state%WaterStorageWetland(soa_icol_)      ,& ! in,  water storage in wetland [mm]
              WaterStorageTotBeg     => water_soa%state%WaterStorageTotBeg(soa_icol_)        & ! out, total water storage [mm] at the beginning
             )
! ----------------------------------------------------------------------

    ! compute total water storage before NoahMP processes
    if ( SurfaceType == 1 ) then  ! soil
       WaterStorageTotBeg = CanopyLiqWater + CanopyIce + SnowWaterEquiv + WaterStorageAquifer + WaterStorageWetland
       do LoopInd = 1, NumSoilLayer
          WaterStorageTotBeg = WaterStorageTotBeg + SoilMoisture(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) * 1000.0
       enddo
    endif

    end associate

  end subroutine BalanceWaterInit


!!!! Water balance check and report error
  subroutine BalanceWaterCheck(noahmp, status)
    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: ERROR
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: status

! local variable
    integer                          :: LoopInd      ! loop index
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                        &
              NumSoilLayer            => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,    number of soil layers
              SurfaceType             => config_soa%domain%SurfaceType(soa_icol_)            ,& ! in,    surface type 1-soil; 2-lake
              GridIndexI              => noahmp%config%domain%GridIndexI             ,& ! in,    grid index in x-direction
              GridIndexJ              => noahmp%config%domain%GridIndexJ             ,& ! in,    grid index in y-direction
              ThicknessSnowSoilLayer  => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,    thickness of snow/soil layers [m]
              MainTimeStep            => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    main noahmp timestep [s]
              FlagCropland            => config_soa%domain%FlagCropland(soa_icol_)           ,& ! in,    flag to identify croplands
              FlagSoilProcess         => config_soa%domain%FlagSoilProcess(soa_icol_)        ,& ! in,    flag to calculate soil process
              IrriFracThreshold       => water_soa%param%IrriFracThreshold(soa_icol_)        ,& ! in,    irrigation fraction parameter
              IrrigationFracGrid      => water_soa%state%IrrigationFracGrid(soa_icol_)       ,& ! in,    total input irrigation fraction
              WaterTableDepth         => water_soa%state%WaterTableDepth(soa_icol_)          ,& ! in,    water table depth [m]
              CanopyLiqWater          => water_soa%state%CanopyLiqWater(soa_icol_)           ,& ! in,    canopy intercepted liquid water [mm]
              CanopyIce               => water_soa%state%CanopyIce(soa_icol_)                ,& ! in,    canopy intercepted ice [mm]
              SnowWaterEquiv          => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! in,    snow water equivalent [mm]
              SoilMoisture            => water_soa%state%SoilMoisture             ,& ! in,    total soil moisture [m3/m3]
              WaterStorageAquifer     => water_soa%state%WaterStorageAquifer(soa_icol_)      ,& ! in,    water storage in aquifer [mm]
              WaterStorageWetland     => water_soa%state%WaterStorageWetland(soa_icol_)      ,& ! in,    water storage in wetland [mm]
              WaterStorageTotBeg      => water_soa%state%WaterStorageTotBeg(soa_icol_)       ,& ! in,    total water storage [mm] at the beginning
              PrecipTotRefHeight      => water_soa%flux%PrecipTotRefHeight(soa_icol_)        ,& ! in,    total precipitation [mm/s] at reference height
              EvapCanopyNet           => water_soa%flux%EvapCanopyNet(soa_icol_)             ,& ! in,    evaporation of intercepted water [mm/s]
              Transpiration           => water_soa%flux%Transpiration(soa_icol_)             ,& ! in,    transpiration rate [mm/s]
              EvapGroundNet           => water_soa%flux%EvapGroundNet(soa_icol_)             ,& ! in,    net ground (soil/snow) evaporation [mm/s]
              RunoffSurface           => water_soa%flux%RunoffSurface(soa_icol_)             ,& ! in,    surface runoff [mm/dt_soil] per soil timestep
              RunoffSubsurface        => water_soa%flux%RunoffSubsurface(soa_icol_)          ,& ! in,    subsurface runoff [mm/dt_soil] per soil timestep
              TileDrain               => water_soa%flux%TileDrain(soa_icol_)                 ,& ! in,    tile drainage [mm/dt_soil] per soil timestep
              IrrigationRateSprinkler => water_soa%flux%IrrigationRateSprinkler(soa_icol_)   ,& ! in,    rate of irrigation by sprinkler [m/timestep]
              IrrigationRateMicro     => water_soa%flux%IrrigationRateMicro(soa_icol_)       ,& ! in,    micro irrigation water rate [m/timestep]
              IrrigationRateFlood     => water_soa%flux%IrrigationRateFlood(soa_icol_)       ,& ! in,    flood irrigation water rate [m/timestep]
              SfcWaterTotChgAcc       => water_soa%flux%SfcWaterTotChgAcc(soa_icol_)         ,& ! inout, accumulated snow,soil,canopy water change per soil timestep [mm]
              PrecipTotAcc            => water_soa%flux%PrecipTotAcc(soa_icol_)              ,& ! inout, accumulated precipitation per soil timestep [mm]
              EvapCanopyNetAcc        => water_soa%flux%EvapCanopyNetAcc(soa_icol_)          ,& ! inout, accumulated net canopy evaporation per soil timestep [mm]
              TranspirationAcc        => water_soa%flux%TranspirationAcc(soa_icol_)          ,& ! inout, accumulated transpiration per soil timestep [mm]
              EvapGroundNetAcc        => water_soa%flux%EvapGroundNetAcc(soa_icol_)          ,& ! inout, accumulated net ground evaporation per soil timestep [mm]
              WaterStorageTotEnd      => water_soa%state%WaterStorageTotEnd(soa_icol_)       ,& ! out,   total water storage [mm] at the end
              WaterBalanceError       => water_soa%state%WaterBalanceError(soa_icol_)         & ! out,   water balance error [mm] per time step
             )
! ----------------------------------------------------------------------

    ! before water balance check, add irrigation water to precipitation
    if ( (FlagCropland .eqv. .true.) .and. (IrrigationFracGrid >= IrriFracThreshold) ) then
       PrecipTotRefHeight = PrecipTotRefHeight + IrrigationRateSprinkler * 1000.0 / MainTimeStep  ! irrigation
    endif

    ! only water balance check for every soil timestep
    ! Error in water balance should be < 0.1 mm
    if ( SurfaceType == 1 ) then   ! soil
       WaterStorageTotEnd = CanopyLiqWater + CanopyIce + SnowWaterEquiv + WaterStorageAquifer + WaterStorageWetland
       do LoopInd = 1, NumSoilLayer
          WaterStorageTotEnd = WaterStorageTotEnd + SoilMoisture(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) * 1000.0
       enddo
       ! accumualted water change (only for canopy and snow during non-soil timestep)
       SfcWaterTotChgAcc = SfcWaterTotChgAcc + (WaterStorageTotEnd - WaterStorageTotBeg)  ! snow, canopy, and soil water change
       PrecipTotAcc      = PrecipTotAcc      + PrecipTotRefHeight * MainTimeStep          ! accumulated precip 
       EvapCanopyNetAcc  = EvapCanopyNetAcc  + EvapCanopyNet      * MainTimeStep          ! accumulated canopy evapo
       TranspirationAcc  = TranspirationAcc  + Transpiration      * MainTimeStep          ! accumulated transpiration
       EvapGroundNetAcc  = EvapGroundNetAcc  + EvapGroundNet      * MainTimeStep          ! accumulated soil evapo

       ! check water balance at soil timestep
       if ( FlagSoilProcess .eqv. .true. ) then
          WaterBalanceError = SfcWaterTotChgAcc - (PrecipTotAcc + IrrigationRateMicro*1000.0 + IrrigationRateFlood*1000.0 - &
                              EvapCanopyNetAcc - TranspirationAcc - EvapGroundNetAcc - RunoffSurface - RunoffSubsurface -   &
                              TileDrain)
#ifndef WRF_HYDRO
          if ( abs(WaterBalanceError) > 0.1 ) then
             call NoahmpStatusSet(status, NOAHMP_ERR_WATER_BALANCE, &
               NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
               WaterBalanceError, WaterStorageTotEnd)
             return
          endif
#endif
       endif ! FlagSoilProcess

    else ! water point
       WaterBalanceError = 0.0
    endif

    end associate

  end subroutine BalanceWaterCheck


!!!! Energy balance check and error report
  subroutine BalanceEnergyCheck(noahmp, status)
    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: ERROR
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: status
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              GridIndexI           => noahmp%config%domain%GridIndexI         ,& ! in,  grid index in x-direction
              GridIndexJ           => noahmp%config%domain%GridIndexJ         ,& ! in,  grid index in y-direction
              OptSnowAlbedo        => config_soa%nmlist%OptSnowAlbedo(soa_icol_)      ,& ! in,  options for ground snow surface albedo
              RadSwDownRefHeight   => forcing_soa%RadSwDownRefHeight(noahmp%config%domain%ColumnIndex)       ,& ! in,  downward shortwave radiation [W/m2] at reference height
              VegFrac              => energy_soa%state%VegFrac(soa_icol_)             ,& ! in,  greeness vegetation fraction
              RadSwAbsSfc          => energy_soa%flux%RadSwAbsSfc(soa_icol_)          ,& ! in,  total absorbed solar radiation [W/m2]
              RadSwAbsSnowSoilLayer=> energy_soa%flux%RadSwAbsSnowSoilLayer,& ! in,  total absorbed solar radiation by snow/soil for each layer [W/m2]
              RadSwReflSfc         => energy_soa%flux%RadSwReflSfc(soa_icol_)         ,& ! in,  total reflected solar radiation [W/m2]
              RadSwReflVeg         => energy_soa%flux%RadSwReflVeg(soa_icol_)         ,& ! in,  reflected solar radiation by vegetation [W/m2]
              RadSwReflGrd         => energy_soa%flux%RadSwReflGrd(soa_icol_)         ,& ! in,  reflected solar radiation by ground [W/m2]
              RadLwNetSfc          => energy_soa%flux%RadLwNetSfc(soa_icol_)          ,& ! in,  total net longwave rad [W/m2] (+ to atm)
              HeatSensibleSfc      => energy_soa%flux%HeatSensibleSfc(soa_icol_)      ,& ! in,  total sensible heat [W/m2] (+ to atm)
              HeatLatentCanopy     => energy_soa%flux%HeatLatentCanopy(soa_icol_)     ,& ! in,  canopy latent heat flux [W/m2] (+ to atm)
              HeatLatentGrd        => energy_soa%flux%HeatLatentGrd(soa_icol_)        ,& ! in,  total ground latent heat [W/m2] (+ to atm)
              HeatLatentTransp     => energy_soa%flux%HeatLatentTransp(soa_icol_)     ,& ! in,  latent heat flux from transpiration [W/m2] (+ to atm)
              HeatGroundTot        => energy_soa%flux%HeatGroundTot(soa_icol_)        ,& ! in,  total ground heat flux [W/m2] (+ to soil/snow)
              SnowCoverFrac        => water_soa%state%SnowCoverFrac(soa_icol_)        ,& ! in,  snow cover fraction
              RadSwAbsVeg          => energy_soa%flux%RadSwAbsVeg(soa_icol_)          ,& ! in,  solar radiation absorbed by vegetation [W/m2]
              RadSwAbsGrd          => energy_soa%flux%RadSwAbsGrd(soa_icol_)          ,& ! in,  solar radiation absorbed by ground [W/m2]
              HeatPrecipAdvSfc     => energy_soa%flux%HeatPrecipAdvSfc(soa_icol_)     ,& ! in,  precipitation advected heat - total [W/m2]
              HeatPrecipAdvBareGrd => energy_soa%flux%HeatPrecipAdvBareGrd(soa_icol_) ,& ! in,  precipitation advected heat - bare ground net [W/m2]
              HeatPrecipAdvVegGrd  => energy_soa%flux%HeatPrecipAdvVegGrd(soa_icol_)  ,& ! in,  precipitation advected heat - under canopy net [W/m2]
              HeatPrecipAdvCanopy  => energy_soa%flux%HeatPrecipAdvCanopy(soa_icol_)  ,& ! in,  precipitation advected heat - vegetation net [W/m2]
              HeatLatentIrriEvap   => energy_soa%flux%HeatLatentIrriEvap(soa_icol_)   ,& ! in,  latent heating due to sprinkler evaporation [W/m2]
              HeatCanStorageChg    => energy_soa%flux%HeatCanStorageChg(soa_icol_)    ,& ! in,  canopy heat storage change [W/m2]
              RadSwPenetrateGrd    => energy_soa%flux%RadSwPenetrateGrd    ,& ! in,  light penetrating through soil and snowpack [W/m2]
              EnergyBalanceError   => energy_soa%state%EnergyBalanceError(soa_icol_)  ,& ! out, error in surface energy balance [W/m2]
              RadSwBalanceError    => energy_soa%state%RadSwBalanceError(soa_icol_)    & ! out, error in shortwave radiation balance [W/m2]
             )
! ----------------------------------------------------------------------

    ! error in shortwave radiation balance should be <0.01 W/m2
    RadSwBalanceError = RadSwDownRefHeight - (RadSwAbsSfc + RadSwReflSfc)

    ! print out diagnostics when error is large
    if ( abs(RadSwBalanceError) > 0.01 ) then
       call NoahmpStatusSet(status, NOAHMP_ERR_SHORTWAVE_BALANCE, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
         RadSwBalanceError, RadSwDownRefHeight)
       return
    endif

    ! SNICAR
    if ( OptSnowAlbedo == 3 ) then
       if ( abs(RadSwAbsGrd-sum(RadSwAbsSnowSoilLayer(soa_icol_, :)))>0.001 ) then ! original check is 0.0001, precision issue
          call NoahmpStatusSet(status, NOAHMP_ERR_SNICAR_BALANCE, &
            NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
            RadSwAbsGrd-sum(RadSwAbsSnowSoilLayer(soa_icol_, :)), RadSwAbsGrd)
          return
       endif
    endif

    ! error in surface energy balance should be <0.01 W/m2
    EnergyBalanceError = RadSwAbsVeg + RadSwAbsGrd + HeatPrecipAdvSfc -                     &
                        (RadLwNetSfc + HeatSensibleSfc + HeatLatentCanopy + HeatLatentGrd + &
                         HeatLatentTransp + HeatGroundTot + HeatLatentIrriEvap + HeatCanStorageChg)

    ! print out diagnostics when error is large
    if ( abs(EnergyBalanceError) > 0.01 ) then
       call NoahmpStatusSet(status, NOAHMP_ERR_ENERGY_BALANCE, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
         EnergyBalanceError, RadSwAbsSfc)
       return
    endif

    end associate

  end subroutine BalanceEnergyCheck

end module NoahmpGpuBalanceErrorCheckMod
