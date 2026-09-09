Recorded before W8 submission. Source: `PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md` §§1.7, W4, W8 and baseline job 5649134.

| Quantity | Recorded prediction / reference |
| --- | --- |
| WRF step budget | 2.934040 s; measured historically on casper25 |
| Noah-MP driver column loop | 2.456105 s, 83.71% of the step |
| 5× column-loop acceleration | 3.03× WRF step acceleration |
| 10× column-loop acceleration | 4.06×; new step about 0.723 s |
| 20× column-loop acceleration | 4.88× WRF step acceleration |
| Infinite column-loop acceleration | 6.14× ceiling |
| Input mapping at the 10× scenario | 0.171 s, 23.6% of the new step |
| Standalone GPU | 1.003 us/column-step, 131,072 columns, one V100 |
| WRF prediction from that standalone rate | Not derivable while the 2.84× in-WRF factor is unexplained |
| Host-only side effect | About 1.5× on the converted host Noah-MP path from removal of 160 runtime allocations |
| Standalone four-GPU scaling reference | 98.5% of linear; a single four-GPU WRF configuration cannot test scaling |

The old host cost is 61.71 us/column-step, versus 8.169 us standalone; build and tree explain 2.66× of the 7.55× ratio, leaving 2.84×. The new G rate must be reported with its actual measured timing boundary. Whole-step time divided by columns includes the atmosphere and host wrapper and cannot be called the isolated Noah-MP driver rate.

H is the G3-exercised native pre-port P0 executable. G is the G3-exercised exact G2 relink. G2 and G3 exact controls PASS. The G3 numerical envelope remains open: 13 fields exceed the recorded G1 envelope; matched WRF-side numerical controls are a separate task. This timing campaign cannot establish additional correctness.

Protocol: one allocation, four MPI ranks and four V100 32GB GPUs, 2×2 decomposition, 400×400×100 WRF dimensions (399×399 physical land columns), 120 one-second model steps per run, discard steps 1–3, sequence H G G H H G G H. Only run duration and matching history cadence change from the G3 exercise fixture. Hashes must match G3 before every model run. Refuse casper25 and any allocation with other distinct PBS job IDs; observe before, during and after each run. Use `../gpu_bind_pbs.sh` and verify four distinct CUDA GPU UUIDs.

Statistics are fixed before measurement: each run median uses its 117 scored `Timing for main` records, as in the baseline analyzer. Arm median is the median of four run medians. Arm floor–max is the minimum–maximum run median; repeat span is maximum minus minimum. The comparison repeat floor is the larger H/G span in seconds. An absolute arm-median difference at or below that floor is **below the repeat floor**. Both gains and regressions are retained. Report scored-step minima/maxima separately so they are not confused with run-median ranges.

Neither pinned executable contains the Noah-MP profiler tags. Supplementary observation of the unchanged G executable may quantify its synchronous OpenACC interval. It is separate from the eight unobserved timing runs. A complete driver attribution requires a profiler boundary around the host dispatcher, with observation invariance checked; it must not be inferred from the whole-step number or substituted into the primary hash-pinned campaign.
