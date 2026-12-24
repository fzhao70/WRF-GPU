# Phase 60 stage 4: OpenACC device version of the CFBM level-set core

Date 2026-12-16. Worktree `phase60_wt`. Nothing committed, no batch job, no full build, nothing outside the worktree
written (compiles read the `.mod` files of `stage0_build/build_on/WRF/main` and write only to `build.<date>/` here;
those `.mod` timestamps are still 2026-12-15 22:39). Status: **written and compiled. Not run.** Correctness so far
rests on the compiles, the `-Minfo` and SASS checks, and the statement diff review below.

## Files changed (only these three)
| File | Change |
|---|---|
| `phys/fire_behavior/physics/ros_wrffire_mod.F90` | + `Calc_ros_wrffire_pt_d` (lines 96-160), made public. Host code unchanged. |
| `phys/fire_behavior/physics/level_set_mod.F90` | `use ros_wrffire_mod` also imports `Calc_ros_wrffire_pt_d`; a second `public` line; 2 module variables (lines 43-44); device section (lines 2300-3944). `git diff`: the only removed line is the old `use ros_wrffire_mod` line. Host routines are byte for byte unchanged. |
| `phys/fire_behavior/physics/fire_model_mod.F90` | `Advance_fire_model`: `ls_dev = Cfbm_ls_on_device ()`. Each level-set call is now `if (ls_dev) then <_d call> else <original call, OMP directives included> end if`. Four `!$acc wait(1)`, each guarded by `if (ls_dev)`. |

No new module file. **No Makefile change is needed**: the USE relations are unchanged (`phys/Makefile:936` already has
`level_set_mod.o` depend on `ros_wrffire_mod.o`; `:938` has `fire_model_mod.o` depend on `level_set_mod.o`).

## Routines added (level_set_mod.F90 unless noted)
| Device routine | Lines | Host original | Kind |
|---|---|---|---|
| `Cfbm_ls_on_device` | 2310-2338 | none (selector) | host |
| `Cfbm_scratch2d` | 2340-2362 | none (copy of `fire_scratch2d` in phys/module_fr_fire_util.F) | host |
| `Extrapol_d` | 2364-2380 | internal `Extrapol` of `Extrapol_var_at_bdys` | routine seq, VALUE |
| `Extrapol_var_at_bdys_d` | 2382-2462 | `Extrapol_var_at_bdys` | 1 parallel region (5 loops) |
| `Stop_if_close_to_bdy_d` | 2464-2496 | `Stop_if_close_to_bdy` | 1 kernel + count, stop on host |
| `Calc_fuel_left_d` | 2498-2667 | `Calc_fuel_left` | 1 kernel (REAL64 kept) |
| `Prop_level_set_d` | 2669-2709 | `Prop_level_set` (same arguments) | host wrapper: scratch + `select type` |
| `Select_upwind_d` ... `Select_weno5_d` (7) | 2711-2970 | `Select_*` | routine seq, VALUE |
| `Calc_fuel_left_at_grid_point_d` | 2972-3027 | `Calc_fuel_left_at_grid_point` | routine seq, VALUE (REAL64) |
| `Copy_lfnout_to_lfn_d` | 3029-3047 | `Copy_lfnout_to_lfn` | 1 kernel |
| `Update_ignition_times_d` | 3049-3078 | `Update_ignition_times` | 1 kernel |
| `Advance_ls_reinit_d` | 3080-3210 | `Advance_ls_reinit` | 1 kernel |
| `Calc_tend_ls_d` | 3212-3488 | `Calc_tend_ls` | Extrapol + 1 kernel, 5 reductions |
| `Prop_level_set_d_core` | 3490-3769 | `Prop_level_set` | 4 kernels per tile + 3 x Calc_tend_ls_d |
| `Reinit_level_set_d` | 3771-3944 | `Reinit_level_set` | 2 kernels + Extrapol/Advance calls |
| `Calc_ros_wrffire_pt_d` (ros_wrffire_mod.F90) | 96-160 | `Calc_ros_wrffire` (type-bound) | routine seq, VALUE |

The routines that are mechanical copies (Select_*, the grid-point routine, Copy, Update_ignition_times,
Advance_ls_reinit, Calc_tend_ls, Prop_level_set, Reinit_level_set) were produced by `gen_device.py` from the unmodified
host text: renames, directive insertion, OMP removal, VALUE dummies. Each edit asserts how many times it matched.
Extrapol_var_at_bdys_d, Stop_if_close_to_bdy_d, Calc_fuel_left_d and the wrapper were written by hand. Conventions:
every compute construct is `async(1) default(present)`. Kernels see only dummies and local scalars; no `grid%`,
`config_flags%` or `this%` reaches a kernel. Tile loops stay on the host, one launch per tile. Waits are placed as
listed below.

## Selector
`Cfbm_ls_on_device()`: `.true.` unless `WRF_CFBM_HOST` is set and non-empty. It reads
`get_environment_variable('WRF_CFBM_HOST', v, length=ll)` (same test as `fs_device_selected` for WRF_FS_HOST) once,
caches the answer in `ls_dev_checked`/`ls_dev_selected`, and on the first call prints one line per rank:
`CFBM: level set runs on the device (set WRF_CFBM_HOST=1 for the host path)` or `CFBM: level set runs on the host (WRF_CFBM_HOST is set)`.
With the selector off, `Advance_fire_model` makes exactly the original calls with the original OMP directives. The
only additions on that path are the selector call and the `if (ls_dev)` tests.

## Device path order in Advance_fire_model (waits)
Prop_level_set_d -> Stop_if_close_to_bdy_d (waits inside) -> Update_ignition_times_d -> **wait** -> tign halo,
Calc_flame_length, fast-dist reinit (all host) -> Reinit_level_set_d -> Copy_lfnout_to_lfn_d -> **wait** -> lfn
halo, Check_isolated_negative_lfn, perimeter/line ignition, tign+lfn halos (host) -> Extrapol_var_at_bdys_d x2 ->
Calc_fuel_left_d (waits inside) -> **wait** -> Calc_fire_fluxes, Calc_smoke_emissions (host).
Inside Prop_level_set_d_core and Reinit_level_set_d there is a `!$acc wait(1)` before each `Do_halo_exchange` (3 + 4).
Calc_tend_ls_d waits before it reads its reductions, so the host MPI reductions see final values. Per step: about 25
kernel launches and 15 waits (num_tiles = 1, reinit iter = 1).

## Deliberate differences from the host statements (from `diff_review.txt`, produced by `diff_review.py`)
Unlisted pairs differ only in names: Update_ignition_times, Advance_ls_reinit and Reinit_level_set have 0 changed
statements; the Select_* functions differ only in `intent(in)` -> `value`.
1. **Calc_ros**: the polymorphic `ros_model%Calc_ros(...)` becomes `Calc_ros_wrffire_pt_d(nvx, nvy, uf, vf, dzdxf, dzdyf, ischap(i,j), bbb(i,j), betafl(i,j), phiwc(i,j), r_0(i,j))`.
   After mapping `this%x(i,j)` -> `x`, the executable statements are identical (diff = the header lines only).
   `Prop_level_set_d` does `select type` once (`type is (ros_wrffire_t)`, `class default` -> Stop_simulation) and
   passes the five component arrays as explicit-shape dummies.
2. **Calc_tend_ls_d reductions**: the kernel reduces into the locals `tbmax` (max), `gsq`, `gsq_band` (+), `npb`,
   `nerr` (+). After `!$acc wait(1)` they are copied to the same dummies the host fills (`tbound`,
   `grad_norm_residual_sq_sum_local`, `..._band_local`, `np_band_local`). Reason: no async reduction on a by-reference
   dummy. Initial values are the host's (0.0 / 0).
3. **Unknown fire_upwinding** (case default): `nerr = nerr + 1` in the kernel. After the wait, the host writes the same
   message and calls Stop_simulation. `msg` is `character(len=128)`: the host has `character(len=:), allocatable`,
   never allocated before its internal write, which is a host-only latent defect left untouched.
4. **Prop_level_set**: the automatic array `tend` becomes the dummy of `Prop_level_set_d_core`, fed from the persistent
   `ls_tend_scr`. The OMP directives are removed, including the `!$omp critical` around the CFL stop.
5. **Copy_lfnout_to_lfn_d** is not `pure` (it holds an async compute construct).
6. **Calc_fuel_left_at_grid_point_d**: the `fuel_frac_left > 1.0` stop moves to the caller as a count (same test).
7. **Calc_fuel_left_d**:
   - The cell loops are swapped (jcl outer, icl inner) so collapse(2) coalesces. Cells are independent, so no value changes.
   - The tile array `fuel_frac_end(ifs:ife,jfs:jfe)` becomes a per-thread scalar (no automatic array on the device).
     The host's second loop (check after the sum) runs in the same thread for its own cell, with the same tests.
   - `fmax`/`frat` are dropped: computed by the host but never read or output.
   - Every Stop_simulation inside the loops (bad subcell index, inconsistent subcell, fraction > 1, inconsistent cell)
     becomes `nerr = nerr + 1`. After the wait, if nerr > 0, the host Calc_fuel_left reruns on the same input. Its stop
     tests do not read fuel_frac, so it stops with its own message at the first bad node. Then comes a fallback stop
     `Calc_fuel_left_d: inconsistent fuel fraction or fire area (device check)`. This is the phase 47 fuel_left_d pattern.
8. **Stop_if_close_to_bdy_d**: the two host loop nests (row guard, column guard) become one collapse(2) kernel with
   both tests per point, counting `lfn_out < 0`. After the wait, the host stops with the same message if the count > 0.
   The outcome (stop or not, same message) is the same.
9. **Extrapol_var_at_bdys_d**: the four strips and the corners become loops of one `!$acc parallel` region. A strip
   that is not on the tile gets an empty trip count where the host has an `if` around the loop. The corners are a
   4-trip loop with the host conditions precomputed. An early `return` covers a tile that touches no domain boundary
   (the host does nothing then either). Writes are outside the domain and reads inside it, so the loops do not
   interact. The statements and arithmetic of each assignment are the host's.

## -Minfo=accel (second compile, without -w; logs `build.20261216_012736/*.nowarn.log`)
All three files compile with rc=0 in both passes (project flags with `-w`, then without). The no-`-w` pass printed
**no warnings**, only accelerator messages. `fire_model_mod` has no accelerator messages (waits only).
| Kernel (line in tmp.f90) | Parallelism | Notes |
|---|---|---|
| extrapol_var_at_bdys_d 2384 | 4 x `gang, vector(128)`, corners `gang, vector(32)` | default present(var) |
| stop_if_close_to_bdy_d 2434 | `gang, vector(128) collapse(2)` | reduction(+:nclose) |
| calc_fuel_left_d 2486 | `gang, vector(128) collapse(2)` | reduction(+:nerr); subcell and ii/jj loops `loop seq` (marked explicitly); "Local memory used for tignf" (private 2x2, no malloc) |
| copy_lfnout_to_lfn_d 2989, update_ignition_times_d 3016 | `gang, vector(128) collapse(2)` | |
| advance_ls_reinit_d 3049 | `gang, vector(128) collapse(2)` | present lfn_curr(ifts-3:ifte+3, ...) |
| calc_tend_ls_d 3210 | `gang, vector(128) collapse(2)` | reduction(max:tbmax), reduction(+:npb,gsq,nerr,gsq_band) |
| prop_level_set_d_core 3477/3546/3616/3683 | `gang, vector(128) collapse(2)` | |
| reinit_level_set_d 3750/3862 | `gang, vector(128) collapse(2)` | |
| Select_*_d, Extrapol_d, Calc_fuel_left_at_grid_point_d, Calc_ros_wrffire_pt_d | `acc routine seq` | |

Checked: no implicit copy of a derived type, and no whole-array copyin or copyout. The only implicit copies are the
reduction scalars (`copy(nclose)`, `copy(nerr)`, `copy(tbmax,npb,gsq,nerr,gsq_band)`, as NVHPC always does for
reduction scalars). Every array is `default present`, and every compute loop got the parallelism asked for. No "loop
carried dependence prevents parallelization" on any parallel loop: the first compile showed it on the calc_fuel_left_d
subcell loops, which are sequential by design, and they are now marked `!$acc loop seq`.
SASS (`cuobjdump -sass`, private TMPDIR): level_set_mod.o has 29 device functions and ros_wrffire_mod.o 3. **0 malloc
and 0 free**, so there is no automatic array or array-section allocation in device code.

## Persistent scratch
`ls_tend_scr(ifms:ifme, jfms:jfme)` (default real), a module variable of level_set_mod. `Cfbm_scratch2d` allocates
it and does `enter data create` on the first `Prop_level_set_d` call. It is reallocated only if the memory bounds
change, so it lives for the whole run. Under `mem:managed` it is managed memory like every other fire-state array.
No other scratch: per-point arrays are private scalars or the private `tignf(2,2)`.

## What is expected to be byte identical and what is not
- **Host path (WRF_CFBM_HOST=1)**: same statements and calls as the stage-1 reference binary, so output is expected
  byte identical to it (host routines unchanged; this is the first gate below).
- **Device vs host, exact by construction**: the CFL bound (max reduction, exact; 1/(x+TOL) is monotone, so per-tile
  min = global), the band count (integer), copies, the stop decisions, and Update_ignition_times (no libm).
- **Device vs host, not byte identical (expected a few ULP per call, growing in time on the fire grid)**:
  - ROS: `umid ** bbb`, `betafl ** (-0.3)`, `spdms ** 1.41`. Host calls `__fs_pow_1` (checked in a test compile);
    device uses inlined libdevice powf. Every lfn update depends on ros.
  - Fuel fraction: REAL64 `exp`, host `__fd_exp_1` (nm of the host object) vs device libdevice exp.
  - fire_upwinding = 10 only: `cos` (host `__fs_cos_1`).
  - FMA contraction: both sides may contract `a*b+c`, not necessarily at the same places (e.g. `lfn_out**2.0 + dx**2.0`,
    the WENO weights). `x ** 2.0` is a multiply on both sides (PTX `mul.ftz.f32`; no pow on the host).
  - FTZ: device fp32 flushes subnormals (`mul.ftz.f32` in the PTX test, `__cuda_sm20_sqrt_rn_ftz_f32_slowpath` /
    `__cuda_sm3x_div_rn_ftz_f32_slowpath` in the SASS). Division and sqrt are IEEE round-to-nearest. Only subnormal
    intermediates are affected.
  - `grad_norm_residual_*` sums: different reduction order. These are diagnostics only: stored in the state, never
    read, never written to output (grep of phys/fire_behavior), so they cannot affect any result.
- Before ignition the atmosphere must be byte identical, device vs host: fire_area = 0, so there is no feedback, even
  if the positive lfn far field differs by ULPs.

## Host callers outside the three files that reach the level set
- `physics/fire_driver_mod.F90:80,84`: `Extrapol_var_at_bdys` on host fields at initialisation. Host routine
  unchanged, called before any device kernel. Unaffected.
- `share/fmc_mod.F90`, `physics/fmc_wrffire_mod.F90:301`, `state/state_restart_submod.F90:528`: `ros_param%Set_params`
  (host) rewrites ischap/bbb/betafl/phiwc/r_0 at init, at fuel-moisture updates and at restart. These run between
  steps with no kernel in flight (every step ends with a wait), and the next kernel reads the managed arrays. Unaffected.
- `tests/unit/fuel_precision_unit.F90` calls `Calc_fuel_left` (not compiled into WRF). Unaffected.
- Nothing else uses level_set_mod (grep over phys/fire_behavior).

## Not done
Not run on a GPU. No build job (forbidden while the reference runs). No gate. Stage-5 items (device halos, device MPI
reductions) and stage-6 items (feedback) are untouched. Reinit_level_set_fast_dist, the FSM solver,
Check_isolated_negative_lfn and DEBUG/PRINT output stay on the host by design.

## Gate to run once the stage-1 reference exists
1. Build a CFBM-on wrf.exe from this worktree in a new copy: `stage0_build/build_cfbm.pbs` logic, ON only (`sync_tree.sh`
   into e.g. `stage4_levelset/build_on/WRF`, `WRF_CFBM=1 ./configure` 86/1, `compile -j 1 em_real`, binary to
   `stage4_levelset/build_on/bin/wrf.exe`). No staging into production arms. Check the compile log: `accelerator regions
   generated` (count of `Generating NVIDIA GPU code`) should be 1607 + 23 = 1630. The login compiles give 22 for
   level_set_mod (13 compute regions + 9 routine seq) and 1 for ros_wrffire_mod.
2. Runs with `stage1_case/infra/run_stage1.pbs`. Its `BIN` table needs an entry for the stage-4 binary, and the arm
   needs a way to `export WRF_CFBM_HOST=1` inside the `run1` subshell before `wrf_mpiexec`; both are script edits not
   made here. Arms on the stage-1 `lc` case, `ifire=1`, 1 GPU, same namelists:
   - H = stage-4 binary with `WRF_CFBM_HOST=1`
   - D = stage-4 binary without it
   - D2 = repeat of D
   - R = stage-1 reference (`stage0_build/build_on/bin/wrf.exe`)
   `rsl.out.0000` must contain the matching `CFBM: level set runs on the host|device` line.
3. Compare with `stage1_case/infra/cmp_wrfout.py` (wrfout) and `stage1_case/cmp_fire_output.py` (`fire_output_*.nc`):
   - H vs R: every variable byte identical. This proves the host path is unchanged.
   - D vs D2: byte identical (repeat identity).
   - D vs H: wrfout byte identical up to the last output before ignition (t < 120 s). After that, the first-order
     fire-grid differences (lfn, fire_area, fuel_frac, fgrnhfx) are a few ULP at the first output after ignition,
     and burned-cell count and sum/max of fgrnhfx agree to 4 digits at the end (PLAN.md policy).
4. Then 1 vs 4 GPU on D (numtiles/num_tiles as stage 1). Halos are still host exchanges after waits.

## Risks
1. Not byte identical device vs host: powf/exp/cos libm, FMA placement and FTZ (above). This is the expected first-order
   difference, and the gate must allow it after ignition. If the user's policy demands identity on the fire grid,
   the ROS pow calls are the first place to look.
2. Calc_fuel_left_d can stop where the host would not, if a device rounding lands on the other side of a consistency
   threshold (`fire_area_ff == 0`, `< 1-1e-6`). The host rerun then does not stop, and the fallback generic message is
   printed.
3. Managed memory: every host halo exchange and MPI reduction (7 halos + 12 reductions inside the level set per step)
   moves the touched pages to the host and back. Expect a performance cost until stage 5. Correctness is unaffected
   because each host access follows a wait.
4. The selector message goes to stdout once per rank (rsl.out.*).
5. Line lengths: some switched calls in fire_model_mod.F90 exceed 132 columns (the original line 110 already did).
   nvfortran accepted them without `-w` with no message.
