# S2RAD: radiation residency for swint_opt=1, aer_opt=3 (+mp=28), aer_opt=2, icloud=3 (phase 46 E1/E3/E4/E5), 2026-10-21

Tree: `tracks/T2/tree/WRFV4.8.0`. Reference: `tracks/OPT/tree` (both files were identical to OPT before this work).
Patch: `notes/S2RAD.patch` (`diff -u` vs OPT of both files). Compile-check dir: `tracks/T2/cc_S2RAD/`.

## Files changed
- `phys/module_ra_aerosol.F`
- `phys/module_radiation_driver.F`

## Selector / residency changes (module_radiation_driver.F)
`residency_supported` now also accepts `mp_physics == 28`, `icloud == 3`, `swint_opt == 1`, `aer_opt == 2/3`
(was mp 6/8, icloud 1, swint 0/2, aer 0/1). New: for aer_opt 2/3 residency also needs `aod5502d, angexp2d,
aerssa2d, aerasy2d` present (always true for em). Every configuration resident before keeps the same value; for
them every new block is behind `swint_opt == 1`, `aer_opt == 2/3`, `icloud == 3` or the extended
`(swint_opt == 1 .or. swint_opt == 2)` update condition (same statement for swint_opt = 2). The aerosol
DEALLOCATE block is now `IF (residency .and. aer_opt 2/3) nullify ELSE <original 3 lines>`.
mp=28: no other mp-specific code in the driver; re_cloud/ice/snow come from the Thompson kernel as for mp=8;
cal_cldfra1 was already an unconditional device kernel.

## Per option
**E1 swint_opt=1.** `update_swinterp_parameters` and `interp_sw_radiation` got an optional `residency_acc`
argument (pattern of aer_time_int) and one `parallel loop collapse(2) if(use_device) default(present)` each;
bodies unchanged. The itimestep=1 Bx/bb/Gx/gg zero loop: `collapse(2) if(residency_supported)`.
`!$acc update device(rad_coszen_loc)` now also for swint_opt=1 (calc_coszen stays on the host).

**E3 aer_opt=3.** New `gt_aod_resident` (driver): one collapse(3) kernel; the three element-wise loops of gt_aod
fused per (i,k,j), AOD_wfa/ifa/bca 3-D automatics -> per-thread scalars; `lookup_tabl` -> module PARAMETER
`gt_lookup_tabl(8,4,3)`, `rh_arr` -> `gt_rh_arr` (generated from the source assignments, checked bitwise equal
to the original values: 0 mismatches). `wif_input_opt` -> local scalar. taod5502d zero + k-sum: collapse(2)
kernels, k ascending (original order). `calc_aerosol_rrtmg_sw_resident` (with taod5503d) and the
`aod5502d = taod5502d` copy (collapse(2) if(residency)).

**E4 aer_opt=2.** New `calc_aerosol_rrtmg_sw_resident` (module_ra_aerosol.F), same argument list (2-D fields
non-optional). Same select cases / host messages / fatal checks. Kernels: calc_relative_humidity (collapse 3),
aod550 fill, angexp case 1 (aod_rate per band computed on the HOST as before, then a copyin'd 14-element
array), case 2 (per column, seq band loop), case 3 = calc_spectral_aod_rrtmg_sw (collapse 2, or collapse 3
over (j,i,kk) with aod5503d) + angexp2d (with aod5503d: per (i,j), k ascending = original accumulation order),
tauaer copy (aod5503d) or aod_profiler (per column, z2d -> persistent rs_z, htoa scalar), ssa/asy cases 1-3
(calc_spectral_ssa/asy_rrtmg_sw as collapse(3) kernels; 2-D band mean per column, nb ascending).
minval/maxval of auxinput fields -> `rs_minmax2d` device min/max reductions over the whole (ims:ime,jms:jme)
array, as minval/maxval (exact). LUTs (raod/ssa/asy, rhs, lower/upper_wvl) -> module PARAMETERs `rs_*`
(generated from the DATA statements, bitwise equal). Automatic rh/aod550spc/aod550spc3d -> persistent module
scratch `rs_rh/rs_aod550spc/rs_aod550spc3d/rs_z` (enter data, realloc on bounds change).
Driver: the per-call ALLOCATE/DEALLOCATE of tauaer_sw/ssaaer_sw/asyaer_sw (aer_opt 2 RRTMG case and aer_opt 3)
-> pointers to persistent module TARGET arrays `rad_tauaer_sw/rad_ssaaer_sw/rad_asyaer_sw` (14 bands, enter
data, `rad_aer_sw_persistent`), nullified at the end of the radiation step. `aod5503d = tauaer_sw(...,10)`:
collapse(3) if(residency). auxinput15 (aer_*_opt=2) stays host I/O. The Goddard path is untouched.

**E5 icloud=3.** New routine-seq `cal_cldfra3_col_dev` (gather one column into fixed-size locals, call, scatter
back), `cal_cldfra3_dev`, `find_cloudLayers_dev`, `adjust_cloudIce_dev/H2O_dev/Final_dev`: host statements,
scalar inputs VALUE, automatic column arrays -> `cf3_kmax` = 128 fixed size, `entrmnt=0.5` initialiser (implicit
SAVE) -> assignment, debug_flag/debugfl blocks dropped (always .false.), the wrf_debug(150) high-tropopause note
dropped, wrf_debug(0)+wrf_error_fatal -> ierr. Column loop: `parallel loop collapse(2) default(present)
reduction(min:cf3_err)`; on error the first failing column is replayed with the host cal_cldfra3 (same
messages, fatal). Device path only when `residency_supported .and. kte <= cf3_kmax .and. .not.(pert_cld3 .and.
multi_perturb == 1)` and `get_wrf_debug_level < 150` (so the per-column wrf_debug(150) WRITEs of the host loop
are no-ops); otherwise the original host loop. Deng (shcu_physics=5) is excluded by check_a_mundo, not here.
`find_cloudLayers_dev`: loop-carried DO WHILE locals `k, k_cldb, k_cldt, in_cloud` VOLATILE (rule 4).

## Stays on host (why)
radconst/calc_coszen (sin/cos/acos, as RADFARMS); namelist checks and wrf_debug/wrf_error_fatal messages;
aer_angexp_opt=1 aod_rate (scalar, host libm); auxinput15 reads; icloud=3 with EPS cld3 perturbation, debug
level >= 150 or kte > 128; all non-resident configurations (original code).

## Uninitialised locals / upstream
No new reads before writes. gt_aod `unit_bext4`/`AOD_bca` are unset when wif_input_opt /= 2 and not read (as host).
`rs_aod550spc3d` holds stale values only if aod5503d is present with aer_angexp_opt /= 3 (unreachable: taer_angexp_opt
is the PARAMETER 3; host reads an uninitialised automatic there). No UB fixed: `do while ((ii<=8).and.(rh>rhs(ii)))`
never reaches ii=9 because rh <= 99 = rhs(8); angexp2d (aer_opt 3) reads p(i,kte+1,j) = p_hyd at kme (in bounds,
same memory on both paths).

## Transcendentals now on the device (only with the new options)
swint_opt=1: log, real** (update_swinterp_parameters), real** (interp_sw_radiation).
aer_opt=2/3: exp (relative humidity; aod_profiler), log (angexp2d for aer_angexp_opt=3; aod_rate for =2),
real** (aod_rate for aer_angexp_opt=2). gt_aod: none (rslf is a polynomial; nint exact).
icloud=3: log10 (cal_cldfra3), real** (theta in find_cloudLayers); sqrt is IEEE-exact. No reassociation.

## Compile check (Casper login: Derecho environment.sh cannot load there; `cc_S2RAD/cc1_casper.sh` = cc1.sh with
nvfortran 25.9 (same install) instead of mpif90, identical flags)
- module_ra_aerosol.F: rc=0, warnings 0 (base 0), severe 0, implicit copy 1 (base 0) = scalar `lmin,lmax`
  reduction in rs_minmax2d.
- module_radiation_driver.F (after aerosol, same dir): rc=0, warnings 0 (base 0), severe 0, implicit copy 112
  (base 111) = scalar `cf3_err` reduction. All new kernels `default present`; no array implicit copy.
- SASS: 0 malloc/free in both objects. icloud=3 column wrapper frame 6336 B/thread (fixed local arrays).
- Phase-29 by-ref scanner (`--loose`, both files): 0 candidates.

## Risks / run-time tests for the lead (CONUS, RUNH as phase-46 arms; T2 bin vs OPT bin = host path)
1. G-off: production configs byte identical (CONUS default arm, 5 km ocean + coast short gates) and the phase-46
   OPT arms (FARMS/solar_diag/aer_opt=1/Deng) byte identical to OPT.
2. `t2_swint1`: `swint_opt=1`. Compare SWDOWN, GSW, SWDDIR, SWDDNI, SWDDIF, BB, BX, GG, GX (+ T2/TSK via LSM).
   Expect G-1 (device log/**).
3. `t2_aer2`: `aer_opt=2`, all aer_* at defaults (aer_type=1, *_opt=1, vals 0.12/1.3/0.85/0.90). Compare AOD5502D,
   ANGEXP2D, AERSSA2D, AERASY2D, AOD5503D (if in history), SWDOWN, GSW, RTHRATEN. Expect G-1 (exp in aod_profiler).
   Optional `t2_aer2s`: `aer_angexp_opt=3, aer_ssa_opt=3, aer_asy_opt=3` to exercise the spectral kernels.
4. `t2_cld3`: `icloud=3` (shcu_physics=0, debug_level 0). Compare CLDFRA, SWDOWN, GLW, OLR, RTHRATEN; QCLOUD/QICE are
   restored after radiation (prognostics change only via radiation). Expect G-1 (log10/** on device).
5. `t2_mp28_aer3` (after S1): `mp_physics=28, aer_opt=3`. Compare TAOD5502D, AOD5502D, ANGEXP2D, AERSSA2D, AERASY2D,
   SWDOWN, GSW. gt_aod itself should match host to FMA (no libm); differences from exp/log as above + S1's mp=28.
6. Each T2 arm twice (repeat identity). grep rsl for "PRESENT clause was not found" (default(present) relies on
   managed memory for grid/scalar slices and the persistent arrays).
7. icloud=3 kernel uses ~6.3 KB local memory per thread (cf3_kmax=128): watch device memory in memory-tight cases.
