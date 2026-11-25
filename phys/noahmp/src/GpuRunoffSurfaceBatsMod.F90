module NoahmpGpuRunoffSurfaceBatsMod

!!! Calculate surface runoff based on BATS scheme

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSurfaceBATS(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Originally embeded in SOILWATER subroutine instead of as a separate subroutine
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

! local variables
    integer                          :: LoopInd             ! loop index
    real(kind=kind_noahmp)           :: SoilMoistureTmp     ! 2-m averaged soil moisture (m3/m3)
    real(kind=kind_noahmp)           :: SoilDepthTmp        ! 2-m soil depth (m)
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              NumSoilLayer           => config_soa%domain%NumSoilLayer(soa_icol_)           ,& ! in,  number of soil layers
              ThicknessSnowSoilLayer => config_soa%domain%ThicknessSnowSoilLayer ,& ! in,  thickness of snow/soil layers [m]
              SoilMoisture           => water_soa%state%SoilMoisture             ,& ! in,  total soil water content [m3/m3]
              SoilImpervFrac         => water_soa%state%SoilImpervFrac           ,& ! in,  impervious fraction due to frozen soil
              SoilSfcInflowMean      => water_soa%flux%SoilSfcInflowMean(soa_icol_)         ,& ! in,  water input on soil surface [m/s]
              SoilMoistureSat        => water_soa%param%SoilMoistureSat          ,& ! in,  saturated value of soil moisture [m3/m3]
              SoilSaturateFrac       => water_soa%state%SoilSaturateFrac(soa_icol_)         ,& ! out, fractional saturated area for soil moisture
              RunoffSurface          => water_soa%flux%RunoffSurface(soa_icol_)             ,& ! out, surface runoff [m/s]
              InfilRateSfc           => water_soa%flux%InfilRateSfc(soa_icol_)               & ! out, infiltration rate at surface [m/s]
             )
! ----------------------------------------------------------------------

    ! initialization
    SoilMoistureTmp = 0.0
    SoilDepthTmp    = 0.0

    ! compute mean soil moisture, depth and saturation fraction
    do LoopInd = 1, NumSoilLayer
       SoilDepthTmp    = SoilDepthTmp + ThicknessSnowSoilLayer(soa_icol_, LoopInd)
       SoilMoistureTmp = SoilMoistureTmp + &
                         SoilMoisture(soa_icol_, LoopInd) / SoilMoistureSat(soa_icol_, LoopInd) * ThicknessSnowSoilLayer(soa_icol_, LoopInd)
       if ( SoilDepthTmp >= 2.0 ) exit
    enddo
    SoilMoistureTmp  = SoilMoistureTmp / SoilDepthTmp
    SoilSaturateFrac = max(0.01, SoilMoistureTmp)**4.0  ! BATS

    ! compute surface runoff and infiltration m/s
    if ( SoilSfcInflowMean > 0.0 ) then
       RunoffSurface = SoilSfcInflowMean * ((1.0-SoilImpervFrac(soa_icol_, 1)) * SoilSaturateFrac + SoilImpervFrac(soa_icol_, 1))
       InfilRateSfc  = SoilSfcInflowMean - RunoffSurface 
    endif

    end associate

  end subroutine RunoffSurfaceBATS

end module NoahmpGpuRunoffSurfaceBatsMod
