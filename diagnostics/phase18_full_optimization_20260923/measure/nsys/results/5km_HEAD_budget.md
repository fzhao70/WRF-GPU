# 5km GPU idle budget

Inputs: 4 compute rank(s), 60 aligned recorded steps; model step = capture ordinal + 0.

Radiation rule: discard model steps 1–3 from both groups, compute the median wall time of the remaining steps, then classify a step as radiation when wall time **exceeds 2× the median**. This is a timing heuristic, not a physics flag.

Classification wall time: WRF rank-0 main-step timing CSV; median=0.238480 s; threshold=0.476960 s.

Budget seconds are means over ranks and selected steps. Percent is 100 × mean seconds / mean traced step wall. GPU busy + the five idle components sum to 100%. Copy activity is a supplemental union already included in GPU busy; it is not separate additive engine occupancy.

Nsight instrumentation perturbs timing (project observations: 2.18×–9× inflation). Use these numbers for attribution/ranking, not clean-run absolute performance.

## Ordinary steps

50 steps: 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 26, 27, 28, 29, 30, 31, 32, 34, 35, 36, 37, 38, 39, 40, 42, 43, 44, 45, 46, 47, 48, 50, 51, 52, 53, 54, 55, 56, 58, 59, 60

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 0.238310 | 100.000 |
| gpu_busy | 0.070938 | 29.767 |
| copy activity (overlapping subtotal) | 0.014259 | 5.984 |
| idle_in_mpi | 0.080088 | 33.607 |
| idle_in_cuda_sync | 0.007007 | 2.940 |
| idle_in_cuda_launch | 0.012666 | 5.315 |
| idle_in_cuda_other | 0.008784 | 3.686 |
| idle_in_host | 0.058827 | 24.685 |

| Rank | Steps | Kernel launches/step | Explicit DtoH &lt;1024 B calls/step | CUDA sync calls/step | OpenACC waits/step | Sync operations/step (nested removed) |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 50 | 3258.000 | 23.000 | 3295.000 | 1218.000 | 3236.000 |
| 1 | 50 | 3271.000 | 23.000 | 3296.000 | 1219.000 | 3237.000 |
| 2 | 50 | 3271.000 | 23.000 | 3295.000 | 1218.000 | 3236.000 |
| 3 | 50 | 3284.000 | 23.000 | 3296.000 | 1219.000 | 3237.000 |

### Top 20 kernels by total time

Totals sum individual GPU durations over the selected steps and all ranks; concurrent kernels can overlap.

| Kernel | Total GPU seconds | Launches | Mean s / rank / step |
| --- | --- | --- | --- |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 1.179165 | 200 | 0.005896 |
| module_bl_ysu_ysu_373_gpu | 1.096886 | 200 | 0.005484 |
| f_pack_int_ikj_152_gpu | 0.477063 | 110400 | 0.002385 |
| module_advect_em_advect_scalar_3526_gpu | 0.302062 | 3000 | 0.001510 |
| module_small_step_em_advance_mu_t_1111_gpu | 0.294660 | 2000 | 0.001473 |
| f_unpack_int_ikj_200_gpu | 0.286430 | 110400 | 0.001432 |
| module_advect_em_advect_scalar_4266_gpu | 0.262960 | 3000 | 0.001315 |
| module_diffusion_em_smag2d_km_2124_gpu | 0.242666 | 200 | 0.001213 |
| module_big_step_utilities_em_zero_tend_4708_gpu | 0.238440 | 20000 | 0.001192 |
| noahmpgpudrivermod_noahmpgpuresettileaccumulators_1997_gpu | 0.233718 | 200 | 0.001169 |
| module_surface_driver_surface_driver_1680_gpu | 0.218851 | 200 | 0.001094 |
| module_sf_sfclayrev_sfclayrev_187_gpu | 0.216475 | 200 | 0.001082 |
| module_advect_em_advect_scalar_3393_gpu | 0.205595 | 3000 | 0.001028 |
| module_ieva_em_ww_split_302_gpu | 0.192554 | 4200 | 0.000963 |
| module_diffusion_em_cal_deform_and_div_991_gpu | 0.184000 | 200 | 0.000920 |
| module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 0.174649 | 600 | 0.000873 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0.152152 | 1200 | 0.000761 |
| module_advect_em_advect_scalar_3457_gpu | 0.135284 | 3000 | 0.000676 |
| module_small_step_em_advance_w_1522_gpu | 0.133640 | 2000 | 0.000668 |
| module_pbl_driver_pbl_driver_1013_gpu | 0.115578 | 200 | 0.000578 |

## Radiation steps

7 steps: 9, 17, 25, 33, 41, 49, 57

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 0.611181 | 100.000 |
| gpu_busy | 0.291248 | 47.653 |
| copy activity (overlapping subtotal) | 0.025311 | 4.141 |
| idle_in_mpi | 0.113937 | 18.642 |
| idle_in_cuda_sync | 0.013214 | 2.162 |
| idle_in_cuda_launch | 0.016154 | 2.643 |
| idle_in_cuda_other | 0.051840 | 8.482 |
| idle_in_host | 0.124788 | 20.418 |

| Rank | Steps | Kernel launches/step | Explicit DtoH &lt;1024 B calls/step | CUDA sync calls/step | OpenACC waits/step | Sync operations/step (nested removed) |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 7 | 4129.000 | 2205.000 | 4997.000 | 2920.000 | 4938.000 |
| 1 | 7 | 4142.000 | 2205.000 | 4998.000 | 2921.000 | 4939.000 |
| 2 | 7 | 4142.000 | 2205.000 | 4997.000 | 2920.000 | 4938.000 |
| 3 | 7 | 4155.000 | 2205.000 | 4998.000 | 2921.000 | 4939.000 |

### Top 20 kernels by total time

Totals sum individual GPU durations over the selected steps and all ranks; concurrent kernels can overlap.

| Kernel | Total GPU seconds | Launches | Mean s / rank / step |
| --- | --- | --- | --- |
| rrtmg_sw_rad_rrtmg_sw_11388_gpu | 2.205294 | 448 | 0.078760 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2836_gpu | 0.429812 | 448 | 0.015350 |
| rrtmg_lw_rad_rrtmg_lw_13110_gpu | 0.422443 | 448 | 0.015087 |
| rrtmg_sw_rad_rrtmg_sw_11235_gpu | 0.352201 | 28 | 0.012579 |
| rrtmg_lw_rad_rtrnmc_gpt_12226_gpu | 0.339094 | 448 | 0.012111 |
| module_radiation_driver_ozn_p_int_resident_4902_gpu | 0.248615 | 28 | 0.008879 |
| rrtmg_lw_rad_rrtmg_lw_12955_gpu | 0.201071 | 448 | 0.007181 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 0.170190 | 28 | 0.006078 |
| rrtmg_lw_rad_rrtmg_lw_13002_gpu | 0.162504 | 448 | 0.005804 |
| rrtmg_sw_rad_rrtmg_sw_11181_gpu | 0.157781 | 28 | 0.005635 |
| module_bl_ysu_ysu_373_gpu | 0.153756 | 28 | 0.005491 |
| rrtmg_lw_rad_rtrnmc_gpt_12410_gpu | 0.121525 | 448 | 0.004340 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_2302_gpu | 0.115574 | 28 | 0.004128 |
| rrtmg_sw_rad_rrtmg_sw_11361_gpu | 0.114268 | 28 | 0.004081 |
| module_ra_rrtmg_lw_rrtmg_lwrad_14837_gpu | 0.088945 | 448 | 0.003177 |
| rrtmg_lw_rad_rrtmg_lw_13076_gpu | 0.084086 | 448 | 0.003003 |
| rrtmg_sw_rad_rrtmg_sw_11138_gpu | 0.074986 | 28 | 0.002678 |
| rrtmg_sw_rad_rrtmg_sw_11411_gpu | 0.074982 | 448 | 0.002678 |
| f_pack_int_ikj_152_gpu | 0.065599 | 15456 | 0.002343 |
| rrtmg_lw_rad_rrtmg_lw_12923_gpu | 0.061909 | 448 | 0.002211 |

## Top 20 kernels across all captured steps

All compute ranks, including the first three captured steps; initialization outside step ranges is excluded.

| Kernel | Total GPU seconds | Launches |
| --- | --- | --- |
| rrtmg_sw_rad_rrtmg_sw_11388_gpu | 3.507422 | 512 |
| rrtmg_sw_rad_rrtmg_sw_11105_gpu | 2.580108 | 32 |
| module_bl_ysu_ysu_373_gpu | 1.513638 | 240 |
| rrtmg_sw_rad_rrtmg_sw_11235_gpu | 1.495387 | 32 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_2302_gpu | 1.454445 | 32 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 1.421723 | 240 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2836_gpu | 0.612956 | 512 |
| f_pack_int_ikj_152_gpu | 0.607589 | 132480 |
| module_big_step_utilities_em_zero_tend_4708_gpu | 0.581427 | 24000 |
| rrtmg_lw_rad_rrtmg_lw_13110_gpu | 0.521855 | 512 |
| rrtmg_lw_rad_rtrnmc_gpt_12226_gpu | 0.479135 | 512 |
| rrtmg_sw_rad_rrtmg_sw_11361_gpu | 0.387762 | 32 |
| module_advect_em_advect_scalar_3526_gpu | 0.362454 | 3600 |
| module_small_step_em_advance_mu_t_1111_gpu | 0.355230 | 2400 |
| f_unpack_int_ikj_200_gpu | 0.352219 | 132480 |
| module_advect_em_advect_scalar_4266_gpu | 0.315573 | 3600 |
| module_diffusion_em_smag2d_km_2124_gpu | 0.304756 | 240 |
| module_radiation_driver_ozn_p_int_resident_4902_gpu | 0.297689 | 32 |
| noahmpgpudrivermod_noahmpgpuresettileaccumulators_1997_gpu | 0.282870 | 240 |
| module_sf_sfclayrev_sfclayrev_187_gpu | 0.267673 | 240 |

## Per-step counts

Counts belong to the half-open step containing event start. Scalar readbacks exclude UVM transfers and deduplicate explicit DtoH activities by process/correlation ID. CUDA sync includes Synchronize APIs; OpenACC waits use recorded wait event kinds/names. Raw columns can count nested observations; the final column removes intervals enclosed in another wait on the same thread.

| Step | Rank | Class | Traced wall s | Kernel launches | Scalar DtoH calls | CUDA sync calls | OpenACC waits | Sync operations |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 0 | warmup | 2.977097 | 4129 | 2193 | 5019 | 2972 | 4960 |
| 1 | 1 | warmup | 2.977019 | 4142 | 2193 | 5020 | 2973 | 4961 |
| 1 | 2 | warmup | 2.976882 | 4142 | 2193 | 5019 | 2972 | 4960 |
| 1 | 3 | warmup | 2.976918 | 4155 | 2193 | 5020 | 2973 | 4961 |
| 2 | 0 | warmup | 0.264355 | 3258 | 23 | 3295 | 1218 | 3236 |
| 2 | 1 | warmup | 0.264471 | 3271 | 23 | 3296 | 1219 | 3237 |
| 2 | 2 | warmup | 0.264648 | 3271 | 23 | 3295 | 1218 | 3236 |
| 2 | 3 | warmup | 0.264640 | 3284 | 23 | 3296 | 1219 | 3237 |
| 3 | 0 | warmup | 0.226089 | 3258 | 23 | 3295 | 1218 | 3236 |
| 3 | 1 | warmup | 0.227024 | 3271 | 23 | 3296 | 1219 | 3237 |
| 3 | 2 | warmup | 0.227279 | 3271 | 23 | 3295 | 1218 | 3236 |
| 3 | 3 | warmup | 0.227282 | 3284 | 23 | 3296 | 1219 | 3237 |
| 4 | 0 | ordinary | 0.265712 | 3258 | 23 | 3295 | 1218 | 3236 |
| 4 | 1 | ordinary | 0.265944 | 3271 | 23 | 3296 | 1219 | 3237 |
| 4 | 2 | ordinary | 0.265449 | 3271 | 23 | 3295 | 1218 | 3236 |
| 4 | 3 | ordinary | 0.265477 | 3284 | 23 | 3296 | 1219 | 3237 |
| 5 | 0 | ordinary | 0.212563 | 3258 | 23 | 3295 | 1218 | 3236 |
| 5 | 1 | ordinary | 0.212632 | 3271 | 23 | 3296 | 1219 | 3237 |
| 5 | 2 | ordinary | 0.212782 | 3271 | 23 | 3295 | 1218 | 3236 |
| 5 | 3 | ordinary | 0.212782 | 3284 | 23 | 3296 | 1219 | 3237 |
| 6 | 0 | ordinary | 0.276112 | 3258 | 23 | 3295 | 1218 | 3236 |
| 6 | 1 | ordinary | 0.277299 | 3271 | 23 | 3296 | 1219 | 3237 |
| 6 | 2 | ordinary | 0.277396 | 3271 | 23 | 3295 | 1218 | 3236 |
| 6 | 3 | ordinary | 0.277424 | 3284 | 23 | 3296 | 1219 | 3237 |
| 7 | 0 | ordinary | 0.280819 | 3258 | 23 | 3295 | 1218 | 3236 |
| 7 | 1 | ordinary | 0.280959 | 3271 | 23 | 3296 | 1219 | 3237 |
| 7 | 2 | ordinary | 0.280796 | 3271 | 23 | 3295 | 1218 | 3236 |
| 7 | 3 | ordinary | 0.280801 | 3284 | 23 | 3296 | 1219 | 3237 |
| 8 | 0 | ordinary | 0.201547 | 3258 | 23 | 3295 | 1218 | 3236 |
| 8 | 1 | ordinary | 0.202763 | 3271 | 23 | 3296 | 1219 | 3237 |
| 8 | 2 | ordinary | 0.202982 | 3271 | 23 | 3295 | 1218 | 3236 |
| 8 | 3 | ordinary | 0.202957 | 3284 | 23 | 3296 | 1219 | 3237 |
| 9 | 0 | radiation | 0.645789 | 4129 | 2205 | 4997 | 2920 | 4938 |
| 9 | 1 | radiation | 0.645990 | 4142 | 2205 | 4998 | 2921 | 4939 |
| 9 | 2 | radiation | 0.646012 | 4142 | 2205 | 4997 | 2920 | 4938 |
| 9 | 3 | radiation | 0.646152 | 4155 | 2205 | 4998 | 2921 | 4939 |
| 10 | 0 | ordinary | 0.200042 | 3258 | 23 | 3295 | 1218 | 3236 |
| 10 | 1 | ordinary | 0.201305 | 3271 | 23 | 3296 | 1219 | 3237 |
| 10 | 2 | ordinary | 0.201203 | 3271 | 23 | 3295 | 1218 | 3236 |
| 10 | 3 | ordinary | 0.201101 | 3284 | 23 | 3296 | 1219 | 3237 |
| 11 | 0 | ordinary | 0.226760 | 3258 | 23 | 3295 | 1218 | 3236 |
| 11 | 1 | ordinary | 0.227166 | 3271 | 23 | 3296 | 1219 | 3237 |
| 11 | 2 | ordinary | 0.227218 | 3271 | 23 | 3295 | 1218 | 3236 |
| 11 | 3 | ordinary | 0.227206 | 3284 | 23 | 3296 | 1219 | 3237 |
| 12 | 0 | ordinary | 0.268835 | 3258 | 23 | 3295 | 1218 | 3236 |
| 12 | 1 | ordinary | 0.268892 | 3271 | 23 | 3296 | 1219 | 3237 |
| 12 | 2 | ordinary | 0.268773 | 3271 | 23 | 3295 | 1218 | 3236 |
| 12 | 3 | ordinary | 0.268749 | 3284 | 23 | 3296 | 1219 | 3237 |
| 13 | 0 | ordinary | 0.197411 | 3258 | 23 | 3295 | 1218 | 3236 |
| 13 | 1 | ordinary | 0.198554 | 3271 | 23 | 3296 | 1219 | 3237 |
| 13 | 2 | ordinary | 0.198470 | 3271 | 23 | 3295 | 1218 | 3236 |
| 13 | 3 | ordinary | 0.198555 | 3284 | 23 | 3296 | 1219 | 3237 |
| 14 | 0 | ordinary | 0.250610 | 3258 | 23 | 3295 | 1218 | 3236 |
| 14 | 1 | ordinary | 0.250963 | 3271 | 23 | 3296 | 1219 | 3237 |
| 14 | 2 | ordinary | 0.251195 | 3271 | 23 | 3295 | 1218 | 3236 |
| 14 | 3 | ordinary | 0.251192 | 3284 | 23 | 3296 | 1219 | 3237 |
| 15 | 0 | ordinary | 0.248910 | 3258 | 23 | 3295 | 1218 | 3236 |
| 15 | 1 | ordinary | 0.248951 | 3271 | 23 | 3296 | 1219 | 3237 |
| 15 | 2 | ordinary | 0.248767 | 3271 | 23 | 3295 | 1218 | 3236 |
| 15 | 3 | ordinary | 0.248783 | 3284 | 23 | 3296 | 1219 | 3237 |
| 16 | 0 | ordinary | 0.265895 | 3258 | 23 | 3295 | 1218 | 3236 |
| 16 | 1 | ordinary | 0.267010 | 3271 | 23 | 3296 | 1219 | 3237 |
| 16 | 2 | ordinary | 0.267310 | 3271 | 23 | 3295 | 1218 | 3236 |
| 16 | 3 | ordinary | 0.267194 | 3284 | 23 | 3296 | 1219 | 3237 |
| 17 | 0 | radiation | 0.612007 | 4129 | 2205 | 4997 | 2920 | 4938 |
| 17 | 1 | radiation | 0.612219 | 4142 | 2205 | 4998 | 2921 | 4939 |
| 17 | 2 | radiation | 0.612074 | 4142 | 2205 | 4997 | 2920 | 4938 |
| 17 | 3 | radiation | 0.612095 | 4155 | 2205 | 4998 | 2921 | 4939 |
| 18 | 0 | ordinary | 0.224885 | 3258 | 23 | 3295 | 1218 | 3236 |
| 18 | 1 | ordinary | 0.225925 | 3271 | 23 | 3296 | 1219 | 3237 |
| 18 | 2 | ordinary | 0.225761 | 3271 | 23 | 3295 | 1218 | 3236 |
| 18 | 3 | ordinary | 0.225647 | 3284 | 23 | 3296 | 1219 | 3237 |
| 19 | 0 | ordinary | 0.202123 | 3258 | 23 | 3295 | 1218 | 3236 |
| 19 | 1 | ordinary | 0.202195 | 3271 | 23 | 3296 | 1219 | 3237 |
| 19 | 2 | ordinary | 0.202366 | 3271 | 23 | 3295 | 1218 | 3236 |
| 19 | 3 | ordinary | 0.202415 | 3284 | 23 | 3296 | 1219 | 3237 |
| 20 | 0 | ordinary | 0.219580 | 3258 | 23 | 3295 | 1218 | 3236 |
| 20 | 1 | ordinary | 0.219770 | 3271 | 23 | 3296 | 1219 | 3237 |
| 20 | 2 | ordinary | 0.219663 | 3271 | 23 | 3295 | 1218 | 3236 |
| 20 | 3 | ordinary | 0.219763 | 3284 | 23 | 3296 | 1219 | 3237 |
| 21 | 0 | ordinary | 0.278533 | 3258 | 23 | 3295 | 1218 | 3236 |
| 21 | 1 | ordinary | 0.279667 | 3271 | 23 | 3296 | 1219 | 3237 |
| 21 | 2 | ordinary | 0.279798 | 3271 | 23 | 3295 | 1218 | 3236 |
| 21 | 3 | ordinary | 0.279793 | 3284 | 23 | 3296 | 1219 | 3237 |
| 22 | 0 | ordinary | 0.263619 | 3258 | 23 | 3295 | 1218 | 3236 |
| 22 | 1 | ordinary | 0.263730 | 3271 | 23 | 3296 | 1219 | 3237 |
| 22 | 2 | ordinary | 0.263728 | 3271 | 23 | 3295 | 1218 | 3236 |
| 22 | 3 | ordinary | 0.263727 | 3284 | 23 | 3296 | 1219 | 3237 |
| 23 | 0 | ordinary | 0.230310 | 3258 | 23 | 3295 | 1218 | 3236 |
| 23 | 1 | ordinary | 0.230340 | 3271 | 23 | 3296 | 1219 | 3237 |
| 23 | 2 | ordinary | 0.229894 | 3271 | 23 | 3295 | 1218 | 3236 |
| 23 | 3 | ordinary | 0.229973 | 3284 | 23 | 3296 | 1219 | 3237 |
| 24 | 0 | ordinary | 0.272000 | 3258 | 23 | 3295 | 1218 | 3236 |
| 24 | 1 | ordinary | 0.272349 | 3271 | 23 | 3296 | 1219 | 3237 |
| 24 | 2 | ordinary | 0.272671 | 3271 | 23 | 3295 | 1218 | 3236 |
| 24 | 3 | ordinary | 0.272560 | 3284 | 23 | 3296 | 1219 | 3237 |
| 25 | 0 | radiation | 0.575977 | 4129 | 2205 | 4997 | 2920 | 4938 |
| 25 | 1 | radiation | 0.575948 | 4142 | 2205 | 4998 | 2921 | 4939 |
| 25 | 2 | radiation | 0.576013 | 4142 | 2205 | 4997 | 2920 | 4938 |
| 25 | 3 | radiation | 0.576086 | 4155 | 2205 | 4998 | 2921 | 4939 |
| 26 | 0 | ordinary | 0.244526 | 3258 | 23 | 3295 | 1218 | 3236 |
| 26 | 1 | ordinary | 0.244611 | 3271 | 23 | 3296 | 1219 | 3237 |
| 26 | 2 | ordinary | 0.244858 | 3271 | 23 | 3295 | 1218 | 3236 |
| 26 | 3 | ordinary | 0.244889 | 3284 | 23 | 3296 | 1219 | 3237 |
| 27 | 0 | ordinary | 0.228056 | 3258 | 23 | 3295 | 1218 | 3236 |
| 27 | 1 | ordinary | 0.228066 | 3271 | 23 | 3296 | 1219 | 3237 |
| 27 | 2 | ordinary | 0.227806 | 3271 | 23 | 3295 | 1218 | 3236 |
| 27 | 3 | ordinary | 0.227731 | 3284 | 23 | 3296 | 1219 | 3237 |
| 28 | 0 | ordinary | 0.198632 | 3258 | 23 | 3295 | 1218 | 3236 |
| 28 | 1 | ordinary | 0.199649 | 3271 | 23 | 3296 | 1219 | 3237 |
| 28 | 2 | ordinary | 0.199478 | 3271 | 23 | 3295 | 1218 | 3236 |
| 28 | 3 | ordinary | 0.199478 | 3284 | 23 | 3296 | 1219 | 3237 |
| 29 | 0 | ordinary | 0.277383 | 3258 | 23 | 3295 | 1218 | 3236 |
| 29 | 1 | ordinary | 0.277609 | 3271 | 23 | 3296 | 1219 | 3237 |
| 29 | 2 | ordinary | 0.277741 | 3271 | 23 | 3295 | 1218 | 3236 |
| 29 | 3 | ordinary | 0.277743 | 3284 | 23 | 3296 | 1219 | 3237 |
| 30 | 0 | ordinary | 0.236548 | 3258 | 23 | 3295 | 1218 | 3236 |
| 30 | 1 | ordinary | 0.236480 | 3271 | 23 | 3296 | 1219 | 3237 |
| 30 | 2 | ordinary | 0.236698 | 3271 | 23 | 3295 | 1218 | 3236 |
| 30 | 3 | ordinary | 0.236667 | 3284 | 23 | 3296 | 1219 | 3237 |
| 31 | 0 | ordinary | 0.250906 | 3258 | 23 | 3295 | 1218 | 3236 |
| 31 | 1 | ordinary | 0.251859 | 3271 | 23 | 3296 | 1219 | 3237 |
| 31 | 2 | ordinary | 0.229615 | 3271 | 23 | 3295 | 1218 | 3236 |
| 31 | 3 | ordinary | 0.229733 | 3284 | 23 | 3296 | 1219 | 3237 |
| 32 | 0 | ordinary | 0.249447 | 3258 | 23 | 3295 | 1218 | 3236 |
| 32 | 1 | ordinary | 0.249639 | 3271 | 23 | 3296 | 1219 | 3237 |
| 32 | 2 | ordinary | 0.271723 | 3271 | 23 | 3295 | 1218 | 3236 |
| 32 | 3 | ordinary | 0.271770 | 3284 | 23 | 3296 | 1219 | 3237 |
| 33 | 0 | radiation | 0.655630 | 4129 | 2205 | 4997 | 2920 | 4938 |
| 33 | 1 | radiation | 0.655613 | 4142 | 2205 | 4998 | 2921 | 4939 |
| 33 | 2 | radiation | 0.655572 | 4142 | 2205 | 4997 | 2920 | 4938 |
| 33 | 3 | radiation | 0.655670 | 4155 | 2205 | 4998 | 2921 | 4939 |
| 34 | 0 | ordinary | 0.201927 | 3258 | 23 | 3295 | 1218 | 3236 |
| 34 | 1 | ordinary | 0.201931 | 3271 | 23 | 3296 | 1219 | 3237 |
| 34 | 2 | ordinary | 0.201792 | 3271 | 23 | 3295 | 1218 | 3236 |
| 34 | 3 | ordinary | 0.201813 | 3284 | 23 | 3296 | 1219 | 3237 |
| 35 | 0 | ordinary | 0.232010 | 3258 | 23 | 3295 | 1218 | 3236 |
| 35 | 1 | ordinary | 0.231984 | 3271 | 23 | 3296 | 1219 | 3237 |
| 35 | 2 | ordinary | 0.232150 | 3271 | 23 | 3295 | 1218 | 3236 |
| 35 | 3 | ordinary | 0.232179 | 3284 | 23 | 3296 | 1219 | 3237 |
| 36 | 0 | ordinary | 0.248522 | 3258 | 23 | 3295 | 1218 | 3236 |
| 36 | 1 | ordinary | 0.249646 | 3271 | 23 | 3296 | 1219 | 3237 |
| 36 | 2 | ordinary | 0.249651 | 3271 | 23 | 3295 | 1218 | 3236 |
| 36 | 3 | ordinary | 0.249555 | 3284 | 23 | 3296 | 1219 | 3237 |
| 37 | 0 | ordinary | 0.214996 | 3258 | 23 | 3295 | 1218 | 3236 |
| 37 | 1 | ordinary | 0.214975 | 3271 | 23 | 3296 | 1219 | 3237 |
| 37 | 2 | ordinary | 0.214970 | 3271 | 23 | 3295 | 1218 | 3236 |
| 37 | 3 | ordinary | 0.214947 | 3284 | 23 | 3296 | 1219 | 3237 |
| 38 | 0 | ordinary | 0.237354 | 3258 | 23 | 3295 | 1218 | 3236 |
| 38 | 1 | ordinary | 0.237373 | 3271 | 23 | 3296 | 1219 | 3237 |
| 38 | 2 | ordinary | 0.237164 | 3271 | 23 | 3295 | 1218 | 3236 |
| 38 | 3 | ordinary | 0.237267 | 3284 | 23 | 3296 | 1219 | 3237 |
| 39 | 0 | ordinary | 0.220541 | 3258 | 23 | 3295 | 1218 | 3236 |
| 39 | 1 | ordinary | 0.221572 | 3271 | 23 | 3296 | 1219 | 3237 |
| 39 | 2 | ordinary | 0.221546 | 3271 | 23 | 3295 | 1218 | 3236 |
| 39 | 3 | ordinary | 0.221550 | 3284 | 23 | 3296 | 1219 | 3237 |
| 40 | 0 | ordinary | 0.219713 | 3258 | 23 | 3295 | 1218 | 3236 |
| 40 | 1 | ordinary | 0.219827 | 3271 | 23 | 3296 | 1219 | 3237 |
| 40 | 2 | ordinary | 0.219906 | 3271 | 23 | 3295 | 1218 | 3236 |
| 40 | 3 | ordinary | 0.219907 | 3284 | 23 | 3296 | 1219 | 3237 |
| 41 | 0 | radiation | 0.653453 | 4129 | 2205 | 4997 | 2920 | 4938 |
| 41 | 1 | radiation | 0.654413 | 4142 | 2205 | 4998 | 2921 | 4939 |
| 41 | 2 | radiation | 0.654762 | 4142 | 2205 | 4997 | 2920 | 4938 |
| 41 | 3 | radiation | 0.654787 | 4155 | 2205 | 4998 | 2921 | 4939 |
| 42 | 0 | ordinary | 0.254582 | 3258 | 23 | 3295 | 1218 | 3236 |
| 42 | 1 | ordinary | 0.254556 | 3271 | 23 | 3296 | 1219 | 3237 |
| 42 | 2 | ordinary | 0.254668 | 3271 | 23 | 3295 | 1218 | 3236 |
| 42 | 3 | ordinary | 0.254568 | 3284 | 23 | 3296 | 1219 | 3237 |
| 43 | 0 | ordinary | 0.210107 | 3258 | 23 | 3295 | 1218 | 3236 |
| 43 | 1 | ordinary | 0.210907 | 3271 | 23 | 3296 | 1219 | 3237 |
| 43 | 2 | ordinary | 0.210997 | 3271 | 23 | 3295 | 1218 | 3236 |
| 43 | 3 | ordinary | 0.211002 | 3284 | 23 | 3296 | 1219 | 3237 |
| 44 | 0 | ordinary | 0.288800 | 3258 | 23 | 3295 | 1218 | 3236 |
| 44 | 1 | ordinary | 0.288935 | 3271 | 23 | 3296 | 1219 | 3237 |
| 44 | 2 | ordinary | 0.288795 | 3271 | 23 | 3295 | 1218 | 3236 |
| 44 | 3 | ordinary | 0.288815 | 3284 | 23 | 3296 | 1219 | 3237 |
| 45 | 0 | ordinary | 0.267154 | 3258 | 23 | 3295 | 1218 | 3236 |
| 45 | 1 | ordinary | 0.267054 | 3271 | 23 | 3296 | 1219 | 3237 |
| 45 | 2 | ordinary | 0.267125 | 3271 | 23 | 3295 | 1218 | 3236 |
| 45 | 3 | ordinary | 0.267114 | 3284 | 23 | 3296 | 1219 | 3237 |
| 46 | 0 | ordinary | 0.222755 | 3258 | 23 | 3295 | 1218 | 3236 |
| 46 | 1 | ordinary | 0.223994 | 3271 | 23 | 3296 | 1219 | 3237 |
| 46 | 2 | ordinary | 0.244754 | 3271 | 23 | 3295 | 1218 | 3236 |
| 46 | 3 | ordinary | 0.244783 | 3284 | 23 | 3296 | 1219 | 3237 |
| 47 | 0 | ordinary | 0.227210 | 3258 | 23 | 3295 | 1218 | 3236 |
| 47 | 1 | ordinary | 0.227225 | 3271 | 23 | 3296 | 1219 | 3237 |
| 47 | 2 | ordinary | 0.206416 | 3271 | 23 | 3295 | 1218 | 3236 |
| 47 | 3 | ordinary | 0.206405 | 3284 | 23 | 3296 | 1219 | 3237 |
| 48 | 0 | ordinary | 0.236513 | 3258 | 23 | 3295 | 1218 | 3236 |
| 48 | 1 | ordinary | 0.236499 | 3271 | 23 | 3296 | 1219 | 3237 |
| 48 | 2 | ordinary | 0.236280 | 3271 | 23 | 3295 | 1218 | 3236 |
| 48 | 3 | ordinary | 0.236303 | 3284 | 23 | 3296 | 1219 | 3237 |
| 49 | 0 | radiation | 0.562204 | 4129 | 2205 | 4997 | 2920 | 4938 |
| 49 | 1 | radiation | 0.563175 | 4142 | 2205 | 4998 | 2921 | 4939 |
| 49 | 2 | radiation | 0.563338 | 4142 | 2205 | 4997 | 2920 | 4938 |
| 49 | 3 | radiation | 0.563343 | 4155 | 2205 | 4998 | 2921 | 4939 |
| 50 | 0 | ordinary | 0.209303 | 3258 | 23 | 3295 | 1218 | 3236 |
| 50 | 1 | ordinary | 0.209387 | 3271 | 23 | 3296 | 1219 | 3237 |
| 50 | 2 | ordinary | 0.209537 | 3271 | 23 | 3295 | 1218 | 3236 |
| 50 | 3 | ordinary | 0.209530 | 3284 | 23 | 3296 | 1219 | 3237 |
| 51 | 0 | ordinary | 0.315098 | 3258 | 23 | 3295 | 1218 | 3236 |
| 51 | 1 | ordinary | 0.316019 | 3271 | 23 | 3296 | 1219 | 3237 |
| 51 | 2 | ordinary | 0.315881 | 3271 | 23 | 3295 | 1218 | 3236 |
| 51 | 3 | ordinary | 0.315892 | 3284 | 23 | 3296 | 1219 | 3237 |
| 52 | 0 | ordinary | 0.205405 | 3258 | 23 | 3295 | 1218 | 3236 |
| 52 | 1 | ordinary | 0.205402 | 3271 | 23 | 3296 | 1219 | 3237 |
| 52 | 2 | ordinary | 0.205335 | 3271 | 23 | 3295 | 1218 | 3236 |
| 52 | 3 | ordinary | 0.205307 | 3284 | 23 | 3296 | 1219 | 3237 |
| 53 | 0 | ordinary | 0.235653 | 3258 | 23 | 3295 | 1218 | 3236 |
| 53 | 1 | ordinary | 0.235570 | 3271 | 23 | 3296 | 1219 | 3237 |
| 53 | 2 | ordinary | 0.235689 | 3271 | 23 | 3295 | 1218 | 3236 |
| 53 | 3 | ordinary | 0.235786 | 3284 | 23 | 3296 | 1219 | 3237 |
| 54 | 0 | ordinary | 0.262812 | 3258 | 23 | 3295 | 1218 | 3236 |
| 54 | 1 | ordinary | 0.263953 | 3271 | 23 | 3296 | 1219 | 3237 |
| 54 | 2 | ordinary | 0.263828 | 3271 | 23 | 3295 | 1218 | 3236 |
| 54 | 3 | ordinary | 0.263846 | 3284 | 23 | 3296 | 1219 | 3237 |
| 55 | 0 | ordinary | 0.215156 | 3258 | 23 | 3295 | 1218 | 3236 |
| 55 | 1 | ordinary | 0.215154 | 3271 | 23 | 3296 | 1219 | 3237 |
| 55 | 2 | ordinary | 0.214904 | 3271 | 23 | 3295 | 1218 | 3236 |
| 55 | 3 | ordinary | 0.214912 | 3284 | 23 | 3296 | 1219 | 3237 |
| 56 | 0 | ordinary | 0.228271 | 3258 | 23 | 3295 | 1218 | 3236 |
| 56 | 1 | ordinary | 0.228295 | 3271 | 23 | 3296 | 1219 | 3237 |
| 56 | 2 | ordinary | 0.228394 | 3271 | 23 | 3295 | 1218 | 3236 |
| 56 | 3 | ordinary | 0.228395 | 3284 | 23 | 3296 | 1219 | 3237 |
| 57 | 0 | radiation | 0.570962 | 4129 | 2205 | 4997 | 2920 | 4938 |
| 57 | 1 | radiation | 0.571244 | 4142 | 2205 | 4998 | 2921 | 4939 |
| 57 | 2 | radiation | 0.571271 | 4142 | 2205 | 4997 | 2920 | 4938 |
| 57 | 3 | radiation | 0.571268 | 4155 | 2205 | 4998 | 2921 | 4939 |
| 58 | 0 | ordinary | 0.194770 | 3258 | 23 | 3295 | 1218 | 3236 |
| 58 | 1 | ordinary | 0.195667 | 3271 | 23 | 3296 | 1219 | 3237 |
| 58 | 2 | ordinary | 0.195887 | 3271 | 23 | 3295 | 1218 | 3236 |
| 58 | 3 | ordinary | 0.195920 | 3284 | 23 | 3296 | 1219 | 3237 |
| 59 | 0 | ordinary | 0.281426 | 3258 | 23 | 3295 | 1218 | 3236 |
| 59 | 1 | ordinary | 0.281568 | 3271 | 23 | 3296 | 1219 | 3237 |
| 59 | 2 | ordinary | 0.281614 | 3271 | 23 | 3295 | 1218 | 3236 |
| 59 | 3 | ordinary | 0.281546 | 3284 | 23 | 3296 | 1219 | 3237 |
| 60 | 0 | ordinary | 0.198812 | 3258 | 23 | 3295 | 1218 | 3236 |
| 60 | 1 | ordinary | 0.198781 | 3271 | 23 | 3296 | 1219 | 3237 |
| 60 | 2 | ordinary | 0.199017 | 3271 | 23 | 3295 | 1218 | 3236 |
| 60 | 3 | ordinary | 0.198905 | 3284 | 23 | 3296 | 1219 | 3237 |

## Observed synchronization APIs (ordinary steps)

| Rank | Table/API | Raw calls | Calls / ordinary step |
| --- | --- | --- | --- |
| 0 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 60900 | 1218.000 |
| 0 | CUPTI_ACTIVITY_KIND_RUNTIME: cuEventSynchronize | 2950 | 59.000 |
| 0 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 161800 | 3236.000 |
| 1 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 60950 | 1219.000 |
| 1 | CUPTI_ACTIVITY_KIND_RUNTIME: cuEventSynchronize | 2950 | 59.000 |
| 1 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 161850 | 3237.000 |
| 2 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 60900 | 1218.000 |
| 2 | CUPTI_ACTIVITY_KIND_RUNTIME: cuEventSynchronize | 2950 | 59.000 |
| 2 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 161800 | 3236.000 |
| 3 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 60950 | 1219.000 |
| 3 | CUPTI_ACTIVITY_KIND_RUNTIME: cuEventSynchronize | 2950 | 59.000 |
| 3 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 161850 | 3237.000 |

## Provenance and limitations

Phase-15 outputs: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7602403.desched1/5km/analysis/5km.summary.json`.

Idle attribution keeps phase-15 precedence: MPI > CUDA sync > CUDA launch > other CUDA > host. Host remainder includes untraced work; OpenACC/OSRT do not alter the unchanged analyzer budget. Missing trace tables mean unknown coverage, not proof of zero activity.

- Rank 0: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7602403.desched1/5km/traces/rank0.sqlite`; range `solve_em_step`.
- Rank 1: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7602403.desched1/5km/traces/rank1.sqlite`; range `solve_em_step`.
- Rank 2: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7602403.desched1/5km/traces/rank2.sqlite`; range `solve_em_step`.
- Rank 3: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7602403.desched1/5km/traces/rank3.sqlite`; range `solve_em_step`.

- Rank 0: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 1: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 2: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 3: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
