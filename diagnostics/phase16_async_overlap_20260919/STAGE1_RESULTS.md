# Phase 16, stage 1 — overlap the halo exchange with interior compute

Derecho, 2026-09-19/20.  Binaries `ee1d1d76` (1a), `218cbcce` (1b), `d99a6b15` (1c),
`30578022` (1d), `4beee150` (1e).  Baseline is stage 2c (`7f98b793`, 0.16269 s/step).

## Verdict

| piece | result |
| --- | --- |
| **1a — split the exchange into post/wait** | **KEEP.**  Bit identical x4, performance neutral (+0.11% / −0.25%).  Reusable infrastructure |
| **1e — run interior compute in the gap** | **REJECT.**  Correct and bit identical x4, but **+1.54% / +1.41% SLOWER** |
| **the zero-extent guard** | **KEEP as a bug fix**, independent of stage 1 |

**Nothing from stage 1 is installed or committed.**  Phase 16's accepted head remains stage 2c.

## What each build did

* **1a** split `RSL_LITE_EXCH_Y` into `_POST` (drain the pack, `MPI_Cart_shift`, post Irecv/Isend)
  and `_WAIT` (MPI_Wait, reset cursors), and called the halves **back to back with nothing
  between**.  It overlaps nothing; it exists to prove the plumbing separately.
* **1b** moved `advance_mu_t`'s interior `[its..ite-1] x [jts..jte-1]` between the halves, with
  the L-shaped boundary after — the real overlap.  **63.92 s/step.**
* **1c** control: the identical three-way split with all three calls AFTER the wait, so no
  overlap.  **63.9 s/step, identical to 1b** — proving the gap is free and the split is the
  trigger.
* **1d** bracketed the two halo calls in their own section timers.  `halo_c_post` 0.00032 s,
  `halo_c_wait` 0.00170 s — the halo was exonerated.
* **1e** = 1b plus the zero-extent guard.  **0.16496 s/step, bit identical x4.**

## The 400x: a zero-extent tile becomes a 2^31-block launch

`NVCOMPILER_ACC_TIME` on **rank 3**:

| rank 3, `advance_mu_t` | 2c | 1c |
| --- | ---: | ---: |
| total | 11,070 us | **254,547,279 us** |
| construct 1188 grid | `[6974]` | **`[6974-2147483647]`** |
| construct 1188 device time | 3,810 us | 127,269,402 us (avg **1.06 s/launch**) |

With `specified = .true.` the routine clamps `i_end = min(ite, ide-2)`.  A boundary-strip call
passing `its = ite = i_end(ij) = ide-1` on a domain-edge rank yields `i_start = ide-1`,
`i_end = ide-2` — **extent zero**.  `collapse(3)` computes its trip count as a PRODUCT, and
NVHPC turns the empty extent into a maximally sized grid of empty work instead of skipping.

Rank 3 owns two domain edges, ranks 1–2 one each, rank 0 none, which is exactly the measured
`advance_mu_t_tim` split of **63.67 / 32.24 / 32.21 / 0.006 s**.

**Every diagnostic before this read `rsl.error.0000` — rank 0, a rank that was merely blocked
in MPI.**  That is why 99.5% of the step looked "unaccounted", why the GPU looked idle, and why
`MPI_Wait` looked like 99.7% of the runtime.  All of those were true *of a waiting rank*.  On an
asymmetric problem rank 0 is the least informative rank available.

### The fix

One executable statement, after the clamp and outside its `ENDIF`, in `advance_mu_t` and
`advance_w`:

```fortran
IF ( i_start > i_end .OR. j_start > j_end ) RETURN
```

Bit-identical by construction: every loop in both routines is bounded by `i_start..i_end`,
`j_start..j_end` or `k_start..k_end`, so returning writes exactly what zero-trip loops write.

**Deliberately NOT applied** to `advance_uv` or `rk_update_scalar{,_pd}`: they also loop over
`i_start_up..i_end_up`, `i_start_u_tend..`, `i_start_spc..i_end_spc`, and `i_start > i_end` does
not imply those are empty.  A blanket return there would skip work the original performs —
trading a loud performance bug for a silent wrong answer.  ~35 further routines carry the same
latent trap; none is reachable today because nothing passes them a degenerate strip.

**This is a pre-existing trap in the code base, not something the port introduced.**  Any
bounds-based split that can produce an empty tile hits it, and it fails as a ~387x slowdown on
one rank with no error message.

## Why the overlap still loses

| | 2c | 1e | change |
| --- | ---: | ---: | ---: |
| `SOLVE_EM_TOTAL` | 0.16298 | 0.16559 | **+1.60%** |
| **`advance_mu_t_tim`** | **0.00233** | **0.00480** | **+105.5%** |
| `advance_w_tim` | 0.00225 | 0.00225 | +0.3% |
| every other section | — | — | noise |

`advance_mu_t` **doubled**, and its +0.00246 s accounts for essentially all of the +0.00261 s
regression.  Three launches per construct instead of one, two of them a single column and a
single row — badly under-occupied.  That fixed cost exceeds the MPI time available to hide
behind it at this site.

Per-rank `advance_mu_t_tim` confirms the guard works and shows the residual imbalance:

| rank | 2c | 1e |
| --- | ---: | ---: |
| 0 | 0.00233 | 0.00480 |
| 1 | 0.00218 | 0.00376 |
| 2 | 0.00215 | 0.00327 |
| 3 | 0.00215 | **0.00223** |

Rank 3 — 63.67 s before the guard — is now the cheapest, because its degenerate strips return
immediately.

## Hypotheses this stage refuted

Recorded because each was plausible, each was written down, and each was killed by a measurement
rather than by argument:

1. **"GPU-direct MPI needs the host in the MPI stack, so the post/wait gap stalls the
   transfer."**  Refuted by 1c: with nothing in the gap, the slowdown is identical.
2. **"Three calls triple the per-call data regions and that is the cost."**  Refuted by
   ACC_TIME: all accelerator regions grew 0.0153% of the slowdown.
3. **"The cost is in `advance_mu_t`."**  Refuted on rank 0 (+3.6 ms of 63,641 ms) — and then
   *confirmed* on rank 3.  The refutation was an artefact of reading one rank.
4. **"The cost is in the split halo."**  Refuted by 1d: 0.0002 s and 0.0017 s.
5. **"Splitting at the call level is safer than splitting inside the nest."**  True about
   arithmetic, blind to cost: the call split doubled the routine.

## What would have to change for overlap to pay

The idea is not refuted; **this site is a poor one for it.**  1a proved the exchange split is
free, and 1e proved the overlap is correct.  The loss is entirely the cost of *exposing* the
interior/boundary split, not the overlap itself.  A site would need both:

* **enough MPI time to hide** — at this exchange there is little in the healthy case; the
  0.06925 s/step of MPI idle is not concentrated here; and
* **a cheap split** — a boundary that is a small fraction of the work and does not collapse into
  one-cell kernels.  Splitting inside the nest (one call, interior loop then boundary loop)
  removes the per-call overhead but not the under-occupied boundary kernels.

Before any further attempt, measure which exchange actually holds the MPI idle.  Stage 1 aimed
at `HALO_EM_C` because it sits in the small-step loop, not because it was measured to be the
expensive one.

## Reproduce

```
qsub scripts/build_stage1a.pbs ; qsub scripts/run_stage1a.pbs     # the split, neutral
qsub scripts/build_stage1e.pbs ; qsub scripts/run_stage1e.pbs     # overlap + guards
```

Generators: `stage1/make_halo_split.py`, `make_port_stage1{a,b,c,d}.py`, `make_guard_1e.py`.
Analysis: `stage1/scan_split_eligibility.py`, `scan_collapse_trap.py`, `halo_pingpong.c`.
Design and evidence: `stage1/DESIGN.md`.
