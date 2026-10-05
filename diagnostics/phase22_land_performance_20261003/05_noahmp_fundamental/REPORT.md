# Phase 22 / 05: Noah-MP GPU column kernel, diagnosis and redesign options (A100)

Written from the 05 agent's final reports (2026-10-04); malloc/free counts and the D1 numbers re-checked by the main
session (`scratch_elf/all.sass`; `runs/proto.7706015.desched1/*/nmp.txt`, `cmp_wrfout.py`). Still running: 7706028 (nsys +
ncu of the D1 binary), 7706016 (maxregcount 128 on the D1 tree).

## D1 result (job 7706015; coastal, one A100; base and D1 both with NMP_NOUPDOUT=1)

| grid | land columns | kernel median, base (2 runs) | kernel median, D1 (2 runs) | step median, base | step median, D1 |
|---|---:|---:|---:|---:|---:|
| 5 km | 30,772 | 38.7 / 38.0 ms | **4.01 / 3.89 ms** | 0.1438 s | 0.1094 s (-24%) |
| 2.5 km | 123,410 | 118.6 / 119.3 ms | **8.07 / 8.11 ms** | 0.4487 s | 0.3391 s (-24.4%) |

- Kernel 9.7x (5 km) / 14.7x (2.5 km) faster; 0.96 -> 0.065 us per column = ~15 M land columns/s per A100 (CPU node >= ~8.6 M/s).
- wrfout (264 variables, 2 frames) byte identical to base for D1 x2, D1 + 6 stage kernels, D1 + column sort, both grids.
- With D1, 6-stage split at 2.5 km: energy 3.0, water 1.1, in-transfer 2.8, out-transfer 0.6 ms.
- Not yet fixed: the same pattern in glacier `WaterMainGlacier`, `SurfaceAlbedoGlacier` and Noah LSM `module_sf_noahlsm_sflx_`.

**Main finding:** the column kernel is serialized on device `malloc`/`free` (heap temporaries for strided array-section
expressions in `routine seq` code), not limited by occupancy, layout or column order. Fix D1 is ~15 lines in two files
(`track_nm/nomalloc.patch`): kernel 10-15x faster, byte identical.

Setup: coastal case, one wrf.exe process on one A100 (nproc 1x1, unquilted); 5 km = 30,772 land columns, 2.5 km = 123,410
(about the 1 km 8 A100 busiest rank). ncu `--replay-mode application` on the single process (valid dynamic metrics under
mem:managed). The Casper standalone harness was not ported (predates WRF integration and stages 07-09).

## 1. Diagnosis

### 1.1 ncu on the column kernel `noahmpgpurun_2043` (job 7705404)

| metric | 5 km | 2.5 km |
|---|---:|---:|
| duration (clock locked 1.10 GHz) | 47.8 ms | 143.2 ms |
| registers / stack per thread | 255 / 1,872 B | 255 / 1,872 B |
| occupancy theoretical / achieved | 12.5% / 10.6% | 12.5% / 12.4% |
| IPC per SM / issue slots busy | 0.20 / 4.8% | n/a |
| memory throughput / DRAM | 3.6% / 0.8% | n/a |
| warp samples stalled on long scoreboard | 83.7% | 92.2% |
| active threads per warp instruction | 17.07 / 32 | 16.95 / 32 |
| L1 hit, global / local loads | 81.8% / 82.6% | 79.8% / 88.8% |

### 1.2 Root cause: device malloc/free in the column kernel

- 88% of 5 km PC samples fall outside every function range in ncu's source export (after address remapping): CUDA device
  runtime code, not ours.
- `nvdisasm` of cdec3cf4 device code: `CALL` to malloc/free in `noahmpgpuwatermainmod_watermain_` (6),
  `noahmpgpusoilwatermainmod_soilwatermain_` (2), `noahmpgpusoilwatertranspirationmod_soilwatertranspiration_` (2), glacier
  `watermainglacier_` (4) and `surfacealbedoglacier_` (4), and `module_sf_noahlsm_sflx_` (4, Noah LSM, unused here).
  Sources (preprocessed numbering): GpuWaterMainMod 115 `SoilIce(icol,:) = max(0., SoilMoisture(icol,:)-SoilLiqWater(icol,:))`,
  177 `TranspWatLossSoilAcc(icol,:) = ... + TranspWatLossSoil(icol,:)`, 190 `TranspWatLossSoilMean(icol,:) = .../NumSoilTimeStep`;
  GpuSoilWaterTranspirationMod 90 `SoilTranspFac(icol,1:NumSoilLayerRoot) = .../SoilTranspFacAcc`.
- Stage split (`NMP_SPLIT=2`, job 7705521), median ms/step:

| stage | 5 km | 2.5 km |
|---|---:|---:|
| in-transfer + init | 1.9 | 2.8 |
| pre-physics | 0.1 | 0.2 |
| EnergyMain | 8.9 | 37.9 |
| WaterMain + balance | **23.6** | **89.3** |
| out-transfer | 0.2 | 0.6 |

- Column-count sweep (job 7705521): 256 cols 1.4 ms; 3,456 (one warp per SM) 7.4 ms; 16,384 15 ms; 27,648 23-27 ms;
  65,536 ~54 ms; 123,410 ~83 ms. One warp per SM is 5x slower once all SMs run: a shared serialized resource (device heap
  lock), consistent with every V100-era per-SM lever coming back null (inference, not tested).

### 1.3 Levers measured and ruled out (all byte identical to base, 264 variables, 2 frames)

| lever | 5 km kernel ms | 2.5 km kernel ms | verdict |
|---|---:|---:|---|
| base, two repeats | 37.3 / 38.4 | 119.9 / 115.0 | noise ~4% |
| sort by vegetation+soil | 39.1 | 118.9 | no gain |
| shuffle (control) | 36.6 | 119.3 | locality irrelevant |
| sort by vegetation | 43.1 | 118.9 | no gain |
| 3 kernels | 38.1 | 117.8 | neutral |
| 6 stage kernels | 34.8 | 129.7 | neutral / +9% |
| maxregcount 128 (job 7705806) | 43.7 / 44.3 | 119.4 / 121.7 | 2-12% slower |
| maxregcount 64 | 46.8 | 140.3 | 18-19% slower |

Splitting leaves glacier, EnergyMain and water stages at 255 registers; only the transfer stages drop (156, 134).
Register caps were measured with the malloc still present; 7706016 repeats r128 on the no-malloc tree.

### 1.4 Skipping `NoahmpGpuUpdateRequiredOutputs` (confirms 03 bit 1)

Job 7705568: byte identical coastal and ocean, 5 km and 2.5 km, 4 history frames (264 variables) and a restart at 4 min
(777 variables), two runs each. Coastal 2.5 km median step 0.546 -> 0.452 s (-17%); ocean unchanged.

## 2. Options (measured gain x confidence / effort)

| rank | option | gain | identity | effort |
|---|---|---|---|---|
| 1 | **D1: remove device-heap temporaries** (explicit loops for the 4 statements; same for the 2 glacier routines) | kernel 10-15x, step -24% (one A100) | byte identical | hours |
| 2 | r128 cap and per-stage launch configs on top of D1 | pending 7706016 / 7706028 | caps identical so far | flag; days per kernel |
| 3 | resident column state (drop per-step init/transfers) | <= ~3% | new gate | weeks |
| ruled out | column sorting/binning; stage splitting as the main lever | 0 | identical | - |

## 3. Plan

- A: read 7706015; if identical, carry `nomalloc.patch` + glacier fix as a carrier stage on top of b1b8a059; gates: ocean
  byte identity, coastal identity vs previous GPU build, repeat, 7-day 43/43.
- B: build check failing on `CALL (malloc|free)` inside any `noahmpgpu*` device function; scan other GPU ports (Noah LSM
  `module_sf_noahlsm_sflx_` has malloc too).
- C: with malloc gone, read the new stall profile (7706028) and r128 (7706016); redesign further only if they point to it.
- D: re-fit the coastal land penalty with b1b8a059 + D1 (5 km, 2.5 km, 1 km 8 A100).

## 4. Traps

- Strided array-section expressions in `routine seq` device code become per-thread device malloc/free; `-Minfo` does not
  report it and ncu cannot attribute it; check the SASS.
- ncu source export misses device functions; sample addresses use a different load base (0xe244000000 here);
  `scripts/pcsamp_by_function.py` remaps.
- Sweep re-runs advance the land state and eventually trip the GPU water-balance check; data before the stop is valid;
  re-run timings ~30% below a normal step.
- `qsub -v` splits values on commas; pass configs through `cfg/*.sh`.

## 5. Files

| what | path |
|---|---|
| instrumented driver | `scripts/patch_driver.py` on `track/src_orig/NoahmpGpuDriverMod.F90`; switches `NMP_SORT`, `NMP_SPLIT`, `NMP_TIME`, `NMP_SWEEP_STEP`, `NMP_NOUPDOUT` |
| binaries | `track/bin/{instr_v1,instr}`, `track_r128/bin`, `track_r64/bin`, `track_nm/bin/nm` (+ `nomalloc.patch`, `malloc_sites.txt`), `track_nm_r128/` |
| harness | `scripts/proto_run.pbs` + `cfg/*.sh`; `scripts/base_prof.pbs` |
| analysis | `scripts/cmp_wrfout.py`, `scripts/pcsamp_by_function.py`, `scripts/sass_by_function.py` |
| results | `runs/base_*.7705404*`, `runs/proto.{7705521,7705568,7705806,7706015}*`, `runs/identity_*.txt` |
