# Phase 13 real case on Derecho A100 — results

All four arms run the same case (250x250x60, specified BC, all-water), the same timing namelist
(20 simulated minutes, **fixed** `time_step=40` s = 30 steps, adaptive stepping off), and the
same statistic: mean over the steady window with the first 3 steps dropped. The A100 arms all
run one binary, sha256 `9c35494ef1508429…`, built once from a byte copy of the Casper V100
private tree at commit `0f8242fcc` with only the target flags changed
(`-tp=zen3`, `-gpu=cuda12.9,cc80,lineinfo,mem:managed`).

"Ordinary" and "radiation" split the 27-step window at the midpoint of its range; `radt=5` min
at `dt=40` s puts 3 radiation calls in the window and 24 ordinary steps, in every arm.

| Arm | Node | mean s/step | ordinary (24) | radiation (3) |
| --- | --- | --- | --- | --- |
| 4 x V100 32 GB (Casper, job 5950438) | casper24 | 1.15545 | 0.57728 | 5.78087 |
| 1 x A100 40 GB (Derecho, job 7499013) | deg0055 | 3.05758 | 1.32802 | 16.89402 |
| 2 x A100 40 GB (Derecho, job 7499012) | deg0040 | 1.67241 | 0.79881 | 8.66120 |
| 4 x A100 40 GB (Derecho, job 7499011) | deg0034 | **1.00787** | 0.56887 | 4.51990 |

## A100 vs V100 at equal GPU count

| | speedup |
| --- | --- |
| mean | 1.1464x |
| ordinary steps | **1.0148x** |
| radiation steps | 1.2790x |

**The A100 does not fix this case.** On ordinary steps it is 1.5% faster than a V100, which is
inside run-to-run noise. An A100 has roughly 2x the memory bandwidth and 2.5x the FP32 throughput
of a V100, so a 1.5% gain says the ordinary step is limited by neither: it is spending its time
on kernel-launch latency and managed-memory migration, which a faster device does not shorten.
The whole of the 14.6% gain in the mean comes from the 3 radiation steps, which are genuinely
compute-bound and do pick up 1.28x.

So the hypothesis that the Casper V100 hardware explained this case's poor GPU showing is
**refuted**. The measurement was not a Casper artifact.

## A100 scaling

| | 1 -> 2 | 2 -> 4 | 1 -> 4 |
| --- | --- | --- | --- |
| mean | 1.828x | 1.659x | 3.034x |
| ordinary steps | 1.663x | **1.404x** | 2.335x (58% eff.) |
| radiation steps | 1.951x | 1.916x | **3.738x (93% eff.)** |

Radiation scales almost ideally and simply wants more GPUs. The ordinary dycore+physics step
scales at 83% from 1->2 and only 70% from 2->4, and it is that curve, not radiation, that decides
the case: at 4 GPUs radiation is 3 steps of the 27 and ordinary work is the other 24.

## Against the CPU

Measured CPU arms, same case and same statistic, from job 5956863 (Casper `crhtc83`, AMD EPYC
9554 Genoa, 64 cores; CPU-only nvfortran build `cpu_tree_head`, sha256 `6a218366…`, **no** `-acc`,
no quilting rank). Those runs used 16 simulated minutes (24 steps, 21-step window, 2 radiation
calls) rather than the GPU arms' 20 minutes (30 steps, 27-step window, 3 radiation calls); the
per-step statistic is identical, only the sample size differs.

| Arm | mean s/step | ordinary | radiation | vs 4xA100 (mean) |
| --- | --- | --- | --- | --- |
| CPU, 32 ranks | **0.41623** | 0.28032 | 1.70738 | **2.42x faster** |
| CPU, 16 ranks | 0.83258 | 0.56233 | 3.39994 | 1.21x faster |
| **4 x A100** | **1.00787** | 0.56887 | 4.51990 | — |
| CPU, 8 ranks | 1.61329 | 1.07727 | 6.70552 | 1.60x slower |
| CPU, 4 ranks | 2.41515 | 1.33966 | 12.63230 | 2.40x slower |

Four A100s land between 8 and 16 CPU cores. The CPU arm scales nearly linearly across this range
(32->16 is 2.00x, 16->8 is 1.94x), so interpolating on rank count puts **4 x A100 ~= 13 CPU
cores** of one Genoa node. Half a CPU socket beats the whole 4-GPU node.

The ordinary/radiation split shows the two parts lose to the CPU by the same margin, so neither
is the sole culprit:

| vs 4 x A100 | ordinary | radiation |
| --- | --- | --- |
| CPU 16 ranks | 1.01x slower than the GPU | 1.33x faster than the GPU |
| CPU 32 ranks | 2.03x faster than the GPU | 2.65x faster than the GPU |

Against 32 CPU ranks the GPU loses by 2.03x on ordinary steps and 2.65x on radiation. Against 16
ranks it draws on ordinary steps (1.01x, a tie) and still loses radiation by 1.33x. So porting
more physics does not close this gap; the deficit is spread across the whole step.

An older Derecho CPU figure of **0.2490 s/step** on 128 cray-mpich ranks (`dec0855`) appears in
the header comment of `phase13_real_case_1/hw_compare/cpu_casper.pbs`. It is consistent with the
curve above but its job log is not on this filesystem and it used a different MPI and binary, so
it is quoted, not verified. Against it, 4 x A100 is 4.05x slower.

### Provenance caveats on the CPU comparison

- The CPU node is Casper `crhtc83` (EPYC 9554, Genoa), **not** a Derecho node (EPYC 7763, Milan).
  The A100 host is Milan. So this is not a same-machine comparison.
- The CPU binary is a separate CPU-only build from 2026-08-24, not the GPU binary with the
  accelerator disabled.
- The CPU runs stopped at 32 ranks; a 64-rank point on the same node was not taken.

A matched Derecho CPU arm (same namelist, same node type as the A100 host, nvhpc no-`-acc`
build) would remove all three caveats in one short job. It has not been run.

## What this does and does not establish

Establishes: at equal GPU count the A100 buys essentially nothing on the ordinary step of this
real case; the port's ordinary-step cost does not scale well past 2 GPUs; radiation does.

Does not establish: where the ordinary-step time actually goes. Nothing here profiles a kernel.
The launch-latency / managed-memory reading is an inference from two independent facts (no gain
from a 2x-bandwidth device, and sublinear scaling), not a measurement. `nsys` on one of these
arms would settle it.
