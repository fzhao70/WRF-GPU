module NoahmpGpuSnowpackHydrologyGlacierMod

!!! Snowpack hydrology processes (sublimation/frost, evaporation/dew, meltwater)
!!! Update snowpack ice and liquid water content

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowLayerCombineMod, only : SnowLayerCombine
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowpackHydrologyGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SNOWH2O_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variables
    integer                          :: LoopInd                       ! do loop/array indices
    real(kind=kind_noahmp)           :: InflowSnowLayer               ! water flow into each snow layer (mm)
    real(kind=kind_noahmp)           :: SnowIceTmp                    ! ice mass after minus sublimation
    real(kind=kind_noahmp)           :: SnowWaterRatio                ! ratio of SWE after frost & sublimation to original SWE
    real(kind=kind_noahmp)           :: SnowWaterTmp                  ! temporary SWE
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              OptGlacierTreatment    => config_soa%nmlist%OptGlacierTreatment(soa_icol_)    ,& ! in,    option for glacier treatment
              NumSnowLayerMax        => config_soa%domain%NumSnowLayerMax(soa_icol_)        ,& ! in,    maximum number of snow layers
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    noahmp main time step [s]
              HeatSensibleSfc        => energy_soa%flux%HeatSensibleSfc(soa_icol_)          ,& ! in,    total sensible heat [W/m2] (+ to atm)
              FrostSnowSfcIce        => water_soa%flux%FrostSnowSfcIce(soa_icol_)           ,& ! in,    snow surface frost rate [mm/s]
              SublimSnowSfcIce       => water_soa%flux%SublimSnowSfcIce(soa_icol_)          ,& ! in,    snow surface sublimation rate [mm/s]
              RainfallGround         => water_soa%flux%RainfallGround(soa_icol_)            ,& ! in,    ground surface rain rate [mm/s]
              SnowLiqFracMax         => water_soa%param%SnowLiqFracMax(soa_icol_)           ,& ! in,    maximum liquid water fraction in snow
              SnowLiqHoldCap         => water_soa%param%SnowLiqHoldCap(soa_icol_)           ,& ! in,    liquid water holding capacity for snowpack [m3/m3]
              SnowLiqReleaseFac      => water_soa%param%SnowLiqReleaseFac(soa_icol_)        ,& ! in,    snowpack water release timescale factor [1/s]
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! inout, actual number of snow layers (negative)
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! inout, thickness of snow/soil layers [m]
              SnowDepth              => water_soa%state%SnowDepth(soa_icol_)                ,& ! inout, snow depth [m]
              SnowWaterEquiv         => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! inout, snow water equivalent [mm]
              SnowIce                => water_soa%state%SnowIce                  ,& ! inout, snow layer ice [mm]
              SnowLiqWater           => water_soa%state%SnowLiqWater             ,& ! inout, snow layer liquid water [mm]
              SoilLiqWater           => water_soa%state%SoilLiqWater             ,& ! inout, soil liquid moisture [m3/m3]
              SoilIce                => water_soa%state%SoilIce                  ,& ! inout, soil ice moisture [m3/m3]
              SnowIceVol             => water_soa%state%SnowIceVol               ,& ! inout, partial volume of snow ice [m3/m3]
              SnowLiqWaterVol        => water_soa%state%SnowLiqWaterVol          ,& ! inout, partial volume of snow liquid water [m3/m3]
              SnowEffPorosity        => water_soa%state%SnowEffPorosity          ,& ! out,   snow effective porosity [m3/m3]
              SnowBotOutflow         => water_soa%flux%SnowBotOutflow(soa_icol_)            ,& ! out,   total water (snowmelt + rain through pack) out of snowpack bottom [mm/s]
              OutflowSnowLayer       => water_soa%flux%OutflowSnowLayer           & ! out,   water flow out of each snow layer [mm/s]
             )
! ----------------------------------------------------------------------

    ! initialization
    SnowEffPorosity(soa_icol_, :) = 0.0
    SnowBotOutflow     = 0.0
    InflowSnowLayer    = 0.0
    OutflowSnowLayer(soa_icol_, :)= 0.0

    ! for the case when SnowWaterEquiv becomes '0' after 'COMBINE'
    if ( SnowWaterEquiv == 0.0 ) then
       if ( OptGlacierTreatment == 1 ) then
          SoilIce(soa_icol_, 1) = SoilIce(soa_icol_, 1) + (FrostSnowSfcIce-SublimSnowSfcIce) * MainTimeStep / &
                                    (ThicknessSnowSoilLayer(soa_icol_, 1)*1000.0)  ! Barlage: SoilLiqWater(soa_icol_, :)->SoilIce(soa_icol_, :) v3.6
       elseif ( OptGlacierTreatment == 2 ) then
          HeatSensibleSfc  = HeatSensibleSfc - (FrostSnowSfcIce - SublimSnowSfcIce) * ConstLatHeatSublim
          FrostSnowSfcIce  = 0.0
          SublimSnowSfcIce = 0.0
       endif
    endif

    ! for shallow snow without a layer
    ! snow surface sublimation may be larger than existing snow mass. To conserve water,
    ! excessive sublimation is used to reduce soil water. Smaller time steps would tend to aviod this problem.
    if ( (NumSnowLayerNeg == 0) .and. (SnowWaterEquiv > 0.0) ) then
       if ( OptGlacierTreatment == 1 ) then
          SnowWaterTmp   = SnowWaterEquiv
          SnowWaterEquiv = SnowWaterEquiv - SublimSnowSfcIce*MainTimeStep + FrostSnowSfcIce*MainTimeStep
          SnowWaterRatio = SnowWaterEquiv / SnowWaterTmp
          SnowDepth      = max(0.0, SnowWaterRatio*SnowDepth)
          SnowDepth      = min(max(SnowDepth, SnowWaterEquiv/500.0), SnowWaterEquiv/50.0)  ! limit adjustment to a reasonable density
       elseif ( OptGlacierTreatment == 2 ) then
          HeatSensibleSfc  = HeatSensibleSfc - (FrostSnowSfcIce - SublimSnowSfcIce) * ConstLatHeatSublim
          FrostSnowSfcIce  = 0.0
          SublimSnowSfcIce = 0.0
       endif
       if ( SnowWaterEquiv < 0.0 ) then
          SoilIce(soa_icol_, 1)     = SoilIce(soa_icol_, 1) + SnowWaterEquiv / (ThicknessSnowSoilLayer(soa_icol_, 1)*1000.0)
          SnowWaterEquiv = 0.0
          SnowDepth      = 0.0
       endif
       if ( SoilIce(soa_icol_, 1) < 0.0 ) then
          SoilLiqWater(soa_icol_, 1) = SoilLiqWater(soa_icol_, 1) + SoilIce(soa_icol_, 1)
          SoilIce(soa_icol_, 1)      = 0.0
       endif
    endif

    if ( (SnowDepth <= 1.0e-8) .or. (SnowWaterEquiv <= 1.0e-6) ) then
       SnowDepth      = 0.0
       SnowWaterEquiv = 0.0
    endif

    ! for multi-layer (>=1) snow
    if ( NumSnowLayerNeg < 0 ) then
      SnowWaterTmp = SnowIce(soa_icol_, NumSnowLayerNeg+1) + SnowLiqWater(soa_icol_, NumSnowLayerNeg+1) ! top layer total snow water before sublimation
      SnowIceTmp = SnowIce(soa_icol_, NumSnowLayerNeg+1) - SublimSnowSfcIce*MainTimeStep + FrostSnowSfcIce*MainTimeStep
      SnowIce(soa_icol_, NumSnowLayerNeg+1) = SnowIceTmp
      if ( (SnowIceTmp < 1.0e-6) .and. (NumSnowLayerNeg < 0) ) call SnowLayerCombine(noahmp)
      if ( (SnowIceTmp >= 1.0e-6) .and. (NumSnowLayerNeg < 0) ) then ! re-adjust snow layer thickness
         ThicknessSnowSoilLayer(soa_icol_, NumSnowLayerNeg+1) = ThicknessSnowSoilLayer(soa_icol_, NumSnowLayerNeg+1) * &
                       (SnowIce(soa_icol_, NumSnowLayerNeg+1) + SnowLiqWater(soa_icol_, NumSnowLayerNeg+1)) / SnowWaterTmp ! assuming same snow density
      endif
      if ( NumSnowLayerNeg < 0 ) then
         SnowLiqWater(soa_icol_, NumSnowLayerNeg+1) = SnowLiqWater(soa_icol_, NumSnowLayerNeg+1) + RainfallGround * MainTimeStep
         SnowLiqWater(soa_icol_, NumSnowLayerNeg+1) = max(0.0, SnowLiqWater(soa_icol_, NumSnowLayerNeg+1))
      endif
    endif

    ! Porosity and partial volume
    do LoopInd = NumSnowLayerNeg+1, 0
       SnowIceVol(soa_icol_, LoopInd)      = min(1.0, SnowIce(soa_icol_, LoopInd)/(ThicknessSnowSoilLayer(soa_icol_, LoopInd)*ConstDensityIce))
       SnowEffPorosity(soa_icol_, LoopInd) = 1.0 - SnowIceVol(soa_icol_, LoopInd)
    enddo

    ! compute inter-layer snow water flow
    do LoopInd = NumSnowLayerNeg+1, 0
       SnowLiqWater(soa_icol_, LoopInd)     = SnowLiqWater(soa_icol_, LoopInd) + InflowSnowLayer
       SnowLiqWaterVol(soa_icol_, LoopInd)  = SnowLiqWater(soa_icol_, LoopInd) / (ThicknessSnowSoilLayer(soa_icol_, LoopInd)*ConstDensityWater)
       OutflowSnowLayer(soa_icol_, LoopInd) = max(0.0, (SnowLiqWaterVol(soa_icol_, LoopInd) - SnowLiqHoldCap*SnowEffPorosity(soa_icol_, LoopInd)) * &
                                       ThicknessSnowSoilLayer(soa_icol_, LoopInd))
       if ( LoopInd == 0 ) then
          OutflowSnowLayer(soa_icol_, LoopInd) = max((SnowLiqWaterVol(soa_icol_, LoopInd)-SnowEffPorosity(soa_icol_, LoopInd)) * ThicknessSnowSoilLayer(soa_icol_, LoopInd), &
                                          SnowLiqReleaseFac * MainTimeStep * OutflowSnowLayer(soa_icol_, LoopInd))
       endif
       OutflowSnowLayer(soa_icol_, LoopInd) = OutflowSnowLayer(soa_icol_, LoopInd) * ConstDensityWater
       SnowLiqWater(soa_icol_, LoopInd)     = SnowLiqWater(soa_icol_, LoopInd) - OutflowSnowLayer(soa_icol_, LoopInd)
       if ( ( SnowLiqWater(soa_icol_, LoopInd) / (SnowIce(soa_icol_, LoopInd)+SnowLiqWater(soa_icol_, LoopInd)) ) > SnowLiqFracMax ) then
          OutflowSnowLayer(soa_icol_, LoopInd) = OutflowSnowLayer(soa_icol_, LoopInd) + &
                                      (SnowLiqWater(soa_icol_, LoopInd) - SnowLiqFracMax/(1.0-SnowLiqFracMax) * SnowIce(soa_icol_, LoopInd))
          SnowLiqWater(soa_icol_, LoopInd) = SnowLiqFracMax / (1.0 - SnowLiqFracMax) * SnowIce(soa_icol_, LoopInd)
       endif
       InflowSnowLayer = OutflowSnowLayer(soa_icol_, LoopInd)
       SnowLiqWaterVol(soa_icol_, LoopInd)  = SnowLiqWater(soa_icol_, LoopInd) / (ThicknessSnowSoilLayer(soa_icol_, LoopInd)*ConstDensityWater) ! update SnowLiqWaterVol(soa_icol_, :)
    enddo

    ! update snow depth
    do LoopInd = NumSnowLayerNeg+1, 0
       ThicknessSnowSoilLayer(soa_icol_, LoopInd) = max(ThicknessSnowSoilLayer(soa_icol_, LoopInd), &
                                             SnowLiqWater(soa_icol_, LoopInd)/ConstDensityWater + SnowIce(soa_icol_, LoopInd)/ConstDensityIce)
    enddo

    ! Liquid water from snow bottom to soil (mm/s)
    SnowBotOutflow      = OutflowSnowLayer(soa_icol_, 0) / MainTimeStep
    OutflowSnowLayer(soa_icol_, :) = OutflowSnowLayer(soa_icol_, :) / MainTimeStep

    end associate

  end subroutine SnowpackHydrologyGlacier

end module NoahmpGpuSnowpackHydrologyGlacierMod
