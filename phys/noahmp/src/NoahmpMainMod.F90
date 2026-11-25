module NoahmpMainMod

!!! Main NoahMP module including all column model processes
!!! atmos forcing -> canopy intercept -> precip heat advect -> main energy -> main water -> main biogeochemistry -> balance check

  use Machine
  use NoahmpVarType
  use ConstantDefineMod
  use AtmosForcingMod,            only : ProcessAtmosForcing
  use GeneralInitMod,             only : GeneralInit
  use PhenologyMainMod,           only : PhenologyMain
  use IrrigationPrepareMod,       only : IrrigationPrepare
  use IrrigationSprinklerMod,     only : IrrigationSprinkler
  use CanopyWaterInterceptMod,    only : CanopyWaterIntercept
  use PrecipitationHeatAdvectMod, only : PrecipitationHeatAdvect
  use EnergyMainMod,              only : EnergyMain
  use WaterMainMod,               only : WaterMain
  use BiochemNatureVegMainMod,    only : BiochemNatureVegMain
  use BiochemCropMainMod,         only : BiochemCropMain
  use BalanceErrorCheckMod,       only : BalanceWaterInit, BalanceWaterCheck, BalanceEnergyCheck 
 
  implicit none

contains

#ifdef NOAHMP_PROFILE
  subroutine NoahmpMain(noahmp, ProfileDetail, ProfileTimeStep, ProfileSample)
#else
  subroutine NoahmpMain(noahmp)
#endif

! ------------------------ Code history -----------------------------------
! Original Noah-MP subroutine: NOAHMP_SFLX
! Original code: Guo-Yue Niu and Noah-MP team (Niu et al. 2011)
! Refactered code: C. He, P. Valayamkunnath, & refactor team (He et al. 2023)
! -------------------------------------------------------------------------

    implicit none

    type(noahmp_type), intent(inout) :: noahmp
#ifdef NOAHMP_PROFILE
    logical, intent(in), optional :: ProfileDetail
    integer, intent(in), optional :: ProfileTimeStep
    integer, intent(in), optional :: ProfileSample
    logical :: profile_this
    integer :: profile_stage
    integer :: profile_step
    integer :: profile_sample
    integer(kind=8) :: profile_clock(0:11)
    integer(kind=8) :: profile_rate
    real(kind=8) :: profile_seconds(12)
    character(len=1024) :: profile_line

    profile_this = .false.
    if (present(ProfileDetail)) profile_this = ProfileDetail
    profile_step = 0
    if (present(ProfileTimeStep)) profile_step = ProfileTimeStep
    profile_sample = 0
    if (present(ProfileSample)) profile_sample = ProfileSample
    if (profile_this) then
       call system_clock(count=profile_clock(0), count_rate=profile_rate)
       profile_rate = max(profile_rate, 1_8)
    endif
#endif

! --------------------------------------------------------------------
    associate(                                                                     &
              FlagDynamicVeg         => noahmp%config%domain%FlagDynamicVeg       ,& ! in,    flag to activate dynamic vegetation model
              FlagDynamicCrop        => noahmp%config%domain%FlagDynamicCrop      ,& ! in,    flag to activate dynamic crop model
              OptCropModel           => noahmp%config%nmlist%OptCropModel         ,& ! in,    option for crop model
              IrrigationAmtSprinkler => noahmp%water%state%IrrigationAmtSprinkler ,& ! inout, irrigation water amount [m] for sprinkler
              FlagCropland           => noahmp%config%domain%FlagCropland          & ! out,   flag to identify croplands
             )
! ----------------------------------------------------------------------

    !---------------------------------------------------------------------
    ! Atmospheric forcing processing
    !--------------------------------------------------------------------- 

    call ProcessAtmosForcing(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(1))
#endif
    !---------------------------------------------------------------------
    ! General initialization to prepare key variables
    !--------------------------------------------------------------------- 

    call GeneralInit(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(2))
#endif
    !---------------------------------------------------------------------
    ! Prepare for water balance check
    !--------------------------------------------------------------------- 

    call BalanceWaterInit(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(3))
#endif
    !---------------------------------------------------------------------
    ! Phenology
    !--------------------------------------------------------------------- 

    call PhenologyMain(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(4))
#endif
    !---------------------------------------------------------------------
    ! Irrigation prepare including trigger
    !--------------------------------------------------------------------- 

    call IrrigationPrepare(noahmp)

    !---------------------------------------------------------------------
    ! Sprinkler irrigation
    !--------------------------------------------------------------------- 

    ! call sprinkler irrigation before canopy process to have canopy interception
    if ( (FlagCropland .eqv. .true.) .and. (IrrigationAmtSprinkler > 0.0) ) &
       call IrrigationSprinkler(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(5))
#endif
    !---------------------------------------------------------------------
    ! Canopy water interception and precip heat advection
    !--------------------------------------------------------------------- 

    call CanopyWaterIntercept(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(6))
#endif
    call PrecipitationHeatAdvect(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(7))
#endif
    !---------------------------------------------------------------------
    ! Energy processes
    !--------------------------------------------------------------------- 

    call EnergyMain(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(8))
#endif
    !---------------------------------------------------------------------
    ! Water processes
    !--------------------------------------------------------------------- 

    call WaterMain(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(9))
#endif
    !---------------------------------------------------------------------
    ! Biochem processes (crop and carbon)
    !--------------------------------------------------------------------- 

    ! for generic vegetation
    if ( FlagDynamicVeg .eqv. .true. ) call BiochemNatureVegMain(noahmp)
   
    ! for explicit crop treatment
    if ( (OptCropModel == 1) .and. (FlagDynamicCrop .eqv. .true.) ) &
       call BiochemCropMain(noahmp)

#ifdef NOAHMP_PROFILE
    if (profile_this) call system_clock(count=profile_clock(10))
#endif
    !---------------------------------------------------------------------
    ! Error check for energy and water balance
    !--------------------------------------------------------------------- 

    call BalanceWaterCheck(noahmp)
    call BalanceEnergyCheck(noahmp) 

#ifdef NOAHMP_PROFILE
    if (profile_this) then
       call system_clock(count=profile_clock(11))
       do profile_stage = 1, 11
          profile_seconds(profile_stage) = &
               real(profile_clock(profile_stage) - profile_clock(profile_stage-1), kind=8) / &
               real(profile_rate, kind=8)
       enddo
       profile_seconds(12) = real(profile_clock(11) - profile_clock(0), kind=8) / &
                             real(profile_rate, kind=8)
       write(profile_line,'(A,I0,A,I0,A,I0,A,I0,12(A,ES24.16E3))') &
            'NOAHMP_PROFILE_CORE_V1 step=', profile_step, &
            ' sample=', profile_sample, &
            ' i=', noahmp%config%domain%GridIndexI, &
            ' j=', noahmp%config%domain%GridIndexJ, &
            ' atmos_s=',        profile_seconds(1), &
            ' general_s=',      profile_seconds(2), &
            ' balance_init_s=', profile_seconds(3), &
            ' phenology_s=',    profile_seconds(4), &
            ' irrigation_s=',   profile_seconds(5), &
            ' canopy_s=',       profile_seconds(6), &
            ' precip_heat_s=',  profile_seconds(7), &
            ' energy_s=',       profile_seconds(8), &
            ' water_s=',        profile_seconds(9), &
            ' biochem_s=',      profile_seconds(10), &
            ' balance_check_s=',profile_seconds(11), &
            ' total_s=',        profile_seconds(12)
       write(*,'(A)') trim(profile_line)
    endif
#endif
    !---------------------------------------------------------------------
    ! End of all NoahMP column processes
    !--------------------------------------------------------------------- 

    end associate

  end subroutine NoahmpMain

end module NoahmpMainMod
