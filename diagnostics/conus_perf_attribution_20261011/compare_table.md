| category | ocean WSM6 ms | ocean Thompson dry ms | CONUS ms | ocean WSM6 ns/cl | ocean Thom. dry ns/cl | CONUS ns/cl | CONUS/ocean | share of excess | Thompson config ns/cl | moist+case ns/cl |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| dynamics: acoustic small steps | 43.5 | 44.7 | 27.5 | 5.81 | 5.97 | 4.77 | 0.82 | -5% | +0.16 | -1.20 |
| dynamics: advection (excl. 1740) | 34.9 | 44.9 | 33.7 | 4.66 | 5.99 | 5.86 | 1.26 | 6% | +1.34 | -0.14 |
|   rk_update_scalar_1740 (writes scalar_old) | 0.7 | 16.5 | 7.6 | 0.10 | 2.20 | 1.33 | 13.94 | 6% | +2.11 | -0.88 |
| dynamics: diffusion | 16.1 | 18.5 | 14.8 | 2.15 | 2.47 | 2.57 | 1.20 | 2% | +0.32 | +0.10 |
| dynamics: other RK (excl. 2125) | 23.5 | 30.8 | 19.2 | 3.14 | 4.12 | 3.33 | 1.06 | 1% | +0.98 | -0.78 |
|   init_zero_tendency_2125 (scalar_tendf=0) | 0.1 | 29.6 | 6.3 | 0.01 | 3.96 | 1.09 | 99.35 | 5% | +3.95 | -2.87 |
| dynamics: lateral boundary | 2.7 | 2.9 | 2.4 | 0.36 | 0.38 | 0.41 | 1.14 | 0% | +0.02 | +0.03 |
| halo pack/unpack kernels | 3.9 | 4.4 | 3.2 | 0.53 | 0.58 | 0.55 | 1.05 | 0% | +0.06 | -0.03 |
| microphysics | 18.1 | 19.1 | 50.9 | 2.42 | 2.56 | 8.83 | 3.66 | 31% | +0.14 | +6.28 |
| PBL (YSU) | 7.4 | 7.6 | 5.8 | 0.99 | 1.01 | 1.00 | 1.01 | 0% | +0.02 | -0.01 |
| surface layer | 1.0 | 1.1 | 0.7 | 0.14 | 0.15 | 0.12 | 0.88 | -0% | +0.01 | -0.03 |
| LSM (Noah-MP) | 0.6 | 0.6 | 4.4 | 0.08 | 0.08 | 0.77 | 9.41 | 3% | -0.00 | +0.69 |
| surface driver + physics glue | 6.2 | 6.1 | 4.5 | 0.83 | 0.81 | 0.79 | 0.95 | -0% | -0.02 | -0.02 |
| memcpy/memset (GPU busy, no kernel) | 2.8 | 3.0 | 2.4 | 0.37 | 0.40 | 0.42 | 1.14 | 0% | +0.03 | +0.02 |
| GPU idle in MPI (halo wait + imbalance) | 12.6 | 18.6 | 57.8 | 1.68 | 2.48 | 10.02 | 5.95 | 41% | +0.80 | +7.54 |
| GPU idle, host work/launch/sync | 15.6 | 27.3 | 23.3 | 2.08 | 3.64 | 4.04 | 1.94 | 10% | +1.56 | +0.40 |
| TOTAL ordinary step | 189.6 | 275.5 | 264.6 | 25.33 | 36.81 | 45.91 | 1.81 | 100% | +11.47 | +9.10 |
