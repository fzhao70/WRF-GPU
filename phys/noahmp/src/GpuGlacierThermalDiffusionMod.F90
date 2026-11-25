module NoahmpGpuGlacierThermalDiffusionMod

!!! Solve glacier ice and snow layer thermal diffusion
!!! Calculate the right hand side of the time tendency term of the glacier
!!! and snow thermal diffusion equation. Currently snow and glacier ice layers
!!! are coupled in solving the equations. Also compute/prepare the matrix
!!! coefficients for the tri-diagonal matrix of the implicit time scheme.

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuForcingSoaVarType, only : forcing_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine GlacierThermalDiffusion(noahmp, MatLeft1, MatLeft2, MatLeft3, MatRight)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: HRT_GLACIER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type)     , intent(inout) :: noahmp
    real(kind=kind_noahmp), dimension(-2:4), intent(inout) :: MatRight  ! right-hand side term of the matrix
    real(kind=kind_noahmp), dimension(-2:4), intent(inout) :: MatLeft1  ! left-hand side term of the matrix
    real(kind=kind_noahmp), dimension(-2:4), intent(inout) :: MatLeft2  ! left-hand side term of the matrix
    real(kind=kind_noahmp), dimension(-2:4), intent(inout) :: MatLeft3  ! left-hand side term of the matrix

! Fixed glacier scratch bounds: capability requires NSNOW=3 and NSOIL=4.
! local variable
    integer                                           :: LoopInd                  ! loop index
    real(kind=kind_noahmp)                            :: DepthSnowSoilTmp         ! temporary snow/soil layer depth [m]
    real(kind=kind_noahmp), dimension(-2:4) :: DepthSnowSoilInv         ! inverse of snow/soil layer depth [1/m]
    real(kind=kind_noahmp), dimension(-2:4) :: HeatCapacPerArea         ! Heat capacity of soil/snow per area [J/m2/K]
    real(kind=kind_noahmp), dimension(-2:4) :: TempGradDepth            ! temperature gradient (derivative) with soil/snow depth [K/m]
    real(kind=kind_noahmp), dimension(-2:4) :: EnergyExcess             ! energy flux excess in soil/snow [W/m2]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                           &
              NumSoilLayer             => config_soa%domain%NumSoilLayer(soa_icol_)             ,& ! in,  number of soil layers
              NumSnowLayerMax          => config_soa%domain%NumSnowLayerMax(soa_icol_)          ,& ! in,  maximum number of snow layers
              NumSnowLayerNeg          => config_soa%domain%NumSnowLayerNeg(soa_icol_)          ,& ! in,  actual number of snow layers (negative)
              DepthSnowSoilLayer       => config_soa%domain%DepthSnowSoilLayer       ,& ! in,  depth of snow/soil layer-bottom [m]
              OptSoilTemperatureBottom => config_soa%nmlist%OptSoilTemperatureBottom(soa_icol_) ,& ! in,  options for lower boundary condition of soil temperature
              OptSnowSoilTempTime      => config_soa%nmlist%OptSnowSoilTempTime(soa_icol_)      ,& ! in,  options for snow/soil temperature time scheme
              TemperatureSoilBottom    => forcing_soa%TemperatureSoilBottom(noahmp%config%domain%ColumnIndex)          ,& ! in,  bottom boundary soil temperature [K]
              DepthSoilTempBotToSno    => energy_soa%state%DepthSoilTempBotToSno(soa_icol_)     ,& ! in,  depth of lower boundary condition [m] from snow surface
              TemperatureSoilSnow      => energy_soa%state%TemperatureSoilSnow       ,& ! in,  snow and soil layer temperature [K]
              ThermConductSoilSnow     => energy_soa%state%ThermConductSoilSnow      ,& ! in,  thermal conductivity [W/m/K] for all soil & snow
              HeatCapacSoilSnow        => energy_soa%state%HeatCapacSoilSnow         ,& ! in,  heat capacity [J/m3/K] for all soil & snow
              HeatGroundTot            => energy_soa%flux%HeatGroundTot(soa_icol_)              ,& ! in,  total ground heat flux [W/m2] (+ to soil/snow)
              RadSwPenetrateGrd        => energy_soa%flux%RadSwPenetrateGrd          ,& ! in,  light penetrating through soil/snow water [W/m2]
              HeatFromSoilBot          => energy_soa%flux%HeatFromSoilBot(soa_icol_)             & ! out, energy influx from soil bottom [W/m2]
             )
! ----------------------------------------------------------------------

    ! initialization
    MatRight(:)         = 0.0
    MatLeft1(:)         = 0.0
    MatLeft2(:)         = 0.0
    MatLeft3(:)         = 0.0
    DepthSnowSoilInv(:) = 0.0
    HeatCapacPerArea(:) = 0.0
    TempGradDepth(:)    = 0.0
    EnergyExcess(:)     = 0.0

    ! compute gradient and flux of glacier/snow thermal diffusion
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       if ( LoopInd == (NumSnowLayerNeg+1) ) then
          HeatCapacPerArea(LoopInd) = - DepthSnowSoilLayer(soa_icol_, LoopInd) * HeatCapacSoilSnow(soa_icol_, LoopInd)
          DepthSnowSoilTmp          = - DepthSnowSoilLayer(soa_icol_, LoopInd+1)
          DepthSnowSoilInv(LoopInd) = 2.0 / DepthSnowSoilTmp
          TempGradDepth(LoopInd)    = 2.0 * (TemperatureSoilSnow(soa_icol_, LoopInd) - TemperatureSoilSnow(soa_icol_, LoopInd+1)) / DepthSnowSoilTmp
          EnergyExcess(LoopInd)     = ThermConductSoilSnow(soa_icol_, LoopInd) * TempGradDepth(LoopInd) - &
                                      HeatGroundTot - RadSwPenetrateGrd(soa_icol_, LoopInd)
       elseif ( LoopInd < NumSoilLayer ) then
          HeatCapacPerArea(LoopInd) = (DepthSnowSoilLayer(soa_icol_, LoopInd-1) - DepthSnowSoilLayer(soa_icol_, LoopInd)) * HeatCapacSoilSnow(soa_icol_, LoopInd)
          DepthSnowSoilTmp          = DepthSnowSoilLayer(soa_icol_, LoopInd-1) - DepthSnowSoilLayer(soa_icol_, LoopInd+1)
          DepthSnowSoilInv(LoopInd) = 2.0 / DepthSnowSoilTmp
          TempGradDepth(LoopInd)    = 2.0 * (TemperatureSoilSnow(soa_icol_, LoopInd) - TemperatureSoilSnow(soa_icol_, LoopInd+1)) / DepthSnowSoilTmp
          EnergyExcess(LoopInd)     = (ThermConductSoilSnow(soa_icol_, LoopInd)*TempGradDepth(LoopInd) - &
                                      ThermConductSoilSnow(soa_icol_, LoopInd-1)*TempGradDepth(LoopInd-1) ) - RadSwPenetrateGrd(soa_icol_, LoopInd)
       elseif ( LoopInd == NumSoilLayer ) then
          HeatCapacPerArea(LoopInd) = (DepthSnowSoilLayer(soa_icol_, LoopInd-1) - DepthSnowSoilLayer(soa_icol_, LoopInd)) * HeatCapacSoilSnow(soa_icol_, LoopInd)
          DepthSnowSoilTmp          =  DepthSnowSoilLayer(soa_icol_, LoopInd-1) - DepthSnowSoilLayer(soa_icol_, LoopInd)
          if ( OptSoilTemperatureBottom == 1 ) then
             HeatFromSoilBot        = 0.0
          endif
          if ( OptSoilTemperatureBottom == 2 ) then
             TempGradDepth(LoopInd) = (TemperatureSoilSnow(soa_icol_, LoopInd) - TemperatureSoilBottom) / &
                                      (0.5 * (DepthSnowSoilLayer(soa_icol_, LoopInd-1)+DepthSnowSoilLayer(soa_icol_, LoopInd)) - DepthSoilTempBotToSno)
             HeatFromSoilBot        = -ThermConductSoilSnow(soa_icol_, LoopInd) * TempGradDepth(LoopInd)
          endif
          EnergyExcess(LoopInd)     = (-HeatFromSoilBot - ThermConductSoilSnow(soa_icol_, LoopInd-1)*TempGradDepth(LoopInd-1)) - &
                                      RadSwPenetrateGrd(soa_icol_, LoopInd)
       endif
    enddo

    ! prepare the matrix coefficients for the tri-diagonal matrix
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       if ( LoopInd == (NumSnowLayerNeg+1) ) then
          MatLeft1(LoopInd)    = 0.0
          MatLeft3(LoopInd)    = - ThermConductSoilSnow(soa_icol_, LoopInd) * DepthSnowSoilInv(LoopInd) / HeatCapacPerArea(LoopInd)
          if ( (OptSnowSoilTempTime == 1) .or. (OptSnowSoilTempTime == 3) ) then
             MatLeft2(LoopInd) = - MatLeft3(LoopInd)
          endif
          if ( OptSnowSoilTempTime == 2 ) then
             MatLeft2(LoopInd) = - MatLeft3(LoopInd) + ThermConductSoilSnow(soa_icol_, LoopInd) / &
                                (0.5*DepthSnowSoilLayer(soa_icol_, LoopInd)*DepthSnowSoilLayer(soa_icol_, LoopInd)*HeatCapacSoilSnow(soa_icol_, LoopInd))
          endif
       elseif ( LoopInd < NumSoilLayer ) then
          MatLeft1(LoopInd)    = - ThermConductSoilSnow(soa_icol_, LoopInd-1) * DepthSnowSoilInv(LoopInd-1) / HeatCapacPerArea(LoopInd)
          MatLeft3(LoopInd)    = - ThermConductSoilSnow(soa_icol_, LoopInd  ) * DepthSnowSoilInv(LoopInd  ) / HeatCapacPerArea(LoopInd)
          MatLeft2(LoopInd)    = - (MatLeft1(LoopInd) + MatLeft3 (LoopInd))
       elseif ( LoopInd == NumSoilLayer ) then
          MatLeft1(LoopInd)    = - ThermConductSoilSnow(soa_icol_, LoopInd-1) * DepthSnowSoilInv(LoopInd-1) / HeatCapacPerArea(LoopInd)
          MatLeft3(LoopInd)    = 0.0
          MatLeft2(LoopInd)    = - (MatLeft1(LoopInd) + MatLeft3(LoopInd))
       endif
          MatRight(LoopInd)    = EnergyExcess(LoopInd) / (-HeatCapacPerArea(LoopInd))
    enddo


    end associate

  end subroutine GlacierThermalDiffusion

end module NoahmpGpuGlacierThermalDiffusionMod
