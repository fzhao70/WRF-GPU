# K_kernel: Noah LSM column-kernel compute (P0 lever T6), 2026-10-06

**Verdict: stopped after the ceiling measurement. The kernel's fault-free compute time is 0.125 ms at 5 km (land rank)
and 0.689 ms at 1 km (land rank). The part that SFLX adds over an ocean rank is 0.057 ms and 0.572 ms.** Both are below
the A/B noise (0.72 ms at 5 km, 0.39 ms at 1 km, P0 §1) even if SFLX cost nothing. No lever (a)-(d) was built, and there
is no kept variant, no `K_kernel.patch` and no gate. Base 661d5e39 is unchanged.

## 1. Ceiling measurement

**Method.** A profiling-only build, `K0_prof`, launches the column kernel twice per step: a `DO NOAH_K0REP = 1, 2`
loop around the unchanged `!$acc parallel loop` (`K0_prof/K0_prof.diff`, 28 lines, module_sf_noahdrv.F only).
- Launch 1 has the same timing as base: it pays the GPU page faults caused by the host loops before it.
- Launch 2 finds every page already on the device, so its duration is the compute time.
- The second launch steps the soil state twice. This binary is for timing only and was never gated.

**Runs.**
- Build: job 7738299, binary `d69ef4b0` (`K0_prof/bin/build.ok`). The kernel is renamed `lsm_863` and has the same
  resources as base `lsm_859`: 254 registers, grid 122 (5 km) or 975-977 (1 km) blocks of 128 threads.
- nsys light trace (CUDA only, same as P0 jobs 7738237/7738244), coastal case, LSM=2, `prof/prof.pbs`:
  - 5 km on 4 A100, 20 min: job 7738344
  - 1 km on 8 A100, 5 min: job 7738465
- Analysis: `prof/kern.py` (checked against P0's base traces: it reproduces P0's K values of 1.461, 0.682, 2.268 and
  1.407 ms). Output: `prof/kern_5km_K0.txt`, `prof/kern_1km_K0.txt`. Means are over 25 steps (5 km) and 33 steps (1 km),
  after skipping 5.

| rank (land columns) | launch 1 (= base K) | launch 2 (compute) | launch 1 - launch 2 (fault service) | P0 base K |
|---|---:|---:|---:|---:|
| 5 km r2 (14,949) | 1.499 ms | **0.125 ms** | 1.374 ms (92%) | 1.461 |
| 5 km r1 (43) | 0.791 | **0.068** | 0.723 | 0.682 |
| 1 km r4 (120,852) | 2.266 | **0.689** | 1.577 (70%) | 2.268 |
| 1 km r1 (6) | 1.390 | **0.117** | 1.273 | 1.407 |

Launch 2 varies by only ±0.01 ms from step to step (min/max in the txt files).

**Ceiling for any kernel-compute lever:**
- 5 km: at most 0.125 ms per step even if the whole kernel disappeared. The land columns' SFLX share is 0.057 ms
  (r2 - r1).
- 1 km: at most 0.689 ms; the land share is 0.572 ms. Today the land rank is not the slowest rank in the branch (P0
  totals: r4 6.03 ms against r1 6.57 ms), and the 1 km land penalty is +0.13 ms (P0 §1). So a kernel saving at 1 km
  would only show in the step once H_host has removed the host loops, and even then it is capped near 0.57 ms.
- A realistic lever (-20-30% of compute) is worth about 0.01-0.04 ms at 5 km and 0.1-0.2 ms at 1 km. That is 18-70x
  below the noise at 5 km and 2-4x below it at 1 km. Measuring it would cost one build per variant plus an 8-run A/B per grid, and it could not resolve the
  effect.
- Caveat: launch 2 runs with a warm L2, so it is a lower bound on fault-free time. A cold L2 adds the DRAM read of the
  kernel's inputs. That is an estimate of tens of microseconds and was not measured.
- **Where the kernel time actually goes:** 92% (5 km) and 70% (1 km) of the land-rank kernel time is GPU page-fault
  service. This confirms P0's T4 and belongs to H_host (T1-T3).

## 2. Static census (base binary; used to rank the levers before stopping)

`static/sass_by_routine.py` attributes each SASS instruction of `module_sf_noahlsm_sflx_` to the innermost
`--print-line-info` source line, maps it to its subroutine, and counts instructions by type. Inputs:
`static/base_lineinfo.sass` (nvdisasm of P0's cubin) and `static/base_sflx_lineinfo.sass`. Output:
`static/base_sflx_census.txt`.

- Totals match P0: 39,088 instructions, 1,912 LDL, 987 STL, 626 division slow-path calls.
- By static size: WDFCND 8,695 instructions, SRT 6,271, SSTEP 3,915, ROSR12 3,761, TDFCND 3,678.
- Local memory traffic is in the tridiagonal solvers: SRT 432/81, SSTEP 500/300 and ROSR12 385/209 (LDL/STL). Those are
  the NSOLD-sized private soil arrays, not spills.
- **(c) Divisions.** Each of the 626 sites already has an inline IEEE fast path: MUFU.RCP, FFMA refinement, then FCHK.
  The CALL to `__cuda_sm3x_div_rn_ftz_f32_slowpath` runs only when FCHK flags a special operand. 626 is a static count of
  sites, not a runtime count, so this lever has nothing to remove.
- **(a) Slot-first pool.** Private arrays in local memory are already interleaved per thread by the hardware, which is
  the coalescing that YSU N8 had to build by hand. A pool would shrink the 2,856 B stack but would not change the access
  pattern. This is reasoning, not measured; the ceiling above made the measurement moot.
- **(b) Register caps and (d) inlining SFLX.** The 5 km kernel is under one wave, so it is bound by per-thread latency
  and occupancy cannot help it. At 1 km, (b) and (d) are bounded by the 0.57 ms land share above.

## 3. Files

- `K0_prof/K0_prof.diff`, `K0_prof/bin/` (d69ef4b0, profiling only), `K0_prof/logs/build.7738299/`
- `prof/prof.pbs`, `prof/rank_nsys_light.sh`, `prof/kern.py`, `prof/runs/{7738344,7738465}` (+ `prof*km_K0.log`),
  `prof/kern_*_K0.txt`
- `static/sass_by_routine.py`, `static/base_sflx_census.txt`, `static/base_*lineinfo.sass`
- `K0_prof/tree` is a 1.5 GB build tree (the base copy plus the profiling edit). It can be removed once this result has
  been read.
