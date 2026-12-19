# Phase 60 stage 5: first full build of the CFBM GPU port (all device code integrated)

Date 2026-12-16. Worktree `phase60_wt`. Nothing committed, no model run. Inputs: the edits of stage 4 (level set),
stage 4b (physics + fuel moisture) and stages 3+6 (coupling), as left in the working tree.

## 1. Integration check (before the build)

### Selectors as they now stand
| Group | Function (file) | Host when set (non-empty) | rsl line on first call |
|---|---|---|---|
| level set | `Cfbm_ls_on_device` (physics/level_set_mod.F90) | `WRF_CFBM_HOST` or **`WRF_CFBM_HOST_LS` (added here)** | `CFBM: level set runs on the device\|host ...` |
| physics + fuel moisture | `Cfbm_phys_on_device` (physics/fire_physics_mod.F90) | `WRF_CFBM_HOST` or `WRF_CFBM_HOST_PHYS` | `CFBM: fire physics runs on ...` |
| coupling (atm->fire, fire->atm) | `Cfbm_coupling_on_device` (io/wrf_mod.F90) | `WRF_CFBM_HOST` or `WRF_CFBM_HOST_COUPLING` | `CFBM: coupling runs on ...` |

Before this stage the level set read only `WRF_CFBM_HOST`, so it could not be put on the host alone. All three use the
same `get_environment_variable(..., length=)` test, read once and cached.

`WRF_CFBM_HOST` set: all three return `.false.`; every `if (x_dev) ... else <original> end if` takes the original
branch (original calls, original OMP directives). Extra statements on that path are only `!$acc wait(1)` on an empty
queue (call site x3, Print_summary, and the one added here), i.e. no-ops.

### Mixed configurations: host reads of device-written fields
Read from `git diff` of fire_model_mod.F90, fire_driver_mod.F90, level_set_mod.F90 (selector), wrf_mod.F90 (selector),
module_first_rk_step_part1.F. Per step, in execution order:

| Host statement (group) | Reads | Possible device writer still on queue 1 | Wait before it |
|---|---|---|---|
| host interp at call site (C host) | WRF atm fields | WRF async kernels, halo unpack | call-site wait (else branch), existing |
| host `Advance_fmc_model` (P host, fmoist) | fire_rain/t2/q2/psfc | device coupling (C dev) | `if (fmoist_run) wait` at call site, existing |
| **host `Prop_level_set` (L host)** | **uf, vf; ros_param arrays** | **device coupling (C dev, no wait when fmoist off); `Set_params_d` (P dev + fmoist, never waited)** | **none before this stage: added** |
| host Calc_flame_length (P host) | ros, iboros, fire_area | level set (L dev) | `if (ls_dev) wait` after Update_ignition_times, existing |
| tign/lfn halos, fast-dist, Check_isolated, perimeter ignition | lfn, tign_g | level set (L dev) | `if (ls_dev)` waits, existing |
| same, while `Calc_flame_length_d` (P dev) may run | lfn, tign_g, lfn_out | kernel writes only flame_length, ros_front (reads ros, iboros, fire_area) | not needed: disjoint arrays |
| host Reinit/Copy (L host) with `Calc_flame_length_d` in flight | lfn*, tign_g | as above, disjoint | not needed |
| halos after line ignition, host Extrapol/Calc_fuel_left (L host) | lfn, tign_g | `Ignite_fire_line_d` (P dev) | unconditional wait in the P-dev branch, existing (also drains Calc_flame_length_d) |
| host Calc_fire_fluxes/emissions (P host) | fuel_frac_burnt_dt, fire_area | Calc_fuel_left_d (L dev) | `if (ls_dev)` wait, existing |
| Print_summary | uf, vf, fire_area, fgrn* | any | unconditional wait, existing |
| host Provide_atm_feedback (C host) | fgrnhfx, fgrnqfx, emis_smoke | P dev / L dev | wait in the else branch, existing; P dev also waits at end of Advance_fire_model |
| WRF after the CFBM block (add_a2a sync kernels, output) | rthfrten, rqvfrten, grn*, tracer | Provide_atm_feedback_d (C dev) | `if (coupling dev) wait`, existing |

The only gap was the host level set with device coupling or device fuel moisture. It was unreachable before (no
per-group level-set switch) and becomes reachable with `WRF_CFBM_HOST_LS`. Fix: `!$acc wait(1)` at the head of the
host branch of `Prop_level_set` in `Advance_fire_model`. No device kernel is launched between it and the later host
level-set code except `Calc_flame_length_d`, whose arrays are disjoint (table).

Device kernels reading fields that host code of another group wrote: in every case the host write completes before the
kernel is launched (host code is synchronous and precedes the launch in program order), so managed migration orders
it. No host statement writes a field that an in-flight kernel of another group reads or writes (checked for
`Calc_flame_length_d`, the only kernel left in flight across host code of another group).

Queue 1 is empty at the end of the CFBM block in every combination (C dev: final wait; C host: P dev waits at the end of
Advance_fire_model, L dev waits after Calc_fuel_left_d, Print_summary/feedback waits).

The coupling agent's assumption (fmoist wait placement: the level set is the first device consumer, with a wait before
any host read of uf/vf) holds for L dev. For L host it is now covered by the new wait; comment added at the call site.

## 2. Makefile
`check_deps.py` (USE statements + submodule parent of the 29 CFBM sources vs. `phys/Makefile` prerequisites and list
order) found exactly the two optional lines the reports named, both correct. Added:
- `fire_behavior/io/wrf_mod.o: ... fire_behavior/share/interp_mod.o` (wrf_mod now `use interp_mod`)
- `fire_behavior/physics/ros_wrffire_mod.o: ... fire_behavior/io/stderrout_mod.o` (new `use stderrout_mod`)
After: 29 objects, 0 differences. Users outside CFBM: `frame/module_domain_type.F`, `frame/module_configure.F`
(state_mod, namelist_mod: frame/Makefile), `dyn_em/start_em.F` (initialize_mod), `dyn_em/module_first_rk_step_part1.F`
(advance_mod, wrf_mod, interp_mod, coupling_mod): all already have prerequisites (dyn_em/Makefile, frame/Makefile).
Make follows prerequisites transitively, so an edit to any CFBM module rebuilds every CFBM user and, via state_mod /
namelist_mod, frame/ and what depends on module_domain. Every other WRF file using CFBM modules was found by grep.

## 3. Build
Scripts (copies of stage 0, only build directory / job name changed): `build_cfbm.pbs` (job name `p60_s5build`,
`S=` this folder, TAG `dev`, CFBM=1 only, `ngpus=1` in the select line as stage 0 passed it on qsub; account WYOM0247,
queue develop, premium, same modules via `run/environment_derecho.sh`, configure 86/1), `sync_tree.sh` (DEST check ->
stage5_integration), `nogit/git` (log path -> here). stage0_build/build_on, build_off and the p60_s1 jobs not touched.

| Job | Result | Logs |
|---|---|---|
| 8556013.desched1 (attempt 1 of 3) | **BUILD OK**, Exit_status 0, walltime 01:18:57; em_real 4635 s, em_les 39 s | `logs/build_dev.pbs.log`, `logs/build_dev.8556013.desched1/{job,compile,compile_les,configure,clean}.log`, `configure.wrf`, `SOURCE_STATE.txt` |

No compile failure, so no source fix for the build. The 18 changed files in the build copy are byte identical to the
worktree (cmp). `logs/git_calls.log`: not created (no git call in the build).

## 4. After the build
Binaries (drop-in for stage0_build/build_on: same layout, em_real pair in bin/, ideal/LES pair in bin_les/):
| Binary | sha256 |
|---|---|
| build_dev/bin/wrf.exe (em_real) | 7cb0d66953b8086c34e5f942b72312d5ac8206ead0e5c5dd157d3d11b8fb69b0 |
| build_dev/bin/real.exe | d8f3803ca798007b4ba15691e0dc0792c012a240eb9be0cdb635b648c73c8668 |
| build_dev/bin_les/wrf.exe (em_les) | 30477b0011114528fac46e9d60b382f1b827c3de7a568d27a5df8da7b44989dd |
| build_dev/bin_les/ideal.exe | 86f46d2322fb04d909a3179692642bf5a6c58ac6fb1147a002ca7eadc812ca1b |

Job checks (job.log): ENVCOMPDEFS `-DWRF_CFBM -DPNETCDF_QUILT=1`; 29 CFBM objects; 557 `state_mod_` symbols in
wrf.exe, real.exe, ideal.exe; 939 compile lines with -DWRF_CFBM; sm_80 only; Cray MPICH + GTL; ldd clean.
`Prop_level_set_d`/`Cfbm_coupling_on_device` symbols present in both wrf.exe (nm).

**Accelerator regions: 1656** (`Generating NVIDIA GPU code` in compile.log) = stage-0 build 1607 + 49. Expected from
the reports: 1607 + 23 (stage 4: level_set_mod 22, ros_wrffire_mod 1) + 15 (stage 4b: fire_physics 4, fmc_wrffire 8,
ignition_line 2, ros_wrffire +1) + 11 (wrf_mod) = 1656. Match. compile_les.log: 0 regions (only wrf.exe relink,
module_initialize_ideal, ideal_em, ideal.exe).

Per changed file in the full log (`per_file_check.py` -> `per_file_em_real.txt`):
| Object | -acc=gpu + mem:managed | regions | NVFORTRAN-W/S/F |
|---|---|---|---|
| level_set_mod | yes | 22 | 0 |
| ros_wrffire_mod | yes | 2 | 0 |
| fire_physics_mod | yes | 4 | 0 |
| fmc_wrffire_mod | yes | 8 | 0 |
| ignition_line_mod | yes | 2 | 0 |
| wrf_mod | yes | 11 | 0 |
| fire_model_mod, fire_driver_mod, mpi_mod, namelist_mod, initialize_mod, module_first_rk_step_part1 | yes | 0 (waits only) | 0 |
Whole compile.log and compile_les.log: 0 `NVFORTRAN-[WSF]-` lines. The build uses `-w`, so warnings would be hidden
there: the 8 changed CFBM files (`nowarn_recompile.sh`, from the build copy's `.tmp.f90`, `.mod`/objects to `nowarn/`)
and module_first_rk_step_part1 (its exact compile line minus `-w`) were recompiled on the login node without `-w`:
all rc 0, 0 NVFORTRAN-W/S/F, region counts as above (`nowarn_summary.txt`, `nowarn/*.nowarn.log`).

**CFBM-off untouched**: edits outside phys/fire_behavior are 7 files. `dyn_em/module_first_rk_step_part1.F`: all 119
added lines (0 removed) lie inside `#ifdef WRF_CFBM` blocks in the new file (`check_ifdef.py`). The other six are the
stage-0 build files (`Makefile`, `clean`, `configure`, `dyn_em/Makefile`, `frame/Makefile`, `phys/Makefile`): no cpp;
their CFBM parts are active only with -DWRF_CFBM in ENVCOMPDEFS (`ifneq`/`CFBM_ON`) or are prerequisites of objects
that only the `cfbm` target builds; `clean` only removes more files. My Makefile change is two prerequisites on CFBM
objects. So the CFBM-off configuration compiles the same source as stage-0 build_off. CFBM-off was not rebuilt.

## Files changed by this stage
| File | Change | Why |
|---|---|---|
| `phys/fire_behavior/physics/level_set_mod.F90` | `Cfbm_ls_on_device` also reads `WRF_CFBM_HOST_LS`; messages/comments | per-group bisection of the level set |
| `phys/fire_behavior/physics/fire_model_mod.F90` | `!$acc wait(1)` at the head of the host `Prop_level_set` branch; comment | host level set reads uf/vf (device coupling) and ros params (`Set_params_d`) without a wait otherwise |
| `dyn_em/module_first_rk_step_part1.F` | 1 comment line (inside `#ifdef WRF_CFBM`) | the fmoist-wait comment now names the host-level-set case |
| `phys/Makefile` | 2 prerequisites (wrf_mod -> interp_mod, ros_wrffire_mod -> stderrout_mod) | USE-derived list complete (incremental rebuild safety) |
New here: `build_cfbm.pbs`, `sync_tree.sh`, `nogit/git`, `check_deps.py`, `check_ifdef.py`, `per_file_check.py`,
`nowarn_recompile.sh`, `build_dev/`, `nowarn/`, `logs/`.

## Open issues
1. Nothing has run. Gates (H vs stage-1 reference, D vs D2, per-group arms with WRF_CFBM_HOST_LS / _PHYS / _COUPLING)
   are as the three reports describe; `stage1_case/infra/run_stage1.pbs` still needs a BIN entry and a way to export
   the variables in the run subshell.
2. The wait analysis above is by code reading; only D vs D2 self-comparison and the mixed arms can show races.
3. Combinations newly reachable with WRF_CFBM_HOST_LS (L host with C and/or P on the device) have no report-side
   analysis beyond section 1.
4. Incremental builds: the dependency lines are complete for direct USE; a stale `.mod` can still arise if objects are
   rebuilt outside make (e.g. login-node compiles writing into a build's main/). Full clean builds are unaffected.
