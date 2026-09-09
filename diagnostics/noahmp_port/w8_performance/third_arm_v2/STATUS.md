# Third-Arm v2 Campaign Status

**Date**: 2026-09-06  
**Goal**: Measure the host-path benefit of Noah-MP GPU port via managed-memory immunity  
**Directory**: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w8_performance/third_arm_v2/`

## Campaign Design (Corrected from void attempt)

The void attempt failed because it edited `configure.wrf` globally, removing `-acc=gpu` from all objects. This removed the `mem:managed` tax from BOTH arms, making the mechanism invisible.

**Corrected design**: Keep `configure.wrf` completely unmodified. Use a compiler wrapper that strips GPU flags **only for Noah-MP files**, while the rest of WRF keeps all flags including `mem:managed`.

### Three Arms

| Arm | Noah-MP | Other objects | Prediction | Purpose |
|-----|---------|---------------|-----------|---------|
| **E** | Upstream + full GPU flags + mem:managed | Full GPU flags + mem:managed | **Slow on host** | Baseline: what users experience today |
| **E2** | Upstream + no GPU flags (wrapper) | Full GPU flags + mem:managed | ~1.48x faster than E | Isolate managed-memory tax |
| **F** | Converted + no GPU flags (wrapper) | Full GPU flags + mem:managed | ~1.15x faster than E2 | Tree benefit alone |

### Ratios

- **E/F** ≈ **1.5x** (predicted) — What a host-path user gets: both tree + managed memory
- **E/E2** ≈ **1.46–1.48x** (predicted) — Managed-memory tax on upstream Noah-MP
- **E2/F** ≈ **1.04–1.13x** (predicted) — Tree conversion benefit alone

## Implementation Status

### ✓ Complete

- [x] PREDICTIONS.md written before any builds
- [x] prepare_third_arm_v2.py — Copies source, creates wrapper, injects into SFC/DM_FC only
- [x] check_third_arm_v2_build.py — Verifies gates: no device code in Noah-MP, has device code elsewhere, configure.wrf unmodified
- [x] build_third_arm_v2.pbs — PBS job script for compilation
- [x] run_timing_third_arm_v2.py — Timing campaign runner (E2 F E x4)
- [x] aggregate_third_arm_v2.py — Aggregation and ratio computation
- [x] finalize_third_arm_v2_pins.py — Create pins.json after build gates pass
- [x] run_timing_third_arm_v2.pbs — Timing job script (3-hour walltime)
- [x] NEXT_STEPS.md — Manual steps after builds complete

### Currently Running

- **E2 build** (5836465): Resubmitted with corrected prepare script
- **F build** (5836466): Resubmitted with corrected prepare script

Expected duration: ~1–2 hours each for source copy + compilation.

### ⏳ Blocked on Build Completion

- Step 1: Verify both builds pass gates
- Step 2: Copy binaries to third_arm_v2/binaries/
- Step 3: Run finalize_third_arm_v2_pins.py
- Step 4: Submit timing job run_timing_third_arm_v2.pbs
- Step 5: Run aggregation after timing completes
- Step 6: Write THIRD_ARM_V2_RESULTS.md

## Correction Applied

**Issue found in 5836448/5836449**: Prepare script was too strict checking for literal `mem:managed` in FCOPTIM line, but it's actually in the `$(GPU_TARGET)` variable definition.

**Fix**: Changed line ~195 in prepare_third_arm_v2.py to check:
- `-acc=gpu` present in FCOPTIM ✓
- `$(GPU_TARGET)` present in FCOPTIM ✓
- `mem:managed` anywhere in configure.wrf ✓

This correctly verifies GPU flags are present without requiring exact text layout.

## Key Design Decisions

1. **No configure.wrf edits**: Wrapper is the only mechanism, routes only Noah-MP files
2. **Rest of WRF keeps mem:managed**: E2 and F both have managed memory in atmosphere/dynamics/other physics
3. **Runtime verification**: nvidia-smi compute-app monitor during each run proves CPU-only execution for E2/F
4. **Fixture reuse**: Same wrfinput_d01, tables, ideal.exe as W8 to ensure comparability

## Next Action

Wait for builds to complete, then follow NEXT_STEPS.md to finalize pins, run timing, and aggregate results.

**Estimated Timeline**:
- Builds: 1–2 hours from now (5836465, 5836466)
- Timing: 2–2.5 hours (run_timing_third_arm_v2.pbs, 3-hour walltime)
- Aggregation: Minutes
- Report: Minutes
- **Total**: ~4–5 hours from now
