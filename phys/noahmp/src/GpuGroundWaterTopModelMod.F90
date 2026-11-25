module NoahmpGpuGroundWaterTopModelMod

!!! Compute groundwater flow and subsurface runoff based on TOPMODEL (Niu et al., 2007)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine GroundWaterTopModel(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: GROUNDWATER
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                :: LoopInd                                        ! loop index
    integer                :: IndUnsatSoil                                   ! layer index of the first unsaturated layer
    real(kind=8)           :: SatDegUnsatSoil                                ! degree of saturation of IndUnsatSoil layer
    real(kind=kind_noahmp) :: SoilMatPotFrz                                  ! soil matric potential (frozen effects) [mm]
    real(kind=kind_noahmp) :: AquiferWatConduct                              ! aquifer hydraulic conductivity [mm/s]
    real(kind=kind_noahmp) :: WaterHeadTbl                                   ! water head at water table [mm]
    real(kind=kind_noahmp) :: WaterHead                                      ! water head at layer above water table [mm]
    real(kind=kind_noahmp) :: WaterFillPore                                  ! water used to fill air pore [mm]
    real(kind=kind_noahmp) :: WatConductAcc                                  ! sum of SoilWatConductTmp*ThicknessSoil
    real(kind=kind_noahmp) :: SoilMoistureMin                                ! minimum soil moisture [m3/m3]
    real(kind=kind_noahmp) :: WaterExcessSat                                 ! excessive water above saturation [mm]
    real(kind=kind_noahmp), dimension(1:4) :: ThicknessSoil       ! layer thickness [mm]
    real(kind=kind_noahmp), dimension(1:4) :: DepthSoilMid        ! node depth [m]
    real(kind=kind_noahmp), dimension(1:4) :: SoilLiqTmp          ! liquid water mass [kg/m2 or mm]
    real(kind=kind_noahmp), dimension(1:4) :: SoilEffPorosity     ! soil effective porosity
    real(kind=kind_noahmp), dimension(1:4) :: SoilWatConductTmp   ! hydraulic conductivity [mm/s]
    real(kind=kind_noahmp), dimension(1:4) :: SoilMoisture        ! total soil water  content [m3/m3]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                     &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)         ,& ! in,    number of soil layers
              SoilTimeStep           => config_soa%domain%SoilTimeStep(soa_icol_)         ,& ! in,    noahmp soil timestep [s]
              DepthSoilLayer         => config_soa%domain%DepthSoilLayer       ,& ! in,    depth of soil layer-bottom [m]
              SoilImpervFracMax      => water_soa%state%SoilImpervFracMax(soa_icol_)      ,& ! in,    maximum soil imperviousness fraction
              SoilIce                => water_soa%state%SoilIce                ,& ! in,    soil ice content [m3/m3]
              SoilWatConductivity    => water_soa%state%SoilWatConductivity    ,& ! in,    soil hydraulic conductivity [m/s]
              SoilMoistureSat        => water_soa%param%SoilMoistureSat        ,& ! in,    saturated value of soil moisture [m3/m3]
              GridTopoIndex          => water_soa%param%GridTopoIndex(soa_icol_)          ,& ! in,    gridcell mean topgraphic index (global mean)
              SoilMatPotentialSat    => water_soa%param%SoilMatPotentialSat    ,& ! in,    saturated soil matric potential
              SoilExpCoeffB          => water_soa%param%SoilExpCoeffB          ,& ! in,    soil B parameter
              SpecYieldGw            => water_soa%param%SpecYieldGw(soa_icol_)            ,& ! in,    specific yield [-], default:0.2
              MicroPoreContent       => water_soa%param%MicroPoreContent(soa_icol_)       ,& ! in,    microprore content (0.0-1.0), default:0.2
              SoilWatConductivitySat => water_soa%param%SoilWatConductivitySat ,& ! in,    saturated soil hydraulic conductivity [m/s]
              SoilLiqWater           => water_soa%state%SoilLiqWater           ,& ! inout, soil water content [m3/m3]
              WaterTableDepth        => water_soa%state%WaterTableDepth(soa_icol_)        ,& ! inout, water table depth [m]
              WaterStorageAquifer    => water_soa%state%WaterStorageAquifer(soa_icol_)    ,& ! inout, water storage in aquifer [mm]
              WaterStorageSoilAqf    => water_soa%state%WaterStorageSoilAqf(soa_icol_)    ,& ! inout, water storage in aquifer + saturated soil [mm]
              RunoffDecayFac         => water_soa%param%RunoffDecayFac(soa_icol_)         ,& ! inout, runoff decay factor (1/m)
              BaseflowCoeff          => water_soa%param%BaseflowCoeff(soa_icol_)          ,& ! inout, baseflow coefficient [mm/s]
              RechargeGw             => water_soa%flux%RechargeGw(soa_icol_)              ,& ! out,   groundwater recharge rate [mm/s]
              DischargeGw            => water_soa%flux%DischargeGw(soa_icol_)              & ! out,   groundwater discharge rate [mm/s]
             )
! ----------------------------------------------------------------------

    ! initialization
    DepthSoilMid      = 0.0
    ThicknessSoil     = 0.0
    SoilLiqTmp        = 0.0
    SoilEffPorosity   = 0.0
    SoilWatConductTmp = 0.0
    SoilMoisture      = 0.0
    DischargeGw       = 0.0
    RechargeGw        = 0.0

    ! Derive layer-bottom depth in [mm]; KWM:Derive layer thickness in mm
    ThicknessSoil(1) = -DepthSoilLayer(soa_icol_, 1) * 1.0e3
    do LoopInd = 2, NumSoilLayer
       ThicknessSoil(LoopInd) = 1.0e3 * (DepthSoilLayer(soa_icol_, LoopInd-1) - DepthSoilLayer(soa_icol_, LoopInd))
    enddo

    ! Derive node (middle) depth in [m]; KWM: Positive number, depth below ground surface in m
    DepthSoilMid(1) = -DepthSoilLayer(soa_icol_, 1) / 2.0
    do LoopInd = 2, NumSoilLayer
       DepthSoilMid(LoopInd) = -DepthSoilLayer(soa_icol_, LoopInd-1) + &
                               0.5 * (DepthSoilLayer(soa_icol_, LoopInd-1) - DepthSoilLayer(soa_icol_, LoopInd))
    enddo

    ! Convert volumetric soil moisture to mass
    do LoopInd = 1, NumSoilLayer
       SoilMoisture(LoopInd)      = SoilLiqWater(soa_icol_, LoopInd) + SoilIce(soa_icol_, LoopInd)
       SoilLiqTmp(LoopInd)        = SoilLiqWater(soa_icol_, LoopInd) * ThicknessSoil(LoopInd)
       SoilEffPorosity(LoopInd)   = max(0.01, SoilMoistureSat(soa_icol_, LoopInd)-SoilIce(soa_icol_, LoopInd))
       SoilWatConductTmp(LoopInd) = 1.0e3 * SoilWatConductivity(soa_icol_, LoopInd)
    enddo

    ! The layer index of the first unsaturated layer (the layer right above the water table)
    IndUnsatSoil = NumSoilLayer
    do LoopInd = 2, NumSoilLayer
       if ( WaterTableDepth <= -DepthSoilLayer(soa_icol_, LoopInd) ) then
          IndUnsatSoil = LoopInd - 1
          exit
       endif
    enddo

    ! Groundwater discharge [mm/s]
    !RunoffDecayFac    = 6.0
    !BaseflowCoeff     = 5.0
    !DischargeGw       = (1.0 - SoilImpervFracMax) * BaseflowCoeff * &
    !                    exp(-GridTopoIndex) * exp(-RunoffDecayFac * (WaterTableDepth-2.0))
    ! Update from GY Niu 2022
    RunoffDecayFac    = SoilExpCoeffB(soa_icol_, IndUnsatSoil) / 3.0
    BaseflowCoeff     = SoilWatConductTmp(IndUnsatSoil) * 1.0e3 * exp(3.0)  ! [mm/s]
    DischargeGw       = (1.0 - SoilImpervFracMax) * BaseflowCoeff * exp(-GridTopoIndex) * &
                        exp(-RunoffDecayFac * WaterTableDepth)

    ! Matric potential at the layer above the water table
    SatDegUnsatSoil   = min(1.0, SoilMoisture(IndUnsatSoil)/SoilMoistureSat(soa_icol_, IndUnsatSoil))
    SatDegUnsatSoil   = max(SatDegUnsatSoil, real(0.01,kind=8))
    if (SatDegUnsatSoil < 0.01) SatDegUnsatSoil = 0.01  ! avoid max() function leakage above for SatDegUnsatSoil less than but very close to 0.01
    SoilMatPotFrz     = -SoilMatPotentialSat(soa_icol_, IndUnsatSoil) * 1000.0 * &
                        SatDegUnsatSoil**(-SoilExpCoeffB(soa_icol_, IndUnsatSoil))   ! m -> mm
    SoilMatPotFrz     = max(-120000.0, MicroPoreContent*SoilMatPotFrz)

    ! Recharge rate qin to groundwater
    !AquiferWatConduct = SoilWatConductTmp(IndUnsatSoil)
    AquiferWatConduct = 2.0 * (SoilWatConductTmp(IndUnsatSoil) * SoilWatConductivitySat(soa_icol_, IndUnsatSoil)*1.0e3) / &
                        (SoilWatConductTmp(IndUnsatSoil) + SoilWatConductivitySat(soa_icol_, IndUnsatSoil)*1.0e3)  ! harmonic average, GY Niu's update 2022
    WaterHeadTbl      = -WaterTableDepth * 1.0e3                 !(mm)
    WaterHead         = SoilMatPotFrz - DepthSoilMid(IndUnsatSoil) * 1.0e3   !(mm)
    RechargeGw        = -AquiferWatConduct * (WaterHeadTbl - WaterHead) / &
                        ((WaterTableDepth-DepthSoilMid(IndUnsatSoil)) * 1.0e3)
    RechargeGw        = max(-10.0/SoilTimeStep, min(10.0/SoilTimeStep, RechargeGw))

    ! Water storage in the aquifer + saturated soil
    WaterStorageSoilAqf = WaterStorageSoilAqf + (RechargeGw - DischargeGw) * SoilTimeStep     !(mm)
    if ( IndUnsatSoil == NumSoilLayer ) then
       WaterStorageAquifer      = WaterStorageAquifer + (RechargeGw - DischargeGw) * SoilTimeStep     !(mm)
       WaterStorageSoilAqf      = WaterStorageAquifer
       WaterTableDepth          = (-DepthSoilLayer(soa_icol_, NumSoilLayer) + 25.0) - &
                                  WaterStorageAquifer / 1000.0 / SpecYieldGw      !(m)
       SoilLiqTmp(NumSoilLayer) = SoilLiqTmp(NumSoilLayer) - RechargeGw * SoilTimeStep        ! [mm]
       SoilLiqTmp(NumSoilLayer) = SoilLiqTmp(NumSoilLayer) + max(0.0, (WaterStorageAquifer-5000.0))
       WaterStorageAquifer      = min(WaterStorageAquifer, 5000.0)
    else
       if ( IndUnsatSoil == NumSoilLayer-1 ) then
          WaterTableDepth = -DepthSoilLayer(soa_icol_, NumSoilLayer) - (WaterStorageSoilAqf - SpecYieldGw*1000.0*25.0) / &
                                                            (SoilEffPorosity(NumSoilLayer)) / 1000.0
       else
          WaterFillPore   = 0.0   ! water used to fill soil air pores
          do LoopInd = IndUnsatSoil+2, NumSoilLayer
             WaterFillPore = WaterFillPore + SoilEffPorosity(LoopInd) * ThicknessSoil(LoopInd)
          enddo
          WaterTableDepth  = -DepthSoilLayer(soa_icol_, IndUnsatSoil+1) - (WaterStorageSoilAqf - SpecYieldGw*1000.0*25.0 - &
                                                                WaterFillPore) / (SoilEffPorosity(IndUnsatSoil+1)) / 1000.0
       endif
       WatConductAcc = 0.0
       do LoopInd = 1, NumSoilLayer
          WatConductAcc = WatConductAcc + SoilWatConductTmp(LoopInd) * ThicknessSoil(LoopInd)
       enddo
       do LoopInd = 1, NumSoilLayer           ! Removing subsurface runoff
          SoilLiqTmp(LoopInd) = SoilLiqTmp(LoopInd) - DischargeGw * SoilTimeStep * &
                                                      SoilWatConductTmp(LoopInd) * ThicknessSoil(LoopInd) / WatConductAcc
       enddo
    endif
    WaterTableDepth = max(1.5, WaterTableDepth)

    ! Limit SoilLiqTmp to be greater than or equal to SoilMoistureMin
    ! Get water needed to bring SoilLiqTmp equal SoilMoistureMin from lower layer.
    SoilMoistureMin = 0.01
    do LoopInd = 1, NumSoilLayer-1
       if ( SoilLiqTmp(LoopInd) < 0.0 ) then
          WaterExcessSat = SoilMoistureMin - SoilLiqTmp(LoopInd)
       else
          WaterExcessSat = 0.0
       endif
       SoilLiqTmp(LoopInd  ) = SoilLiqTmp(LoopInd  ) + WaterExcessSat
       SoilLiqTmp(LoopInd+1) = SoilLiqTmp(LoopInd+1) - WaterExcessSat
    enddo
    LoopInd = NumSoilLayer
    if ( SoilLiqTmp(LoopInd) < SoilMoistureMin ) then
       WaterExcessSat   = SoilMoistureMin - SoilLiqTmp(LoopInd)
    else
       WaterExcessSat   = 0.0
    endif
    SoilLiqTmp(LoopInd) = SoilLiqTmp(LoopInd) + WaterExcessSat
    WaterStorageAquifer = WaterStorageAquifer - WaterExcessSat
    WaterStorageSoilAqf = WaterStorageSoilAqf - WaterExcessSat

    ! update soil moisture
    do LoopInd = 1, NumSoilLayer
        SoilLiqWater(soa_icol_, LoopInd) = SoilLiqTmp(LoopInd) / ThicknessSoil(LoopInd)
    enddo


    end associate

  end subroutine GroundWaterTopModel

end module NoahmpGpuGroundWaterTopModelMod
