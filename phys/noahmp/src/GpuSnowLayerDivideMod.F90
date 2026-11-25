module NoahmpGpuSnowLayerDivideMod

!!! Snowpack layer division process
!!! Update snow ice, snow water, snow thickness, snow temperature

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSnowLayerWaterComboMod, only: SnowLayerWaterCombo
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SnowLayerDivide(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: DIVIDE
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd                              ! snow layer loop index
    integer                          :: NumSnowLayerTmp                      ! number of snow layer top to bottom
    real(kind=kind_noahmp)           :: SnowThickCombTmp                     ! thickness of the combined [m]
    real(kind=kind_noahmp)           :: SnowIceExtra                         ! extra snow ice to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: SnowLiqExtra                         ! extra snow liquid water to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: SnowFracExtra                        ! fraction of extra snow to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: SnowTempGrad                         ! temperature gradient between two snow layers
    real(kind=kind_noahmp)           :: MassBChydrophoExtra                  ! extra mass of hydrophobic BC in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: MassBChydrophiExtra                  ! extra mass of hydrophillic BC in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: MassOChydrophoExtra                  ! extra mass of hydrophobic OC in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: MassOChydrophiExtra                  ! extra mass of hydrophillic OC in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: MassDust1Extra                       ! extra mass of dust species 1 in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: MassDust2Extra                       ! extra mass of dust species 2 in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: MassDust3Extra                       ! extra mass of dust species 3 in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: MassDust4Extra                       ! extra mass of dust species 4 in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp)           :: MassDust5Extra                       ! extra mass of dust species 5 in snow [kg m-2] to be divided compared to allowed layer thickness
    real(kind=kind_noahmp), dimension(1:3) :: SnowThickTmp ! snow layer thickness [m]
    real(kind=kind_noahmp), dimension(1:3) :: SnowIceTmp ! partial volume of ice [m3/m3]
    real(kind=kind_noahmp), dimension(1:3) :: SnowLiqTmp ! partial volume of liquid water [m3/m3]
    real(kind=kind_noahmp), dimension(1:3) :: TemperatureSnowTmp ! node temperature [K]
    real(kind=kind_noahmp), dimension(1:3) :: MassBChydrophoTmp ! mass of hydrophobic Black Carbon in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: MassBChydrophiTmp ! mass of hydrophillic Black Carbon in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: MassOChydrophoTmp ! mass of hydrophobic Organic Carbon in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: MassOChydrophiTmp ! mass of hydrophillic Organic Carbon in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: MassDust1Tmp ! mass of dust species 1 in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: MassDust2Tmp ! mass of dust species 2 in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: MassDust3Tmp ! mass of dust species 3 in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: MassDust4Tmp ! mass of dust species 4 in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: MassDust5Tmp ! mass of dust species 5 in snow [kg m-2]
    real(kind=kind_noahmp), dimension(1:3) :: SnowRadiusTmp ! effective grain radius [microns, m-6]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              OptSnowAlbedo          => config_soa%nmlist%OptSnowAlbedo(soa_icol_)          ,& ! in,    options for ground snow surface albedo
              NumSnowLayerMax        => config_soa%domain%NumSnowLayerMax(soa_icol_)        ,& ! in,    maximum number of snow layers
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! inout, actual number of snow layers (negative)
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! inout, thickness of snow/soil layers [m]
              TemperatureSoilSnow    => energy_soa%state%TemperatureSoilSnow     ,& ! inout, snow and soil layer temperature [K]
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
              SnowRadius             => water_soa%state%SnowRadius                & ! inout, effective grain radius [microns, m-6]
             )
! ----------------------------------------------------------------------

    ! initialization

    if ( OptSnowAlbedo == 3 ) then
    endif

    SnowIceTmp        (:) = 0.0
    SnowLiqTmp        (:) = 0.0
    TemperatureSnowTmp(:) = 0.0
    SnowThickTmp      (:) = 0.0

    if ( OptSnowAlbedo == 3 ) then
       MassBChydrophoTmp(:) = 0.0
       MassBChydrophiTmp(:) = 0.0
       MassOChydrophoTmp(:) = 0.0
       MassOChydrophiTmp(:) = 0.0
       MassDust1Tmp     (:) = 0.0
       MassDust2Tmp     (:) = 0.0
       MassDust3Tmp     (:) = 0.0
       MassDust4Tmp     (:) = 0.0
       MassDust5Tmp     (:) = 0.0
       SnowRadiusTmp    (:) = 0.0
    endif

    do LoopInd = 1, NumSnowLayerMax
       if ( LoopInd <= abs(NumSnowLayerNeg) ) then
          SnowThickTmp(LoopInd)       = ThicknessSnowSoilLayer(soa_icol_, LoopInd+NumSnowLayerNeg)
          SnowIceTmp(LoopInd)         = SnowIce(soa_icol_, LoopInd+NumSnowLayerNeg)
          SnowLiqTmp(LoopInd)         = SnowLiqWater(soa_icol_, LoopInd+NumSnowLayerNeg)
          TemperatureSnowTmp(LoopInd) = TemperatureSoilSnow(soa_icol_, LoopInd+NumSnowLayerNeg)

          if ( OptSnowAlbedo == 3 ) then
             MassBChydrophoTmp(LoopInd) = MassBChydropho(soa_icol_, LoopInd+NumSnowLayerNeg)
             MassBChydrophiTmp(LoopInd) = MassBChydrophi(soa_icol_, LoopInd+NumSnowLayerNeg)
             MassOChydrophoTmp(LoopInd) = MassOChydropho(soa_icol_, LoopInd+NumSnowLayerNeg)
             MassOChydrophiTmp(LoopInd) = MassOChydrophi(soa_icol_, LoopInd+NumSnowLayerNeg)
             MassDust1Tmp(LoopInd)      = MassDust1(soa_icol_, LoopInd+NumSnowLayerNeg)
             MassDust2Tmp(LoopInd)      = MassDust2(soa_icol_, LoopInd+NumSnowLayerNeg)
             MassDust3Tmp(LoopInd)      = MassDust3(soa_icol_, LoopInd+NumSnowLayerNeg)
             MassDust4Tmp(LoopInd)      = MassDust4(soa_icol_, LoopInd+NumSnowLayerNeg)
             MassDust5Tmp(LoopInd)      = MassDust5(soa_icol_, LoopInd+NumSnowLayerNeg)
             SnowRadiusTmp(LoopInd)     = SnowRadius(soa_icol_, LoopInd+NumSnowLayerNeg)
          endif
       endif
    enddo

    ! start snow layer division
    NumSnowLayerTmp = abs(NumSnowLayerNeg)

    if ( NumSnowLayerTmp == 1 ) then
       ! Specify a new snow layer
       if ( SnowThickTmp(1) > 0.05 ) then
          NumSnowLayerTmp       = 2
          SnowThickTmp(1)       = SnowThickTmp(1)/2.0
          SnowIceTmp(1)         = SnowIceTmp(1)/2.0
          SnowLiqTmp(1)         = SnowLiqTmp(1)/2.0
          SnowThickTmp(2)       = SnowThickTmp(1)
          SnowIceTmp(2)         = SnowIceTmp(1)
          SnowLiqTmp(2)         = SnowLiqTmp(1)
          TemperatureSnowTmp(2) = TemperatureSnowTmp(1)
         
          if ( OptSnowAlbedo == 3 ) then
             MassBChydrophoTmp(1) = MassBChydrophoTmp(1)/2.0
             MassBChydrophoTmp(2) = MassBChydrophoTmp(1)
             MassBChydrophiTmp(1) = MassBChydrophiTmp(1)/2.0
             MassBChydrophiTmp(2) = MassBChydrophiTmp(1)
             MassOChydrophoTmp(1) = MassOChydrophoTmp(1)/2.0
             MassOChydrophoTmp(2) = MassOChydrophoTmp(1)
             MassOChydrophiTmp(1) = MassOChydrophiTmp(1)/2.0
             MassOChydrophiTmp(2) = MassOChydrophiTmp(1)
             MassDust1Tmp(1)      = MassDust1Tmp(1)/2.0
             MassDust1Tmp(2)      = MassDust1Tmp(1)
             MassDust2Tmp(1)      = MassDust2Tmp(1)/2.0
             MassDust2Tmp(2)      = MassDust2Tmp(1)
             MassDust3Tmp(1)      = MassDust3Tmp(1)/2.0
             MassDust3Tmp(2)      = MassDust3Tmp(1)
             MassDust4Tmp(1)      = MassDust4Tmp(1)/2.0
             MassDust4Tmp(2)      = MassDust4Tmp(1)
             MassDust5Tmp(1)      = MassDust5Tmp(1)/2.0
             MassDust5Tmp(2)      = MassDust5Tmp(1)
             SnowRadiusTmp(2)     = SnowRadiusTmp(1)
          endif
       endif
    endif

    if ( NumSnowLayerTmp > 1 ) then
       if ( SnowThickTmp(1) > 0.05 ) then     ! maximum allowed thickness (5cm) for top snow layer
          SnowThickCombTmp     = SnowThickTmp(1) - 0.05
          SnowFracExtra        = SnowThickCombTmp / SnowThickTmp(1)
          SnowIceExtra         = SnowFracExtra * SnowIceTmp(1)
          SnowLiqExtra         = SnowFracExtra * SnowLiqTmp(1)

          if ( OptSnowAlbedo == 3 ) then
             MassBChydrophoExtra = SnowFracExtra * MassBChydrophoTmp(1)
             MassBChydrophiExtra = SnowFracExtra * MassBChydrophiTmp(1)
             MassOChydrophoExtra = SnowFracExtra * MassOChydrophoTmp(1)
             MassOChydrophiExtra = SnowFracExtra * MassOChydrophiTmp(1)
             MassDust1Extra      = SnowFracExtra * MassDust1Tmp(1)
             MassDust2Extra      = SnowFracExtra * MassDust2Tmp(1)
             MassDust3Extra      = SnowFracExtra * MassDust3Tmp(1)
             MassDust4Extra      = SnowFracExtra * MassDust4Tmp(1)
             MassDust5Extra      = SnowFracExtra * MassDust5Tmp(1)
          endif

          SnowFracExtra        = 0.05 / SnowThickTmp(1)
          SnowIceTmp(1)        = SnowFracExtra * SnowIceTmp(1)
          SnowLiqTmp(1)        = SnowFracExtra * SnowLiqTmp(1)
          SnowThickTmp(1)      = 0.05

          if ( OptSnowAlbedo == 3 ) then
             MassBChydrophoTmp(1) = SnowFracExtra * MassBChydrophoTmp(1)
             MassBChydrophiTmp(1) = SnowFracExtra * MassBChydrophiTmp(1)
             MassOChydrophoTmp(1) = SnowFracExtra * MassOChydrophoTmp(1)
             MassOChydrophiTmp(1) = SnowFracExtra * MassOChydrophiTmp(1)
             MassDust1Tmp(1)      = SnowFracExtra * MassDust1Tmp(1)
             MassDust2Tmp(1)      = SnowFracExtra * MassDust2Tmp(1)
             MassDust3Tmp(1)      = SnowFracExtra * MassDust3Tmp(1)
             MassDust4Tmp(1)      = SnowFracExtra * MassDust4Tmp(1)
             MassDust5Tmp(1)      = SnowFracExtra * MassDust5Tmp(1)

             MassBChydrophoTmp(2) = MassBChydrophoTmp(2) + MassBChydrophoExtra
             MassBChydrophiTmp(2) = MassBChydrophiTmp(2) + MassBChydrophiExtra
             MassOChydrophoTmp(2) = MassOChydrophoTmp(2) + MassOChydrophoExtra
             MassOChydrophiTmp(2) = MassOChydrophiTmp(2) + MassOChydrophiExtra
             MassDust1Tmp(2)      = MassDust1Tmp(2) + MassDust1Extra 
             MassDust2Tmp(2)      = MassDust2Tmp(2) + MassDust2Extra
             MassDust3Tmp(2)      = MassDust3Tmp(2) + MassDust3Extra
             MassDust4Tmp(2)      = MassDust4Tmp(2) + MassDust4Extra
             MassDust5Tmp(2)      = MassDust5Tmp(2) + MassDust5Extra
             SnowRadiusTmp(2)     = (SnowRadiusTmp(2)*(SnowLiqTmp(2)+SnowIceTmp(2))+SnowRadiusTmp(1)*(SnowLiqExtra+SnowIceExtra)) / &
                                    (SnowLiqTmp(2) + SnowIceTmp(2) + SnowLiqExtra + SnowIceExtra) 
          endif

          ! update combined snow water & temperature
          call SnowLayerWaterCombo(SnowThickTmp(2), SnowLiqTmp(2), SnowIceTmp(2), TemperatureSnowTmp(2), &
                                   SnowThickCombTmp, SnowLiqExtra, SnowIceExtra, TemperatureSnowTmp(1))

          ! subdivide a new layer, maximum allowed thickness (20cm) for second snow layer
          if ( (NumSnowLayerTmp <= 2) .and. (SnowThickTmp(2) > 0.20) ) then  ! MB: change limit
         !if ( (NumSnowLayerTmp <= 2) .and. (SnowThickTmp(2) > 0.10) ) then
             NumSnowLayerTmp       = 3
             SnowTempGrad          = (TemperatureSnowTmp(1) - TemperatureSnowTmp(2)) / &
                                     ((SnowThickTmp(1)+SnowThickTmp(2)) / 2.0)
             SnowThickTmp(2)       = SnowThickTmp(2) / 2.0
             SnowIceTmp(2)         = SnowIceTmp(2) / 2.0
             SnowLiqTmp(2)         = SnowLiqTmp(2) / 2.0
             SnowThickTmp(3)       = SnowThickTmp(2)
             SnowIceTmp(3)         = SnowIceTmp(2)
             SnowLiqTmp(3)         = SnowLiqTmp(2)
             TemperatureSnowTmp(3) = TemperatureSnowTmp(2) - SnowTempGrad * SnowThickTmp(2) / 2.0
             if ( TemperatureSnowTmp(3) >= ConstFreezePoint ) then
                TemperatureSnowTmp(3) = TemperatureSnowTmp(2)
             else
                TemperatureSnowTmp(2) = TemperatureSnowTmp(2) + SnowTempGrad * SnowThickTmp(2) / 2.0
             endif

             if ( OptSnowAlbedo == 3 ) then
                MassBChydrophoTmp(2) = MassBChydrophoTmp(2) / 2.0
                MassBChydrophoTmp(3) = MassBChydrophoTmp(2)
                MassBChydrophiTmp(2) = MassBChydrophiTmp(2) / 2.0
                MassBChydrophiTmp(3) = MassBChydrophiTmp(2)
                MassOChydrophoTmp(2) = MassOChydrophoTmp(2) / 2.0
                MassOChydrophoTmp(3) = MassOChydrophoTmp(2)
                MassOChydrophiTmp(2) = MassOChydrophiTmp(2) / 2.0
                MassOChydrophiTmp(3) = MassOChydrophiTmp(2)
                MassDust1Tmp(2)      = MassDust1Tmp(2) / 2.0
                MassDust1Tmp(3)      = MassDust1Tmp(2)
                MassDust2Tmp(2)      = MassDust2Tmp(2) / 2.0
                MassDust2Tmp(3)      = MassDust2Tmp(2)
                MassDust3Tmp(2)      = MassDust3Tmp(2) / 2.0
                MassDust3Tmp(3)      = MassDust3Tmp(2)
                MassDust4Tmp(2)      = MassDust4Tmp(2) / 2.0
                MassDust4Tmp(3)      = MassDust4Tmp(2)
                MassDust5Tmp(2)      = MassDust5Tmp(2) / 2.0
                MassDust5Tmp(3)      = MassDust5Tmp(2)
                SnowRadiusTmp(3)     = SnowRadiusTmp(2)
             endif

          endif
       endif ! if(SnowThickTmp(1) > 0.05)
    endif  ! if (NumSnowLayerTmp > 1)

    if ( NumSnowLayerTmp > 2 ) then
       if ( SnowThickTmp(2) > 0.2 ) then
          SnowThickCombTmp = SnowThickTmp(2) - 0.2
          SnowFracExtra    = SnowThickCombTmp / SnowThickTmp(2)
          SnowIceExtra     = SnowFracExtra * SnowIceTmp(2)
          SnowLiqExtra     = SnowFracExtra * SnowLiqTmp(2)

          if ( OptSnowAlbedo == 3 ) then
             MassBChydrophoExtra = SnowFracExtra * MassBChydrophoTmp(2)
             MassBChydrophiExtra = SnowFracExtra * MassBChydrophiTmp(2)
             MassOChydrophoExtra = SnowFracExtra * MassOChydrophoTmp(2)
             MassOChydrophiExtra = SnowFracExtra * MassOChydrophiTmp(2)
             MassDust1Extra      = SnowFracExtra * MassDust1Tmp(2)
             MassDust2Extra      = SnowFracExtra * MassDust2Tmp(2)
             MassDust3Extra      = SnowFracExtra * MassDust3Tmp(2)
             MassDust4Extra      = SnowFracExtra * MassDust4Tmp(2)
             MassDust5Extra      = SnowFracExtra * MassDust5Tmp(2)
          endif

          SnowFracExtra    = 0.2 / SnowThickTmp(2)
          SnowIceTmp(2)    = SnowFracExtra * SnowIceTmp(2)
          SnowLiqTmp(2)    = SnowFracExtra * SnowLiqTmp(2)
          SnowThickTmp(2)  = 0.2

          if ( OptSnowAlbedo == 3 ) then
             MassBChydrophoTmp(2) = SnowFracExtra * MassBChydrophoTmp(2)
             MassBChydrophiTmp(2) = SnowFracExtra * MassBChydrophiTmp(2)
             MassOChydrophoTmp(2) = SnowFracExtra * MassOChydrophoTmp(2)
             MassOChydrophiTmp(2) = SnowFracExtra * MassOChydrophiTmp(2)
             MassDust1Tmp(2)      = SnowFracExtra * MassDust1Tmp(2)
             MassDust2Tmp(2)      = SnowFracExtra * MassDust2Tmp(2)
             MassDust3Tmp(2)      = SnowFracExtra * MassDust3Tmp(2)
             MassDust4Tmp(2)      = SnowFracExtra * MassDust4Tmp(2)
             MassDust5Tmp(2)      = SnowFracExtra * MassDust5Tmp(2)

             MassBChydrophoTmp(3) = MassBChydrophoTmp(3) + MassBChydrophoExtra
             MassBChydrophiTmp(3) = MassBChydrophiTmp(3) + MassBChydrophiExtra
             MassOChydrophoTmp(3) = MassOChydrophoTmp(3) + MassOChydrophoExtra
             MassOChydrophiTmp(3) = MassOChydrophiTmp(3) + MassOChydrophiExtra
             MassDust1Tmp(3)      = MassDust1Tmp(3) + MassDust1Extra
             MassDust2Tmp(3)      = MassDust2Tmp(3) + MassDust2Extra
             MassDust3Tmp(3)      = MassDust3Tmp(3) + MassDust3Extra
             MassDust4Tmp(3)      = MassDust4Tmp(3) + MassDust4Extra
             MassDust5Tmp(3)      = MassDust5Tmp(3) + MassDust5Extra
             SnowRadiusTmp(3)     = (SnowRadiusTmp(3)*(SnowLiqTmp(3)+SnowIceTmp(3))+SnowRadiusTmp(2)*(SnowLiqExtra+SnowIceExtra)) / &
                                    (SnowLiqTmp(3) + SnowIceTmp(3) + SnowLiqExtra + SnowIceExtra)
          endif

          ! update combined snow water & temperature
          call SnowLayerWaterCombo(SnowThickTmp(3), SnowLiqTmp(3), SnowIceTmp(3), TemperatureSnowTmp(3), &
                                   SnowThickCombTmp, SnowLiqExtra, SnowIceExtra, TemperatureSnowTmp(2))
       endif
    endif

    NumSnowLayerNeg = -NumSnowLayerTmp

    do LoopInd = NumSnowLayerNeg+1, 0
       ThicknessSnowSoilLayer(soa_icol_, LoopInd) = SnowThickTmp(LoopInd-NumSnowLayerNeg)
       SnowIce(soa_icol_, LoopInd)                = SnowIceTmp(LoopInd-NumSnowLayerNeg)
       SnowLiqWater(soa_icol_, LoopInd)           = SnowLiqTmp(LoopInd-NumSnowLayerNeg)
       TemperatureSoilSnow(soa_icol_, LoopInd)    = TemperatureSnowTmp(LoopInd-NumSnowLayerNeg)

       if ( OptSnowAlbedo == 3 ) then
          MassBChydropho(soa_icol_, LoopInd)      = MassBChydrophoTmp(LoopInd-NumSnowLayerNeg)
          MassBChydrophi(soa_icol_, LoopInd)      = MassBChydrophiTmp(LoopInd-NumSnowLayerNeg)
          MassOChydropho(soa_icol_, LoopInd)      = MassOChydrophoTmp(LoopInd-NumSnowLayerNeg)
          MassOChydrophi(soa_icol_, LoopInd)      = MassOChydrophiTmp(LoopInd-NumSnowLayerNeg)
          MassDust1(soa_icol_, LoopInd)           = MassDust1Tmp(LoopInd-NumSnowLayerNeg)
          MassDust2(soa_icol_, LoopInd)           = MassDust2Tmp(LoopInd-NumSnowLayerNeg)
          MassDust3(soa_icol_, LoopInd)           = MassDust3Tmp(LoopInd-NumSnowLayerNeg)
          MassDust4(soa_icol_, LoopInd)           = MassDust4Tmp(LoopInd-NumSnowLayerNeg)
          MassDust5(soa_icol_, LoopInd)           = MassDust5Tmp(LoopInd-NumSnowLayerNeg)
          SnowRadius(soa_icol_, LoopInd)          = SnowRadiusTmp(LoopInd-NumSnowLayerNeg)
       endif
    enddo

    ! deallocate local arrays to avoid memory leaks

    if ( OptSnowAlbedo == 3 ) then
    endif

    end associate

  end subroutine SnowLayerDivide

end module NoahmpGpuSnowLayerDivideMod
