module NoahmpGpuSoilThermalPropertyMod

!!! Compute soil thermal conductivity based on Peters-Lidard et al. (1998)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SoilThermalProperty(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: TDFCND
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! If the soil has any moisture content compute a partial sum/product
! otherwise use a constant value which works well with most soils
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd                       ! loop index
    real(kind=kind_noahmp)           :: KerstenFac                    ! Kersten number
    real(kind=kind_noahmp)           :: SoilGamFac                    ! temporary soil GAMMD factor
    real(kind=kind_noahmp)           :: ThermConductSoilDry           ! thermal conductivity for dry soil
    real(kind=kind_noahmp)           :: ThermConductSoilSat           ! thermal conductivity for saturated soil
    real(kind=kind_noahmp)           :: ThermConductSolid             ! thermal conductivity for the solids
    real(kind=kind_noahmp)           :: SoilSatRatio                  ! saturation ratio
    real(kind=kind_noahmp)           :: SoilWatFracSat                ! saturated soil water fraction
    real(kind=kind_noahmp)           :: SoilWatFrac                   ! soil water fraction
    real(kind=kind_noahmp), dimension(1:4) :: SoilIceTmp ! temporal soil ice
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                          &
              NumSoilLayer     => config_soa%domain%NumSoilLayer(soa_icol_)    ,& ! in,  number of soil layers
              SoilMoistureSat  => water_soa%param%SoilMoistureSat   ,& ! in,  saturated value of soil moisture [m3/m3]
              SoilHeatCapacity => energy_soa%param%SoilHeatCapacity(soa_icol_) ,& ! in,  soil volumetric specific heat [J/m3/K]
              SoilQuartzFrac   => energy_soa%param%SoilQuartzFrac   ,& ! in,  soil quartz content
              SoilMoisture     => water_soa%state%SoilMoisture      ,& ! in,  total soil moisture [m3/m3]
              SoilLiqWater     => water_soa%state%SoilLiqWater      ,& ! in,  soil water content [m3/m3] 
              HeatCapacVolSoil => energy_soa%state%HeatCapacVolSoil ,& ! out, soil layer volumetric specific heat [J/m3/K]
              ThermConductSoil => energy_soa%state%ThermConductSoil  & ! out, soil layer thermal conductivity [W/m/K]
             )
! ----------------------------------------------------------------------

    ! initiazliation
    SoilIceTmp(:)       = 0.0

    do LoopInd = 1, NumSoilLayer

       ! ==== soil heat capacity
       SoilIceTmp(LoopInd)       = SoilMoisture(soa_icol_, LoopInd) - SoilLiqWater(soa_icol_, LoopInd)
       HeatCapacVolSoil(soa_icol_, LoopInd) = SoilLiqWater(soa_icol_, LoopInd) * ConstHeatCapacWater +                            &
                                   (1.0 - SoilMoistureSat(soa_icol_, LoopInd)) * SoilHeatCapacity +                    &
                                   (SoilMoistureSat(soa_icol_, LoopInd) - SoilMoisture(soa_icol_, LoopInd)) * ConstHeatCapacAir + &
                                   SoilIceTmp(LoopInd) * ConstHeatCapacIce

       ! ==== soil thermal conductivity
       SoilSatRatio = SoilMoisture(soa_icol_, LoopInd) / SoilMoistureSat(soa_icol_, LoopInd) ! SATURATION RATIO

       ! UNFROZEN FRACTION (FROM 1., i.e., 100%LIQUID, TO 0. (100% FROZEN))
       ThermConductSolid = (ConstThermConductQuartz ** SoilQuartzFrac(soa_icol_, LoopInd)) * &
                           (ConstThermConductSoilOth ** (1.0 - SoilQuartzFrac(soa_icol_, LoopInd)))

       ! UNFROZEN VOLUME FOR SATURATION (POROSITY*SoilWatFrac)
       SoilWatFrac = 1.0    ! Prevent divide by zero (suggested by D. Mocko)
       if ( SoilMoisture(soa_icol_, LoopInd) > 0.0 ) SoilWatFrac = SoilLiqWater(soa_icol_, LoopInd) / SoilMoisture(soa_icol_, LoopInd)
       SoilWatFracSat = SoilWatFrac * SoilMoistureSat(soa_icol_, LoopInd)

       ! SATURATED THERMAL CONDUCTIVITY
       ThermConductSoilSat = ThermConductSolid ** (1.0-SoilMoistureSat(soa_icol_, LoopInd)) * &
                             ConstThermConductIce ** (SoilMoistureSat(soa_icol_, LoopInd)-SoilWatFracSat) * &
                             ConstThermConductWater ** (SoilWatFracSat)

       ! DRY THERMAL CONDUCTIVITY IN W.M-1.K-1
       SoilGamFac          = (1.0 - SoilMoistureSat(soa_icol_, LoopInd)) * 2700.0
       ThermConductSoilDry = (0.135 * SoilGamFac + 64.7) / (2700.0 - 0.947 * SoilGamFac)

       ! THE KERSTEN NUMBER KerstenFac
       if ( (SoilLiqWater(soa_icol_, LoopInd)+0.0005) < SoilMoisture(soa_icol_, LoopInd) ) then ! FROZEN 
          KerstenFac = SoilSatRatio
       else  ! UNFROZEN
          ! KERSTEN NUMBER (USING "FINE" FORMULA, VALID FOR SOILS CONTAINING AT
          ! LEAST 5% OF PARTICLES WITH DIAMETER LESS THAN 2.E-6 METERS.)
          ! (FOR "COARSE" FORMULA, SEE PETERS-LIDARD ET AL., 1998).
          if ( SoilSatRatio > 0.1 ) then
             KerstenFac = log10(SoilSatRatio) + 1.0
          else
             KerstenFac = 0.0
          endif
       endif

       !  THERMAL CONDUCTIVITY
       ThermConductSoil(soa_icol_, LoopInd) = KerstenFac*(ThermConductSoilSat-ThermConductSoilDry) + ThermConductSoilDry

    enddo ! LoopInd

    ! deallocate local arrays to avoid memory leaks

    end associate

  end subroutine SoilThermalProperty

end module NoahmpGpuSoilThermalPropertyMod
