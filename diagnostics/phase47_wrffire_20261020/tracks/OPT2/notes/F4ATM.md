# F4ATM notes (phase 47 OPT2, 2026-10-21)

Files: dyn_em/module_big_step_utilities_em.F (w_damp), dyn_em/module_diffusion_em.F (cal_deform_and_div). Patch: F4ATM.patch (vs OPT).

## Diagnosis (data: PORT/profile runs/7890729/pfonu rank0.sqlite, phase48 runs/7890679/sfs1)
horizontal_pressure_gradient (hpg), cal_deform_and_div, calculate_n2 are already device kernels. Their GPU faults are
false sharing on 2-3 hot 64 KB pages (hpg: 3 pages, ~99% of 177k faults on 2; cal_deform_206: 1 page; n2_1780: the
page next to cal_deform's), each migrating HtoD + DtoH 672x per 224 steps (= 3/step) or 223x (= 1/step), kind "Page fault":
the pages hold small 1-D grid arrays / solve_em scalars that the GPU reads and the host writes/reads.
Host touches (CPU fault lines in nsys): w_damp .f90:2772 (`max_vert_cfl = 0.` host store, 3/step = 3 RK calls) and
cal_deform_and_div .f90:171 (`cft2 = -0.5*dnw(ktes1)/dn(ktes1)`, host read of dn/dnw, 1/step). Page counts match.
The same dn/dnw page explains calculate_n2_1780 (5400 faults on 0x...c007000 next to cal_deform's 0x...c000000) in the LES run.

## Changes
1. w_damp (GPU path, `#if WRF_OPENACC`): no host store of max_vert_cfl/max_horiz_cfl unless
   `config_flags%use_adaptive_time_step .OR. some1>0` (only readers: solve_em lines 1056-1068 under use_adaptive_time_step,
   and the some1>0 debug message). Initial zeroing kept only for non-OPENACC builds. Kernel now uses local polar_loc /
   wdamping_loc instead of config_flags (removes implicit copyin(config_flags) of the whole TYPE per launch).
   Production: with adaptive dt on the stores execute exactly as before; with it off the dummies are never read: outputs identical.
2. cal_deform_and_div: cft2/cft1 (2 statements, unchanged) wrapped in `!$acc serial copyout(cft1,cft2)`, so dn/dnw are not
   read on the host. This is a production path (km_opt=4 etc.): arithmetic is mul/div/sub only (no FMA), device fp32 div is IEEE
   (no -Mfpapprox), so expected byte identical; lead must confirm on CONUS. Cost: one 8-byte sync copyout (~10 us) vs a page ping-pong.
   Second occurrence (cal_helicity, host-only routine at ~8035) left untouched.

## Not fixed / found
- hpg itself needs no change (no host loop, no branch: open_xs/ys, specified, polar, top_lid only set bounds / dpn on device).
- w_damp's loop is already device; the "host loop" is the two dummy stores.
- cc_F4ATM: rc=0, 0 warnings, 0 severe; implicit_copy 396 (base 396) utilities, 416 vs base 415 diffusion (dn/dnw 1 element copyin). Scanner 0 candidates.
- Remaining CPU fault in the proxy: advect_v .f90:2949 (module_advect_em, not my file) and sfclayrev_187 (1 hot page 0x...50090000, 619
  faults, only sfs_opt>0): not in cal_deform/hpg files; likely a host read/write of a small array in sfs_driver / NBA host code
  sharing the page with a sfclay input; needs CPU fault PC (nsys CPU faults in LES run have no source line). Not changed.
- Uninitialised: none added (dummies simply not defined when unused).

## Test for lead
Rebuild OPT2; (1) hill_simple fire off/on OPT2 vs OPT wrfout byte identical + step time (expect GPU faults at hpg 1400 -> ~0,
cal_deform_206 ~0, n2 ~0; ~1.4 ms/step); re-run uvm_faults.py. (2) em_les phase 41 sfs1 OPT2 vs OPT byte identical. (3) CONUS production
(use_adaptive_time_step on and off if possible) identical. Compare all wrfout fields.
