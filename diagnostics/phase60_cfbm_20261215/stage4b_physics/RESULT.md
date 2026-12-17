# Phase 60 stage 4b: OpenACC device version of the non-level-set CFBM step physics and the fuel moisture

Date 2026-12-16. Worktree `phase60_wt`. Nothing committed, no batch job, no full build. The login compiles read the
`.mod` files of `stage0_build/build_on/WRF/main` (read only) and write only to `build.20261216_014234/` here.
Status: **written and compiled. Not run.** Correctness so far rests on the compiles, `-Minfo`, the SASS malloc check
and the statement diff review below.

## Files changed (only these six)
| File | Change |
|---|---|
| `physics/fire_physics_mod.F90` | `+ Cfbm_phys_on_device`, `Calc_fire_fluxes_d`, `Calc_flame_length_d`, `Calc_smoke_emissions_d`; `use stderrout_mod` also imports `Print_message`. Host routines unchanged. |
| `state/ignition_line_mod.F90` | `+ Ignite_fire_d`, `Nearest_d` (public). Host routines and the type unchanged. |
| `physics/fire_model_mod.F90` | `Advance_fire_model`: `phys_dev = Cfbm_phys_on_device ()`; Calc_flame_length, the line ignition, Calc_fire_fluxes, Calc_smoke_emissions are each `if (phys_dev) then <_d tile loop> else <original loop, OMP directives included> end if`; two `!$acc wait(1)` in the device branches. `+ Ignite_fire_line_d`. Re-exports `Cfbm_phys_on_device`. The level-set calls and their waits are not touched. |
| `physics/fmc_wrffire_mod.F90` | `+ Advance_fmc_model_d`, `Advance_moisture_classes_d`, `Advance_moisture_classes_d_core`, `Average_moisture_classes_d`, `Count_bad_forcing_d`, `Count_bad_moisture_classes_d`, `Forcing_is_bad_d`, `Fmc_is_finite_d`, `Fmc_is_negative_d`, `Fmc_is_nonpositive_d`. Host routines unchanged. |
| `physics/ros_wrffire_mod.F90` | `+ Set_params_d` (host wrapper, `select type`) and `Set_ros_parameters_wrffire_d` (kernel); `use stderrout_mod, only : Stop_simulation`. `Calc_ros_wrffire_pt_d` and the host routines unchanged. |
| `physics/fire_driver_mod.F90` | `Advance_fire_components`: `if (fmoist_run .and. Cfbm_phys_on_device ())` -> device moisture path, `else` the original call; `!$acc wait(1)` before `Print_summary`. |

Unchanged host code was checked two ways: `git diff -U0` removes no line of any host routine in fire_physics_mod,
ignition_line_mod, fmc_wrffire_mod, ros_wrffire_mod (only `use`/`public` lines). For all six files every statement of
the HEAD file (comments stripped, `!$omp` kept) still occurs in the same order in the new file; the only misses are
the edited `use`/`public` lines and the `Print_summary` one-line `if`, now a block with the wait.

## Routines added
| Device routine | Host original | Kind |
|---|---|---|
| `Cfbm_phys_on_device` | none (selector) | host, cached |
| `Calc_flame_length_d` | `Calc_flame_length` | 1 kernel |
| `Calc_fire_fluxes_d` | `Calc_fire_fluxes` | 1 kernel (REAL64 `dmass` kept) |
| `Calc_smoke_emissions_d` | `Calc_smoke_emissions` | `select case` on host, 1 kernel per case |
| `Ignite_fire_line_d` (fire_model_mod) | `Ignite_fire_line` | host loop over lines |
| `Ignite_fire_d` | `Ignite_fire` (type-bound) | host scalar logic + window test, 1 kernel |
| `Nearest_d` | internal `Nearest` of `Ignite_fire` | routine seq, VALUE |
| `Advance_fmc_model_d` | `Advance_fmc_model` (type-bound) minus its Set_params loop | host |
| `Advance_moisture_classes_d` | `Advance_moisture_classes` (type-bound) | host wrapper |
| `Count_bad_forcing_d` + `Forcing_is_bad_d` | internal `Validate_forcing` | 1 kernel, count, waits / routine seq |
| `Advance_moisture_classes_d_core` | body of `Advance_moisture_classes` + `Copy2old` | 1 kernel, 3 counts, waits |
| `Count_bad_moisture_classes_d` | `Check_moisture_classes` | 1 kernel, count, waits |
| `Average_moisture_classes_d` | `Average_moisture_classes` | 1 kernel |
| `Fmc_is_finite_d`, `Fmc_is_negative_d`, `Fmc_is_nonpositive_d` | `ieee_is_finite(x)`, `x < 0.0`, `x <= 0.0` | routine seq, VALUE |
| `Set_params_d` | `ros_param%Set_params` (same arguments) | host wrapper, `select type` |
| `Set_ros_parameters_wrffire_d` | `Set_ros_parameters_wrffire` | 1 kernel |

Conventions (PLAN.md): every compute construct is `parallel loop gang vector collapse(2) default(present) async(1)`.
Kernels see only dummy arrays and local scalars. No kernel names `grid%`, `this%`, `config_flags%` or `fuels%`.
The host wrappers pass the components (`grid%fmc_g`, `grid%ros_param%iboros`, `this%fmc_gc`, `fuels%savr`, ...) as
actual arguments to explicit-shape dummies. No type-bound call runs on the device. Tile loops stay on the host, one
launch per tile. REAL64 stays REAL64 (`fuel_frac_burnt_dt`, `dmass`).

## Selector
`Cfbm_phys_on_device()` (fire_physics_mod) is `.true.` unless `WRF_CFBM_HOST` or `WRF_CFBM_HOST_PHYS` is set and
non-empty. It uses the same `get_environment_variable(..., length=ll)` test as `Cfbm_ls_on_device`, is read once and
cached, and prints one line per rank on its first call:
`CFBM: fire physics runs on the device (set WRF_CFBM_HOST_PHYS=1 for the host path)` or
`CFBM: fire physics runs on the host (WRF_CFBM_HOST or WRF_CFBM_HOST_PHYS is set)`.
- `WRF_CFBM_HOST=1`: level set and physics on the host (the stage-1 path).
- `WRF_CFBM_HOST_PHYS=1`: only this group on the host; level set on the device.
- neither: both on the device. Physics-on-device always means level-set-on-device too.
With the physics selector off, the code makes exactly the original calls with the original OMP directives. The only
additions on that path are the selector call and the `if` tests, plus the wait before `Print_summary`, which is a no-op
when the queue is empty.

## Device path order and waits (Advance_fire_components / Advance_fire_model, phys_dev = ls_dev = .true.)
1. fmoist_run only: `Advance_fmc_model_d`. Per tile: `Count_bad_forcing_d` (**wait**), then `Advance_moisture_classes_d_core`
   (**wait**, reads the 3 counts), then `Count_bad_moisture_classes_d` (**wait**), then `Average_moisture_classes_d`.
   After that, in fire_driver_mod, `Set_params_d` per tile. The last two are not waited: the next consumers
   (Calc_ros inside Prop_level_set_d, the Calc_*_d kernels) are on queue 1.
2. Level set as in stage 4, ending in the existing **wait** before the tign_g halo.
3. `Calc_flame_length_d` (async). It writes flame_length and ros_front, which no host code in the step reads. The
   host code that runs while it may still be executing (fast-dist reinit, Check_isolated_negative_lfn, perimeter
   ignition; all off by default) touches other arrays.
4. Reinit, Copy, then the existing **wait**, lfn halo, Check_isolated_negative_lfn and Ignite_fire_perimeter (host).
5. `Ignite_fire_line_d`: one kernel per line inside its time window. Then a new **wait** before the tign_g/lfn
   `Do_halo_exchange_with_corners` calls (and before the host Extrapol when the level set is on the host).
6. Extrapol_d x2, Calc_fuel_left_d (waits inside). The existing stage-4 wait is left as it is (harmless, the queue is empty).
7. `Calc_fire_fluxes_d`, `Calc_smoke_emissions_d`, then a new **wait** at the end of Advance_fire_model. What follows
   the fire step on the host reads flame_length, ros_front, fgrnhfx, fgrnqfx and emis_smoke: Print_summary, the
   atmosphere feedback (`io/wrf_mod.F90` reads emis_smoke, fgrnhfx, ...) and output. Once the feedback runs on the
   device on queue 1, this wait can go.
8. `fire_print_msg >= 1`: a **wait** before `Print_summary` (its host loops read uf, vf, fire_area, fgrnhfx, fgrnqfx).

Per step with the default namelist (fmoist off, num_tiles = 1, after ignition): 3 kernels + 1 per active ignition
line, and 2 new waits. Per moisture update and tile: 5 kernels and 3 waits.

## What stays on the host
The datetime/time arithmetic of Advance_fire_model and the scalar time logic of Advance_fmc_model (`initialized`,
`fmoist_lasttime/nexttime`, `dt_moisture`, `run_advance_moisture`) stay on the host, as do the per-line scalars and
the window test of Ignite_fire. Also on the host: `Ignite_fire_perimeter` (state_mod, array syntax, out of my scope,
runs once), Print_summary and Calc_domain_stats, the halo exchanges, the init-time and restart-time `Set_params`,
`Init_fmc_wrffire` and `Check_fmc`/restart checks, and every message and Stop_simulation.

## Deliberate differences from the host statements (`diff_review.py` -> `diff_review.txt`, 89 changed lines in total; the `end subroutine` name lines are counted)
Calc_flame_length_d, Calc_fire_fluxes_d, Calc_smoke_emissions_d, Nearest_d and Set_ros_parameters_wrffire_d have no
changed executable statement: only names differ once `grid%x`, `this%x`, `fuels%x` and `config_flags%x` are mapped
to `x`.
1. **Ignite_fire_d**: does not compute `ignited`, `dmax` or `dmin`. `dmax`/`dmin` are locals that are never read.
   `ignited` is intent(out), and its only caller (Ignite_fire_line) discards it. Keeping it would need a reduction
   and a wait per line. Without it, the trailing `return` is gone too.
2. **Ignite_fire_line_d**: calls `Ignite_fire_d(ignition_lines, ...)` instead of the type-bound
   `ignition_lines%Ignite_fire(..., ignited)`. Same lines, same order.
3. **Advance_fmc_model_d**: same scalar statements. The tile calls go to the device routines. The `Check_moisture_classes`
   loop becomes `if (Count_bad_moisture_classes_d(...) > 0)`, which reruns the host `this%Check_moisture_classes` for
   that tile (it prints the first bad point and stops) and then a fallback stop. The final `ros_param%Set_params`
   tile loop moves to the caller (fire_driver_mod: `Set_params_d` when `run_advance_moisture`), because
   ros_wrffire_mod compiles after fmc_wrffire_mod and a USE would need a Makefile reorder. It is still the last step,
   on the same tiles, before Advance_fire_model.
4. **Validate_forcing** -> `Count_bad_forcing_d`: one kernel over the new forcing, and over the old forcing when not
   initializing (the same condition as the host). The array constructors with `all(ieee_is_finite([...]))` and
   `any([...] >= NF90_FILL_FLOAT)` are written out as scalar `.and.`/`.or.` (no device temporaries). The tests
   `ieee_is_finite`, `<= 0.0` and `< 0.0` are done on the bit pattern (`Fmc_is_*_d`), so they give the host result
   for every value, including subnormals under device flush-to-zero. If the count is nonzero, the host
   `this%Advance_moisture_classes` reruns on the same input. Its Validate_forcing calls come before any write, so it
   stops with its own message; a fallback stop follows.
5. **Advance_moisture_classes_d_core**: one kernel over the cells (j,i); per cell the class loop and the fmep loop
   are `loop seq`. Within a cell the statement order is the host's: Copy2old if initializing, then classes k = 1..5,
   then the fmep decay k = 1..2, then Copy2old. Every statement reads and writes only its own cell (i,j): rain_old
   etc. are read only at (i,j), and rh_fire(i,j) is written 5 times with the same value. So fusing the host's three
   tile-wide passes per cell changes no value. Other differences:
   - `rhmax/rhmin/rainmax/rainmin` are not computed (never read).
   - The three Stop_simulation calls in the loop (CHECK_RH branch, dead because CHECK_RH = .false.; NaN equilibrium;
     bad fmc_gc_initialization, unreachable with the parameter table) become counts. After the wait the host stops
     with the same messages. On a NaN the host stops at the first one. The device finishes the tile first, which
     changes nothing since the run stops.
6. **Average_moisture_classes_d**: the zeroing pass and the k-outer accumulation become one per-cell kernel. Per cell
   it is the same zero, then the same k = 1..5 sum order, so the same values.
7. **Count_bad_moisture_classes_d**: the same tests per point, with the no-fuel `cycle` written as an `if` around the
   class loop, and bit-pattern finite/negative tests (see 4).
8. **Calc_smoke_emissions_d**: the `case default` stop happens on the host before any launch (same message).
9. **Set_params_d**: `class default` -> `Stop_simulation('Set_params_d: ros_param is not ros_wrffire_t')`. Only
   ros_wrffire_t is ever allocated (fire_driver_mod).

## Small per-category tables and fixed-size components: how they reach the device
- `fuels%fgi, fueldepthm, fueldens, savr, st, se, fuelmce` (real) and `fuels%ichap` (integer) are allocatable
  components of `fuel_t`, length n_fuel_cat + 1 = 14. fueldens, st, se and fgi_1000h are set with `allocate`; the
  others are allocated by assignment from an array constructor (fuel_anderson_mod).
- `this%fmc_gw(n_fuel_cat+1, 5)` is an allocatable component (explicit `allocate` in Init_fmc_wrffire).
- `this%rec_drying_lag_sec(5)`, `rec_wetting_lag_sec(5)` and `fmc_gc_initial_value(5)` are fixed-size components
  of the polymorphic `grid%fmc_param` (allocated with `allocate (fmc_wrffire_t::...)`).
- A kernel can take all of them as explicit-shape dummies directly: they are contiguous, so no copy-in/copy-out
  temporary is made (no message in the compile). Under `-gpu=mem:managed`, the explicit `allocate` statements give
  managed memory. Whether the allocate-on-assignment of the fuel tables and the interior of a polymorphic
  allocation are managed is not checked here. So the kernels that read them carry an explicit
  `copyin(<tables>)`: a no-op if the memory is managed or already present (`[if not already present]` in -Minfo),
  and a correct copy if it is not. Cost: at most 8 x 14 + 70 + 15 values per moisture update. The large 2-D/3-D
  arrays (`fmc_gc`, `fmep`, `fmc_equi`, `fmc_lag`, the ros parameter arrays, the fire-state arrays) are explicitly
  allocated, hence managed, and the kernels take them `default(present)` like stage 4.
- The module PARAMETER arrays of fmc_wrffire_mod (drying_lag, wetting_model, rain_threshold, fmc_gc_initialization,
  ...), indexed by k in the kernel, needed nothing: there is no message for them in -Minfo and no malloc in the SASS.

## -Minfo=accel (second pass, without -w: `build.20261216_014234/*.nowarn.log`)
All 7 files (the 6 above plus level_set_mod, recompiled only for its stage-4 `.mod`) compile with rc=0 in both passes.
The no-`-w` pass printed no warning. fire_model_mod and fire_driver_mod have no accelerator messages (waits only).
| Kernel (line in tmp.f90) | Parallelism | Notes |
|---|---|---|
| ignite_fire_d 225 | gang, vector(128) collapse(2) | default present(lfn, tign, coord_xf, coord_yf); line scalars firstprivate |
| count_bad_forcing_d 709 | gang, vector(128) collapse(2) | reduction(+:nbad) |
| count_bad_moisture_classes_d 820 | gang, vector(128) collapse(2); class loop `loop seq` | reduction(+:nbad) |
| average_moisture_classes_d 858 | gang, vector(128) collapse(2); `loop seq` | copyin(fmc_gw) |
| advance_moisture_classes_d_core 905 | gang, vector(128) collapse(2); both k loops `loop seq` | reduction(+:nnan,ninit); copyin of the 3 small tables |
| set_ros_parameters_wrffire_d 322 | gang, vector(128) collapse(2) | copyin of the 8 fuel tables |
| calc_fire_fluxes_d 192, calc_flame_length_d 222, calc_smoke_emissions_d 258/267 | gang, vector(128) collapse(2) | |
| nearest_d, forcing_is_bad_d, fmc_is_finite_d, fmc_is_negative_d, fmc_is_nonpositive_d | acc routine seq | |

Checked: no implicit copy of a derived type, no implicit whole-array copy, no "loop carried dependence", and every
loop got the parallelism asked for. The only implicit copies are the reduction scalars (`copy(nbad)`,
`copy(nnan,ninit)`) and `copy(nrh)`. `nrh` is the count in the dead CHECK_RH branch: the compiler removed its
update, dropped it from the reduction list and copies the unchanged scalar. Harmless; the host reads it after the wait.
SASS (`cuobjdump -sass`, private TMPDIR): ignition_line_mod 5 device functions, fmc_wrffire_mod 14, ros_wrffire_mod 6,
fire_physics_mod 7. **0 malloc and 0 free** in each, so there is no automatic-array or array-section allocation.
New accelerator regions (count of `Generating NVIDIA GPU code`): fire_physics_mod 4, fmc_wrffire_mod 8 (4 kernels +
4 routine seq), ignition_line_mod 2, ros_wrffire_mod +1 (2 in total). That is +15 over stage 4, so a full build should
report **1630 + 15 = 1645**.

## Persistent scratch
None needed. No new state field, no module-level array. The only module variables are the selector cache
(`phys_dev_checked`, `phys_dev_selected`, fire_physics_mod). Per-cell values are private scalars.

## What is expected byte identical and what is not
- **Host path (WRF_CFBM_HOST_PHYS=1, or WRF_CFBM_HOST=1)**: same statements and calls as before. Expected byte
  identical to the stage-4 binary with the same variable set, and with WRF_CFBM_HOST=1 to the stage-1 reference.
- **Device vs host, before ignition**: the atmosphere is expected to be byte identical. fuel_frac_burnt_dt = 0 gives
  dmass = 0, so fgrnhfx = fgrnqfx = emis_smoke = 0 exactly on both sides (no NaN inputs). There is no feedback.
- **Device vs host, exact by construction**: EMIS_WRFFIRE emis_smoke (two REAL64 multiplies), the ignition
  window/selection decisions, the copies (Copy2old, ros_front = ros), the validity decisions (bit tests), and the
  moisture-class sum order.
- **Not guaranteed byte identical**:
  - FMA contraction: both the host (x86 zen3: vfmadd in calc_fire_fluxes, calc_smoke_emissions, nearest) and the
    device (FFMA/DFMA in the kernels) contract, not necessarily at the same places. This affects the fluxes' latent
    term, the PM2.5 interpolation, Nearest/ignition lfn and tign. Division and sqrt are IEEE round-to-nearest on both.
    The device fp32 flushes subnormals.
  - libm: `(iboros*ros)**0.46` (flame_length, output only). In Set_params: pow and exp (spread parameters iboros,
    bbb, phiwc, r_0, betafl). In the moisture model: exp, log, tanh and pow (rh_fire, fmc_gc, fmc_g). The host uses
    `__fs_pow_1`/`__fs_exp_1`... and the device libdevice. Set_params feeds Calc_ros, so with fmoist_run the fire
    spread differs from the first moisture update on. With the default fmoist_run = .false., Set_params runs only at
    init, on the host, so it adds no difference.
  These are the expected first-order differences after ignition (PLAN.md policy: a few ULP on the fire grid, burned
  area and heat flux to 4 digits).

## Makefile
**No Makefile change is required.** No new module. The new USE relations are fire_model_mod -> ignition_line_mod and
fire_physics_mod (already prerequisites), and fire_driver_mod -> fmc_wrffire_mod and ros_wrffire_mod (already
prerequisites; the selector comes re-exported from fire_model_mod). ros_wrffire_mod -> stderrout_mod is new, and is
satisfied through `state_mod.o` (its prerequisite, which depends on `stderrout_mod.o`). For hygiene, a later Makefile
edit may add `fire_behavior/io/stderrout_mod.o` to the `fire_behavior/physics/ros_wrffire_mod.o:` line in
`phys/Makefile`. Not done here.

## Gate to run later (same binary, stage-4 gate infrastructure: `stage4_levelset/RESULT.md` "Gate")
Build: as stage 4 (`build_cfbm.pbs` logic, ON only, no staging). Check that 1645 accelerator regions are reported.
Arms on the stage-1 `lc` case, 1 GPU (`run_stage1.pbs` needs a way to export the variables in the run subshell):
- P = no variable (level set + physics on the device)
- P2 = repeat of P
- L = `WRF_CFBM_HOST_PHYS=1` (level set on the device, physics on the host)
- H = `WRF_CFBM_HOST=1` (everything on the host)
- R = stage-1 reference binary
rsl.out.0000 must show the matching `CFBM: fire physics runs on the device|host` and `CFBM: level set runs on ...` lines.
Compare with `stage1_case/infra/cmp_wrfout.py` and `stage1_case/cmp_fire_output.py`:
1. H vs R: every variable byte identical (host path unchanged).
2. P vs P2: byte identical (repeat identity; there are no atomics, and each reduction is an integer count).
3. P vs L (isolates this stage): wrfout byte identical up to the last output before ignition. At the first output
   after ignition, flame_length, fgrnhfx, fgrnqfx, emis_smoke, lfn and tign are within a few ULP. Burned-cell count and
   sum/max fgrnhfx agree to 4 digits at the end.
4. With `fmoist_run = .true.` in namelist.cfbm (stage 7 option): P vs L. fmc_g, rh_fire and fire_area are expected
   to differ in the last digits from the first moisture update on (libm). The run must not stop in the device checks.
5. Then 1 vs 4 GPU on P.

## Risks
1. Not run. Everything above comes from compiles and reading.
2. Calc_flame_length_d can still run while host code touches other managed arrays (concurrent managed access, which
   A100 on Linux supports). The waits cover every host read of a field the new kernels write.
3. The end-of-step wait and the 3 waits per moisture update cost synchronisation. The stage-4 host halo exchanges and
   reductions still move managed pages each step (stage 5).
4. If a device validity count were ever nonzero while the host rerun does not stop, the host rerun of
   Advance_moisture_classes completes an update and the fallback stop ends the run. The tests are bit-exact, so this
   is not expected.
5. The fuel moisture device path is reachable only with `fmoist_run = .true.` and has no reference run yet. The
   stage-1 case runs with it off.
