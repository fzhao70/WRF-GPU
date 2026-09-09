# Noah-MP C6 standalone GPU optimization results — 2026-08-20

## Decision

All four requested standalone optimizations are implemented and exact-gated. The accepted V100
evaluation is job `5662385.casper-pbs`; the accepted post-optimization per-subroutine profile is
job `5662449.casper-pbs`. WRF production dispatch remains disabled.

The complete stage-4 bundle is faster than the stage-1 full-column baseline. At 8,192 columns,
the optimized build improves kernel throughput by 1.307× and end-to-end throughput by 1.272×.
The strict build improves them by 1.342× and 1.302×. Stages 2 and 3 are correctness-preserving
infrastructure, but they do not produce an isolated speedup at 8,192 columns on this managed-memory
V100 implementation. The fixed-four-layer solver provides the measured gain.

These are standalone Noah-MP results, not WRF or LES speedup claims.

## Correctness and safety gates

- 13/13 strict comparisons passed bit-for-bit: stages 1–4 for warm, mixed, and replay-mixed
  inputs, plus a repeated stage-4 determinism comparison.
- The stage-4 profiler passed 4/4 additional bit-for-bit comparisons against the uninstrumented
  strict stage-4 executable.
- Column-state and status tail guards had zero failures.
- Unapproved performance batches below 4,096 columns are rejected.
- The removed physics-only selector is rejected; C6 executes full columns only.
- The generated solver changes one shadow-tree source only.
- `SoilWaterMainMod.F90` is byte-identical to C5, preserving the 3/6 subcycling.
- WRF sources are not compiled and WRF dispatch is disabled in build, audit, runtime, and PBS
  result markers.

## Staged V100 performance

Each value is the median of three 8,192-column × 30-step mixed runs. Speedups are relative to
stage 1 within the same compiler mode.

| build | stage | kernel colsteps/s | end-to-end colsteps/s | kernel speedup | end-to-end speedup |
|---|---:|---:|---:|---:|---:|
| optimized | 1 | 393,771 | 344,546 | 1.000× | 1.000× |
| optimized | 2 | 370,162 | 326,336 | 0.940× | 0.947× |
| optimized | 3 | 368,667 | 328,114 | 0.936× | 0.952× |
| optimized | 4 | 514,814 | 438,112 | 1.307× | 1.272× |
| strict | 1 | 395,855 | 345,948 | 1.000× | 1.000× |
| strict | 2 | 387,786 | 339,972 | 0.980× | 0.983× |
| strict | 3 | 379,671 | 336,187 | 0.959× | 0.972× |
| strict | 4 | 531,051 | 450,270 | 1.342× | 1.302× |

At 4,096 columns, optimized stage 4 is 1.339× faster in the kernel and 1.269× end-to-end;
strict stage 4 is 1.311× and 1.238×. This confirms that the gain is not specific to one batch
size, while 8,192 columns remains faster in absolute throughput.

## What each requested optimization achieved

### 1. Full-column execution and minimum batch

C6 has no physics-only performance path. It rejects `--kernel` and requires at least 4,096
columns unless `--allow-small-test` is explicitly used for correctness tests. Performance was
measured at both 4,096 and 8,192 columns.

### 2. Hoisted immutable/default configuration

`ConfigVarInitDefault` and `ConfigVarInTransfer` execute once per column before timestepping.
Each step refreshes only values that can change: soil-process flag, snow-layer count, Julian day,
year length, reference height, bottom atmospheric thickness, solar zenith, snow/soil depth, and
the snow-layer thickness sentinel.

The change is bit-for-bit exact, and the two old routines are absent from the optimized timestep
profile. It does not yield a standalone 8,192-column speedup by itself: strict stage 2 is 0.980×
stage-1 kernel throughput and optimized stage 2 is 0.940×. Therefore this is retained as required
state-lifetime infrastructure, not reported as an isolated performance win.

### 3. Explicit resident column state and selective IO

Stages 3–4 keep column state, status, and the immutable C4 payload in one OpenACC data region.
Only host-changed forcing arrays are explicitly updated to the device, and only status plus
oracle/coverage outputs are explicitly updated to the host. Large unobserved model state stays
device-side between timesteps.

The implementation is exact, but stage 3 alone is slower than stage 1: at 8,192 columns it is
0.936×/0.952× optimized and 0.959×/0.972× strict for kernel/end-to-end throughput. The explicit
updates cost only about 3.0 ms input and 2.7 ms output over 30 steps; remaining managed
`NoahmpIO_type` descriptor traffic and preparation mappings limit the standalone benefit. A
separate-memory deep copy of all 357 IO fields is deliberately deferred because it would increase
ownership and WRF-integration risk.

### 4. Exact-order fixed-four-layer soil solver

The generator scalarizes all four layers, inlines the 4×4 tridiagonal solve, preserves statement
order, preserves the reverse 4/3/2 and forward 2/3 passes, and leaves the 3/6 caller subcycling
unchanged. It produces the net stage-4 speedup above.

The solver device function grows from 76 to 92 registers, but the fused kernel remains at 132
registers. The resident stage kernel stack drops from 592 to 576 bytes. Exact device-clock
profiling shows `SoilMoistureSolver` falling from 15.078% to 0.084% exclusive cycles; its
inclusive cycles per call fall from 1,289,475 to 4,676 in the representative instrumented runs.
Direct cycle ratios include instrumentation/compiler perturbation, so the uninstrumented staged
throughput is the authoritative speedup measurement.

## Post-stage-4 GPU hotspots

Job `5662449.casper-pbs` profiles 70 reachable routines at 80 call sites for 8,192 columns × 10
steps. All exclusive rows sum exactly to 1,361,376,512,576 root thread cycles, with no negative
rows.

| rank | routine | exclusive | inclusive | calls |
|---:|---|---:|---:|---:|
| 1 | `WaterMain` | 46.899% | 77.758% | 81,920 |
| 2 | `SnowpackHydrology` | 29.752% | 29.752% | 81,920 |
| 3 | `SoilWaterTranspiration` | 2.992% | 2.992% | 81,920 |
| 4 | `SurfaceEnergyFluxVegetated` | 1.974% | 2.871% | 61,440 |
| 5 | `EnergyVarInTransfer` | 1.936% | 1.936% | 81,920 |
| 6 | `NoahmpC6DriverColumn` | 1.760% | 100.000% | 81,920 |
| 7 | `EnergyVarInitDefault` | 1.484% | 1.484% | 81,920 |
| 8 | `EnergyMain` | 1.438% | 10.897% | 81,920 |
| 9 | `WaterVarInitDefault` | 1.265% | 1.265% | 81,920 |
| 10 | `WaterVarInTransfer` | 1.070% | 1.070% | 81,920 |

`SoilMoistureSolver` is now rank 43 at 0.084%. `ConfigVarInitDefault` and
`ConfigVarInTransfer` have no timestep rows because they are hoisted. The main unresolved GPU
hotspot is therefore snow/water control flow, especially the leaf `SnowpackHydrology` routine.

Nsight Systems reports the fused stage-4 timestep kernel at 97.4% of GPU kernel time: 496.329 ms
over 33 launches, averaging 15.040 ms. The one-time configuration kernel is 2.3% and preparation
kernels total 0.4%. It also records 5,440 memory operations totaling 28.679 ms. OpenACC/CUDA
wait intervals overlap kernel execution and must not be added to kernel time.

Hardware performance counters remain unavailable on this queue. The report therefore does not
claim achieved occupancy, branch efficiency, cache hit rate, warp efficiency, or instruction
stall fractions. Routine percentages identify consumption; they do not alone prove low hardware
efficiency.

## Safest next standalone optimizations

Risk order reflects silent-correctness and integration risk, not promised speedup.

Update 2026-08-21: item 2 was completed as standalone C7. It is bit-for-bit exact, makes
preparation 1.737× optimized/1.755× strict faster, and changes paired one-day end-to-end
throughput by only about +0.2%; see `C7_PERSISTENT_IO_RESULTS_2026-08-21.md`.

| risk | next modification | measured target |
|---:|---|---|
| 1 | Keep stage 4, full-column-only execution, and batches of at least 4,096; do not restore the physics-only host boundary. | Proven architecture and scaling. |
| 2 | Make preparation and the small `NoahmpIO_type` parent descriptor persistent, while keeping the current per-field update ledger and exact gates. | Fragmented preparation/descriptor transfers; small expected gain. |
| 3 | Generate dead-store elimination for default assignments immediately overwritten by `Energy/Water/Forcing/Biochem` input transfers. | Remaining init/input routines total several percent; preserve every live default. |
| 4 | Scalarize fixed three-snow-layer loops in `SnowpackHydrology`, preserving active-layer conditions and arithmetic order. | 29.752% exclusive; highest remaining leaf hotspot. |
| 5 | Bucket columns by snow/state class, execute, then scatter back to original order. | Divergence in the 77.758%-inclusive `WaterMain` path; permutation/state risk. |
| 6 | Outline snow/water phases one at a time and accept only measured register/stack/runtime wins. | Fused kernel remains 132 registers and 576-byte stack. |
| 7 | Convert the full IO aggregate to separate memory or introduce WRF-owned long-lived residency. | Deep-copy, MPI, restart, and ownership risk; requires WRF integration gates. |
| 8 | Change equations, convergence limits, subcycling, floating-point mode, or snow/soil algorithms. | Highest scientific/numerical risk; requires a new validation campaign. |

## Evidence

- Staged performance and exactness: [`results/c6_gpu_5662385.casper-pbs/`](results/c6_gpu_5662385.casper-pbs/)
- Median performance table: [`C6_PERFORMANCE.md`](results/c6_gpu_5662385.casper-pbs/C6_PERFORMANCE.md)
- Raw staged medians: [`c6_performance_summary.tsv`](results/c6_gpu_5662385.casper-pbs/c6_performance_summary.tsv)
- Stage-4 timeline: [`nsys_cuda_gpu_kern_sum.csv`](results/c6_gpu_5662385.casper-pbs/nsys_cuda_gpu_kern_sum.csv)
- Stage-4 memory summary: [`nsys_cuda_gpu_mem_time_sum.csv`](results/c6_gpu_5662385.casper-pbs/nsys_cuda_gpu_mem_time_sum.csv)
- Post-stage-4 routine report: [`GPU_ROUTINE_PROFILE.md`](results/c6_gpu_routine_profile_5662449.casper-pbs/GPU_ROUTINE_PROFILE.md)
- Complete routine table: [`gpu_routine_breakdown.tsv`](results/c6_gpu_routine_profile_5662449.casper-pbs/gpu_routine_breakdown.tsv)
- Complete call-site table: [`gpu_callsite_breakdown.tsv`](results/c6_gpu_routine_profile_5662449.casper-pbs/gpu_callsite_breakdown.tsv)
- File-by-file implementation guide: [`C6_OPTIMIZATION_FILE_GUIDE.md`](C6_OPTIMIZATION_FILE_GUIDE.md)

The failed jobs before the accepted run are retained as harness-debug provenance:
`5662377` (stage-1 mapping), `5662381` (stage-2 initialization mapping), and `5662383`
(stage-3 component presence). Profile attempts `5662445` (CLI spelling) and `5662448`
(submission directory guard) stopped before scientific evaluation. Only jobs `5662385` and
`5662449` are accepted C6 evidence.
