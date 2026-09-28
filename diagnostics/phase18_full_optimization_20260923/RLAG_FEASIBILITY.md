# R-LAG feasibility from the CPU controls (2026-09-23)

> **R-LAG STOPPED 2026-09-26** (project owner). The fit below passed with the GPUs idle; with them
> busy, host contention costs +28.3% on the GPU step, more than the 16–19% of radiation left on the
> critical path. See `PHASE18_LESSONS_AND_PLAN.md` §12.2.

RRTMG cost per radiation call = median radiation step - median ordinary step (radiation every 8th
step at dt = 40 s), 5 km, 128 CPU ranks, same namelist, 60 h (5400 steps) each:

| build | radiation step | ordinary step | RRTMG / call |
|---|---:|---:|---:|
| C1 pristine 4.8.0, ifort | 0.6337 s | 0.1535 s | 0.4803 s |
| C3 pristine 4.8.0, nvfortran | 0.6781 s | 0.1528 s | **0.5253 s** (1.094x ifort) |
| C2 our GPU-port source, nvfortran, CPU only | 1.4951 s | 0.1712 s | 1.3239 s (2.52x C3) |

**The host copy must be built from PRISTINE RRTMG source.** Our GPU-restructured RRTMG costs 2.52x
on the CPU; the compiler costs only 1.094x.

Projection to 60 host cores of a GPU node (linear core scaling assumed, not yet measured):

| | 5 km | 2.5 km |
|---|---:|---:|
| RRTMG per call on 60 cores | 0.5253 x 128/60 = 1.121 s | 0.73468 (ifort, 256 ranks) x 1.094 x 256/60 = 3.43 s |
| GPU window (8 resp. 15 ordinary steps, S2) | 8 x 0.14966 = 1.197 s | 15 x 0.41709 = 6.26 s |
| ratio | **0.94 (fits, 6% margin)** | **0.55 (fits)** |

Caveats: (1) the 5 km margin disappears if the non-radiation step gets >6% faster (N-track wins
shrink the window); (2) 60 cores on one socket running concurrently with the 4 GPU-driving ranks
is untested — the direct measurement is still a 60-rank run on a GPU node; (3) the 2.5 km number
reuses the 5 km compiler ratio.

## Direct measurement (job 7582629): C3 binary on 60 ranks of ONE GPU node, same 60 h window

RRTMG per call = 1.4339 - 0.3449 = **1.0890 s** (linear projection was 1.121 s; scaling 128 -> 60
ranks on one socket is slightly better than linear). Against the 5 km window of 1.197 s:
**ratio 0.91, fits with 9% margin**. GPUs were idle in this run; with R-LAG the 4 GPU-driving ranks
share the socket, which this does not measure.
