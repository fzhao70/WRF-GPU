# Production install 46b9c755 (2026-10-04, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `46b9c755741485f0a0d8a530fbfba5db9a580b53000813d6f183d4c42933a1d5`, real.exe `ceafe8b570f358f3...` (build 7713158, clean) |
| tree | `real_case_multires_derecho_build/build` = 806196dd tree + 14 files from `tracks/C_combined/tree` (T1 v2, T2 inc2, T3, T4 variant D); per-file hashes `real_case_multires_derecho_build/provenance/PHASE23_INSTALL.txt` |
| repo | branch `phase23_sync_reduction`: 12 tracked sources; the 2 `phys/physics_mmm` WSM6 files as `patches/phase23_sync_reduction/*_physics_mmm.patch` (round trip checked) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.806196dd` |
| staging | arms held with HOLD_BINARY during the build and gates (build log: "HELD"); after the gates `stage_bins.sh` staged the 7 ocean arms and the 4 coastal arms were copied by hand; all 11 arms run 46b9c755 |

## Gates (new 46b9c755 vs 806196dd)

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat (4 frames) | 7713164 | all byte identical (`install/cmp_identity.txt`) |
| 1 km 8 A100, history at 20 min: ocean/coastal vs 806196dd and repeats | 7713165 | byte identical |
| 5 km ocean 7-day vs COMB2 reference | 7714793 | **43/43** byte identical (7713166 stopped before WRF on a two-line SHA256SUMS hash check; script fixed in `install/long_5km_7day.pbs`) |
| 5 km coastal 7-day vs cdec3cf4 run 7690828 | 7713167 | **37/37** byte identical |

## Timing (mean s/step, A = 806196dd, C = 46b9c755, A C C A, ocean / coastal)

| case | job | 806196dd | 46b9c755 | change | vs CPU |
|---|---|---:|---:|---:|---:|
| 1 km 8 A100 | 7713168 | 0.21782 / 0.22520 | **0.20080 / 0.20839** | -7.8% / -7.5% | **1.98x / 1.97x** |
| 1 km 4 A100 | 7713169 | 0.38624 / 0.39915 | 0.36492 / 0.37713 | -5.5% / -5.5% | 1.09x / 1.09x |
| 2.5 km 4 A100 | 7713170 | 0.14155 / 0.14617 | 0.13049 / 0.13517 | -7.8% / -7.5% | 3.32x / 3.24x |
| 5 km 4 A100 | 7713171 | 0.07185 / 0.07541 | 0.06393 / 0.06659 | -11.0% / -11.7% | 3.35x / 3.22x |

CPU references: ocean 0.2143 / 0.43278 / 0.39676 s, coastal 0.21466 / 0.43847 / 0.41093 s (5 km / 2.5 km / 1 km).
