module NoahmpGpuRunoffSurfaceWetlandMod

!!! Calculate surface runoff based on first-layer soil moisture with wetland scheme (Zhang et al., 2022)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine RunoffSurfaceWetland(noahmp)

! ------------------------ Code history --------------------------------------------------
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! Implemented by Z. Zhang (Zhang et al. 2022)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                           &
              SoilSfcInflowMean => water_soa%flux%SoilSfcInflowMean(soa_icol_)  ,& ! in,  mean water input on soil surface [m/s]
              SoilSfcSatFracMax => water_soa%param%SoilSfcSatFracMax(soa_icol_) ,& ! in,  maximum surface saturated fraction (global mean)
              SoilImpervFrac    => water_soa%state%SoilImpervFrac    ,& ! in,  impervious fraction due to frozen soil
              SoilLiqWater      => water_soa%state%SoilLiqWater      ,& ! in,  soil water content [m3/m3] 
              SoilMoistureSat   => water_soa%param%SoilMoistureSat   ,& ! in,  saturated value of soil moisture [m3/m3]
              SoilSaturateFrac  => water_soa%state%SoilSaturateFrac(soa_icol_)  ,& ! out, fractional saturated area for soil moisture
              RunoffSurface     => water_soa%flux%RunoffSurface(soa_icol_)      ,& ! out, surface runoff [m/s]
              InfilRateSfc      => water_soa%flux%InfilRateSfc(soa_icol_)        & ! out, infiltration rate at surface [m/s]
             )
! ----------------------------------------------------------------------

    ! compute saturated area fraction, based on top-layer soil moisture
    SoilSaturateFrac = SoilSfcSatFracMax * (SoilLiqWater(soa_icol_, 1)/SoilMoistureSat(soa_icol_, 1))

    ! compute surface runoff and infiltration  m/s
    if ( SoilSfcInflowMean > 0.0 ) then
       RunoffSurface = SoilSfcInflowMean * ((1.0-SoilImpervFrac(soa_icol_, 1)) * SoilSaturateFrac + SoilImpervFrac(soa_icol_, 1))
       InfilRateSfc  = SoilSfcInflowMean - RunoffSurface 
    endif

    end associate

  end subroutine RunoffSurfaceWetland

end module NoahmpGpuRunoffSurfaceWetlandMod
