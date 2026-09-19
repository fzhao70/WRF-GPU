# Phase 16 — asynchronous execution and halo/compute overlap.  Current state.

Branch `phase16_async_overlap`.  Last updated 2026-09-19 after stage 2a.
Read `PLAN.md` for the phase design; this file is where the model stands.

## Where the 4xA100 ordinary step is

| | s/step | vs phase-16 entry |
| --- | ---: | ---: |
| phase-15 action 3 (`bin_ported2`, `9bcd1f2b`) | 0.17581 | — |
| phase-16 baseline (`bin_stage0`, `e4ba0113`) | 0.17547 | baseline |
| stage 2a (`bin_stage2a`, `aecc43ae`) | 0.16605 | −5.37% |
| **stage 2c (`bin_stage2c`, `7f98b793`)** | **0.16269** | **−7.46%** |
| CPU, 128 ranks, same machine, `--map-by numa` | 0.22734 | GPU ahead **1.397x** |
| 2 × A100 | 0.22388 | **CPU parity, 1.015x** |

Radiation on: −4.14% (2a) then −1.61% (2c); 4-GPU ordinary step 0.22241.

Each stage effect is measured A-B-B-A inside its own job (2a vs stage 0 in 7531128; 2c vs 2a in
7531333), compounding to an *estimated* 0.1625.  **Stage 4's scaling job (7531402), which shares
no pass with either, measured 0.16269 directly** — so the chain is corroborated by an independent
run.

### The scaling target was NOT met

`PLAN.md` §10 wanted ~0.14 s and 2→4 improving from 1.374x toward 1.6x.  Measured: **0.16269 s,
and 2→4 = 1.376x, unchanged.**  1→2 improved (1.802→1.872) and 1→4 improved (2.475→2.576,
62%→64.4%), but the 2→4 slope did not move: stages 2a and 2c removed host- and launch-side
stalls, which exist at every GPU count, and changed nothing about how much halo data crosses the
wire or when.  `STAGE4_RESULTS.md`

## Stages

| stage | state | result |
| --- | --- | --- |
| **0** — make measurement valid | **DONE, PASS** | `WRF_PROF_SYNC=1` drains the device at every clock read.  On a binary with zero `async` clauses, drain ON and OFF agree (+0.12% on the total).  `STAGE0_RESULTS.md` |
| **2a** — async the dycore kernel stream | **DONE, PASS** | **−5.37%, bit identical on four comparisons.**  524 `async(1)` + 125 `wait(1)`, directives-only.  CUDA-sync idle −41.8%, kernel time flat.  `STAGE2A_RESULTS.md` |
| **probe** — RSL skew/transfer decomposition | **DONE** | refuted both standing hypotheses.  Skew is **30.1%** with radiation off, so stage 1 is not dismissed; the `topo` micro-fix is **1.6%** and dead; `RSL_LITE_PACK` host cost is **0.00836 s/rank/step = 5.0% of the step**.  `PROBE_RESULTS.md` |
| **2c** — async the halo UNPACK | **DONE, PASS** | **−2.10%, bit identical ×4, for TWO clause additions.**  And it cut **MPI idle 22.84%** — the opposite sign to stage 2a.  `STAGE2C_RESULTS.md` |
| **3** — batch the halo pack | **measured MARGINAL; recommend not next** | only 0.00369 s/rank/step (2.3% of step) is left after stage 2c, of which batching recovers maybe 1-2% — for a C+Fortran restructuring of `RSL_LITE` that is not directives-only and has an unsolved unpack flush point.  `stage3/NOTES.md` |
| **1** — overlap exchange with interior compute | **premise holds; still a user decision** | MPI idle is the largest bucket and skew is only 30.1% of it with radiation off.  But 69.9% is an *upper bound* — part of it is post-barrier jitter, not wire time.  `PROBE_RESULTS.md` |
| **2b** — hoist the waits outward | not started | needs the `solve_em` host-touch analysis that 2a was designed to avoid.  `stage2/DESIGN.md` §4 |
| **4** — re-measure the scaling curve | **DONE** | 4-GPU 0.16269 s; 1→4 2.576x (64.4%); **2→4 unchanged at 1.376x — the plan's scaling target is missed.**  `STAGE4_RESULTS.md` |
| **probe 2** — re-size stage 3 | **DONE** | stage 2c already took **56%** of stage 3's target: `RSL_LITE_PACK` host 0.00836 → **0.00369 s/rank/step**.  `PROBE_RESULTS.md` |
| **2b** — drop the routine-exit drains | **BUILT, MEASURED, REJECTED** | **races.** stage2b-vs-itself with radiation on differs in 57 variables — a data race, not arithmetic.  It establishes that the async and synchronous CUDA streams do **not** self-serialise and that stage 2a's R3b drains are load-bearing at the dycore→physics boundary.  Would have been −2.42%.  `STAGE2B_RESULTS.md` |

## The step budget after stage 2a

Per rank per step, paired Nsight, 4 GPUs, radiation off.  Profiled-run `step_wall` is inflated;
these are the buckets, not a step time.

| | baseline | stage2a | change |
| --- | ---: | ---: | ---: |
| GPU kernel | 0.07972 | 0.07883 | −1.11% |
| GPU copy engine | 0.01581 | 0.01551 | −1.89% |
| idle — CUDA sync | 0.01594 | **0.00927** | **−41.83%** |
| idle — CUDA launch | 0.01544 | **0.01258** | **−18.52%** |
| idle — CUDA other | 0.00894 | 0.00783 | −12.38% |
| idle — MPI | 0.08839 | **0.09540** | **+7.92%** |

**MPI idle is now the largest single bucket.**  The probe answers what it is made of: with
radiation off, **30.1% skew / 69.9% residual**; with radiation on, 59.3% skew.  So it is not
dominated by rank skew in the configuration this phase works in — but the residual is
"transfer *plus post-barrier jitter*" by the probe's own definition, and the implied rate
(~0.33 GB/s) says a good part of it is jitter.  See `PROBE_RESULTS.md`.

## What stage 2b settled, at the cost of one build

Physics carries no `async`, so it runs on the synchronous CUDA stream while the dycore runs on
`async(1)`.  Every trace showed zero cross-stream kernel overlap, but that was equally explained
by the runtime serialising the streams and by stage 2a's drains doing it — and the baseline's
zero overlap was fully accounted for by the pre-existing `acc_wait(1)` at `RSL_LITE_EXCH_*`.
**Removing the drains separated the two: the runtime does NOT serialise them.**  The corrupted
fields name the boundary — `TSK`, `UST`, `ZNT`, `TH2`, `U10`, `V10` are surface/physics.

It also priced the drains: 77 of them cost **0.0039 s/step (2.42%)**, i.e. ~780 executions per
rank per step at ~5 us, matching the 3.5 and 5.1 us/sync measured in stages 2a and 2c.  **A
correct 2b is worth ~2.4%** — see `STAGE2B_RESULTS.md` for the two routes and why neither
should be built speculatively.

## Two hypotheses this phase held and then measured away

Both were plausible, both were written down, and both were wrong.  Recorded because the cost of
each was one short job rather than an implementation:

* **"The MPI wait is rank skew, so stage 1 will not pay."**  Skew is 30.1% with radiation off.
  The reasoning came from the probe header's 400^3 4xV100 physics-off profile and did not carry
  to 250x250x60 4xA100 with physics.
* **"`RSL_LITE_PACK` redoes the MPI topology every call; caching it is the cheap win."**
  Measured at **1.6%** of the pack host cost.

## Decisions taken, with their evidence

* **One queue, `async(1)`, not a second queue.**  It is the queue the halo pack already uses, so
  the four existing `acc_wait(1)` sites drain the dycore too and no new halo synchronisation was
  needed.  A single in-order queue also leaves kernel ordering byte-for-byte unchanged, which is
  why bit-identity was achievable at all.
* **`share/module_bc.F` is in scope for stage 2** although `PLAN.md` does not name it: 744
  launches/rank/step, 23.3% of all launches, the second-largest source after the halo pack.
* **`advect_u/v/w/scalar` are out of scope.**  1,269 of ~1,500 array-touching host statements
  for 8 of 438 free barriers.
* **The two uncommitted working-tree files are not carried by any phase-16 build** and the
  working tree has not been modified.  They are an unbuilt, unmeasured phase-14 patch; saved as
  `diagnostics/phase14_hotspot_20260917/relax_bdy_unbuilt.patch`.  Stage 2a already took 1.34
  ms/step out of `relax_bdy_dry_tim` (−45.25%), which is most of that patch's own 1-3 ms/step
  estimate, so **re-baseline it against `bin_stage2a` before building it.**

## Not yet done

* Nothing is committed and no source is installed in the working tree.  The full stage-2a port
  is in `stage2/src_stage2a/` and is regenerated deterministically by
  `stage2/make_port_stage2a.py` from `git show HEAD:<file>`.
* Installing it will overwrite `share/module_bc.F`, which currently carries the uncommitted
  phase-14 patch.  That is a decision, not a mechanical step.
