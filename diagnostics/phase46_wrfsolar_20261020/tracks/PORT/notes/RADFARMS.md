# RADFARMS (phase 46 stages 2 RADRES + 3 FARMS), 2026-10-20

Tree: `tracks/PORT/tree/WRFV4.8.0`. Base: phase 44 COMBINED2. Patch: `notes/RADFARMS.patch` (`diff -u` of both files).

## Files changed
- `phys/module_ra_farms.F`
- `phys/module_radiation_driver.F`

## module_ra_farms.F
- New `Farms_driver_resident` (public): same argument list as `Farms_driver`; one
  `!$acc parallel loop gang vector collapse(2) default(present)` over (j,i), one thread per column.
  - `rhodz/re_*_k(kms:kme)` automatics and the array-section actuals (`qv(i,:,j)`, `qc+qi+qs`) are gone:
    two in-kernel `loop seq` k loops (k = kts..kte-1, the Integrate_* range) over the 3-D arrays.
    Loop 1: the five 1-var integrals (pmw, lwp, iwp, swp, qc+qi+qs); loop 2: the four 2-var integrals
    (re_cloud/re_ice/re_snow paths, cldfra_h), each only when its 1-var integral > 0 (as before).
    Independent accumulators; each keeps the original term (`var*rhodz`, `var1*var2*rhodz`), the original
    `rhodz = rho*dz8w/(1.+qv)` and ascending k order. The re_*_k clamp (has_req*, CLDFRA>0, thresholds)
    is applied per k. Divisions by q_aux, tau, beta and the FARMS call unchanged.
  - FARMS outputs go to local scalars, then stored to swdown2 ... swddnic2 (same mapping as before).
  - `has_req*` and `int(julian)` copied to local scalars before the kernel.
- `FARMS`, `SUNEARTH`, `CLEARSKYALL`, `CLEARSKY`, `BIRD`, `WATERMODEL`, `ICEMODEL`, `Integrate_1var/2var`:
  `!$acc routine seq`; scalar intent(in) dummies `VALUE` (rule 3). Bodies unchanged. Fixed-size locals only
  (`mu/angle/aa(10)`). Module constants are PARAMETERs (no declare needed).
- `Farms_driver` (host) unchanged; still used when residency is off.

## module_radiation_driver.F
- `residency_supported`: `swint_opt` in {0,2}, `solar_opt_local` in {0,1}, `aer_opt` in {0,1}
  (was == 0 each). All other conditions unchanged.
- `coszen_loc/hrang_loc` (automatic) -> module `rad_coszen_loc/rad_hrang_loc` (SAVE allocatable, realloc
  pattern; `rad_coszen_loc` `enter data create`), allocated only when `swint_opt` is 1 or 2 (their only users).
  `radconst` + `calc_coszen` stay on the host; `!$acc update device(rad_coszen_loc)` after the residency
  decision when `residency_supported .and. swint_opt == 2`.
- Deng block (`shcu_physics == 5`, cldfra = max(cldfra_sh, cldfra), qc += cw_rad):
  `parallel loop collapse(3) if(residency_supported) default(present)`.
- `aer_opt = 1`: `aer_time_int(..., residency_acc)`: device copy of the time-interpolation loop
  (`collapse(4) default(present)`) when residency is on, original host loop otherwise.
  New `aer_p_int_resident` (called when residency is on; `aer_p_int` otherwise): pattern of
  `ozn_p_int_resident`; kernel 1 fills the reversed hPa column into persistent `rad_aer_pmid`
  (ims:ime,kms:kme,jms:jme, enter data); kernel 2 gang per (s,j), vector per i, `kkstart`/`kount` via
  min/+ reductions, `found` replaces `goto 35`, interpolation index in persistent `rad_aer_kupper`
  (ims:ime,jms:jme,no_src); non-monotonic data -> `reduction(max:aer_bad)` -> same `wrf_error_fatal`
  on the host after the kernel; kernel 3 `totaod` per column, s outer / k inner (original order).
  Same expressions as aer_p_int.
- FARMS block: `aer_opt` case 0 / case 1 2-D fills and the `couple_farms` copy
  (`swdown = swdown2`): `collapse(2) if(residency_supported) default(present)`. FARMS call:
  `farms_driver_resident` when `residency_supported .and. .not.(pert_farms .and. multi_perturb == 1)`,
  host `farms_driver` otherwise (EPS hooks are host routines). Call position unchanged (after the cloud /
  Deng modification of qc/qi, before the restore).
- Solar diag `qc_tot/qi_tot` copies: `collapse(3) if(residency_supported) default(present)`.
- Already on device before (unchanged): Solar_step qc/qi backup, rad_qc_temp, CLDFRA zero, cal_cldfra1,
  BL clouds, qc/qi restore, accumulations, cldt.

## Production configs (swint_opt=0, solar_diagnostics=0, aer_opt=0, no Deng)
Executed statements unchanged: the residency boolean has the same value; every new block is behind
`swint_opt`, `aer_opt==1`, `solar_opt_local==1` or `shcu_physics==5`; only the (unused) automatic
coszen_loc/hrang_loc left the stack frame. Configs that were already resident with `shcu_physics=5`
now run the Deng block on the device (max/add only: exact).

## Stays on host (and why)
- `radconst`, both `calc_coszen` calls (sin/cos/acos; device libm broke identity before). With FARMS or
  solar diagnostics the Solar_step runs every step, so `grid%coszen/hrang` and `rad_coszen_loc` are written
  on the host every step (2-D page migration each step).
- Existing Solar_step eclipse-zero kernel writes automatic `obscur_loc/mask_loc`: implicit copyout of two
  2-D arrays, now every step (unchanged code, small cost; follow-up candidate).
- EPS (`pert_farms`, `multi_perturb=1`) hooks and FARMS in that case; out-of-envelope options
  (swint_opt=1, aer_opt 2/3, icloud 2/3, aercu, icloud_cu, eclipse) keep their host branches.
  KFCUP (`cldfra_cup`) and BMJ feedback blocks are reachable with residency but are host loops already in
  the base (not part of the WRF-Solar reference; not touched).

## Uninitialised locals
None read before written in the new code. WATERMODEL/ICEMODEL set `Ruucld`/`Ptau` by two complementary IFs
(a NaN input leaves them undefined, same as the host original).

## Transcendentals moved to device (FARMS only)
acos (PI, Z), cos/sin (SUNEARTH, BIRD cos(Z*degrad)), real `**` (R1**-0.5, BIRD powers, WATERMODEL/ICEMODEL
solarangle powers, (log10 diff)**2.0, beta = aod*(1000/550)**(-angexp)), exp, log10, sinh.
The driver loops (Deng, copies, aer interpolation) contain no transcendentals.
Host FARMS helpers now carry VALUE/routine seq: only non-resident FARMS configs use them (not production).

## Compile check (cc1.sh, cc dir `tracks/PORT/cc_RADFARMS`; base in `cc_RADFARMS/base`)
- module_ra_farms.F: rc=0, warnings 0 (base 0), severe 0, implicit copy 0.
- module_radiation_driver.F (after farms, same cc dir): rc=0, warnings 0 (base 0), severe 0,
  implicit copy 111 (base 110; +1 = scalar `aer_bad` reduction, same as `oz_bad` in ozn_p_int_resident).
  New kernels show `Generating default present(...)`, no implicit copy of arrays.
- SASS (cuobjdump): 0 malloc/free in both objects.
- Phase-29 by-ref scanner (`--loose`, both files): 0 candidates.

## Risks / run-time checks
1. G-off: production 5 km ocean + coast 3 steps and CONUS 2 h md5 = base.
2. `default(present)` relies on managed memory for every actual (grid arrays, moist slices, i1 dz8w,
   `aerod(:,:,:,P_ocarbon:P_upperaer)` contiguous section). Check rsl for
   "data in PRESENT clause was not found" in the aer_opt=1 and FARMS arms.
3. Arms vs stage-0 host-fallback reference (restart 12 UTC -> 14 UTC):
   S_diag (solar_diagnostics=1): byte identical expected (copies only).
   S_aer (aer_opt=1): aerod/AODTOT interpolation a*f1+b*f2 and (a*dpl+b*dpu)/(dpl+dpu): device FMA may
   differ <=1 ULP from host -> if not identical, G-1 on aerod/aodtot.
   S_farms (swint_opt=2, couple_farms=.false.): prognostics byte identical; SWDOWN2/SWDDNI2/SWDDIF2/
   SWDDIR2/SWDOWNC2/SWDDNIC2 differ (device libm) -> shared-libm oracle / GPU-vs-GPU (decision).
   couple_farms=.true.: G-rep only (SWDOWN feeds the LSM).
   Deng arm (shcu_physics=5): cldfra/qc into RRTMG identical to host (max/add).
4. G-rep for all arms (FARMS kernel has no reductions across threads; aer kernels use integer reductions).
5. nsys on a non-radiation step with WRF-Solar options: radiation_driver should show only the
   calc_coszen host loops (coszen, rad_coszen_loc) and the obscur_loc/mask_loc copyout, no 3-D faults.
