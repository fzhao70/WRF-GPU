module NoahmpGpuGlacierPhaseChangeMod

!!! Compute the phase change (melting/freezing) of snow and glacier ice

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GlacierPhaseChange(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: PHASECHANGE_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type)     , intent(inout) :: noahmp

! Fixed glacier scratch bounds: capability requires NSNOW=3 and NSOIL=4.
! local variable
    integer                               :: LoopInd1, LoopInd2              ! loop index
    real(kind=kind_noahmp)                :: SnowWaterPrev                   ! old/previous snow water equivalent [kg/m2]
    real(kind=kind_noahmp)                :: SnowWaterRatio                  ! ratio of previous vs updated snow water equivalent
    real(kind=kind_noahmp)                :: HeatLhTotPhsChg                 ! total latent heat of phase change
    real(kind=kind_noahmp), dimension(-2:4) :: EnergyRes           ! energy residual [W/m2]
    real(kind=kind_noahmp), dimension(-2:4) :: GlacierPhaseChg     ! melting or freezing glacier water [kg/m2]
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatTotInit      ! initial total water (ice + liq) mass
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatIceInit      ! initial ice content
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatLiqInit      ! initial liquid content
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatIceTmp       ! soil/snow ice mass [mm]
    real(kind=kind_noahmp), dimension(-2:4) :: MassWatLiqTmp       ! soil/snow liquid water mass [mm]
    real(kind=kind_noahmp), dimension(-2:4) :: EnergyResLeft       ! energy residual or loss after melting/freezing
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              OptGlacierTreatment    => config_soa%nmlist%OptGlacierTreatment(soa_icol_)    ,& ! in,    options for glacier treatment
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,    number of soil layers
              NumSnowLayerMax        => config_soa%domain%NumSnowLayerMax(soa_icol_)        ,& ! in,    maximum number of snow layers
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,    actual number of snow layers (negative)
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    main noahmp timestep [s]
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
              MeltGroundSnow         => water_soa%flux%MeltGroundSnow(soa_icol_)            ,& ! out,   ground snowmelt rate [mm/s]
              PondSfcThinSnwMelt     => water_soa%state%PondSfcThinSnwMelt(soa_icol_)        & ! out,   surface ponding [mm] from snowmelt when thin snow has no layer
             )
! ----------------------------------------------------------------------

    !--- Initialization
    EnergyRes          = 0.0
    GlacierPhaseChg    = 0.0
    MassWatTotInit     = 0.0
    MassWatIceInit     = 0.0
    MassWatLiqInit     = 0.0
    MassWatIceTmp      = 0.0
    MassWatLiqTmp      = 0.0
    EnergyResLeft      = 0.0
    MeltGroundSnow     = 0.0
    PondSfcThinSnwMelt = 0.0
    HeatLhTotPhsChg    = 0.0

    !--- treat snowpack over glacier ice first

    ! snow layer water mass
    do LoopInd1 = NumSnowLayerNeg+1, 0
       MassWatIceTmp(LoopInd1) = SnowIce(soa_icol_, LoopInd1)
       MassWatLiqTmp(LoopInd1) = SnowLiqWater(soa_icol_, LoopInd1)
    enddo

    ! other required variables
    do LoopInd1 = NumSnowLayerNeg+1, 0
       IndexPhaseChange(soa_icol_, LoopInd1) = 0
       EnergyRes       (LoopInd1) = 0.0
       GlacierPhaseChg (LoopInd1) = 0.0
       EnergyResLeft   (LoopInd1) = 0.0
       MassWatIceInit  (LoopInd1) = MassWatIceTmp(LoopInd1)
       MassWatLiqInit  (LoopInd1) = MassWatLiqTmp(LoopInd1)
       MassWatTotInit  (LoopInd1) = MassWatIceTmp(LoopInd1) + MassWatLiqTmp(LoopInd1)
    enddo

    ! determine melting or freezing state
    do LoopInd1 = NumSnowLayerNeg+1, 0
       if ( (MassWatIceTmp(LoopInd1) > 0.0) .and. (TemperatureSoilSnow(soa_icol_, LoopInd1) >= ConstFreezePoint) ) then
          IndexPhaseChange(soa_icol_, LoopInd1) = 1  ! melting
       endif
       if ( (MassWatLiqTmp(LoopInd1) > 0.0) .and. (TemperatureSoilSnow(soa_icol_, LoopInd1) < ConstFreezePoint) ) then
          IndexPhaseChange(soa_icol_, LoopInd1) = 2  ! freezing
       endif
    enddo

    ! Calculate the energy surplus and loss for melting and freezing
    do LoopInd1 = NumSnowLayerNeg+1, 0
       if ( IndexPhaseChange(soa_icol_, LoopInd1) > 0 ) then
          EnergyRes(LoopInd1)           = (TemperatureSoilSnow(soa_icol_, LoopInd1) - ConstFreezePoint) / PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
          TemperatureSoilSnow(soa_icol_, LoopInd1) = ConstFreezePoint
       endif
       if ( (IndexPhaseChange(soa_icol_, LoopInd1) == 1) .and. (EnergyRes(LoopInd1) < 0.0) ) then
          EnergyRes(LoopInd1)           = 0.0
          IndexPhaseChange(soa_icol_, LoopInd1)    = 0
       endif
       if ( (IndexPhaseChange(soa_icol_, LoopInd1) == 2) .and. (EnergyRes(LoopInd1) > 0.0) ) then
          EnergyRes(LoopInd1)           = 0.0
          IndexPhaseChange(soa_icol_, LoopInd1)    = 0
       endif
       GlacierPhaseChg(LoopInd1)        = EnergyRes(LoopInd1) * MainTimeStep / ConstLatHeatFusion
    enddo

    ! The rate of melting for snow without a layer, needs more work.
    if ( OptGlacierTreatment == 2 ) then
       if ( (NumSnowLayerNeg == 0) .and. (SnowWaterEquiv > 0.0) .and. (TemperatureSoilSnow(soa_icol_, 1) > ConstFreezePoint) ) then
          EnergyRes(1)           = (TemperatureSoilSnow(soa_icol_, 1) - ConstFreezePoint) / PhaseChgFacSoilSnow(soa_icol_, 1)                     ! available heat
          TemperatureSoilSnow(soa_icol_, 1) = ConstFreezePoint                                                                         ! set T to freezing
          GlacierPhaseChg(1)     = EnergyRes(1) * MainTimeStep / ConstLatHeatFusion                                         ! total snow melt possible
          SnowWaterPrev          = SnowWaterEquiv
          SnowWaterEquiv         = max(0.0, SnowWaterPrev-GlacierPhaseChg(1))                                               ! snow remaining
          SnowWaterRatio         = SnowWaterEquiv / SnowWaterPrev                                                           ! fraction melted
          SnowDepth              = max(0.0, SnowWaterRatio*SnowDepth)                                                       ! new snow height
          SnowDepth              = min(max(SnowDepth,SnowWaterEquiv/500.0), SnowWaterEquiv/50.0)                            ! limit to a reasonable snow density
          EnergyResLeft(1)       = EnergyRes(1) - ConstLatHeatFusion * (SnowWaterPrev - SnowWaterEquiv) / MainTimeStep      ! excess heat
          if ( EnergyResLeft(1) > 0.0 ) then
             GlacierPhaseChg(1)     = EnergyResLeft(1) * MainTimeStep / ConstLatHeatFusion
             TemperatureSoilSnow(soa_icol_, 1) = TemperatureSoilSnow(soa_icol_, 1) + PhaseChgFacSoilSnow(soa_icol_, 1) * EnergyResLeft(1)                    ! re-heat ice
          else
             GlacierPhaseChg(1) = 0.0
             EnergyRes(1)       = 0.0
          endif
          MeltGroundSnow     = max(0.0, SnowWaterPrev-SnowWaterEquiv) / MainTimeStep                                        ! melted snow rate
          HeatLhTotPhsChg    = ConstLatHeatFusion * MeltGroundSnow                                                          ! melted snow energy
          PondSfcThinSnwMelt = SnowWaterPrev - SnowWaterEquiv                                                               ! melt water
       endif
    endif ! OptGlacierTreatment==2

    ! The rate of melting and freezing for multi-layer snow
    do LoopInd1 = NumSnowLayerNeg+1, 0
       if ( (IndexPhaseChange(soa_icol_, LoopInd1) > 0) .and. (abs(EnergyRes(LoopInd1)) > 0.0) ) then
          EnergyResLeft(LoopInd1)    = 0.0
          if ( GlacierPhaseChg(LoopInd1) > 0.0 ) then
             MassWatIceTmp(LoopInd1) = max(0.0, MassWatIceInit(LoopInd1)-GlacierPhaseChg(LoopInd1))
             EnergyResLeft(LoopInd1) = EnergyRes(LoopInd1) - ConstLatHeatFusion * &
                                       (MassWatIceInit(LoopInd1) - MassWatIceTmp(LoopInd1)) / MainTimeStep
          elseif ( GlacierPhaseChg(LoopInd1) < 0.0 ) then
             MassWatIceTmp(LoopInd1) = min(MassWatTotInit(LoopInd1), MassWatIceInit(LoopInd1)-GlacierPhaseChg(LoopInd1))
             EnergyResLeft(LoopInd1) = EnergyRes(LoopInd1) - ConstLatHeatFusion * &
                                       (MassWatIceInit(LoopInd1) - MassWatIceTmp(LoopInd1)) / MainTimeStep
          endif
          MassWatLiqTmp(LoopInd1)    = max(0.0, MassWatTotInit(LoopInd1)-MassWatIceTmp(LoopInd1))                           ! update liquid water mass

          ! update snow temperature and energy surplus/loss
          if ( abs(EnergyResLeft(LoopInd1)) > 0.0 ) then
             TemperatureSoilSnow(soa_icol_, LoopInd1) = TemperatureSoilSnow(soa_icol_, LoopInd1) + &
                                             PhaseChgFacSoilSnow(soa_icol_, LoopInd1) * EnergyResLeft(LoopInd1)
             if ( (MassWatLiqTmp(LoopInd1)*MassWatIceTmp(LoopInd1)) > 0.0 ) &
                TemperatureSoilSnow(soa_icol_, LoopInd1) = ConstFreezePoint
          endif
          HeatLhTotPhsChg = HeatLhTotPhsChg + &
                            ConstLatHeatFusion * (MassWatIceInit(LoopInd1) - MassWatIceTmp(LoopInd1)) / MainTimeStep

          ! snow melting rate
          MeltGroundSnow  = MeltGroundSnow + max(0.0, (MassWatIceInit(LoopInd1)-MassWatIceTmp(LoopInd1))) / MainTimeStep
       endif
    enddo

    !---- glacier ice layer treatment

    if ( OptGlacierTreatment == 1 ) then

       ! ice layer water mass
       do LoopInd1 = 1, NumSoilLayer
          MassWatLiqTmp(LoopInd1) = SoilLiqWater(soa_icol_, LoopInd1) * ThicknessSnowSoilLayer(soa_icol_, LoopInd1) * 1000.0
          MassWatIceTmp(LoopInd1) = (SoilMoisture(soa_icol_, LoopInd1) - SoilLiqWater(soa_icol_, LoopInd1)) * ThicknessSnowSoilLayer(soa_icol_, LoopInd1) * 1000.0
       enddo

       ! other required variables
       do LoopInd1 = 1, NumSoilLayer
          IndexPhaseChange(soa_icol_, LoopInd1) = 0
          EnergyRes(LoopInd1)        = 0.0
          GlacierPhaseChg(LoopInd1)  = 0.0
          EnergyResLeft(LoopInd1)    = 0.0
          MassWatIceInit(LoopInd1)   = MassWatIceTmp(LoopInd1)
          MassWatLiqInit(LoopInd1)   = MassWatLiqTmp(LoopInd1)
          MassWatTotInit(LoopInd1)   = MassWatIceTmp(LoopInd1) + MassWatLiqTmp(LoopInd1)
       enddo

       ! determine melting or freezing state
       do LoopInd1 = 1, NumSoilLayer
          if ( (MassWatIceTmp(LoopInd1) > 0.0) .and. (TemperatureSoilSnow(soa_icol_, LoopInd1) >= ConstFreezePoint) ) then
             IndexPhaseChange(soa_icol_, LoopInd1) = 1  ! melting
          endif
          if ( (MassWatLiqTmp(LoopInd1) > 0.0) .and. (TemperatureSoilSnow(soa_icol_, LoopInd1) < ConstFreezePoint) ) then
             IndexPhaseChange(soa_icol_, LoopInd1) = 2  ! freezing
          endif
          ! If snow exists, but its thickness is not enough to create a layer
          if ( (NumSnowLayerNeg == 0) .and. (SnowWaterEquiv > 0.0) .and. (LoopInd1 == 1) ) then
             if ( TemperatureSoilSnow(soa_icol_, LoopInd1) >= ConstFreezePoint ) then
                IndexPhaseChange(soa_icol_, LoopInd1) = 1
             endif
          endif
       enddo

       ! Calculate the energy surplus and loss for melting and freezing
       do LoopInd1 = 1, NumSoilLayer
          if ( IndexPhaseChange(soa_icol_, LoopInd1) > 0 ) then
             EnergyRes(LoopInd1)           = (TemperatureSoilSnow(soa_icol_, LoopInd1) - ConstFreezePoint) / PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
             TemperatureSoilSnow(soa_icol_, LoopInd1) = ConstFreezePoint
          endif
          if ( (IndexPhaseChange(soa_icol_, LoopInd1) == 1) .and. (EnergyRes(LoopInd1) < 0.0) ) then
             EnergyRes(LoopInd1)        = 0.0
             IndexPhaseChange(soa_icol_, LoopInd1) = 0
          endif
          if ( (IndexPhaseChange(soa_icol_, LoopInd1) == 2) .and. (EnergyRes(LoopInd1) > 0.0) ) then
             EnergyRes(LoopInd1)        = 0.0
             IndexPhaseChange(soa_icol_, LoopInd1) = 0
          endif
          GlacierPhaseChg(LoopInd1) = EnergyRes(LoopInd1) * MainTimeStep / ConstLatHeatFusion
       enddo

       ! The rate of melting for snow without a layer, needs more work.
       if ( (NumSnowLayerNeg == 0) .and. (SnowWaterEquiv > 0.0) .and. (GlacierPhaseChg(1) > 0.0) ) then
          SnowWaterPrev = SnowWaterEquiv
          SnowWaterEquiv     = max(0.0, SnowWaterPrev-GlacierPhaseChg(1))
          SnowWaterRatio   = SnowWaterEquiv / SnowWaterPrev
          SnowDepth          = max(0.0, SnowWaterRatio*SnowDepth)
          SnowDepth          = min(max(SnowDepth,SnowWaterEquiv/500.0), SnowWaterEquiv/50.0)  ! limit to a reasonable snow density
          EnergyResLeft(1)   = EnergyRes(1) - ConstLatHeatFusion * (SnowWaterPrev - SnowWaterEquiv) / MainTimeStep
          if ( EnergyResLeft(1) > 0.0 ) then
             GlacierPhaseChg(1)  = EnergyResLeft(1) * MainTimeStep / ConstLatHeatFusion
             EnergyRes(1)        = EnergyResLeft(1)
             IndexPhaseChange(soa_icol_, 1) = 1
          else
             GlacierPhaseChg(1)  = 0.0
             EnergyRes(1)        = 0.0
             IndexPhaseChange(soa_icol_, 1) = 0
          endif
          MeltGroundSnow         = max(0.0, (SnowWaterPrev-SnowWaterEquiv)) / MainTimeStep
          HeatLhTotPhsChg        = ConstLatHeatFusion * MeltGroundSnow
          PondSfcThinSnwMelt     = SnowWaterPrev - SnowWaterEquiv
       endif

       ! The rate of melting and freezing for glacier ice
       do LoopInd1 = 1, NumSoilLayer
          if ( (IndexPhaseChange(soa_icol_, LoopInd1) > 0) .and. (abs(EnergyRes(LoopInd1)) > 0.0) ) then
             EnergyResLeft(LoopInd1)    = 0.0
             if ( GlacierPhaseChg(LoopInd1) > 0.0 ) then
                MassWatIceTmp(LoopInd1) = max(0.0, MassWatIceInit(LoopInd1)-GlacierPhaseChg(LoopInd1))
                EnergyResLeft(LoopInd1) = EnergyRes(LoopInd1) - ConstLatHeatFusion * &
                                          (MassWatIceInit(LoopInd1) - MassWatIceTmp(LoopInd1)) / MainTimeStep
             elseif ( GlacierPhaseChg(LoopInd1) < 0.0 ) then
                MassWatIceTmp(LoopInd1) = min(MassWatTotInit(LoopInd1), MassWatIceInit(LoopInd1)-GlacierPhaseChg(LoopInd1))
                EnergyResLeft(LoopInd1) = EnergyRes(LoopInd1) - ConstLatHeatFusion * &
                                          (MassWatIceInit(LoopInd1) - MassWatIceTmp(LoopInd1)) / MainTimeStep
             endif
             MassWatLiqTmp(LoopInd1)    = max(0.0, MassWatTotInit(LoopInd1)-MassWatIceTmp(LoopInd1)) ! update liquid water mass

             ! update ice temperature and energy surplus/loss
             if ( abs(EnergyResLeft(LoopInd1)) > 0.0 ) then
                TemperatureSoilSnow(soa_icol_, LoopInd1) = TemperatureSoilSnow(soa_icol_, LoopInd1) + &
                                                PhaseChgFacSoilSnow(soa_icol_, LoopInd1) * EnergyResLeft(LoopInd1)
             endif
             HeatLhTotPhsChg = HeatLhTotPhsChg + &
                               ConstLatHeatFusion * (MassWatIceInit(LoopInd1) - MassWatIceTmp(LoopInd1)) / MainTimeStep
          endif
       enddo
       EnergyResLeft   = 0.0
       GlacierPhaseChg = 0.0

       !--- Deal with residuals in ice/soil

       ! first remove excess heat by reducing layer temperature
       if ( any(TemperatureSoilSnow(soa_icol_, 1:NumSoilLayer) > ConstFreezePoint) .and. &
            any(TemperatureSoilSnow(soa_icol_, 1:NumSoilLayer) < ConstFreezePoint) ) then
          do LoopInd1 = 1, NumSoilLayer
             if ( TemperatureSoilSnow(soa_icol_, LoopInd1) > ConstFreezePoint ) then
                EnergyResLeft(LoopInd1) = (TemperatureSoilSnow(soa_icol_, LoopInd1) - ConstFreezePoint) / PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
                do LoopInd2 = 1, NumSoilLayer
                   if ( (LoopInd1 /= LoopInd2) .and. (TemperatureSoilSnow(soa_icol_, LoopInd2) < ConstFreezePoint) .and. &
                        (EnergyResLeft(LoopInd1) > 0.1) ) then
                      EnergyResLeft(LoopInd2) = (TemperatureSoilSnow(soa_icol_, LoopInd2) - ConstFreezePoint) / &
                                                PhaseChgFacSoilSnow(soa_icol_, LoopInd2)
                      if ( abs(EnergyResLeft(LoopInd2)) > EnergyResLeft(LoopInd1) ) then ! LAYER ABSORBS ALL
                         EnergyResLeft(LoopInd2)       = EnergyResLeft(LoopInd2) + EnergyResLeft(LoopInd1)
                         TemperatureSoilSnow(soa_icol_, LoopInd2) = ConstFreezePoint + &
                                                         EnergyResLeft(LoopInd2) * PhaseChgFacSoilSnow(soa_icol_, LoopInd2)
                         EnergyResLeft(LoopInd1)       = 0.0
                      else
                         EnergyResLeft(LoopInd1)       = EnergyResLeft(LoopInd1) + EnergyResLeft(LoopInd2)
                         EnergyResLeft(LoopInd2)       = 0.0
                         TemperatureSoilSnow(soa_icol_, LoopInd2) = ConstFreezePoint
                      endif
                   endif
                enddo
                TemperatureSoilSnow(soa_icol_, LoopInd1) = ConstFreezePoint + EnergyResLeft(LoopInd1) * PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
             endif
          enddo
       endif

       ! now remove excess cold by increasing temperture (may not be necessary with above loop)
       if ( any(TemperatureSoilSnow(soa_icol_, 1:NumSoilLayer) > ConstFreezePoint) .and. &
            any(TemperatureSoilSnow(soa_icol_, 1:NumSoilLayer) < ConstFreezePoint) ) then
          do LoopInd1 = 1, NumSoilLayer
             if ( TemperatureSoilSnow(soa_icol_, LoopInd1) < ConstFreezePoint ) then
                EnergyResLeft(LoopInd1) = (TemperatureSoilSnow(soa_icol_, LoopInd1) - ConstFreezePoint) / PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
                do LoopInd2 = 1, NumSoilLayer
                   if ( (LoopInd1 /= LoopInd2) .and. (TemperatureSoilSnow(soa_icol_, LoopInd2) > ConstFreezePoint) .and. &
                        (EnergyResLeft(LoopInd1) < -0.1) ) then
                      EnergyResLeft(LoopInd2) = (TemperatureSoilSnow(soa_icol_, LoopInd2) - ConstFreezePoint) / &
                                                PhaseChgFacSoilSnow(soa_icol_, LoopInd2)
                      if ( EnergyResLeft(LoopInd2) > abs(EnergyResLeft(LoopInd1)) ) then  ! LAYER ABSORBS ALL
                         EnergyResLeft(LoopInd2)       = EnergyResLeft(LoopInd2) + EnergyResLeft(LoopInd1)
                         TemperatureSoilSnow(soa_icol_, LoopInd2) = ConstFreezePoint + &
                                                         EnergyResLeft(LoopInd2) * PhaseChgFacSoilSnow(soa_icol_, LoopInd2)
                         EnergyResLeft(LoopInd1)       = 0.0
                      else
                         EnergyResLeft(LoopInd1)       = EnergyResLeft(LoopInd1) + EnergyResLeft(LoopInd2)
                         EnergyResLeft(LoopInd2)       = 0.0
                         TemperatureSoilSnow(soa_icol_, LoopInd2) = ConstFreezePoint
                      endif
                   endif
                enddo
                TemperatureSoilSnow(soa_icol_, LoopInd1) = ConstFreezePoint + EnergyResLeft(LoopInd1) * PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
             endif
          enddo
       endif

       ! now remove excess heat by melting ice
       if ( any(TemperatureSoilSnow(soa_icol_, 1:NumSoilLayer) > ConstFreezePoint) .and. &
            any(MassWatIceTmp(1:NumSoilLayer) > 0.0) ) then
          do LoopInd1 = 1, NumSoilLayer
             if ( TemperatureSoilSnow(soa_icol_, LoopInd1) > ConstFreezePoint ) then
                EnergyResLeft(LoopInd1)   = (TemperatureSoilSnow(soa_icol_, LoopInd1) - ConstFreezePoint) / PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
                GlacierPhaseChg(LoopInd1) = EnergyResLeft(LoopInd1) * MainTimeStep / ConstLatHeatFusion
                do LoopInd2 = 1, NumSoilLayer
                   if ( (LoopInd1 /= LoopInd2) .and. (MassWatIceTmp(LoopInd2) > 0.0) .and. &
                        (GlacierPhaseChg(LoopInd1) > 0.1) ) then
                      if ( MassWatIceTmp(LoopInd2) > GlacierPhaseChg(LoopInd1) ) then  ! LAYER ABSORBS ALL
                         MassWatIceTmp(LoopInd2)       = MassWatIceTmp(LoopInd2) - GlacierPhaseChg(LoopInd1)
                         HeatLhTotPhsChg               = HeatLhTotPhsChg + &
                                                         ConstLatHeatFusion * GlacierPhaseChg(LoopInd1)/MainTimeStep
                         TemperatureSoilSnow(soa_icol_, LoopInd2) = ConstFreezePoint
                         GlacierPhaseChg(LoopInd1)     = 0.0
                      else
                         GlacierPhaseChg(LoopInd1)     = GlacierPhaseChg(LoopInd1) - MassWatIceTmp(LoopInd2)
                         HeatLhTotPhsChg               = HeatLhTotPhsChg + &
                                                         ConstLatHeatFusion * MassWatIceTmp(LoopInd2) / MainTimeStep
                         MassWatIceTmp(LoopInd2)       = 0.0
                         TemperatureSoilSnow(soa_icol_, LoopInd2) = ConstFreezePoint
                      endif
                      MassWatLiqTmp(LoopInd2) = max(0.0, MassWatTotInit(LoopInd2)-MassWatIceTmp(LoopInd2))
                   endif
                enddo
                EnergyResLeft(LoopInd1)       = GlacierPhaseChg(LoopInd1) * ConstLatHeatFusion / MainTimeStep
                TemperatureSoilSnow(soa_icol_, LoopInd1) = ConstFreezePoint + EnergyResLeft(LoopInd1) * PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
             endif
          enddo
       endif

       ! snow remove excess cold by refreezing liquid (may not be necessary with above loop)
       if ( any(TemperatureSoilSnow(soa_icol_, 1:NumSoilLayer) < ConstFreezePoint) .and. &
            any(MassWatLiqTmp(1:NumSoilLayer) > 0.0) ) then
          do LoopInd1 = 1, NumSoilLayer
             if ( TemperatureSoilSnow(soa_icol_, LoopInd1) < ConstFreezePoint ) then
                EnergyResLeft(LoopInd1)   = (TemperatureSoilSnow(soa_icol_, LoopInd1) - ConstFreezePoint) / PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
                GlacierPhaseChg(LoopInd1) = EnergyResLeft(LoopInd1) * MainTimeStep / ConstLatHeatFusion
                do LoopInd2 = 1, NumSoilLayer
                   if ( (LoopInd1 /= LoopInd2) .and. (MassWatLiqTmp(LoopInd2) > 0.0) .and. &
                        (GlacierPhaseChg(LoopInd1) < -0.1) ) then
                      if ( MassWatLiqTmp(LoopInd2) > abs(GlacierPhaseChg(LoopInd1)) ) then  ! LAYER ABSORBS ALL
                         MassWatIceTmp(LoopInd2)       = MassWatIceTmp(LoopInd2) - GlacierPhaseChg(LoopInd1)
                         HeatLhTotPhsChg               = HeatLhTotPhsChg + &
                                                         ConstLatHeatFusion * GlacierPhaseChg(LoopInd1) / MainTimeStep
                         TemperatureSoilSnow(soa_icol_, LoopInd2) = ConstFreezePoint
                         GlacierPhaseChg(LoopInd1)     = 0.0
                      else
                         GlacierPhaseChg(LoopInd1)     = GlacierPhaseChg(LoopInd1) + MassWatLiqTmp(LoopInd2)
                         HeatLhTotPhsChg               = HeatLhTotPhsChg - &
                                                         ConstLatHeatFusion * MassWatLiqTmp(LoopInd2) / MainTimeStep
                         MassWatIceTmp(LoopInd2)       = MassWatTotInit(LoopInd2)
                         TemperatureSoilSnow(soa_icol_, LoopInd2) = ConstFreezePoint
                      endif
                      MassWatLiqTmp(LoopInd2) = max(0.0, MassWatTotInit(LoopInd2)-MassWatIceTmp(LoopInd2))
                   endif
                enddo
                EnergyResLeft(LoopInd1)       = GlacierPhaseChg(LoopInd1) * ConstLatHeatFusion / MainTimeStep
                TemperatureSoilSnow(soa_icol_, LoopInd1) = ConstFreezePoint + EnergyResLeft(LoopInd1) * PhaseChgFacSoilSnow(soa_icol_, LoopInd1)
             endif
          enddo
       endif

    endif ! OptGlacierTreatment==1

    !--- update snow and soil ice and liquid content
    do LoopInd1 = NumSnowLayerNeg+1, 0     ! snow
       SnowLiqWater(soa_icol_, LoopInd1) = MassWatLiqTmp(LoopInd1)
       SnowIce(soa_icol_, LoopInd1)      = MassWatIceTmp(LoopInd1)
    enddo
    do LoopInd1 = 1, NumSoilLayer       ! glacier ice
       if ( OptGlacierTreatment == 1 ) then
          SoilLiqWater(soa_icol_, LoopInd1) = MassWatLiqTmp(LoopInd1) / (1000.0 * ThicknessSnowSoilLayer(soa_icol_, LoopInd1))
          SoilLiqWater(soa_icol_, LoopInd1) = max(0.0, min(1.0,SoilLiqWater(soa_icol_, LoopInd1)))
       elseif ( OptGlacierTreatment == 2 ) then
          SoilLiqWater(soa_icol_, LoopInd1) = 0.0             ! ice, assume all frozen forever
       endif
       SoilMoisture(soa_icol_, LoopInd1)    = 1.0
    enddo


    end associate

  end subroutine GlacierPhaseChange

end module NoahmpGpuGlacierPhaseChangeMod
