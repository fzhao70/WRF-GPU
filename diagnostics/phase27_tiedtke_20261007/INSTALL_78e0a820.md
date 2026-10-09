# Production install 78e0a820 (2026-10-08, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `78e0a82015ada93116e93a3f734954fc2da92941cebc9ccad4e62086eafad9a7`, real.exe `a7c1cc48044c7251` (build 7762573, clean) |
| tree | `real_case_multires_derecho_build/build` = 87a91a8f tree + 4 files from `tracks/TK_C/tree` (`phys/module_cu_tiedtke.F`, `phys/module_cumulus_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F`); hashes `real_case_multires_derecho_build/provenance/PHASE27_INSTALL.txt` |
| repo | branch `phase27_tiedtke`, commit 3138d7a24 (sources) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.87a91a8f` |
| staging | 7 ocean arms held during build and gates, then `stage_bins.sh` (`install/stage_ocean.txt`); 4 coastal arms by hand (`install/stage_coast.txt`); all 11 arms run 78e0a820 |

## Gates (78e0a820 vs 87a91a8f) — `install/cmp_identity.txt`

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat | 7762839 | all byte identical |
| 1 km 8 A100, history at 20 min: ocean / coastal vs 87a91a8f and repeat | 7762841 | byte identical |
| 5 km ocean 7-day vs COMB2 reference | 7762842 | **43/43** byte identical |
| 5 km coastal 7-day vs run 7690828 | 7762843 | **37/37** byte identical |
| Thompson (mp=8) 5 km ocean, coast; wet ocean, wet coast (600 s, history every step) vs tested b51ea44d (7751874, 7751890) | 7762840 | all byte identical |
| Tiedtke (cu=6) dry ocean/coast + repeats, moist ocean/coast, wet ocean/coast + wet coast repeat; KF-Eta (cu=1) dry ocean, moist coast; cu=0 ocean, coast (600 s, history every step, IOFIELDS RAINCV/PRATEC/R*CUTEN) vs tested 1b7ea5e9 (TK_C 7757849) | 7762844 | **13/13** byte identical |

## Timing (mean s/step; A = 87a91a8f, C = 78e0a820)

| case | job | A | C | change |
|---|---|---:|---:|---:|
| production (cu=0) 1 km 8 A100 ocean (A C C) | 7762841 | 0.19917 | 0.19965 / 0.19954 | +0.2% |
| production (cu=0) 1 km 8 A100 coastal | 7762841 | 0.20686 | 0.20695 / 0.20683 | +0.0% |
| Tiedtke (cu=6) 5 km 4 A100 ocean (A C C A) | 7762845 | 0.21550 / 0.22162 | 0.06991 / 0.07019 | -67.9% |
