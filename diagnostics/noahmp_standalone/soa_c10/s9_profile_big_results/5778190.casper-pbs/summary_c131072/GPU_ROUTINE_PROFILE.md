# SoA stage-4 routine profile (131072 columns)

Representative run: `raw_c8192_r3.tsv`; exact GPU comparison: 4/4 pass; WRF dispatch: disabled.

The additive column is `exclusive_thread_cycles`: each routine's inclusive clock64 cycles minus all instrumented child-call cycles. It sums exactly to the root thread-cycle count for this instrumented execution. Inclusive percentages overlap by construction. These are SIMT thread cycles, not additive wall-clock seconds.

Profile-to-base kernel wall-time ratio: 1.041–1.067x (median 1.052x). This is a run-variability/compiler-perturbation check, not a measured profiler-overhead fraction; a ratio below one cannot mean negative overhead.

The record operation after each child call is included in its parent's exclusive interval, and clock64 intervals include scheduler stalls. Therefore this is an exact additive decomposition of the instrumented execution, not an exact wall-time decomposition of the uninstrumented binary.

| rank | routine | exclusive % | inclusive % | calls |
|---:|---|---:|---:|---:|
| 1 | `watermain` | 63.627 | 65.200 | 1310720 |
| 2 | `soilwatertranspiration` | 15.746 | 15.746 | 1310720 |
| 3 | `energyvarinitdefault` | 4.141 | 4.141 | 1310720 |
| 4 | `watervarinitdefault` | 3.556 | 3.556 | 1310720 |
| 5 | `biochemvarinitdefault` | 2.209 | 2.209 | 1310720 |
| 6 | `surfaceenergyfluxvegetated` | 1.170 | 1.886 | 983040 |
| 7 | `energymain` | 1.031 | 20.669 | 1310720 |
| 8 | `energyvarintransfer` | 0.687 | 0.687 | 1310720 |
| 9 | `watervarintransfer` | 0.645 | 0.645 | 1310720 |
| 10 | `noahmpc6drivercolumn` | 0.595 | 100.000 | 1310720 |
| 11 | `energyvarouttransfer` | 0.467 | 0.467 | 1310720 |
| 12 | `watervarouttransfer` | 0.399 | 0.399 | 1310720 |
| 13 | `soilwatermain` | 0.351 | 0.997 | 1310720 |
| 14 | `resistanceabovecanopymost` | 0.346 | 0.346 | 11932091 |
| 15 | `soilsnowwaterphasechange` | 0.328 | 0.391 | 1310720 |
| 16 | `forcingvarinitdefault` | 0.319 | 0.319 | 1310720 |
| 17 | `snowwatermain` | 0.263 | 0.512 | 1310720 |
| 18 | `surfaceenergyfluxbareground` | 0.254 | 0.454 | 1310720 |
| 19 | `soilwaterdiffusionrichards` | 0.247 | 0.436 | 3932160 |
| 20 | `biochemvarintransfer` | 0.234 | 0.234 | 1310720 |

Exclusive sum check: 34373535574784 / 34373535574784 thread cycles; negative exclusive rows: 0.
