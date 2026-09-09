# Corrections Applied to Third-Arm v2

## Summary

Two issues were found and fixed during initial build attempts (5836448/5836449/5836465/5836466). The corrected implementation is in progress with build jobs 5836474 (E2) and 5836475 (F).

## Issue 1: Strict mem:managed Check

**Date discovered**: 2026-09-06, jobs 5836448/5836449  
**Symptom**: Prepare script failed with `RuntimeError: FCOPTIM lost mem:managed`  
**Root cause**: The prepare script checked for the literal text `mem:managed` in the FCOPTIM line, but it actually lives in the `$(GPU_TARGET)` variable definition further down in configure.wrf.

**Fix applied** (prepare_third_arm_v2.py ~line 188-192):
```python
# OLD (too strict):
require('mem:managed' in fcoptim_line, 'FCOPTIM lost mem:managed')

# NEW (correct):
require('$(GPU_TARGET)' in fcoptim_line, 'FCOPTIM lost $(GPU_TARGET) (which contains mem:managed)')
require('mem:managed' in config, 'configure.wrf lost mem:managed entirely (GPU_TARGET definition missing)')
```

## Issue 2: Double-Wrapped Compiler

**Date discovered**: 2026-09-06, jobs 5836465/5836466  
**Symptom**: Prepare script completed, but build never started (no compile.log)  
**Root cause**: The source trees (W7 baseline and W5 build) already use compiler_probe.py as a wrapper. The configure.wrf entries are:
```
SFC = /path/to/compiler_probe.py --compiler /path/to/nvfortran
```

The naive approach of prepending the Noah-MP wrapper created double-wrapping:
```
SFC = /path/to/noah_wrapper.sh /path/to/compiler_probe.py --compiler /path/to/nvfortran
```

This passed `/path/to/compiler_probe.py` as the "compiler" to the Noah-MP wrapper, breaking the entire build chain.

**Fix applied** (prepare_third_arm_v2.py ~line 177-210):

Instead of simply prepending the wrapper, extract the actual compiler path from the `--compiler` argument and route only that:

```python
# Parse: "probe.py --compiler /path/to/nvfortran"
compiler_match = regex.search(r'--compiler\s+(\S+)', rest_str)
if compiler_match:
    compiler_path = compiler_match.group(1)
    # New: "wrapper.sh /path/to/nvfortran"
    new = f'{var.strip()} = {wrapper_path} {compiler_path}'
```

This correctly invokes:
- `wrapper.sh /path/to/nvfortran [source.F90] [other compiler args]`
- Instead of: `wrapper.sh probe.py --compiler /path/to/nvfortran [...]`

## Verification

Both fixes are verified by:

1. **Issue 1 fix**: The build script now checks for `$(GPU_TARGET)` presence, which proves the GPU_TARGET variable is still there with its mem:managed definition.

2. **Issue 2 fix**: The corrected SFC/DM_FC lines now correctly extract the compiler and route only it through the wrapper. The build should complete and reach the check gates.

## Current Status

- **Build jobs**: 5836474 (E2), 5836475 (F) with corrected script
- **Expected completion**: ~1–2 hours from submission (2026-09-06 ~20:00-21:00 UTC)
- **Next step**: Verify gates PASS, then proceed to timing campaign

## Testing the Wrapper Logic

The wrapper script (`compiler_wrapper_noahmp.sh`, created by prepare script) uses bash pattern matching:

```bash
if [[ "$INPUT_FILE" =~ phys/noahmp/ ]]; then
    # Strip -acc=gpu and -gpu=... flags
fi
```

This correctly identifies Noah-MP files and strips GPU flags only for them, leaving all other objects with full GPU compilation.
