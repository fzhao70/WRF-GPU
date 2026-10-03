# dynfuse2: dynfuse + in-kernel vertical fluxes in advect_u / advect_v / advect_w (vert_order 3), 2026-10-02

Source: copy of the dynfuse tree (d3476d09). Edit by Codex to a written spec (one run), reviewed: each face value comes
out of an IF branch, expressions verbatim with k -> k+1, no data clauses. Patch `dynfuse2.patch` (relative to dynfuse).
Build 7688026, wrf.exe `1fc46fe3`. A/B palindrome P (42fe1a2e) D (dynfuse d3476d09) F F D P, 20-min windows,
cmp of wrfout (t=0 and end) vs p1_P.

| case | job | P mean | D mean | F mean | F vs D | F vs P | ordinary F vs D | identity |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 5 km, 4 A100 | 7688027 | 0.07378 | 0.07389 | 0.07397 | +0.11% (F spread 1.8%) | +0.26% | -0.09% | 5/5 byte identical |
| 2.5 km, 4 A100 | 7688027 | 0.14970 | 0.14555 | 0.14460 | -0.65% | -3.41% | -0.92% | 5/5 |
| 1 km, 4 A100 | 7688027 | 0.41018 | 0.39490 | 0.39241 | -0.63% | -4.33% | -0.76% | 5/5 |
| 1 km, 8 A100 | 7688028 | 0.22887 | 0.22185 | 0.22106 | -0.36% (-0.8 ms) | -3.41% | -0.63% | 5/5 |

1 km 8 A100 vs 8 CPU nodes (0.39676 s): 1.795x. The three kernels were ~2.9 ms/step in the trace; the realised gain is
~1.2 ms on the ordinary step.
7-day 5 km gate (job 7688311): **43/43 byte identical** to the COMB2 reference, wall 1459 s. PASS.
