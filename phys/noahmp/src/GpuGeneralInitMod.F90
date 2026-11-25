module NoahmpGpuGeneralInitMod

!!! General initialization for variables

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa
 
  implicit none

contains

  subroutine GeneralInit(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in NOAHMP_SFLX)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: LoopInd   ! loop index
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              LandUseDataName        => config_soa%domain%LandUseDataName(soa_icol_)        ,& ! in,  landuse data name (USGS or MODIS_IGBP)
              VegType                => config_soa%domain%VegType(soa_icol_)                ,& ! in,  vegetation type
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,  number of soil layers
              DepthSoilLayer         => config_soa%domain%DepthSoilLayer         ,& ! in,  depth [m] of layer-bottom from soil surface
              NumSoilLayerRoot       => water_soa%param%NumSoilLayerRoot(soa_icol_)         ,& ! in,  number of soil layers with root present
              NumSnowLayerNeg        => config_soa%domain%NumSnowLayerNeg(soa_icol_)        ,& ! in,  actual number of snow layers (negative)
              DepthSnowSoilLayer     => config_soa%domain%DepthSnowSoilLayer     ,& ! in,  depth of snow/soil layer-bottom [m]
              TemperatureSoilSnow    => energy_soa%state%TemperatureSoilSnow     ,& ! in,  snow and soil layer temperature [K]
              FlagCropland           => config_soa%domain%FlagCropland(soa_icol_)           ,& ! out, flag to identify croplands
              FlagWetland            => config_soa%domain%FlagWetland(soa_icol_)            ,& ! out, flag to identify wetlands
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! out, thickness of snow/soil layers [m]
              TemperatureRootZone    => energy_soa%state%TemperatureRootZone(soa_icol_)      & ! out, root-zone averaged temperature [K]
             )
! ----------------------------------------------------------------------

    ! initialize snow/soil layer thickness
    do LoopInd = NumSnowLayerNeg+1, NumSoilLayer
       if ( LoopInd == NumSnowLayerNeg+1 ) then
          ThicknessSnowSoilLayer(soa_icol_, LoopInd) = - DepthSnowSoilLayer(soa_icol_, LoopInd)
       else
          ThicknessSnowSoilLayer(soa_icol_, LoopInd) = DepthSnowSoilLayer(soa_icol_, LoopInd-1) - DepthSnowSoilLayer(soa_icol_, LoopInd)
       endif
    enddo

    ! initialize root-zone soil temperature
    TemperatureRootZone = 0.0
    do LoopInd = 1, NumSoilLayerRoot
       TemperatureRootZone = TemperatureRootZone + &
                             TemperatureSoilSnow(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd) / (-DepthSoilLayer(soa_icol_, NumSoilLayerRoot))
    enddo

    ! S4 USGS specialization: host capability rejects every other land-use enum.
    FlagCropland = .false.
    FlagWetland  = .false.
    if ( (VegType >= 3 ) .and. (VegType <= 6 ) ) FlagCropland = .true.
    if ( (VegType >= 17) .and. (VegType <= 18) ) FlagWetland  = .true.

    end associate

  end subroutine GeneralInit

end module NoahmpGpuGeneralInitMod
