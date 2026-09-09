# Next Steps for Third-Arm v2 (Once Builds Complete)

## Status

- **E2 build**: Job 5836465 (resubmitted after correction)
- **F build**: Job 5836466 (resubmitted after correction)
- **Wrapper**: Correctly routes only Noah-MP files, configure.wrf unchanged
- **Configure.wrf verification**: Build script checks hash before and after prepare

## After Both Builds Pass Gates

### Step 1: Verify Build Outputs

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w8_performance/third_arm_v2

# Find the build directories (replace XXXXX with actual job tags if different)
ls -d /glade/derecho/scratch/fzhao/tmp/thirdarm-v2-E2-build.* /glade/derecho/scratch/fzhao/tmp/thirdarm-v2-F-build.*
```

Expected output directories:
- `/glade/derecho/scratch/fzhao/tmp/thirdarm-v2-E2-build.5836465.casper-pbs/`
- `/glade/derecho/scratch/fzhao/tmp/thirdarm-v2-F-build.5836466.casper-pbs/`

### Step 2: Check Build Gates

Each build should have:
- `logs/build_gates.json` with `"status": "PASS"`
- `logs/compile.log` with successful compilation
- `logs/compile.exit_status.txt` containing `0`
- `tree/main/wrf.exe` and `tree/main/ideal.exe`

Verify:
```bash
cat /glade/derecho/scratch/fzhao/tmp/thirdarm-v2-E2-build.5836465.casper-pbs/logs/build_gates.json | python3 -m json.tool | grep status
cat /glade/derecho/scratch/fzhao/tmp/thirdarm-v2-F-build.5836466.casper-pbs/logs/build_gates.json | python3 -m json.tool | grep status
```

Both should show `"status": "PASS"`.

### Step 3: Copy Binaries to third_arm_v2/binaries/

```bash
# Copy the successfully built binaries
cp /glade/derecho/scratch/fzhao/tmp/thirdarm-v2-E2-build.5836465.casper-pbs/tree/main/wrf.exe binaries/wrf_E2.exe
cp /glade/derecho/scratch/fzhao/tmp/thirdarm-v2-F-build.5836466.casper-pbs/tree/main/wrf.exe binaries/wrf_F.exe

# Verify they exist and are ELF
file binaries/wrf_E2.exe binaries/wrf_F.exe
```

### Step 4: Finalize Pins

```bash
python3 finalize_third_arm_v2_pins.py \
  /glade/derecho/scratch/fzhao/tmp/thirdarm-v2-E2-build.5836465.casper-pbs \
  /glade/derecho/scratch/fzhao/tmp/thirdarm-v2-F-build.5836466.casper-pbs
```

This creates `third_arm_v2_pins.json` with:
- E: reused wrf_H.exe from W8
- E2: newly built E2 wrf.exe
- F: newly built F wrf.exe
- ideal: from fixture
- All evidence hashes verified

### Step 5: Submit Timing Job

```bash
qsub run_timing_third_arm_v2.pbs
```

This runs the timing campaign with sequence: E2 F E repeated 4 times.
Wall time: 3 hours, on one node with 4 V100 GPUs.

### Step 6: Aggregate Results (After Timing Job Completes)

```bash
# Replace JOBID with the actual PBS job ID returned from qsub
python3 aggregate_third_arm_v2.py JOBID
```

This generates:
- `aggregation_third_arm_v2.json` — raw results
- `timings.tsv` — all 960 raw step times
- `run_medians.tsv` — per-run medians
- `node_checks.tsv` — node co-tenancy verification

### Step 7: Generate Final Report

Create `THIRD_ARM_V2_RESULTS.md` with:

```markdown
## Verdict

[Summary of E/F, E/E2, E2/F ratios]

## Per-Arm Medians

| Arm | Median (s) | Floor–Max (s) | Repeat Span (s) | Node |
|-----|---:|---|---|---|
| E   | X.XXX | X.XXX–X.XXX | 0.00XXX | casperNN |
| E2  | X.XXX | X.XXX–X.XXX | 0.00XXX | casperNN |
| F   | X.XXX | X.XXX–X.XXX | 0.00XXX | casperNN |

## Ratios & Predictions

| Ratio | Numerator | Denominator | Measured | Predicted | Classification |
|-------|-----------|-------------|----------|-----------|-----------------|
| E2/F  | X.XXXs    | X.XXXs      | X.XXx    | 1.04–1.13x | ... |
| E/E2  | X.XXXs    | X.XXXs      | X.XXx    | 1.46–1.48x | ... |
| E/F   | X.XXXs    | X.XXXs      | X.XXx    | ~1.5x     | ... |

## Attribution

- **E2/F** (tree change alone): predicts 1.04–1.13x; isolates the fixed-shape conversion benefit
- **E/E2** (managed-memory tax): predicts 1.46–1.48x; quantifies impact on upstream Noah-MP
- **E/F** (full benefit): predicts ~1.5x; combines tree + managed memory (conflates two effects)

## What This Does NOT Establish

- Whether the GPU fallback path is fixed (it still uses unconverted upstream Noah-MP)
- GPU performance or scaling
- Correctness beyond the existing G1/G3 envelopes
```

## Build Details Reference

### Wrapper Script Location
- Created at: `tree/compiler_wrapper_noahmp.sh`
- Called via: `SFC = /path/to/wrapper.sh nvfortran`
- Behavior: Strips `-acc=gpu` and `-gpu=...` flags for files matching `*/phys/noahmp/*`

### Configure.wrf Verification
- Pre-build hash: Computed from source tree
- Post-prepare hash: Must be identical (no edits)
- Checked by: `build_third_arm_v2.pbs` before compilation

### Binary Verification
- `readelf -S wrf.exe | grep '.nv_fatbin'` — E2 and F must have this (GPU code from rest of WRF)
- `readelf -d wrf.exe | grep NEEDED` — must still link device runtimes (because non-Noah-MP parts are GPU-compiled)
- `nvidia-smi` compute-app monitor during run — E2 and F must show zero; E must show nonzero
