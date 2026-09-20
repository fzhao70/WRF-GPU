# Phase 16, stage 2b — REJECTED.  Dropping the routine-exit drains races.

Derecho, 2026-09-19.  Build job **7538471** (`2569583a…`), A/B job **7538568**, one node,
4×A100.  Baseline is stage 2c (`7f98b793…`).  **The binary is wrong and is not to be used.**

## What was tried

Stage 2a gave every ported routine two drains (R3a after the last construct, R3b before
`END SUBROUTINE`) so that `solve_em.F` and `first_rk_step_part{1,2}.F` could stay untouched.
2b removed all 77 of them — `!$acc wait(1)` lines went **125 → 48** — and added one drain
inside `solve_em`'s adaptive-timestep CFL block.  `async(1)` stayed at 524.

The safety case was built on the **preprocessed** sources, and that part held up:

| in the compiled source | occurrences |
| --- | ---: |
| `qv_hadv` (30 whole-slab host reads/writes) | 0 — behind `#ifdef CORDEXDIAG / CDXWRF>=4` |
| `qvttend` (water budget) | 0 — same `#ifdef` |
| `dfi_tten_rad`, `rthcuten(i,k,j)=0.0` | 0 in part1/part2 |
| `max_horiz_cfl_tmp` (CFL) | 6 — runtime-guarded, `use_adaptive_time_step = .false.` |

What it did **not** account for is the **physics queue**.

## The result

| comparison | result |
| --- | --- |
| stage2c vs stage2b, radiation off | **NOT IDENTICAL — 26 variables** |
| stage2b vs itself, radiation off | BIT IDENTICAL |
| stage2c vs stage2b, radiation on | **NOT IDENTICAL — 57 variables** |
| **stage2b vs itself, radiation on** | **NOT IDENTICAL — 57 variables** |

**The self-comparison failing with radiation on is the finding.**  Two runs of the same binary,
same node, same job, disagree — 6,081,590 of 10,974,177 `THM` elements, max |d| 3.9e-02.  That
is a data race, not an arithmetic change.  A comparison against the baseline alone would have
said only "differs" and left the cause open; the self-comparison names it.

Radiation off is deterministic but wrong, which is consistent with the same race landing the
same way when the timing is stable.  **Deterministic is not the same as correct.**

## What it establishes: the two CUDA streams do NOT self-serialise

This was the open question stage 2b was built to settle.  Physics carries no `async`, so its
kernels run on the synchronous stream (13) while the dycore runs on the `async(1)` stream (15).
All three traces showed **zero cross-stream kernel overlap**, but that was equally explained by

* the runtime implicitly serialising the two streams, or
* stage 2a's R3b drains doing it,

and the phase-16 baseline's zero overlap was fully accounted for by the pre-existing
`acc_wait(1)` at `RSL_LITE_EXCH_*`.  The traces could not separate the two.  Removing the
drains separates them: **the answer is that the runtime does not serialise them, and R3b was
load-bearing.**

The corrupted variables say the same thing.  `TSK`, `UST`, `ZNT`, `TH2`, `U10`, `V10` are
surface-layer and physics fields — exactly the dycore→physics boundary.  `THM`, `U`, `V`, `W`
follow downstream.

**Stage 2a's conservative choice was correct**, and it was correct for a reason that could not
be established from the traces alone.

## The cost of the drains, which is now known

The rejected binary was faster, and the size of that is worth recording because it prices a
*correct* version:

| | stage 2c | stage 2b (wrong) | effect |
| --- | ---: | ---: | ---: |
| radiation off | 0.16116 | 0.15726 | −0.00390 (−2.42%) |
| radiation on | 0.22224 | 0.21615 | −0.00609 (−2.74%) |

0.0039 s/step for 77 drains implies roughly **780 drain executions per rank per step at ~5 µs
each** — consistent with the 3.5 µs/sync measured for stage 2a and 5.1 µs/sync for stage 2c.
**So a correct 2b is worth about 2.4%, which is well above the 0.002 s floor.**

## What a correct 2b would need

Not "drop the drains", but "drop the drains that are not on the physics boundary".  Two routes:

1. **Drain at the physics boundary instead of at every routine exit.**  `first_rk_step_part1.F`
   holds 6 physics-driver calls and `solve_em.F` one; a drain before each is 7 drains against
   77.  But this failure shows the boundary is wider than the call-site map suggested — the
   corruption reaches dycore prognostics too — so the boundary has to be established by
   experiment, not by reading call sites.
2. **Put physics on queue 1 as well.**  Then there is one in-order queue and the boundary
   disappears.  This is the structurally clean answer, but the physics `!$acc` regions live in
   `phys/`, and `phys/physics_mmm` and `phys/noahmp` are **submodules**, so it is a
   patch-carrier change, not a directives-only edit of the parent repo.

**Neither should be built speculatively.**  The lesson of this stage is that my model of the
boundary was incomplete, and the next attempt needs the boundary measured first.

## Status

`bin_stage2b/` is retained only as the evidence for this record.  **Do not use it.**
The accepted head of phase 16 remains **stage 2c** (`7f98b793…`, 0.16269 s/step).
