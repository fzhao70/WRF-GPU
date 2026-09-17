# Phase 10, Track N — results: the 2.84x was a node artifact

Branch `phase10-noahmp-pio`. Tasks N0, N0b and N1 complete. **Track N closes with a
negative result and one correction that propagates to the project's headline framing.**

## 0. Verdict

The "2.84x of the Noah-MP in-WRF cost that build flags and source tree do not explain"
**does not exist.** It was a comparison between a run on `casper25` — the degraded node —
and a standalone run on `casper36`. Re-running the *identical* binary on identical inputs
on `casper29` puts the in-WRF per-column cost at **19.65 us**, not 61.71 us. Against the
matched-build standalone anchor the residual factor is **1.09x**, which is nothing.

Both of Track N's hypotheses were also tested on their own terms and both fail:

| task | hypothesis | result |
|---|---|---|
| N0 | memory layout of the 618-array transfer | **refuted**: M = 1.0048 |
| N1 | differing solver iteration counts | **cannot suffice**: cap ceiling 1.36x |
| N0b | the anchor itself | **the gap was the anchor** |

`N3` (packed-transfer redesign) does not proceed. `N2` is decided: there is no fix to price
because there is no gap to close.

## 1. N0b — the anchor, re-measured

`diagnostics/noahmp_n0b_reanchor/`, job `5871594.casper-pbs`, node `casper29`,
`exec_vnode = (casper29:ncpus=16:ngpus=4:mem=209715200kb)`.
Binary md5 `5a3cead30aa5917d81dacab8b6b595e3` — byte-identical to the one job `5649134` ran.
Same `wrfinput_d01`, same `namelist.input`, same `WRF_NOAHMP_PROFILE=detail`, 120 steps with
3 discarded, 117 scored, `driver_land_sum = 159201` with zero water and zero sea-ice in all
three repeats.

| metric | casper25 (5649134) | casper29 (5871594) | ratio |
|---|---:|---:|---:|
| WRF step, max rank | 2.93207 s | **1.18919 s** | 2.466x |
| driver column loop, max rank | 2.45370 s | **0.78193 s** | **3.138x** |
| per-column-step cost | 61.71 us | **19.65 us** | 3.138x |
| wrapper input map, max rank | 0.17054 s | 0.15471 s | 1.102x |
| wrapper output map, max rank | 0.03709 s | 0.03272 s | 1.134x |
| sampled column: input / core / output | 10.0 / 69.0 / 1.0 us | 6.6 / 24.6 / 0.95 us | 1.52 / 2.81 / 1.05x |

Three repeats: 19.6465 / 19.6962 / 19.6027 us — **0.476% spread**.

### 1.0 Confirmed on three exclusive nodes (added 2026-09-10)

The three jobs queued behind `Qlist` on 2026-09-09 all ran and returned exit 0. Same script,
same binary, same fixture; `driver_land_sum = 159201` with zero water and zero sea-ice in all
12 runs.

| node | job | median us/col-step | internal span | vs casper25's 61.71 | exclusive? |
|---|---|---:|---:|---:|---|
| casper29 | 5871594 | 19.6465 | 0.094 | 3.141x | yes |
| casper31 | 5871616 | 19.6578 | 0.112 | 3.139x | yes |
| casper36 | 5871615 | 19.7320 | 0.230 | 3.127x | yes |
| casper24 | 5871679 | 21.2575 | 1.413 | 2.903x | **no — co-tenant 5889121** |

**casper24 is excluded on evidence, not on inconvenience.** Its `pbsnodes` snapshots list a
second PBS job on the node, and its 6.9% internal spread against 0.5-1.2% on the clean nodes
is that contention's signature rather than a node property. Recording it here rather than
dropping it silently.

The **three exclusive nodes agree to 0.43%** (between-node span 0.0855 us), median
**19.6578 us/column-step**:

    casper25 node effect                          3.139x
    corrected gap vs recorded d2  (21.761 us)     0.903x
    corrected gap vs re-measured d2 (18.05 us)    1.089x
    column-loop share                             0.65733 (range 0.64979-0.66062)

Every figure is within 0.1% of what casper29 alone gave. This does not change the conclusion;
it removes N0b's dependence on a single node plus W8's cross-campaign check. **The honest
limit recorded in section 5 as open is now closed.**

**Independent confirmation, from a different campaign on a different node** (in addition to
the three exclusive nodes in 1.0). W8's host arm
on `casper30` measured **1.20230 s/step**, within **1.1%** of casper29's 1.18919 s.
`w8_performance/W8_RESULTS.md:19` had already flagged that the historical 2.934040 s budget
came from casper25 and that "this campaign does not isolate why". This is the reconciliation
it left open.

**The node effect has a latency signature, not a bandwidth one:** 3.14x on the
latency-bound host column loop but only 1.10x on the bulk streaming input-map copy. That is
consistent with casper25's own logged degradation inside the same run — input read
2.08 -> 12.31 s, history write 7.52 -> 25.80 s. The `casper25-degraded-node` record's
"+44% on ordinary steps" came from a 1-GPU `s400_g1` campaign and **understates casper25
badly for host-memory-bound code**.

### 1.1 Corrected gap

| basis | us/column-step |
|---|---:|
| Noah-MP inside WRF, casper29 | **19.65** |
| standalone arm d2, recorded (job 5818403, casper36, median of 3) | 21.761 |
| standalone arm d2, re-measured (job 5871544, casper36, median of 7) | 18.05 |
| standalone arm d2, re-measured (job 5871561, casper36, median of 7) | 18.12 |
| **residual factor, against the re-measures** | **1.085-1.088x** |

Two independently built binaries in separate workspaces agree to 0.40%, and both sit inside
the recorded d2 arm's own +-4.17 us spread. Build and source tree account for essentially
all of the in-WRF cost.

## 2. The Amdahl framing was inflated by the same artifact

Column-loop share on a healthy node is **65.75%** (0.65753 / 0.65619 / 0.65839 across the
three repeats), not 83.71%.

| column-loop speedup | WRF step, corrected | as previously stated |
|---:|---:|---:|
| 5x | 2.11x | 3.03x |
| 10x | 2.45x | 4.06x |
| 20x | 2.66x | 4.88x |
| infinite | **2.92x** | 6.14x |

W8's measured **H/G = 2.3271x** on casper30 (H 1.20230 s, G 0.516645 s) implies the port
**already achieves 7.54x on the column loop**. Remaining step-level headroom is
**1.25x at infinite column-loop speedup and 1.14x at 20x** — not the 1.75x the phase plan
quoted, and the 4.06x target was never reachable at this share.

## 3. N0 — layout, refuted

`diagnostics/noahmp_n0_layout/`, job `5871544.casper-pbs`, node `casper36`.
One binary with runtime-selectable `NoahmpIO` bounds, four arms, seven repeats interleaved
within each repeat, `--scenario warm --steps 30`, all 28 runs `PASS`.

| arm | geometry | median us/col-step | min | max |
|---|---|---:|---:|---:|
| s0 | flat 1:131072 x 1:1, kme=2 | 18.0506 | 17.9858 | 18.3113 |
| s1 | flat 1:40000 x 1:1, kme=2 | 18.0165 | 17.8575 | 18.1592 |
| s2 | tile -4:207 x -4:207, kme=2 | 18.0884 | 17.9864 | 18.2336 |
| s3 | tile -4:207 x -4:207, kme=100 | 18.1035 | 17.8771 | 18.7088 |

`s3` is WRF's exact `NoahmpIO` geometry (`NoahmpWRFmainMod.F90:472-475`:
`xstart=ims=-4`, `xend=ime=207`, `ystart=jms=-4`, `yend=jme=207`, `kms:kme=1:100`,
patch 200x200).

    M = s3/s1 = 1.004825      (M-1)/1.836 = 0.26% of the claimed gap
    s2/s1     = 1.003990      tile shape alone
    s3/s2     = 1.000832      k-extent alone

Observed spreads 1.37-4.59%; **every one of the three ratio ranges contains 1.0**.

Gates: `G-COPY`, `G-FLAT` and `G-LAYOUT` all byte-identical (`cmp` empty, exit 0).
`G-LAYOUT` compares a 64x64 tile against the flat arm at 4096 columns and requires identical
CSVs, which proves the tile arms changed layout and nothing else.

**Independent check the gates cannot make.** A byte-identity gate passes even if the bounds
were plumbed into `its/ite/jts/jte` but not into `xstart/xend/ystart/yend`, which would leave
the allocations flat and void the experiment. Peak RSS confirms the allocations really
changed: **52 MB** (s1) -> **59 MB** (s2, +12% matching 44944/40000) -> **160 MB** (s3).

### 3.1 Two plan premises were wrong

* **The harness does not read "compact per-column arrays."** It allocates the same 618
  full-domain `NoahmpIO` arrays through the same `NoahmpIOVarInitMod`
  (`StandaloneFixtureMod.F90:65-77`). The difference was only the bounds. N0 was therefore a
  bounds change, not an array-structure rewrite.
* **The 11-vs-6 canopy iteration anchor was host-vs-device inside one harness**, not
  WRF-vs-harness. It shows the count is context-sensitive; it is not evidence that WRF's
  forcing produces more iterations.

## 4. N1 — iteration counts cannot suffice

`diagnostics/noahmp_n1_iterations/`, job `5871561.casper-pbs`, node `casper36`.
300 `DO` statements audited, **19 bounded solver loops catalogued**. Three distinct binaries
(SHA256 recorded, no counting symbols in the timing arms), seven repeats interleaved.

| arm | scenario | median us/col-step | min | max |
|---|---|---:|---:|---:|
| base | warm | 18.1231 | 17.8587 | 18.5396 |
| t_base | warm | 18.0308 | 17.7608 | 18.4351 |
| t_forced | warm | 24.5085 | 24.0803 | 25.0192 |
| base | mixed | 17.7942 | 17.4937 | 18.2904 |
| t_base | mixed | 17.7221 | 17.4037 | 17.9508 |
| t_forced | mixed | 23.4867 | 23.1636 | 24.2295 |

    C = median(t_forced)/median(t_base):  warm 1.3593,  mixed 1.3253
    (C-1)/1.836:                          warm 19.57%,  mixed 17.72%
    adverse-extrema combination:          warm 1.4087,  mixed 1.3922

Forcing every catalogued loop to its compile-time cap costs **36%**, against a 2.836x
target. Even the adverse extrema stay below 1.41x.

**Forcing proof:** all **921,600** recorded invocations equalled their caps — canopy 20,
vegetated ground 5, bare ground 5, soil-water substeps 6 — **zero mismatches**. Without this
the compiler could have removed the change and the timing would be meaningless. IDs 4-18 were
inactive in both scenarios and therefore carry no dynamic proof.

Gates: `G-COPY`, `G-NONINTERFERENCE` and `t_base`-vs-`base` all byte-identical;
`diff -r tree_base/noahmp` against the original tree is empty.

Natural distributions (4096 columns x 30 steps): the canopy loop is the only variable one —
warm mean **12.33**, median 12, p95 16, max 20, **1.29% at cap**; mixed mean 11.61, 2.44% at
cap. The ground loops are fixed at 5 and the soil-water substep count is fixed at 3.

**Honest limit, stated by the measurement and not weakened here.** C is *not* a proven
maximum for arbitrary forcing. Caps bound each invocation, but different forcing can change
which solvers activate, how often they are invoked, and the work done inside an iteration.
C bounds the per-invocation channel only.

## 5. What is left, and what is not

* Track N has no remaining target. The residual in-WRF factor is 1.09x and the step-level
  headroom above the delivered 2.3271x is 1.14-1.25x, all of it inside a kernel a prior phase
  already showed is not instruction-throughput bound (-37% of the instruction stream bought
  1.7%; `A1_A2_RESULTS_2026-09-02.md`).
* Track P is unaffected: R7's I/O measurement ran on `casper08`, not casper25, so the
  28.98-29.24 s per run and 3.53-3.55% share stand at that cadence.
* Every cross-job comparison in this project that has casper25 on one side is now suspect.
  The two figures known to be affected are the 61.71 us in-WRF per-column cost and the 83.71%
  column-loop share, both from job 5649134. W8, R5-R7 and Phase 9 excluded casper25.

### Open

**Closed 2026-09-10.** All three queued re-anchor jobs ran (`5871615` casper36,
`5871616` casper31, `5871679` casper24), were parsed manually, and are reported in section
1.0. N0b now rests on three exclusive nodes agreeing to 0.43%.

One disclosed build exception in N1: the unchanged capability self-test was OOM-killed at the
login account's 30 GiB limit on three attempts, and its original object was reused. All
physics compiled locally with unchanged flags, and `G-COPY` byte-identity covers the result.
