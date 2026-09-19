# Phase 16, stage 4 — the scaling curve, retaken.

Derecho, 2026-09-19.  Run job **7531402**, one node, `bin_stage2c` (`7f98b793…`), phase-13 real
case, 60 steps.  Every arm on the same node and the same binary, so this is a within-node
measurement; phase 13's curve used three different nodes.  Two clean passes per arm, arms
interleaved forward then reverse so a drift over the job cannot tilt the curve.

Ordinary step = steps 5-60, excluding 31 (history write) and, with radiation on, 9/17/25/33/41/
49/57.  **Phase 15's `run_scaling.pbs` used `NR>3` with no exclusions; its means are not
comparable to these.**

## The curve

| radiation off | s/step | repeat span | vs previous arm |
| --- | ---: | ---: | ---: |
| 1 × A100 | 0.41914 | 0.00036 | — |
| 2 × A100 | 0.22388 | 0.00008 | **1.872x** |
| 4 × A100 | **0.16269** | 0.00118 | **1.376x** |
| 1 -> 4 | | | **2.576x (64.4% of ideal)** |

| radiation on | s/step | repeat span | vs previous arm |
| --- | ---: | ---: | ---: |
| 1 × A100 | 0.40238 | 0.00081 | — |
| 2 × A100 | 0.25225 | 0.00088 | 1.595x |
| 4 × A100 | 0.22241 | 0.00034 | 1.134x |
| 1 -> 4 | | | 1.809x (45.2% of ideal) |

## Against the phase-16 entry curve

| radiation off | phase 15 (entry) | phase 16 (stage 2c) | change |
| --- | ---: | ---: | ---: |
| 1 × A100 | 0.43509 | 0.41914 | −3.67% |
| 2 × A100 | 0.24150 | 0.22388 | −7.30% |
| 4 × A100 | 0.17581 | **0.16269** | **−7.46%** |
| 1 -> 2 | 1.802x | **1.872x** | improved |
| 2 -> 4 | 1.374x | **1.376x** | **unchanged** |
| 1 -> 4 | 2.475x (62%) | **2.576x (64.4%)** | improved |

**The 4-GPU figure corroborates the A/B chain independently.**  Stage 2a measured −5.37% against
stage 0 in job 7531128 and stage 2c −2.10% against stage 2a in job 7531333, compounding to an
*estimated* 0.1625 s.  This job, which shares no pass with either, measures **0.16269 s**.

## Against the CPU

| | s/step | |
| --- | ---: | --- |
| CPU, 128 ranks, same machine, `--map-by numa` | 0.22734 | |
| 4 × A100 | 0.16269 | GPU ahead **1.397x** |
| 2 × A100 | 0.22388 | **parity — 1.015x** |

Two A100s now match a full 128-core Derecho CPU node.

## Honest reading against the plan's target

`PLAN.md` §10 set the target: *"If half of it is recovered the 4-GPU ordinary step goes to
roughly 0.14 s and 2->4 scaling improves from 1.374x toward 1.6x."*

* **Step: 0.17581 -> 0.16269.**  That is −7.46%, not the ~20% that 0.14 s would have required.
* **2 -> 4 scaling: 1.374x -> 1.376x.  Not improved.**  The target is missed outright.

Why the slope did not move: stages 2a and 2c removed *host-side and launch-side* stalls, which
exist at every GPU count.  The 1-GPU arm gained 3.67% and the 4-GPU arm 7.46% — some
differential, hence the better 1->4 figure — but the thing that makes 2->4 cost more than 1->2
is the halo, and neither stage changed how much data crosses the wire or when it crosses.

The MPI term is still where the scaling loss lives.  Stage 2c did cut MPI idle 22.84%, which is
why 1->4 improved at all, but it did so by shortening the host critical path, not by overlapping
communication with compute.  **Overlap — stage 1 — remains the only thing in the plan aimed at
the 2->4 slope itself.**

## Radiation-on scaling is much worse, and that is a separate problem

2 -> 4 is only 1.134x with radiation on, against 1.376x without.  Probe 2 measured rank skew at
**59.5%** of the halo wait with radiation on, against 29.6% without: radiation runs on one step
in eight and is the largest load imbalance in the model.  That is a load-balance problem, not an
async or overlap problem, and nothing in phase 16 addresses it.
