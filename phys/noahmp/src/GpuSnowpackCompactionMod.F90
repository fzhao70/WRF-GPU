module NoahmpGpuSnowpackCompactionMod

!!! Snowpack compaction process
!!! Update snow depth via compaction due to destructive metamorphism, overburden, & melt

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowpackCompaction(noahmp)

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: COMPACT
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd                ! snow layer loop index
    real(kind=kind_noahmp)           :: SnowBurden             ! pressure of overlying snow [kg/m2]
    real(kind=kind_noahmp)           :: SnowCompactAgeExpFac   ! EXPF=exp(-c4*(273.15-TemperatureSoilSnow))
    real(kind=kind_noahmp)           :: TempDiff               ! ConstFreezePoint - TemperatureSoilSnow[K]
    real(kind=kind_noahmp)           :: SnowVoid               ! void (1 - SnowIce - SnowLiqWater)
    real(kind=kind_noahmp)           :: SnowWatTotTmp          ! water mass (ice + liquid) [kg/m2]
    real(kind=kind_noahmp)           :: SnowIceDens            ! partial density of ice [kg/m3]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    noahmp main time step [s]
              TemperatureSoilSnow    => energy_soa%state%TemperatureSoilSnow     ,& ! in,    snow and soil layer temperature [K]
              SnowIce                => water_soa%state%SnowIce                  ,& ! in,    snow layer ice [mm]
              SnowLiqWater           => water_soa%state%SnowLiqWater             ,& ! in,    snow layer liquid water [mm]
              IndexPhaseChange       => water_soa%state%IndexPhaseChange         ,& ! in,    phase change index [0-none;1-melt;2-refreeze]
              SnowIceFracPrev        => water_soa%state%SnowIceFracPrev          ,& ! in,    ice fraction in snow layers at previous timestep
              SnowCompactBurdenFac   => water_soa%param%SnowCompactBurdenFac(soa_icol_)     ,& ! in,    snow overburden compaction parameter [m3/kg]
              SnowCompactAgingFac1   => water_soa%param%SnowCompactAgingFac1(soa_icol_)     ,& ! in,    snow desctructive metamorphism compaction factor1 [1/s]
              SnowCompactAgingFac2   => water_soa%param%SnowCompactAgingFac2(soa_icol_)     ,& ! in,    snow desctructive metamorphism compaction factor2 [1/k]
              SnowCompactAgingFac3   => water_soa%param%SnowCompactAgingFac3(soa_icol_)     ,& ! in,    snow desctructive metamorphism compaction factor3 
              SnowCompactAgingMax    => water_soa%param%SnowCompactAgingMax(soa_icol_)      ,& ! in,    maximum destructive metamorphism compaction [kg/m3]
              SnowViscosityCoeff     => water_soa%param%SnowViscosityCoeff(soa_icol_)       ,& ! in,    snow viscosity coeff [kg s/m2],Anderson1979:0.52e6~1.38e6
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! inout, actual number of snow layers (negative)
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! inout, thickness of snow/soil layers [m]
              CompactionSnowAging    => water_soa%flux%CompactionSnowAging       ,& ! out,   rate of compaction due to destructive metamorphism [1/s]
              CompactionSnowBurden   => water_soa%flux%CompactionSnowBurden      ,& ! out,   rate of compaction of snowpack due to overburden [1/s]
              CompactionSnowMelt     => water_soa%flux%CompactionSnowMelt        ,& ! out,   rate of compaction of snowpack due to melt [1/s]
              CompactionSnowTot      => water_soa%flux%CompactionSnowTot         ,& ! out,   change in fractional-thickness due to compaction [1/s]
              SnowIceFrac            => water_soa%state%SnowIceFrac               & ! out,   fraction of ice in snow layers at current time step 
             )
! ----------------------------------------------------------------------

! initialization for out-only variables
    CompactionSnowAging(soa_icol_, :)  = 0.0
    CompactionSnowBurden(soa_icol_, :) = 0.0
    CompactionSnowMelt(soa_icol_, :)   = 0.0
    CompactionSnowTot(soa_icol_, :)    = 0.0
    SnowIceFrac(soa_icol_, :)          = 0.0

! start snow compaction
    SnowBurden = 0.0
    do LoopInd = NumSnowLayerNeg+1, 0

       SnowWatTotTmp        = SnowIce(soa_icol_, LoopInd) + SnowLiqWater(soa_icol_, LoopInd)
       SnowIceFrac(soa_icol_, LoopInd) = SnowIce(soa_icol_, LoopInd) / SnowWatTotTmp
       SnowVoid             = 1.0 - (SnowIce(soa_icol_, LoopInd)/ConstDensityIce + SnowLiqWater(soa_icol_, LoopInd)/ConstDensityWater) / &
                                    ThicknessSnowSoilLayer(soa_icol_, LoopInd)

       ! Allow compaction only for non-saturated node and higher ice lens node.
       if ( (SnowVoid > 0.001) .and. (SnowIce(soa_icol_, LoopInd) > 0.1) ) then
          SnowIceDens = SnowIce(soa_icol_, LoopInd) / ThicknessSnowSoilLayer(soa_icol_, LoopInd)
          TempDiff    = max(0.0, ConstFreezePoint-TemperatureSoilSnow(soa_icol_, LoopInd))

          ! Settling/compaction as a result of destructive metamorphism
          SnowCompactAgeExpFac         = exp(-SnowCompactAgingFac2 * TempDiff)
          CompactionSnowAging(soa_icol_, LoopInd) = -SnowCompactAgingFac1 * SnowCompactAgeExpFac
          if ( SnowIceDens > SnowCompactAgingMax ) &
             CompactionSnowAging(soa_icol_, LoopInd) = CompactionSnowAging(soa_icol_, LoopInd) * exp(-46.0e-3*(SnowIceDens-SnowCompactAgingMax))
          if ( SnowLiqWater(soa_icol_, LoopInd) > (0.01*ThicknessSnowSoilLayer(soa_icol_, LoopInd)) ) &
             CompactionSnowAging(soa_icol_, LoopInd) = CompactionSnowAging(soa_icol_, LoopInd) * SnowCompactAgingFac3                ! Liquid water term

          ! Compaction due to overburden
          CompactionSnowBurden(soa_icol_, LoopInd) = -(SnowBurden + 0.5*SnowWatTotTmp) * &
                                    exp(-0.08*TempDiff-SnowCompactBurdenFac*SnowIceDens) / SnowViscosityCoeff  ! 0.5*SnowWatTotTmp -> self-burden

          ! Compaction occurring during melt
          if ( IndexPhaseChange(soa_icol_, LoopInd) == 1 ) then
             CompactionSnowMelt(soa_icol_, LoopInd) = max(0.0, (SnowIceFracPrev(soa_icol_, LoopInd)-SnowIceFrac(soa_icol_, LoopInd)) / &
                                                    max(1.0e-6, SnowIceFracPrev(soa_icol_, LoopInd)))
             CompactionSnowMelt(soa_icol_, LoopInd) = -CompactionSnowMelt(soa_icol_, LoopInd) / MainTimeStep   ! sometimes too large
          else
             CompactionSnowMelt(soa_icol_, LoopInd) = 0.0
          endif

          ! Time rate of fractional change in snow thickness (units of s-1)
          CompactionSnowTot(soa_icol_, LoopInd) = (CompactionSnowAging(soa_icol_, LoopInd) + CompactionSnowBurden(soa_icol_, LoopInd) + &
                                        CompactionSnowMelt(soa_icol_, LoopInd) ) * MainTimeStep
          CompactionSnowTot(soa_icol_, LoopInd) = max(-0.5, CompactionSnowTot(soa_icol_, LoopInd))

          ! The change in DZ due to compaction
          ThicknessSnowSoilLayer(soa_icol_, LoopInd) = ThicknessSnowSoilLayer(soa_icol_, LoopInd) * (1.0 + CompactionSnowTot(soa_icol_, LoopInd))
          ThicknessSnowSoilLayer(soa_icol_, LoopInd) = max(ThicknessSnowSoilLayer(soa_icol_, LoopInd), &
                                            SnowIce(soa_icol_, LoopInd)/ConstDensityIce + SnowLiqWater(soa_icol_, LoopInd)/ConstDensityWater)

          ! Constrain snow density to a reasonable range (50~500 kg/m3)
          ThicknessSnowSoilLayer(soa_icol_, LoopInd) = min( max( ThicknessSnowSoilLayer(soa_icol_, LoopInd),&
                                                     (SnowIce(soa_icol_, LoopInd)+SnowLiqWater(soa_icol_, LoopInd))/500.0 ), &
                                                (SnowIce(soa_icol_, LoopInd)+SnowLiqWater(soa_icol_, LoopInd))/50.0 )
       endif

       ! Pressure of overlying snow
       SnowBurden = SnowBurden + SnowWatTotTmp

    enddo

    end associate

  end subroutine SnowpackCompaction

end module NoahmpGpuSnowpackCompactionMod
