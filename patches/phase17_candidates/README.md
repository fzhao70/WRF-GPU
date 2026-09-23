# Phase 17 — candidate ports, carried outside the tree

**Nothing here is installed in the live tree, and nothing here touches the phase-17 baseline.**
`phys/module_surface_driver.F` and `dyn_em/module_first_rk_step_part1.F` in the repository are
unchanged; the nine `real_case_*` arms keep the baseline binary; the three 20-minute timing runs
and any 7-day chain can run while these are being built and measured.

This supersedes `patches/phase17_surface_driver_port/`, which handled one candidate in one file.
Candidate `A` contains that candidate's four loops plus three more.

## How it is put together

| file | what it is |
| --- | --- |
| `candidates.py` | the candidate definitions: name -> list of (label, file, kind, anchor, replacement) |
| `make_candidate.py` | regenerates `src/<name>/` from `git show HEAD:<file>` and runs the gates |
| `build_candidate.pbs` | `qsub -v CANDS="cu A"` — one shared build tree, restored from HEAD before each candidate |
| `ab_job.pbs` | `qsub -v CANDS="cu A"` — base, cu, A, A, cu, base in one job on one node |

`kind` is `acc` (the replacement differs from the anchor only by added `!$acc` lines, proved by
stripping every `!$acc` line from both and requiring byte equality) or `stmt` (it changes
executable statements; the generator prints the full diff and its sha256). Every anchor must
occur exactly once in HEAD's copy, so a hunk cannot drift onto a different `CASE` arm — which is
the failure mode that matters here, because `surface_driver` repeats the same loop text once per
land-surface scheme and only the Noah-MP copy runs.

## Candidate `cu` — guard the cumulus call

One `IF`, two lines, in `dyn_em/module_first_rk_step_part1.F`.

`cu_driver_tim` measures **0.00560 s/step, 100% host, 0 kernels, 0 launches** with
`cu_physics=0` — 3.4% of the 0.16269 s ordinary step. `module_cumulus_driver.F:799` is
`IF (cu_physics .eq. 0) return`, but everything the routine executes before reaching it writes
only to locals: `pattern_spp_conv=0.` and `field_conv=0.`, two full `ims:ime,kms:kme,jms:jme`
automatics zeroed on the host every step, plus `tmppratec(:,:) = pratec(:,:)` and eight scalars.
None is an actual argument, so skipping the call writes nothing the baseline wrote.

That makes bit-identity a **prediction read off the callee, not a property of the change**. The
A/B is what tests it. This is why `cu` is `kind='stmt'` and its diff is printed in the build log.

## Candidate `A` — the live host tile loops in `surface_driver`

Six hunks, all in `phys/module_surface_driver.F`.

| HEAD line | loop | kind |
| ---: | --- | --- |
| 2471 | `ch(i,j) = chs(i,j)`, SFCLAYREVSCHEME arm | acc |
| 2859 | `vdfg(i,j)=0.`, `grav_settling==0` path | acc |
| 3782 | Noah-MP post-call accumulators and the `-1.E36` 2 m init | **stmt** |
| 3892 | `RA = WSPD/UST**2`, NOAHMPSCHEME arm | acc |
| 4914 | `RAINBL(i,j) = 0.` reset between PBL calls | acc |
| 4930 | `Q2 = MIN(Q2, 1.05*QV_CURR(i,1,j))` | acc |

**The rule this candidate obeys: no `PRESENT()` inside a kernel.** The file already records why,
at `module_surface_driver.F:3386` — *"present() cannot be evaluated inside a kernel and an absent
argument cannot be referenced there at all ... since the compiler still builds a data clause for
it"*. 3782's body holds three `PRESENT()` tests, so it is split exactly the way the Noah-LSM arm
at 3393-3422 already is: one kernel for the unconditional statements, one per optional behind a
host-side test. The statements were independent of one another, so per-point results are
unchanged — but it is a statement change, so bit-identity is measured, not asserted.

Anchors 2471 and 3892 reach back into surrounding text because the identical loop also exists in
a **dead** scheme arm (SFCLAY at 2413 and Noah LSM at 3047). Porting the dead copy and leaving
the live one on the host would produce no symptom at all.

### Not in candidate A, and why

- **1652, the RAINBL accumulation.** Its body holds `IF(PRESENT(rainshv))` — the same trap as
  3782 — *and* a `SELECT CASE` calling `drip_irrigation` / `channel_irrigation`, which would need
  `!$acc routine seq` in `phys/module_irrigation.F`. The split is not free either:
  `RAINBL = MAX(RAINBL,0.)` has to follow the `rainshv` add, an ordering constraint 3782 does not
  have. Separate candidate.
- **3799, the 2 m diagnostics.** Its `ELSEIF` reads eleven components of `NoahmpIOdom(inest)`,
  and `NoahmpIOVarType.F90:1133` declares `type(NoahmpIO_type) :: NoahmpIOdom(5)` — **static
  module data, which `-gpu=mem:managed` does not manage.** A directive alone would read garbage
  on the device rather than fail to compile, which is the worst failure mode this project has.
  It needs eleven scalars hoisted into new locals first. Separate candidate.
- Everything behind `FRACTIONAL_SEAICE == 1`, `SF_URBAN_PHYSICS`, `slope_rad`,
  `distributed_ahe_opt`, `grav_settling /= 0`, and every non-Noah-MP LSM arm. See
  `diagnostics/phase17_surface_driver_port_20260920/PORT_TARGETS.md` A.6.

## The A/B

`ab_job.pbs` runs **base, cu, A, A, cu, base** — a palindrome, so a monotone drift in the node
over the job cancels out of every arm's mean instead of landing on whichever arm ran last. Each
arm gets two passes and the span between them is the job's noise floor; an effect smaller than
that floor is reported as unresolvable rather than as a result.

It also compares each arm's two passes against each other on raw bits. If a binary is not
reproducible against itself, every verdict in the job is void — phase 16 stage 2b passed a single
comparison by luck and was still a race.

Timings are split into **ordinary** and **radiation** steps (a step above twice the median is a
radiation step) and the effect is quoted on the ordinary step, because at 5 km with `radt=5` and
`dt=40` the radiation call is 50.7% of the mean step and would swamp a surface-driver change.
