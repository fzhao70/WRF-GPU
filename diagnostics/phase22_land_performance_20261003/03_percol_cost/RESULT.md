# Phase 22 item 3: Noah-MP per-column cost inside WRF (2026-10-03/04)

Base binary **cdec3cf4** (faa3ab67 + urban_glacier_gpu.patch). Coastal case, arm namelists, 20 simulated minutes,
first 3 steps dropped. Everything here is in this folder; nothing committed, installed or staged into an arm.

## 1. Measured split before the change (cdec3cf4 source + timers)

Profile build `prof/` (cdec3cf4 source, `-DNOAHMP_PROFILE`, section timers added to `NoahmpGpuRun`; binary a381acfe,
build 7705425). All OpenACC constructs in the path are synchronous, so the wall timers include the GPU work.
Runs 7705510 (5 km, 4 A100) and 7705511 (1 km, 8 A100); parser `infra/parse_prof.py`. Mean ms per step, busiest rank:

| section | 5 km, rank 2 (15,015 land cols) | 1 km 8 A100, rank 4 (121,154 land cols) |
|---|---:|---:|
| Noah-MP call (whole `NoahmpWRFmain`) | 41.70 | 171.49 |
| same, ocean case (0 land cols) | 1.62 | 2.02 |
| column kernel (`NoahmpGpuRun` parallel loop) | 25.46 | 116.26 |
| `NoahmpGpuUpdateRequiredOutputs` (~150 `update self`) | 7.31 | 25.22 |
| output-map kernel (`NoahmpWRFmain` line 802) | 6.75 (ocean 0.48) | 23.89 (ocean 0.25) |
| config-cache check + refill (host, XLAT/IVGTYP/ISLTYP) | 0.54 | 2.21 |
| BuildColumnList mask check (host) | 0.26 | 0.74 |
| status reset + update device / update self / any() scans | 0.26 | 1.73 |
| ResetTileAccumulators | 0.29 | 0.53 |
| rest (params, HostMask, residency, input updates, input map) | 0.8 | 0.7 |

- The extra Noah-MP time on the busiest rank (+40.1 ms at 5 km, +169.5 ms at 1 km) equals the whole step
  penalty (coast - ocean = 41 ms and 170 ms). The land penalty is the Noah-MP call on the busiest rank.
- Kernel: 61% (5 km) / 69% (1 km) of it. Host/transfer side: 39% / 31%.
- The largest WRF-side item: `UpdateRequiredOutputs` + the output-map kernel = 13.6 ms (5 km) / 48.8 ms (1 km).
  Under `mem:managed` each `update self` is a `cuMemPrefetchAsync` of a whole managed array to the host
  (02_profile nsys 7705714, `stats_rank2_cuda_api_sum.csv`: 2,991 prefetches, ~0.3 ms per `Update@NoahmpGpuDriverMod`
  line). The next reader is the device output-map kernel, which faults the pages back (7.8 ms avg there vs 0.25-0.5 ms
  ocean). The cost depends on tile size, not on land columns: rank 1 at 1 km has 10 land columns and pays the same 49 ms.
- Same finding as 05_noahmp_fundamental (job 7705404, switch `NMP_NOUPDOUT`); my bit 1 below is the same change,
  built and measured independently.

## 2. Changes (one file: `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90`)

Diff against cdec3cf4: `track/opt_v2.diff` (original file: `NoahmpGpuDriverMod.F90.cdec3cf4`).
Runtime mask `WRF_P22_OPT` (default 31 = all on; read once, printed as `NOAHMP_P22_OPT=` in rsl.out):

| bit | change |
|---:|---|
| 1 | skip `NoahmpGpuUpdateRequiredOutputs` on the device-input path (the prefetch whose pages the output map faults back) |
| 2 | status reset in a device kernel (same component values as `noahmp_status_type()`), device count of non-OK columns; `update self(status)` and the host scans/replay only when the count is > 0 |
| 4 | config-cache check (XLAT/IVGTYP/ISLTYP vs cache) as a device reduction; refill on the device only when invalid |
| 8 | `NoahmpBuildColumnList` per-step XLAND/XICE mask check as a device reduction (masks `enter data` once) |
| 16 | skip `NoahmpGpuResetTileAccumulators` when `SOIL_UPDATE_STEPS == 1` (`NoahmpDriverPrepare` already zeroed the same 10 fields on the same tile; nothing writes them in between) |

Binaries: v1 (bits 1-8) **79798505** (build 7705438), v2 (bits 1-16) **b1b8a059** (build 7705650, `track/bin/wrf.exe`).
Track tree `track/tree` = copy of `coast_land_perf_20261002/tracks/URBAN/tree`. Build script `infra/build.pbs` (1 core, develop queue).

## 3. Gates (5 km, 4 A100, fixed dt 40 s, history every step; `infra/gate.pbs`, comparator `infra/cmp_wrfout.py`: all 279 variables, all frames)

| gate | v1 job 7705472 | v2 job 7705675 |
|---|---|---|
| ocean case, new vs cdec3cf4 (3 steps) | byte-identical | byte-identical |
| coastal case, new vs cdec3cf4 (3 steps) | byte-identical | byte-identical |
| coastal repeat, new vs new | byte-identical | byte-identical |
| glacier case, new vs cdec3cf4 | byte-identical | byte-identical |
| coastal, new binary with `WRF_P22_OPT=0` vs cdec3cf4 | byte-identical | byte-identical |
| coastal 15 steps (600 s), new vs cdec3cf4 and repeat (job 7705676) | | byte-identical, byte-identical |

All changes are bit-identical, so the <=1 ULP policy is not needed. A 7-day run was not made.

## 4. Performance (palindrome A/B, same job, same node)

| case | job | cdec3cf4 | new | change | ordinary step |
|---|---|---:|---:|---:|---:|
| 5 km, 4 A100 (2x2), v2 | 7705677 | 0.11331 | 0.09858 | **-13.0%** | 0.09354 -> 0.07880 (-15.8%) |
| 1 km, 8 A100 (4x2, quilted), v2 | 7705678 | 0.38899 | 0.33505 | **-13.9%** | 0.36119 -> 0.30737 (-14.9%) |
| 5 km, v1 | 7705475 | 0.11357 | 0.09840 | -13.4% | |
| 1 km 8 A100, v1 | 7705476 | 0.38793 | 0.33442 | -13.8% | |

Mean s/step, mean of the two repeats; repeat spread <= 0.6%. Split at 5 km (7705475, same binary, env mask):
bit 1 alone -11.4% (0.10058), bits 2+4+8 alone -2.2% (0.11109), all -13.4%. Bit 16 (7705677, `WRF_P22_OPT=15`
0.09837 vs 31 0.09858): not resolved (expected ~0.1-0.5 ms).

Against the references of PHASE22.md section 4 (ocean faa3ab67, CPU WRF 4.8.0 ifort):

| case | coastal GPU | land penalty, GPU | GPU vs CPU, coastal |
|---|---:|---:|---:|
| 5 km, 4 A100 | 0.11295 -> 0.09858 | +55.6% -> **+35.8%** | 1.90x -> **2.18x** |
| 1 km, 8 A100 | 0.38837 -> 0.33505 | +77.8% -> **+53.3%** | 1.06x -> **1.23x** |

## 5. What is left per land column (prof2: v1 source + timers, binary 7139f5d5, runs 7705679 / 7705680)

| section | 5 km rank 2 | 1 km rank 4 |
|---|---:|---:|
| Noah-MP call | 25.56 | 117.29 |
| column kernel | 23.76 | 115.24 |
| output map | 0.66 | 0.25 |
| everything else (host + small kernels) | 1.1 | 1.8 |

- The remaining land penalty is the column kernel on the busiest rank: step coast - ocean = 26 ms (5 km) and 116.5 ms
  (1 km 8 A100) vs kernel 23.8 ms and 115.2 ms.
- Kernel cost vs land columns (ranks of one run): 1 km 0.94 us/col + 1.3 ms; 5 km 1.48 us/col + 1.6 ms. Whole Noah-MP
  call per land column on the 1 km busiest rank: 1.42 us -> 0.97 us.
- Column kernel resources (cuobjdump on b1b8a059): 255 registers, 1,864 B stack per thread, vector_length(32);
  8 warps/SM by registers. Launch-shape or register knobs were not tried here (earlier records: occupancy is not the
  constraint, noahmp-issue-not-the-constraint / noahmp-post-soa-hotspots); kernel work belongs to 05_noahmp_fundamental.
- Small host items left: `HostMask` 0.57 ms at 1 km (it now takes the XLAND/XICE page faults the host mask check
  used to take; upstream code, after step 1 it only reads XLAND/XICE), parameter packing 0.3 ms at 5 km. Each is
  below the A/B noise (~0.3%); not changed.

## 6. Ready to adopt

v2 (`track/opt_v2.diff`, binary b1b8a059): bit-identical on every gate, -13.0% (5 km) / -13.9% (1 km 8 A100).
To adopt: carry it as a Noah-MP carrier patch on top of the urban/glacier patch (phys/noahmp is patched at build
time), optionally drop the `WRF_P22_OPT` switch (rebuild + re-gate), and run the 7-day check.

## Files

| what | path |
|---|---|
| optimized tree, binary, diffs | `track/` (`opt_v1.diff`, `opt_v2.diff`, `wrf.exe.v1_79798505`, `bin/`) |
| timer builds | `prof/` (cdec3cf4 + timers), `prof2/` (v1 + timers) |
| scripts | `infra/build.pbs`, `infra/gate.pbs`, `infra/ab.pbs`, `infra/cmp_wrfout.py`, `infra/parse_prof.py`; inputs `specs/` |
| gate outputs and comparisons | `gates/<job>/` (`cmp.txt`) |
| A/B and profile runs | `runs/<job>/` (`results.txt`, rsl files with `NOAHMP_PROFILE_*` lines) |
