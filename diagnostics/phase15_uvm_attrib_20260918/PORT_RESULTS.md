# Phase 15, action 2 — the four host-only routines are ported

Derecho, 2026-09-18.  Build job **7528422** (ported `a22bb6b1…`), A/B job **7528507** (one node,
`deg0034` class).  Pre-port binary is phase 15's `6af974cc…`.  4×A100, phase-13 real case,
60 steps.  Every number below is from a clean, uninstrumented pass.

## Headline

**−29.64% on the ordinary GPU step, bit identical, and four A100s now beat a full 128-core
Derecho CPU node.**

| radiation off, ordinary step | s/step |
| --- | ---: |
| pre-port (0.30842 / 0.31108) | 0.30975 |
| **ported (0.21791 / 0.21795)** | **0.21793** |
| CPU, 128 ranks, same machine | 0.22734 |
| CPU, 64 ranks | 0.22960 |

**0.30975 → 0.21793 s/step.**  The effect is 0.09182 s against a within-arm repeat span of
**0.00004 s** on the ported binary — 2,300× the repeat floor.  Interleaved A-B-B-A on one node
in one job, so node drift cannot produce it.  Against the CPU the verdict flips: phase 15 had
the CPU ahead by 1.362×; the GPU is now ahead by **1.043×**.

With radiation on the ordinary step falls 0.37263 → 0.27915 (−25.09%) and the radiation step
4.02475 → 3.92800 (−2.40%).  Radiation-on totals are still CPU-favourable (0.74355 vs 0.42077
over all steps) — radiation itself is untouched by this port and remains 2.26× slower than the
CPU, which is phase 15's separate finding.

**Correctness: BIT IDENTICAL.**  `wrfout` from the pre-port and ported arms *of this same job*,
compared on raw bits (floats viewed as unsigned integers, so a signed zero or NaN payload would
show): **269 variables, 261,248,205 elements, zero differences.**

## What was changed

21 `!$acc` comment lines across 15 loop nests in two files.  **Not one executable statement,
bound, guard or expression was changed** — a machine check strips every `!$acc` line from both
the ported file and `git show HEAD:<file>` and requires the remainder to be byte-identical, and
that check runs again inside the build job before compiling.

| routine | file | nests | directive |
| --- | --- | ---: | --- |
| `spec_bdytend` | `share/module_bc.F` | 4 | `parallel loop gang vector collapse(2)` on the inner pair |
| `spec_bdy_final` | `share/module_bc.F` | 4 | same, `private(bfield) firstprivate(xmsf,xmu)` |
| `moist_physics_finish_em` | `dyn_em/module_big_step_utilities_em.F` | 2 | `collapse(3)`, private/firstprivate scalars |
| `phy_prep_part2` | `dyn_em/module_big_step_utilities_em.F` | 5 | `collapse(3)` |

Three decisions that were not obvious:

* **`xmsf` and `xmu` needed `firstprivate`, not `private`.**  They are set to 1. before the loop
  and only *conditionally* reassigned inside (`if(msfcouple)`, `if(mucouple)`).  A plain
  `private` would leave them uninitialised whenever the condition is false and silently change
  the answer.  `firstprivate` reproduces the host semantics exactly.
* **The outer boundary loops stay on the host.**  `spec_zone` is forced to 1 in
  `share/module_check_a_mundo.F:249`, so the outer loop has one iteration; putting the directive
  on the inner pair gives one launch of ~7,500 threads instead of a single gang.
* **Only the 5 nests of `phy_prep_part2` that actually execute were ported, not all 78.**  The
  rest are behind `cu_physics`, `shcu_physics` and `grid_fdda` guards that are 0 in this case.
  Phase 14 reverted a whole-file port of `advance_ppt` for exactly this reason: directives on
  dead branches ship untested.

**The compiler overrode one of those clauses.**  `-Minfo` shows it emitted
`implicit reduction(max:mptenmax)` and `reduction(min:mptenmin)` in `moist_physics_finish_em`
instead of honouring the `firstprivate` written there.  That is harmless — those two scalars and
the four index trackers are dead (they appear on 12 lines in the routine, 2 of them
declarations, and the routine ends immediately after the nest) — but the clause that was applied
is not the clause that was written, and the result stands on the bit comparison, not on intent.

## Where the −29.64% came from: not from the four routines

The four routines' own device time is negligible.  From the `NVCOMPILER_ACC_TIME` pass:

| routine | kernels launched (60 steps) | device time | data-transfer lines |
| --- | ---: | ---: | ---: |
| `spec_bdytend` | 1,920 | ~0.0 ms | **0** |
| `spec_bdy_final` | 720 | ~0.0 ms | **0** |
| `phy_prep_part2` | 240 | 2.9 ms | **0** |
| `moist_physics_finish_em` | 120 | 2.4 ms | 3 (60 copyin, 60 copyout, 60 copyin) |

So the new kernels cost about 5 ms of device time across 60 steps while the step fell by 92 ms
per step.  **The win is the migration that stopped, not the arithmetic that moved.**

The three transfer lines in `moist_physics_finish_em` are the compiler's reduction scalars going
back to the host once per call.  Everywhere else the implicit `[if not already present]` clauses
`-Minfo` predicted do **not** fire — which `-Minfo` alone can never establish, and which is why
this pass exists.

### Measured: the unified-memory traffic halved

Paired Nsight unified-memory passes, same job, same node, per rank per step:

| | pre-port | ported | change |
| --- | ---: | ---: | ---: |
| host → device | 244.6 MB | **127.7 MB** | **−47.8%** |
| device → host | 245.5 MB | **127.7 MB** | **−48.0%** |
| separate transfers | 9,627 | 4,902 | −49.1% |
| copy-engine time | 0.04080 s | 0.02162 s | −47.0% |
| GPU page faults | 7,331 | 5,682 | −22.5% |

### And the kernels that were never touched got faster

| device-side, per rank per step | pre-port | ported | change |
| --- | ---: | ---: | ---: |
| kernel time (union) | 0.13684 | **0.08982** | **−34.4%** |
| copy-engine time | 0.04690 | 0.02776 | −40.8% |
| GPU busy | 0.15862 | 0.10418 | −34.3% |

Kernel time fell by a third although this port *added* 2,880 kernel launches per 60 steps.  GPU
page faults taken during a kernel are charged to that kernel's duration, so removing the host
touches made the existing kernels shorter.  The section table shows the same thing in routines
nobody edited: `relax_bdy_dry` 0.02631 → 0.00354 (−86%), `advance_mu_t` 0.00797 → 0.00265,
`advance_w` 0.00791 → 0.00334, `small_step_prep` 0.00354 → 0.00174.  This is the phase-14
spillover effect again, and larger.

One section moved the other way: `pbl_driver` 0.03804 → 0.04693 (+23%), with `surface_driver`
flat at 0.0513.  Not explained here.  Those two are now **43.2% of the ported step** and are the
next target.

## Where the step stands now

| 4×A100, radiation off, per rank per step | s | % of the 0.21793 step |
| --- | ---: | ---: |
| GPU kernels | 0.08982 | 41.2% |
| GPU copy engine | 0.02776 | 12.7% |
| **GPU busy** | **0.10418** | **47.8%** |
| GPU idle | 0.11375 | 52.2% |

The device is still idle for over half the step, and the copy engine still spends 12.7% of it
moving managed pages — 127.7 MB each way per rank per step remains.  Phase 15's attribution said
46% of the migration is outside the registry state list; this port could not touch that, and the
residual is consistent with it.

Leaf section coverage rose from 77.0% to 81.6%.

## Reproduce

```
qsub scripts/build_port.pbs        # asserts directives-only against HEAD, then compiles
qsub scripts/run_ab.pbs            # A-B-B-A, wrfout bit compare, ACC_TIME, paired UVM passes
```

`scripts/make_port.py` regenerates `src_port/` from `HEAD` and re-runs the directives-only check.
