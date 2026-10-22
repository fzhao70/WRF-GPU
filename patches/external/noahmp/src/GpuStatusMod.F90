module NoahmpGpuStatusMod
  use Machine, only : kind_noahmp
  implicit none
  private

  integer, parameter, public :: NOAHMP_STATUS_OK = 0
  integer, parameter, public :: NOAHMP_STATUS_WARNING = 1
  integer, parameter, public :: NOAHMP_STATUS_FATAL = 2
  integer, parameter, public :: NOAHMP_STAGE_NONE = 0
  integer, parameter, public :: NOAHMP_STAGE_CONFIG = 1
  integer, parameter, public :: NOAHMP_STAGE_PHENOLOGY = 2
  integer, parameter, public :: NOAHMP_STAGE_ENERGY = 3
  integer, parameter, public :: NOAHMP_STAGE_BALANCE = 4
  integer, parameter, public :: NOAHMP_WARN_SOIL_TYPE_WATER_AT_LAND = 100
  integer, parameter, public :: NOAHMP_WARN_GLACIER_MELTED = 101
  integer, parameter, public :: NOAHMP_ERR_WATER_BALANCE = 201
  integer, parameter, public :: NOAHMP_ERR_SHORTWAVE_BALANCE = 202
  integer, parameter, public :: NOAHMP_ERR_SNICAR_BALANCE = 203
  integer, parameter, public :: NOAHMP_ERR_ENERGY_BALANCE = 204
  integer, parameter, public :: NOAHMP_ERR_NONPOSITIVE_EMITTED_LONGWAVE = 301
  integer, parameter, public :: NOAHMP_ERR_INVALID_DYNAMIC_VEGETATION = 401
  integer, parameter, public :: NOAHMP_ERR_REFERENCE_HEIGHT_CANOPY = 501
  integer, parameter, public :: NOAHMP_ERR_REFERENCE_HEIGHT_BARE = 502
  integer, parameter, public :: NOAHMP_ERR_CANOPY_DISPLACEMENT = 601

  type, public :: noahmp_status_type
    integer :: code = NOAHMP_STATUS_OK
    integer :: severity = NOAHMP_STATUS_OK
    integer :: stage = NOAHMP_STAGE_NONE
    integer :: grid_i = 0
    integer :: grid_j = 0
    real(kind=kind_noahmp) :: value1 = 0.0_kind_noahmp
    real(kind=kind_noahmp) :: value2 = 0.0_kind_noahmp
  end type noahmp_status_type

  public :: NoahmpStatusClear
  public :: NoahmpStatusSet
  public :: NoahmpStatusFailed
  public :: NoahmpStatusHostReport

contains

  pure subroutine NoahmpStatusClear(status)

    !$acc routine seq
    type(noahmp_status_type), intent(out) :: status
    status%code = NOAHMP_STATUS_OK
    status%severity = NOAHMP_STATUS_OK
    status%stage = NOAHMP_STAGE_NONE
    status%grid_i = 0
    status%grid_j = 0
    status%value1 = 0.0_kind_noahmp
    status%value2 = 0.0_kind_noahmp
  end subroutine NoahmpStatusClear

  pure subroutine NoahmpStatusSet(status, code, severity, stage, grid_i, grid_j, value1, value2)

    !$acc routine seq
    type(noahmp_status_type), intent(inout) :: status
    integer, intent(in) :: code, severity, stage, grid_i, grid_j
    real(kind=kind_noahmp), intent(in) :: value1, value2

    ! Retain the first event at a severity, but allow a fatal event to replace
    ! an earlier warning so recoverable input correction cannot hide failure.
    if (status%code /= NOAHMP_STATUS_OK .and. severity <= status%severity) return
    status%code = code
    status%severity = severity
    status%stage = stage
    status%grid_i = grid_i
    status%grid_j = grid_j
    status%value1 = value1
    status%value2 = value2
  end subroutine NoahmpStatusSet

  pure logical function NoahmpStatusFailed(status)

    !$acc routine seq
    type(noahmp_status_type), intent(in) :: status
    NoahmpStatusFailed = status%severity >= NOAHMP_STATUS_FATAL
  end function NoahmpStatusFailed

  subroutine NoahmpStatusHostReport(status)
    type(noahmp_status_type), intent(in) :: status

    if (status%code == NOAHMP_STATUS_OK) return
    write(*,'(a,i0,a,i0,a,i0,a,i0,a,2(es24.16e3,1x))') &
      'NOAHMP_STATUS code=', status%code, ' severity=', status%severity, &
      ' i=', status%grid_i, ' j=', status%grid_j, ' values=', &
      status%value1, status%value2
    if (NoahmpStatusFailed(status)) error stop "fatal Noah-MP column status"
  end subroutine NoahmpStatusHostReport

end module NoahmpGpuStatusMod
