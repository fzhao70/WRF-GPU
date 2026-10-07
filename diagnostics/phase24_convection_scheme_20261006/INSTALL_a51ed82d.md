# Production install a51ed82d (2026-10-07, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `a51ed82d77b7eabc72e3d3988c370dbc848ad2ff7b221bf2c8893cff93227226`, real.exe `224de3f46989d6cb` (build 7737785, clean) |
| tree | `real_case_multires_derecho_build/build` = 46b9c755 tree + 3 files from `tracks/C_combined/tree` (`phys/module_cu_kfeta.F`, `phys/module_cu_bmj.F`, `dyn_em/module_big_step_utilities_em.F`); hashes `real_case_multires_derecho_build/provenance/PHASE24_INSTALL.txt` |
| repo | branch `phase24_convection_scheme`, commit 1e361f89a (sources) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.46b9c755` |
| staging | 7 ocean arms held (HOLD_BINARY) during build and gates, then `stage_bins.sh` (`install/stage_ocean.txt`); 4 coastal arms copied by hand (`install/stage_coast.txt`); all 11 arms run a51ed82d |

## Gates (a51ed82d vs 46b9c755) — `install/cmp_identity.txt`

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat (3 steps, history every step) | 7737795 | all byte identical |
| cumulus, 600 s: KF / BMJ dry ocean, KF moist ocean + coast, BMJ moist coast vs tested 661d5e39 (C_combined gate 7736100) | 7737796 | all byte identical |
| 1 km 8 A100, history at 20 min: ocean / coastal vs 46b9c755 and repeat | 7737797 | byte identical (t=0 and 20-min frames) |
| 5 km ocean 7-day vs COMB2 reference | 7737798 | **43/43** byte identical |
| 5 km coastal 7-day vs run 7690828 | 7737799 | **37/37** byte identical |

## Timing

Cumulus off (production cases), 5 km 4 A100, mean s/step, A C C A (job 7737800): ocean 0.06421/0.06401 (46b9c755) vs
0.06403/0.06394 (a51ed82d); coastal 0.06656/0.06735 vs 0.06666/0.06660: unchanged. 1 km 8 A100 (7737797): ocean
0.20057 vs 0.20053/0.20081, coastal 0.20810 vs 0.20839/0.20821.
Cumulus on (5 km ocean, tested 661d5e39, `tracks/C_combined/RESULT.md`): KF 0.468 -> 0.076, BMJ 0.438 -> 0.070 s/step
vs the host scheme in 46b9c755; cumulus off 0.0646.
