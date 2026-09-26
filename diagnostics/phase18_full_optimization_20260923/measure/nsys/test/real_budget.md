# phase15_fixture GPU idle budget

Inputs: 1 compute rank(s), 8 aligned recorded steps; model step = capture ordinal + 20.

Radiation rule: discard model steps 1–3 from both groups, compute the median wall time of the remaining steps, then classify a step as radiation when wall time **exceeds 2× the median**. This is a timing heuristic, not a physics flag.

Classification wall time: maximum recorded step wall over ranks; median=0.628123 s; threshold=1.256245 s.

Budget seconds are means over ranks and selected steps. Percent is 100 × mean seconds / mean traced step wall. GPU busy + the five idle components sum to 100%. Copy activity is a supplemental union already included in GPU busy; it is not separate additive engine occupancy.

Nsight instrumentation perturbs timing (project observations: 2.18×–9× inflation). Use these numbers for attribution/ranking, not clean-run absolute performance.

## Ordinary steps

7 steps: 21, 22, 23, 24, 26, 27, 28

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 0.606860 | 100.000 |
| gpu_busy | 0.236327 | 38.943 |
| copy activity (overlapping subtotal) | 0.045940 | 7.570 |
| idle_in_mpi | 0.157473 | 25.949 |
| idle_in_cuda_sync | 0.016193 | 2.668 |
| idle_in_cuda_launch | 0.013354 | 2.201 |
| idle_in_cuda_other | 0.009256 | 1.525 |
| idle_in_host | 0.174258 | 28.715 |

| Rank | Steps | Kernel launches/step | Explicit DtoH &lt;1024 B calls/step | CUDA sync calls/step | OpenACC waits/step | Sync operations/step (nested removed) |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 7 | 3199.000 | 10.000 | 6476.000 | 4488.000 | 6476.000 |

### Top 20 kernels by total time

Totals sum individual GPU durations over the selected steps and all ranks; concurrent kernels can overlap.

| Kernel | Total GPU seconds | Launches | Mean s / rank / step |
| --- | --- | --- | --- |
| module_bl_ysu_ysu_373_gpu | 0.151489 | 7 | 0.021641 |
| module_big_step_utilities_em_zero_tend_4678_gpu | 0.128420 | 700 | 0.018346 |
| f_pack_int_ikj_152_gpu | 0.112632 | 3864 | 0.016090 |
| mp_wsm6_mp_wsm6_run_593_gpu | 0.076923 | 7 | 0.010989 |
| mp_wsm6_slope_wsm6_1621_gpu | 0.052697 | 21 | 0.007528 |
| module_small_step_em_advance_mu_t_1181_gpu | 0.052114 | 70 | 0.007445 |
| module_bc_set_physical_bc3d_924_gpu | 0.049761 | 1057 | 0.007109 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 0.048747 | 7 | 0.006964 |
| module_big_step_utilities_em_curvature_4554_gpu | 0.043928 | 21 | 0.006275 |
| module_small_step_em_advance_w_1407_gpu | 0.043756 | 70 | 0.006251 |
| module_diagnostics_driver_update_phys_fields_1264_gpu | 0.037248 | 7 | 0.005321 |
| module_big_step_utilities_em_moist_physics_prep_em_5633_gpu | 0.027108 | 7 | 0.003873 |
| module_surface_driver_surface_driver_1521_gpu | 0.025858 | 7 | 0.003694 |
| module_mp_wsm6_wsm6_135_gpu | 0.024125 | 7 | 0.003446 |
| module_diffusion_em_cal_titau_12_21_5747_gpu | 0.020445 | 14 | 0.002921 |
| f_unpack_int_ikj_200_gpu | 0.018890 | 3864 | 0.002699 |
| mp_wsm6_mp_wsm6_run_661_gpu | 0.018883 | 7 | 0.002698 |
| module_bc_relax_bdytend_core_1421_gpu | 0.018083 | 546 | 0.002583 |
| module_small_step_em_advance_mu_t_1104_gpu | 0.016539 | 70 | 0.002363 |
| module_diffusion_em_cal_deform_and_div_141_gpu | 0.016118 | 7 | 0.002303 |

## Radiation steps

1 steps: 25

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 4.304244 | 100.000 |
| gpu_busy | 3.704099 | 86.057 |
| copy activity (overlapping subtotal) | 0.095491 | 2.219 |
| idle_in_mpi | 0.058844 | 1.367 |
| idle_in_cuda_sync | 0.025166 | 0.585 |
| idle_in_cuda_launch | 0.019913 | 0.463 |
| idle_in_cuda_other | 0.088865 | 2.065 |
| idle_in_host | 0.407357 | 9.464 |

| Rank | Steps | Kernel launches/step | Explicit DtoH &lt;1024 B calls/step | CUDA sync calls/step | OpenACC waits/step | Sync operations/step (nested removed) |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 1 | 4876.000 | 5883.000 | 9947.000 | 7959.000 | 9947.000 |

### Top 20 kernels by total time

Totals sum individual GPU durations over the selected steps and all ranks; concurrent kernels can overlap.

| Kernel | Total GPU seconds | Launches | Mean s / rank / step |
| --- | --- | --- | --- |
| rrtmg_sw_rad_rrtmg_sw_10727_gpu | 2.020332 | 32 | 2.020332 |
| rrtmg_lw_rad_rrtmg_lw_12690_gpu | 1.097385 | 16 | 1.097385 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2834_gpu | 0.056657 | 16 | 0.056657 |
| module_big_step_utilities_em_zero_tend_4678_gpu | 0.033681 | 100 | 0.033681 |
| rrtmg_sw_rad_rrtmg_sw_10699_gpu | 0.032893 | 32 | 0.032893 |
| rrtmg_lw_rad_rrtmg_lw_12639_gpu | 0.032741 | 16 | 0.032741 |
| rrtmg_sw_rad_rrtmg_sw_10638_gpu | 0.027401 | 32 | 0.027401 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_2300_gpu | 0.021582 | 32 | 0.021582 |
| module_bl_ysu_ysu_373_gpu | 0.020936 | 1 | 0.020936 |
| f_pack_int_ikj_152_gpu | 0.018598 | 552 | 0.018598 |
| module_ra_rrtmg_sw_rrtmg_swrad_12458_gpu | 0.014083 | 32 | 0.014083 |
| module_ra_rrtmg_lw_rrtmg_lwrad_14652_gpu | 0.013147 | 16 | 0.013147 |
| module_ra_rrtmg_lw_rrtmg_lwrad_13961_gpu | 0.013004 | 16 | 0.013004 |
| mp_wsm6_mp_wsm6_run_593_gpu | 0.011142 | 1 | 0.011142 |
| module_ra_rrtmg_sw_rrtmg_swrad_13038_gpu | 0.011096 | 32 | 0.011096 |
| rrtmg_lw_rad_rrtmg_lw_12579_gpu | 0.011080 | 16 | 0.011080 |
| module_radiation_driver_ozn_p_int_resident_4884_gpu | 0.010458 | 1 | 0.010458 |
| module_bc_set_physical_bc3d_924_gpu | 0.007674 | 151 | 0.007674 |
| module_small_step_em_advance_mu_t_1181_gpu | 0.007602 | 10 | 0.007602 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 0.007188 | 1 | 0.007188 |

## Top 20 kernels across all captured steps

All compute ranks, including the first three captured steps; initialization outside step ranges is excluded.

| Kernel | Total GPU seconds | Launches |
| --- | --- | --- |
| rrtmg_sw_rad_rrtmg_sw_10727_gpu | 2.020332 | 32 |
| rrtmg_lw_rad_rrtmg_lw_12690_gpu | 1.097385 | 16 |
| module_bl_ysu_ysu_373_gpu | 0.172425 | 8 |
| module_big_step_utilities_em_zero_tend_4678_gpu | 0.162101 | 800 |
| f_pack_int_ikj_152_gpu | 0.131229 | 4416 |
| mp_wsm6_mp_wsm6_run_593_gpu | 0.088065 | 8 |
| module_small_step_em_advance_mu_t_1181_gpu | 0.059716 | 80 |
| module_bc_set_physical_bc3d_924_gpu | 0.057436 | 1208 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2834_gpu | 0.056657 | 16 |
| mp_wsm6_slope_wsm6_1621_gpu | 0.056201 | 24 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | 0.055935 | 8 |
| module_big_step_utilities_em_curvature_4554_gpu | 0.050824 | 24 |
| module_small_step_em_advance_w_1407_gpu | 0.050231 | 80 |
| module_diagnostics_driver_update_phys_fields_1264_gpu | 0.042250 | 8 |
| rrtmg_sw_rad_rrtmg_sw_10699_gpu | 0.032893 | 32 |
| rrtmg_lw_rad_rrtmg_lw_12639_gpu | 0.032741 | 16 |
| module_big_step_utilities_em_moist_physics_prep_em_5633_gpu | 0.030996 | 8 |
| module_surface_driver_surface_driver_1521_gpu | 0.028022 | 8 |
| rrtmg_sw_rad_rrtmg_sw_10638_gpu | 0.027401 | 32 |
| module_mp_wsm6_wsm6_135_gpu | 0.026800 | 8 |

## Per-step counts

Counts belong to the half-open step containing event start. Scalar readbacks exclude UVM transfers and deduplicate explicit DtoH activities by process/correlation ID. CUDA sync includes Synchronize APIs; OpenACC waits use recorded wait event kinds/names. Raw columns can count nested observations; the final column removes intervals enclosed in another wait on the same thread.

| Step | Rank | Class | Traced wall s | Kernel launches | Scalar DtoH calls | CUDA sync calls | OpenACC waits | Sync operations |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 21 | 0 | ordinary | 0.548525 | 3199 | 10 | 6476 | 4488 | 6476 |
| 22 | 0 | ordinary | 0.647119 | 3199 | 10 | 6476 | 4488 | 6476 |
| 23 | 0 | ordinary | 0.511490 | 3199 | 10 | 6476 | 4488 | 6476 |
| 24 | 0 | ordinary | 0.714636 | 3199 | 10 | 6476 | 4488 | 6476 |
| 25 | 0 | radiation | 4.304244 | 4876 | 5883 | 9947 | 7959 | 9947 |
| 26 | 0 | ordinary | 0.609127 | 3199 | 10 | 6476 | 4488 | 6476 |
| 27 | 0 | ordinary | 0.535186 | 3199 | 10 | 6476 | 4488 | 6476 |
| 28 | 0 | ordinary | 0.681941 | 3199 | 10 | 6476 | 4488 | 6476 |

## Observed synchronization APIs (ordinary steps)

| Rank | Table/API | Raw calls | Calls / ordinary step |
| --- | --- | --- | --- |
| 0 | CUPTI_ACTIVITY_KIND_OPENACC_OTHER: Wait | 31416 | 4488.000 |
| 0 | CUPTI_ACTIVITY_KIND_RUNTIME: cuStreamSynchronize | 45332 | 6476.000 |

## Provenance and limitations

Phase-15 outputs: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/test/real_analysis/real_phase15.summary.json`.

Idle attribution keeps phase-15 precedence: MPI > CUDA sync > CUDA launch > other CUDA > host. Host remainder includes untraced work; OpenACC/OSRT do not alter the unchanged analyzer budget. Missing trace tables mean unknown coverage, not proof of zero activity.

- Rank 0: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase15_nsight_20260917/jobs/7517012.desched1/traces_g4_rad_uvm/rank0.sqlite`; range `solve_em_step`.

- Rank 0: Scalar copies: 0 explicit-copy rows without correlation IDs use activity starts; 0 batched rows excluded because per-call sizes are unknown.
