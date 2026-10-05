# C_combined: T1 + T2 + T3 + T4 on d87a3cd0 (2026-10-04)

Tree: base/tree (d87a3cd0) + whole-file copies, each checked equal to its track patch applied to base (`SOURCE`):
T1 v2 (WSM6 async + persistent scratch), T2 inc2 (RK-stage batches, async advection, gated waits, present-region removal,
zero_tend2d on device), T3 (q_ref2m zeroing only for CLM; its zero_tend2d change is the same code as T2's), T4 variant D
(RRTMG SW data movement). Build 7712245 -> wrf.exe **80ff9c9d**. Not installed, not committed.

## Identity (all PASS; `cmp_identity.txt`)

| check | job | result |
|---|---|---|
| 5 km gate: ocean C vs base, coast C vs base, coast repeat (4 frames) | 7712246 | byte identical |
| 1 km 8 A100, history at 20 min: ocean/coast C vs base and C repeats (2 frames) | 7712248 | byte identical |
| 5 km 7-day vs COMB2 reference | 7712249 | 43/43 byte identical |

## Timing (mean s/step, 20-min window, first 3 steps dropped; A = d87a3cd0, B = T2 inc2 alone, C = combined; A B C C B A)

| case | job | A | B | C | C vs A | C vs CPU |
|---|---|---:|---:|---:|---:|---:|
| 1 km 8 A100 ocean | 7712247 | 0.21799 | 0.20718 | **0.20061** | -17.4 ms (-7.97%) | **1.98x** (0.39676) |
| 1 km 8 A100 coast | 7712247 | 0.22531 | 0.21463 | **0.20813** | -17.2 ms (-7.63%) | **1.97x** (0.41093) |
| 1 km 4 A100 ocean | 7712250 | 0.38714 | 0.37317 | 0.36551 | -5.59% | 1.09x |
| 1 km 4 A100 coast | 7712250 | 0.40063 | 0.38652 | 0.37838 | -5.56% | 1.09x |
| 2.5 km 4 A100 ocean | 7712251 | 0.14156 | 0.13470 | 0.13024 | -8.00% | 3.32x (0.43278) |
| 2.5 km 4 A100 coast | 7712251 | 0.14624 | 0.13999 | 0.13518 | -7.57% | 3.24x (0.43847) |
| 5 km 4 A100 ocean | 7712252 | 0.07218 | 0.06741 | 0.06410 | -11.2% | 3.34x (0.2143) |
| 5 km 4 A100 coast | 7712252 | 0.07580 | 0.07054 | 0.06662 | -12.1% | 3.22x (0.21466) |

C repeats agree within 0.3%. 1 km 8 A100 radiation step 1.552 -> 1.327 s; ordinary step 0.1902 -> 0.1771 s.
Sum of the single-track gains at 1 km 8 A100 ocean, zero_tend2d counted once (T3 -8.03, T1 -4.28, T4 -2.98, T2 without
zero_tend2d ~-4.3): ~-19.6 ms; combined measured -17.4 ms.

Open: combine with the final Noah-MP state before install; T2's batching is guarded to the audited configuration only.
