module NoahmpGpuSoilWaterTranspirationMod

!!! compute soil water transpiration factor that will be used for 
!!! stomata resistance and evapotranspiration calculations

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine SoilWaterTranspiration(noahmp)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: None (embedded in ENERGY subroutine)
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

! in & out variables
    type(noahmp_type), intent(inout) :: noahmp

! local variables
    integer                          :: IndSoil       ! loop index
    real(kind=kind_noahmp)           :: SoilWetFac    ! temporary variable
    real(kind=kind_noahmp)           :: MinThr        ! minimum threshold to prevent divided by zero
    integer :: soa_icol_
    integer :: nmp_k

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                             &
              SurfaceType               => config_soa%domain%SurfaceType(soa_icol_)               ,& ! in,  surface type 1-soil; 2-lake
              ThicknessSnowSoilLayer    => config_soa%domain%ThicknessSnowSoilLayer    ,& ! in,  thickness of snow/soil layers [m]
              DepthSoilLayer            => config_soa%domain%DepthSoilLayer            ,& ! in,  depth [m] of layer-bottom from soil surface
              OptSoilWaterTranspiration => config_soa%nmlist%OptSoilWaterTranspiration(soa_icol_) ,& ! in,  option for soil moisture factor for stomatal resistance & ET
              NumSoilLayerRoot          => water_soa%param%NumSoilLayerRoot(soa_icol_)            ,& ! in,  number of soil layers with root present
              SoilMoistureWilt          => water_soa%param%SoilMoistureWilt            ,& ! in,  wilting point soil moisture [m3/m3]
              SoilMoistureFieldCap      => water_soa%param%SoilMoistureFieldCap        ,& ! in,  reference soil moisture (field capacity) [m3/m3]
              SoilMatPotentialWilt      => water_soa%param%SoilMatPotentialWilt(soa_icol_)        ,& ! in,  soil metric potential for wilting point [m]
              SoilMatPotentialSat       => water_soa%param%SoilMatPotentialSat         ,& ! in,  saturated soil matric potential [m]
              SoilMoistureSat           => water_soa%param%SoilMoistureSat             ,& ! in,  saturated value of soil moisture [m3/m3]
              SoilExpCoeffB             => water_soa%param%SoilExpCoeffB               ,& ! in,  soil B parameter              
              SoilLiqWater              => water_soa%state%SoilLiqWater                ,& ! in,  soil water content [m3/m3]
              SoilTranspFac             => water_soa%state%SoilTranspFac               ,& ! out, soil water transpiration factor (0 to 1)
              SoilTranspFacAcc          => water_soa%state%SoilTranspFacAcc(soa_icol_)            ,& ! out, accumulated soil water transpiration factor (0 to 1)
              SoilMatPotential          => water_soa%state%SoilMatPotential             & ! out, soil matrix potential [m]
             )
! ----------------------------------------------------------------------

    ! soil moisture factor controlling stomatal resistance and evapotranspiration
    MinThr         = 1.0e-6
    SoilTranspFacAcc = 0.0

    ! only for soil point
    if ( SurfaceType ==1 ) then
       do IndSoil = 1, NumSoilLayerRoot
          if ( OptSoilWaterTranspiration == 1 ) then  ! Noah
             SoilWetFac                = (SoilLiqWater(soa_icol_, IndSoil) - SoilMoistureWilt(soa_icol_, IndSoil)) / &
                                         (SoilMoistureFieldCap(soa_icol_, IndSoil) - SoilMoistureWilt(soa_icol_, IndSoil))
          endif
          if ( OptSoilWaterTranspiration == 2 ) then  ! CLM
             SoilMatPotential(soa_icol_, IndSoil) = max(SoilMatPotentialWilt, -SoilMatPotentialSat(soa_icol_, IndSoil) * &
                                            (max(0.01,SoilLiqWater(soa_icol_, IndSoil))/SoilMoistureSat(soa_icol_, IndSoil)) ** &
                                            (-SoilExpCoeffB(soa_icol_, IndSoil)))
             SoilWetFac                = (1.0 - SoilMatPotential(soa_icol_, IndSoil)/SoilMatPotentialWilt) / &
                                         (1.0 + SoilMatPotentialSat(soa_icol_, IndSoil)/SoilMatPotentialWilt)
          endif
          if ( OptSoilWaterTranspiration == 3 ) then  ! SSiB
             SoilMatPotential(soa_icol_, IndSoil) = max(SoilMatPotentialWilt, -SoilMatPotentialSat(soa_icol_, IndSoil) * &
                                            (max(0.01,SoilLiqWater(soa_icol_, IndSoil))/SoilMoistureSat(soa_icol_, IndSoil)) ** &
                                            (-SoilExpCoeffB(soa_icol_, IndSoil)))
             SoilWetFac                = 1.0 - exp(-5.8*(log(SoilMatPotentialWilt/SoilMatPotential(soa_icol_, IndSoil))))
          endif
          SoilWetFac                   = min(1.0, max(0.0,SoilWetFac))

          SoilTranspFac(soa_icol_, IndSoil)       = max(MinThr, ThicknessSnowSoilLayer(soa_icol_, IndSoil) / &
                                            (-DepthSoilLayer(soa_icol_, NumSoilLayerRoot)) * SoilWetFac)
          SoilTranspFacAcc             = SoilTranspFacAcc + SoilTranspFac(soa_icol_, IndSoil)
       enddo

       SoilTranspFacAcc = max(MinThr, SoilTranspFacAcc)
       ! phase22/05: explicit loop; the strided-section expression made a device-heap temporary (malloc/free)
       do nmp_k = 1, NumSoilLayerRoot
          SoilTranspFac(soa_icol_, nmp_k) = SoilTranspFac(soa_icol_, nmp_k) / SoilTranspFacAcc
       enddo
    endif

    end associate

  end subroutine SoilWaterTranspiration

end module NoahmpGpuSoilWaterTranspirationMod
