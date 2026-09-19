# Phase 16, stage 2 — async the dycore kernel stream

Written 2026-09-19, before any stage-2 build.  Records the design and the evidence for it so
the choice does not have to be re-derived.

## 1. Where the launches are

Per rank per step, 4xA100, radiation off, from the phase-15 Nsight trace
(`phase15_nsight_20260917/results/g4_norad_lite.kernels.csv`, rank 0, capture steps 21-28).
**3,188 kernel launches per rank per step**, 337 distinct kernels, 0.12724 s of summed kernel
time (the *union* figure the plan quotes, 0.07632 s, is a different measure of the same trace).

| module | launches/step | % of launches | kernel s/step | % of kernel time |
| --- | ---: | ---: | ---: | ---: |
| `f_pack` / `f_unpack` (halo) | 1372 | 43.0% | 0.01584 | 12.4% |
| `share/module_bc.F` | 744 | 23.3% | 0.01209 | 9.5% |
| `dyn_em/module_small_step_em.F` | 278 | 8.7% | 0.01816 | 14.3% |
| `dyn_em/module_big_step_utilities_em.F` | 254 | 8.0% | 0.01996 | 15.7% |
| `dyn_em/module_advect_em.F` | 180 | 5.6% | 0.00924 | 7.3% |
| `dyn_em/module_diffusion_em.F` | 169 | 5.3% | 0.00921 | 7.2% |
| `dyn_em/module_em.F` | 111 | 3.5% | 0.00371 | 2.9% |
| `dyn_em/module_ieva_em.F` | 21 | 0.7% | 0.00101 | 0.8% |
| physics (YSU, Noah-MP, micro, sfclay, ...) | 59 | 1.8% | 0.05752 | 45.2% |

Two things follow.

* **Stage 2 and stage 3 are disjoint and together cover 98% of the launches.**  Stage 3 owns
  the 1,372 halo packs (43.0%); stage 2 owns the 1,757 dycore + BC launches (55.1%).
* **`share/module_bc.F` is the second-largest launch source and the plan does not name it.**
  744 launches/step at a 16 us mean — `set_physical_bc3d`/`2d` and the periodic-BC kernels,
  called ~40 times per step on the RK and small-step paths.  It is in scope for stage 2.
* Physics is 45.2% of kernel *time* in 59 launches.  Nothing to gain there from async; that is
  the 2% SM-issue-rate track the plan explicitly excludes.

## 2. One queue, not many

**Every stage-2 kernel goes on `async(1)` — the queue the halo pack already uses.**

The alternative, a second queue for the dycore, was rejected.  `external/RSL_LITE/f_pack.F90`
already launches the pack kernels `async(1)`, and the matching `acc_wait(1)` sits at the top of
`RSL_LITE_EXCH_X`/`_Y` (`c_code.c:1045,1092`) and `RSL_LITE_EXCH_PERIOD_X`/`_Y`
(`period.c:388,443`) — i.e. immediately before MPI touches the device-resident send buffer.

Putting the dycore on the same queue makes those four existing waits do the whole job:

* a pack kernel reads model arrays a dycore kernel wrote — **in-order on one queue, safe**;
* MPI reads the send buffer — **the existing `acc_wait(1)` drains the pack *and* every dycore
  kernel queued before it, so MPI never races a kernel**;
* an unpack kernel writes halo cells the next dycore kernel reads — **same queue, safe**.

A second queue would need a new `acc_wait` at every one of those boundaries and would buy
nothing: a single queue is in-order, so kernel-to-kernel ordering is byte-for-byte what it is
today.  **The only thing async removes is the implicit host-side barrier at the end of each
region** — which is exactly the 0.01871 s/step of launch+sync idle the plan targets.

## 3. Why stage 2a is safe by construction

`dyn_em/solve_em.F`, `module_first_rk_step_part1.F` and `part2.F` contain **zero** `!$acc`
lines, and through the whole small-step region their only loops are `DO ij = 1, grid%num_tiles`
— the tile control loop.  They are calls and preprocessor halo includes, not array work.

So if **every ported routine drains before it returns**, nothing is ever in flight when control
is back in `solve_em`, and `solve_em`'s host code, the I/O path, the CFL reductions and every
non-RSL MPI call stay safe with **no edit to `solve_em.F` at all**.

**Stage 2a rule, mechanical:**

1. add `async(1)` to every `!$acc parallel`/`!$acc kernels` construct in the eight modules;
2. add `!$acc wait(1)` immediately before every `RETURN`/`END SUBROUTINE` of a routine that
   contains at least one such construct;
3. add `!$acc wait(1)` immediately before every `!$acc end data`, because exiting a structured
   data region while an async kernel is still using that data is undefined behaviour and the
   `create` clauses here are on **local automatic arrays** (host stack under `mem:managed`, so
   the device allocation is real, not a no-op);
4. add `!$acc wait(1)` before any *host-gap statement* that touches device data.

Step 4 is the only one needing judgement.  `scan_host_gaps.py` enumerates every executable
statement that lies between a routine's first and last compute construct while outside all of
them; those are the candidates and each is classified by hand.

### Insertion count

| file | compute constructs | `!$acc data` regions |
| --- | ---: | ---: |
| `module_diffusion_em.F` | 180 | 19 |
| `module_big_step_utilities_em.F` | 137 | 7 |
| `module_advect_em.F` | 61 | 10 |
| `module_small_step_em.F` | 55 | 0 |
| `module_bc.F` | 48 | 0 |
| `module_em.F` | 48 | 3 |
| `module_bc_em.F` | 7 | 2 |
| `module_ieva_em.F` | 4 | 0 |
| **total** | **540** | **41** |

540 `async(1)` clauses, 41 data-region drains, plus one drain per ported routine exit.

This keeps one barrier per ported *routine* where today there is one per *kernel*.  It is
textually directives-only, so **bit-identity is the correctness gate** and any missed hazard
shows up as a `wrfout` diff.

## 4. Stage 2b, later and separately

Hoisting the routine-exit waits outward — dropping the wait where the caller's next act is
another queue-1 routine — needs the `solve_em` host-touch analysis that 2a avoids.  Separate
build, separate A/B, per the plan's "do not bundle" rule.  Not started.

## 5. Measurement

Stage 0's `WRF_PROF_SYNC=1` exists for exactly this stage: once 2a lands, a `WRF_PROF_SYNC=0`
section table becomes a launch-overhead table and only the `SYNC=1` table is truthful.  The
stage-0 job records both on a binary with zero async clauses, where they must agree.

## 6. The uncommitted working-tree patch, and why it is excluded

At the start of phase 16 the working tree carried two uncommitted modified files:

* `share/module_bc.F` — `relax_bdytend_core`'s four blocks re-mapped from
  `parallel loop gang vector collapse(2)` on the inner pair to `parallel loop gang` on the
  outer band loop with `loop vector collapse(2)` inside;
* `dyn_em/module_bc_em.F` — one `USE module_wrf_prof` import and 26 `wrfprof_*` timer calls.

`diagnostics/phase14_hotspot_20260917/RELAX_BDY_REPORT.md` states what they are: a
source-only patch for which **"No branch, commit, configure, compile, binary execution, GPU
timeline, or `wrfout` comparison was performed."**  It has never been built or measured, and
its own estimate is "about 1-3 ms/step, with zero benefit or a regression possible from
underoccupancy".

**They are deliberately not carried into any phase-16 build.**  Stage 0 seeds from phase-15
`build_port2/`, which predates them, and every stage generates its sources from
`git show HEAD:<file>`.  Gate 1 requires this.

**They also overlap stage 2 and should be measured after it, not before.**  The patch attacks
`relax_bdytend`'s *launch count* (156 -> 12 per rank per step) in order to recover host *launch
overhead*.  Async removes that same overhead without touching the loop mapping, and without the
underoccupancy risk the report flags (13 useful gangs on 108 SMs).  If stage 2 lands, the
patch's remaining headroom is whatever launch cost async did not already remove — which is very
likely much less than 1-3 ms/step.  Re-baseline it against the stage-2 binary before spending a
build on it.

## 7. Measured scope: 438 of 540 barriers come off for free

`scan_host_gaps.py` finds every statement that runs on the CPU between two compute constructs;
`removable_barriers.py` then answers the question that actually decides the design.  Adding
`async(1)` removes the barrier at a construct's end, but that is a gain only where no `wait(1)`
has to be put back.  For a consecutive pair of constructs in one routine the barrier is **free**
when nothing between them touches device array memory on the host, and **blocked** otherwise.

76 routines hold 540 constructs, so there are 464 within-routine barriers.

| file | constructs | free | blocked | array-touching host statements |
| --- | ---: | ---: | ---: | ---: |
| `module_diffusion_em.F` | 180 | 146 | 11 | 25 |
| `module_big_step_utilities_em.F` | 137 | 108 | 6 | 23 |
| `module_advect_em.F` | 61 | 52 | 4 | 361 |
| `module_small_step_em.F` | 55 | 46 | 1 | 3 |
| `module_bc.F` | 48 | 36 | 4 | 24 |
| `module_em.F` | 48 | 43 | 0 | 0 |
| `module_bc_em.F` | 7 | 4 | 0 | 0 |
| `module_ieva_em.F` | 4 | 3 | 0 | 0 |
| **total** | **540** | **438** | **26** | **436** |

**438 of 464 (94.4%) are free.**  After stage 2a the barrier count along this code goes from
540 to 76 routine exits + 41 data-region exits + 26 blocked pairs = **143, a 3.8x reduction.**

### Scope cut: advect_u, advect_v, advect_w, advect_scalar are excluded

Those four routines are only *partly* ported: each has 4 constructs bracketing 400-500 host
statements, including real host loop nests over device arrays —

```
5248: vel = fzm(k)*ru(i,k,j)+fzp(k)*ru(i,k-1,j)
5249: fqx( i, k ) = vel*flux4( w(i-2,k,j), w(i-1,k,j), w(i,k,j), w(i+1,k,j), vel )
```

Between them they hold **1,269 of the ~1,500 array-touching host statements but only 8 of the
438 free barriers** — 78% of the hazard surface for 1.8% of the benefit.  They are left
synchronous.  `advect_scalar_pd` (45 constructs, 44 free, **zero** touching statements) stays
in, and is where module_advect_em's value actually is.

Stage 2a therefore covers **430 free barriers** across 72 routines in 8 files.

### What this is worth

The phase-15 trace charges 0.01871 s/step (10.6%) to "launch + sync + other" idle and 0.03614
s/step (20.6%) to host idle.  A 3.8x cut in host-side barriers should take a large fraction of
the first and some of the second: **expect 0.010-0.020 s/step, i.e. 6-11% of the 0.176 s step.**
That is 5-10x the 0.002 s repeat floor, so it is measurable.  It is *not* the ~0.03 s the plan
hoped for from stage 2 — that figure assumed the whole idle term was recoverable.

## 8. The gap in R2, checked and closed

R2 keys on *subscripted* device names, so on its own it would miss a **bare scalar** produced
by a kernel and read afterwards on the host.  That is not hypothetical: `-Minfo` emits
`implicit reduction(max:mptenmax)` in `moist_physics_finish_em` (phase-15 PORT_RESULTS), and a
host read of a reduction result while the reduction is still in flight is a race that no
subscript test would catch.

Two scans were run over the eight HEAD sources before building:

* **explicit `reduction(...)` clauses read on the host after their construct: 0.**
* **bare scalars assigned inside a construct and mentioned by host code after it: 4 cases**,
  all in-scope, all of them host loop-control variables that the host *re-assigns* before use
  (`rhs_ph` `k = kte`; `compute_diff_metrics` `i_start = its`, `i_end = MIN(ite,ide-1)`, and the
  `DO i = i_start, i_end` that reads them).  Names appearing in `private`/`firstprivate` were
  excluded first — reading those on the host is already undefined today and async changes
  nothing about it.

`moist_physics_finish_em`'s own reduction scalars are dead (phase 15 established that the
routine ends immediately after the nest) and are in any case covered by R3b, the drain before
`END SUBROUTINE`.

So the rule set is complete for these eight files.  It is **not** a general result: any future
file added to the port must be re-scanned, because R2 alone does not see scalars.
