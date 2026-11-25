module NoahmpGpuSnowThermalPropertyMod

!!! Compute snowpack thermal conductivity and volumetric specific heat

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SnowThermalProperty(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: CSNOW
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd                        ! loop index
    real(kind=kind_noahmp), dimension(-2:0) :: SnowDensBulk ! bulk density of snow [kg/m3]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,  actual number of snow layers (negative)
              NumSnowLayerMax        => config_soa%domain%NumSnowLayerMax(soa_icol_)        ,& ! in,  maximum number of snow layers
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,  thickness of snow/soil layers [m]
              OptSnowThermConduct    => config_soa%nmlist%OptSnowThermConduct(soa_icol_)    ,& ! in,  options for snow thermal conductivity schemes
              SnowIce                => water_soa%state%SnowIce                  ,& ! in,  snow layer ice [mm]
              SnowLiqWater           => water_soa%state%SnowLiqWater             ,& ! in,  snow layer liquid water [mm]
              SnowIceVol             => water_soa%state%SnowIceVol               ,& ! out, partial volume of snow ice [m3/m3]
              SnowLiqWaterVol        => water_soa%state%SnowLiqWaterVol          ,& ! out, partial volume of snow liquid water [m3/m3]
              SnowEffPorosity        => water_soa%state%SnowEffPorosity          ,& ! out, snow effective porosity [m3/m3]
              HeatCapacVolSnow       => energy_soa%state%HeatCapacVolSnow        ,& ! out, snow layer volumetric specific heat [J/m3/K]
              ThermConductSnow       => energy_soa%state%ThermConductSnow         & ! out, snow layer thermal conductivity [W/m/K]
             )
! ----------------------------------------------------------------------

    ! initialization
    SnowDensBulk = 0.0

    !  effective porosity of snow
    do LoopInd = NumSnowLayerNeg+1, 0
       SnowIceVol(soa_icol_, LoopInd)      = min(1.0, SnowIce(soa_icol_, LoopInd)/(ThicknessSnowSoilLayer(soa_icol_, LoopInd)*ConstDensityIce))
       SnowEffPorosity(soa_icol_, LoopInd) = 1.0 - SnowIceVol(soa_icol_, LoopInd)
       SnowLiqWaterVol(soa_icol_, LoopInd) = min(SnowEffPorosity(soa_icol_, LoopInd), &
                                      SnowLiqWater(soa_icol_, LoopInd)/(ThicknessSnowSoilLayer(soa_icol_, LoopInd)*ConstDensityWater))
    enddo

    ! thermal capacity of snow
    do LoopInd = NumSnowLayerNeg+1, 0
       SnowDensBulk(LoopInd)     = (SnowIce(soa_icol_, LoopInd) + SnowLiqWater(soa_icol_, LoopInd)) / ThicknessSnowSoilLayer(soa_icol_, LoopInd)
       HeatCapacVolSnow(soa_icol_, LoopInd) = ConstHeatCapacIce*SnowIceVol(soa_icol_, LoopInd) + ConstHeatCapacWater*SnowLiqWaterVol(soa_icol_, LoopInd)
      !HeatCapacVolSnow(soa_icol_, LoopInd) = 0.525e06  ! constant
    enddo

    ! thermal conductivity of snow
    do LoopInd = NumSnowLayerNeg+1, 0
       if (OptSnowThermConduct == 1) &
          ThermConductSnow(soa_icol_, LoopInd) = 3.2217e-6 * SnowDensBulk(LoopInd)**2.0                      ! Stieglitz(yen,1965)
       if (OptSnowThermConduct == 2) &
          ThermConductSnow(soa_icol_, LoopInd) = 2e-2 + 2.5e-6*SnowDensBulk(LoopInd)*SnowDensBulk(LoopInd)   ! Anderson, 1976
       if (OptSnowThermConduct == 3) &
          ThermConductSnow(soa_icol_, LoopInd) = 0.35                                                        ! constant
       if (OptSnowThermConduct == 4) &
          ThermConductSnow(soa_icol_, LoopInd) = 2.576e-6 * SnowDensBulk(LoopInd)**2.0 + 0.074               ! Verseghy (1991)
       if (OptSnowThermConduct == 5) &
          ThermConductSnow(soa_icol_, LoopInd) = 2.22 * (SnowDensBulk(LoopInd)/1000.0)**1.88                 ! Douvill(Yen, 1981)
    enddo

    ! deallocate local arrays to avoid memory leaks

    end associate

  end subroutine SnowThermalProperty

end module NoahmpGpuSnowThermalPropertyMod
