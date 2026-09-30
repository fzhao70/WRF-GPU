# Phase 20 W0 — Allocation inventory (2026-09-29)

OVH binary `8567a1b6`, rank 0, 4 simulated minutes, steady steps only (after the 4th YSU launch), nsys
`--cudabacktrace=memory:0 --backtrace=dwarf`. Script: `measure/alloc/analyze_alloc.py`; per-run output in
`measure/alloc/runs/<tag>.<job>/alloc_summary.txt`.

| run | job | steady step | cuMemAllocManaged / step | cuMemFree / step |
| --- | --- | ---: | ---: | ---: |
| 1 km, threshold unset | 7641755 | ~2.92 s | **227.1** | 454.9 |
| 1 km, threshold 100 | 7641757 | ~0.615 s | 3.9 | 7.9 |
| 2.5 km, threshold unset | 7641756 | ~0.155 s | 0.9 | 1.8 |

## Findings
1. **The list is complete.** At 1 km unset, the frees WITH a WRF call stack sum to 227.4 per step, the frees WITHOUT
   a call stack are 227.4 per step, and the allocations are 227.1 per step: every allocation is freed twice (once at the
   routine exit, attributed; once inside the runtime, no stack). The "unattributed half" is not other routines.
   DWARF unwinding did not change the unattributed count (same as frame-pointer, job 7640717).
2. **Only 1 km needs the pool threshold.** At 2.5 km with the threshold unset there is <1 allocation per step.
3. **Even with threshold 100, 1 km keeps 3.9 allocations per step**: `solve_em` (2.0/step, 10.7 ms/step of free time)
   and `radiation_driver` (1.9/step, 0.7 ms/step) — about 11 ms of a 0.615 s step (1.8%) in production today.

## Routines (1 km, threshold unset; per steady step, attributed frees = allocations)

| routine | file | allocs/step | free ms/step |
| --- | --- | ---: | ---: |
| horizontal_diffusion_s | dyn_em/module_diffusion_em.F | 56.0 | 40.22 |
| advect_scalar_pd | dyn_em/module_advect_em.F | 48.0 | 37.84 |
| rk_update_scalar | dyn_em/module_em.F | 18.0 | 15.00 |
| advect_scalar | dyn_em/module_advect_em.F | 15.0 | 11.85 |
| radiation_driver | phys/module_radiation_driver.F | 12.5 | 0.53 |
| advance_w | dyn_em/module_small_step_em.F | 10.0 | 8.28 |
| pbl_driver | phys/module_pbl_driver.F | 7.0 | 1.90 |
| horizontal_diffusion_u_2 / v_2 / w_2 | dyn_em/module_diffusion_em.F | 6.0 each | 5.21 / 5.05 / 4.84 |
| rk_update_scalar_pd | dyn_em/module_em.F | 6.0 | 4.94 |
| cal_titau_12_21 | dyn_em/module_diffusion_em.F | 4.0 | 3.65 |
| calculate_n2, cal_deform_and_div | dyn_em/module_diffusion_em.F | 3.0 each | 2.70 / 2.53 |
| curvature | dyn_em/module_big_step_utilities_em.F | 3.0 | 2.43 |
| advect_u / v / w | dyn_em/module_advect_em.F | 3.0 each | 2.40 / 2.37 / 2.33 |
| shallowcu_driver | phys/module_shallowcu_driver.F | 3.0 | 0.09 |
| solve_em | dyn_em/solve_em.F | 2.0 | 10.18 |
| cal_titau_13_31, cal_titau_23_32 | dyn_em/module_diffusion_em.F | 2.0 each | 1.67 / 1.60 |
| surface_driver | phys/module_surface_driver.F | 1.9 | 1.64 |
| smag2d_km, compute_diff_metrics | dyn_em/module_diffusion_em.F | 1.0 each | 0.97 / 0.82 |
| relax_bdy_dry, relax_bdy_scalar | dyn_em/module_bc_em.F | 1.0 each | 0.84 / 0.80 |
| **total (27 routines, 11 files)** | | **227.4** | **~172** |

Not in the list at 1 km: WSM6, Noah-MP, YSU, RRTMG LW/SW internals (not measured which of: served by the pool, or
already persistent). The WSM6 effect seen with RAD4 at 2.5 km is therefore a side effect of RAD4, not a standing
allocation in OVH.

## Consequence for the plan
* W3 scope is the 27 routines above in 11 files (7 dyn_em, 4 phys drivers); no physics_mmm submodule edit needed.
* `solve_em` and `radiation_driver` also allocate with threshold 100: converting them is a small production gain
  (~1.8% at 1 km) independent of the threshold question.
