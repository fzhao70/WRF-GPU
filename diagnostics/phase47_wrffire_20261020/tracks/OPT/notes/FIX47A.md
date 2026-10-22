# FIX47A (phase 47 OPT): fire step launch/sync reduction, 2026-10-20
Files (OPT tree, phys/): module_fr_fire_util.F, module_fr_fire_driver.F, module_fr_fire_driver_wrf.F. Patch vs PORT: FIX47A.patch.

## Changes
1. Deferred NaN check (profile cand. 2). `fire_nan_check_begin` (start of fire_driver_em_step) zeroes device `nan_flag(3,2048)` (async);
   `print_3d_stats_d`/2d with fire_print_msg==0 and deferral on: records stage id + name (host table `nan_name`), launches ONE async kernel
   (atomic write of flag 1=NaN, 2=+Inf, 3=-Inf), NO wait, NO host read. `fire_nan_check_end` (end of step, after the last stage; one
   wait + one `update host`) crashes with `NaN detected in <name>` for the first stage in call order with NaN or (+Inf and -Inf both);
   that is exactly "sum is NaN", the old test (plain +Inf alone passed before and still passes). fire_print_msg>0 -> old host path unchanged;
   calls outside the step or past 2048 stages -> old path. Difference: crash is raised at the end of the step, not at the stage, and the
   old "(i,k,j) = value" detail line is not printed; a different crash/check earlier in the same step (e.g. fuel_left) may fire first on NaN input.
2. continue_at_boundary_d: 4 strips + 4 corners in ONE kernel (one `parallel` with 5 gang-vector loops, empty trip count for strips not on the
   tile). Writes (cols ids-1/ide+1, rows jds-1/jde+1, corners) never overlap any read (cols ids,ids+1,ide,ide-1 / rows jds..; tile ranges never
   reach ids-1/ide+1/jds-1/jde+1), so host order x,y,corners is irrelevant. 5 launches -> 1 per call (53 -> ~11/step); messages and itso/iteou/... outputs unchanged.
3. interpolate_atm2fire_dw: kernels 13 -> 7 (+1 conditional): (a) NaN init of ua/va/altub/hgtu/hgtv + altw fused (altw = value inside its range else NaN, same cell),
   (b) altub+altvb over the bounding box with range guards, (c) hgtu+hgtv same, (d) u and v log interpolation fused (bounding box, guards),
   (e) the two edge copies (ua(itsu-1,j), va(i,jtsv-1)) fused, (f) the first uah/vah copy runs only if fire_print_file/=0 and id>0 (its only reader
   write_array_m returns otherwise; the second copy overwrites the same range), (g) unchanged: continue_at_boundary_d x2, interpolate_2d_d x2, zcoupling, second uah copy.
   Statements/order of arithmetic unchanged.
4. Waits: the NaN-check waits were the only removable ones. The remaining `!$acc wait(1)` in the step are reduction scalar reads (tbound, ignited, errkey, nbad, perim)
   or precede host-path code; none removed.

## Checks
cc1.sh rebuild order util, phys, core, model, atm, driver, driver_wrf (needed a private main/*.mod dir without the stale module_fr_fire_*.mod; cc1.sh as shipped
resolves module_domain's dependency to tree main/module_fr_fire_util.mod = stale, lead's build regenerates it): all rc=0, 0 NVFORTRAN-W, 0 severe;
implicit copy: only the old reduction scalar `bb` (util), no new. scan_byref --loose: 0 candidates (util, driver, driver_wrf).

## Test for lead (not run)
case_hill fire on (ifire=2), PORT binary vs OPT binary, 1 GPU and 4 GPU (2x2), fire_print_msg=0 (deferred path active) and one short arm fire_print_msg=1 (old path):
wrfout byte identical (cmp), repeat each OPT arm once; timing: step time + nsys launch count/syncs per step (expect 27 fewer syncs, ~45 fewer launches in the continue_at_boundary groups, ~6 fewer in atm2fire).
Optional NaN test: set one wind value NaN in a restart/short run, expect `NaN detected in wind U in` at the end of the first fire step.
