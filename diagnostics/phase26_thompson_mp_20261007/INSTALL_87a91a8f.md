# Production install 87a91a8f (2026-10-07, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `87a91a8fff3ce55a7962301757ff7bb400940e65809a0bb40c25fceb2d4d5882`, real.exe `ffa53d1e204d128d` (build 7755179, clean) |
| tree | `real_case_multires_derecho_build/build` = 0db34dbe tree + 1 file from `tracks/THOMPSON/tree` (`phys/module_mp_thompson.F`); hashes `real_case_multires_derecho_build/provenance/PHASE26_INSTALL.txt` |
| repo | branch `phase26_thompson_mp`, commit 5015d15c5 (sources) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.0db34dbe` |
| staging | 7 ocean arms held during build and gates, then `stage_bins.sh` (`install/stage_ocean.txt`); 4 coastal arms by hand (`install/stage_coast.txt`); all 11 arms run 87a91a8f |

## Gates (87a91a8f vs 0db34dbe) — `install/cmp_identity.txt`

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat | 7755181 | all byte identical |
| 1 km 8 A100, history at 20 min: ocean / coastal vs 0db34dbe and repeat | 7755183 | byte identical |
| 5 km ocean 7-day vs COMB2 reference | 7755184 | **43/43** byte identical |
| 5 km coastal 7-day vs run 7690828 | 7755185 | **37/37** byte identical |
| Thompson (mp=8) 5 km ocean, coast; wet ocean, wet coast (600 s, history every step) vs tested b51ea44d (7751874, 7751890) | 7755182 | all byte identical |

## Timing (mean s/step; A = 0db34dbe, C = 87a91a8f)

| case | job | A | C | change |
|---|---|---:|---:|---:|
| production (mp=6) 1 km 8 A100 ocean (A C C) | 7755183 | 0.19953 | 0.19959 / 0.19947 | -0.0% |
| production (mp=6) 1 km 8 A100 coastal | 7755183 | 0.20644 | 0.20690 / 0.20670 | +0.2% |
| Thompson (mp=8) 5 km 4 A100 ocean (A C C A) | 7755186 | 0.81390 / 0.85603 | 0.07671 / 0.07670 | -90.8% |
