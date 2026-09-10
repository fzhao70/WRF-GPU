Layout alone reproduced 0.262803% of the unexplained gap: M = median(s3)/median(s1) = 1.004825059, and (M-1)/(2.836-1) = 0.002628028. The tile-shape multiplier s2/s1 is 1.003990104; the k-extent multiplier s3/s2 is 1.000831637. These compare the same 40,000 column ordinals, warm forcing, 30 steps, and binary, with only allocation geometry differing.

Node: `casper36`. PBS job: `5871544.casper-pbs`. Binary SHA-256: `b22fa5d40deb6e3105ff444c7e86d5b7a8d84d5a6ad293f983dd47620ea0726e`.

All three gates used warm, 4,096 columns and 5 steps; CSV format was unchanged. Exact `cmp` stdout/stderr and exit statuses:

- G-COPY: empty output (zero bytes); exit status 0.
- G-FLAT: empty output (zero bytes); exit status 0.
- G-LAYOUT: empty output (zero bytes); exit status 0.

| Arm | Columns | Steps | Median us/col-step | Min | Max | Spread (max-min) |
|---|---:|---:|---:|---:|---:|---:|
| s0_flat131072 | 131072 | 30 | 18.050618 | 17.985755 | 18.311259 | 0.325504 |
| s1_flat40000 | 40000 | 30 | 18.016533 | 17.857507 | 18.159192 | 0.301685 |
| s2_tile_k2 | 40000 | 30 | 18.088421 | 17.986443 | 18.233597 | 0.247154 |
| s3_tile_k100 | 40000 | 30 | 18.103464 | 17.877074 | 18.708805 | 0.831731 |

median(s0) = 18.050618 us/col-step versus the recorded arm-d2 anchor 21.761 us/col-step: ratio 0.829493954 (-17.051%). The anchor is warm, 131,072 columns, 30 steps, median of 3, job 5818403.

Raw runs (interleaved in the order shown; all 28 printed `NOAHMP_ORACLE_STATUS=PASS`):

| Arm | Repeat | Driver seconds | us/col-step |
|---|---:|---:|---:|
| s0_flat131072 | 1 | 7.1479664799999995E+001 | 18.178219 |
| s1_flat40000 | 1 | 2.1429008300000000E+001 | 17.857507 |
| s2_tile_k2 | 1 | 2.1583731600000000E+001 | 17.986443 |
| s3_tile_k100 | 1 | 2.2450566200000001E+001 | 18.708805 |
| s0_flat131072 | 2 | 7.2002798999999996E+001 | 18.311259 |
| s1_flat40000 | 2 | 2.1768362799999998E+001 | 18.140302 |
| s2_tile_k2 | 2 | 2.1782670599999999E+001 | 18.152226 |
| s3_tile_k100 | 2 | 2.1656591299999999E+001 | 18.047159 |
| s0_flat131072 | 3 | 7.0844694799999999E+001 | 18.016738 |
| s1_flat40000 | 3 | 2.1573337899999999E+001 | 17.977782 |
| s2_tile_k2 | 3 | 2.1706104799999999E+001 | 18.088421 |
| s3_tile_k100 | 3 | 2.1557195499999999E+001 | 17.964330 |
| s0_flat131072 | 4 | 7.0722864500000000E+001 | 17.985755 |
| s1_flat40000 | 4 | 2.1537365399999999E+001 | 17.947805 |
| s2_tile_k2 | 4 | 2.1680687200000001E+001 | 18.067239 |
| s3_tile_k100 | 4 | 2.1452489199999999E+001 | 17.877074 |
| s0_flat131072 | 5 | 7.1538293400000001E+001 | 18.193129 |
| s1_flat40000 | 5 | 2.1787787200000000E+001 | 18.156489 |
| s2_tile_k2 | 5 | 2.1749948700000001E+001 | 18.124957 |
| s3_tile_k100 | 5 | 2.1724156399999998E+001 | 18.103464 |
| s0_flat131072 | 6 | 7.0819950899999995E+001 | 18.010445 |
| s1_flat40000 | 6 | 2.1619839400000000E+001 | 18.016533 |
| s2_tile_k2 | 6 | 2.1880315800000002E+001 | 18.233597 |
| s3_tile_k100 | 6 | 2.1730260800000000E+001 | 18.108551 |
| s0_flat131072 | 7 | 7.0977917800000000E+001 | 18.050618 |
| s1_flat40000 | 7 | 2.1791030700000000E+001 | 18.159192 |
| s2_tile_k2 | 7 | 2.1593685099999998E+001 | 17.994738 |
| s3_tile_k100 | 7 | 2.1761678700000001E+001 | 18.134732 |

## Honest limits

The recorded run-to-run spread for this kind of measurement is 15–20%. Here, spread is (max-min)/median: s0_flat131072: 1.803%; s1_flat40000: 1.674%; s2_tile_k2: 1.366%; s3_tile_k100: 4.594%.

The following ranges divide the numerator minimum by the denominator maximum, and the numerator maximum by the denominator minimum. They describe the observed extrema, not confidence intervals:

| Multiplier | Median ratio | Observed extrema ratio range | Excludes 1 across observed extrema? |
|---|---:|---:|---|
| M = s3/s1 | 1.004825059 | 0.984464181–1.047671730 | No |
| s2/s1 | 1.003990104 | 0.990486953–1.021060587 | No |
| s3/s2 | 1.000831637 | 0.980446964–1.040161480 | No |

A multiplier survives the observed spread here only if its entire extrema range is on one side of 1. None of M, s2/s1, or s3/s2 survives the observed spread in this run. Relative to the historical 15–20% spread, the median departures from 1 are +0.483% (M), +0.399% (s2/s1), and +0.083% (s3/s2).

The timed region is the unchanged NoahmpDriverMain call; forcing updates, halo fills, checks, and CSV writes are outside it. Tiled allocations include halos: 44,944 horizontal cells versus 40,000 for s1, so s2/s1 includes that 12.36% allocation increase. Unused atmospheric levels beyond 1 and 2 are filled by copying the nearest of those levels. Post-step diagnostic checks cover the computed patch; the driver does not compute halo diagnostics.

Additional verification: k=100 and a shifted patch with negative indices each produced byte-identical CSVs to the flat gate; invalid count, containment, empty patch, vertical bounds, malformed integer, and missing-value cases were rejected.
