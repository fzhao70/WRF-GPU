module NoahmpGpuSnowWaterMainGlacierMod

!!! Main glacier snow water module including all snowpack processes
!!! Snowfall -> Snowpack compaction -> Snow layer combination -> Snow layer division -> Snow Hydrology

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowfallBelowCanopyMod,      only : SnowfallAfterCanopyIntercept
  use NoahmpGpuSnowpackCompactionAR24Mod,   only : SnowpackCompactionAR24
  use NoahmpGpuSnowLayerCombineMod,         only : SnowLayerCombine
  use NoahmpGpuSnowLayerDivideMod,          only : SnowLayerDivide
  use NoahmpGpuSnowpackHydrologyGlacierMod, only : SnowpackHydrologyGlacier
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine SnowWaterMainGlacier(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SNOWWATER_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variables
    integer                          :: LoopInd                 ! do loop/array indices
    real(kind=kind_noahmp)           :: SnowDensBulk            ! bulk density of snow [kg/m3]
    real(kind=kind_noahmp)           :: GlacierExcessRemainFrac ! fraction of mass remaining after glacier excess flow
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSnowLayerMax        => config_soa%domain%NumSnowLayerMax(soa_icol_)        ,& ! in,    maximum number of snow layers
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,    number of soil layers
              MainTimeStep           => config_soa%domain%MainTimeStep(soa_icol_)           ,& ! in,    noahmp main time step [s]
              DepthSoilLayer         => config_soa%domain%DepthSoilLayer         ,& ! in,    depth [m] of layer-bottom from soil surface
              OptSnowAlbedo          => config_soa%nmlist%OptSnowAlbedo(soa_icol_)          ,& ! in,    options for ground snow surface albedo
              OptSnowCompaction      => config_soa%nmlist%OptSnowCompaction(soa_icol_)      ,& ! in,    options for ground snowpack compaction
              SnoWatEqvMaxGlacier    => water_soa%param%SnoWatEqvMaxGlacier(soa_icol_)      ,& ! in,    Maximum SWE allowed at glaciers [mm]
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! inout, thickness of snow/soil layers [m]
              DepthSnowSoilLayer     => config_soa%domain%DepthSnowSoilLayer     ,& ! inout, depth of snow/soil layer-bottom [m]
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! inout, actual number of snow layers (negative)
              TemperatureSoilSnow    => energy_soa%state%TemperatureSoilSnow     ,& ! inout, snow and soil layer temperature [K]
              SnowDepth              => water_soa%state%SnowDepth(soa_icol_)                ,& ! inout, snow depth [m]
              SnowWaterEquiv         => water_soa%state%SnowWaterEquiv(soa_icol_)           ,& ! inout, snow water equivalent [mm]
              SnowIce                => water_soa%state%SnowIce                  ,& ! inout, snow layer ice [mm]
              SnowLiqWater           => water_soa%state%SnowLiqWater             ,& ! inout, snow layer liquid water [mm]
              MassBChydropho         => water_soa%state%MassBChydropho           ,& ! inout, mass of hydrophobic Black Carbon in snow [kg m-2]
              MassBChydrophi         => water_soa%state%MassBChydrophi           ,& ! inout, mass of hydrophillic Black Carbon in snow [kg m-2]
              MassOChydropho         => water_soa%state%MassOChydropho           ,& ! inout, mass of hydrophobic Organic Carbon in snow [kg m-2]
              MassOChydrophi         => water_soa%state%MassOChydrophi           ,& ! inout, mass of hydrophillic Organic Carbon in snow [kg m-2]
              MassDust1              => water_soa%state%MassDust1                ,& ! inout, mass of dust species 1 in snow [kg m-2]
              MassDust2              => water_soa%state%MassDust2                ,& ! inout, mass of dust species 2 in snow [kg m-2]
              MassDust3              => water_soa%state%MassDust3                ,& ! inout, mass of dust species 3 in snow [kg m-2]
              MassDust4              => water_soa%state%MassDust4                ,& ! inout, mass of dust species 4 in snow [kg m-2]
              MassDust5              => water_soa%state%MassDust5                ,& ! inout, mass of dust species 5 in snow [kg m-2]
              GlacierExcessFlow      => water_soa%flux%GlacierExcessFlow(soa_icol_)         ,& ! out,   glacier excess flow [mm/s]
              PondSfcThinSnwComb     => water_soa%state%PondSfcThinSnwComb(soa_icol_)       ,& ! out,   surface ponding [mm] from liquid in thin snow layer combination
              PondSfcThinSnwTrans    => water_soa%state%PondSfcThinSnwTrans(soa_icol_)       & ! out,   surface ponding [mm] from thin snow when changing from multilayer to no layer
             )
! ----------------------------------------------------------------------

    ! initialize out-only variables
    GlacierExcessFlow       = 0.0
    PondSfcThinSnwComb      = 0.0
    PondSfcThinSnwTrans     = 0.0
    GlacierExcessRemainFrac = 1.0

    ! snowfall
    call SnowfallAfterCanopyIntercept(noahmp)

    ! do following snow layer compaction, combination, and division only for multi-layer snowpack

    ! snowpack compaction (option: 1->original,Anderson1976; 2->new,Abolafia-Rosenzweig2024)
    ! Capability requires AR24 compaction (IOPT_COMPACT=2).
    if ( NumSnowLayerNeg < 0 .and. OptSnowCompaction == 2) call SnowpackCompactionAR24(noahmp)

    ! snow layer combination
    if ( NumSnowLayerNeg < 0 ) call SnowLayerCombine(noahmp)

    ! snow layer division
    if ( NumSnowLayerNeg < 0 ) call SnowLayerDivide(noahmp)

    ! snow hydrology for all snow cases
    call SnowpackHydrologyGlacier(noahmp)

    ! set empty snow layer properties to zero
    do LoopInd = -NumSnowLayerMax+1, NumSnowLayerNeg
       SnowIce(soa_icol_, LoopInd)                = 0.0
       SnowLiqWater(soa_icol_, LoopInd)           = 0.0
       TemperatureSoilSnow(soa_icol_, LoopInd)    = 0.0
       ThicknessSnowSoilLayer(soa_icol_, LoopInd) = 0.0
       DepthSnowSoilLayer(soa_icol_, LoopInd)     = 0.0

       if ( (OptSnowAlbedo == 3) .and. (NumSnowLayerNeg < 0) ) then
          MassBChydropho(soa_icol_, LoopInd)      = 0.0
          MassBChydrophi(soa_icol_, LoopInd)      = 0.0
          MassOChydropho(soa_icol_, LoopInd)      = 0.0
          MassOChydrophi(soa_icol_, LoopInd)      = 0.0
          MassDust1(soa_icol_, LoopInd)           = 0.0
          MassDust2(soa_icol_, LoopInd)           = 0.0
          MassDust3(soa_icol_, LoopInd)           = 0.0
          MassDust4(soa_icol_, LoopInd)           = 0.0
          MassDust5(soa_icol_, LoopInd)           = 0.0
       endif
    enddo

    ! to obtain equilibrium state of snow in glacier region
    if ( SnowWaterEquiv > SnoWatEqvMaxGlacier ) then 
       SnowDensBulk              = SnowIce(soa_icol_, 0) / ThicknessSnowSoilLayer(soa_icol_, 0)
       GlacierExcessFlow         = SnowWaterEquiv - SnoWatEqvMaxGlacier
       SnowIce(soa_icol_, 0)                = SnowIce(soa_icol_, 0)  - GlacierExcessFlow
       ThicknessSnowSoilLayer(soa_icol_, 0) = ThicknessSnowSoilLayer(soa_icol_, 0) - GlacierExcessFlow / SnowDensBulk
       GlacierExcessFlow         = GlacierExcessFlow / MainTimeStep

       if ( OptSnowAlbedo == 3 ) then
          GlacierExcessRemainFrac = SnowIce(soa_icol_, 0) / (SnowIce(soa_icol_, 0) + GlacierExcessFlow)
          MassBChydropho(soa_icol_, 0)       = MassBChydropho(soa_icol_, 0) * GlacierExcessRemainFrac
          MassBChydrophi(soa_icol_, 0)       = MassBChydrophi(soa_icol_, 0) * GlacierExcessRemainFrac
          MassOChydropho(soa_icol_, 0)       = MassOChydropho(soa_icol_, 0) * GlacierExcessRemainFrac
          MassOChydrophi(soa_icol_, 0)       = MassOChydrophi(soa_icol_, 0) * GlacierExcessRemainFrac
          MassDust1(soa_icol_, 0)            = MassDust1(soa_icol_, 0) * GlacierExcessRemainFrac
          MassDust2(soa_icol_, 0)            = MassDust2(soa_icol_, 0) * GlacierExcessRemainFrac
          MassDust3(soa_icol_, 0)            = MassDust3(soa_icol_, 0) * GlacierExcessRemainFrac
          MassDust4(soa_icol_, 0)            = MassDust4(soa_icol_, 0) * GlacierExcessRemainFrac
          MassDust5(soa_icol_, 0)            = MassDust5(soa_icol_, 0) * GlacierExcessRemainFrac
       endif
    endif

    ! SNICAR
    ! SNICAR aerosol calls stay on the host (IOPT_ALB=3 is rejected).

    ! sum up snow mass for layered snow
    if ( NumSnowLayerNeg < 0 ) then  ! MB: only do for multi-layer
       SnowWaterEquiv = 0.0
       do LoopInd = NumSnowLayerNeg+1, 0
          SnowWaterEquiv = SnowWaterEquiv + SnowIce(soa_icol_, LoopInd) + SnowLiqWater(soa_icol_, LoopInd)
       enddo
    endif

    ! Reset DepthSnowSoilLayer(soa_icol_, :) and ThicknessSnowSoilLayer(soa_icol_, :)
    do LoopInd = NumSnowLayerNeg+1, 0
       ThicknessSnowSoilLayer(soa_icol_, LoopInd) = -ThicknessSnowSoilLayer(soa_icol_, LoopInd)
    enddo

    ThicknessSnowSoilLayer(soa_icol_, 1) = DepthSoilLayer(soa_icol_, 1)
    do LoopInd = 2, NumSoilLayer
       ThicknessSnowSoilLayer(soa_icol_, LoopInd) = DepthSoilLayer(soa_icol_, LoopInd) - DepthSoilLayer(soa_icol_, LoopInd-1)
    enddo

    DepthSnowSoilLayer(soa_icol_, NumSnowLayerNeg+1) = ThicknessSnowSoilLayer(soa_icol_, NumSnowLayerNeg+1)
    do LoopInd = NumSnowLayerNeg+2, NumSoilLayer
       DepthSnowSoilLayer(soa_icol_, LoopInd) = DepthSnowSoilLayer(soa_icol_, LoopInd-1) + ThicknessSnowSoilLayer(soa_icol_, LoopInd)
    enddo

    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       ThicknessSnowSoilLayer(soa_icol_, LoopInd) = -ThicknessSnowSoilLayer(soa_icol_, LoopInd)
    enddo

    ! Update SnowDepth for multi-layer snow
    if ( NumSnowLayerNeg < 0 ) then
       SnowDepth = 0.0
       do LoopInd = NumSnowLayerNeg+1, 0
          SnowDepth = SnowDepth + ThicknessSnowSoilLayer(soa_icol_, LoopInd)
       enddo
    endif

    ! update snow quantity
    if ( (SnowDepth <= 1.0e-6) .or. (SnowWaterEquiv <= 1.0e-6) ) then
       SnowDepth      = 0.0
       SnowWaterEquiv = 0.0
    endif

    end associate

  end subroutine SnowWaterMainGlacier

end module NoahmpGpuSnowWaterMainGlacierMod
