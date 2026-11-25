module NoahmpGpuRunoffSubSurfaceShallowMmfMod

!!! Calculate subsurface runoff based on MMF groundwater scheme

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuShallowWaterTableMmfMod, only : ShallowWaterTableMMF
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSubSurfaceShallowWaterMMF(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Originally embeded in WATER subroutine instead of as a separate subroutine
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                               &
              NumSoilLayer        => config_soa%domain%NumSoilLayer(soa_icol_)      ,& ! in,    number of soil layers
              SoilIce             => water_soa%state%SoilIce             ,& ! in,    soil ice content [m3/m3]
              DrainSoilBot        => water_soa%flux%DrainSoilBot(soa_icol_)         ,& ! in,    soil bottom drainage [mm/s]
              SoilLiqWater        => water_soa%state%SoilLiqWater        ,& ! inout, soil water content [m3/m3]
              SoilMoisture        => water_soa%state%SoilMoisture        ,& ! inout, total soil water content [m3/m3]
              WaterStorageAquifer => water_soa%state%WaterStorageAquifer(soa_icol_) ,& ! inout, water storage in aquifer [mm]
              RunoffSubsurface    => water_soa%flux%RunoffSubsurface(soa_icol_)      & ! out,   subsurface runoff [mm/s] 
             )
! ----------------------------------------------------------------------

    ! compute shallow water table and moisture
    call ShallowWaterTableMMF(noahmp)

    ! update moisture
    SoilLiqWater(soa_icol_, NumSoilLayer) = SoilMoisture(soa_icol_, NumSoilLayer) - SoilIce(soa_icol_, NumSoilLayer)

    ! compute subsurface runoff
    RunoffSubsurface    = RunoffSubsurface + DrainSoilBot 
    WaterStorageAquifer = 0.0

    end associate

  end subroutine RunoffSubSurfaceShallowWaterMMF

end module NoahmpGpuRunoffSubSurfaceShallowMmfMod
