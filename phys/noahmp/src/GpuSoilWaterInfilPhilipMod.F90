module NoahmpGpuSoilWaterInfilPhilipMod

!!! Compute soil surface infiltration rate based on Philip's two parameter equation
!!! Reference: Valiantzas (2010): New linearized two-parameter infiltration equation 
!!! for direct determination of conductivity and sorptivity, J. Hydrology.

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSoilHydraulicPropertyMod, only : SoilDiffusivityConductivityOpt2
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SoilWaterInfilPhilip(noahmp, TimeStep, IndInfilMax, InfilSfcAcc, InfilSfcTmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: PHILIP_INFIL
! Original code: Prasanth Valayamkunnath <prasanth@ucar.edu>
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variabls
    type(noahmp_type)     , intent(inout) :: noahmp
    integer               , intent(in)    :: IndInfilMax            ! check for maximum infiltration at SoilMoistureWilt 
    real(kind=kind_noahmp), intent(in)    :: TimeStep               ! timestep (may not be the same as model timestep)
    real(kind=kind_noahmp), intent(inout) :: InfilSfcAcc            ! accumulated infiltration rate [m/s]
    real(kind=kind_noahmp), intent(out)   :: InfilSfcTmp            ! surface infiltration rate [m/s]

! local variable
    integer                               :: IndSoil                ! soil layer index
    real(kind=kind_noahmp)                :: SoilWatDiffusivity     ! soil water diffusivity [m2/s]
    real(kind=kind_noahmp)                :: SoilWatConductivity    ! soil water conductivity [m/s]
    real(kind=kind_noahmp)                :: SoilSorptivity         ! sorptivity [m s^-1/2]
    real(kind=kind_noahmp)                :: SoilWatConductTmp      ! intial hydraulic conductivity [m/s]
    real(kind=kind_noahmp)                :: IniSoilIce             ! zero soil ice
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                     &
              SoilMoisture           => water_soa%state%SoilMoisture           ,& ! in, total soil moisture [m3/m3]
              SoilIce                => water_soa%state%SoilIce                ,& ! in, soil ice content [m3/m3] 
              SoilSfcInflowMean      => water_soa%flux%SoilSfcInflowMean(soa_icol_)       ,& ! in, mean water input on soil surface [m/s]
              SoilMoistureSat        => water_soa%param%SoilMoistureSat        ,& ! in, saturated value of soil moisture [m3/m3]
              SoilMoistureWilt       => water_soa%param%SoilMoistureWilt       ,& ! in, wilting point soil moisture [m3/m3]
              SoilWatDiffusivitySat  => water_soa%param%SoilWatDiffusivitySat  ,& ! in, saturated soil hydraulic diffusivity [m2/s]
              SoilWatConductivitySat => water_soa%param%SoilWatConductivitySat  & ! in, saturated soil hydraulic conductivity [m/s]
              )
! ----------------------------------------------------------------------

    IniSoilIce = 0.0
    IndSoil = 1
    if ( IndInfilMax == 1) then

       ! estimate initial soil hydraulic conductivty and diffusivity (Ki, D(theta) in the equation)
       call SoilDiffusivityConductivityOpt2(noahmp, SoilWatDiffusivity, SoilWatConductivity, &
                                            SoilMoistureWilt(soa_icol_, IndSoil), IniSoilIce, IndSoil)

       ! Sorptivity based on Eq. 10b from Kutílek, Miroslav, and Jana Valentová (1986)
       ! Sorptivity approximations. Transport in Porous Media 1.1, 57-62.
       SoilSorptivity = sqrt(2.0 * (SoilMoistureSat(soa_icol_, IndSoil) - SoilMoistureWilt(soa_icol_, IndSoil)) * &
                             (SoilWatDiffusivitySat(soa_icol_, IndSoil) - SoilWatDiffusivity))

       ! Parameter A in Eq. 9 of Valiantzas (2010) is given by
       SoilWatConductTmp = min(SoilWatConductivity, (2.0/3.0)*SoilWatConductivitySat(soa_icol_, IndSoil))
       SoilWatConductTmp = max(SoilWatConductTmp,   (1.0/3.0)*SoilWatConductivitySat(soa_icol_, IndSoil))

       ! Maximun infiltration rate
       InfilSfcTmp = (1.0/2.0) * SoilSorptivity * (TimeStep**(-1.0/2.0)) + SoilWatConductTmp
       if ( InfilSfcTmp < 0.0) InfilSfcTmp = SoilWatConductivity

    else

       ! estimate initial soil hydraulic conductivty and diffusivity (Ki, D(theta) in the equation)
       call SoilDiffusivityConductivityOpt2(noahmp, SoilWatDiffusivity, SoilWatConductivity, &
                                            SoilMoisture(soa_icol_, IndSoil), SoilIce(soa_icol_, IndSoil), IndSoil)

       ! Sorptivity based on Eq. 10b from Kutílek, Miroslav, and Jana Valentová (1986) 
       ! Sorptivity approximations. Transport in Porous Media 1.1, 57-62.
       SoilSorptivity = sqrt(2.0 * max(0.0, (SoilMoistureSat(soa_icol_, IndSoil)-SoilMoisture(soa_icol_, IndSoil))) * &
                             (SoilWatDiffusivitySat(soa_icol_, IndSoil) - SoilWatDiffusivity))
       ! Parameter A in Eq. 9 of Valiantzas (2010) is given by
       SoilWatConductTmp = min(SoilWatConductivity, (2.0/3.0)*SoilWatConductivitySat(soa_icol_, IndSoil))
       SoilWatConductTmp = max(SoilWatConductTmp,   (1.0/3.0)*SoilWatConductivitySat(soa_icol_, IndSoil))

       ! Maximun infiltration rate
       InfilSfcTmp = (1.0/2.0) * SoilSorptivity * (TimeStep**(-1.0/2.0)) + SoilWatConductTmp

       ! infiltration rate at surface
       if ( SoilWatConductivitySat(soa_icol_, IndSoil) < SoilSfcInflowMean ) then
          InfilSfcTmp = min(SoilSfcInflowMean, InfilSfcTmp)
       else
          InfilSfcTmp = SoilSfcInflowMean
       endif
       ! accumulated infiltration function
       InfilSfcAcc = InfilSfcAcc + InfilSfcTmp

    endif

    end associate

  end subroutine SoilWaterInfilPhilip

end module NoahmpGpuSoilWaterInfilPhilipMod
