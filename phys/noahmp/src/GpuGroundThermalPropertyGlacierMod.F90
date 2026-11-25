module NoahmpGpuGroundThermalPropertyGlacierMod

!!! Compute snow and glacier ice thermal conductivity and heat capacity

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowThermalPropertyMod,       only : SnowThermalProperty
  use NoahmpGpuGlacierIceThermalPropertyMod, only : GlacierIceThermalProperty
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GroundThermalPropertyGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: THERMOPROP_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                :: LoopInd         ! loop index
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,  number of soil layers
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,  main noahmp timestep [s]
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,  thickness of snow/soil layers [m]
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,  actual number of snow layers (negative)
              SnowDepth              => water_soa%state%SnowDepth(soa_icol_)                ,& ! in,  snow depth [m]
              ThermConductSoilSnow   => energy_soa%state%ThermConductSoilSnow    ,& ! out, thermal conductivity [W/m/K] for all soil & snow
              HeatCapacSoilSnow      => energy_soa%state%HeatCapacSoilSnow       ,& ! out, heat capacity [J/m3/K] for all soil & snow
              PhaseChgFacSoilSnow    => energy_soa%state%PhaseChgFacSoilSnow     ,& ! out, energy factor for soil & snow phase change
              HeatCapacVolSnow       => energy_soa%state%HeatCapacVolSnow        ,& ! out, snow layer volumetric specific heat [J/m3/K]
              ThermConductSnow       => energy_soa%state%ThermConductSnow        ,& ! out, snow layer thermal conductivity [W/m/K]
              HeatCapacGlaIce        => energy_soa%state%HeatCapacGlaIce         ,& ! out, glacier ice layer volumetric specific heat [J/m3/K]
              ThermConductGlaIce     => energy_soa%state%ThermConductGlaIce       & ! out, glacier ice layer thermal conductivity [W/m/K]
             )
! ----------------------------------------------------------------------

    ! initialize
    HeatCapacSoilSnow(soa_icol_, :)    = 0.0
    ThermConductSoilSnow(soa_icol_, :) = 0.0

    ! compute snow thermal conductivity and heat capacity
    call SnowThermalProperty(noahmp)
    do LoopInd = NumSnowLayerNeg+1, 0
       ThermConductSoilSnow(soa_icol_, LoopInd) = ThermConductSnow(soa_icol_, LoopInd)
       HeatCapacSoilSnow(soa_icol_, LoopInd)    = HeatCapacVolSnow(soa_icol_, LoopInd)
    enddo

    ! compute glacier ice thermal properties (using Noah glacial ice approximations)
    call GlacierIceThermalProperty(noahmp)
    do LoopInd = 1, NumSoilLayer
       ThermConductSoilSnow(soa_icol_, LoopInd) = ThermConductGlaIce(soa_icol_, LoopInd)
       HeatCapacSoilSnow(soa_icol_, LoopInd)    = HeatCapacGlaIce(soa_icol_, LoopInd)
    enddo

    ! combine a temporary variable used for melting/freezing of snow and glacier ice
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       PhaseChgFacSoilSnow(soa_icol_, LoopInd) = MainTimeStep / (HeatCapacSoilSnow(soa_icol_, LoopInd)*ThicknessSnowSoilLayer(soa_icol_, LoopInd))
    enddo

    ! snow/glacier ice interface
    if ( NumSnowLayerNeg == 0 ) then
       ThermConductSoilSnow(soa_icol_, 1) = (ThermConductSoilSnow(soa_icol_, 1)*ThicknessSnowSoilLayer(soa_icol_, 1) + 0.35*SnowDepth) / &
                                 (SnowDepth + ThicknessSnowSoilLayer(soa_icol_, 1))
    else
       ThermConductSoilSnow(soa_icol_, 1) = (ThermConductSoilSnow(soa_icol_, 1)*ThicknessSnowSoilLayer(soa_icol_, 1) + &
                                  ThermConductSoilSnow(soa_icol_, 0)*ThicknessSnowSoilLayer(soa_icol_, 0)) / &
                                 (ThicknessSnowSoilLayer(soa_icol_, 0) + ThicknessSnowSoilLayer(soa_icol_, 1))
    endif

    end associate

  end subroutine GroundThermalPropertyGlacier

end module NoahmpGpuGroundThermalPropertyGlacierMod
