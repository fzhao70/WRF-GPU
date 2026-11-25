module NoahmpGpuRunoffSurfaceXinAnJiangMod

!!! Compute surface infiltration rate and surface runoff based on XinAnJiang runoff scheme
!!! Reference: Knoben, W. J., et al., (2019): Modular Assessment of Rainfall-Runoff Models 
!!! Toolbox (MARRMoT) v1.2 an open-source, extendable framework providing implementations 
!!! of 46 conceptual hydrologic models as continuous state-space formulations.

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSurfaceXinAnJiang(noahmp, TimeStep)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: COMPUTE_XAJ_SURFRUNOFF
! Original code: Prasanth Valayamkunnath <prasanth@ucar.edu>
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! IN & OUT variables
    type(noahmp_type)     , intent(inout) :: noahmp
    real(kind=kind_noahmp), intent(in)    :: TimeStep            ! timestep (may not be the same as model timestep)

! local variable
    integer                               :: LoopInd             ! do-loop index
    real(kind=kind_noahmp)                :: SoilWaterTmp        ! temporary soil water [m]
    real(kind=kind_noahmp)                :: SoilWaterMax        ! maximum soil water [m]
    real(kind=kind_noahmp)                :: SoilWaterFree       ! free soil water [m]
    real(kind=kind_noahmp)                :: SoilWaterFreeMax    ! maximum free soil water [m]
    real(kind=kind_noahmp)                :: RunoffSfcImp        ! impervious surface runoff [m]
    real(kind=kind_noahmp)                :: RunoffSfcPerv       ! pervious surface runoff [m]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSoilLayer         => config_soa%domain%NumSoilLayer(soa_icol_)       ,& ! in,  number of soil layers
              DepthSoilLayer       => config_soa%domain%DepthSoilLayer     ,& ! in,  depth [m] of layer-bottom from soil surface
              SoilMoisture         => water_soa%state%SoilMoisture         ,& ! in,  total soil moisture [m3/m3]
              SoilImpervFrac       => water_soa%state%SoilImpervFrac       ,& ! in,  fraction of imperviousness due to frozen soil
              SoilSfcInflowMean    => water_soa%flux%SoilSfcInflowMean(soa_icol_)     ,& ! in,  mean water input on soil surface [m/s]
              SoilMoistureSat      => water_soa%param%SoilMoistureSat      ,& ! in,  saturated value of soil moisture [m3/m3]
              SoilMoistureFieldCap => water_soa%param%SoilMoistureFieldCap ,& ! in,  reference soil moisture (field capacity) [m3/m3]
              TensionWatDistrInfl  => water_soa%param%TensionWatDistrInfl(soa_icol_)  ,& ! in,  Tension water distribution inflection parameter
              TensionWatDistrShp   => water_soa%param%TensionWatDistrShp(soa_icol_)   ,& ! in,  Tension water distribution shape parameter
              FreeWatDistrShp      => water_soa%param%FreeWatDistrShp(soa_icol_)      ,& ! in,  Free water distribution shape parameter
              RunoffSurface        => water_soa%flux%RunoffSurface(soa_icol_)         ,& ! out, surface runoff [m/s]
              InfilRateSfc         => water_soa%flux%InfilRateSfc(soa_icol_)           & ! out, infiltration rate at surface [m/s]
             )
! ----------------------------------------------------------------------

    ! initialization 
    SoilWaterTmp     = 0.0
    SoilWaterMax     = 0.0
    SoilWaterFree    = 0.0
    SoilWaterFreeMax = 0.0
    RunoffSfcImp     = 0.0
    RunoffSfcPerv    = 0.0
    RunoffSurface    = 0.0
    InfilRateSfc     = 0.0

    do LoopInd = 1, NumSoilLayer-2
       if ( (SoilMoisture(soa_icol_, LoopInd)-SoilMoistureFieldCap(soa_icol_, LoopInd)) > 0.0 ) then   ! soil moisture greater than field capacity
          SoilWaterFree = SoilWaterFree + &
                          (SoilMoisture(soa_icol_, LoopInd)-SoilMoistureFieldCap(soa_icol_, LoopInd)) * (-1.0) * DepthSoilLayer(soa_icol_, LoopInd)
          SoilWaterTmp  = SoilWaterTmp + SoilMoistureFieldCap(soa_icol_, LoopInd) * (-1.0) * DepthSoilLayer(soa_icol_, LoopInd)
       else
          SoilWaterTmp  = SoilWaterTmp + SoilMoisture(soa_icol_, LoopInd) * (-1.0) * DepthSoilLayer(soa_icol_, LoopInd)
       endif
       SoilWaterMax     = SoilWaterMax + SoilMoistureFieldCap(soa_icol_, LoopInd) * (-1.0) * DepthSoilLayer(soa_icol_, LoopInd)
       SoilWaterFreeMax = SoilWaterFreeMax + &
                          (SoilMoistureSat(soa_icol_, LoopInd)-SoilMoistureFieldCap(soa_icol_, LoopInd)) * (-1.0) * DepthSoilLayer(soa_icol_, LoopInd)
    enddo
    SoilWaterTmp  = min(SoilWaterTmp, SoilWaterMax)      ! tension water [m] 
    SoilWaterFree = min(SoilWaterFree, SoilWaterFreeMax) ! free water [m]

    ! impervious surface runoff R_IMP    
    RunoffSfcImp = SoilImpervFrac(soa_icol_, 1) * SoilSfcInflowMean * TimeStep

    ! solve pervious surface runoff (m) based on Eq. (310)
    if ( (SoilWaterTmp/SoilWaterMax) <= (0.5-TensionWatDistrInfl) ) then
       RunoffSfcPerv = (1.0-SoilImpervFrac(soa_icol_, 1)) * SoilSfcInflowMean * TimeStep * &
                       ((0.5-TensionWatDistrInfl)**(1.0-TensionWatDistrShp)) * &
                       ((SoilWaterTmp/SoilWaterMax)**TensionWatDistrShp)
    else
       RunoffSfcPerv = (1.0-SoilImpervFrac(soa_icol_, 1)) * SoilSfcInflowMean * TimeStep * &
                       (1.0-(((0.5+TensionWatDistrInfl)**(1.0-TensionWatDistrShp)) * &
                       ((1.0-(SoilWaterTmp/SoilWaterMax))**TensionWatDistrShp)))
    endif

    ! estimate surface runoff based on Eq. (313)
    if ( SoilSfcInflowMean == 0.0 ) then
      RunoffSurface = 0.0
    else
      RunoffSurface = RunoffSfcPerv * (1.0-((1.0-(SoilWaterFree/SoilWaterFreeMax))**FreeWatDistrShp)) + RunoffSfcImp
    endif
    RunoffSurface = RunoffSurface / TimeStep
    RunoffSurface = max(0.0,RunoffSurface)
    RunoffSurface = min(SoilSfcInflowMean, RunoffSurface)
    InfilRateSfc  = SoilSfcInflowMean - RunoffSurface

    end associate

  end subroutine RunoffSurfaceXinAnJiang

end module NoahmpGpuRunoffSurfaceXinAnJiangMod
