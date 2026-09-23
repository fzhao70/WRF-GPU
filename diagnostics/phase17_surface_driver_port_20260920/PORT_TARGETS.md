# Phase 17 — line-anchored port targets in the three candidate files

Static analysis only. Nothing here is built, run or installed. Every line number is against
**HEAD `162a6d212`** and must be re-anchored with `git show HEAD:<file>` before a patch is cut,
the way `patches/phase17_surface_driver_port/make_candidate.py` already does.

Configuration assumed throughout: `mp_physics=6`, `cu_physics=0`, `ra_lw/sw_physics=4`,
`bl_pbl_physics=1`, `sf_sfclay_physics=1`, `sf_surface_physics=4`, `icloud=1`,
`fractional_seaice=0` (default, absent from the namelist), `sf_urban_physics=0`,
`grav_settling=0`, `slope_rad=0`, `aer_opt=0`, `aercu_opt=0`, `swint_opt=0`, `solar_opt=0`,
`icloud_cu=0`, `sf_surf_irr_scheme=0`, `ifire=0`, `cu_diag=0`.

Read `STATIC_SCAN.md` first for the method and the whole-model context.

---

## A. `phys/module_surface_driver.F`

63 host nest heads; **13 execute here.** `PLAN.md` says 21 — the difference is candidate 02,
and candidate 02 is wrong. See A.3.

### A.1 Four elementwise loops — already written as candidate 01

| HEAD line | loop head | directive to insert on the line above |
| ---: | --- | --- |
| 2471 | `DO j = j_start(ij),j_end(ij)` / `ch(i,j) = chs(i,j)` | `!$acc parallel loop gang vector collapse(2)` |
| 2859 | `vdfg(i,j)=0.` | `!$acc parallel loop gang vector collapse(2)` |
| 4914 | `RAINBL(i,j) = 0.` | `!$acc parallel loop gang vector collapse(2)` |
| 4930 | `Q2(i,j) = MIN(Q2(i,j),1.05*QV_CURR(i,1,j))` | `!$acc parallel loop gang vector collapse(2)` |

Nothing to add to candidate 01; it is correct as written. One check to run on the build log:
4930 reads `QV_CURR(i,1,j)` from a 3-D array. The index is the literal `1`, not a runtime
variable, so the whole-array implicit-copyin trap should not fire — but only `-Minfo=accel`
without `-w` will say so, and a `copyin(qv_curr(:,:,:))` line in that log means the loop must be
reverted, not shipped.

### A.2 Two Noah-MP post-call loops — NEW, and the largest directives-only item in this file

Both sit immediately after the `IF ( FRACTIONAL_SEAICE == 1 ) ... ENDIF` that closes at 3781, so
both run unconditionally on every Noah-MP call.

**3782** — accumulators and the `-1.E36` initialisation of the 2 m diagnostics:
```
           !$acc parallel loop gang vector collapse(2)
           DO j=j_start(ij),j_end(ij)
           DO i=i_start(ij),i_end(ij)
              CHKLOWQ(I,J)= 1.0
               SFCEVP(I,J)= SFCEVP(I,J) + QFX(I,J)*DTBL
               ...
```
Pure elementwise over `CHKLOWQ, SFCEVP, SFCEXC, ACHFX, ACLHF, ACGRDFLX, T2, TH2, Q2`. The three
`IF(PRESENT(...))` tests inside are compile-time-resolved dummies, not data. **Directives-only,
one line.**

**3799** — the 2 m diagnostics themselves (`Q2/T2/TH2` from `QSFC/TSK/HFX/QFX/FVEGXY/T2MBXY/…`).
**This one is NOT directives-only.** Its `ELSEIF` at 3815 reads eleven components of a host
derived type, `NoahmpIOdom(inest)%LCZ_1_TABLE` … `%LCZ_11_TABLE`. Those must be hoisted into
local integers before the loop, which is an executable-statement change and forfeits the
bit-identical-by-construction property. **Carry it as a separate sub-candidate with its own A/B**,
not folded in with 3782.

### A.3 `PLAN.md` candidate 02 is based on a misreading — do not build it

`PLAN.md` and `patches/.../README.md` both say: *"the Noah-MP sea-ice / open-water blending
block, HEAD 3524-3799, seven live full-tile loops … `SEAICE == 0` everywhere in these inputs, so
all seven scan the whole tile to take a false branch."*

Five of those seven — 3524, 3547, 3739, 3749, 3772 — are inside `IF ( FRACTIONAL_SEAICE == 1 )`
(opened at 3519 and at 3734). `fractional_seaice` is a **namelist integer defaulting to 0**
(`Registry/Registry.EM_COMMON:2665`) and is not set in any `real_case_*/namelist.input`. The
loops do not scan the tile to take a false branch; **they do not execute at all.**

The remaining two are 3782 and 3799, which are A.2 above and have nothing to do with sea ice.
So candidate 02's premise, its loop count, and its stated blocker (*"they interleave with
`get_local_ice_tsk` calls"* — that call is at 3541, inside the dead `FRACTIONAL_SEAICE` block)
are all void. **Delete candidate 02 and replace it with A.2.**

### A.4 RAINBL accumulation at 1652 — unblock it in `module_irrigation.F`

`PLAN.md` candidate 03 lists two loops, 1652 and 1688, and calls them blocked. Two corrections:

- **1688 is dead.** It is the `ELSE IF ( PRESENT( rainbl ) )` arm at 1684; `rainncv` is present
  with WSM6, so the `IF` arm at 1648 is taken and 1652 is the only live one.
- The blocker is **four `!$acc routine seq` lines**, not a restructure. `phys/module_irrigation.F`
  is 202 lines and declares exactly four routines — `irrigation_on` (:4), `irr_calc_phase` (:43),
  `drip_irrigation` (:58), `channel_irrigation` (:103). No `ALLOCATE`, no I/O, no host calls
  between them; the only obstacle is `PRINT*,irr_on` at `:83`, which NVHPC compiles as device
  `printf` and which never executes here (`sf_surf_irr_scheme=0` selects neither `CASE`).

So candidate 03 is: 4 directives in `module_irrigation.F` + 1 at `module_surface_driver.F:1651`,
still directives-only across both files.

### A.5 One more live loop

**3892** — `RA(I,J) = WSPD(I,J)/UST(I,J)**2.0` under `IF ( PRESENT(RA) )`. One line,
`!$acc parallel loop gang vector collapse(2)`. Trivial; fold into A.1.

### A.6 Confirmed dead — do not port

1688 (see A.4), 1948 (the `ELSE` host fall-back for missing `EMISS`/`TSK_SAVE`, superseded by the
ported path at 1762/1795), 2413/2566/2649 (SFCLAY/MYJ/QNSE arms), 2867/2882 (`grav_settling/=0`),
3006–3456 (Noah LSM), 3524/3547/3739/3749/3772 (`FRACTIONAL_SEAICE==1`), 3843/3870 (urban),
3932–4817 (RUC/PX/CLM/CTSM/SSiB), 4947 (`slope_rad`), 4971 (`distributed_ahe_opt`).

---

## B. `dyn_em/module_first_rk_step_part1.F`

**There is no OpenACC work to do in this file.** The scan finds **zero** tile-loop nest heads in
its 2,028 lines; it is a dispatcher. Every gap between its ten `BENCH_*` timers was read and is
dead in this configuration:

| gap | content | status |
| --- | --- | --- |
| 544–549 | `HALO_EM_HYDRO_NOAHMP` under `opt_runsub==5` | dead |
| 1151–1164 | `HALO_EM_PHYS_A_BL_SURF` under `WRFPLUS` | not compiled |
| 1405–1527 | `SELECT CASE (ifire)`, `case(0)` selected | dead |
| 1729–1752 | `convtrans_prep` under `cu_diag==1` | dead |
| 1866–1958 | `force_scm` under SCM forcing | dead |

Its only four locals are 2-D (`exch_temf`, `ht_loc`, `mixht`, `hpbl_hold`, all `ims:ime,jms:jme`).

### B.1 The one change to make here: guard the cumulus call

`cu_driver_tim` measures **0.00560 s/step, 100% host, 0 kernels, 0 launches** with
`cu_physics=0` — 3.4% of the 0.16269 s ordinary step.

`module_cumulus_driver.F:799` is `IF (cu_physics .eq. 0) return`, but the routine's entry first
allocates its locals, which include two full 3-D automatics, `pattern_spp_conv` and `field_conv`
(`ims:ime, kms:kme, jms:jme`), and `:780` copies `pratec` into the automatic `tmppratec` before
the return is reached. Under `-gpu=mem:managed` those are managed allocations, taken and released
on every timestep, for a routine that then does nothing.

The change is at the **caller**, `dyn_em/module_first_rk_step_part1.F:1562-1728`: wrap
`BENCH_START(cu_driver_tim) … CALL cumulus_driver(…) … BENCH_END` in
`IF ( config_flags%cu_physics /= 0 ) THEN … ENDIF`.

This is not a directive and not bit-identical by construction — it is bit-identical by argument
(the callee returns without writing anything), which an A/B must confirm rather than assume.
Two things to check in that A/B: that nothing downstream reads a field `cumulus_driver` would
have zeroed before `:799` (only `tmppratec`, a local, is written), and that `RAINCV`/`PRATEC`
still enter `advance_ppt` with their previous values.

### B.2 Correction to the residual reported in STATIC_SCAN.md

`physics_block_tim` wraps `first_rk_step_part1` **and** `first_rk_step_part2`
(`solve_em.F:800-886` in the phase-15 instrumented build). Subtracting part1's ten timers
(0.07668 s) *and* part2's (0.01634 s) from 0.10605 s leaves **0.01302 s/step, 8.0% of the step**,
not the 0.02938 s first reported. None of it is in part1. The live untimed candidates are all in
part2: `calculate_phy_tend` (`:392`), `conv_t_tendf_to_moist` (`:1009`, `use_theta_m=1`),
`sfs_driver` (`:685`) and `damptop` (`:890`). Sizing them needs sub-timers, which is the plan's
step 2.

---

## C. `phys/module_radiation_driver.F`

41 host nest heads in `radiation_driver` itself; **four execute here**, plus two in helper
routines. All of them run at radiation cadence, which at 5 km is every 7.5 steps and carries
**50.7%** of the mean step (1.2864 s per call against a 0.1563 s ordinary step).

Existing convention in this file: the ported regions are
`!$acc parallel loop gang vector collapse(N) if(residency_supported)`, with
`residency_supported` set at `:1191-1205` and already true for this configuration
(`RRTMG_LWSCHEME`, `slope_rad=0`, `topo_shading=0`, `F_QV/QC/QI/QS` all true). New directives
inside `radiation_driver` must carry the same `if(residency_supported)` clause; a directive
without it would fire in configurations the guard exists to exclude.

### C.1 Four live nests in `radiation_driver`

| HEAD line | guard | shape | directive |
| ---: | --- | --- | --- |
| 2318 | `lw_physics>0 .and. .not.gfdl_lw .and. .not.flg_lw` | 3-D, `RTHRATENLW=RTHRATEN`, plus `OLR(i,j)=RLWTOA(i,j)` at `k==1` | `!$acc parallel loop gang vector collapse(3) if(residency_supported)` |
| 2934 | `sw_physics>0 .and. .not.gfdl_sw .and. .not.flg_sw` | 3-D, `RTHRATENSW = RTHRATEN - RTHRATENLW` | same, `collapse(3)` |
| 2942 | same block | 2-D, `SWDOWN = GSW/(1.-ALBEDO)` | same, `collapse(2)` |
| 2985 | `PRESENT( diffuse_frac )` | 2-D, `diffuse_frac = swddif/swdown` | same, `collapse(2)` |

2318 is the one worth having: it is a full 3-D pass over the tile immediately after the LW
scheme, and it writes `RTHRATENLW`, which 2934 then reads on the device.

### C.2 `cal_cldfra1` at `:3930` — NEW, and the biggest single item in this file

`icloud=1` selects `cal_cldfra1` (`:1378`), which is a full `DO j / DO k / DO i` nest over the
tile with two `EXP` calls and a long `IF` ladder per point, computing the `CLDFRA` that RRTMG
then consumes. **0 OpenACC directives in the routine.** It runs on every radiation step.

It is a standalone `SUBROUTINE` whose every array argument is `(ims:ime,kms:kme,jms:jme)`, so
the directive is unconditional (no `residency_supported` in scope) and needs a `private` clause
for its fourteen loop scalars:

```
!$acc parallel loop gang vector collapse(3) &
!$acc private(RHUM,tc,esw,esi,weight,qvsw,qvsi,qvs_weight,QIMID,QWMID,QCLD,DENOM,ARG,SUBSAT)
    DO j = jts,jte
    DO k = kts,kte
    DO i = its,ite
```
Risk: the ladder tests `PRESENT(F_QI)`, `PRESENT(F_QC)`, `PRESENT(F_QS)`, `PRESENT(F_ICE_PHY)`
and `mp_physics` — all compile-time or scalar, none of them data — so this is directives-only.
Check `-Minfo` for an implicit copy of `F_ICE_PHY` and `F_RAIN_PHY`, which are optional 3-D
arrays and are exactly the shape the phase-15 `pbl_driver` unbounded-clause scare took.

### C.3 `calc_coszen` at `:3603`

`DO j=jts,jte / DO i=its,ite` computing `hrang` and `coszen` with `sin/cos/asin`. Called from
`:1180` and `:1253`, i.e. on radiation steps. One `!$acc parallel loop gang vector collapse(2)
private(tloctm,xxlat)`. Small (2-D) but free.

### C.4 Confirmed dead in `radiation_driver` — do not port

1282 (`aercu_opt>0`), 1316/1325 (`icloud_cu==1`), 1338/1349 (`F_QI2`/`F_QI3`), 1389/1402
(`icloud_cu==2`/`aercu_opt`), 1490 (CAMMGMP cloud fraction), 1521 (`cal_cldfra3`, `icloud==3`),
1568 (KFCUP), 1621 (`shcu_physics==5`), 1635 (BMJ feedback), 1730/1739/2396 (`f_qnwfa`/`f_qnifa`,
absent with WSM6), 1763/3069/3088 (`swint_opt`), 1830/2748/2771/2845 (chem / CMAQ),
1943/2482/2921/2332 (Goddard), 2364 (`aer_opt==2`), 2590 (CAM), 2961 (backup direct/diffuse, for
schemes other than RRTMG), 3009 (eclipse), 3159 (FARMS), 3184/3193/3227 (`solar_opt==1`),
`toposhad`/`toposhad_init`, `aer_p_int`/`aer_time_int`, `gt_aod`, `interp_sw_radiation` and
`update_swinterp_parameters` (`swint_opt=0`), `ozn_p_int` (the resident variant at `:1877` is the
one called).

### C.5 The scan's one false positive here

`:3339` is reported as host. It is not — it is the inner `DO k` of the `cldt` reduction whose
`DO j` at `:3336` already carries `!$acc parallel loop gang vector collapse(2)
if(residency_supported) private(cldji)`. The nest-head rule misses it because the preceding
logical line is `cldji=1.0`, not a `DO`. No action.

---

## Suggested order, and what each is worth

| | change | files | lines added | expected |
| ---: | --- | --- | ---: | --- |
| 1 | B.1 cumulus guard | `first_rk_step_part1.F` | 2 | **0.0056 s/step measured as pure waste**; the only item with a measured number attached before the A/B |
| 2 | A.1 + A.5 (candidate 01 + `RA`) | `module_surface_driver.F` | 5 | small; proves the harness |
| 3 | A.2 (3782 only) | `module_surface_driver.F` | 1 | unmeasured, directives-only |
| 4 | C.2 `cal_cldfra1` | `module_radiation_driver.F` | 2 | per radiation call, and radiation is half the 5 km step |
| 5 | C.1 four nests + C.3 | `module_radiation_driver.F` | 5 | per radiation call |
| 6 | A.4 irrigation `routine seq` | `module_irrigation.F` + `surface_driver` | 5 | unblocks the RAINBL accumulation |
| 7 | A.2 (3799, needs the LCZ hoist) | `module_surface_driver.F` | ~13 | **not** directives-only; separate A/B |

Every one of these is a separate binary and a separate A-B-B-A against the baseline. The phase-14
lesson applies: a ported routine's own device cost is not the saving, and the sign is predictable
where the magnitude is not.
