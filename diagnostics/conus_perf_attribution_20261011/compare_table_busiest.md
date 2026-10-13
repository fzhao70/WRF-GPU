| category | ocean WSM6 ms | ocean Thompson dry ms | CONUS ms | ocean WSM6 ns/cl | ocean Thom. dry ns/cl | CONUS ns/cl | CONUS/ocean | share of excess | Thompson config ns/cl | moist+case ns/cl |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| dynamics: acoustic small steps | 43.4 | 44.6 | 27.5 | 5.79 | 5.95 | 4.77 | 0.82 | -5% | +0.16 | -1.19 |
| dynamics: advection (excl. 1740) | 35.6 | 45.7 | 33.3 | 4.75 | 6.11 | 5.78 | 1.22 | 5% | +1.35 | -0.32 |
|   rk_update_scalar_1740 (writes scalar_old) | 0.7 | 17.1 | 12.5 | 0.10 | 2.28 | 2.18 | 22.84 | 10% | +2.19 | -0.10 |
| dynamics: diffusion | 16.0 | 18.5 | 14.8 | 2.14 | 2.47 | 2.56 | 1.20 | 2% | +0.33 | +0.10 |
| dynamics: other RK (excl. 2125) | 23.5 | 31.1 | 19.3 | 3.14 | 4.15 | 3.35 | 1.07 | 1% | +1.01 | -0.80 |
|   init_zero_tendency_2125 (scalar_tendf=0) | 0.1 | 31.5 | 21.7 | 0.01 | 4.21 | 3.77 | 343.89 | 18% | +4.20 | -0.44 |
| dynamics: lateral boundary | 3.9 | 4.1 | 1.9 | 0.52 | 0.54 | 0.32 | 0.62 | -1% | +0.02 | -0.22 |
| halo pack/unpack kernels | 3.4 | 3.9 | 3.6 | 0.46 | 0.53 | 0.62 | 1.35 | 1% | +0.07 | +0.09 |
| microphysics | 18.2 | 19.2 | 68.3 | 2.43 | 2.56 | 11.85 | 4.88 | 46% | +0.14 | +9.28 |
| PBL (YSU) | 7.4 | 7.6 | 5.8 | 0.99 | 1.01 | 1.00 | 1.01 | 0% | +0.02 | -0.01 |
| surface layer | 1.0 | 1.1 | 0.6 | 0.14 | 0.15 | 0.11 | 0.80 | -0% | +0.01 | -0.04 |
| LSM (Noah-MP) | 0.6 | 0.6 | 6.3 | 0.08 | 0.08 | 1.10 | 13.37 | 5% | +0.00 | +1.02 |
| surface driver + physics glue | 6.2 | 6.1 | 4.9 | 0.83 | 0.81 | 0.86 | 1.03 | 0% | -0.02 | +0.05 |
| memcpy/memset (GPU busy, no kernel) | 2.2 | 2.3 | 2.9 | 0.29 | 0.30 | 0.49 | 1.71 | 1% | +0.02 | +0.19 |
| GPU idle in MPI (halo wait + imbalance) | 10.7 | 14.3 | 18.4 | 1.43 | 1.92 | 3.20 | 2.23 | 9% | +0.48 | +1.28 |
| GPU idle, host work/launch/sync | 16.8 | 28.0 | 22.8 | 2.24 | 3.74 | 3.95 | 1.77 | 8% | +1.50 | +0.21 |
| TOTAL ordinary step | 189.6 | 275.5 | 264.6 | 25.33 | 36.81 | 45.91 | 1.81 | 100% | +11.47 | +9.10 |
