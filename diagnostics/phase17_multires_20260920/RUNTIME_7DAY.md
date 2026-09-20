# Phase 17 — what a full 7-day run costs, and how to run one

**Every number in this file is an extrapolation.** Nothing at 2.5 km or 1 km has been run on any
hardware. The arithmetic is shown so the estimate can be corrected from the first segment that
completes rather than believed.

## The two measured anchors

Both from **one job**, `7545578.desched1` (commit `287158b24`, arm A5), 4 x A100, 250x250x60,
`radt=5`, `dt=40`:

| quantity | value |
| --- | ---: |
| 8-step cycle mean | 0.3171 s/step |
| incremental cost of a radiation call | 1.2864 s |
| -> ordinary step, radiation on | **0.1563 s** |

The ordinary step is derived, not measured directly: `(8 x 0.3171 - 1.2864) / 8`. It agrees to
4% with the independently measured radiation-off step of 0.16269 s from phase 16, which is the
only cross-check available.

Multi-GPU scaling uses the measured 5 km ratios: 1->4 is **2.576x**, 2->4 is **1.376x**
(`diagnostics/phase16_async_overlap_20260919/STAGE4_RESULTS.md`).

## The extrapolation, stated as assumptions

1. **Cost per step scales with cell count**: 2.5 km is 4x and 1 km is 16x the 250x250 case.
2. **Radiation cost per call scales with cell count** likewise.
3. **Scaling efficiency does not change with domain size** — the 5 km 1->4 and 2->4 ratios are
   reused at every resolution.
4. **dt is the fixed 8.0 s/km value** (40 / 20 / 8 s), so 7 days is 15,120 / 30,240 / 75,600
   steps. The production namelist runs the ADAPTIVE stepper, so the real count will differ.
5. Radiation fires 2,016 times in 7 days at `radt=5` min, at every resolution.

**Assumption 3 is the one most likely to be wrong, and wrong in the project's favour.** At
250x250 on four GPUs each rank owns 125x125 columns, which is small enough that the sublinear
2->4 scaling may be a surface-to-volume artifact. If it is, the 2- and 1-GPU columns below are
pessimistic at 1 km. **Assumption 1 may also be conservative**: 15,625 columns per rank does not
fill an A100, so 4x the cells may cost less than 4x. Measuring a single 2.5 km arm settles both.

## Estimated wall-clock for 7 simulated days

| resolution | grid | steps | 4 x A100 | 2 x A100 | 1 x A100 |
| --- | --- | ---: | ---: | ---: | ---: |
| 5 km | 250x250x60 | 15,120 | **1.4 h** | 1.9 h | 3.5 h |
| 2.5 km | 500x500x60 | 30,240 | **8.1 h** | 11.2 h | 21.0 h |
| 1 km | 1000x1000x60 | 75,600 | **64.0 h** (2.7 d) | 88.1 h (3.7 d) | 165.0 h (6.9 d) |

Phase 16's async port (-7.46% on the ordinary step) is **not** in these numbers; the anchor job
predates it. Including it would take roughly 5-6% off every cell, which is inside the error of
the extrapolation and is not worth claiming.

## Two things that bound the run harder than the arithmetic

**The queue.** NCAR's documented Derecho walltime ceiling is 12 h, and PBS here does not publish
`resources_max.walltime`, so 12 h is the working assumption. Six of the nine arms exceed it, so
every arm runs as a **chain of restart segments** — `run_7day.pbs` writes a restart at the end of
each segment and resubmits itself. Segment lengths are sized for about 4-5 h of wall clock, or
half the assumed ceiling, so that an estimate that is 2x optimistic still fits:

| resolution | GPUs | simulated hours per segment | segments | est. h/segment | walltime requested |
| --- | ---: | ---: | ---: | ---: | --- |
| 5 km | 4 | 168 | 1 | 1.4 | 03:00:00 |
| 5 km | 2 | 168 | 1 | 1.9 | 04:00:00 |
| 5 km | 1 | 168 | 1 | 3.5 | 07:30:00 |
| 2.5 km | 4 | 84 | 2 | 4.1 | 08:30:00 |
| 2.5 km | 2 | 56 | 3 | 3.7 | 07:30:00 |
| 2.5 km | 1 | 28 | 6 | 3.5 | 07:00:00 |
| 1 km | 4 | 14 | 12 | 5.3 | 11:00:00 |
| 1 km | 2 | 8 | 21 | 4.2 | 08:30:00 |
| 1 km | 1 | 4 | 42 | 3.9 | 08:00:00 |

**The disk.** A `wrfout` frame is **356.3 MB measured** at 250x250x60 (job 7499011's file is
712,612,772 bytes for 2 frames). Hourly history for 7 days is 169 frames:

| resolution | per frame | per 7-day run |
| --- | ---: | ---: |
| 5 km | 0.36 GB | **60 GB** |
| 2.5 km | 1.43 GB | **241 GB** |
| 1 km | 5.70 GB | **963 GB** |

plus one restart file per segment, each of the same order as a history frame. Scratch had 11 TB
free on 2026-09-20. **Run one resolution's 7-day production at a time.**

These are wrfout only. Streams 13, 14 and 22 are all off, so nothing else is written; the
356.3 MB/frame anchor was measured on exactly this field set.

**The 20-minute timing runs now write nothing inside their window.** With `history_interval=60`
matching the reference, a 20-minute run writes history and `wrf2d` at t=0 only, which is before
the first timed step. That makes the timing cleaner, but it also means the quilting rank is idle
throughout and the phase-13 5 km numbers (1.15545 s/step on 4xV100 job 5950438, 1.00787 on
4xA100 job 7499011) are NOT comparable — those were taken with `history_interval=20`, which put
one write inside the window.

## The 1 km 1-GPU arm is the one that may not behave

1000x1000x60 is 60 M cells on one 40 GB A100 under `-gpu=mem:managed`. Exceeding the card does
not fail, it migrates, so the arm gets slower rather than stopping — the failure mode easiest to
misread as a port problem. The 2.576x in the table is a **floor**, not an estimate, and 6.9 days
across 42 segments is the optimistic reading. Record `nvidia-smi` memory from the first segment
before deciding whether to run the remaining 41.

## Running one

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_2.5km_derecho_4a100
qsub run_7day.pbs            # segment 0; each segment resubmits the next
```

The chain state is `chain/state.txt` (one line, `segment=N`) and `chain/history.txt` records each
segment's wall clock. All segments share `runs/7day/`. To restart a chain from the beginning,
delete `chain/state.txt` and `runs/7day/`. If a segment fails the chain stops with the previous
segment's restart intact; shorten the segment and resume rather than raising walltime past the
queue ceiling.

**The first segment is the measurement that replaces this file.** It prints the mean dt the
adaptive stepper chose and the mean s/step. Multiply out and compare against the table above
before committing to the rest of the chain.

## Production and timing are different runs

`namelist.input` is the timing configuration: 20 simulated minutes, **fixed** dt, no chaining,
one job per arm, which is what the phase-17 scaling comparison is built from.
`namelist.input.7day` is the production configuration: 7 days, **adaptive** dt, hourly history,
chained. Do not read a scaling number off a 7-day job — with adaptive stepping the arms do not
even take the same number of steps.

Both files inherit a harmless duplication from the source namelist: `dx` and `dy` are each
assigned twice, with the same value for domain 1 both times.
