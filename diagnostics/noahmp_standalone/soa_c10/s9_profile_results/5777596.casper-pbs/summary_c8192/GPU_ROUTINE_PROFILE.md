# Noah-MP SoA stage-4 GPU routine profile (8192 columns)

Representative run: `raw_c8192_r3.tsv`; exact GPU comparison: 4/4 pass; WRF dispatch: disabled.

The additive column is `exclusive_thread_cycles`: each routine's inclusive clock64 cycles minus all instrumented child-call cycles. It sums exactly to the root thread-cycle count for this instrumented execution. Inclusive percentages overlap by construction. These are SIMT thread cycles, not additive wall-clock seconds.

Profile-to-base kernel wall-time ratio: 0.775–0.804x (median 0.778x). This is a run-variability/compiler-perturbation check, not a measured profiler-overhead fraction; a ratio below one cannot mean negative overhead.

The record operation after each child call is included in its parent's exclusive interval, and clock64 intervals include scheduler stalls. Therefore this is an exact additive decomposition of the instrumented execution, not an exact wall-time decomposition of the uninstrumented binary.

| rank | routine | exclusive % | inclusive % | calls |
|---:|---|---:|---:|---:|
| 1 | `watermain` | 66.832 | 68.211 | 81920 |
| 2 | `watervarinitdefault` | 5.298 | 5.298 | 81920 |
| 3 | `energyvarintransfer` | 4.813 | 4.813 | 81920 |
| 4 | `energyvarinitdefault` | 4.489 | 4.489 | 81920 |
| 5 | `soilwatertranspiration` | 3.002 | 3.002 | 81920 |
| 6 | `noahmpc6drivercolumn` | 2.545 | 100.000 | 81920 |
| 7 | `biochemvarinitdefault` | 2.242 | 2.242 | 81920 |
| 8 | `forcingvarintransfer` | 1.855 | 1.855 | 81920 |
| 9 | `surfaceenergyfluxvegetated` | 1.061 | 1.711 | 61440 |
| 10 | `energymain` | 1.018 | 7.930 | 81920 |
| 11 | `watervarintransfer` | 0.647 | 0.647 | 81920 |
| 12 | `energyvarouttransfer` | 0.442 | 0.442 | 81920 |
| 13 | `watervarouttransfer` | 0.334 | 0.334 | 81920 |
| 14 | `resistanceabovecanopymost` | 0.311 | 0.311 | 745633 |
| 15 | `soilsnowwaterphasechange` | 0.310 | 0.368 | 81920 |
| 16 | `soilwatermain` | 0.277 | 0.776 | 81920 |
| 17 | `snowwatermain` | 0.275 | 0.534 | 81920 |
| 18 | `surfaceenergyfluxbareground` | 0.253 | 0.474 | 81920 |
| 19 | `surfacealbedo` | 0.232 | 0.530 | 81920 |
| 20 | `canopyradiationtwostream` | 0.224 | 0.224 | 327680 |

Exclusive sum check: 1374744987296 / 1374744987296 thread cycles; negative exclusive rows: 0.
