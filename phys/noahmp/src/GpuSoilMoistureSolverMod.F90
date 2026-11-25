module NoahmpGpuSoilMoistureSolverMod

!!! C6 fixed-four-layer scalar specialization.
!!! Arithmetic statement order matches the accepted C5 loops and ROSR12 call.

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SoilMoistureSolver(noahmp, TimeStep, MatLeft1, MatLeft2, MatLeft3, MatRight)

    !$acc routine seq

    implicit none

    type(noahmp_type)     , intent(inout) :: noahmp
    real(kind=kind_noahmp), intent(in)    :: TimeStep
    real(kind=kind_noahmp), dimension(1:4), intent(inout) :: MatRight
    real(kind=kind_noahmp), dimension(1:4), intent(inout) :: MatLeft1
    real(kind=kind_noahmp), dimension(1:4), intent(inout) :: MatLeft2
    real(kind=kind_noahmp), dimension(1:4), intent(inout) :: MatLeft3

    real(kind=kind_noahmp) :: WatDefiTmp
    real(kind=kind_noahmp), dimension(1:4) :: MatRightTmp
    real(kind=kind_noahmp), dimension(1:4) :: MatLeft3Tmp
    integer :: soa_icol_

    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              DepthSoilLayer         => config_soa%domain%DepthSoilLayer         ,&
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,&
              OptRunoffSubsurface    => config_soa%nmlist%OptRunoffSubsurface(soa_icol_)    ,&
              SoilMoistureSat        => water_soa%param%SoilMoistureSat          ,&
              WaterTableDepth        => water_soa%state%WaterTableDepth(soa_icol_)          ,&
              SoilIce                => water_soa%state%SoilIce                  ,&
              SoilLiqWater           => water_soa%state%SoilLiqWater             ,&
              SoilMoisture           => water_soa%state%SoilMoisture             ,&
              SoilMoistureToWT       => water_soa%state%SoilMoistureToWT(soa_icol_)         ,&
              RechargeGwDeepWT       => water_soa%state%RechargeGwDeepWT(soa_icol_)         ,&
              DrainSoilBot           => water_soa%flux%DrainSoilBot(soa_icol_)              ,&
              SoilEffPorosity        => water_soa%state%SoilEffPorosity          ,&
              SoilSaturationExcess   => water_soa%state%SoilSaturationExcess(soa_icol_)      &
             )

    ! Scalar initialization in the same increasing-index order as C5.
    MatRightTmp(1) = 0.0
    MatRightTmp(2) = 0.0
    MatRightTmp(3) = 0.0
    MatRightTmp(4) = 0.0
    MatLeft3Tmp(1) = 0.0
    MatLeft3Tmp(2) = 0.0
    MatLeft3Tmp(3) = 0.0
    MatLeft3Tmp(4) = 0.0
    SoilSaturationExcess = 0.0
    SoilEffPorosity(soa_icol_, 1) = 0.0
    SoilEffPorosity(soa_icol_, 2) = 0.0
    SoilEffPorosity(soa_icol_, 3) = 0.0
    SoilEffPorosity(soa_icol_, 4) = 0.0

    MatRight(1) =       MatRight(1) * TimeStep
    MatLeft1(1) =       MatLeft1(1) * TimeStep
    MatLeft2(1) = 1.0 + MatLeft2(1) * TimeStep
    MatLeft3(1) =       MatLeft3(1) * TimeStep
    MatRight(2) =       MatRight(2) * TimeStep
    MatLeft1(2) =       MatLeft1(2) * TimeStep
    MatLeft2(2) = 1.0 + MatLeft2(2) * TimeStep
    MatLeft3(2) =       MatLeft3(2) * TimeStep
    MatRight(3) =       MatRight(3) * TimeStep
    MatLeft1(3) =       MatLeft1(3) * TimeStep
    MatLeft2(3) = 1.0 + MatLeft2(3) * TimeStep
    MatLeft3(3) =       MatLeft3(3) * TimeStep
    MatRight(4) =       MatRight(4) * TimeStep
    MatLeft1(4) =       MatLeft1(4) * TimeStep
    MatLeft2(4) = 1.0 + MatLeft2(4) * TimeStep
    MatLeft3(4) =       MatLeft3(4) * TimeStep

    MatRightTmp(1) = MatRight(1)
    MatLeft3Tmp(1) = MatLeft3(1)
    MatRightTmp(2) = MatRight(2)
    MatLeft3Tmp(2) = MatLeft3(2)
    MatRightTmp(3) = MatRight(3)
    MatLeft3Tmp(3) = MatLeft3(3)
    MatRightTmp(4) = MatRight(4)
    MatLeft3Tmp(4) = MatLeft3(4)

    ! Inline the accepted MatrixSolverTriDiagonal statements for [1:4].
    ! Denominators are deliberately recomputed exactly where ROSR12 did so;
    ! no new temporary can change rounding or evaluation order.
    MatLeft3Tmp(4) = 0.0
    MatLeft3(1) = - MatLeft3Tmp(1) / MatLeft2(1)
    MatRight(1) = MatRightTmp(1) / MatLeft2(1)
    MatLeft3(2) = - MatLeft3Tmp(2) * &
      (1.0 / (MatLeft2(2) + MatLeft1(2) * MatLeft3(1)))
    MatRight(2) = (MatRightTmp(2) - MatLeft1(2) * MatRight(1)) * &
      (1.0 / (MatLeft2(2) + MatLeft1(2) * MatLeft3(1)))
    MatLeft3(3) = - MatLeft3Tmp(3) * &
      (1.0 / (MatLeft2(3) + MatLeft1(3) * MatLeft3(2)))
    MatRight(3) = (MatRightTmp(3) - MatLeft1(3) * MatRight(2)) * &
      (1.0 / (MatLeft2(3) + MatLeft1(3) * MatLeft3(2)))
    MatLeft3(4) = - MatLeft3Tmp(4) * &
      (1.0 / (MatLeft2(4) + MatLeft1(4) * MatLeft3(3)))
    MatRight(4) = (MatRightTmp(4) - MatLeft1(4) * MatRight(3)) * &
      (1.0 / (MatLeft2(4) + MatLeft1(4) * MatLeft3(3)))
    MatLeft3(4) = MatRight(4)
    MatLeft3(3) = MatLeft3(3) * MatLeft3(4) + MatRight(3)
    MatLeft3(2) = MatLeft3(2) * MatLeft3(3) + MatRight(2)
    MatLeft3(1) = MatLeft3(1) * MatLeft3(2) + MatRight(1)

    SoilLiqWater(soa_icol_, 1) = SoilLiqWater(soa_icol_, 1) + MatLeft3(1)
    SoilLiqWater(soa_icol_, 2) = SoilLiqWater(soa_icol_, 2) + MatLeft3(2)
    SoilLiqWater(soa_icol_, 3) = SoilLiqWater(soa_icol_, 3) + MatLeft3(3)
    SoilLiqWater(soa_icol_, 4) = SoilLiqWater(soa_icol_, 4) + MatLeft3(4)

    if ( OptRunoffSubsurface == 5 ) then
       if ( WaterTableDepth < (DepthSoilLayer(soa_icol_, 4)-ThicknessSnowSoilLayer(soa_icol_, 4)) ) then
          RechargeGwDeepWT = RechargeGwDeepWT + TimeStep * DrainSoilBot
       else
          SoilMoistureToWT = SoilMoistureToWT + &
                             TimeStep * DrainSoilBot / ThicknessSnowSoilLayer(soa_icol_, 4)
          SoilSaturationExcess = max((SoilMoistureToWT - SoilMoistureSat(soa_icol_, 4)), 0.0) * &
                                 ThicknessSnowSoilLayer(soa_icol_, 4)
          WatDefiTmp = max((1.0e-4 - SoilMoistureToWT), 0.0) * ThicknessSnowSoilLayer(soa_icol_, 4)
          SoilMoistureToWT = max(min(SoilMoistureToWT, SoilMoistureSat(soa_icol_, 4)), 1.0e-4)
          SoilLiqWater(soa_icol_, 4) = SoilLiqWater(soa_icol_, 4) + &
                            SoilSaturationExcess / ThicknessSnowSoilLayer(soa_icol_, 4)
          DrainSoilBot = DrainSoilBot - SoilSaturationExcess/TimeStep
          RechargeGwDeepWT = RechargeGwDeepWT - WatDefiTmp
       endif
    endif

    ! Original reverse loop: 4, 3, 2.
    SoilEffPorosity(soa_icol_, 4) = max(1.0e-4, (SoilMoistureSat(soa_icol_, 4) - SoilIce(soa_icol_, 4)))
    SoilSaturationExcess = max((SoilLiqWater(soa_icol_, 4)-SoilEffPorosity(soa_icol_, 4)), 0.0) * &
                           ThicknessSnowSoilLayer(soa_icol_, 4)
    SoilLiqWater(soa_icol_, 4) = min(SoilEffPorosity(soa_icol_, 4), SoilLiqWater(soa_icol_, 4))
    SoilLiqWater(soa_icol_, 3) = SoilLiqWater(soa_icol_, 3) + SoilSaturationExcess / ThicknessSnowSoilLayer(soa_icol_, 3)
    SoilEffPorosity(soa_icol_, 3) = max(1.0e-4, (SoilMoistureSat(soa_icol_, 3) - SoilIce(soa_icol_, 3)))
    SoilSaturationExcess = max((SoilLiqWater(soa_icol_, 3)-SoilEffPorosity(soa_icol_, 3)), 0.0) * &
                           ThicknessSnowSoilLayer(soa_icol_, 3)
    SoilLiqWater(soa_icol_, 3) = min(SoilEffPorosity(soa_icol_, 3), SoilLiqWater(soa_icol_, 3))
    SoilLiqWater(soa_icol_, 2) = SoilLiqWater(soa_icol_, 2) + SoilSaturationExcess / ThicknessSnowSoilLayer(soa_icol_, 2)
    SoilEffPorosity(soa_icol_, 2) = max(1.0e-4, (SoilMoistureSat(soa_icol_, 2) - SoilIce(soa_icol_, 2)))
    SoilSaturationExcess = max((SoilLiqWater(soa_icol_, 2)-SoilEffPorosity(soa_icol_, 2)), 0.0) * &
                           ThicknessSnowSoilLayer(soa_icol_, 2)
    SoilLiqWater(soa_icol_, 2) = min(SoilEffPorosity(soa_icol_, 2), SoilLiqWater(soa_icol_, 2))
    SoilLiqWater(soa_icol_, 1) = SoilLiqWater(soa_icol_, 1) + SoilSaturationExcess / ThicknessSnowSoilLayer(soa_icol_, 1)

    SoilEffPorosity(soa_icol_, 1) = max(1.0e-4, (SoilMoistureSat(soa_icol_, 1)-SoilIce(soa_icol_, 1)))
    SoilSaturationExcess = max((SoilLiqWater(soa_icol_, 1)-SoilEffPorosity(soa_icol_, 1)), 0.0) * &
                           ThicknessSnowSoilLayer(soa_icol_, 1)
    SoilLiqWater(soa_icol_, 1) = min(SoilEffPorosity(soa_icol_, 1), SoilLiqWater(soa_icol_, 1))

    if ( SoilSaturationExcess > 0.0 ) then
       SoilLiqWater(soa_icol_, 2) = SoilLiqWater(soa_icol_, 2) + &
                         SoilSaturationExcess / ThicknessSnowSoilLayer(soa_icol_, 2)
       ! Original forward loop: 2, 3.
       SoilEffPorosity(soa_icol_, 2) = max(1.0e-4, (SoilMoistureSat(soa_icol_, 2) - SoilIce(soa_icol_, 2)))
       SoilSaturationExcess = max((SoilLiqWater(soa_icol_, 2)-SoilEffPorosity(soa_icol_, 2)), 0.0) * &
                              ThicknessSnowSoilLayer(soa_icol_, 2)
       SoilLiqWater(soa_icol_, 2) = min(SoilEffPorosity(soa_icol_, 2), SoilLiqWater(soa_icol_, 2))
       SoilLiqWater(soa_icol_, 3) = SoilLiqWater(soa_icol_, 3) + &
                         SoilSaturationExcess / ThicknessSnowSoilLayer(soa_icol_, 3)
       SoilEffPorosity(soa_icol_, 3) = max(1.0e-4, (SoilMoistureSat(soa_icol_, 3) - SoilIce(soa_icol_, 3)))
       SoilSaturationExcess = max((SoilLiqWater(soa_icol_, 3)-SoilEffPorosity(soa_icol_, 3)), 0.0) * &
                              ThicknessSnowSoilLayer(soa_icol_, 3)
       SoilLiqWater(soa_icol_, 3) = min(SoilEffPorosity(soa_icol_, 3), SoilLiqWater(soa_icol_, 3))
       SoilLiqWater(soa_icol_, 4) = SoilLiqWater(soa_icol_, 4) + &
                         SoilSaturationExcess / ThicknessSnowSoilLayer(soa_icol_, 4)
       SoilEffPorosity(soa_icol_, 4) = max(1.0e-4, (SoilMoistureSat(soa_icol_, 4) - SoilIce(soa_icol_, 4)))
       SoilSaturationExcess = max((SoilLiqWater(soa_icol_, 4)-SoilEffPorosity(soa_icol_, 4)), 0.0) * &
                              ThicknessSnowSoilLayer(soa_icol_, 4)
       SoilLiqWater(soa_icol_, 4) = min(SoilEffPorosity(soa_icol_, 4), SoilLiqWater(soa_icol_, 4))
    endif

    SoilMoisture(soa_icol_, 1) = SoilLiqWater(soa_icol_, 1) + SoilIce(soa_icol_, 1)
    SoilMoisture(soa_icol_, 2) = SoilLiqWater(soa_icol_, 2) + SoilIce(soa_icol_, 2)
    SoilMoisture(soa_icol_, 3) = SoilLiqWater(soa_icol_, 3) + SoilIce(soa_icol_, 3)
    SoilMoisture(soa_icol_, 4) = SoilLiqWater(soa_icol_, 4) + SoilIce(soa_icol_, 4)

    end associate

  end subroutine SoilMoistureSolver

end module NoahmpGpuSoilMoistureSolverMod
