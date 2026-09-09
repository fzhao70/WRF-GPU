# Standalone Noah-MP GPU port

This directory contains an isolated GPU port of the Noah-MP call graph reachable by the frozen
WRF LES capability.  It builds from a pinned clone of the separate NCAR/noahmp repository and
does not compile, edit, or dispatch from WRF.

The standalone port is operational.  The strict NVHPC/OpenACC build executes preparation,
HRLDAS input transfer, all reachable Noah-MP physics, output transfer, and device status handling
on a V100.  Production WRF dispatch remains disabled.

The accepted results, remaining integration boundary, and safest-to-riskiest modification order
are recorded in [`RESULTS_2026-08-20.md`](RESULTS_2026-08-20.md).  The measured GPU/host
bottlenecks, exact GPU routine breakdown, CPU contrast, profiler limits, and optimization order are in
[`HOTSPOTS_2026-08-20.md`](HOTSPOTS_2026-08-20.md).

The C8 measurement campaign — GPU column scaling to 131,072 columns, the spatially correlated
`patchy`/`snowy` fixture scenarios, and the 36-core CPU baseline — is in
[`C8_MEASUREMENT_RESULTS_2026-08-21.md`](C8_MEASUREMENT_RESULTS_2026-08-21.md).  It supersedes the
batch-size, single-core-CPU, and divergence-related statements in `RESULTS_2026-08-20.md` and
`HOTSPOTS_2026-08-20.md`.

The completed four-stage C6 optimization evaluation is in
[`C6_OPTIMIZATION_RESULTS_2026-08-20.md`](C6_OPTIMIZATION_RESULTS_2026-08-20.md), and every
C6 implementation, generated, build, and result-file family is described in
[`C6_OPTIMIZATION_FILE_GUIDE.md`](C6_OPTIMIZATION_FILE_GUIDE.md).
The C7 persistent preparation/IO evaluation is in
[`C7_PERSISTENT_IO_RESULTS_2026-08-21.md`](C7_PERSISTENT_IO_RESULTS_2026-08-21.md), with every
new and modified file described in
[`C7_PERSISTENT_IO_FILE_GUIDE.md`](C7_PERSISTENT_IO_FILE_GUIDE.md).

## Implemented stages

| stage | standalone result |
|---|---|
| source freeze / S0b | Noah-MP commit and table bundle are SHA-256 pinned |
| S2/S3 | exact 40-option capability predicate, call-graph closure, replay, race and compiler gates |
| S4c | all ten HRLDAS transfer families specialized for the accepted capability |
| C1 | 350 fixed boundary fields generated and exact-gated |
| C2 | 50 local and 16 dummy allocatable workspaces converted to fixed storage |
| C3 | device-safe status propagation replaces reached device I/O/stop paths |
| C4 | 109 immutable fields packed into a 2,296-element, 9,184-byte payload |
| C5 | 160 persistent components, 527 fixed array elements, and 75 reached procedures made device legal |
| C6 | full-column ≥4,096 guard, hoisted configuration, explicit residency/selective IO, and exact-order four-layer soil solver |
| C7 | persistent preparation arrays and explicitly present NoahmpIO parent with two selective scalar updates per step |

Four OpenACC kernels are linked and executed:

1. preparation accumulator reset;
2. first-step water initialization;
3. `NoahmpMain` physics over prepacked columns; and
4. complete `NoahmpDriverColumn` input-transfer/physics/output-transfer execution.

C6 retains full-column execution only, holds column state across timesteps in a structured
OpenACC data region, and replaces only the fixed four-layer soil-solver shadow source. Its
stage-4 timestep remains one fused full-column kernel.

The scalar capability decision, calendar calculation, four-element soil-depth calculation,
fixture forcing, file I/O, and host error reporting intentionally remain on the host.  Moving
those tiny or integration-owned operations would add launches or pre-commit WRF ownership
decisions without improving the standalone physics port.

## Accepted GPU gates

The default is the strict build (`nofma,noflushz`, vector length 32).  V100 job
`5660230.casper-pbs` passed:

- warm, mixed, and 60-step recorded-replay CPU/GPU comparisons for both GPU execution modes;
- bit-for-bit physics-mode versus full-column-mode comparisons;
- a bit-for-bit repeated full-column run;
- 9,208-byte column-state and 56-byte status canaries on all physics/column executions;
- six direct preparation cases with 108 exact state-group comparisons against upstream;
- linked resource parsing for all four kernels; and
- 64-to-8,192-column scaling with three repetitions per point.

Optimized job `5659608.casper-pbs` passed the same gates.  It was slower at the largest tested
size and changes floating-point results relative to strict, so strict remains the accepted
default.

C6 job `5662385.casper-pbs` passed 13/13 strict bit-for-bit comparisons plus negative
full-column/batch guards, then measured every stage at 4,096 and 8,192 columns. At 8,192 columns,
stage 4 is 1.307×/1.272× faster than optimized stage 1 for kernel/end-to-end throughput and
1.342×/1.302× faster under strict flags. Post-stage-4 profile job
`5662449.casper-pbs` passed 4/4 exact comparisons.

C7 job `5663420.casper-pbs` passed 3/3 bit-for-bit stage-4/stage-5 comparisons and 20
8,192-column × 1,440-step performance runs. Persistent mapping makes preparation 1.737×
optimized and 1.755× strict faster; paired median end-to-end throughput improves only about
0.2%, so stage 5 is accepted infrastructure while stage 4 remains the performance baseline.

CPU and GPU results are not required to be bitwise identical across compiler backends.  They are
checked by the explicit 24-field policy in `c5_gpu_tolerances.tsv`.  The comparator rejects
missing, duplicate, negative, or out-of-envelope policy entries.  Comparisons within one GPU
variant and between its two execution paths remain exact.

## Standalone test base

`run_standalone_tests.sh` is the single entrypoint for tests that execute only the pinned
Noah-MP repository and task-local harness.  It does not compile or call WRF.

Run checked GNU correctness tests:

```bash
./run_standalone_tests.sh correctness
```

Run a configurable GNU performance test:

```bash
NOAHMP_BENCHMARK_COLUMNS=8192 \
NOAHMP_BENCHMARK_STEPS=30 \
NOAHMP_BENCHMARK_REPETITIONS=7 \
./run_standalone_tests.sh performance
```

Run the longer GNU/gprof routine-localization profile:

```bash
./run_standalone_tests.sh hotspot-cpu
```

Build and submit the combined V100 correctness/performance gate:

```bash
./run_standalone_tests.sh submit-gpu strict
```

Build and submit the strict V100 Nsight timeline/counter attempt:

```bash
./run_standalone_tests.sh submit-profile
```

Build and submit the exact-gated per-subroutine GPU profile:

```bash
./run_standalone_tests.sh submit-routine-profile
```

Build, submit, and profile the four C6 optimizations:

```bash
./run_standalone_tests.sh build-c6
./run_standalone_tests.sh submit-c6
./run_standalone_tests.sh build-c6-profile
./run_standalone_tests.sh submit-c6-profile
```

Build and submit the long-duration persistent preparation/IO evaluation:

```bash
./run_standalone_tests.sh build-c7
./run_standalone_tests.sh submit-c7-long
```

Accepted routine-profile job `5662052.casper-pbs` wrapped all 83 reached call sites and reduced
them to additive exclusive thread cycles for all 72 routines.  Its smoke and three large
comparisons were bit-for-bit exact against the accepted strict GPU output.  See
[`GPU_ROUTINE_PROFILE.md`](results/c5_gpu_routine_profile_5662052.casper-pbs/GPU_ROUTINE_PROFILE.md).

Accepted profiler job `5661452.casper-pbs` produced the CUDA/OpenACC timeline and passed with
`NOAHMP_C5_PROFILE_STATUS=PASS_TIMELINE_ONLY`.  Casper permits Nsight Systems tracing but denies
hardware performance counters to this job class, so the runner records
`NOAHMP_C5_PROFILE_NCU_STATUS=UNAVAILABLE_PERMISSION` instead of inventing occupancy or warp
efficiency values.

The interface was validated from the WRF root on 2026-08-20.  GNU C4/C5 warm and mixed
correctness was bit-for-bit equal; a 512-column × 5-step, three-repeat performance smoke
reported a 0.008573123 s median and 298,607.637 column-steps/s; and strict V100 job
`5660230.casper-pbs` passed with scheduler exit status zero.  Its result manifest includes the
local capability contract, source lock, CMake configuration, isolation auditor, generated C5
manifest, runner, binding helper, and executables, and verifies with `sha256sum -c`.

Use `cpu`, `build-gpu`, `submit-gpu optimized`, `submit-vector`, `submit-abi`, `hotspot-cpu`,
`submit-profile`, `submit-routine-profile`, `build-c6`, `submit-c6`, `build-c6-profile`,
`submit-c6-profile`, `build-c7`, or `submit-c7-long` for the other defined suites. Each invocation
verifies the pinned task-local contracts, rejects sibling preparation or WRF-production
dependencies, writes results below this directory, and reports a disabled production-dispatch marker.

## Reproduce

Run from this directory or use the paths below from the WRF root.

Regenerate and fail-closed audit the complete port:

```bash
bash diagnostics/noahmp_standalone/audit_c5.sh
```

Build and exact-gate the GNU C4/C5 host paths:

```bash
bash diagnostics/noahmp_standalone/run_c5_cpu.sh
```

Build strict and optimized NVHPC/OpenACC executables:

```bash
bash diagnostics/noahmp_standalone/build_c5_gpu.sh
```

Submit the V100 gates from `diagnostics/noahmp_standalone`:

```bash
qsub run_c5_gpu.pbs
qsub -v NOAHMP_C5_VARIANT=optimized run_c5_gpu.pbs
```

Run the C6 build, staged gate, and exact post-stage-4 routine profile:

```bash
./run_standalone_tests.sh build-c6
./run_standalone_tests.sh submit-c6
./run_standalone_tests.sh build-c6-profile
./run_standalone_tests.sh submit-c6-profile
```

Run the C7 persistent-mapping build and exact-gated one-day evaluation:

```bash
./run_standalone_tests.sh build-c7
./run_standalone_tests.sh submit-c7-long
```

Every PBS run creates a unique ignored result directory, hashes its sources and executables,
and prints the applicable C5, C6, or C7
`PRODUCTION_DISPATCH=DISABLED` marker.

## Frozen capability envelope

The GPU path covers the generated default LES closure only:

- binary32, four soil layers, three snow layers, two radiation bands, and eight crop categories;
- USGS land use and the exact 40-option predicate in the shared capability contract;
- `soiltstep=0`, no WRF-Hydro, no urban, no glacier, and no sea-ice columns; and
- CLASS snow albedo; 38 fixed SNICAR-related storage components exist only as inactive
  placeholders in this closure.

Unsupported configurations must use the untouched upstream CPU implementation.  The standalone
test deliberately does not weaken this predicate: because `soiltstep` must be zero,
`soil_update_steps` is always one and the preparation no-reset branch is unreachable in this
capability.

## What is not done

This work is not a WRF integration and is not evidence of whole-model speedup.  The following
remain outside this directory:

- mapping real WRF domain arrays to the generated 350-field boundary and all 784 reached state
  paths;
- an opt-in WRF wrapper with the exact capability predicate and untouched CPU fallback;
- explicit long-lived data residency across WRF physics calls;
- MPI decomposition, halo, restart, nested-domain, and coupled-physics correctness; and
- end-to-end LES performance and memory evaluation.

Those steps should wait until the current Unified Noah and RRTMG evaluation baselines are frozen.
Introducing WRF dispatch during those campaigns would contaminate attribution.  Standalone work
can continue safely because it is isolated and dispatch is off.

## Durable artifacts

- `source.lock` pins the Noah-MP repository, commit, and tables.
- `audit_standalone_isolation.py` pins the localized S4/capability contracts and rejects sibling
  or WRF source dependencies.
- `run_standalone_tests.sh` exposes the correctness, performance, build, and submission suites.
- `generate_c1_fixed_column.py` through `generate_c5_device.py` produce reviewable shadow trees
  and contracts; no upstream checkout file is edited.
- `generated/` contains hash-manifested C1-C5 schemas and ledgers.
- `src/StandaloneC5PrepareMod.F90` contains the two preparation kernels.
- `src/noahmp_c5_gpu.F90` contains physics-only and full-column diagnostic paths.
- `src/noahmp_c5_prepare_test.F90` directly compares device preparation with upstream.
- `gpu_bind_pbs.sh` keeps scheduler-provided GPU selection task-local and rank-safe.
- `audit_c5_runtime.py`, `compare_c5_oracles.py`, and the summarizers are fail-closed gates.
- `run_c5_profile.pbs`, `run_c5_hotspot_cpu.sh`, and `summarize_c5_gprof.py` produce the GPU
  timeline and CPU function-level hotspot evidence.
- `generate_c5_gpu_routine_profile.py`, `src/noahmp_c5_gpu_profile.F90`,
  `run_c5_gpu_routine_profile.pbs`, and `summarize_c5_gpu_routine_profile.py` produce the
  exact-gated in-kernel GPU routine breakdown summarized in `HOTSPOTS_2026-08-20.md`.
- `src/StandaloneC6DriverMod.F90`, `src/noahmp_c6_gpu.F90`, and
  `c6_transfer_contract.tsv` implement configuration lifetime, full-column guards, explicit
  residency, and selective host/device movement.
- `generate_c6_soil_solver.py` and `audit_c6.py` generate and fail-closed audit the sole
  fixed-four-layer solver source change while preserving caller subcycling.
- `prepare_c6_gpu_routine_profile.py`, `src/noahmp_c6_gpu_profile.F90`, and the C6 profile
  build/PBS controls produce the accepted post-stage-4 70-routine/80-call-site breakdown.
- `src/StandaloneC7PrepareMod.F90` and `c7_persistent_mapping_contract.tsv` implement and record
  the persistent preparation/parent lifetime boundary.
- `audit_c7.py`, `build_c7_persistent_gpu.sh`, `run_c7_persistent_gpu.pbs`, and
  `summarize_c7_long_runs.py` provide fail-closed source, build, exactness, long-duration timing,
  mapping-trace, and paired-statistics gates.
- `C7_PERSISTENT_IO_RESULTS_2026-08-21.md` and `C7_PERSISTENT_IO_FILE_GUIDE.md` record the accepted
- `.work/` contains disposable clones/build trees; `results/` contains regenerable raw evidence.

No file outside `diagnostics/noahmp_standalone` is part of this port.
