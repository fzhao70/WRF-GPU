#!/usr/bin/env python3
"""Phase 22/05: instrument NoahmpGpuDriverMod.F90 (track copy only) with run-time selectable prototypes.

Env variables read once per process (printed as NMP_MODES):
  NMP_SORT       0 = original row-major land list; 1 = stable sort by (IVGTYP, ISLTYP); 2 = deterministic shuffle
                 (control: destroys (I,J) locality); 3 = stable sort by IVGTYP only
  NMP_SPLIT      0 = monolithic column kernel (production); 1 = 3 kernels (in / physics / out);
                 2 = 6 kernels (in / glacier / pre / energy / water+bio+balance / out)
  NMP_TIME       1 = print per-step wall time of each Noah-MP kernel (launches are synchronous)
  NMP_SWEEP_STEP k > 0: at ITIMESTEP == k, re-launch the column kernel(s) on the first n columns for a list of n
                 (3 reps each) and print the times (timing-only: the extra launches advance the land state again)
Usage: patch_driver.py <orig.F90> <out.F90>
"""
import sys

src = open(sys.argv[1]).read()

def rep(old, new, count=1):
    global src
    n = src.count(old)
    if n != count:
        sys.exit(f'pattern found {n} times, expected {count}:\n{old}')
    src = src.replace(old, new)

rep("  use NoahmpGpuMainGlacierMod, only : NoahmpMainGlacier\n  implicit none\n  private\n",
    """  use NoahmpGpuMainGlacierMod, only : NoahmpMainGlacier
  use NoahmpGpuAtmosForcingMod, only : ProcessAtmosForcing
  use NoahmpGpuGeneralInitMod, only : GeneralInit
  use NoahmpGpuPhenologyMainMod, only : PhenologyMain
  use NoahmpGpuCanopyWaterInterceptMod, only : CanopyWaterIntercept
  use NoahmpGpuPrecipitationHeatAdvectMod, only : PrecipitationHeatAdvect
  use NoahmpGpuEnergyMainMod, only : EnergyMain
  use NoahmpGpuWaterMainMod, only : WaterMain
  use NoahmpGpuBiochemNatureVegMainMod, only : BiochemNatureVegMain
  use NoahmpGpuBalanceErrorCheckMod, only : BalanceWaterInit, BalanceWaterCheck, BalanceEnergyCheck
  use NoahmpGpuStatusMod, only : NoahmpStatusFailed
  implicit none
  private
""")

rep("  logical, save :: state_present = .false., config_valid = .false.\n",
    """  logical, save :: state_present = .false., config_valid = .false.
  ! Phase 22/05 prototypes (track only)
  integer, save :: nmp_modes_read = 0, nmp_sort = 0, nmp_split = 0, nmp_time = 0, nmp_sweep_step = 0
  integer, save :: nmp_noupdout = 0
""")

rep("""        ColumnList(1,c) = I
        ColumnList(2,c) = J
      end do
    end do
  end subroutine NoahmpBuildColumnList
""", """        ColumnList(1,c) = I
        ColumnList(2,c) = J
      end do
    end do
    call NoahmpReadModes()
    if (nmp_sort > 0) call NoahmpSortColumns(NoahmpIO)
  end subroutine NoahmpBuildColumnList

  subroutine NoahmpReadModes()
    character(len=64) :: buf
    integer :: ln, ios
    if (nmp_modes_read /= 0) return
    nmp_modes_read = 1
    call get_environment_variable('NMP_SORT', buf, ln, ios)
    if (ios == 0 .and. ln > 0) read(buf, *, iostat=ios) nmp_sort
    call get_environment_variable('NMP_SPLIT', buf, ln, ios)
    if (ios == 0 .and. ln > 0) read(buf, *, iostat=ios) nmp_split
    call get_environment_variable('NMP_TIME', buf, ln, ios)
    if (ios == 0 .and. ln > 0) read(buf, *, iostat=ios) nmp_time
    call get_environment_variable('NMP_SWEEP_STEP', buf, ln, ios)
    if (ios == 0 .and. ln > 0) read(buf, *, iostat=ios) nmp_sweep_step
    call get_environment_variable('NMP_NOUPDOUT', buf, ln, ios)
    if (ios == 0 .and. ln > 0) read(buf, *, iostat=ios) nmp_noupdout
    write(*,'(a,5(1x,i0))') 'NMP_MODES sort split time sweep_step noupdout', nmp_sort, nmp_split, nmp_time, &
      nmp_sweep_step, nmp_noupdout
  end subroutine NoahmpReadModes

  subroutine NoahmpSortColumns(NoahmpIO)
    type(NoahmpIO_type), intent(in) :: NoahmpIO
    integer, allocatable :: key(:), tmp(:,:), cnt(:)
    integer :: c, k, kmax, r, s(2)
    integer(kind=8) :: seed
    if (ncol < 2) return
    if (nmp_sort == 2) then
      seed = 12345_8
      do c = ncol, 2, -1
        seed = mod(seed*1103515245_8 + 12345_8, 2147483648_8)
        r = 1 + int(mod(seed, int(c,8)))
        s = ColumnList(:,c)
        ColumnList(:,c) = ColumnList(:,r)
        ColumnList(:,r) = s
      end do
      write(*,'(a,i0)') 'NMP_SORT shuffled ncol=', ncol
      return
    end if
    allocate(key(ncol), tmp(2,ncol))
    do c = 1, ncol
      if (nmp_sort == 3) then
        key(c) = max(0, NoahmpIO%IVGTYP(ColumnList(1,c),ColumnList(2,c)))
      else
        key(c) = max(0, NoahmpIO%IVGTYP(ColumnList(1,c),ColumnList(2,c)))*64 + &
                 max(0, min(63, NoahmpIO%ISLTYP(ColumnList(1,c),ColumnList(2,c))))
      end if
    end do
    kmax = maxval(key)
    allocate(cnt(0:kmax+1))
    cnt = 0
    do c = 1, ncol
      cnt(key(c)+1) = cnt(key(c)+1) + 1
    end do
    do k = 1, kmax+1
      cnt(k) = cnt(k) + cnt(k-1)
    end do
    do c = 1, ncol
      cnt(key(c)) = cnt(key(c)) + 1
      tmp(:, cnt(key(c))) = ColumnList(:, c)
    end do
    ColumnList = tmp
    write(*,'(a,i0,a,i0)') 'NMP_SORT sorted mode=', nmp_sort, ' ncol=', ncol
    deallocate(key, tmp, cnt)
  end subroutine NoahmpSortColumns
""")

rep("""    !$acc parallel loop gang vector vector_length(32) &
    !$acc& present(column_state, status, ColumnList, parameters, NoahmpIO)
    do c = 1, ncol
      if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
      call NoahmpGpuDriverColumn(column_state(c), NoahmpIO, ColumnList(1,c), ColumnList(2,c), status(c), parameters)
    end do
    !$acc end parallel loop
    !$acc update self(status)
""", """    call NoahmpGpuLaunch(NoahmpIO, ncol, NoahmpIO%ITIMESTEP, .true.)
    if (nmp_sweep_step > 0 .and. NoahmpIO%ITIMESTEP == nmp_sweep_step) call NoahmpGpuSweep(NoahmpIO)
    !$acc update self(status)
""")

rep("""    call NoahmpGpuUpdateRequiredOutputs(NoahmpIO)

    config_valid = .true.
""", """    ! NMP_NOUPDOUT=1: skip the per-step whole-domain update self of ~150 outputs (mem:managed: a prefetch to host)
    if (nmp_noupdout == 0) call NoahmpGpuUpdateRequiredOutputs(NoahmpIO)

    config_valid = .true.
""")

rep("""  subroutine NoahmpGpuInitializeColumnConfig(NoahmpIO)
""", """  subroutine NoahmpGpuLaunch(NoahmpIO, n, step, record)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer, intent(in) :: n, step
    logical, intent(in) :: record
    integer :: c, k, ns
    integer(kind=8) :: t(0:8), rate
    real :: ms(8)
    t = 0
    call system_clock(t(0), rate)
    if (nmp_split == 0) then
      !$acc parallel loop gang vector vector_length(32) &
      !$acc& present(column_state, status, ColumnList, parameters, NoahmpIO)
      do c = 1, n
        if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
        call NoahmpGpuDriverColumn(column_state(c), NoahmpIO, ColumnList(1,c), ColumnList(2,c), status(c), parameters)
      end do
      !$acc end parallel loop
      ns = 1
      call system_clock(t(1))
    else
      !$acc parallel loop gang vector vector_length(32) &
      !$acc& present(column_state, status, ColumnList, parameters, NoahmpIO)
      do c = 1, n
        if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
        call NoahmpGpuColumnIn(column_state(c), NoahmpIO, ColumnList(1,c), ColumnList(2,c), status(c), parameters)
      end do
      !$acc end parallel loop
      call system_clock(t(1))
      !$acc parallel loop gang vector vector_length(32) present(column_state, status)
      do c = 1, n
        if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
        call NoahmpGpuColumnGlacier(column_state(c), status(c))
      end do
      !$acc end parallel loop
      call system_clock(t(2))
      if (nmp_split == 1) then
        !$acc parallel loop gang vector vector_length(32) present(column_state, status)
        do c = 1, n
          if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
          call NoahmpGpuColumnMain(column_state(c), status(c))
        end do
        !$acc end parallel loop
        call system_clock(t(3))
        ns = 3
      else
        !$acc parallel loop gang vector vector_length(32) present(column_state, status)
        do c = 1, n
          if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
          call NoahmpGpuColumnPre(column_state(c), status(c))
        end do
        !$acc end parallel loop
        call system_clock(t(3))
        !$acc parallel loop gang vector vector_length(32) present(column_state, status)
        do c = 1, n
          if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
          call NoahmpGpuColumnEnergy(column_state(c), status(c))
        end do
        !$acc end parallel loop
        call system_clock(t(4))
        !$acc parallel loop gang vector vector_length(32) present(column_state, status)
        do c = 1, n
          if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
          call NoahmpGpuColumnPost(column_state(c), status(c))
        end do
        !$acc end parallel loop
        call system_clock(t(5))
        ns = 5
      end if
      !$acc parallel loop gang vector vector_length(32) present(column_state, status, NoahmpIO)
      do c = 1, n
        if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
        call NoahmpGpuColumnOut(column_state(c), NoahmpIO)
      end do
      !$acc end parallel loop
      ns = ns + 1
      call system_clock(t(ns))
    end if
    do k = 1, ns
      ms(k) = real(t(k) - t(k-1)) * 1000.0 / real(rate)
    end do
    if (record .and. nmp_time > 0) then
      write(*,'(a,i0,a,i0,a,i0,a,f10.3,a,8f10.3)') 'NMP_T step=', step, ' n=', n, ' split=', nmp_split, &
        ' total_ms=', real(t(ns) - t(0)) * 1000.0 / real(rate), ' stages_ms=', ms(1:ns)
    else if (.not. record) then
      write(*,'(a,i0,a,i0,a,f10.3,a,8f10.3)') 'NMP_SWEEP n=', n, ' split=', nmp_split, &
        ' total_ms=', real(t(ns) - t(0)) * 1000.0 / real(rate), ' stages_ms=', ms(1:ns)
    end if
  end subroutine NoahmpGpuLaunch

  subroutine NoahmpGpuSweep(NoahmpIO)
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer, parameter :: nlist = 17
    integer, parameter :: sizes(nlist) = [256, 512, 1024, 2048, 3456, 4096, 6912, 8192, 13824, 16384, &
                                          27648, 32768, 55296, 65536, 82944, 110592, 131072]
    integer :: k, r
    do k = 1, nlist
      if (sizes(k) > ncol) exit
      do r = 1, 3
        call NoahmpGpuLaunch(NoahmpIO, sizes(k), NoahmpIO%ITIMESTEP, .false.)
      end do
    end do
    do r = 1, 3
      call NoahmpGpuLaunch(NoahmpIO, ncol, NoahmpIO%ITIMESTEP, .false.)
    end do
  end subroutine NoahmpGpuSweep

  subroutine NoahmpGpuColumnIn(noahmp, NoahmpIO, grid_i, grid_j, column_status, payload)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    integer, intent(in) :: grid_i, grid_j
    type(noahmp_status_type), intent(inout) :: column_status
    type(noahmp_c4_parameter_payload_type), intent(in) :: payload

    call NoahmpGpuRefreshDynamicConfig(noahmp, NoahmpIO, grid_i, grid_j)
    call ForcingVarInitDefault(noahmp)
    call ForcingVarInTransfer(noahmp, NoahmpIO)
    call EnergyVarInitDefault(noahmp)
    call EnergyVarInTransfer(noahmp, NoahmpIO, payload)
    call WaterVarInitDefault(noahmp)
    call WaterVarInTransfer(noahmp, NoahmpIO, payload)
    call BiochemVarInitDefault(noahmp)
    call BiochemVarInTransfer(noahmp, NoahmpIO, payload)
    if (config_soa%domain%VegType(noahmp%config%domain%ColumnIndex) == &
        config_soa%domain%IndexIcePoint(noahmp%config%domain%ColumnIndex)) then
      config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) = -1
      forcing_soa%TemperatureSoilBottom(noahmp%config%domain%ColumnIndex) = &
        min(forcing_soa%TemperatureSoilBottom(noahmp%config%domain%ColumnIndex), 263.15)
    else
      config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) = 0
    endif
  end subroutine NoahmpGpuColumnIn

  subroutine NoahmpGpuColumnGlacier(noahmp, column_status)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status
    if (config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) /= -1) return
    call NoahmpMainGlacier(noahmp, column_status)
  end subroutine NoahmpGpuColumnGlacier

  subroutine NoahmpGpuColumnMain(noahmp, column_status)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status
    if (config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) == -1) return
    call NoahmpMain(noahmp, column_status)
  end subroutine NoahmpGpuColumnMain

  subroutine NoahmpGpuColumnPre(noahmp, column_status)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status
    if (config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) == -1) return
    call ProcessAtmosForcing(noahmp)
    call GeneralInit(noahmp)
    call BalanceWaterInit(noahmp)
    call PhenologyMain(noahmp, column_status)
    if (NoahmpStatusFailed(column_status)) return
    call CanopyWaterIntercept(noahmp)
    call PrecipitationHeatAdvect(noahmp)
  end subroutine NoahmpGpuColumnPre

  subroutine NoahmpGpuColumnEnergy(noahmp, column_status)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status
    if (config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) == -1) return
    call EnergyMain(noahmp, column_status)
  end subroutine NoahmpGpuColumnEnergy

  subroutine NoahmpGpuColumnPost(noahmp, column_status)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(noahmp_status_type), intent(inout) :: column_status
    if (config_soa%domain%IndicatorIceSfc(noahmp%config%domain%ColumnIndex) == -1) return
    call WaterMain(noahmp)
    if (config_soa%domain%FlagDynamicVeg(noahmp%config%domain%ColumnIndex) .eqv. .true.) &
      call BiochemNatureVegMain(noahmp)
    call BalanceWaterCheck(noahmp, column_status)
    if (NoahmpStatusFailed(column_status)) return
    call BalanceEnergyCheck(noahmp, column_status)
  end subroutine NoahmpGpuColumnPost

  subroutine NoahmpGpuColumnOut(noahmp, NoahmpIO)
    !$acc routine seq
    type(noahmp_type), intent(inout) :: noahmp
    type(NoahmpIO_type), intent(inout) :: NoahmpIO
    call ConfigVarOutTransfer(noahmp, NoahmpIO)
    call ForcingVarOutTransfer(noahmp, NoahmpIO)
    call EnergyVarOutTransfer(noahmp, NoahmpIO)
    call WaterVarOutTransfer(noahmp, NoahmpIO)
    call BiochemVarOutTransfer(noahmp, NoahmpIO)
  end subroutine NoahmpGpuColumnOut

  subroutine NoahmpGpuInitializeColumnConfig(NoahmpIO)
""")

open(sys.argv[2], 'w').write(src)
print('patched OK')
