# Phase 47 FIRE port (legacy SFIRE, ifire=2) - agent FIRE notes, 2026-10-20

Tree: `tracks/PORT/tree/WRFV4.8.0` (copy of the COMBINED2 base). Only the seven files
`phys/module_fr_fire_{util,phys,core,model,atm,driver,driver_wrf}.F` changed. No call site, Registry,
spotting or other file touched. Patch vs COMBINED2: `notes/FIRE.patch` (4203 lines, +3498/-133).
Plan stages 1-4 done in one tree (de-pointering + scratch + device kernels + moisture). Nothing built or run.

## Design (all files)
- Every new compute construct: `parallel loop gang vector collapse(2|3) default(present) async(1)`
  (queue 1 = queue of the RSL halo pack/unpack and of the dynamics, so halo -> kernel order is the queue order;
  no wait is needed between a HALO_FIRE_* include and the next fire kernel).
- Reductions (`tbound` max, NaN sum, ignition count, error keys/counts, moisture min/max) are async(1)
  followed by `!$acc wait(1)` before the host reads the scalar.
- Host code that reads device-written data waits first: `!$acc wait(1)` added at the top of the host debug/stat
  routines (`print_3d_stats`, `fun_real`, and in `print_chsum`, `write_array_m3` after their early return), before
  every host-path branch, after the two halo blocks of `fire_driver_em` (host init reads halo data: fixes the
  async-unpack race of plan risk 2), after each halo include of the HOST `prop_ls_rk3`/`reinit_ls_rk3`, before a
  scratch reallocation, and at the end of `fire_driver_em_step` (add_a2a, spotting, output then see final data).
- Kernels see only dummies (grid arrays passed from host code, persistent scratch) and local scalars: no `grid%`,
  no `fp%` in any kernel. `fp` (pointer type) is still built in `fire_driver_em` but used only by host paths.
- Module flags read in kernels are copied to local scalars first (firstprivate); `fire_advection` is an argument
  of `fire_ros_pt`.
- Persistent scratch in `module_fr_fire_util` (`fire_scratch2d/3d`: exact bounds, realloc only on change,
  `enter data create`): fs_lfn_out, fs_tend, fs_ffb, fs_ffe, fs_ua, fs_va, fs_altw/altub/altvb/hgtu/hgtv,
  fs_hfx, fs_qfx, fs_fmc_k, fs_fmc_f, fs_za.
- Fuel/moisture tables: device copies `d_*` (allocatable, enter data create + update device) filled by
  `fire_tables_to_device` at the end of `init_fuel_cats` (after the broadcasts; the only place the tables change).
  NOT `!$acc declare create` on the DATA tables: NVHPC 25.9 emits an invalid NVVM initializer (`float 0`) for
  them (compile abort). `ksb(204)` -> `ksb_tab` PARAMETER (built once, same values as the per-call local table), copied to `d_ksb`
  for the device (the PARAMETER array is not referenced in device code, to stay off the module static-init path).
- NVHPC 25.9 also aborts (NVVM "parse constant expression type mismatch") when a kernel sits in a routine with
  FORMAT/SAVE static data (`fire_model`): its kernels live in small helper routines
  (`fire_model_copy_d/perim_d/const_d/burnt_d`, `fire_driver_scale_d`).
- Statement-preserving: device kernels are copies of the host statements in the same order; diffed routine by
  routine (tend_ls, advance_ls_reinit, fuel_left, fuel_left_cell_1, ignite_fire, nearest, tign_update,
  set_fire_params, advance_moisture, interpolate_atm2fire, fire_tendency): differences are only array/flag renames,
  removed prints/crashes (moved after the kernel), the goto->exit flag, and the locals listed below.

## Per routine: device / host
| routine | device version | strategy | host path kept (selector) |
|---|---|---|---|
| interpolate_atm2fire | interpolate_atm2fire_d(+_dw) always | NaN init, altw (collapse 3), altub then hgtu, altvb then hgtv (split per array, same values), per-column k search with exit flag (no goto), edge copies, continue_at_boundary_d, uah/vah copies (DEBUG_OUT is defined), 2 gathers, zcoupling | original kept in file, unused |
| interpolate_2d | interpolate_2d_d | fine-node GATHER: each node searches the coarse cells j2 in [jc-3,jc+2], i2 likewise, with the host rjo/js/je and rio/is/ie formulas, takes the largest j2 then largest i2 (= sequential last writer) and evaluates the host statement once; uncovered nodes untouched | init (interpolate_z2fire) |
| continue_at_boundary | continue_at_boundary_d | x strips, y strips, corners (one serial kernel), in that order; EX -> routine seq fire_ex | init |
| prop_ls_rk3 + tend_ls | prop_ls_rk3_d(+_dw), tend_ls_d | 4 stage kernels, 3 tend kernels with reduction(max:tbound) | `fire_upwinding_on_device()` false: fire_upwind_split/=0 or fire_upwinding 0, 4, other (those read diff2x/diff2y left over from the previous point) |
| select_*, fire_ros | routine seq, VALUE inputs; fire_ros -> fire_ros_pt (point values) | fire_ros kept as host wrapper with the fp interface (write_fuels_m, host tend_ls) | - |
| reinit_ls_rk3 + advance_ls_reinit | reinit_ls_rk3_d, advance_ls_reinit_d always | s0/s3 kernel, 3 RK kernels + strips, min kernel | original kept for nothing (unused) |
| tign_update | tign_update_d always | kernel; boundary_guard>0: device count, host loops replay the crash | - |
| calc_flame_length | calc_flame_length_d | kernel | - |
| ifun 5 copy / observed perimeter | fire_model_copy_d / fire_model_perim_d (reduction +) | | - |
| ignite_fire + nearest | ignite_fire_d, nearest_d | reduction(+:ignited); early time-window return on host | fire_print_msg>=2 (in-loop WARNING at level 2, prints at 3) |
| fuel_left (+cell_1) | fuel_left_d, fuel_left_cell_1_d | one thread per cell, 2x2 sub-cells sequential in host order; averaging kernel; consistency kernel with reduction(max:fmax); any crash condition -> count, then the host fuel_left reruns on the same input and stops with its own message | fuel_left_method/=1 |
| burnt update, heat_fluxes | fire_model_burnt_d, heat_fluxes_d | | - |
| sum_2d_cells + scaling | sum_2d_cells_d (per atm cell, ir*jr sum in host order), fire_driver_scale_d | | - |
| fire_tendency | fire_tendency_d(+_dw) | zero (collapse 3), hfx/qfx (collapse 3, exp), tendency (collapse 3) | fire_sfc_flx/=0 (TG, upstream uninitialised z_w) |
| add_fire_tracer_emissions | add_fire_tracer_emissions_d | one thread per row j, upstream `do i=i_st,i_st` kept, ir*jr sum sequential; `tracer(ims,kms,jms,p_fire_smoke)` passed as explicit 3-D dummy; called only if num_tracer>0 (host loop is a no-op otherwise) | fire_smk_scheme/=0 |
| advance_moisture | advance_moisture_d | points (i,j) parallel, classes k sequential inside; min/max reductions; t2/psfc/q2 check: device count + host replay of the check loop (same message); NaN / bad initialization crash -> min key in host loop order (j,k,i) and the same crash text after | fire_print_msg>=3 (prints in the loop) |
| fuel_moisture | fuel_moisture_d(+_dw) | zero, per class: copy, interpolate_z2fire_d (gather), weighted add in class order | - |
| set_fire_params | set_fire_params_d at ifun 4 (moisture update) | kernel, reduction(+:nerr); bad category -> first in host loop order, same message+crash after | init (ifun 2) and write_fuels_m keep the host original |
| print_2d/3d_stats | print_2d/3d_stats_d, _vec_d, _by_slice_d | NaN check = device sum reduction (sum is NaN, as host), then wait; host original runs only if NaN found or fire_print_msg/=0 | statistics |

Stays host: init (ifun 1-2, namelist.fire, bcasts, set_nfuel_cat, init_no_fire, set_ideal_coord, interpolate_z2fire),
fire_print_msg>=1 statistics/MPI (fun_real, print_chsum), file dumps, the selectors above, spotting, CFBM.
Fire-off (ifire=0): none of these files executes; call sites untouched, so fire-off byte identity is structural.

## Locals initialised (upstream reads them undefined; rule 7)
- tend_ls_d: `ros_base=0.` before fire_ros_pt (chaparral branch never sets ros_base; host carries the previous
  point's value); `rr=0.` per point (only passed, unused, to select_2nd).
- advance_moisture_d: `EMC_w=EMC_d=rlag=0.` per (i,j,k) (undefined upstream if wetting/drying model /=1;
  defaults are 1, so no effect on default runs); `fmc_old=0.` (only reached on the crash path).
- fire_ros_pt: ros_base intent(inout) so the host wrapper keeps the caller's carry-over value (host unchanged).
- interpolate_atm2fire_dw: altvb not NaN-initialised (as upstream); scratch keeps old values instead of stack garbage.

## Transcendentals now on the device (new scheme: GPU-vs-GPU gating)
powf (`umid**bbb`, `betafl**(-0.3)`, `spdms**1.41`, `**0.46`, `x**2.0`, set_fire_params `savr**...`, moisture
`H**0.679/0.753`), expf (fuel_left_cell_1, set_fire_params, fire_tendency, moisture, fmep decay), logf
(interpolate_atm2fire k search, zcoupling, moisture), tanhf (moisture). sqrt exact. Scalars `logfwh` stay host.

## Compile check (cc1.sh, NVHPC 25.9, dependency order util, phys, core, model, atm, driver, driver_wrf)
All 7: rc=0, NVFORTRAN-W 0 (base 0), severe 0. Implicit copies: only reduction scalars
(nign, nerr, fmax, nbad, tbmax, errkey, rh/rain min/max, bb); no array implicit copy (all `default present`).
68 GPU compute regions + routine seq; 0 malloc/free in device SASS of all 7 objects (cuobjdump).
Lost-store scanner (phase 29, --loose): 0 candidates (it sees all 40 device units).
Outputs: `tracks/PORT/cc_FIRE/` (base compile in `cc_FIRE/base/`).

## Risks / what the run must check
1. `default(present)` relies on managed memory being treated as present (memory note: managed never enforces the
   present table). A failure shows at the first fire kernel as "not present" (run with NV_ACC_NOTIFY if needed).
2. Gather window of interpolate_2d_d (j2 in jc-3..jc+2): verify uf/vf/fmc_f equal to the host scatter in G1.
3. ~27 NaN-check reductions + waits per step (stats routines) -> launch/sync bound on small meshes; stage 5 can
   batch them into one device flag per step.
4. libm (powf/expf/logf/tanhf) host vs GPU differences move ignition times near the front by O(dt) (plan sec. 7).
5. ksb(int(nfuel_cat)) with nfuel_cat outside 1..204 is out of bounds on host and device (upstream UB).
6. Host fallbacks mixed with device kernels (fire_upwinding=4, fire_print_msg>=2, fuel_left_method=2,
   fire_sfc_flx=1, smk_scheme=1) are correct only through the added waits + managed memory; exercise at least
   fire_upwinding=4 and fire_print_msg=1 once.

## Run-time tests needed (lead)
- Build the tree; G0: 5 km coast/ocean 3 steps + CONUS 2 h byte identical to base (fire off; structural).
- em_fire `hill_simple`, `fire_print_msg=0`, `fire_print_file=0`, 60 min, 1 GPU and 4 GPU (2x2): SUCCESS,
  burned area grows monotonically (G4).
- Repeat identity (G2): same binary twice, byte identical wrfout all frames (1 and 4 GPU; hill_big 4/8 GPU).
- Host vs GPU (G3): vs stage-0 host fallback (production binary) + 3 host THM 1-ULP members: burned area,
  front position, tign_g, domain GRNHFX, lowest-level theta, fire_smoke inside 1.5x the host spread.
- Coverage: hill_simple with fire_print_msg=1 (host stats/MPI path) and with fire_upwinding=4 (host level set);
  `rain` case with fmoist_run=.true., fmoist_interp=.true. (advance_moisture_d, fuel_moisture_d,
  set_fire_params_d) vs host.
