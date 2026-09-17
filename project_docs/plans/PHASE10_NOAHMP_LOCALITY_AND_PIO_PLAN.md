# PHASE 10 — the unexplained 2.84x Noah-MP gap, and unblocking I/O

Branch: `phase10-noahmp-pio`, forked from `98f489f` (Phase 9 complete).

## 0. Verdict in one paragraph

Two independent targets, sized honestly. **Track N** attacks the 2.84x of the Noah-MP
in-WRF cost that build flags and source tree do not explain, and the related failure of
the GPU port to reach its 4.06x Amdahl target (it reached 2.325x). If the cause is what
the evidence now points at, the ceiling on Track N is about **1.75x further on the WRF
step** — by far the largest remaining lever in the project. **Track P** turns on
asynchronous I/O, which is worth a measured **3.53–3.55%** at the current output cadence
and more at realistic cadences. Track N is research with a real chance of returning
"no profitable fix exists"; Track P is configuration work that is almost certain to pay
something. **Neither track may begin optimizing before its discriminating experiment
returns.** Phase 9 spent a day discovering that a metric can be blind, a guard can be
unsatisfiable, and an audit can pin its own output; the same discipline applies here.

## 1. Facts established, with evidence

### 1.1 The 2.84x, and exactly what it is

Record: `diagnostics/noahmp_standalone/COST_DECOMP_RESULTS_2026-09-03.md`, job 5818403.

| basis | us/column-step |
|---|---:|
| Noah-MP **inside WRF** (2.456105 s max-rank column loop / 39,800 cols/rank) | **61.71** |
| standalone best (a1: gfortran -O3, C5 tree, warm) | **8.169** |
| total gap | **7.55x** |
| arm d2 = WRF's own compiler + `-O2` + managed memory + upstream tree | 21.761 |
| build + tree explain **2.66x**; **2.84x is unexplained** | |

Arm d2 matches WRF's compiler, optimization level, managed-memory setting and source tree
exactly, and is still 2.84x faster than Noah-MP in situ. **This is a host-side (CPU)
measurement.** It is not the same quantity as the GPU kernel's shortfall, and the two must
never be added or conflated.

Already ruled out, by experiment: precision (binary32 both sides), rank imbalance
(<=1.005x, per-rank land counts exact at 40000/39800/39800/39601 with zero water or
sea-ice), the compiled-in profiler (+0.398%), and the coupling layer — `drivers/wrf` and
`drivers/hrldas` transfer modules differ by one `use ... only` clause and one comment's
whitespace.

### 1.2 The Amdahl ceiling, and what the port actually returned

The column loop is **83.71%** of the WRF step, so step speedup saturates quickly:
5x -> 3.03x, **10x -> 4.06x**, 20x -> 4.88x, infinite -> 6.14x. The practical target was
~10x on the column loop. The GPU port delivered **2.325x** on the WRF step (56.991%
step-time reduction, 0.684595 s). So the remaining step-level headroom, if the kernel
could be brought to the 10x point, is **4.06 / 2.325 = 1.75x**. That figure is the whole
prize for Track N and should be quoted with its assumption attached.

### 1.3 What the closed acceleration track refuted — and what it did not test

`WRF-GPU/phase0/PLAN_NOAHMP_ACCELERATION.md:92-95` states the hypothesis it set out to
test:

> **HYPOTHESIS H1 (not yet proven): the saturated per-SM resource is integer instruction
> issue.**

Step A1 tested H1 and **refuted it**: removing 37% of the instruction stream bought 1.7%,
and adding 37% cost 0.00%. Occupancy was independently ruled out (LDL/STL at 2.98% leaves
no spill cost for occupancy to relieve). The track was closed as unprofitable.

**That closure is sound for what it tested, and it is the reason this phase is not a
re-run.** A kernel where -37% of instructions buys 1.7% is not instruction-throughput
bound. The same document, at line 130, names the alternative in passing — the physics
routines *"stall on dependent loads"* — and no experiment was ever aimed at it. Memory
access pattern is the live, untested hypothesis.

### 1.4 The mechanism the evidence points at

For each land column `(I,J)`, the driver copies scalars out of **618 distinct `NoahmpIO`
arrays** (counted directly across the In/Out transfer modules). Each read is one 4-byte
scalar from a different allocation:

```fortran
noahmp%energy%state%LeafAreaIndex   = NoahmpIO%LAI    (I,J)
noahmp%energy%state%StemAreaIndex   = NoahmpIO%XSAIXY (I,J)
...                                                            ! ~618 of these
noahmp%energy%state%TemperatureSoilSnow(1:NumSoilLayer) = NoahmpIO%TSLB(I,1:NumSoilLayer,J)
```

Three compounding effects:

1. **Stream count.** 618 concurrent access streams, against hardware prefetchers that
   track on the order of 16–32. At 618 the prefetcher cannot help, so accesses run at
   demand-miss latency rather than streaming bandwidth. This is the property that
   survives holding compiler, flags and tree fixed — which is exactly what arm d2 did.
2. **Line utilization.** 4 bytes used per 64-byte line (6.25%); the live working set is
   618 x 64 B ~ 40 KB, overflowing a 32 KB L1, so lines fetched for column `I` are
   evicted before column `I+1` reuses them even though `I` is the inner loop.
3. **Stride on multi-level fields.** `NoahmpIO%TSLB(I,1:NumSoilLayer,J)` walks `k` on a
   `(ims:ime, kms:kme, jms:jme)` array; column-major puts consecutive `k` about
   `(ime-ims+1)` elements apart — roughly 800 B at this decomposition, so every soil layer
   lands on its own cache line.

The standalone harness reads compact per-column arrays: a handful of contiguous,
prefetchable streams. Same arithmetic, same compiler, different layout.

**The problem migrated to the GPU rather than being fixed.** The GPU transfer modules
carry `!$acc routine seq`, so this 618-array gather now runs per column *on the device*.
That is consistent with the SASS finding of **58.4% integer address arithmetic and 7.1%
fp32**, with 7 instructions and a 16-byte descriptor per 4-byte access.

### 1.5 The competing hypothesis, which has its own evidence

Heterogeneous real LES forcing may change solver iteration counts relative to the
synthetic fixture. This is **not** speculation: the Noah-MP G1 oracle work recorded the
canopy solver iterating **11 versus 6** times between contexts. If iteration count
explains a large share of the 2.84x, then the gap is arithmetic, layout work is
misdirected, and Track N should stop. **This must be quantified before any layout work
begins.**

### 1.6 Blocking I/O, measured

From R7's own logs (job 5848763, `combo_01_H` and `combo_02_G`):

| quantity | value |
|---|---:|
| per history write | 14.4999–14.6898 s |
| writes per run | 2 |
| total blocking I/O per run | 28.9848–29.2389 s |
| share of run | **3.53–3.55%** |

Configuration, verified: `nio_tasks_per_group = 0` (quilting **off**), `nio_groups = 1`,
`io_form_history = 2` (classic serial NetCDF), `PNETCDFPATH` empty at
`configure.wrf:280`, and `NETCDFPAR_BUILD = echo SKIPPING` at `:282`. So PnetCDF is not
merely unused, it is not configured. Writes are ~1.6 GB through a single writer rank while
three ranks and four GPUs idle.

Two consequences worth stating. First, **this did not bias any Phase 9 result**: both
writes fall outside the scored window (steps 4–599), and the per-write times are
arm-symmetric (14.6898 vs 14.4999; 14.5490 vs 14.4849). Second, **3.5% is the whole prize
at this cadence** — the fixture writes twice in 600 steps. The default `run/namelist.input`
uses `history_interval_m = 60, 10, 1`, so a production configuration writes far more often
and the fraction climbs steeply.

WRF gives Noah-MP **4 cores, not 36**: `configure.wrf` is dmpar with OpenMP commented out,
and the job runs 4 single-threaded ranks on 4 GPUs, leaving 32 of the node's 36 cores idle.
Those idle cores are where I/O server tasks would live.

## 2. Decision taken before starting

**The two tracks share one rebuild and nothing else.** Track P's PnetCDF step requires a
reconfigure, which produces new binaries and invalidates the hash-pinned arms
(`arms/binaries/wrf.exe.{H,G}`) that R5, R6 and R7 all gated on. Building WRF is expensive,
so one reconfigure serving both tracks is efficient — but the gates, fixtures and result
records stay separate, and **no Phase 10 binary may be used to re-state a Phase 9 number.**

## 3. Tasks

### N0 — Reproduce the gap by layout alone *(the decisive experiment; blocks all of Track N)*

In the standalone harness (`diagnostics/noahmp_standalone`, 19 GB, present on scratch),
change **only** the memory layout of the driver's inputs: replace the compact per-column
arrays with full-domain `(ims:ime, kms:kme, jms:jme)` arrays read by strided `(I,:,J)`
slices, matching WRF's shapes. Hold compiler, flags, tree, fixture and iteration counts
fixed — arm d2's configuration exactly.

- If the standalone slows from 21.761 us toward 61.71 us, **H-locality is confirmed** and
  the 2.84x is a data-layout property. Proceed to N2.
- If it barely moves, **H-locality is refuted**. Stop Track N's layout line and go to N1
  as the remaining explanation.
- Report the fraction of the 2.84x reproduced, not a yes/no.

This experiment touches no WRF source and needs no WRF build. It is the cheapest possible
discriminator and must run first.

### N1 — Price the iteration-count hypothesis *(independent of N0; both must return)*

Instrument iteration counts for the canopy solver and any other iterative solver, in WRF
and in the standalone harness, on the **same** forcing. Report counts per column, not
averages only — a distribution with a heavy tail behaves differently from a shifted mean.
Then compute what share of the 2.84x differing iteration counts can account for.

Known anchor: the canopy solver has been observed at 11 versus 6 iterations between
contexts. If N1 explains most of the gap, Track N's conclusion is "the gap is real work,
not a layout defect", which is a valid and valuable result.

### N2 — Decide, and price the fix before building it *(design gate)*

With N0 and N1 in hand, decide whether a packed-transfer redesign is worth it. The shape,
if licensed: stream each of the 618 arrays once over a tile of columns into a
column-contiguous staging buffer (prefetchable, full line utilization), then run the column
loop against packed memory. This is the AoS->SoA idea applied to the **transfer**, not the
solver.

Before writing it, state: the expected speedup with its basis, the Amdahl-capped step
gain, and the cost. The AoS->SoA conversion was a full phase of work (784 fields, 9 gated
steps) and this is comparable in scope. **Do not begin N3 on an unpriced expectation.**

### N3 — Implement the packed transfer *(only if N2 licenses it)*

Staged and gated exactly as the AoS->SoA conversion was: bit-identical output at every
step, or a characterised and recorded residual. Expect the transfer layer's 618 field
copies to be touched; expect the array-section lower-bound trap and the mid-routine index
wipe that cost four gate runs last time.

### P0 — Quilting, measured *(no rebuild; do first)*

Enable asynchronous I/O with `nio_tasks_per_group > 0` on cores **beyond** the 4 GPU ranks
(the node has 36 cores; taking one of the 4 would cost a GPU and lose more than the 3.5%
on offer). Measure at two cadences: the R7 fixture's 2 writes per 600 steps, and a
production-like cadence from `run/namelist.input`.

Protocol as `UNIVERSAL_PORT_GATE.md` section 2: interleaved arms in one exclusive
allocation, 3 warmup steps discarded, per-run median, per-arm median of run medians,
floor-max range and repeat span, `exec_vnode` recorded per run, and **refuse casper25**
(~25% slower, fakes a 25% repeat spread). Use `gpu_bind_pbs.sh`, never `gpu_bind.sh`.

Correctness is not optional here: quilting changes which rank writes, so compare output
bit-for-bit against the non-quilted arm with `w7_gates/compare_model.py` and no widened
tolerance.

### P1 — PnetCDF, if P0 justifies it *(requires reconfigure and rebuild)*

Configure PnetCDF (`PNETCDFPATH`, and the `NETCDFPAR_BUILD` step currently skipped),
rebuild, and measure `io_form_history = 11` against 2. This produces new binaries; record
their hashes and treat every Phase 9 number as belonging to the old pair.

### P2 — Report the I/O result against the right denominator

State the gain as a fraction of run time **at a named output cadence**, never as a bare
percentage. 3.5% at two writes per 600 steps and the same optimization at hourly output
are different claims.

## 4. Risks, ranked by expected cost

1. **Track N returns "no profitable fix".** Most likely single outcome. N0 and N1 are
   designed so that this costs two experiments, not a rewrite.
2. **N0 reproduces only part of the gap.** Then neither hypothesis is sufficient and a
   third mechanism is live. Record the fraction and stop rather than proceeding on a
   partial explanation.
3. **The 1.75x is quoted without its assumption.** It holds only if the column loop
   reaches ~10x. Every statement of it must carry that condition.
4. **P1's rebuild is used to restate a Phase 9 result.** Forbidden by section 2.
5. **Quilting steals a GPU rank.** Job geometry must add I/O tasks on spare cores, and the
   measurement must confirm 4 GPUs are still compute-bound.
6. **Conflating the host 2.84x with the GPU 2.325x-vs-4.06x shortfall.** They may share a
   root cause but they are different measurements on different hardware.

## 5. Out of scope

Multi-node scaling; further RRTMG work; the ten Phase 9 residuals (including the accepted
stage-C vertical-geometry exposure, which stays accepted); the private combined build,
which remains blocked on `CONFIG_SHA` independently of this phase.

## 6. The shortest honest path

`N0 + N1 in parallel -> N2 decision -> P0 -> (N3 and/or P1 only if priced)`

N0 and N1 need no WRF build and can run immediately. P0 needs no rebuild. Everything
expensive sits behind a decision gate that a negative result is allowed to close.
