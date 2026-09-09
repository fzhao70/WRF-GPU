# Third-Arm v2: Corrected Managed-Memory Isolation Test

**Status**: Builds and control test in progress (2026-09-06 ~20:00 UTC)

## Overview

Third-arm v2 measures the host-path benefit of Noah-MP GPU port by isolating the managed-memory tax effect. Unlike the void attempt (which failed by removing mem:managed globally), v2 keeps configure.wrf unchanged and uses a per-file compiler wrapper.

## Design

### Three Arms (all full GPU builds)

| Arm | Noah-MP | Rest of WRF | Expected Baseline |
|-----|---------|-------------|-------------------|
| **E** (reused) | Upstream + full GPU flags | Full GPU flags | Slow on host |
| **E2** (new) | Upstream + no GPU flags (wrapper) | Full GPU flags + mem:managed | ~1.48x faster than E |
| **F** (new) | Converted + no GPU flags (wrapper) | Full GPU flags + mem:managed | ~1.15x faster than E2 |

### Three Ratios

- **E/F** ≈ 1.5x — Full host benefit (tree + managed memory)
- **E/E2** ≈ 1.46–1.48x — Managed-memory tax on upstream Noah-MP
- **E2/F** ≈ 1.04–1.13x — Tree conversion benefit alone

## Critical Dependency: Managed-Memory Control

Before running the timing campaign, we MUST verify that per-file `-acc=gpu` compile flags actually control allocation behavior when link-time flags are constant.

### The Problem

If nvhpc implements managed memory via link-time allocator substitution, then:
- Noah-MP `ALLOCATE` stays managed even in E2/F (despite being compiled without `-acc=gpu`)
- The managed-memory tax is never removed
- E/E2 comes out at 1.0 for the wrong reason (flag never took effect, not physics improvement)
- Result is uninterpretable

### The Control

**Files**: `control_managed_alloc/`

**Test**: Compile and link two Fortran programs, both with same link flags, different compile flags:

```
WITH:    compile with -acc=gpu -gpu=..., mem:managed | link with -acc=gpu -gpu=..., mem:managed
WITHOUT: compile WITHOUT -acc/gpu                      | link with -acc=gpu -gpu=..., mem:managed
```

Query memory type via `cudaPointerGetAttributes` and compare:
- ✓ PASS if WITH=managed AND WITHOUT=not-managed (compile flag IS governing)
- ✗ FAIL if both managed or both not-managed (link flag alone IS governing)

**Current Status**: Job 5836486, submitted with cuda/12.9.0 module fix

## Build Status

| Job | Arm | Status | Note |
|-----|-----|--------|------|
| 5836484 | F | Running | Resubmitted with corrected gate |
| 5836486 | Control | Running | Managed-memory control test |

**Corrections Applied**:
1. Removed impossible byte-identity gate from build script
2. Added positive assertions for GPU flags (FCOPTIM, GPU_TARGET, ARCH/CFLAGS)
3. Updated build_gates script with correct mem:managed check (in GPU_TARGET, not FCOPTIM literal)

## Files Structure

```
third_arm_v2/
├── PREDICTIONS.md                    # Pre-measurement predictions
├── CORRECTIONS_APPLIED.md            # Issues found and fixed
├── CURRENT_STATUS_REPORT.md         # Current progress
├── README.md                         # This file
│
├── binaries/                         # Binary storage
│   ├── ideal.exe (from fixture)
│   ├── wrf_H.exe (arm E, reused)
│   ├── wrf_E2.exe (arm E2, new)
│   └── wrf_F.exe (arm F, new)
│
├── prepare_third_arm_v2.py          # Source copy + wrapper creation
├── check_third_arm_v2_build.py      # Build gates (corrected)
├── build_third_arm_v2.pbs           # Build PBS job (corrected)
│
├── run_timing_third_arm_v2.py       # Timing campaign runner
├── run_timing_third_arm_v2.pbs      # Timing PBS job
├── aggregate_third_arm_v2.py        # Aggregation and ratio computation
│
├── finalize_third_arm_v2_pins.py    # Create pins.json after gates pass
│
└── control_managed_alloc/            # Managed-memory isolation control
    ├── test_managed_alloc.F90        # Fortran program (allocates + checks)
    ├── check_memory_type.c          # CUDA helper (cudaPointerGetAttributes)
    ├── run_control.sh               # Build and run script (corrected)
    ├── run_control.pbs              # Control PBS job
    └── work/                        # Build artifacts (after run)
```

## Timeline and Next Steps

### Current (Waiting)
1. **Control test (5836486)**: Checking if compile-time flags govern allocation
2. **F build (5836484)**: Compiling with corrected gate

### After Control Test Completes

**If PASS** (compile flags DO govern):
- Wait for F build to complete
- Copy binaries to `binaries/`
- Run `finalize_third_arm_v2_pins.py` to create pins JSON
- Submit timing campaign: `qsub run_timing_third_arm_v2.pbs`

**If FAIL** (link flags alone govern):
- Stop: mechanism doesn't work
- Need alternative approach (e.g., remove mem:managed from link for E2/F)
- Report to coordinator

## Important Constraints

- **Never modify** `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/noahmp` (it's tracked, G-arm backed)
- **Keep configure.wrf unmodified** (wrapper is only mechanism, on SFC/DM_FC only)
- **-j 1 only** on login nodes
- **No casper25** (degraded node, ~25% slower)
- **Use gpu_bind_pbs.sh** not gpu_bind.sh (GPU UUID collision issue)

## Reference Documents

- `PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md` §8.3 — Original plan
- `COST_DECOMP_RESULTS_2026-09-03.md` — Managed-memory measurements
- `PREDICTIONS.md` — Pre-measurement predictions

## Contact

Coordinator feedback applied 2026-09-06 ~19:30 UTC.
