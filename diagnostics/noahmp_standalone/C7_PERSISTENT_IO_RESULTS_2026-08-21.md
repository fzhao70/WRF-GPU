# Noah-MP C7 persistent preparation/IO results — 2026-08-21

## Decision

Standalone stage 5 is implemented, exact, and safe to retain as persistent-mapping
infrastructure. It keeps the `NoahmpIO_type` parent descriptor and preparation arrays in
explicit OpenACC data regions, computes immutable preparation values once, and updates only the
changing `julian` and `calculate_soil` parent scalars each timestep. No WRF source is compiled,
edited, or dispatched.

The accepted V100 evaluation is job `5663420.casper-pbs` (scheduler exit status 0). All three
stage-4/stage-5 comparisons are bit-for-bit exact, including a 1,440-step mixed final-state
comparison. All 26 exact/performance executions passed their column-state and status tail guards.

The targeted preparation work improves consistently, but the complete performance effect is
small. Across five paired one-day runs, preparation is 1.737x faster in the optimized build and
1.755x faster in the strict build. Paired median measured end-to-end throughput improves only
1.00216x optimized and 1.00185x strict. Those gains are comparable to or smaller than paired
variability, so stage 5 is not claimed as a statistically strong whole-step speedup and does not
replace stage 4 as the accepted performance baseline.

These are standalone results for the frozen synthetic capability, not WRF or LES speedup claims.

## What changed

Stage 5 adds these lifetimes without changing the stage-4 solver or timestep arithmetic:

- `soil_update_steps`, `yearlen`, and `zsoil` are computed once before the data region;
- the `NoahmpIO_type` parent is copied in once and required as `present` by the one-time config
  and fused timestep kernels;
- ten accumulator arrays plus `smstav`/`smstot` use a persistent in/out `copy` mapping;
- read-only `xland` and `zsoil` use a one-time `copyin` mapping;
- `smois` and `tslb` share the existing persistent physics-state region;
- both preparation kernels use `present` clauses and introduce no implicit `copy` clause;
- only `julian` and `calculate_soil` are explicitly refreshed in the parent each timestep; and
- stage 4 keeps its accepted implicit preparation/parent path as the control.

The in/out mapping direction matters: using `copyin` only for accumulators or `smstav`/`smstot`
would lose final host-visible values on a discrete-memory implementation. The complete ownership
ledger is in `c7_persistent_mapping_contract.tsv`.

## Correctness and safety gates

| gate | workload | exact values | result |
|---|---|---:|---|
| short warm | 32 columns x 5 steps | 3,840 | bit-for-bit pass |
| branch mixed | 64 columns x 60 steps | 92,160 | bit-for-bit pass |
| long final mixed | 256 columns x 1,440 steps, final state | 6,144 | bit-for-bit pass |

Additional gates passed:

- stage 5 is rejected by the upstream-looped/base executable and accepted only by the
  fixed-four-layer solver executable;
- 6 exact and 20 long performance executions passed both 9,208-byte column-state and 56-byte
  status tail guards;
- stage-5 logs contain the persistent preparation and parent-storage runtime markers;
- the source/executable provenance manifest verifies with `sha256sum -c`;
- the standalone isolation audit reports zero WRF sources and zero sibling dependencies; and
- build, audit, runtime, and PBS output all report production dispatch disabled.

The three comparisons cover 102,144 exact field values with zero tolerance and zero failures.

## Long-duration V100 performance

Each build used five paired, alternated stage-4/stage-5 runs. Every run executed 8,192 full
columns for 60 warmup steps followed by 1,440 measured steps (one simulated day). The job ran on
a V100 32 GB with NVHPC 25.9 and completed in 9 minutes 52 seconds.

Stage medians:

| build | stage | preparation s | parent update s | kernel s | measured total s | amortized total s | end-to-end colsteps/s |
|---|---:|---:|---:|---:|---:|---:|---:|
| optimized | 4 | 0.338881 | 0 | 22.837948 | 26.797222 | 26.930556 | 440,213 |
| optimized | 5 | 0.192246 | 0.013040 | 22.811324 | 26.682311 | 26.819653 | 442,109 |
| strict | 4 | 0.336342 | 0 | 22.464024 | 26.452584 | 26.585908 | 445,948 |
| strict | 5 | 0.194842 | 0.013095 | 22.476511 | 26.341020 | 26.479463 | 447,837 |

Paired stage-5 speedups over stage 4 (greater than one is faster):

| build | preparation median | kernel median | measured end-to-end median | amortized median |
|---|---:|---:|---:|---:|
| optimized | 1.73705x | 0.99834x | 1.00216x | 1.00223x |
| strict | 1.75536x | 0.99817x | 1.00185x | 1.00177x |

The optimized measured end-to-end paired range is 0.98685x–1.00666x with median absolute
deviation 0.00214. The strict range is 0.99229x–1.01658x with median absolute deviation 0.00955.
Preparation improved in every pair: 1.66157x–1.82177x optimized and 1.70996x–1.77078x strict.
This is why the preparation reduction is accepted while the roughly 0.2% total gain is treated
as performance-neutral within noise.

The amortized metric includes one-time preparation/configuration, data-region entry/exit, and
the required final output update. Stage 5 moves about 32 ms from initial preparation into the
data-region entry, so a long run is required to assess the real effect. The 1,440-step result
amortizes this setup instead of reporting cold-start overhead as a timestep benefit.

## OpenACC mapping evidence

NVHPC compilation reports:

- `copyin(io)` once at the outer stage-5 data region;
- persistent `copy` for the ten accumulators plus `smstav`/`smstot`;
- persistent `copyin` for `xland` and `zsoil`;
- `present(...,io)` for both config and fused stage-5 kernels;
- `present(io,...)` for both C7 preparation kernels; and
- `update device(io%julian,io%calculate_soil)` for the selective parent refresh.

The 130-step OpenACC trace distinguishes stage 4 and stage 5:

| trace item | stage 4 | stage 5 |
|---|---:|---:|
| fused-kernel implicit parent copyin/copyout time | 6,342 + 4,465 us | 0 us reported |
| selective parent update time | 0 us | 1,006 us |
| preparation runtime data time | 44,333 us | 32,514 us |
| parent data-region copyin | implicit per kernel | 1 at region entry |

NVHPC still reports 3,900 preparation events under its `data copyin transfers` accounting bucket
for the explicit `present` clauses. The compiler report confirms that these clauses are generated
as `present`, not implicit `copyin`; the trace shows that per-launch descriptor/presence processing
has not been eliminated. Stage 5 therefore reduces mapping work but does not make it zero.

## Remaining hotspot and next action

The fused physics kernel remains the dominant cost: approximately 22.8 seconds, or 85.5% of the
stage-5 measured total. Stage 5 deliberately does not change physics arithmetic, so its paired
kernel speedup is approximately 0.998x (effectively unchanged within variability).
The linked stage-4 and stage-5 fused kernels also have identical resources within each build:
132 registers and a 576-byte stack under strict flags, and 132 registers and a 592-byte stack
under optimized flags.

The accepted post-stage-4 routine profile therefore remains the relevant in-kernel ranking:

1. `WaterMain`: 46.899% exclusive, 77.758% inclusive;
2. `SnowpackHydrology`: 29.752% exclusive;
3. `SoilWaterTranspiration`: 2.992% exclusive; and
4. `SurfaceEnergyFluxVegetated`: 1.974% exclusive.

The safest next standalone experiment is to reduce the remaining preparation presence/descriptor
checks without changing ownership or arithmetic, accepting it only if exact gates and long paired
timings improve. After that, generated dead-store elimination in dynamic init/transfer routines is
lower risk than snow-control-flow transformations. Fixed three-snow-layer specialization targets
the largest leaf hotspot but has higher numerical/control-flow risk. Full 357-field deep copy,
WRF-owned residency, MPI/restart ownership, and production dispatch remain deferred.

## Evidence and reproduction

Accepted raw evidence:

- [`C7_LONG_PERFORMANCE.md`](results/c7_persistent_5663420.casper-pbs/C7_LONG_PERFORMANCE.md)
- [`c7_long_performance_summary.tsv`](results/c7_persistent_5663420.casper-pbs/c7_long_performance_summary.tsv)
- [`c7_long_paired_speedups.tsv`](results/c7_persistent_5663420.casper-pbs/c7_long_paired_speedups.tsv)
- [`c7_long_performance_summary.json`](results/c7_persistent_5663420.casper-pbs/c7_long_performance_summary.json)
- [`acc_time_s4.log`](results/c7_persistent_5663420.casper-pbs/acc_time_s4.log)
- [`acc_time_s5.log`](results/c7_persistent_5663420.casper-pbs/acc_time_s5.log)
- [`sources.sha256`](results/c7_persistent_5663420.casper-pbs/sources.sha256)

From `diagnostics/noahmp_standalone`:

```bash
./run_standalone_tests.sh build-c7
./run_standalone_tests.sh submit-c7-long
```

Long-run controls are `NOAHMP_C7_LONG_COLUMNS`, `NOAHMP_C7_LONG_STEPS`,
`NOAHMP_C7_LONG_WARMUP_STEPS`, and `NOAHMP_C7_LONG_REPETITIONS`. The runner rejects fewer than
4,096 columns, fewer than 1,000 measured steps, no warmup, or fewer than three repeats.

All implementation and evidence remain below `diagnostics/noahmp_standalone`.
`NOAHMP_C7_PRODUCTION_DISPATCH=DISABLED` is required throughout.
