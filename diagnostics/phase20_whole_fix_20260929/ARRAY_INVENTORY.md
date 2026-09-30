# Phase 20 W1 — Array inventory of the 27 allocating routines (2026-09-29)

Source: branch `phase20_whole_fix` working tree (the 11 files are identical to the OVH track). Scan by Codex
(`w1/ARRAY_INVENTORY.csv`, `w1/ROUTINE_TOTALS.csv`, self-check `w1/scan_check.txt`: 27/27 routines, a second
independent declaration parse agrees for every routine); sizes and spot checks verified by Claude against the source
(e.g. horizontal_diffusion_s: 7 x (its-1:ite+1,kts:kte,jts-1:jte+1) + tmptendf = 483.4 MB; advect_scalar_pd: 8 x
(its-1:ite+2,kts:kte,jts-1:jte+2) = 485.8 MB).

Sizes are at **1 km, rank 0 of 2x2** (tile its:ite = jts:jte = 1:500, kts:kte = 1:60, memory ims:ime = jms:jme = -4:507),
4-byte REAL/INTEGER/LOGICAL. `solve_em` arrays declared with `grid%sm3x:grid%em3x` are resolved as the memory dims
(512 x 60 x 512); 4-th dims assumed num_moist = 7, all other num_* = 1 (not read from a run).

## Totals

* Local arrays: **248** listed, **245** active in this build (3 in inactive `#ifdef` branches).
* Sum over all active arrays at 1 km: **9.86 GB** (+ 8 arrays with sizes not resolvable from the declarations: solve_em.max_vert_cfl_tmp, solve_em.max_horiz_cfl_tmp, radiation_driver.ozflg, radiation_driver.ozmixt, radiation_driver.aerodt, surface_driver.q_ref2m, surface_driver.smois_tmp, surface_driver.tslb_tmp).
* How the arrays reach the GPU: {'data create': 60, 'host-only': 153, 'managed-implicit': 32}; referenced by host code: {'no': 70, 'yes': 175}.
* The sum is what **per-routine persistent scratch** would pin on each GPU (9.9 GB; OVH peaks at 31,355 MiB of 40,960 MiB = 76.6%; phase 20 limit 34,800 MiB = 85%).
  The routines do not run concurrently, but solve_em's arrays live for the whole step (it calls all the others), so a
  **shared arena** would need about solve_em's set (3.66 GB) + the largest other set (pbl_driver, 1.13 GB) = ~4.8 GB.
  The 31,355 MiB peak already contains the pool's high-water mark at threshold 100, so the net increase is smaller than
  either figure; W2 must measure the pool's held memory before choosing.

## Per routine (1 km)

| file | routine | active arrays | >= 1 MB | MB (active) | census allocs/step (threshold unset) |
| --- | --- | ---: | ---: | ---: | ---: |
| dyn_em/module_diffusion_em.F | horizontal_diffusion_s | 8 | 8 | 483.4 | 56.0 |
| dyn_em/module_diffusion_em.F | horizontal_diffusion_u_2 | 8 | 8 | 483.8 | 6.0 |
| dyn_em/module_diffusion_em.F | horizontal_diffusion_v_2 | 8 | 8 | 483.8 | 6.0 |
| dyn_em/module_diffusion_em.F | horizontal_diffusion_w_2 | 8 | 8 | 483.8 | 6.0 |
| dyn_em/module_diffusion_em.F | cal_titau_12_21 | 2 | 2 | 121.0 | 4.0 |
| dyn_em/module_diffusion_em.F | cal_titau_13_31 | 2 | 2 | 121.0 | 2.0 |
| dyn_em/module_diffusion_em.F | cal_titau_23_32 | 2 | 2 | 121.0 | 2.0 |
| dyn_em/module_diffusion_em.F | calculate_n2 | 5 | 5 | 182.0 | 3.0 |
| dyn_em/module_diffusion_em.F | cal_deform_and_div | 6 | 6 | 185.9 | 3.0 |
| dyn_em/module_diffusion_em.F | smag2d_km | 1 | 1 | 60.0 | 1.0 |
| dyn_em/module_diffusion_em.F | compute_diff_metrics | 1 | 1 | 60.2 | 1.0 |
| dyn_em/module_advect_em.F | advect_scalar_pd | 8 | 8 | 485.8 | 48.0 |
| dyn_em/module_advect_em.F | advect_scalar | 3 | 1 | 61.7 | 15.0 |
| dyn_em/module_advect_em.F | advect_u | 3 | 1 | 61.7 | 3.0 |
| dyn_em/module_advect_em.F | advect_v | 3 | 1 | 61.7 | 3.0 |
| dyn_em/module_advect_em.F | advect_w | 3 | 1 | 61.7 | 3.0 |
| dyn_em/module_em.F | rk_update_scalar | 3 | 1 | 60.0 | 18.0 |
| dyn_em/module_em.F | rk_update_scalar_pd | 3 | 1 | 60.0 | 6.0 |
| dyn_em/module_small_step_em.F | advance_w | 3 | 1 | 60.0 | 10.0 |
| dyn_em/module_big_step_utilities_em.F | curvature | 1 | 1 | 60.2 | 3.0 |
| dyn_em/module_bc_em.F | relax_bdy_dry | 1 | 1 | 60.5 | 1.0 |
| dyn_em/module_bc_em.F | relax_bdy_scalar | 1 | 1 | 62.9 | 1.0 |
| dyn_em/solve_em.F | solve_em | 59 | 57 (resolved) | 3660.6 | 2.0 |
| phys/module_radiation_driver.F | radiation_driver | 33 | 22 | 829.0 | 12.5 |
| phys/module_pbl_driver.F | pbl_driver | 23 | 23 | 1134.7 | 7.0 |
| phys/module_surface_driver.F | surface_driver | 43 | 40 | 165.7 | 1.9 |
| phys/module_shallowcu_driver.F | shallowcu_driver | 4 | 4 | 189.8 | 3.0 |
| **total** | | **245** | | **9862** | **227.4** |

Reading the census against the array list: for horizontal_diffusion_s and advect_scalar_pd (8 large arrays each) the
counts are 7 and 6 calls/step x 8 arrays, i.e. every large array is a real allocation on every call; routines with one
large array show one allocation per call. solve_em (called once per step) makes 2 real allocations per step from its 59
arrays, so most of its arrays are still served by the pool.

## Full list

Columns: array, type, declared bounds, MB at 1 km, how it reaches the GPU (`data create` / `managed-implicit` = used in
a compute construct without a data clause / `host-only`), referenced by host code, active in this build.

### horizontal_diffusion_s (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| h1avg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| h2avg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| h1 | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| h2 | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| xkxavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| zx_at_m | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| zy_at_m | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| tmptendf | real | `its:ite,kts:kte,jts:jte` | 60.00 | data create | no | yes |

### horizontal_diffusion_u_2 (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| titau1avg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| titau2avg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| titau1 | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | yes | yes |
| titau2 | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | yes | yes |
| xkxavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | host-only | no | yes |
| rravg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | host-only | no | yes |
| zy_at_u | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| zx_at_u | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |

### horizontal_diffusion_v_2 (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| titau1avg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| titau2avg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| titau1 | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | yes | yes |
| titau2 | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | yes | yes |
| xkxavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | host-only | no | yes |
| rravg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | host-only | no | yes |
| zy_at_v | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| zx_at_v | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |

### horizontal_diffusion_w_2 (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| titau1avg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| titau2avg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| titau1 | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | yes | yes |
| titau2 | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | yes | yes |
| xkxavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | host-only | no | yes |
| rravg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | host-only | no | yes |
| zx_at_w | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| zy_at_w | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |

### cal_titau_12_21 (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| xkxavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| rhoavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |

### cal_titau_13_31 (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| xkxavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| rhoavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |

### cal_titau_23_32 (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| xkxavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |
| rhoavg | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | no | yes |

### calculate_n2 (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| tmp1sfc | real | `its:ite,jts:jte` | 1.00 | data create | no | yes |
| tmp1top | real | `its:ite,jts:jte` | 1.00 | data create | no | yes |
| tmp1 | real | `its:ite,kts:kte,jts:jte` | 60.00 | data create | no | yes |
| qvs | real | `its:ite,kts:kte,jts:jte` | 60.00 | data create | no | yes |
| qctmp | real | `its:ite,kts:kte,jts:jte` | 60.00 | data create | no | yes |

### cal_deform_and_div (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| mm | real | `its:ite,jts:jte` | 1.00 | data create | no | yes |
| zzavg | real | `its:ite,jts:jte` | 1.00 | host-only | no | yes |
| zeta_zd12 | real | `its:ite,jts:jte` | 1.00 | host-only | no | yes |
| tmp1 | real | `its-2:ite+2,kts:kte,jts-2:jte+2` | 60.96 | data create | no | yes |
| hat | real | `its-2:ite+2,kts:kte,jts-2:jte+2` | 60.96 | data create | no | yes |
| hatavg | real | `its-2:ite+2,kts:kte,jts-2:jte+2` | 60.96 | data create | no | yes |

### smag2d_km (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| def2 | real | `its:ite,kts:kte,jts:jte` | 60.00 | data create | no | yes |

### compute_diff_metrics (dyn_em/module_diffusion_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| z_at_w | real | `its-1:ite,kts:kte,jts-1:jte` | 60.24 | data create | no | yes |

### advect_scalar_pd (dyn_em/module_advect_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| fqx | real | `its-1:ite+2,kts:kte,jts-1:jte+2` | 60.72 | data create | yes | yes |
| fqy | real | `its-1:ite+2,kts:kte,jts-1:jte+2` | 60.72 | data create | yes | yes |
| fqz | real | `its-1:ite+2,kts:kte,jts-1:jte+2` | 60.72 | data create | yes | yes |
| fqxl | real | `its-1:ite+2,kts:kte,jts-1:jte+2` | 60.72 | data create | yes | yes |
| fqyl | real | `its-1:ite+2,kts:kte,jts-1:jte+2` | 60.72 | data create | yes | yes |
| fqzl | real | `its-1:ite+2,kts:kte,jts-1:jte+2` | 60.72 | data create | yes | yes |
| flux_out | real | `its-1:ite+2,kts:kte,jts-1:jte+2` | 60.72 | data create | no | yes |
| ph_low | real | `its-1:ite+2,kts:kte,jts-1:jte+2` | 60.72 | data create | no | yes |

### advect_scalar (dyn_em/module_advect_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| vflux | real | `its:ite,kts:kte` | 0.12 | managed-implicit | yes | yes |
| fqx | real | `its:ite+1,kts:kte` | 0.12 | managed-implicit | yes | yes |
| fqy | real | `its:ite,kts:kte,jms:jme` | 61.44 | data create | yes | yes |

### advect_u (dyn_em/module_advect_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| vflux | real | `its:ite,kts:kte` | 0.12 | managed-implicit | yes | yes |
| fqx | real | `its-1:ite+1,kts:kte` | 0.12 | managed-implicit | yes | yes |
| fqy | real | `its:ite,kts:kte,jms:jme` | 61.44 | data create | yes | yes |

### advect_v (dyn_em/module_advect_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| vflux | real | `its:ite,kts:kte` | 0.12 | managed-implicit | yes | yes |
| fqx | real | `its:ite+1,kts:kte` | 0.12 | managed-implicit | yes | yes |
| fqy | real | `its:ite,kts:kte,jms:jme` | 61.44 | data create | yes | yes |

### advect_w (dyn_em/module_advect_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| vflux | real | `its:ite,kts:kte` | 0.12 | managed-implicit | yes | yes |
| fqx | real | `its:ite+1,kts:kte` | 0.12 | managed-implicit | yes | yes |
| fqy | real | `its:ite,kts:kte,jms:jme` | 61.44 | data create | yes | yes |

### rk_update_scalar (dyn_em/module_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| muold | real | `its:ite` | 0.00 | host-only | no | yes |
| munew | real | `its:ite` | 0.00 | host-only | no | yes |
| tendency | real | `its:ite,kts:kte,jts:jte` | 60.00 | data create | no | yes |

### rk_update_scalar_pd (dyn_em/module_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| muold | real | `its:ite` | 0.00 | host-only | no | yes |
| munew | real | `its:ite` | 0.00 | host-only | no | yes |
| tendency | real | `its:ite,kts:kte,jts:jte` | 60.00 | data create | no | yes |

### advance_w (dyn_em/module_small_step_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| mut_inv | real | `its:ite` | 0.00 | host-only | no | yes |
| rhs3 | real | `its:ite,kts:kte,jts:jte` | 60.00 | managed-implicit | no | yes |
| dampwt | real | `kts:kte` | 0.00 | host-only | no | yes |

### curvature (dyn_em/module_big_step_utilities_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| vxgm | real | `its-1:ite,kts:kte,jts-1:jte` | 60.24 | data create | no | yes |

### relax_bdy_dry (dyn_em/module_bc_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| rfield | real | `its-1:ite+1,kts:kte,jts-1:jte+1` | 60.48 | data create | yes | yes |

### relax_bdy_scalar (dyn_em/module_bc_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| rscalar | real | `ims:ime,kms:kme,jms:jme` | 62.91 | data create | yes | yes |

### solve_em (dyn_em/solve_em.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| h_tendency | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| z_tendency | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| adv_ct_indices | integer | `num_chem` | ? | host-only | yes | no |
| ru_tendf | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| rv_tendf | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| ww1 | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| wwe | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| wwi | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| wwp | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | no | yes |
| rw_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| rw_tendf | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| w_save | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| ph_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| ph_tendf | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| ph_save | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| t_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| t_tendf | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| t_2save | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| muave | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| mu_save | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| mu_tend | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| mu_tendf | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| tke_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| advect_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| alpha | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| a | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| gamma | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| c2a | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| phm | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | no | yes |
| cqu | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| cqv | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| cqw | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| pm1 | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| psim | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| psih | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| gz1oz0 | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| chklowq | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| ht_loc | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | no | yes |
| th_phy | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| pi_phy | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| p_phy | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| dz8w | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| p8w | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| t8w | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33` | 62.91 | host-only | yes | yes |
| cu_act_flag | logical | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| hol | real | `grid%sm31:grid%em31,grid%sm33:grid%em33` | 1.05 | host-only | yes | yes |
| moist_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_moist` | 440.40 | host-only | yes | yes |
| moist_old | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_moist` | 440.40 | host-only | yes | yes |
| dfi_moist_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_dfi_moist` | 62.91 | host-only | no | yes |
| dfi_moist_old | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_dfi_moist` | 62.91 | host-only | no | yes |
| scalar_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_scalar` | 62.91 | host-only | yes | yes |
| scalar_old | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_scalar` | 62.91 | host-only | yes | yes |
| dfi_scalar_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_dfi_scalar` | 62.91 | host-only | no | yes |
| dfi_scalar_old | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_dfi_scalar` | 62.91 | host-only | no | yes |
| tracer_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_tracer` | 62.91 | host-only | yes | yes |
| tracer_old | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_tracer` | 62.91 | host-only | yes | yes |
| chem_tend | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_chem` | 62.91 | host-only | yes | yes |
| chem_old | real | `grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33,num_chem` | 62.91 | host-only | yes | yes |
| max_vert_cfl_tmp | real | `:` | ? | host-only | yes | yes |
| max_horiz_cfl_tmp | real | `:` | ? | host-only | yes | yes |

### radiation_driver (phys/module_radiation_driver.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| ozflg | real | `ims:ime,levsiz,jms:jme,n_ozmixm` | ? | host-only | yes | yes |
| aero | real | `ims:ime,kms:kme,jms:jme,num_go` | ? | host-only | yes | no |
| erbe_out | real | `ims:ime,jms:jme,1:8` | 8.39 | host-only | yes | yes |
| sflxd | real | `ims:ime,jms:jme,1:4` | 4.19 | host-only | yes | yes |
| cldfra1_flag | integer | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| glat | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| glon | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| cemiss | real | `ims:ime,kms:kme,jms:jme` | 62.91 | managed-implicit | yes | yes |
| coszr | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| ozmixt | real | `ims:ime,levsiz,jms:jme` | ? | host-only | yes | yes |
| aerodt | real | `ims:ime,alevsiz,jms:jme,1:no_src_types` | ? | host-only | yes | yes |
| qc_temp | real | `ims:ime,kms:kme,jms:jme` | 62.91 | managed-implicit | yes | yes |
| qi_save | real | `ims:ime,kms:kme,jms:jme` | 62.91 | managed-implicit | no | yes |
| qc_save | real | `ims:ime,kms:kme,jms:jme` | 62.91 | managed-implicit | no | yes |
| qs_save | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| qc_cu_weight | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| qi_cu_weight | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| qs_cu_weight | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| t_1d | real | `kms:kme` | 0.00 | host-only | yes | yes |
| p_1d | real | `kms:kme` | 0.00 | host-only | yes | yes |
| dz_1d | real | `kms:kme` | 0.00 | host-only | yes | yes |
| qv_1d | real | `kms:kme` | 0.00 | host-only | yes | yes |
| qc_1d | real | `kms:kme` | 0.00 | host-only | yes | yes |
| qi_1d | real | `kms:kme` | 0.00 | host-only | yes | yes |
| qs_1d | real | `kms:kme` | 0.00 | host-only | yes | yes |
| cf_1d | real | `kms:kme` | 0.00 | host-only | yes | yes |
| cldfra_cu | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| coszen_loc | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| hrang_loc | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| mask_loc | integer | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| obscur_loc | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| qv_tmp | real | `:,:,:` | 60.00 | host-only | yes | yes |
| qc_tmp | real | `:,:,:` | 60.00 | host-only | yes | yes |
| qs_tmp | real | `:,:,:` | 60.00 | host-only | yes | yes |

### pbl_driver (phys/module_pbl_driver.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| rqncblten | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| rqnwfablten | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| rqnifablten | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| rqnbcablten | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| qke_tmp | real | `:,:,:` | 60.00 | host-only | yes | yes |
| v_phytmp | real | `ims:ime,kms:kme,jms:jme` | 62.91 | managed-implicit | yes | yes |
| u_phytmp | real | `ims:ime,kms:kme,jms:jme` | 62.91 | managed-implicit | yes | yes |
| tskold | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| ustold | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | no | yes |
| zntold | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | no | yes |
| zol | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| psfc | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| a_u | real | `:,:,:` | 62.91 | host-only | yes | yes |
| a_v | real | `:,:,:` | 62.91 | host-only | yes | yes |
| a_t | real | `:,:,:` | 62.91 | host-only | yes | yes |
| a_q | real | `:,:,:` | 62.91 | host-only | yes | yes |
| b_u | real | `:,:,:` | 62.91 | host-only | yes | yes |
| b_v | real | `:,:,:` | 62.91 | host-only | yes | yes |
| b_t | real | `:,:,:` | 62.91 | host-only | yes | yes |
| b_q | real | `:,:,:` | 62.91 | host-only | yes | yes |
| sf | real | `:,:,:` | 62.91 | host-only | yes | yes |
| vl | real | `:,:,:` | 62.91 | host-only | yes | yes |
| tke_windfarm | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |

### surface_driver (phys/module_surface_driver.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| v_phytmp | real | `ims:ime,kms:kme,jms:jme` | 62.91 | managed-implicit | yes | yes |
| u_phytmp | real | `ims:ime,kms:kme,jms:jme` | 62.91 | managed-implicit | yes | yes |
| qgh | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| chs | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| cqs | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| cpm | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| chs2 | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| cqs2 | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| xland_ctsm | real | `ims:ime,jms:jme` | 1.05 | host-only | no | yes |
| xice_save | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| profile_noahmp_time | double | `0:2` | 0.00 | host-only | yes | no |
| gswsave | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| psim_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| psih_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| gz1oz0_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| akms_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| u10_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| v10_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| th2_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| q2_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| ust_urb2d | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| hfx_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| qfx_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| lh_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| qsfc_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| tsk_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| znt_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| chs_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| chs2_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| cqs2_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| cpm_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| flhc_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| flqc_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| qgh_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| pblh_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | no | yes |
| ust_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| qz0_sea | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| tsk_local | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| q_ref2m | real | `ims:ime,1:maxpatch,jms:jme` | ? | host-only | yes | yes |
| hfxold | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| qfxold | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| irrigation_channel | real | `ims:ime,jms:jme` | 1.05 | managed-implicit | yes | yes |
| smois_tmp | real | `:,:,:` | ? | host-only | yes | yes |
| tslb_tmp | real | `:,:,:` | ? | host-only | yes | yes |

### shallowcu_driver (phys/module_shallowcu_driver.F)

| array | type | bounds | MB | GPU access | host touch | active |
| --- | --- | --- | ---: | --- | --- | --- |
| tmppratesh | real | `ims:ime,jms:jme` | 1.05 | host-only | yes | yes |
| tke_scr | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| kth_scr | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |
| bbls_scr | real | `ims:ime,kms:kme,jms:jme` | 62.91 | host-only | yes | yes |

