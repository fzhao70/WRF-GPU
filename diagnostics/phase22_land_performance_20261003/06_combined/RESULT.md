# 06_combined: 03 v2 driver + 05 D1 (no device malloc) in one tree (2026-10-04)

Tree: copy of `03_percol_cost/track/tree` (b1b8a059 = cdec3cf4 + driver v2) + `05_noahmp_fundamental/track_nm/nomalloc.patch`
(`patch --fuzz=0 -p0`). Build 7706142 -> **d87a3cd0** (recompiled: GpuWaterMainMod, GpuSoilWaterTranspirationMod and their
users). nvdisasm of the device code: malloc/free calls only in glacier `watermainglacier_`, `surfacealbedoglacier_` and Noah
LSM `module_sf_noahlsm_sflx_` (same as the 05 D1 binary); none on the main Noah-MP path.

## Gates (job 7706143; 5 km, 4 A100, 3 steps, history every step; `gates/7706143/cmp.txt`)

| comparison | result |
|---|---|
| ocean, d87a3cd0 vs cdec3cf4 | 279 variables x 4 frames byte identical |
| coastal, d87a3cd0 vs cdec3cf4 | byte identical |
| coastal repeat | byte identical |
| glacier case, d87a3cd0 vs cdec3cf4 | byte identical |

## Performance (mean s/step, 20-minute window, first 3 steps dropped; A = cdec3cf4, B = b1b8a059, C = d87a3cd0)

| case | job | coast A | coast B | coast C | C vs A | ocean C | land penalty C | GPU vs CPU coastal (A -> C) |
|---|---|---:|---:|---:|---:|---:|---:|---|
| 1 km, 8 A100 (4x2, quilted) | 7706144 | 0.39050 | 0.33487 | **0.22534** | **-42.3%** | 0.21763 | +3.5% | 1.05x -> **1.82x** |
| 1 km, 4 A100 (2x2) | 7706147 | 0.69694 | - | **0.40033** | **-42.6%** | 0.38684 | +3.5% | 0.59x -> **1.03x** |
| 2.5 km, 4 A100 (2x2) | 7706146 | 0.23808 | - | **0.14648** | **-38.5%** | 0.14142 | +3.6% | 1.84x -> **2.99x** |
| 5 km, 4 A100 (2x2) | 7706145 | 0.11269 | 0.09793 | **0.07585** | **-32.7%** | 0.07198 | +5.4% | 1.90x -> **2.83x** |

CPU coastal references (PHASE22.md section 4): 0.21466 / 0.43847 / 0.41093 s. Palindrome repeats within 0.7%. Ocean case
unchanged or slightly faster (-0.3..-0.7%). The GPU land penalty is now +3.5..+5.4% (CPU: +0.2..+3.6%): the coastal case
runs at the ocean case's speed relative to the CPU. Layout strips (01) and cross-rank balancing (04) target a penalty that
is now ~8 ms at 1 km 8 A100; they are not needed.

Not done: glacier/Noah LSM malloc sites; 7-day gate; carrier stage; install.

## Glacier + Noah LSM device-malloc fix (2026-10-04) -> binary 43503389

Sites located with `nvdisasm -g` on d87a3cd0: GpuWaterMainGlacierMod (`SoilIce(icol,:) = max(...)`,
`SoilLiqWater(icol,:) = 1.0 - SoilIce(icol,:)`), GpuSurfaceAlbedoGlacierMod (`AlbedoSfcDir/Dif(icol,:) = AlbedoGrdDir/Dif(icol,:)`),
module_sf_noahlsm TRANSP (`REAL GX(NROOT)`, a run-time-sized automatic). Fix: explicit loops; `GX(NSOLD)` (NROOT <= NSOIL <= NSOLD
is enforced in REDPRM/SFLX). Diff `track/glacier_lsm_nomalloc.diff` (originals in `track/orig_glacier_lsm/`). Build 7708700 ->
`track/bin_glac/` **43503389** (d87a3cd0 kept in `track/bin/` and `track/bin_d87a3cd0/`).

Device code of 43503389 (nvdisasm, 1131 functions): **zero** `CALL (malloc)` / `CALL (free)` (same scan finds the 12 sites in d87a3cd0).

Gates (job 7708705, 5 km 4 A100, 3 steps, history every step; `gates/7708705/cmp.txt`), 43503389 vs d87a3cd0:

| comparison | result |
|---|---|
| ocean | 279 variables x 4 frames byte identical |
| coastal (Noah-MP) | byte identical |
| glacier case (198 USGS-24 cells) + repeat | byte identical |
| coastal with Noah LSM (sf_surface_physics = 2) + repeat | 198 variables x 4 frames byte identical |
