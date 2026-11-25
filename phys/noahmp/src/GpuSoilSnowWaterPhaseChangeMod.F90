module NoahmpGpuSoilSnowWaterPhaseChangeMod

! S4 GENERATED DEFAULT-DISPATCH CLONE: unsupported callees are physically absent.
! Source file: SoilSnowWaterPhaseChangeMod.F90; regenerate with generate_s4_specialized.py.

!!! Compute the phase change (melting/freezing) of snow water and soil water

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSoilWaterSupercoolNiu06Mod,   only : SoilWaterSupercoolNiu06
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SoilSnowWaterPhaseChange(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: PHASECHANGE
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type)     , intent(inout) :: noahmp

! local variable
    integer                               :: LoopInd                        ! do loop index
    real(kind=kind_noahmp)                :: EnergyResLeft                  ! energy residual or loss after melting/freezing
    real(kind=kind_noahmp)                :: SnowWaterPrev                  ! old/previous snow water equivalent [kg/m2]
    real(kind=kind_noahmp)                :: SnowWaterRatio                 ! ratio of previous vs updated snow water equivalent 
    real(kind=kind_noahmp)                :: HeatLhTotPhsChg                ! total latent heat of phase change
    real(kind=kind_noahmp), dimension(-2:4) :: EnergyRes ! energy residual [w/m2]
    real(kind=kind_noahmp), dimension(-2:4) :: WaterPhaseChg ! melting or freezing water [kg/m2]
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatTotInit ! initial total water (ice + liq) mass
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatIceInit ! initial ice content
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatLiqInit ! initial liquid content
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatIceTmp ! soil/snow ice mass [mm]
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatLiqTmp ! soil/snow liquid water mass [mm]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              OptSnowAlbedo          => config_soa%nmlist%OptSnowAlbedo(soa_icol_)          ,& ! in,    options for ground snow surface albedo
              OptSoilSupercoolWater  => config_soa%nmlist%OptSoilSupercoolWater(soa_icol_)  ,& ! in,    options for soil supercooled liquid water
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,    number of soil layers
              NumSnowLayerMax        => config_soa%domain%NumSnowLayerMax(soa_icol_)        ,& ! in,    maximum number of snow layers
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,    actual number of snow layers (negative)
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    main noahmp timestep [s]
              SurfaceType            => config_soa%domain%SurfaceType(soa_icol_)            ,& ! in,    surface type 1-soil; 2-lake
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,    thickness of snow/soil layers [m]
              PhaseChgFacSoilSnow    => energy_soa%state%PhaseChgFacSoilSnow     ,& ! in,    energy factor for soil & snow phase change
              TemperatureSoilSnow    => energy_soa%state%TemperatureSoilSnow     ,& ! inout, snow and soil layer temperature [K]
              SoilLiqWater           => water_soa%state%SoilLiqWater             ,& ! inout, soil water content [m3/m3]
              SoilMoisture           => water_soa%state%SoilMoisture             ,& ! inout, total soil moisture [m3/m3]
              SnowIce                => water_soa%state%SnowIce                  ,& ! inout, snow layer ice [mm]
              SnowLiqWater           => water_soa%state%SnowLiqWater             ,& ! inout, snow layer liquid water [mm]
              SnowDepth              => water_soa%state%SnowDepth(soa_icol_)                ,& ! inout, snow depth [m]
              SnowWaterEquiv         => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! inout, snow water equivalent [mm]
              IndexPhaseChange       => water_soa%state%IndexPhaseChange         ,& ! out,   phase change index [0-none;1-melt;2-refreeze]
              SoilSupercoolWater     => water_soa%state%SoilSupercoolWater       ,& ! out,   supercooled water in soil [kg/m2]
              PondSfcThinSnwMelt     => water_soa%state%PondSfcThinSnwMelt(soa_icol_)       ,& ! out,   surface ponding [mm] from melt when thin snow w/o layer
              MeltGroundSnow         => water_soa%flux%MeltGroundSnow(soa_icol_)            ,& ! out,   ground snowmelt rate [mm/s]
              SnowFreezeRate         => water_soa%flux%SnowFreezeRate             & ! out,   rate of snow freezing [mm/s]
             )
! ----------------------------------------------------------------------

    !--- Initialization
    EnergyRes          = 0.0
    WaterPhaseChg      = 0.0
    MassWatTotInit     = 0.0
    MassWatIceInit     = 0.0
    MassWatLiqInit     = 0.0
    MassWatIceTmp      = 0.0
    MassWatLiqTmp      = 0.0
    MeltGroundSnow     = 0.0
    PondSfcThinSnwMelt = 0.0
    HeatLhTotPhsChg    = 0.0
    if (OptSnowAlbedo == 3) SnowFreezeRate(soa_icol_, :) = 0.0

    ! supercooled water content
    do LoopInd = -NumSnowLayerMax+1, NumSoilLayer 
         SoilSupercoolWater(soa_icol_, LoopInd) = 0.0
    enddo

    ! snow layer water mass
    do LoopInd = NumSnowLayerNeg+1, 0
       MassWatIceTmp(LoopInd) = SnowIce(soa_icol_, LoopInd)
       MassWatLiqTmp(LoopInd) = SnowLiqWater(soa_icol_, LoopInd)
    enddo

    ! soil layer water mass
    do LoopInd = 1, NumSoilLayer
       MassWatLiqTmp(LoopInd) = SoilLiqWater(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) * 1000.0
       MassWatIceTmp(LoopInd) = (SoilMoisture(soa_icol_, LoopInd) - SoilLiqWater(soa_icol_, LoopInd)) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) * 1000.0
    enddo

    ! other required variables
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       IndexPhaseChange(soa_icol_, LoopInd) = 0
       EnergyRes(LoopInd)        = 0.0
       WaterPhaseChg(LoopInd)    = 0.0
       MassWatIceInit(LoopInd)   = MassWatIceTmp(LoopInd)
       MassWatLiqInit(LoopInd)   = MassWatLiqTmp(LoopInd)
       MassWatTotInit(LoopInd)   = MassWatIceTmp(LoopInd) + MassWatLiqTmp(LoopInd)
    enddo

    !--- compute soil supercool water content
    if ( SurfaceType == 1 ) then ! land points
       do LoopInd = 1, NumSoilLayer
          if ( OptSoilSupercoolWater == 1 ) then
             if ( TemperatureSoilSnow(soa_icol_, LoopInd) < ConstFreezePoint ) then
                call SoilWaterSupercoolNiu06(noahmp, LoopInd, SoilSupercoolWater(soa_icol_, LoopInd),TemperatureSoilSnow(soa_icol_, LoopInd))
                SoilSupercoolWater(soa_icol_, LoopInd) = SoilSupercoolWater(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) * 1000.0
             endif
          endif
          if ( OptSoilSupercoolWater == 2 ) then
             if ( TemperatureSoilSnow(soa_icol_, LoopInd) < ConstFreezePoint ) then
                SoilSupercoolWater(soa_icol_, LoopInd) = SoilSupercoolWater(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) * 1000.0
             endif
          endif
       enddo
    endif

    !--- determine melting or freezing state
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       if ( (MassWatIceTmp(LoopInd) > 0.0) .and. (TemperatureSoilSnow(soa_icol_, LoopInd) >= ConstFreezePoint) ) then
          IndexPhaseChange(soa_icol_, LoopInd) = 1  ! melting
       endif
       if ( (MassWatLiqTmp(LoopInd) > SoilSupercoolWater(soa_icol_, LoopInd)) .and. &
            (TemperatureSoilSnow(soa_icol_, LoopInd) < ConstFreezePoint) ) then
          IndexPhaseChange(soa_icol_, LoopInd) = 2  ! freezing
       endif
       ! If snow exists, but its thickness is not enough to create a layer
       if ( (NumSnowLayerNeg == 0) .and. (SnowWaterEquiv > 0.0) .and. (LoopInd == 1) ) then
          if ( TemperatureSoilSnow(soa_icol_, LoopInd) >= ConstFreezePoint ) then
             IndexPhaseChange(soa_icol_, LoopInd) = 1
          endif
       endif
    enddo

    !--- Calculate the energy surplus and loss for melting and freezing
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       if ( IndexPhaseChange(soa_icol_, LoopInd) > 0 ) then
          EnergyRes(LoopInd)           = (TemperatureSoilSnow(soa_icol_, LoopInd)-ConstFreezePoint) / PhaseChgFacSoilSnow(soa_icol_, LoopInd)
          TemperatureSoilSnow(soa_icol_, LoopInd) = ConstFreezePoint
       endif
       if ( (IndexPhaseChange(soa_icol_, LoopInd) == 1) .and. (EnergyRes(LoopInd) < 0.0) ) then
          EnergyRes(LoopInd)        = 0.0
          IndexPhaseChange(soa_icol_, LoopInd) = 0
       endif
       if ( (IndexPhaseChange(soa_icol_, LoopInd) == 2) .and. (EnergyRes(LoopInd) > 0.0) ) then
          EnergyRes(LoopInd)        = 0.0
          IndexPhaseChange(soa_icol_, LoopInd) = 0
       endif
       WaterPhaseChg(LoopInd) = EnergyRes(LoopInd) * MainTimeStep / ConstLatHeatFusion
    enddo

    !--- The rate of melting for snow without a layer, needs more work.
    if ( (NumSnowLayerNeg == 0) .and. (SnowWaterEquiv > 0.0) .and. (WaterPhaseChg(1) > 0.0) ) then
       SnowWaterPrev  = SnowWaterEquiv
       SnowWaterEquiv = max(0.0, SnowWaterPrev-WaterPhaseChg(1))
       SnowWaterRatio = SnowWaterEquiv / SnowWaterPrev
       SnowDepth      = max(0.0, SnowWaterRatio*SnowDepth )
       SnowDepth      = min(max(SnowDepth,SnowWaterEquiv/500.0), SnowWaterEquiv/50.0)      ! limit adjustment to a reasonable density
       EnergyResLeft  = EnergyRes(1) - ConstLatHeatFusion * (SnowWaterPrev - SnowWaterEquiv) / MainTimeStep
       if ( EnergyResLeft > 0.0 ) then
          WaterPhaseChg(1) = EnergyResLeft * MainTimeStep / ConstLatHeatFusion
          EnergyRes(1)     = EnergyResLeft
       else
          WaterPhaseChg(1) = 0.0
          EnergyRes(1)     = 0.0
       endif
       MeltGroundSnow     = max(0.0, (SnowWaterPrev-SnowWaterEquiv)) / MainTimeStep
       HeatLhTotPhsChg    = ConstLatHeatFusion * MeltGroundSnow
       PondSfcThinSnwMelt = SnowWaterPrev - SnowWaterEquiv
    endif

    ! The rate of melting and freezing for multi-layer snow and soil
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       if ( (IndexPhaseChange(soa_icol_, LoopInd) > 0) .and. (abs(EnergyRes(LoopInd)) > 0.0) ) then
          EnergyResLeft = 0.0
          if ( WaterPhaseChg(LoopInd) > 0.0 ) then
             MassWatIceTmp(LoopInd) = max(0.0, MassWatIceInit(LoopInd)-WaterPhaseChg(LoopInd))
             EnergyResLeft          = EnergyRes(LoopInd) - ConstLatHeatFusion * &
                                      (MassWatIceInit(LoopInd) - MassWatIceTmp(LoopInd)) / MainTimeStep
          elseif ( WaterPhaseChg(LoopInd) < 0.0 ) then
             if ( LoopInd <= 0 ) then  ! snow layer
                MassWatIceTmp(LoopInd) = min(MassWatTotInit(LoopInd), MassWatIceInit(LoopInd)-WaterPhaseChg(LoopInd))
             else                      ! soil layer
                if ( MassWatTotInit(LoopInd) < SoilSupercoolWater(soa_icol_, LoopInd) ) then
                   MassWatIceTmp(LoopInd) = 0.0
                else
                   MassWatIceTmp(LoopInd) = min(MassWatTotInit(LoopInd)-SoilSupercoolWater(soa_icol_, LoopInd), &
                                                MassWatIceInit(LoopInd)-WaterPhaseChg(LoopInd))
                   MassWatIceTmp(LoopInd) = max(MassWatIceTmp(LoopInd), 0.0)
                endif
             endif
             EnergyResLeft = EnergyRes(LoopInd) - ConstLatHeatFusion * (MassWatIceInit(LoopInd) - &
                                                                        MassWatIceTmp(LoopInd)) / MainTimeStep
          endif
          MassWatLiqTmp(LoopInd) = max(0.0, MassWatTotInit(LoopInd)-MassWatIceTmp(LoopInd)) ! update liquid water mass

          ! update soil/snow temperature and energy surplus/loss
          if ( abs(EnergyResLeft) > 0.0 ) then
             TemperatureSoilSnow(soa_icol_, LoopInd) = TemperatureSoilSnow(soa_icol_, LoopInd) + PhaseChgFacSoilSnow(soa_icol_, LoopInd) * EnergyResLeft
             if ( LoopInd <= 0 ) then  ! snow
                if ( (MassWatLiqTmp(LoopInd)*MassWatIceTmp(LoopInd)) > 0.0 ) &
                   TemperatureSoilSnow(soa_icol_, LoopInd) = ConstFreezePoint
                if ( MassWatIceTmp(LoopInd) == 0.0 ) then         ! BARLAGE
                   TemperatureSoilSnow(soa_icol_, LoopInd) = ConstFreezePoint
                   EnergyRes(LoopInd+1)         = EnergyRes(LoopInd+1) + EnergyResLeft
                   WaterPhaseChg(LoopInd+1)     = EnergyRes(LoopInd+1) * MainTimeStep / ConstLatHeatFusion
                endif
             endif
          endif
          HeatLhTotPhsChg = HeatLhTotPhsChg + ConstLatHeatFusion * &
                            (MassWatIceInit(LoopInd) - MassWatIceTmp(LoopInd)) / MainTimeStep
          ! snow melting rate
          if ( LoopInd < 1 ) then
             MeltGroundSnow = MeltGroundSnow + max(0.0, (MassWatIceInit(LoopInd)-MassWatIceTmp(LoopInd))) / MainTimeStep
             if (OptSnowAlbedo == 3) then
                SnowFreezeRate(soa_icol_, LoopInd) = max(0.0, (MassWatIceTmp(LoopInd)-MassWatIceInit(LoopInd))) / MainTimeStep
             endif
          endif
       endif
    enddo

    !--- update snow and soil ice and liquid content
    do LoopInd = NumSnowLayerNeg+1, 0     ! snow
       SnowLiqWater(soa_icol_, LoopInd) = MassWatLiqTmp(LoopInd)
       SnowIce(soa_icol_, LoopInd)      = MassWatIceTmp(LoopInd)
    enddo
    do LoopInd = 1, NumSoilLayer       ! soil
       SoilLiqWater(soa_icol_, LoopInd) = MassWatLiqTmp(LoopInd) / (1000.0 * ThicknessSnowSoilLayer(soa_icol_, LoopInd))
       SoilMoisture(soa_icol_, LoopInd) = (MassWatLiqTmp(LoopInd)+MassWatIceTmp(LoopInd)) / (1000.0*ThicknessSnowSoilLayer(soa_icol_, LoopInd))
    enddo

    ! deallocate local arrays to avoid memory leaks

    end associate

  end subroutine SoilSnowWaterPhaseChange

end module NoahmpGpuSoilSnowWaterPhaseChangeMod
