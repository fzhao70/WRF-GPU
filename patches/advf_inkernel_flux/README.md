# ADVF2: in-kernel face fluxes for 5th-order advection (applied to dyn_em/ 2026-10-01)

`module_advect_em.patch` was applied to `dyn_em/module_advect_em.F` on 2026-10-01 (commit after 801789522); the patch
is kept as the record of the change against the B10 source. The production binary is NOT rebuilt here: the next
production build picks it up from HEAD and must be A/B checked against the production binary before staging.

    # already applied; to re-apply on a B10-era source: patch -p1 < patches/advf_inkernel_flux/module_advect_em.patch
    sha256sum dyn_em/module_advect_em.F                               # 700515b18452aa60...

## What it changes
Horizontal order 5 branch of `advect_scalar`, `advect_u`, `advect_v`, `advect_w` (the `h_*_adv_order = 5` default):
* y: the face-flux kernel (writes the 3-D `as_/au_/av_/aw_fqy` array) and the divergence kernel become one
  `collapse(3)` kernel that evaluates the fluxes at faces j and j-1 in registers. The polar path keeps the
  original two kernels.
* x: the kernel with a gang-private `fqx(i,k)` row becomes one `collapse(3)` kernel that evaluates the fluxes at
  faces i+1 and i per thread.
* Every face value reproduces the original assignment sequence (same expressions, same IF precedence): upstream
  `ub`/`vb` at specified boundaries (u, v), the fixed east-face operands of `advect_v`, the separate `k=ktf+1`
  statements of `advect_w`. Each face flux is computed twice (once per neighbour cell).
* `advect_scalar_pd` is not changed: its positive-definite limiter rescales outgoing fluxes from the stored arrays.

## Evidence (tracks under diagnostics/phase20_whole_fix_20260929/tracks, 4xA100, palindrome A/B in one job)
ADVF = `advect_scalar` only (wrf.exe 3b35c2a3); ADVF2 = ADVF + `advect_u/v/w` (wrf.exe d8804de6); base B10 (6286c4bc).

| case | job | B10 mean step | ADVF2 mean step | ordinary step | wrfout vs B10 |
| --- | --- | ---: | ---: | ---: | --- |
| 5 km | 7665506 | 0.07928 s | 0.07576 s (-4.44%) | -6.15% | byte identical |
| 2.5 km | 7665507 | 0.16196 s | 0.15504 s (-4.27%) | -5.72% | byte identical |
| 1 km (pool threshold 100) | 7665508 | 0.4231 s | 0.4100 s (-3.10%) | -3.57% | byte identical |
| 1 km (threshold unset) | 7665508 | 0.4260 s | 0.4127 s (-3.12%) | -3.59% | byte identical |

ADVF alone: 5 km mean -3.05% (7664878), 2.5 km -2.55% (7665384), 1 km -1.49% (7664879), all byte identical;
7-day 5 km 43/43 wrfout byte identical to COMB2 (7665383, wall 1376 s; B10 7-day 1414 s, different job).
ADVF2 7-day 5 km (job 7665908): 43/43 wrfout byte identical to COMB2, wall 1359 s (B10 7-day 1414 s, different job).

The 1 km effect is 1.6x that job's floor (0.008 s, the largest span of any arm); both threshold settings agree.
Origin: WOOF porting lesson 4 ("compute fluxes inside the tendency kernel"). Lessons 12 (local memory) and 14
(error-only host readbacks) were measured the same day and failed their 1% gate:
`diagnostics/phase20_whole_fix_20260929/lesson12_lmem/AUDIT.md`, `.../lesson14_hostsync/CENSUS.md`.
