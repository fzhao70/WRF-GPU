module NoahmpGpuMainMod

! S4 GENERATED DEFAULT-DISPATCH CLONE: unsupported callees are physically absent.
! Source file: NoahmpMainMod.F90; regenerate with generate_s4_specialized.py.

!!! Main NoahMP module including all column model processes
!!! atmos forcing -> canopy intercept -> precip heat advect -> main energy -> main water -> main biogeochemistry -> balance check

  use Machine
  use NoahmpGpuVarType
  use ConstantDefineMod
  use NoahmpGpuAtmosForcingMod,            only : ProcessAtmosForcing
  use NoahmpGpuGeneralInitMod,             only : GeneralInit
  use NoahmpGpuPhenologyMainMod,           only : PhenologyMain
  use NoahmpGpuCanopyWaterInterceptMod,    only : CanopyWaterIntercept
  use NoahmpGpuPrecipitationHeatAdvectMod, only : PrecipitationHeatAdvect
  use NoahmpGpuEnergyMainMod,              only : EnergyMain
  use NoahmpGpuWaterMainMod,               only : WaterMain
  use NoahmpGpuBiochemNatureVegMainMod,    only : BiochemNatureVegMain
  use NoahmpGpuBalanceErrorCheckMod,       only : BalanceWaterInit, BalanceWaterCheck, BalanceEnergyCheck 
  use NoahmpGpuStatusMod, only : noahmp_status_type, NoahmpStatusFailed
  use NoahmpGpuConfigSoaVarType, only : config_soa
  use NoahmpGpuWaterSoaVarType, only : water_soa
 
  implicit none

contains

  subroutine NoahmpMain(noahmp, status)

    !$acc routine seq

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: NOAHMP_SFLX
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: status
    integer :: soa_icol_

! --------------------------------------------------------------------
    soa_icol_ = noahmp%config%domain%ColumnIndex
    associate(                                                                     &
              FlagDynamicVeg         => config_soa%domain%FlagDynamicVeg(soa_icol_)       ,& ! in,    flag to activate dynamic vegetation model
              FlagDynamicCrop        => config_soa%domain%FlagDynamicCrop(soa_icol_)      ,& ! in,    flag to activate dynamic crop model
              OptCropModel           => config_soa%nmlist%OptCropModel(soa_icol_)         ,& ! in,    option for crop model
              IrrigationAmtSprinkler => water_soa%state%IrrigationAmtSprinkler(soa_icol_) ,& ! inout, irrigation water amount [m] for sprinkler
              FlagCropland           => config_soa%domain%FlagCropland(soa_icol_)          & ! out,   flag to identify croplands
             )
! ----------------------------------------------------------------------

    !---------------------------------------------------------------------
    ! Atmospheric forcing processing
    !--------------------------------------------------------------------- 

    call ProcessAtmosForcing(noahmp)

    !---------------------------------------------------------------------
    ! General initialization to prepare key variables
    !--------------------------------------------------------------------- 

    call GeneralInit(noahmp)

    !---------------------------------------------------------------------
    ! Prepare for water balance check
    !--------------------------------------------------------------------- 

    call BalanceWaterInit(noahmp)

    !---------------------------------------------------------------------
    ! Phenology
    !--------------------------------------------------------------------- 

    call PhenologyMain(noahmp, status)
    if (NoahmpStatusFailed(status)) return

    !---------------------------------------------------------------------
    ! Irrigation prepare including trigger
    !--------------------------------------------------------------------- 


    !---------------------------------------------------------------------
    ! Sprinkler irrigation
    !--------------------------------------------------------------------- 

    ! call sprinkler irrigation before canopy process to have canopy interception

    !---------------------------------------------------------------------
    ! Canopy water interception and precip heat advection
    !--------------------------------------------------------------------- 

    call CanopyWaterIntercept(noahmp)
    call PrecipitationHeatAdvect(noahmp)

    !---------------------------------------------------------------------
    ! Energy processes
    !--------------------------------------------------------------------- 

    call EnergyMain(noahmp, status)
    if (NoahmpStatusFailed(status)) return

    !---------------------------------------------------------------------
    ! Water processes
    !--------------------------------------------------------------------- 

    call WaterMain(noahmp)

    !---------------------------------------------------------------------
    ! Biochem processes (crop and carbon)
    !--------------------------------------------------------------------- 

    ! for generic vegetation
    if ( FlagDynamicVeg .eqv. .true. ) call BiochemNatureVegMain(noahmp)
   
    ! for explicit crop treatment

    !---------------------------------------------------------------------
    ! Error check for energy and water balance
    !--------------------------------------------------------------------- 

    call BalanceWaterCheck(noahmp, status)
    if (NoahmpStatusFailed(status)) return
    call BalanceEnergyCheck(noahmp, status) 

    !---------------------------------------------------------------------
    ! End of all NoahMP column processes
    !--------------------------------------------------------------------- 

    end associate

  end subroutine NoahmpMain

end module NoahmpGpuMainMod
