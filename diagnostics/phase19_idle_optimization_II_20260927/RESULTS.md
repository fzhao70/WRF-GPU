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

## Phase 19b: OVH and SCR tracks (2026-09-28), both built from COMB2

| track | change | 5 km mean | 2.5 km mean | 1 km mean (thr 100) | identity vs COMB2 |
| --- | --- | ---: | ---: | ---: | --- |
| OVH | 6 adapt-dt `MPI_Allgather` -> 1; 23 `zero_tend` calls -> 7 kernels | 0.08176 -> **0.07928 (-3.0%)** | 0.16426 -> **0.16095 (-2.0%)** | 0.6422 -> **0.6319 (-1.6%)** | identical at all 3 |
| SCR | persistent module scratch for `advect_scalar_pd` / `horizontal_diffusion_s` | +0.5% | +0.3% | +0.65% | identical at all 3 |

Jobs 7632928 (5 km), 7632929 (2.5 km), 7632930 (1 km); palindrome in one job; OVH ordinary step 5 km -4.2%.
**SCR did not remove the threshold dependency**: 1 km with `NVCOMPILER_ACC_POOL_THRESHOLD` unset is
2.18 s (SCR) vs 2.97 s (COMB2) vs 0.64 s with 100, so these two routines are only ~1/3 of the per-call
allocation cost; other routines still allocate per call. SCR not adopted. OVH binary `8567a1b6` (tracks/OVH/bin).

## Phase 19c: radiation census + SW solver knobs (2026-09-28), from OVH

Census (job 7633810, OVH binary, 5 km, rank 0, steady-state radiation calls 2-4; call 1 is a one-time
first-touch cost, e.g. 633 ms vs 2.2 ms for the same kernel): **172.5 ms of radiation kernels per call**.
SW g-point solver `rsw_kg_col` loop (`module_ra_rrtmg_sw.f90:11648`, 16 chunks x 1024 cols x 112 g-points,
166 regs) = **58.6 ms (34%)**; LW `rrtmg_lw.f90:13184` 15.0 ms (255 regs); McICA LW 14.7; LW `rtrnmc_gpt` 12.2;
LW inatm (`13046`, 5 blocks) 7.2 ms (4%).

| track | change | 5 km radiation step | 2.5 km radiation step | identity vs OVH |
| --- | --- | ---: | ---: | --- |
| OVH | - | 0.23791 s | 0.80088 s | - |
| RAD1 | SW file `maxregcount:128` | 0.24345 (+2.3%) | 0.81790 (+2.1%) | identical |
| RAD2 | SW file `maxregcount:96` | 0.24165 (+1.6%) | 0.81596 (+1.9%) | identical |
| RAD3 | `sw_gpt_chunk` 1024 -> 2048 | 0.23677 (-0.5%) | 0.79884 (-0.3%) | identical |

Jobs 7633966/67. Mean step: RAD3 -0.2% / -0.1% (inside the mean-step noise). Register caps LOSE: the SW solver
is not occupancy-limited (agrees with the 2026-08-11 finding). Cheap knobs are exhausted; the remaining SW
lever is the algorithm (fused total-sky solver under the 1-ULP oracle). None adopted.

### Nsight Compute on the SW solver (jobs 7634971, 7635000, 7635081)
ncu runs on Derecho, but every profiled launch took 243-250 ms (nsys: 3.66 ms): kernel replay saves/restores the
managed memory through the host, so duration, stall mix and throughput are invalid. Valid: 166 registers,
occupancy 18.75% theoretical / 18.7% achieved (register-limited), grid 896x128, 328 M instructions per launch,
global loads use 13.4 of 32 bytes per sector. A valid dynamic profile needs application replay of a single-process
standalone driver of the kernel.

### Valid Nsight Compute profile of the SW solver (job 7635139, application replay)
wrf.exe as one process (5 km, 1 A100, no quilting), `ncu --replay-mode application --set full`, 51 passes, launch 71
(radiation call 2). Duration 4.54 ms at the locked 1.10 GHz SM clock (nsys, same run, boost clock: 3.82 ms) - valid.
* Latency bound: issue slots busy 16%, DRAM 33% of peak, warp stall 17.6 cycles/instr, 75.5% of it long-scoreboard
  (waiting on global loads); occupancy 18.75% (166 registers, 3 blocks/SM).
* **38% of all L2 sectors are excess (uncoalesced)**, ~90% of them from arrays with the COLUMN LAST
  (thread stride = nlay*ngpt or nlay*nbnd): `sp_ztaur/sp_ztaug(ikl,iw,icol)` (f90 9557: 22.6%), the cloud inputs
  `pcldfmc/ptaucmc/pomgcmc/pasycmc/ptaormc(ikl,iw)` = sections of `sr_z*(lay,ig,icol)` (9556/9578/9618-9620/9658),
  and the aerosol inputs `ptaua/pomga/pasya(ikl,ibm)` (9557-9559). The `sg_*(islot,jk)` pool arrays are coalesced.
* ncu's own estimate for fixing the uncoalesced loads: 14-38% of this kernel (58.6 ms of a 172.5 ms radiation call).

### RAD4: column-first copies of the SW solver inputs (jobs 7635455 / 7635456), from OVH
10 pool arrays sg_cf_*(islot, ikl) filled per 1024-column chunk by one copy kernel; spcvmc_sw_gpt reads them instead of
the column-last arrays. Byte identical at both resolutions (repeat controls identical).

| case | OVH radiation step | RAD4 | OVH mean step | RAD4 |
| --- | ---: | ---: | ---: | ---: |
| 5 km | 0.23819 s | 0.23476 (-1.4%) | 0.07938 s | 0.07884 (-0.7%) |
| 2.5 km | 0.80170 s | **0.90618 (+13.0%)** | 0.16083 s | **0.16823 (+4.6%)** |

Not adopted: net loss at 2.5 km. The per-call shapes are the same at both resolutions (rrtmg_sw called on <= 8192
columns, 1024-column chunks), so the sign flip is not explained by the arithmetic of chunk counts; cause not measured.

### Why RAD4 loses at 2.5 km (job 7635879: OVH then RAD4, same node, nsys on all 4 ranks, CUDA+MPI+UM faults)
* All four ranks behave the same (no imbalance). Per steady radiation call, per rank:
  radiation step wall +50 ms (radiation kernels +23), the **next two steps +150 ms** (kernel busy +114 ms, no radiation
  kernels in them); GPU page faults 79 -> ~290 in the radiation step and 75 -> ~510 in the next two steps.
* The extra time is **WSM6 microphysics**, not radiation: `mp_wsm6_slope_wsm6_1621` is slow (23 + 18 ms) only on its
  first two launches in OVH (start-up), but in RAD4 it is slow again after EVERY radiation call (23+13, 24+9, 23+7 ms),
  with 520 GPU page faults; `mp_wsm6_run_593` likewise.
* RAD4 makes one extra `cuMemAllocManaged` per radiation call (whole run 42 vs 39 = +1 for each of the 3 steady calls).
* Inference (consistent with the 1 km pool-threshold mechanism, not proven): RAD4's extra ~280 MB of persistent pool
  arrays leaves the NVHPC managed pool unable to serve a per-call automatic array, which then comes from a fresh
  managed allocation whose pages are first-touched on the GPU; WSM6's per-call scratch pays the faults after each
  radiation call. At 5 km the per-call arrays are 4x smaller and still fit, so RAD4 nets -0.7% there.
* The SW solver itself is 27% faster with the column-first inputs (236.5 -> 172.3 ms per call, 166 -> 80 registers).
  A retry must not grow the managed pool footprint (e.g. reuse existing scratch, or give WSM6 persistent scratch).

### WSMS (OVH + persistent WSM6 scratch) and RAD5 (RAD4 + same), jobs 7637050 / 7637051 / 7637052
mp_wsm6_run's 67 automatic arrays and the wrapper's 22 *_hv arrays made module-level SAVE allocatables (allocated once);
wrapper j-chunks made equal (largest divisor of the row count <= the old chunk: 2.5 km 135+115 -> 125+125, 1 km 7x67+31
-> 10x50). Byte identical to OVH at all three resolutions; all repeat controls identical.

| mean step | OVH | WSMS | RAD4 | RAD5 |
| --- | ---: | ---: | ---: | ---: |
| 5 km | 0.07939 | 0.07955 (+0.2%) | 0.07886 (-0.7%) | 0.07898 (-0.5%) |
| 2.5 km | 0.16083 | 0.15961 (-0.8%) | 0.16797 (+4.4%) | **0.18071 (+12.4%)** (ordinary step +14.6%) |
| 1 km, threshold 100 | 0.6323 | **1.0109 (+59.9%)** | - | 1.0127 (+60.2%) |
| 1 km, threshold unset | 2.9684 | 1.0121 | - | - |

WSMS makes 1 km independent of NVCOMPILER_ACC_POOL_THRESHOLD (1.011 vs 1.012 s) but at 0.96 s ordinary instead of 0.58 s;
peak GPU memory is LOWER (30.3 vs 31.4 GB). Not adopted; RAD5 not adopted. Cause of the WSMS 1 km and RAD5 2.5 km slowdowns
not measured (no trace yet); the working hypothesis is that moving one routine's scratch out of the NVHPC pool changes
which other per-call arrays the pool can serve.

**Decision (user, 2026-09-29): RAD4 and RAD5 are REJECTED and not used.** Their trees stay on disk as records only
(tracks/RAD4, tracks/RAD5). Revisit the column-first SW inputs only after the per-call memory problem is solved as a whole.
