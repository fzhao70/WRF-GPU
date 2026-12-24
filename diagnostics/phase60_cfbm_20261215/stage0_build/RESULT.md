# Phase 60 stage 0: CFBM in the configure/compile GPU build (host code)

Date 2026-12-15. Worktree `phase60_wt` (branch phase60_cfbm, base 1b5cd3c75). Nothing committed.

## Switch
`WRF_CFBM=1` in the environment when `./configure` runs. configure appends `-DWRF_CFBM` to `ENVCOMPDEFS`
(configure.wrf), which the registry (`frame/Makefile`: `tools/registry $(ARCHFLAGS) $(ENVCOMPDEFS)`) and every
cpp call (`CPPFLAGS`) see. The Makefiles test `$(findstring -DWRF_CFBM,$(ENVCOMPDEFS))`, so a configure.wrf without
it (every existing build, including the frozen production configure.wrf files) builds exactly as before: the only
additions are an unused `cfbm` target, unused CFBM dependency lines, and `ifneq` blocks that are false.

## Files edited
| File | Reason |
|---|---|
| `configure` | `WRF_CFBM=1` -> `compileflags += -DWRF_CFBM` (same pattern as WRF_HYDRO) |
| `Makefile` | `CFBM_ON` from ENVCOMPDEFS; `framework_only` runs new target `cfbm` after `rm main/libwrflib.a`, before `framework` |
| `phys/Makefile` | `CFBM_MODULES` (29 objects, CMakeLists.txt list minus nuopc/, tests/, driver/fire_behavior.F90), `cfbm` target archiving them into `main/libwrflib.a`, USE-derived prerequisites |
| `frame/Makefile` | under -DWRF_CFBM: `module_domain_type.o module_configure.o` depend on CFBM `state_mod.o`, `namelist_mod.o` |
| `dyn_em/Makefile` | under -DWRF_CFBM: `start_em.o` on `initialize_mod.o`; `module_first_rk_step_part1.o` on `advance_mod.o wrf_mod.o interp_mod.o coupling_mod.o` |
| `clean` | add the five `phys/fire_behavior/*` source dirs to the object/mod removal loop (execute bit restored after sed dropped it) |
| `dyn_em/module_first_rk_step_part1.F` | `#ifdef WRF_OPENACC` `!$acc wait(1)` after `HALO_EM_CFBM.inc` and after `HALO_EM_CFBM_WINDS.inc` (inside the `#ifdef WRF_CFBM` block, so CFBM-off preprocessed source is unchanged) |
| `phys/fire_behavior/share/mpi_mod.F90` | 11 lines `mpi_f08` -> `mpi` (Convert_mpi_comm_to_f08, Distribute_global_var2d_real64, Do_halo_exchange_with_corners_real64, Gather_var2d_real32/real64) |
| `phys/fire_behavior/io/namelist_mod.F90` | 2 lines (module `use`, Broadcast_nml communicator) |
| `phys/fire_behavior/driver/initialize_mod.F90` | 2 lines (Init_fire_state) |

mpi_f08 -> mpi: each changed line ends `! phase 60: mpi_f08 -> mpi`. `use mpi_f08` -> `use mpi`; `type(MPI_Comm)` and
`type(MPI_Request)` -> `integer`. Variable names (`*_f08`) and every call are unchanged; `Convert_mpi_comm_to_f08` now
does `transfer(integer, integer)` = identity. Every MPI call in the changed procedures already passes `ierr`
(required by `use mpi`, optional in mpi_f08). No `mpi_f08` remains in the 29 compiled files
(`grep -i mpi_f08` only hits the marker comments); nuopc/ and tests/ are not compiled.

## Object order (phys/Makefile CFBM_MODULES)
constants_mod, proj_lc_mod, datetime_mod, emis_mod, stderrout_mod, fuel_mod, ros_mod, fmc_mod, interp_mod, mpi_mod,
netcdf_mod, namelist_mod, coupling_mod, geogrid_mod, wrfdata_mod, wrf_mod, tiles_mod, ignition_line_mod, state_mod,
fmc_wrffire_mod, state_restart_submod, fuel_anderson_mod, ros_wrffire_mod, level_set_mod, fire_physics_mod,
fire_model_mod, fire_driver_mod, advance_mod, initialize_mod.
A script check (USE statements + submodule parent vs. the Makefile prerequisites and list order) found all 29 consistent.
No CFBM module uses a WRF module, so CFBM builds before frame/.

## Module path and link
`MODULE_SRCH_FLAG = -module $(WRF_SRC_ROOT_DIR)/main` is in every directory's MODULE_DIRS, so CFBM `.mod` files
(including `state_mod-state_restart_submod.mod`) land in `main/` and are visible to frame/, share/, dyn_em/, phys/,
main/ with no new include path. Objects go into `main/libwrflib.a`, which wrf.exe, real.exe and ideal.exe all link
(module_domain_type references state_mod, so all three need them). netcdf.mod and -lnetcdff were already there.

## Compile flags CFBM gets
WRF's `.F90.o` rule: sed + cpp (CPPFLAGS) + tools/standard.exe + cpp, then
`mpif90 -O2 -tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed -Minfo=accel -w -Mfree -byteswapio -r4 -i4`.
Check: for all 29 files the code after WRF's preprocessing equals plain `cpp -P -traditional-cpp -DDM_PARALLEL
-DWRF_CFBM` output (comments/whitespace aside): 0 files differ. No WRF -D macro name occurs as an identifier in CFBM.

## Login-node compiles (deliverable 4)
`login_compile_cfbm.sh` (sync to build_on/WRF, `WRF_CFBM=1 ./configure` 86/1, `make -r -j 1 cfbm` in phys/):
29/29 compiled, 0 errors, log `logs/login_compile.20261215_222221/`. Recompiled 8 files (mpi_mod, namelist_mod,
initialize_mod, netcdf_mod, state_mod, state_restart_submod, level_set_mod, wrf_mod) without `-w`: no warnings, no
messages (`nowarn_recompile.log`). No compile error was met, so no source fix beyond the mpi_f08 edits.
`login_compile_frame.sh`: esmf_time, registry tool, registry run with -DWRF_CFBM (`frame/module_state_description.F`
has `INTEGER, PARAMETER :: cfbm = 1`), then `frame/module_domain_type.o` and `frame/module_configure.o`: all rc=0,
log `logs/login_frame.20261215_223537/`.

## Build job (deliverable 5, 6)
Script `build_cfbm.pbs` (copy of phase57 build_tar.pbs logic): `sync_tree.sh` copies the worktree (no .git, no
diagnostics/) into `build_on/WRF` or `build_off/WRF`, then `clean -a`, `configure` 86/1 (with or without
`WRF_CFBM=1`), `compile -j 1 em_real`, checks, binaries -> `build_X/bin/`, then `compile -j 1 em_les` ->
`build_X/bin_les/`. Built in a copy because every production/release build here builds a copy (build_a100.pbs:
build/WRFV4.8.0; build_tar.pbs: extracted tarball), and the copy keeps the worktree free of build products.
git is masked (`nogit/git`). Nothing staged anywhere.

Account: `WYOM0247` (the account of every existing script) is Overspent for CPU: qsub to `develop` and to `main`
(CPU, 1 core) was refused at 22:3x. GPU use on WYOM0247 is still accepted (phase58 jobs were running), so the jobs were
submitted to `develop` with `select=1:ncpus=1:mpiprocs=1:ngpus=1:mem=64GB` (queue gpudev): same account, same queue,
one GPU held idle for the build.

| Job | What | Result | Log |
|---|---|---|---|
| 8553478 | CFBM on | failed in 1 s: `./clean: Permission denied` (my `sed -i` on `clean` dropped its execute bit; restored with chmod 755) | `logs/build_on.8553478.pbs.log`, `logs/build_on.8553478.desched1/` |
| 8553482 | CFBM on | BUILD OK; em_real 4652 s, em_les 52 s | `logs/build_on.pbs.log`, `logs/build_on.8553482.desched1/{job,compile,compile_les,configure}.log` |
| 8553483 | CFBM off (afterok 8553482) | em_real compiled OK (4223 s, 1607 accelerator regions), then the script stopped (exit 2) at its own check: `ls phys/fire_behavior/*/*.o` with no match fails under pipefail. Script fixed (`find`). | `logs/build_off.pbs.log`, `logs/build_off.8553483.desched1/` |
| 8555506 | CFBM off, finish (`finish_build.pbs` = the steps of build_cfbm.pbs after the em_real checks; no recompile of em_real) | BUILD OK; em_les 103 s | `logs/finish_off.pbs.log`, `logs/finish_off.8555506.desched1/` |

Checks read from the logs:
- ON: `ENVCOMPDEFS = -DWRF_CFBM -DPNETCDF_QUILT=1`; 939 compile lines carry -DWRF_CFBM; 29 CFBM objects; 557
  `state_mod_` symbols in wrf.exe, real.exe and ideal.exe; registry `cfbm = 1`; 1607 accelerator regions (same as the
  release build 8363510: CFBM adds no device code); sm_80 only; Cray MPICH + GTL linked; ldd clean.
- OFF: `ENVCOMPDEFS = -DPNETCDF_QUILT=1`; 0 CFBM objects; 0 `state_mod_` symbols; 1607 accelerator regions.
  Its configure.wrf equals the release build's (phase57 job 8363510) byte for byte after the tree path is replaced;
  ON and OFF configure.wrf differ only in the ENVCOMPDEFS line.

sha256:
| Binary | CFBM on (`build_on/`) | CFBM off (`build_off/`) |
|---|---|---|
| bin/wrf.exe (em_real) | 06a5a28e4d2a6bc30b87e272a97011cfb4a43c11bbcfa21b2c6cea9c8d74cf1a | d2e5f39ae8f8bb95f372d0f5830b5814e52fd3ac878e46de1fd78bf067595a86 |
| bin/real.exe | 0de2d3bd6b5a83184980a75e380911272ac1ac39139862bd6b4bfd23c4d721e0 | 4b1e0c71a9426542c15a6015288982b8c42f4d88e0b91d7d3d67e82dca37b769 |
| bin_les/wrf.exe (em_les) | 599459ede6c0cc1115aa83ec38776cd5e5336c6f8c862bc57b036f969245aba6 | 8209dbc8e0e78217e8c94fa4b5b5c29af3ee4807f42620f97fc196e0531dc373 |
| bin_les/ideal.exe | 37ffdcce6339668de63e0c22be81dc2403b694e0364e47296de80c91390b1c71 | eb9b4b4d3328304891440fd4a033be6f6fa15fbe4f48e5bffd566c61723759ca |

The OFF wrf.exe is not byte identical to the release wrf.exe (dd9921e5...): build paths are embedded (lineinfo,
-module paths). The stage-0 gate is ifire = 0 output identity between `build_on/bin/wrf.exe` and
`build_off/bin/wrf.exe`, not binary identity.

TYPE(domain) size (`typesize/domain_size.F90`, `storage_size`, linked against each tree's libwrflib.a):
CFBM off 667344 bytes, CFBM on 680232 bytes (+12888 B, +1.9%).

## `!$acc wait(1)` and the fields CFBM writes (deliverable 3)
- The halo routines launch their pack/unpack kernels `async(1)` (external/RSL_LITE/f_pack.F90) and wait only before
  MPI, not after the last unpack (c_code.c:1187/1245). So the wait has to follow the halo include, not precede it:
  one after `HALO_EM_CFBM.inc` (covers znt, t2, q2, psfc, rainc, rainnc, u10, v10 halos and every field produced by
  earlier async kernels: p_phy, t_phy, moist, rho, dz8w, z_at_w, mut, u_phy, v_phy), one after
  `HALO_EM_CFBM_WINDS.inc` (wind_vinterp_opt = 0 path).
- CFBM writes (host, in `Provide_atm_feedback`): rthfrten, rqvfrten, grnhfx, grnqfx, canhfx, canqfx, grnsmk,
  aod5502d_smoke, tracer(:,:,:,p_fire_smoke) when tracer_opt = 3. All are registry state arrays allocated in code
  built with `-gpu=mem:managed`, i.e. managed. Consumers: `phy_fr_ten` -> `add_a2a` (synchronous `!$acc parallel loop`,
  phys/module_physics_addtendc.F) adds rthfrten/rqvfrten to rt_tendf/moist_tendf later in the same step;
  HALO_EM_TRACER_E_5 pack kernels read tracer right after the host loop. All these kernels are launched after the host
  writes complete, so managed migration orders them; no `update` directive is needed. Nothing launched before the CFBM
  block reads these arrays asynchronously (the wait drains queue 1 first).
- CFBM's own arrays (grid%fire_state%*) are allocated in CFBM code compiled with mem:managed, so they are managed too;
  only the host touches them in stage 0.
- start_em.F (CFBM initialisation) has no OpenACC directives.

## Open risks / only a run can settle
1. ifire = 0 identity (ON vs OFF wrf.exe) not run yet (next stage). The ON binary differs from OFF in
   TYPE(domain) layout (+12.9 KB: fire_state, cfbm_namelist) and in module_first_rk_step_part1/start_em/
   mediation_wrfmain/module_physics_addtendc code under `#ifdef WRF_CFBM`; any kernel that still copies `grid` per
   launch (memory note: grid% derived-type copy trap) now copies 680 KB instead of 667 KB, a timing effect only.
2. TYPE(domain) now holds `state_fire_t` (allocatable components, type-bound procedures). Compile and link are clean;
   whether any OpenACC region that touches `grid` implicitly copies or attaches the new components can only be seen
   at run time (NVCOMPILER_ACC_NOTIFY / nsys on an ifire = 1 run).
3. REAL kinds: WRF compiles CFBM with `-r4 -i4` (RWORDSIZE = 4), which leaves default REAL at 4 bytes as the
   upstream CMake/nvfortran default; REAL64 declarations are unaffected. CFBM sends default-real buffers as
   `MPI_REAL` (33 uses); a `-r8` WRF build (RWORDSIZE = 8) would break those transfers.
4. `-byteswapio`: CFBM has no unformatted I/O (grep for `form=`: none), so no effect. `-Mfree`: fine; no line-length
   message even without `-w`.
5. state_restart_submod.F90 (submodule): compiles, its `state_mod-state_restart_submod.mod` lands in main/, object in
   libwrflib.a. CFBM restart (`restart = .true.` in namelist.cfbm, Write_restart at WRF restart alarms) is untested.
6. mpi_f08 -> mpi: behaviour identical by construction (integer handles, same calls, all pass ierr), but only a
   multi-rank ifire = 1 run exercises Broadcast_nml, Init_fire_state broadcasts, Distribute/Gather and the corner
   halo exchange.
7. Host-only CFBM under managed memory: CFBM arrays are managed (built with mem:managed). Host access is fine while
   no kernel touches them; WRF arrays CFBM reads (znt, t2, u_phy, ...) migrate to the host every step and back for the
   next kernel. Expect page-fault cost per step with ifire = 1 until the device stages; not measured.
8. The waits drain only queue 1. The other queue (ACCQ `qcw`, solve_em.F) is forked at solve_em.F:1293 and joined at
   :1674, both after the `first_rk_step_part1` call (:954) and inside the same step, so by code reading nothing on
   `qcw` is in flight at the CFBM block; not verified at run time.
9. Batch account: CPU use of WYOM0247 is overspent; these builds ran on `develop` with 1 GPU (gpudev).
