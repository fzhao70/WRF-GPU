# Current state (2026-10-13: production 80e3ce08, phase 38 CONUS follow-up (Thompson kernel, Thompson radiation residency, small CPU-fault fixes, TH2 on the GPU); phase 37 CONUS scalar fix; phase 33 spectral nudging (FDDA) on the GPU; phase 34 Noah-MP host-replay fix; phase 32 64-bit quilt output on the compute ranks; phase 30 CLM lake model on the GPU, phase 31 Noah-MP sea-ice tiles on the GPU; phase 28 New Tiedtke cumulus on the GPU; phase 27 Tiedtke cumulus on the GPU; phase 26 Thompson microphysics on the GPU; phase 25 Noah LSM host loops; phase 24 KF-Eta + BMJ on the GPU)

What production is, how fast it is, what it has been verified against, and what is open. How to build
and run it: [README_Build_Run.md](README_Build_Run.md). How it got here: [README.GPU.md](README.GPU.md).
Overview: [README.md](README.md).

## Production

| item | state |
| --- | --- |
| Production binary | `wrf.exe` `80e3ce08` (installed 2026-10-13, build 7806236; `real.exe` `a7fa5a40`) = `54f923a7` + **phase 38 C1**: Thompson kernel (no_micro return before the wet-bulb refinement, heavy-first column order, one-wave launches, `maxregcount:96`), device-resident radiation path for `mp_physics = 8`, small per-step CPU-fault fixes (`w_damp`, `phy_prep`, `lbc_fcx_gcx`, vflux edges, `zy` rows, Noah-MP carrier stage 14 sea-ice prepare), Noah-MP TH2 loop on the GPU; all variables except TH2 bit identical to `54f923a7`, TH2 <= 2 ULP; CONUS 6 km 7 h mean step -17.2%. `54f923a7` (build 7797798) = `b86d691f` + **phase 37 CONUS scalar fix** (persistent scalar `_tend/_old`, RK-stage batch for Thompson scalars; byte identical). `b86d691f` (build 7792241; `real.exe` `8b6382cb`) = `6432b880` + **phase 33 spectral nudging on the GPU** (`grid_fdda = 2`: `spectral_nudging_acc` in `phys/module_fdda_spnudging.F` filters by a direct low-wavenumber projection on the GPU instead of FFT + transposes; tendency zeroing in `phys/module_fddagd_driver.F` and the FDDA decoupling in `phy_prep_part2` on the GPU; RSL_LITE transposes `f_xpose.F90` pack on the host (they used the halo's async device kernels on host buffers: nondeterministic); `!$acc wait(1)` before the host FDDA driver; FDDA adds 18 3-D fields per GPU and 6-7% per step, see [README.md](README.md#choosing-gpus-for-a-grid); output with `grid_fdda = 0` byte identical to `6432b880`). `6432b880` (build 7788821; `real.exe` `eb4fd07f`) = `d2f854ed` + **phase 34 Noah-MP host-replay fix** (carrier stage 13: after a GPU column is recomputed on the host, the Noah-MP output map runs on the host instead of aborting with "PRESENT clause not found: noahmpio"; output without a replay byte identical to `d2f854ed`). `d2f854ed` (build 7779220) = `6f31f38a` + **phase 32 64-bit quilt output** (compute-rank frame buffer, per-field server store and transfer counts 64-bit, transfers in messages of at most 1 GiB; a WUS 9 km restart of 12.4 GB no longer crashes; output byte identical to `6f31f38a`). `6f31f38a` (build 7775699) = `0493240f` + **phase 30 CLM lake port** (`sf_lake_physics=1` on the GPU, one lake column per thread, `phys/module_sf_lake.F`; output with the lake off byte identical to `0493240f`) + **phase 31 Noah-MP sea-ice tiles** (carrier stage 12: a tile with a sea-ice column no longer runs Noah-MP on the CPU; output without sea ice byte identical to `0493240f`). `0493240f` (build 7768363) = `78e0a820` + **phase 28 New Tiedtke port** (`cu_physics=16` on the GPU, one column per thread, scheme file carried as `patches/phase28_ntiedtke/cu_ntiedtke_physics_mmm.patch`; driver RTHFTEN/RQVFTEN loop, `phy_prep_part2` RTHFTEN decoupling and `pratec` copies on the GPU; `t2_batch` for New Tiedtke; dead host zeroing in the cumulus driver removed; output with `cu_physics=0` byte identical to `78e0a820`). `78e0a820` (build 7762573) = `87a91a8f` + **phase 27 Tiedtke port** (`cu_physics=6` on the GPU, one column per thread; RQVFTEN decoupling loop and cumulus driver `akpbl` loop on the GPU; RK-stage batch `t2_batch` enabled for KF-Eta and Tiedtke; output with `cu_physics=0` byte identical to `87a91a8f`). `87a91a8f` (build 7755179) = `0db34dbe` + **phase 26 Thompson port** (`mp_physics=8` column scheme and `calc_effectRad` on the GPU; `mp_physics=28`/`38` and `do_radar_ref=1` history steps stay on the host loop; output with `mp_physics=6` byte identical to `0db34dbe`). `0db34dbe` (build 7747348) = `a51ed82d` + **phase 25 Noah LSM host loops** (IRR_CHAN/glacier scans as one device reduction, `SLDPTH=DZS` copy only on the CPU fallback, Noah RA loop on the GPU, `seaice_noah` host loop skipped when a tile has no sea ice; output byte identical to `a51ed82d`). `a51ed82d` (build 7737785) = `46b9c755` + **phase 24 cumulus port** (KF-Eta `cu_physics=1` and BMJ `cu_physics=2` on the GPU; cumulus decoupling loops and `set_tend` on the GPU; output with `cu_physics=0` byte identical to `46b9c755`). `46b9c755` = `806196dd` + **phase 23 sync reduction** (WSM6 on one async queue with persistent scratch; dynamics async batches per RK stage; `zero_tend2d` on the GPU; `q_ref2m` host zeroing only for CLM; RRTMG SW data movement removed). `806196dd` = `b526870f` + Noah-MP carrier stages 10-11 (urban/glacier columns on the GPU, no device malloc) + `phys/Makefile` + `phys/module_sf_noahlsm.F`. `b526870f` = B10 persistent scratch + Noah-MP stages 01-09 + ADVF2 + 64-bit quilt buffer + phase 21 kernel fusion + RAD4 SW inputs + `RRTMG_LW_COLMAX` 4096. Built against Cray MPICH 8.1.32 (`libmpi_nvidia` + `libmpi_gtl_cuda`) |
| Built in | `real_case_multires_derecho_build/` (frozen `provenance/configure.wrf.a100_derecho_craympich`; per-file hashes of the phase 22, 23 and 24 installs in `provenance/PHASE22_INSTALL.txt`, `provenance/PHASE23_INSTALL.txt`, `provenance/PHASE24_INSTALL.txt`, `provenance/PHASE25_INSTALL.txt`, `provenance/PHASE26_INSTALL.txt`, `provenance/PHASE27_INSTALL.txt`, `provenance/PHASE28_INSTALL.txt`, `provenance/PHASE31_INSTALL.txt`, `provenance/PHASE32_INSTALL.txt`, `provenance/PHASE34_INSTALL.txt`, `provenance/PHASE33_INSTALL.txt`, `provenance/PHASE38_INSTALL.txt`) |
| Staged in | all 11 arms: ocean 5 km 1/2/4 A100, 2.5 km 2/4 A100, 1 km 4 A100, 1 km 8 A100 (2 nodes, `nproc 4x2`); coastal 5 km, 2.5 km, 1 km 4 A100, 1 km 8 A100; and the WUS ERA5 2013 30-day arms (45 km 2 A100, 9 km 4 A100; inputs `real_case_wus_inputs/`; the 7-day WUS arms were deleted on 2026-10-10); the EC-Earth3 2030 6 km 30-day arm (8 A100). All run namelists set `nocolons = .true.` ([README_Build_Run.md §4f](README_Build_Run.md)) |
| Output (1 km, 8 A100) | one quilt I/O server per node (`wrf_quilt_setup` in `environment.sh`: `nio_tasks_per_group = 2`, 10 ranks, `MPICH_RANK_ORDER`); the compute ranks hand a history frame off in 1.35 s instead of writing it for 10.9 s. Open MPI runs stay unquilted. Other arms: 5 / 2.5 km 1 I/O server, 1 km 4 A100 unquilted |
| MPI stack | `environment.sh` loads Cray MPICH by default and Open MPI 5.0.9 only when `cray-mpich` is unavailable or `WRF_MPI=openmpi` is set; every run script launches through `wrf_mpiexec`, which refuses a binary linked against the other MPI ([README_Build_Run.md §1](README_Build_Run.md#1-environment), [§4b](README_Build_Run.md#4b-every-multi-rank-run-must-go-through-a-gpu-binder)) |
| Previous production | `54f923a7` (phase 37), kept in `real_case_multires_derecho_build/{bin,build}.54f923a7`; before it `b86d691f`, `6432b880`, `d2f854ed`, `6f31f38a`, `0493240f`, `78e0a820`, `87a91a8f`, `0db34dbe`, `a51ed82d`, `46b9c755`, `806196dd`, `b526870f`, `42fe1a2e`, `8a877747`, `7f5b7c88`, `65f32017`, `21d319b2` |
| Noah-MP in the binary | carrier stages 01–14: runoff options (07; VIC `opt_runsrf=6` stays on the CPU path), `opt_rad` 1-3 (08), soil/snow options `opt_tksno`/`btr`/`inf`/`stc`/`gla`/`rsf`/`snf` (09), urban and glacier columns on the GPU (10), land driver costs and no device malloc (11), tiles with sea-ice columns on the GPU (12), output map on the host after a host column replay (13), sea-ice prepare on the device (14). Stage 09 still needs the 48 h accuracy test (see [README.GPU.md](README.GPU.md#noah-mp-on-the-gpu-port-finished-2026-10-01-production-7f5b7c88)) |
| Required environment | `NVCOMPILER_ACC_POOL_THRESHOLD=100` in the shared `environment.sh` (values above 100 are silently ignored; [README_Build_Run.md §4e](README_Build_Run.md#4e-nvcompiler_acc_pool_threshold--required-at-1-km)) |

## Performance (4 x A100 per node, radiation on, `radt=5`, adaptive dt, mean s/step over a 20-min window)

| case | GPU | CPU (ifort, pristine WRF) | ocean: GPU step, vs CPU | coastal: GPU step, vs CPU |
| --- | --- | --- | --- | --- |
| 5 km, 250x250x60 | 4 A100 (1 node) | 1 node | 0.06393 s, **3.35x** | 0.06659 s, **3.22x** |
| 2.5 km, 500x500x60 | 4 A100 (1 node) | 2 nodes | 0.13049 s, **3.32x** | 0.13517 s, **3.24x** |
| 1 km, 1000x1000x60 | 4 A100 (1 node) | 8 nodes | 0.36492 s, 1.09x | 0.37713 s, 1.09x |
| 1 km, 1000x1000x60 | 8 A100 (2 nodes) | 8 nodes | 0.20080 s, **1.98x** | 0.20839 s, **1.97x** |

Installed binary, jobs 7713168-7713171 (palindrome against `806196dd`: -7.8 / -5.5 / -7.8 / -11.0% ocean, 1 km 8 A100
first). CPU references: ocean 0.2143 / 0.43278 / 0.39676 s, coastal 0.21466 / 0.43847 / 0.41093 s. Details and the
per-track gains: [README.GPU.md](README.GPU.md#performance-of-the-production-binary).

1 km 8 A100 split (job 7713168, ocean, dt = 8 s, one radiation call every ~49 steps in the window): ordinary step
0.1773 s (`806196dd`: 0.1901 s); radiation step 1.327 s (1.549 s).

**History output on 8 A100** (1 km, 3 h with the production hourly output, job 7678500, `42fe1a2e` era): quilted 331.1 / 331.2 s vs unquilted 355.3 / 356.9 s of step time (**-6.9%**), byte identical; about -8.5% on a 72 h run (inferred).

**72 h on 8 A100** (1 km, segment 0 of the 7-day chain, 2026-10-01 binaries): Open MPI with ADVF2 9,768 s (job 7670274),
Cray MPICH with ADVF2 8,290 s (job 7670278; -15%), against 11,427 s for the phase-19 Open MPI binary. Not re-run since.

## Verification

* **Phase 38 (80e3ce08):** byte identical to the tested C1 binary ac4ee4f1 (TH2 included): 5 km ocean, coastal, glacier, Thompson and Noah LSM with repeats (7806242), WUS 45 km sea ice and 9 km with repeats (7806243), 1 km 8 A100 quilted ocean/coastal (7806244); 16/16 (7807221). C1 vs `54f923a7`: all variables except TH2 bit identical on the 5 km set, WUS, 1 km, CONUS 2 h and 7 h, ocean 7-day 43/43, coastal 7-day 37/37; TH2 <= 2 ULP. 1 km 8 A100 mean step -2.7% (ocean), -2.6% (coastal). Record: `diagnostics/phase38_conus_followup_20261012/INSTALL_80e3ce08.md`.
* **Phase 33 (b86d691f):** vs `6432b880`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7792242), 1 km 8 A100 quilted at 20 min byte identical (7792243), 5 km ocean 7-day 43/43 (7792244), coastal 7-day 37/37 (7792245); 1 km 8 A100 speed unchanged (ocean 0.19931 -> 0.19940 / 0.19930 s). FDDA on (EC-Earth3 6 km, 8 A100, `grid_fdda = 2`): repeats byte identical and byte identical to the tested track f394d995 (7792246); tendencies vs the host-FFT filter 2e-6 relative; GPU vs CPU (ifort, 512 cores) first-step tendency difference 1.9e-3 relative, the same as with the host FFT (state-driven); 6 h nudging signal magnitude within 0.6% of the CPU and no added GPU-CPU divergence (7787789). Record: `diagnostics/phase33_fdda_port_20261010/INSTALL_b86d691f.md`.
* **Phase 34 (6432b880):** vs `d2f854ed`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7789511), 1 km 8 A100 quilted at 20 min byte identical (7789512), 5 km ocean 7-day 43/43 (7789513), coastal 7-day 37/37 (7789514); 1 km 8 A100 speed unchanged (ocean -0.03%, coastal -0.1%). Track 7b3ebae9 with a test-only hook: a forced host replay aborts without the fix and completes with it; replayed columns within 2.7e-5 relative of the GPU result, all other columns bit identical (7788493). Record: `diagnostics/phase34_noahmp_replay_20261010/INSTALL_6432b880.md`.
* **Phase 32 (d2f854ed):** vs `6f31f38a`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7779381), 1 km 8 A100 quilted at 20 min byte identical (7779382), 5 km ocean 7-day 43/43 (7779383), coastal 7-day 37/37 with `nocolons` (7779384); WUS 9 km and 45 km quilted 6 h with restarts byte identical to the tested 58902cef incl. the 12.4 GB restart (7779407-7779410); restart continuation bitwise identical to the continuous run (7779436/7779437). 1 km 8 A100 speed unchanged (+0.1% / +0.2%, within spread). Record: `diagnostics/phase32_quilt_client64_20261009/INSTALL_d2f854ed.md`.
* **Phases 30-31 (6f31f38a):** vs `0493240f`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7776317), Thompson/Tiedtke/New Tiedtke/KF-Eta moist and wet runs 7/7 byte identical (7776318), 1 km 8 A100 at 20 min byte identical (7776321), 5 km ocean 7-day 43/43 (7776322), coastal 7-day 37/37 (7776323); lake on: repeat and the tested 0b25608b byte identical (7776319), coastal 7-day with the lake on sane and within chaotic spread of the host lake (7776324); WUS sea-ice runs byte identical to the tested f8e0a94b (7776320). Production 1 km 8 A100 speed unchanged (ocean +0.03%, coastal +0.1%); lake on 5 km coastal 7-day -21.9%; WUS 9 km 4 A100 -79%, 45 km 2 A100 -44.5% (7 days in 656 s vs 982 s on one CPU node). Record: `diagnostics/phase31_seaice_20261009/INSTALL_6f31f38a.md`.
* **Phase 28 (0493240f):** vs `78e0a820`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7768370), 1 km 8 A100 at 20 min byte identical (7768375), 5 km ocean 7-day 43/43 (7768376), coastal 7-day 37/37 (7768377); Thompson runs byte identical to the phase 26 references (7768371); Tiedtke, KF-Eta and `cu_physics=0` runs 13/13 byte identical to the phase 27 references (7768372); New Tiedtke dry/moist/wet with repeats and cu=6/1/0 runs 11/11 byte identical to the tested 85a4a364 (7768373, 7768374). Production 1 km 8 A100 speed unchanged (ocean +0.1%, coastal +0.0%); New Tiedtke 5 km ocean -80.2% (7768378), Tiedtke -0.2% (7768379), KF-Eta -1.4% (7768380). Record: `diagnostics/phase28_ntiedtke_20261008/INSTALL_0493240f.md`.
* **Phase 27 (78e0a820):** vs `87a91a8f`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7762839), 1 km 8 A100 at 20 min byte identical (7762841), 5 km ocean 7-day 43/43 (7762842), coastal 7-day 37/37 (7762843); Thompson runs byte identical to the phase 26 references (7762840); Tiedtke dry/moist/wet with repeats, KF-Eta and `cu_physics=0` runs 13/13 byte identical to the tested 1b7ea5e9 (7762844). Production 1 km 8 A100 speed unchanged (ocean +0.2%, coastal +0.0%); Tiedtke 5 km ocean -67.9% (7762845). Record: `diagnostics/phase27_tiedtke_20261007/INSTALL_78e0a820.md`.
* **Phase 26 (87a91a8f):** vs `0db34dbe`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7755181), 1 km 8 A100 at 20 min byte identical (7755183), 5 km ocean 7-day 43/43 (7755184), coastal 7-day 37/37 (7755185); Thompson (`mp_physics=8`) 5 km ocean, coast and supersaturated wet ocean/coast byte identical to the tested b51ea44d (7755182). Production 1 km 8 A100 speed unchanged (ocean -0.0%, coastal +0.2%); Thompson 5 km ocean -90.8% (7755186). Record: `diagnostics/phase26_thompson_mp_20261007/INSTALL_87a91a8f.md`.
* **Phase 25 (0db34dbe):** vs `a51ed82d`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7747354), 1 km 8 A100 at 20 min byte identical (7747355), 5 km ocean 7-day 43/43 (7747356), coastal 7-day 37/37 (7747357); restart files of the tested binary byte identical. Noah LSM coastal -5.5% (5 km 4 A100), -3.2% (1 km 8 A100); production Noah-MP 1 km 8 A100 -0.5/-0.6%. Record: `diagnostics/phase25_noahlsm_opt_20261006/INSTALL_0db34dbe.md`.
* **Phase 24 (a51ed82d):** vs `46b9c755`: 5 km ocean, coastal, glacier and Noah LSM byte identical with repeats (7737795), 1 km 8 A100 at 20 min byte identical (7737797), 5 km ocean 7-day 43/43 (7737798), coastal 7-day 37/37 (7737799); KF/BMJ runs byte identical to the tested 661d5e39 (7737796). Convective columns are gated GPU vs GPU (user decision 2026-10-06): GPU vs CPU differs by more than 1 ULP because the schemes amplify 1-ULP changes (the CPU base differs from itself that much under FMA/vectorization changes). Record: `diagnostics/phase24_convection_scheme_20261006/INSTALL_a51ed82d.md`.
* **Phase 23 (46b9c755):** each track and the combination byte identical to `d87a3cd0` (5 km ocean/coastal gates,
  1 km 8 A100 with history at 20 min) and 7-day 43/43; RRTMG SW change: 7-day bitwise oracle 0 mismatches in 3.6e12
  McICA and 4.4e12 solver-input values. Installed `46b9c755` vs `806196dd`: 5 km ocean, coastal, glacier and Noah LSM
  byte identical (7713164), 1 km 8 A100 byte identical (7713165), ocean 7-day 43/43 (7714793), coastal 7-day 37/37
  (7713167). Record: `diagnostics/phase23_sync_reduction_20261004/INSTALL_46b9c755.md`.
* **Phase 22 (806196dd):** coastal case GPU vs WRF 4.8.0 CPU PASS at 5 and 2.5 km (7 days) and 1 km (72 h, 4 and 8 A100):
  first frame identical, land T2 bias below 0.001 K, land rain totals within 1.5%; installed `806196dd` byte identical
  to the tested build, ocean 7-day 43/43 (7711658), coastal 7-day 37/37 (7711659)
  (`diagnostics/phase22_land_performance_20261003/INSTALL_806196dd.md`).
* Phase 20 is **byte identical to phase 19** at 5, 2.5 and 1 km (every wrfout `cmp`) and over the 5 km
  7-day run (43/43 wrfout); repeat controls identical; production binary identical to the B10 track
  (job 7657665).
* Phase 19 is byte identical to phase 18b, and 18b to N16, which passed the 7-day verification
  against the CPU reference.
* **Cray MPICH vs Open MPI, same ADVF2 source:** wrfout byte identical at 5, 2.5 and 1 km on one node and
  at 1 km on 2 nodes (3/3 passes each, jobs 7670275/7670276); 5 km 7-day 43/43 byte identical to the
  COMB2 reference (job 7670277); the installed `8a877747` is byte identical to that tested build at
  5, 2.5 and 1 km (job 7672241). 1 km 72 h on 8 A100, Cray MPICH vs Open MPI: **19/19 wrfout byte identical** (jobs 7670278 / 7670274).
* **64-bit quilt buffer:** 1 km 2 nodes quilted 4x2 byte identical to unquilted production (2 runs, job 7678500); 5 and 2.5 km quilted arms byte identical to `8a877747` (2 runs each, job 7685682); installed `42fe1a2e` ran the 8a100 arm end to end with its 2 I/O servers (job 7685685). Not run with it: the 5 km 7-day.
* **Phase 21 kernel fusion + radiation (b526870f):** wrfout byte identical to `42fe1a2e` at 5, 2.5 and 1 km (1 and 2 nodes;
  jobs 7687317/18, 7688027/28, 7688353/54, 7689046/47); dynfuse, dynfuse2, R4F and the combination (incl. LW 4096) passed the 5 km 7-day gate 43/43
  (7687755, 7688311, 7688355, 7689048); RAD4 oracle over the 7-day run: 0 mismatches in 2.7e12 SW solver outputs;
  installed b526870f byte identical to the tested build (7689773/7689774).
* Acceptance rule for every further change: at most 1 ULP at first order, same-binary repeat
  identity, and a 7-day PASS ([README.GPU.md](README.GPU.md#acceptance-rule-from-2026-09-27)).

## Open items

- **Radiation is ~12% of the 1 km 8-A100 step** (1.15 s extra per call, 3 calls in 147 steps). About 73 ms per SW
  call of solver-input staging remains (phase 23 T4); removing it changes compute kernels and needs a new bitwise
  proof. A fused total-sky SW solver was rejected once at 4,068 ULP.
- **Phase 23 async batching is guarded** to the configuration that was audited (non-hydrostatic, advection options
  0/1, no IEVA, no 6th-order diffusion, no tke/chem/tracer species, ...). Other configurations fall back to the
  synchronous path, which is safe but slower and was not re-tested with this build. `first_rk_step_part2`
  (~90 syncs per step) is still unbatched.
- **Remaining host work found in phase 23, not changed:** `TH2` in `surface_driver` is a host loop (3.15 MB to
  the host, ~2 ms burst per step; porting it needs a device `powf` identity test); 232 `cuEventSynchronize` per step
  remain in WSM6 `nislfv` (runtime-sized private arrays, ~0.4 ms).
- **The fixed per-step cost limits 4-GPU speed at 5 km** (measured in phase 19: ordinary step 1/2/4 A100
  0.1397 / 0.0906 / 0.0701 s; about 42 ms per step did not shrink with GPU count). Phase 23 removed part of it
  (5 km -11%); not re-measured per GPU count.
- **Noah-MP:** stage 09 soil/snow options have only the one-step test, not the 48 h accuracy test; VIC runoff
  (`opt_runsrf = 6`) stays on the CPU path
  ([README_Build_Run.md §5a](README_Build_Run.md#5a-noah-mp-options-that-must-stay-on-the-cpu-path)).
  GPU Noah-MP is not within 1 ULP of host Noah-MP (CUDA and host fp32 math libraries differ); it is gated
  GPU-vs-GPU and verified against the CPU over 48 h and on the coastal case.
- **The production cases are nearly dry:** QVAPOR in every production `wrfinput_d01` (ocean and coastal, 5 / 2.5 /
  1 km) is at most 6e-6 kg/kg, so cumulus schemes never fire in them; KF-Eta and BMJ were exercised only with
  synthetic moist inputs (`diagnostics/phase24_convection_scheme_20261006/tracks/KFETA/moist/`), Thompson, Tiedtke and
  New Tiedtke only with supersaturated test inputs (`diagnostics/phase26_thompson_mp_20261007/tracks/THOMPSON/wet/`;
  Tiedtke and New Tiedtke also with the phase 24 moist inputs). The input
  preparation has not been checked.
- **CLM lake (phase 30):** only the open-water and convective-mixing paths were exercised (July coastal case, 292
  lake points); the lake-ice, snow-layer, phase-change and error-flag paths compile and pass the static checks but did
  not fire. `use_lakedepth = 1` needs `wrfinput` made by real.exe with `sf_lake_physics = 1` (`LAKE_DEPTH_FLAG = 1`).
- **Quilted output size:** since phase 32 the frame per compute rank, the per-field store on the I/O server and all
  transfer counts are 64-bit (bounded by memory); one field on one compute patch must stay below 2^31 elements.
- **9 km boundary reads:** in the WUS 9 km 30-day run each 6-hourly `wrfbdy` read (269 MB record, serial netCDF) took
  1.6 s for the first 27 reads and 6-9 s afterwards (722 s, 3.5% of the run); a login-node read of any record takes
  3-11 s regardless of its position; not investigated further (`io_form_boundary = 11` untested).
- **Sea ice (phase 31):** `seaice_noah` still runs on the host for a tile with sea ice; measured under 0.1% of that
  rank's host time on the WUS cases, so it was not ported.
- **Noah LSM falls back to the CPU for a whole tile** if any one land column in it is glacier (or IRR_CHAN is
  nonzero, urban physics on, ...); none of the current cases triggers it, a mountain case may.
- **The Open MPI fallback still sends off-node halos over TCP** (production uses Cray MPICH, which does not).
- **The cloud excess against the older reference is the WRF version**, not the port: 4.7.0som ->
  4.8.0 raises QCLOUD +55.1%; the port adds +0.61%.
