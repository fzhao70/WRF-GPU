# F3TG: Truncated Gaussian (fire_sfc_flx=1, fire_smk_scheme=1) device port, 2026-10-21
File: phys/module_fr_fire_atm.F only (tree OPT2). Patch vs OPT: notes/F3TG.patch. Nothing built or run.

## Selector (no other file touched)
Callers (driver.F, driver_wrf.F) are unchanged: scheme 0 still goes to the old _d routines, TG goes to the host
entry points `add_fire_tracer_emissions` / `fire_tendency`. These now dispatch at their top: `fire_tg_device()`
(default true) -> new device routines and return. Environment variable `WRF_FIRE_TG_HOST` (any value, read once)
forces the fixed HOST TG path. Callers already do `!$acc wait(1)` before those host entries.
Default sfc_flx=0 / smk=0: statements unchanged (only an `if (fire_sfc_flx==1)` test added before the zeroing).

## New routines
- tg_dist_d: collapse(3) kernel, same statements as tg_dist; phi_a/phi_b (tanh) on host as before.
- fire_tendency_tg_d: zero kernel, tg_dist_d, TG hfx/qfx kernel (collapse 3), tendency kernel (copy of dw kernel);
  scratch fs_hfx, fs_qfx (util) + fs_prop_h (atm, persistent via fire_scratch3d).
- add_fire_tracer_emissions_tg_d: tg_dist_d + collapse(2) (j,k) kernel, ir*jr sum in host order per (i,k,j);
  tracer(ims,kms,jms,p_fire_smoke) passed as a 3-D dummy.
Transcendentals now on device: tanh (x2 per point), `xi**2`, `xi**3`, `tanh()**2`; host phi_a/phi_b unchanged.

## Upstream fixes (host AND device)
1. fire_tendency TG branch used uninitialised z_w: now `z_w = z_at_w(i,k,j) - zs(i,j)` (identical to sfc_flx=0).
2. tg_dist used uninitialised z_w (xi): same definition, height of w-level k above ground.
3. TG heat flux `hfx` used canqfx: now canhfx (vapour flux keeps canqfx, which was intended).
4. tg_dist dummy `prop(i_st:i_en,k_st:k_en,j_st:j_en)` vs actual `prop_heat/prop_smk(its:ite,kts:kte,jts:jte)`:
   dummy now declared with the callers' bounds (tg_dist gets extra args its,ite,kts,kte,jts,jte; only atm.F calls it).
   Old code shifted every index whenever its<i_st (domain-edge tiles) or kte>k_en.
## Kept bug-for-bug
`do i=i_st,i_st` in smoke emission: kept for TG as for scheme 0 (same loop, consistent with the prior decision; fixing
is a one-line change `i_st` -> `i_en` in both the host loop and add_fire_tracer_emissions_tg_d, and in the _d scheme 0 routine).
Note TG smoke therefore emits only in the first column of each row; flag to the user.
Other upstream oddity left: TG fact_c above z1can uses prop_heat (not an exponential); intended formula unknown.
No uninitialised local remains in these paths (z_w set; prop fully set over i_st:i_en,k_st:k_en,j_st:j_en before use).

## Compile check (derecho login via ssh; casper login lacks cray-mpich so cc1.sh gives rc=127 there)
util then atm, OPT2 vs OPT base: rc=0, NVFORTRAN-W 0 (base 0), severe 0, implicit copies atm 0 (base 0; util 1 = base 1).
Scanner scan_byref --loose: 0 candidates.

## Test for the lead (case_hill, tracer_opt=3, fire on)
Arms: (A) OPT binary, fire_sfc_flx=1 + fire_smk_scheme=1: old buggy host (garbage z_w, canqfx; expect junk/undefined);
(B) OPT2 binary with WRF_FIRE_TG_HOST=1: fixed host; (C) OPT2 default: device. Compare B vs C: rthfrten, rqvfrten,
tracer fire smoke, T/QVAPOR wrfout; differences allowed only from tanh/pow device-vs-host libm (expect ~1e-7 relative).
Also run (D) OPT2 with sfc_flx=0, smk=0: must be byte identical to OPT. Optional: sfc_flx=1 with smk=0 and vice versa.
