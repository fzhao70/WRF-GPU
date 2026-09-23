# Phase 17 — where the host time actually is, measured on the phase-17 baseline

Job **7550668.desched1**, node **deg0011**, 4 x A100, `real_case_5km_derecho_4a100`, 250x250x60,
`dt=40`, **radiation ON** (`radt=5`), 120 simulated minutes = 180 steps, Nsight attached to
**rank 0 only**, capture `-y 30 -d 40` so the window is stepping, not initialisation.
Baseline binary `adf1584708903e9d` — **no rebuild**; this is the shipped baseline.

Under `-gpu=mem:managed` a host loop that touches device-resident data pays a page fault, so the
CPU-fault table grouped by symbol is the direct proxy for where a ported routine's host time
goes. This is the phase-15 technique re-run against the current baseline, because phase-15
actions 2 and 3 and the phase-16 async port all landed after that ranking was taken.

**Read the ORDER of these rows, never their magnitude.** The profiled step is 0.36413 s against
a clean 0.31577 s (+15.3%), and this project's record is that nsys buckets inflate its numbers
2.18x to 9x. Faults are not seconds.

## CPU page faults, rank 0, 32,885 in the window

| faults | share | symbol |
| ---: | ---: | --- |
| **7,667** | **23.31%** | `noahmpwrfmainmod_noahmpwrfmain_` |
| 6,293 | 19.14% | `mcica_subcol_gen_lw_mcica_subcol_lw_` |
| 4,494 | 13.67% | `__c_mset16_avx` |
| 2,506 | 7.62% | `module_surface_driver_surface_driver_` |
| 1,664 | 5.06% | `mcica_subcol_gen_sw_mcica_subcol_sw_` |
| 1,528 | 4.65% | `module_diffusion_em_cal_deform_and_div_` |
| 1,442 | 4.38% | `module_radiation_driver_cal_cldfra1_` |
| 1,380 | 4.20% | `__c_mcopy4_avx2` |
| 1,317 | 4.00% | `mcica_subcol_gen_lw_generate_stochastic_clouds_` |
| 1,239 | 3.77% | `__c_mset4_avx` |
| 1,063 | 3.23% | `module_radiation_driver_radiation_driver_` |
| 493 | 1.50% | `mcica_subcol_gen_sw_generate_stochastic_clouds_sw_` |
| 436 | 1.33% | `module_big_step_utilities_em_w_damp_` |
| 224 | 0.68% | `int_pack_data_` |
| 219 | 0.67% | `pgf90_trima` |
| 218 | 0.66% | `module_big_step_utilities_em_phy_prep_part2_` |
| 216 | 0.66% | `__memset_avx2_unaligned_erms` |
| 130 | 0.40% | `module_ra_rrtmg_sw_rrtmg_swrad_` |
| 109 | 0.33% | `solve_em_` |
| 109 | 0.33% | `module_big_step_utilities_em_phy_prep_` |
| 71 | 0.22% | `output_wrf_` |
| 39 | 0.12% | `rrtmg_sw_rad_rrtmg_sw_` |
| 28 | 0.09% | `module_radiation_driver_calc_coszen_` |

Grouped:

| group | faults | share |
| --- | ---: | ---: |
| surface block (`noahmpwrfmain` + `surface_driver`) | 10,173 | **30.9%** |
| **McICA subcolumn generators, LW + SW** | **9,767** | **29.7%** |
| all radiation | 12,469 | 37.9% |
| inlined compiler array intrinsics (`mset`/`mcopy`, caller not named) | 7,329 | 22.3% |

Total unified-memory migration in the window: **9,234 MB host-to-device, 9,184 MB
device-to-host**, 32,885 CPU faults, 879,883 GPU faults. Over roughly 110 captured steps that is
~84 MB per rank per step each way, with radiation on; phase 15 left it at 59 MB/step with
radiation off.

## What this settles about `surf_driver`

**`surf_driver_tim`'s 0.04047 s/step of host time is the Noah-MP wrapper, not
`module_surface_driver.F`.** `noahmpwrfmain` is the single largest host-fault source in the whole
model at 23.31%, **three times** `surface_driver` itself at 7.62%.

Candidate `A` moved six tile loops inside the 7.62%. It measured null twice (-0.125%, -0.101%),
which is now explained rather than merely observed. The two remaining `surface_driver` candidates
— 1652 and 3799 — sit in the same 7.62% and should be expected to do the same.

The 23.31% is in the submodule, `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90`: the input map at
`:678` and the 162-field output map at `:783`, neither of which carries a directive. That is the
candidate the project already knows as **A3**, and phase 12 already measured what this class is
worth — moving the *forcing* map to the device (A1) was **-18.711%** on the WRF step, while the
resident-state attempt (A2) was a **+1.570% regression**. Which one A3 resembles is the question,
and the phase-12 rule answers it: move a copy to the device only when a device kernel last wrote
the data. The output map reads `NoahmpIO%*` written by the Noah-MP kernel, so it is an A1-shaped
change, not an A2-shaped one.

## The larger finding: McICA runs on the host

`mcica_subcol_lw`, `mcica_subcol_sw` and the two `generate_stochastic_clouds` routines are
**29.7% of all CPU page faults** and carry **zero `!$acc` directives** between them
(`module_ra_rrtmg_lw.F:2318-2482`, `module_ra_rrtmg_sw.F:1742-1900`, plus the two generators).
`module_ra_rrtmg_lw.F:15061` calls `mcica_subcol_lw` once per radiation call as a single batched
**host** call, writing `cldfmcl`, `ciwpmcl`, `clwpmcl`, `cswpmcl`, `taucmcl`, `reicmcl`,
`relqmcl`, `resnmcl` — subcolumn arrays dimensioned `(ngpt, nbatch, nlay)`, which at the LW
`COLMAX` of 1024 and 60 layers is tens of MB each, all of it device-resident and all of it
written from the host.

This is not covered by the closed RRTMG tracks. Those closed the **column-to-lane mapping** for
the LW solver and the g-point vectorisation of the SW solver; McICA is a separate routine that
was left on the host when the solvers moved. It should be checked against
`rrtmg-lw-column-port` and `rrtmg-sw-mapping-needs-layout-and-batch` before any work starts, but
nothing in those notes says the subcolumn generator was tried.

Weight it correctly before getting excited: radiation is **50.7% of the mean 5 km step**, and
McICA is one part of a radiation call that also contains the LW solver — which the OpenACC
summary shows is the dominant device construct at `module_ra_rrtmg_lw.f90:12690`, 8.99 s over 215
launches, 41.8 ms each, 17.4% of all OpenACC time, with an equal amount of `Wait` behind it.

## Also confirmed

`cal_cldfra1` at 4.38% is the routine the static scan picked out as the biggest un-ported live
item in `radiation_driver` (`PORT_TARGETS.md` C.2), now measured as the 7th largest host-fault
source in the model. `cal_deform_and_div` is 4.65%, up from the 3.3% phase 15 recorded.

## Caveats

1. **Rank 0 only.** One process, so addresses and symbols are self-consistent — phase 15 lost a
   run to joining a trace against another process's address map.
2. **The window contains radiation steps** (~14 of ~110 captured), so the McICA and `cal_cldfra1`
   rows are the cost of 14 calls, not 110. Per radiation call they are correspondingly larger
   than the table makes them look.
3. **22.3% of faults are in inlined compiler intrinsics** (`__c_mset16_avx`, `__c_mcopy4_avx2`,
   `__c_mset4_avx`, `__memset_avx2_unaligned_erms`) whose caller the symbol does not name. These
   are host `array = 0.` and `a(:,:) = b(:,:)` statements — the same class as the
   `pattern_spp_conv=0.` that made the cumulus guard worth 4.15%. Naming them needs a call-chain
   sample, which this run did not collect.
4. Faults are a proxy for host cost, not a measurement of it.

## Artifacts

`logs/nsys.7550668.desched1/` — `rank0.nsys-rep` (101 MB), `rank0.sqlite`,
`um_cpu_page_faults_sum.txt`, `um_total_sum.txt`, `openacc_sum.txt`, `steps.txt`.

A first attempt, job 7550622, produced no report: the capture delay was set to 60 s against a
39 s run, so collection never started. The delay is now derived from the measured init time
(~19 s) rather than guessed.
