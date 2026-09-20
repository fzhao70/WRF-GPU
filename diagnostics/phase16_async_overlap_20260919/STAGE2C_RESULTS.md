# Phase 16, stage 2c — the halo unpack is asynchronous.  −2.10% for two clause additions.

Derecho, 2026-09-19.  Build job **7531295** (`7f98b793…`), A/B job **7531333**, one node,
4×A100, phase-13 real case, 60 steps.  Baseline is stage 2a (`aecc43ae…`).

## What it was

`external/RSL_LITE/f_pack.F90` holds four OpenACC halo kernels.  The 2026-07-25 B1 work put
`async(1)` on the two **pack** kernels and never on the two **unpack** kernels:

| | HEAD | stage 2c |
| --- | --- | --- |
| `f_pack_int_ikj` (:153) | `async(1)` | `async(1)` |
| `f_unpack_int_ikj` (:227) | **none** | `async(1)` |
| `f_pack_int_ijk` (:422) | `async(1)` | `async(1)` |
| `f_unpack_int_ijk` (:494) | **none** | `async(1)` |

So ~686 unpack launches per rank per step still ended with an implicit barrier.  Stage 2a did
not catch it: stage 2a scanned the eight dycore files, not `external/RSL_LITE`.

**The change is two clauses.**  Every non-`!$acc` line is byte-identical to `git show HEAD:`,
asserted in the build job, which also asserts that HEAD's async pattern is exactly
`True/False/True/False` and the ported one is `True/True/True/True` — so the job fails if
upstream ever changes underneath it.

## Result

| radiation off | s/step | | radiation on | s/step |
| --- | ---: | --- | --- | ---: |
| stage2a 1 | 0.16488 | | stage2a 1 | 0.22630 |
| stage2c 1 | 0.16160 | | stage2c 1 | 0.22265 |
| stage2c 2 | 0.16187 | | stage2c 2 | 0.22243 |
| stage2a 2 | 0.16554 | | stage2a 2 | 0.22606 |
| **stage2a mean** | **0.16521** | | **stage2a mean** | **0.22618** |
| **stage2c mean** | **0.16174** | | **stage2c mean** | **0.22254** |
| **effect** | **−0.00347 (−2.10%)** | | **effect** | **−0.00364 (−1.61%)** |

5.3× the largest within-arm repeat span (0.00066), 1.7× the plan's 0.002 s floor.

**Correctness: BIT IDENTICAL on all four comparisons**, including both race detectors
(stage2c against itself, radiation off and on).  269 variables / 261,248,205 elements with
radiation off; 301 / 267,200,301 with it on.

The specific hazard this change creates — the unpack writes halo cells, and `solve_em` returns
with that kernel possibly still in flight while the driver's I/O path reads whole arrays on the
host at step 31 — **did not materialise**.  It was left to the gate rather than pre-empted with
a speculative drain, because `wrfout` at step 31 is exactly where such corruption would land
and the bit comparison reads that file.

## The mechanism, and it is not the one stage 2a had

| per rank per step | stage2a | stage2c | change |
| --- | ---: | ---: | ---: |
| **idle — MPI** | 0.08975 | **0.06925** | **−22.84%** |
| idle — CUDA sync | 0.00945 | 0.00685 | −27.54% |
| idle — CUDA launch | 0.01240 | 0.01035 | −16.54% |
| idle — CUDA other | 0.00803 | 0.00786 | −2.22% |
| GPU kernel time | 0.07863 | 0.07872 | **+0.11%** |
| GPU copy engine | 0.01553 | 0.01557 | +0.25% |
| host → device / device → host | 61.8 / 61.8 MB | 61.8 / 61.8 MB | flat |

**Stage 2a made MPI idle rise 7.92%.  Stage 2c made it fall 22.84%.**  That contrast is the
most useful thing in this phase.

Stage 2a shortened *this rank's compute*, so it arrived at the exchange earlier and waited
longer for a peer that had not.  Stage 2c shortened *this rank's host critical path* — 686
barriers between the arrival of a message and the posting of the next one — so **every** rank
reaches the next exchange sooner and all of them wait less.  Kernel time is flat to +0.11%, so
no arithmetic moved; this is purely the removal of waiting.

That is precisely the remedy `rsl_skew_probe.h` proposes for skew-dominated halo cost, and it
is far cheaper than stage 1's loop splitting.  It also means the MPI idle term is *not* a fixed
transfer floor: two clauses took 2.05 ms/step out of it.

`gpu_kernel_s` flat, migration flat, ACC_TIME transfer-line count unchanged at 1949 — nothing
else moved.

## Where it does not show

The `WRF_PROF` section table shows `SOLVE_EM_TOTAL` −2.37% but attributes the saving to no
single section: most move by under 2% and the largest, `update_scal_tim`, is −12.78% of
0.00150 s.  The halo exchanges sit inside `#include "HALO_*.inc"` blocks that upstream WRF does
not wrap in `BENCH` markers, so there is no section timer covering them.  **The clean A/B is
the measurement here; the section table simply cannot localise it.**

## Reproduce

```
qsub scripts/build_stage2c.pbs     # ~6 min
qsub scripts/run_stage2c.pbs       # 13 passes + paired Nsight
```

Source generated into `stage2c/f_pack.F90`; the two-clause diff is regenerated and re-asserted
against HEAD inside the build job.
