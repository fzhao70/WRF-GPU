# 02_profile: nsys of the busiest-land rank and an ocean rank (2026-10-04)

Binary cdec3cf4, arm namelists with run_minutes=10, unquilted, arm layouts; traced ranks via `rank_nsys.sh`
(CUDA/OpenACC trace, CPU sampling, UM faults). Jobs 7705715 (1 km 8 A100 4x2, ranks 4 and 1; 75 steps) and
7705714 (5 km 4 A100 2x2, ranks 2 and 1). Per-kernel sums: `runs/<job>/{coast,ocean}/traces/stats_rank*_cuda_gpu_kern_sum.csv`.

GPU kernel time, coast minus ocean, per step (1 km, 75 steps):

| rank (land columns) | all kernels | Noah-MP column kernel `noahmpgpurun_2043` | output map `noahmpwrfmain_802` | everything else |
|---|---:|---:|---:|---:|
| 4 (120,852) | +146.7 ms | +118.9 ms (median 116.6) | +26.5 ms (27.3 vs 0.8) | +1.3 ms |
| 1 (6) | +29.4 ms | +1.7 ms | +26.8 ms | +0.9 ms |

- The weather of the coastal case adds about 1 ms/step of GPU kernel time (WSM6, radiation, sfclay). The "different weather"
  hypothesis of section 5 item 4 is closed: the penalty is Noah-MP.
- The output-map kernel costs ~27 ms/step on every rank that has any land (6 columns or 120k): it faults back the pages that
  `NoahmpGpuUpdateRequiredOutputs` just prefetched to the host. This tile-size cost is why the busiest-rank fit over-predicted
  the strip layouts (01_decomp) and is the fixed part of the fit. Removed by the 03_percol_cost v2 driver (bit 1).
- 5 km rank 2 (14,949 land columns): Noah-MP kernel +430.7 ms and output map +98.5 ms over the run; rank 1 (43 columns):
  output map +98.7 ms, same as rank 2.
- The first-step `NoahmpGpuInitializeColumnConfig` kernel is a one-time 41 ms (1 km rank 4).
