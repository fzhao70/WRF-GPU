module NoahmpGpuTileDrainageHooghoudtMod

!!! Calculate tile drainage discharge [mm] based on Hooghoudt's equation

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuTileDrainageEquiDepthMod, only : TileDrainageEquiDepth
  use NoahmpGpuWaterTableDepthSearchMod, only : WaterTableDepthSearch
  use NoahmpGpuWaterTableEquilibriumMod, only : WaterTableEquilibrium
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine TileDrainageHooghoudt(noahmp)

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: TILE_HOOGHOUDT
! Original code: P. Valayamkunnath (NCAR)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndSoil                                ! soil layer loop index 
    integer                          :: NumDrain                               ! number of drains
    real(kind=kind_noahmp)           :: ThickSatZoneTot                        ! total thickness of saturated zone
    real(kind=kind_noahmp)           :: LateralFlow                            ! lateral flow
    real(kind=kind_noahmp)           :: DepthToLayerTop                        ! depth to top of the layer
    real(kind=kind_noahmp)           :: WatTblTmp1                             ! temporary water table variable
    real(kind=kind_noahmp)           :: WatTblTmp2                             ! temporary water table variable
    real(kind=kind_noahmp)           :: LateralWatCondAve                      ! average lateral hydruaic conductivity
    real(kind=kind_noahmp)           :: DrainWatHgtAbvImp                      ! Height of water table in the drain Above Impermeable Layer
    real(kind=kind_noahmp)           :: DepthSfcToImp                          ! Effective Depth to impermeable layer from soil surface
    real(kind=kind_noahmp)           :: HgtDrnToWatTbl                         ! Effective Height between water level in drains to water table MiDpoint
    real(kind=kind_noahmp)           :: DrainCoeffTmp                          ! Drainage Coefficient
    real(kind=kind_noahmp)           :: TileDrainTmp                           ! temporary drainage discharge
    real(kind=kind_noahmp)           :: DrainDepthToImpTmp                     ! drain depth to impermeable layer
    real(kind=kind_noahmp)           :: WatExcFieldCapTot                      ! amount of water over field capacity
    real(kind=kind_noahmp), allocatable, dimension(:) :: ThickSatZone          ! thickness of saturated zone
    real(kind=kind_noahmp), allocatable, dimension(:) :: LateralWatCondTmp     ! lateral hydraulic ocnductivity kth layer
    real(kind=kind_noahmp), allocatable, dimension(:) :: WatExcFieldCapTmp     ! layer-wise amount of water over field capacity
    real(kind=kind_noahmp), allocatable, dimension(:) :: SoilLiqWaterAftDrain  ! remaining water after tile drain
    integer :: soa_icol_

! ----------------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSoilLayer         => config_soa%domain%NumSoilLayer(soa_icol_)       ,& ! in,    number of soil layers
              DepthSoilLayer       => config_soa%domain%DepthSoilLayer     ,& ! in,    depth [m] of layer-bottom from soil surface
              SoilTimeStep         => config_soa%domain%SoilTimeStep(soa_icol_)       ,& ! in,    noahmp soil timestep [s]
              GridSize             => config_soa%domain%GridSize(soa_icol_)           ,& ! in,    noahmp model grid spacing [m]
              ThicknessSoilLayer   => config_soa%domain%ThicknessSoilLayer ,& ! in,    soil layer thickness [m]
              SoilMoistureFieldCap => water_soa%param%SoilMoistureFieldCap ,& ! in,    reference soil moisture (field capacity) [m3/m3]
              TileDrainCoeff       => water_soa%param%TileDrainCoeff(soa_icol_)       ,& ! in,    drainage coefficent [m/day]
              DrainDepthToImperv   => water_soa%param%DrainDepthToImperv(soa_icol_)   ,& ! in,    Actual depth to impermeable layer from surface [m]
              LateralWatCondFac    => water_soa%param%LateralWatCondFac(soa_icol_)    ,& ! in,    multiplication factor to determine lateral hydraulic conductivity
              TileDrainDepth       => water_soa%param%TileDrainDepth(soa_icol_)       ,& ! in,    Depth of drain [m]
              DrainTubeDist        => water_soa%param%DrainTubeDist(soa_icol_)        ,& ! in,    distance between two drain tubes or tiles [m]
              DrainTubeRadius      => water_soa%param%DrainTubeRadius(soa_icol_)      ,& ! in,    effective radius of drains [m]
              SoilWatConductivity  => water_soa%state%SoilWatConductivity  ,& ! in,    soil hydraulic conductivity [m/s]
              SoilIce              => water_soa%state%SoilIce              ,& ! in,    soil ice content [m3/m3]
              WaterTableHydro      => water_soa%state%WaterTableHydro(soa_icol_)      ,& ! in,    water table depth estimated in WRF-Hydro fine grids [m]
              SoilLiqWater         => water_soa%state%SoilLiqWater         ,& ! inout, soil water content [m3/m3]
              SoilMoisture         => water_soa%state%SoilMoisture         ,& ! inout, total soil moisture [m3/m3]
              WaterTableDepth      => water_soa%state%WaterTableDepth(soa_icol_)      ,& ! inout, water table depth [m]
              TileDrain            => water_soa%flux%TileDrain(soa_icol_)              & ! inout, tile drainage [mm/s]
             )
! ----------------------------------------------------------------------

    ! initialization
    if (.not. allocated(ThickSatZone)        ) allocate(ThickSatZone        (1:NumSoilLayer))
    if (.not. allocated(LateralWatCondTmp)   ) allocate(LateralWatCondTmp   (1:NumSoilLayer))
    if (.not. allocated(WatExcFieldCapTmp)   ) allocate(WatExcFieldCapTmp   (1:NumSoilLayer))
    if (.not. allocated(SoilLiqWaterAftDrain)) allocate(SoilLiqWaterAftDrain(1:NumSoilLayer))
    ThickSatZone         = 0.0
    LateralWatCondTmp    = 0.0
    WatExcFieldCapTmp    = 0.0
    SoilLiqWaterAftDrain = 0.0
    DepthToLayerTop      = 0.0
    LateralFlow          = 0.0
    ThickSatZoneTot      = 0.0
    DrainCoeffTmp        = TileDrainCoeff * 1000.0 * SoilTimeStep / (24.0 * 3600.0)                   ! m per day to mm per timestep

    ! Thickness of soil layers    
    do IndSoil = 1, NumSoilLayer
       if ( IndSoil == 1 ) then
          ThicknessSoilLayer(soa_icol_, IndSoil) = -1.0 * DepthSoilLayer(soa_icol_, IndSoil)
       else
          ThicknessSoilLayer(soa_icol_, IndSoil) = (DepthSoilLayer(soa_icol_, IndSoil-1) - DepthSoilLayer(soa_icol_, IndSoil))
       endif
    enddo

#ifdef WRF_HYDRO
    ! Depth to water table from WRF-HYDRO, m
    WatTblTmp2 = WaterTableHydro
#else
    call WaterTableDepthSearch(noahmp)
    !call WaterTableEquilibrium(noahmp)
    WatTblTmp2 = WaterTableDepth
#endif

    if ( WatTblTmp2 > DrainDepthToImperv) WatTblTmp2 = DrainDepthToImperv

    ! Depth of saturated zone
    do IndSoil = 1, NumSoilLayer
       if ( WatTblTmp2 > (-1.0*DepthSoilLayer(soa_icol_, IndSoil)) ) then
          ThickSatZone(IndSoil) = 0.0
       else
          ThickSatZone(IndSoil) = (-1.0 * DepthSoilLayer(soa_icol_, IndSoil)) - WatTblTmp2
          WatTblTmp1            = (-1.0 * DepthSoilLayer(soa_icol_, IndSoil)) - DepthToLayerTop
          if ( ThickSatZone(IndSoil) > WatTblTmp1 ) ThickSatZone(IndSoil) = WatTblTmp1
       endif
       DepthToLayerTop = -1.0 * DepthSoilLayer(soa_icol_, IndSoil)
    enddo

    ! amount of water over field capacity
    WatExcFieldCapTot = 0.0
    do IndSoil = 1, NumSoilLayer
       WatExcFieldCapTmp(IndSoil) = (SoilLiqWater(soa_icol_, IndSoil) - (SoilMoistureFieldCap(soa_icol_, IndSoil)-SoilIce(soa_icol_, IndSoil))) * &
                                    ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0
       if ( WatExcFieldCapTmp(IndSoil) < 0.0 ) WatExcFieldCapTmp(IndSoil) = 0.0
       WatExcFieldCapTot = WatExcFieldCapTot + WatExcFieldCapTmp(IndSoil)
    enddo

    ! lateral hydraulic conductivity and total lateral flow
    do IndSoil = 1, NumSoilLayer
       LateralWatCondTmp(IndSoil) = SoilWatConductivity(soa_icol_, IndSoil) * LateralWatCondFac * SoilTimeStep      ! m/s to m/timestep
       LateralFlow                = LateralFlow + (ThickSatZone(IndSoil) * LateralWatCondTmp(IndSoil))
       ThickSatZoneTot            = ThickSatZoneTot + ThickSatZone(IndSoil)
    enddo
    if ( ThickSatZoneTot < 0.001 ) ThickSatZoneTot = 0.001                                               ! unit is m
    if ( LateralFlow < 0.001 )     LateralFlow     = 0.0                                                 ! unit is m
    LateralWatCondAve  = LateralFlow / ThickSatZoneTot                                                   ! lateral hydraulic conductivity per timestep
    DrainDepthToImpTmp = DrainDepthToImperv - TileDrainDepth

    call TileDrainageEquiDepth(DrainDepthToImpTmp, DrainTubeDist, DrainTubeRadius, DrainWatHgtAbvImp)

    DepthSfcToImp  = DrainWatHgtAbvImp + TileDrainDepth
    HgtDrnToWatTbl = TileDrainDepth - WatTblTmp2
    if ( HgtDrnToWatTbl <= 0.0 ) then
       TileDrain = 0.0
    else
       TileDrain = ((8.0*LateralWatCondAve*DrainWatHgtAbvImp*HgtDrnToWatTbl) + &
                   (4.0*LateralWatCondAve*HgtDrnToWatTbl*HgtDrnToWatTbl)) / (DrainTubeDist*DrainTubeDist)
    endif
    TileDrain    = TileDrain * 1000.0                                                                     ! m per timestep to mm/timestep /one tile
    if ( TileDrain <= 0.0 ) TileDrain = 0.0
    if ( TileDrain > DrainCoeffTmp ) TileDrain = DrainCoeffTmp
    NumDrain  = int(GridSize / DrainTubeDist)
    TileDrain = TileDrain * NumDrain
    if ( TileDrain > WatExcFieldCapTot ) TileDrain = WatExcFieldCapTot

    ! update soil moisture after drainage: moisture drains from top to bottom
    TileDrainTmp = TileDrain
    do IndSoil = 1, NumSoilLayer
       if ( TileDrainTmp > 0.0) then
          if ( (ThickSatZone(IndSoil) > 0.0) .and. (WatExcFieldCapTmp(IndSoil) > 0.0) ) then
             SoilLiqWaterAftDrain(IndSoil) = WatExcFieldCapTmp(IndSoil) - TileDrainTmp                    ! remaining water after tile drain
             if ( SoilLiqWaterAftDrain(IndSoil) > 0.0 ) then
                SoilLiqWater(soa_icol_, IndSoil) = (SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilIce(soa_icol_, IndSoil)) + &
                                         SoilLiqWaterAftDrain(IndSoil) / (ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0)
                SoilMoisture(soa_icol_, IndSoil) = SoilLiqWater(soa_icol_, IndSoil) + SoilIce(soa_icol_, IndSoil)
                exit
             else
                SoilLiqWater(soa_icol_, IndSoil) = SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilIce(soa_icol_, IndSoil)
                SoilMoisture(soa_icol_, IndSoil) = SoilLiqWater(soa_icol_, IndSoil) + SoilIce (soa_icol_, IndSoil)
                TileDrainTmp          = TileDrainTmp - WatExcFieldCapTmp(IndSoil)
             endif
          endif
       endif
    enddo

    TileDrain = TileDrain / SoilTimeStep            ! mm/s

    ! deallocate local arrays to avoid memory leaks
    deallocate(ThickSatZone        )
    deallocate(LateralWatCondTmp   )
    deallocate(WatExcFieldCapTmp   )
    deallocate(SoilLiqWaterAftDrain)

    end associate

  end subroutine TileDrainageHooghoudt

end module NoahmpGpuTileDrainageHooghoudtMod
