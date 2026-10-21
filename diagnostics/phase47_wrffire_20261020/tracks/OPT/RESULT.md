# Phase 47 OPT: FIX47A (fire NaN flag, boundary/interp kernel fusion) + FIX47B (open-BC advection on GPU) (2026-10-21)

Build 7891199: `bin/wrf.exe` sha256 603f6f10e878... PORT = 961082aa. Tests: 7891201 (`infra/test_opt.pbs`, hill_simple,
runs/7891201), 7891202 (`infra/big_opt.pbs`, hill_big 403x403x51, fire 1612^2, 4 A100, tracks/OPT/runs/7891202),
7891203 (`infra/conus.pbs` + `infra/arms_prod_opt.txt`, CONUS 6 km production config 2 h, 8 A100, runs/7891203).

Identity (wrfout md5 sets, all frames):

| arm | PORT | OPT | |
|---|---|---|---|
| hill_simple fire on, 1 GPU | ceb9ba65c00e | ceb9ba65c00e | byte identical |
| hill_simple fire on, 4 GPU | 2c9c25492b38 | 2c9c25492b38 | byte identical |
| hill_simple fire off, 1 GPU | 12f8e1827e07 | 12f8e1827e07 | byte identical |
| hill_simple fire off, 4 GPU | 560b02a2aff2 | 560b02a2aff2 | byte identical |
| CONUS production config (shared advection file) | c9868fe88826 | c9868fe88826 | byte identical |
| OPT repeats (fire on 1/4 GPU, fire off 1 GPU) | | | byte identical |

Timing (mean s/step):

| case | PORT | OPT | speedup |
|---|---:|---:|---:|
| hill_simple fire on, 1 GPU | 0.17073 | 0.03856 | 4.43x |
| hill_simple fire off, 1 GPU | 0.16999 | 0.03517 | 4.83x |
| hill_simple fire on, 4 GPU | 0.10149 | 0.03778 | 2.69x |
| hill_big fire on, 4 GPU (a/b) | 0.42255 / 0.42056 | 0.07310 / 0.07309 | 5.77x |
| hill_big fire off, 4 GPU (a/b) | 0.41783 / 0.41878 | 0.07081 / 0.07094 | 5.90x |
| CONUS production | 0.27161 | 0.27193 | unchanged |

Fire cost per step with OPT: hill_big +2.2 ms (3.1% of 70.9 ms); hill_simple 1 GPU +3.4 ms.
The open-BC advection fix (FIX47B) is production code: it removes the host fallback for every open-BC (ideal) case.
