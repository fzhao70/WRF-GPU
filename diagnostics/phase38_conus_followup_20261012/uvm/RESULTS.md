# CPU page faults on managed memory: CONUS 6 km vs ocean 1 km (2026-10-12)

Question: which host code touches device-resident managed memory each step (unified DtoH migrations, nsys memcpy
kind 12, with host gaps between them: trace 7802786 CONUS 74 gaps/step 11.5 ms, ocean 41/step 3.3 ms), and why
CONUS has more.

## Setup

| item | value | source |
|---|---|---|
| binary | production 54f923a7 copied to `bin/wrf.exe` (sha256 verified), same copy used for addr2line | `bin/SHA256SUMS`, `runs/7803208/job.log` |
| fault trace | job **7803208**: nsys `--trace=cuda,mpi --mpi-impl=mpich --cuda-um-cpu-page-faults=true`, all 8 ranks, 8 A100 4x2, unquilted | `infra/prof_uvm.pbs`, `infra/rank_nsys_uvm.sh` |
| runs | = fig17 trace 7802786 (same launch/env/delay): ocean 12 min, all traced; CONUS 7 h, collection after 215 s (06:05-07:00, dt ~28 s, 7 small steps) | `runs/7803208/{ocean,conus}` |
| history | one write inside each window: ocean 00:08 (history_interval 8), CONUS 06:30 (390) | `job.log` "Timing for Writing" |
| analysis | jobs 7803280 (`infra/uvm_cpuf.py`), 7803303 (`infra/gaps_by_type.py`, also on 7802786), addr job (`infra/addr_groups.py`); old binary 7803234 | `logs/*.pbs.log` |
| step types | interval between `small_step_prep_144` launches (once per step); radiation = contains rrtmg_/mcica_/module_ra_ kernel; long = wall >= 2x median (here = history write); edges dropped | `infra/uvm_cpuf.py` docstring |
| fault key | wrf.exe PC -> `addr2line -f -C -i` routine:line (`build/WRFV4.8.0/*.f90`, build tree sha 54f923a7); library PC (libnvc `__c_mcopy4/__c_mset*`) -> function + kernels launched just before/after | `runs/7803208/*/uvm/pc_map.csv` |
| idle | kernel-free gaps containing >= 1 CPU fault, split over keys by fault count (upper bound) | `uvm_cpuf.py` |

Fault tracing does not perturb: memcpy12->memcpy12 host gaps, radiation-cycle mean, CONUS 70.4/step 10.6 ms (7802786)
vs 71.4/step 10.9 ms (7803208); ocean 40.5/3.27 vs 40.2/3.48 (`analysis/gaps/*.csv`). fig17 reported 74.3/11.5 and
40.8/3.3 over its 4-cycle window.

## Per step type (mean over 8 ranks)

| quantity | CONUS ordinary | CONUS radiation | CONUS history | ocean ordinary | ocean radiation | ocean history |
|---|---:|---:|---:|---:|---:|---:|
| steps per rank | 103 | 5 | 1 | 84 | 2 | 1 |
| CPU faults / step | **62.2** (56.8-70.4) | **886** | 2116 | **63.4** (56.9-67.7) | **152** | 2753 |
| UVM DtoH copies / step | 120 | 1934 | 4475 | 138 | 356 | 5799 |
| UVM DtoH MB / step | 6.7 | 273 | 612 | 7.1 | 16.4 | 765 |
| step wall ms (trace) | 224 | 1039 | 10748 | 190 | 1380 | 13058 |
| kernel-idle ms / step | 56.8 | 358 | 10399 | 31.4 | 128 | 12680 |
| kernel-idle gaps with faults, no MPI, ms / step | 7.9 | **219** | 10.0 | 5.9 | **15.9** | 16.3 |
| memcpy12->memcpy12 gaps, n / ms per step (7803208) | 33.7 / 2.59 | 849 / 182 | 1910 / 723 | 38.7 / 3.32 | 106.5 / 10.0 | 2481 / 931 |
| same, reference trace 7802786 | 33.0 / 2.48 | 847 / 180 | - | 39.0 / 3.12 | 106.8 / 9.5 | - |

Sources: `runs/7803208/{conus,ocean}/uvm/summary_by_type.csv`, `analysis/gaps/*.csv`.

**Main result.** Ordinary steps fault the same in both cases (62 vs 63 /step, same routines). The CONUS excess in
the fig17 numbers is the radiation step: 886 faults and 180 ms of memcpy12 gaps per radiation step vs 152 and 9.5 ms
in ocean. Averaged over a CONUS radiation cycle (5 radiation + 104 ordinary steps) the radiation steps give
5 x 180 / 109 = 8.3 ms/step of the 10.6 ms/step memcpy12 gaps; ordinary steps give 2.4 ms/step.

## Top entries (faults/step, mean over ranks; idle = kernel-idle no-MPI gaps containing the faults, upper bound)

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

Full tables (all keys, per-rank counts, MPI-overlapped idle): `runs/7803208/{conus,ocean}/uvm/faults_by_line.csv`; printout `uvm/stdout.txt`.

## What the top entries touch (source = `real_case_multires_derecho_build/build/WRFV4.8.0`, sha 54f923a7)

Radiation steps, CONUS only. All come from one gate: `residency_supported` requires `mp_physics == 6`
(`phys/module_radiation_driver.F:1352`, `.f90:1287-1288`; the radiation options are otherwise identical in the two
namelists). With Thompson it is `.false.`, so the 21 `!$acc parallel loop ... if(residency_supported)` loops and the
`ozn_p_int`/`solar_eclipse` non-resident branches run on the host and touch device-resident fields:

| entry | lines / field | evidence |
|---|---|---|
| mcopy before cal_cldfra1 (148) | `.f90:1353-1393`: `rad_qc_save = qc`, `rad_qi_save = qi`, `rad_qc_temp = qc` (qc, qi read on host) | same 147 64-KiB blocks as the next row (`analysis/addr/conus_rank0_rad0.txt`) |
| mcopy after SW, before surface driver (148) | `.f90:3026-3044`: `qc = rad_qc_save`, `qi = rad_qi_save` (host writes qc, qi) | shares all 147 blocks with the row above |
| mcopy after LW, before SW (75.5) | `.f90:2256-2262`: `RTHRATENLW = RTHRATEN`, `OLR = RLWTOA` | shares blocks with 1869 (RTHRATEN=0) |
| ozn_p_int :4972 (74.5) | host ozone interpolation reading the pressure field (non-resident branch, `.f90:1912-1918`) | one ~22.8 MiB span = one 3-D field |
| :3149 (70.3) | `cldt` column product over `cldfra` | one 22.3 MiB span |
| mcopy after cal_cldfra1, before first LW kernel (70.1) | host array copy, caller not resolvable from the PC (70 blocks spread over 24 GB = many allocations) | needs a CPU backtrace |
| :1869-1874 (39.5 + 39.1 + 66.5 + 11 at 1861) | zeroing `RTHRATEN*`, `rad_cemiss`, `GSW/GLW/SWDOWN`, `GLAT/GLON` | host writes to device fields |
| calc_coszen :3418/3420 (20) | `hrang`, `coszen` from `xlon`, `xlat` (ocean: 2) | |

Ordinary steps, both cases (not Thompson-specific):

| entry | what | why host |
|---|---|---|
| surface_driver :3771 (16 / 18) | `TH2 = T2*(1.E5/PSFC)**RCP` (`module_surface_driver.F:3950`), T2/PSFC device-resident | plain host loop |
| mcopy after YSU, before halo pack (6.3 / 6.9) | host array copy between `bl_ysu_gpu_staged_3140` and the next halo | caller not resolved |
| NoahmpDriverPrepareOcean :176 (5.0 / 5.4) | `NoahmpIO%XICE(I,J)` test in the host column loop | host loop |
| solve_em :1172, w_damp :2771-2772 (5.0+2.2 / 3.0+0.02) | `grid%max_vert_cfl`, `max_horiz_cfl` scalars on a managed page | CFL scalars, more in CONUS (larger vertical CFL); 0.07 ms |
| phy_prep :4978, phy_prep_part2 :5265, cal_deform_and_div :171, lbc_fcx_gcx :1373, advect :1358/4417 | 1-D/scalar managed data read on host: `c1h/c2h`, `dnw/dn`, `fcx/gcx`, `vflux` edges | 1-2 faults each, <0.2 ms |
| mset4/mset16 between compute_diff_metrics kernels (8 / 5.4) | host zeroing of an array between kernels 78xx and 7940 | 0.2 ms |
| libc memcpy before NoahmpGpuRun (1.8 / 0, CONUS land only) | Noah-MP column-list copy | 0.18 ms |

Thompson/moisture-specific: only the radiation-step entries (via the `mp_physics == 6` residency gate). No ordinary-step
entry is Thompson-specific; Noah-MP land (memcpy before NoahmpGpuRun, NoahmpWRFmain :505) and CFL scalars are case
differences of < 0.3 ms/step.

History output (one write): 2015 (CONUS) / 2665 (ocean) faults in libnvc copies after the halo pack (output_wrf
field copies) + 35/29 at `output_wrf.f90:1071`; memcpy12 gaps 0.72 / 0.93 s per write, inside a 10.3 / 12.6 s write
(unquilted here; production quilts).

## GPU idle attributable

- CONUS radiation step: 219 ms of kernel-idle gaps contain CPU faults (ocean 16 ms); 180 ms are memcpy12->memcpy12
  host gaps (ocean 9.5 ms). Per average step over a radiation cycle: about 8-10 ms of 262 ms (3-4 %).
- Ordinary step: 7.9 ms (CONUS) vs 5.9 ms (ocean) of fault-containing idle, 2.5 vs 3.1 ms memcpy12 gaps; the
  surface-driver TH2 loop is the largest single item (1.8 / 2.1 ms).

## Comparison with the 6432b880 fault trace (job 7795316, ranks 0-1, CONUS hours 0-1)

Same method on the old traces (`analysis/old7795316/*`): CONUS ordinary 54.5 faults/step, radiation 1168/step
(232 ms fault-idle); ocean ordinary 59.3, radiation 147.5. Same routine list (TH2 :3771, PrepareOcean :176, radiation
qc/qi copies, ozn_p_int). The earlier RESULTS.md listed these 53-60 CPU faults/step as unresolved `:0`.

## Fix suggestions (not implemented)

1. Allow the resident radiation path for Thompson: extend `residency_supported` beyond `mp_physics == 6`
   (`module_radiation_driver.F:1352`), after checking the Thompson-only inputs on the device (effective radii
   `re_cloud/re_ice/re_snow`, `has_reqc/i/s`, qs). Expected: ~870 faults and ~200 ms GPU idle less per CONUS
   radiation step.
2. `TH2` loop (`module_surface_driver.F:3950`, also :4289): add `!$acc parallel loop` (16-18 faults, ~2 ms/step in both cases).
3. `NoahmpDriverPrepareOcean` XICE test (`NoahmpDriverMainMod` :176): move the ice/ocean selection to the device or
   keep a host copy of XICE (5 faults, 0.5-1.2 ms).
4. Scalars and 1-D metrics (`max_vert_cfl`, `c1h/c2h`, `dnw/dn`, `fcx/gcx`): keep host-side copies or avoid
   host reads after device writes (small, <0.3 ms total).
5. For the unresolved library copies (after YSU, between diff-metrics kernels, after cal_cldfra1) a CPU-sampled
   backtrace is needed to name the caller.

## Files

- Scripts: `infra/prof_uvm.pbs`, `infra/rank_nsys_uvm.sh`, `infra/uvm_cpuf.py`, `infra/gaps_by_type.py`,
  `infra/addr_groups.py`, `infra/side_by_side.py`, `infra/analyze.pbs`, `infra/gaps.pbs`, `infra/addr.pbs`
- Traces: `runs/7803208/{ocean,conus}/traces/rank*.sqlite`; results `runs/7803208/*/uvm/`, `analysis/`
