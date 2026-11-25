module NoahmpGpuGroundThermalPropertyMod

!!! Compute snow and soil thermal conductivity and heat capacity

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowThermalPropertyMod, only : SnowThermalProperty
  use NoahmpGpuSoilThermalPropertyMod, only : SoilThermalProperty
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GroundThermalProperty(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: THERMOPROP
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd    ! loop index
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,  number of soil layers
              SurfaceType            => config_soa%domain%SurfaceType(soa_icol_)            ,& ! in,  surface type 1-soil; 2-lake
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,  main noahmp timestep [s]
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,  thickness of snow/soil layers [m]
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,  actual number of snow layers (negative)
              FlagUrban              => config_soa%domain%FlagUrban(soa_icol_)              ,& ! in,  logical flag for urban grid
              SnowDepth              => water_soa%state%SnowDepth(soa_icol_)                ,& ! in,  snow depth [m]
              TemperatureSoilSnow    => energy_soa%state%TemperatureSoilSnow     ,& ! in,  snow and soil layer temperature [K]
              ThermConductSoilSnow   => energy_soa%state%ThermConductSoilSnow    ,& ! out, thermal conductivity [W/m/K] for all soil & snow
              HeatCapacSoilSnow      => energy_soa%state%HeatCapacSoilSnow       ,& ! out, heat capacity [J/m3/K] for all soil & snow
              PhaseChgFacSoilSnow    => energy_soa%state%PhaseChgFacSoilSnow     ,& ! out, energy factor for soil & snow phase change
              HeatCapacVolSnow       => energy_soa%state%HeatCapacVolSnow        ,& ! out, snow layer volumetric specific heat [J/m3/K]
              ThermConductSnow       => energy_soa%state%ThermConductSnow        ,& ! out, snow layer thermal conductivity [W/m/K]
              HeatCapacVolSoil       => energy_soa%state%HeatCapacVolSoil        ,& ! out, soil layer volumetric specific heat [J/m3/K] 
              ThermConductSoil       => energy_soa%state%ThermConductSoil         & ! out, soil layer thermal conductivity [W/m/K]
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

    ! compute soil thermal properties
    call SoilThermalProperty(noahmp)
    do LoopInd = 1, NumSoilLayer
       ThermConductSoilSnow(soa_icol_, LoopInd) = ThermConductSoil(soa_icol_, LoopInd)
       HeatCapacSoilSnow(soa_icol_, LoopInd)    = HeatCapacVolSoil(soa_icol_, LoopInd)
    enddo
    if ( FlagUrban .eqv. .true. ) then
       do LoopInd = 1, NumSoilLayer
          ThermConductSoilSnow(soa_icol_, LoopInd) = 3.24
       enddo
    endif

    ! heat flux reduction effect from the overlying green canopy, adapted from 
    ! section 2.1.2 of Peters-Lidard et al. (1997, JGR, VOL 102(D4)).
    ! not in use because of the separation of the canopy layer from the ground.
    ! but this may represent the effects of leaf litter (Niu comments)
    ! ThermConductSoilSnow(soa_icol_, 1) = ThermConductSoilSnow(soa_icol_, 1) * EXP (SBETA * VegFracGreen)

    ! compute lake thermal properties (no consideration of turbulent mixing for this version)
    if ( SurfaceType == 2 ) then
       do LoopInd = 1, NumSoilLayer
          if ( TemperatureSoilSnow(soa_icol_, LoopInd) > ConstFreezePoint) then
             HeatCapacSoilSnow(soa_icol_, LoopInd)    = ConstHeatCapacWater
             ThermConductSoilSnow(soa_icol_, LoopInd) = ConstThermConductWater  !+ KEDDY * ConstHeatCapacWater 
          else
             HeatCapacSoilSnow(soa_icol_, LoopInd)    = ConstHeatCapacIce
             ThermConductSoilSnow(soa_icol_, LoopInd) = ConstThermConductIce
          endif
       enddo
    endif

    ! combine a temporary variable used for melting/freezing of snow and frozen soil
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       PhaseChgFacSoilSnow(soa_icol_, LoopInd) = MainTimeStep / (HeatCapacSoilSnow(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd))
    enddo

    ! snow/soil interface
    if ( NumSnowLayerNeg == 0 ) then
       ThermConductSoilSnow(soa_icol_, 1) = (ThermConductSoilSnow(soa_icol_, 1)*ThicknessSnowSoilLayer(soa_icol_, 1) + 0.35*SnowDepth) / &
                                 (SnowDepth + ThicknessSnowSoilLayer(soa_icol_, 1))
    else
       ThermConductSoilSnow(soa_icol_, 1) = (ThermConductSoilSnow(soa_icol_, 1)*ThicknessSnowSoilLayer(soa_icol_, 1) + &
                                  ThermConductSoilSnow(soa_icol_, 0)*ThicknessSnowSoilLayer(soa_icol_, 0)) / &
                                 (ThicknessSnowSoilLayer(soa_icol_, 0) + ThicknessSnowSoilLayer(soa_icol_, 1))
    endif

    end associate

  end subroutine GroundThermalProperty

end module NoahmpGpuGroundThermalPropertyMod
