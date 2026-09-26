# 1 km step jump

Nsight instrumentation inflates project timings by 2.18×–9×. Use this trace for ranking/attribution, not absolute clean-run performance or a quantitative reproduction of 1.46→2.3 s.

Ranges: `solve_em_step`; step labels are chronological complete capture ordinals. The measurement job captures from startup, so ordinals equal model steps. Comparison uses steps [1, 2, 3] versus [5, 6, 7, 8, 9, 10, 11, 12]; step 4 is omitted from the comparison. Radiation is retained in the requested windows and can affect these rankings.

Wall is each rank’s traced range duration. Kernel time sums clipped individual GPU durations (overlap can exceed wall); launches and UVM bytes/counts belong to the step containing event start. Migration counts count Nsight UVM memcpy records. GPU faults sum numberOfPageFaults; CPU faults use explicit counts if available, otherwise one per event. Missing measurements are N/A.

| Step | Rank | Wall s | Sum kernel s | Launches | UVM HtoD B | HtoD count | UVM DtoH B | DtoH count | GPU page faults | CPU page faults |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 0 | 25.974620 | 23.430490 | 14370 | 4881653760 | 115045 | 1023332352 | 11230 | 373585 | 4977 |
| 1 | 1 | 25.974622 | 23.129559 | 14383 | 3700535296 | 85005 | 1021136896 | 11302 | 341215 | 5029 |
| 1 | 2 | 25.974178 | 23.376857 | 14383 | 4894924800 | 115815 | 1020104704 | 11298 | 372421 | 5024 |
| 1 | 3 | 25.974178 | 23.248770 | 14396 | 4930973696 | 118786 | 1018130432 | 11297 | 370721 | 5014 |
| 2 | 0 | 1.708908 | 1.035489 | 3573 | 506359808 | 9624 | 572444672 | 1892 | 24627 | 760 |
| 2 | 1 | 1.710714 | 1.011808 | 3586 | 392970240 | 7024 | 570548224 | 1961 | 25298 | 800 |
| 2 | 2 | 1.710893 | 1.050114 | 3586 | 481697792 | 9163 | 568455168 | 1975 | 25215 | 800 |
| 2 | 3 | 1.710894 | 1.035121 | 3599 | 431382528 | 7942 | 568061952 | 1971 | 25312 | 799 |
| 3 | 0 | 1.626031 | 0.916918 | 3573 | 407318528 | 7175 | 575188992 | 1932 | 17251 | 756 |
| 3 | 1 | 1.626978 | 0.906341 | 3586 | 434106368 | 8056 | 576434176 | 2028 | 17253 | 800 |
| 3 | 2 | 1.626134 | 0.922488 | 3586 | 478941184 | 9081 | 575258624 | 1994 | 17018 | 791 |
| 3 | 3 | 1.626176 | 0.917586 | 3599 | 385675264 | 6704 | 574771200 | 1989 | 16832 | 790 |
| 4 | 0 | 2.449135 | 1.719234 | 3573 | 552894464 | 10949 | 577761280 | 1950 | 61735 | 760 |
| 4 | 1 | 2.450497 | 0.905471 | 3586 | 444461056 | 8072 | 576180224 | 2023 | 17057 | 800 |
| 4 | 2 | 2.450220 | 1.761776 | 3586 | 353595392 | 5953 | 575594496 | 1984 | 62700 | 789 |
| 4 | 3 | 2.450510 | 0.921441 | 3599 | 474484736 | 8847 | 574152704 | 2004 | 17096 | 793 |
| 5 | 0 | 2.680256 | 1.914750 | 3573 | 564133888 | 11152 | 577028096 | 1950 | 80439 | 758 |
| 5 | 1 | 2.680842 | 0.902996 | 3586 | 448344064 | 8341 | 575320064 | 1994 | 18803 | 791 |
| 5 | 2 | 2.680655 | 1.958527 | 3586 | 575004672 | 11520 | 578674688 | 2003 | 82595 | 790 |
| 5 | 3 | 2.680559 | 0.917381 | 3599 | 394326016 | 6913 | 575647744 | 1992 | 18339 | 789 |
| 6 | 0 | 2.729794 | 1.910585 | 3573 | 510554112 | 9910 | 574390272 | 1907 | 70664 | 749 |
| 6 | 1 | 2.730142 | 1.087945 | 3586 | 406376448 | 7452 | 575365120 | 1982 | 35444 | 794 |
| 6 | 2 | 2.729235 | 1.940468 | 3586 | 468668416 | 8896 | 573612032 | 1977 | 78224 | 782 |
| 6 | 3 | 2.729317 | 1.115971 | 3599 | 384143360 | 6721 | 575496192 | 1983 | 36636 | 792 |
| 7 | 0 | 2.723359 | 1.916486 | 3573 | 467574784 | 8734 | 571904000 | 1921 | 77238 | 750 |
| 7 | 1 | 2.725338 | 1.086939 | 3586 | 398983168 | 6884 | 575504384 | 1977 | 33560 | 793 |
| 7 | 2 | 2.725414 | 1.942905 | 3586 | 500355072 | 9693 | 571965440 | 1942 | 63819 | 775 |
| 7 | 3 | 2.725502 | 1.110799 | 3599 | 571060224 | 11476 | 577089536 | 2000 | 33824 | 797 |
| 8 | 0 | 2.643010 | 1.916718 | 3573 | 398405632 | 6953 | 571641856 | 1874 | 58211 | 743 |
| 8 | 1 | 2.643571 | 1.360308 | 3586 | 370196480 | 6387 | 576487424 | 2001 | 48806 | 801 |
| 8 | 2 | 2.643113 | 1.955969 | 3586 | 535547904 | 10616 | 574283776 | 1960 | 60062 | 782 |
| 8 | 3 | 2.643236 | 1.412217 | 3599 | 413396992 | 7340 | 575119360 | 1983 | 47012 | 796 |
| 9 | 0 | 2.712683 | 1.912896 | 3573 | 309633024 | 4843 | 574021632 | 1895 | 80646 | 750 |
| 9 | 1 | 2.714212 | 1.357262 | 3586 | 490160128 | 9471 | 573935616 | 1986 | 57007 | 795 |
| 9 | 2 | 2.713633 | 1.971546 | 3586 | 483078144 | 9252 | 574009344 | 1974 | 81737 | 782 |
| 9 | 3 | 2.713694 | 1.413673 | 3599 | 401883136 | 7228 | 575234048 | 2005 | 58598 | 799 |
| 10 | 0 | 2.662080 | 1.917465 | 3573 | 573042688 | 11323 | 573038592 | 1903 | 80321 | 750 |
| 10 | 1 | 2.664120 | 1.559299 | 3586 | 455577600 | 8704 | 574464000 | 1977 | 57344 | 795 |
| 10 | 2 | 2.663656 | 1.949737 | 3586 | 370950144 | 6339 | 574066688 | 1956 | 81752 | 780 |
| 10 | 3 | 2.663598 | 1.572092 | 3599 | 362762240 | 6267 | 573779968 | 1975 | 57152 | 790 |
| 11 | 0 | 2.677902 | 1.927905 | 3573 | 415985664 | 7645 | 571965440 | 1908 | 78678 | 750 |
| 11 | 1 | 2.672164 | 1.576531 | 3586 | 519417856 | 9973 | 576585728 | 1993 | 57067 | 801 |
| 11 | 2 | 2.668260 | 1.929619 | 3586 | 573243392 | 11479 | 573243392 | 1965 | 80069 | 782 |
| 11 | 3 | 2.666134 | 1.570349 | 3599 | 570425344 | 11341 | 575733760 | 1983 | 58125 | 796 |
| 12 | 0 | 2.670778 | 1.917903 | 3573 | 572059648 | 11407 | 572055552 | 1911 | 78373 | 750 |
| 12 | 1 | 2.671966 | 1.731482 | 3586 | 445136896 | 8334 | 575066112 | 1977 | 62829 | 797 |
| 12 | 2 | 2.671892 | 1.933243 | 3586 | 407179264 | 7378 | 572964864 | 1959 | 78031 | 780 |
| 12 | 3 | 2.671936 | 1.738559 | 3599 | 511537152 | 9957 | 573624320 | 1977 | 63763 | 794 |

## Top 20 kernels by increase in seconds per rank per step

Zero contributions from a kernel absent in a measured step are included. Ratio is late/early; `new` means a zero early baseline. Signed deltas are retained even if fewer than 20 kernels grow.

| Kernel | Steps 1–3 mean s | Steps 5–12 mean s | Increase s | Ratio |
| --- | --- | --- | --- | --- |
| module_diffusion_em_horizontal_diffusion_s_4100_gpu | 0.002511 | 0.154174 | 0.151663 | 61.399 |
| module_advect_em_advect_scalar_pd_7870_gpu | 0.001246 | 0.096868 | 0.095622 | 77.769 |
| module_diffusion_em_horizontal_diffusion_s_3996_gpu | 0.001137 | 0.073023 | 0.071885 | 64.215 |
| module_advect_em_advect_scalar_pd_7854_gpu | 0.040337 | 0.111342 | 0.071004 | 2.760 |
| module_diffusion_em_horizontal_diffusion_s_4081_gpu | 0.002603 | 0.071389 | 0.068786 | 27.421 |
| module_diffusion_em_cal_titau_12_21_5785_gpu | 0.018245 | 0.051083 | 0.032838 | 2.800 |
| module_advect_em_advect_scalar_pd_7715_gpu | 0.000048 | 0.027019 | 0.026970 | 561.855 |
| module_diffusion_em_cal_titau_23_32_6098_gpu | 0.006591 | 0.025934 | 0.019343 | 3.935 |
| module_diffusion_em_cal_titau_13_31_5939_gpu | 0.006534 | 0.025797 | 0.019263 | 3.948 |
| module_diffusion_em_horizontal_diffusion_v_2_3601_gpu | 0.000370 | 0.018952 | 0.018581 | 51.202 |
| module_diffusion_em_horizontal_diffusion_u_2_3396_gpu | 0.000771 | 0.019166 | 0.018394 | 24.844 |
| module_diffusion_em_horizontal_diffusion_w_2_3806_gpu | 0.000363 | 0.017878 | 0.017515 | 49.254 |
| module_diffusion_em_cal_titau_11_22_33_5681_gpu | 0.000424 | 0.009607 | 0.009182 | 22.636 |
| module_diffusion_em_cal_titau_12_21_5830_gpu | 0.000325 | 0.008894 | 0.008569 | 27.343 |
| module_diffusion_em_cal_titau_23_32_6142_gpu | 0.000163 | 0.008480 | 0.008317 | 52.011 |
| module_advect_em_advect_scalar_pd_6768_gpu | 0.000858 | 0.003239 | 0.002380 | 3.773 |
| module_advect_em_advect_scalar_pd_6676_gpu | 0.000019 | 0.000792 | 0.000773 | 40.727 |
| module_advect_em_advect_scalar_pd_6618_gpu | 0.000019 | 0.000648 | 0.000630 | 34.852 |
| module_diffusion_em_calculate_n2_1673_gpu | 0.000780 | 0.001119 | 0.000339 | 1.434 |
| module_advect_em_advect_scalar_pd_6657_gpu | 0.000015 | 0.000343 | 0.000328 | 23.201 |

## Top 20 source locations/kernels by late-window UVM migration

Each transfer is assigned once: DtoH first uses a preceding CPU fault in the same step/process whose address lies inside the migrated range; otherwise a unique active kernel, then the innermost OpenACC source range, then unattributed. These associations are not causal proofs. No address map from another rank/process is used. Unknown/concurrent associations remain visible. Bytes are actual migration records, not page-fault counts converted into bytes.

| Location/kernel | Association | Early total B | Late total B | Early B/rank/step | Late B/rank/step | Increase B/rank/step | Ratio | Early HtoD/DtoH B | Late HtoD/DtoH B |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| NoahmpGpuDriverMod.tmp.f90:2121 (noahmpgpuinputsectiontohost) | innermost OpenACC source (temporal) | 3657785344 | 9754775552 | 304815445.3 | 304836736.0 | 21290.7 | 1.000 | 0/3657785344 | 0/9754775552 |
| noahmpwrfmainmod_noahmpwrfmain_545_gpu | kernel at migration start (temporal) | 2499981312 | 8501092352 | 208331776.0 | 265659136.0 | 57327360.0 | 1.275 | 2499981312/0 | 8501092352/0 |
| &lt;unattributed migration&gt; | unattributed | 4067381248 | 6383517696 | 338948437.3 | 199484928.0 | -139463509.3 | 0.589 | 2895872/4064485376 | 5373952/6378143744 |
| NoahmpGpuDriverMod.tmp.f90:1997 (noahmpgpuresettileaccumulators) | innermost OpenACC source (temporal) | 1021906944 | 2719821824 | 85158912.0 | 84994432.0 | -164480.0 | 0.998 | 1021906944/0 | 2719821824/0 |
| NoahmpGpuDriverMod.tmp.f90:2123 (noahmpgpuinputsectiontohost) | innermost OpenACC source (temporal) | 734134272 | 1957691392 | 61177856.0 | 61177856.0 | 0.0 | 1.000 | 0/734134272 | 0/1957691392 |
| noahmpgpudrivermod_noahmpgpuresettileaccumulators_1997_gpu | kernel at migration start (temporal) | 199491584 | 541065216 | 16624298.7 | 16908288.0 | 283989.3 | 1.017 | 199491584/0 | 541065216/0 |
| module_sf_sfclayrev_sfclayrev_187_gpu | kernel at migration start (temporal) | 232783872 | 297795584 | 19398656.0 | 9306112.0 | -10092544.0 | 0.480 | 232783872/0 | 297795584/0 |
| module_bl_ysu_ysu_373_gpu | kernel at migration start (temporal) | 420315136 | 230686720 | 35026261.3 | 7208960.0 | -27817301.3 | 0.206 | 420315136/0 | 230686720/0 |
| module_surface_driver_surface_driver_1680_gpu | kernel at migration start (temporal) | 91422720 | 196870144 | 7618560.0 | 6152192.0 | -1466368.0 | 0.808 | 91422720/0 | 196870144/0 |
| module_mp_wsm6_wsm6_191_gpu | kernel at migration start (temporal) | 73138176 | 195035136 | 6094848.0 | 6094848.0 | 0.0 | 1.000 | 73138176/0 | 195035136/0 |
| module_em_rk_addtend_dry_1090_gpu | kernel at migration start (temporal) | 69599232 | 180355072 | 5799936.0 | 5636096.0 | -163840.0 | 0.972 | 69599232/0 | 180355072/0 |
| NoahmpGpuDriverMod.tmp.f90:2167 (noahmpgpuupdatewrfinputs) | innermost OpenACC source (temporal) | 60334080 | 174915584 | 5027840.0 | 5466112.0 | 438272.0 | 1.087 | 60334080/0 | 174915584/0 |
| NoahmpGpuDriverMod.tmp.f90:2126 (noahmpgpuinputsectiontohost) | innermost OpenACC source (temporal) | 63111168 | 168296448 | 5259264.0 | 5259264.0 | 0.0 | 1.000 | 0/63111168 | 0/168296448 |
| NoahmpGpuDriverMod.tmp.f90:2172 (noahmpgpuupdatewrfinputs) | innermost OpenACC source (temporal) | 49475584 | 143880192 | 4122965.3 | 4496256.0 | 373290.7 | 1.091 | 49475584/0 | 143880192/0 |
| NoahmpGpuDriverMod.tmp.f90:2169 (noahmpgpuupdatewrfinputs) | innermost OpenACC source (temporal) | 51769344 | 133877760 | 4314112.0 | 4183680.0 | -130432.0 | 0.970 | 51769344/0 | 133877760/0 |
| NoahmpGpuDriverMod.tmp.f90:2168 (noahmpgpuupdatewrfinputs) | innermost OpenACC source (temporal) | 50528256 | 131584000 | 4210688.0 | 4112000.0 | -98688.0 | 0.977 | 50528256/0 | 131584000/0 |
| NoahmpGpuDriverMod.tmp.f90:2171 (noahmpgpuupdatewrfinputs) | innermost OpenACC source (temporal) | 51580928 | 129478656 | 4298410.7 | 4046208.0 | -252202.7 | 0.941 | 51580928/0 | 129478656/0 |
| NoahmpGpuDriverMod.tmp.f90:2170 (noahmpgpuupdatewrfinputs) | innermost OpenACC source (temporal) | 49287168 | 125079552 | 4107264.0 | 3908736.0 | -198528.0 | 0.952 | 49287168/0 | 125079552/0 |
| NoahmpGpuDriverMod.tmp.f90:2173 (noahmpgpuupdatewrfinputs) | innermost OpenACC source (temporal) | 51580928 | 124551168 | 4298410.7 | 3892224.0 | -406186.7 | 0.906 | 51580928/0 | 124551168/0 |
| mp_wsm6_mp_wsm6_run_567_gpu | kernel at migration start (temporal) | 0 | 116981760 | 0.0 | 3655680.0 | 3655680.0 | new | 0/0 | 116981760/0 |

## Migration attribution coverage (steps 1–12)

| Association | Bytes |
| --- | --- |
| kernel at migration start (temporal) | 32774455296 |
| innermost OpenACC source (temporal) | 23672610816 |
| unattributed | 11256098816 |
| CPU fault address + preceding timestamp | 268828672 |

## Top 20 recorded CPU fault sources (counts, separate from migration bytes)

| Source/function | Early faults/rank/step | Late faults/rank/step |
| --- | --- | --- |
| noahmpwrfmainmod_noahmpwrfmain_ | 540.83 | 540.28 |
| __c_mset4_avx | 107.08 | 71.00 |
| module_surface_driver_surface_driver_ | 74.33 | 63.00 |
| __c_mset16_avx | 90.50 | 32.56 |
| module_diffusion_em_cal_deform_and_div_ | 20.92 | 21.38 |
| __c_mcopy4_avx2 | 14.83 | 17.25 |
| __memset_avx2_unaligned_erms | 8.00 | 9.00 |
| noahmpdrivermainmod_noahmpdriverprepare_ | 4.67 | 7.00 |
| pgf90_trima | 7.00 | 5.06 |
| module_dm_wrf_dm_tile_val_int_ | 2.00 | 3.00 |
| solve_em_ | 3.00 | 3.00 |
| module_big_step_utilities_em_phy_prep_ | 1.58 | 2.00 |
| module_dm_wrf_dm_maxtile_real_ | 1.33 | 2.00 |
| module_big_step_utilities_em_phy_prep_part2_ | 1.00 | 1.88 |
| module_bc_em_lbc_fcx_gcx_ | 0.67 | 1.00 |
| module_dm_wrf_dm_mintile_double_ | 0.67 | 1.00 |
| mcica_subcol_gen_lw_generate_stochastic_clouds_ | 998.33 | 0.00 |
| mcica_subcol_gen_lw_kissvec_ | 20.42 | 0.00 |
| mcica_subcol_gen_sw_generate_stochastic_clouds_sw_ | 224.33 | 0.00 |
| mcica_subcol_gen_sw_kissvec_ | 5.67 | 0.00 |

## GPU memory sampled every 500 ms

Raw sampling log: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582619.desched1/1km/gpu_mem.csv`. GPU-wide measurements include all processes. These peaks cover the entire 20-minute simulation; no wall-clock/trace-clock alignment is assumed.

| GPU | Samples | Minimum MiB | Peak MiB |
| --- | --- | --- | --- |
| 0 | 1557 | 0.0 | 29861.0 |
| 1 | 1557 | 0.0 | 29947.0 |
| 2 | 1557 | 0.0 | 29751.0 |
| 3 | 1557 | 0.0 | 29835.0 |

## Inputs and coverage

- Rank 0: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582619.desched1/1km/traces/rank0.sqlite`; 150 recorded complete ranges.
- Rank 1: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582619.desched1/1km/traces/rank1.sqlite`; 150 recorded complete ranges.
- Rank 2: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582619.desched1/1km/traces/rank2.sqlite`; 150 recorded complete ranges.
- Rank 3: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/7582619.desched1/1km/traces/rank3.sqlite`; 150 recorded complete ranges.
