module NoahmpGpuShallowWaterTableMmfMod

!!! Diagnoses water table depth and computes recharge when the water table is 
!!! within the resolved soil layers, according to the Miguez-Macho&Fan scheme

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine ShallowWaterTableMMF(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: SHALLOWWATERTABLE
! Original code: Miguez-Macho&Fan (Miguez-Macho et al 2007, Fan et al 2007)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd                            ! do-loop index
    integer                          :: IndAbvWatTbl                       ! layer index above water table layer
    integer                          :: IndWatTbl                          ! layer index where the water table layer is
    real(kind=kind_noahmp)           :: WatTblDepthOld                     ! old water table depth
    real(kind=kind_noahmp)           :: ThicknessUpLy                      ! upper layer thickness
    real(kind=kind_noahmp)           :: SoilMoistDeep                      ! deep layer soil moisture
    real(kind=kind_noahmp), dimension(0:4) :: DepthSoilLayer0   ! temporary soil depth
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,    number of soil layers
              SoilTimeStep           => config_soa%domain%SoilTimeStep(soa_icol_)           ,& ! in,    noahmp soil timestep [s]
              DepthSoilLayer         => config_soa%domain%DepthSoilLayer         ,& ! in,    depth of soil layer-bottom [m]
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,    thickness of snow/soil layers [m]
              SoilMoistureEqui       => water_soa%state%SoilMoistureEqui         ,& ! in,    equilibrium soil water  content [m3/m3]
              SoilMoistureSat        => water_soa%param%SoilMoistureSat          ,& ! in,    saturated value of soil moisture [m3/m3]
              SoilMatPotentialSat    => water_soa%param%SoilMatPotentialSat      ,& ! in,    saturated soil matric potential [m]
              SoilExpCoeffB          => water_soa%param%SoilExpCoeffB            ,& ! in,    soil B parameter
              SoilMoisture           => water_soa%state%SoilMoisture             ,& ! inout, total soil water content [m3/m3]
              WaterTableDepth        => water_soa%state%WaterTableDepth(soa_icol_)          ,& ! inout, water table depth [m]
              SoilMoistureToWT       => water_soa%state%SoilMoistureToWT(soa_icol_)         ,& ! inout, soil moisture between bottom of soil & water table
              DrainSoilBot           => water_soa%flux%DrainSoilBot(soa_icol_)              ,& ! inout, soil bottom drainage [m/s]
              RechargeGwShallowWT    => water_soa%state%RechargeGwShallowWT(soa_icol_)       & ! out,   groundwater recharge (net vertical flux across water table), positive up
             )
! ----------------------------------------------------------------------

    ! initialization
    DepthSoilLayer0(1:NumSoilLayer) = DepthSoilLayer(soa_icol_, 1:NumSoilLayer)
    DepthSoilLayer0(0)              = 0.0

    ! find the layer where the water table is
    do LoopInd = NumSoilLayer, 1, -1
       if ( (WaterTableDepth+1.0e-6) < DepthSoilLayer0(LoopInd) ) exit
    enddo
    IndAbvWatTbl = LoopInd

    IndWatTbl    = IndAbvWatTbl + 1          ! layer where the water table is
    if ( IndWatTbl <= NumSoilLayer ) then    ! water table depth in the resolved layers
       WatTblDepthOld = WaterTableDepth
       if ( SoilMoisture(soa_icol_, IndWatTbl) > SoilMoistureEqui(soa_icol_, IndWatTbl) ) then
          if ( SoilMoisture(soa_icol_, IndWatTbl) == SoilMoistureSat(soa_icol_, IndWatTbl) ) then ! wtd went to the layer above
             WaterTableDepth     = DepthSoilLayer0(IndAbvWatTbl)
             RechargeGwShallowWT = -(WatTblDepthOld - WaterTableDepth) * &
                                   (SoilMoistureSat(soa_icol_, IndWatTbl) - SoilMoistureEqui(soa_icol_, IndWatTbl))
             IndAbvWatTbl        = IndAbvWatTbl-1
             IndWatTbl           = IndWatTbl-1
             if ( IndWatTbl >= 1 ) then
                if ( SoilMoisture(soa_icol_, IndWatTbl) > SoilMoistureEqui(soa_icol_, IndWatTbl) ) then
                   WatTblDepthOld      = WaterTableDepth
                   WaterTableDepth     = min((SoilMoisture(soa_icol_, IndWatTbl)*ThicknessSnowSoilLayer(soa_icol_, IndWatTbl) - &
                                              SoilMoistureEqui(soa_icol_, IndWatTbl)*DepthSoilLayer0(IndAbvWatTbl) + &
                                              SoilMoistureSat(soa_icol_, IndWatTbl)*DepthSoilLayer0(IndWatTbl)) /    &
                                             (SoilMoistureSat(soa_icol_, IndWatTbl)-SoilMoistureEqui(soa_icol_, IndWatTbl)),    &
                                             DepthSoilLayer0(IndAbvWatTbl) )
                   RechargeGwShallowWT = RechargeGwShallowWT - (WatTblDepthOld-WaterTableDepth) * &
                                         (SoilMoistureSat(soa_icol_, IndWatTbl)-SoilMoistureEqui(soa_icol_, IndWatTbl))
                endif
             endif
          else  ! water table depth stays in the layer
             WaterTableDepth = min((SoilMoisture(soa_icol_, IndWatTbl)*ThicknessSnowSoilLayer(soa_icol_, IndWatTbl) - &
                                    SoilMoistureEqui(soa_icol_, IndWatTbl)*DepthSoilLayer0(IndAbvWatTbl) + &
                                    SoilMoistureSat(soa_icol_, IndWatTbl)*DepthSoilLayer0(IndWatTbl) ) /   &
                                   (SoilMoistureSat(soa_icol_, IndWatTbl)-SoilMoistureEqui(soa_icol_, IndWatTbl)),    &
                                   DepthSoilLayer0(IndAbvWatTbl))
             RechargeGwShallowWT = -(WatTblDepthOld-WaterTableDepth) * &
                                    (SoilMoistureSat(soa_icol_, IndWatTbl) - SoilMoistureEqui(soa_icol_, IndWatTbl))
          endif
       else   ! water table depth has gone down to the layer below
          WaterTableDepth     = DepthSoilLayer0(IndWatTbl)
          RechargeGwShallowWT = -(WatTblDepthOld-WaterTableDepth) * &
                                 (SoilMoistureSat(soa_icol_, IndWatTbl) - SoilMoistureEqui(soa_icol_, IndWatTbl))
          IndWatTbl           = IndWatTbl + 1
          IndAbvWatTbl        = IndAbvWatTbl + 1
          ! water table depth crossed to the layer below. Now adjust it there
          if ( IndWatTbl <= NumSoilLayer ) then
             WatTblDepthOld = WaterTableDepth
             if ( SoilMoisture(soa_icol_, IndWatTbl) > SoilMoistureEqui(soa_icol_, IndWatTbl) ) then
                WaterTableDepth  = min((SoilMoisture(soa_icol_, IndWatTbl)*ThicknessSnowSoilLayer(soa_icol_, IndWatTbl) - &
                                        SoilMoistureEqui(soa_icol_, IndWatTbl)*DepthSoilLayer0(IndAbvWatTbl) + &
                                        SoilMoistureSat(soa_icol_, IndWatTbl)*DepthSoilLayer0(IndWatTbl) ) /   &
                                       (SoilMoistureSat(soa_icol_, IndWatTbl)-SoilMoistureEqui(soa_icol_, IndWatTbl)),    &
                                       DepthSoilLayer0(IndAbvWatTbl))
             else
                WaterTableDepth  = DepthSoilLayer0(IndWatTbl)
             endif
             RechargeGwShallowWT = RechargeGwShallowWT - (WatTblDepthOld-WaterTableDepth) *         &
                                   (SoilMoistureSat(soa_icol_, IndWatTbl) - SoilMoistureEqui(soa_icol_, IndWatTbl))
          else
             WatTblDepthOld      = WaterTableDepth
             ! restore smoi to equilibrium value with water from the ficticious layer below
             ! SoilMoistureToWT  = SoilMoistureToWT - (SoilMoistureEqui(soa_icol_, NumSoilLayer)-SoilMoisture(soa_icol_, NumSoilLayer))
             ! DrainSoilBot      = DrainSoilBot - 1000 * &
             !                     (SoilMoistureEqui(soa_icol_, NumSoilLayer) - SoilMoisture(soa_icol_, NumSoilLayer)) * &
             !                     ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer) / SoilTimeStep
             ! SoilMoisture(soa_icol_, NumSoilLayer) = SoilMoistureEqui(soa_icol_, NumSoilLayer)

             ! adjust water table depth in the ficticious layer below
             SoilMoistDeep       = SoilMoistureSat(soa_icol_, NumSoilLayer) * (-SoilMatPotentialSat(soa_icol_, NumSoilLayer) /          &
                                   (-SoilMatPotentialSat(soa_icol_, NumSoilLayer) - ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer)))** &
                                   (1.0/SoilExpCoeffB(soa_icol_, NumSoilLayer))
             WaterTableDepth     = min((SoilMoistureToWT * ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer) -                 &
                                        SoilMoistDeep * DepthSoilLayer0(NumSoilLayer) +                           &
                                        SoilMoistureSat(soa_icol_, NumSoilLayer) * (DepthSoilLayer0(NumSoilLayer) -          &
                                        ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer))) /                                  &
                                       (SoilMoistureSat(soa_icol_, NumSoilLayer)-SoilMoistDeep), DepthSoilLayer0(NumSoilLayer))
             RechargeGwShallowWT = RechargeGwShallowWT - (WatTblDepthOld-WaterTableDepth) *                       &
                                   (SoilMoistureSat(soa_icol_, NumSoilLayer) - SoilMoistDeep)
          endif
       endif
    else if ( WaterTableDepth >= (DepthSoilLayer0(NumSoilLayer)-ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer)) ) then
    ! if water table depth was already below the bottom of the resolved soil crust
       WatTblDepthOld = WaterTableDepth
       SoilMoistDeep  = SoilMoistureSat(soa_icol_, NumSoilLayer) * (-SoilMatPotentialSat(soa_icol_, NumSoilLayer) /                     &
                        (-SoilMatPotentialSat(soa_icol_, NumSoilLayer) - ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer)))**            &
                        (1.0/SoilExpCoeffB(soa_icol_, NumSoilLayer))
       if ( SoilMoistureToWT > SoilMoistDeep ) then
          WaterTableDepth = min((SoilMoistureToWT * ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer) -                        &
                                 SoilMoistDeep * DepthSoilLayer0(NumSoilLayer) +                                  &
                                 SoilMoistureSat(soa_icol_, NumSoilLayer) * (DepthSoilLayer0(NumSoilLayer) -                 &
                                 ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer))) /                                         &
                                (SoilMoistureSat(soa_icol_, NumSoilLayer)-SoilMoistDeep), DepthSoilLayer0(NumSoilLayer))
          RechargeGwShallowWT = -(WatTblDepthOld-WaterTableDepth) * (SoilMoistureSat(soa_icol_, NumSoilLayer)-SoilMoistDeep)
       else
          RechargeGwShallowWT = -(WatTblDepthOld - (DepthSoilLayer0(NumSoilLayer)-ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer))) * &
                                 (SoilMoistureSat(soa_icol_, NumSoilLayer) - SoilMoistDeep)
          WatTblDepthOld      = DepthSoilLayer0(NumSoilLayer) - ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer)
          ! and now even further down
          ThicknessUpLy       = (SoilMoistDeep - SoilMoistureToWT) * ThicknessSnowSoilLayer(soa_icol_, NumSoilLayer) /       &
                                (SoilMoistureSat(soa_icol_, NumSoilLayer) - SoilMoistDeep)
          WaterTableDepth     = WatTblDepthOld - ThicknessUpLy
          RechargeGwShallowWT = RechargeGwShallowWT - (SoilMoistureSat(soa_icol_, NumSoilLayer)-SoilMoistDeep) * ThicknessUpLy
          SoilMoistureToWT    = SoilMoistDeep
       endif
    endif

    if ( (IndAbvWatTbl < NumSoilLayer) .and. (IndAbvWatTbl > 0) ) then
       SoilMoistureToWT = SoilMoistureSat(soa_icol_, IndAbvWatTbl)
    else if ( (IndAbvWatTbl < NumSoilLayer) .and. (IndAbvWatTbl <= 0) ) then
       SoilMoistureToWT = SoilMoistureSat(soa_icol_, 1)
    endif


    end associate

  end subroutine ShallowWaterTableMMF

end module NoahmpGpuShallowWaterTableMmfMod
