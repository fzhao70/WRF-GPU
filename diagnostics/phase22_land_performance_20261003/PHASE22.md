# Phase 22: why the land (coastal) case is slow on the GPU (2026-10-03)

Branch `phase22_land_performance`. Records of the measurements below: `diagnostics/coast_land_perf_20261002/RESULT.md`
(job IDs, gates, profiles). This file is the phase summary and the plan.

## 1. Question

Every earlier timing in this project used the all-ocean case (28N 130W): Noah-MP had no land column to act on.
On a domain that is half land, the GPU loses most of its advantage over the CPU, while the CPU barely notices the
land. The coastal GPU results are correct (section 7: PASS vs WRF 4.8.0 CPU at 5, 2.5 and 1 km), so phase 22 is a
performance problem only: find out where the extra GPU time goes and remove it.

## 2. The land test case

| item | value |
| --- | --- |
| Domain | same Mercator grids, dates (2020-07-15 to 07-22), ERA5 forcing and namelists as the ocean case, centre moved to 29.5N 91.5W (Louisiana coast) |
| Inputs | `real_case_coast_inputs/` (`wps_real.pbs`: srahimi's WPS build, WRF 4.8.0 ifort real.exe) |
| Land fraction | 5 km 49.6%, 2.5 km 49.6%, 1 km 46.4% |
| USGS land-use classes on land | 11 / 16 / 14 (maps `real_case_coast_inputs/landuse_*.png`, shares `landuse_fractions.csv`) |
| Arms | `real_case_coast_5km_derecho_4a100`, `real_case_coast_2.5km_derecho_4a100`, `real_case_coast_1km_derecho_4a100`, `real_case_coast_1km_derecho_8a100` (scripts and namelists copied from the ocean arms; only the inputs differ) |
| CPU reference | `real_case_coast_cpu_ref/run_cpu.pbs`: pristine WRF 4.8.0 ifort, 128 / 256 / 1024 ranks (1 / 2 / 8 nodes), same inputs and runtime tables |
| Physics | unchanged: Noah-MP (sf_surface_physics 4), sf_urban_physics 0, sf_lake_physics 0 (lake points are water) |

## 3. Already fixed in this phase: urban and glacier columns ran Noah-MP on the CPU

`NoahmpGpuCapable` refused the GPU path for any rank tile that contained an urban (USGS 1) or glacier (USGS 24)
column, and that rank then ran all its land columns through the upstream host loop. About 0.5% of the coastal
domain is urban, so every land rank fell back. With binary 42fe1a2e the coastal step was 5.0x / 8.3x / 11.6x /
10.5x the ocean step (5 km / 2.5 km / 1 km 4 A100 / 1 km 8 A100).

Fix (user decision 2026-10-02; overrides the phase-20 "port nothing else in Noah-MP" decision for urban and glacier):
`urban_glacier_gpu.patch` in this folder (32 files: GPU in-transfers, glacier dispatch, 35 glacier routines made
`routine seq`, payload fields, the four capability rejections removed, `phys/Makefile` dependencies). It applies with
`patch --fuzz=0 -p0` to the carrier stage-09 source state, checked on the production b526870f tree
(`real_case_multires_derecho_build/build/WRFV4.8.0`). Built as track binary **cdec3cf4** (faa3ab67 + patch), staged
only in the four coastal arms. **Not a carrier stage yet, not in production.**

Gates (5 km, 4 A100, 3 steps): ocean case and coastal-without-urban bit-identical to faa3ab67; coastal and glacier
repeats bit-identical; step 1 GPU vs the CPU fallback: urban TSK 0 ULP, HFX <= 4 ULP; glacier identical.

## 4. Performance: the land penalty is a GPU penalty

20-minute window, first 3 steps dropped (the arms' standard statistic). Ocean GPU = faa3ab67 (phase 21 combo
RESULT.md, the base of cdec3cf4); coastal GPU = cdec3cf4; CPU = WRF 4.8.0 ifort.

| case | ocean GPU | coastal GPU | land penalty, GPU | ocean CPU | coastal CPU | land penalty, CPU | GPU vs CPU, ocean | GPU vs CPU, coastal |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 5 km, 4 A100 vs 1 node | 0.07259 | 0.11295 | **+55.6%** | 0.2143 | 0.21466 | +0.2% | 2.95x | **1.90x** |
| 2.5 km, 4 A100 vs 2 nodes | 0.14231 | 0.23771 | **+67.0%** | 0.43278 | 0.43847 | +1.3% | 3.04x | **1.84x** |
| 1 km, 4 A100 vs 8 nodes | 0.38686 | 0.69707 | **+80.2%** | 0.39676 | 0.41093 | +3.6% | 1.03x | **0.59x (1.70x slower)** |
| 1 km, 8 A100 vs 8 nodes | 0.21849 | 0.38837 | **+77.8%** | 0.39676 | 0.41093 | +3.6% | 1.82x | **1.06x** |

Mean s/step. Coastal GPU jobs 7690646-7690649; coastal CPU jobs 7689817, 7689828, 7690035 (CPU window = steps 4-30,
4-60, 4-150 of the 7-day / 72 h reference runs). Ocean CPU = the references quoted in phases 19-21; the 5 km one is
the same WRF 4.8.0 ifort 128-rank build as the coastal CPU runs (phase 18 COMB_cdd_hrd RESULT.md); the build behind the
2.5 km and 1 km ocean CPU numbers is not recorded in those files and was not re-checked here.

Split of the coastal GPU steps (radiation steps vs ordinary steps, from the same jobs):

| case | ordinary steps | radiation steps (3 in window) |
|---|---:|---:|
| 5 km, 4 A100 | 0.09324 | 0.27057 |
| 2.5 km, 4 A100 | 0.20330 | 0.85709 |
| 1 km, 4 A100 | 0.64483 | 3.20415 |
| 1 km, 8 A100 | 0.36061 | 1.72046 |

For comparison, the phase-21 profile of the ocean 1 km 8 A100 case (42fe1a2e) had ordinary steps of 198.1 ms and
1.47 s per radiation call. On the coastal case both the ordinary step and the radiation step are larger.

The penalty grows with resolution (+56% at 5 km to +78-80% at 1 km) while the CPU's grows only to +3.6%. At 1 km
the GPU advantage over 8 CPU nodes falls from 1.82x to 1.06x (8 A100) and from 1.03x to 0.59x (4 A100).

## 5. What is not known yet

None of the following has been measured on cdec3cf4. They are the hypotheses phase 22 tests, not findings.

1. **Noah-MP column kernel cost.** One column per thread, `vector_length(32)`; a 1 km land rank holds of order
   10^5 land columns. Phase 20 measured ~37 ms/step for 62k columns on its synthetic all-land 5 km case (4 A100).
2. **Host work in `NoahmpGpuRun` every step.** It loops over all land columns on the host to rebuild/check the
   config cache (`cached_lat`, `cached_veg`, `cached_soil` read `XLAT`, `IVGTYP`, `ISLTYP`, which are managed arrays),
   calls `HostMask` (upstream ocean loop over the tile), and does `update self(status)`. On the ocean case these loops
   had zero columns.
3. **Load imbalance.** The coastline runs east-west, so with the 2x2 / 4x2 decompositions the northern ranks are
   mostly land and the southern ranks mostly ocean; the ocean ranks wait at halo exchanges for the land ranks. (The
   phase-22 profile of the fallback binary showed exactly this on rank 0; it has not been re-measured on cdec3cf4.)
4. **Different weather.** The coastal case has more convection and cloud than the ocean case (WSM6, radiation,
   YSU work per column may differ); the larger radiation step points this way. Not separated from 1-3.
5. **Unified-memory traffic on the land path.** Land-only fields (SMOIS, TSLB, Noah-MP state) may migrate between
   host and device each step (see memory notes on host readers and fault-driven porting in phases 15-19).

## 6. Plan (to discuss)

1. **Decompose the 1 km 8 A100 penalty** (0.388 vs 0.218 s): nsys on every rank, coastal and ocean on the same
   binary (cdec3cf4), 4-5 simulated minutes: per-rank kernel time, Noah-MP kernel time, host time in `NoahmpGpuRun`,
   MPI wait per rank, UVM faults (CPU and GPU side), sync count. Same at 5 km for a cheap repeatable A/B.
2. **Noah-MP alone:** build with `-DNOAHMP_PROFILE` (driver/post split already in the code) to time the driver call
   per step; relate to land columns per rank.
3. **Weather vs land:** split the penalty into "land physics" and "different weather" with one control, e.g. the
   ocean-case grid with the coastal forcing, or per-kernel comparison of WSM6/radiation/YSU between the two cases.
4. **Imbalance:** per-rank step time; if the land ranks dominate, test a decomposition that gives every rank a
   share of the coast (e.g. 2x4 / 1x8 at 1 km) before any code change.
5. Then fix the largest item, with the usual gates (bit identity on ocean, repeat identity, 7-day).

## 7. Correctness of the coastal GPU runs (cdec3cf4 vs WRF 4.8.0 CPU)

**Verdict: PASS at all three resolutions (5 km and 2.5 km 7 days, 1 km 72 h on 4 and 8 A100).** The first output frame is
identical to the CPU run; GPU-CPU differences grow from round-off and saturate; land biases are 3-4 orders of magnitude
below the RMSE; land rain totals agree within 1.5%. The largest relative differences are ocean rain and cloud
(convective chaos). The land performance gap is therefore a speed problem only.

Hourly `wrfverify` stream; `real_case_coast_verify/compare_coast.py`; outputs `real_case_coast_verify/out_<grid>/`.

| grid | result |
|---|---|
| 5 km, 7 days | first frame identical; land T2 bias +0.0008 K, RMSE 0.16 K (saturates ~0.1 K from day 3); rain total land +1.5%, water +11% |
| 2.5 km, 7 days | first frame identical; land T2 bias -0.0006 K, RMSE 0.23 K; rain total land -0.4%, water -7.6% |
| 1 km, 72 h, 8 A100 (7690830) | first frame identical; land T2 bias +0.0001 K, RMSE 0.20 K; TSK RMSE 0.22 K; rain total land -0.1%, water +0.3% |
| 1 km, 72 h, 4 A100 (7690655) | first frame identical; land T2 bias +0.0001 K, RMSE 0.20 K; TSK RMSE 0.21 K; rain total land -0.3%, water -4.0% |

CPU reference for 1 km: job 7690035 (1024 ranks). No 1-ULP chaos-floor run exists for this case.

## 8. Traps found in this phase

1. The serial-netCDF auxhist stream (io_form 2) writes files with **0 records** through the quilt server; the
   correctness runs must be unquilted (`NOQUILT=1` in the coastal run scripts). Jobs 7690653/7690654/7690656.
2. Fixed dt = 40 s at 5 km needs `reasonable_time_step_ratio` > 8 (the arms run adaptive and never hit it).
3. geogrid with 64 ranks on one node: one rank OOM-killed (SIGKILL) at 5 km; 16 ranks work.
4. `sed -i` dropped the execute bit on a wrapper again (job 7690063).
5. `qstat` reports "Unknown Job Id" for a few minutes after submission while the job is already running.
6. The repo's own `phys/noahmp` working copy is at an earlier carrier stage; stages 07-09 are applied at build time
   (`refresh_sources.sh`), so Noah-MP patches must be made against a build tree, not the repo checkout.

## 9. Files

| what | path |
| --- | --- |
| Case inputs, WPS/real script, land-use maps | `real_case_coast_inputs/` |
| GPU arms | `real_case_coast_*_derecho_*a100/` (`run_a100.pbs`; `qsub -v NML=namelist.input.verify,NOQUILT=1` for correctness) |
| CPU reference | `real_case_coast_cpu_ref/` |
| Comparator and results | `real_case_coast_verify/` |
| Urban/glacier fix | `urban_glacier_gpu.patch`, `urban_glacier_audit.py`, `codex_prompt_urban_glacier.txt` (this folder); track tree `diagnostics/coast_land_perf_20261002/tracks/URBAN/` (not tracked in git) |
| Gate runner, profiles, ablation | `diagnostics/coast_land_perf_20261002/` (`infra/gate_arms.pbs`, `infra/ulp_by_class.py`, `prof.pbs`, `rank0_nsys.sh`) |

## 10. Finding: the penalty is land columns on the busiest rank (2026-10-03)

Land columns per rank from LANDMASK (`01_decomp/landrank.py`, `landrank2.py`; WRF-like even split). A straight-line fit
over the four arms of section 4:

**penalty = 22.2 ms + 1.221 us x (land columns on the busiest rank)**, residuals < 0.15 ms.

| arm | layout | land cols max / mean per rank | penalty measured | fit |
|---|---|---:|---:|---:|
| 5 km 4 A100 | 2x2 | 14,949 / 7,693 | 40.4 ms | 40.5 |
| 2.5 km 4 A100 | 2x2 | 59,917 / 30,852 | 95.4 | 95.4 |
| 1 km 4 A100 | 2x2 | 235,968 / 115,874 | 310.2 | 310.3 |
| 1 km 8 A100 | 4x2 | 120,852 / 57,937 | 169.9 | 169.7 |

Two causes multiply: (1) imbalance: the coast runs east-west, the y split puts the land on the north ranks
(max/mean 2.0-2.1; at 1 km 8 A100 ranks 1 and 3 hold 6 and 0 land columns); (2) Noah-MP throughput: one A100
~0.8 M land columns/s vs >= ~8.6 M/s for a 128-core CPU node (CPU coastal penalty +14 ms at 1024 ranks, <= 961
columns on the busiest CPU rank). Not separated yet: GPU kernel vs per-column host work in `NoahmpGpuRun` (both scale
with ncol); the 22 ms intercept (weather or fixed per-call cost).

Predicted by the fit for strip layouts (before their halo cost): 1 km 8 A100 8x1 110 ms (max/mean 1.24), 1 km 4 A100
4x1 186 ms, 2.5 km 4x1 70 ms, 5 km 4x1 34 ms. Perfect balance at 1 km 8 A100: 93 ms (step ~0.31 s, 1.32x CPU).

## 11. Parallel tracks (started 2026-10-03)

| folder | item | status |
|---|---|---|
| `01_decomp/` | layout A/B, coast and ocean, same binary cdec3cf4, palindrome (`ab.pbs`) | DONE (`01_decomp/RESULT.md`): strips cut the coastal step -10.2% (1 km 8 A100 8x1), -11.6% (1 km 4 A100 4x1), -6.0% (2.5 km), -7.1% (5 km); ocean -1.4..+1.7%. 8x1 + v2 driver: 0.29452 s (-24.2% vs cdec3cf4 4x2, 1.40x CPU; job 7705772) |
| `02_profile/` | nsys on busiest + ocean rank, coast and ocean (`prof.pbs`, `rank_nsys.sh`) | DONE (`02_profile/RESULT.md`, jobs 7705714/7705715): 1 km busiest rank +146.7 ms/step = Noah-MP kernel 118.9 + output-map faults 26.5 (paid by every rank with any land) + 1.3 other; weather adds ~1 ms |
| `03_percol_cost/` | WRF-side per-column cost (host loops, status, transfers, launch knobs) | DONE (`03_percol_cost/RESULT.md`): driver v2 **b1b8a059**, byte identical to cdec3cf4 (ocean, coast, glacier, repeat); coastal -13.0% (5 km, 7705677), -13.9% (1 km 8 A100, 7705678); main item = skip `UpdateRequiredOutputs` (whole-domain prefetches, ~49 ms/step at 1 km). Remaining penalty = column kernel (~0.94 us/land column). Not a carrier stage; 7-day not run |
| `04_column_balance/` | cross-rank land-column redistribution / uneven decomposition | DONE (`04_column_balance/DESIGN.md`, `RESULT.md`): ship Noah-MP column inputs/outputs (952 B in / 820 B out per column) to helper ranks each step, `WRF_NOAHMP_BALANCE=1/2`; binary 7ce28c74 (on cdec3cf4), byte identical (coast/ocean 5 km wrfout+wrfrst, 1 km 8 A100 10 steps); 1 km 8 A100 -10.7% (count plan) / -11.4% (cost plan), 5 km -5.8%, 1 km 4 A100 -12.4%. Uneven decomposition (`lats_to_mic`) loses (+1.1..+1.6% at 1 km). Not combined with the 03 v2 driver yet; 7-day not run |
| `05_noahmp_fundamental/` | Noah-MP kernel redesign research | REPORT.md: kernel serialized on device malloc/free from strided array-section temporaries in GpuWaterMainMod / GpuSoilWaterTranspirationMod (SASS-confirmed); water stage = 70% of kernel; sort/split/regcap measured null. Fix D1 (`track_nm/nomalloc.patch`, ~15 lines): column kernel 38.7 -> 4.0 ms (5 km), 118.6 -> 8.1 ms (2.5 km, 123k columns), byte identical (job 7706015). Glacier and Noah LSM still have the pattern |
| `06_combined/` | 03 v2 driver + 05 D1 in one tree | DONE (`06_combined/RESULT.md`): **d87a3cd0**, byte identical to cdec3cf4 (ocean, coast, glacier, repeat; 7706143); coastal **-42.3%** 1 km 8 A100 (0.3905 -> 0.2253 s, **1.82x CPU**), -42.6% 1 km 4 A100, -38.5% 2.5 km, -32.7% 5 km; land penalty now +3.5..+5.4%. Strips/balancing no longer needed. Glacier + Noah LSM malloc sites fixed: **43503389**, zero device malloc/free in the whole binary, byte identical to d87a3cd0 (ocean, coast, glacier, Noah LSM; 7708705). Strips re-measured on d87a3cd0: coast 0.0/-0.2%, ocean +1.1/+1.3% -> not used. Open: carrier stage, 7-day, install |

## 12. Installed (2026-10-04)

Production `806196dd` (`INSTALL_806196dd.md`): b526870f + carrier stages 10-11 + `phys/Makefile` + `phys/module_sf_noahlsm.F`.
Byte identical to the tested build; 5 km ocean 7-day 43/43, 5 km coastal 7-day 37/37. Staged in all 11 arms.
