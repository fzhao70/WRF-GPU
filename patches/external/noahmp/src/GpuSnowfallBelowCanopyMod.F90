module NoahmpGpuSnowfallBelowCanopyMod

!!! Snowfall process after canopy interception
!!! Update snow water equivalent and snow depth

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowfallAfterCanopyIntercept(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SNOWFALL
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndNewSnowLayer  ! 0-no new layers, 1-creating new layers
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                        &
              MainTimeStep            => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    noahmp main time step [s]
              SnowfallGround          => water_soa%flux%SnowfallGround(soa_icol_)            ,& ! in,    snowfall rate at ground [mm/s]
              SnowDepthIncr           => water_soa%flux%SnowDepthIncr(soa_icol_)             ,& ! in,    snow depth increasing rate [m/s] due to snowfall
              TemperatureAirRefHeight => forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex)      ,& ! in,    air temperature [K] at reference height
              NumSnowLayerNeg         => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! inout, actual number of snow layers (negative)
              ThicknessSnowSoilLayer  => config_soa%domain%ThicknessSnowSoilLayer ,& ! inout, thickness of snow/soil layers [m]
              SnowDepth               => water_soa%state%SnowDepth(soa_icol_)                ,& ! inout, snow depth [m]
              SnowWaterEquiv          => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! inout, snow water equivalent [mm]
              SnowIce                 => water_soa%state%SnowIce                  ,& ! inout, snow layer ice [mm]
              SnowLiqWater            => water_soa%state%SnowLiqWater             ,& ! inout, snow layer liquid water [mm]
              TemperatureSoilSnow     => energy_soa%state%TemperatureSoilSnow      & ! inout, snow and soil layer temperature [K]
             ) 
! ----------------------------------------------------------------------

    IndNewSnowLayer = 0

    ! shallow snow / no layer
    if ( (NumSnowLayerNeg == 0) .and. (SnowfallGround > 0.0) ) then
       SnowDepth      = SnowDepth + SnowDepthIncr * MainTimeStep
       SnowWaterEquiv = SnowWaterEquiv + SnowfallGround * MainTimeStep
    endif

    ! creating a new layer
    !if ( (NumSnowLayerNeg == 0)  .and. (SnowfallGround > 0.0) .and. (SnowDepth >= 0.05) ) then
    !if ( (NumSnowLayerNeg == 0)  .and. (SnowfallGround > 0.0) .and. (SnowDepth >= 0.025) ) then !MB: change limit
    ! C.He: remove SnowfallGround > 0.0 to allow adjusting snow layer number based on SnowDepth when no snowfall
    if ( (NumSnowLayerNeg == 0) .and. (SnowDepth >= 0.025) ) then
       NumSnowLayerNeg           = -1
       IndNewSnowLayer           =  1
       ThicknessSnowSoilLayer(soa_icol_, 0) = SnowDepth
       SnowDepth                 = 0.0
       TemperatureSoilSnow(soa_icol_, 0)    = min(273.16, TemperatureAirRefHeight)   ! temporary setup
       SnowIce(soa_icol_, 0)                = SnowWaterEquiv
       SnowLiqWater(soa_icol_, 0)           = 0.0
    endif

    ! snow with layers
    if ( (NumSnowLayerNeg < 0) .and. (IndNewSnowLayer == 0) .and. (SnowfallGround > 0.0) ) then
       SnowIce(soa_icol_, NumSnowLayerNeg+1) = SnowIce(soa_icol_, NumSnowLayerNeg+1) + SnowfallGround * MainTimeStep
       ThicknessSnowSoilLayer(soa_icol_, NumSnowLayerNeg+1) = ThicknessSnowSoilLayer(soa_icol_, NumSnowLayerNeg+1) + &
                                                   SnowDepthIncr * MainTimeStep
    endif

    end associate

  end subroutine SnowfallAfterCanopyIntercept

end module NoahmpGpuSnowfallBelowCanopyMod
