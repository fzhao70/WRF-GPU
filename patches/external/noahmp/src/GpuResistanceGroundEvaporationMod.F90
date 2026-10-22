module NoahmpGpuResistanceGroundEvaporationMod

!!! Compute soil surface resistance to ground evaporation/sublimation
!!! It represents the resistance imposed by the molecular diffusion in soil 
!!! surface (as opposed to aerodynamic resistance computed elsewhere in the model)

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
  use NoahmpGpuEnergySoaVarType, only : energy_soa

  implicit none

contains

  subroutine ResistanceGroundEvaporation(noahmp)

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
    real(kind=kind_noahmp)           :: SoilEvapFac            ! soil water evaporation factor (0- 1)
    real(kind=kind_noahmp)           :: DrySoilThickness       ! Dry-layer thickness [m] for computing RSURF (Sakaguchi and Zeng, 2009)
    real(kind=kind_noahmp)           :: VapDiffuseRed          ! Reduced vapor diffusivity [m2/s] in soil for computing RSURF (SZ09)
    real(kind=kind_noahmp)           :: SoilMatPotentialSfc    ! surface layer soil matric potential [m]
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                         &
              SurfaceType             => config_soa%domain%SurfaceType(soa_icol_)             ,& ! in,  surface type 1-soil; 2-lake
              DepthSoilLayer          => config_soa%domain%DepthSoilLayer          ,& ! in,  depth [m] of layer-bottom from soil surface
              FlagUrban               => config_soa%domain%FlagUrban(soa_icol_)               ,& ! in,  logical flag for urban grid
              OptGroundResistanceEvap => config_soa%nmlist%OptGroundResistanceEvap(soa_icol_) ,& ! in,  options for ground resistance to evaporation/sublimation
              ResistanceSoilExp       => energy_soa%param%ResistanceSoilExp(soa_icol_)        ,& ! in,  exponent in the shape parameter for soil resistance
              ResistanceSnowSfc       => energy_soa%param%ResistanceSnowSfc(soa_icol_)        ,& ! in,  surface resistance for snow [s/m]
              SoilMoistureSat         => water_soa%param%SoilMoistureSat           ,& ! in,  saturated value of soil moisture [m3/m3]
              SoilMoistureWilt        => water_soa%param%SoilMoistureWilt          ,& ! in,  wilting point soil moisture [m3/m3]
              SoilExpCoeffB           => water_soa%param%SoilExpCoeffB             ,& ! in,  soil B parameter
              SoilMatPotentialSat     => water_soa%param%SoilMatPotentialSat       ,& ! in,  saturated soil matric potential [m]
              SoilLiqWater            => water_soa%state%SoilLiqWater              ,& ! in,  soil water content [m3/m3]
              SnowCoverFrac           => water_soa%state%SnowCoverFrac(soa_icol_)             ,& ! in,  snow cover fraction
              SnowDepth               => water_soa%state%SnowDepth(soa_icol_)                 ,& ! in,  snow depth [m]
              TemperatureGrd          => energy_soa%state%TemperatureGrd(soa_icol_)           ,& ! in,  ground temperature [K]
              ResistanceGrdEvap       => energy_soa%state%ResistanceGrdEvap(soa_icol_)        ,& ! out, ground surface resistance [s/m] to evaporation
              RelHumidityGrd          => energy_soa%state%RelHumidityGrd(soa_icol_)            & ! out, raltive humidity in surface soil/snow air space
             )
! ----------------------------------------------------------------------

    ! initialization
    SoilEvapFac = max(0.0, SoilLiqWater(soa_icol_, 1)/SoilMoistureSat(soa_icol_, 1))

    if ( SurfaceType == 2 ) then         ! lake point
       ResistanceGrdEvap = 1.0           ! avoid being divided by 0
       RelHumidityGrd    = 1.0
    else                                 ! soil point
       ! Sakaguchi and Zeng, 2009
       if ( (OptGroundResistanceEvap == 1) .or. (OptGroundResistanceEvap == 4) ) then
          DrySoilThickness  = (-DepthSoilLayer(soa_icol_, 1)) * (exp((1.0 - min(1.0,SoilLiqWater(soa_icol_, 1)/SoilMoistureSat(soa_icol_, 1))) ** &
                                                      ResistanceSoilExp) - 1.0) / (2.71828-1.0)
          VapDiffuseRed     = 2.2e-5 * SoilMoistureSat(soa_icol_, 1) * SoilMoistureSat(soa_icol_, 1) * &
                              (1.0 - SoilMoistureWilt(soa_icol_, 1)/SoilMoistureSat(soa_icol_, 1)) ** (2.0 + 3.0/SoilExpCoeffB(soa_icol_, 1))
          ResistanceGrdEvap = DrySoilThickness / VapDiffuseRed

       ! Sellers (1992) original
       elseif ( OptGroundResistanceEvap == 2 ) then 
          ResistanceGrdEvap = SnowCoverFrac * 1.0 + (1.0 - SnowCoverFrac) * exp(8.25 - 4.225*SoilEvapFac)

       ! Sellers (1992) adjusted to decrease ResistanceGrdEvap for wet soil
       elseif ( OptGroundResistanceEvap == 3 ) then
          ResistanceGrdEvap = SnowCoverFrac * 1.0 + (1.0 - SnowCoverFrac) * exp(8.25 - 6.0*SoilEvapFac) 
       endif

       ! SnowCoverFrac weighted; snow ResistanceGrdEvap set in MPTABLE v3.8
       if ( OptGroundResistanceEvap == 4 ) then
          ResistanceGrdEvap = 1.0 / (SnowCoverFrac * (1.0/ResistanceSnowSfc) + &
                                     (1.0-SnowCoverFrac) * (1.0/max(ResistanceGrdEvap,0.001)))
       endif
       if ( (SoilLiqWater(soa_icol_, 1) < 0.01) .and. (SnowDepth == 0.0) ) ResistanceGrdEvap = 1.0e6

       SoilMatPotentialSfc = -SoilMatPotentialSat(soa_icol_, 1) * &
                             (max(0.01,SoilLiqWater(soa_icol_, 1)) / SoilMoistureSat(soa_icol_, 1)) ** (-SoilExpCoeffB(soa_icol_, 1))
       RelHumidityGrd      = SnowCoverFrac + &
                             (1.0-SnowCoverFrac) * exp(SoilMatPotentialSfc*ConstGravityAcc/(ConstGasWaterVapor*TemperatureGrd))
    endif

    ! urban
    if ( (FlagUrban .eqv. .true.) .and. (SnowDepth == 0.0) ) then
       ResistanceGrdEvap = 1.0e6
    endif

    end associate

  end subroutine ResistanceGroundEvaporation

end module NoahmpGpuResistanceGroundEvaporationMod
