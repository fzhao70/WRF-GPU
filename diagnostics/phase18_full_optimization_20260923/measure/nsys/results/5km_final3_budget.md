# 5km GPU idle budget

Inputs: 4 compute rank(s), 60 aligned recorded steps; model step = capture ordinal + 0.

Radiation rule: discard model steps 1–3 from both groups, compute the median wall time of the remaining steps, then classify a step as radiation when wall time **exceeds 2× the median**. This is a timing heuristic, not a physics flag.

Classification wall time: WRF rank-0 main-step timing CSV; median=0.177870 s; threshold=0.355740 s.

Budget seconds are means over ranks and selected steps. Percent is 100 × mean seconds / mean traced step wall. GPU busy + the five idle components sum to 100%. Copy activity is a supplemental union already included in GPU busy; it is not separate additive engine occupancy.

Nsight instrumentation perturbs timing (project observations: 2.18×–9× inflation). Use these numbers for attribution/ranking, not clean-run absolute performance.

## Ordinary steps

51 steps: 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 42, 43, 44, 45, 46, 47, 48, 50, 51, 52, 53, 54, 55, 56, 58, 59, 60

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 0.186470 | 100.000 |
| gpu_busy | 0.059935 | 32.142 |
| copy activity (overlapping subtotal) | 0.008354 | 4.480 |
| idle_in_mpi | 0.074477 | 39.940 |
| idle_in_cuda_sync | 0.004536 | 2.433 |
| idle_in_cuda_launch | 0.012435 | 6.669 |
| idle_in_cuda_other | 0.001460 | 0.783 |
| idle_in_host | 0.033626 | 18.033 |

| Rank | Steps | Kernel launches/step | Explicit DtoH &lt;1024 B calls/step | CUDA sync calls/step | OpenACC waits/step | Sync operations/step (nested removed) |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 51 | 3296.078 | 25.647 | 3019.784 | 942.784 | 2960.784 |
| 1 | 51 | 3309.078 | 25.647 | 3019.784 | 942.784 | 2960.784 |
| 2 | 51 | 3309.078 | 25.647 | 3020.784 | 943.784 | 2961.784 |
| 3 | 51 | 3322.078 | 25.647 | 3020.784 | 943.784 | 2961.784 |

### Top 20 kernels by total time

Totals sum individual GPU durations over the selected steps and all ranks; concurrent kernels can overlap.

| Kernel | Total GPU seconds | Launches | Mean s / rank / step |
| --- | --- | --- | --- |
| module_bl_ysu_ysu_373_gpu | 1.041388 | 204 | 0.005105 |
| f_pack_int_ikj_152_gpu | 0.363528 | 112608 | 0.001782 |
| noahmpwrfmainmod_noahmpwrfmain_543_gpu | 0.351114 | 204 | 0.001721 |
| module_advect_em_advect_scalar_3526_gpu | 0.308733 | 3060 | 0.001513 |
| module_small_step_em_advance_mu_t_1122_gpu | 0.302760 | 2040 | 0.001484 |
| f_unpack_int_ikj_200_gpu | 0.290353 | 112608 | 0.001423 |
| module_advect_em_advect_scalar_4266_gpu | 0.268806 | 3060 | 0.001318 |
| rrtmg_sw_rad_rrtmg_sw_11628_gpu | 0.234508 | 64 | 0.001150 |
| noahmpgpudrivermod_noahmpgpuresettileaccumulators_2010_gpu | 0.229403 | 204 | 0.001125 |
| module_advect_em_advect_scalar_3393_gpu | 0.209792 | 3060 | 0.001028 |
| module_big_step_utilities_em_zero_tend_4711_gpu | 0.201477 | 20400 | 0.000988 |
| module_ieva_em_ww_split_302_gpu | 0.196215 | 4284 | 0.000962 |
| module_big_step_utilities_em_horizontal_pressure_gradient_2414_gpu | 0.184706 | 612 | 0.000905 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0.155807 | 1224 | 0.000764 |
| module_advect_em_advect_scalar_3457_gpu | 0.138420 | 3060 | 0.000679 |
| module_small_step_em_advance_w_1535_gpu | 0.136123 | 2040 | 0.000667 |
| f_pack_int_ijk_349_gpu | 0.110024 | 27336 | 0.000539 |
| module_small_step_em_advance_uv_944_gpu | 0.103022 | 2040 | 0.000505 |
| mp_wsm6_nislfv_rain_plm_1880_gpu | 0.102009 | 408 | 0.000500 |
| module_small_step_em_advance_uv_885_gpu | 0.095325 | 2040 | 0.000467 |

## Radiation steps

6 steps: 9, 17, 25, 41, 49, 57

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 0.383660 | 100.000 |
| gpu_busy | 0.227055 | 59.181 |
| copy activity (overlapping subtotal) | 0.009949 | 2.593 |
| idle_in_mpi | 0.073288 | 19.102 |
| idle_in_cuda_sync | 0.010131 | 2.641 |
| idle_in_cuda_launch | 0.016228 | 4.230 |
| idle_in_cuda_other | 0.005072 | 1.322 |
| idle_in_host | 0.051888 | 13.524 |

| Rank | Steps | Kernel launches/step | Explicit DtoH &lt;1024 B calls/step | CUDA sync calls/step | OpenACC waits/step | Sync operations/step (nested removed) |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 6 | 4200.000 | 158.000 | 4709.000 | 2632.000 | 4650.000 |
| 1 | 6 | 4213.000 | 158.000 | 4709.000 | 2632.000 | 4650.000 |
| 2 | 6 | 4213.000 | 158.000 | 4710.000 | 2633.000 | 4651.000 |
| 3 | 6 | 4226.000 | 158.000 | 4710.000 | 2633.000 | 4651.000 |

### Top 20 kernels by total time

Totals sum individual GPU durations over the selected steps and all ranks; concurrent kernels can overlap.

| Kernel | Total GPU seconds | Launches | Mean s / rank / step |
| --- | --- | --- | --- |
| rrtmg_sw_rad_rrtmg_sw_11628_gpu | 1.405934 | 384 | 0.058581 |
| rrtmg_lw_rad_rrtmg_lw_13184_gpu | 0.359524 | 384 | 0.014980 |
| rrtmg_sw_rad_rrtmg_sw_11475_gpu | 0.301188 | 24 | 0.012550 |
| rrtmg_lw_rad_rtrnmc_gpt_12243_gpu | 0.290262 | 384 | 0.012094 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2853_gpu | 0.215636 | 384 | 0.008985 |
| rrtmg_lw_rad_rrtmg_lw_13046_gpu | 0.170967 | 384 | 0.007124 |
| rrtmg_lw_rad_rrtmg_lw_13089_gpu | 0.140138 | 384 | 0.005839 |
| rrtmg_sw_rad_rrtmg_sw_11421_gpu | 0.135221 | 24 | 0.005634 |
| module_bl_ysu_ysu_373_gpu | 0.122580 | 24 | 0.005108 |
| rrtmg_lw_rad_rtrnmc_gpt_12427_gpu | 0.104514 | 384 | 0.004355 |
| rrtmg_sw_rad_rrtmg_sw_11601_gpu | 0.098356 | 24 | 0.004098 |
| rrtmg_lw_rad_rrtmg_lw_13163_gpu | 0.072306 | 384 | 0.003013 |
| rrtmg_sw_rad_rrtmg_sw_11648_gpu | 0.064486 | 384 | 0.002687 |
| rrtmg_sw_rad_rrtmg_sw_11378_gpu | 0.064103 | 24 | 0.002671 |
| module_ra_rrtmg_lw_rrtmg_lwrad_14889_gpu | 0.060211 | 384 | 0.002509 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_2315_gpu | 0.059676 | 24 | 0.002486 |
| rrtmg_sw_rad_rrtmg_sw_11345_gpu | 0.053018 | 24 | 0.002209 |
| rrtmg_lw_rad_rrtmg_lw_13014_gpu | 0.052233 | 384 | 0.002176 |
| noahmpwrfmainmod_noahmpwrfmain_543_gpu | 0.049346 | 24 | 0.002056 |
| rrtmg_lw_rad_rrtmg_lw_13028_gpu | 0.046013 | 384 | 0.001917 |

## Top 20 kernels across all captured steps

All compute ranks, including the first three captured steps; initialization outside step ranges is excluded.

| Kernel | Total GPU seconds | Launches |
| --- | --- | --- |
| rrtmg_sw_rad_rrtmg_sw_11628_gpu | 2.623706 | 512 |
| rrtmg_sw_rad_rrtmg_sw_11345_gpu | 2.615633 | 32 |
| rrtmg_sw_rad_rrtmg_sw_11475_gpu | 1.488826 | 32 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_2315_gpu | 1.468603 | 32 |
| module_bl_ysu_ysu_373_gpu | 1.422558 | 240 |
| module_big_step_utilities_em_zero_tend_4711_gpu | 0.522663 | 24000 |
| rrtmg_lw_rad_rrtmg_lw_13184_gpu | 0.517678 | 512 |
| rrtmg_lw_rad_rtrnmc_gpt_12243_gpu | 0.490834 | 512 |
| noahmpwrfmainmod_noahmpwrfmain_543_gpu | 0.484702 | 240 |
| f_pack_int_ikj_152_gpu | 0.460869 | 132480 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2853_gpu | 0.390681 | 512 |
| rrtmg_sw_rad_rrtmg_sw_11601_gpu | 0.385826 | 32 |
| module_advect_em_advect_scalar_3526_gpu | 0.363199 | 3600 |
| module_small_step_em_advance_mu_t_1122_gpu | 0.356329 | 2400 |
| f_unpack_int_ikj_200_gpu | 0.349745 | 132480 |
| module_advect_em_advect_scalar_4266_gpu | 0.316288 | 3600 |
| noahmpgpudrivermod_noahmpgpuresettileaccumulators_2010_gpu | 0.272104 | 240 |
| module_advect_em_advect_scalar_3393_gpu | 0.246911 | 3600 |
| module_ieva_em_ww_split_302_gpu | 0.236087 | 5040 |
| rrtmg_lw_rad_rrtmg_lw_13046_gpu | 0.230161 | 512 |

## Per-step counts

Counts belong to the half-open step containing event start. Scalar readbacks exclude UVM transfers and deduplicate explicit DtoH activities by process/correlation ID. CUDA sync includes Synchronize APIs; OpenACC waits use recorded wait event kinds/names. Raw columns can count nested observations; the final column removes intervals enclosed in another wait on the same thread.

| Step | Rank | Class | Traced wall s | Kernel launches | Scalar DtoH calls | CUDA sync calls | OpenACC waits | Sync operations |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 0 | warmup | 2.626235 | 4200 | 146 | 4731 | 2684 | 4672 |
| 1 | 1 | warmup | 2.626079 | 4213 | 146 | 4731 | 2684 | 4672 |
| 1 | 2 | warmup | 2.626072 | 4213 | 146 | 4732 | 2685 | 4673 |
| 1 | 3 | warmup | 2.626100 | 4226 | 146 | 4732 | 2685 | 4673 |
| 2 | 0 | warmup | 0.269771 | 3278 | 23 | 2986 | 909 | 2927 |
| 2 | 1 | warmup | 0.269692 | 3291 | 23 | 2986 | 909 | 2927 |
| 2 | 2 | warmup | 0.269495 | 3291 | 23 | 2987 | 910 | 2928 |
| 2 | 3 | warmup | 0.269504 | 3304 | 23 | 2987 | 910 | 2928 |
| 3 | 0 | warmup | 0.145505 | 3278 | 23 | 2986 | 909 | 2927 |
| 3 | 1 | warmup | 0.146678 | 3291 | 23 | 2986 | 909 | 2927 |
| 3 | 2 | warmup | 0.146868 | 3291 | 23 | 2987 | 910 | 2928 |
| 3 | 3 | warmup | 0.146840 | 3304 | 23 | 2987 | 910 | 2928 |
| 4 | 0 | ordinary | 0.219148 | 3278 | 23 | 2986 | 909 | 2927 |
| 4 | 1 | ordinary | 0.219442 | 3291 | 23 | 2986 | 909 | 2927 |
| 4 | 2 | ordinary | 0.219531 | 3291 | 23 | 2987 | 910 | 2928 |
| 4 | 3 | ordinary | 0.219604 | 3304 | 23 | 2987 | 910 | 2928 |
| 5 | 0 | ordinary | 0.152547 | 3278 | 23 | 2986 | 909 | 2927 |
| 5 | 1 | ordinary | 0.152674 | 3291 | 23 | 2986 | 909 | 2927 |
| 5 | 2 | ordinary | 0.152372 | 3291 | 23 | 2987 | 910 | 2928 |
| 5 | 3 | ordinary | 0.152396 | 3304 | 23 | 2987 | 910 | 2928 |
| 6 | 0 | ordinary | 0.130717 | 3278 | 23 | 2986 | 909 | 2927 |
| 6 | 1 | ordinary | 0.132157 | 3291 | 23 | 2986 | 909 | 2927 |
| 6 | 2 | ordinary | 0.132191 | 3291 | 23 | 2987 | 910 | 2928 |
| 6 | 3 | ordinary | 0.132130 | 3304 | 23 | 2987 | 910 | 2928 |
| 7 | 0 | ordinary | 0.266330 | 3278 | 23 | 2986 | 909 | 2927 |
| 7 | 1 | ordinary | 0.266535 | 3291 | 23 | 2986 | 909 | 2927 |
| 7 | 2 | ordinary | 0.266545 | 3291 | 23 | 2987 | 910 | 2928 |
| 7 | 3 | ordinary | 0.266516 | 3304 | 23 | 2987 | 910 | 2928 |
| 8 | 0 | ordinary | 0.238086 | 3278 | 23 | 2986 | 909 | 2927 |
| 8 | 1 | ordinary | 0.238137 | 3291 | 23 | 2986 | 909 | 2927 |
| 8 | 2 | ordinary | 0.237888 | 3291 | 23 | 2987 | 910 | 2928 |
| 8 | 3 | ordinary | 0.237984 | 3304 | 23 | 2987 | 910 | 2928 |
| 9 | 0 | radiation | 0.416926 | 4200 | 158 | 4709 | 2632 | 4650 |
| 9 | 1 | radiation | 0.418050 | 4213 | 158 | 4709 | 2632 | 4650 |
| 9 | 2 | radiation | 0.418131 | 4213 | 158 | 4710 | 2633 | 4651 |
| 9 | 3 | radiation | 0.418171 | 4226 | 158 | 4710 | 2633 | 4651 |
| 10 | 0 | ordinary | 0.170851 | 3278 | 23 | 2986 | 909 | 2927 |
| 10 | 1 | ordinary | 0.170934 | 3291 | 23 | 2986 | 909 | 2927 |
| 10 | 2 | ordinary | 0.171030 | 3291 | 23 | 2987 | 910 | 2928 |
| 10 | 3 | ordinary | 0.170980 | 3304 | 23 | 2987 | 910 | 2928 |
| 11 | 0 | ordinary | 0.168109 | 3278 | 23 | 2986 | 909 | 2927 |
| 11 | 1 | ordinary | 0.168245 | 3291 | 23 | 2986 | 909 | 2927 |
| 11 | 2 | ordinary | 0.168227 | 3291 | 23 | 2987 | 910 | 2928 |
| 11 | 3 | ordinary | 0.168125 | 3304 | 23 | 2987 | 910 | 2928 |
| 12 | 0 | ordinary | 0.241290 | 3278 | 23 | 2986 | 909 | 2927 |
| 12 | 1 | ordinary | 0.242149 | 3291 | 23 | 2986 | 909 | 2927 |
| 12 | 2 | ordinary | 0.242252 | 3291 | 23 | 2987 | 910 | 2928 |
| 12 | 3 | ordinary | 0.242253 | 3304 | 23 | 2987 | 910 | 2928 |
| 13 | 0 | ordinary | 0.147562 | 3278 | 23 | 2986 | 909 | 2927 |
| 13 | 1 | ordinary | 0.147571 | 3291 | 23 | 2986 | 909 | 2927 |
| 13 | 2 | ordinary | 0.147580 | 3291 | 23 | 2987 | 910 | 2928 |
| 13 | 3 | ordinary | 0.147612 | 3304 | 23 | 2987 | 910 | 2928 |
| 14 | 0 | ordinary | 0.170305 | 3278 | 23 | 2986 | 909 | 2927 |
| 14 | 1 | ordinary | 0.170344 | 3291 | 23 | 2986 | 909 | 2927 |
| 14 | 2 | ordinary | 0.170228 | 3291 | 23 | 2987 | 910 | 2928 |
| 14 | 3 | ordinary | 0.170202 | 3304 | 23 | 2987 | 910 | 2928 |
| 15 | 0 | ordinary | 0.197885 | 3278 | 23 | 2986 | 909 | 2927 |
| 15 | 1 | ordinary | 0.198743 | 3291 | 23 | 2986 | 909 | 2927 |
| 15 | 2 | ordinary | 0.198785 | 3291 | 23 | 2987 | 910 | 2928 |
| 15 | 3 | ordinary | 0.198860 | 3304 | 23 | 2987 | 910 | 2928 |
| 16 | 0 | ordinary | 0.148352 | 3278 | 23 | 2986 | 909 | 2927 |
| 16 | 1 | ordinary | 0.148359 | 3291 | 23 | 2986 | 909 | 2927 |
| 16 | 2 | ordinary | 0.148230 | 3291 | 23 | 2987 | 910 | 2928 |
| 16 | 3 | ordinary | 0.148341 | 3304 | 23 | 2987 | 910 | 2928 |
| 17 | 0 | radiation | 0.365880 | 4200 | 158 | 4709 | 2632 | 4650 |
| 17 | 1 | radiation | 0.366174 | 4213 | 158 | 4709 | 2632 | 4650 |
| 17 | 2 | radiation | 0.366152 | 4213 | 158 | 4710 | 2633 | 4651 |
| 17 | 3 | radiation | 0.366156 | 4226 | 158 | 4710 | 2633 | 4651 |
| 18 | 0 | ordinary | 0.201265 | 3278 | 23 | 2986 | 909 | 2927 |
| 18 | 1 | ordinary | 0.202007 | 3291 | 23 | 2986 | 909 | 2927 |
| 18 | 2 | ordinary | 0.202052 | 3291 | 23 | 2987 | 910 | 2928 |
| 18 | 3 | ordinary | 0.202051 | 3304 | 23 | 2987 | 910 | 2928 |
| 19 | 0 | ordinary | 0.173774 | 3278 | 23 | 2986 | 909 | 2927 |
| 19 | 1 | ordinary | 0.173729 | 3291 | 23 | 2986 | 909 | 2927 |
| 19 | 2 | ordinary | 0.173717 | 3291 | 23 | 2987 | 910 | 2928 |
| 19 | 3 | ordinary | 0.173723 | 3304 | 23 | 2987 | 910 | 2928 |
| 20 | 0 | ordinary | 0.145796 | 3278 | 23 | 2986 | 909 | 2927 |
| 20 | 1 | ordinary | 0.146922 | 3291 | 23 | 2986 | 909 | 2927 |
| 20 | 2 | ordinary | 0.146822 | 3291 | 23 | 2987 | 910 | 2928 |
| 20 | 3 | ordinary | 0.146835 | 3304 | 23 | 2987 | 910 | 2928 |
| 21 | 0 | ordinary | 0.177975 | 3278 | 23 | 2986 | 909 | 2927 |
| 21 | 1 | ordinary | 0.178041 | 3291 | 23 | 2986 | 909 | 2927 |
| 21 | 2 | ordinary | 0.178058 | 3291 | 23 | 2987 | 910 | 2928 |
| 21 | 3 | ordinary | 0.178065 | 3304 | 23 | 2987 | 910 | 2928 |
| 22 | 0 | ordinary | 0.174533 | 3278 | 23 | 2986 | 909 | 2927 |
| 22 | 1 | ordinary | 0.174479 | 3291 | 23 | 2986 | 909 | 2927 |
| 22 | 2 | ordinary | 0.174474 | 3291 | 23 | 2987 | 910 | 2928 |
| 22 | 3 | ordinary | 0.174514 | 3304 | 23 | 2987 | 910 | 2928 |
| 23 | 0 | ordinary | 0.143784 | 3278 | 23 | 2986 | 909 | 2927 |
| 23 | 1 | ordinary | 0.144818 | 3291 | 23 | 2986 | 909 | 2927 |
| 23 | 2 | ordinary | 0.144651 | 3291 | 23 | 2987 | 910 | 2928 |
| 23 | 3 | ordinary | 0.144526 | 3304 | 23 | 2987 | 910 | 2928 |
| 24 | 0 | ordinary | 0.215478 | 3278 | 23 | 2986 | 909 | 2927 |
| 24 | 1 | ordinary | 0.215656 | 3291 | 23 | 2986 | 909 | 2927 |
| 24 | 2 | ordinary | 0.215066 | 3291 | 23 | 2987 | 910 | 2928 |
| 24 | 3 | ordinary | 0.215185 | 3304 | 23 | 2987 | 910 | 2928 |
| 25 | 0 | radiation | 0.359236 | 4200 | 158 | 4709 | 2632 | 4650 |
| 25 | 1 | radiation | 0.359335 | 4213 | 158 | 4709 | 2632 | 4650 |
| 25 | 2 | radiation | 0.359842 | 4213 | 158 | 4710 | 2633 | 4651 |
| 25 | 3 | radiation | 0.359856 | 4226 | 158 | 4710 | 2633 | 4651 |
| 26 | 0 | ordinary | 0.174961 | 3278 | 23 | 2986 | 909 | 2927 |
| 26 | 1 | ordinary | 0.175656 | 3291 | 23 | 2986 | 909 | 2927 |
| 26 | 2 | ordinary | 0.175804 | 3291 | 23 | 2987 | 910 | 2928 |
| 26 | 3 | ordinary | 0.175810 | 3304 | 23 | 2987 | 910 | 2928 |
| 27 | 0 | ordinary | 0.149197 | 3278 | 23 | 2986 | 909 | 2927 |
| 27 | 1 | ordinary | 0.149341 | 3291 | 23 | 2986 | 909 | 2927 |
| 27 | 2 | ordinary | 0.149351 | 3291 | 23 | 2987 | 910 | 2928 |
| 27 | 3 | ordinary | 0.149363 | 3304 | 23 | 2987 | 910 | 2928 |
| 28 | 0 | ordinary | 0.168687 | 3278 | 23 | 2986 | 909 | 2927 |
| 28 | 1 | ordinary | 0.168621 | 3291 | 23 | 2986 | 909 | 2927 |
| 28 | 2 | ordinary | 0.168406 | 3291 | 23 | 2987 | 910 | 2928 |
| 28 | 3 | ordinary | 0.168399 | 3304 | 23 | 2987 | 910 | 2928 |
| 29 | 0 | ordinary | 0.194691 | 3278 | 23 | 2986 | 909 | 2927 |
| 29 | 1 | ordinary | 0.195545 | 3291 | 23 | 2986 | 909 | 2927 |
| 29 | 2 | ordinary | 0.195909 | 3291 | 23 | 2987 | 910 | 2928 |
| 29 | 3 | ordinary | 0.195913 | 3304 | 23 | 2987 | 910 | 2928 |
| 30 | 0 | ordinary | 0.149657 | 3278 | 23 | 2986 | 909 | 2927 |
| 30 | 1 | ordinary | 0.149621 | 3291 | 23 | 2986 | 909 | 2927 |
| 30 | 2 | ordinary | 0.149539 | 3291 | 23 | 2987 | 910 | 2928 |
| 30 | 3 | ordinary | 0.149504 | 3304 | 23 | 2987 | 910 | 2928 |
| 31 | 0 | ordinary | 0.168090 | 3278 | 23 | 2986 | 909 | 2927 |
| 31 | 1 | ordinary | 0.168104 | 3291 | 23 | 2986 | 909 | 2927 |
| 31 | 2 | ordinary | 0.167972 | 3291 | 23 | 2987 | 910 | 2928 |
| 31 | 3 | ordinary | 0.167973 | 3304 | 23 | 2987 | 910 | 2928 |
| 32 | 0 | ordinary | 0.240412 | 3278 | 23 | 2986 | 909 | 2927 |
| 32 | 1 | ordinary | 0.241258 | 3291 | 23 | 2986 | 909 | 2927 |
| 32 | 2 | ordinary | 0.241126 | 3291 | 23 | 2987 | 910 | 2928 |
| 32 | 3 | ordinary | 0.241183 | 3304 | 23 | 2987 | 910 | 2928 |
| 33 | 0 | ordinary | 0.352509 | 4200 | 158 | 4709 | 2632 | 4650 |
| 33 | 1 | ordinary | 0.352529 | 4213 | 158 | 4709 | 2632 | 4650 |
| 33 | 2 | ordinary | 0.352339 | 4213 | 158 | 4710 | 2633 | 4651 |
| 33 | 3 | ordinary | 0.352373 | 4226 | 158 | 4710 | 2633 | 4651 |
| 34 | 0 | ordinary | 0.181111 | 3278 | 23 | 2986 | 909 | 2927 |
| 34 | 1 | ordinary | 0.182051 | 3291 | 23 | 2986 | 909 | 2927 |
| 34 | 2 | ordinary | 0.186190 | 3291 | 23 | 2987 | 910 | 2928 |
| 34 | 3 | ordinary | 0.182367 | 3304 | 23 | 2987 | 910 | 2928 |
| 35 | 0 | ordinary | 0.177611 | 3278 | 23 | 2986 | 909 | 2927 |
| 35 | 1 | ordinary | 0.177850 | 3291 | 23 | 2986 | 909 | 2927 |
| 35 | 2 | ordinary | 0.173809 | 3291 | 23 | 2987 | 910 | 2928 |
| 35 | 3 | ordinary | 0.177575 | 3304 | 23 | 2987 | 910 | 2928 |
| 36 | 0 | ordinary | 0.143560 | 3278 | 23 | 2986 | 909 | 2927 |
| 36 | 1 | ordinary | 0.143531 | 3291 | 23 | 2986 | 909 | 2927 |
| 36 | 2 | ordinary | 0.143811 | 3291 | 23 | 2987 | 910 | 2928 |
| 36 | 3 | ordinary | 0.143712 | 3304 | 23 | 2987 | 910 | 2928 |
| 37 | 0 | ordinary | 0.204094 | 3278 | 23 | 2986 | 909 | 2927 |
| 37 | 1 | ordinary | 0.204970 | 3291 | 23 | 2986 | 909 | 2927 |
| 37 | 2 | ordinary | 0.163188 | 3291 | 23 | 2987 | 910 | 2928 |
| 37 | 3 | ordinary | 0.163306 | 3304 | 23 | 2987 | 910 | 2928 |
| 38 | 0 | ordinary | 0.163367 | 3278 | 23 | 2986 | 909 | 2927 |
| 38 | 1 | ordinary | 0.163372 | 3291 | 23 | 2986 | 909 | 2927 |
| 38 | 2 | ordinary | 0.205066 | 3291 | 23 | 2987 | 910 | 2928 |
| 38 | 3 | ordinary | 0.205068 | 3304 | 23 | 2987 | 910 | 2928 |
| 39 | 0 | ordinary | 0.167374 | 3278 | 23 | 2986 | 909 | 2927 |
| 39 | 1 | ordinary | 0.167264 | 3291 | 23 | 2986 | 909 | 2927 |
| 39 | 2 | ordinary | 0.167068 | 3291 | 23 | 2987 | 910 | 2928 |
| 39 | 3 | ordinary | 0.167066 | 3304 | 23 | 2987 | 910 | 2928 |
| 40 | 0 | ordinary | 0.237452 | 3278 | 23 | 2986 | 909 | 2927 |
| 40 | 1 | ordinary | 0.238358 | 3291 | 23 | 2986 | 909 | 2927 |
| 40 | 2 | ordinary | 0.238549 | 3291 | 23 | 2987 | 910 | 2928 |
| 40 | 3 | ordinary | 0.238550 | 3304 | 23 | 2987 | 910 | 2928 |
| 41 | 0 | radiation | 0.375792 | 4200 | 158 | 4709 | 2632 | 4650 |
| 41 | 1 | radiation | 0.375820 | 4213 | 158 | 4709 | 2632 | 4650 |
| 41 | 2 | radiation | 0.375652 | 4213 | 158 | 4710 | 2633 | 4651 |
| 41 | 3 | radiation | 0.375654 | 4226 | 158 | 4710 | 2633 | 4651 |
| 42 | 0 | ordinary | 0.140281 | 3278 | 23 | 2986 | 909 | 2927 |
| 42 | 1 | ordinary | 0.141135 | 3291 | 23 | 2986 | 909 | 2927 |
| 42 | 2 | ordinary | 0.141191 | 3291 | 23 | 2987 | 910 | 2928 |
| 42 | 3 | ordinary | 0.141225 | 3304 | 23 | 2987 | 910 | 2928 |
| 43 | 0 | ordinary | 0.242634 | 3278 | 23 | 2986 | 909 | 2927 |
| 43 | 1 | ordinary | 0.242736 | 3291 | 23 | 2986 | 909 | 2927 |
| 43 | 2 | ordinary | 0.242665 | 3291 | 23 | 2987 | 910 | 2928 |
| 43 | 3 | ordinary | 0.242555 | 3304 | 23 | 2987 | 910 | 2928 |
| 44 | 0 | ordinary | 0.172276 | 3278 | 23 | 2986 | 909 | 2927 |
| 44 | 1 | ordinary | 0.172315 | 3291 | 23 | 2986 | 909 | 2927 |
| 44 | 2 | ordinary | 0.172512 | 3291 | 23 | 2987 | 910 | 2928 |
| 44 | 3 | ordinary | 0.172571 | 3304 | 23 | 2987 | 910 | 2928 |
| 45 | 0 | ordinary | 0.155194 | 3278 | 23 | 2986 | 909 | 2927 |
| 45 | 1 | ordinary | 0.156350 | 3291 | 23 | 2986 | 909 | 2927 |
| 45 | 2 | ordinary | 0.156346 | 3291 | 23 | 2987 | 910 | 2928 |
| 45 | 3 | ordinary | 0.156390 | 3304 | 23 | 2987 | 910 | 2928 |
| 46 | 0 | ordinary | 0.220605 | 3278 | 23 | 2986 | 909 | 2927 |
| 46 | 1 | ordinary | 0.220713 | 3291 | 23 | 2986 | 909 | 2927 |
| 46 | 2 | ordinary | 0.220663 | 3291 | 23 | 2987 | 910 | 2928 |
| 46 | 3 | ordinary | 0.220564 | 3304 | 23 | 2987 | 910 | 2928 |
| 47 | 0 | ordinary | 0.171656 | 3278 | 23 | 2986 | 909 | 2927 |
| 47 | 1 | ordinary | 0.171727 | 3291 | 23 | 2986 | 909 | 2927 |
| 47 | 2 | ordinary | 0.171873 | 3291 | 23 | 2987 | 910 | 2928 |
| 47 | 3 | ordinary | 0.171884 | 3304 | 23 | 2987 | 910 | 2928 |
| 48 | 0 | ordinary | 0.139483 | 3278 | 23 | 2986 | 909 | 2927 |
| 48 | 1 | ordinary | 0.140540 | 3291 | 23 | 2986 | 909 | 2927 |
| 48 | 2 | ordinary | 0.140474 | 3291 | 23 | 2987 | 910 | 2928 |
| 48 | 3 | ordinary | 0.140517 | 3304 | 23 | 2987 | 910 | 2928 |
| 49 | 0 | radiation | 0.413178 | 4200 | 158 | 4709 | 2632 | 4650 |
| 49 | 1 | radiation | 0.413317 | 4213 | 158 | 4709 | 2632 | 4650 |
| 49 | 2 | radiation | 0.413591 | 4213 | 158 | 4710 | 2633 | 4651 |
| 49 | 3 | radiation | 0.413457 | 4226 | 158 | 4710 | 2633 | 4651 |
| 50 | 0 | ordinary | 0.179862 | 3278 | 23 | 2986 | 909 | 2927 |
| 50 | 1 | ordinary | 0.179917 | 3291 | 23 | 2986 | 909 | 2927 |
| 50 | 2 | ordinary | 0.179711 | 3291 | 23 | 2987 | 910 | 2928 |
| 50 | 3 | ordinary | 0.179818 | 3304 | 23 | 2987 | 910 | 2928 |
| 51 | 0 | ordinary | 0.191260 | 3278 | 23 | 2986 | 909 | 2927 |
| 51 | 1 | ordinary | 0.192173 | 3291 | 23 | 2986 | 909 | 2927 |
| 51 | 2 | ordinary | 0.192077 | 3291 | 23 | 2987 | 910 | 2928 |
| 51 | 3 | ordinary | 0.192110 | 3304 | 23 | 2987 | 910 | 2928 |
| 52 | 0 | ordinary | 0.149075 | 3278 | 23 | 2986 | 909 | 2927 |
| 52 | 1 | ordinary | 0.149190 | 3291 | 23 | 2986 | 909 | 2927 |
| 52 | 2 | ordinary | 0.149320 | 3291 | 23 | 2987 | 910 | 2928 |
| 52 | 3 | ordinary | 0.149265 | 3304 | 23 | 2987 | 910 | 2928 |
| 53 | 0 | ordinary | 0.167757 | 3278 | 23 | 2986 | 909 | 2927 |
| 53 | 1 | ordinary | 0.167791 | 3291 | 23 | 2986 | 909 | 2927 |
| 53 | 2 | ordinary | 0.167695 | 3291 | 23 | 2987 | 910 | 2928 |
| 53 | 3 | ordinary | 0.167590 | 3304 | 23 | 2987 | 910 | 2928 |
| 54 | 0 | ordinary | 0.245726 | 3278 | 23 | 2986 | 909 | 2927 |
| 54 | 1 | ordinary | 0.246567 | 3291 | 23 | 2986 | 909 | 2927 |
| 54 | 2 | ordinary | 0.246819 | 3291 | 23 | 2987 | 910 | 2928 |
| 54 | 3 | ordinary | 0.246822 | 3304 | 23 | 2987 | 910 | 2928 |
| 55 | 0 | ordinary | 0.151095 | 3278 | 23 | 2986 | 909 | 2927 |
| 55 | 1 | ordinary | 0.151248 | 3291 | 23 | 2986 | 909 | 2927 |
| 55 | 2 | ordinary | 0.151142 | 3291 | 23 | 2987 | 910 | 2928 |
| 55 | 3 | ordinary | 0.151116 | 3304 | 23 | 2987 | 910 | 2928 |
| 56 | 0 | ordinary | 0.196735 | 3278 | 23 | 2986 | 909 | 2927 |
| 56 | 1 | ordinary | 0.196684 | 3291 | 23 | 2986 | 909 | 2927 |
| 56 | 2 | ordinary | 0.196759 | 3291 | 23 | 2987 | 910 | 2928 |
| 56 | 3 | ordinary | 0.196857 | 3304 | 23 | 2987 | 910 | 2928 |
| 57 | 0 | radiation | 0.368705 | 4200 | 158 | 4709 | 2632 | 4650 |
| 57 | 1 | radiation | 0.369482 | 4213 | 158 | 4709 | 2632 | 4650 |
| 57 | 2 | radiation | 0.369663 | 4213 | 158 | 4710 | 2633 | 4651 |
| 57 | 3 | radiation | 0.369632 | 4226 | 158 | 4710 | 2633 | 4651 |
| 58 | 0 | ordinary | 0.184901 | 3278 | 23 | 2986 | 909 | 2927 |
| 58 | 1 | ordinary | 0.184934 | 3291 | 23 | 2986 | 909 | 2927 |
| 58 | 2 | ordinary | 0.184770 | 3291 | 23 | 2987 | 910 | 2928 |
| 58 | 3 | ordinary | 0.184875 | 3304 | 23 | 2987 | 910 | 2928 |
| 59 | 0 | ordinary | 0.151517 | 3278 | 23 | 2986 | 909 | 2927 |
| 59 | 1 | ordinary | 0.152234 | 3291 | 23 | 2986 | 909 | 2927 |
| 59 | 2 | ordinary | 0.152047 | 3291 | 23 | 2987 | 910 | 2928 |
| 59 | 3 | ordinary | 0.152065 | 3304 | 23 | 2987 | 910 | 2928 |
| 60 | 0 | ordinary | 0.279979 | 3278 | 23 | 2986 | 909 | 2927 |
| 60 | 1 | ordinary | 0.280205 | 3291 | 23 | 2986 | 909 | 2927 |
| 60 | 2 | ordinary | 0.279892 | 3291 | 23 | 2987 | 910 | 2928 |
| 60 | 3 | ordinary | 0.279789 | 3304 | 23 | 2987 | 910 | 2928 |

## Observed synchronization APIs (ordinary steps)

| Rank | Table/API | Raw calls | Calls / ordinary step |
| --- | --- | --- | --- |
| 0 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 48082 | 942.784 |
| 0 | CUPTI_ACTIVITY_KIND_RUNTIME: cuEventSynchronize | 3009 | 59.000 |
| 0 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 151000 | 2960.784 |
| 1 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 48082 | 942.784 |
| 1 | CUPTI_ACTIVITY_KIND_RUNTIME: cuEventSynchronize | 3009 | 59.000 |
| 1 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 151000 | 2960.784 |
| 2 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 48133 | 943.784 |
| 2 | CUPTI_ACTIVITY_KIND_RUNTIME: cuEventSynchronize | 3009 | 59.000 |
| 2 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 151051 | 2961.784 |
| 3 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 48133 | 943.784 |
| 3 | CUPTI_ACTIVITY_KIND_RUNTIME: cuEventSynchronize | 3009 | 59.000 |
| 3 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 151051 | 2961.784 |

## Provenance and limitations

Phase-15 outputs: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7622045.desched1/5km/analysis/5km.summary.json`.

Idle attribution keeps phase-15 precedence: MPI > CUDA sync > CUDA launch > other CUDA > host. Host remainder includes untraced work; OpenACC/OSRT do not alter the unchanged analyzer budget. Missing trace tables mean unknown coverage, not proof of zero activity.

- Rank 0: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7622045.desched1/5km/traces/rank0.sqlite`; range `solve_em_step`.
- Rank 1: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7622045.desched1/5km/traces/rank1.sqlite`; range `solve_em_step`.
- Rank 2: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7622045.desched1/5km/traces/rank2.sqlite`; range `solve_em_step`.
- Rank 3: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7622045.desched1/5km/traces/rank3.sqlite`; range `solve_em_step`.

- Rank 0: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 1: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 2: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
- Rank 3: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
