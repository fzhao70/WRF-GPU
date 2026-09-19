# Phase 16, stage 2b — hoist the drains outward.  Analysis done, nothing built.

## What 2b would do

Stage 2a gave every ported routine a drain before it returns (rule R3b, 72 of them) precisely so
that `solve_em.F`, `module_first_rk_step_part1.F` and `part2.F` could stay untouched — nothing is
ever in flight when control is back in the caller.  That is a conservative choice made to keep
stage 2a safe by construction.

2b removes most of those 72 and puts a much smaller number of drains at the points where the
caller actually touches device memory on the host.

**Why it is the best remaining directives-only move:** stage 2c is direct evidence that removing
host-side barriers pays well above face value — two clauses bought −2.10% on the step and
**−22.84% on MPI idle**, because a shorter host critical path makes every rank reach the next
exchange sooner.  The 72 routine-exit drains are exactly that kind of barrier.  After stage 2c,
`idle_in_cuda_sync_s` is still 0.00685 s/step, 4.2% of the step.

## The caller scan

`scan_caller_touches.py` joins free-form continuations and classifies every executable statement
in the three caller files.

| file | lines | statements | executable | CALL | referencing a subscripted name |
| --- | ---: | ---: | ---: | ---: | ---: |
| `solve_em.F` | 5204 | 2927 | 1112 | 274 | 162 |
| `module_first_rk_step_part1.F` | 2029 | 455 | 161 | 45 | 23 |
| `module_first_rk_step_part2.F` | 1133 | 545 | 196 | 54 | 29 |

**A first version of this scan was wrong and its answer was reassuring, which is the dangerous
combination.**  It stripped comments *after* joining continuation lines, so once the accumulated
text contained any `!`, the truncation left a stale trailing `&` and the join ran away:
`solve_em.F` reported **3 statements for 5,204 lines** and almost no host touches.  Comments must
be stripped per line, before joining.  The rewritten scan is in `scan_caller_touches.py` and
documents the bug in its own header.  **It still has residual continuation defects** — some
`CALL` argument fragments are reported as free-standing assignments — so its output is a
candidate list to read, not a verdict.

## The real host touches found, verified by reading the source

* **`solve_em.F:927,930` — the adaptive-timestep CFL check.**
  `IF (max_horiz_cfl_tmp(ij) .GT. grid%max_horiz_cfl)` reads arrays that `rk_tendency` writes.
  Guarded by `IF (config_flags%use_adaptive_time_step)`, which is `.false.` in the phase-13 case,
  so it is a **dead branch here** — but a drain on a dead branch costs nothing and 2b must place
  one anyway.  Phase 14's lesson was about *directives* on dead branches shipping untested; a
  *wait* has no such risk.
* **`module_first_rk_step_part2.F:794` — `grid%rthcuten(i,k,j) = 0.0`**, a host write to a 3-D
  model array, under `IF (grid%dfi_stage == DFI_FWD)`.  Also dead in this configuration.
* `module_first_rk_step_part2.F:781-784` — `i_start = grid%i_start(ij)` and friends read the
  tiling index arrays, which are set on the host and never written by a kernel.  **Not** hazards.

## What 2b costs that 2a did not

Removing the routine-exit drains means putting drains into `solve_em.F`.  That file is
**instrumented** in every phase-15/16 build tree (70 `wrfprof_*` calls) and the instrumentation
is not in git, so the gate changes shape: the "every non-`!$acc` line is byte-identical to
`git show HEAD:`" assertion becomes "byte-identical to the build tree's instrumented file", plus
a separate assertion that *that* file is HEAD plus `wrfprof` calls only.  Manageable, but it is a
new gate that has to be written and is easy to get subtly wrong.

## Prerequisites before building 2b

1. Fix the residual continuation defects in `scan_caller_touches.py`, or verify its candidate
   list by hand — the list is ~200 statements, which is readable.
2. Decide the drain set: at minimum the CFL block and the DFI block, plus any touch the corrected
   scan turns up.
3. Write the two-part gate described above.
4. Keep R2, R4 and R5 from stage 2a unchanged; only R3a/R3b are in scope.

**Not started.  Do not build this from the current scan output.**


---

# BUILT AND REJECTED 2026-09-19.  See ../STAGE2B_RESULTS.md.

The plan in this file was carried out: the scan was corrected (the runaway continuation join was
caused by `#if`/`#endif` and full-line comments sitting INSIDE continued statements, not only by
the comment-stripping order), the drain set was decided from the PREPROCESSED sources, and the
two-part gate was written and caught a real discrepancy on its first run.

**The build races.**  Dropping the 77 routine-exit drains makes stage2b differ from itself with
radiation on (57 variables).  The host-touch analysis in this file was correct as far as it
went — the CORDEX and DFI blocks genuinely are not in the binary — but it did not account for
the **physics queue**: physics has no `async`, runs on the synchronous CUDA stream, and the
runtime does **not** serialise that against `async(1)`.

The corrected caller scan and its output (`CALLER_TOUCHES.txt`) remain valid and reusable.
