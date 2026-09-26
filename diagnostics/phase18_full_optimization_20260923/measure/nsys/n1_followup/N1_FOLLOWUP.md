# N1 follow-up: GPU faults, addresses, source, and launch geometry

Analysis only. The model, trace databases, and run inputs were read without modification. All scripts use the Python standard library. SQLite readers use `mode=ro&immutable=1`, `uri=True`, `PRAGMA query_only=ON`, and `PRAGMA temp_store=MEMORY`; outputs remain in this workspace.

## Scope and attribution method

Trace inputs: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582619.desched1/1km/traces/rank{0,1,2,3}.sqlite`. Source inputs: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.{f90,F}` and `module_diffusion_em.{f90,F}`. The existing `../results/1km_jump.md`, `../summarize_jump.py`, and `../trace_common.py` were read first. The supplied files define the source under analysis; the trace does not establish binary/source build identity by itself.

Complete chronological `solve_em_step` NVTX ranges define steps 1–12. Early means steps 1–3; late means steps 5–12; step 4 is retained in per-step results but omitted from the window comparison. The pooled means have denominators 12 and 32 rank-steps respectively, including zero contributions. Step 1 includes startup work, so steps 2–3 are also reported as a steady early comparison. Window constants and derived prose values are saved in `out/report_facts.json`; per-rank timestamps, complete capture counts, device identities, and input file identities are in `out/metadata_rank*.json`.

Intervals are half-open `[start,end)` in integer nanoseconds. Each GPU fault record belongs to the step containing its start. A fault is attributed only when exactly one kernel on the same `(globalPid, deviceId)` contains that start timestamp. No nearest-kernel assignment, cross-rank address matching, or fallback assignment by overlapping fault duration is used. Kernel durations sum individual GPU intervals clipped to the step; launch counts belong to their start step. Faults are the sum of `numberOfPageFaults`; a record is a separate grouped observation and its count is not converted to bytes. A record exposes one address, so its count does not reveal additional addresses or a migrated extent.

The partition contains 238,295 records and 3,740,504 weighted faults. Exactly 237,919 records are uniquely assigned; 376 records (376 weighted faults) have no active same-process/device kernel. There are 0 concurrent-kernel ambiguities. The unique assignment covers 99.98995% of weighted faults. Unmatched observations are preserved in the raw CSV and cannot honestly be assigned to a kernel. The GPU-memset check also did not explain them. For 129 records, service ends after the start-attributed kernel; this does not change their owner. Evidence: `out/fault_metrics.json`, `out/support_metrics.json`, `out/unmatched_faults.csv`, and `out/coverage.csv`.

The exporter uses device ID zero within each rank file; process IDs are retained, so equal device IDs never merge ranks. These are instrumented durations, not estimates of uninstrumented performance. The RSL timing log includes work outside the NVTX range, especially during startup.

## Faults by kernel

The following kernels are ranked by total late-window weighted faults across all ranks. Kernel milliseconds are the sum of all launches per rank/step, not the mean duration of one launch.

Evidence: `out/top15_faults.md`.

| Kernel | Early faults/rank/step | Late faults/rank/step | Early kernel ms/rank/step | Late kernel ms/rank/step |
| --- | --- | --- | --- | --- |
| module_big_step_utilities_em_zero_tend_4708_gpu | 22952.42 | 11963.56 | 419.175 | 189.102 |
| module_advect_em_advect_scalar_pd_7854_gpu | 3627.25 | 9349.28 | 40.337 | 111.342 |
| module_advect_em_advect_scalar_pd_7870_gpu | 4.92 | 7690.88 | 1.246 | 96.868 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0.00 | 5801.44 | 2.603 | 71.389 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0.00 | 5587.41 | 1.137 | 73.023 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0.00 | 4805.19 | 2.511 | 154.174 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 309.92 | 2480.91 | 18.245 | 51.083 |
| module_big_step_utilities_em_initialize_moist_old_6765_gpu | 1477.33 | 1391.66 | 26.279 | 18.102 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 496.33 | 1295.09 | 6.591 | 25.934 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 141.83 | 1252.28 | 6.534 | 25.797 |
| module_diffusion_em_smag2d_km_2124_gpu | 1709.42 | 954.09 | 29.620 | 1.734 |
| module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 936.08 | 940.94 | 4.745 | 4.615 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 4.50 | 899.28 | 0.771 | 19.166 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.00 | 862.62 | 0.370 | 18.952 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 0.00 | 612.81 | 0.325 | 8.894 |

### Same top kernels, per rank

Evidence: `out/top15_by_rank.md`.

| Rank | Kernel | Early faults/rank/step | Late faults/rank/step | Early kernel ms/rank/step | Late kernel ms/rank/step |
| --- | --- | --- | --- | --- | --- |
| 0 | module_big_step_utilities_em_zero_tend_4708_gpu | 26210.00 | 11847.38 | 423.194 | 191.681 |
| 1 | module_big_step_utilities_em_zero_tend_4708_gpu | 20149.67 | 11936.50 | 400.363 | 185.837 |
| 2 | module_big_step_utilities_em_zero_tend_4708_gpu | 21973.33 | 11912.12 | 432.006 | 191.522 |
| 3 | module_big_step_utilities_em_zero_tend_4708_gpu | 23476.67 | 12158.25 | 421.136 | 187.367 |
| 0 | module_advect_em_advect_scalar_pd_7854_gpu | 3566.33 | 9620.25 | 38.860 | 115.630 |
| 1 | module_advect_em_advect_scalar_pd_7854_gpu | 3687.33 | 8866.62 | 38.661 | 100.825 |
| 2 | module_advect_em_advect_scalar_pd_7854_gpu | 3636.00 | 9761.62 | 42.459 | 122.829 |
| 3 | module_advect_em_advect_scalar_pd_7854_gpu | 3619.33 | 9148.62 | 41.369 | 106.082 |
| 0 | module_advect_em_advect_scalar_pd_7870_gpu | 0.00 | 9121.12 | 1.211 | 117.142 |
| 1 | module_advect_em_advect_scalar_pd_7870_gpu | 0.00 | 6332.50 | 1.208 | 72.768 |
| 2 | module_advect_em_advect_scalar_pd_7870_gpu | 11.33 | 9305.00 | 1.300 | 122.102 |
| 3 | module_advect_em_advect_scalar_pd_7870_gpu | 8.33 | 6004.88 | 1.263 | 75.458 |
| 0 | module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0.00 | 11817.50 | 2.605 | 137.851 |
| 1 | module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0.00 | 0.00 | 2.606 | 2.611 |
| 2 | module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0.00 | 11388.25 | 2.606 | 142.485 |
| 3 | module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0.00 | 0.00 | 2.596 | 2.609 |
| 0 | module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0.00 | 9853.88 | 1.139 | 128.228 |
| 1 | module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0.00 | 1189.38 | 1.139 | 16.904 |
| 2 | module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0.00 | 10037.88 | 1.135 | 129.901 |
| 3 | module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0.00 | 1268.50 | 1.136 | 17.057 |
| 0 | module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0.00 | 4935.38 | 2.506 | 197.236 |
| 1 | module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0.00 | 4680.75 | 2.512 | 107.475 |
| 2 | module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0.00 | 4827.62 | 2.505 | 200.454 |
| 3 | module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0.00 | 4777.00 | 2.520 | 111.531 |
| 0 | module_diffusion_em_cal_titau_12_21_5785_gpu | 7.00 | 2284.88 | 17.922 | 56.774 |
| 1 | module_diffusion_em_cal_titau_12_21_5785_gpu | 11.00 | 2623.88 | 17.184 | 44.291 |
| 2 | module_diffusion_em_cal_titau_12_21_5785_gpu | 19.00 | 2323.25 | 19.049 | 57.616 |
| 3 | module_diffusion_em_cal_titau_12_21_5785_gpu | 1202.67 | 2691.62 | 18.824 | 45.649 |
| 0 | module_big_step_utilities_em_initialize_moist_old_6765_gpu | 1509.33 | 1356.38 | 25.694 | 17.778 |
| 1 | module_big_step_utilities_em_initialize_moist_old_6765_gpu | 1467.00 | 1429.12 | 25.094 | 17.484 |
| 2 | module_big_step_utilities_em_initialize_moist_old_6765_gpu | 1466.00 | 1424.62 | 27.614 | 18.532 |
| 3 | module_big_step_utilities_em_initialize_moist_old_6765_gpu | 1467.00 | 1356.50 | 26.714 | 18.615 |
| 0 | module_diffusion_em_cal_titau_23_32_6098_gpu | 549.67 | 1244.75 | 6.599 | 28.530 |
| 1 | module_diffusion_em_cal_titau_23_32_6098_gpu | 438.33 | 1321.00 | 6.240 | 22.269 |
| 2 | module_diffusion_em_cal_titau_23_32_6098_gpu | 413.67 | 1241.38 | 6.805 | 29.606 |
| 3 | module_diffusion_em_cal_titau_23_32_6098_gpu | 583.67 | 1373.25 | 6.720 | 23.331 |
| 0 | module_diffusion_em_cal_titau_13_31_5939_gpu | 0.00 | 1259.12 | 6.457 | 28.437 |
| 1 | module_diffusion_em_cal_titau_13_31_5939_gpu | 0.00 | 1218.75 | 6.490 | 22.118 |
| 2 | module_diffusion_em_cal_titau_13_31_5939_gpu | 0.00 | 1261.12 | 6.619 | 29.491 |
| 3 | module_diffusion_em_cal_titau_13_31_5939_gpu | 567.33 | 1270.12 | 6.570 | 23.142 |
| 0 | module_diffusion_em_smag2d_km_2124_gpu | 1818.00 | 963.50 | 29.469 | 1.798 |
| 1 | module_diffusion_em_smag2d_km_2124_gpu | 1851.33 | 1103.62 | 28.652 | 1.696 |
| 2 | module_diffusion_em_smag2d_km_2124_gpu | 1620.00 | 815.38 | 30.231 | 1.578 |
| 3 | module_diffusion_em_smag2d_km_2124_gpu | 1548.33 | 933.88 | 30.129 | 1.864 |
| 0 | module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 938.00 | 946.12 | 4.782 | 4.652 |
| 1 | module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 933.00 | 940.38 | 4.555 | 4.495 |
| 2 | module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 938.00 | 942.88 | 4.796 | 4.603 |
| 3 | module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 935.33 | 934.38 | 4.849 | 4.712 |
| 0 | module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 4.33 | 1179.62 | 0.805 | 28.653 |
| 1 | module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 2.67 | 616.12 | 0.755 | 9.265 |
| 2 | module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 2.67 | 1183.38 | 0.730 | 29.247 |
| 3 | module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 8.33 | 618.00 | 0.796 | 9.498 |
| 0 | module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.00 | 1189.88 | 0.369 | 28.656 |
| 1 | module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.00 | 545.88 | 0.370 | 8.925 |
| 2 | module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.00 | 1152.00 | 0.370 | 29.191 |
| 3 | module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.00 | 562.75 | 0.372 | 9.034 |
| 0 | module_diffusion_em_cal_titau_12_21_5830_gpu | 0.00 | 1203.00 | 0.325 | 17.109 |
| 1 | module_diffusion_em_cal_titau_12_21_5830_gpu | 0.00 | 0.00 | 0.326 | 0.327 |
| 2 | module_diffusion_em_cal_titau_12_21_5830_gpu | 0.00 | 1248.25 | 0.325 | 17.813 |
| 3 | module_diffusion_em_cal_titau_12_21_5830_gpu | 0.00 | 0.00 | 0.326 | 0.327 |

### Kernels with the largest increase in summed duration

The growing set is the top twenty positive changes in mean GPU duration using the requested windows. This reproduces the earlier summary and defines the address-analysis set; it includes all specifically requested source locations.

Evidence: `out/growing20.md`.

| Kernel | Early faults/rank/step | Late faults/rank/step | Early kernel ms/rank/step | Late kernel ms/rank/step | Time ratio |
| --- | --- | --- | --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0.00 | 4805.19 | 2.511 | 154.174 | 61.399 |
| module_advect_em_advect_scalar_pd_7870_gpu | 4.92 | 7690.88 | 1.246 | 96.868 | 77.769 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0.00 | 5587.41 | 1.137 | 73.023 | 64.215 |
| module_advect_em_advect_scalar_pd_7854_gpu | 3627.25 | 9349.28 | 40.337 | 111.342 | 2.760 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0.00 | 5801.44 | 2.603 | 71.389 | 27.421 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 309.92 | 2480.91 | 18.245 | 51.083 | 2.800 |
| module_advect_em_advect_scalar_pd_7715_gpu | 1.50 | 432.69 | 0.048 | 27.019 | 561.855 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 496.33 | 1295.09 | 6.591 | 25.934 | 3.935 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 141.83 | 1252.28 | 6.534 | 25.797 | 3.948 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.00 | 862.62 | 0.370 | 18.952 | 51.202 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 4.50 | 899.28 | 0.771 | 19.166 | 24.844 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 0.00 | 605.22 | 0.363 | 17.878 | 49.254 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 3.58 | 502.06 | 0.424 | 9.607 | 22.636 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 0.00 | 612.81 | 0.325 | 8.894 | 27.343 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 0.00 | 562.69 | 0.163 | 8.480 | 52.011 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0.00 | 11.44 | 0.858 | 3.239 | 3.773 |
| module_advect_em_advect_scalar_pd_6676_gpu | 0.00 | 49.31 | 0.019 | 0.792 | 40.727 |
| module_advect_em_advect_scalar_pd_6618_gpu | 0.00 | 17.88 | 0.019 | 0.648 | 34.852 |
| module_diffusion_em_calculate_n2_1673_gpu | 38.00 | 48.81 | 0.780 | 1.119 | 1.434 |
| module_advect_em_advect_scalar_pd_6657_gpu | 0.00 | 21.06 | 0.015 | 0.343 | 23.201 |

The growing set rises from 4627.83 to 42888.34 faults/rank/step and from 83.361 to 725.743 ms/rank/step. Excluding startup, its early fault mean is 95.50. Thus the growing kernels are taking the new faults. The largest late fault source, `zero_tend`, is a pre-existing fault workload and does not itself explain the growth. Evidence: `out/fault_metrics.json` and `out/top15_faults.md`.

### Onset by rank, including allocation/free calls

Managed allocations and frees rise together at the slowdown. These API records prove allocation churn, but contain neither returned pointer nor allocation size, so their mapping to scratch arrays remains an inference. Raw calls, return codes, correlations, and durations: `out/allocator_api_records.csv`.

Evidence: `out/growth_steps.md`.

| Rank | Step | Wall ms | All kernel ms | Growing kernels ms | Growing-kernel faults | Managed allocs | Frees |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | 1 | 25974.620 | 23430.490 | 215.121 | 12348 | 107 | 18 |
| 0 | 2 | 1708.908 | 1035.489 | 15.262 | 90 | 3 | 3 |
| 0 | 3 | 1626.031 | 916.918 | 14.044 | 75 | 5 | 5 |
| 0 | 4 | 2449.135 | 1719.234 | 799.040 | 43966 | 78 | 78 |
| 0 | 5 | 2680.256 | 1914.750 | 993.160 | 61078 | 96 | 96 |
| 0 | 6 | 2729.794 | 1910.585 | 990.331 | 54067 | 96 | 96 |
| 0 | 7 | 2723.359 | 1916.486 | 990.582 | 59054 | 96 | 96 |
| 0 | 8 | 2643.010 | 1916.718 | 1000.738 | 41023 | 96 | 96 |
| 0 | 9 | 2712.683 | 1912.896 | 992.572 | 61621 | 96 | 96 |
| 0 | 10 | 2662.080 | 1917.465 | 988.734 | 61269 | 96 | 96 |
| 0 | 11 | 2677.902 | 1927.905 | 1007.368 | 60090 | 96 | 96 |
| 0 | 12 | 2670.778 | 1917.903 | 991.591 | 59889 | 96 | 96 |
| 1 | 1 | 25974.622 | 23129.559 | 211.209 | 12377 | 107 | 18 |
| 1 | 2 | 1710.714 | 1011.808 | 14.919 | 74 | 3 | 3 |
| 1 | 3 | 1626.978 | 906.341 | 14.116 | 59 | 4 | 4 |
| 1 | 4 | 2450.497 | 905.471 | 13.844 | 79 | 5 | 5 |
| 1 | 5 | 2680.842 | 902.996 | 13.764 | 61 | 5 | 5 |
| 1 | 6 | 2730.142 | 1087.945 | 196.698 | 16752 | 23 | 23 |
| 1 | 7 | 2725.338 | 1086.939 | 198.417 | 16287 | 23 | 23 |
| 1 | 8 | 2643.571 | 1360.308 | 472.162 | 33088 | 42 | 42 |
| 1 | 9 | 2714.212 | 1357.262 | 469.606 | 38798 | 42 | 42 |
| 1 | 10 | 2664.120 | 1559.299 | 657.473 | 38388 | 60 | 60 |
| 1 | 11 | 2672.164 | 1576.531 | 652.841 | 37979 | 60 | 60 |
| 1 | 12 | 2671.966 | 1731.482 | 809.374 | 44187 | 78 | 78 |
| 2 | 1 | 25974.178 | 23376.857 | 229.501 | 12145 | 107 | 18 |
| 2 | 2 | 1710.893 | 1050.114 | 15.478 | 119 | 3 | 3 |
| 2 | 3 | 1626.134 | 922.488 | 14.957 | 108 | 5 | 5 |
| 2 | 4 | 2450.220 | 1761.776 | 831.891 | 45511 | 78 | 78 |
| 2 | 5 | 2680.655 | 1958.527 | 1029.837 | 63176 | 96 | 96 |
| 2 | 6 | 2729.235 | 1940.468 | 1018.366 | 59947 | 96 | 96 |
| 2 | 7 | 2725.414 | 1942.905 | 1027.916 | 47662 | 96 | 96 |
| 2 | 8 | 2643.113 | 1955.969 | 1029.962 | 42387 | 96 | 96 |
| 2 | 9 | 2713.633 | 1971.546 | 1045.202 | 62757 | 96 | 96 |
| 2 | 10 | 2663.656 | 1949.737 | 1026.273 | 62951 | 96 | 96 |
| 2 | 11 | 2668.260 | 1929.619 | 1007.228 | 61206 | 96 | 96 |
| 2 | 12 | 2671.892 | 1933.243 | 1014.077 | 60685 | 96 | 96 |
| 3 | 1 | 25974.178 | 23248.770 | 225.375 | 17900 | 107 | 18 |
| 3 | 2 | 1710.894 | 1035.121 | 15.527 | 130 | 3 | 3 |
| 3 | 3 | 1626.176 | 917.586 | 14.821 | 109 | 4 | 4 |
| 3 | 4 | 2450.510 | 921.441 | 14.720 | 91 | 5 | 5 |
| 3 | 5 | 2680.559 | 917.381 | 14.391 | 74 | 5 | 5 |
| 3 | 6 | 2729.317 | 1115.971 | 213.901 | 18127 | 23 | 23 |
| 3 | 7 | 2725.502 | 1110.799 | 210.582 | 16916 | 23 | 23 |
| 3 | 8 | 2643.236 | 1412.217 | 510.868 | 30172 | 42 | 42 |
| 3 | 9 | 2713.694 | 1413.673 | 507.290 | 40190 | 42 | 42 |
| 3 | 10 | 2663.598 | 1572.092 | 663.110 | 38414 | 60 | 60 |
| 3 | 11 | 2666.134 | 1570.349 | 660.755 | 39134 | 60 | 60 |
| 3 | 12 | 2671.936 | 1738.559 | 818.596 | 44998 | 78 | 78 |

### Fault service overlaps the extended kernels

For this supplementary table, all GPU fault intervals are unioned per process/device and intersected with each kernel. Carry-in fault service is included even if the record started in a preceding kernel. This is temporal overlap, not additive stall time or a causal decomposition; it explains why an occasional slow launch can have no start-attributed faults.

Evidence: `out/fault_span_overlap.md`.

| Kernel | Steps 2–3 ms | Steps 5–12 ms | Early fault-span overlap ms | Late fault-span overlap ms |
| --- | --- | --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 2.514 | 154.174 | 0.000 | 142.984 |
| module_advect_em_advect_scalar_pd_7870_gpu | 1.239 | 96.868 | 0.065 | 86.733 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 1.137 | 73.023 | 0.000 | 70.143 |
| module_advect_em_advect_scalar_pd_7854_gpu | 1.505 | 111.342 | 0.118 | 99.378 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 2.603 | 71.389 | 0.000 | 64.579 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 1.063 | 51.083 | 0.672 | 44.140 |
| module_advect_em_advect_scalar_pd_7715_gpu | 0.053 | 27.019 | 0.021 | 25.368 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 0.213 | 25.934 | 0.000 | 23.802 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 0.194 | 25.797 | 0.000 | 24.875 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.366 | 18.952 | 0.000 | 15.924 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 0.678 | 19.166 | 0.309 | 16.967 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 0.357 | 17.878 | 0.000 | 15.810 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 0.405 | 9.607 | 0.043 | 6.229 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 0.324 | 8.894 | 0.000 | 7.480 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 0.163 | 8.480 | 0.000 | 7.262 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0.857 | 3.239 | 0.000 | 2.227 |
| module_advect_em_advect_scalar_pd_6676_gpu | 0.019 | 0.792 | 0.000 | 0.718 |
| module_advect_em_advect_scalar_pd_6618_gpu | 0.017 | 0.648 | 0.000 | 0.610 |
| module_diffusion_em_calculate_n2_1673_gpu | 1.168 | 1.119 | 1.157 | 1.035 |
| module_advect_em_advect_scalar_pd_6657_gpu | 0.015 | 0.343 | 0.000 | 0.299 |
| module_advect_em_advect_scalar_pd_7895_gpu | 0.879 | 0.886 | 0.000 | 0.000 |

Late growing-kernel time overlaps fault service for 656.562 of 725.743 ms/rank/step (90.47%). The separate limiter kernel at `.f90:7895` has 0 early and 0 late attributed faults; its requested-window duration is 0.880 versus 0.886 ms/rank/step. Evidence: `out/support_metrics.json` and `out/kernel_windows.csv`.

### Migration bytes during the growing kernels

UVM transfers are classified from `ENUM_CUDA_MEMCPY_OPER`. A transfer belongs to the unique active kernel at its start on the same process/device; this table is temporal, without an address-match requirement. It demonstrates why fault growth need not be visible as increasing migration bytes.

Evidence: `out/kernel_migration.md`.

| Kernel | Early HtoD B/rank/step | Late HtoD B/rank/step | Early DtoH B/rank/step | Late DtoH B/rank/step |
| --- | --- | --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_advect_em_advect_scalar_pd_7870_gpu | 38229.33 | 14336.00 | 0.00 | 0.00 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_advect_em_advect_scalar_pd_7854_gpu | 49152.00 | 0.00 | 0.00 | 0.00 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 169301.33 | 18432.00 | 0.00 | 0.00 |
| module_advect_em_advect_scalar_pd_7715_gpu | 0.00 | 63488.00 | 0.00 | 0.00 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 0.00 | 83968.00 | 0.00 | 0.00 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_advect_em_advect_scalar_pd_6676_gpu | 0.00 | 0.00 | 0.00 | 0.00 |
| module_advect_em_advect_scalar_pd_6618_gpu | 0.00 | 3072.00 | 0.00 | 0.00 |
| module_diffusion_em_calculate_n2_1673_gpu | 873813.33 | 1146880.00 | 0.00 | 0.00 |
| module_advect_em_advect_scalar_pd_6657_gpu | 0.00 | 0.00 | 0.00 | 0.00 |

## Fault addresses and host/device exchanges

Address regions use `floor(address / 2097152) * 2097152`: binary 2 MiB, called “2 MB regions” in the request. Regions are keyed by rank, process, and device. A region is a coarse address bin, not an allocation identity. A repeated bin can contain different pages or successive allocations at a recycled address; a newly faulted bin is not proof of a newly allocated object. “New” below means first observed among the selected growing kernels since the beginning of the analyzed steps.

A CPU event touches its address bin. A DtoH record touches every bin intersecting `[virtualAddress, virtualAddress + bytes)`. CPU faults have no device column, so only same-process events are considered for the one active device recorded in that rank. A strict gap requires a completed faulting kernel, then a CPU fault or completed DtoH transfer, then a subsequent faulting kernel in the same step and region. The supplemental any-kernel-to-growing-kernel check also found no such same-step gap. The exact-address version additionally requires the recorded address in both GPU fault sets; it avoids inferring page identity merely from a shared region.

Evidence: `out/address_summary.md`.

| Rank | Distinct late regions | Fault every late step | Also fault early | CPU-touch regions in same step | DtoH regions in same step | Strict-gap regions | Exact-address strict-gap regions |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | 146 | 145 | 1 | 1 | 1 | 0 | 0 |
| 1 | 206 | 1 | 2 | 2 | 2 | 0 | 0 |
| 2 | 435 | 29 | 1 | 1 | 1 | 0 | 0 |
| 3 | 234 | 1 | 2 | 2 | 2 | 0 | 0 |

### Repeated regions versus newly observed regions

Evidence: `out/address_steps.md`.

| Rank | Step | Regions | New since preceding steps | Repeat previous step | Weighted faults | Records |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 5 | 146 | 29 | 117 | 61078 | 4711 |
| 0 | 6 | 145 | 0 | 145 | 54067 | 4197 |
| 0 | 7 | 146 | 0 | 145 | 59054 | 4558 |
| 0 | 8 | 146 | 0 | 146 | 41023 | 3313 |
| 0 | 9 | 146 | 0 | 146 | 61621 | 4834 |
| 0 | 10 | 146 | 0 | 146 | 61269 | 4783 |
| 0 | 11 | 146 | 0 | 146 | 60090 | 4735 |
| 0 | 12 | 146 | 0 | 146 | 59889 | 4631 |
| 1 | 5 | 1 | 0 | 1 | 61 | 5 |
| 1 | 6 | 31 | 29 | 1 | 16752 | 1083 |
| 1 | 7 | 31 | 29 | 2 | 16287 | 1032 |
| 1 | 8 | 61 | 59 | 2 | 33088 | 2234 |
| 1 | 9 | 59 | 0 | 59 | 38798 | 2591 |
| 1 | 10 | 102 | 29 | 44 | 38388 | 3085 |
| 1 | 11 | 88 | 29 | 59 | 37979 | 3081 |
| 1 | 12 | 117 | 29 | 88 | 44187 | 3575 |
| 2 | 5 | 174 | 74 | 100 | 63176 | 4720 |
| 2 | 6 | 175 | 29 | 146 | 59947 | 4534 |
| 2 | 7 | 232 | 87 | 145 | 47662 | 3705 |
| 2 | 8 | 168 | 29 | 138 | 42387 | 3288 |
| 2 | 9 | 175 | 29 | 139 | 62757 | 4763 |
| 2 | 10 | 175 | 29 | 146 | 62951 | 4752 |
| 2 | 11 | 175 | 29 | 146 | 61206 | 4722 |
| 2 | 12 | 175 | 29 | 146 | 60685 | 4639 |
| 3 | 5 | 2 | 0 | 2 | 74 | 8 |
| 3 | 6 | 31 | 29 | 2 | 18127 | 1113 |
| 3 | 7 | 31 | 0 | 31 | 16916 | 1059 |
| 3 | 8 | 60 | 58 | 2 | 30172 | 1986 |
| 3 | 9 | 88 | 29 | 59 | 40190 | 2599 |
| 3 | 10 | 88 | 58 | 30 | 38414 | 3077 |
| 3 | 11 | 88 | 0 | 88 | 39134 | 3090 |
| 3 | 12 | 117 | 58 | 59 | 44998 | 3600 |

Rank 0 stabilizes after the initial expansion. The other ranks combine recurring regions with turnover; the per-kernel table below shows, for example, the changing advection scratch region sets on rank 2. These are recurrent faults, but the address observations do not establish migration thrashing.

### Region sets for each growing kernel and rank

Evidence: `out/address_by_kernel.md`.

| Kernel | Rank | Distinct late regions | Every late step | Repeated in multiple late steps | Also early | Regions in steps 5/6/7/8/9/10/11/12 | Distinct recorded addresses |
| --- | --- | --- | --- | --- | --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0 | 43 | 31 | 35 | 0 | 32/34/34/33/32/34/33/32 | 638 |
| module_advect_em_advect_scalar_pd_7870_gpu | 0 | 29 | 29 | 29 | 0 | 29/29/29/29/29/29/29/29 | 210 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0 | 29 | 29 | 29 | 0 | 29/29/29/29/29/29/29/29 | 410 |
| module_advect_em_advect_scalar_pd_7854_gpu | 0 | 29 | 29 | 29 | 0 | 29/29/29/29/29/29/29/29 | 207 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0 | 29 | 29 | 29 | 0 | 29/29/29/29/29/29/29/29 | 203 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 0 | 58 | 0 | 57 | 0 | 46/0/46/41/43/46/43/45 | 337 |
| module_advect_em_advect_scalar_pd_7715_gpu | 0 | 28 | 12 | 28 | 0 | 22/18/20/20/22/19/20/23 | 243 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 0 | 45 | 0 | 35 | 0 | 33/33/35/0/34/34/33/32 | 201 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 0 | 36 | 26 | 32 | 0 | 33/31/32/28/32/33/32/32 | 206 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0 | 38 | 3 | 30 | 0 | 31/25/31/3/31/32/29/31 | 179 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 0 | 39 | 0 | 29 | 0 | 33/0/31/29/31/30/29/30 | 175 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 0 | 47 | 0 | 36 | 0 | 34/34/32/0/34/32/32/32 | 253 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 0 | 29 | 0 | 29 | 0 | 29/16/5/0/29/29/29/15 | 170 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 0 | 29 | 0 | 29 | 0 | 29/0/29/29/29/29/29/29 | 186 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 0 | 29 | 0 | 29 | 0 | 29/29/29/0/29/29/29/29 | 168 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0 | 6 | 5 | 6 | 0 | 6/5/5/6/5/6/6/5 | 7 |
| module_advect_em_advect_scalar_pd_6676_gpu | 0 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_advect_em_advect_scalar_pd_6618_gpu | 0 | 1 | 1 | 1 | 0 | 1/1/1/1/1/1/1/1 | 5 |
| module_diffusion_em_calculate_n2_1673_gpu | 0 | 1 | 0 | 1 | 1 | 1/0/1/1/1/1/1/1 | 7 |
| module_advect_em_advect_scalar_pd_6657_gpu | 0 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 1 | 116 | 0 | 39 | 0 | 0/0/0/29/29/38/32/36 | 959 |
| module_advect_em_advect_scalar_pd_7870_gpu | 1 | 116 | 0 | 29 | 0 | 0/0/0/29/29/29/29/29 | 625 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 1 | 29 | 0 | 0 | 0 | 0/0/0/0/0/0/0/29 | 188 |
| module_advect_em_advect_scalar_pd_7854_gpu | 1 | 174 | 0 | 29 | 0 | 0/29/29/29/29/29/29/29 | 942 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 1 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 1 | 181 | 0 | 75 | 0 | 0/29/29/43/42/43/42/42 | 794 |
| module_advect_em_advect_scalar_pd_7715_gpu | 1 | 68 | 0 | 1 | 0 | 0/1/1/1/0/22/23/21 | 192 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 1 | 180 | 0 | 46 | 0 | 0/29/29/34/32/33/36/33 | 722 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 1 | 179 | 0 | 34 | 0 | 0/29/29/28/33/31/32/31 | 695 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 1 | 77 | 0 | 1 | 0 | 0/0/0/0/0/29/29/20 | 297 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 1 | 88 | 0 | 1 | 0 | 0/0/1/1/0/29/29/29 | 347 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 1 | 87 | 0 | 2 | 0 | 0/0/0/0/0/29/29/31 | 325 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 1 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 1 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 1 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_advect_em_advect_scalar_pd_6768_gpu | 1 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_advect_em_advect_scalar_pd_6676_gpu | 1 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_advect_em_advect_scalar_pd_6618_gpu | 1 | 1 | 0 | 0 | 0 | 0/0/0/0/0/0/0/1 | 2 |
| module_diffusion_em_calculate_n2_1673_gpu | 1 | 1 | 1 | 1 | 1 | 1/1/1/1/1/1/1/1 | 8 |
| module_advect_em_advect_scalar_pd_6657_gpu | 1 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 2 | 91 | 0 | 67 | 0 | 34/33/34/36/39/34/35/34 | 970 |
| module_advect_em_advect_scalar_pd_7870_gpu | 2 | 87 | 0 | 58 | 0 | 29/29/58/29/29/29/29/29 | 486 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 2 | 58 | 0 | 58 | 0 | 29/29/29/29/29/29/29/29 | 537 |
| module_advect_em_advect_scalar_pd_7854_gpu | 2 | 261 | 0 | 0 | 0 | 29/29/58/29/29/29/29/29 | 1305 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 2 | 58 | 0 | 58 | 0 | 29/29/29/29/29/29/29/29 | 351 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 2 | 246 | 0 | 33 | 0 | 40/42/0/35/42/44/41/60 | 1061 |
| module_advect_em_advect_scalar_pd_7715_gpu | 2 | 73 | 0 | 50 | 0 | 26/24/36/18/26/22/21/21 | 353 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 2 | 227 | 0 | 10 | 0 | 35/38/34/0/31/34/32/36 | 847 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 2 | 237 | 0 | 10 | 0 | 31/36/32/26/33/32/32/29 | 895 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 2 | 66 | 0 | 60 | 0 | 30/24/29/0/30/33/31/29 | 294 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 2 | 92 | 0 | 62 | 0 | 31/31/0/31/29/30/30/31 | 415 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 2 | 82 | 0 | 60 | 0 | 35/32/31/0/31/34/34/32 | 363 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 2 | 58 | 0 | 46 | 0 | 29/4/17/0/29/29/29/21 | 277 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 2 | 58 | 0 | 58 | 0 | 29/29/0/29/29/29/29/29 | 297 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 2 | 58 | 0 | 58 | 0 | 29/29/29/0/29/29/29/29 | 256 |
| module_advect_em_advect_scalar_pd_6768_gpu | 2 | 14 | 0 | 13 | 0 | 5/7/6/6/7/6/7/6 | 17 |
| module_advect_em_advect_scalar_pd_6676_gpu | 2 | 3 | 0 | 2 | 0 | 1/1/2/1/1/1/1/1 | 6 |
| module_advect_em_advect_scalar_pd_6618_gpu | 2 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_calculate_n2_1673_gpu | 2 | 1 | 0 | 1 | 1 | 1/1/0/1/1/1/1/1 | 6 |
| module_advect_em_advect_scalar_pd_6657_gpu | 2 | 3 | 0 | 2 | 0 | 1/1/1/1/1/1/1/1 | 3 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 3 | 97 | 0 | 59 | 0 | 0/0/0/29/29/34/35/32 | 801 |
| module_advect_em_advect_scalar_pd_7870_gpu | 3 | 88 | 0 | 58 | 0 | 1/0/0/29/29/29/29/29 | 469 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 3 | 29 | 0 | 0 | 0 | 0/0/0/0/0/0/0/29 | 184 |
| module_advect_em_advect_scalar_pd_7854_gpu | 3 | 145 | 0 | 58 | 0 | 0/29/29/29/29/29/29/29 | 777 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 3 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 3 | 180 | 0 | 96 | 1 | 1/29/29/42/43/48/41/43 | 693 |
| module_advect_em_advect_scalar_pd_7715_gpu | 3 | 52 | 0 | 21 | 0 | 0/1/1/0/0/24/22/25 | 163 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 3 | 133 | 0 | 89 | 0 | 0/29/29/35/33/31/32/33 | 546 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 3 | 129 | 0 | 86 | 0 | 0/29/29/30/32/32/31/32 | 527 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 3 | 50 | 0 | 29 | 0 | 0/0/0/0/0/29/29/24 | 201 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 3 | 59 | 0 | 30 | 0 | 0/1/1/1/0/29/29/31 | 239 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 3 | 58 | 0 | 29 | 0 | 0/0/0/0/0/29/29/35 | 251 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 3 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 3 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 3 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_advect_em_advect_scalar_pd_6768_gpu | 3 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_advect_em_advect_scalar_pd_6676_gpu | 3 | 1 | 0 | 0 | 0 | 0/0/0/0/0/0/0/1 | 2 |
| module_advect_em_advect_scalar_pd_6618_gpu | 3 | 0 | 0 | 0 | 0 | 0/0/0/0/0/0/0/0 | 0 |
| module_diffusion_em_calculate_n2_1673_gpu | 3 | 1 | 1 | 1 | 1 | 1/1/1/1/1/1/1/1 | 6 |
| module_advect_em_advect_scalar_pd_6657_gpu | 3 | 1 | 0 | 0 | 0 | 0/0/0/0/0/0/0/1 | 1 |

### Heaviest individual regions

The complete region list is `out/regions.csv`; each recorded fault address and per-step weight is in `out/growing_fault_addresses.csv`. Per-kernel distinct-region totals overlap and must not be added.

Evidence: `out/top_regions.md`.

| Rank | Process | Device | Region base (hex) | Late steps | Weighted faults | Records | Recorded addresses |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | 349496840028160 | 0 | 0x14e1da000000 | 5,6,7,8,9,10,11,12 | 4969 | 289 | 14 |
| 0 | 349496840028160 | 0 | 0x14e1ce000000 | 5,6,7,8,9,10,11,12 | 4630 | 405 | 18 |
| 2 | 349496890359808 | 0 | 0x145682000000 | 5,6,7,8,9,10,11,12 | 4590 | 323 | 20 |
| 0 | 349496840028160 | 0 | 0x14e1d8600000 | 5,6,7,8,9,10,11,12 | 4505 | 314 | 12 |
| 0 | 349496840028160 | 0 | 0x14e1d8c00000 | 5,6,7,8,9,10,11,12 | 4492 | 266 | 10 |
| 0 | 349496840028160 | 0 | 0x14e1db400000 | 5,6,7,8,9,10,11,12 | 4422 | 308 | 11 |
| 0 | 349496840028160 | 0 | 0x14e1d8e00000 | 5,6,7,8,9,10,11,12 | 4416 | 268 | 8 |
| 0 | 349496840028160 | 0 | 0x14e1d9c00000 | 5,6,7,8,9,10,11,12 | 4411 | 270 | 10 |
| 0 | 349496840028160 | 0 | 0x14e1d9e00000 | 5,6,7,8,9,10,11,12 | 4405 | 273 | 11 |
| 0 | 349496840028160 | 0 | 0x14e1d8a00000 | 5,6,7,8,9,10,11,12 | 4340 | 267 | 9 |
| 0 | 349496840028160 | 0 | 0x14e1da600000 | 5,6,7,8,9,10,11,12 | 4316 | 265 | 8 |
| 0 | 349496840028160 | 0 | 0x14e1d9400000 | 5,6,7,8,9,10,11,12 | 4314 | 268 | 10 |
| 0 | 349496840028160 | 0 | 0x14e1dae00000 | 5,6,7,8,9,10,11,12 | 4278 | 264 | 12 |
| 0 | 349496840028160 | 0 | 0x14e1d9000000 | 5,6,7,8,9,10,11,12 | 4267 | 270 | 10 |
| 0 | 349496840028160 | 0 | 0x14e1ca000000 | 5,6,7,8,9,10,11,12 | 4252 | 301 | 12 |
| 2 | 349496890359808 | 0 | 0x145680c00000 | 5,6,7,8,9,10,11,12 | 4247 | 290 | 12 |
| 0 | 349496840028160 | 0 | 0x14e1db000000 | 5,6,7,8,9,10,11,12 | 4246 | 289 | 10 |
| 0 | 349496840028160 | 0 | 0x14e1cd400000 | 5,6,7,8,9,10,11,12 | 4242 | 374 | 19 |
| 0 | 349496840028160 | 0 | 0x14e1cde00000 | 5,6,7,8,9,10,11,12 | 4241 | 376 | 17 |
| 0 | 349496840028160 | 0 | 0x14e1c8a00000 | 5,6,7,8,9,10,11,12 | 4240 | 281 | 15 |

### Same-step host checks

Same-step counts include events before the first or after the last relevant kernel and therefore do not, by themselves, demonstrate ping-pong between kernels. Full matched events, instruction symbols, and exact-address flags are in `out/host_same_regions.csv`; `out/host_between_kernels.csv` contains the strict ordered matches.

Evidence: `out/host_gap_counts.md`.

| Rank | CPU same-step records | DtoH same-step records | CPU strict-gap links | DtoH strict-gap links | CPU exact-address links | DtoH exact-address links |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 56 | 126 | 0 | 0 | 0 | 0 |
| 1 | 66 | 148 | 0 | 0 | 0 | 0 |
| 2 | 56 | 126 | 0 | 0 | 0 | 0 |
| 3 | 68 | 152 | 0 | 0 | 0 | 0 |

### Wider check, including inter-step gaps

Here “anywhere” covers the entire first-step start through last-step end, including gaps between NVTX steps and startup within the first step. An address-bin match is conservatively counted even when it occurs in another step. The raw inputs preserve inter-step CPU and UVM events with step zero. Repeated addresses are exact recorded addresses, not inferred allocation identities.

Evidence: `out/whole_window_address_checks.md`.

| Rank | Late regions | Regions repeated across late steps | Recorded addresses / repeated | Regions without CPU/DtoH anywhere | Regions without HtoD/DtoH anywhere | Faults in regions without migration / all growing faults |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 146 | 146 | 2270 / 1379 | 145 | 145 | 457758 / 458091 |
| 1 | 206 | 147 | 2002 / 844 | 204 | 203 | 225054 / 225540 |
| 2 | 435 | 378 | 4045 / 2216 | 434 | 434 | 460395 / 460771 |
| 3 | 234 | 176 | 2109 / 998 | 232 | 232 | 227469 / 228025 |

There are 743 coarse host-event links between selected faulting visits in different steps, confined to 6 rank/region pairs (`out/between_step_host_touches.csv`). Those gaps may span more than one step. This preserves evidence of ordinary host/device exchanges without assigning them to the large new write-fault workload. Of 1,372,427 late growing-kernel faults, 1,370,676 (99.87%) are in regions with no recorded migration in either direction anywhere in that interval. Evidence: `out/support_metrics.json`. Ordinary explicit DtoH copies have no virtual address in this export and cannot be address-joined; their unaddressable record counts are retained in `out/metadata_rank*.json`. Absence of a CPU page fault does not prove absence of all CPU instructions accessing an already resident/mapped page.

### Fault access types

Access labels come from the captured enum, rather than being inferred from source. All late faults in the growing set are writes. Fault counts are not unique pages and not migration bytes.

Evidence: `out/fault_access_types.md`.

| Rank | Access type (trace enum) | Weighted faults |
| --- | --- | --- |
| 0 | Write | 458091 |
| 1 | Write | 225540 |
| 2 | Write | 460771 |
| 3 | Write | 228025 |

## Source, array access, and data-dependent work

The source extractor matches normalized executable statements and OpenACC directives within the complete containing routine, disambiguating repeated boundary stencils by surrounding routine context. Both exact loop nests are quoted below with original line numbers. The source suffix is the preprocessed `.f90` line, not the `.F` line. File hashes are in `out/source_hashes.json`; full routines with declarations and host context are in `out/source_context_*.txt`.

Evidence: `out/source_line_map.md`.

| Kernel | Preprocessed loop | Matching original loop |
| --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | module_diffusion_em.f90:4100-4122 | module_diffusion_em.F:4098-4120 |
| module_advect_em_advect_scalar_pd_7870_gpu | module_advect_em.f90:7870-7886 | module_advect_em.F:7978-7994 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | module_diffusion_em.f90:3996-4003 | module_diffusion_em.F:3994-4001 |
| module_advect_em_advect_scalar_pd_7854_gpu | module_advect_em.f90:7854-7868 | module_advect_em.F:7958-7976 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | module_diffusion_em.f90:4081-4098 | module_diffusion_em.F:4079-4096 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | module_diffusion_em.f90:5785-5796 | module_diffusion_em.F:5779-5790 |
| module_advect_em_advect_scalar_pd_7715_gpu | module_advect_em.f90:7715-7723 | module_advect_em.F:7820-7828 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | module_diffusion_em.f90:6098-6109 | module_diffusion_em.F:6092-6103 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | module_diffusion_em.f90:5939-5950 | module_diffusion_em.F:5933-5944 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | module_diffusion_em.f90:3601-3623 | module_diffusion_em.F:3599-3621 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | module_diffusion_em.f90:3396-3420 | module_diffusion_em.F:3394-3418 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | module_diffusion_em.f90:3806-3828 | module_diffusion_em.F:3804-3826 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | module_diffusion_em.f90:5681-5690 | module_diffusion_em.F:5675-5684 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | module_diffusion_em.f90:5830-5839 | module_diffusion_em.F:5824-5833 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | module_diffusion_em.f90:6142-6151 | module_diffusion_em.F:6136-6145 |
| module_advect_em_advect_scalar_pd_6768_gpu | module_advect_em.f90:6768-6842 | module_advect_em.F:6874-6948 |
| module_advect_em_advect_scalar_pd_6676_gpu | module_advect_em.f90:6676-6692 | module_advect_em.F:6782-6798 |
| module_advect_em_advect_scalar_pd_6618_gpu | module_advect_em.f90:6618-6634 | module_advect_em.F:6724-6740 |
| module_diffusion_em_calculate_n2_1673_gpu | module_diffusion_em.f90:1673-1679 | module_diffusion_em.F:1672-1678 |
| module_advect_em_advect_scalar_pd_6657_gpu | module_advect_em.f90:6657-6672 | module_advect_em.F:6763-6778 |
| module_advect_em_advect_scalar_pd_7895_gpu | module_advect_em.f90:7895-7915 | module_advect_em.F:8003-8023 |

### Arrays read and written

The inventory parses declared arrays and assignment references in each complete kernel loop. An array can appear in both columns because a kernel writes then reads its own value, as with `rhoavg`; this does not necessarily imply a read of its entry value. Scalar coefficients and loop indices are not arrays. The helper statement functions used here operate on scalar arguments and introduce no hidden array references.

Evidence: `out/source_arrays.md`.

| Kernel | Arrays read | Arrays written | Referenced arrays in local create | Referenced arrays with implicit local data handling |
| --- | --- | --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | fnm, fnp, h1, h2, zx, zy | h1avg, h2avg, zx_at_m, zy_at_m | h1, h1avg, h2, h2avg, zx_at_m, zy_at_m | fnm, fnp, zx, zy |
| module_advect_em_advect_scalar_pd_7870_gpu | fqx, fqy, fqz, msftx, msfty, rdzw | flux_out | flux_out, fqx, fqy, fqz | msftx, msfty, rdzw |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | rho, xkhh | xkxavg | xkxavg | rho, xkhh |
| module_advect_em_advect_scalar_pd_7854_gpu | c1, c2, field_old, fqxl, fqyl, fqzl, msftx, msfty, mu_old, mub, rdzw | ph_low | fqxl, fqyl, fqzl, ph_low | c1, c2, field_old, msftx, msfty, mu_old, mub, rdzw |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | h2avg, msfvy, rdzw, var, xkxavg, zy | h2 | h2, h2avg, xkxavg | msfvy, rdzw, var, zy |
| module_diffusion_em_cal_titau_12_21_5785_gpu | rho, rhoavg, xkx | rhoavg, xkxavg | rhoavg, xkxavg | rho, xkx |
| module_advect_em_advect_scalar_pd_7715_gpu | none | fqz, fqzl | fqz, fqzl | none |
| module_diffusion_em_cal_titau_23_32_6098_gpu | fnm, fnp, rho, rhoavg, xkx | rhoavg, xkxavg | rhoavg, xkxavg | fnm, fnp, rho, xkx |
| module_diffusion_em_cal_titau_13_31_5939_gpu | fnm, fnp, rho, rhoavg, xkx | rhoavg, xkxavg | rhoavg, xkxavg | fnm, fnp, rho, xkx |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | fnm, fnp, titau1, titau2, zx, zy | titau1avg, titau2avg, zx_at_v, zy_at_v | titau1, titau1avg, titau2, titau2avg, zx_at_v, zy_at_v | fnm, fnp, zx, zy |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | fnm, fnp, titau1, titau2, zx, zy | titau1avg, titau2avg, zx_at_u, zy_at_u | titau1, titau1avg, titau2, titau2avg, zx_at_u, zy_at_u | fnm, fnp, zx, zy |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | titau1, titau2, zx, zy | titau1avg, titau2avg, zx_at_w, zy_at_w | titau1, titau1avg, titau2, titau2avg, zx_at_w, zy_at_w | zx, zy |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | defor, rho, xkx | titau | none | defor, rho, titau, xkx |
| module_diffusion_em_cal_titau_12_21_5830_gpu | defor, xkxavg | titau | xkxavg | defor, titau |
| module_diffusion_em_cal_titau_23_32_6142_gpu | defor, xkxavg | titau | xkxavg | defor, titau |
| module_advect_em_advect_scalar_pd_6768_gpu | c1, c2, field, field_old, fqx, fqxl, msfty, mut, ru | fqx, fqxl | fqx, fqxl | c1, c2, field, field_old, msfty, mut, ru |
| module_advect_em_advect_scalar_pd_6676_gpu | c1, c2, field, field_old, fqy, fqyl, msftx, mut, rv | fqy, fqyl | fqy, fqyl | c1, c2, field, field_old, msftx, mut, rv |
| module_advect_em_advect_scalar_pd_6618_gpu | c1, c2, field, field_old, fqy, fqyl, msftx, mut, rv | fqy, fqyl | fqy, fqyl | c1, c2, field, field_old, msftx, mut, rv |
| module_diffusion_em_calculate_n2_1673_gpu | none | tmp1sfc, tmp1top | tmp1sfc, tmp1top | none |
| module_advect_em_advect_scalar_pd_6657_gpu | c1, c2, field, field_old, fqy, fqyl, msftx, mut, rv | fqy, fqyl | fqy, fqyl | c1, c2, field, field_old, msftx, mut, rv |
| module_advect_em_advect_scalar_pd_7895_gpu | flux_out, fqx, fqy, fqz, ph_low | fqx, fqy, fqz | flux_out, fqx, fqy, fqz, ph_low | none |

`advect_scalar_pd` explicitly creates `fqx`, `fqy`, `fqz`, `fqxl`, `fqyl`, `fqzl`, `flux_out`, and `ph_low`. `horizontal_diffusion_s` explicitly creates `H1`, `H2`, `H1avg`, `H2avg`, `xkxavg`, `zx_at_m`, `zy_at_m`, and `tmptendf`. `cal_titau_12_21` explicitly creates `xkxavg` and `rhoavg`. These are automatic scratch arrays with runtime tile bounds. There is no missing local create clause for these scratch arrays. The column listing implicit handling identifies referenced dummy arguments without local `copy`, `copyin`, `present`, or `create` clauses. They may be managed allocations or covered by a caller; a missing local clause alone is not a correctness bug or proof of a host touch. For example, `titau` is a dummy in a cal_titau helper while corresponding `titau1`/`titau2` storage is created in the calling diffusion routines.

The supplied build configuration contains `mem:managed`; source declarations and data clauses do not identify the virtual address of any particular scratch allocation. Especially persuasive source clues are the zero-only vertical-boundary kernel and the fixed stencil kernels writing `ph_low`, `flux_out`, `xkxavg`, and `H2`: their new write faults need no moisture-threshold branch to occur.

The actual positive-definite condition `flux_out > ph_low` and conditional flux-sign writes occur in the separate limiter loop. `flux_out` preparation uses `MIN`/`MAX`, and boundary flux helpers use `MIN`/`MAX`/`ABS` or velocity `SIGN`; these change arithmetic values but do not create field-dependent loop trip counts. Boundary degradation flags, indices, advection order, and configuration select fixed stencils. No moisture threshold or field-dependent iteration count appears in the quoted growing kernels. The run configuration and actual timestep log are retained below; the adaptive namelist setting does not establish a changing timestep in this window.

### Run and build configuration evidence

Evidence: `out/run_configuration.md`.

| Source | Line | Value |
| --- | --- | --- |
| namelist.output | 11025 | E_WE =         1000, |
| namelist.output | 11047 | E_SN =         1000, |
| namelist.output | 11069 | E_VERT =           60, |
| namelist.output | 11283 | NPROC_X =            2, |
| namelist.output | 11284 | NPROC_Y =            2, |
| namelist.output | 25515 | DIFF_OPT =            2, |
| namelist.output | 25537 | KM_OPT =            4, |
| namelist.output | 25785 | H_SCA_ADV_ORDER =            5, |
| namelist.output | 25796 | V_SCA_ADV_ORDER =            3, |
| namelist.output | 25818 | MOIST_ADV_OPT =            1, |
| namelist.output | 25862 | SCALAR_ADV_OPT =            1, |
| namelist.output | 26205 | SFS_OPT =            0, |
| namelist.output | 26216 | M_OPT =            0, |
| namelist.output | 26356 | POLAR =  F, |
| /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/configure.wrf | 172 | GPU_TARGET    =       -gpu=cuda12.9,cc80,lineinfo,mem:managed |
| /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/configure.wrf | 176 | GPU_TARGET    =       -gpu=cuda12.9,cc70,lineinfo,mem:managed |
| /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/configure.wrf | 180 | GPU_TARGET    =       -gpu=cuda12.9,cc70,cc80,lineinfo,mem:managed |
| /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/configure.wrf | 191 | FCOPTIM         =       -O2 $(GPU_TP) -acc=gpu $(GPU_TARGET) -Minfo=accel # arch selected by WRF_GPU_ARCH above # -Mfprelaxed |

### Data clauses and statement-function context

Evidence: `out/source_data_context.md` and `out/source_contexts.json`.

`module_advect_em.f90:6179–6196`

```fortran
6179:       flux4(q_im2, q_im1, q_i, q_ip1, ua) =                     &
6180:             (7./12.)*(q_i + q_im1) - (1./12.)*(q_ip1 + q_im2)
6181: 
6182:       flux3(q_im2, q_im1, q_i, q_ip1, ua) =                     &
6183:            flux4(q_im2, q_im1, q_i, q_ip1, ua) +                &
6184:            sign(1,time_step)*sign(1.,ua)*(1./12.)*((q_ip1 - q_im2)-3.*(q_i-q_im1))
6185: 
6186:       flux6(q_im3, q_im2, q_im1, q_i, q_ip1, q_ip2, ua) =       &
6187:             (37./60.)*(q_i+q_im1) - (2./15.)*(q_ip1+q_im2)      &
6188:             +(1./60.)*(q_ip2+q_im3)
6189: 
6190:       flux5(q_im3, q_im2, q_im1, q_i, q_ip1, q_ip2, ua) =       &
6191:            flux6(q_im3, q_im2, q_im1, q_i, q_ip1, q_ip2, ua)    &
6192:             -sign(1,time_step)*sign(1.,ua)*(1./60.)*(           &
6193:               (q_ip2-q_im3)-5.*(q_ip1-q_im2)+10.*(q_i-q_im1) )
6194: 
6195:       flux_upwind(q_im1, q_i, cr ) = 0.5*min( 1.0,(cr+abs(cr)))*q_im1 &
6196:                                     +0.5*max(-1.0,(cr-abs(cr)))*q_i
```

`module_advect_em.f90:6242–6253`

```fortran
6242:    !$acc data create(fqx,fqy,fqz,fqxl,fqyl,fqzl,flux_out,ph_low)
6243: 
6244:     
6245:     IF (config_flags%polar) THEN
6246:        fqx(:,:,:)  = 0.
6247:        fqy(:,:,:)  = 0.
6248:        fqz(:,:,:)  = 0.
6249:        fqxl(:,:,:) = 0.
6250:        fqyl(:,:,:) = 0.
6251:        fqzl(:,:,:) = 0.
6252:        !$acc update device(fqx,fqy,fqz,fqxl,fqyl,fqzl)
6253:     END IF
```

`module_advect_em.f90:6255–6314`

```fortran
6255:   ktf=MIN(kte,kde-1)
6256:   horz_order = config_flags%h_sca_adv_order
6257:   vert_order = config_flags%v_sca_adv_order
6258: 
6259: 
6260: 
6261: 
6262: 
6263: 
6264: 
6265: 
6266:    degrade_xs = .true.
6267:    degrade_xe = .true.
6268:    degrade_ys = .true.
6269:    degrade_ye = .true.
6270: 
6271: 
6272: 
6273: 
6274: 
6275:   horizontal_order_test : IF( horz_order == 6 ) THEN
6276: 
6277:    IF( config_flags%periodic_x   .or. &
6278:        config_flags%symmetric_xs .or. &
6279:        (its > ids+3)                ) degrade_xs = .false.
6280:    IF( config_flags%periodic_x   .or. &
6281:        config_flags%symmetric_xe .or. &
6282:        (ite < ide-4)                ) degrade_xe = .false.
6283:    IF( config_flags%periodic_y   .or. &
6284:        config_flags%symmetric_ys .or. &
6285:        (jts > jds+3)                ) degrade_ys = .false.
6286:    IF( config_flags%periodic_y   .or. &
6287:        config_flags%symmetric_ye .or. &
6288:        (jte < jde-4)                ) degrade_ye = .false.
6289: 
6290: 
6291: 
6292: 
6293: 
6294:       ktf=MIN(kte,kde-1)
6295:       i_start = its-1
6296:       i_end   = MIN(ite,ide-1)+1
6297:       j_start = jts-1
6298:       j_end   = MIN(jte,jde-1)+1
6299:       j_start_f = j_start
6300:       j_end_f   = j_end+1
6301: 
6302: 
6303: 
6304: 
6305: 
6306:       IF(degrade_xs) i_start = MAX(its-1,ids)
6307:       IF(degrade_xe) i_end   = MIN(ite+1,ide-1)
6308: 
6309:       IF(degrade_ys) then
6310:         j_start = MAX(jts-1,jds+1)
6311:         j_start_f = jds+3
6312:       ENDIF
6313: 
6314:       IF(degrade_ye) then
```

`module_diffusion_em.f90:3924–3942`

```fortran
3924:    REAL , DIMENSION( its-1:ite+1, kts:kte, jts-1:jte+1)    ::     H1avg, &
3925:                                                                   H2avg, &
3926:                                                                      H1, &
3927:                                                                      H2, &
3928:                                                                  xkxavg, &
3929:                                                                 zx_at_m, &
3930:                                                                 zy_at_m
3931: 
3932:    REAL , DIMENSION( its:ite, kts:kte, jts:jte)            ::  tmptendf
3933: 
3934:    REAL    :: mrdx, mrdy, rcoup
3935:    REAL    :: tmpzx, tmpzy, tmpzeta_z, rdzu, rdzv
3936:    INTEGER :: ktes1,ktes2
3937: 
3938: 
3939: 
3940: 
3941: !$acc data create( H1, H2, H1avg, H2avg, xkxavg, zx_at_m, zy_at_m, tmptendf )
3942:    ktf=MIN(kte,kde-1)
```

`module_diffusion_em.f90:5753–5759`

```fortran
5753:     REAL, DIMENSION( its-1:ite+1, kts:kte, jts-1:jte+1 )  &
5754:     :: xkxavg, rhoavg
5755: 
5756: 
5757: 
5758: 
5759: !$acc data create( xkxavg, rhoavg )
```

### Exact loop nests, preprocessed and original

Evidence: `out/source_loops.md` and `out/source_kernels.json`.

### `module_diffusion_em_horizontal_diffusion_s_4100_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:4100` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:4098`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 4100–4122:

```fortran
4100: !$acc parallel loop gang vector collapse(3) async(1)
4101:    DO j = j_start, j_end
4102:    DO k = kts+1, ktf
4103:    DO i = i_start, i_end
4104:       H1avg(i,k,j)=0.5*(fnm(k)*(H1(i+1,k  ,j)+H1(i,k  ,j))+  &
4105:                         fnp(k)*(H1(i+1,k-1,j)+H1(i,k-1,j)))
4106:       H2avg(i,k,j)=0.5*(fnm(k)*(H2(i,k  ,j+1)+H2(i,k  ,j))+  &
4107:                         fnp(k)*(H2(i,k-1,j+1)+H2(i,k-1,j)))
4108: 
4109: 
4110: 
4111: 
4112: 
4113: 
4114: 
4115:       zx_at_m(i, k, j) = 0.25*(zx(i,k,j)+ zx(i+1,k,j) + zx(i,k+1,j)+ zx(i+1,k+1,j))
4116:       zy_at_m(i, k, j) = 0.25*(zy(i,k,j)+ zy(i,k,j+1) + zy(i,k+1,j)+ zy(i,k+1,j+1))
4117: 
4118: 
4119: 
4120:    ENDDO
4121:    ENDDO
4122:    ENDDO
```

Original `.F` lines 4098–4120:

```fortran
4098: !$acc parallel loop gang vector collapse(3) async(1)
4099:    DO j = j_start, j_end
4100:    DO k = kts+1, ktf
4101:    DO i = i_start, i_end
4102:       H1avg(i,k,j)=0.5*(fnm(k)*(H1(i+1,k  ,j)+H1(i,k  ,j))+  &
4103:                         fnp(k)*(H1(i+1,k-1,j)+H1(i,k-1,j)))
4104:       H2avg(i,k,j)=0.5*(fnm(k)*(H2(i,k  ,j+1)+H2(i,k  ,j))+  &
4105:                         fnp(k)*(H2(i,k-1,j+1)+H2(i,k-1,j)))
4106: ! new
4107: !     zxavg(i,k,j)=fnm(k)*zx(i,k,j)+fnp(k)*zx(i,k-1,j)
4108: !     zyavg(i,k,j)=fnm(k)*zy(i,k,j)+fnp(k)*zy(i,k-1,j)
4109: 
4110: ! H1avg(i,k,j)=zx*H1avg*zeta_z
4111: ! H2avg(i,k,j)=zy*H2avg*zeta_z
4112: 
4113:       zx_at_m(i, k, j) = 0.25*(zx(i,k,j)+ zx(i+1,k,j) + zx(i,k+1,j)+ zx(i+1,k+1,j))
4114:       zy_at_m(i, k, j) = 0.25*(zy(i,k,j)+ zy(i,k,j+1) + zy(i,k+1,j)+ zy(i,k+1,j+1))
4115: 
4116: !      H1avg(i,k,j)=H1avg(i,k,j)*tmpzx*zeta_z(i,j)
4117: !      H2avg(i,k,j)=H2avg(i,k,j)*tmpzy*zeta_z(i,j)
4118:    ENDDO
4119:    ENDDO
4120:    ENDDO
```

### `module_advect_em_advect_scalar_pd_7870_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:7870` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:7978`. The script verifies a unique match of normalized executable statements and OpenACC directives.

MIN/MAX select flux contributions by sign. Every iteration evaluates the same fixed stencil; no conditional limiter body, moisture threshold, or field-dependent trip count appears here.

Preprocessed `.f90` lines 7870–7886:

```fortran
7870:    !$acc parallel loop collapse(3) async(1)
7871:    DO j=j_start, j_end
7872:    DO k=kts, ktf
7873: !DIR$ vector always
7874:    DO i=i_start, i_end
7875: 
7876:      flux_out(i,k,j) = dt*( (msftx(i,j)*msfty(i,j))*( &
7877:                                 rdx*(  max(0.,fqx (i+1,k,j))      &
7878:                                       -min(0.,fqx (i  ,k,j)) )    &
7879:                                +rdy*(  max(0.,fqy (i,k,j+1))      &
7880:                                       -min(0.,fqy (i,k,j  )) ) )  &
7881:                 +msfty(i,j)*rdzw(k)*(  min(0.,fqz (i,k+1,j))      &
7882:                                       -max(0.,fqz (i,k  ,j)) )   )
7883: 
7884:    ENDDO
7885:    ENDDO
7886:    ENDDO
```

Original `.F` lines 7978–7994:

```fortran
7978:    !$acc parallel loop collapse(3) async(1)
7979:    DO j=j_start, j_end
7980:    DO k=kts, ktf
7981: !DIR$ vector always
7982:    DO i=i_start, i_end
7983: 
7984:      flux_out(i,k,j) = dt*( (msftx(i,j)*msfty(i,j))*( &
7985:                                 rdx*(  max(0.,fqx (i+1,k,j))      &
7986:                                       -min(0.,fqx (i  ,k,j)) )    &
7987:                                +rdy*(  max(0.,fqy (i,k,j+1))      &
7988:                                       -min(0.,fqy (i,k,j  )) ) )  &
7989:                 +msfty(i,j)*rdzw(k)*(  min(0.,fqz (i,k+1,j))      &
7990:                                       -max(0.,fqz (i,k  ,j)) )   )
7991: 
7992:    ENDDO
7993:    ENDDO
7994:    ENDDO
```

### `module_diffusion_em_horizontal_diffusion_s_3996_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:3996` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:3994`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 3996–4003:

```fortran
3996: !$acc parallel loop gang vector collapse(3) async(1)
3997:    DO j = j_start, j_end
3998:    DO k = kts, ktf
3999:    DO i = i_start, i_end + 1
4000:       xkxavg(i,k,j)=0.5*(xkhh(i-1,k,j)+xkhh(i,k,j))*0.5*(rho(i-1,k,j)+rho(i,k,j))
4001:    ENDDO
4002:    ENDDO
4003:    ENDDO
```

Original `.F` lines 3994–4001:

```fortran
3994: !$acc parallel loop gang vector collapse(3) async(1)
3995:    DO j = j_start, j_end
3996:    DO k = kts, ktf
3997:    DO i = i_start, i_end + 1
3998:       xkxavg(i,k,j)=0.5*(xkhh(i-1,k,j)+xkhh(i,k,j))*0.5*(rho(i-1,k,j)+rho(i,k,j))
3999:    ENDDO
4000:    ENDDO
4001:    ENDDO
```

### `module_advect_em_advect_scalar_pd_7854_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:7854` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:7958`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed loop bounds and stencil arithmetic; no field-dependent branch or trip count in this kernel.

Preprocessed `.f90` lines 7854–7868:

```fortran
7854:    !$acc parallel loop collapse(3) async(1)
7855:    DO j=j_start, j_end
7856:    DO k=kts, ktf
7857: !DIR$ vector always
7858:    DO i=i_start, i_end
7859: 
7860:      ph_low(i,k,j) = ((c1(k)*mub(i,j)+c2(k))+(c1(k)*mu_old(i,j)))*field_old(i,k,j) &
7861:                 - dt*( msftx(i,j)*msfty(i,j)*(               &
7862:                        rdx*(fqxl(i+1,k,j)-fqxl(i,k,j)) +     &
7863:                        rdy*(fqyl(i,k,j+1)-fqyl(i,k,j))  )    &
7864:                       +msfty(i,j)*rdzw(k)*(fqzl(i,k+1,j)-fqzl(i,k,j)) )
7865: 
7866:    ENDDO
7867:    ENDDO
7868:    ENDDO
```

Original `.F` lines 7958–7976:

```fortran
7958:    !$acc parallel loop collapse(3) async(1)
7959:    DO j=j_start, j_end
7960:    DO k=kts, ktf
7961: #ifdef XEON_SIMD
7962: !DIR$ simd
7963: #else
7964: !DIR$ vector always
7965: #endif
7966:    DO i=i_start, i_end
7967: 
7968:      ph_low(i,k,j) = ((c1(k)*mub(i,j)+c2(k))+(c1(k)*mu_old(i,j)))*field_old(i,k,j) &
7969:                 - dt*( msftx(i,j)*msfty(i,j)*(               &
7970:                        rdx*(fqxl(i+1,k,j)-fqxl(i,k,j)) +     &
7971:                        rdy*(fqyl(i,k,j+1)-fqyl(i,k,j))  )    &
7972:                       +msfty(i,j)*rdzw(k)*(fqzl(i,k+1,j)-fqzl(i,k,j)) )
7973: 
7974:    ENDDO
7975:    ENDDO
7976:    ENDDO
```

### `module_diffusion_em_horizontal_diffusion_s_4081_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:4081` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:4079`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 4081–4098:

```fortran
4081: !$acc parallel loop gang vector collapse(3) private( tmpzy, rdzv ) async(1)
4082:    DO j = j_start, j_end + 1
4083:    DO k = kts, ktf
4084:    DO i = i_start, i_end
4085: 
4086:       tmpzy = 0.5*( zy(i,k,j)+ zy(i,k+1,j))
4087:       rdzv = 2./(1./rdzw(i,k,j) + 1./rdzw(i,k,j-1))
4088:       H2(i,k,j)=-msfvy(i,j)*xkxavg(i,k,j)*(                       &
4089:                  rdy*(var(i,k,j)-var(i,k,j-1)) - tmpzy*          &
4090:                      (H2avg(i ,k+1,j)-H2avg(i,k,j))*rdzv)
4091: 
4092: 
4093: 
4094: 
4095: 
4096:    ENDDO
4097:    ENDDO
4098:    ENDDO
```

Original `.F` lines 4079–4096:

```fortran
4079: !$acc parallel loop gang vector collapse(3) private( tmpzy, rdzv ) async(1)
4080:    DO j = j_start, j_end + 1
4081:    DO k = kts, ktf
4082:    DO i = i_start, i_end
4083: ! new
4084:       tmpzy = 0.5*( zy(i,k,j)+ zy(i,k+1,j))
4085:       rdzv = 2./(1./rdzw(i,k,j) + 1./rdzw(i,k,j-1))
4086:       H2(i,k,j)=-msfvy(i,j)*xkxavg(i,k,j)*(                       &
4087:                  rdy*(var(i,k,j)-var(i,k,j-1)) - tmpzy*          &
4088:                      (H2avg(i ,k+1,j)-H2avg(i,k,j))*rdzv)
4089: 
4090: !      tmpzeta_z = 0.5*(zeta_z(i,j)+zeta_z(i,j-1))
4091: !      H2(i,k,j)=-msfvy(i,j)*xkxavg(i,k,j)*(                         &
4092: !                 rdy*(var(i,k,j)-var(i,k,j-1)) - tmpzy*tmpzeta_z*  &
4093: !                     (H2avg(i ,k+1,j)-H2avg(i,k,j))/dnw(k))
4094:    ENDDO
4095:    ENDDO
4096:    ENDDO
```

### `module_diffusion_em_cal_titau_12_21_5785_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:5785` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:5779`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 5785–5796:

```fortran
5785: !$acc parallel loop gang vector collapse(3) async(1)
5786:     DO j = j_start, j_end
5787:     DO k = kts, ktf
5788:     DO i = i_start, i_end
5789:       rhoavg(i,k,j) = 0.25 * ( rho(i-1,k,j  ) + rho(i,k,j  ) +  &
5790:                                rho(i-1,k,j-1) + rho(i,k,j-1) )
5791:       xkxavg(i,k,j) = rhoavg(i,k,j) *                           &
5792:                       0.25 * ( xkx(i-1,k,j  ) + xkx(i,k,j  ) +  &
5793:                                xkx(i-1,k,j-1) + xkx(i,k,j-1) )
5794:     END DO
5795:     END DO
5796:     END DO
```

Original `.F` lines 5779–5790:

```fortran
5779: !$acc parallel loop gang vector collapse(3) async(1)
5780:     DO j = j_start, j_end
5781:     DO k = kts, ktf
5782:     DO i = i_start, i_end
5783:       rhoavg(i,k,j) = 0.25 * ( rho(i-1,k,j  ) + rho(i,k,j  ) +  &
5784:                                rho(i-1,k,j-1) + rho(i,k,j-1) )
5785:       xkxavg(i,k,j) = rhoavg(i,k,j) *                           &
5786:                       0.25 * ( xkx(i-1,k,j  ) + xkx(i,k,j  ) +  &
5787:                                xkx(i-1,k,j-1) + xkx(i,k,j-1) )
5788:     END DO
5789:     END DO
5790:     END DO
```

### `module_advect_em_advect_scalar_pd_7715_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:7715` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:7820`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Boundary-plane zero stores only; no field-value reads, conditional work, or data-dependent trip count.

Preprocessed `.f90` lines 7715–7723:

```fortran
7715:       !$acc parallel loop collapse(2) async(1)
7716:       DO j = j_start, j_end
7717:          DO i = i_start, i_end
7718:            fqz(i,1,j)  = 0.
7719:            fqzl(i,1,j) = 0.
7720:            fqz(i,kde,j)  = 0.
7721:            fqzl(i,kde,j) = 0.
7722:          ENDDO
7723:       ENDDO
```

Original `.F` lines 7820–7828:

```fortran
7820:       !$acc parallel loop collapse(2) async(1)
7821:       DO j = j_start, j_end
7822:          DO i = i_start, i_end
7823:            fqz(i,1,j)  = 0.
7824:            fqzl(i,1,j) = 0.
7825:            fqz(i,kde,j)  = 0.
7826:            fqzl(i,kde,j) = 0.
7827:          ENDDO
7828:       ENDDO
```

### `module_diffusion_em_cal_titau_23_32_6098_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:6098` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:6092`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 6098–6109:

```fortran
6098: !$acc parallel loop gang vector collapse(3) async(1)
6099:     DO j = j_start, j_end
6100:     DO k = kts+1, ktf
6101:     DO i = i_start, i_end
6102:       rhoavg(i,k,j) = 0.5 * ( fnm(k) * ( rho(i,k  ,j) + rho(i,k  ,j-1) ) + &
6103:                               fnp(k) * ( rho(i,k-1,j) + rho(i,k-1,j-1) ) )
6104:       xkxavg(i,k,j) = rhoavg(i,k,j)  *                                     &
6105:                       0.5 * ( fnm(k) * ( xkx(i,k  ,j) + xkx(i,k  ,j-1) ) + &
6106:                               fnp(k) * ( xkx(i,k-1,j) + xkx(i,k-1,j-1) ) )
6107:     END DO
6108:     END DO
6109:     END DO
```

Original `.F` lines 6092–6103:

```fortran
6092: !$acc parallel loop gang vector collapse(3) async(1)
6093:     DO j = j_start, j_end
6094:     DO k = kts+1, ktf
6095:     DO i = i_start, i_end
6096:       rhoavg(i,k,j) = 0.5 * ( fnm(k) * ( rho(i,k  ,j) + rho(i,k  ,j-1) ) + &
6097:                               fnp(k) * ( rho(i,k-1,j) + rho(i,k-1,j-1) ) )
6098:       xkxavg(i,k,j) = rhoavg(i,k,j)  *                                     &
6099:                       0.5 * ( fnm(k) * ( xkx(i,k  ,j) + xkx(i,k  ,j-1) ) + &
6100:                               fnp(k) * ( xkx(i,k-1,j) + xkx(i,k-1,j-1) ) )
6101:     END DO
6102:     END DO
6103:     END DO
```

### `module_diffusion_em_cal_titau_13_31_5939_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:5939` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:5933`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 5939–5950:

```fortran
5939: !$acc parallel loop gang vector collapse(3) async(1)
5940:     DO j = j_start, j_end
5941:     DO k = kts+1, ktf
5942:     DO i = i_start, i_end
5943:       rhoavg(i,k,j) = 0.5 * ( fnm(k) * ( rho(i-1,k  ,j) + rho(i,k  ,j) ) + &
5944:                               fnp(k) * ( rho(i-1,k-1,j) + rho(i,k-1,j) ) )
5945:       xkxavg(i,k,j) = rhoavg(i,k,j)  *                                     &
5946:                       0.5 * ( fnm(k) * ( xkx(i,k  ,j) + xkx(i-1,k  ,j) ) + &
5947:                               fnp(k) * ( xkx(i,k-1,j) + xkx(i-1,k-1,j) ) )
5948:     END DO
5949:     END DO
5950:     END DO
```

Original `.F` lines 5933–5944:

```fortran
5933: !$acc parallel loop gang vector collapse(3) async(1)
5934:     DO j = j_start, j_end
5935:     DO k = kts+1, ktf
5936:     DO i = i_start, i_end
5937:       rhoavg(i,k,j) = 0.5 * ( fnm(k) * ( rho(i-1,k  ,j) + rho(i,k  ,j) ) + &
5938:                               fnp(k) * ( rho(i-1,k-1,j) + rho(i,k-1,j) ) )
5939:       xkxavg(i,k,j) = rhoavg(i,k,j)  *                                     &
5940:                       0.5 * ( fnm(k) * ( xkx(i,k  ,j) + xkx(i-1,k  ,j) ) + &
5941:                               fnp(k) * ( xkx(i,k-1,j) + xkx(i-1,k-1,j) ) )
5942:     END DO
5943:     END DO
5944:     END DO
```

### `module_diffusion_em_horizontal_diffusion_v_2_3601_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:3601` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:3599`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 3601–3623:

```fortran
3601: !$acc parallel loop gang vector collapse(3) async(1)
3602:    DO j = j_start, j_end
3603:    DO k = kts+1,ktf
3604:    DO i = i_start, i_end
3605:       titau1avg(i,k,j)=0.5*(fnm(k)*(titau1(i+1,k  ,j)+titau1(i,k  ,j))+ &
3606:                             fnp(k)*(titau1(i+1,k-1,j)+titau1(i,k-1,j)))
3607:       titau2avg(i,k,j)=0.5*(fnm(k)*(titau2(i,k  ,j-1)+titau2(i,k  ,j))+ &
3608:                             fnp(k)*(titau2(i,k-1,j-1)+titau2(i,k-1,j)))
3609: 
3610: 
3611: 
3612:       zx_at_v(i, k, j) = 0.125 * (zx(i, k, j) + zx(i + 1, k, j) +     &
3613:           zx(i, k, j - 1) + zx(i + 1, k, j - 1) + zx(i, k + 1, j) +   &
3614:           zx(i + 1, k + 1, j) + zx(i, k + 1, j - 1) + zx(i + 1, k + 1, j - 1))
3615:       zy_at_v(i, k, j) = 0.5 * (zy(i, k, j) + zy(i, k + 1 , j))
3616: 
3617: 
3618: 
3619: 
3620: 
3621:    ENDDO
3622:    ENDDO
3623:    ENDDO
```

Original `.F` lines 3599–3621:

```fortran
3599: !$acc parallel loop gang vector collapse(3) async(1)
3600:    DO j = j_start, j_end
3601:    DO k = kts+1,ktf
3602:    DO i = i_start, i_end
3603:       titau1avg(i,k,j)=0.5*(fnm(k)*(titau1(i+1,k  ,j)+titau1(i,k  ,j))+ &
3604:                             fnp(k)*(titau1(i+1,k-1,j)+titau1(i,k-1,j)))
3605:       titau2avg(i,k,j)=0.5*(fnm(k)*(titau2(i,k  ,j-1)+titau2(i,k  ,j))+ &
3606:                             fnp(k)*(titau2(i,k-1,j-1)+titau2(i,k-1,j)))
3607: 
3608: !      tmpzx = 0.25*( zx(i,k,j  )+zx(i+1,k,j  )+ &
3609: !                     zx(i,k,j-1)+zx(i+1,k,j-1)  )
3610:       zx_at_v(i, k, j) = 0.125 * (zx(i, k, j) + zx(i + 1, k, j) +     &
3611:           zx(i, k, j - 1) + zx(i + 1, k, j - 1) + zx(i, k + 1, j) +   &
3612:           zx(i + 1, k + 1, j) + zx(i, k + 1, j - 1) + zx(i + 1, k + 1, j - 1))
3613:       zy_at_v(i, k, j) = 0.5 * (zy(i, k, j) + zy(i, k + 1 , j))
3614: 
3615: !     titau1avg(i,k,j)=titau1avg(i,k,j)*tmpzx
3616: !     titau2avg(i,k,j)=titau2avg(i,k,j)*zy(i,k,j)
3617: 
3618: 
3619:    ENDDO
3620:    ENDDO
3621:    ENDDO
```

### `module_diffusion_em_horizontal_diffusion_u_2_3396_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:3396` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:3394`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 3396–3420:

```fortran
3396: !$acc parallel loop gang vector collapse(3) async(1)
3397:    DO j = j_start, j_end
3398:    DO k = kts+1,ktf
3399:    DO i = i_start, i_end
3400:       titau1avg(i,k,j)=0.5*(fnm(k)*(titau1(i-1,k  ,j)+titau1(i,k  ,j))+ &
3401:                             fnp(k)*(titau1(i-1,k-1,j)+titau1(i,k-1,j)))
3402:       titau2avg(i,k,j)=0.5*(fnm(k)*(titau2(i,k  ,j+1)+titau2(i,k  ,j))+ &
3403:                             fnp(k)*(titau2(i,k-1,j+1)+titau2(i,k-1,j)))
3404: 
3405: 
3406: 
3407: 
3408: 
3409: 
3410:       zx_at_u(i, k, j) = 0.5 * (zx(i, k, j) + zx(i, k + 1 , j))
3411:       zy_at_u(i, k, j) = 0.125 * (zy(i - 1, k, j) + zy(i, k, j) + &
3412:           zy(i - 1, k, j + 1) + zy(i, k, j + 1) + zy(i - 1, k + 1, j) + &
3413:           zy(i, k + 1, j) + zy(i - 1, k + 1, j + 1) + zy(i, k + 1, j + 1))
3414: 
3415: 
3416: 
3417: 
3418:    ENDDO
3419:    ENDDO
3420:    ENDDO
```

Original `.F` lines 3394–3418:

```fortran
3394: !$acc parallel loop gang vector collapse(3) async(1)
3395:    DO j = j_start, j_end
3396:    DO k = kts+1,ktf
3397:    DO i = i_start, i_end
3398:       titau1avg(i,k,j)=0.5*(fnm(k)*(titau1(i-1,k  ,j)+titau1(i,k  ,j))+ &
3399:                             fnp(k)*(titau1(i-1,k-1,j)+titau1(i,k-1,j)))
3400:       titau2avg(i,k,j)=0.5*(fnm(k)*(titau2(i,k  ,j+1)+titau2(i,k  ,j))+ &
3401:                             fnp(k)*(titau2(i,k-1,j+1)+titau2(i,k-1,j)))
3402: !     tmpzy = 0.25*( zy(i-1,k,j  )+zy(i,k,j  )+ &
3403: !                    zy(i-1,k,j+1)+zy(i,k,j+1)  )
3404: !      tmpzeta_z = 0.5*(zeta_z(i,j)+zeta_z(i-1,j))
3405: !      titau1avg(i,k,j)=titau1avg(i,k,j)*zx(i,k,j)*tmpzeta_z
3406: !      titau2avg(i,k,j)=titau2avg(i,k,j)*tmpzy    *tmpzeta_z
3407: 
3408:       zx_at_u(i, k, j) = 0.5 * (zx(i, k, j) + zx(i, k + 1 , j))
3409:       zy_at_u(i, k, j) = 0.125 * (zy(i - 1, k, j) + zy(i, k, j) + &
3410:           zy(i - 1, k, j + 1) + zy(i, k, j + 1) + zy(i - 1, k + 1, j) + &
3411:           zy(i, k + 1, j) + zy(i - 1, k + 1, j + 1) + zy(i, k + 1, j + 1))
3412: 
3413: !     titau1avg(i,k,j)=titau1avg(i,k,j)*zx(i,k,j)
3414: !     titau2avg(i,k,j)=titau2avg(i,k,j)*tmpzy
3415: 
3416:    ENDDO
3417:    ENDDO
3418:    ENDDO
```

### `module_diffusion_em_horizontal_diffusion_w_2_3806_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:3806` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:3804`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 3806–3828:

```fortran
3806: !$acc parallel loop gang vector collapse(3) async(1)
3807:    DO j = j_start, j_end
3808:    DO k = kts,ktf
3809:    DO i = i_start, i_end
3810:       titau1avg(i,k,j)=0.25*(titau1(i+1,k+1,j)+titau1(i,k+1,j)+ &
3811:                              titau1(i+1,k  ,j)+titau1(i,k  ,j))
3812:       titau2avg(i,k,j)=0.25*(titau2(i,k+1,j+1)+titau2(i,k+1,j)+ &
3813:                              titau2(i,k  ,j+1)+titau2(i,k  ,j))
3814:       zx_at_w(i, k, j) = 0.5 * (zx(i, k, j) + zx(i + 1, k, j))
3815:       zy_at_w(i, k, j) = 0.5 * (zy(i, k, j) + zy(i, k, j + 1))
3816: 
3817: 
3818: 
3819: 
3820: 
3821: 
3822: 
3823: 
3824: 
3825: 
3826:    ENDDO
3827:    ENDDO
3828:    ENDDO
```

Original `.F` lines 3804–3826:

```fortran
3804: !$acc parallel loop gang vector collapse(3) async(1)
3805:    DO j = j_start, j_end
3806:    DO k = kts,ktf
3807:    DO i = i_start, i_end
3808:       titau1avg(i,k,j)=0.25*(titau1(i+1,k+1,j)+titau1(i,k+1,j)+ &
3809:                              titau1(i+1,k  ,j)+titau1(i,k  ,j))
3810:       titau2avg(i,k,j)=0.25*(titau2(i,k+1,j+1)+titau2(i,k+1,j)+ &
3811:                              titau2(i,k  ,j+1)+titau2(i,k  ,j))
3812:       zx_at_w(i, k, j) = 0.5 * (zx(i, k, j) + zx(i + 1, k, j))
3813:       zy_at_w(i, k, j) = 0.5 * (zy(i, k, j) + zy(i, k, j + 1))
3814: ! new
3815: !      tmpzx  =0.25*( zx(i,k  ,j)+zx(i+1,k  ,j)+ &
3816: !                     zx(i,k+1,j)+zx(i+1,k+1,j)  )
3817: !      tmpzy  =0.25*( zy(i,k  ,j)+zy(i,k  ,j+1)+ &
3818: !                     zy(i,k+1,j)+zy(i,k+1,j+1)  )
3819: 
3820: !      titau1avg(i,k,j)=titau1avg(i,k,j)*tmpzx
3821: !      titau2avg(i,k,j)=titau2avg(i,k,j)*tmpzy
3822: !      titau1avg(i,k,j)=titau1avg(i,k,j)*tmpzx*zeta_z(i,j)
3823: !      titau2avg(i,k,j)=titau2avg(i,k,j)*tmpzy*zeta_z(i,j)
3824:    ENDDO
3825:    ENDDO
3826:    ENDDO
```

### `module_diffusion_em_cal_titau_11_22_33_5681_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:5681` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:5675`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 5681–5690:

```fortran
5681: !$acc parallel loop gang vector collapse(3) async(1)
5682:         DO j = j_start, j_end
5683:         DO k = kts, ktf
5684:         DO i = i_start, i_end
5685: 
5686:           titau(i,k,j) = - rho(i,k,j) * xkx(i,k,j) * defor(i,k,j)
5687: 
5688:         END DO
5689:         END DO
5690:         END DO
```

Original `.F` lines 5675–5684:

```fortran
5675: !$acc parallel loop gang vector collapse(3) async(1)
5676:         DO j = j_start, j_end
5677:         DO k = kts, ktf
5678:         DO i = i_start, i_end
5679: 
5680:           titau(i,k,j) = - rho(i,k,j) * xkx(i,k,j) * defor(i,k,j)
5681: 
5682:         END DO
5683:         END DO
5684:         END DO
```

### `module_diffusion_em_cal_titau_12_21_5830_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:5830` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:5824`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 5830–5839:

```fortran
5830: !$acc parallel loop gang vector collapse(3) async(1)
5831:         DO j = j_start, j_end
5832:         DO k = kts, ktf
5833:         DO i = i_start, i_end
5834: 
5835:           titau(i,k,j) = - xkxavg(i,k,j) * defor(i,k,j)
5836: 
5837:         END DO
5838:         END DO
5839:         END DO
```

Original `.F` lines 5824–5833:

```fortran
5824: !$acc parallel loop gang vector collapse(3) async(1)
5825:         DO j = j_start, j_end
5826:         DO k = kts, ktf
5827:         DO i = i_start, i_end
5828: 
5829:           titau(i,k,j) = - xkxavg(i,k,j) * defor(i,k,j)
5830: 
5831:         END DO
5832:         END DO
5833:         END DO
```

### `module_diffusion_em_cal_titau_23_32_6142_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:6142` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:6136`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 6142–6151:

```fortran
6142: !$acc parallel loop gang vector collapse(3) async(1)
6143:         DO j = j_start, j_end
6144:         DO k = kts+1, ktf
6145:         DO i = i_start, i_end
6146: 
6147:           titau(i,k,j) = -  xkxavg(i,k,j) * defor(i,k,j)
6148: 
6149:         END DO
6150:         END DO
6151:         END DO
```

Original `.F` lines 6136–6145:

```fortran
6136: !$acc parallel loop gang vector collapse(3) async(1)
6137:         DO j = j_start, j_end
6138:         DO k = kts+1, ktf
6139:         DO i = i_start, i_end
6140: 
6141:           titau(i,k,j) = -  xkxavg(i,k,j) * defor(i,k,j)
6142: 
6143:         END DO
6144:         END DO
6145:         END DO
```

### `module_advect_em_advect_scalar_pd_6768_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:6768` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:6874`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Boundary/index conditions select a fixed stencil. flux_upwind uses MIN/MAX/ABS of the Courant number; flux3 uses SIGN of velocity. No field-dependent loop count or moisture threshold.

Preprocessed `.f90` lines 6768–6842:

```fortran
6768:       !$acc parallel loop gang vector private(cr,dx,mu,vel) async(1)
6769:       DO j = j_start, j_end
6770: 
6771:         IF( degrade_xs ) THEN
6772: 
6773:           DO i=i_start,i_start_f-1
6774: 
6775:             IF(i == ids+1) THEN 
6776:               DO k=kts,ktf
6777:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  
6778:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6779:                 vel = ru(i,k,j)/mu
6780:                 cr = vel*dt/dx
6781:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6782:                 fqx(i,k,j) = 0.5*(ru(i,k,j)) &
6783:                        *(field(i,k,j)+field(i-1,k,j))
6784:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6785:               ENDDO
6786:             ENDIF
6787: 
6788:             IF(i == ids+2) THEN  
6789:               DO k=kts,ktf
6790:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  
6791:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6792:                 vel = ru(i,k,j)
6793:                 cr = vel*dt/dx/mu
6794:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6795:                 fqx( i,k,j ) = vel*flux3( field(i-2,k,j), field(i-1,k,j),  &
6796:                                           field(i  ,k,j), field(i+1,k,j),  &
6797:                                           vel                             )
6798:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6799:               ENDDO
6800:             ENDIF
6801: 
6802:           ENDDO
6803: 
6804:         ENDIF
6805: 
6806:         IF( degrade_xe ) THEN
6807: 
6808:           DO i = i_end_f+1, i_end+1
6809: 
6810:             IF( i == ide-1 ) THEN 
6811:               DO k=kts,ktf
6812:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  
6813:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6814:                 vel = ru(i,k,j)
6815:                 cr = vel*dt/dx/mu
6816:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6817:                 fqx(i,k,j) = 0.5*(ru(i,k,j))      &
6818:                        *(field(i,k,j)+field(i-1,k,j))
6819:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6820:               ENDDO
6821:             ENDIF
6822: 
6823: 
6824:             IF( i == ide-2 ) THEN 
6825:               DO k=kts,ktf
6826:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  
6827:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6828:                 vel = ru(i,k,j)
6829:                 cr = vel*dt/dx/mu
6830:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6831:                 fqx( i,k,j ) = vel*flux3( field(i-2,k,j), field(i-1,k,j),  &
6832:                                           field(i  ,k,j), field(i+1,k,j),  &
6833:                                           vel                             )
6834:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6835:               ENDDO
6836:             ENDIF
6837: 
6838:           ENDDO
6839: 
6840:         ENDIF
6841: 
6842:       ENDDO  
```

Original `.F` lines 6874–6948:

```fortran
6874:       !$acc parallel loop gang vector private(cr,dx,mu,vel) async(1)
6875:       DO j = j_start, j_end
6876: 
6877:         IF( degrade_xs ) THEN
6878: 
6879:           DO i=i_start,i_start_f-1
6880: 
6881:             IF(i == ids+1) THEN ! second order
6882:               DO k=kts,ktf
6883:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  ! ADT eqn 48 d/dx
6884:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6885:                 vel = ru(i,k,j)/mu
6886:                 cr = vel*dt/dx
6887:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6888:                 fqx(i,k,j) = 0.5*(ru(i,k,j)) &
6889:                        *(field(i,k,j)+field(i-1,k,j))
6890:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6891:               ENDDO
6892:             ENDIF
6893: 
6894:             IF(i == ids+2) THEN  ! third order
6895:               DO k=kts,ktf
6896:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  ! ADT eqn 48 d/dx
6897:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6898:                 vel = ru(i,k,j)
6899:                 cr = vel*dt/dx/mu
6900:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6901:                 fqx( i,k,j ) = vel*flux3( field(i-2,k,j), field(i-1,k,j),  &
6902:                                           field(i  ,k,j), field(i+1,k,j),  &
6903:                                           vel                             )
6904:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6905:               ENDDO
6906:             ENDIF
6907: 
6908:           ENDDO
6909: 
6910:         ENDIF
6911: 
6912:         IF( degrade_xe ) THEN
6913: 
6914:           DO i = i_end_f+1, i_end+1
6915: 
6916:             IF( i == ide-1 ) THEN ! second order flux next to the boundary
6917:               DO k=kts,ktf
6918:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  ! ADT eqn 48 d/dx
6919:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6920:                 vel = ru(i,k,j)
6921:                 cr = vel*dt/dx/mu
6922:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6923:                 fqx(i,k,j) = 0.5*(ru(i,k,j))      &
6924:                        *(field(i,k,j)+field(i-1,k,j))
6925:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6926:               ENDDO
6927:             ENDIF
6928: 
6929: 
6930:             IF( i == ide-2 ) THEN ! third order flux one in from the boundary
6931:               DO k=kts,ktf
6932:                 dx = 2./(msfty(i,j)+msfty(i-1,j))/rdx  ! ADT eqn 48 d/dx
6933:                 mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i-1,j)+c2(k)))
6934:                 vel = ru(i,k,j)
6935:                 cr = vel*dt/dx/mu
6936:                 fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
6937:                 fqx( i,k,j ) = vel*flux3( field(i-2,k,j), field(i-1,k,j),  &
6938:                                           field(i  ,k,j), field(i+1,k,j),  &
6939:                                           vel                             )
6940:                 fqx(i,k,j) = fqx(i,k,j) - fqxl(i,k,j)
6941:               ENDDO
6942:             ENDIF
6943: 
6944:           ENDDO
6945: 
6946:         ENDIF
6947: 
6948:       ENDDO  ! enddo for outer J loop
```

### `module_advect_em_advect_scalar_pd_6676_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:6676` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:6782`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed stencil and bounds; flux_upwind contains MIN/MAX/ABS of the Courant number, and flux3, when used, contains SIGN of velocity. No conditional limiter body or field-dependent trip count occurs here.

Preprocessed `.f90` lines 6676–6692:

```fortran
6676:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6677:             DO k=kts,ktf
6678:             DO i = i_start, i_end
6679: 
6680:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  
6681:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6682:               vel = rv(i,k,j)
6683:               cr = vel*dt/dy/mu
6684:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6685: 
6686:               fqy( i, k, j) = vel*flux3(             &
6687:                    field(i,k,j-2),field(i,k,j-1),    &
6688:                    field(i,k,j),field(i,k,j+1),vel )
6689:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6690: 
6691:             ENDDO
6692:             ENDDO
```

Original `.F` lines 6782–6798:

```fortran
6782:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6783:             DO k=kts,ktf
6784:             DO i = i_start, i_end
6785: 
6786:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  ! ADT eqn 48 d/dy
6787:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6788:               vel = rv(i,k,j)
6789:               cr = vel*dt/dy/mu
6790:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6791: 
6792:               fqy( i, k, j) = vel*flux3(             &
6793:                    field(i,k,j-2),field(i,k,j-1),    &
6794:                    field(i,k,j),field(i,k,j+1),vel )
6795:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6796: 
6797:             ENDDO
6798:             ENDDO
```

### `module_advect_em_advect_scalar_pd_6618_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:6618` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:6724`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed stencil and bounds; flux_upwind contains MIN/MAX/ABS of the Courant number, and flux3, when used, contains SIGN of velocity. No conditional limiter body or field-dependent trip count occurs here.

Preprocessed `.f90` lines 6618–6634:

```fortran
6618:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6619:             DO k=kts,ktf
6620:             DO i = i_start, i_end
6621: 
6622:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  
6623:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6624:               vel = rv(i,k,j)
6625:               cr = vel*dt/dy/mu
6626:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6627: 
6628:               fqy(i,k, j) = 0.5*rv(i,k,j)*          &
6629:                      (field(i,k,j)+field(i,k,j-1))
6630: 
6631:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6632: 
6633:             ENDDO
6634:             ENDDO
```

Original `.F` lines 6724–6740:

```fortran
6724:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6725:             DO k=kts,ktf
6726:             DO i = i_start, i_end
6727: 
6728:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  ! ADT eqn 48 d/dy
6729:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6730:               vel = rv(i,k,j)
6731:               cr = vel*dt/dy/mu
6732:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6733: 
6734:               fqy(i,k, j) = 0.5*rv(i,k,j)*          &
6735:                      (field(i,k,j)+field(i,k,j-1))
6736: 
6737:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6738: 
6739:             ENDDO
6740:             ENDDO
```

### `module_diffusion_em_calculate_n2_1673_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.f90:1673` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_diffusion_em.F:1672`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed bounds and stencil arithmetic; no field-dependent branch, moisture threshold, or data-dependent loop count in this kernel.

Preprocessed `.f90` lines 1673–1679:

```fortran
1673: !$acc parallel loop gang vector collapse(2) async(1)
1674:     DO j = jts,jte
1675:     DO i = its,ite
1676:       tmp1sfc(i,j) = 0.0
1677:       tmp1top(i,j) = 0.0
1678:     END DO
1679:     END DO
```

Original `.F` lines 1672–1678:

```fortran
1672: !$acc parallel loop gang vector collapse(2) async(1)
1673:     DO j = jts,jte
1674:     DO i = its,ite
1675:       tmp1sfc(i,j) = 0.0
1676:       tmp1top(i,j) = 0.0
1677:     END DO
1678:     END DO
```

### `module_advect_em_advect_scalar_pd_6657_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:6657` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:6763`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Fixed stencil and bounds; flux_upwind contains MIN/MAX/ABS of the Courant number, and flux3, when used, contains SIGN of velocity. No conditional limiter body or field-dependent trip count occurs here.

Preprocessed `.f90` lines 6657–6672:

```fortran
6657:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6658:             DO k=kts,ktf
6659:             DO i = i_start, i_end
6660: 
6661:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  
6662:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6663:               vel = rv(i,k,j)
6664:               cr = vel*dt/dy/mu
6665:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6666: 
6667:               fqy(i, k, j ) = 0.5*rv(i,k,j)*      &
6668:                      (field(i,k,j)+field(i,k,j-1))
6669:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6670: 
6671:             ENDDO
6672:             ENDDO
```

Original `.F` lines 6763–6778:

```fortran
6763:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
6764:             DO k=kts,ktf
6765:             DO i = i_start, i_end
6766: 
6767:               dy = 2./(msftx(i,j)+msftx(i,j-1))/rdy  ! ADT eqn 48 d/dy
6768:               mu = 0.5*((c1(k)*mut(i,j)+c2(k))+(c1(k)*mut(i,j-1)+c2(k)))
6769:               vel = rv(i,k,j)
6770:               cr = vel*dt/dy/mu
6771:               fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
6772: 
6773:               fqy(i, k, j ) = 0.5*rv(i,k,j)*      &
6774:                      (field(i,k,j)+field(i,k,j-1))
6775:               fqy(i,k,j) = fqy(i,k,j) - fqyl(i,k,j)
6776: 
6777:             ENDDO
6778:             ENDDO
```

### `module_advect_em_advect_scalar_pd_7895_gpu`

Source: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.f90:7895` and `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/base/tree/WRFV4.8.0/dyn_em/module_advect_em.F:8003`. The script verifies a unique match of normalized executable statements and OpenACC directives.

Field-dependent limiter: flux_out > ph_low enables scaling; flux signs select writes. The enclosing bounds are fixed by the tile; there is no data-dependent loop count.

Preprocessed `.f90` lines 7895–7915:

```fortran
7895:    !$acc parallel loop collapse(3) independent private(scale) async(1)
7896:    DO j=j_start, j_end
7897:    DO k=kts, ktf
7898: !DIR$ vector always
7899:    DO i=i_start, i_end
7900:      IF( flux_out(i,k,j) .gt. ph_low(i,k,j) ) THEN
7901:        scale = max(0.,ph_low(i,k,j)/(flux_out(i,k,j)+eps))
7902:        IF( fqx (i+1,k,j) .gt. 0.) fqx(i+1,k,j) = scale*fqx(i+1,k,j)
7903:        IF( fqx (i  ,k,j) .lt. 0.) fqx(i  ,k,j) = scale*fqx(i  ,k,j)
7904:        IF( fqy (i,k,j+1) .gt. 0.) fqy(i,k,j+1) = scale*fqy(i,k,j+1)
7905:        IF( fqy (i,k,j  ) .lt. 0.) fqy(i,k,j  ) = scale*fqy(i,k,j  )
7906: 
7907: 
7908:        IF( fqz (i,k+1,j) .lt. 0.) fqz(i,k+1,j) = scale*fqz(i,k+1,j)
7909:        IF( fqz (i,k  ,j) .gt. 0.) fqz(i,k  ,j) = scale*fqz(i,k  ,j)
7910: 
7911:      END IF
7912: 
7913:    ENDDO
7914:    ENDDO
7915:    ENDDO
```

Original `.F` lines 8003–8023:

```fortran
8003:    !$acc parallel loop collapse(3) independent private(scale) async(1)
8004:    DO j=j_start, j_end
8005:    DO k=kts, ktf
8006: !DIR$ vector always
8007:    DO i=i_start, i_end
8008:      IF( flux_out(i,k,j) .gt. ph_low(i,k,j) ) THEN
8009:        scale = max(0.,ph_low(i,k,j)/(flux_out(i,k,j)+eps))
8010:        IF( fqx (i+1,k,j) .gt. 0.) fqx(i+1,k,j) = scale*fqx(i+1,k,j)
8011:        IF( fqx (i  ,k,j) .lt. 0.) fqx(i  ,k,j) = scale*fqx(i  ,k,j)
8012:        IF( fqy (i,k,j+1) .gt. 0.) fqy(i,k,j+1) = scale*fqy(i,k,j+1)
8013:        IF( fqy (i,k,j  ) .lt. 0.) fqy(i,k,j  ) = scale*fqy(i,k,j  )
8014: !  note: z flux is opposite sign in mass coordinate because
8015: !  vertical coordinate decreases with increasing k
8016:        IF( fqz (i,k+1,j) .lt. 0.) fqz(i,k+1,j) = scale*fqz(i,k+1,j)
8017:        IF( fqz (i,k  ,j) .gt. 0.) fqz(i,k  ,j) = scale*fqz(i,k  ,j)
8018: 
8019:      END IF
8020: 
8021:    ENDDO
8022:    ENDDO
8023:    ENDDO
```

## Per-step launch geometry

The catalog retains every observed grid, block, register, shared-memory, local-memory, launch-type, and cache-setting variant. A matrix entry such as `G01×6` means six launches of that catalog configuration. Variants differ across rank tile extents; compare within a rank. Every growing kernel has the same configuration multiset and launch count in every analyzed step. This confirms the slowdown involves existing launches. It does not establish identical pointer arguments or field values. Evidence: `out/geometry_steps.csv` and `out/geometry_stability.json`.

Evidence: `out/geometry_catalog.md`.

| ID | Kernel | Grid X×Y×Z | Block X×Y×Z | Registers/thread | Static/dynamic shared B | Local B/thread | Launch type/cache |
| --- | --- | --- | --- | --- | --- | --- | --- |
| G01 | module_advect_em_advect_scalar_pd_6618_gpu | 231×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G02 | module_advect_em_advect_scalar_pd_6657_gpu | 231×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G03 | module_advect_em_advect_scalar_pd_6676_gpu | 231×1×1 | 128×1×1 | 44 | 0/0 | 0 | 1/1 |
| G04 | module_advect_em_advect_scalar_pd_6768_gpu | 4×1×1 | 128×1×1 | 96 | 0/0 | 0 | 1/1 |
| G05 | module_advect_em_advect_scalar_pd_7715_gpu | 1954×1×1 | 128×1×1 | 34 | 0/0 | 0 | 1/1 |
| G06 | module_advect_em_advect_scalar_pd_7715_gpu | 1958×1×1 | 128×1×1 | 34 | 0/0 | 0 | 1/1 |
| G07 | module_advect_em_advect_scalar_pd_7715_gpu | 1961×1×1 | 128×1×1 | 34 | 0/0 | 0 | 1/1 |
| G08 | module_advect_em_advect_scalar_pd_7854_gpu | 114774×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G09 | module_advect_em_advect_scalar_pd_7854_gpu | 115004×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G10 | module_advect_em_advect_scalar_pd_7854_gpu | 115235×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G11 | module_advect_em_advect_scalar_pd_7870_gpu | 114774×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G12 | module_advect_em_advect_scalar_pd_7870_gpu | 115004×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G13 | module_advect_em_advect_scalar_pd_7870_gpu | 115235×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G14 | module_diffusion_em_cal_titau_11_22_33_5681_gpu | 115004×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G15 | module_diffusion_em_cal_titau_12_21_5785_gpu | 115004×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G16 | module_diffusion_em_cal_titau_12_21_5830_gpu | 115004×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G17 | module_diffusion_em_cal_titau_13_31_5939_gpu | 112829×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G18 | module_diffusion_em_cal_titau_13_31_5939_gpu | 113055×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G19 | module_diffusion_em_cal_titau_23_32_6098_gpu | 112829×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G20 | module_diffusion_em_cal_titau_23_32_6098_gpu | 113055×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G21 | module_diffusion_em_cal_titau_23_32_6142_gpu | 112829×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G22 | module_diffusion_em_cal_titau_23_32_6142_gpu | 113055×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G23 | module_diffusion_em_calculate_n2_1673_gpu | 1954×1×1 | 128×1×1 | 34 | 0/0 | 0 | 1/1 |
| G24 | module_diffusion_em_horizontal_diffusion_s_3996_gpu | 114544×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G25 | module_diffusion_em_horizontal_diffusion_s_3996_gpu | 114774×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G26 | module_diffusion_em_horizontal_diffusion_s_3996_gpu | 115004×1×1 | 128×1×1 | 38 | 0/0 | 0 | 1/1 |
| G27 | module_diffusion_em_horizontal_diffusion_s_4081_gpu | 114544×1×1 | 128×1×1 | 43 | 0/0 | 0 | 1/1 |
| G28 | module_diffusion_em_horizontal_diffusion_s_4081_gpu | 114774×1×1 | 128×1×1 | 43 | 0/0 | 0 | 1/1 |
| G29 | module_diffusion_em_horizontal_diffusion_s_4081_gpu | 115004×1×1 | 128×1×1 | 43 | 0/0 | 0 | 1/1 |
| G30 | module_diffusion_em_horizontal_diffusion_s_4100_gpu | 112377×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G31 | module_diffusion_em_horizontal_diffusion_s_4100_gpu | 112603×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G32 | module_diffusion_em_horizontal_diffusion_s_4100_gpu | 112829×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G33 | module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 112603×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G34 | module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 112829×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G35 | module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 112603×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G36 | module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 112829×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G37 | module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 114315×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G38 | module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 114544×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |
| G39 | module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 114774×1×1 | 128×1×1 | 40 | 0/0 | 0 | 1/1 |

Evidence: `out/geometry_by_step.md`.

| Kernel | Rank | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0 | G32×7 | G32×7 | G32×7 | G32×7 | G32×7 | G32×7 | G32×7 | G32×7 | G32×7 | G32×7 | G32×7 | G32×7 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 1 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 2 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 | G31×7 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 3 | G30×7 | G30×7 | G30×7 | G30×7 | G30×7 | G30×7 | G30×7 | G30×7 | G30×7 | G30×7 | G30×7 | G30×7 |
| module_advect_em_advect_scalar_pd_7870_gpu | 0 | G13×6 | G13×6 | G13×6 | G13×6 | G13×6 | G13×6 | G13×6 | G13×6 | G13×6 | G13×6 | G13×6 | G13×6 |
| module_advect_em_advect_scalar_pd_7870_gpu | 1 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 |
| module_advect_em_advect_scalar_pd_7870_gpu | 2 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 | G12×6 |
| module_advect_em_advect_scalar_pd_7870_gpu | 3 | G11×6 | G11×6 | G11×6 | G11×6 | G11×6 | G11×6 | G11×6 | G11×6 | G11×6 | G11×6 | G11×6 | G11×6 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0 | G26×7 | G26×7 | G26×7 | G26×7 | G26×7 | G26×7 | G26×7 | G26×7 | G26×7 | G26×7 | G26×7 | G26×7 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 1 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 2 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 | G25×7 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 3 | G24×7 | G24×7 | G24×7 | G24×7 | G24×7 | G24×7 | G24×7 | G24×7 | G24×7 | G24×7 | G24×7 | G24×7 |
| module_advect_em_advect_scalar_pd_7854_gpu | 0 | G10×6 | G10×6 | G10×6 | G10×6 | G10×6 | G10×6 | G10×6 | G10×6 | G10×6 | G10×6 | G10×6 | G10×6 |
| module_advect_em_advect_scalar_pd_7854_gpu | 1 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 |
| module_advect_em_advect_scalar_pd_7854_gpu | 2 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 | G09×6 |
| module_advect_em_advect_scalar_pd_7854_gpu | 3 | G08×6 | G08×6 | G08×6 | G08×6 | G08×6 | G08×6 | G08×6 | G08×6 | G08×6 | G08×6 | G08×6 | G08×6 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0 | G29×7 | G29×7 | G29×7 | G29×7 | G29×7 | G29×7 | G29×7 | G29×7 | G29×7 | G29×7 | G29×7 | G29×7 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 1 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 2 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 | G28×7 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 3 | G27×7 | G27×7 | G27×7 | G27×7 | G27×7 | G27×7 | G27×7 | G27×7 | G27×7 | G27×7 | G27×7 | G27×7 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 0 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 1 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 3 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 | G15×2 |
| module_advect_em_advect_scalar_pd_7715_gpu | 0 | G07×6 | G07×6 | G07×6 | G07×6 | G07×6 | G07×6 | G07×6 | G07×6 | G07×6 | G07×6 | G07×6 | G07×6 |
| module_advect_em_advect_scalar_pd_7715_gpu | 1 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 |
| module_advect_em_advect_scalar_pd_7715_gpu | 2 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 | G06×6 |
| module_advect_em_advect_scalar_pd_7715_gpu | 3 | G05×6 | G05×6 | G05×6 | G05×6 | G05×6 | G05×6 | G05×6 | G05×6 | G05×6 | G05×6 | G05×6 | G05×6 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 0 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 2 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 | G20×1 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 3 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 | G19×1 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 0 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 | G18×1 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 2 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 3 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 | G17×1 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 2 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 | G36×1 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 3 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 | G35×1 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 0 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 | G34×1 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 2 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 3 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 | G33×1 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 0 | G39×1 | G39×1 | G39×1 | G39×1 | G39×1 | G39×1 | G39×1 | G39×1 | G39×1 | G39×1 | G39×1 | G39×1 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 2 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 | G38×1 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 3 | G37×1 | G37×1 | G37×1 | G37×1 | G37×1 | G37×1 | G37×1 | G37×1 | G37×1 | G37×1 | G37×1 | G37×1 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 0 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 1 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 3 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 | G14×2 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 0 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 1 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 3 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 | G16×2 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 0 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 2 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 | G22×1 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 3 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 | G21×1 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 |
| module_advect_em_advect_scalar_pd_6768_gpu | 1 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 |
| module_advect_em_advect_scalar_pd_6768_gpu | 2 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 |
| module_advect_em_advect_scalar_pd_6768_gpu | 3 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 | G04×6 |
| module_advect_em_advect_scalar_pd_6676_gpu | 0 | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent |
| module_advect_em_advect_scalar_pd_6676_gpu | 1 | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent |
| module_advect_em_advect_scalar_pd_6676_gpu | 2 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 |
| module_advect_em_advect_scalar_pd_6676_gpu | 3 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 | G03×6 |
| module_advect_em_advect_scalar_pd_6618_gpu | 0 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 |
| module_advect_em_advect_scalar_pd_6618_gpu | 1 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 | G01×6 |
| module_advect_em_advect_scalar_pd_6618_gpu | 2 | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent |
| module_advect_em_advect_scalar_pd_6618_gpu | 3 | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent |
| module_diffusion_em_calculate_n2_1673_gpu | 0 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 |
| module_diffusion_em_calculate_n2_1673_gpu | 1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 |
| module_diffusion_em_calculate_n2_1673_gpu | 2 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 |
| module_diffusion_em_calculate_n2_1673_gpu | 3 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 | G23×1 |
| module_advect_em_advect_scalar_pd_6657_gpu | 0 | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent |
| module_advect_em_advect_scalar_pd_6657_gpu | 1 | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent | absent |
| module_advect_em_advect_scalar_pd_6657_gpu | 2 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 |
| module_advect_em_advect_scalar_pd_6657_gpu | 3 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 | G02×6 |

## Complete per-step evidence

### Per-kernel faults and summed duration for every rank/step

Each cell is weighted fault count / summed kernel milliseconds. The union of the top late-fault kernels and the top growing kernels is shown, including zero contributions. All other kernels are retained in `out/kernel_steps.csv`.

Evidence: `out/combined_kernel_steps.md`.

| Kernel | Rank | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| module_big_step_utilities_em_zero_tend_4708_gpu | 0 | 49846 / 787.285 | 17776 / 294.229 | 11008 / 188.069 | 10879 / 189.384 | 12437 / 190.769 | 11381 / 188.820 | 11354 / 193.658 | 10946 / 187.674 | 12412 / 190.228 | 12439 / 198.791 | 12128 / 190.614 | 11682 / 192.897 |
| module_big_step_utilities_em_zero_tend_4708_gpu | 1 | 31419 / 739.382 | 18249 / 279.201 | 10781 / 182.506 | 10665 / 181.173 | 12508 / 182.094 | 12554 / 182.054 | 11232 / 182.017 | 9635 / 181.058 | 12233 / 181.250 | 12621 / 183.708 | 12383 / 202.557 | 12326 / 191.957 |
| module_big_step_utilities_em_zero_tend_4708_gpu | 2 | 36255 / 795.993 | 18639 / 308.169 | 11026 / 191.855 | 10932 / 197.294 | 12786 / 195.645 | 11911 / 190.131 | 10937 / 186.451 | 11358 / 194.067 | 12404 / 195.783 | 12449 / 191.720 | 12364 / 189.489 | 11088 / 188.891 |
| module_big_step_utilities_em_zero_tend_4708_gpu | 3 | 40907 / 781.621 | 18658 / 293.957 | 10865 / 187.831 | 11185 / 187.401 | 12546 / 188.073 | 12660 / 187.102 | 10813 / 185.174 | 10889 / 186.176 | 12629 / 188.952 | 12581 / 188.461 | 12685 / 187.122 | 12463 / 187.879 |
| module_advect_em_advect_scalar_pd_7854_gpu | 0 | 10699 / 113.683 | 0 / 1.448 | 0 / 1.449 | 10604 / 114.026 | 10652 / 116.086 | 10416 / 113.901 | 10605 / 114.188 | 4044 / 118.504 | 10340 / 113.923 | 10402 / 115.380 | 10267 / 118.612 | 10236 / 114.443 |
| module_advect_em_advect_scalar_pd_7854_gpu | 1 | 11062 / 113.081 | 0 / 1.449 | 0 / 1.452 | 0 / 1.448 | 0 / 1.446 | 10276 / 112.383 | 9480 / 112.446 | 8509 / 111.630 | 10875 / 111.252 | 11002 / 119.680 | 10872 / 117.934 | 9919 / 119.832 |
| module_advect_em_advect_scalar_pd_7854_gpu | 2 | 10891 / 124.265 | 5 / 1.521 | 12 / 1.591 | 11222 / 121.200 | 11276 / 123.201 | 10272 / 120.982 | 7939 / 126.987 | 4270 / 120.748 | 10988 / 119.744 | 11182 / 130.051 | 11194 / 118.775 | 10972 / 122.140 |
| module_advect_em_advect_scalar_pd_7854_gpu | 3 | 10837 / 120.975 | 6 / 1.524 | 15 / 1.609 | 14 / 1.601 | 0 / 1.437 | 11113 / 122.215 | 10265 / 122.226 | 6773 / 121.005 | 11246 / 120.484 | 11325 / 120.421 | 11630 / 120.603 | 10837 / 120.268 |
| module_advect_em_advect_scalar_pd_7870_gpu | 0 | 0 / 1.219 | 0 / 1.206 | 0 / 1.206 | 10087 / 114.442 | 10243 / 116.687 | 8900 / 114.297 | 9682 / 115.541 | 4633 / 119.639 | 10315 / 114.553 | 10310 / 118.875 | 9556 / 122.418 | 9330 / 115.127 |
| module_advect_em_advect_scalar_pd_7870_gpu | 1 | 0 / 1.214 | 0 / 1.205 | 0 / 1.206 | 0 / 1.209 | 0 / 1.208 | 0 / 1.213 | 0 / 1.213 | 9586 / 109.910 | 10163 / 110.149 | 10432 / 120.001 | 10477 / 118.420 | 10002 / 120.027 |
| module_advect_em_advect_scalar_pd_7870_gpu | 2 | 13 / 1.301 | 13 / 1.282 | 8 / 1.317 | 10021 / 117.622 | 10333 / 123.006 | 10596 / 120.789 | 6953 / 122.675 | 4810 / 120.424 | 10520 / 121.757 | 10654 / 128.350 | 10483 / 117.614 | 10091 / 122.205 |
| module_advect_em_advect_scalar_pd_7870_gpu | 3 | 12 / 1.301 | 13 / 1.290 | 0 / 1.199 | 5 / 1.388 | 3 / 1.337 | 0 / 1.208 | 0 / 1.207 | 6866 / 121.051 | 10697 / 119.997 | 10623 / 119.817 | 10446 / 119.484 | 9404 / 119.563 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0 | 0 / 2.609 | 0 / 2.600 | 0 / 2.606 | 0 / 2.609 | 12106 / 137.385 | 11959 / 138.459 | 11620 / 137.960 | 12204 / 137.104 | 12075 / 137.929 | 11163 / 137.158 | 11027 / 138.131 | 12386 / 138.683 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 1 | 0 / 2.606 | 0 / 2.602 | 0 / 2.611 | 0 / 2.608 | 0 / 2.609 | 0 / 2.605 | 0 / 2.606 | 0 / 2.605 | 0 / 2.605 | 0 / 2.627 | 0 / 2.626 | 0 / 2.605 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 2 | 0 / 2.606 | 0 / 2.608 | 0 / 2.605 | 0 / 2.607 | 12180 / 143.803 | 10627 / 141.275 | 9994 / 142.017 | 12553 / 146.707 | 11746 / 148.022 | 11885 / 140.346 | 10865 / 139.179 | 11256 / 138.533 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 3 | 0 / 2.596 | 0 / 2.594 | 0 / 2.599 | 0 / 2.598 | 0 / 2.598 | 0 / 2.603 | 0 / 2.602 | 0 / 2.602 | 0 / 2.604 | 0 / 2.631 | 0 / 2.630 | 0 / 2.601 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0 | 0 / 1.139 | 0 / 1.140 | 0 / 1.138 | 9020 / 126.295 | 9658 / 127.493 | 10114 / 128.646 | 10095 / 128.621 | 9106 / 128.295 | 10030 / 128.939 | 10207 / 127.647 | 9433 / 129.107 | 10188 / 127.074 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 1 | 0 / 1.139 | 0 / 1.139 | 0 / 1.138 | 0 / 1.138 | 0 / 1.137 | 0 / 1.140 | 0 / 1.139 | 0 / 1.188 | 0 / 1.186 | 0 / 1.190 | 0 / 1.192 | 9515 / 127.060 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 2 | 0 / 1.135 | 0 / 1.136 | 0 / 1.134 | 9832 / 135.339 | 10140 / 132.825 | 10384 / 129.906 | 10209 / 128.487 | 9499 / 130.155 | 10318 / 135.032 | 10014 / 126.831 | 9564 / 127.320 | 10175 / 128.651 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 3 | 0 / 1.137 | 0 / 1.137 | 0 / 1.135 | 0 / 1.135 | 0 / 1.135 | 0 / 1.136 | 0 / 1.135 | 0 / 1.188 | 0 / 1.189 | 0 / 1.191 | 0 / 1.191 | 10148 / 128.294 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0 | 0 / 2.501 | 0 / 2.510 | 0 / 2.507 | 5432 / 198.365 | 4358 / 197.538 | 5100 / 197.286 | 4546 / 195.897 | 5229 / 197.623 | 4859 / 197.447 | 5229 / 195.915 | 5471 / 200.934 | 4691 / 195.247 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 1 | 0 / 2.510 | 0 / 2.514 | 0 / 2.513 | 0 / 2.525 | 0 / 2.525 | 0 / 2.518 | 0 / 2.516 | 9447 / 130.155 | 11992 / 130.741 | 5421 / 198.039 | 5218 / 196.956 | 5368 / 196.347 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 2 | 0 / 2.500 | 0 / 2.510 | 0 / 2.506 | 5293 / 204.344 | 4461 / 200.688 | 4788 / 198.547 | 4857 / 199.884 | 5363 / 204.440 | 4776 / 206.076 | 4654 / 196.897 | 4943 / 198.623 | 4779 / 198.474 |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 3 | 0 / 2.506 | 0 / 2.531 | 0 / 2.525 | 0 / 2.523 | 0 / 2.522 | 0 / 2.511 | 0 / 2.512 | 10489 / 143.265 | 12164 / 142.339 | 5177 / 200.797 | 5279 / 198.914 | 5107 / 199.386 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 0 | 0 / 52.073 | 16 / 0.972 | 5 / 0.722 | 2872 / 56.645 | 2938 / 56.748 | 0 / 57.119 | 2844 / 57.843 | 1426 / 56.930 | 2940 / 56.758 | 2841 / 55.870 | 2853 / 56.417 | 2437 / 56.506 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 1 | 0 / 49.824 | 15 / 0.872 | 18 / 0.856 | 0 / 0.386 | 0 / 0.386 | 3048 / 36.200 | 3315 / 37.036 | 3013 / 55.182 | 2958 / 54.862 | 3107 / 56.629 | 2859 / 56.671 | 2691 / 57.365 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 2 | 0 / 54.502 | 33 / 1.425 | 24 / 1.219 | 2898 / 59.026 | 2996 / 57.592 | 3012 / 57.470 | 0 / 56.652 | 1518 / 57.885 | 2975 / 59.080 | 2930 / 58.217 | 2858 / 57.556 | 2297 / 56.476 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 3 | 3565 / 54.036 | 17 / 1.261 | 26 / 1.175 | 16 / 1.094 | 17 / 0.956 | 3326 / 38.877 | 3080 / 36.203 | 3212 / 57.865 | 3127 / 57.816 | 3041 / 58.590 | 3144 / 57.149 | 2586 / 57.734 |
| module_big_step_utilities_em_initialize_moist_old_6765_gpu | 0 | 1878 / 42.030 | 1257 / 17.655 | 1393 / 17.396 | 1412 / 17.159 | 1325 / 17.329 | 1375 / 18.109 | 1357 / 18.019 | 1333 / 17.500 | 1426 / 17.958 | 1315 / 17.443 | 1429 / 17.402 | 1291 / 18.465 |
| module_big_step_utilities_em_initialize_moist_old_6765_gpu | 1 | 1632 / 40.607 | 1377 / 17.232 | 1392 / 17.443 | 1408 / 16.997 | 1484 / 17.670 | 1391 / 17.515 | 1398 / 16.951 | 1548 / 17.590 | 1392 / 16.856 | 1435 / 17.700 | 1351 / 17.851 | 1434 / 17.737 |
| module_big_step_utilities_em_initialize_moist_old_6765_gpu | 2 | 1730 / 44.778 | 1332 / 18.702 | 1336 / 19.362 | 1386 / 19.172 | 1372 / 18.502 | 1433 / 18.532 | 1379 / 17.946 | 1316 / 18.812 | 1492 / 18.785 | 1547 / 18.587 | 1454 / 18.129 | 1404 / 18.964 |
| module_big_step_utilities_em_initialize_moist_old_6765_gpu | 3 | 1683 / 42.601 | 1334 / 18.868 | 1384 / 18.675 | 1348 / 18.419 | 1305 / 18.565 | 1450 / 19.025 | 1367 / 18.275 | 1354 / 18.404 | 1347 / 18.801 | 1431 / 18.826 | 1263 / 18.556 | 1335 / 18.467 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 0 | 1649 / 19.371 | 0 / 0.213 | 0 / 0.213 | 1470 / 28.914 | 1433 / 28.847 | 1348 / 28.409 | 1384 / 28.621 | 0 / 28.615 | 1335 / 28.131 | 1508 / 28.474 | 1596 / 28.519 | 1354 / 28.621 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 1 | 1315 / 18.294 | 0 / 0.213 | 0 / 0.214 | 0 / 0.213 | 0 / 0.214 | 1675 / 18.079 | 1735 / 18.490 | 1454 / 27.752 | 1403 / 27.405 | 1393 / 28.532 | 1443 / 28.993 | 1465 / 28.687 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 2 | 1241 / 19.988 | 0 / 0.213 | 0 / 0.213 | 1452 / 29.309 | 1405 / 28.906 | 1518 / 30.370 | 1339 / 29.590 | 0 / 29.759 | 1373 / 29.648 | 1353 / 29.191 | 1440 / 29.688 | 1503 / 29.699 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 3 | 1751 / 19.733 | 0 / 0.213 | 0 / 0.213 | 0 / 0.213 | 0 / 0.213 | 1816 / 19.536 | 1736 / 19.675 | 1475 / 29.237 | 1556 / 29.571 | 1454 / 29.332 | 1524 / 29.419 | 1425 / 29.663 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 0 | 0 / 18.981 | 0 / 0.195 | 0 / 0.193 | 1329 / 28.127 | 1194 / 28.081 | 1318 / 28.245 | 1246 / 28.518 | 1167 / 28.362 | 1309 / 28.713 | 1192 / 27.929 | 1241 / 28.641 | 1406 / 29.007 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 1 | 0 / 19.081 | 0 / 0.195 | 0 / 0.195 | 0 / 0.194 | 0 / 0.195 | 1676 / 18.367 | 1666 / 17.808 | 1014 / 27.944 | 1345 / 27.318 | 1337 / 28.251 | 1350 / 28.510 | 1362 / 28.554 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 2 | 0 / 19.471 | 0 / 0.194 | 0 / 0.193 | 1222 / 29.688 | 1307 / 29.305 | 1307 / 29.686 | 1364 / 30.225 | 936 / 29.269 | 1348 / 30.321 | 1287 / 28.989 | 1298 / 29.056 | 1242 / 29.079 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 3 | 1702 / 19.321 | 0 / 0.196 | 0 / 0.194 | 0 / 0.193 | 0 / 0.193 | 1769 / 20.173 | 1748 / 19.778 | 1286 / 28.941 | 1337 / 29.243 | 1316 / 28.681 | 1408 / 29.601 | 1297 / 28.529 |
| module_diffusion_em_smag2d_km_2124_gpu | 0 | 3298 / 85.512 | 1139 / 1.462 | 1017 / 1.432 | 1150 / 1.840 | 1149 / 1.902 | 0 / 1.819 | 1140 / 1.477 | 1007 / 1.976 | 1083 / 1.894 | 1104 / 1.914 | 1083 / 1.879 | 1142 / 1.521 |
| module_diffusion_em_smag2d_km_2124_gpu | 1 | 3175 / 82.825 | 1201 / 1.577 | 1178 / 1.553 | 1145 / 1.688 | 1172 / 1.609 | 1175 / 1.498 | 1097 / 1.634 | 926 / 1.733 | 1177 / 1.722 | 1184 / 1.898 | 1178 / 1.906 | 920 / 1.567 |
| module_diffusion_em_smag2d_km_2124_gpu | 2 | 3070 / 87.192 | 918 / 1.654 | 872 / 1.847 | 914 / 1.543 | 1034 / 1.546 | 881 / 1.837 | 0 / 1.501 | 934 / 1.573 | 901 / 1.565 | 970 / 1.520 | 921 / 1.604 | 882 / 1.479 |
| module_diffusion_em_smag2d_km_2124_gpu | 3 | 2780 / 86.350 | 931 / 2.064 | 934 / 1.971 | 934 / 1.960 | 945 / 1.583 | 925 / 1.980 | 940 / 1.889 | 925 / 2.044 | 941 / 1.927 | 935 / 1.900 | 924 / 1.986 | 936 / 1.604 |
| module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 0 | 940 / 4.706 | 937 / 4.808 | 937 / 4.830 | 949 / 4.784 | 930 / 4.668 | 938 / 4.745 | 942 / 4.815 | 942 / 4.560 | 950 / 4.665 | 962 / 4.481 | 952 / 4.631 | 953 / 4.650 |
| module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 1 | 930 / 4.588 | 934 / 4.528 | 935 / 4.548 | 946 / 4.462 | 931 / 4.546 | 945 / 4.468 | 930 / 4.476 | 939 / 4.487 | 933 / 4.528 | 943 / 4.520 | 952 / 4.446 | 950 / 4.486 |
| module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 2 | 932 / 4.898 | 946 / 4.759 | 936 / 4.730 | 947 / 4.733 | 933 / 4.563 | 945 / 4.603 | 934 / 4.655 | 940 / 4.496 | 927 / 4.663 | 946 / 4.646 | 959 / 4.726 | 959 / 4.473 |
| module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 3 | 921 / 4.864 | 949 / 4.830 | 936 / 4.854 | 944 / 4.575 | 920 / 4.824 | 934 / 4.613 | 921 / 4.714 | 923 / 4.809 | 935 / 4.860 | 943 / 4.627 | 950 / 4.595 | 949 / 4.652 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 0 | 0 / 0.970 | 13 / 1.078 | 0 / 0.366 | 1337 / 28.874 | 1397 / 28.787 | 0 / 28.720 | 1362 / 28.495 | 1371 / 28.893 | 1347 / 28.828 | 1300 / 27.938 | 1323 / 28.799 | 1337 / 28.766 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 1 | 0 / 0.902 | 8 / 0.998 | 0 / 0.365 | 0 / 0.366 | 0 / 0.366 | 0 / 0.387 | 14 / 1.256 | 19 / 2.150 | 0 / 0.385 | 1759 / 20.555 | 1771 / 20.619 | 1366 / 28.401 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 2 | 0 / 0.976 | 8 / 0.847 | 0 / 0.366 | 1306 / 30.094 | 1286 / 28.663 | 1391 / 28.787 | 0 / 28.942 | 1395 / 29.653 | 1317 / 29.986 | 1396 / 29.189 | 1347 / 29.718 | 1335 / 29.038 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 3 | 13 / 0.983 | 12 / 1.037 | 0 / 0.368 | 0 / 0.368 | 0 / 0.367 | 26 / 1.375 | 22 / 1.395 | 34 / 2.207 | 0 / 0.386 | 1685 / 20.595 | 1727 / 20.458 | 1450 / 29.201 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0 | 0 / 0.377 | 0 / 0.366 | 0 / 0.365 | 249 / 28.387 | 1373 / 28.156 | 1243 / 28.630 | 1395 / 28.538 | 104 / 28.143 | 1302 / 28.951 | 1367 / 28.905 | 1364 / 28.992 | 1371 / 28.931 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 1 | 0 / 0.379 | 0 / 0.366 | 0 / 0.366 | 0 / 0.365 | 0 / 0.365 | 0 / 0.380 | 0 / 0.380 | 0 / 0.379 | 0 / 0.378 | 1724 / 20.631 | 1714 / 20.141 | 929 / 28.747 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 2 | 0 / 0.378 | 0 / 0.366 | 0 / 0.365 | 263 / 29.970 | 1326 / 28.659 | 1124 / 29.002 | 1315 / 29.890 | 0 / 29.316 | 1281 / 29.693 | 1432 / 28.916 | 1400 / 29.571 | 1338 / 28.482 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 3 | 0 / 0.378 | 0 / 0.368 | 0 / 0.369 | 0 / 0.369 | 0 / 0.369 | 0 / 0.379 | 0 / 0.380 | 0 / 0.379 | 0 / 0.379 | 1699 / 20.424 | 1783 / 20.291 | 1020 / 29.673 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 0 | 0 / 0.328 | 0 / 0.324 | 0 / 0.323 | 0 / 0.327 | 1427 / 16.823 | 0 / 16.378 | 1317 / 17.324 | 1341 / 16.804 | 1334 / 17.967 | 1349 / 16.740 | 1510 / 17.399 | 1346 / 17.441 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 1 | 0 / 0.328 | 0 / 0.324 | 0 / 0.324 | 0 / 0.323 | 0 / 0.324 | 0 / 0.328 | 0 / 0.328 | 0 / 0.327 | 0 / 0.328 | 0 / 0.327 | 0 / 0.329 | 0 / 0.327 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 2 | 0 / 0.327 | 0 / 0.323 | 0 / 0.323 | 0 / 0.326 | 1491 / 17.673 | 1425 / 17.984 | 0 / 17.951 | 1489 / 17.257 | 1429 / 18.527 | 1427 / 16.802 | 1308 / 17.945 | 1417 / 18.364 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 3 | 0 / 0.328 | 0 / 0.326 | 0 / 0.324 | 0 / 0.324 | 0 / 0.325 | 0 / 0.327 | 0 / 0.328 | 0 / 0.327 | 0 / 0.328 | 0 / 0.328 | 0 / 0.328 | 0 / 0.328 |
| module_advect_em_advect_scalar_pd_7715_gpu | 0 | 0 / 0.038 | 0 / 0.034 | 16 / 0.146 | 674 / 38.695 | 653 / 38.989 | 609 / 38.622 | 635 / 38.262 | 296 / 40.115 | 683 / 38.260 | 597 / 38.623 | 637 / 38.908 | 730 / 40.374 |
| module_advect_em_advect_scalar_pd_7715_gpu | 1 | 0 / 0.038 | 0 / 0.032 | 2 / 0.086 | 13 / 0.122 | 0 / 0.033 | 10 / 0.175 | 12 / 0.168 | 8 / 0.109 | 0 / 0.036 | 626 / 39.699 | 773 / 40.266 | 628 / 39.802 |
| module_advect_em_advect_scalar_pd_7715_gpu | 2 | 0 / 0.038 | 0 / 0.032 | 0 / 0.033 | 689 / 38.088 | 797 / 39.573 | 771 / 40.198 | 492 / 40.233 | 294 / 39.552 | 663 / 38.231 | 769 / 39.276 | 667 / 37.663 | 627 / 38.920 |
| module_advect_em_advect_scalar_pd_7715_gpu | 3 | 0 / 0.037 | 0 / 0.032 | 0 / 0.031 | 0 / 0.031 | 0 / 0.032 | 12 / 0.219 | 12 / 0.213 | 0 / 0.035 | 0 / 0.034 | 592 / 39.385 | 598 / 39.240 | 655 / 39.346 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 0 | 0 / 0.375 | 0 / 0.357 | 0 / 0.355 | 717 / 27.502 | 847 / 27.280 | 891 / 27.669 | 719 / 27.008 | 0 / 27.255 | 837 / 27.691 | 811 / 26.332 | 894 / 27.053 | 849 / 27.366 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 1 | 0 / 0.378 | 0 / 0.359 | 0 / 0.357 | 0 / 0.356 | 0 / 0.355 | 0 / 0.377 | 0 / 0.376 | 0 / 0.377 | 0 / 0.377 | 1559 / 18.545 | 1460 / 17.743 | 830 / 27.203 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 2 | 0 / 0.374 | 0 / 0.355 | 0 / 0.355 | 844 / 27.827 | 925 / 27.760 | 930 / 28.043 | 779 / 27.257 | 0 / 27.624 | 792 / 28.902 | 779 / 26.588 | 789 / 27.987 | 898 / 28.344 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 3 | 0 / 0.374 | 0 / 0.357 | 0 / 0.359 | 0 / 0.358 | 0 / 0.358 | 0 / 0.377 | 0 / 0.377 | 0 / 0.377 | 0 / 0.376 | 1442 / 18.347 | 1546 / 19.045 | 790 / 27.310 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 0 | 0 / 0.379 | 0 / 0.366 | 0 / 0.367 | 3 / 0.826 | 1466 / 18.512 | 812 / 18.049 | 218 / 17.775 | 0 / 19.117 | 1530 / 19.136 | 1550 / 17.516 | 1484 / 18.283 | 736 / 18.359 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 1 | 0 / 0.380 | 0 / 0.368 | 0 / 0.367 | 0 / 0.368 | 0 / 0.368 | 0 / 0.381 | 0 / 0.381 | 0 / 0.380 | 0 / 0.381 | 0 / 0.380 | 0 / 0.380 | 0 / 0.381 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 2 | 0 / 0.539 | 9 / 0.536 | 0 / 0.367 | 0 / 0.381 | 1527 / 19.983 | 179 / 17.686 | 796 / 19.240 | 0 / 19.197 | 1616 / 21.322 | 1472 / 18.805 | 1566 / 19.698 | 1114 / 18.674 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 3 | 20 / 0.559 | 14 / 0.497 | 0 / 0.367 | 0 / 0.367 | 0 / 0.367 | 0 / 0.380 | 0 / 0.379 | 0 / 0.380 | 0 / 0.380 | 0 / 0.381 | 0 / 0.380 | 0 / 0.381 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 0 | 0 / 0.163 | 0 / 0.163 | 0 / 0.163 | 0 / 0.164 | 1218 / 16.616 | 1301 / 16.604 | 1307 / 16.974 | 0 / 16.503 | 1255 / 16.406 | 1213 / 15.802 | 1270 / 16.377 | 1346 / 16.620 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 1 | 0 / 0.164 | 0 / 0.163 | 0 / 0.162 | 0 / 0.163 | 0 / 0.163 | 0 / 0.164 | 0 / 0.163 | 0 / 0.164 | 0 / 0.164 | 0 / 0.164 | 0 / 0.164 | 0 / 0.163 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 2 | 0 / 0.164 | 0 / 0.163 | 0 / 0.162 | 0 / 0.163 | 1394 / 16.793 | 1194 / 16.848 | 1381 / 17.765 | 0 / 16.504 | 1302 / 18.238 | 1396 / 17.223 | 1120 / 17.063 | 1309 / 16.392 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 3 | 0 / 0.164 | 0 / 0.163 | 0 / 0.162 | 0 / 0.162 | 0 / 0.162 | 0 / 0.164 | 0 / 0.164 | 0 / 0.164 | 0 / 0.164 | 0 / 0.164 | 0 / 0.164 | 0 / 0.164 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0 | 0 / 0.866 | 0 / 0.860 | 0 / 0.857 | 0 / 0.885 | 25 / 5.433 | 22 / 5.751 | 21 / 5.757 | 12 / 5.547 | 22 / 5.545 | 22 / 5.570 | 22 / 5.801 | 23 / 6.008 |
| module_advect_em_advect_scalar_pd_6768_gpu | 1 | 0 / 0.844 | 0 / 0.840 | 0 / 0.843 | 0 / 0.844 | 0 / 0.837 | 0 / 0.842 | 0 / 0.847 | 0 / 0.842 | 0 / 0.845 | 0 / 0.862 | 0 / 0.863 | 0 / 0.856 |
| module_advect_em_advect_scalar_pd_6768_gpu | 2 | 0 / 0.862 | 0 / 0.860 | 0 / 0.857 | 0 / 0.872 | 27 / 5.837 | 28 / 5.391 | 20 / 4.794 | 17 / 5.816 | 26 / 5.748 | 27 / 5.395 | 26 / 5.548 | 26 / 5.858 |
| module_advect_em_advect_scalar_pd_6768_gpu | 3 | 0 / 0.871 | 0 / 0.872 | 0 / 0.869 | 0 / 0.871 | 0 / 0.874 | 0 / 0.877 | 0 / 0.876 | 0 / 0.877 | 0 / 0.876 | 0 / 0.887 | 0 / 0.886 | 0 / 0.892 |
| module_advect_em_advect_scalar_pd_6676_gpu | 0 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 |
| module_advect_em_advect_scalar_pd_6676_gpu | 1 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 |
| module_advect_em_advect_scalar_pd_6676_gpu | 2 | 0 / 0.040 | 0 / 0.038 | 0 / 0.038 | 292 / 2.497 | 192 / 3.024 | 254 / 2.664 | 200 / 3.575 | 125 / 2.938 | 189 / 3.165 | 173 / 3.162 | 183 / 2.048 | 146 / 2.053 |
| module_advect_em_advect_scalar_pd_6676_gpu | 3 | 0 / 0.041 | 0 / 0.038 | 0 / 0.038 | 0 / 0.038 | 0 / 0.038 | 0 / 0.040 | 0 / 0.041 | 0 / 0.042 | 0 / 0.043 | 0 / 0.042 | 0 / 0.043 | 116 / 2.437 |
| module_advect_em_advect_scalar_pd_6618_gpu | 0 | 0 / 0.045 | 0 / 0.033 | 0 / 0.034 | 138 / 3.107 | 32 / 2.257 | 34 / 2.479 | 24 / 2.386 | 35 / 2.301 | 73 / 2.535 | 154 / 2.621 | 104 / 2.106 | 64 / 1.993 |
| module_advect_em_advect_scalar_pd_6618_gpu | 1 | 0 / 0.043 | 0 / 0.034 | 0 / 0.034 | 0 / 0.034 | 0 / 0.033 | 0 / 0.041 | 0 / 0.041 | 0 / 0.042 | 0 / 0.041 | 0 / 0.044 | 0 / 0.044 | 52 / 1.783 |
| module_advect_em_advect_scalar_pd_6618_gpu | 2 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 |
| module_advect_em_advect_scalar_pd_6618_gpu | 3 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 |
| module_diffusion_em_calculate_n2_1673_gpu | 0 | 0 / 0.004 | 61 / 1.395 | 54 / 1.033 | 34 / 0.850 | 58 / 1.443 | 0 / 1.066 | 34 / 0.875 | 55 / 0.988 | 35 / 0.860 | 54 / 1.440 | 38 / 0.870 | 59 / 1.026 |
| module_diffusion_em_calculate_n2_1673_gpu | 1 | 0 / 0.004 | 51 / 1.245 | 39 / 1.029 | 66 / 1.182 | 61 / 1.200 | 67 / 1.119 | 65 / 1.223 | 38 / 1.026 | 62 / 1.153 | 28 / 1.318 | 42 / 0.991 | 60 / 1.232 |
| module_diffusion_em_calculate_n2_1673_gpu | 2 | 0 / 0.005 | 51 / 1.038 | 64 / 1.283 | 63 / 1.043 | 41 / 1.024 | 59 / 1.187 | 0 / 1.269 | 63 / 1.068 | 45 / 0.853 | 59 / 1.335 | 61 / 1.258 | 48 / 1.383 |
| module_diffusion_em_calculate_n2_1673_gpu | 3 | 0 / 0.004 | 68 / 1.063 | 68 / 1.257 | 56 / 1.058 | 54 / 1.079 | 65 / 1.472 | 53 / 1.059 | 37 / 0.896 | 63 / 1.051 | 60 / 1.066 | 49 / 0.896 | 49 / 1.075 |
| module_advect_em_advect_scalar_pd_6657_gpu | 0 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 |
| module_advect_em_advect_scalar_pd_6657_gpu | 1 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 | 0 / 0.000 |
| module_advect_em_advect_scalar_pd_6657_gpu | 2 | 0 / 0.029 | 0 / 0.030 | 0 / 0.030 | 114 / 1.496 | 72 / 1.521 | 88 / 1.552 | 24 / 0.483 | 55 / 1.651 | 53 / 0.856 | 62 / 0.710 | 94 / 0.918 | 112 / 1.311 |
| module_advect_em_advect_scalar_pd_6657_gpu | 3 | 0 / 0.029 | 0 / 0.030 | 0 / 0.029 | 0 / 0.030 | 0 / 0.030 | 0 / 0.030 | 0 / 0.030 | 0 / 0.031 | 0 / 0.031 | 0 / 0.031 | 0 / 0.031 | 114 / 1.749 |

### Attribution coverage

Evidence: `out/coverage.md`.

| Rank | Step | Fault records | Weighted faults | Unique records | Unmatched records | Ambiguous records | Fault end beyond kernel |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | 1 | 18472 | 373585 | 18472 | 0 | 0 | 6 |
| 0 | 2 | 1652 | 24627 | 1646 | 6 | 0 | 4 |
| 0 | 3 | 1123 | 17251 | 1117 | 6 | 0 | 3 |
| 0 | 4 | 4840 | 61735 | 4834 | 6 | 0 | 3 |
| 0 | 5 | 6028 | 80439 | 6022 | 6 | 0 | 4 |
| 0 | 6 | 5385 | 70664 | 5379 | 6 | 0 | 3 |
| 0 | 7 | 5802 | 77238 | 5796 | 6 | 0 | 4 |
| 0 | 8 | 4446 | 58211 | 4440 | 6 | 0 | 3 |
| 0 | 9 | 6142 | 80646 | 6136 | 6 | 0 | 3 |
| 0 | 10 | 6087 | 80321 | 6081 | 6 | 0 | 3 |
| 0 | 11 | 5984 | 78678 | 5978 | 6 | 0 | 3 |
| 0 | 12 | 5914 | 78373 | 5908 | 6 | 0 | 4 |
| 1 | 1 | 16151 | 341215 | 16151 | 0 | 0 | 2 |
| 1 | 2 | 1674 | 25298 | 1636 | 38 | 0 | 4 |
| 1 | 3 | 1118 | 17253 | 1112 | 6 | 0 | 4 |
| 1 | 4 | 1112 | 17057 | 1106 | 6 | 0 | 3 |
| 1 | 5 | 1206 | 18803 | 1200 | 6 | 0 | 2 |
| 1 | 6 | 2273 | 35444 | 2267 | 6 | 0 | 2 |
| 1 | 7 | 2136 | 33560 | 2130 | 6 | 0 | 2 |
| 1 | 8 | 3253 | 48806 | 3247 | 6 | 0 | 3 |
| 1 | 9 | 3775 | 57007 | 3769 | 6 | 0 | 2 |
| 1 | 10 | 4313 | 57344 | 4307 | 6 | 0 | 4 |
| 1 | 11 | 4361 | 57067 | 4355 | 6 | 0 | 2 |
| 1 | 12 | 4788 | 62829 | 4782 | 6 | 0 | 3 |
| 2 | 1 | 18893 | 372421 | 18893 | 0 | 0 | 3 |
| 2 | 2 | 1648 | 25215 | 1616 | 32 | 0 | 3 |
| 2 | 3 | 1108 | 17018 | 1102 | 6 | 0 | 2 |
| 2 | 4 | 4753 | 62700 | 4747 | 6 | 0 | 3 |
| 2 | 5 | 6016 | 82595 | 6010 | 6 | 0 | 2 |
| 2 | 6 | 5789 | 78224 | 5783 | 6 | 0 | 3 |
| 2 | 7 | 4807 | 63819 | 4801 | 6 | 0 | 3 |
| 2 | 8 | 4503 | 60062 | 4497 | 6 | 0 | 4 |
| 2 | 9 | 6043 | 81737 | 6037 | 6 | 0 | 2 |
| 2 | 10 | 5977 | 81752 | 5971 | 6 | 0 | 4 |
| 2 | 11 | 6002 | 80069 | 5996 | 6 | 0 | 2 |
| 2 | 12 | 5798 | 78031 | 5792 | 6 | 0 | 1 |
| 3 | 1 | 19147 | 370721 | 19147 | 0 | 0 | 2 |
| 3 | 2 | 1667 | 25312 | 1635 | 32 | 0 | 2 |
| 3 | 3 | 1090 | 16832 | 1084 | 6 | 0 | 1 |
| 3 | 4 | 1101 | 17096 | 1095 | 6 | 0 | 1 |
| 3 | 5 | 1175 | 18339 | 1169 | 6 | 0 | 3 |
| 3 | 6 | 2256 | 36636 | 2250 | 6 | 0 | 1 |
| 3 | 7 | 2173 | 33824 | 2167 | 6 | 0 | 2 |
| 3 | 8 | 3069 | 47012 | 3063 | 6 | 0 | 3 |
| 3 | 9 | 3777 | 58598 | 3771 | 6 | 0 | 2 |
| 3 | 10 | 4276 | 57152 | 4270 | 6 | 0 | 1 |
| 3 | 11 | 4382 | 58125 | 4348 | 34 | 0 | 1 |
| 3 | 12 | 4810 | 63763 | 4804 | 6 | 0 | 2 |

### Whole-step fault and migration totals

Evidence: `out/step_totals.md`.

| Rank | Step | Wall ms | GPU faults | CPU faults | HtoD B | DtoH B |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 1 | 25974.620 | 373585 | 4977 | 4881653760 | 1023332352 |
| 0 | 2 | 1708.908 | 24627 | 760 | 506359808 | 572444672 |
| 0 | 3 | 1626.031 | 17251 | 756 | 407318528 | 575188992 |
| 0 | 4 | 2449.135 | 61735 | 760 | 552894464 | 577761280 |
| 0 | 5 | 2680.256 | 80439 | 758 | 564133888 | 577028096 |
| 0 | 6 | 2729.794 | 70664 | 749 | 510554112 | 574390272 |
| 0 | 7 | 2723.359 | 77238 | 750 | 467574784 | 571904000 |
| 0 | 8 | 2643.010 | 58211 | 743 | 398405632 | 571641856 |
| 0 | 9 | 2712.683 | 80646 | 750 | 309633024 | 574021632 |
| 0 | 10 | 2662.080 | 80321 | 750 | 573042688 | 573038592 |
| 0 | 11 | 2677.902 | 78678 | 750 | 415985664 | 571965440 |
| 0 | 12 | 2670.778 | 78373 | 750 | 572059648 | 572055552 |
| 1 | 1 | 25974.622 | 341215 | 5029 | 3700535296 | 1021136896 |
| 1 | 2 | 1710.714 | 25298 | 800 | 392970240 | 570548224 |
| 1 | 3 | 1626.978 | 17253 | 800 | 434106368 | 576434176 |
| 1 | 4 | 2450.497 | 17057 | 800 | 444461056 | 576180224 |
| 1 | 5 | 2680.842 | 18803 | 791 | 448344064 | 575320064 |
| 1 | 6 | 2730.142 | 35444 | 794 | 406376448 | 575365120 |
| 1 | 7 | 2725.338 | 33560 | 793 | 398983168 | 575504384 |
| 1 | 8 | 2643.571 | 48806 | 801 | 370196480 | 576487424 |
| 1 | 9 | 2714.212 | 57007 | 795 | 490160128 | 573935616 |
| 1 | 10 | 2664.120 | 57344 | 795 | 455577600 | 574464000 |
| 1 | 11 | 2672.164 | 57067 | 801 | 519417856 | 576585728 |
| 1 | 12 | 2671.966 | 62829 | 797 | 445136896 | 575066112 |
| 2 | 1 | 25974.178 | 372421 | 5024 | 4894924800 | 1020104704 |
| 2 | 2 | 1710.893 | 25215 | 800 | 481697792 | 568455168 |
| 2 | 3 | 1626.134 | 17018 | 791 | 478941184 | 575258624 |
| 2 | 4 | 2450.220 | 62700 | 789 | 353595392 | 575594496 |
| 2 | 5 | 2680.655 | 82595 | 790 | 575004672 | 578674688 |
| 2 | 6 | 2729.235 | 78224 | 782 | 468668416 | 573612032 |
| 2 | 7 | 2725.414 | 63819 | 775 | 500355072 | 571965440 |
| 2 | 8 | 2643.113 | 60062 | 782 | 535547904 | 574283776 |
| 2 | 9 | 2713.633 | 81737 | 782 | 483078144 | 574009344 |
| 2 | 10 | 2663.656 | 81752 | 780 | 370950144 | 574066688 |
| 2 | 11 | 2668.260 | 80069 | 782 | 573243392 | 573243392 |
| 2 | 12 | 2671.892 | 78031 | 780 | 407179264 | 572964864 |
| 3 | 1 | 25974.178 | 370721 | 5014 | 4930973696 | 1018130432 |
| 3 | 2 | 1710.894 | 25312 | 799 | 431382528 | 568061952 |
| 3 | 3 | 1626.176 | 16832 | 790 | 385675264 | 574771200 |
| 3 | 4 | 2450.510 | 17096 | 793 | 474484736 | 574152704 |
| 3 | 5 | 2680.559 | 18339 | 789 | 394326016 | 575647744 |
| 3 | 6 | 2729.317 | 36636 | 792 | 384143360 | 575496192 |
| 3 | 7 | 2725.502 | 33824 | 797 | 571060224 | 577089536 |
| 3 | 8 | 2643.236 | 47012 | 796 | 413396992 | 575119360 |
| 3 | 9 | 2713.694 | 58598 | 799 | 401883136 | 575234048 |
| 3 | 10 | 2663.598 | 57152 | 790 | 362762240 | 573779968 |
| 3 | 11 | 2666.134 | 58125 | 796 | 570425344 | 575733760 |
| 3 | 12 | 2671.936 | 63763 | 794 | 511537152 | 573624320 |

### Complete relevant allocation/free/prefetch counts

Evidence: `out/allocator_api_steps.md`.

| Rank | API | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | cuMemAllocManaged | 107 | 3 | 5 | 78 | 96 | 96 | 96 | 96 | 96 | 96 | 96 | 96 |
| 1 | cuMemAllocManaged | 107 | 3 | 4 | 5 | 5 | 23 | 23 | 42 | 42 | 60 | 60 | 78 |
| 2 | cuMemAllocManaged | 107 | 3 | 5 | 78 | 96 | 96 | 96 | 96 | 96 | 96 | 96 | 96 |
| 3 | cuMemAllocManaged | 107 | 3 | 4 | 5 | 5 | 23 | 23 | 42 | 42 | 60 | 60 | 78 |
| 0 | cuMemAlloc_v2 | 199 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 1 | cuMemAlloc_v2 | 195 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 2 | cuMemAlloc_v2 | 199 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 3 | cuMemAlloc_v2 | 195 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 0 | cuMemFree_v2 | 18 | 3 | 5 | 78 | 96 | 96 | 96 | 96 | 96 | 96 | 96 | 96 |
| 1 | cuMemFree_v2 | 18 | 3 | 4 | 5 | 5 | 23 | 23 | 42 | 42 | 60 | 60 | 78 |
| 2 | cuMemFree_v2 | 18 | 3 | 5 | 78 | 96 | 96 | 96 | 96 | 96 | 96 | 96 | 96 |
| 3 | cuMemFree_v2 | 18 | 3 | 4 | 5 | 5 | 23 | 23 | 42 | 42 | 60 | 60 | 78 |
| 0 | cuMemPrefetchAsync_v2 | 5877 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 |
| 1 | cuMemPrefetchAsync_v2 | 5877 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 |
| 2 | cuMemPrefetchAsync_v2 | 5877 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 |
| 3 | cuMemPrefetchAsync_v2 | 5877 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 | 127 |

### RSL timing and actual model timestep

Input: `rsl.error.<rank>` in the run directory. These elapsed times are not equated with the narrower NVTX interval.

Evidence: `out/rsl_steps.md`.

| Rank | Step | RSL line | dt s | Model time | RSL elapsed s |
| --- | --- | --- | --- | --- | --- |
| 0 | 1 | 52 | 8.0 | 2020-07-15_00:00:08 | 47.19018 |
| 0 | 2 | 53 | 8.0 | 2020-07-15_00:00:16 | 1.71923 |
| 0 | 3 | 54 | 8.0 | 2020-07-15_00:00:24 | 1.63675 |
| 0 | 4 | 55 | 8.0 | 2020-07-15_00:00:32 | 2.46102 |
| 0 | 5 | 56 | 8.0 | 2020-07-15_00:00:40 | 2.69013 |
| 0 | 6 | 57 | 8.0 | 2020-07-15_00:00:48 | 2.74097 |
| 0 | 7 | 58 | 8.0 | 2020-07-15_00:00:56 | 2.73372 |
| 0 | 8 | 59 | 8.0 | 2020-07-15_00:01:04 | 2.65396 |
| 0 | 9 | 60 | 8.0 | 2020-07-15_00:01:12 | 2.72391 |
| 0 | 10 | 61 | 8.0 | 2020-07-15_00:01:20 | 2.67434 |
| 0 | 11 | 62 | 8.0 | 2020-07-15_00:01:28 | 2.68885 |
| 0 | 12 | 63 | 8.0 | 2020-07-15_00:01:36 | 2.68096 |

## Reproduction and verification

Run from this workspace:

```bash
python3 fault_by_kernel.py --help
python3 -B fault_by_kernel.py
python3 -B fault_addresses.py
python3 -B source_analysis.py
python3 -B supporting_checks.py
python3 -B build_report.py
python3 -B verify_followup.py
```

The verifier runs the pipeline again, requires unchanged hashes for all evidence artifacts and the report, checks every saved fault against an independent active-kernel sweep, compares SQLite step totals directly, checks the existing jump summary, and checks that each report table equals its named saved Markdown table. Verification status and subprocess output are saved in `out/verification.json` and `out/verification.log`. Full raw CSVs preserve every attributed/unmatched GPU fault, every kernel launch, CPU page faults, and UVM migrations. No generated or existing files are deleted, renamed, or moved.

## Conclusion

**CONFIRMED:** The growing kernels take the new GPU write faults, with unchanged launch geometry and counts. Managed allocation/free calls rise at the same rank-specific onset. The limiter kernel stays essentially flat. ([faults](out/growing20.md), [launches](out/geometry_by_step.md), [allocations](out/allocator_api_steps.md), [limiter](out/fault_span_overlap.md))

**LIKELY:** Repeated managed scratch allocation and first-write page mapping explain the slowdown. 99.87% of late growing-kernel faults lie in regions with no recorded HtoD or DtoH migration anywhere in the analyzed interval. ([evidence](out/whole_window_address_checks.md), [percentage](out/support_metrics.json))

**CONFIRMED / OPEN:** Regions both recur and turn over, but no same-step host touch is bracketed by faulting kernel visits to those regions. Host/device ping-pong is unsupported as the main cause; allocation lifetimes, allocator-pool behavior, and the reason for the transition remain open. ([regions](out/address_steps.md), [host checks](out/host_gap_counts.md))

**Next measurement:** Capture one short allocation-lifetime trace with returned pointer, size, timestamp, and caller for `cuMemAllocManaged`/`cuMemFree`, alongside the kernel/UVM timeline. Match fault addresses to allocation generations: freshly recreated allocations support first-touch mapping; faults on surviving allocations require a residency/permission explanation.
