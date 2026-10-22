module NoahmpGpuTileDrainageSimpleMod

!!! Calculate tile drainage discharge [mm] based on simple model

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine TileDrainageSimple(noahmp)

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: TILE_DRAIN
! Original code: P. Valayamkunnath (NCAR)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndSoil                           ! soil layer loop index
    real(kind=kind_noahmp)           :: DrainWatVolTot                    ! temporary variable for drainage volume [mm]
    real(kind=kind_noahmp)           :: DrainCoeffTmp                     ! temporary variable for drainage
    real(kind=kind_noahmp)           :: DrainWatTmp                       ! temporary variable for drainage
    real(kind=kind_noahmp), allocatable, dimension(:) :: WatExcFieldCap   ! temp variable for volume of water above field capacity
    real(kind=kind_noahmp), allocatable, dimension(:) :: SoilFieldCapLiq  ! Available field capacity = field capacity - SoilIce [m3/m3]
    real(kind=kind_noahmp), allocatable, dimension(:) :: DrainFracTmp     ! tile drainage fraction
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSoilLayer         => config_soa%domain%NumSoilLayer(soa_icol_)       ,& ! in,    number of soil layers
              DepthSoilLayer       => config_soa%domain%DepthSoilLayer     ,& ! in,    depth [m] of layer-bottom from soil surface
              SoilTimeStep         => config_soa%domain%SoilTimeStep(soa_icol_)       ,& ! in,    noahmp soil timestep [s]
              ThicknessSoilLayer   => config_soa%domain%ThicknessSoilLayer ,& ! in,    soil layer thickness [m]
              TileDrainCoeffSp     => water_soa%param%TileDrainCoeffSp(soa_icol_)     ,& ! in,    drainage coefficient [mm/d]
              DrainSoilLayerInd    => water_soa%param%DrainSoilLayerInd(soa_icol_)    ,& ! in,    starting soil layer for drainage
              TileDrainTubeDepth   => water_soa%param%TileDrainTubeDepth(soa_icol_)   ,& ! in,    depth of drain tube from the soil surface
              DrainFacSoilWat      => water_soa%param%DrainFacSoilWat(soa_icol_)      ,& ! in,    drainage factor for soil moisture
              SoilMoistureFieldCap => water_soa%param%SoilMoistureFieldCap ,& ! in,    reference soil moisture (field capacity) [m3/m3]
              SoilIce              => water_soa%state%SoilIce              ,& ! in,    soil ice content [m3/m3]
              SoilLiqWater         => water_soa%state%SoilLiqWater         ,& ! inout, soil water content [m3/m3]
              SoilMoisture         => water_soa%state%SoilMoisture         ,& ! inout, total soil moisture [m3/m3]
              TileDrain            => water_soa%flux%TileDrain(soa_icol_)              & ! out,   tile drainage [mm/s]
             )
! ----------------------------------------------------------------------

    ! initialization
    if (.not. allocated(DrainFracTmp)   ) allocate(DrainFracTmp   (1:NumSoilLayer))
    if (.not. allocated(SoilFieldCapLiq)) allocate(SoilFieldCapLiq(1:NumSoilLayer))
    if (.not. allocated(WatExcFieldCap) ) allocate(WatExcFieldCap (1:NumSoilLayer))
    DrainFracTmp       = 0.0
    SoilFieldCapLiq    = 0.0
    DrainWatVolTot     = 0.0
    WatExcFieldCap     = 0.0
    TileDrain          = 0.0
    ThicknessSoilLayer(soa_icol_, :) = 0.0
    DrainWatTmp        = 0.0
    DrainFracTmp       = 0.0
    DrainCoeffTmp      = TileDrainCoeffSp * SoilTimeStep / (24.0 * 3600.0)

    do IndSoil = 1, NumSoilLayer
       if ( IndSoil == 1 ) then
          ThicknessSoilLayer(soa_icol_, IndSoil) = -1.0 * DepthSoilLayer(soa_icol_, IndSoil)
       else
          ThicknessSoilLayer(soa_icol_, IndSoil) = DepthSoilLayer(soa_icol_, IndSoil-1) - DepthSoilLayer(soa_icol_, IndSoil)
       endif
    enddo
    if ( DrainSoilLayerInd == 0 ) then ! drainage from one specified layer in NoahmpTable.TBL
       IndSoil                  = TileDrainTubeDepth
       SoilFieldCapLiq(IndSoil) = SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilIce (soa_icol_, IndSoil)
       WatExcFieldCap(IndSoil)  = (SoilLiqWater(soa_icol_, IndSoil) - (DrainFacSoilWat*SoilFieldCapLiq(IndSoil))) * &
                                  ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0 ! mm
       if ( WatExcFieldCap(IndSoil) > 0.0 ) then
          if ( WatExcFieldCap(IndSoil) > DrainCoeffTmp ) WatExcFieldCap(IndSoil) = DrainCoeffTmp
          DrainWatVolTot        = DrainWatVolTot  + WatExcFieldCap(IndSoil)
          SoilLiqWater(soa_icol_, IndSoil) = SoilLiqWater(soa_icol_, IndSoil) - &
                                  (WatExcFieldCap(IndSoil) / (ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0))
          SoilMoisture(soa_icol_, IndSoil) = SoilLiqWater(soa_icol_, IndSoil) + SoilIce (soa_icol_, IndSoil)
       endif
    else if ( DrainSoilLayerInd == 1 ) then
       do IndSoil = 1, 2
          SoilFieldCapLiq(IndSoil) = SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilIce (soa_icol_, IndSoil)
          WatExcFieldCap(IndSoil)  = (SoilLiqWater(soa_icol_, IndSoil) - (DrainFacSoilWat*SoilFieldCapLiq(IndSoil))) * &
                                     ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0 ! mm
          if ( WatExcFieldCap(IndSoil) < 0.0 ) WatExcFieldCap(IndSoil) = 0.0
          DrainWatTmp = DrainWatTmp + WatExcFieldCap(IndSoil)
       enddo
       do IndSoil = 1, 2
          if ( WatExcFieldCap(IndSoil) /= 0.0 ) then
             DrainFracTmp(IndSoil) = WatExcFieldCap(IndSoil) / DrainWatTmp
          endif
       enddo
       if ( DrainWatTmp > 0.0 ) then
          if ( DrainWatTmp > DrainCoeffTmp ) DrainWatTmp = DrainCoeffTmp
          DrainWatVolTot = DrainWatVolTot + DrainWatTmp
          do IndSoil = 1, 2
             WatExcFieldCap(IndSoil) = DrainFracTmp(IndSoil) * DrainWatTmp
             SoilLiqWater(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) - &
                                       (WatExcFieldCap(IndSoil) / (ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0))
             SoilMoisture(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) + SoilIce (soa_icol_, IndSoil)
          enddo
       endif
    else if ( DrainSoilLayerInd == 2 ) then
       do IndSoil = 1, 3
          SoilFieldCapLiq(IndSoil) = SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilIce (soa_icol_, IndSoil)
          WatExcFieldCap(IndSoil)  = (SoilLiqWater(soa_icol_, IndSoil) - (DrainFacSoilWat*SoilFieldCapLiq(IndSoil))) * &
                                     ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0
          if ( WatExcFieldCap(IndSoil) < 0.0 ) WatExcFieldCap(IndSoil) = 0.0
          DrainWatTmp = DrainWatTmp + WatExcFieldCap(IndSoil)
       enddo
       do IndSoil = 1, 3
          if ( WatExcFieldCap(IndSoil) /= 0.0 ) then
             DrainFracTmp(IndSoil) = WatExcFieldCap(IndSoil) / DrainWatTmp
          endif
       enddo
       if ( DrainWatTmp > 0.0 ) then
          if ( DrainWatTmp > DrainCoeffTmp ) DrainWatTmp = DrainCoeffTmp
          DrainWatVolTot = DrainWatVolTot + DrainWatTmp
          do IndSoil = 1, 3
             WatExcFieldCap(IndSoil) = DrainFracTmp(IndSoil) * DrainWatTmp
             SoilLiqWater(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) - &
                                       (WatExcFieldCap(IndSoil) / (ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0))
             SoilMoisture(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) + SoilIce (soa_icol_, IndSoil)
          enddo
       endif
    else if ( DrainSoilLayerInd == 3 ) then
       do IndSoil = 2, 3
          SoilFieldCapLiq(IndSoil) = SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilIce (soa_icol_, IndSoil)
          WatExcFieldCap(IndSoil)  = (SoilLiqWater(soa_icol_, IndSoil) - (DrainFacSoilWat*SoilFieldCapLiq(IndSoil))) * &
                                     ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0
          if ( WatExcFieldCap(IndSoil) < 0.0 ) WatExcFieldCap(IndSoil) = 0.0
          DrainWatTmp = DrainWatTmp + WatExcFieldCap(IndSoil)
       enddo
       do IndSoil = 2, 3
          if ( WatExcFieldCap(IndSoil) /= 0.0 ) then
             DrainFracTmp(IndSoil) = WatExcFieldCap(IndSoil) / DrainWatTmp
          endif
       enddo
       if ( DrainWatTmp > 0.0 ) then
          if ( DrainWatTmp > DrainCoeffTmp ) DrainWatTmp = DrainCoeffTmp
          DrainWatVolTot = DrainWatVolTot + DrainWatTmp
          do IndSoil = 2, 3
             WatExcFieldCap(IndSoil) = DrainFracTmp(IndSoil) * DrainWatTmp
             SoilLiqWater(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) - &
                                       (WatExcFieldCap(IndSoil) / (ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0))
             SoilMoisture(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) + SoilIce (soa_icol_, IndSoil)
          enddo
       endif
    else if ( DrainSoilLayerInd == 4 ) then
       do IndSoil = 3, 4
          SoilFieldCapLiq(IndSoil) = SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilIce (soa_icol_, IndSoil)
          WatExcFieldCap(IndSoil)  = (SoilLiqWater(soa_icol_, IndSoil) - (DrainFacSoilWat*SoilFieldCapLiq(IndSoil))) * &
                                     ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0
          if ( WatExcFieldCap(IndSoil) < 0.0 ) WatExcFieldCap(IndSoil) = 0.0
          DrainWatTmp = DrainWatTmp + WatExcFieldCap(IndSoil)
       enddo
       do IndSoil = 3, 4
          if ( WatExcFieldCap(IndSoil) /= 0.0 ) then
             DrainFracTmp(IndSoil) = WatExcFieldCap(IndSoil) / DrainWatTmp
          endif
       enddo
       if ( DrainWatTmp > 0.0 ) then
          if ( DrainWatTmp > DrainCoeffTmp ) DrainWatTmp = DrainCoeffTmp
          DrainWatVolTot = DrainWatVolTot + DrainWatTmp
          do IndSoil = 3, 4
             WatExcFieldCap(IndSoil) = DrainFracTmp(IndSoil) * DrainWatTmp
             SoilLiqWater(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) - (WatExcFieldCap(IndSoil) / &
                                       (ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0))
             SoilMoisture(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) + SoilIce (soa_icol_, IndSoil)
          enddo
       endif
    else if ( DrainSoilLayerInd == 5 ) then ! from all the four layers
       do IndSoil = 1, 4
          SoilFieldCapLiq(IndSoil) = SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilIce (soa_icol_, IndSoil)
          WatExcFieldCap(IndSoil)  = (SoilLiqWater(soa_icol_, IndSoil) - (DrainFacSoilWat*SoilFieldCapLiq(IndSoil))) * &
                                     ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0
          if ( WatExcFieldCap(IndSoil) < 0.0 ) WatExcFieldCap(IndSoil) = 0.0
          DrainWatTmp = DrainWatTmp + WatExcFieldCap(IndSoil)
       enddo
       do IndSoil = 1, 4
          if ( WatExcFieldCap(IndSoil) /= 0.0 ) then
             DrainFracTmp(IndSoil) = WatExcFieldCap(IndSoil) / DrainWatTmp
          endif
       enddo
       if ( DrainWatTmp > 0.0 ) then
          if ( DrainWatTmp > DrainCoeffTmp ) DrainWatTmp = DrainCoeffTmp
          DrainWatVolTot = DrainWatVolTot + DrainWatTmp
          do IndSoil = 1, 4
             WatExcFieldCap(IndSoil) = DrainFracTmp(IndSoil) * DrainWatTmp
             SoilLiqWater(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) - (WatExcFieldCap(IndSoil) / &
                                       (ThicknessSoilLayer(soa_icol_, IndSoil) * 1000.0))
             SoilMoisture(soa_icol_, IndSoil)   = SoilLiqWater(soa_icol_, IndSoil) + SoilIce (soa_icol_, IndSoil)
          enddo
       endif
    endif

    TileDrain = DrainWatVolTot / SoilTimeStep

    ! deallocate local arrays to avoid memory leaks
    deallocate(DrainFracTmp   )
    deallocate(SoilFieldCapLiq)
    deallocate(WatExcFieldCap )

    end associate

  end subroutine TileDrainageSimple

end module NoahmpGpuTileDrainageSimpleMod
