module NoahmpGpuBalanceErrorCheckGlacierMod

!!! Check glacier water and energy balance and report error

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
  subroutine BalanceWaterInitGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in NOAHMP_GLACIER)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                             &
              SnowWaterEquiv     => water_soa%state%SnowWaterEquiv(soa_icol_)     ,& ! in,  snow water equivalent [mm]
              WaterStorageTotBeg => water_soa%state%WaterStorageTotBeg(soa_icol_)  & ! out, total water storage [mm] at the beginning
             )
! ----------------------------------------------------------------------

    ! compute total glacier water storage before NoahMP processes
    ! need more work on including glacier ice mass underneath snow
    WaterStorageTotBeg = SnowWaterEquiv

    end associate

  end subroutine BalanceWaterInitGlacier


!!!! Water balance check and report error
  subroutine BalanceWaterCheckGlacier(noahmp, column_status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: ERROR_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                             &
              GridIndexI         => noahmp%config%domain%GridIndexI       ,& ! in,  grid index in x-direction
              GridIndexJ         => noahmp%config%domain%GridIndexJ       ,& ! in,  grid index in y-direction
              MainTimeStep       => config_soa%domain%MainTimeStep(soa_icol_)     ,& ! in,  main noahmp timestep [s]
              SnowWaterEquiv     => water_soa%state%SnowWaterEquiv(soa_icol_)     ,& ! in,  snow water equivalent [mm]
              WaterStorageTotBeg => water_soa%state%WaterStorageTotBeg(soa_icol_) ,& ! in,  total water storage [mm] at the beginning
              PrecipTotRefHeight => water_soa%flux%PrecipTotRefHeight(soa_icol_)  ,& ! in,  total precipitation [mm/s] at reference height
              EvapGroundNet      => water_soa%flux%EvapGroundNet(soa_icol_)       ,& ! in,  net ground evaporation [mm/s]
              RunoffSurface      => water_soa%flux%RunoffSurface(soa_icol_)       ,& ! in,  surface runoff [mm/s]
              RunoffSubsurface   => water_soa%flux%RunoffSubsurface(soa_icol_)    ,& ! in,  subsurface runoff [mm/s]
              WaterStorageTotEnd => water_soa%state%WaterStorageTotEnd(soa_icol_) ,& ! out, total water storage [mm] at the end
              WaterBalanceError  => water_soa%state%WaterBalanceError(soa_icol_)   & ! out, water balance error [mm] per time step
             )
! ----------------------------------------------------------------------

    ! Error in water balance should be < 0.1 mm
    ! compute total glacier water storage before NoahMP processes
    ! need more work on including glacier ice mass underneath snow
    WaterStorageTotEnd = SnowWaterEquiv
    WaterBalanceError  = WaterStorageTotEnd - WaterStorageTotBeg - &
                         (PrecipTotRefHeight - EvapGroundNet - RunoffSurface - RunoffSubsurface) * MainTimeStep

#ifndef WRF_HYDRO
    if ( abs(WaterBalanceError) > 0.1 ) then
       call NoahmpStatusSet(column_status, NOAHMP_ERR_WATER_BALANCE, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
         WaterBalanceError, WaterStorageTotEnd)
       return
    endif
#endif

    end associate

  end subroutine BalanceWaterCheckGlacier


!!!! Energy balance check and error report
  subroutine BalanceEnergyCheckGlacier(noahmp, column_status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: ERROR_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              GridIndexI           => noahmp%config%domain%GridIndexI         ,& ! in,  grid index in x-direction
              GridIndexJ           => noahmp%config%domain%GridIndexJ         ,& ! in,  grid index in y-direction
              OptSnowAlbedo        => config_soa%nmlist%OptSnowAlbedo(soa_icol_)      ,& ! in,  options for ground snow surface albedo
              RadSwDownRefHeight   => forcing_soa%RadSwDownRefHeight(noahmp%config%domain%ColumnIndex)       ,& ! in,  downward shortwave radiation [W/m2] at reference height
              RadSwAbsSfc          => energy_soa%flux%RadSwAbsSfc(soa_icol_)          ,& ! in,  total absorbed solar radiation [W/m2]
              RadSwAbsSnowSoilLayer=> energy_soa%flux%RadSwAbsSnowSoilLayer,& ! in,  total absorbed solar radiation by snow/soil for each layer [W/m2]
              RadSwReflSfc         => energy_soa%flux%RadSwReflSfc(soa_icol_)         ,& ! in,  total reflected solar radiation [W/m2]
              RadLwNetSfc          => energy_soa%flux%RadLwNetSfc(soa_icol_)          ,& ! in,  total net longwave rad [W/m2] (+ to atm)
              HeatSensibleSfc      => energy_soa%flux%HeatSensibleSfc(soa_icol_)      ,& ! in,  total sensible heat [W/m2] (+ to atm)
              HeatLatentGrd        => energy_soa%flux%HeatLatentGrd(soa_icol_)        ,& ! in,  total ground latent heat [W/m2] (+ to atm)
              HeatGroundTot        => energy_soa%flux%HeatGroundTot(soa_icol_)        ,& ! in,  total ground heat flux [W/m2] (+ to soil/snow)
              RadSwAbsGrd          => energy_soa%flux%RadSwAbsGrd(soa_icol_)          ,& ! in,  solar radiation absorbed by ground [W/m2]
              HeatPrecipAdvSfc     => energy_soa%flux%HeatPrecipAdvSfc(soa_icol_)     ,& ! in,  precipitation advected heat - total [W/m2]
              EnergyBalanceError   => energy_soa%state%EnergyBalanceError(soa_icol_)  ,& ! out, error in surface energy balance [W/m2]
              RadSwBalanceError    => energy_soa%state%RadSwBalanceError(soa_icol_)    & ! out, error in shortwave radiation balance [W/m2]
             )
! ----------------------------------------------------------------------

    ! error in shortwave radiation balance should be <0.01 W/m2
    RadSwBalanceError = RadSwDownRefHeight - (RadSwAbsSfc + RadSwReflSfc)

    ! print out diagnostics when error is large
    if ( abs(RadSwBalanceError) > 0.01 ) then
       call NoahmpStatusSet(column_status, NOAHMP_ERR_SHORTWAVE_BALANCE, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
         RadSwBalanceError, RadSwDownRefHeight)
       return
    endif

    ! SNICAR
    if ( OptSnowAlbedo == 3 ) then
       if ( abs(RadSwAbsGrd-sum(RadSwAbsSnowSoilLayer(soa_icol_, :)))>0.001 ) then ! original check is 0.0001, precision issue
          call NoahmpStatusSet(column_status, NOAHMP_ERR_SNICAR_BALANCE, &
            NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
            RadSwAbsGrd-sum(RadSwAbsSnowSoilLayer(soa_icol_, :)), RadSwAbsGrd)
          return
       endif
    endif

    ! error in surface energy balance should be <0.01 W/m2
    EnergyBalanceError = RadSwAbsGrd + HeatPrecipAdvSfc - (RadLwNetSfc + HeatSensibleSfc + HeatLatentGrd + HeatGroundTot)
    ! print out diagnostics when error is large
    if ( abs(EnergyBalanceError) > 0.01 ) then
       call NoahmpStatusSet(column_status, NOAHMP_ERR_ENERGY_BALANCE, &
         NOAHMP_STATUS_FATAL, NOAHMP_STAGE_BALANCE, GridIndexI, GridIndexJ, &
         EnergyBalanceError, RadSwAbsSfc)
       return
    endif

    end associate

  end subroutine BalanceEnergyCheckGlacier

end module NoahmpGpuBalanceErrorCheckGlacierMod
