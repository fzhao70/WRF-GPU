# 5km GPU idle budget

Inputs: 4 compute rank(s), 60 aligned recorded steps; model step = capture ordinal + 0.

Radiation rule: discard model steps 1–3 from both groups, compute the median wall time of the remaining steps, then classify a step as radiation when wall time **exceeds 2× the median**. This is a timing heuristic, not a physics flag.

Classification wall time: WRF rank-0 main-step timing CSV; median=0.248610 s; threshold=0.497220 s.

Budget seconds are means over ranks and selected steps. Percent is 100 × mean seconds / mean traced step wall. GPU busy + the five idle components sum to 100%. Copy activity is a supplemental union already included in GPU busy; it is not separate additive engine occupancy.

Nsight instrumentation perturbs timing (project observations: 2.18×–9× inflation). Use these numbers for attribution/ranking, not clean-run absolute performance.

## Ordinary steps

50 steps: 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 26, 27, 28, 29, 30, 31, 32, 34, 35, 36, 37, 38, 39, 40, 42, 43, 44, 45, 46, 47, 48, 50, 51, 52, 53, 54, 55, 56, 58, 59, 60

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 0.248055 | 100.000 |
| gpu_busy | 0.082418 | 33.226 |
| copy activity (overlapping subtotal) | 0.014389 | 5.801 |
| idle_in_mpi | 0.079955 | 32.233 |
| idle_in_cuda_sync | 0.007105 | 2.864 |
| idle_in_cuda_launch | 0.011597 | 4.675 |
| idle_in_cuda_other | 0.008425 | 3.397 |
| idle_in_host | 0.058554 | 23.605 |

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
| module_bl_ysu_ysu_373_gpu | 3.297321 | 200 | 0.016487 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 1.192710 | 200 | 0.005964 |
| f_pack_int_ikj_152_gpu | 0.482668 | 110400 | 0.002413 |
| module_advect_em_advect_scalar_3526_gpu | 0.302047 | 3000 | 0.001510 |
| module_small_step_em_advance_mu_t_1111_gpu | 0.296404 | 2000 | 0.001482 |
| f_unpack_int_ikj_200_gpu | 0.287124 | 110400 | 0.001436 |
| module_advect_em_advect_scalar_4266_gpu | 0.263928 | 3000 | 0.001320 |
| noahmpgpudrivermod_noahmpgpuresettileaccumulators_1997_gpu | 0.242076 | 200 | 0.001210 |
| module_big_step_utilities_em_zero_tend_4708_gpu | 0.239104 | 20000 | 0.001196 |
| module_diffusion_em_smag2d_km_2124_gpu | 0.234888 | 200 | 0.001174 |
| module_surface_driver_surface_driver_1680_gpu | 0.221243 | 200 | 0.001106 |
| module_sf_sfclayrev_sfclayrev_187_gpu | 0.219544 | 200 | 0.001098 |
| module_advect_em_advect_scalar_3393_gpu | 0.205906 | 3000 | 0.001030 |
| module_ieva_em_ww_split_302_gpu | 0.192729 | 4200 | 0.000964 |
| module_big_step_utilities_em_horizontal_pressure_gradient_2411_gpu | 0.183400 | 600 | 0.000917 |
| module_diffusion_em_cal_deform_and_div_991_gpu | 0.161078 | 200 | 0.000805 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0.152715 | 1200 | 0.000764 |
| module_advect_em_advect_scalar_3457_gpu | 0.137140 | 3000 | 0.000686 |
| module_small_step_em_advance_w_1522_gpu | 0.133868 | 2000 | 0.000669 |
| module_pbl_driver_pbl_driver_1013_gpu | 0.120812 | 200 | 0.000604 |

## Radiation steps

7 steps: 9, 17, 25, 33, 41, 49, 57

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 1.465137 | 100.000 |
| gpu_busy | 1.182599 | 80.716 |
| copy activity (overlapping subtotal) | 0.025963 | 1.772 |
| idle_in_mpi | 0.096033 | 6.555 |
| idle_in_cuda_sync | 0.013033 | 0.890 |
| idle_in_cuda_launch | 0.012668 | 0.865 |
| idle_in_cuda_other | 0.050037 | 3.415 |
| idle_in_host | 0.110766 | 7.560 |

| Rank | Steps | Kernel launches/step | Explicit DtoH &lt;1024 B calls/step | CUDA sync calls/step | OpenACC waits/step | Sync operations/step (nested removed) |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 7 | 3966.000 | 2331.000 | 4766.000 | 2689.000 | 4707.000 |
| 1 | 7 | 3979.000 | 2331.000 | 4767.000 | 2690.000 | 4708.000 |
| 2 | 7 | 3979.000 | 2331.000 | 4766.000 | 2689.000 | 4707.000 |
| 3 | 7 | 3992.000 | 2331.000 | 4767.000 | 2690.000 | 4708.000 |

### Top 20 kernels by total time

Totals sum individual GPU durations over the selected steps and all ranks; concurrent kernels can overlap.

| Kernel | Total GPU seconds | Launches | Mean s / rank / step |
| --- | --- | --- | --- |
| rrtmg_lw_rad_rrtmg_lw_12692_gpu | 18.511819 | 448 | 0.661136 |
| rrtmg_sw_rad_rrtmg_sw_10743_gpu | 9.911136 | 28 | 0.353969 |
| module_bl_ysu_ysu_373_gpu | 0.461032 | 28 | 0.016465 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2836_gpu | 0.433714 | 448 | 0.015490 |
| module_radiation_driver_ozn_p_int_resident_4902_gpu | 0.246829 | 28 | 0.008815 |
| rrtmg_lw_rad_rrtmg_lw_12581_gpu | 0.200881 | 448 | 0.007174 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 0.175492 | 28 | 0.006268 |
| rrtmg_lw_rad_rrtmg_lw_12628_gpu | 0.162133 | 448 | 0.005790 |
| rrtmg_sw_rad_rrtmg_sw_10699_gpu | 0.158062 | 28 | 0.005645 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_2302_gpu | 0.122547 | 28 | 0.004377 |
| module_ra_rrtmg_lw_rrtmg_lwrad_14473_gpu | 0.103396 | 448 | 0.003693 |
| rrtmg_sw_rad_rrtmg_sw_10656_gpu | 0.074826 | 28 | 0.002672 |
| module_ra_rrtmg_lw_rrtmg_lwrad_14460_gpu | 0.069740 | 448 | 0.002491 |
| f_pack_int_ikj_152_gpu | 0.065438 | 15456 | 0.002337 |
| rrtmg_lw_rad_rrtmg_lw_12549_gpu | 0.061999 | 448 | 0.002214 |
| rrtmg_sw_rad_rrtmg_sw_10623_gpu | 0.061841 | 28 | 0.002209 |
| rrtmg_lw_rad_rrtmg_lw_12563_gpu | 0.053612 | 448 | 0.001915 |
| rrtmg_lw_rad_rrtmg_lw_12641_gpu | 0.052897 | 448 | 0.001889 |
| module_ra_rrtmg_sw_rrtmg_swrad_12926_gpu | 0.047596 | 28 | 0.001700 |
| rrtmg_sw_rad_rrtmg_sw_10639_gpu | 0.042440 | 28 | 0.001516 |

## Top 20 kernels across all captured steps

All compute ranks, including the first three captured steps; initialization outside step ranges is excluded.

| Kernel | Total GPU seconds | Launches |
| --- | --- | --- |
| rrtmg_lw_rad_rrtmg_lw_12692_gpu | 21.224533 | 512 |
| rrtmg_sw_rad_rrtmg_sw_10743_gpu | 12.657461 | 32 |
| module_bl_ysu_ysu_373_gpu | 4.122509 | 240 |
| rrtmg_sw_rad_rrtmg_sw_10623_gpu | 2.578158 | 32 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_2302_gpu | 1.456418 | 32 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 1.442125 | 240 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2836_gpu | 0.622667 | 512 |
| f_pack_int_ikj_152_gpu | 0.609366 | 132480 |
| module_big_step_utilities_em_zero_tend_4708_gpu | 0.572058 | 24000 |
| module_advect_em_advect_scalar_3526_gpu | 0.362396 | 3600 |
| module_small_step_em_advance_mu_t_1111_gpu | 0.357414 | 2400 |
| f_unpack_int_ikj_200_gpu | 0.352891 | 132480 |
| module_advect_em_advect_scalar_4266_gpu | 0.316724 | 3600 |
| module_radiation_driver_ozn_p_int_resident_4902_gpu | 0.297618 | 32 |
| module_diffusion_em_smag2d_km_2124_gpu | 0.290774 | 240 |
| noahmpgpudrivermod_noahmpgpuresettileaccumulators_1997_gpu | 0.290529 | 240 |
| module_sf_sfclayrev_sfclayrev_187_gpu | 0.271200 | 240 |
| module_surface_driver_surface_driver_1680_gpu | 0.267514 | 240 |
| module_advect_em_advect_scalar_3393_gpu | 0.247185 | 3600 |
| module_ieva_em_ww_split_302_gpu | 0.236071 | 5040 |

## Per-step counts

Counts belong to the half-open step containing event start. Scalar readbacks exclude UVM transfers and deduplicate explicit DtoH activities by process/correlation ID. CUDA sync includes Synchronize APIs; OpenACC waits use recorded wait event kinds/names. Raw columns can count nested observations; the final column removes intervals enclosed in another wait on the same thread.

| Step | Rank | Class | Traced wall s | Kernel launches | Scalar DtoH calls | CUDA sync calls | OpenACC waits | Sync operations |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 0 | warmup | 3.268358 | 3966 | 2319 | 4788 | 2741 | 4729 |
| 1 | 1 | warmup | 3.268273 | 3979 | 2319 | 4789 | 2742 | 4730 |
| 1 | 2 | warmup | 3.268394 | 3979 | 2319 | 4788 | 2741 | 4729 |
| 1 | 3 | warmup | 3.268328 | 3992 | 2319 | 4789 | 2742 | 4730 |
| 2 | 0 | warmup | 0.296856 | 3258 | 23 | 3295 | 1218 | 3236 |
| 2 | 1 | warmup | 0.296962 | 3271 | 23 | 3296 | 1219 | 3237 |
| 2 | 2 | warmup | 0.296562 | 3271 | 23 | 3295 | 1218 | 3236 |
| 2 | 3 | warmup | 0.296711 | 3284 | 23 | 3296 | 1219 | 3237 |
| 3 | 0 | warmup | 0.319531 | 3258 | 23 | 3295 | 1218 | 3236 |
| 3 | 1 | warmup | 0.320705 | 3271 | 23 | 3296 | 1219 | 3237 |
| 3 | 2 | warmup | 0.320960 | 3271 | 23 | 3295 | 1218 | 3236 |
| 3 | 3 | warmup | 0.320946 | 3284 | 23 | 3296 | 1219 | 3237 |
| 4 | 0 | ordinary | 0.214504 | 3258 | 23 | 3295 | 1218 | 3236 |
| 4 | 1 | ordinary | 0.214613 | 3271 | 23 | 3296 | 1219 | 3237 |
| 4 | 2 | ordinary | 0.214522 | 3271 | 23 | 3295 | 1218 | 3236 |
| 4 | 3 | ordinary | 0.214571 | 3284 | 23 | 3296 | 1219 | 3237 |
| 5 | 0 | ordinary | 0.207963 | 3258 | 23 | 3295 | 1218 | 3236 |
| 5 | 1 | ordinary | 0.208051 | 3271 | 23 | 3296 | 1219 | 3237 |
| 5 | 2 | ordinary | 0.208000 | 3271 | 23 | 3295 | 1218 | 3236 |
| 5 | 3 | ordinary | 0.207878 | 3284 | 23 | 3296 | 1219 | 3237 |
| 6 | 0 | ordinary | 0.265308 | 3258 | 23 | 3295 | 1218 | 3236 |
| 6 | 1 | ordinary | 0.266307 | 3271 | 23 | 3296 | 1219 | 3237 |
| 6 | 2 | ordinary | 0.266541 | 3271 | 23 | 3295 | 1218 | 3236 |
| 6 | 3 | ordinary | 0.266576 | 3284 | 23 | 3296 | 1219 | 3237 |
| 7 | 0 | ordinary | 0.290261 | 3258 | 23 | 3295 | 1218 | 3236 |
| 7 | 1 | ordinary | 0.290370 | 3271 | 23 | 3296 | 1219 | 3237 |
| 7 | 2 | ordinary | 0.253608 | 3271 | 23 | 3295 | 1218 | 3236 |
| 7 | 3 | ordinary | 0.253633 | 3284 | 23 | 3296 | 1219 | 3237 |
| 8 | 0 | ordinary | 0.230270 | 3258 | 23 | 3295 | 1218 | 3236 |
| 8 | 1 | ordinary | 0.231331 | 3271 | 23 | 3296 | 1219 | 3237 |
| 8 | 2 | ordinary | 0.267987 | 3271 | 23 | 3295 | 1218 | 3236 |
| 8 | 3 | ordinary | 0.267891 | 3284 | 23 | 3296 | 1219 | 3237 |
| 9 | 0 | radiation | 1.472055 | 3966 | 2331 | 4766 | 2689 | 4707 |
| 9 | 1 | radiation | 1.472394 | 3979 | 2331 | 4767 | 2690 | 4708 |
| 9 | 2 | radiation | 1.472262 | 3979 | 2331 | 4766 | 2689 | 4707 |
| 9 | 3 | radiation | 1.472260 | 3992 | 2331 | 4767 | 2690 | 4708 |
| 10 | 0 | ordinary | 0.230281 | 3258 | 23 | 3295 | 1218 | 3236 |
| 10 | 1 | ordinary | 0.231238 | 3271 | 23 | 3296 | 1219 | 3237 |
| 10 | 2 | ordinary | 0.231307 | 3271 | 23 | 3295 | 1218 | 3236 |
| 10 | 3 | ordinary | 0.231308 | 3284 | 23 | 3296 | 1219 | 3237 |
| 11 | 0 | ordinary | 0.263088 | 3258 | 23 | 3295 | 1218 | 3236 |
| 11 | 1 | ordinary | 0.263529 | 3271 | 23 | 3296 | 1219 | 3237 |
| 11 | 2 | ordinary | 0.263763 | 3271 | 23 | 3295 | 1218 | 3236 |
| 11 | 3 | ordinary | 0.263750 | 3284 | 23 | 3296 | 1219 | 3237 |
| 12 | 0 | ordinary | 0.258404 | 3258 | 23 | 3295 | 1218 | 3236 |
| 12 | 1 | ordinary | 0.258344 | 3271 | 23 | 3296 | 1219 | 3237 |
| 12 | 2 | ordinary | 0.258162 | 3271 | 23 | 3295 | 1218 | 3236 |
| 12 | 3 | ordinary | 0.258213 | 3284 | 23 | 3296 | 1219 | 3237 |
| 13 | 0 | ordinary | 0.205423 | 3258 | 23 | 3295 | 1218 | 3236 |
| 13 | 1 | ordinary | 0.206480 | 3271 | 23 | 3296 | 1219 | 3237 |
| 13 | 2 | ordinary | 0.206442 | 3271 | 23 | 3295 | 1218 | 3236 |
| 13 | 3 | ordinary | 0.206401 | 3284 | 23 | 3296 | 1219 | 3237 |
| 14 | 0 | ordinary | 0.228581 | 3258 | 23 | 3295 | 1218 | 3236 |
| 14 | 1 | ordinary | 0.228760 | 3271 | 23 | 3296 | 1219 | 3237 |
| 14 | 2 | ordinary | 0.229038 | 3271 | 23 | 3295 | 1218 | 3236 |
| 14 | 3 | ordinary | 0.229033 | 3284 | 23 | 3296 | 1219 | 3237 |
| 15 | 0 | ordinary | 0.234542 | 3258 | 23 | 3295 | 1218 | 3236 |
| 15 | 1 | ordinary | 0.234560 | 3271 | 23 | 3296 | 1219 | 3237 |
| 15 | 2 | ordinary | 0.234337 | 3271 | 23 | 3295 | 1218 | 3236 |
| 15 | 3 | ordinary | 0.234369 | 3284 | 23 | 3296 | 1219 | 3237 |
| 16 | 0 | ordinary | 0.282848 | 3258 | 23 | 3295 | 1218 | 3236 |
| 16 | 1 | ordinary | 0.283872 | 3271 | 23 | 3296 | 1219 | 3237 |
| 16 | 2 | ordinary | 0.301178 | 3271 | 23 | 3295 | 1218 | 3236 |
| 16 | 3 | ordinary | 0.300979 | 3284 | 23 | 3296 | 1219 | 3237 |
| 17 | 0 | radiation | 1.470670 | 3966 | 2331 | 4766 | 2689 | 4707 |
| 17 | 1 | radiation | 1.470818 | 3979 | 2331 | 4767 | 2690 | 4708 |
| 17 | 2 | radiation | 1.453455 | 3979 | 2331 | 4766 | 2689 | 4707 |
| 17 | 3 | radiation | 1.453419 | 3992 | 2331 | 4767 | 2690 | 4708 |
| 18 | 0 | ordinary | 0.265246 | 3258 | 23 | 3295 | 1218 | 3236 |
| 18 | 1 | ordinary | 0.266087 | 3271 | 23 | 3296 | 1219 | 3237 |
| 18 | 2 | ordinary | 0.266218 | 3271 | 23 | 3295 | 1218 | 3236 |
| 18 | 3 | ordinary | 0.266333 | 3284 | 23 | 3296 | 1219 | 3237 |
| 19 | 0 | ordinary | 0.239913 | 3258 | 23 | 3295 | 1218 | 3236 |
| 19 | 1 | ordinary | 0.240027 | 3271 | 23 | 3296 | 1219 | 3237 |
| 19 | 2 | ordinary | 0.240053 | 3271 | 23 | 3295 | 1218 | 3236 |
| 19 | 3 | ordinary | 0.239991 | 3284 | 23 | 3296 | 1219 | 3237 |
| 20 | 0 | ordinary | 0.219435 | 3258 | 23 | 3295 | 1218 | 3236 |
| 20 | 1 | ordinary | 0.219418 | 3271 | 23 | 3296 | 1219 | 3237 |
| 20 | 2 | ordinary | 0.219479 | 3271 | 23 | 3295 | 1218 | 3236 |
| 20 | 3 | ordinary | 0.219419 | 3284 | 23 | 3296 | 1219 | 3237 |
| 21 | 0 | ordinary | 0.260187 | 3258 | 23 | 3295 | 1218 | 3236 |
| 21 | 1 | ordinary | 0.261265 | 3271 | 23 | 3296 | 1219 | 3237 |
| 21 | 2 | ordinary | 0.261179 | 3271 | 23 | 3295 | 1218 | 3236 |
| 21 | 3 | ordinary | 0.261285 | 3284 | 23 | 3296 | 1219 | 3237 |
| 22 | 0 | ordinary | 0.219830 | 3258 | 23 | 3295 | 1218 | 3236 |
| 22 | 1 | ordinary | 0.219839 | 3271 | 23 | 3296 | 1219 | 3237 |
| 22 | 2 | ordinary | 0.219721 | 3271 | 23 | 3295 | 1218 | 3236 |
| 22 | 3 | ordinary | 0.219748 | 3284 | 23 | 3296 | 1219 | 3237 |
| 23 | 0 | ordinary | 0.232728 | 3258 | 23 | 3295 | 1218 | 3236 |
| 23 | 1 | ordinary | 0.232650 | 3271 | 23 | 3296 | 1219 | 3237 |
| 23 | 2 | ordinary | 0.232627 | 3271 | 23 | 3295 | 1218 | 3236 |
| 23 | 3 | ordinary | 0.232529 | 3284 | 23 | 3296 | 1219 | 3237 |
| 24 | 0 | ordinary | 0.278832 | 3258 | 23 | 3295 | 1218 | 3236 |
| 24 | 1 | ordinary | 0.279073 | 3271 | 23 | 3296 | 1219 | 3237 |
| 24 | 2 | ordinary | 0.279245 | 3271 | 23 | 3295 | 1218 | 3236 |
| 24 | 3 | ordinary | 0.279256 | 3284 | 23 | 3296 | 1219 | 3237 |
| 25 | 0 | radiation | 1.430648 | 3966 | 2331 | 4766 | 2689 | 4707 |
| 25 | 1 | radiation | 1.430671 | 3979 | 2331 | 4767 | 2690 | 4708 |
| 25 | 2 | radiation | 1.430685 | 3979 | 2331 | 4766 | 2689 | 4707 |
| 25 | 3 | radiation | 1.430608 | 3992 | 2331 | 4767 | 2690 | 4708 |
| 26 | 0 | ordinary | 0.250200 | 3258 | 23 | 3295 | 1218 | 3236 |
| 26 | 1 | ordinary | 0.250319 | 3271 | 23 | 3296 | 1219 | 3237 |
| 26 | 2 | ordinary | 0.250231 | 3271 | 23 | 3295 | 1218 | 3236 |
| 26 | 3 | ordinary | 0.250246 | 3284 | 23 | 3296 | 1219 | 3237 |
| 27 | 0 | ordinary | 0.247339 | 3258 | 23 | 3295 | 1218 | 3236 |
| 27 | 1 | ordinary | 0.247385 | 3271 | 23 | 3296 | 1219 | 3237 |
| 27 | 2 | ordinary | 0.247392 | 3271 | 23 | 3295 | 1218 | 3236 |
| 27 | 3 | ordinary | 0.247398 | 3284 | 23 | 3296 | 1219 | 3237 |
| 28 | 0 | ordinary | 0.204594 | 3258 | 23 | 3295 | 1218 | 3236 |
| 28 | 1 | ordinary | 0.205655 | 3271 | 23 | 3296 | 1219 | 3237 |
| 28 | 2 | ordinary | 0.205806 | 3271 | 23 | 3295 | 1218 | 3236 |
| 28 | 3 | ordinary | 0.205837 | 3284 | 23 | 3296 | 1219 | 3237 |
| 29 | 0 | ordinary | 0.248340 | 3258 | 23 | 3295 | 1218 | 3236 |
| 29 | 1 | ordinary | 0.248545 | 3271 | 23 | 3296 | 1219 | 3237 |
| 29 | 2 | ordinary | 0.248688 | 3271 | 23 | 3295 | 1218 | 3236 |
| 29 | 3 | ordinary | 0.248580 | 3284 | 23 | 3296 | 1219 | 3237 |
| 30 | 0 | ordinary | 0.247433 | 3258 | 23 | 3295 | 1218 | 3236 |
| 30 | 1 | ordinary | 0.247452 | 3271 | 23 | 3296 | 1219 | 3237 |
| 30 | 2 | ordinary | 0.246993 | 3271 | 23 | 3295 | 1218 | 3236 |
| 30 | 3 | ordinary | 0.246984 | 3284 | 23 | 3296 | 1219 | 3237 |
| 31 | 0 | ordinary | 0.206983 | 3258 | 23 | 3295 | 1218 | 3236 |
| 31 | 1 | ordinary | 0.208101 | 3271 | 23 | 3296 | 1219 | 3237 |
| 31 | 2 | ordinary | 0.207953 | 3271 | 23 | 3295 | 1218 | 3236 |
| 31 | 3 | ordinary | 0.207919 | 3284 | 23 | 3296 | 1219 | 3237 |
| 32 | 0 | ordinary | 0.306002 | 3258 | 23 | 3295 | 1218 | 3236 |
| 32 | 1 | ordinary | 0.306057 | 3271 | 23 | 3296 | 1219 | 3237 |
| 32 | 2 | ordinary | 0.306257 | 3271 | 23 | 3295 | 1218 | 3236 |
| 32 | 3 | ordinary | 0.306223 | 3284 | 23 | 3296 | 1219 | 3237 |
| 33 | 0 | radiation | 1.429180 | 3966 | 2331 | 4766 | 2689 | 4707 |
| 33 | 1 | radiation | 1.429513 | 3979 | 2331 | 4767 | 2690 | 4708 |
| 33 | 2 | radiation | 1.429546 | 3979 | 2331 | 4766 | 2689 | 4707 |
| 33 | 3 | radiation | 1.429633 | 3992 | 2331 | 4767 | 2690 | 4708 |
| 34 | 0 | ordinary | 0.243221 | 3258 | 23 | 3295 | 1218 | 3236 |
| 34 | 1 | ordinary | 0.243205 | 3271 | 23 | 3296 | 1219 | 3237 |
| 34 | 2 | ordinary | 0.243271 | 3271 | 23 | 3295 | 1218 | 3236 |
| 34 | 3 | ordinary | 0.243291 | 3284 | 23 | 3296 | 1219 | 3237 |
| 35 | 0 | ordinary | 0.227990 | 3258 | 23 | 3295 | 1218 | 3236 |
| 35 | 1 | ordinary | 0.228047 | 3271 | 23 | 3296 | 1219 | 3237 |
| 35 | 2 | ordinary | 0.227900 | 3271 | 23 | 3295 | 1218 | 3236 |
| 35 | 3 | ordinary | 0.227804 | 3284 | 23 | 3296 | 1219 | 3237 |
| 36 | 0 | ordinary | 0.343081 | 3258 | 23 | 3295 | 1218 | 3236 |
| 36 | 1 | ordinary | 0.344076 | 3271 | 23 | 3296 | 1219 | 3237 |
| 36 | 2 | ordinary | 0.344279 | 3271 | 23 | 3295 | 1218 | 3236 |
| 36 | 3 | ordinary | 0.344192 | 3284 | 23 | 3296 | 1219 | 3237 |
| 37 | 0 | ordinary | 0.237640 | 3258 | 23 | 3295 | 1218 | 3236 |
| 37 | 1 | ordinary | 0.237736 | 3271 | 23 | 3296 | 1219 | 3237 |
| 37 | 2 | ordinary | 0.237960 | 3271 | 23 | 3295 | 1218 | 3236 |
| 37 | 3 | ordinary | 0.237927 | 3284 | 23 | 3296 | 1219 | 3237 |
| 38 | 0 | ordinary | 0.284748 | 3258 | 23 | 3295 | 1218 | 3236 |
| 38 | 1 | ordinary | 0.284760 | 3271 | 23 | 3296 | 1219 | 3237 |
| 38 | 2 | ordinary | 0.284515 | 3271 | 23 | 3295 | 1218 | 3236 |
| 38 | 3 | ordinary | 0.284600 | 3284 | 23 | 3296 | 1219 | 3237 |
| 39 | 0 | ordinary | 0.256969 | 3258 | 23 | 3295 | 1218 | 3236 |
| 39 | 1 | ordinary | 0.258081 | 3271 | 23 | 3296 | 1219 | 3237 |
| 39 | 2 | ordinary | 0.257759 | 3271 | 23 | 3295 | 1218 | 3236 |
| 39 | 3 | ordinary | 0.257839 | 3284 | 23 | 3296 | 1219 | 3237 |
| 40 | 0 | ordinary | 0.245419 | 3258 | 23 | 3295 | 1218 | 3236 |
| 40 | 1 | ordinary | 0.245420 | 3271 | 23 | 3296 | 1219 | 3237 |
| 40 | 2 | ordinary | 0.245708 | 3271 | 23 | 3295 | 1218 | 3236 |
| 40 | 3 | ordinary | 0.245706 | 3284 | 23 | 3296 | 1219 | 3237 |
| 41 | 0 | radiation | 1.606029 | 3966 | 2331 | 4766 | 2689 | 4707 |
| 41 | 1 | radiation | 1.606105 | 3979 | 2331 | 4767 | 2690 | 4708 |
| 41 | 2 | radiation | 1.606429 | 3979 | 2331 | 4766 | 2689 | 4707 |
| 41 | 3 | radiation | 1.606425 | 3992 | 2331 | 4767 | 2690 | 4708 |
| 42 | 0 | ordinary | 0.261213 | 3258 | 23 | 3295 | 1218 | 3236 |
| 42 | 1 | ordinary | 0.261266 | 3271 | 23 | 3296 | 1219 | 3237 |
| 42 | 2 | ordinary | 0.260989 | 3271 | 23 | 3295 | 1218 | 3236 |
| 42 | 3 | ordinary | 0.260980 | 3284 | 23 | 3296 | 1219 | 3237 |
| 43 | 0 | ordinary | 0.223715 | 3258 | 23 | 3295 | 1218 | 3236 |
| 43 | 1 | ordinary | 0.224776 | 3271 | 23 | 3296 | 1219 | 3237 |
| 43 | 2 | ordinary | 0.224683 | 3271 | 23 | 3295 | 1218 | 3236 |
| 43 | 3 | ordinary | 0.224655 | 3284 | 23 | 3296 | 1219 | 3237 |
| 44 | 0 | ordinary | 0.259222 | 3258 | 23 | 3295 | 1218 | 3236 |
| 44 | 1 | ordinary | 0.259378 | 3271 | 23 | 3296 | 1219 | 3237 |
| 44 | 2 | ordinary | 0.259395 | 3271 | 23 | 3295 | 1218 | 3236 |
| 44 | 3 | ordinary | 0.259482 | 3284 | 23 | 3296 | 1219 | 3237 |
| 45 | 0 | ordinary | 0.252954 | 3258 | 23 | 3295 | 1218 | 3236 |
| 45 | 1 | ordinary | 0.252885 | 3271 | 23 | 3296 | 1219 | 3237 |
| 45 | 2 | ordinary | 0.252912 | 3271 | 23 | 3295 | 1218 | 3236 |
| 45 | 3 | ordinary | 0.252870 | 3284 | 23 | 3296 | 1219 | 3237 |
| 46 | 0 | ordinary | 0.242023 | 3258 | 23 | 3295 | 1218 | 3236 |
| 46 | 1 | ordinary | 0.242884 | 3271 | 23 | 3296 | 1219 | 3237 |
| 46 | 2 | ordinary | 0.242629 | 3271 | 23 | 3295 | 1218 | 3236 |
| 46 | 3 | ordinary | 0.242705 | 3284 | 23 | 3296 | 1219 | 3237 |
| 47 | 0 | ordinary | 0.268065 | 3258 | 23 | 3295 | 1218 | 3236 |
| 47 | 1 | ordinary | 0.268281 | 3271 | 23 | 3296 | 1219 | 3237 |
| 47 | 2 | ordinary | 0.268660 | 3271 | 23 | 3295 | 1218 | 3236 |
| 47 | 3 | ordinary | 0.268663 | 3284 | 23 | 3296 | 1219 | 3237 |
| 48 | 0 | ordinary | 0.265790 | 3258 | 23 | 3295 | 1218 | 3236 |
| 48 | 1 | ordinary | 0.265879 | 3271 | 23 | 3296 | 1219 | 3237 |
| 48 | 2 | ordinary | 0.265446 | 3271 | 23 | 3295 | 1218 | 3236 |
| 48 | 3 | ordinary | 0.265433 | 3284 | 23 | 3296 | 1219 | 3237 |
| 49 | 0 | radiation | 1.417302 | 3966 | 2331 | 4766 | 2689 | 4707 |
| 49 | 1 | radiation | 1.418377 | 3979 | 2331 | 4767 | 2690 | 4708 |
| 49 | 2 | radiation | 1.418482 | 3979 | 2331 | 4766 | 2689 | 4707 |
| 49 | 3 | radiation | 1.418480 | 3992 | 2331 | 4767 | 2690 | 4708 |
| 50 | 0 | ordinary | 0.223788 | 3258 | 23 | 3295 | 1218 | 3236 |
| 50 | 1 | ordinary | 0.223833 | 3271 | 23 | 3296 | 1219 | 3237 |
| 50 | 2 | ordinary | 0.223698 | 3271 | 23 | 3295 | 1218 | 3236 |
| 50 | 3 | ordinary | 0.223699 | 3284 | 23 | 3296 | 1219 | 3237 |
| 51 | 0 | ordinary | 0.279264 | 3258 | 23 | 3295 | 1218 | 3236 |
| 51 | 1 | ordinary | 0.280518 | 3271 | 23 | 3296 | 1219 | 3237 |
| 51 | 2 | ordinary | 0.280712 | 3271 | 23 | 3295 | 1218 | 3236 |
| 51 | 3 | ordinary | 0.280696 | 3284 | 23 | 3296 | 1219 | 3237 |
| 52 | 0 | ordinary | 0.240281 | 3258 | 23 | 3295 | 1218 | 3236 |
| 52 | 1 | ordinary | 0.240301 | 3271 | 23 | 3296 | 1219 | 3237 |
| 52 | 2 | ordinary | 0.240132 | 3271 | 23 | 3295 | 1218 | 3236 |
| 52 | 3 | ordinary | 0.240117 | 3284 | 23 | 3296 | 1219 | 3237 |
| 53 | 0 | ordinary | 0.228155 | 3258 | 23 | 3295 | 1218 | 3236 |
| 53 | 1 | ordinary | 0.228091 | 3271 | 23 | 3296 | 1219 | 3237 |
| 53 | 2 | ordinary | 0.228098 | 3271 | 23 | 3295 | 1218 | 3236 |
| 53 | 3 | ordinary | 0.228177 | 3284 | 23 | 3296 | 1219 | 3237 |
| 54 | 0 | ordinary | 0.249853 | 3258 | 23 | 3295 | 1218 | 3236 |
| 54 | 1 | ordinary | 0.250963 | 3271 | 23 | 3296 | 1219 | 3237 |
| 54 | 2 | ordinary | 0.251142 | 3271 | 23 | 3295 | 1218 | 3236 |
| 54 | 3 | ordinary | 0.251152 | 3284 | 23 | 3296 | 1219 | 3237 |
| 55 | 0 | ordinary | 0.213151 | 3258 | 23 | 3295 | 1218 | 3236 |
| 55 | 1 | ordinary | 0.213194 | 3271 | 23 | 3296 | 1219 | 3237 |
| 55 | 2 | ordinary | 0.212908 | 3271 | 23 | 3295 | 1218 | 3236 |
| 55 | 3 | ordinary | 0.212860 | 3284 | 23 | 3296 | 1219 | 3237 |
| 56 | 0 | ordinary | 0.226933 | 3258 | 23 | 3295 | 1218 | 3236 |
| 56 | 1 | ordinary | 0.226856 | 3271 | 23 | 3296 | 1219 | 3237 |
| 56 | 2 | ordinary | 0.226923 | 3271 | 23 | 3295 | 1218 | 3236 |
| 56 | 3 | ordinary | 0.226919 | 3284 | 23 | 3296 | 1219 | 3237 |
| 57 | 0 | radiation | 1.436308 | 3966 | 2331 | 4766 | 2689 | 4707 |
| 57 | 1 | radiation | 1.437327 | 3979 | 2331 | 4767 | 2690 | 4708 |
| 57 | 2 | radiation | 1.437376 | 3979 | 2331 | 4766 | 2689 | 4707 |
| 57 | 3 | radiation | 1.437374 | 3992 | 2331 | 4767 | 2690 | 4708 |
| 58 | 0 | ordinary | 0.204966 | 3258 | 23 | 3295 | 1218 | 3236 |
| 58 | 1 | ordinary | 0.205987 | 3271 | 23 | 3296 | 1219 | 3237 |
| 58 | 2 | ordinary | 0.206108 | 3271 | 23 | 3295 | 1218 | 3236 |
| 58 | 3 | ordinary | 0.206109 | 3284 | 23 | 3296 | 1219 | 3237 |
| 59 | 0 | ordinary | 0.326691 | 3258 | 23 | 3295 | 1218 | 3236 |
| 59 | 1 | ordinary | 0.326909 | 3271 | 23 | 3296 | 1219 | 3237 |
| 59 | 2 | ordinary | 0.327026 | 3271 | 23 | 3295 | 1218 | 3236 |
| 59 | 3 | ordinary | 0.326998 | 3284 | 23 | 3296 | 1219 | 3237 |
| 60 | 0 | ordinary | 0.236505 | 3258 | 23 | 3295 | 1218 | 3236 |
| 60 | 1 | ordinary | 0.236528 | 3271 | 23 | 3296 | 1219 | 3237 |
| 60 | 2 | ordinary | 0.236385 | 3271 | 23 | 3295 | 1218 | 3236 |
| 60 | 3 | ordinary | 0.236383 | 3284 | 23 | 3296 | 1219 | 3237 |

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

Phase-15 outputs: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582618.desched1/5km/analysis/5km.summary.json`.

Idle attribution keeps phase-15 precedence: MPI > CUDA sync > CUDA launch > other CUDA > host. Host remainder includes untraced work; OpenACC/OSRT do not alter the unchanged analyzer budget. Missing trace tables mean unknown coverage, not proof of zero activity.

- Rank 0: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582618.desched1/5km/traces/rank0.sqlite`; range `solve_em_step`.
- Rank 1: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582618.desched1/5km/traces/rank1.sqlite`; range `solve_em_step`.
- Rank 2: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582618.desched1/5km/traces/rank2.sqlite`; range `solve_em_step`.
- Rank 3: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582618.desched1/5km/traces/rank3.sqlite`; range `solve_em_step`.

- Rank 0: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 1: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 2: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 3: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
