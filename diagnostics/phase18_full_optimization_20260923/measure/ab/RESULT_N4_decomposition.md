# N4: nproc_x = 1 does not pay — keep 2 x 2 (job 7582443, 5 km, 4xA100, S2 binary, 40 min)

| arm | ordinary step | radiation step | mean step | vs 2x2 (mean) |
|---|---:|---:|---:|---:|
| 2 x 2 (base) | 0.15268 | 1.32145 | 0.29621 | — |
| 1 x 4 | 0.17320 | 1.33893 | 0.31636 | **+6.80%** (23x noise floor) |
| 4 x 1 | 0.16438 | 1.32022 | 0.30632 | **+3.41%** (12x noise floor) |

Controls (same arm twice) bit identical in all three arms. AceCAST's "up to 15%" from
ACECAST_NPROC_X=1 does not transfer to this code at 250x250 on 4 GPUs. Closed.
