# Third-Arm v2 Correction Log

## Initial Issue Found (5836448/5836449 builds, 2026-09-06)

The first prepare scripts (5836448 for E2, 5836449 for F) encountered an error because they were too strict in checking the configure.wrf file.

**Error**: The prepare script expected `mem:managed` to appear literally in the FCOPTIM line, but in the source trees, `mem:managed` is defined inside the `$(GPU_TARGET)` variable that is *referenced* by FCOPTIM, not included verbatim.

**Fix applied**: Modified `prepare_third_arm_v2.py` line ~195 to:
- Check for `-acc=gpu` in FCOPTIM (present, good)
- Check for `$(GPU_TARGET)` in FCOPTIM (present, means GPU_TARGET will be expanded)
- Check for `mem:managed` somewhere in the entire configure.wrf file (it's in the GPU_TARGET definition further down)

This correctly verifies that the configuration still has all GPU flags without requiring the exact literal text layout.

## Resubmission

Build jobs 5836465 (E2) and 5836466 (F) were resubmitted with the corrected prepare script.

## Key Design Point Verified

The corrected approach:
1. Source trees have full GPU flags: `-acc=gpu $(GPU_TARGET)` in FCOPTIM
2. Configure.wrf is NOT edited at all
3. Only the SFC/DM_FC compilers are routed through the wrapper
4. The wrapper detects files under `phys/noahmp/` and strips `-acc=gpu` and `-gpu=...` flags only for those
5. All other objects (rest of WRF) are compiled with full flags, including `mem:managed`

This means:
- Arm E (reused H binary): upstream Noah-MP + full GPU flags + mem:managed (slow on host)
- Arm E2 (new): upstream Noah-MP + no GPU flags for Noah-MP only + mem:managed for rest of WRF
- Arm F (new): converted Noah-MP + no GPU flags for Noah-MP only + mem:managed for rest of WRF

The managed-memory tax should hit E2 through the rest of WRF (since F has already deleted the allocations), so E/E2 should be ~1.46-1.48x (the managed tax on upstream only).
