# C6 standalone GPU optimization file guide

This document explains every hand-written file, generated-file family, build, and result
used for the four C6 Noah-MP GPU optimizations. C6 is diagnostic-only: it does not compile
WRF sources, change WRF dispatch, or modify the accepted C5 oracle.

## Stage meanings

| stage | executable/tree | change under evaluation |
|---:|---|---|
| 1 | baseline executable + accepted C5 tree | full-column execution only; performance runs require at least 4,096 columns |
| 2 | baseline executable + accepted C5 tree | initialize immutable/default configuration once, then refresh only dynamic configuration |
| 3 | baseline executable + accepted C5 tree | stage 2 plus explicit resident column state and immutable parameters with selective IO updates |
| 4 | solver executable + C6 shadow tree | stage 3 plus the exact-order fixed-four-layer scalar/unrolled soil solver |

The baseline executable accepts stages 1–3. The solver-specialized executable accepts only
stage 4, preventing accidental mixed comparisons.

## Hand-written implementation files

| file | purpose |
|---|---|
| `src/noahmp_c6_gpu.F90` | Full-column-only C6 driver. It rejects the C5 physics-only selector, defaults to 4,096 columns, rejects smaller runs unless the explicit correctness-only `--allow-small-test` flag is present, selects stages 1–4, measures every stage separately, protects array tails, creates the OpenACC data region, and owns selective update directives. |
| `src/StandaloneC6DriverMod.F90` | C6 column routines. `NoahmpC6InitializeColumnConfig` performs the only full `ConfigVarInitDefault` and `ConfigVarInTransfer` calls. `NoahmpC6DriverColumn` refreshes dynamic configuration, performs the still-dynamic forcing/state transfers, runs physics, and transfers column results back to NoahmpIO. |
| `c6_transfer_contract.tsv` | Auditable host/device transfer ledger. It lists every host-changed timestep/forcing field, every required oracle/coverage output, transfer direction, and cadence. |
| `generate_c6_soil_solver.py` | Fails closed on accepted C5 source hashes, copies the accepted C5 device tree, replaces only `SoilMoistureSolverMod.F90`, and writes the C6 marker and hash manifest. |
| `audit_c6.py` | Verifies that exactly one shadow-tree source changed, `SoilWaterMainMod.F90` is byte-identical, the fixed solver contains no soil-layer or tridiagonal loops, full-column and 4,096-column guards exist, configuration calls are absent from the timestep routine, the explicit data region exists, and WRF dispatch is disabled. |
| `build_c6_gpu.sh` | Regenerates/audits C5 and C6, then builds four NVHPC executables: baseline and solver trees under optimized and strict `nofma,noflushz` modes. |
| `run_c6_gpu.pbs` | Combined V100 gate. It runs strict warm, mixed, replay, and determinism exact comparisons; negative mode/batch tests; 4,096- and 8,192-column performance repetitions for all four stages and both compiler variants; linked-resource dumps; OpenACC runtime timing; and an Nsight Systems stage-4 capture. |
| `summarize_c6_gpu_runs.py` | Computes per-stage medians and kernel/end-to-end speedups relative to stage 1. It writes a TSV, Markdown report, and machine-readable pass markers. |
| `prepare_c6_gpu_routine_profile.py` | Reconstructs the exact accepted stage-4 input closure, adds the C6 driver/refresh routines, removes the superseded C5 driver/config/tridiagonal routines, verifies hashes, and writes the profile input manifest and closure. |
| `generate_c5_gpu_routine_profile.py` | Shared C5/C6 instrumentation engine. Its original C5 defaults remain backward compatible; C6 supplies an alternate root, source, schema, and marker prefix to instrument all reached call sites in the stage-4 tree. |
| `src/noahmp_c6_gpu_profile.F90` | Profile-only stage-4 executable. It uses the same resident region and selective field updates as the uninstrumented stage-4 driver, records root/device-clock intervals, and writes exact-comparable oracle output plus raw events. |
| `build_c6_gpu_routine_profile.sh` | Audits C5/C6, prepares and instruments the exact C6 tree, configures strict NVHPC/OpenACC flags, and builds only the isolated C6 profiler executable. |
| `run_c6_gpu_routine_profile.pbs` | V100 exactness/profile gate. It runs one smoke and three 8,192-column profiles, compares all four outputs bit-for-bit with uninstrumented strict stage 4, reduces 70 routines/80 call sites, and records provenance. |
| `summarize_c5_gpu_routine_profile.py` | Shared C5/C6 reducer. It validates raw schemas and exact comparisons, selects the median root-cycle repeat, constructs inclusive/exclusive routine and call-site reports, and requires the exclusive sum to equal the root exactly. |
| `CMakeLists.txt` | Defines isolated `NOAHMP_C6_GPU` and `NOAHMP_C6_GPU_ROUTINE_PROFILE` targets plus the solver/profile-tree switches and C5/C6 profiler mutex. It never adds WRF sources. |
| `run_standalone_tests.sh` | Exposes `build-c6`, `submit-c6`, `build-c6-profile`, and `submit-c6-profile` while retaining the standalone isolation audit. |
| `C6_OPTIMIZATION_RESULTS_2026-08-20.md` | Accepted correctness, staged-performance, resource, timeline, post-stage-4 hotspot, and safest-next-modification report. |

## Configuration hoist contract

The full configuration is initialized once per column. These values are refreshed in every
timestep because the host or previous physics step can change them:

- `FlagSoilProcess`
- `NumSnowLayerNeg`
- `DayJulianInYear`
- `NumDayInYear`
- `RefHeightAboveSfc`
- `ThicknessAtmosBotLayer`
- `CosSolarZenithAngle`
- all seven `DepthSnowSoilLayer(-2:4)` entries

`ThicknessSnowSoilLayer(-2:4)` is reset to the accepted undefined sentinel every step because
snow physics mutates it and `GeneralInit` reconstructs the active range. Static option,
dimension, grid-index, vegetation/soil, parameter-index, soil-depth, and timestep values stay
resident in each column configuration.

Dynamic `Forcing`, `Energy`, `Water`, and `Biochem` initialization/input/output routines remain
inside the timestep. Their fields evolve and cannot safely be hoisted by the configuration
optimization.

## Explicit residency boundary

Stages 3 and 4 use one structured OpenACC region:

```text
create: column_state(first:last), status(first:last)
copyin: immutable C4 parameter payload
copyin: selected dynamic-input and required-output NoahmpIO components
        (the parent allocatable descriptor remains compiler-managed)
       |
       +-- one-time configuration kernel
       |
       +-- all measured timestep kernels
       |
       +-- delete at region exit
```

The large allocatable-component `NoahmpIO_type` still uses NVHPC managed allocation. C6 makes
its movement explicit at the field boundary:

- device updates contain only host-changed forcing/preparation fields;
- host updates contain only status plus fields consumed by oracle/output/coverage checks;
- model state not read by the host remains on the device between timesteps.

This is a safe standalone residency increment, not yet a separate-memory WRF mapping. Converting
the entire 357-field allocatable NoahmpIO aggregate to separate memory is a later integration
change with much larger ownership and deep-copy risk.

## Fixed-four-layer solver contract

The generated solver:

- fixes the already capability-required four soil layers;
- emits the original matrix scaling and copy statements in increasing layer order;
- inlines the accepted tridiagonal solver for layers 1–4;
- deliberately recomputes each denominator at the same original statement so no new temporary
  changes floating-point rounding;
- emits the original reverse saturation pass in order 4, 3, 2;
- emits the conditional forward pass in order 2, 3;
- emits the final four moisture additions in increasing order; and
- does not modify `SoilWaterMainMod.F90`.

The last point preserves the original 3/6 soil-water subcycling byte-for-byte.

## Generated files and disposable trees

| path | contents |
|---|---|
| `generated/c6_solver/manifest.json` | Input hashes, changed-file ledger, output solver hash, fixed-layer contract, arithmetic-order declaration, unchanged subcycling hash, and disabled-dispatch flag. |
| `generated/c6_solver/transformations.tsv` | Reviewable routine-to-transformation record. |
| `generated/c6_solver/generated.sha256` | Checksums for the generated C6 metadata. |
| `.work/c6_solver_tree/` | Disposable C5 shadow tree in which only `SoilMoistureSolverMod.F90` differs. |
| `.work/build_c6_base_nvhpc/` | Optimized stages 1–3 build. |
| `.work/build_c6_solver_nvhpc/` | Optimized stage-4 build. |
| `.work/build_c6_base_nvhpc_strict/` | Strict stages 1–3 build and exactness reference. |
| `.work/build_c6_solver_nvhpc_strict/` | Strict stage-4 build and exactness candidate. |
| `generated/c6_gpu_profile/input_manifest.json`, `closure.tsv` | Exact stage-4 source/tree hashes and the 70-routine reachable closure used as profiler input. |
| `generated/c6_gpu_profile/StandaloneGpuClockMod.cuf`, `StandaloneGpuRoutineProfileMod.F90` | Generated device clock wrapper and device-resident event storage/reduction support. |
| `generated/c6_gpu_profile/event_catalog.tsv`, `manifest.json`, `generated.sha256` | Stable event IDs for 80 call sites plus root/calibration, all instrumentation inputs/outputs and dispatch markers, and generated-file checksums. |
| `.work/c6_gpu_profile_input_tree/` | Disposable exact C6 solver tree plus the standalone C6 driver used to derive the profile closure. |
| `.work/c6_gpu_profile_tree/` | Disposable instrumented C6 shadow tree. |
| `.work/build_c6_gpu_routine_profile/` | Disposable strict NVHPC build and `noahmp_c6_gpu_profile` executable. |

Everything under `.work/` is regenerable and should not be edited manually.

## Result-directory families

Every `results/c6_gpu_<job-id>/` directory contains:

| family | meaning |
|---|---|
| `c5_*.csv/.log` | accepted strict full-column GPU reference outputs |
| `c6_s<1-4>_*.csv/.log` | strict output and timing for each optimization stage |
| `compare_s<1-4>_*.tsv/.log` | zero-tolerance field-by-field comparisons |
| `negative_small.log` | proof that unapproved sub-4,096 performance execution is rejected |
| `negative_kernel.log` | proof that C6 rejects the removed physics-only selector |
| `perf_<variant>_s<stage>_c<columns>_r<repeat>.*` | raw staged performance repetitions |
| `c6_performance_summary.tsv` | median timing/rate/speedup table |
| `C6_PERFORMANCE.md` | human-readable staged performance table |
| `base_resources.log`, `solver_resources.log` | linked CUDA function resource dumps |
| `acc_time_stage4.log` | NVHPC OpenACC launch/data timing |
| `noahmp_c6_stage4.nsys-rep`, `nsys_*.csv` | stage-4 GPU timeline and summaries |
| `sources.sha256` | source, manifest, script, and executable provenance |

Every `results/c6_gpu_routine_profile_<job-id>/` directory contains:

| family | meaning |
|---|---|
| `base_*.csv/.log`, `profile_*.csv/.log` | uninstrumented strict stage-4 references and instrumented outputs/timings |
| `compare_*.tsv/.log` | four zero-tolerance comparison reports |
| `raw_*.tsv` | per-event device cycle and call-count records |
| `gpu_routine_breakdown.tsv` | additive exclusive and overlapping inclusive cycles for all reached routines |
| `gpu_callsite_breakdown.tsv`, `gpu_phase_breakdown.tsv` | all event/call-edge rows and compact top-level phase rows |
| `gpu_profile_repeat_variability.tsv` | repeat selection and profile/base timing perturbation |
| `gpu_routine_profile_summary.json`, `GPU_ROUTINE_PROFILE.md` | machine-readable invariants and human-readable profile report |
| `closure.tsv`, `input_manifest.json`, `profile_manifest.json`, `event_catalog.tsv`, `sources.sha256` | exact profile input, generated profile, event, and executable provenance |
| `gpu.txt`, `compiler.txt`, `cuobjdump_resources.log` | hardware/compiler identity and linked kernel resources |

## Accepted C6 evidence

- `results/c6_gpu_5662385.casper-pbs/` is the accepted four-stage correctness, performance,
  resource, OpenACC, and Nsight Systems run. It passed 13/13 exact comparisons.
- `results/c6_gpu_routine_profile_5662449.casper-pbs/` is the accepted post-stage-4 routine
  run. It passed 4/4 exact comparisons and reduced 70 routines at 80 call sites with an exact
  exclusive-cycle sum.

## Commands

From `diagnostics/noahmp_standalone`:

```bash
./run_standalone_tests.sh build-c6
./run_standalone_tests.sh submit-c6
./run_standalone_tests.sh build-c6-profile
./run_standalone_tests.sh submit-c6-profile
```

Direct audit:

```bash
python3 generate_c6_soil_solver.py
python3 audit_c6.py
```

All generated sources, executables, and results remain below this directory.
`NOAHMP_C6_PRODUCTION_DISPATCH=DISABLED` is a required build, audit, runtime, and job marker.
