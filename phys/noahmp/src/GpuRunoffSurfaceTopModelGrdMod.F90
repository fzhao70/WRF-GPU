module NoahmpGpuRunoffSurfaceTopModelGrdMod

!!! Calculate surface runoff based on TOPMODEL with groundwater scheme (Niu et al., 2007)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSurfaceTopModelGrd(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Originally embeded in SOILWATER subroutine instead of as a separate subroutine
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                           &
              SoilSfcInflowMean => water_soa%flux%SoilSfcInflowMean(soa_icol_)  ,& ! in,  mean water input on soil surface [m/s]
              RunoffDecayFac    => water_soa%param%RunoffDecayFac(soa_icol_)    ,& ! in,  runoff decay factor [1/m]
              SoilSfcSatFracMax => water_soa%param%SoilSfcSatFracMax(soa_icol_) ,& ! in,  maximum surface saturated fraction (global mean)
              SoilExpCoeffB     => water_soa%param%SoilExpCoeffB     ,& ! in,  soil B parameter
              SoilImpervFrac    => water_soa%state%SoilImpervFrac    ,& ! in,  impervious fraction due to frozen soil
              WaterTableDepth   => water_soa%state%WaterTableDepth(soa_icol_)   ,& ! in,  water table depth [m]
              SoilSaturateFrac  => water_soa%state%SoilSaturateFrac(soa_icol_)  ,& ! out, fractional saturated area for soil moisture
              RunoffSurface     => water_soa%flux%RunoffSurface(soa_icol_)      ,& ! out, surface runoff [m/s]
              InfilRateSfc      => water_soa%flux%InfilRateSfc(soa_icol_)        & ! out, infiltration rate at surface [m/s]
             )
! ----------------------------------------------------------------------

    ! set up key parameter
    !RunoffDecayFac = 6.0
    RunoffDecayFac = SoilExpCoeffB(soa_icol_, 1) / 3.0 ! calibratable, GY Niu's update 2022

    ! compute saturated area fraction
    !SoilSaturateFrac = SoilSfcSatFracMax * exp(-0.5 * RunoffDecayFac * (WaterTableDepth-2.0))
    SoilSaturateFrac = SoilSfcSatFracMax * exp(-0.5 * RunoffDecayFac * WaterTableDepth) ! GY Niu's update 2022

    ! compute surface runoff and infiltration  m/s
    if ( SoilSfcInflowMean > 0.0 ) then
       RunoffSurface = SoilSfcInflowMean * ((1.0-SoilImpervFrac(soa_icol_, 1)) * SoilSaturateFrac + SoilImpervFrac(soa_icol_, 1))
       InfilRateSfc  = SoilSfcInflowMean - RunoffSurface 
    endif

    end associate

  end subroutine RunoffSurfaceTopModelGrd

end module NoahmpGpuRunoffSurfaceTopModelGrdMod
