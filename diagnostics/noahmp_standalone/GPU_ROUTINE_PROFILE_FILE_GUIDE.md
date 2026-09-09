# Noah-MP GPU routine profiler file guide

This document explains every file and generated-file family used by the standalone
per-subroutine GPU profile.  The profiler measures the complete fused
`NoahmpDriverColumn` kernel without enabling WRF dispatch or modifying the accepted
This guide records the accepted pre-C6/C5 profile. The instrumentation generator and summarizer
are now parameterized without changing their C5 defaults. The accepted post-C6 counterpart uses
`prepare_c6_gpu_routine_profile.py`, `src/noahmp_c6_gpu_profile.F90`,
`build_c6_gpu_routine_profile.sh`, and `run_c6_gpu_routine_profile.pbs`; its generated tree has
70 routines and 80 call sites. Those files and result families are documented in
[`C6_OPTIMIZATION_FILE_GUIDE.md`](C6_OPTIMIZATION_FILE_GUIDE.md), and the accepted current
breakdown is in
[`C6_OPTIMIZATION_RESULTS_2026-08-20.md`](C6_OPTIMIZATION_RESULTS_2026-08-20.md).
production driver.

## Data flow

```text
accepted C5 device tree + accepted 72-routine closure
                    |
                    v
generate_c5_gpu_routine_profile.py
        |                           |
        v                           v
instrumented shadow tree       generated clock, storage,
under .work/                   event catalog, and manifest
        |                           |
        +-------------+-------------+
                      v
        build_c5_gpu_routine_profile.sh
                      |
                      v
             noahmp_c5_gpu_profile
                      |
                      v
          run_c5_gpu_routine_profile.pbs
             |                    |
             v                    v
       raw clock records     exact output comparisons
             |                    |
             +---------+----------+
                       v
       summarize_c5_gpu_routine_profile.py
                       |
                       v
       routine, call-site, phase, and Markdown reports
```

## Hand-written source and control files

| file | purpose |
|---|---|
| `generate_c5_gpu_routine_profile.py` | Reads the accepted 72-routine closure, discovers every closure-to-closure call, and creates an instrumented shadow tree.  It assigns 83 call-site events plus root and timer-calibration events, inserts device-clock calls around each call, and generates the storage module, catalog, and hash manifest.  It does not edit the accepted C5 tree or the separate Noah-MP checkout. |
| `src/noahmp_c5_gpu_profile.F90` | Profile-only executable driver.  It runs the full-column fused kernel, records the root interval and a direct timer calibration, writes normal Noah-MP output for exact comparison, and writes raw event records.  It accepts `--columns`, `--steps`, `--scenario`, `--output`, and `--gpu-profile`. |
| `CMakeLists.txt` | Defines `NOAHMP_C5_GPU_ROUTINE_PROFILE`, locates the generated profile modules and shadow tree, and builds the separate `noahmp_c5_gpu_profile` target.  The ordinary strict and optimized targets remain separate. |
| `build_c5_gpu_routine_profile.sh` | Audits C5, regenerates the profile tree and metadata, configures NVHPC/OpenACC with strict `nofma,noflushz` flags and vector length 32, and builds only the profile executable. |
| `run_c5_gpu_routine_profile.pbs` | V100 PBS gate.  It captures GPU/compiler/resource provenance, runs a 128-column smoke case and three 8,192-column × 10-step profiles, compares every profile output exactly with the accepted strict GPU executable, invokes the summarizer, hashes inputs and executables, and prints pass/fail markers. |
| `summarize_c5_gpu_routine_profile.py` | Validates raw schemas and exact-comparison logs, selects the median-root-cycle repeat, subtracts timed child calls from each routine's inclusive cycles, verifies that all exclusive rows sum exactly to the root, and writes the final TSV, JSON, and Markdown reports. |
| `run_standalone_tests.sh` | User entry point.  The `submit-routine-profile` command runs the isolation audit, builds the accepted strict executable and profile executable, and submits the PBS profiler. |

## Reused standalone inputs and safeguards

| file | role in this profiler |
|---|---|
| `results/s4c_structure_column/current_closure.tsv` | Authoritative 72-routine reachable closure.  It determines which procedures and call sites are instrumented. |
| `.work/c5_device_tree/` | Accepted generated C5 GPU source tree used as the input to instrumentation. |
| `src/noahmp_c5_gpu.F90` | Accepted uninstrumented strict/full-column driver.  The PBS job uses its executable as the exact-output and base-timing reference; this source was not modified for profiling. |
| `compare_c5_oracles.py` | Fail-closed comparator used with zero absolute and zero relative tolerance for all four profile comparisons. |
| `gpu_bind_pbs.sh` | Binds the standalone process to the scheduler-assigned GPU without changing global GPU selection. |
| `audit_c5.sh` | Regenerates and audits the accepted C5 port before the instrumented tree is created. |
| `audit_standalone_isolation.py` | Rejects WRF-production or sibling-diagnostic dependencies and confirms production dispatch is disabled. |

## Generated profiler metadata

All files in `generated/c5_gpu_profile/` are regenerated by
`generate_c5_gpu_routine_profile.py`.

| file | contents |
|---|---|
| `StandaloneGpuClockMod.cuf` | Small host/device CUDA Fortran wrapper around `clock64()`.  Instrumented device procedures call it directly. |
| `StandaloneGpuRoutineProfileMod.F90` | Device-resident arrays for per-column event cycles and call counts, plus reset, record, device-to-host update, and TSV-writing procedures.  The generated capacity is 16,384 columns and 85 events. |
| `event_catalog.tsv` | Stable mapping from event ID to parent routine, callee, source file, and source line.  Event 1 is the fused root, event 2 is calibration, and events 3–85 are the 83 reached call sites. |
| `manifest.json` | Closure hash, event counts, maximum column count, production-dispatch flag, and input/output SHA-256 values for every copied or instrumented Noah-MP source file. |
| `generated.sha256` | Checksums for the generated clock module, storage module, event catalog, and manifest. |

The generator also creates `.work/c5_gpu_profile_tree/`.  This is a disposable copy of the
accepted C5 device tree.  Only routines that own reached call sites receive timer statements;
all other copied source files remain byte-identical.  The marker
`.noahmp_c5_gpu_profile_generated` identifies the tree as standalone and dispatch-disabled.

## Build artifacts

| path | purpose |
|---|---|
| `.work/build_c5_gpu_routine_profile/noahmp_c5_gpu_profile` | Linked instrumented GPU executable used by PBS. |
| `.work/build_c5_gpu_routine_profile/` | Disposable CMake objects, modules, dependency metadata, and compiler output for the profile-only target. |
| `.work/build_c5_device_nvhpc_strict/noahmp_c5_gpu` | Accepted uninstrumented executable used as the exact-output and timing reference. |

Everything under `.work/` is regenerable and should not be edited manually.

## Accepted result directory

The accepted run is
`results/c5_gpu_routine_profile_5662052.casper-pbs/`.

### Hardware and provenance

| file | contents |
|---|---|
| `gpu.txt` | GPU identity reported by `nvidia-smi -L`. |
| `compiler.txt` | NVHPC/NVFORTRAN version used by the job. |
| `cuobjdump_resources.log` | Linked GPU function resources.  The instrumented full-column kernel uses 132 registers and a 992-byte stack frame. |
| `event_catalog.tsv` | Snapshot of the generated event mapping used by this run. |
| `sources.sha256` | Hashes of the generator, profile driver, build/runner scripts, generated manifest, and both executables used by the accepted job. |

New runs also copy `closure.tsv` and write `summarize.log`.  Job 5662052 was completed
before those two automatic captures were wired into the PBS script; its closure is still
identified by the closure SHA-256 stored in the generated manifest.

### Base and profile outputs

| file or family | contents |
|---|---|
| `base_smoke.csv` | Accepted uninstrumented output for 128 columns × 2 steps. |
| `base_smoke.log` | Base smoke timing and status markers. |
| `profile_smoke.csv` | Instrumented smoke output. |
| `profile_smoke.log` | Instrumented smoke timing and status markers. |
| `raw_smoke.tsv` | Raw per-event device cycles and call counts from the smoke case. |
| `base_c8192.csv` | Accepted uninstrumented output for 8,192 columns × 10 steps. |
| `base_c8192.log` | Base large-case timing and status markers. |
| `profile_c8192_r1.csv` through `profile_c8192_r3.csv` | Instrumented outputs from the three large repeats. |
| `profile_c8192_r1.log` through `profile_c8192_r3.log` | Kernel timing, compiler runtime timing, and profile status for each repeat. |
| `raw_c8192_r1.tsv` through `raw_c8192_r3.tsv` | The 85 raw device event records for each repeat.  Each row contains calls, summed thread cycles, active columns, and minimum/maximum per-column cycles. |

### Exactness evidence

| file or family | contents |
|---|---|
| `compare_smoke.tsv` | Per-field exact differences for the smoke comparison. |
| `compare_smoke.log` | Smoke comparator status; it records `PASS`. |
| `compare_c8192_r1.tsv` through `compare_c8192_r3.tsv` | Per-field exact differences for each large repeat. |
| `compare_c8192_r1.log` through `compare_c8192_r3.log` | Comparator status for each large repeat; all record `PASS`. |

The four profile CSV files are byte-for-byte equal to their corresponding accepted base CSV
files.

### Reduced GPU reports

| file | contents |
|---|---|
| `gpu_routine_breakdown.tsv` | Authoritative all-72-routine table.  It contains additive exclusive cycles, overlapping inclusive cycles, percentages, calls, cycles per call, module, and source. |
| `gpu_callsite_breakdown.tsv` | All 85 catalog events, including the root and calibration, ranked by thread cycles.  It retains caller, callee, call count, source location, and per-column extrema. |
| `gpu_phase_breakdown.tsv` | Direct root, `NoahmpDriverColumn`, and `NoahmpMain` edges for a compact top-level phase view. |
| `gpu_profile_repeat_variability.tsv` | Root cycles, timer calibration, base/profile kernel times, selected representative, and profile-to-base timing ratio for all three repeats. |
| `gpu_routine_profile_summary.json` | Machine-readable dimensions, exactness count, additive-sum check, representative repeat, ratio range, and dispatch-disabled flag. |
| `GPU_ROUTINE_PROFILE.md` | Human-readable top-20 routine table and measurement caveats generated by the summarizer. |

The selected representative is `raw_c8192_r1.tsv`, the median of the three repeats by root
thread cycles.  Its 72 exclusive routine rows sum exactly to 2,097,797,086,336 root thread
cycles, with zero negative rows.

## Documentation files updated by this work

| file | purpose |
|---|---|
| `HOTSPOTS_2026-08-20.md` | Full GPU breakdown, CPU/GPU contrast, explanation of slow GPU modes, profiler limitations, and safest-to-riskiest optimization ranking. |
| `RESULTS_2026-08-20.md` | Accepted-result summary that now uses the measured GPU routine ranking instead of treating the CPU profile as a GPU proxy. |
| `README.md` | Adds the `submit-routine-profile` entry point and links the accepted profile report. |
| `GPU_ROUTINE_PROFILE_FILE_GUIDE.md` | This file; ownership and purpose map for the profiling implementation and results. |

## Which files to edit

When changing the profiler, edit only the hand-written generator, profile driver, build/runner,
summarizer, CMake configuration, or test dispatcher.  Regenerate the shadow tree and everything
under `generated/c5_gpu_profile/`; do not hand-edit them.

Do not edit files in the accepted result directory.  A new measurement should create a new
`results/c5_gpu_routine_profile_<job-id>/` directory so the old evidence remains reproducible.

## Reproduction

From `diagnostics/noahmp_standalone`:

```bash
./run_standalone_tests.sh submit-routine-profile
```


For the exact post-C6/stage-4 profile instead, run:

```bash
./run_standalone_tests.sh submit-c6-profile
```
The command keeps all generated sources, builds, raw data, and reports below this standalone
directory.  It does not compile, call, or enable WRF production dispatch.
