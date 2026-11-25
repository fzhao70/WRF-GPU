module NoahmpGpuSoilWaterMainMod

! S4 DEFAULT-DISPATCH CLONE: runoff options 1:8 restored; other excluded callees remain absent.
! Source file: SoilWaterMainMod.F90; regenerate with generate_s4_specialized.py.

!!! Main soil water module including all soil water processes & update soil moisture
!!! surface runoff, infiltration, soil water diffusion, subsurface runoff, tile drainage

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuRunoffSurfaceTopModelGrdMod,       only : RunoffSurfaceTopModelGrd
  use NoahmpGpuRunoffSurfaceTopModelEquiMod,      only : RunoffSurfaceTopModelEqui
  use NoahmpGpuRunoffSurfaceFreeDrainMod,         only : RunoffSurfaceFreeDrain
  use NoahmpGpuRunoffSurfaceBatsMod,              only : RunoffSurfaceBATS
  use NoahmpGpuRunoffSurfaceTopModelMmfMod,       only : RunoffSurfaceTopModelMMF
  use NoahmpGpuRunoffSurfaceVicMod,               only : RunoffSurfaceVIC
  use NoahmpGpuRunoffSurfaceXinAnJiangMod,        only : RunoffSurfaceXinAnJiang
  use NoahmpGpuRunoffSurfaceDynamicVicMod,        only : RunoffSurfaceDynamicVic
  use NoahmpGpuRunoffSubSurfaceEquiWaterTableMod, only : RunoffSubSurfaceEquiWaterTable
  use NoahmpGpuRunoffSubSurfaceGroundWaterMod,    only : RunoffSubSurfaceGroundWater
  use NoahmpGpuRunoffSubSurfaceDrainageMod,       only : RunoffSubSurfaceDrainage
  use NoahmpGpuRunoffSubSurfaceShallowMmfMod,     only : RunoffSubSurfaceShallowWaterMMF
  use NoahmpGpuSoilWaterDiffusionRichardsMod,     only : SoilWaterDiffusionRichards
  use NoahmpGpuSoilMoistureSolverMod,             only : SoilMoistureSolver
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SoilWaterMain(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SOILWATER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout)  :: noahmp

! local variables
    integer                           :: LoopInd1, LoopInd2           ! loop index
    integer                           :: IndIter                      ! iteration index
    integer                           :: NumIterSoilWat               ! iteration times soil moisture
    real(kind=kind_noahmp)            :: TimeStepFine                 ! fine time step [s]
    real(kind=kind_noahmp)            :: SoilSatExcAcc                ! accumulation of soil saturation excess [m]
    real(kind=kind_noahmp)            :: SoilWatConductAcc            ! sum of SoilWatConductivity*ThicknessSnowSoilLayer
    real(kind=kind_noahmp)            :: WaterRemove                  ! water mass removal [mm]
    real(kind=kind_noahmp)            :: SoilWatRem                   ! temporary remaining soil water [mm]
    real(kind=kind_noahmp)            :: SoilWaterMin                 ! minimum soil water [mm]
    real(kind=kind_noahmp)            :: DrainSoilBotAcc              ! accumulated drainage water [mm] at fine time step
    real(kind=kind_noahmp)            :: RunoffSurfaceAcc             ! accumulated surface runoff [mm] at fine time step
    real(kind=kind_noahmp)            :: InfilSfcAcc                  ! accumulated infiltration rate [m/s]
    real(kind=kind_noahmp), parameter :: SoilImpPara = 4.0            ! soil impervious fraction parameter
    real(kind=kind_noahmp), dimension(1:4) :: MatRight ! right-hand side term of the matrix
    real(kind=kind_noahmp), dimension(1:4) :: MatLeft1 ! left-hand side term
    real(kind=kind_noahmp), dimension(1:4) :: MatLeft2 ! left-hand side term
    real(kind=kind_noahmp), dimension(1:4) :: MatLeft3 ! left-hand side term
    real(kind=kind_noahmp), dimension(1:4) :: SoilLiqTmp ! temporary soil liquid water [mm]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,    number of soil layers
              SoilTimeStep           => config_soa%domain%SoilTimeStep(soa_icol_)           ,& ! in,    noahmp soil time step [s]
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,    thickness of snow/soil layers [m]
              FlagUrban              => config_soa%domain%FlagUrban(soa_icol_)              ,& ! in,    logical flag for urban grid
              FlagWetland            => config_soa%domain%FlagWetland(soa_icol_)            ,& ! in,    logical flag for wetland grid
              OptRunoffSurface       => config_soa%nmlist%OptRunoffSurface(soa_icol_)       ,& ! in,    options for surface runoff
              OptRunoffSubsurface    => config_soa%nmlist%OptRunoffSubsurface(soa_icol_)    ,& ! in,    options for subsurface runoff
              OptTileDrainage        => config_soa%nmlist%OptTileDrainage(soa_icol_)        ,& ! in,    options for tile drainage
              OptWetlandModel        => config_soa%nmlist%OptWetlandModel(soa_icol_)        ,& ! in,    options for wetland model
              SoilIce                => water_soa%state%SoilIce                  ,& ! in,    soil ice content [m3/m3]
              TileDrainFrac          => water_soa%state%TileDrainFrac(soa_icol_)            ,& ! in,    tile drainage map (fraction)
              SoilSfcInflowMean      => water_soa%flux%SoilSfcInflowMean(soa_icol_)         ,& ! in,    mean water input on soil surface [m/s]
              SoilMoistureSat        => water_soa%param%SoilMoistureSat          ,& ! in,    saturated value of soil moisture [m3/m3]
              SoilLiqWater           => water_soa%state%SoilLiqWater             ,& ! inout, soil water content [m3/m3]
              SoilMoisture           => water_soa%state%SoilMoisture             ,& ! inout, total soil water content [m3/m3]
              RechargeGwDeepWT       => water_soa%state%RechargeGwDeepWT(soa_icol_)         ,& ! inout, recharge to or from the water table when deep [m]
              DrainSoilBot           => water_soa%flux%DrainSoilBot(soa_icol_)              ,& ! out,   soil bottom drainage [m/s]
              RunoffSurface          => water_soa%flux%RunoffSurface(soa_icol_)             ,& ! out,   surface runoff [mm per soil timestep]
              RunoffSubsurface       => water_soa%flux%RunoffSubsurface(soa_icol_)          ,& ! out,   subsurface runoff [mm per soil timestep] 
              InfilRateSfc           => water_soa%flux%InfilRateSfc(soa_icol_)              ,& ! out,   infiltration rate at surface [m/s]
              TileDrain              => water_soa%flux%TileDrain(soa_icol_)                 ,& ! out,   tile drainage [mm per soil timestep]
              SoilImpervFracMax      => water_soa%state%SoilImpervFracMax(soa_icol_)        ,& ! out,   maximum soil imperviousness fraction
              SoilWatConductivity    => water_soa%state%SoilWatConductivity      ,& ! out,   soil hydraulic conductivity [m/s]
              SoilEffPorosity        => water_soa%state%SoilEffPorosity          ,& ! out,   soil effective porosity [m3/m3]
              SoilImpervFrac         => water_soa%state%SoilImpervFrac           ,& ! out,   impervious fraction due to frozen soil
              SoilIceFrac            => water_soa%state%SoilIceFrac              ,& ! out,   ice fraction in frozen soil
              SoilSaturationExcess   => water_soa%state%SoilSaturationExcess(soa_icol_)     ,& ! out,   saturation excess of the total soil [m]
              SoilIceMax             => water_soa%state%SoilIceMax(soa_icol_)               ,& ! out,   maximum soil ice content [m3/m3]
              SoilLiqWaterMin        => water_soa%state%SoilLiqWaterMin(soa_icol_)           & ! out,   minimum soil liquid water content [m3/m3]
             )
! ----------------------------------------------------------------------

    ! initialization
    MatRight         = 0.0
    MatLeft1         = 0.0
    MatLeft2         = 0.0
    MatLeft3         = 0.0
    SoilLiqTmp       = 0.0
    RunoffSurface    = 0.0
    RunoffSubsurface = 0.0
    InfilRateSfc     = 0.0
    SoilSatExcAcc    = 0.0
    InfilSfcAcc      = 1.0e-06

    ! for the case when snowmelt water is too large
    do LoopInd1 = 1, NumSoilLayer
       SoilEffPorosity(soa_icol_, LoopInd1) = max(1.0e-4, (SoilMoistureSat(soa_icol_, LoopInd1) - SoilIce(soa_icol_, LoopInd1)))
       SoilSatExcAcc             = SoilSatExcAcc + max(0.0, SoilLiqWater(soa_icol_, LoopInd1) - SoilEffPorosity(soa_icol_, LoopInd1)) * &
                                                   ThicknessSnowSoilLayer(soa_icol_, LoopInd1)
       SoilLiqWater(soa_icol_, LoopInd1)    = min(SoilEffPorosity(soa_icol_, LoopInd1), SoilLiqWater(soa_icol_, LoopInd1))
    enddo

    ! impermeable fraction due to frozen soil
    do LoopInd1 = 1, NumSoilLayer
       SoilIceFrac(soa_icol_, LoopInd1)    = min(1.0, SoilIce(soa_icol_, LoopInd1) / SoilMoistureSat(soa_icol_, LoopInd1))
       SoilImpervFrac(soa_icol_, LoopInd1) = max(0.0, exp(-SoilImpPara*(1.0-SoilIceFrac(soa_icol_, LoopInd1))) - exp(-SoilImpPara)) / &
                                  (1.0 - exp(-SoilImpPara))
    enddo

    ! maximum soil ice content and minimum liquid water of all layers
    SoilIceMax        = 0.0
    SoilImpervFracMax = 0.0
    SoilLiqWaterMin   = SoilMoistureSat(soa_icol_, 1)
    do LoopInd1 = 1, NumSoilLayer
       if ( SoilIce(soa_icol_, LoopInd1) > SoilIceMax )               SoilIceMax        = SoilIce(soa_icol_, LoopInd1)
       if ( SoilImpervFrac(soa_icol_, LoopInd1) > SoilImpervFracMax ) SoilImpervFracMax = SoilImpervFrac(soa_icol_, LoopInd1)
       if ( SoilLiqWater(soa_icol_, LoopInd1) < SoilLiqWaterMin )     SoilLiqWaterMin   = SoilLiqWater(soa_icol_, LoopInd1)
    enddo

    ! subsurface runoff for runoff scheme option 2
    if ( OptRunoffSubsurface == 2 ) call RunoffSubSurfaceEquiWaterTable(noahmp)

    ! jref impermable surface at urban
    if ( FlagUrban .eqv. .true. ) SoilImpervFrac(soa_icol_, 1) = 0.95

    ! surface runoff and infiltration rate using different schemes
    if ( OptRunoffSurface == 1 ) call RunoffSurfaceTopModelGrd(noahmp)
    if ( OptRunoffSurface == 2 ) call RunoffSurfaceTopModelEqui(noahmp)
    if ( OptRunoffSurface == 3 ) call RunoffSurfaceFreeDrain(noahmp,SoilTimeStep)
    if ( OptRunoffSurface == 4 ) call RunoffSurfaceBATS(noahmp)
    if ( OptRunoffSurface == 5 ) call RunoffSurfaceTopModelMMF(noahmp)
    if ( OptRunoffSurface == 6 ) call RunoffSurfaceVIC(noahmp,SoilTimeStep)
    if ( OptRunoffSurface == 7 ) call RunoffSurfaceXinAnJiang(noahmp,SoilTimeStep)
    if ( OptRunoffSurface == 8 ) call RunoffSurfaceDynamicVic(noahmp,SoilTimeStep,InfilSfcAcc)

    ! special treatment for wetland points (due to subgrid wetland treatment, currently no flag control)
    !if ( (FlagWetland .eqv. .true.) .and. (OptWetlandModel > 0) ) call RunoffSurfaceWetland(noahmp)

    ! determine iteration times  to solve soil water diffusion and moisture
    NumIterSoilWat = 3
    if ( (InfilRateSfc*SoilTimeStep) > (ThicknessSnowSoilLayer(soa_icol_, 1)*SoilMoistureSat(soa_icol_, 1)) ) then
       NumIterSoilWat = NumIterSoilWat*2
    endif
    TimeStepFine = SoilTimeStep / NumIterSoilWat

    ! solve soil moisture
    InfilSfcAcc      = 1.0e-06
    DrainSoilBotAcc  = 0.0
    RunoffSurfaceAcc = 0.0

    do IndIter = 1, NumIterSoilWat
       if ( SoilSfcInflowMean > 0.0 ) then
          if ( OptRunoffSurface == 3 ) call RunoffSurfaceFreeDrain(noahmp,TimeStepFine)
          if ( OptRunoffSurface == 6 ) call RunoffSurfaceVIC(noahmp,TimeStepFine)
          if ( OptRunoffSurface == 7 ) call RunoffSurfaceXinAnJiang(noahmp,TimeStepFine)
          if ( OptRunoffSurface == 8 ) call RunoffSurfaceDynamicVic(noahmp,TimeStepFine,InfilSfcAcc)
       endif
       call SoilWaterDiffusionRichards(noahmp, MatLeft1, MatLeft2, MatLeft3, MatRight)
       call SoilMoistureSolver(noahmp, TimeStepFine, MatLeft1, MatLeft2, MatLeft3, MatRight)
       SoilSatExcAcc    = SoilSatExcAcc + SoilSaturationExcess
       DrainSoilBotAcc  = DrainSoilBotAcc + DrainSoilBot
       RunoffSurfaceAcc = RunoffSurfaceAcc + RunoffSurface
    enddo

    DrainSoilBot  = DrainSoilBotAcc / NumIterSoilWat
    RunoffSurface = RunoffSurfaceAcc / NumIterSoilWat
    RunoffSurface = RunoffSurface * 1000.0 + SoilSatExcAcc * 1000.0 / SoilTimeStep  ! m/s -> mm/s
    DrainSoilBot  = DrainSoilBot * 1000.0  ! m/s -> mm/s

    ! compute tile drainage ! pvk
    if ( (OptTileDrainage == 1) .and. (TileDrainFrac > 0.3) .and. (OptRunoffSurface == 3) ) then
    endif
    if ( (OptTileDrainage == 2) .and. (TileDrainFrac > 0.1) .and. (OptRunoffSurface == 3) ) then
    END IF

    ! removal of soil water due to subsurface runoff (option 2)
    if ( OptRunoffSubsurface == 2 ) then
       SoilWatConductAcc = 0.0
       do LoopInd1 = 1, NumSoilLayer
          SoilWatConductAcc = SoilWatConductAcc + SoilWatConductivity(soa_icol_, LoopInd1) * ThicknessSnowSoilLayer(soa_icol_, LoopInd1)
       enddo
       do LoopInd1 = 1, NumSoilLayer
          WaterRemove            = RunoffSubsurface * SoilTimeStep * &
                                  (SoilWatConductivity(soa_icol_, LoopInd1)*ThicknessSnowSoilLayer(soa_icol_, LoopInd1)) / SoilWatConductAcc
          SoilLiqWater(soa_icol_, LoopInd1) = SoilLiqWater(soa_icol_, LoopInd1) - WaterRemove / (ThicknessSnowSoilLayer(soa_icol_, LoopInd1)*1000.0)
       enddo
    endif

    ! Limit SoilLiqTmp to be greater than or equal to watmin.
    ! Get water needed to bring SoilLiqTmp equal SoilWaterMin from lower layer.
    if ( OptRunoffSubsurface /= 1 ) then
       do LoopInd2 = 1, NumSoilLayer
          SoilLiqTmp(LoopInd2) = SoilLiqWater(soa_icol_, LoopInd2) * ThicknessSnowSoilLayer(soa_icol_, LoopInd2) * 1000.0
       enddo

       SoilWaterMin = 0.01   ! mm
       do LoopInd2 = 1, NumSoilLayer-1
          if ( SoilLiqTmp(LoopInd2) < 0.0 ) then
             SoilWatRem = SoilWaterMin - SoilLiqTmp(LoopInd2)
          else
             SoilWatRem = 0.0
          endif
          SoilLiqTmp(LoopInd2  ) = SoilLiqTmp(LoopInd2  ) + SoilWatRem
          SoilLiqTmp(LoopInd2+1) = SoilLiqTmp(LoopInd2+1) - SoilWatRem
       enddo
       LoopInd2 = NumSoilLayer
       if ( SoilLiqTmp(LoopInd2) < SoilWaterMin ) then
           SoilWatRem = SoilWaterMin - SoilLiqTmp(LoopInd2)
       else
           SoilWatRem = 0.0
       endif
       SoilLiqTmp(LoopInd2) = SoilLiqTmp(LoopInd2) + SoilWatRem
       RunoffSubsurface     = RunoffSubsurface - SoilWatRem/SoilTimeStep

       if ( OptRunoffSubsurface == 5 ) RechargeGwDeepWT = RechargeGwDeepWT - SoilWatRem * 1.0e-3

       do LoopInd2 = 1, NumSoilLayer
          SoilLiqWater(soa_icol_, LoopInd2) = SoilLiqTmp(LoopInd2) / (ThicknessSnowSoilLayer(soa_icol_, LoopInd2)*1000.0)
       enddo
    endif ! OptRunoffSubsurface /= 1

    ! compute groundwater and subsurface runoff
    if ( OptRunoffSubsurface == 1 ) call RunoffSubSurfaceGroundWater(noahmp)

    ! compute subsurface runoff based on drainage rate
    if ( (OptRunoffSubsurface == 3) .or. (OptRunoffSubsurface == 4) .or. (OptRunoffSubsurface == 6) .or. &
         (OptRunoffSubsurface == 7) .or. (OptRunoffSubsurface == 8) ) then
         call RunoffSubSurfaceDrainage(noahmp)
    endif

    ! update soil moisture
    do LoopInd2 = 1, NumSoilLayer
        SoilMoisture(soa_icol_, LoopInd2) = SoilLiqWater(soa_icol_, LoopInd2) + SoilIce(soa_icol_, LoopInd2)
    enddo

    ! compute subsurface runoff and shallow water table for MMF scheme
    if ( OptRunoffSubsurface == 5 ) call RunoffSubSurfaceShallowWaterMMF(noahmp)

    ! accumulated water flux over soil timestep [mm]
    RunoffSurface    = RunoffSurface    * SoilTimeStep
    RunoffSubsurface = RunoffSubsurface * SoilTimeStep
    TileDrain        = TileDrain        * SoilTimeStep

    ! deallocate local arrays to avoid memory leaks

    end associate

  end subroutine SoilWaterMain

end module NoahmpGpuSoilWaterMainMod
