# A2 — moving the 85 Noah-MP resident-state copies to the GPU is a REGRESSION. Rejected.

Job `5927524.casper-pbs`, casper36, walltime 00:06:29, `Exit_status=0`. Six interleaved
runs `H G G H H G`. Arms from build job `5927325`; the only difference between them is these
three wrapper files. Baseline arm H is the committed A1 state (`b81ec066b`), so this measures
A2's MARGINAL effect on top of A1, not the two together.

Same node as A1's measurement (casper36), same fixture, same estimand.

## Identity: PASS

All six runs produced history SHA256
`9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`, equal to the pinned
baseline. The change is arithmetically correct; it is simply slower.

## Timing: a resolved regression

| run | arm | median step (s) |
|---|---|---:|
| 01 | H | 0.314050 |
| 04 | H | 0.311450 |
| 05 | H | 0.311300 |
| 02 | G | 0.318420 |
| 03 | G | 0.316340 |
| 06 | G | 0.314540 |

H median of run medians **0.311450 s**, G **0.316340 s**, delta **+0.004890 s (+1.570%)**,
largest within-arm span 0.003880 s.

Resolved, but only by 1.26x -- far weaker than A1's 14x. The arm ranges do not overlap
(H tops out at 0.314050, G starts at 0.314540), so the sign is real, but treat the magnitude
as approximate. The plan predicted **-0.035 s**; the measurement is **+0.005 s**.

## Why A1 won and A2 lost: it depends on where the data last lived

A1 moved eleven FORCING fields. Those are written by GPU kernels in the dynamics
(`module_big_step_utilities_em.F`) immediately before Noah-MP runs, so the host-side copy was
reading device-resident managed pages and paying migration. Moving the copy to the device
removed that migration -- hence -18.7%, four times its own prediction.

A2 moved 85 Noah-MP STATE fields. Those live in `NoahmpIO`, are produced and consumed by
Noah-MP itself, and were already host-resident when the wrapper copied them. The host copy was
therefore a cheap same-locality memcpy, and replacing it with a device kernel ADDS ~96 per-call
`copyin` clauses (present-table lookups and transfers) that buy nothing. The cost moved rather
than disappearing, and a little was added.

**Generalisation for the remaining stages:** the payoff of moving a wrapper copy to the device
is governed by which side last wrote the data, not by the copy's size or count. Fields last
written by a GPU kernel are worth moving; fields last written on the host are not. A3 (the 162
output fields) is the mirror case -- outputs ARE last written by the Noah-MP device kernel, so
the A1 reasoning applies to them and A3 remains worth trying. A2's own plan predicted
**0.00** net for A3 (range -0.10 to +0.15), which was a different argument and is now
untrustworthy in both directions.

## Disposition

The source change is **reverted**; the live tree is the committed A1 state, verified by
`sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt` (6/6 OK). The rejected diff is retained
here as `A2_rejected.patch` together with `ab_results.txt`.

Worth keeping from the attempt, if A2 is ever revisited: the eleven explicit `copyin` sections
with their exotic lower bounds (soil `1:NSOIL`, snow `-2:0`, combined `-2:NSOIL`, radiation
`1:2`), which compiled clean with zero whole-array `(:,:,:)` fallbacks, and the O-narrowing
design for SMOIS/SMSTAV/SMSTOT/TSLB (one `update self` before `HostMask`, one `update device`
after, 8 directives total instead of one per grid cell).
