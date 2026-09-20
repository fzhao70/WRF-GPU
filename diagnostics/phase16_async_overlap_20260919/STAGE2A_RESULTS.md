# Phase 16, stage 2a — the dycore kernel stream is asynchronous.  −5.37%, bit identical.

Derecho, 2026-09-19.  Build job **7531072** (`aecc43ae…`), A/B job **7531128**, node `deg0047`,
4×A100, phase-13 real case 250×250×60, specified BC, WSM6, repaired YSU, Noah-MP, 60 steps.
Baseline is the phase-16 baseline `bin_stage0/wrf.exe` (`e4ba0113…`).

## Headline

**0.17547 → 0.16605 s on the ordinary GPU step, −5.37%, bit identical on four independent
comparisons.**  The effect is 0.00943 s against a largest within-arm repeat span of 0.00068 s —
**14× the repeat floor**, and 4.7× the plan's 0.002 s threshold.

| radiation off | s/step | | radiation on | s/step |
| --- | ---: | --- | --- | ---: |
| baseline 1 | 0.17513 | | baseline 1 | 0.23636 |
| stage2a 1 | 0.16597 | | stage2a 1 | 0.22655 |
| stage2a 2 | 0.16612 | | stage2a 2 | 0.22636 |
| baseline 2 | 0.17581 | | baseline 2 | 0.23612 |
| **baseline mean** | **0.17547** | | **baseline mean** | **0.23624** |
| **stage2a mean** | **0.16605** | | **stage2a mean** | **0.22646** |
| **effect** | **−0.00943 (−5.37%)** | | **effect** | **−0.00979 (−4.14%)** |

Interleaved A-B-B-A on one node in one job, so node drift cannot produce it.  The radiation-on
arm recovers the same absolute 0.0098 s, which is the right shape: the change is in the dycore
and radiation is untouched.

## What changed

**524 `async(1)` clauses and 125 `!$acc wait(1)` lines across 8 files.  Not one executable
statement, bound, guard or expression was changed** — the generator strips every `!$acc` line
from both the ported file and `git show HEAD:<file>` and requires the remainder to be
byte-identical, and the build job re-runs that check against HEAD before compiling.

| file | `async(1)` | `wait(1)` |
| --- | ---: | ---: |
| `dyn_em/module_diffusion_em.F` | 180 | 53 |
| `dyn_em/module_big_step_utilities_em.F` | 137 | 35 |
| `dyn_em/module_small_step_em.F` | 55 | 10 |
| `share/module_bc.F` | 48 | 12 |
| `dyn_em/module_em.F` | 48 | 8 |
| `dyn_em/module_advect_em.F` | 45 | 2 |
| `dyn_em/module_bc_em.F` | 7 | 3 |
| `dyn_em/module_ieva_em.F` | 4 | 2 |
| **total** | **524** | **125** |

**One queue, and it is the queue the halo pack already uses.**  `f_pack.F90` has launched the
pack `async(1)` since 2026-07-25, drained by `acc_wait(1)` at the top of `RSL_LITE_EXCH_{X,Y}`
(`c_code.c:1045,1092`) and `RSL_LITE_EXCH_PERIOD_{X,Y}` (`period.c:388,443`) — immediately
before MPI touches the device-resident send buffer.  Putting the dycore on the same queue makes
those four *existing* waits drain the dycore too, so **no new halo-side synchronisation was
added at all**, and because a single queue is in-order, kernel-to-kernel ordering is
byte-for-byte what it was.  The only thing async removes is the implicit host-side barrier at
the end of each region.

`advect_u`, `advect_v`, `advect_w` and `advect_scalar` were left synchronous: 4 constructs each
bracketing 400-500 host statements, holding 1,269 of the ~1,500 array-touching host statements
but only 8 of the 438 free barriers.  78% of the hazard surface for 1.8% of the benefit.

## Correctness — four comparisons, not one

A missed wait is a data race, and a race need not show on any given run, so a single comparison
against the baseline can pass by luck.  The two arms of stage 2a were therefore also compared
**against each other**; a genuine race makes them differ even when both differ from nothing.

| comparison | what it tests | result |
| --- | --- | --- |
| baseline vs stage2a, rad off | identity | **BIT IDENTICAL** (269 vars, 261,248,205 elements) |
| stage2a rep 1 vs rep 2, rad off | **run-to-run determinism** | **BIT IDENTICAL** |
| baseline vs stage2a, rad on | a different code path | **BIT IDENTICAL** (301 vars, 267,200,301 elements) |
| stage2a rep 1 vs rep 2, rad on | determinism, rad path | **BIT IDENTICAL** |

## The mechanism, measured

Paired Nsight passes, same job, same node, per rank per step.  A profiled run's `step_wall` is
inflated; the ratios are the signal.

| | baseline | stage2a | change |
| --- | ---: | ---: | ---: |
| **idle — CUDA sync** | 0.01594 | **0.00927** | **−41.83%** |
| **idle — CUDA launch** | 0.01544 | **0.01258** | **−18.52%** |
| idle — CUDA other | 0.00894 | 0.00783 | −12.38% |
| idle — MPI | 0.08839 | **0.09540** | **+7.92%** |
| GPU kernel time | 0.07972 | 0.07883 | −1.11% |
| GPU copy engine | 0.01581 | 0.01551 | −1.89% |
| GPU idle, total | 0.20593 | 0.19170 | −6.91% |

**Kernel time is flat and sync idle fell by 42%.**  The arithmetic did not move; the waiting
did.  That is exactly what the design predicted and is the strongest evidence the change did
what it was meant to and nothing else.

**MPI idle rose 7.92%, and that is expected.**  The rank now reaches the halo exchange ~9 ms
earlier in the step, so it spends longer waiting for a peer that did not.  This is rank skew,
not new communication cost — see "what this says about stage 1" below.

### Migration did not regress (gate 6)

| per rank per step | baseline | stage2a | change |
| --- | ---: | ---: | ---: |
| host → device | 61.9 MB | 61.8 MB | −0.10% |
| device → host | 61.9 MB | 61.8 MB | −0.11% |
| separate transfers | 2201 | 2218 | +0.79% |
| copy-engine time | 0.00955 s | 0.00944 s | −1.20% |
| GPU page faults | 5192 | 5457 | +5.11% |

Flat.  Phase 15's rejected action 4 looked plausible and raised migration 59.0 → 72.8 MB per
rank per step; this is the check that caught it, and stage 2a passes it.

## Section attribution (`WRF_PROF_SYNC=1` on both binaries — this is what stage 0 bought)

From this stage on a `WRF_PROF_SYNC=0` section table is a launch-overhead table and must not be
quoted.  Stage 0 recorded the two agreeing on a binary with zero `async` clauses, which is what
makes this table comparable to everything measured before it.

| section | baseline | stage2a | change |
| --- | ---: | ---: | ---: |
| `SOLVE_EM_TOTAL` | 0.17685 | 0.16643 | **−5.89%** |
| `rlx_bdy_scalar_tim` | 0.00045 | 0.00019 | −59.18% |
| `calc_mu_uv_tim` | 0.00014 | 0.00007 | −52.88% |
| `spec_bdynhyd_tim` | 0.00066 | 0.00035 | −46.63% |
| `relax_bdy_dry_tim` | 0.00296 | 0.00162 | **−45.25%** |
| `phys_bc_tim` | 0.00138 | 0.00080 | −42.45% |
| `bc_end_tim` | 0.00059 | 0.00034 | −42.06% |
| `set_phys_bc2_tim` | 0.00069 | 0.00041 | −40.35% |
| `set_phys_bc_tim` | 0.00090 | 0.00059 | −34.66% |
| `advance_w_tim` | 0.00320 | 0.00222 | −30.50% |
| `hor_diff_tim` | 0.00319 | 0.00244 | −23.58% |
| `advance_uv_tim` | 0.00173 | 0.00134 | −22.64% |
| `small_step_prep_tim` | 0.00148 | 0.00117 | −20.84% |
| `deform_div_tim` | 0.00719 | 0.00608 | −15.50% |
| `physics_block_tim` | 0.09139 | 0.08896 | −2.67% |
| `surf_driver_tim` | 0.04325 | 0.04383 | **+1.34%** |
| `micro_driver_tim` | 0.00457 | 0.00487 | **+6.53%** |

Every ported section fell, most of them by 20-60%.  `physics_block` fell 2.67% although
physics was not touched — the phase-14/15 spillover effect again.  `surf_driver` and
`micro_driver` rose slightly; both are untouched physics and both are within the range these
sections move between any two passes.

**`relax_bdy_dry_tim` fell 45.25% (0.00296 → 0.00162, a saving of 0.00134 s/step).**  That is
the routine the uncommitted phase-14 working-tree patch targets, and its report estimated
"about 1-3 ms/step" from cutting `relax_bdytend`'s launch count 156 → 12.  Async has already
taken 1.34 ms of it without changing the loop mapping and without the underoccupancy risk that
report flagged.  **Re-baseline that patch against this binary before spending a build on it.**

## What this says about stage 1

Stage 1 — overlap the halo exchange with interior compute — is the plan's largest and hardest
item and targets the MPI idle term.  After stage 2a that term is **0.09540 s/step, 34% of the
profiled step and now the single largest bucket**.  But stage 1 only pays if that idle is
*transfer latency*.  Stage 2a made it go **up** by making this rank faster, which is the
signature of *rank skew* — the peer has not reached its Isend yet.

`external/RSL_LITE/rsl_skew_probe.h` is an opt-in build already written and already wired in
(`-DRSL_SKEW_PROBE`) that decomposes `MPI_Wait` into skew and transfer with a barrier before
the posts, and separately times the host cost of `RSL_LITE_PACK` and of the `MPI_Comm_f2c` +
`MPI_Cart_shift` that it redoes on every one of its ~996 invocations per step.

**One probe build and one short run answer both the stage-1 go/no-go and the stage-3 sizing.**
Do it before either.  See `stage3/NOTES.md`.

## Reproduce

```
qsub scripts/build_stage2a.pbs     # ~9 min; regenerates and re-asserts the port against HEAD
qsub scripts/run_stage2a.pbs       # 13 passes + paired Nsight, ~10 min on one 4xA100 node
```

Generator `stage2/make_port_stage2a.py`; scope analysis `stage2/removable_barriers.py`;
design and evidence `stage2/DESIGN.md`.
