# Phase 60 stage 5b: CFBM halo exchanges, level-set reductions and Print_summary on the device

2026-12-16. Worktree `phase60_wt`, nothing committed. Case, gates and scripts as `stage5_integration/gates/RESULT.md`
(stage 1 `lc` hill, ifire=1, dt 0.5 s, 420 s = 840 steps, history and fire_output every 60 s, fire_print_msg=1).
Paths are relative to this folder unless absolute.

## Design
Device halo exchange with the mechanism this project already uses in Fortran (`hydro/MPP/mpp_land.F90`
`hdvb_ensure`/`MPP_LAND_COM_GRP_DEV`) and in C (`external/RSL_LITE`):
- 8 persistent message buffers (send right/left/up/down, receive left/right/down/up): host `malloc` through
  `bind(C)` (not managed under `-gpu=mem:managed`) + `!$acc enter data create`, so only the device copy is used.
  Allocated on the first exchange that has a neighbour, grown only when a larger message is needed (wait,
  exit data delete, free, malloc, enter data create), never per call.
- Pack and unpack are `async(1) default(present)` device kernels (`Halo_pack_d`, `Halo_unpack_d`: one
  `parallel loop gang vector collapse(2)` per strip, buffer index `(j-j1)*ni + (i-i1) + 1` = the host loop order,
  j outer, i inner). `-Minfo`: both `gang, vector(128) collapse(2)`; no multi-loop `parallel` region (the stage-5
  vector-length defect cannot occur).
- MPI gets the device addresses through `!$acc host_data use_device(...)` around `MPI_Irecv`/`MPI_Isend` with
  Fortran `use mpi` (Cray MPICH, `MPICH_GPU_SUPPORT_ENABLED=1` in `environment.sh`). The object references
  `__pgi_uacc_get_deviceptr_offset` (host_data honoured). Handing device pointers to MPI from `use mpi` works; no
  fallback was needed.
- Same messages as the host routines: sizes (`ny*nghost`, `nx*nghost`; corners: `(nx+2*nghost)*nghost`), tags
  1000-1003, neighbours from `MPI_Cart_shift` with the `topology_dim_order` mapping, same posting order, `MPI_Waitall`,
  two-phase corner fill (x exchange and unpack, then the y rows that include the x halos; the y packs follow the x
  unpack on queue 1).
- `!$acc wait(1)` only after the packs and before MPI reads the buffers (this wait also completes any earlier unpack
  that reads a receive buffer). A strip is packed only when its neighbour exists; unpack only when the neighbour exists
  (as the host). No neighbour at all (1 GPU, `MPI_PROC_NULL` x4): return after `MPI_Cart_shift`, no wait, no kernel,
  no host touch (the host routine sends/receives nothing and leaves the field unchanged in that case).
- The routines live in a new module `phys/fire_behavior/share/mpi_dev_mod.F90`, not in `mpi_mod`: `mpi_mod` is used
  by `state_mod` and `namelist_mod`, which `frame/` uses (frame/Makefile:214), so an edit of `mpi_mod.F90` rebuilds
  all of WRF (77 min at -j 1); the new module rebuilds only the CFBM files that use it (162 s). `mpi_mod.F90` is
  unchanged; the host exchanges (`Do_halo_exchange`, `Do_halo_exchange_with_corners_real32`) are what the host
  level-set path still calls. The REAL64 corner variant is not called in the step (only `state_restart_submod`).
- Selector `Cfbm_halo_on_device()` (mpi_dev_mod): device unless `WRF_CFBM_HOST` or `WRF_CFBM_HOST_HALO` is set;
  with it set, the `_d` routine does `!$acc wait(1)` + the unchanged host exchange (= the previous device path).
  One line per rank: `CFBM: halo exchange runs on the device|host ...`.

## Routines changed
| File | Change |
|---|---|
| `phys/fire_behavior/share/mpi_dev_mod.F90` (new, 342 lines) | `Cfbm_halo_on_device`, `Halo_buffers_ensure`, `Halo_pack_d`, `Halo_unpack_d`, `Do_halo_exchange_d`, `Do_halo_exchange_with_corners_d` |
| `phys/Makefile` | `mpi_dev_mod.o` in `CFBM_MODULES` after `mpi_mod.o`; its prerequisite line; added to the `level_set_mod.o` and `fire_model_mod.o` lines |
| `phys/fire_behavior/physics/level_set_mod.F90` | device path only: the 7 `!$acc wait(1)` + `Do_halo_exchange` in `Prop_level_set_d_core` (3) and `Reinit_level_set_d` (4) -> `Do_halo_exchange_d`; MPI reductions in `Prop_level_set_d_core` 12 -> 4 (Part B); header comment. Host routines unchanged (`diff_level_set_mod.txt`) |
| `phys/fire_behavior/physics/fire_model_mod.F90` | `Advance_fire_model`: with `ls_dev` the 4 corner exchanges (tign_g; lfn; tign_g + lfn after the ignition) call `Do_halo_exchange_with_corners_d`; waits kept only where host code follows (below); host path unchanged (`diff_fire_model_mod.txt`) |
| `phys/fire_behavior/physics/fire_driver_mod.F90` | `Calc_domain_stats_d` (one async kernel, 7 reductions, then wait) and `Print_summary_d`; `Advance_fire_components` calls `Print_summary_d` when level set and physics are both on the device, else wait + host `Print_summary` (`diff_fire_driver_mod.txt`) |

Waits in `Advance_fire_model` (device level set): after the tign_g exchange, wait only if the host `Calc_flame_length`
(WRF_CFBM_HOST_PHYS) or the host fast-distance reinit (`fast_dist_now`) follows; after the lfn exchange, wait only if
`check_isolated_neg_lfn == 1`, `fire_is_real_perim`, or the host line ignition (WRF_CFBM_HOST_PHYS) follows; after
`Ignite_fire_line_d`, wait only when the level set is on the host (host exchanges and host extrapolation follow). The
waits after `Calc_fuel_left_d` and `Calc_smoke_emissions_d` are unchanged.

## Part B: level-set MPI reductions
- Consumers (grep of `phys/fire_behavior`, `dyn_em`, `share`, `frame`, `Registry`): `grad_norm_residual_sq_sum`,
  `_sq_sum_band`, `_rms_band` are written into `state_fire_t` (state_mod.F90:111-113) and read nowhere (no output, no
  physics); the stage 1 and 2 values are overwritten by stage 3 inside `Prop_level_set` and are only printed under
  `PRINT_ERRORS`, a `.false.` parameter.
- `tbound`, `tbound2`, `tbound3` are used only in the final `min` and the CFL stop.
- Change (device path only, result-neutral by construction): the 3 diagnostic `Sum_across_mpi_tasks` of stages 1 and
  2 removed (dead values); the 3 per-stage `Min_across_mpi_tasks` replaced by one after stage 3 of the local
  `min(min(t1,t2),t3)` (min is exact and order independent, so the global value is the same bits; the state
  diagnostics keep the stage-3 global sums). 12 -> 4 Allreduce per step. Not reducible further without moving the
  reduction results to device memory: each `Calc_tend_ls_d` waits once (for the CFL bound and the error count); the
  reduction scalars are host stack locals copied back by the kernel (no managed page). The trace confirms: no UM
  fault in the level set (the only in-span GPU fault group is in ignite_fire_d, no in-span CPU fault), 9 stream syncs
  per step in the whole CFBM span, 0.13 ms MPI per step on 1 GPU.

## Part C: Print_summary and other host reads
`Print_summary_d`: one kernel for the 7 local statistics (same terms, same initial values: 0 for sums and RNRM_MAX,
-huge for REAL_MAX), wait, then the 7 MPI reductions in the host order and the same formulas and format. The sums use a
tree order: printed values can differ from the host in the last printed digits (text only; no state or output uses
them). Other per-step host reads of fire fields in the device path: none found in the trace (below). Handle_output
compares datetimes only; Save_state (fire_output, every 120 steps) and the WRF history write still read on the host.

## Deliberate differences
1. New module instead of edits to `mpi_mod.F90` (rebuild scope, above).
2. Device exchange packs only the strips that are sent and returns early with no neighbour; the host packs every strip.
   No effect on the field (the host packs only read it).
3. Level-set reductions 12 -> 4 (Part B); stage 1/2 diagnostic values in the never-read state scalars are now local
   sums before being overwritten (as before, they are overwritten by stage 3).
4. Print_summary sums in a different order (printed text only).
5. `Cfbm_halo_on_device` prints its selection line on the first device exchange, also on 1 GPU.

## Builds
- Login, without `-w`, with `-Minfo=accel` (`nowarn_compile.sh`, logs `nowarn/*.nowarn.log`, sources preprocessed with
  the build's cpp/standard.exe steps and identical to the batch build's `.tmp.f90`): mpi_dev_mod rc 0, 2 GPU regions;
  level_set_mod rc 0, 22; fire_model_mod rc 0, 0; fire_driver_mod rc 0, 1; **0 NVFORTRAN-W/S/F**. Every loop got the
  parallelism asked for (`gang, vector(128) collapse(2)`); implicit copies only of reduction scalars.
- Batch `build_halo.pbs` (copy of gates/build_fix.pbs; cp -a of `gates/build_fix/WRF` into `build_halo/WRF`, 5 files
  copied, `compile -j 1 em_real`): job 8557263, rc 0, 162 s, recompiled mpi_dev_mod, level_set_mod, fire_model_mod,
  fire_driver_mod, advance_mod, initialize_mod, module_first_rk_step_part1, solve_em, start_em; 25 accelerator regions;
  0 NVFORTRAN-W/S/F; `build_halo/bin/wrf.exe` sha256 3e74ba36674e...

## Runs (`run_5b.pbs` = gates/run_gates.pbs + BIN `halo`, SEL `HALO`, EXTRA `PM0` (fire_print_msg=0), CASE `lcbig`)
| Job | GPUs | Runs (bin; selector/extra) |
|---|---|---|
| 8557364 | 1 | off1 (on, ifire 0), Df1 (fix), Df1p0 (fix PM0), Dh, Dh2, Dhp0 (PM0), hHALO (HALO), nsysH (NSYS; trace had no kernel table) |
| 8557365 | 4 (2x2) | off4, Df4, Df4p0, Dh4, Dh4b, Dh4p0, hHALO4 |
| 8557366 | 1 | hH (halo, WRF_CFBM_HOST) |
| 8557367 | 1 | big_off, big_Df, big_Dh (hill_big, 1612x1612 fire grid, 90 s) |
| 8557496 | 1 | nsysH2 (NSYS, delay 15 s, 10 s window; rc 143 = nsys ends the app, expected) |
| 8557628 | 1 | nsysOff (halo binary, ifire 0, NSYS; trace has no kernel table, fault tables only) |
Every run prints the expected `CFBM: ... runs on` lines on every rank (`selectors.txt`).

## Gates (cmp_gate.py: every common wrfout / fire_output frame, every variable; plus `cmp` of every file)
| Gate | Compare | Result |
|---|---|---|
| new vs previous device, 1 GPU | Df1 vs Dh (same job); gates Df vs Dh | **PASS**: 8 wrfout + 7 fire_output bit identical, all files byte identical (`cmp_Df1_vs_Dh.txt`, `cmp_gatesDf_vs_Dh.txt`) |
| new vs previous device, 4 GPU | Df4 vs Dh4; gates Df4 vs Dh4 | **PASS**: all files byte identical (`cmp_Df4_vs_Dh4.txt`, `cmp_gatesDf4_vs_Dh4.txt`) |
| repeat | Dh vs Dh2; Dh4 vs Dh4b | **PASS**: byte identical |
| WRF_CFBM_HOST_HALO=1 vs default | hHALO vs Dh; hHALO4 vs Dh4 | **PASS**: byte identical |
| print off vs on | Dh vs Dhp0; Dh4 vs Dh4p0; Df1 vs Df1p0 | **PASS**: bit identical |
| 1 vs 4 GPU | Dh vs Dh4 | **PASS**: every variable bit identical |
| WRF_CFBM_HOST=1 vs host reference H | hH vs gates H (8556840) | **PASS**: all 15 files byte identical, wrfout md5 set 283448048625 = H (`cmp_H_vs_hH.txt`); no halo selection line (the device exchange is never called) |
| hill_big | big_Df vs big_Dh | **PASS**: byte identical (2 wrfout, 1 fire_output) |
wrfout md5 sets: 1 GPU 4040c73d3046 (= gates D/Df), 4 GPU b19ad500cea3 (= gates Df4).

## Timing (mean s/step over steps 4-840; same node per GPU count; "ordinary" = steps not at an hh:mm:00 label, i.e.
without the radiation/history/fire_output steps; `timing_table_raw.txt`)
| GPUs | print | fire off | device before (fix) | device after (halo) | CFBM cost before -> after (ms) | ordinary steps: CFBM cost before -> after (ms) |
|---|---|---|---|---|---|---|
| 1 | on | 0.03533 | 0.11611 | **0.03990** | 80.8 -> 4.6 | 77.6 -> 0.9 |
| 1 | off | 0.03533 | 0.08937 | **0.04014** | 54.0 -> 4.8 | 50.6 -> 1.0 |
| 4 | on | 0.03403 | 0.06635 | **0.03892** | 32.3 -> 4.9 | 28.9 -> 1.8 |
| 4 | off | 0.03403 | 0.05678 | **0.03920** | 22.8 -> 5.2 | 19.4 -> 1.8 |
| 1, hill_big (1612x1612, 175 steps) | on | 0.21602 | 0.40837 | **0.23154** | 192 -> 15.5 | 184 -> 3.9 |
Repeats: Dh2 0.03981, Dh4b 0.03894. WRF_CFBM_HOST_HALO=1 (host halos, device Print_summary, 4 reductions): 1 GPU
0.08864, 4 GPU 0.05704. Host CFBM (hH, WRF_CFBM_HOST=1): 2.95998 (gates H 2.96881).
The rest of the mean cost after the change is the fire_output step: every 60 s (120 steps) the step at hh:mm:00.0 costs
0.35-0.45 s more than with fire off (Save_state reads the fire fields on the host and writes a new netCDF file; same
in the previous device path), = ~3.4 ms per step amortized; on hill_big that step costs 6.22 s vs 5.04 s fire off.

## Profile after (nsys, rank 0, 1 GPU, job 8557496, 177 steps; `nsys_cfbm_span_after.txt`, `nsys_after_faults.txt`,
`nsys_after_gpu_faults.txt`; before = gates 8557140, `nsys_before_faults.txt`, `nsys_before_gpu_faults.txt`)
| per-step median | before | after |
|---|---|---|
| CFBM span (first to last CFBM kernel) | 137.0 ms | 1.379 ms |
| CFBM kernels | 19.0 ms | 0.623 ms |
| GPU idle in span | 118.0 ms | 0.723 ms |
| stream syncs in span | 19 (18.8 ms) | 9 (0.35 ms) |
| MPI in span | 195 calls, 0.38 ms | 11 calls (Allreduce), 0.134 ms |
| CPU UM faults in span | 2739 | 0 |
| GPU UM fault groups in span | 151 | 1 |
| UM HtoD / DtoH in span | 11.2 / 11.2 MB | 0.008 / 0 MB |
CPU faults by host statement (whole steps): before 1217/step `mpi_mod Do_halo_exchange` (pack), 533 corner exchange,
880 `Calc_domain_stats` (Print_summary); after: none of these; 12.1/step remain, all outside the CFBM span: Save_state
(state_mod.tmp.f90:1070-1119, fire_output steps), output_wrf, and shared-library PCs that the fire-off trace shows at
the same offsets and rate (~5/step, WRF/library, not CFBM).
Largest remaining gaps in the span: `calc_tend_ls_d -> prop_level_set_d_core` 223 us (the 3 per-stage waits for the CFL
bound), `calc_domain_stats_d -> provide_atm_feedback_d` 204 us (summary wait, 7 Allreduce, rsl writes, datetime print),
`extrapol_var_at_bdys_d -> calc_tend_ls_d` 83 us. Largest kernels: fire_tendency_d 110 us, ignite_fire_d 91 us,
extrapol_var_at_bdys_d 89 us (was 9.3 ms of fault stalls), calc_tend_ls_d 88 us, calc_smoke_aod_d 80 us.
GPU faults per step: `horizontal_pressure_gradient` (WRF dynamics) 13 groups / 1738 pages, present before (2199 pages)
and at the same rate with fire off (nsysOff: 43.5k pages/s vs 32k pages/s fire on): pre-existing WRF behaviour of this
case, not CFBM. `ignite_fire_d` 1 group / ~8 pages per step (cause not identified; ~30 KB/step).

## Open problems
1. fire_output steps (Save_state host reads + netCDF file per interval) are now the largest CFBM cost in the mean
   (~3.4 ms/step amortized at interval_output = 60 s, 1.2 s per output on hill_big). Not addressed.
2. 4-GPU ordinary-step CFBM cost 1.8 ms vs 0.9 ms on 1 GPU: real MPI messages (4 halo phases with waits per exchange,
   11 exchanges) plus Allreduce latency; not profiled at 4 GPUs.
3. `ignite_fire_d` takes one GPU fault group per step; the page owner was not identified.
4. Host CFBM path checked only at 1 GPU (hH); WRF_CFBM_HOST_LS / _PHYS / _COUPLING combinations with the new binary
   not rerun (their code paths only gained `if` tests; see waits above).
5. Untested with device halos: tile counts > 1, periodic WRF domains (neighbour = self), `fast_dist_reinit_opt`,
   `check_isolated_neg_lfn`, `fire_is_real_perim` (the waits for them are in place but unexercised).
