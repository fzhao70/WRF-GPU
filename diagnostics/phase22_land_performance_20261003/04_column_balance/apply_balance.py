#!/usr/bin/env python3
"""Rebuild the track's NoahmpGpuDriverMod.F90 and phys/Makefile from the pristine cdec3cf4 (URBAN) sources plus
gen/balance_driver.inc (hand written) and gen/balance_gen.inc (gen_balance.py). Usage: apply_balance.py"""
import os, shutil
H = os.path.dirname(os.path.abspath(__file__))
U = "/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/coast_land_perf_20261002/tracks/URBAN/tree/WRFV4.8.0"
T = f"{H}/track/tree/WRFV4.8.0"
src = f"{U}/phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90"; dst = f"{T}/phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90"
s = open(src).read()
def rep(old, new):
    global s
    assert s.count(old) == 1, old[:100]
    s = s.replace(old, new)
rep("module NoahmpGpuDriverMod\n  use NoahmpIOVarType, only : NoahmpIO_type, NoahmpIOdom\n",
    "module NoahmpGpuDriverMod\n  use iso_c_binding, only : c_ptr, c_size_t, c_f_pointer, c_null_ptr\n  use NoahmpIOVarType, only : NoahmpIO_type, NoahmpIOdom\n")
rep("  logical, save :: state_present = .false., config_valid = .false.\n",
    open(f"{H}/gen/balance_vars.inc").read().join(["  logical, save :: state_present = .false., config_valid = .false.\n", ""]))
rep("""  subroutine NoahmpGpuRelease()
    if (state_present) then""", """  subroutine NoahmpGpuRelease()
    if (bal_on) error stop 'NOAHMP_BALANCE: land column list rebuilt after the balance plan (unsupported)'
    if (state_present) then""")
rep("""    call NoahmpBuildColumnList(NoahmpIO)
    ! Preserve device-mapped""", """    call NoahmpBuildColumnList(NoahmpIO)
    if (.not. bal_planned) call BalPlan(NoahmpIO)
    ! Preserve device-mapped""")
rep("""      if (.not. device_inputs) call NoahmpGpuInputsToHost(NoahmpIO, device_inputs)
      return
    end if

    if (.not. state_present) then
      allocate(column_state(ncol), status(ncol), cached_lat(ncol), cached_veg(ncol), cached_soil(ncol))
      call SoaAllocateAll(ncol)
      parameters = candidate
      !$acc enter data create(column_state, status) copyin(ColumnList, parameters)
      state_present = .true.
      config_valid = .false.
    else if (.not. NoahmpC4PayloadEqual(candidate, parameters)) then
      parameters = candidate
      !$acc update device(parameters)
      config_valid = .false.
    end if""", """      if (.not. device_inputs) call NoahmpGpuInputsToHost(NoahmpIO, device_inputs)
      if (bal_nrem > 0) then
        ! zero-land helper: the zero-land tile path above is unchanged; then serve the remote columns
        call BalEnsureState(NoahmpIO, candidate)
        status = noahmp_status_type()
        !$acc update device(status)
        call BalServe(NoahmpIO)
        call BalReport()
      end if
      return
    end if

    call BalEnsureState(NoahmpIO, candidate)""")
rep("""    !$acc parallel loop gang vector vector_length(32) &
    !$acc& present(column_state, status, ColumnList, parameters, NoahmpIO)
    do c = 1, ncol
      if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
      call NoahmpGpuDriverColumn(column_state(c), NoahmpIO, ColumnList(1,c), ColumnList(2,c), status(c), parameters)
    end do
    !$acc end parallel loop
    !$acc update self(status)""", """    if (.not. config_valid) bal_rcfg = .false.
    if (bal_on) then
      call BalRunLocal(NoahmpIO)
    else
    call BalClock(.true.)
    !$acc parallel loop gang vector vector_length(32) &
    !$acc& present(column_state, status, ColumnList, parameters, NoahmpIO)
    do c = 1, ncol
      if (status(c)%code /= NOAHMP_STATUS_OK .or. status(c)%severity /= NOAHMP_STATUS_OK) cycle
      call NoahmpGpuDriverColumn(column_state(c), NoahmpIO, ColumnList(1,c), ColumnList(2,c), status(c), parameters)
    end do
    !$acc end parallel loop
    call BalClock(.false.)
    end if
    !$acc update self(status)""")
rep("    if (any(status%code /= NOAHMP_STATUS_OK) .or. any(status%severity /= NOAHMP_STATUS_OK)) then",
    "    if (any(status(1:ncol)%code /= NOAHMP_STATUS_OK) .or. any(status(1:ncol)%severity /= NOAHMP_STATUS_OK)) then")
anchor = "  subroutine NoahmpGpuInitializeColumnConfig(NoahmpIO)\n"
rep(anchor, open(f"{H}/gen/balance_driver.inc").read() + open(f"{H}/gen/balance_gen.inc").read() + "\n" + anchor)
open(dst, "w").write(s)
# phys/Makefile: NoahmpGpuDriverMod now uses module_dm
m = open(f"{U}/phys/Makefile").read().split("\n")
idx = [i for i, l in enumerate(m) if l.startswith("noahmp/drivers/wrf/NoahmpGpuDriverMod.o:")]
assert len(idx) == 1
m[idx[0]] += " ../frame/module_dm.o"
open(f"{T}/phys/Makefile", "w").write("\n".join(m))
print("applied:", dst)
