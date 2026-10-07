# P0_profile: where Noah LSM (sf_surface_physics=2) time goes, coastal case (2026-10-06)

Base binary 661d5e39 (`base/bin/wrf.exe`), unchanged. No source edits. The only compile was a ptxinfo recompile of copies
of two base `.f90` files in `static/recompile/`, which does not touch base or link anything.

## Headline

- At 1 km on 8 A100 the coastal case runs Noah LSM as fast as the ocean case: the land penalty is +0.13 ms/step (0.06%).
  Noah-MP's is +7.6 ms. At 5 km on 4 A100 the Noah penalty is +1.96 ms/step (+3.1%).
- The Noah branch costs every rank 2.5-3.6 ms/step at 5 km and 6.0-6.6 ms/step at 1 km (light trace), and ocean ranks
  pay it too. Most of that is not the column kernel. It is four host loops on managed arrays plus the GPU page faults
  they cause:
  1. the RA loop in `surface_driver`
  2. the IRR_CHAN and glacier capability scans in `lsm`
  3. the `SLDPTH=DZS` copy
  4. `seaice_noah`
- On a rank with 6 land columns (1 km rank 1) the column kernel still takes 1.41 ms. Its time is UM fault service, not
  computation.

## 1. Land penalty (timing A/B, base binary twice, LSM per label)

The script is `ab_lsm.pbs`, a copy of `infra/ab.pbs` that reads `LSM=N` from each spec label. Spec: `specs/lsm24.txt`.
Arm namelists, 20 simulated minutes, order `noah nmp nmp noah`, coast then ocean. Results: `runs/<job>/results.txt`.
Each cell is the mean s/step of r1 and r2.

| grid, GPUs (job) | coast Noah | coast Noah-MP | ocean Noah | ocean Noah-MP | Noah land penalty | Noah-MP land penalty |
|---|---:|---:|---:|---:|---:|---:|
| 5 km, 4 A100 (7738026) | 0.06573 | 0.06641 | 0.06377 | 0.06428 | +1.96 ms (+3.07%) | +2.13 ms (+3.31%) |
| 1 km, 8 A100 (7738027) | 0.20148 | 0.20802 | 0.20135 | 0.20044 | +0.13 ms (+0.06%) | +7.58 ms (+3.78%) |

- Repeat spread: 0.72 ms at 5 km (coast Noah r1 0.06609, r2 0.06537) and 0.39 ms at 1 km.
- Noah LSM against Noah-MP on the coast: -0.68 ms at 5 km (within noise) and -6.54 ms (-3.1%) at 1 km.
- On the ocean case at 1 km, Noah costs +0.91 ms more than Noah-MP. That is the fixed overhead of the Noah branch.
- Every run printed `NOAH_PATH=DEVICE` on every rank.

## 2. nsys profile (rank-level, coastal, base binary)

Jobs:
- Heavy traces, with UM faults, CPU sampling and OpenACC: 7738104 (5 km, ranks 2 and 1) and 7738130 (1 km, ranks 4 and 1).
- Light traces, CUDA only, used to calibrate the inflation from fault tracing: 7738237 (5 km) and 7738244 (1 km).
- The heavy traces inflate the branch by 20-40%. **Light-trace numbers are the calibrated ones.** The heavy traces only
  split the pre-kernel gap into its host loops.

Rank columns:
- 5 km rank 2 has 14,949 land columns; rank 1 has 43.
- 1 km rank 4 has 120,852 land columns; rank 1 has 6.

Tools: `tools/segments.py`, `gap_timeline.py`, `fault_origin_gap.py`, `noah_prof.py`. Outputs are in `prof/*.txt`.

**Per-step segments of the LSM branch (ms). Light trace, with the heavy-trace split of A..D in brackets:**

| segment | what (source) | 5 km r2 | 5 km r1 | 1 km r4 | 1 km r1 |
|---|---|---:|---:|---:|---:|
| A..D pre-kernel gap | GPU idle, host loops below | 1.56 | 1.33 | 2.84 | 4.25 |
|  A | RA loop, host (`module_surface_driver.F:3123`), 6/12 CPU faults | [0.56] | [0.56] | [1.16] | [1.13] |
|  B | `lsm` entry, `SLDPTH(NS)=DZS(NS)` compiled to `__c_mcopy4` (`noahdrv.F:782`) | [0.21] | [0.09] | [0.08] | [0.08] |
|  C | IRR_CHAN scan (`noahdrv.F:846`), 2/6 CPU faults | [0.16] | [0.17] | [0.62] | [0.62] |
|  D | glacier scan of XLAND/XICE/IVGTYP (`noahdrv.F:854-855`), plus ALLOCATE and reduction setup; 4/16 CPU faults | [0.81] | [0.80] | [1.55] | [2.82] |
| K | column kernel `module_sf_noahdrv_lsm_859_gpu` | 1.46 | 0.68 | 2.27 | 1.41 |
| E | reduction download + sync | 0.06 | 0.06 | 0.06 | 0.05 |
| F | rc2/xlai2 kernel `lsm_924` | 0.11 | 0.10 | 0.01 | 0.01 |
| G | DEALLOCATE, NOAH_RAISE_IERR, `seaice_noah` host loop (1 CPU fault) | 0.28 | 0.16 | 0.69 | 0.70 |
| H | 4 accumulator kernels + SFCDIAGS, each synchronous | 0.16 | 0.17 | 0.15 | 0.15 |
| **branch total** | | **3.62** | **2.49** | **6.03** | **6.57** |

As a share of the untraced step: 3.8-5.5% at 5 km (65.7 ms) and 3.0-3.3% at 1 km (201.5 ms).

**UVM faults** (heavy trace; host function named by addr2line on the base wrf.exe):
- CPU faults in the branch per step: 13 at 5 km, 35 at 1 km rank 4.
- Every CPU fault in the branch comes from the four host sites above. No other host code in the step faults these pages.

GPU faults during the column kernel, per launch, by the host code that last touched the same 64 KiB block in the
pre-kernel gap (`prof/fault_origin_gap.txt`):

| rank | total | DZS page (`__c_mcopy4` at `noahdrv.f90:764`) | XLAND/XICE/IVGTYP (glacier scan) | other |
|---|---:|---:|---:|---:|
| 5 km r2 | 141 | 96 | 10 | 34 |
| 5 km r1 | 39 | 9 | 7 | 23 |
| 1 km r4 | 221 | 108 | 81 | 33 |
| 1 km r1 | 73 | 3 | 50 | 20 |

- The DZS page is one 4 KiB page at the start of a pool block. It is read by every land thread, so 96-108 warps fault
  on the same page.
- UM migrations inside the branch per step at 5 km r2: 3.5 MB D2H and 2.3 MB H2D.

**Syncs:**
- Each branch call issues 17 `cuStreamSynchronize`, 11 `cuMemsetD32Async`, 8 kernel launches and 1 DtoH.
- Sync time is 1.66 ms per call, almost all of it waiting on the column kernel.
- Every kernel in the branch is synchronous. The ior reduction forces a download and a sync.

**Noah-MP (LSM=4), same traces** (`prof/analysis_*_lsm4_*.txt`; its branch window covers only the noahmp kernels, so the
intervals are not strictly comparable):
- 5 km r2: column kernel 1.40 ms, output map 0.64 ms, branch 6.7 ms, 7.6 CPU and 21 GPU faults per call, 39 syncs and
  11 prefetches.
- 1 km r4: column kernel 7.57 ms, branch 11.4 ms.
- Noah-MP's RA loop is already a kernel.
- Noah-MP still calls the same host `seaice_noah` (1.75 CPU faults per call).

## 3. Static kernel facts (base binary)

- Linked binary (`cuobjdump -res-usage`, `static/res_usage.txt`):
  - `module_sf_noahdrv_lsm_859_gpu`: REG 254, STACK 2856 B/thread.
  - `module_sf_noahlsm_sflx_`: REG 254, not inlined. All other SFLX helpers are inlined into it.
  - `lsm_924`: REG 34. `lsm_859__red`: REG 10.
- SASS (`static/all.sass`):
  - `sflx_` has 39,088 instructions: 1,912 LDL, 987 STL, and 626 calls to the IEEE f32 division slow path.
  - The kernel body has 2,448 instructions (50 LDL, 227 STL).
- Per-file ptxinfo (`static/recompile/*.minfo`; before link-time inlining):
  - kernel: 146 registers, 1648 B frame, 0 spills.
  - `noah_col`: 1608 B frame, 320 B spill.
  - `sflx`: 1208 B frame, 72 B spill.
- The private soil arrays use local memory, sized NSOLD=20.
- Occupancy:
  - 254 registers with vector(128) allow at most 2 blocks (8 warps) per SM, which is 12.5% occupancy.
  - At 5 km rank 2 the kernel has 122 blocks (485 warps), less than one wave on 108 SMs, so it is latency bound.
  - At 1 km rank 4 it has 973 blocks, about 4.5 waves.
- **Device malloc/free: zero.** `malloc`, `free` and `vprintf` do not occur anywhere in the binary's only cubin. Its
  SASS and ELF were grepped.
- **`NOAH_ON_HOST`** is set only by compile-time `-DNOAH_HOST_ONLY`, not used in this build.
- The **whole-tile host fallback** (`UPSTREAM_FALLBACK`) is taken when any of these hold:
  - WRF_HYDRO
  - `sf_urban_physics /= 0`
  - `fasdas /= 0`
  - NSOIL > 20
  - any nonzero IRR_CHAN in the tile
  - any land column with `IVGTYP == ISICE` and XICE < threshold (glacier)
- In the coastal case none of these hold: `sf_urban_physics=0`, USGS ISICE=24 has 0 columns, XICE max is 0. Every run
  printed `NOAH_PATH=DEVICE` on every rank.
- The fallback is a cliff: one glacier column sends the whole tile to the upstream host loop. That is a risk for the
  mountain case.

## 4. Column mix (`colmix/colmix.py` on the arm wrfinput; WRF patch split)

| case | columns | land | water | sea ice | glacier | urban (IVGTYP=1) |
|---|---:|---:|---:|---:|---:|---:|
| 5 km (249x249) | 62,001 | 30,772 (49.6%) | 31,229 | 0 | 0 | 277 |
| 1 km (999x999) | 998,001 | 463,496 (46.4%) | 534,505 | 0 | 0 | 5,522 |

- Urban columns run plain Noah in the kernel, since `sf_urban_physics=0`.
- Per rank, at 5 km 2x2: land columns are 2,042 / 43 / 14,949 / 13,738.
- At 1 km 4x2: 13,218 / 6 / 1,460 / 0 / 120,852 / 115,116 / 113,514 / 99,330.
- The kernel runs one thread per tile column. Water threads skip SFLX.
- On the land-heavy ranks, 96.7% (5 km r2) and 97.1% (1 km r4) of the lanes in warps that contain land are land lanes.
  Lanes spent on water there are about 3%.
- The ocean ranks' kernel time is fault service, not lanes. Compacting the land list is not a lever.

## 5. Ranked levers (savings per step on each rank; all ranks run the branch serially with the GPU idle)

Light-trace numbers bound each lever, and the heavy trace splits A..D. Bit identity: T1-T3 and T5 change no
arithmetic.

| rank | track | change | files | measured saving bound (5 km r2 / r1; 1 km r4 / r1) | bit-identity risk |
|---|---|---|---|---|---|
| 1 | T1 lsm host scans | One device reduction kernel for the IRR_CHAN and glacier tests, or skip the IRR scan when `sf_surf_irr_scheme==0`. Move the `SLDPTH=DZS` copy into the host-fallback path, since the GPU path passes DZS. | `phys/module_sf_noahdrv.F` | B+C+D: 1.06 / 0.87; 1.88 / 3.21 ms. Also removes 106 / 16; 189 / 53 kernel GPU faults (see T4). | none (logic and copy only) |
| 2 | T2 RA loop to device | Add the `!$acc parallel loop gang vector collapse(2)` that the Noah-MP branch already has on the identical loop. | `phys/module_surface_driver.F` (Noah branch, 1 directive) | A: 0.50 / 0.46; 0.97 / 1.03 ms | low: same expression already on device in Noah-MP; RA is restart-only (io "r"), so check restart |
| 3 | T3 seaice_noah | Skip the host loop when the tile has no XICE >= threshold, using a device reduction, which can share T1's kernel. The loop only CYCLEs when the seaice opts are 0. | `phys/module_sf_noah_seaice_drv.F` or the call site in `module_surface_driver.F` | most of G: <=0.28 / 0.16; 0.69 / 0.70 ms. Also helps Noah-MP (same call). | none |
| 4 | (result of T1-T3) | Kernel GPU-fault service: the kernel on near-zero-land ranks still takes 0.68 ms (43 columns) and 1.41 ms (6 columns). | none beyond T1-T3 | bound: <=0.68 (5 km), <=1.41 (1 km) ms per rank; measure after T1+T2 | none |
| 5 | T5 branch syncs | Put the 4 accumulators, SFCDIAGS and the rc2/xlai2 write on one async queue with one wait (phase 23 pattern). Make NOAH_RC/DID_TILE persistent. | `module_surface_driver.F`, `module_sf_sfcdiags.F` (shared by all LSMs), `module_sf_noahdrv.F` | H+E+F: 0.33 / 0.33 (5 km); 0.22 / 0.21 (1 km) ms | none |
| 6 | T6 kernel compute | Registers, stack and inlining of `sflx` (254 regs, 2856 B stack, 626 IEEE-div calls). | `module_sf_noahlsm.F`, `module_sf_noahdrv.F` | K(land rank) - K(ocean rank): 0.78 ms (5 km), 0.86 ms (1 km). The A/B caps the step gain at about 0.8 ms at 5 km and 0.13 ms at 1 km (land penalty). | moderate to high (FMA contraction, inlining) |
| - | lane compaction | not a lever | - | 97% land lanes on the critical ranks | - |

**Expected combined T1+T2+T3:**
- Removes 1.5-1.8 ms per rank of host time at 5 km and 3.5-4.9 ms at 1 km, before any kernel fault saving (T4).
- That is 2.3-2.8% of the step at 5 km and 1.8-2.5% at 1 km.
- The step gain is limited by the slowest rank's remaining branch time. All ranks are within 1.1 ms of each other at 5 km
  and 0.5 ms at 1 km.

T1, T2 and T3 can be built as independent tracks. Their savings add up because they are serial segments, but the kernel
fault saving (T4) only appears once the host stops touching XLAND/XICE/IVGTYP/DZS.

## Files

- A/B: `ab_lsm.pbs`, `specs/lsm24.txt`, `runs/7738026`, `runs/7738027`.
- Profiles: `prof/prof.pbs`, `prof/prof2.pbs`, `prof/rank_nsys*.sh`, `prof/runs/{7738104,7738130,7738237,7738244}`.
- Analysis: `prof/*.txt`.
- Static: `static/`. Column mix: `colmix/`.
- Job 7738073 was deleted before it started and replaced by 7738104 (run_minutes 10 -> 20).
