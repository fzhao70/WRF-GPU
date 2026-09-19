# Phase 16 — asynchronous execution and halo/compute overlap

Branch `phase16_async_overlap`, created 2026-09-19 from `45f1f9720`.
Written as a handoff: a fresh session should be able to start from this file alone.

## 1. Where the model stands

4 x A100 (Derecho), phase-13 real case 250x250x60, specified BC, all-water, WSM6, repaired YSU,
Noah-MP, **radiation off**, 60 steps, ordinary step (steps 5-60 less the 7 radiation steps and
the step-31 history write).  Baseline binary is phase 15's action-3 build.

| | s/step |
| --- | ---: |
| 1 x A100 | 0.43509 |
| 2 x A100 | 0.24150 |
| **4 x A100** | **0.17581** |
| CPU, 128 ranks, same machine, `--map-by numa` | 0.22734 |

Phase 15 took the 4-GPU ordinary step from 0.30975 to 0.17581 (-43%) with 29 `!$acc` lines, all
bit-identical, by removing host touches that were dragging managed-memory pages back and forth.
That work is **finished**: the copy engine is now 9.0% of the step and porting one more host nest
at a time has stopped paying (phase 15 action 4 was measured and rejected).

## 2. What phase 16 targets, measured

Per rank per step at 4 GPUs, from Nsight job 7530068:

| | s/step | % of step |
| --- | ---: | ---: |
| GPU kernels | 0.07632 | 43.4% |
| GPU copy engine | 0.01584 | 9.0% |
| **GPU idle - host** | **0.03614** | **20.6%** |
| **GPU idle - MPI** | **0.03414** | **19.4%** |
| GPU idle - launch + sync + other | 0.01871 | 10.6% |

**The GPU is idle 50.6% of every step.**  Two roughly equal halves: waiting for MPI, and waiting
for the host.  Phase 16 attacks both with the same mechanism - stop making the GPU wait.

Supporting facts:

* **Scaling is the other symptom.**  1->2 is 1.802x, **2->4 is only 1.374x** (62% of ideal from
  1->4).  At 1 GPU the MPI term is exactly 0.00000 s, so the whole MPI cost is a multi-GPU
  artefact and it is what caps the scaling curve.
* **3,246 kernel launches per rank per step**, of which 1,104 are halo pack/unpack
  (`f_pack_int_ikj` 552 + `f_unpack_int_ikj` 552).
* The kernels themselves scale well (1->4 at 3.397x, 85%); the step does not (2.475x, 62%).

**Not in scope for phase 16:** the 2% SM issue rate.  That is a per-thread-state problem in the
column-parallel kernels (YSU alone is 22.7% of kernel time), it requires restructuring
`bl_ysu_col` inside the `phys/physics_mmm` **submodule**, it will not be bit-identical, and it
needs its own correctness envelope.  It is a separate track and deliberately not mixed in here.

## 3. THE TRAP THAT MUST BE HANDLED FIRST

`frame/module_wrf_prof.F` states it in its own header:

> This port contains zero `async` OpenACC clauses ... Every accelerator region therefore ends
> with an implicit barrier, so the host clock reading after a driver call includes all device
> work that driver launched.  **If an `async` clause is ever added, this module's numbers become
> wrong and it needs an `acc_wait`.**

The 64 `WRF_PROF` section timers are host wall timers.  The moment a region becomes
asynchronous, every section number downstream of it is meaningless - the timer stops before the
work does.  **Fix the timers before measuring anything.**

Two acceptable fixes, in order of preference:

1. Add `acc_wait(0)` (or the relevant queue) inside `wrfprof_stop` when async is enabled, gated
   on a new env var so the un-instrumented binary is unaffected.  This makes section timings
   truthful at the cost of serialising *during the profiled pass only*.  The clean timing pass
   still runs fully async.
2. Stop trusting section timers entirely for this phase and measure only with Nsight (which uses
   device timestamps and is immune).  Cheaper, but loses the per-section attribution that has
   driven every decision so far.

A correct phase-16 result needs both: Nsight for truth, section timers (fixed) for attribution.

## 4. What already exists

* `external/RSL_LITE/f_pack.F90:153` and `:422` already carry `async(1)`, joined by
  `acc_wait(1)` in `RSL_LITE_EXCH_*` (`external/RSL_LITE/c_code.c:1045,1092`).  The halo *pack*
  was made asynchronous on 2026-07-25 so consecutive `RSL_LITE_PACK` calls overlap each other.
  **The pack overlaps the pack; nothing overlaps the exchange with compute.**  That is the gap.
* The repo already carries a design for this: `WRF-GPU/phase0/PLAN_ELIMINATE_THEN_OVERLAP.md`.
  Phase 15 completed the "eliminate" half.  This is the "overlap" half.  Read it, but re-derive
  its numbers - they predate phase 15 and the step has halved since.

## 5. Staged plan

Each stage is a separate build and a separate A/B.  Do not bundle: phase 15 action 4 bundled two
changes and had to be re-run to separate them.

**Stage 0 - make measurement valid.**  Fix `wrfprof` per section 3.  Verify on the *current*
binary that the fixed timers reproduce the known section table (`surf_driver_tim` 0.04436,
`pbl_driver_tim` 0.01855 at 4 GPUs) before any async clause is added.  No performance claim.

**Stage 1 - overlap the halo exchange with interior compute.**  The classic decomposition:
compute the interior while the boundary halo is in flight, then compute the boundary.  Targets
the 0.03414 s/step MPI idle and the 2->4 scaling slope directly.  Expect this to be the largest
single win in the phase, and the hardest: it requires splitting loop nests into interior and
boundary parts, which is **not** directives-only and **not** guaranteed bit-identical.

**Stage 2 - async the dycore kernel stream.**  Add `async(q)` to the `!$acc parallel loop`
directives along the small-step and RK paths so consecutive kernels queue without a host
round-trip, with `acc_wait` only where a dependence or a host read demands it.  Targets the
0.01871 s/step of launch+sync idle and part of the 0.03614 s host idle.  Textually
directives-only, so bit-identity IS the correctness gate here - any race will show as a diff.

**Stage 3 - batch the halo pack.**  1,104 launches per rank per step at ~24 us and ~3.6 us.
Fusing the per-variable packs into one kernel per face attacks both the launch count and the
kernel time (3.6% + 2.0% of kernel time).  Independent of stages 1-2; can be done by whoever is
free.

**Stage 4 - re-measure the scaling curve.**  The 1/2/4 curve must be retaken after any stage
that lands, because phase 15 showed the curve changes shape as the step shrinks.

## 6. Gates - every stage, no exceptions

These are the gates that made phase 15's numbers trustworthy; they are not optional.

1. **Source discipline.**  Generate ported sources from `git show HEAD:<file>` into a `src_*/`
   directory; never edit the working tree until a change is accepted.  For directives-only
   stages, assert mechanically that every non-`!$acc` line is byte-identical to HEAD.
2. **`-Minfo` assertion in the build job**: each touched routine must generate device code.
3. **A-B-B-A on one node in one job.**  Interleaved, both radiation off and on.  Report the
   within-arm repeat span alongside the effect; phase 15's spans were 0.00004-0.00127 s, so an
   effect smaller than ~0.002 s is not a result.
4. **`wrfout` bit comparison** between the two arms *of the same job*, raw bits.  For stage 2
   this is the race detector and is load-bearing.  For stage 1 it will likely fail by
   construction - agree the tolerance BEFORE starting.
5. **`NVCOMPILER_ACC_TIME` pass.**  The only thing that shows whether an implicit
   `[if not already present]` copy actually fires.  `-Minfo` cannot tell you.
6. **Paired Nsight UVM passes**, before and after, to confirm migration did not regress.  Phase
   15 action 4 looked plausible and raised migration 59.0 -> 72.8 MB per rank per step.

## 7. Where everything is

Harness, all reusable as-is:

```
diagnostics/phase15_uvm_attrib_20260918/
  bin_ported2/          THE BASELINE BINARY (action 3).  sha 9bcd1f2b...
  scripts/build_port*.pbs   build: seed a private tree, sync HEAD sources, assert, compile
  scripts/run_ab*.pbs       A-B-B-A + wrfout compare + ACC_TIME + paired UVM passes
  scripts/run_scaling.pbs   the 1/2/4 x rad/norad curve, one node, one job
  scripts/profile_scaling.pbs  nsys lite/uvm/metrics at 1/2/4
  scripts/gpu_bind15a.sh    rank->GPU binding with the profiler wrapper folded in
  scripts/make_port*.py     directives-only generators with the HEAD assertion
  PORT_RESULTS.md           actions 2, 3, the rejected 4, and the current state
diagnostics/phase15_nsight_20260917/
  scripts/analyze_nsys.py       SQLite -> budget/kernels/sections/uvm (budget identity asserted)
  scripts/analyze_steps.py      step curves
  scripts/analyze_sections15.py WRFPROF section tables
  scripts/export_traces.pbs     nsys export under timeout, then analysis
  RESULTS.md                    the full phase-15 Nsight investigation
```

Run mapping is **not** optional and is opposite on the two node types: GPU node
`--bind-to core --map-by slot`, CPU node `--bind-to core --map-by numa`.  Either default costs a
factor of three.

## 8. Traps already paid for - do not rediscover these

* **`nsys export` writes a complete database and then does not exit.**  Job 7508540 lost four GPU
  hours to a `wait` on four exports that had already finished.  Run exports outside the GPU job,
  under `timeout`, and validate the database rather than the exit status.
* **`nsys --capture-range=nvtx` matches only registered NVTX strings by default.**  Without
  `NSYS_NVTX_PROFILER_REGISTER_ONLY=0` it silently collects nothing and prints "No reports were
  generated".
* **`mpiexec` consumes stdin.**  A `while read ... done < file` loop around it loses every line
  after the first; job 7522066 profiled 1 of 8 targets and reported success.  Read the list into
  an array first.
* **`npl-2025b`'s netCDF4 aborts in `MPI_Init_thread` inside a PBS job.**  Use
  `/glade/u/apps/opt/conda/envs/wrf_validate/bin/python` for the wrfout comparison.
* **Address maps must come from the same process as the trace.**  Joining against another run's
  map returns "100.0% unattributed", which reads like a finding rather than a bug.
* **`-Minfo`'s "[if not already present]" is decided at runtime.**  It predicted ~170 whole-array
  copyouts for the Noah-MP output map; none fired.  It predicted unbounded copies for
  `rqiblten(:,:,:)`; none fired.  Only `NVCOMPILER_ACC_TIME` settles it.
* **`phys/noahmp`, `phys/physics_mmm` and six other `phys/` directories are submodules.**  Edits
  there are invisible to parent-repo diffs and must travel as patch carriers
  (`patches/noahmp_gpu_port/` is the working example).

## 9. The rule phase 15 learned the hard way

Moving a copy to the GPU pays only when **both** the last writer and the next reader are on the
device.  Phase 12's note said "last writer" alone; phase 15 action 4 applied that and measured a
+1.22% regression with migration *rising* 59.0 -> 72.8 MB per rank per step, because the 170
destination arrays were read on the host afterwards.  The same test applies to every async and
overlap decision here: ask where the consumer is, not just where the producer is.

## 10. What success looks like

Stage 1 + stage 2 together address 0.0690 s/step of idle (39.2% of the step) plus part of the
launch overhead.  If half of it is recovered the 4-GPU ordinary step goes to roughly 0.14 s and
2->4 scaling improves from 1.374x toward 1.6x.  That is the target to beat; anything smaller
than the 0.002 s repeat floor is not a result.
