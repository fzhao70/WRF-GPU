Source edits are complete on `phase14_port_host_only_bc`, HEAD `67ca39323`.
There are no new runtime measurements or bit-identity results. Two source findings matter:
the existing 25.09 ms section includes work outside `relax_bdy_dry`, and the runtime
boundary-zone normalization contradicts the three-iteration inference from `namelist.output`.

1. **Part A: timer boundaries and balance.**

Added `USE module_wrf_prof, ONLY: wrfprof_start, wrfprof_stop` and 26 timer calls in
[module_bc_em.F](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_bc_em.F:11).
Part A was implemented and its paths checked before Part B. All nine names are new;
none collides with the existing section names, and all fit the profiler's 32-character limit.

| New timer | Start → stop in `module_bc_em.F` | Completed intervals per invocation |
| --- | --- | --- |
| `relax_dry_body_tim` | 257 → 377: before the first executable work through after `end data` | 1 |
| `relax_dry_uv_tim` | 258 → 278: immediately around the two `ru`, `rv` relaxation calls | 1 |
| `relax_dry_massw_tim` | 287 → 295: before `data create(rfield)` through `mass_weight(ph)`; 310 → 317: around `mass_weight(t)`; 352 → 359: around nested `mass_weight(w)` | 2; 3 if nested |
| `relax_dry_tile_tim` | 297 → 308, 319 → 330, 361 → 372: around the `ph`, `t`, nested `w` tile-relaxation calls | 2; 3 if nested |
| `relax_dry_mu_tim` | 332 → 342: around `relax_bdytend(mu)` | 1 |
| `relax_dry_nest_tim` | 345 → 373: first through last work inside `IF(config_flags%nested)` | 0; 1 if nested |
| `relax_scalar_tim` | 417 → 449: before bounds setup through after `end data` | 1 |
| `relax_scalar_massw_tim` | 426 → 433: before `data create(rscalar)` through `mass_weight(scalar)` | 1 |
| `relax_scalar_bdy_tim` | 435 → 445: around `relax_bdytend(rscalar)` | 1 |

The dry routine has one conditional block and no early exits. With `nested=.FALSE.`,
both ends of every nested interval are skipped; with `.TRUE.`, each opens and closes
inside that block. Repeated mass-weight and tile intervals close before the same name
is started again. The scalar routine is straight-line code. A static traversal of both
paths verified properly nested pairs, no repeated open name, no unmatched stop, and an
empty timer stack at return. This pairing also holds when OpenACC directives are inert
in the CPU build; the existing profiler retains its `WRF_PROF=1` gating.

Neither data region moved or changed. Its first statement remains the original
`mass_weight` call, with no intervening timer call. Consequently the first mass-weight
interval includes data-region entry. Body timers include data-region exit; automatic-array
allocation in a compiler-generated prologue or epilogue would remain outside the body timer.

The [analyzer](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase14_hotspot_20260917/scripts/analyze_sections.py:21)
has all nine labels. `PARENTS` now also contains `relax_bdy_dry_tim`, `relax_dry_body_tim`,
`relax_dry_nest_tim`, `rlx_bdy_scalar_tim`, `relax_scalar_tim`, `chem_adv_tim`, and
`tracer_adv_tim`; the latter two can also call scalar relaxation. Parent exclusion is
conditional on descendant records being present, preserving historical-run coverage.
Excluding a partially instrumented parent leaves its residual work outside the leaf sum;
it does not imply that work disappeared.

For the supplied case, calculate these differences **per rank and step before reducing**:

- `relax_bdy_dry_tim - relax_dry_body_tim`: work outside the dry routine's timed body.
- `relax_dry_body_tim - (relax_dry_uv_tim + relax_dry_massw_tim + relax_dry_tile_tim + relax_dry_mu_tim)`:
  setup, data exit, and instrumentation gaps. Do not subtract `relax_dry_nest_tim` again;
  its mass-weight and tile work is already counted.
- `rlx_bdy_scalar_tim - relax_scalar_tim`: caller work outside scalar relaxation.
- `relax_scalar_tim - (relax_scalar_massw_tim + relax_scalar_bdy_tim)`: setup and data exit.

Subtracting independently computed maxima would not give an additive split. Scalar body
timers aggregate all callers; the moisture-parent subtraction applies here with chemistry
and tracers disabled, rather than generally to runs with those additional callers.

2. **Part B: directives, mapping, and launch count.**

All four blocks in [relax_bdytend_core](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:1353)
now start their compute region before the outer boundary loop:

| Block | Outer directive | Inner directive |
| --- | --- | --- |
| Y-start, line 1353 | `!$acc parallel loop gang private(b_dist,b_limit)` | `!$acc loop vector collapse(2) private(im1,ip1,fls0,fls1,fls2,fls3,fls4)` |
| Y-end, line 1390 | `!$acc parallel loop gang private(b_dist,b_limit)` | `!$acc loop vector collapse(2) private(im1,ip1,fls0,fls1,fls2,fls3,fls4)` |
| X-start, line 1429 | `!$acc parallel loop gang private(b_dist)` | `!$acc loop vector collapse(2) private(fls0,fls1,fls2,fls3,fls4)` |
| X-end, line 1461 | `!$acc parallel loop gang private(b_dist)` | `!$acc loop vector collapse(2) private(fls0,fls1,fls2,fls3,fls4)` |

This uses the requested outer-gang/inner-vector idiom. Each gang calculates its own band
distance and bounds; only the two inner loops, rectangular within a band, are collapsed.
Stencil temporaries remain private to the vector loop. Every non-OpenACC line in the
entire file is byte-identical to HEAD. There are no new guards, changed expressions,
reductions, reassociation, or `async` clauses.

Three outer iterations would expose at most three useful gangs and underfill 108 SMs.
I retained the requested mapping because it expresses the dependent bounds directly and
keeps this unbuilt patch to the specified directive transformation. It is not an occupancy
optimization; reduced parallelism can offset the launch savings. Even the effective
13-band case below exposes only 13 useful outer gangs, and needs measurement.

**Launch-count correction:** dividing 156 by three gives the requested **156 → 52**
estimate, conditional on three bands actually executing. However,
[initial_config](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/frame/module_configure.F:168)
writes `namelist.output` before
[check_nml_consistency is called](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/main/module_wrf_top.F:222).
For `specified(1)=.TRUE.`,
[module_check_a_mundo.F](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_check_a_mundo.F:248)
then sets `spec_zone=1` and `relax_zone=spec_bdy_width-spec_zone=14`. This assignment also
exists in the archived GPU build's preprocessed source.

The runtime loop therefore has 13 bands on each active edge. The existing rank-0 counts
reconcile exactly: six fields (`u,v,ph,t,mu,q`) × two active edges × 13 bands × 30 steps
= 4,680 launches. One kernel per active block predicts **156 → 12 launches/rank/step**
(4,680 → 360 over 30 steps), pending runtime verification. It is not four launches per
step: the routine is called repeatedly. With genuinely three bands and the same call
schedule, the consistent comparison would instead be **36 → 12**. No configuration or
loop bounds were changed to obtain these counts.

3. **Expected value and the unexplained time.**

The old rank-0 kernel pass gives 6.188 ms/step elapsed for relaxation kernels and
0.094 ms for mass weighting: 6.283 ms combined. Relaxation's elapsed-minus-device
difference is 2.498 ms/step. If that difference scaled entirely with launch count,
156 → 52 would save 1.666 ms and 156 → 12 would save 2.306 ms. This is a rough proxy,
not a measurement of host launch overhead.

My working estimate is **about 1–3 ms/step**, with zero benefit or a regression possible
from underoccupancy. The measured kernel component offers only roughly 6.3 ms in total;
host runtime costs outside that measurement could also change, but there is no evidence
to credit the whole approximately 22 ms remainder to launches. The section and kernel
figures use different runs, rank reductions, and warmup windows, and the kernel profiler
inflates the step by approximately 17%; their difference is not a measured same-run gap.

**Source finding:** [the dry parent section](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/solve_em.F:943)
also encloses `rk_addtend_dry` and `spec_bdy_dry` on all three RK stages, while
`relax_bdy_dry` runs only on the first stage. The scalar parent additionally encloses
`spec_bdy_scalar`. Both specification dispatchers call
[spec_bdytend](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:1497),
whose boundary-write loops have no OpenACC directives. The same kernel pass attributes
another 0.595 ms/step elapsed to `rk_addtend_dry`, omitted from the original 6.3 ms tally.

**Hypothesis:** host `spec_bdytend` accesses to managed tendency arrays, interleaved with
GPU tendency assembly, account for a substantial part of the remainder through host
work and page migration. Secondary candidates are scratch allocation/deallocation,
OpenACC mapping/allocation bookkeeping, and synchronous runtime overhead. Zero explicit
transfer time does not rule those out. Their individual costs remain unmeasured.

If the next run shows small relaxation-body/call timers and a large parent residual,
launches in `relax_bdytend_core` are not the main problem. If the call timers dominate,
an API/UVM timeline is still needed to distinguish launches, migration, and other runtime
costs. No new instrumentation results exist yet to make either claim numerically.

4. **Validation, prerequisites, and work not performed.**

Static checks passed: balanced paths with `nested` false and true; exact reproduction
of HEAD's `module_bc_em.F` after removing the one import and 26 timer calls; unchanged
data-region placement; exact reproduction of HEAD's `module_bc.F` after removing
OpenACC directives; four outer compute directives; and `git diff --check`. Analyzer
checks covered synthetic nested/non-nested records on both arms and verified unchanged
historical GPU/CPU values and coverage. The analyzer is an existing Git-ignored file;
its edits are present on disk.

The main checkout has no `frame/module_wrf_prof.F` and its `solve_em.F` still uses
`BENCH` markers. I read the existing
[canonical profiler](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase14_hotspot_20260917/src/module_wrf_prof.F)
and verified identical copies, Makefile wiring, and step/report hooks in both diagnostic
build trees. These source edits rely on that existing instrumentation workflow: stage
them into instrumented CPU/GPU trees before rebuilding. A direct uninstrumented checkout
build would first need the profiler installed and wired. I did not migrate that
infrastructure or alter the archived build trees.

No branch, commit, configure, compile, binary execution, GPU timeline, or `wrfout`
comparison was performed, as this task is source-only. I did not port `spec_bdytend`
or alter other numerical code. **Bit identity against the current binary and measured
performance remain required gates for the next build/run.**
