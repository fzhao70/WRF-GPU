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

---

# Phase 15, action 3 — the residual host touches

Build job **7529422** (`9bcd1f2b…`), A/B job **7529453**.  Baseline is the action-2 binary
`a22bb6b1…`.  Same case, same node, same gates.

## Headline

**−19.16% on top of action 2, bit identical.**

| radiation off, ordinary step | s/step |
| --- | ---: |
| phase-15 baseline (pre-action-2) | 0.30975 |
| after action 2 | 0.21817 |
| **after action 3** | **0.17637** |
| CPU, 128 ranks, same machine | 0.22734 |

Repeat span on the action-3 binary is **0.00000 s** (0.17637 twice).  Cumulatively the ordinary
step is down **43.06%** from the phase-15 baseline, and four A100s are now **1.289× faster** than
a full 128-core Derecho CPU node with radiation off — against 1.362× *slower* when phase 15
started.

Radiation on: ordinary step 0.28181 → 0.23637 (−16.1%); radiation step 3.93792 → 3.88372 (−1.4%).

**Correctness: BIT IDENTICAL.**  269 variables, 261,248,205 elements, zero differences, against
the action-2 arm of the same job.

## What was changed

6 `!$acc` lines, 6 nests, 3 files, machine-verified directives-only against HEAD:

| routine | file | nests | share of the residual faults it owned |
| --- | --- | ---: | ---: |
| `pbl_driver` | `phys/module_pbl_driver.F:1040` | 1 | 46.4% |
| `surface_driver` | `phys/module_surface_driver.F:2832` | 1 | 15.9% |
| `curvature` | `dyn_em/module_big_step_utilities_em.F` | 4 | 12.5% |

`noahmpwrfmain` (15.4%) and `cal_deform_and_div` (3.3%) are left for a later round.

## The whole-array copy did not fire

`-Minfo` predicted `implicit copy(rqiblten(:,:,:), rqvblten(:,:,:), rqniblten(:,:,:))` —
**unbounded**, because those three sit behind `IF(PRESENT(...))` and the compiler cannot bound
the slice.  Had it fired it would be roughly 51 MB per call and this change would be a large
regression.  Measured with `NVCOMPILER_ACC_TIME`, against the action-2 binary as the control:

| routine | action 2 (kernels / transfers / device ms) | action 3 |
| --- | ---: | ---: |
| `pbl_driver` | 0 / 0 / 0.0 | 60 / 294 / **0.5** |
| `surface_driver` | 480 / 960 / 5.3 | 540 / 1080 / 6.6 |
| `curvature` | 720 / 0 / 0.2 | 1080 / 0 / **1.3** |

The new transfers are 2–5 per step and the three routines' total device time rose by 2.7 ms
across 60 steps.  A fired whole-array copy would have dominated both.  `-Minfo` could not have
told us this either way; only the runtime dump could.

## Migration halved again

| per rank per step | action 2 | action 3 | change |
| --- | ---: | ---: | ---: |
| host → device | 127.7 MB | **59.0 MB** | −53.8% |
| device → host | 127.7 MB | **59.0 MB** | −53.8% |
| separate transfers | 4,837 | 2,190 | −54.7% |
| copy-engine time | 0.02176 s | 0.00949 s | −56.4% |
| kernel time (union) | 0.09198 | 0.07986 | −13.2% |
| GPU busy | 0.10667 | 0.09019 | −15.4% |

Against the phase-15 baseline of 244.6 MB each way, the migration is down **75.9%**.

## The action-2 regression is gone, and then some

`pbl_driver` had risen 23% in action 2 because `phy_prep_part2` left the `r*blten` family
device-resident and `pbl_driver` zeroed all six on the host.  Porting that one nest:

| section | pre-action-2 | action 2 | action 3 |
| --- | ---: | ---: | ---: |
| `pbl_driver` | 0.03804 | 0.04693 | **0.01855** |
| `surface_driver` | 0.05107 | 0.05127 | 0.04436 |
| `rk_tend` (untouched) | 0.01956 | 0.01983 | 0.01086 |
| `micro_driver` (untouched) | 0.00851 | 0.00863 | 0.00587 |

`pbl_driver` is 60.5% below its action-2 value and 51% below where it started.  `rk_tend` and
`micro_driver` were not edited in any round and fell 45% and 32% — the same spillover as before.

`surface_driver` is now the largest single section at **23.95%** of the step, and it still holds
the `noahmpwrfmain` faults inside it.  That is the next target.

One section moved the wrong way: `cu_driver` 0.00119 → 0.00440.  `cu_physics` is 0, so that
section should be near-empty; the absolute change is 0.0032 s and it is not explained.

Leaf coverage 81.6% → 76.7%, the untimed remainder again growing as a share of a smaller step.

---

# Phase 15, action 4 — REJECTED

Build jobs **7529547** and **7529641**, A/B jobs **7529559** and **7529962**.  Baseline is the
action-3 binary.  **Neither half of this change is kept.  Nothing was committed.**

Action 3 left 817 host page faults per rank per eight steps.  73% of them were in two places:
Noah-MP's output variable map (61.2%) and two `surface_driver` nests (11.7%).  Both were ported
by the same recipe that had just returned −29.64% and −19.16%.  Both failed.

## Noah-MP output map: +1.22%, and migration went UP

One directive on the 170-statement `do J`/`do I` nest that copies `NoahmpIO%X` back into the WRF
arrays after `NoahmpDriverMain` has written them on the device.

| radiation off, ordinary step | s/step |
| --- | ---: |
| action 3 | 0.17567 |
| + Noah-MP output map + surface_driver | **0.17780** |

**+1.22%**, radiation on +1.02%, bit identical.  Both candidate passes sit above both baseline
passes and the candidate repeat span is 0.00012, so the sign is not in doubt.

The failure is not the one that was expected.  `-Minfo` had predicted roughly **170 implicit
`copyout` clauses in whole-array form** (`tsk(:,:)`, `hfx(:,:)`, `snicexy(:,:,:)` …), which if
fired would have been ~85 MB per call.  `NVCOMPILER_ACC_TIME` shows `noahmpwrfmain` with
**0 transfers**, 120 kernels and 0.8 ms of device time across 60 steps.  They did not fire.

What went wrong is the opposite of the argument made for doing it:

| per rank per step | action 3 | + output map |
| --- | ---: | ---: |
| host → device | 59.0 MB | **72.8 MB** (+23%) |
| device → host | 59.0 MB | **72.8 MB** (+23%) |
| separate transfers | 2,217 | 2,826 |
| CPU page faults | 183 | **246** (+34%) |
| kernel time | 0.07871 | 0.08606 |

**Moving the output map onto the device increased migration.**  The reasoning for doing it was
"a device kernel (`NoahmpDriverMain`) wrote `NoahmpIO` last, so this is the phase-12 A1 pattern
rather than the A2 pattern."  That test was the wrong one.  The 170 destination arrays — `TSK`,
`HFX`, `QFX`, `LH` and the rest — are **read on the host afterwards**, so writing them from the
device relocated the host/device boundary instead of removing it and created a new ping-pong.
Phase 12 measured its A2 sibling at +1.570% for exactly this reason; that precedent was
explained away rather than believed.

**Correction to the rule in `wrapper-copy-payoff-depends-on-last-writer`:** the last writer being
on the device is **necessary but not sufficient**.  The next reader must be on the device too.

## surface_driver's two remaining nests: no measurable gain

Re-measured alone, with the Noah-MP directive reverted, so the two are not confounded:

| ordinary step | action 3 | + the two nests | delta | vs the largest repeat span |
| --- | ---: | ---: | ---: | ---: |
| radiation off | 0.17619 (span 0.00121) | 0.17681 (span 0.00003) | +0.35% | **0.51x** |
| radiation on | 0.23659 (span 0.00028) | 0.23962 (span 0.00238) | +1.28% | 1.27x |

Bit identical.  Radiation off the difference is **half the baseline arm's own repeat span** — it
is neither a gain nor a demonstrated regression, just not a win.  Radiation on is weak evidence
of a small cost.  Neither justifies the change.

Note what `surface_driver` did earlier by contrast: action 3's **single** directive on its
`uratx`/`vratx`/`tratx` block took its faults 672 -> 152 (−77%) and its section time 0.05127 ->
0.04436 (−13.5%).  The first nest carried 520 of the 616 faults removed; the next two carried
none.

## The transferable finding

**Fault count has stopped predicting payoff.**  It worked twice — 63.2% of faults removed gave
−29.64%, then 74.8% gave −19.16% — and then stopped: 73% gave +1.22% and 11.7% gave nothing.

The reason is structural, not statistical.  The cheap targets are gone.  Every fault that is
left sits in a routine whose *next reader* is on the host, so a directive relocates the boundary
rather than removing it.  The remaining 59 MB per rank per step is not reachable by porting one
nest at a time; it needs either the consumers moved as well (a much larger unit of work) or
explicit residency for the specific fields.

Reverted cleanly: `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90` restored to its pre-attempt
bytes, `patches/noahmp_gpu_port/04_output_map_on_device.patch` deleted with 01–03 intact, the
rejected source kept under `reverted/` for the record.

---

# Phase 15, post-action-3 state — the scaling curve and the hardware, retaken

Timing job **7530066**, Nsight job **7530068**, export/analysis **7530212**.  Action-3 binary
(`9bcd1f2b`), all six arms on one node in one job, 60 steps.  The previous curve predates
actions 2–4 and is superseded.

## Two A100s now match a 128-core CPU node

| ordinary step, radiation off | now | phase-15 baseline | change | vs CPU (0.22734) |
| --- | ---: | ---: | ---: | --- |
| 1×A100 | 0.43509 | 0.83997 | −48.20% | CPU 1.914× faster |
| 2×A100 | **0.24150** | 0.47609 | −49.27% | CPU 1.062× faster |
| 4×A100 | 0.17581 | 0.30953 | −43.20% | **GPU 1.293× faster** |

Repeat spans ≤ 0.00076.  **Two A100s are at parity with the whole CPU node** (1.06×), against
2.09× behind when phase 15 began.

## But scaling got worse

| | now | before |
| --- | ---: | ---: |
| 1→2 | 1.802× | 1.764× |
| 2→4 | **1.374×** | 1.538× |
| 1→4 | 2.475× (62% of ideal) | 2.714× (68%) |

The port helped 1 and 2 GPUs *more* than 4 (−48%/−49% against −43%): fewer, larger patches mean
more work removed per host touch.  The fixed per-rank costs did not shrink with it, so 2→4
efficiency fell from 77% to 69%.  A fifth and sixth GPU would buy very little.

Radiation steps are unchanged in character: 14.5663 / 7.4952 / 3.8774, i.e. 3.756× from 1→4
(94% of ideal).  The radiation tax on *ordinary* steps now scales with GPU count — 1 GPU −3.8%
(ordinary steps are faster with radiation on), 2 GPU +10.8%, 4 GPU +34.5% — and is still
unexplained.

## Device budget

| | clean step | kernels | copy engine | GPU busy | busy % | GPU idle |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1×A100 | 0.43509 | 0.25905 | 0.02428 | 0.26977 | **62.0%** | 0.16532 |
| 2×A100 | 0.24150 | 0.11916 | 0.02044 | 0.13094 | 54.2% | 0.11056 |
| 4×A100 | 0.17581 | 0.07632 | 0.01584 | 0.08682 | **49.4%** | 0.08899 |

### What the idle is

Split taken from the profiled trace (which inflates host time) and rescaled to the clean idle,
so the proportions are measured but the absolute values carry that assumption:

| | idle | MPI | host | launch | sync | other |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1×A100 | 0.16532 | 0.00000 | 0.12296 | 0.00989 | 0.01570 | 0.01677 |
| 2×A100 | 0.11056 | 0.02937 | 0.05758 | 0.00737 | 0.00924 | 0.00699 |
| 4×A100 | 0.08899 | 0.03414 | 0.03614 | 0.00697 | 0.00761 | 0.00413 |

At 4 GPUs the idle is **39% MPI and 41% host** — 19.4% and 20.6% of the whole step.  At 1 GPU
there are no halos at all and the idle is 74% host.

## Unified memory

| per rank per step | H2D | D2H | transfers | copy time | GPU faults |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1×A100 | 186.8 MB | 187.3 MB | 4,985 | 0.02420 | 9,900 |
| 2×A100 | 100.1 MB | 100.1 MB | 3,407 | 0.01479 | 4,685 |
| 4×A100 | 59.1 MB | 59.1 MB | 2,211 | 0.00952 | 5,429 |

Node aggregate is 0.37 / 0.39 / 0.46 GB per step — **essentially flat in decomposition**.  The
migration is a property of the host/device boundary, not of how the domain is split.  At 4 GPUs
the copy engine is now only **5.4% of the step**; data movement has stopped being the lever.

## The hardware counters kill the decomposition explanation

GPU metric sampling at 10 kHz, rank 0, radiation off:

| % of peak | 1×A100 | 2×A100 | 4×A100 |
| --- | ---: | ---: | ---: |
| SMs Active | 13.62 | 21.10 | 13.88 |
| **SM Issue** | **1.81** | **3.42** | **2.12** |
| Compute Warps in Flight | 5.18 | 5.67 | 3.32 |
| DRAM Read | 2.13 | 3.89 | 1.71 |
| DRAM Write | 1.28 | 2.41 | 1.28 |
| PCIe TX / RX | 1.43 / 0.54 | 2.02 / 1.34 | 1.71 / 1.09 |

**Giving each GPU four times the work does not fix utilisation.**  At 1 GPU every device holds
4× the columns, so the column-parallel kernels get about 4.5 waves instead of 1.14 — and the
issue rate is 1.81%, slightly *worse* than the 2.12% at 4 GPUs.  2 GPUs is the best point on
every counter and is still under 3.5%.

This refutes the reading carried since phase 15's first report, that the 1.4% issue rate was a
consequence of splitting a small domain across four devices.  It is not.  The kernels are
latency-bound per thread, and per-device problem size does not rescue them.  The corollary is
that restructuring YSU and the other column-parallel kernels is worth doing on its own merits,
not as a workaround for a small domain.

## Where the 0.17581 s step stands

| | s/step | % |
| --- | ---: | ---: |
| GPU kernels | 0.07632 | 43.4% |
| GPU copy engine | 0.01584 | 9.0% |
| idle — host | 0.03614 | 20.6% |
| idle — MPI | 0.03414 | 19.4% |
| idle — launch + sync + other | 0.01871 | 10.6% |

and inside the kernel time, the column-parallel family is **61.1%** (107 kernels, 0.04782 s/step
measured on the action-3 trace), YSU alone **22.1%**.
