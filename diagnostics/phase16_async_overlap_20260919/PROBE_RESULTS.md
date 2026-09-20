# Phase 16 — the RSL skew/transfer decomposition.  Both prior hypotheses refuted.

Derecho, 2026-09-19.  Build job **7531221** (`73005c62…`), run job **7531242**, node `deg0047`,
4×A100, phase-13 real case, 60 steps.  Seeded from `build_stage2a`, so this describes the model
*after* stage 2a.  `external/RSL_LITE/rsl_skew_probe.h`, built with `RSL_SKEW_PROBE=1`.

**Nothing here is a performance number.**  The probe inserts an `MPI_Barrier` before every
exchange, which serialises what was pipelined.  It is a decomposition.

## The numbers

Per rank per step, summed over 4 ranks and divided by 4 ranks × 60 steps.

| | radiation off | | radiation on | |
| --- | ---: | ---: | ---: | ---: |
| skew (barrier) | 0.01189 s | **30.1%** | 0.03899 s | 59.3% |
| transfer (`MPI_Wait` after the barrier) | 0.02757 s | **69.9%** | 0.02674 s | 40.7% |
| `RSL_LITE_PACK` host, 1380 calls/step | **0.00836 s** | 6.1 µs/call | 0.00871 s | 6.3 µs/call |
| — of which `MPI_Comm_f2c` + `MPI_Cart_shift` | 0.00013 s | **1.6%** | 0.00013 s | 1.5% |

## What it refutes

### 1. "The MPI wait is rank skew, so stage 1 will not pay."  WRONG for this configuration.

With radiation off — the configuration this whole phase is tuned in — **skew is 30.1% and the
residual is 69.9%**.  Stage 1's premise is *not* refuted, and the case for building it is
stronger than it looked an hour ago.

The reasoning that pointed the other way came from `rsl_skew_probe.h`'s own header, which
argues from a **400³ 4×V100 physics-off** profile.  This case is **250×250×60 4×A100 with full
physics**.  The extrapolation did not hold.  Stage 2a's MPI idle *rising* 7.92% is consistent
with skew but never established it — a rank that finishes its compute earlier waits longer
whether the residual is skew or wire time.

**With radiation on, skew is 59.3%** — radiation runs on 1 step in 8 and is the largest single
imbalance in the model, so that flip is expected and does not change the radiation-off verdict.

### 2. "`RSL_LITE_PACK` redoes MPI topology on every call; cache it."  DEAD.

The header nominated `MPI_Comm_f2c` + `MPI_Cart_shift` as "the suspected bulk of that host
cost".  Measured, it is **1.6%** — 0.00013 s/rank/step.  Caching the communicator and the four
neighbour ranks would buy nothing.  One short job closed a change that would otherwise have
been written and built on a plausible-sounding argument.

## What it establishes

**`RSL_LITE_PACK`'s host cost is 0.00836 s/rank/step — 5.0% of the 0.16605 s stage-2a step**,
spent making 1,380 calls at 6.1 µs each, and only 1.6% of it is the topology lookup.  That is
the number stage 3 should be sized against.

It is much larger than stage 3's device-side upside.  In the paired stage-2a UVM traces the
halo pack and unpack kernels are **42.3% of all launches but only 6.1% of kernel time**
(0.00472 of 0.07735 s/step), and batching can recover only the efficiency difference between
1,372 small kernels and a few large ones, not the work itself.

**So stage 3 is a host-side optimisation with a device-side side-effect, not the reverse.**

## One caveat, stated because it bounds the conclusion

The probe's header is explicit that what remains after the barrier is "transfer **plus
post-barrier jitter**".  At 237 µs/call for a halo slice of order 78 KB the implied rate is
~0.33 GB/s, far below either the NVLink or the 100 GbE RoCE rail, so a substantial part of that
residual is very likely jitter rather than wire time.

**69.9% is therefore an upper bound on what stage 1 could hide, not an estimate of it.**  What
the probe settles is the weaker but sufficient claim: *skew does not dominate with radiation
off*, so stage 1 cannot be dismissed on the skew argument.  Separating jitter from wire time
would need a different instrument — a timed point-to-point microbenchmark on the same
node at the same message sizes.

---

# Probe 2 — re-run on the stage-2c binary.  Stage 3's target has shrunk by 56%.

Build job **7531405** (`bin_probe2`), run job **7531472**, seeded from `build_stage2c`.

Probe 1 ran on the stage-2a binary, whose halo **unpack was still synchronous**, so the
entry-to-exit time of every `pu=1` `RSL_LITE_PACK` call included that implicit barrier.  Its
0.00836 s/rank/step therefore measured a cost that stage 2c has since removed.  This re-run
measures what is actually left.

| per rank per step | probe 1 (stage 2a) | probe 2 (stage 2c) | change |
| --- | ---: | ---: | ---: |
| `RSL_LITE_PACK` host, radiation off | 0.00836 s | **0.00369 s** | **−56%** |
| per call | 6.1 µs | **2.7 µs** | −56% |
| — of which MPI topo | 0.00013 s (1.6%) | 0.00013 s (3.5%) | unchanged in absolute terms |
| skew, radiation off | 0.01189 s (30.1%) | 0.01158 s (29.6%) | ~unchanged |
| transfer, radiation off | 0.02757 s (69.9%) | 0.02753 s (70.4%) | ~unchanged |
| skew, radiation on | 0.03899 s (59.3%) | 0.03954 s (59.5%) | ~unchanged |

**Independent corroboration of stage 2c.**  The probe says stage 2c removed 0.00467 s/rank/step
of `RSL_LITE_PACK` host cost; the clean A/B measured a 0.00347 s/step gain.  The probe build
carries a barrier that changes the dynamics, so the two are not required to match — but they
agree in magnitude, from two instruments that share no code path.

## What this does to stage 3

**Stage 3's target is now 0.00369 s/rank/step — 2.3% of the ~0.1617 s step, not the 5.0% that
probe 1 implied.**  Stage 2c took more than half of it with two clauses, because the dominant
term was the per-call barrier, not the packing work or the bookkeeping.

Batching cannot recover all of what is left: the descriptor list has to be built and uploaded,
and the surviving kernels still launch.  A realistic recovery is **1-2% of the step**, against:

* a C and Fortran restructuring of `external/RSL_LITE` (descriptor lists in device memory, a
  flush hook, a 2-D or prefix-sum kernel);
* **not** directives-only, so bit-identity is no longer guaranteed by construction — the
  layout argument still holds, but it becomes a claim to be tested rather than a property;
* an unsolved design problem on the unpack side: the pack phase has a natural flush point (the
  existing `acc_wait(1)` at the top of `RSL_LITE_EXCH_*`), but the **last unpack of a halo has
  nothing after it** to trigger a flush before the next dycore kernel reads the halo.  Either
  the halo `.inc` macros gain an explicit flush call — which means regenerating them from the
  Registry — or the flush is driven by counting variables against the pack phase, which is
  fragile.

**Recommendation: stage 3 is now marginal and should not be next.**  Two cheaper things are
ahead of it:

1. **Stage 2b** — hoist the 125 `wait(1)` lines outward (drop a routine-exit drain where the
   caller's next act is another queue-1 routine or a halo exchange, which drains anyway).
   Directives-only, bit-identity-gated, and stage 2c is direct evidence that removing host-side
   barriers pays more than its face value: it bought −2.10% on the step and −22.8% on MPI idle.
2. **Stage 1** — the transfer term is 70.4% of the halo wait with radiation off and stage 2c
   left MPI idle at 0.06925 s/step, the largest single bucket.  Still the biggest prize, still
   the hardest, and still a decision the user owns because the tolerance question is theirs.

The `topo` micro-fix remains dead at 0.00013 s/rank/step whichever binary it is measured on.
