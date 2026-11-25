module NoahmpGpuWaterTableDepthSearchMod

!!! Calculate/search water table depth as on WRF-Hydro/NWM

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine WaterTableDepthSearch(noahmp)

    !$acc routine seq

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: TD_FINDZWAT
! Original code: P. Valayamkunnath (NCAR)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type), intent(inout) :: noahmp

! local variable
    integer                          :: IndSoil              ! loop index 
    integer                          :: IndSatLayer          ! check saturated layer
    real(kind=kind_noahmp)           :: WaterAvailTmp        ! temporary available water
    real(kind=kind_noahmp)           :: WaterTableDepthTmp   ! temporary water table depth [m]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                 &
              NumSoilLayer         => config_soa%domain%NumSoilLayer(soa_icol_)       ,& ! in,    number of soil layers
              DepthSoilLayer       => config_soa%domain%DepthSoilLayer     ,& ! in,    depth [m] of layer-bottom from soil surface
              ThicknessSoilLayer   => config_soa%domain%ThicknessSoilLayer ,& ! in,    soil layer thickness [m]
              SoilMoistureFieldCap => water_soa%param%SoilMoistureFieldCap ,& ! in,    reference soil moisture (field capacity) [m3/m3]
              SoilMoistureWilt     => water_soa%param%SoilMoistureWilt     ,& ! in,    wilting point soil moisture [m3/m3]
              SoilMoisture         => water_soa%state%SoilMoisture         ,& ! inout, total soil moisture [m3/m3]
              WaterTableDepth      => water_soa%state%WaterTableDepth(soa_icol_)       & ! out,   water table depth [m]
             )
! ----------------------------------------------------------------------

    ! initialization
    IndSatLayer   = 0                 ! indicator for sat. layers
    WaterAvailTmp = 0.0               ! set water avail for subsfc rtng = 0.

    ! calculate/search for water table depth
    do IndSoil = NumSoilLayer, 1, -1
       if ( (SoilMoisture(soa_icol_, IndSoil) >= SoilMoistureFieldCap(soa_icol_, IndSoil)) .and. &
            (SoilMoistureFieldCap(soa_icol_, IndSoil) > SoilMoistureWilt(soa_icol_, IndSoil)) ) then
          if ( (IndSatLayer == (IndSoil+1)) .or. (IndSoil == NumSoilLayer) ) IndSatLayer = IndSoil
       endif
    enddo

    if ( IndSatLayer /= 0 ) then
       if ( IndSatLayer /= 1 ) then   ! soil column is partially sat.
          WaterTableDepthTmp = -DepthSoilLayer(soa_icol_, IndSatLayer-1)
       else                           ! soil column is fully saturated to sfc.
          WaterTableDepthTmp = 0.0
       endif
       do IndSoil = IndSatLayer, NumSoilLayer
          WaterAvailTmp = WaterAvailTmp + &
                         (SoilMoisture(soa_icol_, IndSoil) - SoilMoistureFieldCap(soa_icol_, IndSoil)) * ThicknessSoilLayer(soa_icol_, IndSoil)
       enddo
    else                              ! no saturated layers...
       WaterTableDepthTmp = -DepthSoilLayer(soa_icol_, NumSoilLayer)
       IndSatLayer        = NumSoilLayer + 1
    endif

    WaterTableDepth = WaterTableDepthTmp

    end associate

  end subroutine WaterTableDepthSearch

end module NoahmpGpuWaterTableDepthSearchMod
