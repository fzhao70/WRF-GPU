# Phase 15 — full-stack Nsight hotspot investigation (Derecho A100)

What this directory contains and how to reproduce it.  The design, the questions and the
acceptance criteria are in [PLAN.md](PLAN.md); the measured answers are in `RESULTS.md`.

The phase-13 real case (250×250×60, specified BC, all-water, WSM6, repaired YSU, Noah-MP,
RRTMG LW/SW) is run for **60 timesteps** on 1, 2 and 4 A100 and on a Derecho CPU node, with
radiation on and off, and profiled with Nsight Systems and Nsight Compute.  Casper's V100
nodes refuse hardware-counter access; Derecho's A100 nodes allow it, so this is the first
phase in which the GPU step is measured rather than inferred.

```
scripts/
  build_gpu15.pbs      A100 binary: committed HEAD + phase-14 section timers + the NVTX bridge
  build_cpu15.pbs      the matched CPU-only binary from the same source, no -acc
  run_gpu_timing.pbs   the six GPU arms, 60 steps, all on ONE node in ONE job
  run_cpu.pbs          the matched CPU arms, 64 and 128 ranks, --map-by numa
  profile_gpu.pbs      four Nsight Systems passes (lite / uvm / host / gpu-metrics)
  profile_ncu.pbs      Nsight Compute counters for the kernels the nsys pass ranked
  gpu_bind15.sh        rank→GPU binding with the profiler wrapper folded in
  analyze_*.py         SQLite, step-curve and section analysers
src/module_wrf_prof.F  the timer module, extended with NVTX (phase 14's file plus the bridge)
namelists/             one namelist per arm; they differ only in rank layout and radiation
```

## The three gates the binary carries, all off unless set

| variable | effect |
| --- | --- |
| `WRF_PROF=1` | the phase-14 text section timers (`WRFPROF` lines in `rsl.error.*`) |
| `WRF_NVTX=1` | every one of those same sections also emitted as an NVTX range |
| `WRF_NVTX_CAPTURE=a:b` | an NVTX range `wrf_capture` spanning timesteps a..b |

With all three unset the binary is the ordinary model, which is what the clean timing passes
run.  Instrumentation overhead is measured in every job rather than assumed.

## Two traps this phase had to clear

* **`nsys --capture-range=nvtx` matches only *registered* NVTX strings by default.**  Without
  `NSYS_NVTX_PROFILER_REGISTER_ONLY=0` the capture never starts and `nsys` exits saying
  "No reports were generated", with no error and no hint that the range was seen and ignored.
  Verified 2026-09-17 on a standalone control before any WRF run.
* **A profiled run's wall clock is not a speed number.**  Tracing every CUDA API call inflates
  exactly the launch overhead this phase is trying to measure.  Device-side kernel durations
  are not inflated, so the budget is built from kernel time measured under the profiler against
  step time measured without it, and never from the profiled wall clock.

## Rank placement is not a detail

The two node types want opposite mappings, and taking either default on trust costs a factor of
three (phase-14 jobs 7501266 and 7501400): the **CPU node needs `--map-by numa`** (dual socket,
8 NUMA domains; `slot` packs every rank onto socket 0) and the **GPU node needs `--map-by slot`**.
Every script here sets the mapping explicitly.
