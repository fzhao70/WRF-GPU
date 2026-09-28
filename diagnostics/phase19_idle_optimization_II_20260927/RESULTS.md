# Phase 19 results (2026-09-28)

All numbers: 4 x A100, radiation on, adaptive dt, whole-step mean, palindrome A/B in one job
(`measure/ab/ab_job.pbs`, `measure/ab/*_1km.pbs`). "Identical" = every wrfout file `cmp`-identical.

## Combined candidate COMB2 vs production d548df21

| case | prod | **COMB2** | change | CPU reference | GPU node vs CPU | job |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| 5 km | 0.11715 s | **0.08187 s** | **-30.1%** | 0.2143 s, 1 node | **2.62x faster** | 7624861 |
| 2.5 km | 0.23645 s | **0.16424 s** | **-30.5%** | 0.43278 s, 2 nodes | **2.64x faster** | 7624862 |
| 1 km | 0.8014 s | **0.6419 s** | **-19.9%** | 0.39676 s, 8 nodes | 1.62x slower | 7624863 |

wrfout byte-identical to production at all three resolutions; same-arm repeats identical.
**7-day 5 km (job 7624864): 43/43 wrfout byte-identical to the FINAL3 (production-source) 7-day run; wall 1,448 s vs 2,012 s (-28%), CPU node 3,482 s (2.40x).**

COMB2 = IPC + NMHOST + YSU2 + RADCP + HALO (tracks below; wrf.exe in `tracks/COMB2/bin`).

## Items, each A/B'd alone (5 km / 2.5 km mean step)

| item | track | change | result | identity |
| --- | --- | --- | --- | --- |
| 1 IPC | `IPC` | `acc_init` before `MPI_Init` (`main/module_wrf_top.F`) so Open MPI enables CUDA IPC | **-21.1% / -20.1%** vs prod (1 km -11.8% with the preload shim) | identical |
| 5 NMHOST | `NMHOST` | Noah-MP capability scan (OR-reduction), 11 per-step tile copies and ACC_* zeroing on the device | **-5.5% / -4.3%** vs IPC | identical |
| 4 HALO | `HALO` | fused pack/unpack kernel per exchange (RSL_LITE), MPI skipped for exchanges with no fields | **-2.8% / -1.3%** vs IPC | identical |
| 3 YSU2 | `YSU2` | staged YSU + rounded `5*ust3` (root cause of the old 2-ULP `delta`) | **-3.4% / -7.4%** vs IPC; oracle 0 ULP all outputs | identical |
| 2 RADCP | `RADCP` | SW `cldprmc_sw` per g-point + separate cloud transpose | -0.3% / -0.2% vs IPC | identical |

## Findings
* **MPI halos never used CUDA IPC**: CUDA was initialised after `MPI_Init`, so Open MPI staged every
  halo through pageable host memory in 32 KB chunks (~990 DtoH + ~990 HtoD per rank per step at 5 km).
  Clean 5 km ordinary step after the fix: 70.5 ms, GPU busy 51.5 ms (73%), MPI_Wait ~6 ms.
* **Staged YSU 2 ULP** was one FMA contraction: `wm3 = wstar3 + 5*ust3` fused in one duplicated code
  path of the staged kernel, while `bl_ysu_col` rounds the product (SASS with line info). Fixed with a
  cross-file `routine seq` multiply (`ysu_mul_rounded`). `VOLATILE` is rejected in device code.
* **Noah-MP kernels were slow from UVM migration** (input map 3.7 MB, tile reset 2.2 MB per launch)
  caused by host touches, not by the all-water domain.
* **Radiation (item 2)** is GPU-compute bound (rad step: ~213 ms kernel of ~280 ms traced). Per call at
  5 km: SW solver `rsw_kg_col` 59 ms, LW kernels ~60 ms (16 chunks), other SW ~25 ms. RADCP showed the
  SW cloud optics were not the bottleneck. The remaining lever is the SW total-sky solver under the
  1-ULP oracle.
* **Scaling (5 km, IPC on)**: ordinary 1/2/4 GPU 0.1397/0.0906/0.0701 s (2->4 only 1.29x); a fixed
  ~42 ms per-step cost (launches, syncs, tiny kernels) limits 4-GPU speed at 5 km. 2.5 km 2->4 1.74x.
