# 01_decomp: strip layout A/B (2026-10-03)

Runner `ab.pbs`; binary cdec3cf4 for both cases; arm namelists (20 simulated minutes, adaptive dt), only nproc_x/nproc_y
changed; palindrome L1 L2 L2 L1 per case; mean s/step with the first 3 steps dropped. Per-pass lines: `runs/<job>/results.txt`.
Repeat spread across the palindrome: <= 0.8% (2.5 km coast 4x1), otherwise <= 0.3%.

| case (4 A100, unquilted) | job | coast 2x2 -> 4x1 | ocean 2x2 -> 4x1 | land penalty 2x2 -> 4x1 | fit prediction for 4x1 |
|---|---|---|---|---|---:|
| 1 km | 7705333 | 0.69772 -> 0.61689 (**-11.6%**) | 0.38791 -> 0.39211 (+1.1%) | 309.8 -> 224.8 ms | 186 ms |
| 2.5 km | 7705334 | 0.23687 -> 0.22259 (**-6.0%**) | 0.14195 -> 0.14211 (+0.1%) | 94.9 -> 80.5 ms | 70 ms |
| 5 km | 7705335 | 0.11338 -> 0.10535 (**-7.1%**) | 0.07250 -> 0.07152 (-1.4%) | 40.9 -> 33.8 ms | 34 ms |

- Strips help the coastal case at every resolution and cost the ocean case at most +1.1%.
- The busiest-rank fit (PHASE22.md section 10) predicts the 5 km gain exactly but over-predicts it at 2.5 km (+10 ms)
  and 1 km (+39 ms): part of the penalty does not follow the busiest rank's land count. Not explained yet.
- 1 km 8 A100 (job 7705332, quilted as the arm): 4x2 coast 0.38826 / ocean 0.21811 s (repeats within 0.03%), consistent
  with section 4. Both 8x1 passes aborted at start: with quilting, `nio_tasks_per_group` (2) must not exceed nproc_y (1);
  rank 9 fails in `MPI_Comm_size(MPI_COMM_NULL)`. Rerun unquilted for both layouts: job 7705606 (`NOQUILT=1`):

| case (8 A100, 2 nodes, unquilted) | job | coast 4x2 -> 8x1 | ocean 4x2 -> 8x1 | land penalty 4x2 -> 8x1 | fit prediction for 8x1 |
|---|---|---|---|---|---:|
| 1 km | 7705606 | 0.38855 -> 0.34910 (**-10.2%**) | 0.21835 -> 0.22206 (+1.7%) | 170.2 -> 127.0 ms | 110 ms |

8x1 makes the coastal 1 km 8 A100 case 1.18x the 8-node CPU (0.41093 s) instead of 1.06x; same over-prediction pattern (+17 ms).

## Strips on top of the 03 v2 driver (b1b8a059), job 7705772

| case (8 A100, unquilted, coast only) | 4x2 | 8x1 | change |
|---|---:|---:|---:|
| 1 km | 0.33384 | 0.29452 | **-11.8%** |

vs cdec3cf4 4x2 (0.38855): -24.2%; 1.40x the 8-node CPU (0.41093 s). Repeats within 0.05%.

## Strips on the combined binary d87a3cd0 (jobs 7708684, 7708685)

| case | coast | ocean |
|---|---|---|
| 1 km 8 A100 unquilted, 4x2 -> 8x1 | 0.22522 -> 0.22515 (0.0%) | 0.21768 -> 0.22048 (+1.3%) |
| 1 km 4 A100, 2x2 -> 4x1 | 0.40028 -> 0.39949 (-0.2%) | 0.38760 -> 0.39178 (+1.1%) |

With the land penalty removed (06_combined), strips no longer help the coastal case and still cost the ocean case ~1%:
keep the square layouts.
