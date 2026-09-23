# Phase 17 — A/B of the cumulus guard and the surface_driver loop group

Job **7549989.desched1**, node **deg0024**, 4 x A100, `real_case_5km_derecho_4a100`,
250x250x60, `dt=40`, `radt=5`, radiation ON, 40 simulated minutes = 60 steps, first 3 discarded.
Build job 7549847, HEAD `6f29cbd67` (model source identical to the `5c32bf1b6` the baseline
binary was built from — asserted in the build job).

Order was the palindrome **base, cu, A, A, cu, base**, all six passes in one job on one node, so
a monotone drift over the job cancels out of every arm's mean.

| binary | sha256 |
| --- | --- |
| baseline | `adf1584708903e9d` |
| cu | `0338086aac7339d6` |
| A | `84c117195b4f2625` |

## Result

| arm | ordinary s/step | repeat span | whole step (incl. radiation) | radiation step |
| --- | ---: | ---: | ---: | ---: |
| baseline | 0.15627 | 0.00020 | 0.31577 | 1.45505 |
| **cu** | **0.14978** | 0.00025 | **0.30849** | 1.44210 |
| A | 0.15608 | 0.00054 | 0.31461 | 1.44697 |

Noise floor (largest within-arm repeat span) **0.00054 s**.

| candidate | effect on the ordinary step | verdict |
| --- | ---: | --- |
| **cu** | **-0.00649 s/step, -4.154%** | **REAL — 12.0x the floor** |
| A | -0.00020 s/step, -0.125% | inside the noise; not resolvable by this job |

**Bit identity — both candidates PASS.** 612,413,624-byte `wrfout` files, 2 time records
(t=0 and t=40 min, i.e. 60 steps of evolved state), compared on raw bits:

```
controls (same binary, two passes)
  base   p01 vs p06 : IDENTICAL
  cu     p02 vs p05 : IDENTICAL
  A      p03 vs p04 : IDENTICAL
candidate against baseline
  cu     BIT IDENTICAL
  A      BIT IDENTICAL
```

The controls matter: without them a null result cannot be told from a test with no power, and
phase 16 stage 2b passed a single comparison by luck while still being a race.

## cu — the cumulus guard

Two lines in `dyn_em/module_first_rk_step_part1.F`:

```fortran
 BENCH_START(cu_driver_tim)
+      IF ( config_flags%cu_physics /= 0 ) THEN
       CALL cumulus_driver(grid   ...
+      ENDIF
 BENCH_END(cu_driver_tim)
```

**Predicted 0.00560 s/step from the section timer; measured 0.00649 s/step.** The prediction was
the `cu_driver_tim` wall on the phase-16 stage-2c UVM pass; the measurement is 16% larger, which
is the right direction for a profiled pass understating a host cost it also inflates elsewhere.

The saving is entirely entry overhead. `module_cumulus_driver.F:799` is
`IF (cu_physics .eq. 0) return`, and everything executed before reaching it writes only locals:
`pattern_spp_conv=0.` and `field_conv=0.` — two full `ims:ime,kms:kme,jms:jme` automatics zeroed
on the host every timestep under `-gpu=mem:managed` — plus `tmppratec(:,:) = pratec(:,:)` and
eight scalars. Bit-identity was predicted from that reading and the A/B confirms it.

Radiation steps fall too (1.45505 -> 1.44210, -0.89%), as they must: the call is made on every
step. On the mean step at 5 km the guard is **-2.31%**.

## A — the six surface_driver loops: a null

| HEAD line | loop |
| ---: | --- |
| 2471 | `ch(i,j) = chs(i,j)`, SFCLAYREVSCHEME arm |
| 2859 | `vdfg(i,j)=0.` |
| 3782 | Noah-MP post-call accumulators + the `-1.E36` 2 m init, split around three `PRESENT()` |
| 3892 | `RA = WSPD/UST**2` |
| 4914 | `RAINBL(i,j) = 0.` |
| 4930 | `Q2 = MIN(Q2, 1.05*QV_CURR(i,1,j))` |

**-0.125%, inside a 0.00054 s floor.** The port is correct — bit identical, and the 3782 split
around the three optional arguments reproduced the fused loop exactly — but it buys nothing
measurable.

This refutes the working assumption behind `PLAN.md` candidate 01. `surf_driver_tim` is 23.95% of
the ordinary step and 79.5% of that section is host time, but **that host time is not these
loops**. Six full-tile 2-D nests moved to the device changed the step by a fifth of the noise
floor. The remaining candidates inside `surface_driver` — 1652 and 3799 — are the same shape and
should be expected to do the same, so neither is worth its build on this evidence.

Two things the null does not settle, and one cheap experiment that would:

1. **The `qv_curr(:,:,:)` clause.** Hunk 4930 is the only one that introduced a new whole-array
   implicit copyin: `Generating implicit copyin(xland(...),qv_curr(:,:,:),...)` in
   `compile.A.log:522`, absent from the baseline compile of the same file. `qv_curr` is an
   OPTIONAL dummy so the compiler cannot bound the slice — the literal `k=1` index does not help,
   contrary to what `PORT_TARGETS.md` C/A.1 predicted. Under `mem:managed` the
   `[if not already present]` test should find it resident and copy nothing, but `-Minfo` cannot
   settle that. If it does fire it is ~4.1 MB per rank per call, which would be roughly the size
   of the win the other five hunks might have produced.
2. **Rebuilding A without hunk 4930** costs one warm build (~4 minutes) and one A/B, and
   separates "the loops do nothing" from "the loops help and one clause cancels them". Until
   that runs, the honest statement is the first: **the group is null**.

## Where this leaves the surface_driver track

`surf_driver_tim`'s 0.04047 s/step of host time is still unexplained. It is not the tile loops.
The remaining occupants of that section are the Noah-MP wrapper maps — `NoahmpWRFmain:678` (input)
and `:783` (the 162-field output map) — and `NoahmpBuildColumnList`, which rebuilds the column
list every step. Those are the next thing to profile, not to port blind.

## Reproducing

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
python3 patches/phase17_candidates/make_candidate.py cu     # regenerates from HEAD, runs the gates
qsub -v CANDS="cu A" patches/phase17_candidates/build_candidate.pbs
qsub -v CANDS="cu A" patches/phase17_candidates/ab_job.pbs
```

Nothing in this experiment touched the live tree, the baseline binary, or any `real_case_*` arm;
the three 20-minute timing runs were running on other nodes throughout.

---

# Follow-up: A vs A5 — is hunk 4930 masking a win?

Job **7550621.desched1**, node from the `main` queue, same case and window, arms
**base, A, A5, A5, A, base**. `A5` is candidate A with the Q2 cap at HEAD 4930 removed — the one
hunk that introduced `implicit copyin(...,qv_curr(:,:,:),...)`. Its compile log contains **zero**
`qv_curr` clauses, so the removal did what it was meant to.

| arm | pass 1 | pass 2 | mean ordinary | repeat span |
| --- | ---: | ---: | ---: | ---: |
| base | 0.15665 | 0.15551 | 0.15608 | 0.00114 |
| A | 0.15580 | 0.15604 | 0.15592 | 0.00024 |
| A5 | **0.15970** | 0.15588 | 0.15779 | **0.00382** |

Both candidates **BIT IDENTICAL** to the baseline again, and all three self-controls identical.

**The job cannot resolve either candidate.** `A5`'s first pass, 0.15970, is an outlier against
every other pass in the job (0.15551-0.15665) including its own second pass at 0.15588. It sets
the noise floor at 0.00382 s, nineteen times the effect being looked for, so both rows report as
unresolvable and `A5`'s +1.09% is that one pass, not a regression.

**What the job does settle: the masking hypothesis is not supported.** If the `qv_curr(:,:,:)`
copyin were firing, `A` would be *slower* than `A5` by the cost of a ~4.1 MB per-rank transfer.
It is not — `A` is 0.00187 s faster, and on the least-contaminated pass from each arm the three
binaries are within 0.0004 s of one another (base 0.15551, A 0.15580, A5 0.15588). The clause is
a red herring under `mem:managed`, which is exactly what `[if not already present]` being a
runtime test predicts.

**A is null, twice, on two different nodes:** -0.125% (job 7549989) and -0.101% (job 7550621).
That is the result. The six surface_driver host tile loops are worth nothing measurable, hunk
4930 is not the reason, and no re-run is planned — tightening the floor would not change the
decision, it would only make the same null more precise.

The conclusion from the first job stands and is now harder to argue with: **`surf_driver_tim`'s
0.04047 s/step of host time is not its residual host tile loops.** The next measurement is the
CPU page-fault attribution against the current baseline (job 7550668), not another port.

---

# module_radiation_driver.F

Two jobs, same case and window, palindrome order.

## Job 7550839 — R and RC separately

`R` = the driver's own five live host nests (2318 split around `PRESENT(OLR)`, 2934, 2942, 2985,
and `calc_coszen` at 3603). `RC` = `cal_cldfra1` alone, with its four `PRESENT()` tests hoisted
into locals — the transformation the file's own stub at `:4060` ("Residency WSM6 specialization;
caller resolves all optional flags on the host") was written for and never implemented.

| arm | ordinary | radiation | mean step |
| --- | ---: | ---: | ---: |
| base | 0.15593 | 1.45374 | 0.31531 |
| R | 0.15629 | 1.44038 (-0.92%) | 0.31398 (**-0.420%**) |
| RC | 0.15580 | 1.41961 (-2.35%) | 0.31100 (**-1.365%**) |

**`RC` BIT IDENTICAL. `R` NOT** — 58 of 279 `wrfout` variables differ, the shortwave family
(`SWDOWN`, `SWUPT`, `SWDNB`, `SWUPB`) all at ~5.2e-3 relative. The large relative figures on
`HFX`/`T`/`W` are small-denominator amplification, not a second problem.

## Job 7550954 — the attribution test

`R4` = R without `calc_coszen`. It is the only hunk in R that puts a transcendental on the
device; the other four are a copy, a subtraction, a division and a ratio.

| arm | ordinary | radiation | mean step |
| --- | ---: | ---: | ---: |
| base | 0.15653 | 1.44939 | 0.31530 |
| R4 | 0.15616 | 1.43442 (-1.03%) | 0.31314 (**-0.687%**) |
| RCR4 | 0.15595 | 1.40053 (-3.37%) | 0.30879 (**-2.064%**) |

**Both BIT IDENTICAL.** Dropping `calc_coszen` restored identity, which confirms the
attribution: **device libm `sin`/`cos` differ from host libm in the last ULP**, a 1-ULP seed in
`coszen` feeds the SW solver, and WRF's chaos does the rest. This is the same floor the slab-LSM
port hit with `EXP`, and it is consistent with the project's earlier finding that a 1-ULP CPU
perturbation reproduces the CPU-vs-GPU spread exactly. `calc_coszen` is **not portable under the
bit-identity gate**, and it costs nothing to leave out: it is a 2-D loop and 0.09% of CPU faults,
and R4 is not measurably worse than R.

The two halves add: RC -1.365% and R4 -0.687% predict -2.05%; RCR4 measured **-2.064%**.

This job's noise floor is looser than 7550839's (base's own two passes spanned 0.00134 s on the
mean step against 0.00022 s there), so `R4` alone reports at only 1.6x the floor. `RCR4` at 4.9x
is the solid row, and it is the one that matters.

## Where the radiation track stands

| | mean step | radiation step | identity |
| --- | ---: | ---: | --- |
| `cal_cldfra1` (RC) | -1.365% | -2.35% | PASS |
| four arithmetic driver loops (R4) | -0.687% | -1.03% | PASS |
| **together (RCR4)** | **-2.064%** | **-3.37%** | **PASS** |
| `calc_coszen` | not measurable | — | **FAIL, device libm** |

`cal_cldfra1` was predicted before any profiling: the static scan named it the largest un-ported
live item in radiation (`PORT_TARGETS.md` C.2), and the fault table then ranked it 7th in the
model at 4.38%. That is the first candidate this phase that both predictions agreed on and the
measurement confirmed.

---

# The combined stack: S = cu + RCR4

Job **7551034.desched1**, base, S, S, base. Binary `721dcea6874dd9fc`.
Twelve changed lines across two files: `dyn_em/module_first_rk_step_part1.F` and
`phys/module_radiation_driver.F`.

| arm | ordinary | radiation | mean step |
| --- | ---: | ---: | ---: |
| base | 0.15657 (span 0.00010) | 1.46033 (span 0.01832) | 0.31668 (span 0.00216) |
| **S** | **0.14965** | **1.39673** | **0.30280** |
| effect | **-4.422%** (51.1x floor) | **-4.355%** (3.5x floor) | **-4.384%** (6.4x floor) |

**BIT IDENTICAL**, and both self-controls identical.

**The parts predicted the whole.** `cu` measured -2.31% on the mean step and `RCR4` -2.06%, for a
predicted -4.37%; the combined binary measured **-4.384%**. The split across metrics is also what
the parts say it should be: the ordinary-step effect (-4.42%) is `cu` alone, because `RCR4` only
does work on radiation steps, and the radiation-step effect (-4.36%) is `RCR4`'s -3.37% plus
`cu`'s -0.89%.

That additivity is worth stating plainly because it is not guaranteed — phase 14 measured five
routines giving up 0.10589 s of their own cost while the step fell 0.15981 s, and the phase-12
notes record the opposite direction too. Here the two changes touch disjoint sections and the
arithmetic holds.

## Everything measured this phase

| candidate | mean step | identity | state |
| --- | ---: | --- | --- |
| **S = cu + RCR4** | **-4.384%** | **PASS** | ready to install, **not installed** |
| cu (cumulus guard) | -2.31% | PASS | in S |
| RCR4 (cal_cldfra1 + 4 driver loops) | -2.064% | PASS | in S |
| RC (cal_cldfra1 alone) | -1.365% | PASS | in RCR4 |
| R4 (4 driver loops alone) | -0.687% | PASS | in RCR4 |
| R (R4 + calc_coszen) | -0.420% | **FAIL** | rejected, device libm |
| A (6 surface_driver loops) | null, twice | PASS | rejected, no effect |
| A5 (A minus the Q2 hunk) | null | PASS | rejected, no effect |

The 5 km ordinary step is **0.15657 -> 0.14965 s** and the mean step **0.31668 -> 0.30280 s**.

---

# McICA, and the full stack

## M1 — the two McICA wrappers, four directive lines

Job **7551343.desched1**. `!$acc kernels` / `!$acc end kernels` around the four whole-array
assignments in `mcica_subcol_lw` and `mcica_subcol_sw`. `kernels` is what keeps it
directives-only: it parallelises Fortran array syntax in place. `-Minfo` confirms a real kernel
("Loop is parallelizable / Generating NVIDIA GPU code / gang, vector(128) collapse(2)
auto-collapsed") in both, with every data clause bounded to `(:ncol,:nlay)`.

| arm | ordinary | radiation | mean step |
| --- | ---: | ---: | ---: |
| base | 0.15614 | 1.45433 | 0.31557 |
| **M1** | 0.15627 (noise) | **1.37140, -5.702%** | **0.30550, -3.192%** |

**BIT IDENTICAL**, 40.2x the floor on the radiation step. Ordinary steps unchanged, as they must
be: these wrappers only run on radiation steps.

**The fault share was not the stochastic generator.** `generate_stochastic_clouds` already
carries nine directives and its main `(ncol x nsubcol x nlay)` kernel, KISS jump-ahead included,
is on the device; it is 4.00% of faults, not 19.14%. The 19.14% was `mcica_subcol_lw`, a wrapper
whose entire executable body is `reicmcl/relqmcl/resnmcl/pmid = ...` -- four copies shuttling
device-resident arrays through the host between the driver's kernels and the solver's.

`decorr_len`, the fifth assignment, was deliberately left on the host: 1-D over `ncol`, and under
`idcor=1` it evaluates `exp()`. That is the transcendental that cost candidate R its bit
identity, and leaving it alone buys the risk away for nothing.

## S2 — everything measured REAL and bit identical

Job **7551507.desched1**, binary `d417be8d5f956d71`. **16 changed lines across four files.**

| arm | ordinary | radiation | mean step |
| --- | ---: | ---: | ---: |
| base | 0.15605 (span 0.00028) | 1.45051 (span 0.00301) | 0.31502 (span 0.00013) |
| **S2** | **0.14966** | **1.30998** | **0.29216** |
| effect | **-4.092%** (23.1x) | **-9.688%** (26.4x) | **-7.256%** (44.3x) |

**BIT IDENTICAL**, both self-controls identical.

S measured -4.384% and M1 -3.192%, predicting -7.58%; the combined binary measured **-7.256%**.
Slightly sub-additive, which is the expected direction when two changes both reduce traffic on
the same radiation step.

**The 5 km mean step is 0.31502 -> 0.29216 s.**

| component | file | mean step | identity |
| --- | --- | ---: | --- |
| cu, cumulus guard | `dyn_em/module_first_rk_step_part1.F` | -2.31% | PASS |
| R4, four driver loops | `phys/module_radiation_driver.F` | -0.687% | PASS |
| RC, cal_cldfra1 | `phys/module_radiation_driver.F` | -1.365% | PASS |
| M1, two McICA wrappers | `phys/module_ra_rrtmg_{lw,sw}.F` | -3.192% | PASS |
| **S2, all of it** | four files, 16 lines | **-7.256%** | **PASS** |

Rejected: `calc_coszen` (device libm, identity FAIL), candidate `A`'s six surface_driver tile
loops (null twice).

---

# NM — the Noah-MP output map on the device: a REGRESSION

Job **7552277.desched1**, binary `2c4113dc2998304b`. Three `!$acc` lines, directives-only:
a `parallel loop collapse(2) gang vector present(NoahmpIO) if(inputs_on_device)` around the
189-assignment output map at `NoahmpWRFmainMod.F90:783-986`.

| arm | ordinary | radiation | mean step |
| --- | ---: | ---: | ---: |
| base | 0.15601 (span 0.00046) | 1.44766 | 0.31463 (span 0.00023) |
| NM | 0.15873 | 1.45134 | 0.31747 |
| effect | **+1.743%** (5.9x floor) | +0.254% | **+0.902%** (6.3x floor) |

**BIT IDENTICAL, and slower.** The kernel was generated correctly -- `collapse(2)` over j,i with
the six soil-layer inner loops sequentialised -- so this is not a failed port. It is a port that
works and costs.

## Why the prediction was wrong

The phase-12 rule is *move a copy to the device only when a device kernel last wrote the data*.
By that rule this was A1-shaped: `NoahmpGpuRun` finalizes residency to the host only on the replay
path (`NoahmpGpuDriverMod.F90:1918`), so the `NoahmpIO` outputs really are device-resident when
the host map reads them.

The rule is incomplete. **It asks who last wrote the data and not who next reads it.** The A1
forcing map wrote `NoahmpIO` fields whose only consumer is the Noah-MP device kernel, so moving it
removed a round trip. The output map writes ~90 **WRF** fields -- TSK, HFX, QFX, LH, GRDFLX,
SMOIS, TSLB and the rest -- whose next consumers are host code: `surface_driver`'s post-call block
at 3782 and 3799, then the rest of the physics. Writing them on the device does not remove the
fault, it moves it to the other side and adds a kernel launch and ~90 data clauses on top.

That is the same shape as phase 12's A2 (85 resident-state fields, **+1.570%**), and it lands in
the same place: **+0.902%**. Two independent attempts, same sign, same magnitude.

## The corrected rule

> Move a host copy to the device when a device kernel last wrote the source **and** a device
> kernel next reads the destination. If the consumers are on the host, the port relocates the
> migration instead of removing it.

Every candidate this phase is consistent with the corrected rule:

| | source last written by | destination next read by | measured |
| --- | --- | --- | ---: |
| A1 forcing map | host | Noah-MP device kernel | **-18.7%** |
| M1 McICA wrappers | RRTMG device kernels | RRTMG device solvers | **-3.192%** |
| RC cal_cldfra1 | device (qc/qi/qs) | RRTMG device kernels | **-1.365%** |
| A surface_driver loops | mixed | mixed | null |
| A2 resident state | device | host | **+1.570%** |
| **NM output map** | **device** | **host** | **+0.902%** |

## What this closes, and what it does not

It closes **the output map as a directives-only change**. It does not close Noah-MP: the wrapper
is still 23.31% of CPU page faults and 5.6% of CPU samples, the only target large on both metrics.
What the result says is that the map cannot be moved on its own -- the consumers would have to
move with it, and candidate `A` already showed that porting the nearest consumer (`surface_driver`
3782) is worth nothing by itself. The consumer set is large and diffuse, so a combined
NM + consumers attempt is a much bigger piece of work than three directive lines, with the
corrected rule giving it no better than even odds.

**Recommendation: stop here on Noah-MP and bank S2.** `NM` is not installed and should not be.

## Why NM is slower: measured, not inferred

Job **7552399.desched1**, `NVCOMPILER_ACC_TIME=1`, baseline and NM on one node, 30 steps.
`-Minfo` cannot say whether a copy fires; this dump can.

```
base   noahmpwrfmain   time(us): 169,267
   545: compute region reached 30 times   grid [123] block [128]
        device time: total=169,267  avg=5,642        <- the A1 forcing map
   545: data region reached 120 times                <- no transfer lines

NM     noahmpwrfmain   time(us): 411,242
   545: device time: total=171,018  avg=5,700        <- unchanged
   749: compute region reached 30 times  grid [123] block [128]
        device time: total=240,224  avg=8,007        <- the new output map
   749: data region reached 120 times                <- no transfer lines
```

**1. The data clauses never fire.** Not one transfer line appears under either region. The twelve
`copy(...)` arrays from the dead `IOPT_ALB==3` and `IOPT_WETLAND>0` branches -- which I had
predicted were the cost -- transfer nothing. Under `mem:managed` the clauses are no-ops. That
hypothesis is refuted by measurement.

**2. The cost is the kernel: 8.007 ms per launch, 240 ms over 30 steps.**

**3. It is not bandwidth.** 189 fields x 15,625 columns x 4 B x 2 (read+write) is ~23.6 MB. At
A100 HBM bandwidth that is ~16 us. The kernel takes **8,007 us -- 500x slower.** One thread per
column (grid 123 x block 128 = 15,744 threads for 15,625 columns), so it is not occupancy either.

**4. It is demand paging.** The ~90 WRF destination arrays are host-resident; the kernel faults
them in page by page, serialised inside the kernel. The baseline's host loop faulted the
`NoahmpIO` *sources* instead, which is evidently cheaper. This is the corrected rule's mechanism
made visible: the port did not remove a migration, it moved it to the device side and made it a
GPU fault storm.

Whole-profile accelerator time 0.29742 -> 0.30408 s/step (+0.00666); the A/B measured +0.00284 on
the mean step, so roughly half the added device time hides behind other work.

## The spin-off worth more than NM itself

**The A1 forcing map at region 545 costs 5.70 ms/step of device time** -- 3.6% of the 0.157 s
ordinary step -- to copy fifteen 2-D arrays. It is the same fault-bound shape, and it is *already
installed and committed*. A1 measured -18.7% because it removed more host cost than it added, not
because the kernel is efficient. If demand paging in these map kernels can be converted to a bulk
prefetch, that is a win on the current baseline independent of anything to do with NM.

## How to improve, ranked by evidence

1. **Bulk prefetch instead of demand paging.** The mechanism-specific fix: move the destination
   pages in one transfer before the kernel rather than faulting them in. There is no standard
   OpenACC directive for this under `mem:managed`; it needs a `cudaMemPrefetchAsync` interop call
   or an NVHPC knob I have not verified exists. **Cheap to investigate, and it would apply to
   region 545 as well.**
2. **Make the destinations device-resident** by porting the consumers. This is what the corrected
   rule requires, and candidate `A` already showed the nearest consumer is worth nothing alone.
   Large and diffuse.
3. **Reduce the number of fields crossing.** Attractive in principle -- but I checked and cannot
   support it cheaply: 184 of the 189 field names appear somewhere in the live step files, mostly
   inside argument lists rather than as real reads, so separating history-only diagnostics from
   step-consumed state needs a genuine use-analysis, not a grep.

**NM stays uninstalled.** Option 1 is the only cheap thing left on this track, and its first test
should be region 545, not region 749.

---

# PF — cudaMemPrefetchAsync on the A1 forcing map: the mechanism works, the economics do not

Job **7562385** (A/B) and **7565501** (`NVCOMPILER_ACC_TIME`). Binary `3e35a8dee58f53a6`.
An `ISO_C_BINDING` interface to `cudaMemPrefetchAsync`, one helper with `TARGET` on the dummy,
eleven bulk prefetches before the forcing kernel, and `LDFLAGS_LOCAL = -cuda` on the link line.

| arm | ordinary | radiation | mean step |
| --- | ---: | ---: | ---: |
| base | 0.15917 (span 0.00018) | 1.45496 | 0.31830 |
| PF | 0.15982 | 1.45845 | 0.31930 |
| effect | **+0.410%** (2.3x floor) | inside noise | **+0.315%** (1.6x floor) |

**BIT IDENTICAL, and slightly slower.**

## The prefetch does what it was supposed to -- it just costs more than it saves

`NVCOMPILER_ACC_TIME`, same node, 30 steps:

```
base   545: device time total=167,715  avg=5,590 us
PF     604: device time total=158,452  avg=5,281 us      (same kernel, renumbered)
```

**The kernel got 5.5% faster: -309 us/step.** The A/B says the whole step got 650 us/step slower.
So the eleven prefetch calls cost about **960 us/step** to save 309.

## The assumption that was wrong

The candidate rested on my claim that because the k=1 plane is 540 B out of every 33.5 KB --
finer than the managed-page granularity -- demand paging already pulls in essentially the whole
3-D array, so prefetching it is "the same traffic, done in bulk".

The arithmetic says otherwise. The prefetch moves ~27 MB/step (six 4.5 MB 3-D arrays plus five
73 KB 2-D ones) and costs ~960 us, which is ~28 GB/s -- a real bulk transfer, not a no-op. The
driver therefore migrates only the pages actually touched, and the k=1 planes plus the 2-D arrays
are about **800 KB**, not 27 MB. **The prefetch moved roughly 34x more data than the kernel
needs.**

## What this settles about region 545, which matters more than PF

Only **309 us of the kernel's 5,590 us is demand-fault stall that a prefetch can remove.**
That refutes the inference I drew from the earlier NM measurement -- that a map kernel running
500x slower than HBM bandwidth must be fault-bound. For region 545 it is not: 94.5% of its cost
survives having its input pages pre-staged.

What is left is consistent with what this project already knows about Noah-MP: the kernel writes
`NoahmpIO%<field>(I,J)` for thirteen fields, i.e. derived-type component access with descriptor
indirection per reference, and `noahmp-kernel-is-address-arithmetic` measured that shape at
**58.4% integer address math, 7.1% fp32** in the SASS. A prefetch cannot touch that.

## Verdict

**PF is rejected and not installed.** A narrower variant -- prefetching only the five contiguous
2-D arrays, 365 KB instead of 27 MB -- would cost ~13 us instead of ~960, but its ceiling is a
fraction of the 309 us, i.e. under 0.2% of the ordinary step, and most of that 309 us plausibly
came from the 3-D prefetches it would drop. That is not worth another build and GPU job.

The prefetch *mechanism* is now established and reusable: the interface, the `TARGET`-on-dummy
trick, the `integer(c_intptr_t)` stream type and `LDFLAGS_LOCAL = -cuda` are all recorded and
work. If a future candidate has a genuinely contiguous, fully-consumed array being demand-faulted,
this is how to stage it.
