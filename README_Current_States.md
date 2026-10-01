# Current state (2026-09-30, phase 20)

What production is, how fast it is, what it has been verified against, and what is open. How to build
and run it: [README_Build_Run.md](README_Build_Run.md). How it got here: [README.GPU.md](README.GPU.md).
Overview: [README.md](README.md).

## Production

| item | state |
| --- | --- |
| Production binary | `wrf.exe` `7f5b7c88` (installed 2026-10-01) = B10 `65f32017` (phase 20: per-call managed allocations made persistent, 227 -> 0 real allocations per step at 1 km) + Noah-MP carrier stages 07-09; with default namelists its output is byte identical to `65f32017` (water 5 km and land one step), so the `65f32017` timings stand. Previous binary kept in `real_case_multires_derecho_build/{bin,build}.65f32017` |
| Built in | `real_case_multires_derecho_build/` (`provenance/SOURCE_REFRESH.txt` records the exact sources) |
| Staged in | all 7 arms: 5 km 1/2/4 A100, 2.5 km 2/4 A100, 1 km 4 A100, 1 km 8 A100 (2 nodes, `real_case_1km_derecho_8a100`, `nproc 4x2`, `--map-by ppr:4:node`) |
| Previous production | `21d319b2` (phase 19), kept in `real_case_multires_derecho_build/{bin,build}.21d319b2` |
| Source | branch `phase20_whole_fix`, merged into `gpu-porting` (`030decc3e`) |
| Noah-MP in the binary | carrier stages 01–09: runoff options (07; VIC `opt_runsrf=6` stays on the CPU path), `opt_rad` 1-3 (08), soil/snow options `opt_tksno`/`btr`/`inf`/`stc`/`gla`/`rsf`/`snf` (09). The Noah-MP port is finished; stage 09 still needs the 48 h accuracy test (see [README.GPU.md](README.GPU.md#noah-mp-on-the-gpu-port-finished-2026-10-01-production-7f5b7c88)) |
| Required environment | `NVCOMPILER_ACC_POOL_THRESHOLD=100` in the shared `environment.sh` (B10 no longer needs it, but is slightly faster with it; values above 100 are silently ignored; [README_Build_Run.md §4e](README_Build_Run.md#4e-nvcompiler_acc_pool_threshold--required-at-1-km)) |

## Performance (4 x A100 per node, radiation on, `radt=5`, adaptive dt, whole-step mean)

| case | GPU | GPU mean step | CPU (ifort, pristine WRF) | GPU vs CPU |
| --- | --- | ---: | ---: | --- |
| 5 km, 250x250x60 | 4 A100 (1 node) | 0.07951 s | 0.2143 s, 1 node | **2.70x faster** |
| 2.5 km, 500x500x60 | 4 A100 (1 node) | 0.16211 s | 0.43278 s, 2 nodes | **2.67x faster** than 2 CPU nodes |
| 1 km, 1000x1000x60 | 4 A100 (1 node) | 0.4233 s | 0.39676 s, 8 nodes | 1.07x slower than 8 CPU nodes |
| 1 km, 1000x1000x60 | 8 A100 (2 nodes) | 0.27958 s | 0.39676 s, 8 nodes | **1.42x faster** than 8 CPU nodes |

Jobs 7655975 / 7655974 / 7655976 (palindrome A/Bs, threshold 100) and 7657664 (8 A100). The CPU
reference and the measurement window are described in
[README.GPU.md](README.GPU.md#performance-by-phase-4-x-a100-per-node-whole-step-mean).

1 km split into ordinary and radiation steps (production binary, `rsl.error.0000`, dt = 8 s, one
radiation call every 37.5 steps):

| | 4 A100 (job 7654756) | 8 A100 (job 7657664) | 4 -> 8 efficiency |
| --- | ---: | ---: | ---: |
| ordinary step | 0.367–0.371 s | 0.2498 s | 73% |
| extra time per radiation call | 2.74–2.78 s | 1.459 s | 95% |
| radiation share of steady-state time | ~17% | ~13.5% | |

## Verification

* Phase 20 is **byte identical to phase 19** at 5, 2.5 and 1 km (every wrfout `cmp`) and over the 5 km
  7-day run (43/43 wrfout); repeat controls identical; production binary identical to the B10 track
  (job 7657665).
* Phase 19 is byte identical to phase 18b, and 18b to N16, which passed the 7-day verification
  against the CPU reference.
* Acceptance rule for every further change: at most 1 ULP at first order, same-binary repeat
  identity, and a 7-day PASS ([README.GPU.md](README.GPU.md#acceptance-rule-from-2026-09-27)).

## Open items

- **Off-node MPI goes over TCP, not Slingshot RDMA** (measured 2026-09-30, jobs 7663454/7663455,
  `diagnostics/phase21_1km_scaling_20260930/RESULTS.md`). On every rank of the 2-node run Open MPI's
  `mtl ofi` and `btl ofi` fail to initialize, so `ob1` + `btl tcp` carry all inter-node halos through
  host memory (same-node traffic still uses `smcuda` / CUDA IPC). The same 2x2 decomposition costs
  0.367 s on one node and 0.429 s split over two. This is about 45–50 of the 64 ms/step that the 1 km
  ordinary step misses from perfect 4 -> 8 scaling (inferred from the nsys breakdown). Why OFI fails
  is not yet known.
- **Radiation at 1 km is ~13.5% of the 8-A100 time** and scales 95% from 4 to 8 GPUs; it costs
  ~11.7 µs per column per call at every resolution. The SW solver `rsw_kg_col` is 34% of a radiation
  call; register caps and chunk sweeps are exhausted. The remaining lever is a fused total-sky SW
  solver, rejected once at 4,068 ULP; its gain is unmeasured.
- **2.5 km is +0.8% against phase 19** at threshold 100: dynamics kernels (e.g.
  `horizontal_pressure_gradient` 2.52 -> 2.76 ms/step) are faster only in the phase-19 binary at 100,
  a memory-placement effect of the pool, not extra work. Not fixed.
- **The fixed per-step cost limits 4-GPU speed at 5 km.** Ordinary step 1/2/4 A100 0.1397 / 0.0906 /
  0.0701 s (phase 19, 2->4 only 1.29x); about 42 ms per step does not shrink with GPU count (kernel
  launches, syncs, tiny kernels).
- **No real-case domain with land has run.** All three real-case domains are open water. A synthetic
  all-land version of the 5 km case exists (phase 20); on it GPU Noah-MP is not within 1 ULP of host
  Noah-MP (CUDA and host fp32 math libraries differ) and is gated GPU-vs-GPU and verified against the
  CPU over 48 h like every other module. VIC runoff (`opt_runsrf = 6`) stays on the CPU path
  ([README_Build_Run.md §5a](README_Build_Run.md#5a-noah-mp-options-that-must-stay-on-the-cpu-path)).
- **The cloud excess against the older reference is the WRF version**, not the port: 4.7.0som ->
  4.8.0 raises QCLOUD +55.1%; the port adds +0.61%.
