# Phase 60 stages 3 + 6: OpenACC device version of the WRF <-> CFBM coupling

Date 2026-12-16. Worktree `phase60_wt`. Nothing committed, no batch job, no full build. Compiles read the `.mod` files of
`stage0_build/build_on/WRF/main` (read only) and write only to `build.<date>/` here. Status: **written and compiled, not
run.** Correctness so far rests on the compiles, the `-Minfo`, SASS and host-asm checks, and the statement diff review.

## Files changed (only these two)
| File | Change |
|---|---|
| `phys/fire_behavior/io/wrf_mod.F90` | `use interp_mod` (HINTERP_* constants), `Print_message` added to the stderrout_mod import, new public names, module variables (selector cache, tables), new routines at lines 400-1250. The only removed line is the old `use stderrout_mod` line. Host routines are byte for byte unchanged. |
| `dyn_em/module_first_rk_step_part1.F` | Inside the `#ifdef WRF_CFBM` blocks only: a second `use wrf_mod` line; device branches `Cfbm_atm_to_fire` and `Cfbm_fire_to_atm`; waits as listed below. The host code is unchanged apart from the `if/else/end if` around it and one added wait. |

`interp_mod.F90`, `proj_lc_mod.F90`, `state_mod.F90`, `initialize_mod.F90`: **not changed** (see deliberate difference 1).

## Routines added (wrf_mod.F90)
| Routine | Line | Host original | Kind |
|---|---|---|---|
| `Cfbm_coupling_on_device` | 409 | none (selector) | host |
| `Init_cfbm_interp_tables` | 445 | none (builds tables once, key check) | host |
| `Calc_interp_tables` | 489 | `Calc_ij` + index/weight statements of `Interp_horizontal_nearest/_bilinear` | host |
| `Hinterp_pt_d`, `Hinterp_sum_pt_d`, `Hinterp_lev_pt_d` | 553, 585, 623 | final statement of the same two routines (2-D, rainc+rainnc, level k of 3-D) | routine seq, VALUE |
| `Interp_wrf2dvars_to_cfbm_d` | 654 | 5 `Interp_horizontal` calls (znt, t2, q2, psfc, rainc+rainnc) | 1 kernel per tile |
| `Interp_wrf10mwinds_to_cfbm_d` | 704 | `Interp_horizontal`(u10, v10) + `state_fire_t%Apply_wafs` | 1 kernel per tile |
| `Interp_wrfwinds_to_cfbm_d` | 758 | `Interp_wrfwinds_to_cfbm` + `Calc_fire_wind` + `Interp_profile` | 1 fused kernel per tile |
| `Provide_atm_feedback_d` (+ host `Check_dims_d`) | 906 | `Provide_atm_feedback` | 1 kernel + calls |
| `Fire_tendency_d` | 1041 | `Fire_tendency` | 2 kernels |
| `Calc_rh_d` | 1187 | `emis_mod Calc_rh` | routine seq, VALUE |
| `Calc_smoke_aod_d` | 1209 | `emis_mod Calc_smoke_aod` | 1 kernel |

Every compute construct is `async(1) default(present)`. Kernels see only dummies and local scalars. The call site
passes the `grid%...` components and the table module variables as actual arguments. There are no array sections or
automatic arrays in device code.

## Selector
`Cfbm_coupling_on_device()` returns `.true.` unless `WRF_CFBM_HOST` or `WRF_CFBM_HOST_COUPLING` is set and non-empty
(`get_environment_variable ... length`, the same test as stage 4). The answer is read once, cached in
`cpl_dev_checked/cpl_dev_selected`, and one line per rank is printed on the first call:
`CFBM: coupling runs on the device (set WRF_CFBM_HOST_COUPLING=1 for the host path)` or
`CFBM: coupling runs on the host (WRF_CFBM_HOST is set | WRF_CFBM_HOST_COUPLING is set)`.
level_set_mod is not touched. `WRF_CFBM_HOST` puts both groups on the host, `WRF_CFBM_HOST_COUPLING` only this one.
No combination gives device coupling with a host level set.

## Interpolation tables
- Module variables of wrf_mod: `cfbm_tab_i, cfbm_tab_j` (integer) and `cfbm_tab_di, cfbm_tab_dj` (REAL64), shape
  `(ifms:ifme, jfms:jfme)`, managed (CFBM is compiled with mem:managed), plus `enter data copyin`.
  - Bilinear: `i0, j0, di, dj`. Nearest: `i_in, j_in` (di/dj = 0, unused).
  - Cells outside the tiles are 0 and never read.
- **When filled**: `Init_cfbm_interp_tables` builds them on the host at the first device-coupling call of the process,
  before any coupling kernel. It runs `Calc_interp_tables` with the arguments the host path gives `Interp_horizontal`
  (`ids, ide - 1, jds, jde - 1`). On later calls it compares a 15-integer key and returns:
  - `ilo, ihi, jlo, jhi`, `hinterp_opt`;
  - fire memory bounds, `num_tiles` and tile ends;
  - the bits of lat/lon of the first tile cell (a guard against a second fire grid).

  If the key differs it waits, does `exit data delete`, and rebuilds.
- **Restart**: the tables are not written to the CFBM restart file. A restart run is a new process, so they are
  recomputed at its first coupling call from the re-initialised lats/lons/proj.
- **Inputs constant in time (verified by grep over the compiled CFBM sources, nuopc/ and tests/ excluded)**:
  - `state_fire_t%lats/lons` are written only by `Init_latlons` (state_mod.F90:869). Its callers are Init_domain
    (:625/:636/:655) and `Init_restart_projection` (state_restart_submod.F90:215, standalone restart mode only). Inside
    WRF, `has_wrf_metadata` selects INIT_MODE_WRF, including on restart, and `Read_restart` does not write them.
  - `proj` is assigned once (state_mod.F90:664). `Read_restart` only validates it (state_restart_submod.F90:377-412).
  - `hinterp_opt` is written only by the namelist read and broadcast (namelist_mod.F90:618/714).
  - The tiles are written only in Init_tiles / Init_tiles_in_wrf (state_mod.F90:941, tiles_mod.F90:89).
  - `ims..jde` are WRF patch/domain bounds, fixed for a non-moving domain. The key check covers them anyway.
- **Same Calc_ij**: `Calc_interp_tables` calls `proj%Calc_ij` through the same type-descriptor indirect call
  (`call *0x8(%r12)`, relocation `proj_lc_mod___proj_lc_t___td_`) as the host `Interp_horizontal_bilinear`
  (`call *0x8(%rax)`). No trig is inlined (objdump of both objects). So `i_real, j_real` and the derived
  `i0, j0, di, dj` are the host's values.

## Device path order and waits (module_first_rk_step_part1.F)
1. `HALO_EM_CFBM.inc` (async(1) unpacks).
2. `Init_cfbm_interp_tables` (host; returns at once after the first call).
3. `Interp_wrf2dvars_to_cfbm_d`.
4. Winds:
   - opt 0: `HALO_EM_CFBM_WINDS.inc` (it waits inside before MPI), then `Interp_wrfwinds_to_cfbm_d`, which reads fz0
     from step 3 on the same queue;
   - opt 1: `Interp_wrf10mwinds_to_cfbm_d`.

   There is **no wait** between the halos and the kernels: they share queue 1.
5. `if (fmoist_run) !$acc wait(1)`. This is the only host reader of the interpolated fields in `Advance_state` before
   the level set's first wait: `Advance_fmc_model` reads fire_rain/t2/q2/psfc. In the device path,
   `Advance_fire_model` starts with `Prop_level_set_d` (queue 1, reads uf/vf). Print_summary (uf, vf) and Save_state
   (all seven fields) run after the stage-4 waits.
6. `Advance_state`.
7. `Provide_atm_feedback_d` per tile (Fire_tendency_d and Calc_smoke_aod_d inside), then `HALO_EM_TRACER_E_5`
   (tracer_opt 3).
8. **`!$acc wait(1)`** (device path only). Reason: rthfrten/rqvfrten are read later in the step by synchronous kernels
   (`phy_fr_ten -> add_a2a`, phys/module_physics_addtendc.F:2487, no async). NVHPC does not order the sync queue
   against queue 1 (memory note acc-async-sync-streams-do-not-serialise, phase 16 measurement). grnhfx..aod and the
   tracer also go to host output.
9. Handle_output, Write_restart.

Per step and tile on the device path: 2 kernels for atmosphere -> fire (2-D fields + winds, either wind option),
3 for the feedback (+1 AOD kernel with tracer_opt 3), and 1 wait (2 with fmoist_run). The host path is unchanged: the two stage-0 waits are kept. One new wait was added
before the host `Provide_atm_feedback`, because with `WRF_CFBM_HOST_COUPLING` the level set (and any later device
flux code) may still be writing fgrnhfx/fgrnqfx/emis_smoke on queue 1. In pure host mode the queue is already empty
there.

## Deliberate differences from the host statements (`diff_review.txt`, from `diff_review_s36.py`)
1. **Tables in wrf_mod module variables, not in state_fire_t.** The first attempt added 5 fields to state_fire_t and
   the helpers to interp_mod. module_first_rk_step_part1.F then failed to compile against the build copy's `.mod` files:
   `NVFORTRAN-S-0000-Internal compiler error. import: module interp_mod ... member symbol calc_interp_tables ... not found!`
   (that build dir was removed after the redesign).
   - The cause: nvfortran `.mod` files reference used-module members by offset. A change to state_mod or interp_mod
     makes every downstream `.mod` stale (all of CFBM, frame/module_domain_type, module_domain, ...). That forbids a
     login-node check of the call site, and the change would alter TYPE(domain) (grid-copy trap).
   - With the tables in wrf_mod only wrf_mod.mod changes, and only module_first_rk_step_part1 uses wrf_mod (grep). CFBM
     runs one fire domain (PLAN.md), and the key check rebuilds if another grid ever calls.
   - Edits to interp_mod and state_mod were reverted (`git status`: both unmodified).
   - Moving the tables into state_fire_t later is mechanical: 4 arrays + key in the type, and the call site passes
     `grid%fire_state%...`. It needs a full rebuild.
2. **Horizontal interpolation** (`Interp_horizontal_nearest/_bilinear` vs `Calc_interp_tables` + `Hinterp_*_pt_d`):
   - The loop over cells with `Calc_ij` and the index/weight statements runs once (host, table). The final statement
     runs per cell on the device and is the same text: bilinear `i1 = min(i0+1, ihi)`, `j1`, and the REAL64 4-term
     sum rounded to default real; nearest `data_in(i_in, j_in)`.
   - rainc + rainnc: the host passes an array expression (default-real temporary). The device forms each corner sum in
     a default-real local first.
   - The host loops field by field over all tiles. The device does all fields per cell (cells are independent).
3. **Interp_profile fused** (`Interp_wrfwinds_to_cfbm_d`):
   - No fire-grid 3-D arrays. Each cell interpolates horizontally, with the same statement and table, only the levels
     the search reads, when it reads them: altw(kfds); altw(k+1) per search step; u/v at k (and k-1) at the found
     level, or kdmax.
   - The automatic arrays altw/hgt become rolling scalars `altw_k, altw_k1, altw_b, hgt_prev`. `hgt(k)` is the same
     statement.
   - The host's assumed-shape mapping (`uin(k)` = fire level `kfds - 1 + k`) is kept literally (kfds = 1 in WRF).
   - `logfwh` and `fire_wind_height_local` (cell-independent) are formed once on the host with the Interp_profile
     statements and passed in, so they carry the host libm value.
   - `cap_winds = .false.` in the host call, so that block is absent.
4. **Apply_wafs**: `waf = waf_cat(int(nfuel_cat(i,j)))` with `waf_cat = grid%fire_state%fuels%waf` passed as a plain
   array. It multiplies the default-real gathered value: the same arithmetic as the host's store, then multiply.
5. **Provide_atm_feedback_d**:
   - `config_flags` is replaced by the scalar `fire_atm_feedback` (the only component read).
   - smoke_tracer is not optional. The call site passes `tracer(ims,kms,jms,p_fire_smoke)` (element sequence, no
     section temporary).
   - The i-loop starts inside the collapsed nest (jbase/ibase computed per cell). Outputs are intent(in out).
   - Check_dims is copied as a host internal `Check_dims_d`.
6. **Fire_tendency_d**: the automatic arrays hfx/qfx become per-column rolling scalars. One thread per (i, j) runs k
   sequentially with the host statements. It writes the divergence of level k-1 once hfx/qfx of level k exist. The
   zeroing loop and the early return are unchanged.
7. **Calc_smoke_aod_d**: the `DEBUG_LOCAL` (= .false. parameter) Print_profile is dropped. `Calc_rh_d` takes VALUE
   (and drops an unused `i, j, k`).

## -Minfo=accel (logs `build.20261216_014839/*.log`)
- wrf_mod: rc 0 with `-w` and without. The two logs are byte identical: **no warnings**, only accelerator messages.
  11 GPU code units (7 compute regions + 4 routine seq).
- module_first_rk_step_part1.F (worktree source, dyn_em flags, against the new wrf_mod.mod and the build copy's other
  `.mod` files): rc 0 in both passes, empty logs (no warnings, no accelerator regions in the file: waits only).

| Kernel (tmp.f90 line) | Parallelism | Notes |
|---|---|---|
| interp_wrf2dvars_to_cfbm_d 686 | `gang, vector(128) collapse(2)` | default present (6 WRF 2-D, 4 tables, 5 outputs) |
| interp_wrf10mwinds_to_cfbm_d 739 | `gang, vector(128) collapse(2)` | waf_cat(:) present |
| interp_wrfwinds_to_cfbm_d 817 | `gang, vector(128) collapse(2)` | u_phy, v_phy, z_at_w (:,:,:) present; k loop `seq` |
| provide_atm_feedback_d 962 | `gang, vector(128) collapse(2)` | joff/ioff `loop seq` |
| fire_tendency_d 1099 / 1132 | `collapse(3)` / `collapse(2)` | k loop `seq` |
| calc_smoke_aod_d 1230 | `gang, vector(128) collapse(2)` | k loop `seq` |
| Hinterp_pt_d, Hinterp_sum_pt_d, Hinterp_lev_pt_d, Calc_rh_d | `acc routine seq` | |

What the logs show:
- No implicit copy of a derived type, and no implicit array copy at all: only `firstprivate` scalars and no
  reductions.
- Every array is `default present`. No dependence message.
- `Init_cfbm_interp_tables` shows only its enter/exit data.

SASS (`cuobjdump -sass wrf_mod.o`, private TMPDIR): 15 device functions, **0 malloc / 0 free**.

## Arithmetic identity checks done without a GPU
- **Bilinear expression, host vs device**: host `interp_mod_interp_horizontal_bilinear_` (stage-0 object) has
  6 vmulsd, 2 vfmadd231sd, 1 vaddsd for the 4-term sum. Each device `Hinterp_*` has 6 DMUL, 2 DFMA, 3 DADD
  (2 of them are the `1 - d` subtractions, which are vsubsd on the host).
  - Operand pairing, read from both listings, is the same tree on both sides:
    `(t3 + fma(d11, di*dj)) + (t1 + fma(d10, di*(1-dj)))`, with t1 = ((1-di)(1-dj))*d00 and t3 = ((1-di)dj)*d01.
  - float->double is exact, and double->float is round-to-nearest on both (F2F.F32.F64 without .FTZ, vcvtsd2ss).
  - The fused kernels inline the same counts: 2-D kernel 10 DFMA/30 DMUL/15 DADD = 5 evaluations. Wind kernel
    20 DFMA = 10 call sites.
- **Feedback sums**: host `provide_atm_feedback` vectorizes the subcell sum over ioff only when `sr_x >= 8`
  (`cmp $0x10` / `cmp $0x8` gates, 8/16-lane partial sums + horizontal add). For `sr_x < 8` it adds sequentially
  starting from the stored value, which is the Fortran order the device uses.
- **libm**: host Interp_profile calls `__fs_log_1`, host Fire_tendency `__fs_exp_1/__fs_exp_8`, host emis_mod
  `__fs_exp_1, __fs_pow_1`. The device uses libdevice logf/expf/powf.

## Expected byte identical (device vs WRF_CFBM_HOST_COUPLING=1, same binary) and not
- **Byte identical**:
  - fz0, fire_t2, fire_q2, fire_psfc, fire_rain: same table values and the same bilinear arithmetic (above). Nearest is
    a copy.
  - uf, vf with wind_vinterp_opt = 1: gather + one multiply.
  - grnhfx, grnqfx, grnsmk, canhfx (0), canqfx (0) and the smoke tracer increment, when **sr_x < 8** (stage-1 case:
    sr_x = 4).
  - rthfrten/rqvfrten and aod5502d_smoke **while grnhfx = grnqfx = 0 and the tracer is 0**, i.e. before ignition:
    every term is (finite) x 0, and the sign of the zero is fixed by the signs of the factors, so FMA placement and
    libm cannot change it.
  - Hence the atmosphere is byte identical before ignition.
- **Not byte identical (ULP level)**:
  - uf, vf with wind_vinterp_opt = 0: the interpolated levels and hgt are identical, but `log(ht)`, `log(z0f)` and
    `log(hgt(k-1))` use device logf vs host `__fs_log_1`. With fire_lsm_zcoupling there are also two more logs and
    possibly an FMA in `u**2 + v**2`. Before ignition this moves only the level set's far field (no feedback while
    fire_area = 0), as stage 4 already allows.
  - rthfrten, rqvfrten after ignition: expf, and FMA placement in `fact_g*grnhfx*fab + fact_c*canhfx` and
    `c1h*mu + c2h`.
  - aod5502d_smoke once smoke exists: expf, powf. It is a diagnostic (output only: grep over dyn_em/phys/share).
  - grn* sums when sr_x >= 8: the host's vector reassociation.

## Makefile change needed (not edited)
None is required. wrf_mod now `use`s interp_mod directly, which is already reached through `coupling_mod.o:
interp_mod.o`. For consistency with the USE-derived prerequisite list (stage 0 check script), add
`fire_behavior/share/interp_mod.o` to the `fire_behavior/io/wrf_mod.o:` line (phys/Makefile:928).
`dyn_em/Makefile:133` already makes module_first_rk_step_part1.o depend on wrf_mod.o.
Build check: wrf_mod adds 11 `Generating NVIDIA GPU code` units to the accelerator count.

## What remains on the host (device path)
- Table build (once).
- Selector, `Check_dims_d`, tile loops (one launch per tile), error stops.
- `Advance_state` internals that belong to other stages: fmc model, Print_summary, flux code not yet ported.
- Handle_output, Write_restart.

Nothing of the coupling group itself stays on the host: Calc_smoke_aod was trivial and is ported. Not ported, and
unchanged on the host path: `Interp_wrf2dvar_to_cfbm` (unused by WRF).

## Gate to run later (same binary, no rebuild between arms)
1. Build a CFBM-on wrf.exe from this worktree in a new copy (stage0 `build_cfbm.pbs` logic, ON only, nothing staged).
2. Arms on the stage-1 `lc` case (`ifire=1`, 1 GPU, same namelists) with `stage1_case/infra/run_stage1.pbs`. It needs a
   BIN entry and a way to export the variables in the `run1` subshell: script edits not made here.
   - C = `WRF_CFBM_HOST_COUPLING=1` (coupling on host, level set on device)
   - D = no variable
   - D2 = repeat of D
   - H = `WRF_CFBM_HOST=1`

   rsl.out.0000 must show the matching `CFBM: coupling runs on ...` line.
3. Compare `fire_output_*.nc` (`stage1_case/cmp_fire_output.py`) field by field. **fz0, fire_t2, fire_q2, fire_psfc,
   fire_rain must be byte identical** D vs C at every output. **uf, vf** must be byte identical at the first output, or
   differ by a few ULP only (logf). Report the count and max ULP.
4. wrfout (`stage1_case/infra/cmp_wrfout.py`):
   - D vs C byte identical before ignition (t < 120 s), including GRNHFX, GRNQFX, GRNSMK, AOD5502D_SMOKE, RTHFRTEN,
     RQVFRTEN and fire_smoke.
   - After ignition: GRNHFX/GRNQFX byte identical as long as fgrnhfx/fgrnqfx are (same level-set path). RTHFRTEN/RQVFRTEN
     and AOD within a few ULP at the first output after ignition.
   - D vs D2 byte identical.
5. H vs the stage-1 reference binary: byte identical (the host path is unchanged).
6. A short `wind_vinterp_opt = 1` and a `hinterp_opt = 1` run (D vs C): all seven fire-grid inputs must be byte
   identical.

## Risks
1. Not run. The wait placement (no wait after the halos, conditional fmoist wait, end-of-block wait) is from code
   reading. The phase-16 lesson says only a self-comparison (D vs D2) proves the absence of races.
2. The fmoist wait assumes `Advance_fire_model` keeps the level set as the first device consumer, with a wait before
   any host read of uf/vf. fire_model_mod and fire_physics_mod are being edited by another agent: recheck after merge.
3. uf/vf identity with wind_vinterp_opt = 0 depends on libm (logf) agreement. If the user requires identity on these
   inputs, the remaining host-only option is to keep the log calls on the host, which defeats the port.
4. Module-variable tables assume one fire grid per process. The key check rebuilds, correctly but slowly, if two grids
   alternate.
5. `default(present)` on WRF and CFBM arrays relies on mem:managed, as in stages 0 and 4. The table `enter data
   copyin` keeps the tables correct if the build ever moves off managed memory.
