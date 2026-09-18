# Phase 15 — full-stack Nsight hotspot investigation on Derecho A100

Created 2026-09-17.  Working root:
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase15_nsight_20260917`

## Why this phase exists

Casper's V100 nodes report `RmProfilingAdminOnly: 1` and refuse hardware-counter access
(`ERR_NVGPUCTRPERM`), so every performance claim in phases 3–14 rests on host wall timers,
`NVCOMPILER_ACC_TIME` totals, and inference.  Derecho's A100 nodes report
`RmProfilingAdminOnly: 0`; both Nsight Systems 2025.1.3 and Nsight Compute 2025.2 were
verified working on `deg0066` (job `7505314.desched1`, `diagnostics/nsight_derecho_20260917`).
Phase 15 therefore replaces inference with measurement.

Two open questions inherited from phases 13 and 14:

* **Phase 13** established that at equal GPU count the A100 buys ~1.5% on the ordinary step
  (so the step is limited by neither bandwidth nor FP throughput) and that ordinary-step
  scaling is 1.663× (1→2) and only 1.404× (2→4).  It explicitly says: *"Nothing here profiles
  a kernel.  The launch-latency / managed-memory reading is an inference, not a measurement."*
* **Phase 14**, radiation off, took the 4×A100 step from 0.46448 to **0.30571 s/step** by
  porting five host-only BC/tendency routines.  That beats 32 CPU ranks (0.32715) but a full
  64-rank Derecho CPU node is **still 1.34× ahead (0.22789 s/step)**.  Phase 14 ranked the
  remaining suspects (surface driver 16.6%, YSU 12.2%, `relax_bdy_dry` 8.2%, halo pack as the
  hottest kernel at 1,112 launches/rank/step) but could not split the 15.3% untimed remainder
  or attribute host stall to managed-memory migration.

## Questions this phase must answer, each with an artifact

| # | Question | Artifact that answers it |
| --- | --- | --- |
| Q1 | Where does an ordinary GPU step actually go? | `results/budget.csv` — rank-0 wall time split into kernel busy / launch gap / UVM fault service / memcpy / MPI / pure host |
| Q2 | Why does 2→4 scaling stall at 1.40×? | Same budget at 1, 2 and 4 GPUs; halo-pack launch counts and MPI time per rank |
| Q3 | Radiation off, why is 4×A100 still slower than the CPU node? | `RESULTS.md` budget table against a **matched Derecho CPU arm** (same node type, NUMA mapping, 64 and 128 ranks, same 60 steps) |
| Q4 | What to optimize next, ranked and priced | `results/actions.md`, each item carrying its measured seconds/step |

## Design

### Case and window

The phase-13 real case, unchanged: 250×250×60, specified BC, all-water, WSM6, repaired YSU,
Noah-MP, `spec_bdy_width=15`.  Inputs are the phase-13 symlink set, byte-identical across arms.

**60 steps** (`run_minutes=40`, fixed `time_step=40`, adaptive stepping off), window = steps
4–60 after dropping the first 3.  `radt=5` min at `dt=40` s gives `STEPRA=8`, so radiation fires
at steps 1, 9, 17, 25, 33, 41, 49, 57 — **7 radiation calls and 53 ordinary steps inside the
window**, against phase 13's 3 and 24.  Doubling the sample is the point of going to 60.

### Arms

GPU arms run one binary on 1, 2 and 4 A100 (2×2, 2×1, 1×1 decompositions + 1 quilt rank),
`--bind-to core --map-by slot` (phase 14 job 7501400 measured `slot` 3.27× better than `numa`
on the GPU node; the CPU node is the opposite and uses `numa`).

| Arm | GPUs / ranks | Radiation | Purpose |
| --- | --- | --- | --- |
| `g1_rad`, `g2_rad`, `g4_rad` | 1/2/4 A100 | on | phase-13 comparison at 60 steps |
| `g1_norad`, `g2_norad`, `g4_norad` | 1/2/4 A100 | off | the Q3 arm |
| `c64_norad`, `c128_norad` | Derecho CPU node, 64/128 ranks, `--map-by numa` | off | matched CPU reference |
| `c64_rad`, `c128_rad` | same | on | closes the phase-13 CPU caveats |

Every arm runs twice clean (uninstrumented) for a repeat span, plus one `WRF_PROF=1` pass for
the 64-section breakdown.  Instrumentation overhead is re-measured, not assumed.

### Binary

One binary, `bin/wrf.exe`, built from **committed** `HEAD` (`ec6c1eb32`; the working tree's
unbuilt action-1a `relax_bdytend_core` patch is deliberately excluded so the baseline is a
commit), plus the phase-14 section timers, plus a new NVTX bridge.  Everything is gated:

* `WRF_PROF=1` → text section timers (existing, overhead measured at +0.40% / −0.02%)
* `WRF_NVTX=1` → NVTX push/pop from inside `wrfprof_start`/`wrfprof_stop`, so all 64 section
  names appear as ranges on the Nsight timeline with **upstream WRF's own boundaries**
* `WRF_NVTX_CAPTURE=a:b` → an NVTX range named `wrf_capture` spanning steps a..b, used as
  `nsys --capture-range=nvtx`, so a trace holds exactly the steps asked for instead of all 60

The clean-timing pass must reproduce phase 14's 0.30571 s/step (4×A100, radiation off) within
the repeat span, or the binary is not accepted.

### Nsight passes

Four separate passes, because each perturbs what the next wants to measure:

| Pass | Command shape | Answers |
| --- | --- | --- |
| `nsys-lite` | `--trace=cuda,nvtx,openacc,mpi --sample=none --cpuctxsw=none` | kernel inventory, launch gaps, MPI time, section↔kernel attribution |
| `nsys-uvm` | lite + `--cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true` | managed-memory migration: fault counts, bytes, service time |
| `nsys-host` | lite + `--sample=process-tree --cpuctxsw=process-tree --trace=…,osrt` | host hotspots — where CPU time goes when the GPU is idle |
| `nsys-metrics` | lite + `--gpu-metrics-devices=all --gpu-metrics-frequency=10000` | SM active %, DRAM throughput over the step, without ncu replay |
| `ncu` | per-kernel, top N by nsys time, full section set | occupancy, stalls, SOL, source counters for the ranked kernels |

All four compute ranks are traced in the nsys passes (rank 0 alone hides load imbalance and the
halo pattern).  `ncu` runs on rank 0 only, with `--launch-skip`/`--launch-count` pinned to warmed
launches inside the window.

### What counts as an answer to Q3

A single table, rank-0, radiation off, 4×A100 vs the matched CPU arm, in seconds per step,
whose GPU column **sums to the measured 4×A100 step within 5%**.  Any component that cannot be
attributed is reported as an explicit residual, not folded into a neighbour.

## Ordered task list

1. **T1 build** — phase-15 binary (`scripts/build_gpu15.pbs`), incremental from a copy of the
   phase-14 GPU tree with HEAD sources and the NVTX bridge; assert flags, `lineinfo`, cc80.
2. **T2 accept** — 4×A100 radiation-off clean pass must land on 0.30571 ± repeat span.
3. **T3 timing** — the six GPU arms, clean ×2 + `WRF_PROF` ×1, 60 steps.
4. **T4 cpu** — the four CPU arms on a Derecho CPU node, `--map-by numa`.
5. **T5 nsys** — the four nsys passes at 4 GPUs (radiation off and on), then lite+uvm at 2 and 1.
6. **T6 ncu** — top kernels from T5's inventory.
7. **T7 analysis** — `budget.csv`, `sections.csv`, `kernels.csv`, `uvm.csv`, `ncu.csv`.
8. **T8 report** — `RESULTS.md` answering Q1–Q4, with every number traceable to a job id.

## Rules for this phase

* No production WRF source changes except the gated NVTX bridge and the timer module, which are
  no-ops with the env vars unset.  The physics and dycore source is the committed HEAD.
* Every claim carries the PBS job id that produced it.  Inferences are labelled as inferences.
* Profiler timings are never quoted as speedups; only clean passes produce s/step.
