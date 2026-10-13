
### ordinary steps

| # | routine / location | CONUS faults/step | CONUS idle ms/step (no-MPI gaps) | ocean faults/step | ocean idle ms/step |
|---|---|---:|---:|---:|---:|
| 1 | `module_surface_driver_surface_driver_ @ phys/module_surface_driver.f90:3771` | 16.00 | 1.77 | 18.00 | 2.13 |
| 2 | `libnvc.so:__c_mcopy4_avx2 [after bl_ysu_bl_ysu_gpu_staged_3140_gpu / before f_pack_fused_int_27_gpu]` | 6.25 | 0.65 | 6.86 | 0.65 |
| 3 | `solve_em_ @ dyn_em/solve_em.f90:1172` | 5.02 | 0.07 | 3.00 | 0.01 |
| 4 | `noahmpdrivermainmod_noahmpdriverprepareocean_ @ phys/noahmp/drivers/wrf/NoahmpDriverMainMod.tmp.f90:176` | 5.00 | 0.53 | 5.38 | 1.22 |
| 5 | `libnvc.so:__c_mset4_avx [after module_diffusion_em_compute_diff_metrics_7820_gpu / before module_diffusion_em_compute_diff_metrics_7940_gpu]` | 3.62 | 0.12 | 2.98 | 0.11 |
| 6 | `libnvc.so:__c_mset4_avx [after module_diffusion_em_compute_diff_metrics_7834_gpu / before module_diffusion_em_compute_diff_metrics_7940_gpu]` | 2.25 | 0.05 | 0.57 | 0.02 |
| 7 | `libnvc.so:__c_mcopy4_avx2 [after module_big_step_utilities_em_rhs_ph_2071_gpu / before module_big_step_utilities_em_horizontal_pressure_gradient_2433_gpu]` | 2.25 | 0.00 | 2.49 | 0.00 |
| 8 | `libnvc.so:__c_mset4_avx [after module_diffusion_em_compute_diff_metrics_7843_gpu / before module_diffusion_em_compute_diff_metrics_7940_gpu]` | 2.14 | 0.05 | 1.87 | 0.06 |
| 9 | `module_big_step_utilities_em_phy_prep_part2_ @ dyn_em/module_big_step_utilities_em.f90:5265` | 2.12 | 0.17 | 1.99 | 0.16 |
| 10 | `module_big_step_utilities_em_phy_prep_ @ dyn_em/module_big_step_utilities_em.f90:4978` | 1.92 | 0.12 | 1.92 | 0.14 |
| 11 | `libc.so.6:__memcpy_avx_unaligned_erms [after noahmpgpudrivermod_noahmpbuildcolumnlist_1901_gpu__red / before noahmpgpudrivermod_noahmpgpurun_2054_gpu]` | 1.84 | 0.18 | 0 | 0 |
| 12 | `module_big_step_utilities_em_w_damp_ @ dyn_em/module_big_step_utilities_em.f90:2771` | 1.39 | 0.00 | 0.02 | 0.00 |

### radiation steps

| # | routine / location | CONUS faults/step | CONUS idle ms/step (no-MPI gaps) | ocean faults/step | ocean idle ms/step |
|---|---|---:|---:|---:|---:|
| 1 | `libnvc.so:__c_mcopy4_avx2 [after module_big_step_utilities_em_phy_prep_5140_gpu / before module_radiation_driver_cal_cldfra1_3748_gpu]` | 148.00 | 35.18 | 0 | 0 |
| 2 | `libnvc.so:__c_mcopy4_avx2 [after module_ra_rrtmg_sw_rrtmg_swrad_14120_gpu / before module_surface_driver_surface_driver_1552_gpu]` | 148.00 | 31.63 | 0 | 0 |
| 3 | `libnvc.so:__c_mcopy4_avx2 [after module_ra_rrtmg_lw_rrtmg_lwrad_15364_gpu / before module_ra_rrtmg_sw_rrtmg_swrad_13448_gpu]` | 75.50 | 14.18 | 0 | 0 |
| 4 | `module_radiation_driver_ozn_p_int_ @ phys/module_radiation_driver.f90:4972` | 74.50 | 23.81 | 0 | 0 |
| 5 | `module_radiation_driver_radiation_driver_ @ phys/module_radiation_driver.f90:3149` | 70.25 | 15.02 | 0 | 0 |
| 6 | `libnvc.so:__c_mcopy4_avx2 [after module_radiation_driver_cal_cldfra1_3748_gpu / before module_ra_rrtmg_lw_rrtmg_lwrad_14411_gpu]` | 70.12 | 22.42 | 0 | 0 |
| 7 | `module_radiation_driver_radiation_driver_ @ phys/module_radiation_driver.f90:1874` | 66.50 | 21.25 | 0 | 0 |
| 8 | `module_radiation_driver_radiation_driver_ @ phys/module_radiation_driver.f90:1869` | 39.50 | 12.63 | 0 | 0 |
| 9 | `module_radiation_driver_radiation_driver_ @ phys/module_radiation_driver.f90:1871` | 39.05 | 12.49 | 0 | 0 |
| 10 | `module_surface_driver_surface_driver_ @ phys/module_surface_driver.f90:3771` | 16.00 | 1.77 | 18.00 | 2.07 |
| 11 | `module_radiation_driver_calc_coszen_ @ phys/module_radiation_driver.f90:3420` | 11.75 | 2.77 | 1.00 | 0.41 |
| 12 | `module_radiation_driver_radiation_driver_ @ phys/module_radiation_driver.f90:1861` | 11.03 | 3.52 | 0 | 0 |

### long steps

| # | routine / location | CONUS faults/step | CONUS idle ms/step (no-MPI gaps) | ocean faults/step | ocean idle ms/step |
|---|---|---:|---:|---:|---:|
| 1 | `libnvc.so:__c_mcopy4_avx2 [after f_pack_fused_int_27_gpu / before module_big_step_utilities_em_initialize_moist_old_6836_gpu]` | 2014.62 | 0.00 | 2665.00 | 0.00 |
| 2 | `output_wrf_ @ share/output_wrf.f90:1071` | 34.75 | 0.00 | 28.88 | 0.00 |
| 3 | `module_surface_driver_surface_driver_ @ phys/module_surface_driver.f90:3771` | 16.00 | 1.92 | 18.00 | 2.76 |
| 4 | `libnvc.so:__c_mcopy4_avx2 [after bl_ysu_bl_ysu_gpu_staged_3140_gpu / before f_pack_fused_int_27_gpu]` | 6.25 | 0.63 | 7.00 | 0.75 |
| 5 | `solve_em_ @ dyn_em/solve_em.f90:1172` | 5.12 | 0.06 | 3.00 | 0.00 |
| 6 | `noahmpdrivermainmod_noahmpdriverprepareocean_ @ phys/noahmp/drivers/wrf/NoahmpDriverMainMod.tmp.f90:176` | 5.00 | 1.03 | 5.38 | 2.69 |
| 7 | `libnvc.so:__c_mset4_avx [after module_diffusion_em_compute_diff_metrics_7820_gpu / before module_diffusion_em_compute_diff_metrics_7940_gpu]` | 3.38 | 0.11 | 1.00 | 0.05 |
| 8 | `output_wrf_ @ share/output_wrf.f90:1072` | 3.00 | 0.00 | 0 | 0 |
| 9 | `libnvc.so:__c_mset4_avx [after module_diffusion_em_compute_diff_metrics_7843_gpu / before module_diffusion_em_compute_diff_metrics_7940_gpu]` | 2.38 | 0.05 | 0.50 | 0.02 |
| 10 | `libnvc.so:__c_mset4_avx [after module_diffusion_em_compute_diff_metrics_7834_gpu / before module_diffusion_em_compute_diff_metrics_7940_gpu]` | 2.38 | 0.04 | 0.38 | 0.02 |
| 11 | `libnvc.so:__c_mcopy4_avx2 [after module_big_step_utilities_em_rhs_ph_2071_gpu / before module_big_step_utilities_em_horizontal_pressure_gradient_2433_gpu]` | 2.25 | 0.00 | 2.50 | 0.00 |
| 12 | `module_big_step_utilities_em_phy_prep_part2_ @ dyn_em/module_big_step_utilities_em.f90:5265` | 2.12 | 0.17 | 2.00 | 0.16 |
