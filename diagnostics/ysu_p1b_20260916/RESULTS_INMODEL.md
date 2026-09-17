# YSU scratch pool (P1b) — in-model result

**Date:** 2026-09-16. **Case:** `phase13_real_case_1`, 250x250x60, 5 km, all water,
`specified=.true.`, 4xV100 on one casper node, 4 compute ranks + 1 quilt rank, fixed
`time_step=40` (`use_adaptive_time_step=.false.`, `reasonable_time_step_ratio=9.0`).
**Job:** 5950438. **Build:** 5950094.

## What was compared

Both arms were built from the same tree; the ONLY difference is the YSU scratch pool.

| arm | binary sha256 (prefix) | contains |
|---|---|---|
| pre | `3f7a008cd9ff44c8` | all phase-13 ports, NO YSU pool (its compile log has zero references to `module_ysu_gpu_workspace`) |
| port | `9d65e0b40d9028e5` | the same, PLUS the YSU pool |

This isolates YSU exactly. It was not the comparison originally designed — `bin/wrf.exe` had
been rebuilt from the committed tree by job 5949627 at 11:52, replacing the frozen
`954c2877` baseline. That was noticed only because the arm's recorded hash did not match the
expected one. The accident produced a BETTER experiment than the intended
frozen-baseline-vs-everything comparison, which would have conflated YSU's gain with the
boundary group's already-measured -3.6%.

## Timing, 30 steps, first 3 discarded (n=27)

| arm | mean | median | min | max |
|---|---:|---:|---:|---:|
| pre | 18.78396 | 18.20630 | 17.91848 | 23.87006 |
| port | 1.15545 | 0.57664 | 0.56803 | 5.79600 |
| ratio | **16.26x** | **31.57x** | **31.55x** | — |

Mean and median differ because the cost distribution changed shape, not because of noise:
after the port, three radiation steps dominate the mean (see below). Both numbers are real;
quote the median for a typical step and the mean for throughput.

The job's own printed summary said `pre=15.12319 port=1.11852, 13.52x`. That is WRONG — its
Python mean regexed `([0-9.]+) elapsed` across the whole file and swept in
`Timing for Writing wrfout` and boundary-read lines. The table above is recomputed from
`Timing for main` lines only.

## Correctness

`nccompare`: **572 (variable, frame) pairs compared, 0 differing, 0 differing elements,
0 read errors — bitwise IDENTICAL.**

This is the in-model confirmation the isolated column oracle could not give: 4 ranks, 2x2
decomposition, 30 steps, every history variable at both output frames. It is consistent with
the P1b column oracle, which found the pooled routine bitwise identical to the original across
104 column cases in both codegens.

Note the comparator used is the rewritten one. Its predecessor was broken — it counted a
variable as compared before reading it and silently skipped failed reads, reporting IDENTICAL
for files that differed in 35.8 million elements. Any "identical" verdict from before that
rewrite is void.

## Where the time went

Per-step wall clock in the ported arm:

```
step  1-10:  8.428  0.567  0.573  0.585  0.592  0.594  0.585  0.580  5.773  0.569
step 11-20:  0.569  0.570  0.572  0.580  0.586  0.586  5.796  0.568  0.570  0.577
step 21-30:  0.583  0.573  0.572  0.575  5.773  0.571  0.576  0.577  0.578  0.568
```

`radt=5` min at dt=40 s => a radiation call every 7.5 steps, matching steps 9, 17, 25.

| | per step | share of the 27-step window |
|---|---:|---:|
| radiation steps (3) | ~5.78 s | **55.6%** |
| ordinary steps (24) | ~0.577 s | 44.4% |

Step 1 costs 8.428 s (pool allocation, first-touch page faults, RRTMG table setup). It is
one-time and excluded from the window, but it is now large relative to a 0.577 s step.

**RRTMG is now the bottleneck.** It was already ported in an earlier phase, so this is not
unported host code — it is ported radiation that is simply the largest remaining kernel.
Locating the cost inside it requires a FRESH nsys profile of this binary; the pre-YSU profile
is useless, being 92.7% YSU.

## Caveat carried forward

The 62/62 -> 0/0 allocation proof came from a standalone linked harness, not from this
`wrf.exe`. The 16x speedup is strong circumstantial evidence the allocations are gone in
production too, but a direct audit of the production binary has not been done.
