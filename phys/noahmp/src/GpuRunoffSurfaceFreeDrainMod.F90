module NoahmpGpuRunoffSurfaceFreeDrainMod

!!! Calculate inflitration rate at soil surface and surface runoff for free drainage scheme

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSoilHydraulicPropertyMod, only : SoilDiffusivityConductivityOpt2
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSurfaceFreeDrain(noahmp, TimeStep)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: INFIL
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! IN & OUT variabls
    type(noahmp_type)     , intent(inout) :: noahmp
    real(kind=kind_noahmp), intent(in)    :: TimeStep                      ! timestep (may not be the same as model timestep)

! local variable
    integer                :: IndSoilFrz                                   ! number of interaction
    integer                :: LoopInd1, LoopInd2,  LoopInd3                ! do-loop index
    integer, parameter     :: FrzSoilFac = 3                               ! frozen soil pre-factor
    real(kind=kind_noahmp) :: FracVoidRem                                  ! remaining fraction
    real(kind=kind_noahmp) :: SoilWatHoldMaxRem                            ! remaining accumulated maximum holdable soil water [m]
    real(kind=kind_noahmp) :: WaterInSfc                                   ! surface in water [m]
    real(kind=kind_noahmp) :: TimeStepDay                                  ! time indices
    real(kind=kind_noahmp) :: SoilWatHoldMaxAcc                            ! accumulated maximum holdable soil water [m]
    real(kind=kind_noahmp) :: SoilIceWatTmp                                ! maximum soil ice water [m]
    real(kind=kind_noahmp) :: SoilImpervFrac                               ! impervious fraction due to frozen soil
    real(kind=kind_noahmp) :: IndAcc                                       ! accumulation index
    real(kind=kind_noahmp) :: SoilIceCoeff                                 ! soil ice coefficient
    real(kind=kind_noahmp) :: SoilWatDiffusivity                           ! soil water diffusivity [m2/s]
    real(kind=kind_noahmp) :: SoilWatConductivity                          ! soil water conductivity [m/s]
    real(kind=kind_noahmp) :: SoilWatHoldCap                               ! soil moisture holding capacity [m3/m3]
    real(kind=kind_noahmp) :: InfilRateMax                                 ! maximum infiltration rate [m/s]
    real(kind=kind_noahmp), dimension(1:4) :: SoilWatMaxHold ! maximum soil water that can hold [m]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                               &
              NumSoilLayer        => config_soa%domain%NumSoilLayer(soa_icol_)      ,& ! in,  number of soil layers
              DepthSoilLayer      => config_soa%domain%DepthSoilLayer    ,& ! in,  depth [m] of layer-bottom from soil surface
              FlagUrban           => config_soa%domain%FlagUrban(soa_icol_)         ,& ! in,  logical flag for urban grid
              SoilLiqWater        => water_soa%state%SoilLiqWater        ,& ! in,  soil water content [m3/m3]
              SoilIce             => water_soa%state%SoilIce             ,& ! in,  soil ice content [m3/m3]
              SoilIceMax          => water_soa%state%SoilIceMax(soa_icol_)          ,& ! in,  maximum soil ice content [m3/m3]
              SoilSfcInflowMean   => water_soa%flux%SoilSfcInflowMean(soa_icol_)    ,& ! in,  water input on soil surface [m/s]
              SoilMoistureSat     => water_soa%param%SoilMoistureSat     ,& ! in,  saturated value of soil moisture [m3/m3]
              SoilMoistureWilt    => water_soa%param%SoilMoistureWilt    ,& ! in,  wilting point soil moisture [m3/m3]
              SoilInfilMaxCoeff   => water_soa%param%SoilInfilMaxCoeff(soa_icol_)   ,& ! in,  parameter to calculate maximum infiltration rate
              SoilImpervFracCoeff => water_soa%param%SoilImpervFracCoeff(soa_icol_) ,& ! in,  parameter to calculate frozen soil impermeable fraction
              RunoffSurface       => water_soa%flux%RunoffSurface(soa_icol_)        ,& ! out, surface runoff [m/s]
              InfilRateSfc        => water_soa%flux%InfilRateSfc(soa_icol_)          & ! out, infiltration rate at surface [m/s]
             )
! ----------------------------------------------------------------------

    ! initialize
    SoilWatMaxHold(1:NumSoilLayer) = 0.0

    ! start infiltration for free drainage scheme
    if ( SoilSfcInflowMean > 0.0 ) then

       TimeStepDay    = TimeStep / 86400.0
       SoilWatHoldCap = SoilMoistureSat(soa_icol_, 1) - SoilMoistureWilt(soa_icol_, 1)

       ! compute maximum infiltration rate
       SoilWatMaxHold(1) = -DepthSoilLayer(soa_icol_, 1) * SoilWatHoldCap
       SoilIceWatTmp     = -DepthSoilLayer(soa_icol_, 1) * SoilIce(soa_icol_, 1)
       SoilWatMaxHold(1) =  SoilWatMaxHold(1) * (1.0-(SoilLiqWater(soa_icol_, 1)+SoilIce(soa_icol_, 1)-SoilMoistureWilt(soa_icol_, 1)) / SoilWatHoldCap)
       SoilWatHoldMaxAcc =  SoilWatMaxHold(1)
       do LoopInd3 = 2, NumSoilLayer
          SoilIceWatTmp            = SoilIceWatTmp + (DepthSoilLayer(soa_icol_, LoopInd3-1) - DepthSoilLayer(soa_icol_, LoopInd3))*SoilIce(soa_icol_, LoopInd3)
          SoilWatMaxHold(LoopInd3) = (DepthSoilLayer(soa_icol_, LoopInd3-1) - DepthSoilLayer(soa_icol_, LoopInd3)) * SoilWatHoldCap
          SoilWatMaxHold(LoopInd3) = SoilWatMaxHold(LoopInd3) * (1.0 - (SoilLiqWater(soa_icol_, LoopInd3) + SoilIce(soa_icol_, LoopInd3) - &
                                                                 SoilMoistureWilt(soa_icol_, LoopInd3)) / SoilWatHoldCap)
          SoilWatHoldMaxAcc        = SoilWatHoldMaxAcc + SoilWatMaxHold(LoopInd3)
       enddo
       FracVoidRem       = 1.0 - exp(-1.0 * SoilInfilMaxCoeff * TimeStepDay)
       SoilWatHoldMaxRem = SoilWatHoldMaxAcc * FracVoidRem
       WaterInSfc        = max(0.0, SoilSfcInflowMean * TimeStep)
       InfilRateMax      = (WaterInSfc * (SoilWatHoldMaxRem/(WaterInSfc + SoilWatHoldMaxRem))) / TimeStep

       ! impermeable fraction due to frozen soil
       SoilImpervFrac = 1.0
       if ( SoilIceWatTmp > 1.0e-2 ) then
          SoilIceCoeff = FrzSoilFac * SoilImpervFracCoeff / SoilIceWatTmp
          IndAcc       = 1.0
          IndSoilFrz   = FrzSoilFac - 1
          do LoopInd1 = 1, IndSoilFrz
             LoopInd3  = 1
             do LoopInd2 = LoopInd1+1, IndSoilFrz
                LoopInd3 = LoopInd3 * LoopInd2
             enddo
             IndAcc = IndAcc + (SoilIceCoeff ** (FrzSoilFac-LoopInd1)) / float(LoopInd3)
          enddo
          SoilImpervFrac = 1.0 - exp(-SoilIceCoeff) * IndAcc
       endif

       ! correction of infiltration limitation
       InfilRateMax = InfilRateMax * SoilImpervFrac
       ! jref for urban areas
       ! if ( FlagUrban .eqv. .true. ) InfilRateMax == InfilRateMax * 0.05

       ! soil hydraulic conductivity and diffusivity
       call SoilDiffusivityConductivityOpt2(noahmp, SoilWatDiffusivity, SoilWatConductivity, SoilLiqWater(soa_icol_, 1), SoilIceMax, 1)

       InfilRateMax = max(InfilRateMax, SoilWatConductivity)
       InfilRateMax = min(InfilRateMax, WaterInSfc/TimeStep)

       ! compute surface runoff and infiltration rate
       RunoffSurface = max(0.0, SoilSfcInflowMean-InfilRateMax)
       InfilRateSfc  = SoilSfcInflowMean - RunoffSurface

    endif ! SoilSfcInflowMean > 0.0

    ! deallocate local arrays to avoid memory leaks

    end associate

  end subroutine RunoffSurfaceFreeDrain

end module NoahmpGpuRunoffSurfaceFreeDrainMod
