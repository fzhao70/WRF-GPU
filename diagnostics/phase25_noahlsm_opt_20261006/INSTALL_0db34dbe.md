# Production install 0db34dbe (2026-10-07, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `0db34dbe99879f43d9a4e8fa50f71d5240853da5e707b0236b73ec062eb63978`, real.exe `e12caa0f09c05588` (build 7747348, clean) |
| tree | `real_case_multires_derecho_build/build` = a51ed82d tree + 2 files from `tracks/H_host/tree` (`phys/module_sf_noahdrv.F`, `phys/module_surface_driver.F`); hashes `real_case_multires_derecho_build/provenance/PHASE25_INSTALL.txt` |
| repo | branch `phase25_noahlsm_opt`, commit 06ae775cc (sources) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.a51ed82d` |
| staging | 7 ocean arms held during build and gates, then `stage_bins.sh` (`install/stage_ocean.txt`); 4 coastal arms by hand (`install/stage_coast.txt`); all 11 arms run 0db34dbe |

## Gates (0db34dbe vs a51ed82d) — `install/cmp_identity.txt`

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat | 7747354 | all byte identical |
| 1 km 8 A100, history at 20 min: ocean / coastal vs a51ed82d and repeat | 7747355 | byte identical |
| 5 km ocean 7-day vs COMB2 reference | 7747356 | **43/43** byte identical |
| 5 km coastal 7-day vs run 7690828 | 7747357 | **37/37** byte identical |

The tested track binary bd8e5625 also passed a restart check (wrfrst incl. RA byte identical to base; `tracks/H_host/RESULT.md`).

## Timing (mean s/step; A = a51ed82d, C = 0db34dbe)

| case | job | A | C | change |
|---|---|---:|---:|---:|
| Noah LSM 5 km 4 A100 ocean (A C C A) | 7747358 | 0.06373 / 0.06354 | 0.06102 / 0.06143 | -3.8% |
| Noah LSM 5 km 4 A100 coastal | 7747358 | 0.06567 / 0.06509 | 0.06194 / 0.06163 | -5.5% |
| Noah LSM 1 km 8 A100 coastal (A C C A) | 7747359 | 0.20150 / 0.20166 | 0.19518 / 0.19500 | -3.2% |
| production Noah-MP 1 km 8 A100 ocean (A C C) | 7747355 | 0.20058 | 0.19949 / 0.19944 | -0.6% |
| production Noah-MP 1 km 8 A100 coastal | 7747355 | 0.20799 | 0.20715 / 0.20679 | -0.5% |
