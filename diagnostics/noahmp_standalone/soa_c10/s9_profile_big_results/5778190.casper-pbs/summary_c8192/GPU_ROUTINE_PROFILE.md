# SoA stage-4 routine profile (8192 columns)

Representative run: `raw_c8192_r2.tsv`; exact GPU comparison: 4/4 pass; WRF dispatch: disabled.

The additive column is `exclusive_thread_cycles`: each routine's inclusive clock64 cycles minus all instrumented child-call cycles. It sums exactly to the root thread-cycle count for this instrumented execution. Inclusive percentages overlap by construction. These are SIMT thread cycles, not additive wall-clock seconds.

Profile-to-base kernel wall-time ratio: 0.806–0.825x (median 0.807x). This is a run-variability/compiler-perturbation check, not a measured profiler-overhead fraction; a ratio below one cannot mean negative overhead.

The record operation after each child call is included in its parent's exclusive interval, and clock64 intervals include scheduler stalls. Therefore this is an exact additive decomposition of the instrumented execution, not an exact wall-time decomposition of the uninstrumented binary.

| rank | routine | exclusive % | inclusive % | calls |
|---:|---|---:|---:|---:|
| 1 | `watermain` | 65.366 | 66.714 | 81920 |
| 2 | `watervarinitdefault` | 6.421 | 6.421 | 81920 |
| 3 | `energyvarinitdefault` | 5.532 | 5.532 | 81920 |
| 4 | `energyvarintransfer` | 4.095 | 4.095 | 81920 |
| 5 | `soilwatertranspiration` | 2.852 | 2.852 | 81920 |
| 6 | `biochemvarinitdefault` | 2.658 | 2.658 | 81920 |
| 7 | `noahmpc6drivercolumn` | 2.277 | 100.000 | 81920 |
| 8 | `forcingvarintransfer` | 2.007 | 2.007 | 81920 |
| 9 | `surfaceenergyfluxvegetated` | 1.025 | 1.653 | 61440 |
| 10 | `energymain` | 1.000 | 7.664 | 81920 |
| 11 | `watervarintransfer` | 0.661 | 0.661 | 81920 |
| 12 | `energyvarouttransfer` | 0.419 | 0.419 | 81920 |
| 13 | `watervarouttransfer` | 0.323 | 0.323 | 81920 |
| 14 | `soilsnowwaterphasechange` | 0.301 | 0.355 | 81920 |
| 15 | `resistanceabovecanopymost` | 0.299 | 0.299 | 745633 |
| 16 | `snowwatermain` | 0.271 | 0.525 | 81920 |
| 17 | `soilwatermain` | 0.270 | 0.755 | 81920 |
| 18 | `surfaceenergyfluxbareground` | 0.248 | 0.461 | 81920 |
| 19 | `forcingvarinitdefault` | 0.236 | 0.236 | 81920 |
| 20 | `surfacealbedo` | 0.230 | 0.524 | 81920 |

Exclusive sum check: 1424375059840 / 1424375059840 thread cycles; negative exclusive rows: 0.
