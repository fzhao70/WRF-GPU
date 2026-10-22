# WRF-GPU development history

The OpenACC GPU port of WRF v4.8.0, in date order: what was done, why it was done at the time, and what it measured.
Each step lists its evidence under **Records**. Phase summaries, handoff notes and plans that used to sit in
`project_docs/` and `diagnostics/` were folded into this file on 2026-10-01 and removed; any **Records** path that
no longer exists in the tree is available in git at commit `f6137445e` (`git show f6137445e:<path>`). Detailed per-test
records that are still in `diagnostics/` are linked as they are.

Current production state: [README_Current_States.md](../README_Current_States.md). Build, run and verify:
[README_Build_Run.md](../README_Build_Run.md). Acceptance procedure for any port:
[reviews/UNIVERSAL_PORT_GATE.md](reviews/UNIVERSAL_PORT_GATE.md).

## Contents

- [Dynamical core, residency, halos and first physics ports (2026-07-14 to 2026-08-29)](#dynamical-core-residency-halos-and-first-physics-ports-2026-07-14-to-2026-08-29)
- [Noah-MP: standalone GPU port, SoA conversion and WRF integration (2026-08-19 to 2026-09-14)](#noah-mp-standalone-gpu-port-soa-conversion-and-wrf-integration-2026-08-19-to-2026-09-14)
- [Real-case performance phases 13 to 16 and the RRTMG/YSU device ports (2026-09-12 to 2026-09-20)](#real-case-performance-phases-13-to-16-and-the-rrtmgysu-device-ports-2026-09-12-to-2026-09-20)
- [Multi-resolution real cases and the optimization phases 17 to 21 (2026-09-20 to 2026-10-01)](#multi-resolution-real-cases-and-the-optimization-phases-17-to-21-2026-09-20-to-2026-10-01)

## Dynamical core, residency, halos and first physics ports (2026-07-14 to 2026-08-29)

This era established the OpenACC build, moved the LES dynamical core and its halo exchanges onto GPUs, and extended the port through surface-layer physics, microphysics, RRTMG radiation, slab land surface and unified Noah. Development alternated between removing host execution, repairing numerical and boundary defects, and replacing inadequate comparisons with controlled experiments. The final campaigns measured integrated scaling and periodic-boundary performance; their retained correctness verdicts and short integration lengths bounded those results.

### 2026-07-14: Establish the compiler configuration and CPU reference

**What.** The build added CPU and OpenACC x86_64 NVHPC configurations in `arch/configure.defaults` and isolated the Grell–Freitas deep and shallow objects from OpenACC in `phys/Makefile`. Work ran on Casper with ncarenv/25.10, NVHPC 25.9, OpenMPI 5.0.8 and netCDF 4.9.3. The dry LES smoke case used 40×40×40, dx=dy=100 m, dt=1 s, and 300 steps.

**Why.** The initial CPU compilation failed in the compiler backend under the default 8 MB stack limit. Enabling OpenACC also exposed inconsistent upstream preprocessing in the Grell–Freitas family: the external preprocessor did not see the compiler-defined OpenACC macro, leaving incompatible directive and host-code combinations.

**Result.** An unlimited stack allowed the CPU build to produce `wrf.exe` at 62,265,256 B and `ideal.exe` at 45,715,712 B. CPU job 5195113 completed with 16 ranks; the requested 32-rank decomposition was too fine for the horizontal grid. The OpenACC-flags build produced executables of 56,452,952 B and 40,235,072 B with zero severe errors. Its numerical comparison ran on the CPU partition in job 5198836 because no newly ported kernels were active. Initial fields were bit-identical; after 300 steps maximum absolute differences were U 3.73e-04, V 3.66e-04, W 3.59e-04, T 2.44e-04, P 7.75e-02 and QVAPOR 1.67e-07, with no NaN/Inf. This established a build and numerical reference, rather than evidence of GPU execution.

**Records.** `project_docs/gpu_implement.md`, phase-zero progress log.
<!-- src: project_docs/gpu_implement.md -->

### 2026-07-15: Port SGS diffusion and resolve build-host incompatibility

**What.** OpenACC directives moved the active SGS diffusion path in `dyn_em/module_diffusion_em.F` onto an A100. Pointwise nests used collapsed loops, and routine-scoped device scratch covered calls between diffusion routines.

**Why.** Diffusion was an active, largely pointwise part of the dry LES configuration. The first GPU-node test also revealed that a login-node build had emitted AVX-512 instructions unsupported by the Milan host CPUs attached to the A100s.

**Result.** Job 5200119 failed with SIGILL before diffusion executed. Adding `-tp=zen3` only to the main optimization flags left 340 external-library compilations uncovered; building on Milan removed the mismatch. Job 5201606 then exposed an implicit-copy failure from configuration-unallocated arrays referenced inside launched kernels. The `tke_dissip` and `vertical_diffusion_2` dispatchers returned to the host, leaving 165 GPU kernels across 20 routines. A single-rank run, job 5201930, failed after 181 timesteps; the four-rank validation, job 5202049, completed all 300 steps at approximately 1.2 s/step with no NaN/Inf. The record accepted this decomposition-specific stability and physical-field comparison; it did not establish same-decomposition bit identity. The attempted accelerator autocomparison build failed and was abandoned.

**Records.** `project_docs/gpu_implement.md`, diffusion implementation and validation.
<!-- src: project_docs/gpu_implement.md -->

### 2026-07-15 to 2026-07-16: Complete the acoustic, tendency and advection kernels

**What.** The port covered `module_small_step_em.F`, `module_em.F`, `module_big_step_utilities_em.F` and the active `advect_u/v/w/scalar` paths in `module_advect_em.F`. The advection rewrite replaced rotating y-flux buffers with a three-dimensional face-flux array and separate production/divergence passes; vertical recurrences remained sequential within columns.

**Why.** Acoustic-core tests failed in partial configurations, and advection initially failed at the first timestep. These failures required separating arithmetic differences, invalid scratch transformations and host/device consistency.

**Result.** The y-flux rewrite was exact across every tested field in job 5218161, with 0.000e+00 differences. Removing loop indices from private clauses did not cure the advection failure; explicitly initializing the bottom and top vertical-flux cells did. Jobs 5226881/5227363/5227496/5227646 then established stable completion and an exact first step. Earlier `advance_uv` failures survived gang-private, device-array and merged-loop variants, disproving the initial scratch-scoping diagnosis. A separate reindexing script had missed whitespace-containing subscripts and caused the serial-column experiment's failure; reverting that transformation restored the three serial routines. With the full dynamical set on the device, jobs 5227735 and 5228889 found 0.000e+00 differences at every saved step through step six and stable completion through 240 steps. The accepted bundle contained 43 acoustic kernels, six tendency kernels, 40 big-step kernels, 16 advection kernels and 165 diffusion kernels, approximately 270 in total. The later complete-port result superseded the claim that `advance_uv` itself was defective: the record attributed the earlier failure to mixed-port data consistency.

**Records.** `project_docs/gpu_implement.md`, dynamics progress and the final acoustic/advection corrections.
<!-- src: project_docs/gpu_implement.md -->

### 2026-07-16: Replace per-kernel staging with managed memory

**What.** The complete LES kernel set was rebuilt with `-gpu=cc80,lineinfo,mem:managed`, without changing its arithmetic.

**Why.** Per-kernel host/device copies dominated the completed dynamics port. Managed allocation allowed state to migrate on demand across the connected device computation.

**Result.** Build job 5230669 completed with zero severe diagnostics, and the four-rank, 240-step LES run completed without CFL or NaN failures. Mean time fell from 8.2 s/step to 0.70 s/step, a recorded 11.7× improvement; minimum time was 0.676 and the first-step maximum was 1.196. The earlier build job 5230277 had reported nine severe errors under parallel compilation, but they were missing-module dependency races, not managed-memory failures; a serial build removed them. This result also superseded the diffusion-only observation that managed memory had supplied no benefit.

**Records.** `project_docs/gpu_implement.md`, managed-memory validation.
<!-- src: project_docs/gpu_implement.md -->

### 2026-07-18: Reject explicit union synchronization and retain the managed full port

**What.** Explicit-residency variants were compared with managed memory while additional host routines, including `WW_SPLIT`, vertical-diffusion dispatch, physics preparation, pressure-gradient work and mass preparation, were ported. The retained managed variant was commit `88ab61d`; the explicit union-sync branch was `ee44386`.

**Why.** The remaining host/device boundaries appeared to offer a route to reducing migration. The experiments tested whether explicit synchronization or removing those host routines actually improved the step.

**Result.** On the recorded single-A100 configuration, union-sync residency took 16.9 s/step and the full-port union-sync variant took 18.333 s/step. The narrow-sync variant crashed. Managed and managed-plus-full-port both measured 1.566 s/step at the grid labelled 100³ with four ranks sharing one GPU; job 5252317 recorded the latter. The explicit-residency line was abandoned, and the managed kernel additions were retained. These measurements identified host-staged halo exchange as the outstanding scaling problem.

**Records.** `project_docs/PROJECT_LOG.md`, phase table and branch history; `project_docs/BENCHMARKS.md`, historical configuration table.
<!-- src: project_docs/PROJECT_LOG.md; project_docs/BENCHMARKS.md -->

### 2026-07-18: Move halo packing and MPI buffers onto the device

**What.** Commit `b3fadc2` changed RSL_LITE halo and periodic buffers to `acc_malloc` storage and ported the four-byte integer pack/unpack layouts in `external/RSL_LITE/f_pack.F90`. CUDA-aware MPI received device pointers, with one rank assigned per A100.

**Why.** Managed-memory halo packing had repeatedly returned the exchanged fields to the host and limited multi-GPU scaling.

**Result.** Jobs 5254089 and 5257562 measured the following same-GPU changes; the historical grid labels are reproduced as recorded.

| Grid label | Managed, s/step | Device halos, s/step | Recorded speedup |
|---|---:|---:|---:|
| 100³ | 0.742 | 0.337 | 2.20× |
| 400³ | 4.942 | 2.085 | 2.37× |
| 800³ | 20.036 | 8.184 | 2.45× |

Job 5254098 compared evolved state after 20 steps on four A100s and found bit identity across U, V, W, T, PH, MU and P, with worst relative difference 0.00e+00. Four ranks sharing a single A100 instead took 2.628 s/step in job 5254077, slower than the managed reference at 1.566 s/step; the accepted execution arrangement used one rank per GPU. The later July scaling campaign separately exposed host periodic-copy costs when a rank owned a complete domain direction.

**Records.** `project_docs/PROJECT_LOG.md`, halo implementation; `project_docs/BENCHMARKS.md`, timing, correctness and job provenance.
<!-- src: project_docs/PROJECT_LOG.md; project_docs/BENCHMARKS.md -->

### 2026-07-19: Correct the early CPU comparison and isolate history-output cost

**What.** Job 5257722 measured the dry CPU implementation with 32 and 64 Milan cores, replacing the initial four-core comparison. History-output stalls were measured separately from the timing windows.

**Why.** The early GPU advantage had been quoted against a small CPU allocation, while the timestep measurements excluded output writes.

**Result.** The 64-core CPU times were 1.658 s/step at the grid labelled 400³ and 6.164 s/step at 800³, versus 2.085 and 8.184 s/step for four A100s. The recorded CPU advantages were 1.26× and 1.33×. At 32 cores, the corresponding times were 1.674 and 6.344 s/step. A moist 100³ history-writing step cost 1.710 s against approximately 0.455 s for an ordinary step, with a reported stall of approximately 1.25 s per write. The later benchmark correction established that 64 cores were half of a 128-core Milan node, and July's subsequent code and hardware measurements superseded the early CPU-over-GPU headline; the original timings remained historical measurements.

**Records.** `project_docs/BENCHMARKS.md`, historical CPU, I/O and correction records; `project_docs/reviews/PROFILING_AND_PIPELINE.md`, contemporaneous timing scope.
<!-- src: project_docs/BENCHMARKS.md; project_docs/reviews/PROFILING_AND_PIPELINE.md -->

### 2026-07-19: Validate the initial Kessler port on a precipitating case

**What.** Commit `81f9ce2` put Kessler sedimentation in a column kernel with sequential vertical recurrence and local production in a collapsed pointwise kernel.

**Why.** The first dry and short moist checks had not exercised sedimentation. A subsaturated or cloud-only case could produce an apparently exact result without testing rain fallout.

**Result.** Job 5257657 supplied the build and dry-limit check; jobs 5257667 and 5257682 supplied the moist and precipitating tests. A 300-step moist case formed cloud but no rain. The 720-step, 12-minute case with qv 19–20 g/kg formed both, and surface RAINNC was identical at 8.797e-3 mm. Maximum absolute host/device differences were QVAPOR 4.146e-6, QCLOUD 3.758e-6, QRAIN 3.929e-8 and T 4.736e-2; corresponding relative differences were 2.18e-4, 3.23e-3, 3.98e-3 and 3.74e-3. The record accepted this normal-build agreement. The August direct oracle later found a pre-existing timestep-precipitation accounting defect that final accumulated-rain agreement had not tested.

**Records.** `project_docs/PROJECT_LOG.md`; `project_docs/BENCHMARKS.md`; `diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md`.
<!-- src: project_docs/PROJECT_LOG.md; project_docs/BENCHMARKS.md; diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md -->

### 2026-07-24: Port the WSM6 column core and revise its performance attribution

**What.** Commit `74f6537` supplied the WSM6 wrapper and core patch. The wrapper flattened horizontal columns into chunks of 2,000,000 column-level points, packed and unpacked on the device, and called pointwise kernels plus columnwise PLM sedimentation.

**Why.** WSM6 extended the initial warm-rain port to frozen hydrometeors. Its vertical sedimentation recurrences and substantial scratch arrays required a different mapping from simple pointwise physics.

**Result.** Historical cold tests activated every frozen category by five steps; representative absolute differences were QICE=6.23e-11, QSNOW=5.27e-10, QGRAUP=3.24e-11 and RAINNC=3.49e-10. These were normal-codegen results, not a strict acceptance oracle. The corrected same-node V100 comparison from jobs 5320150/1 retained dry baseline 0.20514 s/step, WSM6 device 0.32882 s/step and WSM6 host 0.40971 s/step, giving the recorded 1.246x whole-step and 1.654x component speedups. It rejected the contaminated 0.81794 host timing from job 5320127 and its 2.51x/5.07x claims. The August audit also found that the modified core was hidden behind the parent repository's gitlink and that effective-radius and optional radar work still executed on the host.

**Records.** `diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md`, implementation and historical evidence.
<!-- src: diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md -->

### 2026-07-25: Remove the measured dynamics and physics-preparation host holdouts

**What.** The port extended to `w_damp`, `perturbation_coriolis`, `rk_update_scalar`, `tke_dissip`, `conv_t_tendf_to_moist`, `set_w_surface`, `advect_scalar_pd`, `rk_update_scalar_pd`, physics-field updates and moisture initialization. It also removed host zeroing of diffusion scratch and limited surface-layer staging to the level its consumer read.

**Why.** Unified-memory fault attribution identified small host routines that repeatedly pulled large arrays off the device. At the recorded 400^3 configuration on four V100s, `rk_update_scalar` accounted for 644 host faults/step, `tke_dissip` for 222, and `advect_scalar_pd` for 901.

**Result.** The scalar positive-definite advection path was split into independent flux and limiter operations while preserving its arithmetic order. In job 5321978, eight of eleven isolated sections were bit-identical across all 146 history fields, and the complete restructured host path was also exact. The three high-order flux-stencil nests introduced one float32 ULP in QVAPOR at 10 of 970299 points after one step. This localized the residual to host/device expression evaluation rather than the restructuring. The subsequent `rk_update_scalar_pd` work addressed 219 host faults/step and 2194 GPU faults/step associated with the same pages. The cumulative timing endpoint was measured in the following scaling campaign.

**Records.** `dyn_em/module_advect_em.F`; `dyn_em/module_em.F`; `dyn_em/module_diffusion_em.F`; `dyn_em/module_big_step_utilities_em.F`; `phys/module_sf_sfclayrev.F`. Dates and change sequence were checked against their git histories.
<!-- src: dyn_em/module_advect_em.F; dyn_em/module_em.F; dyn_em/module_diffusion_em.F; dyn_em/module_big_step_utilities_em.F; phys/module_sf_sfclayrev.F -->

### 2026-07-25: Widen acoustic kernels and queue halo packing

**What.** B1, the asynchronous halo-pack change, queued consecutive pack kernels and drained the queue before MPI consumed the buffers. Acoustic restructuring replaced gang-over-j work in `advance_uv` and the pointwise part of `advance_mu_t` with collapsed kernels, eliminated reconstructible scratch, and split `advance_w` into pointwise work and a columnwise Thomas solve.

**Why.** The original `advance_uv` mapping launched 200 blocks on an 80-SM V100, used 186/201 registers per thread, and consumed 23.6 ms/step in its two kernels. The original `advance_w` kernel used 255 registers per thread and consumed 25.0 ms/step. Halo packing also synchronized after individual small kernels.

**Result.** The new mapping moved reusable pointwise scratch into scalars and left only the actual vertical recurrence sequential. The `advance_uv` change was recorded as -8.6%. The asynchronous pack implementation placed the matching wait at the exchange boundary. The later review corrected the interpretation of the earlier profile: Nsight collection had inflated total step time 2.18x and MPI time about 9x, while direct MPI timing had measured only 12-21 ms/step. It also characterized the old occupancy figures as theoretical estimates because hardware-counter access had failed; those figures did not establish achieved occupancy.

**Records.** `dyn_em/module_small_step_em.F`; `external/RSL_LITE/f_pack.F90`; historical dynamics/MPI findings in `project_docs/reviews/GPU_OPTIMIZATION_REVIEW_2026-09-10.md`.
<!-- src: dyn_em/module_small_step_em.F; external/RSL_LITE/f_pack.F90; project_docs/reviews/GPU_OPTIMIZATION_REVIEW_2026-09-10.md -->

### 2026-07-26: Port the revised surface layer and remeasure CPU/GPU scaling

**What.** Commit `4226966` replaced host row-by-row surface-layer staging with a column kernel calling `sf_sfclayrev_col`. The dry LES scaling campaign used V100-SXM2-32GB GPUs and EPYC 9554 Genoa CPU nodes, identical cached input within each grid, and an unprofiled window excluding startup and output.

**Why.** The surface-layer host path performed approximately 450 array statements per timestep and was recorded as 39.3% of the production step. Earlier CPU comparisons and profiler-derived costs no longer represented the changed code.

**Result.** At 400×400×100, the measured times were 0.58946 s/step for 62 CPU cores, 0.19488 s/step for four V100s, 0.15451 s/step for eight V100s and 0.27709 s/step for 124 CPU cores. The recorded one-node GPU advantages were 3.02× with four GPUs and 3.82× with eight. At 200×200×100, eight V100s took 0.08211 s/step versus 0.07840 s/step for 120 CPU cores. Jobs 5330282, 5330365, 5330374 and 5335251 / 5335255 / 5335296 supplied the curves and controls. A fixed-work shape probe found 0.09217 s/step at four GPUs with 2×2 decomposition versus 0.43499 s/step with 1×4, a recorded 4.72× penalty from host local-periodic copies. Consequently the original one- and two-GPU points were excluded from scaling claims. Both GPU and CPU hardware had changed since the A100/Milan comparison, so this was not a controlled hardware-identical update of that table.

**Records.** `project_docs/BENCHMARKS.md`, Table 0; `phys/module_sf_sfclayrev.F`, surface-layer implementation.
<!-- src: project_docs/BENCHMARKS.md; phys/module_sf_sfclayrev.F -->

### 2026-07-26: Measure the radiation cost before porting RRTMG

**What.** The campaign enabled clear-sky RRTMG longwave and shortwave at 400x400x100 with four ranks, comparing managed GPU-build execution and CPU builds.

**Why.** Radiation was disabled in the dynamics scaling tables, and its cost could not be inferred from their timestep results.

**Result.** On the Skylake 6240 host, the managed build measured an ordinary step of 0.195 s, a radiation-containing step of 62.05 s, and radiation cost of 61.85 s. The CPU build on the same host measured 6.64 s, 78.9 s and 72.3 s respectively; the Genoa build measured 3.638 s, 43.699 s and 40.06 s. The source equated one radiation call to 317 dynamics steps. With radiation every ten steps, intervening steps cost 0.228-0.32 s against the 0.195 s control, including a standing +17% floor. Jobs 5353876 / 5353880 / 5353921 / 5353926 / 5353943 established these costs. The measured host arithmetic and migration tail motivated the radiation port; projected benefits of an unbuilt port were not measurements.

**Records.** `project_docs/BENCHMARKS.md`, radiation measurements.
<!-- src: project_docs/BENCHMARKS.md -->

### 2026-08-04: Make the longwave chain executable and correct its Volta race

**What.** The longwave implementation moved large per-column working arrays into indexed pools, separated atmosphere preparation from the solver launch, and batched columns in `phys/module_ra_rrtmg_lw.F`.

**Why.** The initial per-column launch scheme could not finish a radiation step within 1h50m against a 7.3 s/step host reference. A vector-routine implementation also lost longwave flux levels after the first radiation call.

**Result.** Job 5497807 localized the failure: atmosphere preparation, coefficients and optical depths were correct, but GLW became zero when vector-partitioned and redundantly executed regions updated shared scratch. A single-lane solver baseline removed that alternation; job 5497902 restored GLW to 369.00 from 0.0 and recovered the flux profile. Subsequent chunk tests, jobs 5497940 and 5498122, reproduced all six gate summaries at chunk widths eight and 99. A fixed eight-row batch improved the 100-wide case from 14.1 s/call to 9.04 s/call but regressed the 400-wide case from 341 s/call to 549 s/call and ordinary steps from 5.57 s to 9.04 s. The retained batching rule capped columns at 1024 rather than fixing the row count. Separate preparation and solver kernels also avoided the NVVM compilation failure seen when the atmosphere routine was fused into the solver.

**Records.** `phys/module_ra_rrtmg_lw.F`, dated implementation and diagnostic comments; `phys/module_ra_rrtmg_sw.F`, shared compiler-failure record.
<!-- src: phys/module_ra_rrtmg_lw.F; phys/module_ra_rrtmg_sw.F -->

### 2026-08-04 to 2026-08-05: Port shortwave staging, preparation and solver calls

**What.** Shortwave flux arrays were reduced in rank where their g-point history was unnecessary, per-column automatics moved into slot pools, and the driver batched whole rows. Device-callable solver stages, McICA stochastic-cloud generation and `inatm_sw` formed a connected device chain.

**Why.** The solver's approximately 600 KB of per-thread automatics exceeded the recorded 512 KB stack cap. Porting only one side of the McICA/atmosphere boundary also preserved expensive host/device migration; the longwave experiment had measured 183.9 s/call with device McICA alone against 164.5 s/call with host McICA.

**Result.** The accepted implementation used separate preparation and solver kernels and explicit per-column storage for surface temperature, which had become invalid as a shared scalar when those phases were separated. A subsequent g-point solver experiment expanded the recorded working set from 3.3 MB to 374 MB and regressed performance; its steps 6a–6c were reverted in commit `88e2a82`. The restored version retained the device McICA/atmosphere chain. This was a rejected performance experiment despite passing numerical comparisons, not evidence that numerical identity guaranteed acceptable cost.

**Records.** `phys/module_ra_rrtmg_sw.F`, pool, preparation and g-point history; `README.GPU.md`, historical revert landmark.
<!-- src: phys/module_ra_rrtmg_sw.F; README.GPU.md -->

### 2026-08-07: Widen shortwave cloud transfer and initialization kernels

**What.** Shortwave steps seven through ten aligned McICA output with its consumer, moved cloud transfers and initialization into wide collapsed kernels, and extended driver batches across rows while retaining an explicit daylit-slot-to-grid map.

**Why.** A nominal vector length of 128 had been mistaken for sufficient parallelism: the preparation loop still supplied only approximately 200 column iterations. Its cloud-array initialization performed 91,392 stores per column and accounted for 89% of the work remaining after the transfer change.

**Result.** The layout-only experiment, job 5525798, measured baseline 68.79/68.72 s against 68.91/68.89 s after the change, with no resolved gain at the recorded 0.2% noise floor. Widening the same transfer was recorded as -3.5 s, while the profile recurrence represented only 1.2% of the remaining element count. The implementation preserved initialization-before-use and changed partially written arguments to `intent(inout)`, preventing the hoisted initialization from becoming undefined on entry. The subsequent batch sweep supplied the controlled choice of driver width.

**Records.** `phys/module_ra_rrtmg_sw.F`, step-seven through step-ten history and initialization contract.
<!-- src: phys/module_ra_rrtmg_sw.F -->

### 2026-08-11: Tune shortwave batch capacity and remove unused staging slots

**What.** The shortwave driver swept its column cap, retained 512, and allocated exactly the maximum reachable batch instead of unused capacity. The effective-radius staging index was also repaired during this sequence.

**Why.** Wider batches increased concurrency but also enlarged the managed-memory footprint. At the selected geometry, a nominal capacity of 512 allocated space for columns beyond the actual batch of 400.

**Result.** Job 5549112 measured the following steady-call and peak-memory results on one node.

| Column cap | Radiation time, s/call | Peak GPU memory, MiB | Recorded repeat spread |
|---|---:|---:|---:|
| No row batching | 60.84 | 8535 | 0.25 |
| 512 | 52.90 | 8663 | 0.02 |
| 1024 | 54.38 | 10659 | 0.60 |
| 2048 | 52.76 | 11295 | 0.33 |

The extra capacity at 2048 did not resolve a benefit beyond 512; the nonmonotonic curve was recorded without a mechanism claim. In job 5549940, reducing actual allocation from 512 to 400 slots, with the batch and arithmetic fixed, changed the clean interleaved radiation time from 52.74 s to 51.45 s, a recorded -1.29 s (-2.4%). All 92 reference field rows were identical. Instrumented shortwave staging fell from 3.39 s to 2.24 s, but untargeted longwave staging also varied, so the whole-call reduction was stronger evidence than a precise component attribution.

**Records.** `phys/module_ra_rrtmg_sw.F`, batch-sweep and exact-slot comments. The staging-repair date was checked in the file's git history.
<!-- src: phys/module_ra_rrtmg_sw.F -->

### 2026-08-11: Parallelize McICA streams and widen longwave preparation

**What.** Shortwave and longwave McICA used exact KISS jump-ahead operators so each column/subcolumn pair could execute independently. Longwave preparation then moved zeroing and independent cloud/aerosol transfers out of the narrow column routine.

**Why.** The stochastic walk had serialized every subcolumn within a column. Unlike the rejected solver expansion, it needed only a small fixed amount of per-thread state. Longwave atmosphere preparation also supplied only eight blocks while retaining large elementwise loops inside each thread.

**Result.** The jump implementation reproduced the sequential states with zero mismatches over the recorded 200 seed sets and jump lengths through 300, including the tested longwave and shortwave geometries. Shortwave McICA removed -2.02 s from a 2.54 s bucket, recorded as 80%, and reproduced all 92 gate field rows; the same method was applied to longwave. The longwave preparation launch had 255 registers and accumulated 3.65 s over 40 launches. Hoisting its independent nests was recorded as -6.0%. The historical 42.23 s radiation-call budget was later superseded for driver-port comparisons by the matched within-job measurements in the following steps.

**Records.** `phys/module_ra_rrtmg_sw.F`; `phys/module_ra_rrtmg_lw.F`; `diagnostics/lw16_discrepancy/README.md`.
<!-- src: phys/module_ra_rrtmg_sw.F; phys/module_ra_rrtmg_lw.F; diagnostics/lw16_discrepancy/README.md -->

### 2026-08-12: Port longwave driver arithmetic and repair its ozone reduction

**What.** Longwave step 16 moved driver staging and scatter onto the GPU. Validation isolated a strict-arithmetic discrepancy to K11, the inlined ozone-profile calculation, and replaced its sequential sum with the host compiler's explicit eight-lane accumulation tree. The complete change was committed as `a099ba8`.

**Why.** Normal host/device FMA contraction explained the initial clear-sky difference, but disabling contraction on both targets left deterministic one- to two-ULP cloudy top-of-atmosphere flux differences. A loop marked sequential had not reproduced the host's reduction order.

**Result.** The standalone probe evaluated 1,216,512 layer cases. The original device expression differed in 88,694 numerators and 88,489 normalized results; the explicit tree produced zero mismatches in both normal and strict builds. Strict WRF jobs 5560859 and 5560863 then reproduced all 194 numeric fields at all 11 clear-sky records and all 13 cloudy records, including literal file identity. Normal job 5563750 reproduced all 92 accepted reference rows exactly; its legacy `OVERALL: FAIL` label was the inherited reference signature, not a failed row-reproduction gate. Performance job 5563753 interleaved P, the pre-step-16 build; U, the original step-16 build; and F, the repaired build, on one four-V100 node.

| Arm | Steady radiation mean | Median | MAD | Peak GPU memory |
|---|---:|---:|---:|---:|
| P | 42.85678 s | 42.93582 s | 0.32079 s | 11,863 MiB |
| U | 36.28921 s | 36.51273 s | 0.18307 s | 11,991 MiB |
| F | 36.38723 s | 36.55098 s | 0.23115 s | 11,991 MiB |

The fixed port saved 6.46955 s/call (15.096%) versus P. Its +0.09802 s/call (+0.270%) against U was comparable with the repeat floors and did not resolve a cost of the arithmetic repair. The measured main-loop reduction was 38.69744 s (8.614%). The fixed source hash was `04b2701d1677c4ad4d778213f81c9d62befe539105af07101e326535230d6bef`; the historical 42.23 s budget was not used as a cross-job baseline.

**Records.** `diagnostics/lw16_discrepancy/README.md`.
<!-- src: diagnostics/lw16_discrepancy/README.md -->

### 2026-08-12: Port shortwave driver staging and scatter

**What.** Shortwave step 17 moved its driver staging/scatter loops onto the GPU and reproduced the same explicit ozone reduction tree in K6, the shortwave ozone-profile kernel. The accepted source was `bc31844cd8aacd375c6c456456e98f4a7f3c17ae4be13574b1e60cb54d8565c2`.

**Why.** The remaining driver arithmetic and host access interrupted the device chain. Reusing a left-to-right ozone sum had repeated the longwave strict-arithmetic defect.

**Result.** Build job 5564440 generated 36 longwave and 33 shortwave driver kernels with no refused driver loops or severe/fatal diagnostics. The normal executable was 73,014,168 bytes with hash `effb9842b1b804a1837c915b3fcaf2dcd0f2bb069d4a87a8a22304cc40fdd368`. Normal gate 5564446 reproduced all 92 reference rows. Strict build 5564443 and run 5564453 established complete file identity across 2,134 clear-sky and 2,522 cloudy field-records with FMA disabled on both host and device. Performance job 5564447 compared A, fixed longwave plus pre-step-17 shortwave, with B, fixed longwave plus final shortwave.

| Arm | Steady call mean | Median | MAD | Repeat floor | Peak GPU memory |
|---|---:|---:|---:|---:|---:|
| A | 36.49434 s | 36.52038 s | 0.42325 s | 0.52149 s | 11,991 MiB |
| B | 33.32783 s | 33.52479 s | 0.20762 s | 0.16728 s | 12,119 MiB |

The within-job change was -3.16650 s/radiation call (-8.677%). The complete 360-step main-loop mean fell from 411.96491 s to 392.86087 s, a recorded -19.10404 s (-4.637%). Ordinary-step means of 0.52536 s and 0.52309 s did not resolve a separate ordinary-step improvement.

**Records.** `diagnostics/sw17_validation/README.md`.
<!-- src: diagnostics/sw17_validation/README.md -->

### 2026-08-12 to 2026-08-13: Extend overlap and random-number modes with direct proofs

**What.** The RRTMG overlap implementation added device stochastic walks for every supported overlap mode and both KISS and Mersenne-Twister random generators, with the `rrtmg_irng` selector passed through the Registry and radiation call chain. H denoted both host oracles, L only longwave on the device, S only shortwave on the device, and B both device implementations.

**Why.** The previously tuned default path did not cover the other overlap/random-number combinations. Batched execution also had to preserve the historical per-physical-column seed-reset behavior and bit-sensitive decorrelation factors.

**Result.** The static audit passed 120 semantic checks and nine negative mutations. Independent review corrected an absent-optional-argument read of `changeSeed`; its host-target direct comparison produced identical 163,240-byte streams across the complete 14-configuration matrix. V100 job 5565043 on casper08 then passed all 27 direct tests and 54 longwave/shortwave records: 162/162 host/production comparisons and 108/108 grouping comparisons for each implementation, totaling 378/378 exact relations. Traces contained 363 launches of each stochastic generator. The decorrelation alpha calculation stayed on the host because the V100 EXP probe found 312,040 differing values out of 1,000,000 in both normal and no-FMA builds. These direct proofs supplemented the later full-WRF matrix and did not claim complete radiation residency.

**Records.** `diagnostics/rrtmg_overlap_all/STATIC_AUDIT.md`; `diagnostics/rrtmg_overlap_all/review_impl_findings.md`; `diagnostics/rrtmg_overlap_all/DIRECT_MCICA_V100.md`; `diagnostics/rrtmg_overlap_all/README.md`.
<!-- src: diagnostics/rrtmg_overlap_all/STATIC_AUDIT.md; diagnostics/rrtmg_overlap_all/review_impl_findings.md; diagnostics/rrtmg_overlap_all/DIRECT_MCICA_V100.md; diagnostics/rrtmg_overlap_all/README.md -->

### 2026-08-13: Correct Kessler timestep rain accounting and freeze its acceptance

**What.** The accepted Kessler candidate respected the declared vertical lower bound, initialized RAINNCV before split sedimentation, accumulated every split, and shared one rounded millimetre increment between RAINNCV and RAINNC. Under OpenACC, `__fmul_rn` enforced that rounding; an ordinary temporary had been recontracted into FMA by NVFORTRAN 25.9.

**Why.** The direct audit reproduced the upstream behavior that overwrote RAINNCV at each split. The first natural warm WRF fixture did not enter split sedimentation, so its exact baseline/candidate result failed to exercise the correction.

**Result.** Direct job 5565742 superseded job 5565350 and the older full-WRF source candidate. Its 30 declared relations passed, including exact same-target state and accumulated rain, a 32-call accumulation test, and the corrected timestep contract. Wet strict host/device comparison covered 28 records and 1,752 values with zero bound failures; observed maxima were absolute 1.46484375e-3, relative 9.896127768905624e-7 and 16 ULP. Controlled build 5565778 produced the final GPU executable `436c415f652dcb465886cf80961b4c3a63fc6538390ce4df382ef518500dacfc`. Calibration 5567027 and fresh acceptance 5567451 each ran 15 executions. The separate conservative stress fixture changed exactly 25 final-record RAINNCV cells from 0.059006208553910255 to 0.0590192973613739; every other variable and record, including RAINNC, remained exact. Natural warm baseline/fixed GPU outputs were exact across 324 field records and 29,350,038 values.

Performance job 5567563 separated B, the baseline GPU; H, the corrected host; and G, the corrected GPU. B to G measured 0.127690 s → 0.127475 s, ratio 0.998316; the later detailed packet retained -0.1684%, below the 0.00374 s baseline run range and therefore no measurable correction cost. H to G measured 0.204465 s → 0.128125 s, ratio 0.626635 and speedup 1.595824x; the later packet retained -37.3365%. The accepted source hash was `cb4a7543fc0a0c1ec38d21d754f100c1f8e90d72f3a190e818bfabaa4f5e1dca`. It remained a staged candidate at this milestone rather than an installed live-source correction.

**Records.** `diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md`; `diagnostics/microphysics_1_4_6_24/KESSLER_DIRECT_RESULT_5565350.md`; `diagnostics/microphysics_1_4_6_24/KESSLER_SHARED_INCREMENT_DIRECT_RESULT.md`; `diagnostics/microphysics_1_4_6_24/KESSLER_WRF_BUILD_AUDIT_5565778.md`; `diagnostics/microphysics_1_4_6_24/KESSLER_WRF_RESULT_5567027.md`; `diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md`.
<!-- src: diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md; diagnostics/microphysics_1_4_6_24/KESSLER_DIRECT_RESULT_5565350.md; diagnostics/microphysics_1_4_6_24/KESSLER_SHARED_INCREMENT_DIRECT_RESULT.md; diagnostics/microphysics_1_4_6_24/KESSLER_WRF_BUILD_AUDIT_5565778.md; diagnostics/microphysics_1_4_6_24/KESSLER_WRF_RESULT_5567027.md; diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md -->

### 2026-08-13: Establish active warm, cold and hail fixtures

**What.** Host activation pilot 5565413 used the pinned historical longwave executable on four V100s to exercise WSM5 and WSM7 before judging their new GPU implementations.

**Why.** A warm-only check had left frozen categories inactive, and WSM7 required actual hail formation and fallout rather than merely a nonzero initialized hail field.

**Result.** WSM5 warm and cold cases completed 360 s and 120 s with their required categories and precipitation active. WSM7 warm and cold cases completed 360 s and 720 s, with the cold run exercising cloud, rain, ice, snow, graupel, hail and every corresponding surface accumulator. Hail formed naturally from hydrometeor-free input: max(QHAIL)=7.285696920e-4 and max(HAILNC)=1.181691051. Every numeric output passed the finite-value and physical-bound checks. This was fixture evidence; it did not validate a new GPU port.

**Records.** `diagnostics/microphysics_1_4_6_24/HOST_ACTIVATION_RESULT_5565413.md`; `diagnostics/microphysics_1_4_6_24/VALIDATION_DESIGN.md`.
<!-- src: diagnostics/microphysics_1_4_6_24/HOST_ACTIVATION_RESULT_5565413.md; diagnostics/microphysics_1_4_6_24/VALIDATION_DESIGN.md -->

### 2026-08-13 to 2026-08-15: Complete and validate the WSM6 wrapper, core and radii bundle

**What.** WSM6 acceptance covered its wrapper/core/effective-radius bundle, optional-argument contracts, nonunit vertical bounds, active radar diagnostics and radius output. Direct job 5565443 and controlled producer 5565572 anchored the accepted source.

**Why.** The architecture audit had found incomplete optional-pair semantics, host effective-radius work and hidden core changes not represented by the parent gitlink. Initial whole-model tests also left radii zero because both radiation schemes were disabled.

**Result.** The corrected fixture enabled radiation choices 4/4 with RADT=1000 so radius work was active. Calibration 5566178 and fresh acceptance 5567501 each covered 40 runs, with exact same-arm repeats, rank/context comparisons and every radius launch region checked. Performance 5567895 separated H, the candidate host; B, the previous GPU implementation; and G, the candidate GPU. H to G yielded 2.86868x (-65.1408%), while B to G yielded 1.22220x (-18.1800%). Earlier zero-radius runs, source-line-based launch checks and the failed pre-science timing harness did not supply acceptance evidence. On August 15 the source-bundle manifest was reissued solely to reconcile physical path conventions; source content was unchanged and no experiment was rerun. The authoritative bundle hash became `1d132e601c37640c11cd56f12bfdb2c92927193e9163f6fb4ef59e2db6487648`. This closed the isolated bundle's evidence chain without establishing a combined production build.

**Records.** `diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md`; `diagnostics/microphysics_1_4_6_24/VALIDATION_DESIGN.md`; `diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md`.
<!-- src: diagnostics/microphysics_1_4_6_24/ARCHITECTURE_AUDIT.md; diagnostics/microphysics_1_4_6_24/VALIDATION_DESIGN.md; diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md -->

### 2026-08-13 to 2026-08-15: Port WSM5 and restore the reference temperature round trip

**What.** WSM5's maintained implementation gained a GPU path and flattened effective-radius work. The accepted correction restored the reference REAL divide/store/multiply/store temperature round trip before the radius calculation.

**Why.** The first cold implementation changed RE_SNOW after removing that apparently redundant rounding sequence. Normal pristine-versus-restructured host comparisons also conflated compiler FMA/layout changes with source attribution.

**Result.** Corrected direct V100 job 5568734, controlled build 5569394, 44-run calibration 5571042 and fresh 44-run acceptance 5571198 passed. Strict pristine-control versus corrected-host outputs were literal/all-variable exact in warm and cold regimes; normal pristine/host comparisons remained contextual evidence. The accepted source hash was `1624e24aabda0522729ac5c67a1232fa2be0e70f73a1b266af1c3431cbceddc3`. Performance job 5571396 measured candidate/reference ratio 0.5017317302, speedup 1.9930969873x and -49.826827% elapsed time. Job 5571390 had stopped before timing because its audit was at the wrong physical path, and calibration 5570877 had used the rejected normal-codegen exactness rule. The corrected chain was individually accepted, while live installation remained outside this milestone.

**Records.** `diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md`.
<!-- src: diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md -->

### 2026-08-13 to 2026-08-15: Port WSM7 and close cold/hail acceptance

**What.** The WSM7 GPU implementation explicitly materialized `temp_l=th*pii` before cold supersaturation arithmetic, preserving the pristine reference rounding. The corrected source was `a02692c94611cf17c2c97061bbf8c098030fb783a9551aba4f9f15502aa05649`.

**Why.** The superseded implementation, hash beginning `812184d6`, changed cold RE_SNOW in 827,554/970,299 cells by up to 10 ULP. The warm gate had not exposed that error.

**Result.** Direct job 5567442 passed its independent 237-file audit. Build 5567561 produced 41 kernels and 46 device functions, with a maximum of 130 registers and zero stack/local memory. Calibration 5567898 and fresh acceptance 5571039 completed; the latter closed with 40/40 runs and an audit covering 884 files, 14 strata, 5768 field records and 638126916 values. Performance job 5579776 used the 720-step cold/hail fixture, interleaving candidate host and GPU arms twice. It measured ratio 0.2762121212, speedup 3.6204059243x and -72.378788% elapsed time. Host and GPU run-median floors were 0.39198 s and 0.10925 s; block changes were -72.343% and -72.330%, against a host repeat span of 0.00700 s. The August 15 closure and accepted ledger entry superseded the same document's earlier running-job and unaccepted-ledger descriptions. The accepted candidate was still separate from live installation.

**Records.** `diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md`.
<!-- src: diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md -->

### 2026-08-15: Repair mixed-periodic corner state and rerun RRTMG acceptance

**What.** The overlap campaign exposed an uncovered X sweep over outer Y halos in `share/module_bc.F` when Y was MPI-decomposed. A private boundary repair was built together with the frozen RRTMG implementations, and all consumer gates were rerun.

**Why.** Decomposition job 5570596 failed `c5_r0_d1`, the overlap-mode-five, RNG-zero, decorrelation-option-one case, at two ranks despite passing the four-rank matrix. Only final QRAIN differed: 53/970,299 cells, maximum absolute difference 2.53520e-22. Forensic job 5571029 reproduced the difference and localized its first appearance to the outer north/east periodic corner; forced synchronization did not remove it.

**Result.** The compiled boundary oracle preserved all 16 unaffected outputs and changed exactly 272 target halo cells in each of the eight affected outputs, with no interior changes. Controlled build 5571391 passed with six arms, 584 archive members per arm and zero compilation during seven final relinks. Fresh normal gate 5579822 reproduced 92/92 reference rows. Boundary job 5579826 established numeric and literal identity at 1x2; decomposition job 5579824 passed all 9/9 host/both-device comparisons; strict matrix 5580381 completed 42 exact comparisons and 84 literal pair checks across 14 configurations.

Performance job 5579825 kept two different references separate. The historical pre-step-18 comparison at RNG zero measured 7.32568 → 2.23298 s, -5.09271 s (-69.518%); the final-source host-oracle comparison at RNG one measured 7.15264 → 2.21296 s, -4.93969 s (-69.061%). The already-device default mode changed only -0.766%, within noise. The `c5_r0_d1` timing row shared casper30 with the decomposition job and had an inflated 1.14790 s repeat floor, so it did not support an uncontaminated individual timing claim. The pre-step-18 comparator also retained its disclosed build/link-layout confound. Matrix attempts 5579823 and 5580088 ended without verdicts because of walltime and shared-node scheduling; the completed 5580381 matrix superseded them. The boundary repair remained private at this milestone.

**Records.** `diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md`; `diagnostics/rrtmg_overlap_all/PERFORMANCE.md`.
<!-- src: diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md; diagnostics/rrtmg_overlap_all/PERFORMANCE.md -->

### 2026-08-16: Record accepted component packets and commit overlap support

**What.** The integration record bound the four microphysics packets and repaired radiation packet to a source ledger and runtime references. RRTMG overlap/RNG support was committed as `ae17b88`.

**Why.** Successful experiments had used isolated scheme builds. A source manifest and explicit installation record were necessary to distinguish those results from a binary containing the entire accepted set.

**Result.** All 16 ledger rows became final: fourteen accepted and two accepted-existing-port. The packet binding passed for four schemes and six bound sources; the prerequisite manifest contained 26 records, and runtime references covered seven fixtures. The admission tooling passed seven positive paths and 64 negative mutations. Commit `ae17b88` contained seven files, 559 insertions and 55 deletions, with source bytes matching the repaired radiation build's pins. The record explicitly retained that no combined build had run and no accepted microphysics candidate or boundary repair had been installed. This more specific status qualified the contemporaneous project-header statement that all four microphysics ports had been validated. The runtime-table symlink was separately replaced with a byte-identical physical copy to satisfy the manifest renderer; it was not part of the radiation commit.

**Records.** `diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md`; `project_docs/PROJECT_LOG.md`.
<!-- src: diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md; project_docs/PROJECT_LOG.md -->

### 2026-08-16: Port and install the thermal-diffusion slab path

**What.** The slab scheme became a column routine, `SLAB_COL`, called by one horizontal kernel; surface diagnostics and slab-branch accumulation nests also moved to the device. The LES initializer gained guarded land/soil initialization, placed after skin and deep-soil temperatures were available. Commit `02d6e63900d9633c58934a8b15025d99b638a913` installed the four audited source files, with the GPU WRF arm and new initializer installed as the live executables.

**Why.** The slab path repeatedly accessed managed surface fields on the host. The ideal LES case also lacked initialized slab soil state, and its usual surface-flux setting would have left the energy-budget test degenerate.

**Result.** Direct host oracles were exact over eight cases; the device oracle in job 5617475 found residual EXP/POW differences rather than universal bit identity. Normal/strict differing-value totals were 650 and 253. Worst reported direct absolute effects included TSK/TSLB 3.05e-05 K, HFX 8.5e-04 W m⁻² and QFX 8.0e-11 kg m⁻² s⁻¹. Whole-model job 5618036 ran 20 cases at four V100s: all nine gated comparisons were exact, including the all-water device mask and both unchanged no-land-surface inputs. Device land results were reported separately; after 20 steps strict HFX differed by at most 5.20e-03 W m⁻² and QVAPOR by 1.86e-08 kg kg⁻¹. Decomposition job 5618126 passed all 6/6 required comparisons and showed the same cross-layout difference pattern in pre-port, restructured-host and GPU arms.

The authoritative performance job was 5618127, whose timed binaries were hash-bound to the model-gate arms and whose node was verified private. Candidate-host H measured 0.24466 s/step and candidate-GPU G 0.22655 s/step: −0.01812 s/step, −7.404001%, with an effect 27.4× the repeat span. This superseded the earlier interlock-free job 5618037's −7.384169% estimate. The initial audit passed 176 checks, and the post-commit audit passed 177 checks with zero failures. Build recovery also corrected stale Registry-generated files, an over-strict object-identity check and a module-loaded shell variable that had redirected work files; the failed build record was retained rather than relabelled successful.

**Records.** `project_docs/results/SLAB_PORT_RESULTS.md`; `project_docs/BENCHMARKS.md`.
<!-- src: project_docs/results/SLAB_PORT_RESULTS.md; project_docs/BENCHMARKS.md -->

### 2026-08-17: Port unified Noah and repair a capability test that bypassed every kernel

**What.** Unified Noah gained `NOAH_COL`, a device-callable SFLX tree of 29 routines, compile-time-bounded soil scratch, explicit parameter-table upload and host decoding of reduced error flags. The driver retained the upstream fallback for unsupported configurations. The LES initializer's Noah-only extension supplied land-use categories, soil state and genuine mixed land/water fixtures.

**Why.** The column core was suitable for independent execution, but optional arguments, static tables and unsupported branches needed explicit handling. Runtime path evidence proved essential: the first capability test rejected any present irrigation-channel argument even though the driver always supplied that array.

**Result.** Direct oracle 5621843 compared 24 cases and 46 fields. Both host transcription arms were exact; normal and strict device comparisons changed 55 and 37 values, respectively. Prognostic soil STC, SMC, SH2O and SMAV were exact. Strict maximum effects included T1 3.05e-05 K, SHEAT 7.32e-04 W m⁻² and ETP 4.27e-04 W m⁻²; the largest relative difference was 1.5e-05. A positive table-copy control moved 618 host values while the device result reproduced its original envelope exactly.

Whole-model job 5626319 reported 21 failures because all arms took the upstream fallback, making its 26 exact field comparisons vacuous. Replacing argument-presence rejection with a scan for nonzero channel activity produced controlled build 5629370. Job 5629393 then passed runtime-path and exact transcription checks but failed an exercise assertion that the upstream reference also could not satisfy. The corrected test compared positive activity signatures in both reference and GPU arms. Final job 5630684 passed 34 runs over eight fixtures and all 20 path checks; water-mask and null controls were exact, while active-land host/device differences were reported separately. Audit closure was 385 checks with zero failures after rejecting a stale harness snapshot and the auditor's duplicate false activity assertion.

Performance job 5630685 measured candidate-host 0.27708 s/step → candidate-GPU 0.19987 s/step on the all-land 400³ fixture: −0.07721 s/step = −27.866 %, an effect 39.4× the repeat span. The accepted arm hashes were recorded as H `428a7299` and G `e48fd4ac`. The four modified sources remained uncommitted in the result record. Additional fallback, sea-ice, decomposition and 600-step harness extensions were authored, but this report's closed model result remained the explicitly documented short-run campaign.

**Records.** `project_docs/results/NOAH_PORT_RESULTS.md`.
<!-- src: project_docs/results/NOAH_PORT_RESULTS.md -->

### 2026-08-19: Audit the remaining radiation host/device boundaries

**What.** A source audit at commit `afe3c7cc4f76c54fdbeff8ba371a1a00243155d1` traced the complete RRTMG call through `module_radiation_driver.F` and the longwave and shortwave scheme modules. All three audited sources were clean relative to that commit.

**Why.** The completed numerical-chain ports did not establish persistent residency for the entire WRF radiation call. The outer driver still touched cloud, hydrometeor and tendency fields on the host between device kernels.

**Result.** The audit confirmed GPU execution of the supported solver, atmospheric preparation, staging, scatter and McICA realization chains. It also identified the retained longwave device-to-host update and host output copy before device scatter, shortwave allocation/deallocation on every call, host daylight compaction and final host tendency accumulation. Cached random-number setup and decorrelation exponentials remained on the host for reproducibility. The active Noah radiation fixture used `radt=0`, meaning radiation every timestep. This was a source-level residency finding with no new phase-attribution timing; it did not establish that the complete call was host-free.

**Records.** `project_docs/reviews/RRTMG_GPU_DIAGNOSIS.md`.
<!-- src: project_docs/reviews/RRTMG_GPU_DIAGNOSIS.md -->

### 2026-08-19 to 2026-08-22: Build and repair the first integrated evaluation harness

**What.** The integrated correctness and performance harnesses bound source snapshots, compiler configuration, runtime inputs, numerical policies and scheduler scripts. Work repaired launcher-path length, package sealing, build-worktree preparation and clone-depth handling.

**Why.** No accepted CPU/GPU executable pair existed for an integrated comparison, and the mutable live binaries could not identify the tested source set. The harness itself then blocked execution: its bootstrap generated a 163-byte shebang against a retained 127-byte limit, and a staged read-only generated source prevented compilation.

**Result.** The shortened bootstrap passed its synthetic authorization test. A 61-file package sealer and preparation controls passed a default suite of 115 total = 108 pass + 7 expected gated skips; clone-context and compiler-query gates also passed without a real WRF compilation or run. The retained CPU build, job 5657659, exited 2 before producing either executable because `tools/gen_comms.c`, a 507-byte placeholder at mode 0444, could not be appended. No successful corresponding GPU build existed. At the August 22 stop, accepted CPU/GPU builds, integrated inputs, runs and correctness comparisons were all zero; performance scripts and jobs remained 0 of 27. The final candidate status was `CANDIDATE_NOT_ACCEPTED_DO_NOT_BUILD`. These were harness results, not integrated model acceptance.

**Records.** `diagnostics/integrated_correctness_20260819/HANDOFF_20260822.md`; `diagnostics/integrated_performance_20260819/REVIEW_HARNESS.md`.
<!-- src: diagnostics/integrated_correctness_20260819/HANDOFF_20260822.md; diagnostics/integrated_performance_20260819/REVIEW_HARNESS.md -->

### 2026-08-22: Replace the blocked harness with a direct snapshot and correct policy lookup

**What.** Path A, the direct CPU/GPU evaluation route, used one owner-writable source snapshot and separate CPU and V100 build arms differing in exactly three configure lines. Preflight corrected the numerical-policy key `refl_10cm` to the actual output name `REFL_10CM` in both policy and comparator.

**Why.** WRF generated source files inside its build tree, so the earlier read-only snapshot failed during source generation. The lowercase reflectivity key independently forced a missing-variable failure and assigned the actual field to the exact-comparison fallback category.

**Result.** The snapshot recorded HEAD `afe3c7cc4f76c54fdbeff8ba371a1a00243155d1`, 157 dirty paths, 2,853 lines of tracked changes, 7,405 files and 42 symlinks; its manifest hash was `6a69ea3fc9d1c4e580ff4f9cf93381f79f2ef8f80a74047a21867cd82b501877`. The CPU arm used `-DNOAH_HOST_ONLY`; the GPU arm used `-DWRF_OPENACC`, OpenACC and the V100 target. The policy correction changed no tolerance. The audit also found 99 floating variables falling through to exact comparison, radiation-tendency bounds of 1e-8 K/s and relative tolerance 1e-4 without retained empirical calibration for those fields, and eleven policy entries absent from the selected history output. These findings documented the comparison's limits before measured integration results existed.

**Records.** `diagnostics/pathA_20260822/README.md`; `diagnostics/pathA_20260822/POLICY_FINDINGS.md`.
<!-- src: diagnostics/pathA_20260822/README.md; diagnostics/pathA_20260822/POLICY_FINDINGS.md -->

### 2026-08-23: Isolate the integrated fixture's acoustic-step instability

**What.** CPU diagnostic job 5695434 ran four namelist variants of the seeded 400x400x100 LES on four MPI ranks for a 30-second test. `N1_tss6` used only `time_step_sound=6`; `N2_les` retained four acoustic steps and changed `c_s=0.18`, `c_k=0.10`, `mix_isotropic=1` and `tke_heat_flux=0.24`; `N3_tss5` used only five acoustic steps; `N4_allfour` combined six acoustic steps with those LES constants.

**Why.** The original namelist had failed in the earlier diagnostic after three timing records, with vertical-CFL diagnostics, maximum reported |W| 44.67 m/s, overflow and exit code 139. The follow-up separated acoustic substepping from the other configuration changes. It also repaired the diagnostic script's error handling after the earlier script had stopped before completing its test cells.

**Result.** `N1_tss6` and `N4_allfour` both completed 30 timing records with zero vertical-CFL lines, no overflow and exit code zero. `N2_les` failed after three records, with maximum reported |W| 63.6 m/s, overflow and exit code 139. `N3_tss5` failed after four records, with maximum reported |W| 4.81 m/s and exit code 139. Within this short diagnostic, six acoustic steps alone removed the observed failure; changing only the LES constants did not.

**Records.** `diagnostics/pathA_20260822/diag_narrow.pbs`; `diagnostics/pathA_20260822/diag_narrow.o5695434`; `diagnostics/pathA_20260822/diag_instability.o5695051`.
<!-- src: diagnostics/pathA_20260822/diag_narrow.pbs; diagnostics/pathA_20260822/diag_narrow.o5695434; diagnostics/pathA_20260822/diag_instability.o5695051 -->

### 2026-08-28: Complete the integrated runs and retain their failed comparison

**What.** Path A built the CPU and GPU arms in jobs 5744470 and 5744471 and ran the shared integrated input in jobs 5744803 and 5744804. The campaign combined WSM6, unified Noah, surface-layer physics and RRTMG on the 400x400x100, four-rank case.

**Why.** The earlier component oracles and short model gates did not measure accumulated differences in a single executable containing the selected physics chain.

**Result.** Both build markers passed. CPU `wrf.exe` was SHA-256 `210d1b8e3e5a343af9fbf0b786a101b3659e2b8ac83d52f489ccff5577ab0910`; GPU `wrf.exe` was `3a7576bc14ea8d8a6e6982f4b552d275cd09c841f0a864c1983540b0eb8be43d`. Both model runs reached 600 steps with zero CFL warnings and the WRF completion marker. Rank-zero device evidence included 7700 effective-radius launches, 7200 WSM6-core launches, 11600 longwave launches, 24000 shortwave launches and 1800 land-surface launches.

The GPU run validator returned `RUN_VALID`; the CPU validator returned `FAIL` for accelerator dependency/device-image evidence, although the preceding build inspection had found no CPU `.nv_fatbin`. The retained record did not reconcile those two checks. The all-field comparator returned `FAIL`, exit code one, with 61 findings. Selected final-output differences were recorded as follows; maxima retain the comparison JSON's precision, with units from the Registry.

| Field | Maximum absolute difference | Units | Elements outside policy | Compared elements |
|---|---:|---|---:|---:|
| GLW | 32.213714599609375 | W m-2 | 79683 | 159201 |
| SWDOWN | 125.957275390625 | W m-2 | 91160 | 159201 |
| RTHRATEN | 0.00068573282487705 | K s-1 | 9193722 | 15760899 |
| TSLB | 0.0133056640625 | K | 7378 | 636804 |
| SMOIS | 7.569789886474609e-06 | m3 m-3 | 1679 | 636804 |

CLDFRA and RAINNC also failed zero-support rules. Completion and later performance measurements therefore did not constitute an integrated CPU/GPU correctness pass. The subsequent periodic-boundary identity tests compared GPU revisions and did not supersede this failed integrated comparison.

**Records.** `diagnostics/pathA_20260822/README.md`; `diagnostics/pathA_20260822/drive_phaseB.log`; `diagnostics/pathA_20260822/results/gpu_job5744804/run/namelist.input`; `diagnostics/pathA_20260822/results/cpu_job5744803/run_validation.json`; `diagnostics/pathA_20260822/results/compare_20260828_021819/all_field_comparison.json`; `Registry/Registry.EM_COMMON`.
<!-- src: diagnostics/pathA_20260822/README.md; diagnostics/pathA_20260822/drive_phaseB.log; diagnostics/pathA_20260822/results/gpu_job5744804/run/namelist.input; diagnostics/pathA_20260822/results/cpu_job5744803/run_validation.json; diagnostics/pathA_20260822/results/compare_20260828_021819/all_field_comparison.json; Registry/Registry.EM_COMMON -->

### 2026-08-29: Port local periodic copies and prove halo identity

**What.** The Path A boundary port added twelve OpenACC directives to the periodic X/Y copy nests in `set_physical_bc2d` and `set_physical_bc3d`, including all four doubly-periodic corner nests. The source delta was +12 / −0 lines, entirely directives, with no arithmetic changes. The clean GPU binary was identified by hash prefix `44f9be87`, replacing the scored `3a7576bc` binary for the affected measurements.

**Why.** When one rank owned a whole horizontal direction, local periodic copies still accessed managed fields on the host. This contaminated the one- and two-GPU scaling points and produced apparent superlinear efficiencies. History output omitted halo cells, so field-output agreement alone could not validate the copy port.

**Result.** A dedicated 40×40×40, physics-disabled fixture dumped entire arrays after periodic operations. Reference/repeat and reference/ported comparisons were identical: 120 records, 8,782,500 elements and 35,136,240 bytes. The fixture contained active halo values, with 61 / 87 three-dimensional records having nonzero periodic halos and 0 / 87 violating the independently checked periodic identity. Compiler output identified all twelve kernels. A clean 30-step comparison at 200×200×100 on one GPU found 206/206 variables bitwise equal and whole-file identity for the 399 MB outputs. The timed runs completed 600 steps; the recorded CFL gate was zero. These established the copy port's identity against the preceding GPU binary. The four affected configurations were then remeasured; four- and eight-GPU measurements were retained from the original campaign.

**Records.** `diagnostics/pathA_20260822/bcport/BCPORT_RESULTS.md`; `diagnostics/pathA_20260822/PHASE_C_RESULTS.md`.
<!-- src: diagnostics/pathA_20260822/bcport/BCPORT_RESULTS.md; diagnostics/pathA_20260822/PHASE_C_RESULTS.md -->

### 2026-08-29: Correct the integrated scaling table and locate slow-node repeats

**What.** The revised performance record combined the original 27 valid runs with 15 post-boundary-port runs. Timing summed rank-zero main-step durations over steps 4–599, exactly 596 steps, excluding startup and the final history write while retaining the radiation calls at a one-minute cadence. Every repeat was retained.

**Why.** Local periodic host copies invalidated the original small-GPU baselines. A separate aggregation defect had rejected valid jobs because sorted exported shell-function bodies were mistaken for environment assignments. The one-GPU retest also required distinguishing a repeatable node effect from a code change.

**Result.** The environment parser was corrected after direct verification of all 27 runs' thread settings and absence of forbidden timing variables; its substantive assertions remained unchanged. The revised strong-scaling results were:

| Grid | GPUs | Median scored sum, s | s/step | Recorded speedup | Efficiency |
|---|---:|---:|---:|---:|---:|
| 400x400x100 | 1 | 2375.8 | 3.986 | 1.00x | 100 % |
| 400x400x100 | 2 | 1215.3 | 2.039 | 1.95x | 98 % |
| 400x400x100 | 4 | 640.1 | 1.074 | 3.71x | 93 % |
| 400x400x100 | 8 | 366.1 | 0.614 | 6.49x | 81 % |

The copy port changed one-GPU 400x400x100 from 8.139 to 3.986 s/step, a recorded 2.04x; two-GPU timing changed 2.238 → 2.039 s/step, 1.10x. The smaller weak-scaling cases changed 2.373 → 0.945 s/step at 200x200x100 on one GPU, 2.51x, and 1.381 → 1.017 s/step at 400x200x100 on two GPUs, 1.36x. The retained 800x400x100 eight-GPU point was 1.142 s/step. At 600x600x100, four GPUs measured 1334.1 s and 2.238 s/step, while eight measured 761.8 s and 1.278 s/step: recorded inter-node scaling of 1.751x and 87.6 % efficiency. Eight distinct GPU UUIDs across casper28 and casper08 confirmed rank binding. The software stack supported GPU-direct transport, but no retained transport trace proved RDMA use in these timed runs.

Six one-GPU repeats produced scored sums 2355.9, 2358.5, 2365.7, 2385.9, 2959.9 and 2960.7 s. Both slow repeats, jobs 5765423 and 5765647, ran on casper25 with the same binary, inputs and module records as the fast repeats. The all-repeat median was 2375.8 s, or 3.986 s/step; excluding that node gave 2362.1 s, 3.963 s/step and 1.27 % spread. The report retained the all-repeat value. Missing clock and under-load telemetry prevented identification of the node's underlying cause. The expanded six-repeat result superseded the earlier 3.957 s/step, 2.06x port speedup and 6.44x eight-GPU scaling with 3.986 s/step, 2.04x and 6.49x, respectively. The corrected Markdown tables superseded the aggregate JSON's unchanged pre-port scaling tables.

**Records.** `diagnostics/pathA_20260822/PHASE_C_RESULTS.md`; `diagnostics/pathA_20260822/bcport/BCPORT_RESULTS.md`.
<!-- src: diagnostics/pathA_20260822/PHASE_C_RESULTS.md; diagnostics/pathA_20260822/bcport/BCPORT_RESULTS.md -->

## Noah-MP: standalone GPU port, SoA conversion and WRF integration (2026-08-19 to 2026-09-14)

This era established the Noah-MP host baseline, built and verified a standalone OpenACC implementation, converted column state from array-of-structures (AoS) to structure-of-arrays (SoA), and integrated the specialized device path with upstream WRF fallback. Subsequent measurements corrected the host baseline, tested asynchronous history output, reduced wrapper copying, and distinguished accepted forcing-map changes from a rejected state-map change. Numerical equivalence, device differences, and performance were recorded under their respective test scopes.

### 2026-08-19: The LES baseline identified the column driver as the principal cost

**What.** An optional `NOAHMP_PROFILE` build and `WRF_NOAHMP_PROFILE=detail` runtime mode measured `NoahmpWRFmain`, wrapper input/output mapping, `NoahmpDriverMain`, and sampled `NoahmpMain` stages. Build job `5648097.casper-pbs` used NVHPC 25.9, CUDA 12.9 and V100 GPUs. Smoke job `5648129.casper-pbs` ran 100x100 horizontal cells, 100 levels and 20 steps; target job `5649134.casper-pbs` ran 400x400 horizontal cells, 100 levels and 120 steps on four ranks/V100s, discarding three warmup steps. The fixture used `sf_surface_physics=4`, warm all-land USGS conditions and the default Noah-MP options, including `opt_alb=2`.

**Why.** The campaign measured whether Noah-MP warranted a GPU port and whether instrumentation changed the result. The first and adjacent second land-column samples also separated initial allocation/setup from steady column work.

**Result.** All 16 target arms produced SHA256 `ef2d66b75a905726a1c48b50ba3d6eca6711b7dfa33b0a6daeecbbf5e8f853fb`; all detailed runs covered every rank and timestep and processed 159201 land columns with zero water or sea ice. Macro instrumentation changed step time from 2.934365 s to 2.946050 s (+0.3982%); enabling detailed timing changed 2.936585 s to 2.934040 s (-0.0867%), both below their repeat floors. The measured step was 2.934040 s, the Noah-MP call 2.664268 s (90.8518%), input mapping 0.170641 s, driver 2.456863 s, column loop 2.456105 s, output mapping 0.037172 s, and surface postprocessing 0.002813 s. The column loop occupied 99.970% of driver time. First-minus-second sample time was 0.532525 ms, only 0.0217% of max-rank driver time; fixed storage was justified by device legality rather than this setup cost. These were casper25 measurements: the later phase-10 remeasurement superseded the derived 61.71 us/column-step host anchor with 19.6578 us/column-step and the column-loop share with 0.65733.

**Records.** `diagnostics/noahmp_baseline/README.md`; `diagnostics/noahmp_baseline/RESULTS_2026-08-19.md`; `project_docs/results/PHASE10_TRACK_N_RESULTS.md`.
<!-- src: diagnostics/noahmp_baseline/README.md; diagnostics/noahmp_baseline/RESULTS_2026-08-19.md; project_docs/results/PHASE10_TRACK_N_RESULTS.md -->

### 2026-08-19: Representation, capability and initializer controls selected the device design

**What.** S0b was the initializer non-regression gate; S2 tested device-compatible representations; S3 screened their resources; S4a checked the default capability predicate and static call graph. Job 5650779 compared the two initializer guards for surface schemes 0, 1 and 2. Job 5650780 tested actual nested `NoahmpIO_type` descriptors, mixed fixed/allocatable column types, and fully fixed column storage on V100 with `cc70,mem:managed`.

**Why.** Unreachable allocatable members could still prevent device compilation, and a runtime-false option did not remove its callees from the device closure. The shared upstream host representation also had to retain unsupported physics.

**Result.** Initializer outputs were byte-identical for all three schemes. Managed nested IO/table fields passed mutations in both directions, but the mixed column type failed compilation with `NVFORTRAN-S-0155`; fully fixed storage compiled and ran. Private local fixed storage used 127 registers and a 3,936 B stack, compared with 64 registers and 0 B stack for persistent global storage; both had 0 B ptxas spills and identical checksum `1.0459219485504150E+007` with zero, finite and NaN inactive tails. The register occupancy upper bounds were 25% and 50%; hardware counters were unavailable with `ERR_NVGPUCTRPERM`. All 79 capability truth-table cases and 51 compiled rejection mutations passed. The raw call tree reached 104 routines, including 39 forbidden routines, with thirty allowed-to-forbidden edges across nine dispatch sources. The selected representation combined managed IO with a separate fixed persistent GPU column; production dispatch remained disabled.

**Records.** `diagnostics/noahmp_prepare/RESULTS_2026-08-19.md`.
<!-- src: diagnostics/noahmp_prepare/RESULTS_2026-08-19.md -->

### 2026-08-20: The complete default standalone column closure ran on V100

**What.** S4b specialized the allowed physics closure and S4c specialized the ten HRLDAS input/output transfer modules. C1 generated the fixed transfer boundary; C2 converted workspaces; C3 replaced device stop/I/O paths with status propagation; C4 packed immutable parameters; C5 established persistent fixed state and device routines. The implementation retained separate physics-only and complete transfer/physics/transfer execution modes, with device preparation kernels and host capability/calendar handling.

**Why.** The device needed a statically legal default closure while preserving upstream host physics and a checkable boundary between forcing, parameters, state and outputs.

**Result.** The S4c closure reached 72 procedures in 78 modules with zero forbidden or unresolved dependencies. C1 covered 350 boundary fields; C2 transformed 66 allocatable declarations, comprising 50 local and 16 dummy workspaces. C3 supplied ten status codes, nine fatal codes and nine transformed reached stop/I/O sites. C4 packed 109 fields, 2,296 elements and 9,184 bytes. C5 covered 160 fixed components, 527 fixed array elements and 784 reached state paths, including 434 beyond the transfer boundary; 75 reached Noah-MP procedures received device annotations. Source was pinned to `5da0b241e48ecfd9a2a1bd667ed554765856d589`, with table SHA256 `211649cf09e11081637003e0f185172e90d362cdde701ed4bae1d324c6c4b541`. GNU host comparisons, OpenMP race controls, replay and NVHPC host exactness passed. This completed standalone execution for the frozen capability; no WRF dispatch was enabled.

**Records.** `diagnostics/noahmp_prepare/README.md`; `diagnostics/noahmp_standalone/RESULTS_2026-08-20.md`; `diagnostics/noahmp_standalone/README.md`.
<!-- src: diagnostics/noahmp_prepare/README.md; diagnostics/noahmp_standalone/RESULTS_2026-08-20.md; diagnostics/noahmp_standalone/README.md -->

### 2026-08-20: Strict execution, vector length and numerical scope were established

**What.** Strict V100 job `5660230.casper-pbs`, optimized job `5659608.casper-pbs`, ABI job `5659854.casper-pbs`, and vector study `5659607.casper-pbs` exercised the complete standalone port under NVHPC 25.9 and CUDA 12.9. Strict device flags included `cc70,nofma,noflushz` and IEEE binary32.

**Why.** The campaign distinguished exact representation changes from CPU/device arithmetic differences and measured whether host packing or device execution dominated.

**Result.** Physics-only and full-column GPU results were bit-identical for 3,840 warm, 30,720 mixed and 92,160 replay values; repeated full-column execution was deterministic. CPU/device replay had 60,204 of 92,160 exact values and zero failures under the explicit 24-field policy; the largest strict replay difference was `hfx=0.5403061 W m-2`, inside `0.5 + 0.005*|reference|`. All 25 executions preserved the 9,208-byte column-state guards and 56-byte status guards, and six preparation cases passed 108/108 exact checks. Strict/optimized replay had 58,412/92,160 exact values, so optimized arithmetic was not treated as identical. Vector lengths 32, 64, 128 and 256 were exact; their kernel throughputs were 390,144, 370,265, 365,080 and 364,221 column-steps/s, selecting length 32. At 8,192 columns × 30 steps, strict full-column measured time was 0.6329501 s (388,277 column-steps/s), versus 1.6468073 s (149,234 column-steps/s) with host pack/unpack. The single-core GNU reference was 0.8011370 s (306,764 column-steps/s); C8 subsequently replaced that performance framing with a matched full-node CPU comparison.

**Records.** `diagnostics/noahmp_standalone/RESULTS_2026-08-20.md`; `diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md`.
<!-- src: diagnostics/noahmp_standalone/RESULTS_2026-08-20.md; diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md -->

### 2026-08-20: Profiling led to the exact four-stage C6 optimization

**What.** C6 tested full-column batching, hoisted immutable configuration, explicit resident state with selective IO, and an exact-order scalar/unrolled four-layer `SoilMoistureSolver`. Accepted timing job `5662385.casper-pbs` and post-change routine-profile job `5662449.casper-pbs` followed timeline job `5661452.casper-pbs` and routine-profile job `5662052.casper-pbs`.

**Why.** Host pack/unpack consumed 0.8107574 s, or 49.23% of the physics-only path. The full-column kernel then dominated GPU time, while the initial routine profile assigned 15.078% exclusive cycles to the soil solver and identified repeated configuration work.

**Result.** All 13/13 strict staged comparisons and 4/4 post-change profiler comparisons were bit-identical. At 8,192 columns × 30 steps, strict kernel/end-to-end throughput changed from 395,855 / 345,948 to 531,051 / 450,270 colsteps/s, giving 1.342× / 1.302×; optimized throughput changed from 393,771 / 344,546 to 514,814 / 438,112 colsteps/s, giving 1.307× / 1.272×. Hoisting and residency alone were slower: strict stage-2 kernel/end-to-end ratios were 0.980× / 0.983× and stage-3 ratios were 0.959× / 0.972×. The solver preserved statement order and caller subcycling; its exclusive cycle share fell to 0.084%, the fused kernel retained 132 registers, and stack size changed from 592 to 576 bytes. `WaterMain` and `SnowpackHydrology` then accounted for 46.899% and 29.752% exclusive instrumented cycles. Failed jobs 5662377, 5662381 and 5662383 stopped on mapping/presence defects; profile attempts 5662445 and 5662448 stopped on harness guards. Later C8 and SoA measurements superseded the inference that the snow cycle share established a throughput bottleneck.

**Records.** `diagnostics/noahmp_standalone/RESULTS_2026-08-20.md`; `diagnostics/noahmp_standalone/C6_OPTIMIZATION_RESULTS_2026-08-20.md`; `diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md`.
<!-- src: diagnostics/noahmp_standalone/RESULTS_2026-08-20.md; diagnostics/noahmp_standalone/C6_OPTIMIZATION_RESULTS_2026-08-20.md; diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md -->

### 2026-08-21: C7 made preparation and the IO parent persistent

**What.** C7 added standalone stage 5, retaining the `NoahmpIO_type` parent and preparation arrays in explicit data regions. Immutable preparation values were computed once; `julian` and `calculate_soil` were selectively refreshed. Job `5663420.casper-pbs` compared stages 4 and 5 on a V100 32 GB.

**Why.** C6 still incurred repeated parent-descriptor and preparation mapping work despite persistent column physics state.

**Result.** Three comparisons covered 102,144 field values with zero tolerance and zero failures, including a 256-column × 1,440-step final-state comparison. All 26 exact/performance executions passed guards. Five paired runs per build used 8,192 columns, 60 warmup steps and 1,440 measured steps. Optimized preparation changed from 0.338881 s to 0.192246 s and measured total from 26.797222 s to 26.682311 s; strict preparation changed from 0.336342 s to 0.194842 s and total from 26.452584 s to 26.341020 s. Paired preparation speedups were 1.73705x optimized and 1.75536x strict, but end-to-end speedups were only 1.00216x and 1.00185x, within variability. The trace removed 6,342 + 4,465 us of implicit fused-kernel parent copyin/copyout while adding 1,006 us of selective updates. Stage 5 was retained as exact mapping infrastructure; stage 4 remained the performance baseline.

**Records.** `diagnostics/noahmp_standalone/C7_PERSISTENT_IO_RESULTS_2026-08-21.md`.
<!-- src: diagnostics/noahmp_standalone/C7_PERSISTENT_IO_RESULTS_2026-08-21.md -->

### 2026-08-21: C8 corrected batch sizing and a host forcing-update defect

**What.** C8 was the expanded standalone measurement campaign. Jobs `5668417.casper-pbs` and `5678526.casper-pbs` swept GPU column counts; the latter repeated the sweep after the harness moved `trim(scenario)` out of the per-column forcing-update loop.

**Why.** Earlier performance batches supplied too few thread blocks to the V100, and host string work obscured end-to-end throughput at larger sizes.

**Result.** Both jobs passed 36/36 runs. The corrected strict stage-4 measurements were:

| Columns | Kernel colsteps/s | End-to-end colsteps/s |
|---:|---:|---:|
| 4,096 | 470,582 | 423,549 |
| 8,192 | 547,615 | 504,891 |
| 16,384 | 650,393 | 590,392 |
| 32,768 | 484,729 | 460,265 |
| 65,536 | 704,458 | 656,451 |
| 131,072 | 830,935 | 767,700 |

The change from 8,192 to 131,072 columns raised kernel throughput 1.517x without changing physics. Non-kernel time fell from 1.06 s to 0.39 s after the harness fix; pre-fix end-to-end figures were superseded by the repeated jobs. The 32,768-column dip reproduced across jobs and compiler variants. The later SoA sweep removed that dip and superseded the unsaturated-curve interpretation of the AoS measurements.

**Records.** `diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md`; `diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md`.
<!-- src: diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md; diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md -->

### 2026-08-21: Fixture permutations tested the class-divergence explanation

**What.** C8 added `patchy`, an exact permutation of the interleaved `mixed` fixture with one class per warp, and `snowy`, the deep-snow class in every column. Jobs `5672202.casper-pbs` and `5678312.casper-pbs` ran the pre-fix and post-fix scenario campaigns.

**Why.** The routine-cycle profile had suggested that interleaved snow/state classes might impose substantial divergence cost.

**Result.** Each job passed 48/48 runs and 2/2 regression comparisons. The 512-column × 20-step permutation check compared 245,760 fields with zero mismatches, while identity pairing correctly failed; a 320-column patchy request was rejected. Across jobs, patchy/mixed throughput ratios ranged from 0.9866 to 1.0666, and strict 8,192-column ratios changed sign around unity, from 1.0158 to 0.9871. Snowy was 2-6% faster than mixed, while warm/mixed ratios were 0.9746-1.0048. The measurements did not establish class divergence as a material throughput cost, and the class-bucketing rationale was rejected. Instrumented cycle consumption was retained as a measurement, without treating it as an interchangeable estimate of removable wall time.

**Records.** `diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md`.
<!-- src: diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md -->

### 2026-08-21: CPU thread scaling replaced the single-core comparison

**What.** C8 CPU jobs `5669920.casper-pbs` and `5672206.casper-pbs` measured thread scaling and a non-OpenMP serial control on a 36-core Casper node. The latter used seven repeats, `OMP_PROC_BIND=close` and `OMP_PLACES=cores`.

**Why.** The earlier single-core reference did not measure the CPU resources of the GPU host node.

**Result.** All eight thread counts were bit-identical to serial execution. At 131,072 columns, the non-OpenMP core produced 155,052 column-steps/s; one, nine, eighteen and thirty-six OpenMP threads produced 128,153, 816,989, 1,405,510 and 2,460,337 column-steps/s. The matched V100 end-to-end result was 767,700 column-steps/s, making the CPU node 3.20x faster. At 8,192 columns the corresponding GPU/node rates were 504,891 / 1,347,142, or 2.67x. The OpenMP serial path was 0.82x the non-OpenMP control, and per-step allocation in the parallel driver was recorded as part of that measured implementation. Later SoA and four-GPU campaigns improved the GPU comparison; these figures remained the CPU reference rather than evidence of a measured four-GPU result.

**Records.** `diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md`.
<!-- src: diagnostics/noahmp_standalone/C8_MEASUREMENT_RESULTS_2026-08-21.md -->

### 2026-08-30: The conversion report recorded the rejected register-cap sweep

**What.** C9 was the `maxregcount` sweep recorded before the SoA conversion. Job `5765421.casper-pbs` tested unrestricted registers and caps of 128, 112, 96, 80 and 64 at 8192 and 131072 columns.

**Why.** The fused kernel's register footprint had suggested that increasing the register-based occupancy bound might improve throughput.

**Result.** All 36 runs succeeded and exactness mismatches were zero. The 131072-column results were:

| Register cap | Registers | Register occupancy bound (%) | Stack, bytes | Kernel column-steps/s | End-to-end column-steps/s |
|---|---:|---:|---:|---:|---:|
| Unrestricted | 132 | 23.44 | 576 | 830078.017 | 767569.561 |
| 64 | 64 | 50.00 | 584 | 496432.786 | 473375.989 |

The cap of 64 raised the occupancy bound while reducing kernel throughput to a ratio of 0.598056. The unrestricted build was retained. These were calculated resource bounds, not measured achieved occupancy; the subsequent post-SoA scaling campaign independently found little remaining batch-size headroom.

**Records.** `diagnostics/noahmp_standalone/SOA_CONVERSION_RESULTS_2026-08-30.md`; `diagnostics/noahmp_standalone/noahmp_c9_maxregcount.o5765421`; `diagnostics/noahmp_standalone/results/c9_maxregcount_gpu_5765421.casper-pbs/c9_summary.tsv`; `diagnostics/noahmp_standalone/results/c9_maxregcount_gpu_5765421.casper-pbs/c9_resources.tsv`; `diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md`.
<!-- src: diagnostics/noahmp_standalone/SOA_CONVERSION_RESULTS_2026-08-30.md; diagnostics/noahmp_standalone/noahmp_c9_maxregcount.o5765421; diagnostics/noahmp_standalone/results/c9_maxregcount_gpu_5765421.casper-pbs/c9_summary.tsv; diagnostics/noahmp_standalone/results/c9_maxregcount_gpu_5765421.casper-pbs/c9_resources.tsv; diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md -->

### 2026-08-30: All column-state fields were converted to SoA

**What.** Nine generated stages converted forcing, biochemistry, configuration, water and energy scalars, followed by their arrays. The conversion retained the physics arithmetic and excluded `GridIndexI`/`GridIndexJ` from converted storage.

**Why.** The AoS access pattern limited throughput once enough columns were available; the conversion moved neighboring columns' field accesses into coalesced arrays.

**Result.** All 784 fields were converted through 3,496 reference rewrites and 2,257 body rewrites, totaling 5,753 line edits. Every stage reproduced the 74,641,117-byte CSV with MD5 `d6d92ffb318070873bbe224f5bc9fe5c` at 4,096 columns × 30 steps. Independent parsing found zero residual convertible AoS references and matched 133 declarations to 133 index captures. Performance job `5772586.casper-pbs` measured 1,113,964 kernel and 997,315 end-to-end col-steps/s at 131,072 columns, or 1.341x and 1.299x the accepted C8 baseline; at 8,192 columns the ratios were 1.004x and 0.996x. Gates caught absent device descriptor refreshes, the configuration initializer resetting its own index, and unconverted harness writes. Generated descriptor refreshes, entry-time `soa_icol_` capture and mirrored harness assignments corrected those defects. The report's 9,208-byte struct-size statement was later corrected to 4,604 B; that correction did not alter the byte-identity or throughput results.

**Records.** `diagnostics/noahmp_standalone/SOA_CONVERSION_RESULTS_2026-08-30.md`; `project_docs/plans/PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md`.
<!-- src: diagnostics/noahmp_standalone/SOA_CONVERSION_RESULTS_2026-08-30.md; project_docs/plans/PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md -->

### 2026-08-31: Separate-memory attempts exposed mapping defects without producing a working arm

**What.** Four `mem:separate` variants tested the accepted SoA tree, narrowed guarded column-state sections, explicit creation of 782 SoA components, descriptor-refresh removal, and the persistent-parent stage-5 path. Managed controls ran alongside them.

**Why.** The campaign tested whether managed-memory behavior explained the residual kernel cost and whether the existing mapping was valid under separate memory.

**Result.** The flag-only build compiled but stopped on a partially present `column_state(:)`. Narrowing `present` sections corrected that defect and reproduced the accepted MD5 `d6d92ffb318070873bbe224f5bc9fe5c` in three managed controls, but the separate-memory arms then failed with `CUDA_ERROR_ILLEGAL_ADDRESS`. Explicit component creation and parent/descriptor variants did not produce a working separate-memory execution. Jobs 5777357, 5777824, 5778202 and 5778228 retained managed PASS / separate FAIL results. Unified-memory tracing in job 5777358 measured 18,286 GPU faults, 5,889 CPU faults and 1,511 / 690 MB host-to-device/device-to-host migration at 131,072 columns; the fused-kernel median launch was 117.21 ms and the maximum was 292.39 ms. Memory operations totaled 268 ms against 3,994 ms of kernel time, 6.3% with overlap. The recorded managed-memory cost was predominantly initial first touch, not a demonstrated large steady-step gain available from changing the flag.

**Records.** `diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md`.
<!-- src: diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md -->

### 2026-08-31: Post-SoA profiling changed the hotspot interpretation

**What.** Job 5777338 swept column counts after SoA, while jobs 5777596 and 5778190 profiled the reached routines at small and large batches. The large profile used 70 routines and 80 call sites.

**Why.** The earlier snow/water attribution and unexplained AoS throughput dip needed measurement on the converted representation.

**Result.** The scaling campaign completed 36/36 runs; the curve no longer had the 32,768-column dip. Throughput at 131,072, 196,608 and 262,144 columns was 1,109,492, 1,164,238 and 1,179,622 col-steps/s. Profile job 5778190 passed 7/7 zero-tolerance comparisons. At the small comparison point, `SnowpackHydrology` changed from 29.752% to 0.113% exclusive cycles while `WaterMain` changed from 46.899% to 66.832%; at 131,072 columns `SoilWaterTranspiration` measured 15.746% exclusive with 8.33x cycle inflation. The interpretation of the routine profile was subsequently limited by the September work-removal experiment, which measured only 1.7% benefit from removing routines attributed a much larger cycle share. The later same-workload node check also withdrew this report's casper25 degradation assumption for the standalone kernel: casper29 was 3.3% slower at 8,192 columns and identical at 131,072.

**Records.** `diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md`; `diagnostics/noahmp_standalone/A1_A2_RESULTS_2026-09-02.md`.
<!-- src: diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md; diagnostics/noahmp_standalone/A1_A2_RESULTS_2026-09-02.md -->

### 2026-08-31: A targeted division experiment returned a null result

**What.** Job 5784156 applied `-gpu=fastmath` only to `SoilWaterTranspirationMod.F90` in a diagnostic build, retaining the reference profiler and other compilation units.

**Why.** The newly measured transpiration cost prompted a test of whether strict single-precision division caused its large-batch cycle inflation.

**Result.** PTX showed 25 of 29 divisions converted from `div.rn.f32` to `div.full.f32`, leaving four strict divisions; the `WaterMain` control retained all 55 strict divisions. At 131,072 columns, the transpiration share changed from 15.305% to 14.897%, while its inflation changed from 8.07x to 8.28x. Whole-kernel inflation changed from 1.508x to 1.540x. Six runs completed; no exactness gate was claimed because the diagnostic deliberately changed arithmetic. The division-bottleneck explanation was rejected. An earlier scan reporting zero remaining strict divisions was corrected to four after both matching device functions were inspected.

**Records.** `diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md`.
<!-- src: diagnostics/noahmp_standalone/MEMSEP_AND_HOTSPOTS_2026-08-31.md -->

### 2026-09-02: Removing and duplicating initialization work refuted the instruction-issue hypothesis

**What.** Standalone A1 removed the `EnergyVarInitDefault` and `WaterVarInitDefault` bodies in a timing-only STUB build; A1b duplicated their calls in an exact DUP build. Jobs 5809727 on casper36 and 5810061 on casper29 compared each treatment with the accepted REF executable in the same allocation.

**Why.** Static instruction counts had attributed much of the code to integer/address operations and suggested that reducing that stream could accelerate the kernel.

**Result.** STUB removed 64,936 instructions, 37.05% of the 175,256-instruction reference, while changing exactly two function bodies. At 131,072 columns, mean kernel time changed from 3.525231 s to 3.467337 s, or 1.0167x; end-to-end time changed from 3.906 s to 3.849 s, or 1.0148x. DUP preserved bit identity and changed driver calls from 19 to 21; kernel means were 3.519221 s and 3.519175 s, a 1.0000x ratio. The reference SHA256 was `f224f4f5dd8a4e6d0755195285b7e87770fdcdc4b5dbdad7c486e73fc572d20d`. The symmetric controls rejected instruction issue as the binding constraint and limited the measured all-default-removal benefit to 1.7%. The earlier 20.58% cycle attribution for initialization/transfer was not retained as a wall-time opportunity.

**Records.** `diagnostics/noahmp_standalone/A1_A2_RESULTS_2026-09-02.md`.
<!-- src: diagnostics/noahmp_standalone/A1_A2_RESULTS_2026-09-02.md -->

### 2026-09-02: Four concurrent V100s demonstrated standalone node scaling

**What.** Standalone A2 was the one-versus-four-GPU scaling measurement, distinct from the later phase-12 state-map experiment. Job 5809355 on casper29 used the accepted executable unchanged, with four distinct GPU UUIDs in the concurrent phase.

**Why.** Earlier GPU/CPU comparisons used one GPU against the complete CPU node and had not measured concurrent GPU contention.

**Result.** At 131,072 columns, kernel throughput changed from 1,115,113 to 4,431,881 col-steps/s, a 3.974x speedup and 99.4% of linear. End-to-end throughput changed from 1,006,608 to 3,966,529 col-steps/s, a 3.941x speedup and 98.5% of linear. Per-GPU slowdown was 0.07%, inside the 1.4% repeat spread. Against the existing 2,460,337 col-steps/s CPU-node reference, four V100s were 1.612x faster; one GPU was 1.232x the nine-thread CPU rate of 816,989 col-steps/s. This supplied a measured node comparison for the standalone implementation before WRF integration.

**Records.** `diagnostics/noahmp_standalone/A1_A2_RESULTS_2026-09-02.md`.
<!-- src: diagnostics/noahmp_standalone/A1_A2_RESULTS_2026-09-02.md -->

### 2026-09-03: The host cost matrix separated compiler, representation and managed-memory effects

**What.** Job 5818403 on casper36 ran eight CPU-only binaries, warm and mixed fixtures, and three interleaved repeats on one core. Arms a1/a2 were GNU `-O3` with fixed C5/upstream trees; b1/b2 were NVHPC `-O3`; c1/c2 were NVHPC `-O2`; d1/d2 added managed-memory compilation to the latter pair.

**Why.** The original WRF column-loop cost was substantially above standalone timing, and the campaign measured which build and source differences reproduced that gap.

**Result.** Warm costs were 8.169 / 10.504 us/column-step for a1/a2, 12.064 / 13.664 for b1/b2, 12.875 / 14.716 for c1/c2, and 13.283 / 21.761 for d1/d2. Adding managed memory cost 1.48x warm and 1.46x mixed on upstream, compared with 1.03x and 1.09x on C5; the latter had removed 160 runtime state allocations. The same-node standalone reference corrected the earlier total-gap statement from 9.57x to 7.55x. At the then-used 61.71 us WRF anchor, build/tree accounted for 2.66x and left a reported 2.84x residual. The three-repeat CPU spreads were 15-20%, and the optimization-level effect crossed unity. Phase 10 later superseded the residual claim: its corrected WRF anchor was 19.6578 us/column-step and the residual against the remeasured matching build was 1.089x.

**Records.** `diagnostics/noahmp_standalone/COST_DECOMP_RESULTS_2026-09-03.md`; `project_docs/results/PHASE10_TRACK_N_RESULTS.md`.
<!-- src: diagnostics/noahmp_standalone/COST_DECOMP_RESULTS_2026-09-03.md; project_docs/results/PHASE10_TRACK_N_RESULTS.md -->

### 2026-09-03: W0 proved the pre-port source and exposed unsafe profiler patch placement

**What.** W0 was the carrier/baseline reconstruction stage. It implemented a live-tree verifier, port-carrier generator and preparation script, testing the source tree against pinned upstream plus the existing profiler carrier.

**Why.** Noah-MP occupied a gitlink, and its populated working-tree contents needed independent provenance before transplantation into WRF.

**Result.** The verifier scanned 568 non-directory live entries, separately identified 320 generated products, and proved all 248 source entries against upstream `5da0b241e48ecfd9a2a1bd667ed554765856d589`. Only the four profiler files differed, and reverse reconstruction had zero byte mismatches under the explicit one-file CRLF normalization. A one-byte corruption was rejected before overwrite, while repeated preparation of the known post-state was idempotent. A patch dry run accepted 29/29 old profiler hunks, yet 28/29 placements were semantically wrong against the converted text. The existing hunks were therefore rejected for direct reuse, despite their successful patch exit. This stage changed no live physics source and produced no final port carrier.

**Records.** `diagnostics/noahmp_port/W0_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/W0_RESULTS.md -->

### 2026-09-04: W1/W2 closed provenance and separated packed indices from WRF coordinates

**What.** W1 audited the transplant chain; W2 regenerated the SoA sources with `ColumnIndex` as the packed-column subscript while retaining `GridIndexI` and `GridIndexJ` for WRF IO addresses. C10 removed the dead forcing, energy, water and biochemistry AoS components while retaining configuration.

**Why.** The manifest inherited by S9, the final water-array conversion stage, covered only specialization records. Two allocation-module hashes from S1, the forcing-scalar conversion stage, omitted a descriptor-refresh overlay. Reusing a physical grid index as a packed-column index was also unsuitable for WRF tiles.

**Result.** The initial W1 audit proved 146 of 148 changed files and rejected two stale S1 records. Regenerating the chain closed those records: all 17 directed edges were checked, all 148/148 changed files had provenance, and `chain_unproven=0`. All 128 generated conversion files were regenerated, with IO coordinate expressions preserved. Jobs 5824340 and 5824449 independently passed the reindex and dead-AoS gates; each produced the 74,641,117-byte CSV with MD5 `d6d92ffb318070873bbe224f5bc9fe5c`. The original description of five removed components was corrected to four because `config` remained live. W2A, the source-only reindexing report, did not itself claim compilation; the subsequent runtime gates supplied that evidence.

**Records.** `diagnostics/noahmp_port/W1_RESULTS.md`; `diagnostics/noahmp_port/W2A_RESULTS.md`; `diagnostics/noahmp_port/W3_ARCHITECTURE.md`; `diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md`.
<!-- src: diagnostics/noahmp_port/W1_RESULTS.md; diagnostics/noahmp_port/W2A_RESULTS.md; diagnostics/noahmp_port/W3_ARCHITECTURE.md; diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md -->

### 2026-09-04: WRF transfer rebasing and a separate GPU namespace preserved upstream fallback

**What.** W3-0 examined same-binary fallback; W3-1 rebased transfers from HRLDAS to WRF; W3-2 generated the `NoahmpGpu*` module namespace with shorter `Gpu*` source/object basenames. Canonical `NoahmpIOVarType::NoahmpIO_type` was the shared boundary, while the two internal physics types remained separate.

**Why.** The specialized tree had removed dispatch paths needed by unsupported configurations. Its names collided with 157 modules in WRF's actual build list; separate module directories or archives did not remove linker-symbol collisions.

**Result.** The architecture experiment found silent `.mod` overwrite during compilation and multiple definitions at final link. The generated GPU projection prefixed 159 modules, shared three and omitted five input modules from its output. Audits recorded 618 tree and 119 project `use` rewrites with zero protected comment/string rewrites. A forced mixed-flavor archive linked successfully. Long generated filenames had crashed NVFORTRAN 25.9, so short basenames were retained; a second compiler defect required relocating an unchanged initialization routine into a separate generated harness module. No new warning class appeared. Jobs 5824630 and 5824997 passed the transfer-rebase and namespace runtime gates with MD5 `d6d92ffb318070873bbe224f5bc9fe5c`. The namespace change therefore preserved the accepted standalone output while allowing complete upstream fallback to coexist.

**Records.** `diagnostics/noahmp_port/W3_ARCHITECTURE.md`; `diagnostics/noahmp_standalone/soa_c10/W3_2_NAMESPACE_RESULTS.md`; `diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md`.
<!-- src: diagnostics/noahmp_port/W3_ARCHITECTURE.md; diagnostics/noahmp_standalone/soa_c10/W3_2_NAMESPACE_RESULTS.md; diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md -->

### 2026-09-05: Mixed-mask fixture defects were corrected and checked in rebuilt WRF

**What.** The fixture campaign applied changes in `dyn_em/module_initialize_ideal.F` and `share/output_wrf.F`, then incrementally rebuilt an isolated CPU tree and ran six `fix4_*` fixtures. Job `5830810.casper-pbs` ran on crhtc66 with one MPI rank and one OpenMP thread.

**Why.** The mixed and sea-ice selectors had produced all-land runtime masks, and `ISICE` metadata was stale. Those fixtures could not establish GPU mask or fallback coverage in that state.

**Result.** Every initializer and 20-second WRF run exited zero. On the 99x99 mass grid, the mixed fixture changed from 9801 / 0 / 0 land/water/ice cells to 3267 / 3267 / 3267; pure sea ice changed from 9801 / 0 / 0 to 0 / 0 / 9801. Land remained 9801 / 0 / 0 and water remained 0 / 9801 / 0. `ISICE` changed from 0 to 24 in every initial file. The verifier classified the final runtime history record, rather than inferring masks from selector arithmetic, and passed all cases. This was CPU fixture evidence; GPU packing was checked separately.

**Records.** `diagnostics/noahmp_port/fixtures/FIXTURE_RESULTS.md`; `diagnostics/noahmp_port/fixtures/REBUILD_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/fixtures/FIXTURE_RESULTS.md; diagnostics/noahmp_port/fixtures/REBUILD_RESULTS.md -->

### 2026-09-05: W3 authored the WRF dispatcher and transactional host replay

**What.** W3 introduced `NoahmpGpuDriverMod.F90` and a rewritten `NoahmpDriverMainMod.F90`. It retained byte-preserved upstream preparation and host-loop regions, constructed a packed land-column list, cached configuration and parameters, and launched the device column loop at vector length 32.

**Why.** WRF required physical tile coordinates, domain ownership, open-water handling and upstream fallback beyond the standalone fixture. Failed device status also had to leave inputs available for an upstream column replay.

**Result.** The static audit passed 27 capability controls and 51 envelope inputs, preserved all 109 parameter assignments, and checked that `ColumnIndex` was assigned before the first converted call. A deliberate replacement of that assignment with `GridIndexI` was rejected. The conservative source boundary mapped 201 IO arrays and returned 168 arrays, rather than the standalone oracle's twenty outputs. Warnings and fatal statuses skipped output transfers and selected host replay after data-region exit. Unsupported tiles entered the original host loop; concurrent OpenMP teams were rejected by the capability adapter. The staged sources were 1,536 and 315 lines. This was a source-audit result, with no compilation or runtime equivalence claimed at this stage.

**Records.** `diagnostics/noahmp_port/w3_driver/W3_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/w3_driver/W3_RESULTS.md -->

### 2026-09-05: W4 reconciled persistent residency with WRF's output boundary

**What.** W4 audited the dispatcher transfer inventory; W4b changed IO mappings to per-domain residency; W4c classified WRF readers and revised ordinary-step transfers. Residency records used the canonical IO owner, with explicit finalization before storage reuse.

**Why.** W3's call-lifetime mapping did not preserve C7 residency. Conversely, the standalone transfer cadence omitted host-visible WRF inputs, accumulated outputs and diagnostics.

**Result.** W4 found zero missing required transfers but failed with 27 contract findings. W4b eliminated all nineteen lifetime findings, yet still failed with 28 cadence/reconciliation findings. W4c corrected the contract against actual WRF readers and passed with zero findings. Initial mapping remained 201 arrays once per domain; ordinary host-to-device arrays changed from 109 to 107, or 110 to 108 with configuration refresh. Per-step device-to-host arrays changed from 167 to 162. At the actual 44,944-cell allocation, source payload changed from 35,415,872 to 34,337,216 bytes/step/rank, a saving of 1,078,656 bytes/step/rank (3.0457%). Six internal radiation fields stayed resident, `smoiseq` was added as a required echo return, and normal finalization still returned 168 arrays. These were source-clause payloads, not measured PCIe transfers. The ordinary output set was 162 because WRF consumed substantially more than the standalone oracle; no normal WRF shutdown hook was installed in this pass.

**Records.** `diagnostics/noahmp_port/w4_residency/W4_RESULTS.md`; `diagnostics/noahmp_port/w4_residency/W4B_RESULTS.md`; `diagnostics/noahmp_port/w4_residency/W4C_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/w4_residency/W4_RESULTS.md; diagnostics/noahmp_port/w4_residency/W4B_RESULTS.md; diagnostics/noahmp_port/w4_residency/W4C_RESULTS.md -->

### 2026-09-05: W5 installed and built the integrated implementation

**What.** W5 prepared the guarded installer and dependency graph, then installed 162 paths and expanded `NOAHMP_MODULES` from 160 to 321 entries. Job `5831530.casper-pbs` built the integrated executables; W5B rechecked that existing build without recompiling GPU sources.

**Why.** The namespaced implementation required reproducible installation, dependency ordering, unchanged unrelated physics, and proof that device code reached the linked executables.

**Result.** Compilation returned zero with 321 Noah-MP objects, 160 GPU-prefixed objects and no Noah-MP warnings without suppression. The original source gate had incorrectly rejected two regenerated lowercase files; W5B verified each against its unchanged tracked parent and preprocessing chain, then passed. It checked 976 other copied physics sources unchanged and retained all 49 required archive member occurrences. The final executables contained device ELF/fatbin sections; `wrf.exe` and `ideal.exe` sizes were 81,647,160 and 58,117,248 bytes. The corrected diagnostic count was 867 whole-build accelerator-generation messages, 157 within Noah-MP, with three Noah-MP parallel-loop launch sites; three was not the whole-build kernel count. The build ran on casper25, and no timing inference was taken from it. W9 later verified the installed sources, superseding the earlier W5 preparation report's statement that installation had not yet occurred.

**Records.** `diagnostics/noahmp_port/w5_build/W5_RESULTS.md`; `diagnostics/noahmp_port/w5_build/W5B_GATE_CLOSE.md`; `diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md`; `project_docs/plans/PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md`.
<!-- src: diagnostics/noahmp_port/w5_build/W5_RESULTS.md; diagnostics/noahmp_port/w5_build/W5B_GATE_CLOSE.md; diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md; project_docs/plans/PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md -->

### 2026-09-05: The G1 host oracle traced normal-codegen differences to heat-capacity contraction

**What.** W6 implemented G1, the paired arithmetic oracle, over 128 columns × 30 steps in warm, mixed, snowy and patchy fixtures. It compared 169 arrays, including 162 WRF exports, with raw binary32/int32 words. W6b then instrumented unchanged object code and tested targeted `-Mnofma` interventions.

**Why.** Normal host code generation differed from upstream after the representation conversion, while the full no-FMA host comparison was exact.

**Result.** Job `5831552.casper-pbs` found 231 differing `soilenergy` values: 69 mixed, 93 snowy and 69 patchy, with maximum absolute difference 0.0009765625 kJ/m². W6b job `5831640.casper-pbs` established that the difference originated in opposite FMA choices in `SoilThermalProperty`, before the output reduction. Compiling only the energy-output routines without FMA left 190 differences; compiling only the heat-capacity routines without FMA removed all differences. Explicit reconstruction reproduced 30,720 normal energy outputs, 30,720 no-FMA outputs and 245,760 capacity results with zero mismatches. Full host `-Mnofma` comparison was exact for 3,102,720 / 3,102,720 values. The initial attribution solely to the final reduction was superseded by the heat-capacity proof. G1's revised host criterion accepted no-FMA arithmetic equivalence while recording the normal contraction envelope; it introduced no device tolerance.

**Records.** `diagnostics/noahmp_port/w6_oracle/W6_RESULTS.md`; `diagnostics/noahmp_port/w6_oracle/W6B_RESULTS.md`; `diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md`.
<!-- src: diagnostics/noahmp_port/w6_oracle/W6_RESULTS.md; diagnostics/noahmp_port/w6_oracle/W6B_RESULTS.md; diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md -->

### 2026-09-05: Device arithmetic and independent trajectory growth were measured

**What.** W6 measured host/device elementary operations and integer powers. W6b reused the physics objects in paired replay and independent trajectories at 1, 2, 5, 10, 30, 100 and 300 steps with a 60-second timestep.

**Why.** Resetting the port to the upstream state before each step measured an immediate arithmetic discrepancy, not propagation of device differences through its own trajectory.

**Result.** The no-FMA probe found EXP differences in 6,107/20,000 values with maximum 2 ULP, LOG differences in 1,335 with maximum 1 ULP, LOG10 differences in 7,887 with maximum 2 ULP, TANH differences in 987 with maximum 2 ULP, and real-power differences in 983 with maximum 1 ULP. SQRT, division and plain arithmetic were exact in that probe. Integer fourth powers differed in 9,983/20,000 cases: the host used double intermediate products rounded to single, while the device used single products. All shorter trajectories matched the corresponding prefixes of their separately executed 300-step runs; the independent host no-FMA control was exact for 31,027,200 values. Across the device's independent 300-step trajectories, 67 fields were classified as growing and 102 as bounded/oscillating under the stated finite-window rule; 59 fields remained bit-identical. Independent cumulative maxima included `hfx=1.6468506 W/m²`, `lh=0.79608917 W/m²` and `eahxy=3.9697266 Pa`. The earlier replay maxima were not retained as bounds on accumulated trajectory error, and no asymptotic bound or blanket device acceptance followed.

**Records.** `diagnostics/noahmp_port/w6_oracle/W6_RESULTS.md`; `diagnostics/noahmp_port/w6_oracle/W6B_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/w6_oracle/W6_RESULTS.md; diagnostics/noahmp_port/w6_oracle/W6B_RESULTS.md -->

### 2026-09-05: Single-value and whole-field ULP controls produced different numerical verdicts

**What.** W6c ran one-time single-value ULP perturbations in job `5831821.casper-pbs`; W6d ran matched whole-field perturbations in job `5831866.casper-pbs` and observed solver iteration counts. The latter perturbed 29,572 real words across 193 mapped input arrays with three fixed seeds, retaining integer and configuration/time values.

**Why.** A single perturbed column did not match the spatial footprint of repeated device arithmetic differences across the full domain.

**Result.** W6c's 140 runs, including 112 perturbed runs, left the device materially larger than the pooled single-value controls in 96 fields at 300 steps. Device/control ratios for `canhsxy`, `hfx`, `shcxy`, `lh` and `eahxy` were 5.28994168, 5.650089, 5.81953488, 27.6703792 and 219.72973. Under W6d's broader controls, the five named 300-step amplitudes were within, below or comparable to the observed seed spread, with ratios 0.99986–1.00256. Four precipitation-heat fields remained materially outside:

| Field | Device C(300), W/m² | Device/control median |
|---|---:|---:|
| pahbxy | 0.0348277092 | 13.6215964 |
| pahgxy | 0.0328734517 | 7.00644478 |
| pahvxy | 0.123390198 | 8.11388436 |
| pahxy | 0.0972867012 | 8.67453231 |

At the preceding dry step, the canopy took eleven host versus six device iterations; saved canopy temperatures differed by 0.049774169921875 K and ground temperatures by 0.016632080078125 K. Offline binary32 reconstruction reproduced all twenty precipitation-heat values exactly and traced the immediate difference to incoming temperatures. At 100 steps, `canhsxy`, `lh` and `eahxy` still exceeded control medians by 2.83784×, 2.50684× and 31.10593×. W6d therefore superseded the single-value interpretation for the matched 300-step amplitudes, without accepting every field or horizon or introducing a tolerance.

**Records.** `diagnostics/noahmp_port/w6_oracle/W6C_RESULTS.md`; `diagnostics/noahmp_port/w6_oracle/W6D_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/w6_oracle/W6C_RESULTS.md; diagnostics/noahmp_port/w6_oracle/W6D_RESULTS.md -->

### 2026-09-05: Controlled WRF relinks resolved the common-code build discrepancy

**What.** W7's G2 build gate compared P0, the independently rebuilt pre-install executable; P, the pre-install dispatcher in the common integrated archive; and G, the exact relinked GPU dispatcher. W7b repeated the timekeeping compilation with controlled absolute-path lengths.

**Why.** The port needed evidence that the compared binaries differed in the dispatcher as declared, while the raw common-code comparison had found an additional `set_timekeeping.o` difference.

**Result.** Baseline build `5832083.casper-pbs` passed on casper36. Controlled relink job `5832107.casper-pbs` performed zero compilations, one `ranlib`, zero `ar` operations, and byte-identical link commands in both arms, preserving all 745 archive member occurrences and their order. Of 584 common occurrences, 582 had identical `.text`; the dispatcher difference was expected. The extra difference comprised 196 of 73240 timekeeping bytes, changing hidden filename-length arguments from 103 to 106. W7b job `5832281.casper-pbs` reproduced equal `.text` with equal-length paths and all 196 original differences with the longer control, closing G2 under that explicitly demonstrated artifact. G had SHA256 `2dd69845251244f766ff9ce9f9bb5fcfd133c3c28b499d010729e1c636170392`; P0 had `3821a9214e2c61f545e368d41914de96962b340716efeb35cc26ed7cb83ee076`. The raw failed comparison remained in the record, while the corrected G2 verdict was PASS.

**Records.** `diagnostics/noahmp_port/w7_gates/G2_RESULTS.md`; `diagnostics/noahmp_port/w7_gates/W7B_RESULTS.md`; `diagnostics/noahmp_port/w6_oracle/W6D_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/w7_gates/G2_RESULTS.md; diagnostics/noahmp_port/w7_gates/W7B_RESULTS.md; diagnostics/noahmp_port/w6_oracle/W6D_RESULTS.md -->

### 2026-09-05: Whole-model controls passed while thirteen numerical excesses remained

**What.** W7's G3 model gate ran six mask/fallback fixtures, a surface-scheme null case and the large land exercise in both 1x2 and 2x2 decompositions. The ordinary 242-variable history was supplemented by a diagnostic 308-variable history covering 162/169 G1 fields. W7b added read-only dispatch and field observers.

**Why.** Standalone equivalence did not establish coupled WRF behavior, excluded-cell preservation, or actual device execution within mixed masks.

**Result.** Null, host fallback, pure-water and pure-sea-ice controls were byte-identical in both decompositions. The large exercise processed 159201 device land columns per step and 3184020 column-steps per decomposition. Mixed 1x2 was entirely host fallback and had zero differing variables; mixed 2x2 executed 3267 land columns per step and had 74 differing diagnostic variables. Thirteen fields exceeded the carried G1 envelope: `chleafxy`, `chucxy`, `edirxy`, `evgxy`, the five `forc*lsm` diagnostics, `lai`, `qsnfroxy`, `xsaixy` and `znt`. W7b's ten observed histories remained byte-identical to the unobserved histories; all thirteen fields preserved incoming bits across 33,660 excluded-water column-steps. The five forcing diagnostics reconstructed exactly for 6,694,740 land column-steps per arm and field; LAI/XSAI differences followed opposite FMA contractions, and the water ZNT difference existed on entry. Those findings rejected the uninitialized-copyback hypothesis, but the other five physical-output excesses remained unassigned. Sea-ice-containing tiles were rejected before list construction, so the device list builder's sea-ice exclusion was not exercised. G3 retained its failed envelope/coverage verdict without widening a tolerance.

**Records.** `diagnostics/noahmp_port/w7_gates/G3_RESULTS.md`; `diagnostics/noahmp_port/w7_gates/W7B_RESULTS.md`; `diagnostics/noahmp_port/w7_gates/W7_RESULTS.md`; `diagnostics/noahmp_port/w6_oracle/W6D_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/w7_gates/G3_RESULTS.md; diagnostics/noahmp_port/w7_gates/W7B_RESULTS.md; diagnostics/noahmp_port/w7_gates/W7_RESULTS.md; diagnostics/noahmp_port/w6_oracle/W6D_RESULTS.md -->

### 2026-09-05: W8 measured the integrated WRF step and a separate accelerator interval

**What.** W8 was the integrated performance campaign. Job `5832676.casper-pbs` interleaved eight H/G runs on exclusive casper30, where H was the native pre-port executable and G the exact G2 GPU relink. Four V100 32GB GPUs and four ranks ran 400×400×100 WRF dimensions for 120 one-second steps, scoring 117. Job `5832691.casper-pbs` separately observed G on casper31.

**Why.** Standalone rates did not include the WRF wrapper, transfers, atmosphere or complete dispatch boundary, and the historical casper25 budget was not an adequate paired baseline.

**Result.** The median of four H run medians was 1.201240 s and G was 0.516645 s: H/G=2.3251×, a 56.991% reduction of 0.684595 s. The larger repeat span was 0.00495 s, making the effect 138.30 times that floor. All 66 primary node snapshots showed only the owning job. The separate observation measured 0.082213 s/step from status upload through required-output return, or 2.0657 us/column-step under the historical 39,800-column normalization; the synchronous compute construct alone was 1.1992 us/column-step. Its history was byte-identical to unobserved G. This interval excluded earlier parameter/mask/preparation work and the final status scan, so it was not substituted for the complete old column-loop boundary. The four-run aggregate 2.3251× was retained here; the later track-N summary's 2.3271x used H=1.20230 s, which the detailed W8 table identified as an individual run rather than the aggregate. W8 measured performance without closing G3's numerical excesses.

**Records.** `diagnostics/noahmp_port/w8_performance/W8_RESULTS.md`; `diagnostics/noahmp_port/w8_performance/pbs_primary_final.json`; `project_docs/results/PHASE10_TRACK_N_RESULTS.md`.
<!-- src: diagnostics/noahmp_port/w8_performance/W8_RESULTS.md; diagnostics/noahmp_port/w8_performance/pbs_primary_final.json; project_docs/results/PHASE10_TRACK_N_RESULTS.md -->

### 2026-09-06: W9 independently reconciled the installed tree and gate packet

**What.** W9 assembled the result packet by rehashing source, retained executables and byte-identity outputs independently of the authoring programs. It checked the installed dispatcher against the final W4c sources.

**Why.** The source-only and runtime reports had been written at different stages, and their claims needed reconciliation against the actual installation and retained evidence.

**Result.** The source walk found 409 regular files: 244 unchanged, four changed and 161 new relative to upstream, with no removed counterpart. It confirmed 385 Fortran sources and 321 build-list entries. All four transformation CSVs from jobs 5824340, 5824449, 5824630 and 5824997 were independently verified at 74,641,117 bytes and MD5 `d6d92ffb318070873bbe224f5bc9fe5c`. The installed GPU driver matched final W4c SHA256 `3b9793d66b355bd11655d1700c241db57a8264668b47aa8aaa4a446e8dcd1c37`. The initializer's correct pre-patch reference was the preserved `71bbf5e5c7caf12bce29c5b18acfb1d239a974cd39138587455c6f6dd455cb31` image; contemporaneous Git HEAD was a different state. The packet retained overall FAILED under its raw gate interpretation, while the stage reports separately recorded corrected host-contraction and G2 path-length proofs. Neither that packet nor the later summary's broad device-control wording superseded W6d's four precipitation-heat excesses or G3's thirteen-field findings.

**Records.** `diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md`; `diagnostics/noahmp_port/w9_packet/port_result_reference_v1.json`; `diagnostics/noahmp_port/w6_oracle/W6D_RESULTS.md`; `diagnostics/noahmp_port/w7_gates/W7B_RESULTS.md`; `project_docs/plans/PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md`.
<!-- src: diagnostics/noahmp_port/w9_packet/W9_PACKET_NOTES.md; diagnostics/noahmp_port/w9_packet/port_result_reference_v1.json; diagnostics/noahmp_port/w6_oracle/W6D_RESULTS.md; diagnostics/noahmp_port/w7_gates/W7B_RESULTS.md; project_docs/plans/PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md -->

### 2026-09-06: The first converted-host timing campaign was declared void

**What.** The third-arm campaign built C, upstream Noah-MP without OpenACC, and D, the converted tree without OpenACC, in jobs `5834539.casper-pbs` and `5834540.casper-pbs`. Timing job `5835361.casper-pbs` interleaved them with the retained H executable on casper24.

**Why.** The standalone cost matrix had measured a host-side managed-memory interaction, and the campaign attempted to isolate a converted-host benefit inside WRF.

**Result.** Removing `-acc=gpu` also removed `mem:managed` from both new arms and disabled device execution elsewhere in WRF. The run reached nine complete executions, then hit walltime during the tenth, with `Exit_status=-29` and 01:30:46 recorded walltime. C and D medians were 6.28890 s and 6.37061 s; C/D=0.9872x was inside C's 0.13278 s repeat span and measured only the tree difference with managed memory absent. Ratios involving H were void for Noah-MP-specific attribution. Direct `DT_NEEDED` checks replaced an invalid full-`ldd` library gate because CUDA libraries appeared transitively through the MPI stack. The campaign established no in-WRF managed-memory saving.

**Records.** `diagnostics/noahmp_port/w8_performance/THIRD_ARM_RESULTS.md`; `diagnostics/noahmp_port/w8_performance/third_arm/runs/5835361.casper-pbs/01_H_before.json`.
<!-- src: diagnostics/noahmp_port/w8_performance/THIRD_ARM_RESULTS.md; diagnostics/noahmp_port/w8_performance/third_arm/runs/5835361.casper-pbs/01_H_before.json -->

### 2026-09-06 to 2026-09-07: The revised host campaign exposed an inert compiler wrapper

**What.** Third-arm v2 retained the full WRF GPU flags and attempted per-file stripping for Noah-MP. E reused the upstream host baseline, E2 rebuilt upstream under the stripping wrapper, and F rebuilt the converted tree under that wrapper. Build jobs 5836497 and 5836484 preceded timing job 5836729 on casper24.

**Why.** The first campaign had removed managed memory and accelerator compilation globally, defeating its attribution.

**Result.** All twelve timed runs completed, but the wrapper matched `phys/noahmp/` while the compiler received paths beginning `noahmp/`; it stripped no flags. E2 was flag-identical to E, and F still executed the GPU path. Medians were 1.23289 s for E, 1.22978 s for E2 and 0.52967 s for F. E/E2=1.0025 and E2/F=2.3218 were void as managed-memory/tree-isolation results. E/F=2.3277 independently reproduced the integrated GPU speedup on another node, rather than measuring a host effect. The original fatbin-name probe had missed relocatable device sections; nine of 321 F objects actually carried OpenACC device code. Separate control job 5836496 used `cudaPointerGetAttributes` to show managed allocation with GPU flags at compilation and unregistered pageable allocation without them under the same link flags. That control validated the per-object allocation mechanism, while the full timing campaign remained void for its stated host comparison.

**Records.** `diagnostics/noahmp_port/w8_performance/third_arm_v2/THIRD_ARM_V2_RESULTS.md`; `diagnostics/noahmp_port/w8_performance/third_arm_v2/CORRECTION_LOG.md`; `diagnostics/noahmp_port/w8_performance/third_arm_v2/control_managed_alloc/CONTROL_VERDICT_AUTHORITATIVE.md`; `project_docs/history_draft/E2/GIT_EVIDENCE.txt`.
<!-- src: diagnostics/noahmp_port/w8_performance/third_arm_v2/THIRD_ARM_V2_RESULTS.md; diagnostics/noahmp_port/w8_performance/third_arm_v2/CORRECTION_LOG.md; diagnostics/noahmp_port/w8_performance/third_arm_v2/control_managed_alloc/CONTROL_VERDICT_AUTHORITATIVE.md; project_docs/history_draft/E2/GIT_EVIDENCE.txt -->

### 2026-09-07: The integrated port was preserved as a parent-repository carrier

**What.** Commit `86b3def466de9f4c591d42da88c778acaed1ecd1` added the Noah-MP GPU patch carrier, manifest and build integration.

**Why.** Parent-repository Git tracked the Noah-MP gitlink rather than the populated submodule's edits, leaving the working installation unreconstructible from those parent diffs alone.

**Result.** The committed 2.0 MB carrier had SHA256 `50f07f4c7b3920bbda6090dd89d6152ef03af9b613540947616a684085826c96` and reconstructed the port from pinned upstream `5da0b241e48ecfd9a2a1bd667ed554765856d589` plus the profiler carrier. The manifest recorded the source post-images, making the installed port reproducible through the build preparation path. This preserved the implementation and its measured gate history; it did not turn the retained numerical-envelope findings into additional verification.

**Records.** `diagnostics/patch_history/noahmp_gpu_port/source_manifest.tsv`; `diagnostics/patch_history/noahmp_gpu_port/README.md`; `project_docs/history_draft/E2/GIT_EVIDENCE.txt`.
<!-- src: diagnostics/patch_history/noahmp_gpu_port/source_manifest.tsv; diagnostics/patch_history/noahmp_gpu_port/README.md; project_docs/history_draft/E2/GIT_EVIDENCE.txt -->

### 2026-09-09: Track N's layout probe found no resolved transfer-geometry penalty

**What.** Phase-10 track N investigated the apparent excess cost of Noah-MP inside WRF. N0 was its allocation-layout probe: job `5871544.casper-pbs` on casper36 compared one flat large allocation, a flat 40,000-column allocation, and matching tiles with shallow and full atmospheric extents. One binary and seven interleaved repeats held forcing and column ordinals fixed.

**Why.** The cost-decomposition record had left a 2.84x residual and identified WRF transfer geometry as a possible source.

**Result.** All 28 runs passed. The large flat reference measured 18.050618 us/col-step; the common 40,000-column flat, shallow-tile and full-tile medians were 18.016533, 18.088421 and 18.103464 us/col-step. Full-tile/flat M was 1.004825059; tile shape alone was 1.003990104 and atmospheric extent alone 1.000831637. Every observed extrema-ratio range included unity. Copy, flat-layout and tiled-layout gates were byte-identical, including shifted negative indices. Peak resident memory changed from 52 MB to 59 MB to 160 MB, confirming that allocations actually changed. The probe refuted a material layout effect for this fixture. It also corrected the premise that standalone IO was a compact alternative structure: both paths used the same 618 full-domain arrays, differing in bounds.

**Records.** `diagnostics/noahmp_n0_layout/N0_RESULTS.md`; `diagnostics/noahmp_n0_layout/qstat_initial.txt`; `project_docs/results/PHASE10_TRACK_N_RESULTS.md`.
<!-- src: diagnostics/noahmp_n0_layout/N0_RESULTS.md; diagnostics/noahmp_n0_layout/qstat_initial.txt; project_docs/results/PHASE10_TRACK_N_RESULTS.md -->

### 2026-09-09: Track N's iteration-cap probe measured a limited forcing-dependent cost

**What.** N1 audited 300 DO statements and catalogued nineteen bounded solver loops. Job `5871561.casper-pbs` on casper36 compared the untouched baseline, an uncounted timing baseline and forced-cap timing code with seven interleaved repeats at 131072 columns × 30 steps.

**Why.** Different iteration counts were the other candidate explanation for the reported in-WRF residual.

**Result.** Copy, counter noninterference and timing-baseline comparisons were byte-identical. Counting controls confirmed all 921,600 active invocations reached their caps, with zero mismatches: canopy twenty, vegetated ground five, bare ground five and soil-water substeps six. Fifteen catalogue entries were inactive. Warm timing changed from 18.030767 to 24.508485 us/column-step, giving 1.359259; mixed changed from 17.722106 to 23.486721, giving 1.325278. These represented 19.57% and 17.72% of the historical incremental 2.836× target, and even adverse-extrema ratios stayed below that target. The natural warm canopy mean was 12.33 iterations with 1.29% at cap; ground loops were already at five and soil-water substeps at three. The forced arm changed trajectories and was a cost probe, not an accepted physics change or a universal maximum for arbitrary forcing. Three login-node self-test compilations were OOM-killed at the 30 GiB account limit; the unchanged self-test object was reused consistently, while all physics compiled locally and passed the copy gate.

**Records.** `diagnostics/noahmp_n1_iterations/N1_RESULTS.md`; `diagnostics/noahmp_n1_iterations/TIMING_TABLE.md`; `diagnostics/noahmp_n1_iterations/ITERATION_DISTRIBUTIONS.md`; `diagnostics/noahmp_n1_iterations/LOOP_AUDIT.md`; `diagnostics/noahmp_n1_iterations/qstat_final_5871561.casper-pbs.log`; `project_docs/results/PHASE10_TRACK_N_RESULTS.md`.
<!-- src: diagnostics/noahmp_n1_iterations/N1_RESULTS.md; diagnostics/noahmp_n1_iterations/TIMING_TABLE.md; diagnostics/noahmp_n1_iterations/ITERATION_DISTRIBUTIONS.md; diagnostics/noahmp_n1_iterations/LOOP_AUDIT.md; diagnostics/noahmp_n1_iterations/qstat_final_5871561.casper-pbs.log; project_docs/results/PHASE10_TRACK_N_RESULTS.md -->

### 2026-09-09 to 2026-09-10: Reanchoring removed the apparent in-WRF cost gap

**What.** N0b reran the identical profiled host executable, MD5 `5a3cead30aa5917d81dacab8b6b595e3`, with unchanged inputs and 120 steps on nodes other than casper25. Jobs 5871594, 5871616 and 5871615 supplied exclusive casper29, casper31 and casper36 measurements; job 5871679 also ran on casper24.

**Why.** N0 and N1 had not reproduced the residual, and the original 61.71 us/column-step anchor came from casper25.

**Result.** Exclusive-node medians were 19.6465, 19.6578 and 19.7320 us/column-step, agreeing to 0.43% over a 0.0855 us span. Their median was 19.6578 us/column-step, with a 3.139x node effect relative to the old anchor. Casper24 measured 21.2575 us/column-step but was excluded because snapshots showed co-tenant 5889121 and 6.9% internal spread. All twelve completed runs retained 159201 land columns and zero water or sea ice. The corrected residual was 0.903x against the recorded 21.761 us standalone anchor and 1.089x against the remeasured 18.05 us anchor. Column-loop share was 0.65733, range 0.64979-0.66062; the later consolidated ceiling was 2.918x rather than 6.14x. This superseded the one-node partial N0b reports and the earlier 2.84x unexplained-gap claim. Track N closed without a packed-transfer redesign or solver change.

**Records.** `diagnostics/noahmp_n0b_reanchor/N0B_RESULTS.md`; `diagnostics/noahmp_n0b_reanchor/N0B_RESULTS_PARTIAL.md`; `project_docs/results/PHASE10_TRACK_N_RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/noahmp_n0b_reanchor/N0B_RESULTS.md; diagnostics/noahmp_n0b_reanchor/N0B_RESULTS_PARTIAL.md; project_docs/results/PHASE10_TRACK_N_RESULTS.md; README.GPU.md -->

### 2026-09-09 to 2026-09-10: Track P measured and enabled one quilting task

**What.** Phase-10 track P addressed asynchronous history IO. P0 compared q0, q1 and q2, meaning zero, one and two IO tasks, at cadence A (600 s history interval) and cadence B (60 s). Job `5874880.casper-pbs` ran all eighteen cases on exclusive casper29 with four compute ranks and four V100s, 400x400x100 dimensions, 600 steps and 597 scored steps. It reused the pinned executable with SHA256 `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17`.

**Why.** Blocking writes consumed a cadence-dependent part of wall time, and reducing handoff time alone did not establish savings after the final IO drain.

**Result.** All 742 scheduler snapshots showed only this job. Twelve comparisons across 78 paired history files were byte-identical with zero differing variables. The complete-launch q1 savings were:

| Cadence | Writes per 600 steps | q0 blocking write, s/run | q1 blocking write, s/run | Wall saving, s/run | Wall reduction |
|---|---:|---:|---:|---:|---:|
| A | 2 | 23.307390 | 3.599830 | 9.382559 | 1.1610% |
| B | 11 | 125.576920 | 18.126110 | 91.339888 | 9.9496% |

The q2 wall reductions were 1.2564% at A, unresolved within the paired span, and 10.6417% at B. A second IO task did not give a consistently positive paired gain over q1. Each IO rank created a 402 MiB CUDA context through the existing wrapping GPU binder; no resolved compute-step penalty was measured. Commit `e23eab524` set `nio_tasks_per_group=1`, requiring one additional MPI rank beyond the compute ranks. The later cadence correction identified the production namelist as one write every 3600 steps, sparser than cadence A; neither measured percentage was treated as its measured production saving. No PnetCDF rebuild was performed.

**Records.** `diagnostics/noahmp_p0_quilting/P0_RESULTS.md`; `diagnostics/noahmp_p0_quilting/PROTOCOL.md`; `diagnostics/noahmp_p0_quilting/results/submission_2_final_qstat.txt`; `project_docs/results/PHASE10_TRACK_P_RESULTS.md`; `README.GPU.md`; `project_docs/history_draft/E2/GIT_EVIDENCE.txt`.
<!-- src: diagnostics/noahmp_p0_quilting/P0_RESULTS.md; diagnostics/noahmp_p0_quilting/PROTOCOL.md; diagnostics/noahmp_p0_quilting/results/submission_2_final_qstat.txt; project_docs/results/PHASE10_TRACK_P_RESULTS.md; README.GPU.md; project_docs/history_draft/E2/GIT_EVIDENCE.txt -->

### 2026-09-11: Wrapper profiling identified the post-port input map as the largest measured component

**What.** An isolated W8 G relink enabled the existing wrapper timers in `NoahmpIOVarType.o` and `NoahmpWRFmainMod.o`, retaining the other archive members. Jobs `5903625.casper-pbs` on casper29 and `5903795.casper-pbs` on casper24 each ran three timed repeats of the unchanged 120-step fixture on four V100s.

**Why.** The integrated GPU kernel had accelerated the column work, but W8 had not isolated wrapper mapping from the remaining step cost.

**Result.** The stable casper24 input map was 0.187751 s, or 35.38% of a 0.530710 s step, with 0.326% input-map spread. Casper29 measured 0.182359 s, or 35.89% of a 0.508040 s step, with 4.101% spread; node results were kept separate. Full driver calls were 0.086665 s and 0.085336 s respectively. The executable MD5 was `b0ded726b7e6c56260b97ab543c4608f`, SHA256 `dd4f1488dee4c5e7c8da15fa055f80e112ba44cd06b8ba177b075651b7346f5b`. All completed controls, traces and timed runs had byte-identical histories. A separate trace recorded 120 device launches per rank, 480 total, with no fallback. The strict full-detail parser failed because G lacked DRIVER/COLUMN/CORE records and the surface timer was disabled; only the observed wrapper boundaries were reported. Build attempts 5903459, 5903466 and 5903567 had stopped before WRF launch on archive/dependency/code-generation guards. The accepted relink preserved all 745 archive member occurrences and left the main executables intact.

**Records.** `diagnostics/noahmp_g_input_map_20260911/README.md`; `diagnostics/noahmp_g_input_map_20260911/RESULTS.md`.
<!-- src: diagnostics/noahmp_g_input_map_20260911/README.md; diagnostics/noahmp_g_input_map_20260911/RESULTS.md -->

### 2026-09-11: Stage A restricted forcing copies to the consumed atmospheric levels

**What.** Stage A, carrier `01_forcing_reduction.patch`, restricted DZ8W, T_PHY, QV_CURR, U_PHY and V_PHY to level 1 and P8W to 1, KTS and KTS+1. It retained copy order and added the KTS==1 assertion. Jobs `5904205.casper-pbs` and `5904358.casper-pbs` built, gated and timed the change on casper29; commit `a054ecb53161320372d3106b5d983f3831a65547` landed it.

**Why.** The wrapper copied full atmospheric columns even though the accepted Noah-MP path consumed only the specified levels.

**Result.** The candidate and all three timed histories exactly matched SHA256 `9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`. Omitting P8W(KTS+1) in the required mutant produced SHA256 `73902d2c2fc341dd7d270c1a61529e7883e299aecd75ae43112a605fe01df850` and 64 differing variables out of 242. Candidate MD5 was `a8a9e0958f28db761346d539e94a8e1f`, SHA256 `7ad05ef97cd1a4cd865425bcc24a3bacff651dd1a9f61701fd986cfc95af7556`. Against the retained same-node baseline, input mapping changed from 0.1823589 to 0.0728409 s, removing 0.1095180 s (60.056%); WRF step time changed from 0.508040 to 0.399040 s, saving 0.109000 s (21.455%). Both exceeded combined repeat spans. The requested cross-node comparison gave 61.203% and 24.810%, but the same-node values were retained as stronger attribution. Neither baseline was rerun. The pinned casper24 driver value 0.086656 s was an individual run/minimum; the recorded median was 0.0866649 s, so it was not used as a new driver improvement. The first submission's metadata guard was corrected by reusing the exact IO object in the mutant relink; the second completed all gates and timings.

**Records.** `diagnostics/noahmp_forcing_ab_20260911/README.md`; `diagnostics/noahmp_forcing_ab_20260911/RESULTS.md`; `diagnostics/patch_history/noahmp_gpu_port/README.md`.
<!-- src: diagnostics/noahmp_forcing_ab_20260911/README.md; diagnostics/noahmp_forcing_ab_20260911/RESULTS.md; diagnostics/patch_history/noahmp_gpu_port/README.md -->

### 2026-09-11: M0 measured zero explicit forcing-update traffic and closed Stages B/C

**What.** M0 was the transfer-notification gate for Stage B's update-section narrowing and Stage C's allocation-bound reduction. Job `5910196.casper-pbs` reused the unchanged Stage-A executable on casper36 with `NVCOMPILER_ACC_NOTIFY=3`, four MPI ranks sharing one allocated V100, and a static-array calibration.

**Why.** The transfer-reduction hypothesis depended on the existing forcing `update device` directives actually uploading bytes under managed memory.

**Result.** Across 120 steps and 480 wrapper records, each rank launched 120 Noah-MP kernels without fallback. DZ8W, T_PHY, QV_CURR, U_PHY, V_PHY and P8W each had zero helper upload events and zero upload bytes. Calibration reported exactly 64 bytes uploaded and 64 bytes downloaded, and WRF recorded 1,003 other GPU-driver transfers per rank, 4,012 total, confirming active notification. The complete history retained SHA256 `9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`. Stages B/C stopped at this zero-byte gate without a candidate or physics edit. This was an explicit-transfer observation, not a page-migration measurement or a timing claim; the shared-node, one-GPU placement was retained in its scope. An earlier job, 5910156, stopped before WRF when module loading reset a generic shell variable; prefixed variables corrected that harness failure.

**Records.** `diagnostics/noahmp_stageBC_20260911/README.md`; `diagnostics/noahmp_stageBC_20260911/RESULTS.md`; `diagnostics/noahmp_stageBC_20260911/evidence/qstat_M0_final.json`.
<!-- src: diagnostics/noahmp_stageBC_20260911/README.md; diagnostics/noahmp_stageBC_20260911/RESULTS.md; diagnostics/noahmp_stageBC_20260911/evidence/qstat_M0_final.json -->

### 2026-09-11 to 2026-09-12: Whole-tile assignments reduced the remaining host input-map cost

**What.** The residual-input-map campaign classified the complete wrapper loop, then hoisted 118 plain assignments into tile-array copies while retaining 38 guarded assignments in their original order. The plain set contained 99 scalar copies, eleven state-column sections and eight fixed-level copies. Job `5910857.casper-pbs` compared baseline and candidate on exclusive casper29; commit `fe8e5da2289e433033ccc4ae3df297f08dd2bc1a` landed carrier `02_inputmap_tile_copies.patch`.

**Why.** Stage A left substantial input-map time after removing unnecessary vertical copying, and this experiment isolated per-element mapping overhead without changing the consumed levels or device physics.

**Result.** Both arms reproduced history SHA256 `9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`. A mutant adding 1 K to one mapped T_PHY element produced `76bbc098a98233939d28219aa310bf2289b91c4b9e14983010fe14b9cc58a64e` and 64 differing variables out of 242. Three interleaved repeats per arm measured input mapping 0.0730700 → 0.0606959 s, a -0.0123741 s (-16.935%) change, and max-rank WRF step 0.3986500 → 0.3836000 s, a -0.0150500 s (-3.775%) change. Both exceeded combined repeat spans. Full driver time was 0.0850749 → 0.0850870 s (+0.014%), and output-map changes were unresolved within spread. The original campaign report's isolated-only disposition was superseded by the subsequent carrier landing; unavailable driver/column/core timers remained unavailable.

**Records.** `diagnostics/noahmp_inputmap_residual_20260911/ASSIGNMENTS.md`; `diagnostics/noahmp_inputmap_residual_20260911/RESULTS.md`; `diagnostics/patch_history/noahmp_gpu_port/README.md`; `project_docs/history_draft/E2/GIT_EVIDENCE.txt`.
<!-- src: diagnostics/noahmp_inputmap_residual_20260911/ASSIGNMENTS.md; diagnostics/noahmp_inputmap_residual_20260911/RESULTS.md; diagnostics/patch_history/noahmp_gpu_port/README.md; project_docs/history_draft/E2/GIT_EVIDENCE.txt -->

### 2026-09-13: Phase-12 A1 moved eleven forcing copies onto the device

**What.** Phase-12 A1, distinct from the standalone initialization experiment, became carrier `03_forcing_map_on_device.patch`. It moved T_PHY, QV_CURR, U_PHY, V_PHY, DZ8W, P8W, GLW, SWDOWN, COSZEN, RAINBL and SR into one conditional collapsed loop across three wrapper/driver files. The same body served host fallback, with explicit materialization at host boundaries. In this comparison, H was the accepted tile-copy baseline and G was the A1 candidate.

**Why.** Host forcing-map work remained after level reduction and tile-copy hoisting. The change tested device-side mapping while preserving Stage A's level and P8W ordering contract.

**Result.** Build job 5924411 exposed an implicit whole-array P8W3D copyin of approximately 17 MB/rank/call because the kernel used three runtime vertical indices. An explicit `copyin(P8W3D(its:ite,1:forcing_kts+1,jts:jte))` corrected it in build job 5924722. Measurement job 5925433 on casper36 ran H G G H H G; all six histories matched SHA256 `9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`. Median rank-zero step time changed from 0.387800 s to 0.315240 s (-18.711%), and the 117-step window sum from 45.3664 s to 36.8769 s (-18.713%). The 0.072560 s separation exceeded the largest 0.005070 s within-arm span. These rank-zero metrics were kept separate from the earlier max-rank mapping measurements. The build had no wrapper profiling, so the saving was not subdivided into map/driver components. Commit `b81ec066b7e349375cbfb28f742132af664a78c1` landed the exact-gated change.

**Records.** `diagnostics/patch_history/noahmp_gpu_port/README.md`; `project_docs/history_draft/E2/GIT_EVIDENCE.txt`.
<!-- src: diagnostics/patch_history/noahmp_gpu_port/README.md; project_docs/history_draft/E2/GIT_EVIDENCE.txt -->

### 2026-09-14: Phase-12 A2's resident-state mapping change was rejected

**What.** Phase-12 A2 moved 85 resident-state copies to the GPU on top of committed A1; H retained A1 and G contained the A2 candidate. Build job 5927325 supplied arms differing only in three wrapper files; job `5927524.casper-pbs` on casper36 ran six interleaved H G G H H G comparisons.

**Why.** The forcing-map result had demonstrated a gain, and A2 tested whether moving the remaining state-copy boundary had a similar effect.

**Result.** All six histories remained byte-identical to SHA256 `9143cb696c5acad3d1209956038567a0176cf9749a91f268b36390e92b44bb4d`. H run medians were 0.314050, 0.311450 and 0.311300 s; G medians were 0.318420, 0.316340 and 0.314540 s. The arm medians were 0.311450 s and 0.316340 s, a +0.004890 s (+1.570%) regression against a largest within-arm span of 0.003880 s. Arm ranges did not overlap, although the magnitude was only 1.26x that span. The added mapping carried approximately 96 per-call copyin clauses; the report distinguished these host-resident state copies from the forcing fields' prior device locality. The source change was reverted to A1, all 6/6 carrier checks passed, and `A2_rejected.patch` retained the rejected implementation. The short history-identity test did not establish seven-day verification. Commit `dba6e708a` recorded the rejection, leaving the accepted A1 implementation as the phase-12 endpoint.

**Records.** `diagnostics/noahmp_a2_state_map_20260914/RESULTS.md`; `diagnostics/patch_history/noahmp_gpu_port/README.md`; `project_docs/history_draft/E2/GIT_EVIDENCE.txt`.
<!-- src: diagnostics/noahmp_a2_state_map_20260914/RESULTS.md; diagnostics/patch_history/noahmp_gpu_port/README.md; project_docs/history_draft/E2/GIT_EVIDENCE.txt -->

## Real-case performance phases 13 to 16 and the RRTMG/YSU device ports (2026-09-12 to 2026-09-20)

This era moved the investigation from the first YSU device implementation to controlled real-case measurements on Casper V100s and Derecho A100s. It covered SST and specified-boundary ports, removal of YSU device allocations, RRTMG storage and execution changes, attribution of unified-memory migration, and asynchronous dycore and halo execution. The dated records extended through the A100 radiation and overlap results completed on September 20.

### 2026-09-12: YSU gained a per-column device path

**What.** The YSU carrier refactored `phys/physics_mmm/bl_ysu.F90` into `bl_ysu_col`, `tridi2n_col`, and `tridin_ysu_col`, preserving the vertical recurrences and replacing column-path optional-argument tests with explicit presence flags. It bounded the height search in `get_pblh`. Four `routine seq` directives made the column routines device callable, and `phys/module_bl_ysu.F` gained a horizontal gather/call/scatter kernel for non-BEP cases; the building-effect parameterization retained its host fallback. Both branches initialized the cloud and ice tendency staging arrays. The submodule edit was preserved in `diagnostics/patch_history/ysu_gpu_port/`.

**Why.** The row-oriented scheme and its local arrays needed a column interface before independent horizontal columns could execute on the GPU. The carrier preserved changes that the parent repository did not track inside the uninitialized physics submodule.

**Result.** The host reference oracle passed four flag combinations and 26 optional/BEP profiles with zero differing elements across 21 outputs. Three scheme mutants and four wrapper mutants were detected. The wrapper's native and tracer configurations passed, and its BEP smoke case produced finite output. These carrier gates were host-only or compile-only; device execution was established by the subsequent cyclone campaign, rather than by this initial result.

**Records.** [YSU port carrier README](../../../patches/ysu_gpu_port/README.md); [cyclone validation results](../../../diagnostics/ysu_tc_validation_20260912/RESULTS.md).
<!-- src: diagnostics/patch_history/ysu_gpu_port/README.md; diagnostics/ysu_tc_validation_20260912/RESULTS.md -->

### 2026-09-12 to 2026-09-13: YSU passed the cyclone envelope, with timing confined to L40

**What.** The cyclone campaign compared G-ysu, the GPU-enabled YSU arm; G-host, the same GPU model with only YSU redirected to its original host fallback; and a G-host control with every initial THM value advanced one float32 ULP. The case used a 201×201×21 domain, 120 steps at the shipped 60-second timestep, daytime RRTMG LW/SW, Kessler, revised surface layer, slab, and YSU. Job `5918789.casper-pbs` ran the numerical comparison on casper46 with one NVIDIA L40. Of 745 ordered archive members, only `module_bl_ysu.o` differed between the isolated GPU arms.

**Why.** Host-only oracle results did not establish device correctness or the effect of enabling YSU in a running model. The acceptance metric compared each field's maximum device difference with its measured whole-field THM perturbation envelope, without a tolerance multiplier or floor.

**Result.** All 205 numeric history variables had zero observed G-ysu/G-host difference at all seven saved horizons, and `Times` matched. At the final horizon, the control envelopes included `RTHBLTEN` 2.54313818e-07 K s-1, `PBLH` 0.002807617188 m, and `RUBLTEN` 1.59125193e-08 m s-2; the fixture remained dry and stable, with `KPBL=1`, so it supplied little coverage of the below-PBL exponential branch. Job `5918872.casper-pbs` completed three interleaved timing repeats per arm: median run means were G-ysu 7.496043 s/step, G-host 1.373123 s/step, and CPU 2.689963 s/step; the isolated YSU penalty was 6.122920 s/step, 445.912%, or 5.459119×. Those were L40/Genoa, one-rank measurements against one CPU core, not V100 or whole-node throughput results. The report recorded a common native cc89 relink of the cc70-compiled GPU objects. G-ysu's SHA-256 was `20bc1e02d36efce3956c2a94328827df3b2501653bd30966de81f523a5313e28`. Earlier submissions encountered a CUDA 12.9 PTX JIT setup failure, a history-field mask failure, and a stale CPU communication stub; none supplied accepted timing data.

**Records.** [Cyclone protocol](../../../diagnostics/ysu_tc_validation_20260912/PROTOCOL.md); [cyclone results and executable identities](../../../diagnostics/ysu_tc_validation_20260912/RESULTS.md).
<!-- src: diagnostics/ysu_tc_validation_20260912/PROTOCOL.md; diagnostics/ysu_tc_validation_20260912/RESULTS.md -->

### 2026-09-13: The first LW COLMAX sweep retained the shipping value

**What.** Build job `5925442` and timing job `5927323.casper-pbs` compared `RRTMG_LW_COLMAX` values 1024, 512, and 2048 on `casper29`. Six interleaved runs used the same 400x400x100 fixture, a 2x2 decomposition, dt=1 s, and `radt=1`, giving `STEPRA=60`. The only source difference was the batch constant in `phys/module_ra_rrtmg_lw.F`.

**Why.** The SW batch sweep had favored a smaller value, while LW's inherited 1024 had not been measured. Radiation occupied only 9 of 596 steps, so the campaign separated slow radiation-bearing steps from the ordinary and complete-window partitions.

**Result.** All six runs produced identical output at both history frames, with recorded hash prefixes `d4eb11c78cd90d96` and `8e5c5c9c23629292`. The accepted comparison was:

| COLMAX | Slow-partition sum | Change versus 1024 | Window sum | Change versus 1024 |
|---|---:|---:|---:|---:|
| 1024 | 243.6214 s | reference | 665.919 s | reference |
| 512 | 263.5866 s | +8.195% | 702.895 s | +5.553% |
| 2048 | 245.2992 s | +0.689% | 668.647 s | +0.410% |

The shipping 1024 remained. The B1 persistent-staging conversion, which concerned LW's 78 outer staging arrays, was closed without implementation: doubling the pool cost only +0.689% in the slow partition. Jobs `5927264` and `5927390` landed on casper25 and self-discarded without data. The later real-case LW mapping campaign again retained 1024 on a different geometry.

**Records.** [LW COLMAX results](../../../diagnostics/rrtmg_lw_colmax_20260913/RESULTS.md); [later LW sweep and disposition](../../../diagnostics/rrtmg_v100_port_20260917/candidates/LW_DIRECT/RESULTS.md).
<!-- src: diagnostics/rrtmg_lw_colmax_20260913/RESULTS.md; diagnostics/rrtmg_v100_port_20260917/candidates/LW_DIRECT/RESULTS.md -->

### 2026-09-15: Phase 13 attributed real-case unified-memory faults

**What.** Job `5941495` traced the pre-port executable on casper08 using four V100s, four compute ranks and one quilting rank. The 250x250x60, 5 km ocean case used specified boundaries, `spec_bdy_width=15`, `sst_update=1`, `sst_skin=1`, and fixed `time_step=40`. Address matching attributed GPU unified-memory faults to the host symbols that had faulted the same pages in a 34-step window.

**Why.** The specified-boundary case exercised host branches absent from the periodic configuration. Attribution was needed to distinguish those branches from the requested SST capability work.

**Result.** The window contained 3,142,669 GPU faults, or 92,431/step, and 235,688 host faults, or 6,932/step. The C1 boundary group—`spec_bdyupdate`, `spec_bdyupdate_ph`, `zero_grad_bdy`, and the open/specified branches of `set_physical_bc2d/3d`—accounted for 55.3% of GPU faults and 56.9% of host faults. `advect_scalar_pd` accounted for 11.8% of GPU faults, `rhs_ph` 4.8%, and `moist_physics_prep_em` 2.2%. No `sst_skin_update` symbol appeared in either ranking; the entire surface driver contributed only 87 host faults/step. The profiled 20.67 s/step was instrumented timing, not a clean baseline. Fault shares were not runtime shares: the later record reported only -3.6% runtime improvement for the boundary group.

**Records.** [Phase 13 attribution](../../../diagnostics/phase13/PHASE13B_ATTRIBUTION_RESULTS.md); [later in-model account of the boundary comparison](../../../diagnostics/ysu_p1b_20260916/RESULTS_INMODEL.md).
<!-- src: diagnostics/phase13/PHASE13B_ATTRIBUTION_RESULTS.md; diagnostics/ysu_p1b_20260916/RESULTS_INMODEL.md -->

### 2026-09-15: The SST-skin port passed a corrected numerical oracle

**What.** `phys/module_sf_sstskin.F` became a collapsed horizontal kernel, and the two surrounding surface-driver nests became kernels. The edit removed unused extrema accumulators and interchanged the horizontal loops. The G1 isolated oracle compared PRE, the original host source; POSTH, the edited source executed on the host; and POST, the edited device path, against reference `039a7c8c06e9faf64c9abe317073e0be794bb5fb`.

**Why.** The port supplied `sst_skin=1` device execution. Its `exp`, `sqrt`, and power operations required a device comparison with measured perturbation controls, while the source restructuring itself required exact host agreement.

**Result.** Accepted job `5941499` used a 120x96 tile and 33 random-sign one-ULP input perturbations. PRE/POSTH was exact for both fields under normal and no-FMA code generation. Under normal flags, device SSTSK differed at one element by 3.0518E-05, maximum 1.00 ULP, and DTW1 was exact. Under no-FMA flags, SSTSK differed at eight elements by 3.0518E-05; DTW1 differed at 587 elements with maximum absolute difference 2.3842E-07 and maximum 3591.00 ULP. Every device field lay below the matched control's absolute-difference range or was zero: SSTSK was 0.50x the control, and no-FMA DTW1 was 0.20x its median. All four mutants were caught. Jobs `5941493` and `5941498` were superseded because raw bit-distance and single-realization maximum comparisons produced misleading failures near zero. Compiler inspection confirmed three kernels, but this isolated oracle did not exercise the surrounding driver kernels.

**Records.** [SST-skin port and oracle revisions](../../../diagnostics/phase13/G1_sstskin_port.md).
<!-- src: diagnostics/phase13/G1_sstskin_port.md -->

### 2026-09-15: SST-update moved to the device with an exact abort pre-check

**What.** The `sst_update` block in `phys/module_surface_driver.F` became a main kernel and an albedo-error reduction pre-check. A side-effect-free `xice_eff` reproduced both fatal-error guard chains, including lake zeroing; the host issued the original fatal message when any point failed. A host `PRESENT()` test guarded optional `EMISS` and `TSK_SAVE`, preserving the original host loop as fallback.

**Why.** Device kernels could not invoke `wrf_error_fatal`, and the optional fields were referenced within the body. Both the scientific field updates and the hoisted error decision required independent checks.

**Result.** Accepted oracle version v4, job `5941649` on casper36, was host-exact across all 24 output fields in both code generations. Normal device code differed only in albedo: 99 elements, maximum 5.9605E-08 and 1.00 ULP; no-FMA device code was exact. The site-specific abort counts were `760/1/1` and `380/1/1`, with identical abort decisions. All five mutants were detected after adding a region that exercised the final ice-state rotation and separate configurations for the two fatal sites. Job `5941642` was invalid because missing `-DEM_CORE=1` selected the wrong lake branch; `5941644` lacked magnitude reporting; `5941648` exposed inert mutants masked by the ordinary device albedo difference. The final oracle summary still omitted the abort-decision result, so the primary decision records, rather than its aggregate PASS line, established that coverage. The fallback for absent optionals was not exercised.

**Records.** [SST-update port and oracle revisions](../../../diagnostics/phase13/G1_sstupd_port.md).
<!-- src: diagnostics/phase13/G1_sstupd_port.md -->

### 2026-09-15: The specified-boundary group was bit-identical on the device

**What.** The C1 boundary group gained 24 kernels in `share/module_bc.F` and `dyn_em/module_bc_em.F`. The open branches were included because their guards also admitted specified and nested boundaries. In `spec_bdyupdate_ph`, the automatic `mu_old` array became the private scalar `mu_old_s`; symmetry branches remained outside the port.

**Why.** This group accounted for 55.3% of the measured GPU page faults. Its copy and arithmetic operations also supplied a stricter correctness test than the transcendental SST-skin calculation.

**Result.** Job `5941639` on casper36 compared the original host, edited host, and edited device routines on a 40x32x12 single-tile geometry with 12 variable codes. Normal and no-FMA builds each reported 60 cases and zero failures, with exact host and device agreement. Four cases wrote no elements, so effective coverage was 56 cases. All five mutants failed as required; the mutant that reversed `mu_old` affected 1496-1518 elements per case, covering the scalar substitution. These tests used `spec_zone=1` and one rank; they did not establish multi-rank or wider-zone behavior.

**Records.** [Specified-boundary G1 results](../../../diagnostics/phase13/G1_bc_port.md).
<!-- src: diagnostics/phase13/G1_bc_port.md -->

### 2026-09-15: Increasing the YSU device heap did not improve performance

**What.** Jobs `5941856.casper-pbs` and `5942026.casper-pbs` ran the unchanged executable on casper08 with four V100 32 GB GPUs. The executable SHA-256 was `954c2877092b30c2893481f7af08ea8043519fb0a47cddfda257c8c4bf1707ea`. Trials used 24 steps at a 40-second timestep, discarded eight warmup steps, and compared 1, 2, and 4 GiB device heaps.

**Why.** YSU dominated the existing trace, and its column function contained many device allocations. The sweep tested heap capacity without changing source, arithmetic, or the binary.

**Result.** The median of completed unprofiled trial means was 19.75549 s/step at 1 GiB, 19.82143 s/step at 2 GiB (+0.334%), and 19.77235 s/step at 4 GiB (+0.085%). There were three, three, and two completed trials respectively; the partial third 4 GiB trial was stopped after warmup and excluded. Selected surface fields and `Times` matched at round-trip numeric precision. A separate trace measured YSU at 17.64314 seconds per launch, range 17.31212–17.97870 seconds, or 87.51% of the profiled 20.16158-second timestep. The launch used 123 blocks, 128 threads per block, and 255 registers per thread. Nsight Compute returned `ERR_NVGPUCTRPERM`; it supplied no usable counter attribution. Static inspection found 62 malloc/free sites in the column routine, including 57 entry allocations; these were not measured allocator seconds.

**Records.** [Heap-sweep results](../../../diagnostics/ysu_heap_probe_20260915/RESULTS.md); [probe protocol and stopped-trial disposition](../../../diagnostics/ysu_heap_probe_20260915/README.md); [column resource review](../../../diagnostics/ysu_heap_probe_20260915/PORT_REVIEW.md).
<!-- src: diagnostics/ysu_heap_probe_20260915/RESULTS.md; diagnostics/ysu_heap_probe_20260915/README.md; diagnostics/ysu_heap_probe_20260915/PORT_REVIEW.md -->

### 2026-09-16: The YSU discrimination gate separated scratch allocation from register caps

**What.** Gate P0.5 used E1, a column-count scaling probe; E2, a fixed-size local-scratch probe; and E3, a register-cap probe. Timing jobs `5947160.casper-pbs` and `5947562.casper-pbs` used the same four V100s on casper08, a 1 GiB heap, and measured steps 9–24. The reconstructed control matched all 665 linked device instruction sections of the frozen executable.

**Why.** The heap-capacity result did not distinguish repeated allocation work from limited concurrency, stack traffic, or register effects. A source-level diagnostic was needed before implementing reusable scratch.

**Result.** E1 measured 3.637824, 7.492171, and 17.654083 s/launch at 3,875, 7,750, and 15,625 columns; its fitted exponent was 1.133036. The partial-tile arms were timing-only invalid forecasts. E2 reduced matched YSU kernel time from 17.698846 to 0.019954 s/launch and unprofiled whole-step time from 19.749326 to 2.086964 s, reductions of 99.8873% and 89.4327%. Reachable malloc/free sites changed from 62 / 62 to 0 / 0; stack allocation changed from 1,808 to 8,656 B. This fixed probe hardcoded N=59/Nm=60 and was not a production port: 57 of 301 history fields differed after 24 steps, including maximum PBLH difference 22.3387756 and T difference 0.016998291, although repeated fixed runs matched each other. Register caps of 192 and 128 produced only -0.4853% and -0.2346% median changes with overlapping trial ranges. The gate accepted the scratch-removal direction, not numerical equivalence of the diagnostic. Job `5947414.casper-pbs` was stopped after a temporary-directory boundary violation; its partial timings were excluded. Counter access remained unavailable.

**Records.** [P0.5 results and provenance](../../../diagnostics/ysu_heap_probe_20260915/P05_RESULTS.md); [dated gate follow-up](../../../diagnostics/ysu_heap_probe_20260915/RESULTS.md).
<!-- src: diagnostics/ysu_heap_probe_20260915/P05_RESULTS.md; diagnostics/ysu_heap_probe_20260915/RESULTS.md -->

### 2026-09-16: The reusable YSU workspace passed isolated and in-model checks

**What.** P1b, the pooled-scratch physics implementation, moved 57 column locals and scalar-solver `aul` into 58 arrays owned by `phys/module_ysu_gpu_workspace.F`. `bl_ysu_col` retained its arithmetic and solver order, with the slot as the last subscript. Each GPU column zeroed its own slot before use; the serial host/BEP path used slot 1. The submodule change was installed with a carrier in `diagnostics/patch_history/ysu_gpu_workspace/`.

**Why.** The fixed-size probe established a large allocation-removal benefit but did not preserve the forecast. The reusable implementation needed general bounds, unchanged numerical expressions, and direct PRE-versus-pooled checks.

**Result.** Linked standalone audits in jobs `5949764.casper-pbs` and `5949781.casper-pbs` showed 62 reachable malloc sites and 62 free sites reduced to zero in optimized and strict builds. Optimized column frame size changed 840 → 144 bytes and strict frame size 864 → 128 bytes; register use changed 255 → 254 per thread. All 104 column cases were bitwise identical under both code generations, and all seven scheme/wrapper mutants were detected. The full 125×125 tile passed in `5950021.casper-pbs` after `5950015.casper-pbs` exhausted the original PRE arm's 256 MiB heap; the successful PRE heap was 1 GiB. The host slot remained unsuitable for concurrent OpenMP calls, and OpenMP was disabled in the measured build.

Build `5950094` and in-model job `5950438` compared binaries `3f7a008cd9ff44c8` and `9d65e0b40d9028e5`, both containing the other phase-13 ports and differing only in pooled YSU. Across 30 steps with the first three discarded, the mean changed 18.78396 → 1.15545 s/step, 16.26x, and the median changed 18.20630 → 0.57664 s/step, 31.57x. All 572 variable/frame pairs were bitwise identical with zero read errors. The printed `15.12319`, `1.11852`, and `13.52x` summary was rejected because its regex included output and boundary-read timers; the retained values used only `Timing for main`. Three radiation steps at ~5.78 s occupied 55.6% of the measured window, versus ordinary steps at ~0.577 s. The rewritten comparator superseded earlier false IDENTICAL verdicts that had skipped failed reads. The subsequent production-binary scan closed the carrier's stale standalone-only allocation caveat by finding zero direct and reachable YSU allocations in `wrf.exe`.

**Records.** [P1b acceptance report](../../../diagnostics/ysu_p1b_20260916/REPORT.md); [in-model result and timing correction](../../../diagnostics/ysu_p1b_20260916/RESULTS_INMODEL.md); [workspace carrier](../../../patches/ysu_gpu_workspace/README.md); [production allocation audit](../../../diagnostics/STATIC_SCAN_20260916.md).
<!-- src: diagnostics/ysu_p1b_20260916/REPORT.md; diagnostics/ysu_p1b_20260916/RESULTS_INMODEL.md; diagnostics/patch_history/ysu_gpu_workspace/README.md; diagnostics/STATIC_SCAN_20260916.md -->

### 2026-09-16: Static allocation and performance-trap scans bounded the remaining problems

**What.** Independent scans inspected the post-YSU executable `9d65e0b40d9028e5a3525c11f9d2803ac983d66b0d8d6b15e6f6cb9254cdb250`, its linked device call graph, canonical sources, and matching compiler inputs. The allocation scan covered 906 device functions, 5,807 resolved calls, 1,618 source files, and 184 `routine seq` routines. The second scan recompiled 106 GPU units with diagnostic messages enabled and examined temporaries, allocations, implicit copies, launches, synchronization, spills, host touches, and reductions.

**Why.** After the YSU fix, radiation dominated the real-case window. The scans checked for additional device-allocation failures and for surviving host work without treating an obsolete pre-port trace as a current timing profile.

**Result.** The production binary contained eight malloc and eight free sites in four device bodies. YSU and all 445 device bodies attributed to `dyn_em` had zero reachable allocations. The only active allocation owner in the staged ocean case was SW `vrtqdr_sw`'s `ztdn`, emitted at two inline sites; classic Noah was not selected, and Noah-MP had no land columns among the 62,001 mass-grid columns. LW and SW used 255 registers with linked stacks of 2000 B and 864 B; compiler diagnostics confirmed spills without measuring their runtime cost. Successful compiles contained 428 whole-array implicit references, comprising 427 copy references and one allocation reference; compiler clauses did not prove physical over-copying. WSM6 requested 20 allocation/free pairs per rank per step, approximately 48.375 MB per call, but the old trace contained only nine underlying `cuMemAllocManaged` calls in total. No additional previously undocumented trap class or current order-of-magnitude penalty was established. A literal search for allocator names in SASS had produced a false negative; relocation-resolved calls supplied the accepted allocation evidence.

**Records.** [Consolidated static scan](../../../diagnostics/STATIC_SCAN_20260916.md); [device-allocation scan](../../../diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/REPORT.md); [performance-trap scan](../../../diagnostics/perftrap_scan_20260916/REPORT.md).
<!-- src: diagnostics/STATIC_SCAN_20260916.md; diagnostics/devalloc_scan_20260916/scan_GQ8zQgdK/REPORT.md; diagnostics/perftrap_scan_20260916/REPORT.md -->

### 2026-09-17: Pooling shortwave ztdn removed the remaining active device allocations

**What.** The SW quadrature scratch `ztdn` became persistent `sp_ztdn(nlayers+1,nslot)`, reused by each column through the spectral and clear/total-sky calls. The accepted interface was a contiguous assumed-shape dummy. Controlled baseline B and pooled candidate C changed only `module_ra_rrtmg_sw.o`; an explicit model comparison bridged the baseline relink to production executable `9d65e0b40d9028e5a3525c11f9d2803ac983d66b0d8d6b15e6f6cb9254cdb250`.

**Why.** Traces measured SW solver time at 3.6466 s/call/rank against LW's 1.1096 s/call/rank, and linked code exposed two SW malloc/free sites. The change tested scratch ownership while preserving quadrature arithmetic and the original column mapping.

**Result.** The final linked SW allocation/free counts changed from two each to zero; registers remained 255 and frame size changed 848 → 888 bytes. Normal and no-FMA host/device oracles passed 288 cases and 23,646,480 output elements per control, and all deliberate errors were caught. Daytime, synthetic night, radiation-off, and a different decomposition passed exact whole-model comparisons, with 301 variables for radiation-enabled cases and 269 with radiation disabled. An explicit-shape candidate was rejected after a one-ULP host-oracle difference. The independent audit passed 29673 checks.

Job `5956945.casper-pbs` on private casper08 measured four interleaved repetitions per arm. Radiation-step medians changed 5.85230 → 5.14874 s (-12.02%); incremental radiation changed 5.27624 → 4.57275 s (-13.33%); the steady-window mean changed 1.15202 → 1.08011 s (-6.24%); complete-launch time changed 59.85163 → 56.44391 s (-5.69%). Ordinary medians changed 0.57665 → 0.57600 s (-0.11%), below the repeat floor. Job `5956861` stopped before model execution because its node query was too broad and supplied no timing data.

**Records.** [ztdn implementation, gates, and timing](../../../diagnostics/rrtmg_ztdn_20260916/RESULTS.md); [dated production-scan context](../../../diagnostics/STATIC_SCAN_20260916.md).
<!-- src: diagnostics/rrtmg_ztdn_20260916/RESULTS.md; diagnostics/STATIC_SCAN_20260916.md -->

### 2026-09-17: Phase 14 measured ordinary-step hotspots and corrected CPU placement

**What.** Phase 14 enabled WRF's 55 section timers on matched GPU and CPU builds, repaired unmatched timer boundaries, and measured the 250×250×60 specified-boundary case with radiation disabled. The runs used fixed dt=40 s and 30 steps, discarding the first three. Builds `7500039`/`7500040`, GPU job `7500043`, CPU job `7501303`, and placement sweeps `7501266` and `7501400` established the comparison.

**Why.** The post-YSU ordinary step remained slow, and the CPU reference depended strongly on placement. Whole-step and section timing were needed to locate remaining host work and to check whether the GPU edits had damaged the CPU path.

**Result.** The pre-action-1 GPU mean was 0.46448 s/step. Five host-only boundary/tendency sections accounted for 0.13479 s/step against 0.01296 on the CPU; the instrumented GPU's leaf coverage was 84.7%. On the dual-socket CPU node, changing `--map-by slot` to `--map-by numa` changed 32-rank timing from 0.98152 to 0.32418 s/step and 64-rank timing from 0.39741 to 0.22789 s/step. A rebuilt older-tree control and the current CPU source agreed within 0.8%. The GPU node showed the opposite placement result: slot mapping gave 0.46364 s/step, versus 1.51746 for core-bound NUMA mapping and 1.52372 for NUMA binding. An older Casper-built CPU executable failed with signal 4 in job `7500671`; it contained 4,482 AVX-512 instructions incompatible with the Derecho CPU. The earlier blanket statement that the port had no async clauses was corrected: halo packing already used `async(1)`, while the timed physics and dycore regions were synchronous.

**Records.** [Phase 14 measurement and placement results](../../../diagnostics/phase14_hotspot_20260917/RESULTS.md).
<!-- src: diagnostics/phase14_hotspot_20260917/RESULTS.md -->

### 2026-09-17: Five boundary and tendency hotspots moved off the host

**What.** Phase 14 action 1 ported `flow_dep_bdy`, the `relax_bdytend_core` and `mass_weight` work called by dry/scalar relaxation, `calculate_phy_tend`, and the six `add_*` helpers used by the physics-tendency dispatchers. The retained change added 49 directive lines across four source files, with unchanged executable statements. Data regions kept `rfield` and `rscalar` scratch on the device between producer and consumers. The installed commit was `67ca39323`.

**Why.** These sections repeatedly touched managed fields on the host between device kernels. The initial whole-file candidate also covered `advance_ppt`, but that section measured only 0.000003 s/step and most of its nests were inactive.

**Result.** Build `7506118` and same-node A-B-B-A job `7507028`, meaning baseline/candidate/candidate/baseline order, measured 0.46448 → 0.30571 s/step, -34.18%, with a 0.15877 s effect against a 0.00120 s within-arm span. Raw-bit comparison found zero differences in 269 variables and 174,165,470 elements. The five target sections changed from 0.13479 to 0.02891 s; the instrumented comparison attributed another 0.05392 s of improvement to untouched sections. Runtime accelerator timing showed zero explicit transfer lines for the new routines, despite conditional copy clauses in compiler output. The `advance_ppt` addition was reverted, so the preliminary report's 51 kernel sites did not describe the retained change. A later recount of the post-port profile identified YSU as the largest individual kernel at 20.320 ms/rank/step; the earlier claim that halo packing was largest described the pre-port profile.

**Records.** [Phase 14 accepted result](../../../diagnostics/phase14_hotspot_20260917/RESULTS.md); [preliminary port report](../../../diagnostics/phase14_hotspot_20260917/PORT_REPORT.md); [corrected post-port inventory](../../../diagnostics/phase15_nsight_20260917/NONRADIATION_BOTTLENECKS_RANKED.md); [era commit summary](../../../README.GPU.md).
<!-- src: diagnostics/phase14_hotspot_20260917/RESULTS.md; diagnostics/phase14_hotspot_20260917/PORT_REPORT.md; diagnostics/phase15_nsight_20260917/NONRADIATION_BOTTLENECKS_RANKED.md; README.GPU.md -->

### 2026-09-17: Surface-driver inspection separated ocean mapping from land physics

**What.** A read-only diagnosis inspected the saved surface-driver source, optimized objects, compiler clauses, and accelerator profile. It checked Noah-MP mapping, the lake and sea-ice branches, scratch allocation, and the exact section-timer boundary for the all-ocean fixture.

**Why.** The surface section remained about 8.0x slower than the CPU and became the largest section after action 1. Its name did not identify which work or synchronization it enclosed.

**Result.** Noah-MP returned before its land solver because the case contained no land, lake, or sea-ice cells, but its surrounding maps still performed 41.375 MB of logical host reads/writes per largest rank per step. Surface-subtree kernels accounted for 10.216 ms/rank/step, including 7.109 ms of Noah-MP forcing/reset work, and recurring explicit transfers accounted for about 0.115 ms. The separately measured section was 50.752 ms; the approximately 40.42 ms / 79.65% remainder was a cross-pass accounting residual, not measured page-fault time. The timer also enclosed `HALO_PWP`, including exchange calls despite disabled field packing. Optimized lake code skipped forcing loads and physics when the mask was false. Surface scratch used 39 managed-allocation helper sites rather than demonstrated unmanaged stack storage. The six whole-field sfclayrev descriptors exposed 27.027 MB/rank versus 0.375 MB of useful bottom-plane input, but the records did not demonstrate a physical whole-array copy. No source change or new runtime measurement was made.

**Records.** [Surface-driver diagnosis](../../../diagnostics/phase14_hotspot_20260917/SFC_DRIVER_DIAGNOSIS.md).
<!-- src: diagnostics/phase14_hotspot_20260917/SFC_DRIVER_DIAGNOSIS.md -->

### 2026-09-17: Relaxation timer scope and boundary-band counts were corrected

**What.** A source-only change added nine timer names and 26 timer calls around dry/scalar relaxation and moved four `relax_bdytend_core` compute directives outside their boundary-band loops. It preserved non-OpenACC source in the boundary routine and retained the scratch data regions. Static checks covered timer balance, nested paths, and the analyzer's treatment of parent sections.

**Why.** The initial report had compared a 25.09 ms parent section with much smaller device time and attributed the difference too strongly to launch overhead. It also understated the calls remaining after loop hoisting.

**Result.** The source audit established that the dry parent included `rk_addtend_dry` and `spec_bdy_dry`, while the scalar parent included `spec_bdy_scalar`; both reached unported `spec_bdytend`. Runtime namelist normalization forced `spec_zone=1` and `relax_zone=14`, giving 13 bands per active edge, rather than the three inferred from the earlier namelist output. The corrected source-based launch estimate was 156 → 12 launches/rank/step, not four; it was not runtime-verified. The earlier section/kernel subtraction mixed runs, rank reductions, and warmup windows. No build, model comparison, or performance test was performed for this patch. It remained preserved as `relax_bdy_unbuilt.patch`; stage 2a later measured relaxation time 0.00296 → 0.00162 s/step without this mapping change.

**Records.** [Relaxation source report](../../../diagnostics/phase14_hotspot_20260917/RELAX_BDY_REPORT.md); [phase-16 disposition](../../../diagnostics/phase16_async_overlap_20260919/RESULTS.md); [later async measurement](../../../diagnostics/phase16_async_overlap_20260919/STAGE2A_RESULTS.md).
<!-- src: diagnostics/phase14_hotspot_20260917/RELAX_BDY_REPORT.md; diagnostics/phase16_async_overlap_20260919/RESULTS.md; diagnostics/phase16_async_overlap_20260919/STAGE2A_RESULTS.md -->

### 2026-09-17 to 2026-09-18: Nsight measured migration, scaling, and kernel occupancy

**What.** Phase 15 ran 60-step, radiation-on/off arms on one, two, and four A100s and matched 64- and 128-rank CPU arms. Builds `7508458` and `7508503` used GPU `6af974cc` and CPU `5e61e6c9` binaries from `ec6c1eb32`. GPU timing job `7508538`, CPU jobs `7508598` and `7519860`, Nsight Systems job `7517012`, and Nsight Compute (NCU) jobs `7522066` and `7526406` separated clean timing from device and host diagnostics. Ordinary-step means excluded startup, the history-write step, and radiation steps.

**Why.** Shorter earlier runs did not resolve the history-write discontinuity, the cost of enabling radiation between radiation calls, or whether poor device utilization came from cell kernels, column kernels, or managed-memory activity.

**Result.** Radiation-off ordinary steps were 0.83997, 0.47609, and 0.30953 s for one, two, and four A100s, versus 0.22960 and 0.22734 s for the CPU arms. Four GPUs were 1.362× slower than the 128-rank CPU. Radiation-step time was 4.0257 s on four GPUs versus 1.78235 s on the CPU. At four GPUs, the trace measured kernel union 0.12937 s/step, copy-engine time 0.04711 s/step, and device-busy union 0.15140 s/step. Unified virtual memory (UVM) tracing recorded 244.8 MB host-to-device (H2D) and 245.1 MB device-to-host (D2H) per rank per step in 9,529 transfers; this included migration invisible to the earlier explicit-transfer report. Host sampling attributed 45.5% of non-profiler CPU samples to `libcuda.so` and 9.3% to WRF code, without isolating fault service from all driver activity.

The inventory contained 337 distinct kernels and 3,188 launches/rank/step. Whole-window SM issue was 1.41% of peak. Selected cell-parallel kernels achieved 52.1%–61.6% occupancy, while YSU and Noah-MP mapping achieved 7.2%; YSU used 254 registers, 123 blocks, and 65.6 long-scoreboard cycles per instruction. These NCU results superseded the same report's stale closing claim that per-kernel counters had not run. The profiled wall step rose 0.30953 → 0.46363 s and was not a benchmark. Subsequent host-touch ports reduced measured kernel time as well as clean step time, superseding the initial claim that the deficit could not be explained by missing host ports.

**Records.** [Phase 15 measurements](../../../diagnostics/phase15_nsight_20260917/RESULTS.md); [capture setup and placement](../../../diagnostics/phase15_nsight_20260917/README.md); [subsequent controlled port results](../../../diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md).
<!-- src: diagnostics/phase15_nsight_20260917/RESULTS.md; diagnostics/phase15_nsight_20260917/README.md; diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md -->

### 2026-09-18: Runtime address maps identified migrating model fields

**What.** `frame/module_wrf_addrmap.F` walked `grid%head_statevars` once under `WRF_ADDRMAP=1`, recording field names, addresses, and extents without reading field data. Build `7527545`, binary `b925c445`, and job `7527628` on deg0034 joined this map to the CPU faulting instruction and address records over steps 21–28.

**Why.** Aggregate migration and fault-symbol rankings could not establish which state fields moved or distinguish registry storage from non-registry scratch.

**Result.** The map covered 915 fields and 617.8 MB of registry state per rank. Of 492.8 MB migrated per rank per step, 53.9% mapped to registry fields and 111 fields moved. `rv_tend` and `ru_tend` moved 24.75 and 24.62 MB/step, making 2.88 and 2.89 round trips; `moist` moved 24.75 MB/step and `t_2` 17.00 MB/step. The symbol/field cross-table identified `spec_bdytend`, `spec_bdy_final`, `moist_physics_finish_em`, and `phy_prep_part2` as host touchers of the leading tendency and prognostic fields. Another 226.9 MB/step lay outside the registry map and was not assigned to named scratch arrays. A map-enabled clean run measured 0.31153 s/step versus the earlier different-node 0.30953 s/step, +0.65%. An initial join reported 100.0% unattributed because a second pass had overwritten the first pass's map; using the same-process map produced the retained 53.9% attribution.

**Records.** [UVM field attribution and map correction](../../../diagnostics/phase15_uvm_attrib_20260918/RESULTS.md).
<!-- src: diagnostics/phase15_uvm_attrib_20260918/RESULTS.md -->

### 2026-09-18: Phase 15 action 2 halved migration and reversed the CPU comparison

**What.** The measured action-2 candidate covered four formerly host-only routines: `spec_bdytend`, `spec_bdy_final`, `moist_physics_finish_em`, and five active nests in `phy_prep_part2`. It used 21 directive lines over 15 nests, with unchanged executable arithmetic. `spec_bdy_final` used `firstprivate` for conditionally assigned coupling scalars. The production increment `c754b2dc5` recorded three newly added routines because the specified-tendency port had already landed separately.

**Why.** Fault addresses linked these routines directly to the repeatedly migrating momentum tendencies, prognostic fields, diabatic fields, and PBL tendencies.

**Result.** Build `7528422` produced `a22bb6b1`; A-B-B-A job `7528507` measured 0.30975 → 0.21793 s/step with radiation off, −29.64%, and 0.37263 → 0.27915 s/step with radiation on, −25.09%. Radiation steps changed 4.02475 → 3.92800 s, −2.40%. The effect was 0.09182 s against a candidate repeat span of 0.00004 s. All 269 variables and 261,248,205 elements compared identically, and four A100s were 1.043× faster than the 0.22734 s/step CPU reference. Paired UVM passes measured H2D 244.6 → 127.7 MB and D2H 245.5 → 127.7 MB per rank per step, with counts changing 9,627 → 4,902 transfers. A separate paired device-timeline comparison measured kernel union 0.13684 → 0.08982 s/step despite added launches. The compiler generated extrema reductions in `moist_physics_finish_em`; their small scalar transfers were observed at runtime. The PBL-driver section increased 0.03804 → 0.04693 s, a regression explained and removed by action 3.

**Records.** [Action-2 implementation and A/B evidence](../../../diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md); [installed three-routine increment](../../../README.GPU.md).
<!-- src: diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md; README.GPU.md -->

### 2026-09-18: Phase 15 action 3 removed residual host touches

**What.** Six directives moved one PBL-driver initialization nest, one surface-driver ratio nest, and four `curvature` nests to the device. Build `7529422` produced `9bcd1f2b`; A/B job `7529453` compared it with action-2 binary `a22bb6b1`. The change was committed as `1d5f40627`.

**Why.** The newly device-resident PBL tendencies were still zeroed on the host by `pbl_driver`, while the surface driver and curvature preparation retained substantial host faults.

**Result.** Radiation-off ordinary steps changed 0.21817 → 0.17637 s/step, −19.16%; both candidate repeats gave 0.17637. Radiation-on ordinary steps changed 0.28181 → 0.23637 s/step, −16.1%, and radiation steps 3.93792 → 3.88372 s, −1.4%. Raw-bit comparison again found zero differences across 269 variables and 261,248,205 elements. H2D and D2H each changed 127.7 → 59.0 MB/rank/step, −53.8%; transfer count changed 4,837 → 2,190 and copy-engine time 0.02176 → 0.00949 s. The PBL-driver section changed 0.04693 → 0.01855 s, removing the action-2 regression. The surface section changed 0.05127 → 0.04436 s. Runtime evidence did not show the large whole-array transfer suggested by the compiler's unbounded optional-field clauses. The cumulus-driver section increased 0.00119 → 0.00440 s despite disabled cumulus; this record did not attribute that increase.

**Records.** [Action-3 measurements](../../../diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md); [era commit summary](../../../README.GPU.md).
<!-- src: diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md; README.GPU.md -->

### 2026-09-18: Phase 15 action 4 rejected the remaining mapping candidates

**What.** Builds `7529547` and `7529641`, with A/B jobs `7529559` and `7529962`, tested a device Noah-MP output map and two additional surface-driver nests against the action-3 baseline. The surface nests were also measured independently after removing the output-map directive.

**Why.** The residual trace contained 817 host page faults per rank per eight steps; the output map accounted for 61.2% and the surface nests 11.7%. The experiment tested whether the earlier successful host-touch approach still applied to these producers and consumers.

**Result.** The combined candidate was bit-identical but changed radiation-off ordinary timing from 0.17567 to 0.17780 s/step, +1.22%, and radiation-on timing by +1.02%. H2D and D2H each increased 59.0 → 72.8 MB/rank/step; CPU faults increased 183 → 246 per rank per step. The output map's predicted whole-array clauses did not produce explicit transfers; the recorded explanation was that the device writes were followed by host readers, creating additional migration. The surface-only candidate measured 0.17619 → 0.17681 s/step with radiation off, +0.35%, only 0.51x the larger repeat span; radiation-on timing changed 0.23659 → 0.23962 s/step, +1.28%. Neither candidate was retained or committed. Fault-count reduction alone did not establish performance benefit after the earlier ports.

**Records.** [Action-4 rejected candidates](../../../diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md).
<!-- src: diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md -->

### 2026-09-18: The post-action-3 scaling and device budget were remeasured

**What.** Timing job `7530066`, Nsight job `7530068`, and export job `7530212` retook all six GPU arms using action-3 binary `9bcd1f2b` on one node. The runs retained 60 steps and radiation-on/off configurations.

**Why.** The earlier scaling curve and device budget preceded the two accepted host-touch ports and could no longer represent the executable.

**Result.** The report's radiation-off ordinary-step values were 0.43509, 0.24150, and 0.17581 s/step on one, two, and four A100s, with repeat spans ≤ 0.00076. The four-GPU result was 1.293× faster than the 0.22734 s/step CPU reference. Reported scaling was 1.802× from one to two GPUs, 1.374× from two to four, and 2.475× overall. At four GPUs the measured kernel union was 0.07632 s/step, copy-engine time 0.01584 s/step, and busy union 0.08682 s/step; the idle split's absolute values were rescaled from a profiled trace and were not independent clean timers. UVM tracing measured 59.1 MB per direction per rank per step. Whole-window SM issue, in percent of peak, remained 1.81, 3.42, and 2.12 on one, two, and four GPUs. Stage 4 subsequently used explicit startup/history/radiation exclusions and warned that the earlier scaling script's `NR>3` means were not directly comparable; the retained final four-GPU radiation-off measurement was 0.16269 s/step after async changes.

**Records.** [Post-action-3 scaling and hardware results](../../../diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md); [later window correction](../../../diagnostics/phase16_async_overlap_20260919/STAGE4_RESULTS.md).
<!-- src: diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md; diagnostics/phase16_async_overlap_20260919/STAGE4_RESULTS.md -->

### 2026-09-18: SW combined column lanes, transport layout, and larger batches

**What.** The V100 SW port changed the solver from one-thread gangs to vector lanes, transposed 39 transport pools to column-first layout, and raised `RRTMG_SW_COLMAX` from 512 to 8192. L39 denoted the 39-pool transpose; its helper interfaces passed whole pools with retained leading dimension and slot, avoiding strided argument sections. `pfd` and `pfu` became `INTENT(INOUT)` so other columns' slots remained defined. Commit `6e5f84369` installed this combination.

**Why.** The original SW solver used one active lane per warp. Changing mapping alone at the small batch size left only four vector blocks, so mapping, storage access, and batch size were measured separately.

**Result.** Job `5973946` on exclusive casper24 used four V100 compute ranks, one quilting rank, three repetitions, 60 steps, and disabled history for timing. Its radiation-cost proxy was the mean radiation step minus the mean ordinary step:

| Cumulative arm | Radiation-cost proxy | Ordinary step | Whole-run wall | Wall change versus base |
|---|---:|---:|---:|---:|
| Base, COLMAX 512 | 4.561 s | 0.3844 s | 71.50 s | reference |
| COLMAX 8192 | 4.077 s | 0.3448 s | 65.01 s | -9.07% |
| Plus column lanes | 3.314 s | 0.3457 s | 59.05 s | -17.41% |
| Plus L39 | 2.286 s | 0.3456 s | 50.75 s | -29.02% |

The full combination's radiation-cost change was -49.9%. Profile job `5974064` measured SW solver device time 9.376 → 2.854 s, -69.6%, over its three-call window. All 292 floating history fields were bit-identical after 40 simulated minutes, including batch-size variants. The committed source matched the measured source at hash prefix `ddf3df97`. Mapping alone regressed about +32%; the larger-batch-only arm nevertheless improved timing, so the record's assertion that no individual change won was too broad. Z14, deletion of a 14-vector zeroing loop, measured -0.10% wall within repeat spread and was not adopted or independently verified bitwise. Timing on casper25 was discarded: the same baseline radiation measurement was 11.53 s there versus 4.56 s on casper24. Later source inspection corrected the description of L39 as principally two-dimensional level vectors and rejected the example of an absent `sp_taucmc` pool; the measured benefit remained valid.

**Records.** [V100 SW campaign summary](../../../diagnostics/rrtmg_v100_port_20260917/RRTMG_SW_PORT_AND_NEXT_MOVES.md); [direct experiment](../../../diagnostics/rrtmg_v100_port_20260917/candidates/DIRECT/RESULTS.md); [SW provenance patches](../../../patches/rrtmg_sw_column_port/README.md); [later source correction](../../../diagnostics/rrtmg_diagnosis_20260919/RESULTS.md).
<!-- src: diagnostics/rrtmg_v100_port_20260917/RRTMG_SW_PORT_AND_NEXT_MOVES.md; diagnostics/rrtmg_v100_port_20260917/candidates/DIRECT/RESULTS.md; diagnostics/patch_history/rrtmg_sw_column_port/README.md; diagnostics/rrtmg_diagnosis_20260919/RESULTS.md -->

### 2026-09-18: LW retained sequential stage routines and rejected lane-mapping variants

**What.** The LW campaign converted 20 stage-routine directives from `routine vector` to `routine seq`, while preserving the solver's `gang num_gangs(ncol) vector_length(1)` mapping and `COLMAX=1024`. Separate candidates added column lanes, a 14-pool transport transpose, larger batches, and transposes of `s_taut`, then `s_cldfmc` and `s_taucmc`. Only the sequential-routine change was adopted as `3e2b76c2c`.

**Why.** SW's accepted changes made LW the largest remaining radiation kernel. The campaign tested whether the same layout and mapping changes improved LW, while preserving the one-thread solver mapping that had guarded against the earlier device scheduling failure.

**Result.** Builds `5974103` and `5974123` and timing jobs `5974113` on casper30 and `5974136` on casper24 used three repeats with history disabled. On casper24 the radiation-cost proxy changed 2.2866 → 1.9201 s, -16.03%, and wall time 50.842 → 47.779 s, -6.02%. The mapped 14-pool candidate measured 1.9997 s; raising its cap to 16384 measured 2.3098 s, worse than the base. Later timing jobs `5974189` and `5974222` found that transposing `s_taut` helped the mapped arm, but adding the cloud arrays changed 1.9561 → 2.0659 s. The best mapped variants, -14.38%/-14.64%, still lost to the matching sequential-only values, -15.96%/-16.31%.

Mapping, batching, and the tested transposes were bit-identical across all 292 floating fields. The accepted sequential-routine conversion was not: 60 of 292 fields differed after 40 minutes, including T/THM 0.0864 K, PBLH 45.7 m, U/V 0.0115 m/s, and W 0.00203 m/s. The source matched oracle `a009_lw_seq`, the sequential-routine comparison, at `32a6226872e7d2e2bac2453496cf0c59`; the oracle was exact under `-Mnofma -Kieee` on host and GPU. Diagnosis localized the initiating normal-flag difference to 11 flux cells at one float32 ULP, maximum 3.05e-5 W/m2. These short oracle and model results did not establish a seven-day verification result. The later source review confined the mapping rejection to the designs actually measured: only three hot staging arrays, not all eight, had been transposed.

**Records.** [LW measurements and staging addendum](../../../diagnostics/rrtmg_v100_port_20260917/candidates/LW_DIRECT/RESULTS.md); [LW patch disposition and oracle identity](../../../patches/rrtmg_lw_column_port/README.md); [later diagnosis](../../../diagnostics/rrtmg_diagnosis_20260919/RESULTS.md).
<!-- src: diagnostics/rrtmg_v100_port_20260917/candidates/LW_DIRECT/RESULTS.md; diagnostics/patch_history/rrtmg_lw_column_port/README.md; diagnostics/rrtmg_diagnosis_20260919/RESULTS.md -->

### 2026-09-19: Phase 16 made section timing valid for asynchronous work

**What.** Stage 0 added `WRF_PROF_SYNC=1` to drain all device queues at both ends of section and step clock intervals in `frame/module_wrf_prof.F`. Build `7530849` produced baseline `e4ba0113`; A/B job `7530898` compared it with phase-15 action-3 binary `9bcd1f2b` on four A100s.

**Why.** Host clocks around driver calls no longer included all device work after compute regions became asynchronous. Draining only at interval exit could charge work left by another section to the wrong timer.

**Result.** The comparison was bit-identical across 269 variables and 261,248,205 elements. With instrumentation disabled, radiation-off clean timing changed 0.17551 → 0.17726 s/step, reported as +0.00176 (+1.00%); radiation-on ordinary timing changed 0.23671 → 0.23654 s/step, −0.00017 (−0.07%). The drain routine did not execute in those clean passes, and the record made no performance claim. With section timing enabled, drain OFF/ON changed `SOLVE_EM_TOTAL` from 0.17646 to 0.17668 s, +0.12%. Stage 0 became the baseline for subsequent async A/Bs. Its report's wording about zero async clauses applied too broadly: halo packing already used queue 1, while the compute regions being changed were synchronous.

**Records.** [Stage-0 timer validation](../../../diagnostics/phase16_async_overlap_20260919/STAGE0_RESULTS.md); [existing halo queue and compute scope](../../../diagnostics/phase16_async_overlap_20260919/STAGE2A_RESULTS.md).
<!-- src: diagnostics/phase16_async_overlap_20260919/STAGE0_RESULTS.md; diagnostics/phase16_async_overlap_20260919/STAGE2A_RESULTS.md -->

### 2026-09-19: Stage 2a made the dycore queue asynchronous

**What.** Stage 2a added 524 `async(1)` clauses and 125 `wait(1)` lines across eight dycore/boundary files, preserving every executable statement. It used the halo pack's existing queue and MPI-side drains. The advection routines with large intervening host regions remained synchronous. Build `7531072` produced `aecc43ae`; A/B job `7531128` ran on `deg0047`.

**Why.** Synchronous compute constructs repeatedly blocked the host. One ordered queue preserved kernel order, while explicit waits protected host accesses and transitions to synchronous physics.

**Result.** Radiation-off ordinary timing changed 0.17547 → 0.16605 s/step, −5.37%, with reported effect 0.00943 s against a 0.00068 s repeat span. Radiation-on ordinary timing changed 0.23624 → 0.22646 s/step, −4.14%. Baseline/candidate and candidate/repeat comparisons were all bit-identical with radiation off and on: 269 variables and 261,248,205 elements off, 301 variables and 267,200,301 elements on. Paired Nsight passes measured CUDA-sync idle 0.01594 → 0.00927 s/rank/step, −41.83%, and CUDA-launch idle 0.01544 → 0.01258 s/rank/step, −18.52%. Kernel time changed 0.07972 → 0.07883 s and copy-engine time 0.01581 → 0.01551 s. MPI idle increased 0.08839 → 0.09540 s; the later barrier probe showed that this increase alone did not establish skew as the dominant halo cost. UVM traffic stayed approximately flat at 61.9 → 61.8 MB in each direction per rank per step.

**Records.** [Stage-2a implementation, identity checks, and timing](../../../diagnostics/phase16_async_overlap_20260919/STAGE2A_RESULTS.md); [later halo decomposition](../../../diagnostics/phase16_async_overlap_20260919/PROBE_RESULTS.md).
<!-- src: diagnostics/phase16_async_overlap_20260919/STAGE2A_RESULTS.md; diagnostics/phase16_async_overlap_20260919/PROBE_RESULTS.md -->

### 2026-09-19: Stage 2c made halo unpack asynchronous

**What.** Two `async(1)` clauses were added to the unpack kernels in `external/RSL_LITE/f_pack.F90`, joining the already asynchronous pack kernels and dycore. Build `7531295` produced `7f98b793`; same-node job `7531333` compared it against stage 2a.

**Why.** The two unpack kernels still ended each invocation with an implicit host barrier, accounting for about 686 unpack launches per rank per step outside stage 2a's dycore-file scope.

**Result.** Radiation-off ordinary timing changed 0.16521 → 0.16174 s/step, −0.00347 (−2.10%); radiation-on ordinary timing changed 0.22618 → 0.22254 s/step, −0.00364 (−1.61%). All four baseline and repeat comparisons were bit-identical, covering 269 variables / 261,248,205 elements off and 301 / 267,200,301 on. The history-write comparison also exercised the potential hazard of host reads following an asynchronous unpack. In the paired trace, MPI idle changed 0.08975 → 0.06925 s/rank/step, −22.84%; sync idle changed 0.00945 → 0.00685 s, −27.54%. Kernel time was 0.07863 → 0.07872 s, +0.11%, and migration remained 61.8 MB per direction. These table values were retained instead of the report's inconsistent prose conversion to 2.05 ms/step. The independent scaling campaign later measured the accepted binary at 0.16269 s/step.

**Records.** [Stage-2c A/B and identity results](../../../diagnostics/phase16_async_overlap_20260919/STAGE2C_RESULTS.md); [independent scaling measurement](../../../diagnostics/phase16_async_overlap_20260919/STAGE4_RESULTS.md).
<!-- src: diagnostics/phase16_async_overlap_20260919/STAGE2C_RESULTS.md; diagnostics/phase16_async_overlap_20260919/STAGE4_RESULTS.md -->

### 2026-09-19: Halo probes separated skew and residual wait and repriced packing

**What.** Probe build `7531221`, binary `73005c62`, and job `7531242` inserted a barrier before exchanges on the stage-2a tree. Build `7531405` and job `7531472` repeated the instrumentation on stage 2c. The probes timed pre-post rank skew, post-barrier waits, `RSL_LITE_PACK` host work, and communicator/topology lookup.

**Why.** Increased MPI idle did not distinguish late peers from transfer delay. Topology lookup and the remaining packing overhead required direct measurements before an implementation decision.

**Result.** With radiation off, the first probe attributed 0.01189 s/rank/step, 30.1%, to skew and 0.02757 s, 69.9%, to residual wait. With radiation on, skew was 0.03899 s, 59.3%. The residual included post-barrier jitter, so it was not measured wire time or recoverable overlap. `RSL_LITE_PACK` cost 0.00836 s/rank/step over 1380 calls/step; topology lookup cost only 0.00013 s, 1.6%. On stage 2c, pack host time fell to 0.00369 s/rank/step, −56%, or 2.7 µs/call, while topology remained 0.00013 s. Radiation-off skew/residual shares became 29.6%/70.4%; radiation-on skew was 59.5%. The probes changed execution by inserting barriers and supplied decomposition rather than clean performance figures. They removed the evidential basis for a topology-cache change and reduced the measured cost associated with the unimplemented pack-batching stage.

**Records.** [Both halo-probe campaigns](../../../diagnostics/phase16_async_overlap_20260919/PROBE_RESULTS.md).
<!-- src: diagnostics/phase16_async_overlap_20260919/PROBE_RESULTS.md -->

### 2026-09-19: Stage 4 remeasured the accepted async scaling curve

**What.** Job `7531402` ran stage-2c binary `7f98b793` on one, two, and four A100s on the same node, using forward/reverse interleaved repetitions. Ordinary-step statistics used steps 5–60, excluded history step 31, and excluded radiation steps in the radiation-enabled arms.

**Why.** The individual A/B changes needed an independent whole-curve measurement. The earlier phase-15 scaling script's `NR>3` means lacked these exclusions and were not directly comparable.

**Result.** The final measured curve was:

| A100 count | Radiation-off ordinary step | Radiation-on ordinary step |
|---|---:|---:|
| 1 | 0.41914 s/step | 0.40238 s/step |
| 2 | 0.22388 s/step | 0.25225 s/step |
| 4 | 0.16269 s/step | 0.22241 s/step |

Radiation-off scaling was 1.872x from one to two GPUs, 1.376x from two to four, and 2.576x overall, 64.4% of ideal. Four GPUs were 1.397x faster than the 0.22734 s/step, 128-rank NUMA-mapped CPU reference; two GPUs gave 1.015x. The two-to-four slope remained essentially the same as the earlier reported 1.374x. The report's radiation-on 1.134x ratio concerned ordinary steps only. The subsequent complete-cycle diagnosis measured 1.733x for cycle means and 1.943x for radiation timesteps, and the September 20 A100 report identified a control transient that prevented interpreting the radiation-on ordinary average as a settled speed.

**Records.** [Stage-4 timing and window definition](../../../diagnostics/phase16_async_overlap_20260919/STAGE4_RESULTS.md); [complete-cycle correction](../../../diagnostics/rrtmg_diagnosis_20260919/RESULTS.md); [later transient diagnosis](../../../diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md).
<!-- src: diagnostics/phase16_async_overlap_20260919/STAGE4_RESULTS.md; diagnostics/rrtmg_diagnosis_20260919/RESULTS.md; diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md -->

### 2026-09-19: Removing routine-exit drains exposed a cross-stream race

**What.** Stage 2b removed 77 routine-exit drains from stage 2c, changing `wait(1)` lines from 125 → 48, and added a drain in the adaptive-timestep CFL block. The 524 async clauses remained. Build `7538471` produced `2569583a`; A/B job `7538568` tested radiation-off/on paths and candidate repeat identity.

**Why.** Source analysis had removed several apparent host-access hazards through preprocessing and runtime guards. The experiment tested whether the remaining exit drains were redundant at transitions between asynchronous dycore and synchronous physics.

**Result.** Radiation-off output differed from stage 2c in 26 variables, although the candidate repeated identically. Radiation-on output differed in 57 variables both against stage 2c and against another run of itself. In the self-comparison, 6,081,590 of 10,974,177 THM elements differed, maximum 3.9e-02. The rejected binary measured 0.16116 → 0.15726 s/step off, −2.42%, and 0.22224 → 0.21615 s/step on, −2.74%; those were timings of an incorrect implementation. The experiment established that the synchronous physics stream and async dycore stream did not self-serialize. Zero cross-stream overlap in earlier traces had been maintained by the explicit drains and was not evidence that they were unnecessary. Stage 2b was rejected and stage 2c remained accepted.

**Records.** [Stage-2b failed identity and timing results](../../../diagnostics/phase16_async_overlap_20260919/STAGE2B_RESULTS.md).
<!-- src: diagnostics/phase16_async_overlap_20260919/STAGE2B_RESULTS.md -->

### 2026-09-19: Radiation diagnosis found older RRTMG objects in the A100 benchmark

**What.** A read-only audit compared source, preprocessed files, objects, archive members, and the executed stage-2c image, SHA-256 `7f98b79363958aef9f1b2fe3e4e3f5bd307600134f17dfa70e7f01db087b70a4`. It also recomputed the clean stage-4 timing over complete radiation cycles in steps 9–24 and 41–56.

**Why.** The accepted V100 radiation edits and the phase-16 async benchmark had been treated as though they described the same implementation. That assumption changed both the radiation diagnosis and the interpretation of scaling.

**Result.** Stage 2c retained SW `COLMAX=512`, one-thread gangs, level-first transport pools, and LW's 20 `routine vector` directives. Those physics objects matched the older phase-15 and stage-0 builds; the current source instead contained the accepted SW port and LW sequential-routine conversion. The async comparison remained valid for its frozen reference, but it did not measure the combined implementation. The selected four-A100 windows gave ordinary steps 0.21701 s, radiation timesteps 3.80922 s, cycle mean 0.66603 s, and incremental radiation proxy 3.59221 s/call. The synchronized section run attributed 66.88% of `SOLVE_EM_TOTAL` to radiation, with radiation-rank duration spread only 0.075–0.088 s in the selected calls. The halo probe's 59.5% skew share was not a recoverable fraction of radiation time. Static LW resources changed 2000 → 1176 bytes of stack under the accepted sequential conversion while registers stayed 255; those values did not measure dynamic spill cost. The subsequent A100 campaign showed that the selected ordinary-step windows straddled a 45-step control transient, with settled ordinary timing about 0.156 s.

**Records.** [Executable-identity and radiation diagnosis](../../../diagnostics/rrtmg_diagnosis_20260919/RESULTS.md); [later transient evidence](../../../diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md).
<!-- src: diagnostics/rrtmg_diagnosis_20260919/RESULTS.md; diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md -->

### 2026-09-19 to 2026-09-20: Interior/halo overlap was correct but slower

**What.** Stage 1a split the Y exchange into post and wait calls executed back to back. Stage 1b placed `advance_mu_t` interior work between them and boundary strips afterward; stage 1c kept the same split entirely after the wait as a control. Stage 1d added exchange timers, and stage 1e added empty-tile guards to `advance_mu_t` and `advance_w`. Binaries were `ee1d1d76`, `218cbcce`, `d99a6b15`, `30578022`, and `4beee150`, respectively, against stage-2c `7f98b793`.

**Why.** The measured residual halo wait left room to test actual communication/compute overlap. Separating the exchange split from the computation split exposed which transformation caused any regression.

**Result.** Stage 1a was bit-identical on four comparisons and performance-neutral at +0.11% / −0.25%. Stages 1b and 1c both took about 63.9 s/step, localizing the failure to the compute split rather than the post/wait gap. On rank 3, a zero-extent specified-boundary strip became a grid extending to 2147483647 blocks; `advance_mu_t` total device timing changed 11,070 → 254,547,279 us. Rank section times of 63.67 / 32.24 / 32.21 / 0.006 s explained why rank-zero-only analysis had misleadingly blamed waiting. The guard returned before these empty launches. Stage 1e then measured 0.16496 s/step and was bit-identical on four comparisons, but remained +1.54% / +1.41% slower. Its `advance_mu_t` section changed 0.00233 → 0.00480 s, +105.5%, because the split introduced additional poorly occupied boundary launches. No stage-1 code or empty-tile guard was installed; the guard was not independently benchmarked, and the accepted executable remained stage 2c.

**Records.** [Overlap variants, empty-tile diagnosis, and disposition](../../../diagnostics/phase16_async_overlap_20260919/STAGE1_RESULTS.md); [era's closed overlap result](../../../README.GPU.md).
<!-- src: diagnostics/phase16_async_overlap_20260919/STAGE1_RESULTS.md; README.GPU.md -->

### 2026-09-20: The accepted async dycore and unpack changes were installed

**What.** Commit `a0ca77806` installed the stage-2a dycore directives and stage-2c unpack clauses. The installed route used the existing halo queue and retained the explicit routine waits that stage 2b had shown to be necessary.

**Why.** The individual clean A/Bs and independent scaling run supported the accepted implementation, while the drain-removal and interior-splitting candidates had failed their respective correctness and performance checks.

**Result.** The installed phase record retained ordinary-step values 0.16605 s/step for stage 2a and 0.16269 s/step for stage 2c, with measured incremental changes -5.37% and -2.10%. The earlier diagnostic status saying that no async source had been installed was superseded by this commit. Stage 2b remained rejected for races, and stage 1 remained uninstalled despite its passing short-run bit comparisons. The source-only phase-14 relaxation alternative remained preserved in `relax_bdy_unbuilt.patch`; it did not supply a measured optimization result.

**Records.** [Installed phase-14–16 commit summary](../../../README.GPU.md); [historical diagnostic status](../../../diagnostics/phase16_async_overlap_20260919/RESULTS.md); [stage-1 disposition](../../../diagnostics/phase16_async_overlap_20260919/STAGE1_RESULTS.md).
<!-- src: README.GPU.md; diagnostics/phase16_async_overlap_20260919/RESULTS.md; diagnostics/phase16_async_overlap_20260919/STAGE1_RESULTS.md -->

### 2026-09-20: Controlled A100 builds combined async execution with accepted radiation changes

**What.** The isolated A100 ladder retained stage-2c async execution: A0 was the frozen old-radiation control; A1 raised SW COLMAX from 512 to 8192; A2 added SW column lanes; A3 added the 39 transport-pool transposes; A4 added LW sequential stage routines. Controlled relinking checked 747 archive members and replaced only the selected RRTMG objects, excluding broad rebuilds. Timing job `7544669.desched1` on deg0071 and profile job `7544670.desched1` on deg0046 used four A100-SXM4-40GB GPUs, four compute ranks, one quilting rank, and history-disabled 60-step timing runs.

**Why.** The September 19 audit established that the previous A100 benchmark lacked the accepted RRTMG changes. The controlled ladder measured their individual effects on A100 and preserved the async baseline.

**Result.** Fifteen unprofiled runs supplied three interleaved repetitions per arm. Settled-window values, with uncertainty reported as half the repeat range, were:

| Arm | Radiation step | Ordinary step | Incremental radiation | Change versus A0 |
|---|---:|---:|---:|---:|
| A0 | 3.7512 +-0.0062 s | 0.1558 s | 3.5954 +-0.0062 s | reference |
| A1 | 2.8336 +-0.0018 s | 0.1558 s | 2.6778 +-0.0019 s | -25.5% |
| A2 | 2.1226 +-0.0018 s | 0.1561 s | 1.9665 +-0.0019 s | -45.3% |
| A3 | 1.9879 +-0.0033 s | 0.1563 s | 1.8316 +-0.0032 s | -49.1% |
| A4 | 1.5502 +-0.0088 s | 0.1567 s | 1.3935 +-0.0085 s | -61.2% |

The full eight-step cycle mean changed 0.6052 → 0.3309 s, 1.829x. Device attribution showed SW main time 10.180 → 2.481 s over five warmed radiation calls from A0 to A3, while LW stayed approximately flat until A4, where it changed 5.502 → 3.363 s. NCU showed SW occupancy 12.26% → 6.23% from A1 to A2 while active lanes per warp increased 1.00 → 31.97; higher occupancy alone did not explain performance. LW registers stayed 255, while L1 hit rate changed 85.7 → 97.4% and IPC 0.75 → 1.16.

A0 ordinary steps ran near 0.257 s through step 45 and near 0.156 s afterward; A1–A4 lacked that transient. The record did not identify its mechanism. Correctness job `7545433.desched1` superseded the initial report's unrun-correctness status: A0 repeats, A4 repeats, and A0 through A3 were bitwise equal across 301 variables and both records. A3/A4 and A0/A4 differed in 57 of 301 variables after 40 minutes, including T/THM 0.0368 K, PBLH 1.651 m, and W 0.00183 m/s; initial records matched and all values were finite. These measurements preserved the LW normal-flag difference qualification and did not establish a seven-day validation result.

**Records.** [Controlled-build scope](../../../diagnostics/rrtmg_a100_changes_20260919/README.md); [A100 timing, profiling, transient, and correctness addendum](../../../diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md).
<!-- src: diagnostics/rrtmg_a100_changes_20260919/README.md; diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md -->

### 2026-09-20: A100 retained a larger SW batch and again rejected LW lane mapping

**What.** A5 added SW `COLMAX=16384` to A4; A6 added the V100 campaign's best LW mapped/transport-transposed/`s_taut`-transposed design to A4. Builds `7545497.desched1`, controlled relink `7545577.desched1`, and timing job `7545578.desched1` produced A4 `9532364e`, A5 `3698a4eb`, and A6 `a50b02d0`.

**Why.** SW's 8192 cap launched two groups of 64 blocks for this rank geometry. The larger cap fit all 15,625 columns in one 123-block launch, while the LW arm tested whether its V100 rejection also held on A100.

**Result.** Three interleaved repeats per arm gave incremental radiation A4 1.3915 +-0.0039 s, A5 1.2864 +-0.0054 s, and A6 1.4445 +-0.0005 s. A5 improved -7.55%; A6 regressed +3.81% and was rejected. In this job the A0 reference was 3.5934 +-0.0062 s, so A5's recorded total reduction was -64.20%, with eight-step mean 0.6054 → 0.3171 s, 1.909x. These were a separate paired measurement from the preceding ladder's 3.5954 and 1.3935 s values. Correctness job `7545801.desched1` found A4/A5 and both repeated arms bitwise equal across all 301 variables and both records. The 16384 SW cap was installed; its bit identity was relative to the already changed LW A4 arm, not to old-radiation A0.

**Records.** [A5/A6 timing and correctness addendum](../../../diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md); [adopted SW batch patch](../../../patches/rrtmg_sw_column_port/README.md).
<!-- src: diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md; diagnostics/patch_history/rrtmg_sw_column_port/README.md -->

### 2026-09-20: The device-fill batch target lost to the installed SW cap

**What.** A7 retained the A4 implementation with SW `COLMAX=27648`, the computed device-fill batch target. Build `7548274.desched1`, relink `7548275.desched1`, and timing job `7548280.desched1` compared it with A5 on two A100s using `nproc_x=2, nproc_y=1`. Each rank then held 31,250 columns, making the cap effective while retaining `niw=125`.

**Why.** A5's improvement had been interpreted as evidence that filling all available block slots would improve performance further. The two-GPU test distinguished that interpretation from simply escaping the small-batch regime.

**Result.** Both arms used two launches. A5 staged 16,375 columns in 128 blocks and measured incremental radiation 2.5659 +-0.0069 s; A7 staged 27,625 columns in 216 blocks and measured 2.5993 +-0.0066 s, +1.30% worse. Three-repeat ranges did not overlap: A5 2.5611-2.5749 s and A7 2.5922-2.6055 s. A7 was rejected and the installed 16384 cap remained. The earlier device-fill interpretation was withdrawn; the observations bracketed the useful batch regime without locating a precise optimum. The source comment and carrier documentation were corrected to remove the claim that the cap needed to increase with device or domain size. No A7 whole-model bit-comparison result was reported.

**Records.** [Device-fill experiment and corrected disposition](../../../diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md); [corrected SW carrier record](../../../patches/rrtmg_sw_column_port/README.md).
<!-- src: diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md; diagnostics/patch_history/rrtmg_sw_column_port/README.md -->

## Multi-resolution real cases and the optimization phases 17 to 21 (2026-09-20 to 2026-10-01)

This era extended the real-case measurements across resolutions, reduced radiation and host-side costs, replaced repeated managed allocations with persistent scratch, and expanded the Noah-MP option coverage. Short palindrome timing comparisons, repeat controls, numerical oracles, and longer CPU-reference or byte-identity checks distinguished accepted changes from regressions. The final scaling campaign tested the communication path across GPU nodes.

### 2026-09-20: Establishing the multi-resolution cases

**What.** Phase 17 established nine Derecho A100 arms at 5 km, 2.5 km, and 1 km, with one shared build and separate timing and seven-day configurations. The timing configurations used 250x250x60, 500x500x60, and 1000x1000x60 grids, respectively, with fixed timesteps of 40 s, 20 s, and 8 s, `radt=5`, and one, two, or four GPUs decomposed as 1x1, 2x1, or 2x2. Candidate surface-driver changes were carried outside the production tree.

**Why.** Earlier timing had concentrated on the smallest grid. The larger cases made per-rank column count, radiation batching, and managed-memory behavior measurable independently of that grid. A common binary prevented source changes from being mistaken for resolution effects.

**Result.** Input inspection found all 249,001 mass points at 2.5 km and all 998,001 at 1 km had `XLAND == 2`. Their source namelists differed only in `e_we`, `e_sn`, `dx`, and `dy`. The unused FDDA input was the same 1,744,605,991-byte file at every resolution; `grid_fdda = 0` kept it inactive. The timing configuration used 20 simulated minutes with the first three steps discarded; hourly history put the initial write before that window. The seven-day configuration used adaptive stepping and restart segments. These were established configurations, not a completed nine-arm scaling measurement: the phase-close record explicitly reported the six one- and two-GPU arms as unrun.

**Records.** `diagnostics/phase17_multires_20260920/PLAN.md`; `diagnostics/phase17_multires_20260920/RUNTIME_7DAY.md`; `patches/phase17_surface_driver_port/README.md`; `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`.
<!-- src: diagnostics/phase17_multires_20260920/PLAN.md; diagnostics/phase17_multires_20260920/RUNTIME_7DAY.md; patches/phase17_surface_driver_port/README.md; diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md -->

### 2026-09-20: Seven-day verification at 5 km

**What.** The 5 km case ran for seven simulated days on four A100s and an I/O-server rank, and was compared with the WRF V4.7.0 CPU reference on 128 MPI ranks. The comparison paired 169 hourly frames by timestamp, using the reference's separate radiation stream where necessary.

**Why.** The case needed a long-run accuracy and runtime baseline before the new optimization candidates were installed.

**Result.** The GPU run took 15120 steps at 40 s, averaged 0.32341 s/step against the CPU's 0.24948 s/step, and had a measured wall time of 4917 s. T2, Q2, and PSFC received PASS verdicts, with pooled RMSEs of 0.115 K, 0.327 g/kg, and 0.0224 hPa. Cloud fraction had a +0.00747 bias and a +24.8% period-mean excess; the comparison did not establish bit identity across different source versions, compilers, and decompositions. The radiation-call cost was 1.30440 s on the GPU against 0.48640 s on the CPU. The later 2.5 km provenance audit corrected the original attribution to `0f8242fcc`: this run actually used the refreshed `5c32bf1b6` binary, md5 `bfc4e65e7ce8d995479bcc1c100c9bbb`, including the preceding optimizations but excluding the phase-17 candidate stack. The later controlled version comparison attributed QCLOUD +55.1% to the WRF version change and +0.61% to the port.

**Records.** `real_case_5km_derecho_4a100/VERIFICATION.md`; `real_case_2.5km_derecho_4a100/VERIFICATION.md`; `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `README.GPU.md`.
<!-- src: real_case_5km_derecho_4a100/VERIFICATION.md; real_case_2.5km_derecho_4a100/VERIFICATION.md; diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; README.GPU.md -->

### 2026-09-20 to 2026-09-22: Locating live host work and migration

**What.** A static scan classified tile-loop nests on the active call path. Page-fault job 7550668 and CPU-sampling job 7551971 then profiled the 5 km baseline `adf1584708903e9d` on Derecho with radiation enabled.

**Why.** The surface-driver section had appeared expensive, but the existing wall-minus-kernel timer did not identify which host loops or wrapper copies caused the cost.

**Result.** The scan counted 2,260 nests, including 761 device and 1,499 host nests; configuration checks excluded inactive schemes. The detailed surface-driver audit corrected the live-host count from 21 to 13 because the fractional-sea-ice loops did not execute. It also corrected the untimed physics residual from 0.02938 s to 0.01302 s/step by including both dispatcher sections. The fault trace recorded 32,885 CPU faults, with `noahmpwrfmain` at 23.31%, the longwave McICA wrapper at 19.14%, `surface_driver` at 7.62%, and `cal_cldfra1` at 4.38%. The profiled step was 0.36413 s against 0.31577 s clean. Among 110,132 sampled call chains, `libcuda.so` accounted for 70.1%, `noahmpwrfmain` leaf samples for 4.6%, and the surface driver's own code for 0.09%. These measurements corrected the interpretation of the section's 0.04047 s: it included GPU waiting, rather than measuring host instructions alone. Source inspection also corrected the initial claim that the McICA stochastic generators were unported; the expensive host copies were in their wrappers.

**Records.** `diagnostics/phase17_surface_driver_port_20260920/STATIC_SCAN.md`; `diagnostics/phase17_surface_driver_port_20260920/PORT_TARGETS.md`; `diagnostics/phase17_surface_driver_port_20260920/FAULT_ATTRIBUTION.md`; `diagnostics/phase17_surface_driver_port_20260920/CPU_SAMPLING.md`; `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`.
<!-- src: diagnostics/phase17_surface_driver_port_20260920/STATIC_SCAN.md; diagnostics/phase17_surface_driver_port_20260920/PORT_TARGETS.md; diagnostics/phase17_surface_driver_port_20260920/FAULT_ATTRIBUTION.md; diagnostics/phase17_surface_driver_port_20260920/CPU_SAMPLING.md; diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md -->

### 2026-09-20 to 2026-09-22: Cumulus guard and surface-driver loop trials

**What.** Candidate `cu` guarded the `cumulus_driver` call when `cu_physics=0`. Candidate `A` moved six live surface-driver loops to the device, including Noah-MP accumulators and the Q2 limiter; `A5` removed the Q2 hunk from A. The harness regenerated uniquely anchored changes and compared repeat controls as well as candidates in a same-node palindrome.

**Why.** The inactive cumulus scheme still incurred entry-time initialization of local arrays. The surface-driver loops were tested to determine whether they explained its measured section cost.

**Result.** Build 7549847 produced `cu` binary `0338086aac7339d6` and A binary `84c117195b4f2625`. Job 7549989 ran four A100s for 40 simulated minutes, retaining evolved output after 60 steps.

| Arm | Ordinary s/step | Whole step, s | Radiation step, s |
| --- | ---: | ---: | ---: |
| Baseline | 0.15627 | 0.31577 | 1.45505 |
| cu | 0.14978 | 0.30849 | 1.44210 |
| A | 0.15608 | 0.31461 | 1.44697 |

The cumulus guard saved -0.00649 s/step, or -4.154% on ordinary steps, and -2.31% on the mean step. A's ordinary-step effect was -0.125%, inside the 0.00054 s noise floor. Both candidates and all self-controls were bit identical over 612,413,624-byte output files. Follow-up job 7550621 again found A unresolved at -0.101%; A5's 0.00382 s repeat span made its apparent +1.09% unresolved rather than an established regression. Removing the implicit `qv_curr` clause did not uncover a gain. A and A5 were rejected as standalone changes; the six loops later contributed to the combined Noah-MP map change.

**Records.** `diagnostics/phase17_surface_driver_port_20260920/AB_RESULTS.md`; `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`; `patches/phase17_candidates/README.md`.
<!-- src: diagnostics/phase17_surface_driver_port_20260920/AB_RESULTS.md; diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md; patches/phase17_candidates/README.md -->

### 2026-09-20 to 2026-09-22: Radiation-driver loops and the first combined stack

**What.** `RC` moved `cal_cldfra1` to the device with optional-argument tests hoisted to the host. `R` moved five radiation-driver nests, including `calc_coszen`; `R4` omitted `calc_coszen`, and `RCR4` combined R4 with RC. Stack `S` combined the cumulus guard with RCR4.

**Why.** Radiation was a large share of the 5 km mean step, and the fault trace identified remaining host accesses around already ported radiation kernels.

**Result.** Job 7550839 measured RC's mean step at 0.31100 s against 0.31531 s, a -1.365% change with bit identity. R reached 0.31398 s, or -0.420%, but differed in 58 of 279 output variables; the shortwave family differed at ~5.2e-3 relative. In job 7550954, removing the device `sin`/`cos` evaluation restored identity: R4 measured -0.687% and RCR4 -2.064% on the mean step, with RCR4 radiation steps at 1.40053 s against 1.44939 s. Job 7551034 tested S, binary `721dcea6874dd9fc`: ordinary steps changed 0.15657 -> 0.14965 s, radiation steps 1.46033 -> 1.39673 s, and mean steps 0.31668 -> 0.30280 s (-4.384%). Both self-controls and the candidate comparison were identical. The `calc_coszen` device hunk was rejected; S was subsequently superseded by S2.

**Records.** `diagnostics/phase17_surface_driver_port_20260920/AB_RESULTS.md`; `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`.
<!-- src: diagnostics/phase17_surface_driver_port_20260920/AB_RESULTS.md; diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md -->

### 2026-09-20 to 2026-09-22: McICA wrapper copies and S2

**What.** `M1` put the array-copy bodies of the longwave and shortwave McICA wrappers inside OpenACC kernels. `S2` combined M1, the cumulus guard, `cal_cldfra1`, and the four arithmetic radiation-driver loops across four source files.

**Why.** The wrappers copied device-resident arrays through the host between radiation kernels. The stochastic cloud generator itself already executed on the GPU.

**Result.** Job 7551343 measured M1's radiation step at 1.37140 s against 1.45433 s (-5.702%), and its mean at 0.30550 s against 0.31557 s (-3.192%), with bit identity. Job 7551507 tested S2 binary `d417be8d5f956d71`: ordinary steps changed 0.15605 -> 0.14966 s (-4.092%), radiation steps 1.45051 -> 1.30998 s (-9.688%), and mean steps 0.31502 -> 0.29216 s (-7.256%). Both self-controls and the complete evolved output were identical. The corrected source delta was +28/−4 lines, superseding the initial 16-line description. Source commit `8bc389b3b` followed on 2026-09-23; at phase close it had not been rebuilt or staged, and all nine production arms still held `adf1584708903e9d`. The candidate harness (`patches/phase17_candidates/`, which superseded `patches/phase17_surface_driver_port/`) was deleted on 2026-10-01: S2 has been in the source since `8bc389b3b` and in every production build after it, and the remaining candidates (the Noah-MP map NM and the prefetch PF) were rejected.

**Records.** `diagnostics/phase17_surface_driver_port_20260920/AB_RESULTS.md`; `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`.
<!-- src: diagnostics/phase17_surface_driver_port_20260920/AB_RESULTS.md; diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md -->

### 2026-09-20 to 2026-09-22: Rejected Noah-MP map and prefetch candidates

**What.** `NM` moved the Noah-MP output map to the GPU. `NMC` added its immediate consumers. `PF` inserted eleven `cudaMemPrefetchAsync` calls before the existing forcing map, using a C-binding helper and CUDA runtime linkage.

**Why.** The Noah-MP wrapper ranked highly in both page faults and CPU samples. The candidates tested whether moving the output map or pre-staging forcing inputs removed the measured cost.

**Result.** NM, binary `2c4113dc2998304b`, was bit identical in job 7552277 but changed the mean 0.31463 -> 0.31747 s (+0.902%) and the ordinary step by +1.743%. Accelerator timing in job 7552399 reported no explicit transfers under the map regions and a new output-map kernel cost of 8.007 ms per launch. NMC regressed +0.644% and failed output identity in job 7567202. PF, binary `3e35a8dee58f53a6`, was identical but changed the mean 0.31830 -> 0.31930 s (+0.315%) in job 7562385. Job 7565501 measured its forcing kernel at 5,590 -> 5,281 us: eleven prefetches cost about 960 us/step while saving 309 us, moving ~27 MB for inputs totaling about 800 KB. All three candidates were rejected. The output-map conclusion was later superseded by N16, which moved both sides of the state round trip together and measured -8.43% at 5 km.

**Records.** `diagnostics/phase17_surface_driver_port_20260920/AB_RESULTS.md`; `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`; `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`.
<!-- src: diagnostics/phase17_surface_driver_port_20260920/AB_RESULTS.md; diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md; diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md -->

### 2026-09-22: Seven-day verification at 2.5 km

**What.** Jobs 7567087 and 7567092 analyzed the completed 2.5 km GPU run against the CPU reference, using four A100s on one node versus 256 CPU ranks on two nodes. The GPU run used binary md5 prefix `bfc4e65e`, matching the 5 km baseline, and symlinked the reference's initial and boundary inputs.

**Why.** This tested whether the larger real case retained the baseline behavior and identified which parts of its runtime changed with resolution.

**Result.** Both runs took 30240 steps at 20.00 s; 169 hourly frames covered seven days. T2, Q2, and PSFC passed the document's error-saturation criterion, with pooled RMSEs of 0.106 K, 0.406 g/kg, and 0.0221 hPa. CLDFRA bias was +0.00445, with +16.0% excess over the frames past the first day, and QCLOUD was +27.7% in the condensate samples. GPU mean time was 0.74141 s/step against 0.51429 s/step, with wall times 22467 s and ~15580 s. Radiation accounted for 9122.7 s (40.7%) on the GPU and 1481.1 s (9.5%) on the CPUs; its GPU call cost was 4.525 s against 0.735 s. The non-radiation cost was 12608.9 s against 11355.1 s. This was a cross-version accuracy comparison, not a bit-identity gate. The later controlled cloud-attribution experiment overturned this document's assertion that the WRF version was not the cause; that attribution was established at 5 km rather than independently at 2.5 km.

**Records.** `real_case_2.5km_derecho_4a100/VERIFICATION.md`; `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `README.GPU.md`.
<!-- src: real_case_2.5km_derecho_4a100/VERIFICATION.md; diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; README.GPU.md -->

### 2026-09-23: Comparing production cost across resolutions

**What.** The completed 5 km and 2.5 km runs and the first 1 km segment were analyzed on the common four-A100 baseline. Radiation costs were separated by matched daylight and nighttime hours.

**Why.** Unequal day/night coverage had distorted the initial per-column radiation comparison, while the finer grids also changed the frequency of radiation relative to ordinary timesteps.

**Result.** The production records were:

| Case | Steps | Mean s/step | Ordinary median, s | Wall, s | Completion |
| --- | ---: | ---: | ---: | ---: | --- |
| 5 km | 15,120 | 0.32341 | 0.16052 | 4,917 | Seven days |
| 2.5 km | 30,240 | 0.74141 | 0.41709 | 22,467 | Seven days |
| 1 km | 6,300 | 2.75897 | 2.30805 | 17,526 | First segment only |

Daytime radiation cost per domain column per call on four GPUs was 20.9, 20.6, and 20.1 us at the three resolutions; nighttime cost was 14.5, 14.3, and 14.1 us. The 1 km value of 16.9 us from the initial window was superseded by the matched-hour values because the segment contained more nighttime hours. Radiation's recorded wall share was 53%, 46%, and 14%, with the final figure limited to the first 14 h. These production runs did not constitute a GPU-count scaling curve.

**Records.** `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`; `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `README.GPU.md`.
<!-- src: diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md; diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; README.GPU.md -->

### 2026-09-23: Restart-chain repair and the 1 km step-time jump

**What.** The failed 1 km restart chain was diagnosed, its scripts were corrected, and job 7578814 compared cold start, restart, and the smaller case while sampling GPU memory and host RSS.

**Why.** The restart segment had taken an invalid timestep, and both cold and restarted 1 km runs separately exhibited abrupt increases in ordinary-step cost.

**Result.** Segment job 7569359 took 1,799 steps at 8 s before jumping from 17:59:52 to 20:00:00 with dt = 7,208 s. The boundary-time calculation in `adapt_timestep_em.F` assumed a restart aligned with the boundary interval; the 14:00 restart violated that assumption. Commit `3fca62c46` fixed colon-form restart filenames in all nine arms and made the five multi-segment configurations align with the 6 h boundary interval. The independent probe reproduced cold-start timing of 1.47 -> 2.14 -> 2.28 s and restart timing of 1.46 -> 30.8 s on the radiation step -> 3.63 s. Peak GPU memory was 29.8 GB cold and 30.8 GB restarted out of 40 GB, refuting the device-capacity explanation. Later phase-18 allocation measurements identified the pool fallback mechanism and reduced a measured ordinary step from 2.224 -> 1.380 s by changing the pool threshold.

**Records.** `diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md`; `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`.
<!-- src: diagnostics/phase17_surface_driver_port_20260920/SESSION_2026-09-22_PHASE17.md; diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md -->

### 2026-09-23: Controlled attribution of the cloud difference

**What.** The phase-18 results compared the older CPU reference with pristine WRF and the port, separating the source-version and compiler changes at 5 km.

**Why.** Both earlier verification documents had reported excess cloud and had excluded the WRF version change using selected source comparisons rather than a controlled run.

**Result.** Changing WRF 4.7.0som -> 4.8.0 with the same ifort compiler and namelist increased QCLOUD +55.1%, QRAIN +362%, and CLDFRA +24.5%. Changing ifort -> nvfortran contributed +0.79% QCLOUD, and the port contributed +0.61%. The measured controls superseded the earlier claim that the WRF version was not the cause. This attribution remained specific to the controlled 5 km experiment.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `real_case_5km_derecho_4a100/VERIFICATION.md`; `real_case_2.5km_derecho_4a100/VERIFICATION.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; real_case_5km_derecho_4a100/VERIFICATION.md; real_case_2.5km_derecho_4a100/VERIFICATION.md; README.GPU.md -->

### 2026-09-23: Decomposition trial N4

**What.** `N4` compared alternative four-rank decompositions using the S2 binary at 5 km in job 7582443, with 40 simulated minutes per palindrome arm.

**Why.** The experiment tested whether changing the tile shape reduced cost without changing the source code.

**Result.** The 2x2 baseline measured 0.15268 s ordinary, 1.32145 s radiation, and 0.29621 s mean. The 1x4 arm measured 0.31636 s mean (+6.80%), and the 4x1 arm 0.30632 s (+3.41%). Repeat controls were bit identical within each decomposition; this was not a cross-decomposition bit-identity result. Both alternatives were rejected, and the 2x2 rule was retained in the arm configurations.

**Records.** `diagnostics/phase18_full_optimization_20260923/measure/ab/RESULT_N4_decomposition.md`; `diagnostics/phase18_full_optimization_20260923/measure/ab/README.md`; `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/measure/ab/RESULT_N4_decomposition.md; diagnostics/phase18_full_optimization_20260923/measure/ab/README.md; diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; README.GPU.md -->

### 2026-09-24: YSU layout, longwave split, and stack-array trial

**What.** `N8` changed the YSU scratch pool to put columns first. `RLW1` split the longwave kernel into two launches without changing its arithmetic. `N5` rebuilt with `-Mstack_arrays`. A null track checked that the isolated build reproduced S2.

**Why.** YSU was the leading ordinary-step kernel, while the longwave split established separately measurable stages. The stack-array trial tested the cost of per-call scratch allocation.

**Result.** In job 7582620, the null arm was bit identical and within timing noise. N8 was bit identical and reduced the ordinary step −7.35%, 21.7x the noise floor; the measured-results log reported mean step −3.89%, which was retained over the handoff ledger's -3.86%. YSU kernel time changed 16.47 -> 5.49 ms per call with the same 254 registers/thread and 15,744 threads. RLW1 increased the radiation step +1.84% and was retained only as an intermediate stage of the subsequent rewrite. N5 failed in job 7583681 with `CUDA_ERROR_ILLEGAL_ADDRESS`, because host-stack automatic arrays were inaccessible to device kernels under managed memory; it was rejected.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md; README.GPU.md -->

### 2026-09-24 to 2026-09-25: Identifying and controlling the managed-allocation slowdown

**What.** `N1`, the 1 km allocation investigation, traced the sudden kernel slowdown to per-call automatic arrays in `advect_scalar_pd` and `horizontal_diffusion_s`, then swept `NVCOMPILER_ACC_POOL_THRESHOLD`.

**Why.** The slow regime occurred without full GPU memory and without an increase in migration bytes per step. Fresh managed allocations required expensive first touches inside kernels.

**Result.** Real allocation/free activity rose from 3–5 -> 96 per step as the runtime stopped serving the arrays from its pool. Job 7585616 compared the default with threshold 95: ordinary step 2.224 -> 1.380 s, with the 9.85 GB output byte identical. On the later combined phase-18 build, job 7602402 measured thresholds 80–100 within a 0.0105 s noise floor, mean 1.281 s and ordinary 1.196 s; default threshold gave mean 3.549 s and ordinary 3.462 s. Threshold 200 behaved like the default. All threshold outputs and all seven repeat controls were identical, and peak memory was 31.3–32.7 GB. Jobs 7602400 and 7602401 found threshold 95 neutral at 5 km and −0.82% at 2.5 km. Threshold 100 was subsequently exported and forwarded by the shared production environment; phase 20 later removed the allocation dependency while retaining that setting.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md`; `diagnostics/phase20_whole_fix_20260929/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md; diagnostics/phase20_whole_fix_20260929/RESULTS.md; README.GPU.md -->

### 2026-09-25: Parallelizing the radiation solvers across g-points and layers

**What.** `R-LW` restructured longwave transport across columns and g-points with an ordered g-point sum, then spread optics over columns and layers. `R-SW` separated shortwave optics from transport, added the g-point solver, parallelized optics with a `laysolfr` pre-scan, and made solver scratch column-fastest with 1024-column chunks. `HEAD` denoted the combined radiation rewrite and N8 YSU layout.

**Why.** Radiation dominated the earlier GPU-versus-CPU deficit and had nearly constant per-column cost across the real-case resolutions.

**Result.** Four-A100 palindrome comparisons against S2 recorded the cumulative radiation steps below. Longwave g-point transport and shortwave g-point transport preserved identity only with `-Mnofma -Kieee -gpu=nofma`; the intervening layout and optics stages were identical to their immediate predecessors.

| Stage | Radiation step, s | Change versus S2 | Commit |
| --- | ---: | ---: | --- |
| R-LW kernel split | 1.337 | +1.6% | `d0bdcd426` |
| R-LW g-point transport | 0.941 | −28.7% | `d0bdcd426` |
| R-LW layer optics | 0.687 | −47.9% | `d0bdcd426` |
| R-SW optics/solver split | 0.690 | — | `d0bdcd426` |
| R-SW g-point transport | 0.572 | −56.7% | `d0bdcd426` |
| R-SW layer optics | 0.457 | −65.2% | `3614a6a87` |
| R-SW column-first scratch | 0.428 | −67.5% | `88b8122d3` |

Combined HEAD, binary `1dc82e79`, measured ordinary 0.14219 s, radiation 0.41829 s, and mean 0.17609 s in job 7600545, a −40.45% mean change versus S2. It was byte identical to the radiation-only build, while its normal-flag output differed from S2. Job 7602401 measured 2.5 km mean 0.64771 -> 0.38823 s (−40.06%). At 1 km with the pool threshold enabled, job 7602402 measured 1.757 -> 1.281 s mean (−27.1%). Long-run acceptance followed in the subsequent verification campaign.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md; README.GPU.md -->

### 2026-09-25: CUDA Graph proof of concept N3

**What.** `N3` measured graph-capturable launch sequences and built a graph wrapper for `advance_w`, binary `36221448`, with persistent scratch and a cache keyed on addresses, scalars, dimensions, and configuration.

**Why.** After the radiation rewrite, launch and synchronization overhead remained measurable, but the trace showed frequent interruptions by host work and MPI.

**Result.** The HEAD trace contained 601 multi-launch runs per traced step, with 2,972 of 3,258 launches inside them; 482 runs had fewer than eight launches. Their combined idle time was 19.2 ms, or 8.0% of the 241 ms traced step. Job 7604002 failed because the graph runtime switch was absent. With `NVCOMPILER_ACC_USE_GRAPH=1`, job 7604172 made four captures per rank and replayed approximately 596 of 600 calls. Graph-enabled ordinary time was 0.14184 s against 0.14203 s for the switch-off build, a −0.13% change smaller than its own 0.00032 s repeat span. Mean time was 0.17599 s against 0.17614 s. Output was byte identical, but the measured effect was unresolved; the graph track was closed without installation.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md; README.GPU.md -->

### 2026-09-25 to 2026-09-26: Profiling the residual idle time and MPI path

**What.** `N2` re-profiled HEAD, `N13` sampled CPU execution within the surface-driver section, and `N14` measured same-node GPU MPI transport under the production GPU binding.

**Why.** The faster kernels had left substantial GPU idle time, and the measurements separated surface-driver work from MPI waits and launch costs.

**Result.** Job 7602403 measured a traced 5 km ordinary step of 238.3 ms on HEAD: GPU busy 70.9 ms, idle in MPI 80.1 ms, idle in host 58.8 ms, and other idle 28.5 ms. Relative to S2, the idle components were unchanged within 1.4 ms. Surface-driver idle was 47.4 ms at 5 km and 125.7 ms at 2.5 km. Job 7602601 sampled 53,071 chains inside that section; 65.5% of the `noahmpwrfmain` leaf locations resolved to the output-copy line. Job 7602641 measured GPU-buffer MPI latency of 13.4 µs at 64 KB and bandwidth of 84 GB/s at 4 MB under masked binding. The resulting inference that transport was not WRF's problem was later overturned by phase 19: WRF initialized CUDA after `MPI_Init`, and correcting that order reduced mean time -21.1% at 5 km and -20.1% at 2.5 km.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md; README.GPU.md -->

### 2026-09-26: Closing the lagged host-radiation experiment

**What.** `R-LAG` measured pristine host RRTMG cost and host/GPU contention, and built a renamed host-only radiation copy in an isolated track.

**Why.** The experiment tested whether host cores could execute radiation concurrently with GPU integration. Its available benefit decreased after the device radiation rewrite.

**Result.** The CPU controls measured radiation-call costs of 0.4803 s for pristine ifort, 0.5253 s for pristine nvfortran, and 1.3239 s for the GPU-restructured source running on the CPU. Job 7582629 measured 1.0890 s per call on 60 host ranks of one GPU node with its GPUs idle. The renamed copy contained 34 + 32 modules and reversed byte-identically to upstream. Contention job 7585614 slowed the GPU ordinary step 0.151 -> 0.194 s (+28.3%) while the host call took 1.140 s. After the rewrite, radiation remaining on the critical path was 19.3% of the 5 km mean and 16.6% at 2.5 km. R-LAG was stopped on 2026-09-26; the completed work established feasibility and contention costs, not a measured end-to-end lagged-radiation speedup, and nothing was installed.

**Records.** `diagnostics/phase18_full_optimization_20260923/RLAG_FEASIBILITY.md`; `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/RLAG_FEASIBILITY.md; diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md; README.GPU.md -->

### 2026-09-26: Seven-day acceptance and production rebuild of HEAD

**What.** Job 7609880 ran the combined HEAD binary for seven days at 5 km with four A100s and threshold 100, comparing it with S2 and pristine WRF 4.8.0 on 128 CPU ranks. A clean shared production build was then compared with the track binary before staging.

**Why.** The normal-flag radiation rewrite differed from S2, so its short-run speedup required a CPU-reference accuracy check and a reproducible production rebuild.

**Result.** HEAD completed 15,120 steps and 43 output files in 2,869 s, versus S2's 4,506 s and the CPU's 3,482 s. The test paired 168 hourly frames and required RMSE(HEAD) <= 1.10 x RMSE(S2).

| Field | S2 RMSE | HEAD RMSE | HEAD/S2 |
| --- | ---: | ---: | ---: |
| T2, K | 0.08399 | 0.08438 | 1.005 |
| Q2, kg/kg | 2.805e-4 | 2.821e-4 | 1.006 |
| PSFC, Pa | 1.746 | 1.760 | 1.008 |
| GLW, W/m2 | 14.64 | 14.73 | 1.006 |
| SWDOWN, W/m2 | 16.83 | 17.18 | 1.021 |
| OLR, W/m2 | 2.794 | 2.804 | 1.004 |

The verification reported OVERALL PASS. Production refresh from `f7cca379b`, with the YSU carrier applied separately, matched all 1,310 compiled sources to HEAD. Build 7610709 produced `c43dbbe4`; A/B 7611192 was byte identical to `1dc82e79`, with mean 0.17547 versus 0.17511 s inside the 0.00095 s floor. It was staged into eight arms. The 1 km four-A100 arm retained `adf15847` because its existing chain had completed segments 0–4 on that binary.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md; README.GPU.md -->

### 2026-09-26 to 2026-09-27: Moving both Noah-MP state maps together

**What.** `N15` traced the host readers of Noah-MP outputs. `N16` combined the input-map state fields, output map, and six surface-driver loops on the device, using binary `00217eaf` and carrier stage 04.

**Why.** Moving either half of the state-copy cycle alone had caused regressions. The new fault attribution identified the other half of the cycle as the main consumer.

**Result.** Job 7609938 showed that moving only the output map removed its 41.8 faults per rank per step but increased total CPU faults 171.3 -> 242.4; most added faults were in the following Noah-MP input map. Combined N16 was byte identical to HEAD in every resolution tested.

| Case | Job | HEAD mean, s | N16 mean, s | Mean change | Ordinary change |
| --- | --- | ---: | ---: | ---: | ---: |
| 5 km | 7610758 | 0.17671 | 0.16182 | -8.43% | -10.72% |
| 2.5 km | 7610759 | 0.38521 | 0.32684 | -15.15% | -18.03% |
| 1 km | 7610888 | 1.2798 | 1.0635 | -16.90% | -18.09% |

At 1 km peak GPU memory changed 32.7 -> 33.2 GB. Commit `3eb5d612e` carried the source change. Seven-day job 7612402 produced 43/43 files byte identical to HEAD, inherited its verification PASS, and took 2,652 s. Re-profiling reduced traced host idle 58.8 -> 39.5 ms at 5 km and 125 -> 55 ms at 2.5 km. This combined result superseded the rejection of the individual map halves.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-26_PHASE18_HANDOFF.md; README.GPU.md -->

### 2026-09-26 to 2026-09-27: Phase 18b host-reader and synchronization changes

**What.** `CDD` moved ten edge and boundary loops in `cal_deform_and_div` to device queue 1. `HRD` removed the zero-land Noah-MP input prefetch to the host and moved accumulator, option, and surface-diagnostic loops to the device. `SER` merged the synchronous OpenACC stream with queue 1 and batched routine-exit waits. `COMB` combined CDD and the byte-identical HRD variant.

**Why.** N16 had left a host round trip on zero-land tiles, residual boundary-loop faults, and stream-ordering hazards.

**Result.** CDD reduced mean time -3.5% at 5 km in job 7613421 and -1.7% at 2.5 km in 7613422. HRD v2 measured -15.3% and -19.1% in jobs 7614398 and 7614399. COMB measured -19.4%, -20.8%, and -21.9% at 5 km, 2.5 km, and 1 km in jobs 7614512, 7614513, and 7614514; seven-day job 7614661 was identical in 43/43 files. CDD also removed an ordering race in the `jde` copies of `defor13/defor23`, without changing observed output. HRD v1's device TH2 differed by exactly 1 ULP at 85 of 124,002 points at 5 km and 356 of 498,002 at 2.5 km; v2 retained host TH2 because its device gain was unresolved. SER's stream test changed 27,964 stale reads out of 81,920 to zero. Its measured mean effects were -0.12% / -1.00% at 5 km and -0.51% at 2.5 km, with byte identity and repeat identity across three jobs.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-27_PHASE18B_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-27_PHASE18B_HANDOFF.md; README.GPU.md -->

### 2026-09-27: Applying the first-order ULP gate to radiation and YSU

**What.** The acceptance rule required at most 1 ULP on every WRF-facing output from one call with identical inputs, same-binary repeat identity, and a seven-day CPU-reference PASS. Double-call oracles tested the staged YSU kernel and fused shortwave solver. `RAD13` retained the longwave descriptor-free wrappers, device McICA setup, and device ozone interpolation. `H2` additionally retained the fused clear-sky solver while restoring the original total-sky expressions.

**Why.** Strict-flag identity and a seven-day PASS had failed to bound first-call differences under production compiler flags.

**Result.** The staged YSU trial had measured -2.6% / -4.7% / -4.3% at the three resolutions and passed its seven-day test, but oracle jobs 7619240 and 7619241 found `delta` at 2 ULP on call 2 in 451 elements, with tendencies amplified to 5e4–8e8 ULP. It was rejected at this stage. The fused total-sky solver also had a seven-day PASS, but jobs 7618986 and 7618987 found `RTHRATENSW` up to 4,068 ULP, SWCF 192 ULP, and SWUPT 44 ULP; it was rejected. RAD13 ozone outputs were 0 ULP across 1,128 + 32 call-rank records, and its A/B gains were -5.7% / -5.2%. H2's oracle found 0 ULP across 1.54e12 solver and 3.09e9 WRF-facing points; jobs 7619512 and 7620063 measured -7.02% and -6.78% versus N16, and job 7620064 matched 43/43 seven-day files. H2 was accepted. A reported RAD13 whole-file mismatch was corrected by comparing frames: the shorter run's final file had two frames against four in the reference. Phase 19 later corrected the YSU contraction and measured 0 ULP on all outputs.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-27_PHASE18B_HANDOFF.md`; `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-27_PHASE18B_HANDOFF.md; diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md; README.GPU.md -->

### 2026-09-27: Installing the combined phase-18b build

**What.** `FINAL2` combined CDD, HRD, SER, and RAD13; `FINAL3` added H2. The shared production build was refreshed from `5b5acd1d0`, with submodule sources applied and checked separately.

**Why.** Only the candidates that passed the revised numerical gate were retained, and their combined effect required verification before staging.

**Result.** FINAL2, binary `916f8423`, measured 0.11991 s, 0.24230 s, and 0.8103 s mean at the three resolutions and matched N16 byte-for-byte, including 43/43 seven-day files. FINAL3, binary `75d1f935`, improved the accepted combination further:

| Case | Job | N16 mean, s | FINAL3 mean, s | Change |
| --- | --- | ---: | ---: | ---: |
| 5 km | 7621399 | 0.16112 | 0.11719 | -27.3% |
| 2.5 km | 7621400 | 0.32711 | 0.23642 | -27.7% |
| 1 km | 7621401 | 1.0643 | 0.8026 | -24.6% |

All repeat and cross-build comparisons were identical. Seven-day job 7621402 matched 43/43 files in 2,012 s. Clean build 7622033 produced production `d548df21`; all 2,020 sources matched FINAL3, and A/B 7622034 was byte identical with mean 0.11750 versus 0.11728 s. Staging reached eight arms. The build initially overwrote the held 1 km binary, which was restored before any run; `stage_bins.sh` was corrected to honor `HOLD_BINARY`. Later phase-19 comparisons remeasured this baseline at 0.11715 s, 0.23645 s, and 0.8014 s; those were separate same-job baselines, not replacements for the FINAL3 campaign values.

**Records.** `diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md`; `diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-27_PHASE18B_HANDOFF.md`; `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase18_full_optimization_20260923/PHASE18_LESSONS_AND_PLAN.md; diagnostics/phase18_full_optimization_20260923/SESSION_2026-09-27_PHASE18B_HANDOFF.md; diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md; README.GPU.md -->

### 2026-09-28: Phase 19 CUDA IPC and the combined idle-time reduction

**What.** `IPC` called `acc_init` before `MPI_Init`; `NMHOST` moved the Noah-MP capability scan, eleven tile copies, and accumulator zeroing to the GPU; `HALO` fused pack/unpack kernels and skipped fieldless exchanges; `YSU2` corrected the staged YSU multiply; and `RADCP` parallelized shortwave cloud optics over g-points. `COMB2` combined these five accepted changes.

**Why.** WRF had initialized CUDA too late for Open MPI to enable CUDA IPC, staging halos through pageable host memory in 32 KB chunks. Noah-MP host touches also migrated 3.7 MB of input-map pages and 2.2 MB of reset pages per launch. The staged YSU discrepancy had been traced to one fused multiply-add.

**Result.** IPC alone reduced mean time -21.1% / -20.1% at 5 km / 2.5 km. Relative to IPC, NMHOST measured -5.5% / -4.3%, HALO -2.8% / -1.3%, YSU2 -3.4% / -7.4%, and RADCP -0.3% / -0.2%; all were byte identical. The cross-file `ysu_mul_rounded` routine restored the separate rounding of `5*ust3`, and the YSU oracle measured 0 ULP on every output. Combined results against production `d548df21` were:

| Case | Job | Production mean, s | COMB2 mean, s | Change |
| --- | --- | ---: | ---: | ---: |
| 5 km | 7624861 | 0.11715 | 0.08187 | -30.1% |
| 2.5 km | 7624862 | 0.23645 | 0.16424 | -30.5% |
| 1 km | 7624863 | 0.8014 | 0.6419 | -19.9% |

All outputs and repeat controls were identical. Seven-day job 7624864 matched 43/43 FINAL3 files in 1,448 s, against 2,012 s previously. The clean 5 km ordinary step after IPC was 70.5 ms, with 51.5 ms GPU busy and about 6 ms in `MPI_Wait`. Ordinary one/two/four-GPU timings of 0.1397/0.0906/0.0701 s showed that a fixed ~42 ms per-step cost still limited small-grid scaling.

**Records.** `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md; README.GPU.md -->

### 2026-09-28: Reducing fixed overhead and testing partial persistent scratch

**What.** `OVH` combined six adaptive-timestep `MPI_Allgather` operations into one and replaced 23 `zero_tend` calls with seven kernels. `SCR` made scratch persistent only in `advect_scalar_pd` and `horizontal_diffusion_s`.

**Why.** Fixed per-step costs still limited scaling, and the 1 km model still depended on the runtime pool threshold.

**Result.** Jobs 7632928, 7632929, and 7632930 measured OVH means of 0.08176 -> 0.07928 s (-3.0%) at 5 km, 0.16426 -> 0.16095 s (-2.0%) at 2.5 km, and 0.6422 -> 0.6319 s (-1.6%) at 1 km with threshold 100. OVH binary `8567a1b6` was identical to COMB2 at all three resolutions. SCR instead measured +0.5%, +0.3%, and +0.65%. With the threshold unset, its 1 km mean remained 2.18 s against COMB2's 2.97 s and about 0.64 s with threshold 100. SCR was not adopted because converting only those two routines did not remove the allocation problem; OVH supplied the baseline for phase 20.

**Records.** `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`; `diagnostics/phase20_whole_fix_20260929/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md; diagnostics/phase20_whole_fix_20260929/RESULTS.md; README.GPU.md -->

### 2026-09-28: Radiation census, register caps, and valid replay profiling

**What.** Phase 19 profiled steady-state radiation on OVH, tested shortwave register limits and chunk size, and repeated Nsight Compute with application replay after kernel replay distorted timings. `RAD1` and `RAD2` capped shortwave registers at 128 and 96; `RAD3` doubled the g-point chunk from 1024 to 2048.

**Why.** Radiation had become compute-dominated, and the shortwave g-point solver remained its largest kernel group.

**Result.** Census job 7633810 measured 172.5 ms of kernels per radiation call, including 58.6 ms (34%) in the shortwave solver. Jobs 7633966/67 found RAD1 radiation steps +2.3% / +2.1%, RAD2 +1.6% / +1.9%, and RAD3 -0.5% / -0.3% at 5 km / 2.5 km. All were identical; RAD3's mean changes of -0.2% / -0.1% were inside noise, so none was adopted. Kernel-replay profiling in jobs 7634971, 7635000, and 7635081 inflated launches to 243-250 ms against 3.66 ms from Nsight Systems. Application-replay job 7635139 instead measured 4.54 ms at a locked 1.10 GHz clock, with 166 registers, 18.75% occupancy, DRAM at 33% of peak, and 75.5% of warp-stall time in long-scoreboard waits. The profile found 38% excess L2 sectors, mostly from column-last solver inputs, which motivated the measured layout trial.

**Records.** `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md; README.GPU.md -->

### 2026-09-28: Three-day verification at 1 km on eight A100s

**What.** Job 7633817 analyzed production binary `21d319b2` on eight ranks in a 4x2 decomposition across two GPU nodes, against the eight-node CPU reference. The analysis paired 73 hourly frames over 72 h.

**Why.** The 1 km case needed an accuracy record beyond short timing windows, with its different source version, compiler, decomposition, and all-water domain stated explicitly.

**Result.** The GPU run took 32400 steps at 8.00 s. T2, Q2, and PSFC passed the same qualitative saturation criterion used for the coarser cases; RMSEs were 0.0808 K, 0.3847 g/kg, and 0.0156 hPa. GLW, SWDOWN, and OLR also passed that criterion, with period biases +0.0121, -0.0053, and -0.0022 W m-2. CLDFRA did not receive a pointwise PASS: correlation was 0.020 and RMSE/std 1.463, while its amount bias was +0.00015. QCLOUD's median excess was +18.7% in the six condensate samples. The analysis did not assign the 1 km cloud difference to the version change merely because that cause had been established at 5 km. Only the first 72 h were verified, not the reference's full seven days, and none of the 998001 mass points exercised land physics.

**Records.** `real_case_1km_derecho_8a100/VERIFICATION.md`.
<!-- src: real_case_1km_derecho_8a100/VERIFICATION.md -->

### 2026-09-28 to 2026-09-29: Column-first shortwave inputs and WSM6 scratch trials

**What.** `RAD4` copied ten shortwave input arrays into column-first pool storage per chunk. `WSMS` made WSM6 scratch persistent and chose equal chunks using a row-count divisor; `RAD5` combined WSMS with RAD4.

**Why.** Profiling had identified uncoalesced solver loads, while the layout change exposed repeated WSM6 first-touch costs after radiation calls.

**Result.** RAD4 jobs 7635455 and 7635456 were byte identical but changed mean time 0.07938 -> 0.07884 s (-0.7%) at 5 km and 0.16083 -> 0.16823 s (+4.6%) at 2.5 km. Job 7635879 found the solver itself 27% faster, 236.5 -> 172.3 ms per call, with registers 166 -> 80, but WSM6 became slow after each radiation call and GPU faults increased. Jobs 7637050, 7637051, and 7637052 found WSMS at 1.0109 s (+59.9%) at 1 km versus OVH 0.6323 s; RAD5 reached 0.18071 s (+12.4%) at 2.5 km. Outputs and repeats were identical, but WSMS and RAD5 were not adopted, and RAD4/RAD5 were explicitly rejected on 2026-09-29. Phase 20 later corrected the tentative allocation explanation for WSMS: the 499-row prime extent produced 499 one-row chunks and 499 kernel launches per step; the allocation count remained 3.9/step.

**Records.** `diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md`; `diagnostics/phase20_whole_fix_20260929/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md; diagnostics/phase20_whole_fix_20260929/RESULTS.md; README.GPU.md -->

### 2026-09-29: Complete census of per-call managed allocations

**What.** Phase 20 inventoried real managed allocations in the OVH binary `8567a1b6`, using rank-zero Nsight traces with memory backtraces and a per-array follow-up census.

**Why.** SCR and WSMS had demonstrated that making isolated routines persistent could leave other per-call arrays exposed to expensive allocation and first-touch behavior.

**Result.** The initial census measured:

| Case and setting | Job | Traced steady step | Allocations/step | Free calls/step |
| --- | --- | ---: | ---: | ---: |
| 1 km, threshold unset | 7641755 | ~2.92 s | 227.1 | 454.9 |
| 1 km, threshold 100 | 7641757 | ~0.615 s | 3.9 | 7.9 |
| 2.5 km, threshold unset | 7641756 | ~0.155 s | 0.9 | 1.8 |

The attributed list covered 27 routines in 11 files and totaled 227.4 attributed frees per step and ~172 ms free time. The apparently unattributed half came from nested runtime free calls rather than missing routines. `horizontal_diffusion_s` accounted for 56.0 allocations/step, `advect_scalar_pd` 48.0, and `rk_update_scalar` 18.0. Follow-up job 7646818 matched every allocation; `solve_em` accounted for 1.9/step at 440.40 MB each, while radiation-driver allocation volume was 1.5 GB/step but only 0.6 ms/step free time. The inventory measured the allocation behavior; it did not equate allocation/free time with the full first-touch penalty inside subsequent kernels.

**Records.** `diagnostics/phase20_whole_fix_20260929/ALLOC_INVENTORY.md`; `diagnostics/phase20_whole_fix_20260929/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase20_whole_fix_20260929/ALLOC_INVENTORY.md; diagnostics/phase20_whole_fix_20260929/RESULTS.md; README.GPU.md -->

### 2026-09-29: Noah-MP runoff options, land tests, and the MMF restart fix

**What.** The `RUNOFF` track restored the runoff closure calls, device routines, fixed-size local work arrays, and pruned parameter fields. Synthetic land cases converted the 5 km ocean domain into vegetated and soil-texture blocks; wet cases added 40 mm SWE and used a one-hour host spin-up restart for identical first-call inputs. The host path was selected with `NOAHMP_GPU_FORCE_HOST=1`. The upstream `STEPWTD` initialization was moved outside the cold-start guard for MMF groundwater restarts.

**Why.** Before this work only runoff option 3/3 was GPU-capable, and the all-water production cases had not exercised land runoff. Restarted option 5 runs had also failed with integer division by zero on both host and GPU in job 7642162.

**Result.** Builds 7641302 and 7642229 produced `9dd51546` and `37ca457d`; GPU repeats, the default land path, and the preserved host path matched their controls. One step from the wet restart measured:

| Runoff option | Surface-runoff error/option effect | Subsurface or groundwater result | Soil-moisture maximum ULP |
| --- | ---: | --- | ---: |
| 1/1 | 1.1e-5 | UDROFF error/effect 1.5e-5 | 3 |
| 2/2 | 1.5e-5 | UDROFF error/effect 5.4e-8 | 4 |
| 4/4 | 1.5e-5 | UDROFF error/effect 7.6e-7 | 4 |
| 5/5, MMF restart | SFROFF 3355 ULP | UDROFF 10 ULP; ZWT 6 ULP | 2 |
| 6/6, VIC | 0.33 | — | 121 |
| 7/7, Xinanjiang | 2.1e-5 | — | 4 |
| 8/8, dynamic VIC | 0.013 | — | 34 |

Even default GPU Noah-MP differed from host Noah-MP on land: TSK 264-273 ULP after one call. Math-library probes found 1-3 ULP differences in 0.2-45% of inputs, and the column trace first diverged by 2 ULP at a canopy-radiation `log`. On 2026-09-29 the gate therefore retained CUDA math and compared GPU changes with the preceding GPU build, with CPU accuracy assessed over 48 h. Water job 7646129 matched all 279 production variables. Against pristine WRF 4.8.0 on 128 ranks, the 48 h gate used 1.10 x max(default error, option-specific chaos floor): the atmosphere/flux fields passed for every option, and dynamic VIC passed every field. Ten marginal flags were 1.11-1.26x the floor; VIC UDROFF was 2.27x its floor. VIC surface runoff remained on the CPU path. Commit `8df7c9a2d` recorded carrier stage 07, with final track binary `e02e3bb6`; dynamic VIC was admitted, superseding the earlier blanket instruction to retain both VIC variants on the host. The production binary was rebuilt later.

**Records.** `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`; `diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md; diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md; README.GPU.md -->

### 2026-09-29 to 2026-09-30: Replacing per-call scratch through B10

**What.** The cumulative B-series made scratch persistent, allocated on bounds changes, and changed device regions from creation to presence checks. `B1` covered scalar diffusion and stress scratch; `B2` added advection; `B3` added scalar updates, vertical velocity, and curvature; `B4` added `solve_em` moisture arrays through registry generation; `B5` added remaining diffusion and boundary work. `B6` supplied balanced, padded WSM6 chunks and persistent scratch, `B7` shared horizontal-diffusion buffers, and `B8` added driver locals. `B9` made radiation-driver arrays persistent; `B10` added the five longwave McICA arrays.

**Why.** The census required a whole-step conversion: earlier partial changes shifted which routine incurred fresh managed allocations. The WSMS divisor rule also required replacement after producing hundreds of tiny chunks at 1 km.

**Result.** The threshold-unset 1 km census recorded the following cumulative behavior. These were traced timings rather than clean A/B means.

| Track | Allocations/step | Traced step, s |
| --- | ---: | ---: |
| OVH | 227.1 | 2.92 |
| B1 | 240.1 | 2.44 |
| B2 | 168.1 | 1.94 |
| B3 | 131.1 | 1.36 |
| B4 | 137.1 | 1.17 |
| B5 | 123.1 | 0.98 |
| B6 | 42.2 | 0.69 |
| B7 | 24.2 | 0.47 |
| B8 | 12.5 | 0.42 |

The intermediate B5/B6 threshold-100 means still regressed +10.3% / +9.6%; B7 removed that regression, and B8 measured 0.4285 s at threshold 100 versus OVH 0.6342 s in the recorded campaign. B8 nevertheless regressed +3.6% at 2.5 km, including radiation +11.1%, and reached 26,731 MiB. B9 achieved zero real allocations per steady step at 1 km in job 7650160, but 2.5 km traces still found 0.3/step from a 41.3 MB longwave array. B10 made all five 41.3 MB McICA arrays persistent. Rerun jobs 7654755 and 7654756 measured B10 at 0.16190 s (+0.7%) at 2.5 km and 0.4239 s (-33.5%) at 1 km; threshold-unset 1 km was 0.4265 s, inside the comparison's noise floor. B10 peak memory was 31,997 MiB, and every output and repeat control matched OVH. The initially void jobs 7651335 and 7651337 had hit the 30.00/30.00 TiB scratch quota. Seven-day job 7654987 matched 43/43 COMB2 files in 1414 s. B10 corrected the B8/B9 pool-growth finding: threshold 100 no longer caused growth, and it remained slightly faster than leaving the threshold unset.

**Records.** `diagnostics/phase20_whole_fix_20260929/RESULTS.md`; `diagnostics/phase20_whole_fix_20260929/ALLOC_INVENTORY.md`; `README.GPU.md`.
<!-- src: diagnostics/phase20_whole_fix_20260929/RESULTS.md; diagnostics/phase20_whole_fix_20260929/ALLOC_INVENTORY.md; README.GPU.md -->

### 2026-09-30: Re-testing RAD4 and rejecting B11 after the long gate

**What.** `B11` combined B10 with the earlier RAD4 column-first shortwave inputs. Short palindrome comparisons were followed by seven-day identity and instrumented divergence checks. `B11L` retained the extra arrays and staging kernel while restoring the B10 solver.

**Why.** Persistent scratch had removed the allocation disturbance that previously made RAD4 slower at 2.5 km, allowing the layout change to be measured again.

**Result.** Jobs 7655974, 7655975, and 7655976 found B11 mean changes versus OVH of +0.4% at 5 km, +0.25% at 2.5 km, and -33.2% at 1 km. The smaller-case effects were inside the floor, and all short-run outputs and repeat controls were identical. Seven-day job 7657419 reversed that acceptance: only 4/43 files were identical, versus B10's 43/43. The first differing file was `wrfout_d01_2020-07-15_16`, with 53 of 279 variables different. The production build from B11 sources was stopped before staging, and commit `6f67c2257` backed RAD4 out of `0a21299ed`. Instrumentation localized the first divergence to rank 1, radiation call 213, step 1697, in one cloudy column and 20 levels of `RTHRATENSW`, with relative difference 2e-5. B11L job 7662272 matched 5/5 files, ruling out the added storage alone. The measured distinction was the solver's compiled behavior when reading column-first arrays; the exact instruction was not established. RAD4 remained rejected.

**Records.** `diagnostics/phase20_whole_fix_20260929/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase20_whole_fix_20260929/RESULTS.md; README.GPU.md -->

### 2026-09-30: Installing B10 as production

**What.** The shared tree was refreshed from `6f67c2257`, including build-generator sources and the WSM6 submodule patch. Build 7657663 produced `65f32017`, which was staged into all seven current arms after comparison with the B10 track.

**Why.** B10 passed short and seven-day identity checks, eliminated the real-allocation dependence at 1 km, and avoided B11's long-run radiation divergence.

**Result.** Only the generated `frame/module_dm.F` differed among 995 source files compared with the track. Job 7657665 found production byte identical to B10, with identical repeats and means 0.07979 versus 0.07945 s. The final same-job B10 campaign recorded:

| Case | OVH mean, s | B10 mean, s | Recorded change |
| --- | ---: | ---: | --- |
| 5 km | 0.07935 | 0.07951 | +0.2%, noise |
| 2.5 km | 0.16078 | 0.16211 | +0.8% |
| 1 km | 0.6318 | 0.4233 | -33% |
| 1 km, eight A100s | 0.32550 | 0.27958 | -14% |

The four-A100 comparisons were jobs 7655975, 7655974, and 7655976; the eight-A100 result was job 7657664. The 2.5 km +0.8% remained an accepted limitation: dynamics kernels such as `horizontal_pressure_gradient` measured 2.52 -> 2.76 ms/step outside the faster OVH threshold-100 placement. Threshold 100 was retained. Production `21d319b2` was preserved, and the new binary's Noah-MP remained at carrier stage 06 until the later option rebuild.

**Records.** `diagnostics/phase20_whole_fix_20260929/RESULTS.md`; `diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md`; `README.GPU.md`; `README_Current_States.md`.
<!-- src: diagnostics/phase20_whole_fix_20260929/RESULTS.md; diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md; README.GPU.md; README_Current_States.md -->

### 2026-09-30: Enabling Noah-MP canopy-radiation options

**What.** Carrier stage 08 changed `NoahmpGpuCapable` to admit `opt_rad` 1 and 2 alongside 3. The existing device two-stream routine already contained the branches and parameters. Track `RAD` produced binary `d5c1a4c7`, recorded in commit `66ffd0535`.

**Why.** The capability check, rather than missing device arithmetic, had kept these settings on the host path.

**Result.** Water job 7657237 was byte identical to production, default `opt_rad=3` matched the stage-07 build, and jobs 7657235/36 established repeat identity. First-step GPU/host maximum TSK differences were 264 / 251 / 250 ULP for options 3 / 1 / 2; absorbed-shortwave absolute differences were 0.049 / 0.060 / 0.061 W m-2 against option effects of 141-172 W m-2. Over 48 h, every atmosphere/flux field passed. Option 2 passed every field, with worst ratio 1.01x; option 1 had UDROFF 1.38x, SH2O1 1.15x, SFROFF 1.14x, SH2O4 1.13x, and SNOWH 1.12x. The option-1 plus MMF configuration had RECH 1.47x, SMCWTD 1.42x, UDROFF 1.37x, and SH2O4 1.11x. These exceeded the nominal single-realization floor threshold in soil/groundwater fields but were accepted with GPU repeat/default gates passed and the reported option-effect comparisons. The stage was committed before its later production installation.

**Records.** `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`; `diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md; diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md; README.GPU.md -->

### 2026-09-30: Noah-MP soil and snow option gates

**What.** Carrier stage 09 expanded the capability predicate and column-configuration cache for `opt_tksno` 1-5, `opt_btr` 1-3, `opt_inf` 1-2, `opt_stc` 1-3, `opt_gla` 1-2, `opt_rsf` 1-4, and `opt_snf` 1-5. The `OPTS` track changed only `NoahmpGpuDriverMod.F90`; build 7664240 produced `d219e42b`.

**Why.** Source checks found the corresponding device branches, callees, and inputs already present; the host code's 50 option tests had matching device-clone arithmetic.

**Result.** Water job 7664529 matched production COMB2. Land job 7664530 matched the stage-08 default and established repeat identity for the default and all 17 added values. TSK differences against forced host were 251-319 ULP, with maximum absolute difference <= 0.0097 K; HFX was <= 1.01 W m-2 and LH <= 0.66 W m-2. `opt_inf=2` changed only RUNSB in 450 cells, by <= 4 ULP, with identical cell locations and sizes on GPU and host; this superseded the earlier handoff description of that setting as inert. Snowfall options 2-5 and glacier option 2 were inert in the one-step case because it had no precipitation or glacier columns. Stage 09 was committed, and the Noah-MP option campaign ended at the user's direction. Its completed evidence consisted of source checks and one-step/repeat gates; no 48 h CPU accuracy test had been completed for this stage.

**Records.** `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`; `diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md`; `README.GPU.md`.
<!-- src: diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md; diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md; README.GPU.md -->

### 2026-09-30: Local-memory audit

**What.** The B10 resource audit joined `cuobjdump -res-usage` output from binary `6286c4bc` with existing rank-zero 5 km kernel timings. It examined per-thread stack use and the dimensions of the implicated local arrays.

**Why.** The audit tested whether oversized per-thread arrays provided a measurable optimization target.

**Result.** Of 1054 kernels, ten had nonzero STACK and 17 had at least 250 registers. The only STACK values above 1 KB belonged to Noah LSM at 2872 B and the Noah-MP land kernel at 1864 B; neither appeared in the all-water trace. The active-kernel entries were:

| Kernel | STACK B | GPU-time % |
| --- | ---: | ---: |
| `sfclayrev` | 656 | 0.30 |
| Longwave coefficient setup | 256 | 0.44 |
| Longwave optics | 192 | 2.05 |

Their storage came from tile-sized locals, descriptors, or spills; no fixed-maximum oversized array was identified. The flagged share was 2.79% of kernel time, but the audit found no qualifying oversize and placed the realistic saving below 1%; no track was built or GPU trial run. The detailed table was retained over the summary's inconsistent claim of at most 192 B in any timed kernel.

**Records.** `diagnostics/phase20_whole_fix_20260929/lesson12_lmem/AUDIT.md`; `README.GPU.md`.
<!-- src: diagnostics/phase20_whole_fix_20260929/lesson12_lmem/AUDIT.md; README.GPU.md -->

### 2026-09-30: Host-readback and synchronization census

**What.** The host-sync census reused phase-19 trace job 7623324, covering 50 ordinary steps, and attributed blocking calls by NVTX section and preceding kernel. It measured readbacks and the gaps following synchronization separately.

**Why.** The census tested whether error- or diagnostic-only host reads could be removed for a material step-time gain.

**Result.** Rank zero's traced ordinary step was 97.4 ms. Eight device-to-host calls per step cost 0.27 ms, or 0.28%; none was identified as an error-only removable readback. The host made 909 stream synchronizations per step, blocking for 40.95 ms, of which 35.98 ms overlapped GPU work and 4.98 ms occurred while the GPU was idle. The 906 following gaps totaled 46.0 ms: 27.7 ms was host work before the following launch and 18.3 ms was launch-to-start latency. Halo-pack gaps alone totaled 15.7 ms and preceded required MPI sends. The readback target failed the gate, and no fresh trace, build, or prototype was made. The larger measured gaps were not reported as an achieved asynchronous speedup.

**Records.** `diagnostics/phase20_whole_fix_20260929/lesson14_hostsync/CENSUS.md`; `README.GPU.md`.
<!-- src: diagnostics/phase20_whole_fix_20260929/lesson14_hostsync/CENSUS.md; README.GPU.md -->

### 2026-09-30: Phase 21 decomposition and inter-node transport measurements

**What.** Jobs 7663454 and 7663455 measured the 1 km B10 production binary `65f32017`, threshold 100, on one and two Derecho GPU nodes. Fixed-patch runs separated decomposition shape from the cost of crossing a node boundary; verbose MPI logs and all-rank traces identified the transport.

**Why.** After B10 removed much of the four-GPU allocation penalty, ordinary-step scaling to eight A100s was about 73%, exposing a cost hidden in the slower phase-19 baseline.

**Result.** Clean ordinary-step measurements were:

| Layout | Ranks / nodes | Patch | Ordinary s/step |
| --- | --- | --- | ---: |
| 2x2, baseline and repeat | 4 / 1 | 500 x 500 | 0.36687 / 0.36689 |
| 4x1 | 4 / 1 | 250 x 1000 | 0.36374 |
| 1x4 | 4 / 1 | 1000 x 250 | 0.39031 |
| 4x2, baseline and repeat | 8 / 2 | 250 x 500 | 0.24657 / 0.24772 |
| 2x4 | 8 / 2 | 500 x 250 | 0.27275 |
| 2x2 split across nodes | 4 / 2 | 500 x 500 | 0.43051 |

The recorded four-to-eight scaling was 1.484x, or 74.2%, with a 63.7 ms/step deficit from ideal. At fixed patches, crossing nodes cost +63.6 ms/step; the shorter i-extent alone was not slower. Every rank reported failed OFI initialization and fallback to `ob1` plus `btl tcp` remotely, while same-node traffic used CUDA IPC. Each eight-GPU rank staged an extra ~31 MB/step in each direction. Traced kernels scaled 1.88x, but idle inside MPI rose 13.8 -> 64.5 ms. The record inferred ~45-50 ms of the clean deficit from TCP and host staging; this was an attribution estimate, not a measured fix. The phase-19 ordinary timings of 0.5879 and 0.2968 s had included an allocation penalty that B10 reduced much more on four GPUs than on eight.

**Records.** `diagnostics/phase21_1km_scaling_20260930/RESULTS.md`; `README_Current_States.md`.
<!-- src: diagnostics/phase21_1km_scaling_20260930/RESULTS.md; README_Current_States.md -->

### 2026-09-30: Provider diagnosis and unsuccessful Open MPI transport changes

**What.** OSU job 7664196 tested the module's provider setting against direct `FI_PROVIDER=cxi`. WRF jobs 7664629/7664630 and reruns 7664688/7664689 then tested that provider with both Open MPI transport paths. Job 7664850 diagnosed the fallback with TCP retained, and job 7665375 compared device and managed buffers under Open MPI and Cray MPICH.

**Why.** The provider failure had been observed in WRF but its cause and the compatibility of a faster path with WRF buffers were initially unknown.

**Result.** The installed libfabric 2.3.0 lacked the provider named by `FI_PROVIDER=cxi+shm:lnx`; `fi_getinfo` returned -61. Direct cxi enabled device-buffer OSU latency of 5.97 us at 8 B and bandwidth of 23.33 GB/s at 4 MB, versus 35.8 us and 2.44 GB/s with the module default. Adding `FI_HMEM=cuda` made no bandwidth difference. In WRF, however, the cxi `cm` path aborted in scatter/gather collectives with `cxil_map: write error`, including with `FI_CXI_ODP=1`. The `ob1`/OFI path without TCP segfaulted at 0xc8 on the first inter-node broadcast. Job 7664850 established that OFI created no usable BTL module: retaining TCP yielded byte-identical repeats at 0.24924 and 0.24850 s ordinary mean, still using TCP remotely. Managed-buffer OSU reproduced Open MPI/cxi's registration failure. Cray MPICH 8.1.32 completed the tests, with device bandwidth 22.39 GB/s between nodes and 88.04 GB/s within a node, and managed-buffer bandwidth 2.36 and 2.80 GB/s. Version 9.0.0 also completed its arms. These later measurements superseded the current-state summary's statement that the reason for OFI failure was unknown; no Open MPI environment change passed the WRF transport gate.

**Records.** `diagnostics/phase21_1km_scaling_20260930/RESULTS.md`; `README_Current_States.md`.
<!-- src: diagnostics/phase21_1km_scaling_20260930/RESULTS.md; README_Current_States.md -->

### 2026-09-30 to 2026-10-01: In-kernel advection face fluxes

**What.** `ADVF` computed the horizontal order-5 face fluxes inside the `advect_scalar` tendency kernel. `ADVF2` extended the same transformation to `advect_u`, `advect_v`, and `advect_w`. The y-direction flux-array and divergence kernels became one collapsed kernel, while the x-direction gang-private row became per-thread face calculations. Each face flux was computed twice, once per neighboring cell. The polar path, assignment precedence, boundary operands, and separate top-level vertical-velocity statements were preserved; positive-definite scalar advection retained its stored flux arrays.

**Why.** The change removed intermediate face-array traffic, a kernel boundary, and gang-private storage while reproducing the original face expressions.

**Result.** ADVF binary `3b35c2a3` measured mean changes -3.05% at 5 km in job 7664878, -2.55% at 2.5 km in 7665384, and -1.49% at 1 km in 7664879, all byte identical. ADVF2 binary `d8804de6` was compared with B10 track binary `6286c4bc`:

| Case | Job | B10 mean, s | ADVF2 mean, s | Mean change | Ordinary change |
| --- | --- | ---: | ---: | ---: | ---: |
| 5 km | 7665506 | 0.07928 | 0.07576 | -4.44% | -6.15% |
| 2.5 km | 7665507 | 0.16196 | 0.15504 | -4.27% | -5.72% |
| 1 km, threshold 100 | 7665508 | 0.4231 | 0.4100 | -3.10% | -3.57% |
| 1 km, threshold unset | 7665508 | 0.4260 | 0.4127 | -3.12% | -3.59% |

All outputs and repeat controls were identical. The 1 km effect was 1.6x the 0.008 s noise floor. ADVF seven-day job 7665383 matched 43/43 COMB2 files in 1376 s, and ADVF2 job 7665908 matched 43/43 in 1359 s. The corrected patch record gave the B10 wall comparator as 1414 s from a different job; no new cross-job percentage was derived. On 2026-10-01 commit `5d72a3256` applied the change to `dyn_em/module_advect_em.F`, with source hash prefix `700515b18452aa60`. The source was installed; production had not been rebuilt with ADVF2.

**Records.** `diagnostics/patch_history/advf_inkernel_flux/README.md`; `diagnostics/phase20_whole_fix_20260929/RESULTS.md`; `README.GPU.md`.
<!-- src: diagnostics/patch_history/advf_inkernel_flux/README.md; diagnostics/phase20_whole_fix_20260929/RESULTS.md; README.GPU.md -->

### 2026-10-01: Installing the Noah-MP option stages in production

**What.** Build 7665919 combined B10 `65f32017` with Noah-MP carrier stages 07-09 and produced production binary `7f5b7c88`. The binary was staged into all seven arms.

**Why.** The committed option changes had remained separate from the B10 production binary while their capability, repeat, and default-output checks were completed.

**Result.** Water job 7665928 and default-land job 7669617 were byte identical to `65f32017`. The default-land comparison used `opt_rad=3` and runoff 3/3; the first land comparison had used `opt_rad=1`, which now selected a different execution path and was not the default-identity gate. The installation superseded the earlier handoff statement that production contained only stage 06. VIC surface runoff remained host-only. Stage 09's accuracy evidence remained limited to its completed one-step tests, despite its inclusion in the production binary. The land campaign's recorded performance summary was 0.118 s mean on four A100s versus 0.202 s on a 128-core CPU node, or 1.71x, with Noah-MP adding ~37 ms/step for 62,001 land columns; those were existing campaign measurements, not a new timing of the installed binary.

**Records.** `diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`; `diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md`; `README.GPU.md`; `README_Current_States.md`.
<!-- src: diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md; diagnostics/phase20_noahmp_runoff_20260929/SESSION_2026-09-30_PHASE20_NOAHMP_HANDOFF.md; README.GPU.md; README_Current_States.md -->

### 2026-10-01: Cray MPICH rebuild and measured 1 km scaling improvement

**What.** Build 7665768 rebuilt the B10 production source against Cray MPICH 8.1.32 and NVHPC 25.9, with GPU transport linkage, producing test binary `e43d8a08`. Palindrome jobs 7665780 and 7666518 compared it with Open MPI production `65f32017` on one and two nodes.

**Why.** The transport microbenchmarks had shown a functioning inter-node device-buffer path and working managed buffers under MPICH, while the Open MPI alternatives failed WRF's collectives or retained TCP.

**Result.** The measured means were:

| Case | Open MPI pass means, s | MPICH pass means, s | Recorded effect |
| --- | ---: | ---: | --- |
| 5 km, one node | 0.07946 / 0.07983 | 0.07870 / 0.07873 | -1.2% |
| 2.5 km, one node | 0.16189 / 0.16195 | 0.16122 / 0.16083 | -0.5% |
| 1 km, one node | 0.42793 / 0.42314 | 0.43942 / 0.42274 | Unresolved; one pass included four radiation steps |
| 1 km, two nodes | 0.27830 / 0.27829 | 0.23564 / 0.23603 | -15.3% |

Each case had 3/3 byte-identical comparisons. Two-node ordinary medians changed 0.2483/0.2473 -> 0.2053/0.2056 s (-17%); the recorded four-to-eight scaling became 1.78x, or 89%. The 0.2358 s mean was 1.68x faster than the eight-node CPU reference at 0.39676 s. The first two-node attempt, job 7665781, failed because PALS forwarded launch-node GPU UUIDs to both nodes; the binder was corrected to read each node's own devices. Seven-day 5 km job 7665782 matched 43/43 COMB2 files, but whole-job wall time was 1526 s versus B10/Open MPI's 1414 s in separate runs including I/O. The 1 km 72 h attempt, job 7666519, reached 4,644 steps at 0.205 s/step before rank zero exited with code 127 when scratch reached 30.00 / 30.00 TiB (100%); it did not complete the long verification. The recorded production installation remained `7f5b7c88`; these MPICH results belonged to the separate test build.

**Records.** `diagnostics/phase21_1km_scaling_20260930/RESULTS.md`; `README_Current_States.md`.
<!-- src: diagnostics/phase21_1km_scaling_20260930/RESULTS.md; README_Current_States.md -->


### 2026-10-02: Phase 21 kernel fusion and radiation changes installed as `b526870f`

**What.** Three byte-identical changes were combined and installed: dynamics kernel fusion (`advance_mu_t` 3 -> 2 kernels, `advance_w` 10 -> 4 kernels per call, in-kernel vertical fluxes in `advect_scalar` and `advect_u/v/w`), the RAD4 column-first SW solver inputs with the FMA-order fix (R4F), and `RRTMG_LW_COLMAX` 4096. Source commit `dd258be8d`, clean build 7689771, binary `b526870f`.

**Why.** Toward a 2x lead over 8 CPU nodes at 1 km on 2 GPU nodes. The earlier RAD4 7-day failure had been traced to one FMA-order flip in the cloudy SW branch.

**Result.** Palindrome A/B against `42fe1a2e` (jobs 7689046/7689047), all wrfout byte identical: 5 km -1.37%, 2.5 km -4.58%, 1 km 4 A100 -5.43%, 1 km 8 A100 -4.65% (0.22914 -> 0.21849 s, 1.82x vs 8 CPU nodes). 5 km 7-day 43/43 (7689048); RAD4 7-day oracle 0 mismatches in 2.7e12 SW solver outputs; the installed binary is byte identical to the tested build (7689773/7689774).

**Records.** `diagnostics/phase21_1km_scaling_20260930/RESULTS.md` §21-27; `diagnostics/phase21_1km_scaling_20260930/combo/RESULT.md`.
<!-- src: diagnostics/phase21_1km_scaling_20260930/RESULTS.md; diagnostics/phase21_1km_scaling_20260930/combo/RESULT.md -->

### 2026-10-02 to 2026-10-04: Phase 22 coastal case and production `806196dd`

**What.** A half-land coastal case (29.5N 91.5W, same grids, dates and namelists as the ocean case) was added with a CPU reference. Urban and glacier columns, which had forced whole tiles onto host Noah-MP, were moved to the GPU (carrier stage 10). The Noah-MP driver stopped prefetching whole-domain outputs every step, and strided array-section expressions that caused per-thread device malloc in the column kernel were rewritten as loops (stage 11). Installed as `806196dd` (build 7711651).

**Why.** On the coastal case the GPU lost most of its lead: the land penalty was +56..80% on the GPU against +0.2..3.6% on the CPU, and it scaled with the land columns on the busiest rank (fit: 22.2 ms + 1.221 us per land column).

**Result.** Coastal 1 km 8 A100 0.3905 -> 0.2253 s (-42.3%, 1.05x -> 1.82x vs 8 CPU nodes); the land penalty fell to +3.5..5.4%. Ocean, coastal, glacier and repeat runs byte identical to `cdec3cf4`. Coastal GPU vs CPU PASS at 5 and 2.5 km (7 days) and 1 km (72 h). Install gates: 5 km ocean/coastal/glacier/Noah LSM byte identical (7711657), ocean 7-day 43/43 (7711658), coastal 7-day 37/37 (7711659).

**Records.** `diagnostics/phase22_land_performance_20261003/PHASE22.md`; `diagnostics/phase22_land_performance_20261003/06_combined/RESULT.md`; `diagnostics/phase22_land_performance_20261003/INSTALL_806196dd.md`.
<!-- src: diagnostics/phase22_land_performance_20261003/PHASE22.md; diagnostics/phase22_land_performance_20261003/06_combined/RESULT.md; diagnostics/phase22_land_performance_20261003/INSTALL_806196dd.md -->

### 2026-10-04: Phase 23 sync reduction and production `46b9c755`

**What.** Four tracks on `d87a3cd0`, each byte identical: WSM6 kernels on one async queue with one wait and persistent scratch (371 -> 1 sync per step); one async batch per RK stage in the dynamics, async advection, gated exit waits and removal of present-only data regions (1164 -> 677 syncs per step); `zero_tend2d` on the GPU and `q_ref2m` zeroed on the host only for CLM; RRTMG SW McICA output written straight into the optics pool with fewer zero-fills and tiled staging. Combined as `80ff9c9d`, installed on top of `806196dd` as `46b9c755` (build 7713158, commit `ac1563b5e`).

**Why.** Toward 1.90x vs 8 CPU nodes at 1 km on 2 GPU nodes. The 2-node profile showed ~1,160 stream syncs per step and ~30 ms of GPU idle after them.

**Result.** Alone at 1 km 8 A100 ocean: WSM6 -1.97%, dynamics -5.05%, surface driver -3.67%, SW -1.37%; about 6.5 ms of the dynamics and surface-driver gains is the shared `zero_tend2d` fix (a host loop that moved three managed arrays to the host and back every RK substep). Installed `46b9c755` vs `806196dd` (jobs 7713168-7713171): 1 km 8 A100 0.21782 -> 0.20080 s (-7.8%, **1.98x** vs 8 CPU nodes; coastal 1.97x), 1 km 4 A100 -5.5%, 2.5 km -7.8%, 5 km -11.0%. Gates: 5 km ocean, coastal, glacier and Noah LSM byte identical (7713164); 1 km 8 A100 with history at 20 min byte identical (7713165); ocean 7-day 43/43 (7714793); coastal 7-day 37/37 (7713167); SW 7-day bitwise oracle 0 mismatches.

**Records.** `diagnostics/phase23_sync_reduction_20261004/README.md`; `diagnostics/phase23_sync_reduction_20261004/tracks/*/RESULT.md`; `diagnostics/phase23_sync_reduction_20261004/INSTALL_46b9c755.md`.
<!-- src: diagnostics/phase23_sync_reduction_20261004/tracks/C_combined/RESULT.md; diagnostics/phase23_sync_reduction_20261004/INSTALL_46b9c755.md -->

### 2026-10-06 to 2026-10-07: Phase 24 cumulus port and production `a51ed82d`

**What.** KF-Eta (`cu_physics = 1`) and BMJ (`cu_physics = 2`) moved from the CPU side of the GPU build to the GPU: one column kernel each, slot-first persistent scratch, lookup tables on the device, device I/O removed, zero device malloc; the `phy_prep_part2` cumulus decoupling loops and `set_tend` also on the GPU.

**Why.** Coarse-grid configurations need a convection scheme; on the CPU side KF/BMJ made the 5 km step about 7x slower.

**Result.** 5 km ocean, 4 A100: KF 0.468 -> 0.076 s/step, BMJ 0.438 -> 0.070 (cumulus off 0.0646). Neither scheme fires with the production inputs (QVAPOR in every production `wrfinput_d01` is at most 6e-6 kg/kg); there the ports are byte identical to the CPU-side schemes. With synthetic moist inputs GPU vs CPU differs by more than 1 ULP, which the column harnesses trace to the schemes' own sensitivity (the CPU code differs from itself as much under FMA/vectorization changes); the user accepted GPU-vs-GPU gating for convective columns. Installed `a51ed82d`: byte identical to `46b9c755` with cumulus off (5 km 4 cases, 1 km 8 A100, ocean 7-day 43/43, coastal 7-day 37/37), speed unchanged. RRTM (`ra_lw_physics = 1`) remains unported.

**Records.** `diagnostics/phase24_convection_scheme_20261006/README.md`; `diagnostics/phase24_convection_scheme_20261006/tracks/*/RESULT.md`; `diagnostics/phase24_convection_scheme_20261006/INSTALL_a51ed82d.md`
<!-- src: diagnostics/phase24_convection_scheme_20261006/tracks/C_combined/RESULT.md; diagnostics/phase24_convection_scheme_20261006/INSTALL_a51ed82d.md -->

### 2026-10-06 to 2026-10-07: Phase 25 Noah LSM host loops and production `0db34dbe`

**What.** Noah LSM (`sf_surface_physics = 2`): the IRR_CHAN and glacier scans became one device reduction, the `SLDPTH=DZS` copy moved to the CPU-fallback path only, the RA loop moved to the GPU, and the host `seaice_noah` loop is skipped when a tile has no sea ice (Noah LSM and Noah-MP call sites).

**Why.** Noah LSM had been ported (August) but never tuned in the real cases. The profile showed the column kernel computes in 0.125 ms (5 km) / 0.689 ms (1 km) per call; the rest of its time was GPU page faults (141 / 222 per launch) caused by host loops touching managed arrays before it.

**Result.** Faults per launch 5 / 0; output byte identical (restart included). Noah LSM coastal -5.5% at 5 km 4 A100 and -3.2% at 1 km 8 A100; production Noah-MP 1 km 8 A100 -0.5%. Kernel register/stack changes were bounded below A/B noise and not made. Installed `0db34dbe`: byte identical to `a51ed82d` (5 km 4 cases, 1 km 8 A100, ocean 7-day 43/43, coastal 7-day 37/37). A glacier column anywhere in a tile still sends the whole tile's Noah LSM to the CPU.

**Records.** `diagnostics/phase25_noahlsm_opt_20261006/README.md`; `diagnostics/phase25_noahlsm_opt_20261006/tracks/*/RESULT.md`; `diagnostics/phase25_noahlsm_opt_20261006/INSTALL_0db34dbe.md`
<!-- src: diagnostics/phase25_noahlsm_opt_20261006/tracks/H_host/RESULT.md; diagnostics/phase25_noahlsm_opt_20261006/INSTALL_0db34dbe.md -->

### 2026-10-07: Phase 26 Thompson microphysics port and production `87a91a8f`

**What.** Thompson (`mp_physics = 8`) moved from the CPU side of the GPU build to the GPU: `mp_gt_driver` runs one device kernel over columns (batches of 32768) calling `mp_thompson`, `calc_effectRad` and 11 helpers as `routine seq`; slot-first persistent scratch (193 column arrays), lookup tables and constants on the device, device I/O removed, zero device malloc. Arithmetic unchanged (pure renaming, checked by a substitution checker). `mp_physics = 28`/`38` and `do_radar_ref = 1` history steps keep the host loop.

**Why.** Thompson is a common microphysics choice; on the CPU side it made the 5 km step about 13x slower than WSM6 (0.81 vs 0.063 s).

**Result.** 5 km ocean 4 A100: 0.835 -> 0.0767 s/step (-90.8%); 5 km coast with supersaturated inputs -94.4%; 1 km ocean 8 A100 5.40 -> 0.284 (-94.8%). The production inputs are dry (Thompson returns early in every column); there the port is byte identical to the CPU-side scheme. With supersaturated test inputs every species is active, the port repeats byte identical, and GPU vs CPU differs by 1 ULP and more (device vs host math library, FMA); gated GPU vs GPU (user 2026-10-07). Installed `87a91a8f`: byte identical to `0db34dbe` with `mp_physics = 6` (5 km 4 cases, 1 km 8 A100, ocean 7-day 43/43, coastal 7-day 37/37), speed unchanged; Thompson runs byte identical to the tested b51ea44d. Thompson still costs +21% (5 km) / +42% (1 km) per step over WSM6 (not analysed).

**Records.** `diagnostics/phase26_thompson_mp_20261007/README.md`; `diagnostics/phase26_thompson_mp_20261007/tracks/THOMPSON/RESULT.md`; `diagnostics/phase26_thompson_mp_20261007/INSTALL_87a91a8f.md`
<!-- src: diagnostics/phase26_thompson_mp_20261007/tracks/THOMPSON/RESULT.md; diagnostics/phase26_thompson_mp_20261007/INSTALL_87a91a8f.md -->

### 2026-10-08: Phase 27 Tiedtke cumulus port and production `78e0a820`

**What.** Tiedtke (`cu_physics = 6`) moved from the CPU side of the GPU build to the GPU: one column per thread, 20 routines `routine seq`, horizontal loops removed and bodies unchanged, slot-first persistent scratch pool (123 arrays, about 15 KB per column), one batch per tile with async kernels and one wait, zero device malloc. The only result-changing row coupling of the IFS-style code (`cumastr_new`: second ascent for every column of a j-row if any column convects; found with a host harness) is reproduced by a row `any(ldcum)` reduction between kernels. Profiling the residual cost added three coupling fixes: the `phy_prep_part2` RQVFTEN decoupling loop on the device (KF-Eta and Tiedtke), the cumulus driver's `akpbl` loop (all schemes) and Tiedtke `pratec` copies on the device, and the phase 23 RK-stage batch (`t2_batch`) enabled for KF-Eta and Tiedtke after an audit of the batched call tree.

**Why.** Tiedtke is a common cumulus choice; on the CPU side it made the 5 km step about 3.4x slower than `cu_physics = 0` (0.216 vs 0.063 s).

**Result.** 5 km ocean 4 A100: 0.2186 -> 0.0701 s/step (-67.9%, install A/B); 1 km ocean 8 A100 1.2245 -> 0.2159 (-82.4%, track); KF-Eta 5 km -8.0%. Tiedtke still costs +6.3 ms (5 km) / +16.6 ms (1 km) per step over `cu_physics = 0`. On the dry production inputs the port is byte identical to the CPU-side scheme; with moist and supersaturated test inputs it repeats byte identical and differs from the CPU-side scheme through device vs host `exp`/`log`/`tan` and FMA (both replayed on the host without FMA: 0 columns differ); gated GPU vs GPU. Installed `78e0a820`: byte identical to `87a91a8f` with `cu_physics = 0` (5 km 4 cases, 1 km 8 A100, ocean 7-day 43/43, coastal 7-day 37/37), speed unchanged; Thompson runs byte identical to the phase 26 references; Tiedtke, KF-Eta and `cu_physics = 0` gate runs 13/13 byte identical to the tested 1b7ea5e9.

**Records.** `diagnostics/phase27_tiedtke_20261007/README.md`; `diagnostics/phase27_tiedtke_20261007/tracks/*/RESULT.md`; `diagnostics/phase27_tiedtke_20261007/INSTALL_78e0a820.md`
<!-- src: diagnostics/phase27_tiedtke_20261007/tracks/TK_C/RESULT.md; diagnostics/phase27_tiedtke_20261007/INSTALL_78e0a820.md -->

### 2026-10-08: Phase 28 New Tiedtke cumulus port, phase 29 NVHPC lost-store audit, production `0493240f`

**What.** New Tiedtke (`cu_physics = 16`; scheme `phys/physics_mmm/cu_ntiedtke.F90` in a submodule, carried as `diagnostics/patch_history/phase28_ntiedtke/cu_ntiedtke_physics_mmm.patch`) moved from the CPU side of the GPU build to the GPU: one column per thread, 26 routines `routine seq` (28 after optimization), horizontal loops removed and bodies unchanged, slot-first persistent scratch pool (176 arrays, about 22.5 KB per column), module constants on the device, 8 async kernels per batch and one wait, zero device malloc. A host harness found no result-changing row coupling (0 columns in 24 case-steps). Coupling: driver RTHFTEN/RQVFTEN loop, `phy_prep_part2` RTHFTEN decoupling and `use_theta_m` loops and `pratec` copies on the device; `t2_batch` enabled for New Tiedtke. Optimization (byte identical): early exit and partial re-zeroing in the `cutypen` departure-level loop, early return of the downdraft/flux parts for non-convecting columns, level-parallel driver gathers and run tails, and removal of the dead host zeroing of two 3-D arrays in the cumulus driver (all schemes).

**NVHPC 25.9 lost store.** The first port passed the dry gates but fired far more than the host scheme on moist inputs (611 vs 0 columns). Cause: in device `routine seq` code, a store to an array element, a call reading it by reference, and a second store in one basic block lose the first store at -O2 (`cuadjtqn`: the second `foeewm(pt(jl,kk))` saw the old temperature). Fix: the five foe* functions take their argument by VALUE. Phase 29 (`diagnostics/phase29_byref_audit_20261008/`) characterised the defect and scanned all production device code (source, IR, PTX): 0 triggering sites; Thompson, Tiedtke, KF-Eta and BMJ not affected (VALUE variants byte identical).

**Why.** New Tiedtke on the CPU side made the 5 km step about 5.3x slower than `cu_physics = 0` (0.335 vs 0.063 s).

**Result.** 5 km ocean 4 A100: 0.3343 -> 0.0663 s/step (-80.2%, install A/B); 5 km wet coast 0.6696 -> 0.0707 (-89.4%, track); 1 km ocean 8 A100 2.1626 -> 0.2128 (-90.2%, track); KF-Eta 5 km -1.4%, Tiedtke -0.2%. New Tiedtke still costs +3.1 ms (5 km) / +13.3 ms (1 km) per step over `cu_physics = 0`. On the dry production inputs the port is byte identical to the CPU-side scheme; with moist and wet test inputs it repeats byte identical and differs from the CPU-side scheme in ULP; gated GPU vs GPU. Installed `0493240f`: byte identical to `78e0a820` with `cu_physics = 0` (5 km 4 cases, 1 km 8 A100, ocean 7-day 43/43, coastal 7-day 37/37), speed unchanged; Thompson runs byte identical to the phase 26 references; Tiedtke/KF-Eta/`cu_physics = 0` runs 13/13 byte identical to the phase 27 references; New Tiedtke and cu=6/1/0 gate runs 11/11 byte identical to the tested 85a4a364.

**Records.** `diagnostics/phase28_ntiedtke_20261008/README.md`; `diagnostics/phase28_ntiedtke_20261008/tracks/*/RESULT.md`; `diagnostics/phase29_byref_audit_20261008/README.md`; `diagnostics/phase28_ntiedtke_20261008/INSTALL_0493240f.md`
<!-- src: diagnostics/phase28_ntiedtke_20261008/tracks/NTK_opt/RESULT.md; diagnostics/phase28_ntiedtke_20261008/INSTALL_0493240f.md -->

### 2026-10-09: Phase 30 CLM lake port, phase 31 Noah-MP sea-ice tiles, production `6f31f38a`

**What.** Phase 30: the CLM lake model (`sf_lake_physics = 1`, `phys/module_sf_lake.F`) moved to the GPU: one lake column per thread (`LakePoint` `routine seq`, 19 routines), module-state race (`watsat/csol/tkmg/tkdry/tksatu`) removed by per-column locals, `dtime` `declare create`, DATA -> PARAMETER, array sections -> loops and constant local bounds (no device malloc), device error flags replayed on the host. Phase 31: Noah-MP carrier stage 12 removes the two `has_seaice` rejections in `NoahmpGpuCapable`, which ran the whole tile of any rank with one sea-ice column on the host.

**Why.** The host lake model added 32% to the 5 km coastal step. The WUS ERA5 2013 cases (45 km / 9 km, domains to 87 / 70 N) each had one sea-ice tile: on 9 km 4 A100 the step was 2.24 s with three ranks 82% in `MPI_Wait` (perf) and the GPUs mostly idle; the 45 km 2-A100 run was slower than one CPU node (7 days in 1182 s vs 982 s).

**Result.** Lake on, 5 km coastal: 0.0866 -> 0.0657 s/step (-24.1%); lake off unchanged. WUS 9 km 4 A100: 2.237 -> 0.450 s/step (-79.9%); 45 km 2 A100: 0.560 -> 0.310 (-44.7%). Lake off and no-sea-ice output byte identical; lake on vs host lake identical except TH2 1 ULP at one lake point in 4 of 16 frames; sea-ice tile land cells equal the GPU result of the same cells on an ice-free tile (1x4 decomposition), the old outliers being the host values. Installed `6f31f38a`: byte identical to `0493240f` on every gate without the lake or sea ice (5 km 4 cases with repeats, 7 cumulus/microphysics runs, 1 km 8 A100, ocean 7-day 43/43, coastal 7-day 37/37), to the tested 0b25608b with the lake on and to the tested f8e0a94b on the WUS sea-ice cases; production 1 km speed unchanged. A WUS 9 km 30-day run then crashed writing its first restart: the compute-rank quilt buffer is still 32-bit (~3.1 GB per rank); open item. The submodule patch chain (pinned `physics_mmm` 550b5b49 and `noahmp` 5da0b241 to production) was re-verified byte for byte and written into README.md.

**Records.** `diagnostics/phase30_sflake_20261009/README.md`, `tracks/LK_base/RESULT.md`, `tracks/LK_port/RESULT.md`; `diagnostics/phase31_seaice_20261009/README.md`; `diagnostics/phase31_seaice_20261009/install/PATCH_CHAIN.md`; `diagnostics/phase31_seaice_20261009/INSTALL_6f31f38a.md`
<!-- src: diagnostics/phase30_sflake_20261009/tracks/LK_port/RESULT.md; diagnostics/phase31_seaice_20261009/README.md; diagnostics/phase31_seaice_20261009/INSTALL_6f31f38a.md -->

### 2026-10-09 to 2026-10-10: Phase 32 64-bit quilt output on the compute ranks, production `d2f854ed`

**What.** `frame/module_io_quilt_old.F`, `frame/collect_on_comm.c`, `frame/pack_utils.c`, `frame/module_quilt_outbuf_ops.F`: the compute-rank frame buffer size, cursor and send count, the per-field store on the I/O server and the gathered transfer counts became 64-bit; each transfer is split into MPI messages of at most 1 GiB (`collect_on_comm8`). All run namelists set `nocolons = .true.`.

**Why.** The WUS 9 km 30-day run crashed writing its first restart (~3.1 GB per compute rank > 2^31 bytes): the phase 21 64-bit quilt change had covered only the I/O server. Testing the fix showed that a PnetCDF restart read with `nocolons = .false.` cannot open the colon file name (old binary too).

**Result.** MPI unit test at 2.5 GiB on every path PASS; the old binary reproduces the crash, the new one writes the 12.4 GB restart byte identical to an unquilted run, and a restart continuation is bitwise identical to the continuous run. Installed `d2f854ed`: 5 km gates, 1 km 8 A100 quilted, ocean 7-day 43/43 and coastal 7-day 37/37 (with `nocolons`) byte identical to `6f31f38a`; speed unchanged. Remaining limit: one field on one compute patch < 2^31 elements.

**Records.** `diagnostics/phase32_quilt_client64_20261009/README.md`; `diagnostics/phase32_quilt_client64_20261009/INSTALL_d2f854ed.md`
<!-- src: diagnostics/phase32_quilt_client64_20261009/README.md; diagnostics/phase32_quilt_client64_20261009/INSTALL_d2f854ed.md -->

### 2026-10-10: Phase 34 Noah-MP host-replay fix, production `6432b880`

**What.** Noah-MP carrier stage 13 (`diagnostics/patch_history/noahmp_gpu_port/13_host_replay_output_map.patch`): after `call NoahmpDriverMain(NoahmpIO, inputs_on_device)` in `NoahmpWRFmainMod.F90`, `inputs_on_device = inputs_on_device .and. NoahmpGpuResident(NoahmpIO)`.

**Why.** The EC-Earth3 2030 6 km 30-day GPU run (job 7781832) aborted at 2030-08-29_20:43 with "data in PRESENT clause was not found on device: name=noahmpio". A glacier column melted (status 101); `NoahmpGpuRun` recomputed it on the host and `NoahmpGpuResidencyFinalize` deleted `NoahmpIO` from the device, while the output map still required it (`present(NoahmpIO) if(inputs_on_device)`). The `.not. handled` path of `NoahmpDriverMain` had the same stale flag.

**Result.** A test-only hook (`NOAHMP_FORCE_REPLAY_STEP`) flags one column per tile: d2f854ed code aborts at the same line, the fix completes; replayed columns differ from the GPU result by <= 2.7e-5 relative and all other columns are bit identical; forced repeats identical. Installed `6432b880`: 5 km gates, 1 km 8 A100 quilted, ocean 7-day 43/43 and coastal 7-day 37/37 byte identical to `d2f854ed`; speed unchanged.

**Records.** `diagnostics/phase34_noahmp_replay_20261010/README.md`; `diagnostics/phase34_noahmp_replay_20261010/INSTALL_6432b880.md`
<!-- src: diagnostics/phase34_noahmp_replay_20261010/README.md; diagnostics/phase34_noahmp_replay_20261010/INSTALL_6432b880.md -->
