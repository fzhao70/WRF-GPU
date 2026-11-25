module NoahmpGpuForcingVarInitMod

!!! Initialize column (1-D) Noah-MP forcing variables
!!! Forcing variables should be first defined in ForcingVarType.F90

! ------------------------ Code history -----------------------------------
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

  use Machine
  use NoahmpGpuVarType
  use NoahmpGpuForcingSoaVarType, only : forcing_soa

  implicit none

contains

!=== initialize with default values
  subroutine ForcingVarInitDefault(noahmp)
    !$acc routine seq

    implicit none

    type(noahmp_type), intent(inout) :: noahmp

    forcing_soa%SpecHumidityRefHeight(noahmp%config%domain%ColumnIndex)    = undefined_real 
    forcing_soa%TemperatureAirRefHeight(noahmp%config%domain%ColumnIndex)  = undefined_real
    forcing_soa%WindEastwardRefHeight(noahmp%config%domain%ColumnIndex)    = undefined_real
    forcing_soa%WindNorthwardRefHeight(noahmp%config%domain%ColumnIndex)   = undefined_real
    forcing_soa%RadLwDownRefHeight(noahmp%config%domain%ColumnIndex)       = undefined_real
    forcing_soa%RadSwDownRefHeight(noahmp%config%domain%ColumnIndex)       = undefined_real
    forcing_soa%PrecipConvRefHeight(noahmp%config%domain%ColumnIndex)      = undefined_real
    forcing_soa%PrecipNonConvRefHeight(noahmp%config%domain%ColumnIndex)   = undefined_real
    forcing_soa%PrecipShConvRefHeight(noahmp%config%domain%ColumnIndex)    = undefined_real
    forcing_soa%PrecipSnowRefHeight(noahmp%config%domain%ColumnIndex)      = undefined_real
    forcing_soa%PrecipGraupelRefHeight(noahmp%config%domain%ColumnIndex)   = undefined_real
    forcing_soa%PrecipHailRefHeight(noahmp%config%domain%ColumnIndex)      = undefined_real
    forcing_soa%PressureAirSurface(noahmp%config%domain%ColumnIndex)       = undefined_real
    forcing_soa%PressureAirRefHeight(noahmp%config%domain%ColumnIndex)     = undefined_real
    forcing_soa%TemperatureSoilBottom(noahmp%config%domain%ColumnIndex)    = undefined_real

    forcing_soa%DepBChydropho(noahmp%config%domain%ColumnIndex)            = undefined_real    
    forcing_soa%DepBChydrophi(noahmp%config%domain%ColumnIndex)            = undefined_real
    forcing_soa%DepOChydropho(noahmp%config%domain%ColumnIndex)            = undefined_real
    forcing_soa%DepOChydrophi(noahmp%config%domain%ColumnIndex)            = undefined_real
    forcing_soa%DepDust1(noahmp%config%domain%ColumnIndex)                 = undefined_real
    forcing_soa%DepDust2(noahmp%config%domain%ColumnIndex)                 = undefined_real
    forcing_soa%DepDust3(noahmp%config%domain%ColumnIndex)                 = undefined_real
    forcing_soa%DepDust4(noahmp%config%domain%ColumnIndex)                 = undefined_real
    forcing_soa%DepDust5(noahmp%config%domain%ColumnIndex)                 = undefined_real
    forcing_soa%RadSwVisFrac(noahmp%config%domain%ColumnIndex)             = undefined_real
    forcing_soa%RadSwDirFrac(noahmp%config%domain%ColumnIndex)             = undefined_real

  end subroutine ForcingVarInitDefault

end module NoahmpGpuForcingVarInitMod
