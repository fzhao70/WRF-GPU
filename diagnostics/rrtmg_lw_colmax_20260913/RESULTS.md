# RRTMG LW COLMAX sweep — the value LW ships is already optimal. Track closed.

Job `5927323.casper-pbs`, casper29, walltime 01:16:15, `Exit_status=0`. Six runs,
three arms, interleaved `1024 512 2048 2048 512 1024`. Binaries from build job
`5925442` (casper24), all three arms compiled from identical trees apart from the
single integer `RRTMG_LW_COLMAX` at `phys/module_ra_rrtmg_lw.F:13721`, and built on
the PRE-A1 Noah-MP base so this result does not depend on the Noah-MP track.

Fixture: the pinned R7 combined run directory
(`diagnostics/rrtmg_residency_merge/r7/results.5848763.casper-pbs.yJbTKd/combo_02_G/`),
400x400x100, 2x2 ranks, dt=1 s, `radt=1` so STEPRA=60, its 94 data tables and the
1.4 GB `wrfinput_d01` symlinked so every arm reads identical input.

Estimand is R7's rule: one fixed slow-step threshold at 1.5x the baseline arm's
median of run medians (1.078316 s), then the slow / other / window partitions
reported separately. The step median cannot resolve a per-radiation-call change at
this cadence; 9 of 596 steps carry the signal.

## Identity: PASS

All six runs produced identical output at both history frames --
`d4eb11c78cd90d96...` at 12:00:00 and `8e5c5c9c23629292...` at 12:10:00, 6/6 each.
COLMAX is confirmed to be a pure performance knob, as the columns-are-independent
argument predicts.

## Result: 1024 is the best of the three

| COLMAX | slow-partition sum | delta vs 1024 | window sum | delta |
|---:|---:|---:|---:|---:|
| **1024 (shipping)** | 243.6214 s | — | 665.919 s | — |
| 512 | 263.5866 s | **+8.195%** | 702.895 s | **+5.553%** |
| 2048 | 245.2992 s | +0.689% | 668.647 s | +0.410% |

Slow-partition within-arm spans are 0.107-0.153 s against a 19.97 s effect, so the
512 result is resolved by two orders of magnitude. The two 512 runs agree to 0.07 s.

## What this refutes

The experiment was motivated by `phys/module_ra_rrtmg_sw.F:12041`, where SW swept
this same knob at this same `niw=200` geometry and recorded 1024 as its WORST point,
1.48 s/call behind 512. LW's 1024 had never been swept, so it looked inherited and
suspect. **It does not transfer.** In LW, 512 is 8.2% worse. That SW comment warned
its own sweep was non-monotonic with no identified mechanism; an unexplained curve in
one scheme was weak evidence about another and should not have been treated as a
strong prior.

## Why this also closes the 78-array persistent-staging conversion (B1)

B1's predicted mechanism is that per-call allocation and managed first-touch of the
~763 MiB outer staging pool is expensive. If that were so, the 2048 arm -- which
doubles the pool to ~1.5 GiB -- should be markedly worse. It costs **+0.689%** on the
slow partition. Per-call pool allocation is therefore close to free at this geometry,
so the lever B1 pulls has little to pull on. Together with that plan's own prediction
(0.36-1.82% of radiation time, null outcome explicitly plausible) and the
managed-heap fault-relocation result in `phase0/KERNEL_EFFICIENCY.md` section 6, the
LW staging track is closed rather than implemented.

The plan itself is retained for its inventory, which is independently useful: 78
staging arrays with exact bounds, the closed-form byte formula, the `nlayers=251`
derivation, and the `qndrop1d_b` conditional read-before-write it found
(`phys/module_ra_rrtmg_lw.F:14060-14068` reads under a flag that does not check the
optional field or `icloud`; unreachable in this WRF_CHEM=0 build).

## Incidental

At COLMAX 512 the NON-radiation partition also slowed by 4.028%. COLMAX should not
touch ordinary steps except through managed-heap footprint. This is further evidence
that the managed heap behaves as a whole rather than per routine.

Two earlier submissions, `5927264` and `5927390`, landed on casper25 and self-discarded
via the node guard; casper25 carries a recorded ~25% degradation that would have
exceeded the effect being measured. Neither produced data.
