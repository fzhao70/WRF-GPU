# CONUS 6 km 7-day rerun on production 80e3ce08 (2026-10-13)

Case `real_case_ecearth3_2030_6km_30d_derecho_8a100` (1130x800x51, Thompson, 2030-08-01_00 -> 08-08_00), 8 A100 on
2 nodes (4x2, one quilt server per node), `run_a100.pbs`, job **7807315**: binary 80e3ce08 (`logs/run_7807315_job.log`),
namelist identical to run 7800936 apart from `nio_tasks_per_group` (set by `wrf_quilt_setup`), WRF exit 0, 23156 steps, 8 wrfout files.

## Performance (`infra/perf_conus.py` = `case_comparision/compare_performance.py` parse/summarize, window 08-01..08-08)

CPU = `CPU_WRF/ecearth3_2030_6km_30d` (4 nodes). Per node = speedup x 4/2. Output `performance.md`.

| run | binary | steps | mean step s | main-loop s | total s | speedup | per node |
|---|---|---:|---:|---:|---:|---:|---:|
| CPU 4 nodes | - | 22850 | 1.0396 | 23755.8 | 23780.3 | 1 | - |
| GPU 7792233 | 6432b880 | 23156 | 0.3150 | 7294.9 | 7312.0 | 3.25 | 6.50 |
| GPU 7800936 | 54f923a7 | 23156 | 0.2758 | 6386.4 | 6403.5 | 3.71 | 7.43 |
| **GPU 7807315** | **80e3ce08** | 23156 | **0.2280** | **5280.5** | **5297.6** | **4.49** | **8.98** |

Main loop vs 7800936: -17.3 %; vs 7792233: -27.6 %.

## Correctness vs run 7800936 (54f923a7), `combined/infra/cmp_th2.py` via `infra/cmp.pbs`, job 7807944

All 8 wrfout files (57 frames): **GATE PASS 8/8**. Every variable except TH2 bit identical in every frame, global
attributes equal; TH2 max **2 ULP**, identical in the first frame, 154,035 differing point-frames in total
(2,602-2,912 of 902,071 points per full frame). Per-file results `logs/cmp/c7d_<date>.txt`, verdicts
`logs/cmp/verdicts_7807944.txt`.
