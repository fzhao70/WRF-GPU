module NoahmpGpuSoilWaterInfilSmithParlangeMod

!!! Compute soil surface infiltration rate based on Smith-Parlange equation
!!! Reference: Smith, R.E. (2002), Infiltration Theory for Hydrologic Applications

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuSoilHydraulicPropertyMod, only : SoilDiffusivityConductivityOpt2
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuConfigSoaVarType, only : config_soa

  implicit none

contains

  subroutine SoilWaterInfilSmithParlange(noahmp, IndInfilMax, InfilSfcAcc, InfilSfcTmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: SMITH_PARLANGE_INFIL
! Original code: Prasanth Valayamkunnath <prasanth@ucar.edu>
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variabls
    type(noahmp_type)     , intent(inout) :: noahmp
    integer               , intent(in)    :: IndInfilMax           ! check for maximum infiltration at SoilMoistureWilt 
    real(kind=kind_noahmp), intent(inout) :: InfilSfcAcc           ! accumulated infiltration rate [m/s]
    real(kind=kind_noahmp), intent(out)   :: InfilSfcTmp           ! surface infiltration rate [m/s]

! local variables
    integer                               :: IndSoil               ! soil layer index
    real(kind=kind_noahmp)                :: SoilWatDiffusivity    ! soil water diffusivity [m2/s]
    real(kind=kind_noahmp)                :: SoilWatConductivity   ! soil water conductivity [m/s]
    real(kind=kind_noahmp)                :: InfilFacTmp           ! temporary infiltrability variable
    real(kind=kind_noahmp)                :: WeighFac              ! smith-parlang weighing parameter
    real(kind=kind_noahmp)                :: IniSoilIce            ! zero soil ice
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                     &
              DepthSoilLayer         => config_soa%domain%DepthSoilLayer       ,& ! in, depth [m] of layer-bottom from soil surface
              SoilMoisture           => water_soa%state%SoilMoisture           ,& ! in, total soil moisture [m3/m3]
              SoilIce                => water_soa%state%SoilIce                ,& ! in, soil ice content [m3/m3] 
              SoilSfcInflowMean      => water_soa%flux%SoilSfcInflowMean(soa_icol_)       ,& ! in, mean water input on soil surface [m/s]
              SoilMoistureSat        => water_soa%param%SoilMoistureSat        ,& ! in, saturated value of soil moisture [m3/m3]
              SoilMoistureWilt       => water_soa%param%SoilMoistureWilt       ,& ! in, wilting point soil moisture [m3/m3]
              SoilWatConductivitySat => water_soa%param%SoilWatConductivitySat ,& ! in, saturated soil hydraulic conductivity [m/s]
              InfilCapillaryDynVic   => water_soa%param%InfilCapillaryDynVic(soa_icol_)    & ! in, DVIC Mean Capillary Drive [m] for infiltration models
              )
! ----------------------------------------------------------------------

    ! smith-parlang weighing parameter, Gamma
    WeighFac   = 0.82
    IniSoilIce = 0.0
    IndSoil    = 1

    ! check whether we are estimating infiltration for current SoilMoisture(soa_icol_, :) or SoilMoistureWilt(soa_icol_, :)
    if ( IndInfilMax == 1 ) then ! not active for now as the maximum infiltration is estimated based on table values

       ! estimate initial soil hydraulic conductivty (Ki in the equation) (m/s)
       call SoilDiffusivityConductivityOpt2(noahmp, SoilWatDiffusivity, SoilWatConductivity, &
                                            SoilMoistureWilt(soa_icol_, IndSoil), IniSoilIce, IndSoil)

       ! Maximum infiltrability based on the Eq. 6.25. (m/s)
       InfilFacTmp = InfilCapillaryDynVic * (SoilMoistureSat(soa_icol_, IndSoil) - SoilMoistureWilt(soa_icol_, IndSoil)) * &
                     (-1.0) * DepthSoilLayer(soa_icol_, IndSoil)
       InfilSfcTmp = SoilWatConductivitySat(soa_icol_, IndSoil) + (WeighFac*(SoilWatConductivitySat(soa_icol_, IndSoil)-SoilWatConductivity) / &
                                                       (exp(WeighFac*1.0e-05/InfilFacTmp) - 1.0))

       ! infiltration rate at surface
       if ( SoilWatConductivitySat(soa_icol_, IndSoil) < SoilSfcInflowMean ) then
          InfilSfcTmp = min(SoilSfcInflowMean, InfilSfcTmp)
       else
          InfilSfcTmp = SoilSfcInflowMean
       endif
       if ( InfilSfcTmp < 0.0 ) InfilSfcTmp = SoilWatConductivity

    else

       ! estimate initial soil hydraulic conductivty (Ki in the equation) (m/s)
       call SoilDiffusivityConductivityOpt2(noahmp, SoilWatDiffusivity, SoilWatConductivity, &
                                            SoilMoisture(soa_icol_, IndSoil), SoilIce(soa_icol_, IndSoil), IndSoil)

       ! Maximum infiltrability based on the Eq. 6.25. (m/s)
       InfilFacTmp = InfilCapillaryDynVic * max(0.0, (SoilMoistureSat(soa_icol_, IndSoil) - SoilMoisture(soa_icol_, IndSoil))) * &
                     (-1.0) * DepthSoilLayer(soa_icol_, IndSoil)
       if ( InfilFacTmp == 0.0 ) then ! infiltration at surface == saturated hydraulic conductivity
          InfilSfcTmp = SoilWatConductivity
       else
          InfilSfcTmp = SoilWatConductivitySat(soa_icol_, IndSoil) + (WeighFac*(SoilWatConductivitySat(soa_icol_, IndSoil)-SoilWatConductivity) / &
                                                          (exp(WeighFac*InfilSfcAcc/InfilFacTmp) - 1.0))
       endif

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

  end subroutine SoilWaterInfilSmithParlange

end module NoahmpGpuSoilWaterInfilSmithParlangeMod
