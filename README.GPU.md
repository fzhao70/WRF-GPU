# WRF-GPU reference notes

Standing rules and reference material for the OpenACC port. The complete record of what was done, when, why and
what it measured is [project_docs/DEVELOPMENT_HISTORY.md](project_docs/DEVELOPMENT_HISTORY.md). Production state:
[README_Current_States.md](README_Current_States.md); configure, build, run and verify:
[README_Build_Run.md](README_Build_Run.md); overview and GPU sizing: [README.md](README.md).

Besides the dynamical core and the main physics, the WRF application systems are ported: **WRF-Solar** (phase 46),
**WRF-Fire** (phase 47), **WRF-LES** NBA subfilter stresses and 3-D Smagorinsky (phase 48) and **WRF-Hydro**
(phase 49, separate `WRF_HYDRO` build), together with MYJ, MYNN and HAILCAST (phase 44). They are on branch `phase50_integration` (one commit per phase) and
in production `f01e2f83` since 2026-10-21 (WRF-Hydro: separate `bin_hydro/wrf_hydro.exe`); their sections follow phase 44
below. The combined build passed every per-phase test with the per-phase checksums, the 5 km production-physics gate and
the 7-day ocean/coast runs byte identical to the phase 44 build (`diagnostics/phase50_integration_20261021/RESULT.md`);
the installed binary passed the same gates (`INSTALL_f01e2f83.md` in that folder).
Morrison 2-moment microphysics (`mp_physics = 10`, phase 58) and the Community Fire Behavior Model (**CFBM**,
`ifire = 1`, phase 60, separate `WRF_CFBM=1` build) are ported too. Both are on the integration branch
`phase61_integration` (`gpu-porting` + both ports; record `diagnostics/phase61_integration_20261219/RESULT.md`): not
installed as production, not merged into `gpu-porting` and not in a release tag (sections "Phase 58", "Phase 60" and
"Phase 61" below).
The 7-day scripts' built-in references predate the phase 38 device `TH2` loop and differ from every build in `TH2` only.

## Schematics of the port

Schematics from the GMD manuscript in preparation (images in `project_docs/assets/schematics/`); the run
layout on Derecho is in [README.md](README.md#run-layout).

**WRF solver structure.** (a) Driver, mediation and model layers, one patch per MPI rank (one GPU), and the
(i, k, j) array layout. (b) One `solve_em` time step: Runge–Kutta loop, acoustic substeps and halo exchanges.

<p align="center"><img src="project_docs/assets/schematics/wrf_timestep.png" alt="WRF software layers, domain decomposition and the solve_em time step" width="860"></p>

**Loop structures.** The six loop structures in WRF and the GPU thread layout used for each.

<p align="center"><img src="project_docs/assets/schematics/loop_structures.png" alt="Six WRF loop structures and their GPU versions" width="860"></p>

**Memory model and halo exchange.** (a) Page migration under CUDA managed memory. (b) Porting cycle guided by page
faults. (c) Halo-exchange path between GPUs, current and earlier.

<p align="center"><img src="project_docs/assets/schematics/memory_model.png" alt="Managed-memory page migration, fault-guided porting cycle and halo-exchange path" width="860"></p>

**RRTMG radiation.** Per-column upstream call, column-first pools and the per-chunk GPU pipeline.

<p align="center"><img src="project_docs/assets/schematics/rrtmg_pipeline.png" alt="RRTMG radiation restructured into a per-chunk GPU pipeline" width="860"></p>

**Noah-MP.** GPU/host dispatcher and the array-of-structures to structure-of-arrays layout.

<p align="center"><img src="project_docs/assets/schematics/noahmp_layout.png" alt="Noah-MP dispatcher and AoS to SoA layout" width="860"></p>

**Asynchronous execution.** Synchronous vs asynchronous kernel launches and the one-stream fix.

<p align="center"><img src="project_docs/assets/schematics/async_execution.png" alt="Synchronous and asynchronous kernel execution and the one-stream fix" width="860"></p>

**Verification.** The acceptance gates and an FMA operand-order example.

<p align="center"><img src="project_docs/assets/schematics/verification_gates.png" alt="Acceptance gates and FMA operand-order example" width="860"></p>

## Where the ported code lives

The source files of each component in the "What is ported" table of [README.md](README.md#what-is-ported); the
namelist options are listed there.

| section | component | where the code lives |
| --- | --- | --- |
| **Dynamics** | EM dycore, periodic, specified and open lateral boundaries, 2-D Smagorinsky, horizontal diffusion, `advect_scalar_pd` | `dyn_em/`, `share/` |
|  | Asynchronous dycore and halo unpack | `dyn_em/`, `share/`, `external/RSL_LITE/`, `main/module_wrf_top.F` |
| **WRF-LES** | 1.5-order TKE and **3-D Smagorinsky**, **NBA subfilter stresses** | `dyn_em/module_diffusion_em.F`, `dyn_em/module_sfs_nba.F` |
| **Microphysics** | Kessler, WSM5, WSM6, WSM7 | `phys/`; WSM6 in `phys/physics_mmm` |
|  | **Thompson**, aerosol-aware Thompson | `phys/module_mp_thompson.F`, `phys/module_radiation_driver.F` |
|  | **Morrison 2-moment** (phase 58; branch `phase61_integration`) | `phys/module_mp_morr_two_moment.F`, `phys/module_radiation_driver.F`, `dyn_em/solve_em.F` |
|  | **HAILCAST** | `phys/module_diag_hailcast.F`, `share/{input,output}_wrf.F`, `share/mediation_wrfmain.F` |
| **Radiation** | RRTMG longwave + shortwave, full chain | `phys/` |
| **WRF-Solar** | FARMS, SW interpolation, solar diagnostics, Tegen / Ruiz-Arias / Thompson aerosol, Thompson cloud fraction | `phys/module_radiation_driver.F`, `phys/module_ra_farms.F`, `phys/module_diag_solar.F`, `phys/module_ra_aerosol.F` |
| **Cumulus** | **Kain-Fritsch Eta, Betts-Miller-Janjic** | `phys/module_cu_kfeta.F`, `phys/module_cu_bmj.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F` |
|  | **Tiedtke** | `phys/module_cu_tiedtke.F`, `phys/module_cumulus_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F` |
|  | **Deng shallow cumulus** | `phys/module_shcu_deng.F`, `phys/module_shallowcu_driver.F`, `dyn_em/module_big_step_utilities_em.F` |
|  | **New Tiedtke** | `phys/module_cu_ntiedtke.F`, `phys/module_cumulus_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F`; `phys/physics_mmm/cu_ntiedtke.F90` |
| **Boundary layer** | **YSU PBL** | wrapper in `phys/`; column routine `phys/physics_mmm/bl_ysu.F90` |
|  | **MYJ PBL** | `phys/module_bl_myjpbl.F`, `phys/module_pbl_driver.F` |
|  | **MYNN PBL** | `phys/module_bl_mynnedmf_gpu.F`, `phys/module_pbl_driver.F` |
| **Surface layer** | Revised MM5 surface layer, **MYJ surface layer**, `sst_skin`, `sst_update`, surface driver | `phys/` |
| **Land surface** | Slab and Noah LSM | `phys/` |
|  | **Noah-MP LSM**, incl. urban, glacier and sea-ice columns | `phys/noahmp` |
| **WRF-Hydro** | Coupled WRF/WRF-Hydro: coupling and disaggregation, subsurface and overland routing, gridded and reach channel routing with level-pool lakes, groundwater buckets, hydro init, Noah-MP and Noah LSM hydro exchange | `hydro/`, `phys/module_sf_noahdrv.F` |
| **WRF-Fire** | Level set, ignition, fuel, heat and smoke release (incl. Truncated Gaussian), fuel moisture model, firebrand spotting | `phys/module_fr_fire_*.F`, `phys/module_firebrand_spotting.F` |
|  | **CFBM** (`WRF_CFBM=1` build; branch `phase61_integration`): atmosphere-fire interpolation, level set, ignition, fuel, heat and smoke release, fuel moisture model, fire-atmosphere feedback, halo exchange, fire_output packing | `phys/fire_behavior/` (`physics/level_set_mod.F90`, `io/wrf_mod.F90`, `share/mpi_dev_mod.F90`, `io/fire_output_d_mod.F90`), `dyn_em/module_first_rk_step_part1.F` |
| **Lake** | **CLM lake model** | `phys/module_sf_lake.F` |
| **Nudging (FDDA)** | **Spectral nudging** | `phys/module_fdda_spnudging.F`, `phys/module_fddagd_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/module_first_rk_step_part1.F`, `external/RSL_LITE/f_xpose.F90` |
|  | **Analysis (grid) nudging** | `phys/module_fdda_psufddagd.F`, `phys/module_fddagd_driver.F` |

## Performance of the production binary

Production `f01e2f83` (installed 2026-10-21, build 7899456) = `53327d25` + phases 44 and 46-49 (record
`diagnostics/phase50_integration_20261021/INSTALL_f01e2f83.md`). The chain from `6432b880` to `53327d25` (phases 33, 37,
38, 39, 41, 42) is in [README_Current_States.md](README_Current_States.md). `6432b880` (installed 2026-10-10, build 7788821) = `d2f854ed` + phase 34 Noah-MP host-replay fix (carrier stage 13; output and speed unchanged; a host column replay no longer aborts the run; record `diagnostics/phase34_noahmp_replay_20261010/INSTALL_6432b880.md`). `d2f854ed` (build 7779220) = `6f31f38a` + phase 32 64-bit quilt output on the compute ranks (output and speed unchanged; a 12.4 GB WUS 9 km restart no longer crashes; record `diagnostics/phase32_quilt_client64_20261009/INSTALL_d2f854ed.md`). `6f31f38a` (build 7775699) = `0493240f` + phase 30 CLM lake model (`sf_lake_physics=1`) on the GPU (5 km coastal with the lake on 0.0866 -> 0.0657 s/step, -24.1%; lake-off output and speed unchanged) + phase 31 Noah-MP tiles with sea-ice columns on the GPU (WUS 9 km 4 A100 2.237 -> 0.450 s/step, 45 km 2 A100 0.560 -> 0.310; output without sea ice unchanged); record `diagnostics/phase31_seaice_20261009/INSTALL_6f31f38a.md`. `0493240f` (build 7768363) = `78e0a820` + phase 28 New Tiedtke cumulus (`cu_physics=16`) on the GPU (5 km ocean with New Tiedtke 0.3343 -> 0.0663 s/step, -80.2%; KF-Eta -1.4%; `cu_physics=0` output and speed unchanged; record `diagnostics/phase28_ntiedtke_20261008/INSTALL_0493240f.md`). `78e0a820` (build 7762573) = `87a91a8f` + phase 27 Tiedtke cumulus (`cu_physics=6`) on the GPU and the cumulus coupling fixes (5 km ocean with Tiedtke 0.2186 -> 0.0701 s/step, -67.9%; KF-Eta -8.0%; `cu_physics=0` output and speed unchanged; record `diagnostics/phase27_tiedtke_20261007/INSTALL_78e0a820.md`). `87a91a8f` (build 7755179) = `0db34dbe` + phase 26 Thompson microphysics (`mp_physics=8`) on the GPU (5 km ocean with Thompson 0.835 -> 0.0767 s/step, -90.8%; `mp_physics=6` output and speed unchanged; record `diagnostics/phase26_thompson_mp_20261007/INSTALL_87a91a8f.md`). `0db34dbe` (build 7747348) = `a51ed82d` + phase 25 Noah LSM host loops (output byte identical; Noah LSM coastal -5.5% at 5 km, -3.2% at 1 km 8 A100; production Noah-MP 1 km 8 A100 -0.5%; record `diagnostics/phase25_noahlsm_opt_20261006/INSTALL_0db34dbe.md`). `a51ed82d` (build 7737785) = `46b9c755` + phase 24: KF-Eta (`cu_physics=1`) and BMJ (`cu_physics=2`) on the GPU (5 km ocean with the scheme on: KF 0.468 -> 0.076 s/step, BMJ 0.438 -> 0.070, cumulus off 0.0646; `cu_physics=0` output and speed unchanged; record `diagnostics/phase24_convection_scheme_20261006/INSTALL_a51ed82d.md`). `46b9c755` (2026-10-04, build 7713158) = `806196dd` + phase 23 sync reduction. `806196dd` =
`b526870f` + Noah-MP carrier stages 10-11 (urban/glacier columns on the GPU; land driver costs; no device malloc) +
`phys/Makefile` + `phys/module_sf_noahlsm.F`. `b526870f`: Cray MPICH 8.1.32, Noah-MP stages 01-09, ADVF2 advection,
64-bit quilt output, phase 21 dynamics kernel fusion, RAD4 SW solver inputs, LW chunk 4096.

**How the README numbers are measured.** Mean s/step over the 20-minute window of each arm (first 3 steps dropped),
radiation on (`radt=5`), adaptive dt, palindrome passes (repeats agree within ~0.7%). GPU nodes: 4 A100 40 GB.
CPU: pristine WRF 4.8.0 built with ifort, 128 MPI ranks per Derecho CPU node, same case, dt and window. CPU
references: ocean 0.2143 / 0.43278 / 0.39676 s, coastal 0.21466 / 0.43847 / 0.41093 s (5 km on 1 node / 2.5 km on
2 nodes / 1 km on 8 nodes). Ocean case: 28N 130W; coastal case: 29.5N 91.5W, same grids, dates and namelists
(`diagnostics/phase22_land_performance_20261003/`).

**Production `46b9c755` vs the previous production `806196dd`** (jobs 7713168-7713171, ocean / coastal; record
`diagnostics/phase23_sync_reduction_20261004/INSTALL_46b9c755.md`):

| case | `806196dd` | `46b9c755` | change | GPU vs CPU |
|---|---:|---:|---:|---:|
| 1 km, 8 A100 | 0.21782 / 0.22520 | **0.20080 / 0.20839** | -7.8% / -7.5% | **1.98x / 1.97x** |
| 1 km, 4 A100 | 0.38624 / 0.39915 | 0.36492 / 0.37713 | -5.5% / -5.5% | 1.09x / 1.09x |
| 2.5 km, 4 A100 | 0.14155 / 0.14617 | 0.13049 / 0.13517 | -7.8% / -7.5% | 3.32x / 3.24x |
| 5 km, 4 A100 | 0.07185 / 0.07541 | 0.06393 / 0.06659 | -11.0% / -11.7% | 3.35x / 3.22x |

### Measurement setup and history of the README numbers

Provenance of the performance tables and notes in [README_Performance.md](README_Performance.md).

**A100 rows (GPU vs CPU table).** Measured with production `c42f4a4e` (2026-10-13; it is 2.3–4.4% faster than the phase 23 binary `46b9c755` on the same nodes;
record `diagnostics/phase40_paper_retiming_20261013/controlled/RESULTS.md`). `c42f4a4e` (phase 39) adds analysis nudging
(`grid_fdda = 1`) on the GPU to `80e3ce08` (phase 38); output and speed without it are unchanged.

**H100 and A30 rows (MedicineBow).** These rows were measured on MedicineBow (UWyo ARCC) with a setup that differs from the A100 rows, so do not
read the A100/H100/A30 differences as pure hardware differences, and there is no CPU reference for these rows. The
MedicineBow runs start from `ideal.exe` (em_les, same grid and physics: WSM6, RRTMG with `radt = 5`, YSU, revised MM5
surface layer, Noah-MP, no cumulus; ocean `ideal_xland = 2`, coastal `= 3`). They use a fixed `dt = 8 s`, run for 30 min
(225 steps, 6 radiation calls), report the mean of steps 11 onward, and are unquilted. The A100 rows use real-data input,
adaptive dt, a 20-min window and `steps[3:]`. Other MedicineBow settings: NVHPC 25.7, HPC-X Open MPI 4.1.7, `mpirun --bind-to none`.
* 4 H100: job 24659573 (`mbh100-006`), branch `medbow_h100_quilt_fix` at `04c6929e` (RRTMG LW caps
  16384/16384 from `run/environment_medbow.sh`). Ocean is the mean of two passes (0.2686 / 0.2656 s), coastal is one
  pass. Ordinary step 0.221–0.224 s, radiation step 1.82–1.84 s, peak 64–66 GB per GPU.
* 16 A30: job 24640076 (`mba30-[007-008]`, 8 per node, 62,500 columns per GPU), built at `11922f33`. One pass per case.
  Ordinary step 0.217 s (ocean) / 0.228 s (coastal), radiation step 1.28 / 1.30 s.
* 1 H100, 2.5 km: job 24640077 (`mbh100-002`, ocean, one pass), built at `6cbce9c0` (before the RRTMG cap change).
  Ordinary step 0.2035 s, radiation step 1.92 s. With the same binary on 4 H100 at 1 km (job 24623394), at the same
  250,000 columns per GPU, the ordinary step is 0.2233 s, so MPI halos cost about 9%.

**Regional applications.** The CONUS case went from 3.25x (`6432b880`) to 3.71x (phase 37, `54f923a7`) to 4.49x (phase 38, `80e3ce08`: Thompson
kernel, the device-resident radiation path for Thompson, small per-step CPU-fault fixes, the Noah-MP `TH2` loop on the GPU).
The same changes made the WUS cases 18–26% faster (45 km 3190 -> 2606 s, nudged 4351 -> 3520 s, 9 km 4153 -> 3076 s).
Every variable except `TH2` is bit identical to the previous binaries; `TH2` (diagnostic only) differs by at most 2 ULP
(GPU vs host `powf`). Records: `case_comparision/PERFORMANCE_APPLICATION_CASES.md`,
`diagnostics/phase38_conus_followup_20261012/`, `diagnostics/phase40_paper_retiming_20261013/`.

**Grid nudging memory and speed** (README "Grid nudging (FDDA) needs more GPU"): record
`diagnostics/phase33_fdda_port_20261010/README.md`.

**"What is ported" table.** The components ported in phase 44 and phases 46-49 (MYJ, MYNN, HAILCAST, WRF-Solar,
WRF-Fire, WRF-LES, WRF-Hydro) are in production `f01e2f83` since 2026-10-21 (branch `phase50_integration`, one
commit per phase; records in `diagnostics/phase4*_*/tracks/*/RESULT.md`, install record
`diagnostics/phase50_integration_20261021/INSTALL_f01e2f83.md`); WRF-Hydro is the separate
`real_case_multires_derecho_build/bin_hydro/wrf_hydro.exe`. The Morrison row (phase 58) and the CFBM row (phase 60)
are not in production: they are on branch `phase61_integration` only. Options whose GPU results
differ from their CPU code beyond 1 ULP (device `exp`/`log`/`pow`, FMA) are gated GPU-vs-GPU: repeat identity, the
output of every other option byte identical, and a shared-libm oracle or a CPU comparison (user decision 2026-10-21).

**Options that ran their CPU code before being ported.** Before phase 33, spectral nudging made the 6 km step about 22x slower (7.37 vs 0.336 s, 6 h mean) and was
not reproducible run to run. Before phase 24, KF-Eta and BMJ on that path made the
5 km step about 7x slower (0.46 vs 0.065 s); before phase 26, Thompson made it about 13x slower (0.81 vs 0.063 s with WSM6); before phase 27, Tiedtke made it
about 3.4x slower (0.216 vs 0.063 s); before phase 28, New Tiedtke made it about 5.3x slower (0.335 vs 0.063 s). Before phase 30, the CLM lake model added 32% to the 5 km coastal step (0.0866 vs 0.0657 s); before phase 31, one
sea-ice column sent that rank's whole Noah-MP tile to the CPU (WUS 9 km, 4 A100: 2.24 vs 0.45 s per step).

### Phase 62: nesting on the GPU (2026-12-18 to 12-30)

Branch `phase62_nesting` (from `5d92efebf`), `diagnostics/phase62_nesting_20261218/` (STATE.md, prof/BUDGET*.md,
val/). Case: WUS 2013-08-01, d01 45 km 300x240, d02 9 km 651x701, ratio 5, 60 levels, Thompson, Tiedtke, RRTMG,
YSU, Noah-MP, 4 A100 (2x2). Every stage is byte identical to the one before it (and to the base binary, except
where the base had the halo race below); single-domain runs are byte identical to base at every stage.

| commit | stage | one-way / two-way parent step (s) |
| --- | --- | --- |
| base `5d92efebf` | nest code all on the host | 8.38 / 9.39 |
| `3c49a5e78` | S0: `!$acc wait` after the nest halos (the async unpacks were read early by host nest code: base two-way 1x4 had garbage U/W in the first d01 frame) | 8.38 / 9.39 |
| `91f8bad56` | S1A: `couple_or_uncouple_em` on the device | 7.17 / 8.52 |
| `0dd780703` | S1B: `bdy_interp1` (nest boundary interpolation) on the device | 6.12 / 7.43 |
| `8d0f1f29c` | S1C: `p2c` forcing interpolation on the device (host `o3rad` p2c was 2.9 s) | 2.87 / 4.17 |
| `a474c37c7` | S1D: RRTMG driver residency for `id > 1` (fatal check if `e_vert` differs) | 2.84 / 4.21 * |
| `096bda0ab` | S1E: per-domain scratch kept across domain switches (`share/module_scratch_keep.F`, 104 resize sites; `solve_em` i1 arrays via `I1_PERSIST_FIELDS` in `tools/gen_defs.c`) | 2.49 / 3.90 * |
| `67ae05647` | S1F: feedback `copy_fcn*`, `mark_domain` and the smoothers on the device | 2.48 / 2.97 * |

Rows without * are means over 60-min gate runs that include the step with the history write; rows with * are
means over 120-min runs excluding it (the history write adds about 0.3 s to the 60-min means). Each row's change was
measured against the row before it in the same job. Parent step = one 45 km step plus five 9 km steps; the ideal (d01 alone + 5 x d02 alone) is 1.55 s. The rest is
mostly the host per-value pack/unpack of the parent-child exchange (about 0.5 s, Registry-generated; not ported).
Device byte identity came from decoding the host -O2 evaluation order and reproducing it (separately rounded
products via `sint_mul_rounded` / `ysu_mul_rounded`); the device flushes denormals to zero, which no real field hit.
GPU memory went down with S1E on every GPU measured (nest, CONUS 6 km, 1 km).

Validation (S1F): 7-day two-way run (flat step time, GPU memory flat, finite; identical to base for 24 h), restart
at 6 h of a 12 h run (all variables identical), quilted = unquilted, 2 nodes 2x4 and 4x2, three other physics sets
(WSM6/KF/MYJ/Noah, WSM7/New Tiedtke/MYNN/Noah-MP, WSM5/BMJ/YSU/Noah) — all identical to base. Two WRF behaviours to
know: (1) a run's last d02 frame differs by 1-2 ULP from the same time in a longer run (stock WRF writes the final
frame before the parent's couple/uncouple round trip), so leave each run's last d02 frame out of identity checks;
(2) with netCDF-4 `wrfbdy`/`wrflowinp` inputs, rank 0's host heap grows about 0.1 GB per boundary read (0.41 GB/day,
7-day and restart tests); the same inputs in classic format keep it flat with identical output. This is the serial
input path, unchanged by the port. Not ported: moving nests, vertical refinement, `ndown`, concurrent nesting.

### Phase 44: MYJ PBL + surface layer, MYNN PBL, HAILCAST on the GPU (2026-10-20; in production `f01e2f83`)

`diagnostics/phase44_myj_hail_20261019/` (tracks `MYJ`, `MYNN`, `HAIL`; each has RESULT.md). Base = production
`53327d25`. CONUS 6 km 7 h, 8 A100, mean s/step: YSU 0.237; MYJ (`bl_pbl_physics=2` + `sf_sfclay_physics=2`) host
1.812 -> GPU 0.238; MYNN (`bl_pbl_physics=5`, WRF 4.8 default options; other options stay on the host) host 8.62 ->
GPU 0.275; HAILCAST (`hailcast_opt=1`) cost +228 ms -> +5.6 ms. Old MM5 surface layer (`sf_sfclay_physics=91`) is not
ported.

**Accuracy: MYJ and MYNN are gated GPU-vs-GPU (user 2026-10-20), not by the 1-ULP rule below.** Against the host
scheme on identical inputs (per-call oracle) both exceed 1 ULP at first order: MYJ on CONUS TKE_MYJ 4716, AKHS 7016,
USTAR 4971 ULP; MYNN on CONUS 1.4% of 4.04e10 values differ (0.7% by >1 ULP), PBLH <=4 ULP, QKE/TSQ/EL_PBL up to
~5e7 ULP, tendencies, COV and subgrid cloud fields up to ~2e9 ULP (near-zero values, (new-old)/dt cancellation,
zero/non-zero cloud flips); KPBL never differs; 2 h CONUS T2 rms 0.05 K. The cause is proven, not assumed: with one
shared math implementation for exp/log/`**` (and the other transcendentals) on both sides, FMA off and host
vectorisation off, GPU = host bitwise (MYJ 96 calls, MYNN 0 of 4.04e10 values). The amplifiers are MYJ's 5-pass
SFCDIF fixed point and stability-table index (`K=INT(RZ)`), and MYNN's mixing-length/TKE iterations and EDMF/cloud
thresholds. The difference cannot be removed against the CPU reference: that is ifort -O3 with Intel libm, and the
original MYJ on the host differs from itself by up to 32093 ULP (TKE) with only FMA toggled. Gate = output of other
schemes byte identical to the previous build, repeat identity, the oracle attribution above, and the 7-day comparison
against the CPU reference. HAILCAST passes the stricter rule: prognostic output byte identical to the host scheme;
only the diagnostic HAILCAST_* sizes differ (device libm; 24 h: 1 of 486 values by 3.7%, the rest <=1e-4 relative).
HAILCAST needs `VOLATILE :: TSm1, TSm2` in `hailstone_driver` to work around an NVHPC 25.9 -O1/-O2 device
miscompile (stale loop-carried locals passed to a `routine seq` callee).

### Phase 46: WRF-Solar on the GPU (2026-10-20/21; in production `f01e2f83`)

`diagnostics/phase46_wrfsolar_20261020/` (PLAN.md; tracks `PORT`, `OPT`, `T2`, each with RESULT.md and notes). The RAL
reference configuration (MYNN `bl_mynn_edmf = 0` + `bl_mynn_tkeadvect`, Deng `shcu_physics = 5`, Noah LSM,
`aer_opt = 1`, `swint_opt = 2`, `solar_diagnostics = 1`, `radt = 5`, `diff_opt = 1`) runs on the GPU. CONUS 6 km, 8 A100,
cold start: mean step 11.9 s with these options on the CPU path -> 0.629 s (PORT) -> 0.394 s (OPT: shallow-cu tendency
loops in `phy_prep_part2` on the GPU -137 ms, Noah land-ice/irrigation columns on the CPU per column instead of the
whole tile -111 ms, Deng zeroing pruned -2 ms). Second tier (T2): `swint_opt = 1`, `aer_opt = 2`, `3`, `icloud = 3`,
Thompson aerosol-aware `mp_physics = 28` (3.45 -> 0.28 s per step). Production and the Noah-MP reference arm are byte
identical to the previous build; every option arm is repeat identical; options with device transcendentals (FARMS,
Deng, MYNN edmf 0, aerosol, cloud fraction) are gated GPU-vs-GPU. Deng: any edit to the column routine let libNVVM inline
it and changed the FFMA fusion (not byte identical, +21 ms); the kept change leaves it out of line.

### Phase 47: WRF-Fire on the GPU (2026-10-20/21; in production `f01e2f83`)

`diagnostics/phase47_wrffire_20261020/` (tracks `PORT`, `OPT`, `OPT2`). WRF-Fire (`ifire = 2`): level set (all
`fire_upwinding` values, `fire_upwind_split = 0`, `1`), ignition, fuel, heat and smoke release (incl. Truncated Gaussian
`fire_sfc_flx = 1` / `fire_smk_scheme = 1`, with three upstream defects fixed: uninitialised `z_w`, `canqfx` used for
heat, dummy bounds), fuel moisture (`fmoist_run`) and firebrand spotting (upstream UNPACK overrun and level-0 reads
fixed). `ifire = 1` (CFBM) is ported in phase 60 (below). Fire costs +101 ms -> +0.8 ms per step (hill_simple, 1 A100);
before heat release the atmosphere is byte identical to the CPU fire, burned area and ground heat flux agree to 4
digits. The profile found that open lateral boundaries forced all advection onto the CPU (`adv_gpu`); with the open-BC
strips on the GPU, hill_big (403x403, fire 1612^2, 4 A100) runs 0.421 -> 0.073 s per step, output byte identical, CONUS
production byte identical. Rain case (fuel moisture, 60 min): FMC_G within 2 ULP at first order, 0.229 -> 0.085 s/step.
Spotting on more than one rank hung at a history step in the original code too (the likelihood exchange reused the
particle-exchange MPI tags); fixed with a tag offset, GPU = host byte identical on 1 and 4 GPU.

### Phase 48: WRF-LES NBA and 3-D Smagorinsky on the GPU (2026-10-20/21; in production `f01e2f83`)

`diagnostics/phase48_les_nba_20261020/` (tracks `PORT`, `OPT`). `sfs_opt = 1`, `2` (`dyn_em/module_sfs_nba.F`) and
`km_opt = 3` (`smag_km`). em_les 129^2: NBA cost +78 ms -> +0.5 ms per step; 400x400x100, 4 A100: +3.4 -> +2.4 ms (FIX48:
10 kernels per step instead of 18). `sfs_opt = 0` byte identical; OPT byte identical to PORT; first-order stresses
differ from the CPU code by ~1 ULP of the field (device `powf`, FMA), gated GPU-vs-GPU. Fusing the projection and stress
kernels gains another 0.8 ms but cannot be byte identical (FMA pairing) and is not used. The LES step is now dominated by
halo exchange (1380 of 2474 kernel launches per step are halo pack/unpack).

### Phase 49: WRF-Hydro on the GPU (2026-10-20/21; in production `f01e2f83` as `bin_hydro/wrf_hydro.exe`)

`diagnostics/phase49_wrfhydro_20261020/` (tracks `PORT`, `OPT`, `OPTC`, `OPT2`). A separate `wrf_hydro.exe`: export
`WRF_HYDRO=1`, add `-DWRF_HYDRO` to `ENVCOMPDEFS`, copy `hydro/arc/macros.mpp.linux.nvhpc_openacc` to `hydro/macros`
(WRF's GPU flags for the hydro library). On the GPU: coupling copies, disaggregation/aggregation, subsurface and overland
routing (`rt_option = 1`; the `rt_option = 2` port is disabled, see below), gridded and reach channel routing with level-pool lakes, groundwater buckets, hydro init,
grouped device-buffer halos with GPU-aware MPI, and the Noah-MP (carrier stage 15) and Noah LSM hydro exchange (both
previously forced the whole land model onto the CPU in any `WRF_HYDRO` build). Hydro now duplicates WRF's compute
communicator instead of `MPI_COMM_WORLD`, so quilted I/O servers work. `HYDRO_GPU_FORCE_HOST=1` runs the original host
code. Synthetic coastal 5 km case (1 km routing grid), 4 A100: hydro routing on the GPU is byte identical to the host
path; mean step 0.518 s (stock `WRF_HYDRO` build, all on the CPU) -> 0.152 s (PORT) -> 0.108 s (grouped halos) -> 0.092 s
with quilting (byte identical to unquilted). CPU: hydro file I/O (serial netCDF), persistence/RFC reservoirs, the 2-D
groundwater model (`GWBASESWCRT = 3`). Round 3 (OPT2), same case: gridded channel routing, level-pool lakes, groundwater
buckets, hydro init and Noah LSM on the GPU, mean step 0.085 s (0.068 s with quilting); host path unchanged; channel and
lake outputs are gated GPU-vs-GPU (device `powf`: streamflow <= 3 ULP on the gridded network). Reach routing
(`channel_option = 1`, `2`) needed an upstream fix (`module_NWM_io.F90`: the first CHRTOUT opened `Route_Link` through an
object WRF-coupled runs never initialise, so every reach-routing run crashed, also on the CPU); Muskingum GPU = host
bitwise, Muskingum-Cunge gated (its secant solver stops on step size; the CPU code alone moves 20x more depths when FMA is
toggled). `rt_option = 2` matches the host path bitwise except NaN payloads, but upstream produces NaN surface heads on the
synthetic case (also all-CPU), so a valid test case is still open; until then the installed build runs `rt_option = 2`
on the original host code (user decision 2026-10-21, commit e47cf2c61).

### Phase 58: Morrison 2-moment microphysics on the GPU (2026-12-15/18; branch `phase61_integration`, not installed)

Branch `phase58_morrison_mp` (six commits on `gpu-porting` `5d92efebf`): `1e2a9293a` (port), `7ea06dfda` (kernel skips
inactive levels), `f1a939c1a` (batched scalar advection), `1fe60a35a` (radiation residency), `0a3443ee2`
(species-parallel sedimentation, level-parallel first loop), `1986c407a` (KF-Eta cumulus tendencies reset on the device
in `advance_ppt`). Records: worktree `phase58_wt`, `diagnostics/phase58_morrison_mp_20261215/STATE.md` (not committed).
`mp_physics = 10` (Morrison 2-moment) runs on the GPU in a pool of columns ordered heaviest first; history steps with
`do_radar_ref = 1` run the host loop. `mp_physics = 40` (aerosol variant) is not ported. CONUS 6 km, 8 A100, 1 h, mean
s/step: Morrison on the host side 4.659, ported 0.252 (WSM6 0.236). Gates (binary `eaee0856` of `1986c407a`): 18 5 km
production-physics arms and the CONUS WSM6, Thompson, aerosol-aware Thompson, WSM5 and WSM7 runs byte identical to WRF
4.8.1 before the port; 7-day ocean 43/43 and coastal 37/37 byte identical; Morrison outputs byte identical to the
earlier commits' binaries; repeats byte identical. The Morrison CONUS 7-day run (23,649 steps, binaries of `1fe60a35a`
and `0a3443ee2`) is byte identical between them and free of non-finite values. Morrison with
`icloud = 3`, `aer_opt = 2` or `swint_opt = 1`, `2` uses the resident device radiation kernels and is gated GPU-vs-GPU.

### Phase 61: integration branch `phase61_integration` (2026-12-19; not installed, not merged into `gpu-porting`)

`gpu-porting` `5d92efebf` + `phase58_morrison_mp` (merge, `--no-ff`) + the CFBM port. `phase60_cfbm` is based on the
release line (`1b5cd3c75`, where every submodule became ordinary files), which is never merged into `gpu-porting`, so
only its own changes were brought over: the WRF-side files as one commit, and `phys/fire_behavior` stays a submodule that
now points to the fork [fzhao70/fire_behavior](https://github.com/fzhao70/fire_behavior), branch `wrf-gpu` (`605c993d` =
upstream `f456cd5f` + the three phase 60 commits; same tree as `phase60_cfbm`'s `phys/fire_behavior`). A clone needs that
fork (public) to carry branch `wrf-gpu`: `git submodule update --init --recursive` (also run by `phys/Makefile` when the
MYNN/TEMPO/GFL links are missing) fetches `605c993d` from it. Integration build: 1618 accelerator regions without CFBM, 1667 with
`WRF_CFBM=1`. Gates (Morrison unchanged, CFBM build with `ifire = 0` = build without CFBM, CFBM hill case unchanged,
release demo, Morrison and CFBM in the same run): `diagnostics/phase61_integration_20261219/RESULT.md`.

### Phase 60: CFBM (`ifire = 1`) on the GPU (2026-12-15/17; branch `phase61_integration`, not installed)

`diagnostics/phase60_cfbm_20261215/` (stages 0-12; start with `stage8_final/SUMMARY.md`). Made as three commits on top
of `1b5cd3c75` (tag `wrf-gpu-v4.8.1.1`) on branch `phase60_cfbm`: `bd49fae61` (port), `8067a09a5` (host-only build
fixes; path, scale and speed records), `b856b6d0b` (speed batch 1). On `phase61_integration` the WRF-side changes are one
commit and the `phys/fire_behavior` changes are the fork commits `85c46ed`, `023e901`, `605c993` (section "Phase 61").
Not installed as production, not merged into `gpu-porting`, not in a release tag.

The Community Fire Behavior Model (`phys/fire_behavior/`, upstream NCAR/fire_behavior `f456cd5f`, CMake-only upstream)
now builds in the configure/compile OpenACC build, and its per-step work runs on the GPU: atmosphere -> fire
interpolation (index/weight tables built once at init), level set (tendency with all upwinding/ENO/WENO options, RK
stages, reinitialisation, boundary extrapolation, ignition times, fuel left, CFL bound; `physics/level_set_mod.F90`),
spread-rate parameters, flame length, fluxes, smoke emissions, line ignition, fuel moisture model, fire -> atmosphere
feedback (`Fire_tendency`, smoke AOD; `io/wrf_mod.F90`), the 11 halo exchanges per step (device pack/unpack, persistent
buffers, GPU-aware MPI; new `share/mpi_dev_mod.F90`) and the Print_summary statistics. Since speed batch 1 the
fire_output fields are packed on the device and copied to the host once per file, with one NetCDF open/define/close
(new `io/fire_output_d_mod.F90`; the file layout differs in attribute order only). The host routines are kept and
selected at run time. The WRF call site in `dyn_em/module_first_rk_step_part1.F` is all inside
`#ifdef WRF_CFBM`. CFBM's `use mpi_f08` became `use mpi` (Cray MPICH for NVHPC has no `mpi_f08` module). On the host:
initialisation, restart I/O, the NetCDF write of fire_output (rank-0 gather), `fast_dist_reinit_opt = 1`,
`check_isolated_neg_lfn = 1`, perimeter ignition, the MPI reductions of host scalars.

**Build.** `export WRF_CFBM=1` before `./configure` (86, 1), then `./compile -j 1 em_real`: configure adds `-DWRF_CFBM`
to `ENVCOMPDEFS` (seen by the registry and cpp) and the CFBM objects go into `libwrflib.a` before `frame/` (31 objects,
1667 accelerator regions on `phase61_integration`, 1656 on `phase60_cfbm`). Without the variable the build is unchanged:
same `configure.wrf`, same compile lines, 1618 accelerator regions (1607 on `phase60_cfbm`, which has no Morrison port); such a build stops an `ifire = 1` run with the upstream message "CFBM requires compilation
with CMake". WRF's CMake route carries no OpenACC/GPU flags.

**Run.** `ifire = 1` in `namelist.input` and a `namelist.cfbm` in the run directory. Requirements: Lambert conformal
projection (`MAP_PROJ = 1` in wrfinput), one fire domain, CFBM `dt` = WRF dt, `num_tiles`/`tile_strategy` equal to
WRF's, `restart_interval = -1` in `namelist.cfbm` (CFBM restart files follow the WRF restart alarm), `interval_output`
a positive multiple of dt. The fire grid is `e_we*sr_x` by `e_sn*sr_y`. Test case: the phase 47 ideal hill (103x103x51,
dx 50 m, dt 0.5 s, `sr_x = sr_y = 4`, fire grid 412x412) with a Lambert-patched wrfinput
(`stage1_case/make_wrfinput_lc.py`, sets NFUEL_CAT); with dx 50 m WRF's Lambert dt/dx check needs
`reasonable_time_step_ratio = 11` in `&domains`. Run-time switches (environment, read once, one line per rank in
rsl.out): the default is everything on the device; `WRF_CFBM_HOST=1` runs all of CFBM on the host (the original code);
`WRF_CFBM_HOST_LS`, `WRF_CFBM_HOST_PHYS`, `WRF_CFBM_HOST_COUPLING`, `WRF_CFBM_HOST_HALO` and `WRF_CFBM_HOST_OUTPUT` put
one group on the host. In a build without OpenACC every switch returns host and the upstream routines run.

**Gates.** Fire off (`ifire = 0`): CFBM build = default build, byte identical; the v4.8.1.1 em_les release demo byte
identical. Host path (`WRF_CFBM_HOST=1`) = host reference, byte identical (stages 8, 11, 12). Device path: repeats byte
identical; 1 GPU = 2x2 = 1x4 = 4x1 ranks in every variable with the strong fire (10634 burning cells) crossing the rank
boundaries; host halos = device halos; 4 tiles = 1 tile; restart at 300 s = uninterrupted run (1 and 4 GPUs). Scale
(stage 9): bit identical at 1, 2, 4 and 8 ranks on the 412x412 fire grid and 1, 4 and 8 ranks on 1612x1612 (8 ranks = 8
A100 on two nodes), 1 and 4 tiles, device and host halos. Device vs host: bit identical before ignition except <= 2 ULP
in the interpolated winds; after ignition the burned area agrees to 6-7 digits and the total heat flux to 5-6 digits
over 1200 steps, burning cells equal in every frame (single-frame heat-flux spikes up to ~1e-2 at lfn zero crossings
occur host vs host as well). Options (stages 7, 9): fuel moisture (incl. rain wetting over 60 min), `wind_vinterp_opt`,
`hinterp_opt`, `fire_lsm_zcoupling`, all `fire_upwinding` and reinitialisation variants, emissions, feedback off, tracer
off, sr 2 and 10, dt 0.25 s, periodic domains, the boundary stop, 14 error paths; a 60-min strong fire stays inside the
host path's own 1-ULP envelope. Speed batch 1: every wrfout byte identical and every fire_output variable bit identical
to `8067a09a5` (default, strong fire, 1612x1612; 1, 4 and 8 A100; 29 option runs incl. restart). Upstream tests
(standalone CMake, host only): nvfortran 90/90 serial, 95/95 MPI; GNU 90/90 + 4/4 and 95/95 + 8/8; output byte identical
to the upstream base.

**Timing** (A100, strong fire; CFBM block of one ordinary step by a block timer and one fire_output write, private
timer builds of each source; stage 12):

| | hill 412x412, 1 GPU | hill_big 1612x1612, 1 GPU | hill, 4 GPUs | hill_big, 4 GPUs |
| --- | ---: | ---: | ---: | ---: |
| CFBM block, `8067a09a5` (ms) | 0.900 | 3.505 | 1.763 | 2.304 |
| CFBM block, `b856b6d0b` (ms) | 0.690 | 2.839 | 1.598 | 2.042 |
| one fire_output write, `8067a09a5` (ms) | 351 | 904 | 322 | 931 |
| one fire_output write, `b856b6d0b` (ms) | 80 | 306 | 61 | 315 |
| median ordinary step, `b856b6d0b` (s) | 0.0328 | 0.1920 | 0.0327 | 0.0729 |

Whole step, default fire on the hill, binary of `bd49fae61` (stage 8, mean s/step): 1 A100 fire off 0.0354, host CFBM
2.964, device CFBM 0.0401; 4 A100 0.0345, 0.832, 0.0394. Fire cost (device minus fire off, median ordinary step, binary
of `bd49fae61`, stage 9): 1612x1612 4.20 ms (1 GPU), 1.15 ms (4), 0.40-1.29 ms (8 on two nodes, two runs); 412x412
1.02, 0.84 and 1.58-1.79 ms: on the small grid a fixed per-step part (launches, waits, halo and reduction latency)
dominates. CFBM adds 768 / 512 MiB per GPU at 1612x1612 on 1 / 4 GPUs; the 3224x3224 fire grid (sr 8) runs on one A100
(8819 MiB peak). The CFBM wrfout fields add 1.0-1.1 s per wrfout on hill_big (unchanged by speed batch 1).

**Limits and what was not tested.** Perimeter ignition (`fire_is_real_perim`) is not supported when coupled: upstream
stops at initialisation, so the device-side perimeter code is unreachable and was not run. The fire grid does not wrap
on periodic domains (CFBM's communicator is not periodic; as upstream); a periodic 1x4 run is not decomposition
invariant even with the fire off (a WRF property, stage 9). Fuel moisture (`fmoist_run`) needs surface physics (it stops
when T2 or PSFC is 0). The fast-sweeping reinitialisation (`fast_dist_reinit_opt = 1`, host only) is not bit for bit
across rank layouts (a few ULP at the first call, host and device alike; its source comment says so). `num_tiles = 4`
costs about 0.06 s/step more than 1 tile. Not tested: a real-data (WPS) case (no fuel dataset on disk), more than two
nodes, the 21-variable fire_output (`output_level > 0`) of the new writer. Not done: items 4-8 of
`stage10_speed/SPEED_PLAN.md` (estimated, expected bit identical: CFBM block about 0.27 ms on hill and 1.9 ms on
hill_big; only a narrow-band level set, which changes results, goes lower). The wrfout cost of the CFBM fields is
left as it is by user decision (2026-12-17): it was measured with synchronous history output and does not block the
computation when history is written asynchronously.

**Upstream defects found** (not fixed; none in the device path): host `Calc_tend_ls` writes to an unallocated `msg` for
an illegal `fire_upwinding` (FIO-F-219 instead of the stop message); `check_isolated_neg_lfn = 1` stops at the first
cells of a progressive line ignition; under constant forcing fuel moisture changes only at the first call; a newly
ignited cell can get a negative heat flux (`Calc_fuel_left` is not monotone in time); an ignition outside the domain is
silent and `fire_upwinding_reinit` is not validated. Compiler: nvfortran 25.9 at host `-O2` drops a VALUE argument
forwarded to a second inlined function, which made the first port's fuel-moisture forcing checks flag every cell in
host-only builds (reproducer `stage11_fixes/repro/r4.F90`); the checks now call no other routine, and in a build without
OpenACC every device switch returns host.

### ACCQ: OpenACC queue concurrency experiment (2026-10-17, MedicineBow H100; off by default)

`WRF_ACC_QUEUES` (read once in `accq_init`, `share/module_bc.F`, called from `wrf_init`; logged to rsl; default 1)
lets the regions marked `ACCQ` put independent kernels on a second OpenACC queue. `accq_lane(L)` maps lane L to a
queue id: lane 1 is always queue 1; with `WRF_ACC_QUEUES=1` every lane is queue 1, so the default runs the
single-stream code unchanged (wrfout byte identical, same step time). Regions (both lane 2):

| region | kernel(s) on lane 2 | runs concurrently with (queue 1) | fork / join |
| --- | --- | --- | --- |
| R1 `rk_tendency` (`dyn_em/module_em.F`) | `rhs_ph` (4 kernels, 500 blocks, ~1.1 ms/stage) | `horizontal_pressure_gradient`, `pg_buoy_w`, `w_damp`, coriolis, curvature | `wait(1) async(q)` before; host `wait(q)` at the end of `rk_tendency` (before `advect_ph_implicit` with IEVA) |
| R2 small-step prep (`dyn_em/solve_em.F`) | `calc_coef_w` (1 kernel, 500 blocks, ~1.2 ms/stage) | HALO_EM_B, bc, `advance_uv`, HALO_EM_C, `advance_mu_t` | `wait(1) async(q)` after `calc_p_rho`; host `wait(q)` before `advance_w` of acoustic step 1 |
| R3 `rk_step_prep` (`dyn_em/module_em.F`, 2026-10-17 IDLE) | `calc_cq` (3 kernels, 500 blocks, ~1.4 ms/stage), issued first | `calculate_full`, `calc_mu_uv`, `couple_momentum`, `calc_ww_cp`, `calc_alt`, `calc_php` | `wait(1) async(q)` at the top of `rk_step_prep`; host `wait(q)` at its end |

The join is host side because queue 1 is the per-thread default stream (`acc_get_cuda_stream(acc_async_sync)` = 2,
`CU_STREAM_PER_THREAD`; phase 18b SER puts queue 1 on it) and NVHPC 25.7 aborts the device-side join
`!$acc wait(q) async(1)` with `cuEventRecord ... CUDA_ERROR_INVALID_HANDLE`; the device-side fork
`!$acc wait(1) async(q)` works. Unit test `diagnostics/accq_20261017/accq_stream_unit.F90` (job 24659700): fork +
host join 0 of 640,000 reads stale (20 x 32,000); without the fork 640,000 of 640,000; two 500-block kernels on queues 1 and 2
take 0.65x the time of the same two on queue 1.

1 H100, ocean em_les 500x500x60 (250,000 columns), dt 8 s, radt 5 min, 30 min, RRTMG LW caps unset (jobs
24660557, 24661667, 24662281; palindromes), ordinary / radiation step in s:

| binary / setting | ordinary step (runs) | radiation step | peak GPU MiB | wrfout md5 |
| --- | --- | --- | --- | --- |
| base `04c6929e` | 0.2008 0.2013 0.2009 0.1999 (mean 0.2007) | 1.898 | 32857 | `ec18cd37fba6` |
| ACCQ, unset or `=1` | 0.2008 0.2009 0.2010 0.2012 0.2013 0.2011 0.2004 0.2012 (0.2010) | 1.897 | 32857 | `ec18cd37fba6` |
| R1 only, `=2` | 0.1990 0.1993 0.1993 0.1994 (0.1993, -0.7%) | 1.897 | 32979 | `ec18cd37fba6` |
| R1 + R2, `=2` | 0.1981 0.1982 0.1976 0.1981 0.1978 (0.1980, -1.4%) | 1.896 | 32979 | `ec18cd37fba6` |

### IDLE: host-sync and idle-time reduction on 1 H100 (2026-10-17)

Attribution (`nsys --trace=cuda,openacc`, plus `--cudabacktrace=sync:0` with CPU sampling for call chains; scripts
`/gscratch/fzhao/wrf_runs/idle_h100/{analyze_syncs.py,timeline.py}`): at `8e50c8d3` an ordinary LES step made 454
`cuStreamSynchronize` (+465 `cuEventSynchronize`, 424 of them inside the single `!$acc wait(1)` that ends WSM6, ~1.5 us
each). The ~280 dynamics syncs were the gated routine-exit drains, which ran because `t2_batch` excluded periodic
boundaries and `pert_coriolis`; ~104 more were the RSL `acc_wait(1)` before MPI in exchanges that have no MPI on 1 task.
Four byte-identical changes:

| change | where | effect |
| --- | --- | --- |
| WWP: no `WW_SPLIT` without IEVA; explicit advection and `rhs_ph` read `ww` through a pointer | `dyn_em/module_em.F` | -19.2 kernels (3.3 ms GPU) and -19.2 syncs per step |
| T2 batch also for periodic (not polar) boundaries and `pert_coriolis` (audit in `solve_em.F`) | `dyn_em/solve_em.F` | dynamics exit drains skipped inside the RK-stage and end-of-step batches |
| RSL: wait before MPI only when `np_x`/`np_y` > 1 in that direction | `external/RSL_LITE/c_code.c`, `period.c` | -104 syncs per step on 1 GPU (rebuild RSL_LITE by hand: the incremental compile skips it) |
| ACCQ R3: `calc_cq` on lane 2 (table above) | `dyn_em/module_em.F`, `module_big_step_utilities_em.F` | `WRF_ACC_QUEUES=2` only |
| no host edge zeroing of `vflux` in `advect_v`/`advect_w` on the order-3 path (as S1 did for `advect_u`/`advect_scalar`) | `dyn_em/module_advect_em.F` | removes 5.7 CPU managed-memory faults per step |

1 H100, ocean em_les 500x500x60, dt 8 s, radt 5 min, 30 min, RRTMG LW caps 16384/16384 from the env file, palindrome
(job 24667547), ordinary step in s (radiation step ~1.78 s in all arms, unchanged):

| binary / `WRF_ACC_QUEUES` | ordinary step (runs) | peak GPU MiB | wrfout md5 |
| --- | --- | --- | --- |
| `8e50c8d3`, unset | 0.2035 0.2033 (0.2034) | 56155 | `ec18cd37fba6` |
| IDLE, unset | 0.1971 0.1975 (0.1973, -3.0%) | 56155 | `ec18cd37fba6` |
| `8e50c8d3`, `=2` | 0.2005 0.2006 (0.2006) | 56277 | `ec18cd37fba6` |
| IDLE, `=2` | 0.1914 0.1932 (0.1923, -4.1%; -5.5% vs `8e50c8d3` unset) | 56279 | `ec18cd37fba6` |

2 H100 + quilt server (job 24667548): `8e50c8d3` unset 0.1280, IDLE unset 0.1205 (-5.9%), IDLE `=2` 0.1157 (-9.6%);
radiation step 0.973 / 0.971 / 0.970 s; wrfout md5 `2c3221686755` in all three.

nsys, ordinary step, `8e50c8d3` (24667147) -> IDLE unset (24668221): `cuStreamSynchronize` 453.8 -> 177.1; GPU idle in gaps
< 20 us 7.43 -> 5.17 ms, 20 us - 1 ms 5.54 -> 4.54 ms; idle owned by syncs (gaps < 1 ms) 6.32 -> 3.75 ms. Gaps > 1 ms
(2.8 / 5.8 ms per step, 10-25 ms stalls in ~1 step of 5) are a profiler artifact: unprofiled runs show no such spikes
(225-step "Timing for main": ordinary steps 0.193-0.212 s, max 6.5 ms above the median, a physical drift as clouds form).
What remains: WSM6 (0.8 ms idle at its exit wait plus ~1 ms of bubbles inside the sedimentation, not touched here),
host managed-memory copies after YSU (~0.56 ms), the inter-step host gap before `initialize_moist_old` (~0.7 ms),
`surface_driver`'s ~20 synchronous small kernels and data regions, and the unbatched `first_rk_step_part2`.

2 H100 + 1 quilt server, same case (jobs 24660610, 24662280): base 0.1287 / 0.1309, ACCQ unset 0.1294 / 0.1306,
`=2` 0.1271 / 0.1257 s (about -2%); wrfout `2c3221686755` in every arm. nsys (job 24661668): the rhs_ph and
calc_coef_w kernels run on a second stream, 77% of their 10.6 ms per step overlapped with queue-1 kernels; sharing
the SMs slows both sides (rhs_ph 3.4 -> 6.9 ms, hpg 5.2 -> 6.5 ms per step), but the rhs_ph..curvature span drops
16.3 -> 14.5 ms per step. Net: a real but small H100 gain (-1.4% ordinary steps, radiation unchanged). Most of the
step is kernels that already fill the GPU (117,000-block 3-D kernels), which a second queue cannot speed up.

### Register caps: per-file `-gpu=maxregcount` on H100 (2026-10-18)

The ordinary-step kernels on 1 H100 are latency/occupancy bound, and register use sets their occupancy
(128-thread blocks, 65,536 registers per SM: <=64 regs 50%, <=72 43.75%, <=80 37.5%, <=96 31.25%,
<=128 25%, <=168 18.75%, >168 12.5%). `arch/configure.defaults` now sets per-file caps in the `h100`
branch of the `WRF_GPU_ARCH` switch only (`REGCAP_* = ,maxregcount:NN`, empty by default);
`dyn_em/Makefile` and `phys/Makefile` add `module.o: private FCOPTIM := $(patsubst $(GPU_TARGET),
$(GPU_TARGET)$(REGCAP_*),$(FCOPTIM))` inside `ifneq ($(REGCAP_*),)`, so a100/v100/l40/portable emit no
override at all (`make -n -W` compile lines identical to the previous Makefiles for all four).
A cap applies to every kernel of the file. Setting any cap, even above the current count, changes the
code the backend emits (advance_w: 90 regs uncapped, 110 with cap 168), so only measured caps are used.

| file (object) | cap | hot kernels: regs (spill bytes), ms per 45-step nsys run | effect (1 H100, 2 runs each) |
| --- | ---: | --- | --- |
| `module_small_step_em.o` | 64 | advance_w 90 -> 64 (108) 436 -> 378; advance_mu_t 80 -> 64 226 -> 181; advance_uv 80 -> 59 217 -> 183; calc_coef_w 133 -> 64 (268) 160 -> 99 | ordinary -2.1% (80: -0.7%, 72: -0.8%, 56: -1.7%) |
| `module_advect_em.o` | 64 | advect_scalar 76 -> 64 282 -> 235; advect_w 86 -> 64 69 -> 54 | ordinary -0.8% (80: -0.5%, 72: -0.7%, 56: -1.0%, within spread of 64, more spill) |
| `module_big_step_utilities_em.o` | 128 | horizontal_pressure_gradient 145 -> 128 (0) 140 -> 92 | ordinary -0.7% (96/80/64: -0.5 to -0.7%, with spill) |
| `physics_mmm/bl_ysu.o` (YSU) | 80 | bl_ysu_gpu_staged 144 -> 80 (24) 322 -> 251; second kernel 96 -> 80 181 -> 157 | ordinary -0.9% (128: -0.2%, 96: -0.8%, 64: -0.7%) |
| `module_ra_rrtmg_lw.o` | 128 | main LW kernel 255 (180) -> 128 (2172) 651 -> 544 | radiation -2.5% (168: -1.7%, 96: +0.2%) |
| `module_ra_rrtmg_sw.o` | 64 | main SW kernel 88 -> 64 (72) 1055 -> 728; four 96-229-reg kernels slower | radiation -4.8% (168: -0.1%, 128: -0.6%, 96: -0.6%, 80: -0.9%) |

Combined, 1 H100, ocean em_les 500x500x60, dt 8 s, radt 5 min, 30 min, RRTMG LW 16384/16384, palindrome
(job 24685332):

| binary / `WRF_ACC_QUEUES` | ordinary step (runs) | radiation step | peak GPU MiB | wrfout md5 |
| --- | --- | --- | --- | --- |
| `e10236ed`, unset | 0.1967 0.1972 0.1969 0.1969 (0.1969) | 1.763 | 56155 | `ec18cd37fba6` |
| caps, unset | 0.1879 0.1882 0.1875 0.1878 (0.1879, -4.6%) | 1.636 (-7.2%) | 56157 | `ec18cd37fba6` |
| `e10236ed`, `=2` | 0.1922 0.1922 (0.1922) | 1.750 | 56279 | `ec18cd37fba6` |
| caps, `=2` | 0.1842 0.1841 (0.1842, -4.2%; -6.5% vs `e10236ed` unset) | 1.623 (-7.3%) | 56281 | `ec18cd37fba6` |

2 H100 + quilt server (job 24685333): `e10236ed` unset 0.1202 / 0.1207, caps unset 0.1163 / 0.1157 (-3.7%),
caps `=2` 0.1102; radiation 0.972 -> 0.912 s; wrfout md5 `2c3221686755` in all five.
Every one of the 24 single-file variants, the first combination and the 14 baseline runs gave wrfout md5 `ec18cd37fba6`: the caps
change register allocation only. Register/spill survey: compile each file with `-gpu=...,ptxinfo,maxregcount:N`
into a scratch directory (`/gscratch/fzhao/wrf_runs/regcap_h100/survey.slurm`). Thompson keeps its own cap 96
(all targets, unchanged).

### Phase 34: Noah-MP output map after a host column replay (2026-10-10)

The EC-Earth3 2030 6 km 30-day run (8 A100) aborted at day 28.86: a glacier column melted (status code 101), the GPU
driver recomputed that column on the host and `NoahmpGpuResidencyFinalize` deleted `NoahmpIO` from the device, but
`inputs_on_device` stayed `.true.`, so the output map `present(NoahmpIO) if(inputs_on_device)` in `NoahmpWRFmainMod.F90`
found no device copy. Carrier stage 13 ANDs the flag with `NoahmpGpuResident(NoahmpIO)` after `NoahmpDriverMain`; the
output map of that step runs on the host and the next step re-enters residency. Every production build since the
device output map (stage 04) carried the bug; the gate cases never produced a non-OK column. A test-only hook
(`NOAHMP_FORCE_REPLAY_STEP`, not installed) reproduced the abort and showed the replayed columns within 2.7e-5 relative
of the GPU result with all other columns bit identical.

### Phase 32: 64-bit quilt output on the compute ranks (2026-10-09/10)

The WUS 9 km 30-day run died writing its first restart (compute rank SIGSEGV). The phase 21 64-bit quilt change covered
the I/O server only; each compute rank still buffered its part of a frame with 32-bit sizes (`int_num_bytes_to_write`,
`int_local_output_cursor`, `INT_PACK_DATA`), and a 9 km restart is ~3.1 GB per rank on 4 GPUs. Phase 32 makes the
compute-rank frame size and cursor, the per-field store on the I/O server (`chunksize`, `sz`, `bigbufsize`, the C
`fld_bufsize`/`fld_curs`) and the gathered transfer counts 64-bit, and splits each transfer into MPI messages of at most
1 GiB (`collect_on_comm8`; a message size, not a limit). Remaining limit: one field on one compute patch < 2^31
elements. Tests: MPI unit test at 2.5 GiB on every path; the 12.4 GB restart is byte identical to the unquilted one and a
restart continuation is bitwise identical to the continuous run; all production gates byte identical, 1 km speed unchanged.
Two traps: `frame/Makefile` never recompiles `pack_utils.o` in an incremental build (`pack_utils.o :` has no
prerequisites; delete it); a PnetCDF restart read with `nocolons = .false.` fails to open the colon file name, so every
run namelist now sets `nocolons = .true.` ([README_Build_Run_Full.md §4f](README_Build_Run_Full.md#4f-pnetcdf-output-io_form--11-set-nocolons--true)).

### Phase 31: Noah-MP tiles with sea ice on the GPU (2026-10-09)

`NoahmpGpuCapable` refused the GPU path for any tile with one sea-ice column (`XICE >= XICE_THRESHOLD`), and that
rank ran all its land columns through the host Noah-MP loop while the other ranks waited in `MPI_Wait`. The WUS ERA5
domains reach 70 N (9 km) and 87 N (45 km), so one tile in each had sea ice (53 and 2281 columns): on 9 km the GPUs
were idle in 4 of 5 one-second samples. The rejection was not needed: `NoahmpBuildColumnList` skips sea-ice columns
exactly as the host loop does, the sea-ice writes (`ICE`, `SH2O`, `LAI`) stay in the host `NoahmpDriverPrepareOcean` on
both paths and reach the whole-tile output map through managed memory, and `NoahmpIO%ICE` is overwritten before any
physics read. Carrier stage 12 removes the two rejection lines. `seaice_noah` stays on the host (under 0.1% of the ice
rank's samples).

| mean s/step (production layout, A B B A) | before | after | change |
| --- | ---: | ---: | ---: |
| WUS 9 km, 4 A100 (1 h) | 2.237 | 0.450 | -79.9% |
| WUS 45 km, 2 A100 (6 h) | 0.560 | 0.310 | -44.7% |

Identity: no-sea-ice cases byte identical; repeats identical; `NOAHMP_GPU_FORCE_HOST=1` identical. On the ice tile the
land cells differ from the old host fallback by the host-vs-CUDA libm envelope (p99/p99.9), with a few outlier cells
(max LH 39.7 W/m2); a 1x4 decomposition, where those cells run on the GPU in the old binary too, showed the port equals
the old GPU result there (TSK/T2/TSLB/SH2O identical, HFX/LH <= 3.1e-5): the outliers were the host values.

### Phase 30: CLM lake model on the GPU (2026-10-09)

`phys/module_sf_lake.F` (`sf_lake_physics = 1`) had no OpenACC and added 32% to the 5 km coastal step (292 lake
points). Now one lake column per thread: `Lake()` keeps its interface and runs one `collapse(2)` kernel; the per-point
body moved unchanged into `LakePoint`; 19 routines `routine seq`. The module arrays `watsat/csol/tkmg/tkdry/tksatu`,
written per point (a race on the GPU), became per-column locals passed down; `dtime` is `declare create`; DATA became
PARAMETER; 6 array-section assignments became loops and 18 locals got constant bounds (115 device malloc sites removed);
error sites set device flags and the host replays the original messages. Lake state stays in the managed grid arrays.

| mean s/step, coastal 5 km 4 A100 (A B B A) | host lake | GPU lake | change |
| --- | ---: | ---: | ---: |
| lake on | 0.08658 | 0.06574 | -24.1% |
| lake off | 0.06578 | 0.06573 | -0.1% (noise) |

Identity: lake off byte identical to `0493240f` in 8 cases (ocean, coast, coast with the lake inputs, cu=16/6/1, Thompson,
Noah LSM) plus 2 repeats; lake-on repeat identical; lake on
vs host lake: lake state, T2, Q2, HFX, LH, TSK and the atmosphere identical, TH2 (diagnostic, device `powf`) 1 ULP at
one lake point in 4 of 16 frames. Lake-on runs need inputs made by real.exe with `sf_lake_physics = 1`.

### Phase 28: New Tiedtke cumulus on the GPU (2026-10-08)

New Tiedtke (`cu_physics = 16`; scheme in the `phys/physics_mmm` submodule, carried as
`diagnostics/patch_history/phase28_ntiedtke/cu_ntiedtke_physics_mmm.patch`) ran on the CPU side of the GPU build. The port runs one column
per GPU thread: 26 routines `routine seq` (28 after optimization), horizontal loops removed, bodies unchanged, slot-first
persistent scratch pool (176 arrays, about 22.5 KB per column), module constants on the device, 8 async kernels per batch
and one wait, zero device malloc. A host harness found no result-changing row coupling (0 columns in 24 case-steps), so no
row reduction is needed. Coupling: the driver RTHFTEN/RQVFTEN loop, the `phy_prep_part2` RTHFTEN decoupling and
`use_theta_m` loops and the `pratec` copies on the device; `t2_batch` enabled for New Tiedtke. Optimization (byte identical):
`cutypen` departure-level loop exits early and re-zeroes only written levels; downdraft/flux parts return early for
non-convecting columns; driver gathers and run tails level-parallel; the dead host zeroing of two 3-D arrays in the cumulus
driver removed (all schemes; KF-Eta -1.4%).

**NVHPC 25.9 device-code bug (lost store).** In `routine seq` code, a store to an array element, a call that reads that
element by reference, and a second store to it in one basic block: at -O2 the first store is lost, so the callee reads the
old value (host code correct; not FMA or FTZ; -O1 avoids it). In New Tiedtke `cuadjtqn` the second `foeewm(pt(jl,kk))`
after `pt(jl,kk)` was updated got the old temperature; the first port passed the dry gates but fired far more than the
host scheme on moist inputs (611 vs 0 columns). Fix: the five foe* functions take their argument by VALUE (arithmetic
unchanged). Phase 29 (`diagnostics/phase29_byref_audit_20261008/`) characterised the bug and scanned all device code in
production (source, IR, PTX): 0 triggering sites; Thompson, Tiedtke, KF-Eta and BMJ not affected (VALUE variants byte
identical). The phase 29 scanner on every New Tiedtke optimization variant: 0 candidates.

| mean s/step | New Tiedtke on the CPU side | ported | change |
| --- | ---: | ---: | ---: |
| 5 km 4 A100 ocean (install A/B, job 7768378; A = `78e0a820`) | 0.3352 / 0.3335 | 0.0666 / 0.0661 | -80.2% |
| 5 km 4 A100 wet coast (track, jobs 7765531 / 7766556) | 0.6696 | 0.0707 | -89.4% |
| 1 km 8 A100 ocean (track, jobs 7765532 / 7766557) | 2.1626 | 0.2128 | -90.2% |

New Tiedtke still costs +3.1 ms (5 km) / +13.3 ms (1 km) per step over `cu_physics = 0`. Identity: on the dry production
inputs the port is byte identical to the CPU-side scheme; with moist and wet test inputs it fires, repeats byte identical
and differs from the CPU-side scheme in ULP (RAINCV>0 column counts within 12 of 25-60k; the port source replayed on
the host equals the original in 0 differing columns); gated GPU vs GPU.

### Phase 27: Tiedtke cumulus on the GPU (2026-10-08)

Tiedtke (`cu_physics = 6`) ran on the CPU side of the GPU build (0 OpenACC lines in `phys/module_cu_tiedtke.F`).
The port runs one column per GPU thread: 20 routines `routine seq`, horizontal loops removed, bodies unchanged,
slot-first persistent scratch pool (123 arrays, about 15 KB per column), one batch per tile with async kernels and one
wait, zero device malloc. The one result-changing row coupling of the IFS-style code (`cumastr_new`: the second ascent
runs for every column of a j-row if any column convects) is reproduced by a row `any(ldcum)` reduction between
kernels. Profiling the residual cost gave three coupling fixes: the `phy_prep_part2` RQVFTEN decoupling loop (a host
loop that dragged RQVFTEN to the CPU; KF-Eta and Tiedtke) on the device, the cumulus driver's `akpbl` loop (all
schemes) and Tiedtke `pratec` copies on the device, and the phase 23 RK-stage batch (`t2_batch`) enabled for KF-Eta and
Tiedtke (audit `diagnostics/phase27_tiedtke_20261007/tracks/TK_F1F3/AUDIT.md`).

| mean s/step | Tiedtke on the CPU side (`87a91a8f`) | ported | change |
| --- | ---: | ---: | ---: |
| 5 km 4 A100 ocean (install A/B, job 7762845) | 0.2155 / 0.2216 | 0.0699 / 0.0702 | -67.9% |
| 1 km 8 A100 ocean (track, jobs 7755819 / 7757851) | 1.2245 | 0.2159 | -82.4% |
| KF-Eta 5 km 4 A100 ocean (track, 7757855; A = KF-Eta path of `87a91a8f`) | 0.0753 | 0.0693 | -8.0% |

Tiedtke still costs +6.3 ms (5 km) / +16.6 ms (1 km) per step over `cu_physics = 0`. Identity: on the production
(dry) inputs the port is byte identical to the CPU-side scheme; with moist and supersaturated test inputs Tiedtke fires,
the port repeats byte identical and differs from the CPU-side scheme through device vs host `exp`/`log`/`tan` and FMA
(port and CPU-side scheme replayed on the host without FMA differ in 0 columns); gated GPU vs GPU as in phase 26.

### Phase 26: Thompson microphysics on the GPU (2026-10-07)

Thompson (`mp_physics = 8`) ran on the CPU side of the GPU build (0 OpenACC lines in `phys/module_mp_thompson.F`).
`mp_gt_driver` now runs one device kernel over columns (batches of 32768) calling `mp_thompson`, `calc_effectRad`
and 11 helpers as `routine seq`, with a slot-first persistent scratch pool (193 column arrays), the lookup tables and
constants `declare create` + one `update device`, device I/O removed and zero device malloc. Arithmetic is unchanged
(pure renaming, checked by `tracks/THOMPSON/tools/subst_check.py`). Aerosol-aware (`mp_physics = 28`), hail-aware
(`38`) and `do_radar_ref = 1` history steps keep the host loop (`diagnostics/phase26_thompson_mp_20261007/`).

| mean s/step | Thompson on the CPU side (`0db34dbe`) | ported | change |
| --- | ---: | ---: | ---: |
| 5 km 4 A100 ocean (install A/B, job 7755186) | 0.8139 / 0.8560 | 0.0767 / 0.0767 | -90.8% |
| 5 km 4 A100 coast, wet inputs (track, 7752216) | 1.3501 / 1.4141 | 0.0768 / 0.0771 | -94.4% |
| 1 km 8 A100 ocean (track, 7752217) | 5.4407 / 5.3649 | 0.2845 / 0.2838 | -94.8% |

WSM6 on the same 5 km ocean case: 0.0632. Identity: production inputs are dry and Thompson returns early in every
column; there the port is byte identical to the CPU-side scheme. Supersaturated test inputs
(`tracks/THOMPSON/wet/`) activate every species; the port repeats byte identical and differs from the CPU-side scheme
by 1 ULP and more (device vs host `exp`/`log`/`**`, FMA), gated GPU vs GPU (user 2026-10-07).

### Phase 25: Noah LSM host loops (2026-10-07)

Noah LSM (`sf_surface_physics = 2`) was ported in August but never tuned in the real cases. The profile
(`diagnostics/phase25_noahlsm_opt_20261006/tracks/P0_profile/RESULT.md`) showed that the column kernel's own compute
is small (0.125 ms per call on the busiest 5 km rank, 0.689 ms at 1 km); the cost was four host loops on managed
arrays before the kernel and the GPU page faults they caused (141 per launch at 5 km, 222 at 1 km), plus the host
`seaice_noah` loop after it. Track H_host moved the IRR_CHAN and glacier scans into one device reduction, the
`SLDPTH=DZS` copy onto the CPU-fallback path only, the RA loop onto the GPU, and skips `seaice_noah` when a tile has
no sea ice (also on the Noah-MP path). Faults per launch fell to 5 / 0; output byte identical, restart included.
Kernel-level changes (registers, stack) were measured to be below A/B noise and not made (`tracks/K_kernel/RESULT.md`).

| mean s/step (A C C A) | `a51ed82d` | `0db34dbe` | change |
| --- | ---: | ---: | ---: |
| Noah LSM 5 km 4 A100 coastal / ocean | 0.0654 / 0.0636 | 0.0618 / 0.0612 | -5.5% / -3.8% |
| Noah LSM 1 km 8 A100 coastal | 0.2016 | 0.1951 | -3.2% |
| production Noah-MP 1 km 8 A100 ocean / coastal | 0.2006 / 0.2080 | 0.1995 / 0.2070 | -0.6% / -0.5% |

### Phase 24: KF-Eta and BMJ cumulus on the GPU (2026-10-06/07)

KF-Eta (`cu_physics = 1`) and BMJ (`cu_physics = 2`) ran on the CPU side of the GPU build (0 OpenACC lines).
Each is now one column kernel (`collapse(2)` over i,j calling `routine seq` column code) with a slot-first
persistent scratch pool, lookup tables on the device, no device I/O (KF fatal errors become a device error code
checked on the host), and zero device malloc. The cumulus decoupling loops in `phy_prep_part2` and `set_tend`
(RQVFTEN for KF) moved to the GPU too (`diagnostics/phase24_convection_scheme_20261006/`, `tracks/*/RESULT.md`).

| 5 km ocean, 4 A100, mean s/step | CPU-side scheme (`46b9c755`) | scheme ported | + decoupling loops (installed) |
| --- | ---: | ---: | ---: |
| KF-Eta | 0.468 | 0.113 | 0.076 |
| BMJ | 0.438 | 0.097 | 0.070 |

Cumulus off: 0.0646. Identity: with the production inputs neither scheme fires (QVAPOR in every production
`wrfinput_d01` is at most 6e-6 kg/kg), and the ports are byte identical to the CPU-side schemes there. With synthetic moist inputs
(`tracks/KFETA/moist/`) the GPU schemes differ from the CPU ones by more than 1 ULP; column harnesses show the
CPU code differs from itself by the same amount under FMA, vectorization or a 1-ULP temperature change, and
device vs host `exp`/`**` alone does too. The user accepted GPU-vs-GPU gating for convective columns
(2026-10-06): repeat byte identity, and the decoupling-loop change byte identical to the single-scheme ports with
the schemes firing.

### Phase 23: sync reduction (2026-10-04)

Four byte-identical changes, developed as separate tracks on `d87a3cd0` and combined
(`diagnostics/phase23_sync_reduction_20261004/`, `tracks/*/RESULT.md`):

| track | change | 1 km 8 A100 ocean, alone |
|---|---|---:|
| T1 WSM6 | all 48 WSM6 kernels on `async(1)` with one wait; work arrays in persistent scratch (371 -> 1 sync/step) | -1.97% |
| T2 dynamics | one async batch per RK stage, async advection, gated exit waits, present-only data regions removed, `zero_tend2d` on the GPU (1164 -> 677 syncs/step) | -5.05% |
| T3 surface driver | `q_ref2m` zeroed on the host only for CLM; `zero_tend2d` on the GPU (same code as T2) | -3.67% |
| T4 RRTMG SW | McICA writes straight into the optics pool, fewer zero-fills, tiled staging; solver untouched (radiation step 1.551 -> 1.404 s) | -1.37% |

About 6.5 ms of T2 and T3 is the shared `zero_tend2d` fix (a host loop that moved `mu_tend`/`mu_save`/`mu_tendf`
to the host and back every RK substep). Combined binary `80ff9c9d` vs `d87a3cd0`, ocean / coastal (record
`tracks/C_combined/RESULT.md`):

| case | `d87a3cd0` | combined | change | vs CPU |
| --- | ---: | ---: | ---: | ---: |
| 1 km 8 A100 ocean | 0.21799 | 0.20061 | -7.97% | 1.98x |
| 1 km 8 A100 coast | 0.22531 | 0.20813 | -7.63% | 1.97x |
| 1 km 4 A100 ocean / coast | 0.3871 / 0.4006 | 0.3655 / 0.3784 | -5.6% | 1.09x |
| 2.5 km 4 A100 ocean / coast | 0.1416 / 0.1462 | 0.1302 / 0.1352 | -8.0% / -7.6% | 3.32x / 3.24x |
| 5 km 4 A100 ocean / coast | 0.0722 / 0.0758 | 0.0641 / 0.0666 | -11.2% / -12.1% | 3.34x / 3.22x |

Gates of the installed `46b9c755` against `806196dd`: 5 km ocean, coastal, glacier and Noah LSM byte identical
(7713164); 1 km 8 A100 with history at 20 min byte identical (7713165); ocean 7-day 43/43 (7714793); coastal 7-day
37/37 (7713167). Note: the standard 1 km A/B writes history hourly, so its 20-minute wrfout holds only t=0; a 1 km
identity check needs `history_interval = 20`.

### Phase 22: the coastal (land) case (2026-10-04)

Phase 22 cut the GPU land penalty from +56..80% to +3.5..5.4% (5 km coastal 7-day byte identical to the tested
build, job 7711659). Timings on the byte-identical tested build d87a3cd0, jobs 7706144-7706147:

| coastal case | before (cdec3cf4) | `806196dd` | GPU vs CPU (WRF 4.8.0 ifort) |
|---|---:|---:|---|
| 5 km, 4 A100 vs 1 CPU node | 0.1127 s | 0.0759 s | 1.90x -> **2.83x** |
| 2.5 km, 4 A100 vs 2 CPU nodes | 0.2381 s | 0.1465 s | 1.84x -> **2.99x** |
| 1 km, 4 A100 vs 8 CPU nodes | 0.6969 s | 0.4003 s | 0.59x -> **1.03x** |
| 1 km, 8 A100 vs 8 CPU nodes | 0.3905 s | 0.2253 s | 1.05x -> **1.82x** |

### GPU sizing measurements

The data behind [README_Choosing_GPUs.md](README_Choosing_GPUs.md). Step times below are
from `b526870f` (2026-10-02; production `46b9c755` is 5.5-11% faster; its memory use was not re-measured).

**Measured on A100 40 GB** (Derecho, 4 per node), 60 levels, radiation on, whole-step mean. Memory is
the peak `nvidia-smi memory.used` per GPU. 1–2 GPU rows are the phase-19 scaling runs (jobs
7624132/7624133); 4–8 GPU rows are the then-production `b526870f` (2026-10-02): step times from the A/B jobs
7689046/7689047, peak memory (largest GPU of the node, MiB/1000) from jobs 7690976/7690977. Rows marked *estimate*
were not run.

| grid (x × y × 60) | columns | GPUs | columns per GPU | peak memory per GPU | mean step | note |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 5 km, 250 × 250 | 62,000 | 1 | 62,000 | 21.6 GB | 0.224 s | fits easily |
| | | 2 | 31,000 | 19.5 GB | 0.134 s | |
| | | 4 | 15,500 | 17.7 GB | 0.0726 s | fastest, but only ~75% efficient: too few columns per GPU |
| 2.5 km, 500 × 500 | 249,000 | 1 | 249,000 | 34.5 GB | 0.816 s | fits, near the 40 GB limit |
| | | 2 | 124,500 | 35.0 GB | 0.342 s | |
| | | 4 | 62,250 | 22.1 GB | 0.142 s | recommended |
| 1 km, 1000 × 1000 | 998,000 | 4 | 249,500 | 32.7 GB | 0.387 s | fits (1 node) |
| | | 8 (2 nodes) | 124,750 | 27.2 GB | 0.218 s | recommended; 1.77x from 4 GPUs |
| | | 1 or 2 | 998,000 / 499,000 | > 40 GB *estimate* | – | does not fit a 40 GB A100 |

**Recommendation by GPU type** (A100 from the table above; V100 and H100 are *estimates*, not run on
this case):

| grid | columns (60-level equivalent) | A100 40 GB: fits on / recommended | V100 32 GB *estimate*: fits on / recommended | H100 80 GB *estimate*: fits on / recommended |
| --- | ---: | --- | --- | --- |
| 5 km, 250 × 250 × 60 | 62,000 | 1 / 2–4 | 1 / 4 | 1 / 1–2 |
| 2.5 km, 500 × 500 × 60 | 249,000 | 1 / 4 | 2 / 4 | 1 / 2 |
| 1 km, 1000 × 1000 × 60 | 998,000 | 4 / 8 (2 nodes) | 8 / 8–16 | 2 / 4 (1 node) |
| 1500 × 1200 × 50 | 1,500,000 | 6 / 8 (2 nodes, ~29–30 GB per GPU) | 12 / 16 | 3 / 4 (1 node) |

How to read it:
* **Memory.** Measured on A100, peak memory per GPU is about **16 GB + 0.075 GB per 1,000 columns**
  (60 levels; 15,500 columns -> 17.1 GB, 249,000 -> 32–34.5 GB). Keeping below ~85% of the card gives a
  limit of about **250,000 columns per 40 GB A100** (measured), **~150,000 per 32 GB V100** and
  **~650,000 per 80 GB A100/H100** (*estimates*). Scale the column count by `levels / 60` for other
  vertical grids. Beyond the limit the managed-memory build does not fail cleanly: it pages to host
  memory and runs many times slower — check the `nvidia-smi` peak in the job log first.
* `memory.used` is an **upper bound**: the NVHPC runtime pool keeps freed memory
  (`NVCOMPILER_ACC_POOL_THRESHOLD=100`), so it grows toward the available memory (2.5 km reads ~35 GB on
  1 and on 2 GPUs). A small grid still uses ~16 GB (CUDA context, lookup tables, pool).
* **Speed on A100:** aim for roughly **60,000–250,000 columns per GPU**. Below ~30,000 per GPU, extra
  GPUs add little (5 km: 1 -> 4 GPUs is about 3.0x). Across 2 nodes, 1 km scales 1.79x from 4 to 8 GPUs with
  Cray MPICH (halos over Slingshot); with Open MPI it was 1.51x because its halos between nodes go over TCP
  ([README_Build_Run_Full.md §1](README_Build_Run_Full.md#1-environment)).
* **V100 (*estimate*):** about 1.7–1.8x slower per GPU than A100 (HBM2 900 vs 1,555 GB/s; an earlier
  LES comparison put 10 V100 at 5–6 A100). Aim for ~40,000–150,000 columns per GPU; one 8-way Casper
  V100 node (8 x 32 GB) holds the 1 km grid at ~125,000 columns per GPU. Build with `-gpu=cc70` and
  CUDA 12.9 (CUDA 13 dropped Volta; [README_Build_Run_Full.md](README_Build_Run_Full.md#1-environment)).
* **H100 (*estimate*):** about 1.5–2x faster per GPU than A100 (HBM3 ~3.35 TB/s on SXM; less on PCIe),
  but the fixed per-step cost (~42 ms of launches and syncs at 5 km) does not shrink, so an H100 needs
  more columns per GPU to pay: aim for ~150,000–650,000. Needs a `cc90` build, and
  `NVCOMPILER_ACC_POOL_THRESHOLD` must be re-measured (it is a share of device memory).
* These rows are the all-ocean case. On the half-land coastal case the GPU step is 3.5–5.4% longer (phase 22);
  the memory cost of land was not measured.

### Run scripts in detail

One environment file per machine and one GPU binder per machine and GPU type. Source the environment file
before `./configure`, `./compile` and every run; launch `wrf.exe` through the binder.

| file | machine, GPU | what it does |
| --- | --- | --- |
| `run/environment_derecho.sh` | Derecho, A100 40 GB | Loads `ncarenv/25.10 nvhpc/25.9 cuda/12.9.0 cray-mpich/8.1.32 netcdf/4.9.3 parallel-netcdf/1.14.1` (Open MPI 5.0.9 instead with `WRF_MPI=openmpi`), sets `MPICH_GPU_SUPPORT_ENABLED=1`, `WRF_GPU_ARCH=a100`, the PnetCDF/netCDF build switches and library paths, `NVCOMPILER_ACC_POOL_THRESHOLD=100`, `ulimit -s unlimited`; defines `wrf_mpiexec` and `wrf_quilt_setup`. Same content as `real_case_multires_derecho_build/environment.sh`. |
| `run/environment_casper.sh` | Casper, V100 / A100 / L40 / H100 | Loads `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3 parallel-netcdf/1.14.1`; takes `WRF_GPU_ARCH` from the caller (`v100` default, `a100`, `l40`, `h100`); same build switches and run-time settings; defines `wrf_mpiexec` (Open MPI) and `wrf_quilt_setup` (one I/O server on one node, quilting off on several nodes). |
| `run/gpu_bind_a100_derecho.sh` | Derecho, A100 | Gives each MPI rank one GPU. |
| `run/gpu_bind_v100_casper.sh`, `run/gpu_bind_a100_casper.sh`, `run/gpu_bind_l40_casper.sh`, `run/gpu_bind_h100_casper.sh` | Casper, one per GPU type | Same binder, for that GPU type. |
| `run/environment_medbow.sh` | MedicineBow (UWyo ARCC), H100 / L40S / A30 / RTX A6000 / RTX PRO 6000 Blackwell / T4 | Sources `/project/cowy-3exascend/library/env.sh` (`nvhpc-sdk/25.7` + HPC-X Open MPI 4.1.7, CUDA 12.9; netCDF 4.9.3 / PnetCDF 1.14.1 / HDF5 built with them); takes `WRF_GPU_ARCH` from the caller (`h100` default, `l40`, `a30`, `a6000`, `r6000`, `t4`) and sets `WRF_GPU_TP=znver4` on the AMD hosts (not `t4`); `h100` also sets the RRTMG LW batch caps 16384/16384. `wrf_mpiexec` runs `mpirun --bind-to none` (`WRF_BIND=core` pins). |
| `run/gpu_bind_h100_medbow.sh`, `run/gpu_bind_l40_medbow.sh`, `run/gpu_bind_a30_medbow.sh`, `run/gpu_bind_a6000_medbow.sh`, `run/gpu_bind_r6000_medbow.sh`, `run/gpu_bind_t4_medbow.sh` | MedicineBow, one per GPU type | Same binder (Open MPI only), checking for that GPU model; GPUs from Slurm's `CUDA_VISIBLE_DEVICES`. |
| `run/environment_squaretop.sh` | SquareTop (aarch64), GB10 / GH200 | Sources `/project/uwyo-0008/software/library/nvhpc-26.5_hpcx-ompi5/env.sh` (`nvhpc-sdk/26.5`, `nvhpc-hpcx-cuda13-openmpi5/26.5`, hdf5/netCDF/PnetCDF built with them) and puts a tcsh on `PATH` (no `/bin/csh` on the cluster); takes `WRF_GPU_ARCH` from the caller (`gb10` default, `gh200`); same build switches and run-time settings as MedicineBow; defines `wrf_mpiexec` (HPC-X Open MPI 5, `--bind-to none`) and `wrf_quilt_setup`. |
| `run/gpu_bind_gb10_squaretop.sh`, `run/gpu_bind_gh200_squaretop.sh` | SquareTop, one per GPU type | Same binder (Open MPI only), checking for GB10 or GH200. GB10: one GPU per node, so `WRF_NGPU=1` and N GPUs = N nodes. GH200: the login node. |

**Binders.** Every binder works on one node or several. On each node, local compute rank r of
`WRF_NGPU` (GPUs per node) gets GPU r of that node; when a node runs `WRF_NGPU`+1 ranks, the last one is
the quilt (I/O) server and shares GPU 0. Under Cray MPICH the GPU list comes from the node's own
`nvidia-smi` (PALS passes the launch node's `CUDA_VISIBLE_DEVICES` to every node); under Open MPI it is
the job's PBS `CUDA_VISIBLE_DEVICES` when those GPUs exist on the node (Casper shares 8-GPU nodes between
jobs). A binder stops with an error when the node's GPU is not its type, or the rank or GPU count does
not fit.

Tested 2026-10-02: binders on 2 Derecho nodes (10 ranks, 8 distinct A100 + one I/O rank per node on GPU 0, job 7691769) and on a shared Casper V100 node (4 distinct GPUs from the job's PBS set, job 6122902); Casper V100 build with `environment_casper.sh` and plain `./configure` plus a 5 km run on 4 V100 through `gpu_bind_v100_casper.sh` (SUCCESS, 30 steps, jobs 6122957/6122963). Derecho build with `environment_derecho.sh` and plain `./configure` (+ GTL line), wrf.exe `d181dfdd` (job 7692360), run through `gpu_bind_a100_derecho.sh` next to production `b526870f`: 5 km on 4 A100 (1 node, 20 min) and 1 km on 8 A100 (2 nodes, 2 I/O servers, 5 min), wrfout byte identical in both (job 7692361). L40, H100 and multi-node Casper runs have not been run.

Tested 2026-10-22 on MedicineBow: the A30, RTX A6000, RTX PRO 6000 Blackwell and T4 binders on 2 GPUs + a quilt rank
(compute ranks on distinct GPUs, the quilt rank on GPU 0, a binder for another GPU model refused); L40S and H100 not yet
(`jobs/medbow/check_gpu_binders.sh`).

## Building for AMD GPUs (NOT TESTED)

**Status: this has never been built, run or validated.** Every measurement in this repository is on NVIDIA GPUs
(V100, A100, L40, H100, A30). The OpenACC directives are standard, so an AMD build should need build-system and
small source changes, not a new port, but nothing below has been tried. Treat it as a starting point.

Compiler: HPE Cray CCE (`ftn -hacc`) is the most mature Fortran OpenACC compiler for AMD GPUs (MI250X `gfx90a`,
MI300A `gfx942`). GCC (`-fopenacc -foffload=amdgcn-amdhsa`) also supports OpenACC on AMD but has seen less use on
codes of this size. MI300A is the most promising target, because its CPU and GPU share one physical memory and this
port depends on managed (unified) memory.

Example build on a Cray EX system with MI250X (module names as on OLCF Frontier; adjust to your site):

```bash
module load PrgEnv-cray craype-accel-amd-gfx90a rocm cray-mpich cray-netcdf cray-parallel-netcdf
export HSA_XNACK=1                      # unified memory with page migration (needed for managed-memory code)
export MPICH_GPU_SUPPORT_ENABLED=1      # GPU-aware Cray MPICH
./configure                             # pick a Cray CCE (ftn/cc) dmpar option, then edit configure.wrf:
#   ARCH_LOCAL    += -DWRF_OPENACC
#   FCOPTIM        = -O2 -hacc                       (replaces the NVHPC -acc=gpu -gpu=... -Minfo=accel -tp=...)
#   CFLAGS_LOCAL  += -DWRF_OPENACC
#   LDFLAGS_LOCAL  = -L${CRAY_MPICH_ROOTDIR}/gtl/lib -lmpi_gtl_hsa     (GPU transport layer for HIP/HSA)
./compile -j 1 em_real > compile.log 2>&1
```

The NVHPC-only pieces and what to change (CUDA -> AMD):

| where | NVIDIA version | AMD change |
| --- | --- | --- |
| `arch/configure.defaults`, NVHPC OpenACC block | `-acc=gpu -gpu=cuda12.9,ccXX,mem:managed`, `-Minfo=accel`, `-tp=...`, `-Mfree/-Mfixed`, `-byteswapio` | Cray CCE: `-hacc`, `-f free`/`-f fixed`, `-h byteswapio`; GCC: `-fopenacc -foffload=amdgcn-amdhsa -foffload-options=-march=gfx90a` (or `gfx942`), `-ffree-form`/`-ffixed-form`, `-fconvert=big-endian`. There is no `mem:managed` flag: unified memory comes from `HSA_XNACK=1` (MI250X) or the shared memory of MI300A. |
| `main/module_wrf_top.F` lines 187, 275, 285, 295 | `acc_init`, `acc_get_num_devices`, `acc_set_device_num` with `acc_device_nvidia` | use `acc_device_radeon` (or `acc_device_default`). |
| `main/module_wrf_top.F` line 244 | `acc_set_cuda_stream(1, acc_get_cuda_stream(acc_async_sync))` puts async queue 1 and the synchronous queue on one CUDA stream, which the asynchronous dynamics relies on for ordering | CUDA-only call: remove it for AMD, then test whether the compiler orders the synchronous queue after queue 1 (the phase 18 SER stream-merge unit test reproduces the race). If it does not, the asynchronous code is not safe on AMD as written. |
| `share/module_bc.F` `accq_init` | `acc_get_cuda_stream` | used only when `WRF_ACC_QUEUES` > 1: remove the check and leave `WRF_ACC_QUEUES` unset. |
| `phys/Makefile` line 617 (Thompson) | per-file `-acc=gpu $(GPU_TARGET),maxregcount:96 -Minfo=accel` | replace with the AMD `FCOPTIM`. `dyn_em/Makefile` `-Mstack_arrays` is off unless `WRF_STACK_ARRAYS=1`; the `REGCAP_*` caps are empty outside `WRF_GPU_ARCH=h100`. |
| `run/environment_*.sh` | `NVCOMPILER_ACC_POOL_THRESHOLD` and other `NVCOMPILER_*` variables | NVHPC-only; they do nothing under CCE or GCC. Device allocation cost must be re-measured. |
| `run/gpu_bind_*.sh` | `nvidia-smi`, `CUDA_VISIBLE_DEVICES` | write an AMD binder with `rocm-smi` and `ROCR_VISIBLE_DEVICES` (one GPU per rank). |

Verification: the byte-identity references in this repository come from NVHPC builds, so an AMD build cannot be
expected to reproduce them (different FMA contraction and math library). Gate it with the per-call oracle against
the CPU code and with the 7-day comparison against pristine WRF on CPUs (see the acceptance rule below).

## Acceptance rule (from 2026-09-27)

A change may differ from the build before it by **at most
1 ULP at first order** — the same inputs through one call, every output the call hands back to
WRF — plus same-binary repeat identity and a 7-day PASS against the CPU reference. "Identical with
FMA contraction off" plus a 7-day PASS is not enough: two such candidates (below) failed the
per-call test by thousands of ULP.

Exceptions gated GPU-vs-GPU by user decision (the first-order difference against the host is proven to be device
vs host libm + FMA only): Noah-MP (2026-09-29), Thompson, the cumulus schemes (phases 24, 27, 28), and MYJ and MYNN
(phase 44, 2026-10-20; see "Phase 44" above).

**Before porting anything else, read `project_docs/reviews/UNIVERSAL_PORT_GATE.md`.** The per-call
1-ULP test is measured with a double-call oracle (same inputs, one call, every output the call returns
to WRF).

## Noah-MP and MMM physics sources

`phys/noahmp` and `phys/physics_mmm` are ordinary directories of this repository and hold the GPU versions of Noah-MP,
WSM6, YSU, the revised MM5 surface layer and New Tiedtke. There is no patch step: a clone builds as it is. Each
directory is the upstream commit below (the one WRF v4.8.1 pins) plus the GPU changes; every file not counted in the
last column is unchanged from upstream.

| directory | upstream | commit | GPU changes |
| --- | --- | --- | --- |
| `phys/physics_mmm` | [NCAR/MMM-physics](https://github.com/NCAR/MMM-physics) | `d524bc9b` | 5 changed files: `sf_sfclayrev.F90`, `mp_wsm6.F90`, `mp_wsm6_effectRad.F90`, `cu_ntiedtke.F90`, `bl_ysu.F90` |
| `phys/noahmp` | [NCAR/noahmp](https://github.com/NCAR/noahmp) | `e7b26ca4` | 5 changed, 161 new files (incl. urban, glacier, sea-ice columns and the WRF-Hydro exchange) |

`phys/MYNN-EDMF`, `phys/MYNN-SFC`, `phys/TEMPO` and `phys/GFL` are unchanged upstream code and remain git submodules.
`phys/fire_behavior` is also a submodule; on branch `phase61_integration` it points to the fork
[fzhao70/fire_behavior](https://github.com/fzhao70/fire_behavior), branch `wrf-gpu` (`605c993d`): upstream `f456cd5f`
plus the CFBM GPU port (phase 60: 12 changed files, 2 new files, `share/mpi_dev_mod.F90` and `io/fire_output_d_mod.F90`).

| directory | upstream | commit |
| --- | --- | --- |
| `phys/MYNN-EDMF` | [NCAR/MYNN-EDMF](https://github.com/NCAR/MYNN-EDMF) | `8f8e8b59` |
| `phys/MYNN-SFC` | [NCAR/MYNN-SFC](https://github.com/NCAR/MYNN-SFC) | `b66187f5` |
| `phys/TEMPO` | [NCAR/TEMPO](https://github.com/NCAR/TEMPO) | `881614f6` |
| `phys/GFL` | [NOAA-GSL/GFL](https://github.com/NOAA-GSL/GFL) | `873b4146` |
| `phys/fire_behavior` | [fzhao70/fire_behavior](https://github.com/fzhao70/fire_behavior) (fork of [NCAR/fire_behavior](https://github.com/NCAR/fire_behavior)) | `605c993d` = `f456cd5f` + CFBM GPU port |

How `phys/noahmp` and `phys/physics_mmm` got here: the next section.

## Submodule patch chain

`phys/noahmp` and `phys/physics_mmm` started from the upstream commits `5da0b241` and `550b5b49` and were git
submodules pinned at those commits until 2026-11-25.

Until 2026-10-21 the GPU changes were carried as a chain of 26 steps applied in order: 11 patches on 5 `physics_mmm`
files (named after the phase that made them, e.g. `phase7_wsm6_physics_mmm.patch`, `phase20_whole_fix/`,
`phase23_sync_reduction/`, `ysu_gpu_port/` + `ysu_gpu_workspace/` + `ysu_pool_slot_first/` + `ysu_staged_phase19/`),
and for Noah-MP a carrier script (CRLF fix, the profiler patch from `diagnostics/noahmp_baseline/carrier/`, the 161-file
port) followed by stages `01`-`15`. That chain was verified 2026-10-09 to give sources byte identical to the production
build (record `diagnostics/phase31_seaice_20261009/install/PATCH_CHAIN.md`).

On 2026-10-21 the chain was collapsed into one patch per file (`patches/<scheme>/`), each a single `git diff` from the
pinned commit to the end state of the old chain, applied with `git apply` by `patches/apply_patches.sh`. Applied to
fresh submodules, the new patches give a `phys/` tree byte identical to the old chain's (all 171 files; the 55 Noah-MP
sources also match the old `SHA256SUMS.txt`). The old chain, with each step's README describing what it changed, is
kept in `diagnostics/patch_history/` (the same folder names as before under `patches/`); the reference-only
`advf_inkernel_flux/`, `rrtmg_lw_column_port/` and `rrtmg_sw_column_port/` (already in the committed `dyn_em/` and
`phys/` files) moved there too.

On 2026-11-25 the two submodules became ordinary directories of this repository with the GPU changes committed in
them, and `patches/` was removed: no patch step is left. The committed tree is the pinned upstream commit plus the six
patches of release `wrf-gpu-v4.8.0.1`: 254 files identical to upstream (same git blob), 171 files identical to that
release's `patches/SHA256SUMS.txt`. A `git diff` against the upstream commit gives the GPU changes of either directory.

With the merge of WRF v4.8.1 (2026-11-25) upstream's changes between the old and the new pins were applied to the two
directories as diffs: Noah-MP `5da0b241` -> `e7b26ca4`, MMM physics `550b5b49` -> `d524bc9b`. All upstream files equal
the new pins except the 5 + 5 files changed for the GPU, and the upstream fixes were repeated in the GPU clones of the
Noah-MP routines they touch.

## Noah-MP on the GPU (port finished 2026-10-01, production `7f5b7c88`)

The Noah-MP port is finished. Production `7f5b7c88` (B10 `65f32017` + Noah-MP carrier stages 07-09) carries
every stage. With default namelists its output is byte identical to `65f32017` on the 5 km water case and on land.
By decision (2026-09-30) nothing else in Noah-MP will be ported; anything outside the GPU envelope below keeps
running upstream host Noah-MP in the same binary.

**How it runs.** Each Noah-MP call goes through `NoahmpGpuCapable` (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90`),
once per call for each MPI rank's tile. If the tile and the namelist are inside the envelope, the whole tile runs on the
GPU: one thread per land column, generated `Gpu*Mod` clones of the Noah-MP source in SoA layout, and the
forcing, input, state and output maps on the device. Otherwise the whole tile runs the unchanged host Noah-MP loop,
so a configuration outside the envelope is slower but never wrong. `NOAHMP_GPU_FORCE_HOST=1` (environment)
forces the host path in any build; it is the in-binary reference for the gates. The port is committed in
`phys/noahmp`; the stages below are the steps it was built from, kept in `diagnostics/patch_history/noahmp_gpu_port/`.

**What runs where** (every WRF 4.8 namelist default is on the GPU):

| setting | on the GPU | host Noah-MP only |
| --- | --- | --- |
| `opt_runsrf` / `opt_runsub` | `opt_runsrf` 1-5, 7, 8 and `opt_runsub` 1-8 (3/3 default, 5 = MMF); `opt_infdv` 0-3 | `opt_runsrf = 6` (VIC; fp32 cancellation, see "Noah-MP runoff options on land") |
| `opt_rad` | 1, 2, 3 (default) | - |
| `opt_tksno` | 1 (default) - 5 | - |
| `opt_btr` | 1 (default) - 3 | - |
| `opt_inf` | 1 (default), 2 | - |
| `opt_stc` | 1 (default) - 3 | - |
| `opt_gla` | 1 (default), 2 (glacier columns themselves run on the host) | - |
| `opt_rsf` | 1 (default) - 4 | - |
| `opt_snf` | 1 (default) - 5 | - |
| `dveg` | 4 (default) | all others |
| `opt_crs`, `opt_sfc`, `opt_frz`, `opt_scf`, `opt_soil`, `opt_pedo` | 1 (default) | all others |
| `opt_alb`, `opt_tbot`, `opt_compact` | 2 (default) | all others (incl. SNICAR, `opt_alb = 3`) |
| crop, irrigation, tile drainage, wetland | off (default) | on |
| land use / soil | USGS, 4 soil + 3 snow layers | MODIS (`MODIFIED_IGBP_MODIS_NOAH`), 5 soil layers |
| tile content | land and water | any urban, glacier or sea-ice column, or `sf_urban_physics /= 0`, sends the whole tile to the host |
| other | `soiltstep = 0`, `noahmp_acc_dt = 0`, `noahmp_output = 1`, no WRF-Hydro, one OpenMP thread | otherwise |

**Port history.**

| stage | what moved to the GPU | measured |
| --- | --- | --- |
| port (2026-08/09) | Noah-MP column physics as one device kernel: AoS -> SoA for 784 fields, `NoahmpGpu*` module clones, residency | in-WRF cost 61.71 -> 2.07 us per column-step; 2.33x on the WRF step |
| 01 | forcing copies cut to the levels Noah-MP reads | input map -60%, step -21.5% (casper29) |
| 02 | input-map tile copies | step -3.8% |
| 03 | forcing map on the device | median step -18.7% |
| 04 (N16) | state and output maps on the device | -8.4 / -15.2 / -16.9% at 5 / 2.5 / 1 km |
| 05 (HRD) | zero-land tiles stop prefetching inputs to the host; input-map option loops on the device | -15.3 / -19.1% at 5 / 2.5 km |
| 06 (NMHOST) | capability scan, tile copies and `ACC_*` zeroing on the device | -5.5 / -4.3% at 5 / 2.5 km |
| 07 | runoff options 1, 2, 4, 5, 7, 8; VIC kept on the host; upstream STEPWTD restart fix | 48 h vs CPU within 1.26x of the chaos floor (VIC 2.27x) |
| 08 | `opt_rad` 1, 2 | 48 h: worst 1.38x (opt_rad 1), 1.47x with MMF |
| 09 | `opt_tksno`, `opt_btr`, `opt_inf`, `opt_stc`, `opt_gla`, `opt_rsf`, `opt_snf` (all values) | one step only (see future work) |

Stages 01-03 were measured on Casper (casper29) and 04-06 on Derecho 4 x A100. Detail and gates per stage:
`diagnostics/patch_history/noahmp_gpu_port/README.md`.

Phase-20 stage gates:

| step | change | gate | status |
| --- | --- | --- | --- |
| runoff options | Noah-MP `opt_runsrf` / `opt_runsub` 1, 2, 4, 5, 7, 8 (`opt_infdv` 0–3) on the GPU; before, only 3/3 was, everything else ran host Noah-MP. Carrier `diagnostics/patch_history/noahmp_gpu_port/07_runoff_options.patch` + `phys/Makefile` | water 5 km byte identical to production; 3/3 on land byte identical; 48 h vs CPU within 1.26x of the chaos floor | in production `7f5b7c88` |
| VIC excluded | `opt_runsrf = 6` stays on the CPU path: the upstream fp32 formula cancels ~1e6-fold, so the 1-ULP CUDA/host `powf` difference becomes a 10–100% runoff difference (README_Build_Run_Full.md §5a) | one step: 33% of the option's effect; 48 h UDROFF 2.27x floor | CPU only |
| STEPWTD | upstream fix: restarted MMF (`opt_runsub = 5`) runs divided by zero (`STEPWTD` set only on cold start) | restart runs complete | committed |
| opt_rad 1, 2 | canopy radiation `opt_rad` 1 and 2 on the GPU (the device branches already existed; only the capability check excluded them); carrier stage 08 | water byte identical; opt_rad 3 byte identical to stage 07; repeats byte identical; one-step GPU-vs-CPU at the opt_rad 3 level; 48 h vs CPU: all atmosphere/flux fields pass, worst soil/groundwater field 1.38x (opt_rad 1) and 1.47x (with MMF) the chaos floor | in production `7f5b7c88` |
| soil/snow options | `opt_tksno` 2–5, `opt_btr` 2–3, `opt_inf` 2, `opt_stc` 2–3, `opt_gla` 2, `opt_rsf` 2–4, `opt_snf` 2–5 on the GPU (the device branches, callees and inputs already existed; only the capability check excluded them); carrier stage 09, binary `d219e42b` | water byte identical to production; defaults byte identical to stage 08; 17/17 repeats byte identical; each value runs on the device at the default's one-step GPU-vs-host level (TSK 251–319 vs 251 ULP); **no 48 h test vs CPU** (see below) | in production `7f5b7c88` |

**Accuracy.** GPU Noah-MP is gated GPU-vs-GPU like every other module (byte identity to the previous GPU build,
repeat identity) and checked against pristine WRF 4.8.0 on CPUs over 48 h. It cannot be bit-identical to host
Noah-MP, because the host and CUDA fp32 math libraries differ by 1-3 ULP and the canopy energy solver amplifies
that (TSK ~250 ULP after one step); see "Noah-MP runoff options on land" below.

**Performance.** Land performance (all-land 5 km test case, dt 30 s, 48 h): 4 x A100 **1.71x** a 128-core CPU node
(0.118 vs 0.202 s mean step; on water 2.57x median). Noah-MP adds ~37 ms/step on 4 A100 for 62,001 land columns.
These numbers predate phase 22: on the all-ocean case Noah-MP is the zero-land path (stages 05-06); on the half-land
coastal case phase 22 (stage 11, no device malloc) brought the land penalty down to +3.5..5.4%. Stefan's
WRF 4.7.0som reference uses `opt_run = 5` and `opt_rad = 1`; both run on the GPU (his custom `opt_som` does not
exist in 4.8). Record: `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`.

**Future work.**
1. **48 h accuracy test for stage 09.** Stage 09 has passed only the one-step test. Before relying on any stage-09
   value in a science run, do the 48 h test the runoff and opt_rad options passed:
   - run GPU `g48_<opt><val>` on `cases/land5km_wet`, and its 1-ULP chaos floor `p48_<opt><val>` on
     `cases/land5km_wet_pert`;
   - run `infra/verify48.py` against the pristine WRF 4.8.0 CPU reference `verify48/cpu_<opt><val>`
     (17 CPU runs submitted 2026-09-30, `arms/opts_cpu_jobs.txt`);
   - limit `err <= 1.10 x max(base, floor)` (handoff `SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md` section 3 steps 4-5).
2. **A winter test case.** The July case cannot exercise every value: there is no precipitation in the one-step test
   (opt_snf 2-5 inert), no frozen soil (opt_inf 2 changes only RUNSB) and no glacier columns (opt_gla 2 inert). A
   case with snowfall and frozen soil is needed to test those.
3. **The host-only items** in the table above stay on the host by decision. VIC (`opt_runsrf = 6`) would need an
   algebraic rewrite or fp64 for its runoff expression, which is a science change. Urban, glacier and sea-ice
   tiles, MODIS land use, crop, irrigation, wetland and tile drainage would each be a separate port.

## Noah-MP runoff options on land (carrier stage 07; in production `7f5b7c88`)

Production is GPU-capable only for `opt_runsrf = opt_runsub = 3`; every other value runs host
Noah-MP. Phase 20 ported all of `opt_runsrf`/`opt_runsub` 1–8 (and `opt_infdv` 1–3 with option 8) in
track `diagnostics/phase20_noahmp_runoff_20260929/tracks/RUNOFF` (patch `RUNOFF.patch`, 24 files).
Test: the 5 km domain with all ocean turned into land (`cases/land5km*`), one step from a 1-h host
spin-up restart so both paths get identical inputs with water reaching the soil; reference is host
Noah-MP in the same binary (`NOAHMP_GPU_FORCE_HOST=1`). GPU repeats are byte-identical and the host
path is byte-identical to production.

| option | GPU − host after one step, as a fraction of the option's own effect (vs 3/3) | verdict |
| --- | --- | --- |
| 1/1, 2/2, 4/4, 7/7 | ~1e-5 (SFROFF, UDROFF); SMOIS ≤ 4 ULP | same level as the default 3/3 port |
| 5/5 MMF groundwater | ZWT ≤ 6 ULP; UDROFF ≤ 10 ULP | same level as the default 3/3 port |
| **6/6 VIC** | **0.33** (SFROFF); SMOIS up to 121 ULP | **does not work: stays on the CPU path** (see below) |
| **8/8 dynamic VIC** | **0.013**; SMOIS up to 34 ULP | ill-conditioned formula; 48 h: passes every field |

**VIC surface runoff (`opt_runsrf = 6`) does not work on the GPU and must stay on the CPU path.**
`NoahmpGpuCapable` returns false for it, so every tile with `opt_runsrf = 6` runs host Noah-MP.

Reason: the upstream VIC formula (`RunoffSurfaceVicMod.F90`) is ill-conditioned in single precision.

    RunoffSurface = Inflow*dt - SoilMoistTopMax + SoilMoistTop + SoilMoistTopMax * X**(1+b)
    X = 1 - (WaterDepthInit + Inflow*dt) / WaterDepthMax

`SoilMoistTopMax` and `SoilMoistTop` (water held in the top two soil layers) are ~0.1-0.2 m, while the
runoff they produce is ~4e-8 m per step: the result is the difference of numbers ~10^6 times larger than
itself. One fp32 ULP of a 0.1 m term is 7.45e-9 m, i.e. ~20% of the answer, so any 1-ULP difference in
`X**(1+b)` becomes a 10-100% difference in the runoff. The GPU's `powf` (CUDA) and the host's (nvfortran
x86) differ by 1 ULP in ~6% of inputs, so the GPU cannot reproduce the host VIC runoff, and the port
cannot fix this without changing the science formula (an algebraic rewrite or fp64 for this expression).

Measured (land5km_wet, phase 20):
* one step from identical inputs: GPU-host surface-runoff difference = 33% of the VIC option's own
  effect (median 10% per cell, max 944,004,843 ULP); soil moisture differs in 8,279 columns (121 ULP);
* the differences are unbiased (50.7% GPU > host, mean ~0), occur only in columns with water reaching
  the soil, and are spread over all 12 soil types - the signature of rounding, not of a wrong
  parameter;
* 48 h against the ifort CPU reference: VIC subsurface runoff (UDROFF) error is 2.27x its own 1-ULP
  chaos floor, the only field of any option above 1.26x.

**Why VIC and dynamic VIC have the largest error.** Not a port defect: the error comes from fp32 cancellation in the
upstream formulas, which the GPU only exposes. VIC (`RunoffSurfaceVicMod`) computes

    RunoffSurface = Inflow*dt - SoilMoistTopMax + SoilMoistTop + SoilMoistTopMax * X**(1+b)

where each term is ~0.1 m (water in the top two soil layers) and the result is ~4e-8 m per step. One
ULP of a 0.1 m term (~7e-9 m) is then ~20% of the answer, so the 1-ULP difference between the device
and host `powf` in `X**(1+b)` becomes a 10% median (up to 100%) difference in surface runoff. Dynamic
VIC has the same structure (`RunoffSatExcessDynamicVic`: `DepthY − Wmax/(b+1)·[(1−W0/Wmax)**(b+1) −
(1−W/Wmax)**(b+1)]`, a difference of two nearly equal powers). The measured differences behave
like rounding, not like a plumbing bug: they are unbiased (50.7% GPU > host, mean ≈ 0), appear only
in cells with surface water input, and are spread over all 12 soil types (a wrong parameter would
bias the sign or pick out soil types). In fp32 the host answer is itself noise at this level: any
change of compiler, FMA contraction or libm moves it by the same amount. Making these two options
pass would need an algebraic rewrite of the upstream formula (or fp64 for it), i.e. a science-code
change; until then keep 6 and 8 on the host path.

**Why 1/1, 2/2, 4/4, 7/7 and 5/5 are not exact either.** Mostly inherited: the runoff routines get
inputs that already differ because the default GPU Noah-MP energy/canopy part is not bit-identical
to host (same mechanism as the 2026-09-05 G1 oracle: canopy-solver iteration count and FMA
contraction). In the one-step test, 74–100% of the cells where a runoff field differs also differ in
transpiration, soil evaporation, canopy evaporation or canopy/ground temperature (e.g. 5/5: 531 of 610
ZWT cells). In the remaining cells the runoff routines' own arithmetic adds ≤ 1–3 ULP (7/7 SFROFF:
17 ULP in 11 cells).

**"Water table 6 ULP"** means the water-table depth ZWT itself (opt 5, MMF). It differs in 610 of
62,001 columns, all with the water table 2.4–3.0 m deep (just below the 2 m soil column, where soil
and aquifer exchange water); one ULP there is 2.4e-7 m, so the maximum difference is 1.4e-6 m
(1.4 µm) after one step. The derived recharge RECH differs at the same cells (≤ 1e-4 mm, large ULP
counts only because RECH is near zero).

**Why the GPU Noah-MP is not bit-identical to host Noah-MP (and why other modules never showed it).**
The host path uses nvfortran's x86 single-precision math library, the GPU path CUDA's; they differ
(and neither is correctly rounded): exp/log/log10/atan/tanh/cos/acos differ by 1–3 ULP in 0.2–45%
of inputs (`ulp_probe/`), with FMA on or off. A bit trace of one column shows host and GPU identical
up to `CanopyRadiationTwoStream`, whose first `log` differs by 2 ULP; the iterative canopy energy
solver then turns that into ~270 ULP in TSK within the same call. Other modules were gated GPU
against GPU (same library on both sides) and verified against the CPU over 7 days, never bit-matched
to host. Decision (2026-09-29): keep CUDA math and gate Noah-MP the same way.

**Gate and verification of the runoff options** (binary `37ca457d`):
- all-water 5 km production case byte-identical to production in all 279 variables; 3/3 on land
  byte-identical to production; GPU repeats byte-identical;
- 48 h on the wet land case against the pristine WRF 4.8.0 CPU reference (ifort, 128 ranks, same
  Noah-MP source and tables): PASS if RMSE(GPU−CPU) ≤ 1.10 × max(3/3 value, the option's own
  1-ULP chaos floor). T2, TSK, QFX, ACHFX, RAINNC, CANWAT, Q2 pass for every option and dynamic VIC
  passes every field. 10 fields are at 1.11–1.26× a single-realization floor. The one outlier is
  VIC subsurface runoff (UDROFF 2.27× floor, 0.8% of the option's effect), the cancellation above.

Detail: `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md` and `verify48/verify48_result.txt`.

## Upstream WRF defects found and fixed here

These are bugs in stock WRF v4.8.0, surfaced by gates built for the port. Each fix changes
behaviour **only where upstream was undefined**.

**1. The YSU wrapper writes uninitialized memory into `RQCBLTEN` / `RQIBLTEN`**
(`phys/module_bl_ysu.F`). `qctnp`/`qitnp` are written only inside `if(f_qc)`/`if(f_qi)`, but the
wrapper scatters its never-initialized staging arrays into the tendencies unconditionally, so any
configuration without cloud water or cloud ice (e.g. Kessler, `em_tropical_cyclone`) receives stack
garbage (observed `0x000000000E304230` where 0.0 was expected). Fix: zero the qc/qi staging before
the call in both the GPU and host paths. Found by `phys/ysu_gpu_oracle/run_wrapper_oracle.sh`.

**2. `get_pblh` can read past the top of the column** (`phys/physics_mmm/bl_ysu.F90`). The
lowest-500 m search `do while (zw1d(k) .le. 500.)` has no upper bound. Fix: `if (k .ge. kte) exit`,
which preserves every column that terminated normally before.

**3. Restarted Noah-MP MMF runs divide by zero** (`phys/noahmp/drivers/wrf/NoahmpInitMainMod.F90`).
`STEPWTD` (steps between lateral groundwater calls) is set only inside the cold-start branch and is
not in the restart file, so any `opt_runsub = 5` run started from a restart dies at the first step in
`module_first_rk_step_part1` (`mod(itimestep, STEPWTD)`), on host and GPU alike. Fix: set it outside
the restart guard. Fixed in the phase-20 track only (not yet in the carrier).

## Standing results that are closed — do not re-open them

- **Phase 18, closed on measurement:** lagged host RRTMG (R-LAG: 60 host cores slow the GPU step
  +28.3%, more than the 16-19% radiation still costs), `-Mstack_arrays` (`CUDA_ERROR_ILLEGAL_ADDRESS`
  under `mem:managed`), `nproc_x = 1` or `nproc_y = 1` at 4 GPUs (+6.8% / +3.4% vs 2x2), CUDA
  Graphs (`advance_w` graph bit identical but -0.13%, inside the noise; needs
  `NVCOMPILER_ACC_USE_GRAPH=1`), MPI transport/binding tuning (intra-node GPU MPI is already
  84 GB/s under the masked binding), and the Noah-MP output map on the device (phase 17 NM/NMC).
- **The LW column->lane mapping loses on both devices.** (Phase 18's g-point decomposition is a
  different design: it adds parallelism over g-points instead of moving columns to lanes.) V100: best mapping variant -14.4% vs
  -16.0% for `routine seq` alone. A100: **+3.81%**, reproducible. A transpose trades per-thread
  locality for cross-lane coalescing, and LW's `cldfmc(igc,lev)` already streams contiguously.
  SW's transport pools had no locality to lose, which is why the same move is SW's single
  largest contributor.
- **RRTMG SW `COLMAX` is a column count near 16k, not a share of the device.** The device-fill
  target (27,648 columns on A100) measured **1.30% worse** than 16384. The win is escaping
  starvation, not approaching residency, and the cap does not need to grow with the domain.
- **RRTMG LW `COLMAX` 1024 is optimal** — confirmed twice, on different cases and mappings.
- **Phase 16 stage 2b (dropping the routine-exit drains) RACES.** NVHPC does **not** serialise
  the OpenACC async queue against the synchronous one. Two runs of the same stage-2b binary
  differed in 57 variables with radiation on. Zero cross-stream overlap in a trace proves
  nothing — only removing the synchronisation tests it. **Fixed in phase 18b (SER):**
  `acc_set_cuda_stream(1, acc_get_cuda_stream(acc_async_sync))` in `wrf_init` puts both queues on
  one stream (a unit test went from 27,964 of 81,920 stale reads to 0), after which the drains are
  skipped only inside explicit batches that end in `!$acc wait(1)`. Measured gain 0.1-1.0%, not the
  ~2.4% the phase-16 price suggested.
- **Phase 16 stage 1 (overlap exchange with interior compute) is +1.5% SLOWER** as built. It is
  correct and bit identical; it just targeted the 6th largest exchange (1.4%) for a 1.5% cost.

**Running the land surface:** `sf_surface_physics=1` needs `isfflx=1`. At `isfflx=2` the
surface layer skips its flux block, `FLHC`/`FLQC` stay zero and the surface energy budget is
degenerate — the scheme runs and does nothing. The LES land/sea mask is the single namelist
scalar `ideal_xland` (1=land, 2=water); a mixed mask is impossible, because `phy_init`
overwrites `XLAND` domain-wide (`module_physics_init.F:1259`).

