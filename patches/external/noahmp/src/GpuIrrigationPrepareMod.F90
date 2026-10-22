module NoahmpGpuIrrigationPrepareMod

!!! Prepare dynamic irrigation variables and trigger irrigation based on conditions

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuIrrigationTriggerMod, only : IrrigationTrigger
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa

  implicit none

contains

  subroutine IrrigationPrepare(noahmp)

! ------------------------ Code history --------------------------------------------------
! Original Noah-MP subroutine: None (embedded in NOAHMP_SFLX
! Original code: P. Valayamkunnath (NCAR) <prasanth@ucar.edu> (08/06/2020)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! ----------------------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    integer :: soa_icol_

! local variable

! ----------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                       &
              FlagCropland            => config_soa%domain%FlagCropland(soa_icol_)          ,& ! in,    flag to identify croplands
              FlagSoilProcess         => config_soa%domain%FlagSoilProcess(soa_icol_)       ,& ! in,    flag to calculate soil processes
              OptIrrigationMethod     => config_soa%nmlist%OptIrrigationMethod(soa_icol_)   ,& ! in,    irrigation method option
              IrriFracThreshold       => water_soa%param%IrriFracThreshold(soa_icol_)       ,& ! in,    irrigation fraction threshold
              IrriStopPrecipThr       => water_soa%param%IrriStopPrecipThr(soa_icol_)       ,& ! in,    maximum precipitation to stop irrigation trigger
              IrrigationFracGrid      => water_soa%state%IrrigationFracGrid(soa_icol_)      ,& ! in,    total input irrigation fraction of a grid
              IrrigationAmtSprinkler  => water_soa%state%IrrigationAmtSprinkler(soa_icol_)  ,& ! inout, irrigation water amount [m] to be applied, Sprinkler
              IrrigationAmtFlood      => water_soa%state%IrrigationAmtFlood(soa_icol_)      ,& ! inout, flood irrigation water amount [m]
              IrrigationAmtMicro      => water_soa%state%IrrigationAmtMicro(soa_icol_)      ,& ! inout, micro irrigation water amount [m]
              RainfallRefHeight       => water_soa%flux%RainfallRefHeight(soa_icol_)        ,& ! inout, rainfall [mm/s] at reference height
              IrrigationFracSprinkler => water_soa%state%IrrigationFracSprinkler(soa_icol_) ,& ! out,   sprinkler irrigation fraction (0 to 1)
              IrrigationFracMicro     => water_soa%state%IrrigationFracMicro(soa_icol_)     ,& ! out,   fraction of grid under micro irrigation (0 to 1)
              IrrigationFracFlood     => water_soa%state%IrrigationFracFlood(soa_icol_)      & ! out,   fraction of grid under flood irrigation (0 to 1)
             )
! ----------------------------------------------------------------------

    ! if OptIrrigationMethod = 0 and if methods are unknown for certain area, then use sprinkler irrigation method
    if ( (OptIrrigationMethod == 0) .and. (IrrigationFracSprinkler == 0.0) .and. (IrrigationFracMicro == 0.0) &
         .and. (IrrigationFracFlood == 0.0) .and. (IrrigationFracGrid >= IrriFracThreshold) ) then
       IrrigationFracSprinkler = 1.0
    endif

    ! choose method based on user namelist choice
    if ( OptIrrigationMethod == 1 ) then
       IrrigationFracSprinkler = 1.0
       IrrigationFracMicro     = 0.0
       IrrigationFracFlood     = 0.0
    elseif ( OptIrrigationMethod == 2 ) then
       IrrigationFracSprinkler = 0.0
       IrrigationFracMicro     = 1.0
       IrrigationFracFlood     = 0.0
    elseif ( OptIrrigationMethod == 3 ) then
       IrrigationFracSprinkler = 0.0
       IrrigationFracMicro     = 0.0
       IrrigationFracFlood     = 1.0
    endif

    ! trigger irrigation only at soil water timestep to be consistent for solving soil water
    if ( FlagSoilProcess .eqv. .true. ) then
       if ( (FlagCropland .eqv. .true.) .and. (IrrigationFracGrid >= IrriFracThreshold) .and. &
            (RainfallRefHeight < (IrriStopPrecipThr/3600.0)) .and. &
            ((IrrigationAmtSprinkler+IrrigationAmtMicro+IrrigationAmtFlood) == 0.0) ) then
          call IrrigationTrigger(noahmp)
       endif

       ! set irrigation off if larger than IrriStopPrecipThr mm/h for this time step and irr triggered last time step
       if ( (RainfallRefHeight >= (IrriStopPrecipThr/3600.0)) .or. (IrrigationFracGrid < IrriFracThreshold) ) then
          IrrigationAmtSprinkler = 0.0
          IrrigationAmtMicro     = 0.0
          IrrigationAmtFlood     = 0.0
       endif
    endif

    end associate

  end subroutine IrrigationPrepare

end module NoahmpGpuIrrigationPrepareMod
