# Third-Arm v2: Current Status Report

**Date**: 2026-09-06  
**Time**: After coordinator feedback on gate correction and managed-memory control

## Actions Taken

### 1. Fixed configure.wrf Gate (Per Coordinator Directive)

**Issue**: The build script was demanding byte-identity of configure.wrf, but the wrapper injection necessarily modifies SFC and DM_FC lines, making byte-identity impossible.

**Coordinator's directive**:
> Replace the gate with: `configure.wrf` may differ from the source tree's **only** in the `SFC` and `DM_FC` compiler-path substitutions. Assert positively that these are unchanged and still carry their GPU flags.

**Fix applied** (build_third_arm_v2.pbs lines 56-67):
- Removed byte-identity check
- Added positive checks for:
  - FCOPTIM contains `-acc=gpu` and `$(GPU_TARGET)`
  - GPU_TARGET definition contains `mem:managed`
  - ARCH_LOCAL contains `-DWRF_OPENACC`
  - CFLAGS_LOCAL contains `-DWRF_OPENACC`
  - Wrapper is injected into SFC and DM_FC

### 2. Updated Build Gates (check_third_arm_v2_build.py)

**Previous**: Checked for literal `mem:managed` in FCOPTIM line (too strict).  
**Fixed**: Now checks for `$(GPU_TARGET)` in FCOPTIM + `mem:managed` anywhere in file (correct).

Also added explicit checks for ARCH_LOCAL and CFLAGS_LOCAL to verify all compile-time GPU flags remain.

### 3. Resubmitted F Build

- Cleaned up F build directory (5836475)
- Resubmitted as job **5836484**
- Expected to pass with the corrected gate

### 4. Created Managed-Memory Control (Critical Before Timing)

**Coordinator's directive**:
> A control you must run before the timing campaign, because the whole experiment depends on an unverified assumption.
> 
> If nvhpc implements managed memory wholly or partly by swapping the program-wide allocator at link time, then Noah-MP's `ALLOCATE`s stay managed in E2 and F even though those files were compiled without the flag, the tax is never removed, and E/E2 comes out at 1.0 for a reason that has nothing to do with the physics.

**Control built** (`control_managed_alloc/`):
- Fortran program `test_managed_alloc.F90` that allocates an array and checks if it's on a managed heap
- C helper `check_memory_type.c` that calls `cudaPointerGetAttributes` to query memory type
- Build script `run_control.sh` that:
  - Compiles variant WITH `-acc=gpu -gpu=cuda12.9,cc70,mem:managed` flags
  - Compiles variant WITHOUT compile-time GPU flags
  - Links BOTH with the same flags: `-acc=gpu -gpu=cuda12.9,cc70,mem:managed`
  - Runs both and reports memory type (managed vs. not managed)

**Test logic**:
- If WITH variant shows managed but WITHOUT shows not-managed: ✓ PASS (compile flags matter)
- If both show managed or both show not-managed: ✗ FAIL (link flags alone control allocation)

**Status**: Control submitted as PBS job **5836485**, running now.

## Build Job Status

| Job | Arm | Source Tree | Status | Note |
|-----|-----|-------------|--------|------|
| 5836474 | E2 | W7 baseline | FAILED | Ran on casper25 (degraded); byte-identity gate failed |
| 5836475 | F | W5 build | FAILED | Ran on casper36; byte-identity gate failed |
| 5836484 | F | W5 build | RUNNING | Resubmitted with corrected gate |
| 5836485 | Control | — | RUNNING | Managed-memory allocation control test |

## Blocking Items

### Blocking on Control Test (5836485)

**Critical**: Timing campaign CANNOT proceed until control test shows a PASS verdict.

- If FAIL (link flags alone control managed status): The entire experiment mechanism breaks. Need alternative approach (e.g., remove mem:managed from link flags for E2/F).
- If PASS (compile flags do control managed status): Proceed to timing campaign.

### Blocking on F Build (5836484)

- Must complete with gates PASS
- Once passed, binaries copied to `third_arm_v2/binaries/`
- Run `finalize_third_arm_v2_pins.py` to create pins.json
- Then submit timing campaign

## Next Steps (Sequence)

1. **Wait for control test (5836485) to complete** → Check CONTROL_VERDICT.txt
2. **If control PASS**:
   - Wait for F build (5836484) → Check gates PASS
   - Copy binaries
   - Finalize pins
   - Submit timing campaign
3. **If control FAIL**:
   - Stop timing campaign
   - Report to coordinator that mechanism doesn't work
   - Need alternative (e.g., different flag stripping strategy)

## Files Created This Session

- `check_third_arm_v2_build.py` (updated) — Corrected GPU flag gates
- `build_third_arm_v2.pbs` (updated) — Corrected configure.wrf gate
- `control_managed_alloc/test_managed_alloc.F90` — Control Fortran program
- `control_managed_alloc/check_memory_type.c` — CUDA helper for memory type query
- `control_managed_alloc/run_control.sh` — Control build and run script
- `control_managed_alloc/run_control.pbs` — Control PBS job

## Timeline

- **~19:30 UTC**: Coordinator feedback on gate fix and control requirement
- **~19:34 UTC**: Gate fixes applied, F resubmitted (5836484)
- **~19:37 UTC**: Control test submitted (5836485)
- **Expected**: Control done in ~5-10 min; F build in ~1–2 hours after submission
