# Historical phase-15 UVM fixture: capture ordinals 1-8 (model steps 21-28)

Nsight instrumentation inflates project timings by 2.18×–9×. Use this trace for ranking/attribution, not absolute clean-run performance or a quantitative reproduction of 1.46→2.3 s.

Ranges: `solve_em_step`; step labels are chronological complete capture ordinals. This is a partial historical fixture; labels are NOT cold-start model steps. Comparison uses steps [1, 2, 3] versus [5, 6, 7, 8]; step 4 is omitted from the comparison. Radiation is retained in the requested windows and can affect these rankings.

Wall is each rank’s traced range duration. Kernel time sums clipped individual GPU durations (overlap can exceed wall); launches and UVM bytes/counts belong to the step containing event start. Migration counts count Nsight UVM memcpy records. GPU faults sum numberOfPageFaults; CPU faults use explicit counts if available, otherwise one per event. Missing measurements are N/A.

| Step | Rank | Wall s | Sum kernel s | Launches | UVM HtoD B | HtoD count | UVM DtoH B | DtoH count | GPU page faults | CPU page faults |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 0 | 0.548525 | 0.221433 | 3199 | 263757824 | 7263 | 259710976 | 2376 | 9768 | 943 |
| 2 | 0 | 0.647119 | 0.207450 | 3199 | 269422592 | 7511 | 258342912 | 2363 | 9281 | 946 |
| 3 | 0 | 0.511490 | 0.217823 | 3199 | 262135808 | 7354 | 260411392 | 2348 | 11669 | 935 |
| 4 | 0 | 0.714636 | 0.208216 | 3199 | 268468224 | 7374 | 259125248 | 2367 | 11974 | 948 |
| 5 | 0 | 4.304244 | 3.650416 | 4876 | 484741120 | 11979 | 478334976 | 7156 | 30643 | 3217 |
| 6 | 0 | 0.609127 | 0.218395 | 3199 | 260571136 | 7318 | 261353472 | 2353 | 12594 | 934 |
| 7 | 0 | 0.535186 | 0.212034 | 3199 | 242368512 | 6874 | 255143936 | 2279 | 11904 | 924 |
| 8 | 0 | 0.681941 | 0.221865 | 3199 | 265420800 | 7564 | 259006464 | 2355 | 14278 | 934 |

## Top 20 kernels by increase in seconds per rank per step

Zero contributions from a kernel absent in a measured step are included. Ratio is late/early; `new` means a zero early baseline. Signed deltas are retained even if fewer than 20 kernels grow.

| Kernel | Steps 1–3 mean s | Steps 5–12 mean s | Increase s | Ratio |
| --- | --- | --- | --- | --- |
| rrtmg_sw_rad_rrtmg_sw_10727_gpu | 0.000000 | 0.505083 | 0.505083 | new |
| rrtmg_lw_rad_rrtmg_lw_12690_gpu | 0.000000 | 0.274346 | 0.274346 | new |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2834_gpu | 0.000000 | 0.014164 | 0.014164 | new |
| rrtmg_sw_rad_rrtmg_sw_10699_gpu | 0.000000 | 0.008223 | 0.008223 | new |
| rrtmg_lw_rad_rrtmg_lw_12639_gpu | 0.000000 | 0.008185 | 0.008185 | new |
| rrtmg_sw_rad_rrtmg_sw_10638_gpu | 0.000000 | 0.006850 | 0.006850 | new |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_2300_gpu | 0.000000 | 0.005395 | 0.005395 | new |
| module_ra_rrtmg_sw_rrtmg_swrad_12458_gpu | 0.000000 | 0.003521 | 0.003521 | new |
| module_ra_rrtmg_lw_rrtmg_lwrad_14652_gpu | 0.000000 | 0.003287 | 0.003287 | new |
| module_ra_rrtmg_lw_rrtmg_lwrad_13961_gpu | 0.000000 | 0.003251 | 0.003251 | new |
| module_ra_rrtmg_sw_rrtmg_swrad_13038_gpu | 0.000000 | 0.002774 | 0.002774 | new |
| rrtmg_lw_rad_rrtmg_lw_12579_gpu | 0.000000 | 0.002770 | 0.002770 | new |
| module_radiation_driver_ozn_p_int_resident_4884_gpu | 0.000000 | 0.002615 | 0.002615 | new |
| module_ra_rrtmg_lw_rrtmg_lwrad_14471_gpu | 0.000000 | 0.001637 | 0.001637 | new |
| rrtmg_sw_rad_rrtmg_sw_10681_gpu | 0.000000 | 0.001462 | 0.001462 | new |
| rrtmg_lw_rad_rrtmg_lw_12626_gpu | 0.000000 | 0.001458 | 0.001458 | new |
| module_radiation_driver_radiation_driver_1707_gpu | 0.000000 | 0.001350 | 0.001350 | new |
| module_ra_rrtmg_sw_rrtmg_swrad_12606_gpu | 0.000000 | 0.001279 | 0.001279 | new |
| module_big_step_utilities_em_zero_tend_4678_gpu | 0.022389 | 0.023488 | 0.001099 | 1.049 |
| f_pack_int_ikj_152_gpu | 0.016314 | 0.017318 | 0.001004 | 1.062 |

## Top 20 source locations/kernels by late-window UVM migration

Each transfer is assigned once: DtoH first uses a preceding CPU fault in the same step/process whose address lies inside the migrated range; otherwise a unique active kernel, then the innermost OpenACC source range, then unattributed. These associations are not causal proofs. No address map from another rank/process is used. Unknown/concurrent associations remain visible. Bytes are actual migration records, not page-fault counts converted into bytes.

| Location/kernel | Association | Early total B | Late total B | Early B/rank/step | Late B/rank/step | Increase B/rank/step | Ratio | Early HtoD/DtoH B | Late HtoD/DtoH B |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| &lt;unattributed migration&gt; | unattributed | 645709824 | 1080627200 | 215236608.0 | 270156800.0 | 54920192.0 | 1.255 | 81920/645627904 | 77824/1080549376 |
| module_bl_ysu_ysu_373_gpu | kernel at migration start (temporal) | 164429824 | 217710592 | 54809941.3 | 54427648.0 | -382293.3 | 0.993 | 164429824/0 | 217710592/0 |
| f_pack_int_ikj_152_gpu | kernel at migration start (temporal) | 109314048 | 136167424 | 36438016.0 | 34041856.0 | -2396160.0 | 0.934 | 109314048/0 | 136167424/0 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | kernel at migration start (temporal) | 98000896 | 131956736 | 32666965.3 | 32989184.0 | 322218.7 | 1.010 | 98000896/0 | 131956736/0 |
| module_bc_set_physical_bc3d_924_gpu | kernel at migration start (temporal) | 82968576 | 110624768 | 27656192.0 | 27656192.0 | 0.0 | 1.000 | 82968576/0 | 110624768/0 |
| NoahmpGpuDriverMod.tmp.f90:2121 (noahmpgpuinputsectiontohost) | innermost OpenACC source (temporal) | 66686976 | 89006080 | 22228992.0 | 22251520.0 | 22528.0 | 1.001 | 0/66686976 | 0/89006080 |
| module_small_step_em_advance_mu_t_1181_gpu | kernel at migration start (temporal) | 42467328 | 55443456 | 14155776.0 | 13860864.0 | -294912.0 | 0.979 | 42467328/0 | 55443456/0 |
| module_small_step_em_advance_w_1407_gpu | kernel at migration start (temporal) | 42467328 | 53477376 | 14155776.0 | 13369344.0 | -786432.0 | 0.944 | 42467328/0 | 53477376/0 |
| module_big_step_utilities_em_curvature_4554_gpu | kernel at migration start (temporal) | 38535168 | 51511296 | 12845056.0 | 12877824.0 | 32768.0 | 1.003 | 38535168/0 | 51511296/0 |
| module_diagnostics_driver_update_phys_fields_1264_gpu | kernel at migration start (temporal) | 40501248 | 40501248 | 13500416.0 | 10125312.0 | -3375104.0 | 0.750 | 40501248/0 | 40501248/0 |
| module_surface_driver_surface_driver_ | CPU fault address + preceding timestamp | 38051840 | 37068800 | 12683946.7 | 9267200.0 | -3416746.7 | 0.731 | 0/38051840 | 0/37068800 |
| module_big_step_utilities_em_moist_physics_prep_em_5633_gpu | kernel at migration start (temporal) | 27525120 | 36700160 | 9175040.0 | 9175040.0 | 0.0 | 1.000 | 27525120/0 | 36700160/0 |
| rrtmg_lw_rad_rrtmg_lw_12639_gpu | kernel at migration start (temporal) | 0 | 33554432 | 0.0 | 8388608.0 | 8388608.0 | new | 0/0 | 33554432/0 |
| rrtmg_sw_rad_rrtmg_sw_10699_gpu | kernel at migration start (temporal) | 0 | 33554432 | 0.0 | 8388608.0 | 8388608.0 | new | 0/0 | 33554432/0 |
| module_ra_rrtmg_lw_rrtmg_lwrad_14652_gpu | kernel at migration start (temporal) | 0 | 26849280 | 0.0 | 6712320.0 | 6712320.0 | new | 0/0 | 26849280/0 |
| module_ra_rrtmg_lw_rrtmg_lwrad_13961_gpu | kernel at migration start (temporal) | 0 | 22609920 | 0.0 | 5652480.0 | 5652480.0 | new | 0/0 | 22609920/0 |
| module_diffusion_em_cal_deform_and_div_141_gpu | kernel at migration start (temporal) | 13762560 | 19005440 | 4587520.0 | 4751360.0 | 163840.0 | 1.036 | 13762560/0 | 19005440/0 |
| NoahmpGpuDriverMod.tmp.f90:1997 (noahmpgpuresettileaccumulators) | innermost OpenACC source (temporal) | 6287360 | 18784256 | 2095786.7 | 4696064.0 | 2600277.3 | 2.241 | 6287360/0 | 18784256/0 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_2834_gpu | kernel at migration start (temporal) | 0 | 17850368 | 0.0 | 4462592.0 | 4462592.0 | new | 0/0 | 17850368/0 |
| module_big_step_utilities_em_calc_p_rho_phi_1110_gpu | kernel at migration start (temporal) | 13369344 | 17825792 | 4456448.0 | 4456448.0 | 0.0 | 1.000 | 13369344/0 | 17825792/0 |

## Migration attribution coverage (steps 1–12)

| Association | Bytes |
| --- | --- |
| kernel at migration start (temporal) | 2244567040 |
| unattributed | 1942466560 |
| innermost OpenACC source (temporal) | 286273536 |
| CPU fault address + preceding timestamp | 135008256 |

## Top 20 recorded CPU fault sources (counts, separate from migration bytes)

| Source/function | Early faults/rank/step | Late faults/rank/step |
| --- | --- | --- |
| mcica_subcol_gen_sw_mcica_subcol_sw_ | 0.00 | 223.50 |
| module_bc_spec_bdytend_ | 211.00 | 202.00 |
| module_big_step_utilities_em_moist_physics_finish_em_ | 135.00 | 137.25 |
| mcica_subcol_gen_lw_mcica_subcol_lw_ | 0.00 | 135.75 |
| module_bc_spec_bdy_final_ | 110.00 | 110.00 |
| module_big_step_utilities_em_phy_prep_part2_ | 102.67 | 103.00 |
| module_surface_driver_surface_driver_ | 84.67 | 85.50 |
| module_pbl_driver_pbl_driver_ | 83.33 | 83.00 |
| noahmpwrfmainmod_noahmpwrfmain_ | 68.33 | 72.25 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_ | 0.00 | 71.25 |
| __c_mcopy4_avx2 | 49.67 | 46.00 |
| module_big_step_utilities_em_curvature_ | 38.67 | 42.50 |
| module_ra_rrtmg_sw_rrtmg_swrad_ | 0.00 | 30.75 |
| module_radiation_driver_cal_cldfra1_ | 0.00 | 26.50 |
| rrtmg_sw_rad_rrtmg_sw_ | 0.00 | 24.00 |
| module_radiation_driver_radiation_driver_ | 0.00 | 20.25 |
| __c_mset16_avx | 9.67 | 19.25 |
| __c_mset4_avx | 15.67 | 14.75 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_ | 0.00 | 14.75 |
| module_diffusion_em_cal_deform_and_div_ | 12.33 | 12.00 |

## Inputs and coverage

- Rank 0: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase15_nsight_20260917/jobs/7517012.desched1/traces_g4_rad_uvm/rank0.sqlite`; 8 recorded complete ranges.
- PARTIAL FIXTURE: only 8 capture ordinals exist; no claim of cold-start steps 1–12.
