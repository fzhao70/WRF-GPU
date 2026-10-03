# combo: dynfuse2 + R4F (fixed RAD4) + RRTMG_LW_COLMAX 4096, 2026-10-02

Source: copy of dynfuse2 tree + rad4r/module_ra_rrtmg_sw.F.R4F + LW COLMAX 4096. Build 7689045, wrf.exe `faa3ab67`.
A/B vs production 42fe1a2e (7689046 1 node, 7689047 2 nodes), palindrome, 20-min windows, cmp of wrfout (t=0, end):

| case | P mean | combo mean | change | identity |
| --- | ---: | ---: | ---: | --- |
| 5 km, 4 A100 | 0.07359 | 0.07259 | -1.37% | 3/3 byte identical |
| 2.5 km, 4 A100 | 0.14914 | 0.14231 | -4.58% | 3/3 |
| 1 km, 4 A100 | 0.40907 | 0.38686 | -5.43% (-22.2 ms) | 3/3 |
| **1 km, 8 A100** | 0.22914 | **0.21849** | **-4.65% (-10.7 ms)** | 5/5 |

vs 8 CPU nodes (0.39676 s): 1 km 8 A100 **1.816x** (production 1.732x in this job); 1 km 4 A100 1.026x faster.
2.0x needs 0.1984 s: 20.1 ms/step left.
**7-day 5 km gate (job 7689048): 43/43 byte identical**, wall 1444 s.
