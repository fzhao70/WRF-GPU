# Phase 15: radiation-off GPU bottlenecks, ranked remedies, and GPU RSL_LITE design

Prepared 2026-09-17. Documentation only. No production code, build configuration, instrumentation, job script, or running profiling campaign is changed by this document.

**Development platform: Casper / NVIDIA V100.** The implementation and acceptance workflow in section 9 uses Casper/V100; the existing Derecho/A100 measurements below remain diagnostic evidence, not the candidate timing baseline.

The latest measured four-A100 timestep is **305.709 ms**, versus **227.892 ms** for 64 NUMA-bound CPU compute ranks. Matching that reference requires saving approximately **77.817 ms/step, or 25.45% of the current GPU step**. Four A100s already beat the 32-rank CPU result of 327.149 ms/step.

The strongest explanation is incomplete device residency through the timestep: host preparation, boundary writes, and diagnostics remain between GPU kernels, alongside thousands of small launches and blocking communication dependencies. These costs survive disabling RRTMG. YSU also retains substantial device work after its allocation fix.

**Recommendation on RSL_LITE:** develop a dedicated GPU backend within the existing communication layer. Build on the existing GPU-aware buffers and asynchronous packing. Prioritize batched packing/unpacking and fewer synchronization points; pursue communication/computation overlap only where the trace establishes exposed time and independent work. A separate maintained fork of all RSL_LITE is not justified by the current evidence.

## 1. Scope, provenance, and interpretation

This inventory covers candidates supported or reasonably suggested by the inspected source and saved records. It includes strong candidates, weaker alternatives, measurement pitfalls, and explanations already ruled out for this configuration. New Nsight evidence can change the order.

- Case: one 250 x 250 x 60 specified-boundary domain; 62,001 horizontal mass-grid columns and 59 mass levels; all water; WSM6, YSU, revised MM5 surface layer, Noah-MP; fixed dt=40 s; both radiation selectors zero.
- GPU execution: 2 x 2 decomposition; four compute ranks plus a separate quilt rank; one compute rank per GPU. OpenMP is disabled in the inspected build, so retained host loops do not use the node's other allocated CPU cores automatically.
- GPU baseline: Phase 14 job 7507028, including clean A/B repeats, section profiling, and a separate accelerator-profile pass.
- CPU references: job 7501303 for the 32-rank NUMA-bound section comparison; job 7501266 for the 64-rank NUMA-bound step.
- Clean/section window: 30 steps, first three discarded. Accelerator summaries contain all 30 steps, including initialization/warmup.
- Last inspected committed root: ec6c1eb32, after the action-1 boundary/tendency port. The working tree also contains the unbuilt relaxation-loop and subtimer changes documented in RELAX_BDY_REPORT.md. Those changes are not a measured speedup and are outside the 305.709 ms baseline.
- The Phase 15 profiling campaign is running independently. This document uses the source and records inspected in the conversation; it asserts no new Phase 15 measurement. Later campaign outputs require a separate review with their executable and timing provenance.
- The 64-rank CPU reference uses a node with 128 physical CPU cores. “64 ranks” must not be relabeled “all CPU cores.” The saved attempt at 128 compute ranks failed to bind 129 total ranks, including quilting, and supplies no timing result.

**Evidence strength and ranking.** Strong means an active path is established in source and relevant section/kernel evidence supports investigating it. Moderate means the construct exists but its exposed latency or remedy remains uncertain. Weak/conditional means profiling must establish a material cost before implementation. Rank combines evidence, exposed budget, and specificity of a plausible fix. It does not predict a measured speedup.

**No additive savings.** Several candidates share the same section and sometimes the same fields. A residency change can also improve later sections. Never sum the proposed savings or treat every section difference as independently removable.

**Different timing statistics.** Section results are means of per-step maxima across compute ranks. Kernel proxies are averages across ranks and all 30 profiled steps, from another pass. Their difference is not a measured host, migration, launch, or idle interval. The section CPU reference is 32 ranks, not the 64-rank headline reference.

## 2. Budgets and observations to preserve

| Quantity | Recorded value | What it establishes |
| --- | ---: | --- |
| Post-port GPU clean repeat 1 / 2 | 305.388 / 306.030 ms/step | Average 305.709 ms; repeat span 0.642 ms |
| GPU section-profile pass, main timer | 305.649 ms/step | Low whole-step instrumentation overhead |
| GPU accelerator-profile pass | 357.799 ms/step | About 17.0% slower than clean; unsuitable for speedup claims |
| CPU, 32 compute ranks | 327.149 ms/step | CPU section reference |
| CPU, 64 compute ranks | 227.892 ms/step | Clean CPU step reference |
| Surface section | GPU 50.590; CPU32 6.340 ms | Includes surrounding work and a halo |
| PBL section | GPU 37.221; CPU32 21.830 ms | Preparation, YSU, and driver work |
| Dry-boundary section | GPU 25.088; CPU32 8.470 ms | Relaxation plus RK assembly and specification |
| Scalar-boundary section | GPU 3.004; CPU32 0.877 ms | Relaxation plus specification |
| Moist-physics finish section | GPU 20.225; CPU32 16.534 ms | Section envelope, not an isolated routine timer |
| Microphysics section | GPU 7.714; CPU32 46.066 ms | Substantial GPU benefit already delivered |
| Recorded solve section total | 305.227 ms | Slightly different boundary from the main-step timer |
| Sum of non-parent section maxima | 238.292 ms, or 78.1% | Remaining 66.935 ms is an accounting residual, not a measured MPI category |

The action-1 clean A/B reduced the GPU step from 464.48 to 305.71 ms. About one third of the improvement in the instrumented comparison appeared in sections whose code was not changed. This supports examining host/device transitions across the call chain; it does not measure the current amount of page migration.

The four large sections—surface, PBL, dry boundaries, and moist finish—sum to about 133.1 ms in the section table, roughly 44% of the solve step. They are investigation budgets, not 133.1 ms of recoverable overhead.

### Post-port kernel inventory

Recounted from job 7507028's saved accelerator logs, compute ranks 0–3:

| Kernel/routine group | Average launches/rank/step over 30 steps | Profiled device ms/rank/step |
| --- | ---: | ---: |
| All kernels | 3,216.9 | 139.623 total |
| YSU column kernel | 1 | 20.320 |
| Halo pack and unpack combined | 1,112.3 | 16.486 |
| set_physical_bc3d, all sites | 303.8 | 7.729 |
| Noah-MP WRF forcing map | 1 | 5.964 |
| cal_deform_and_div, all sites | 49 | 5.214 |
| mp_wsm6_run, all sites | 29 | 4.691 |
| zero_tend | 100 | 4.334 |
| update_phys_fields | 1 | 4.302 |
| relax_bdytend_core, all sites | 156 | 3.730 |

There are 386,024 launches and 16.754718 rank-seconds of kernel time across the four compute ranks. The quilt rank has zero device kernel launches in this pass. Startup is included; these averages are not a warmed-window utilization measurement.

**Correction:** YSU is the largest individual kernel in the post-port pass. The earlier statement that halo packing is the largest kernel describes the pre-port pass. Kernel times summed across GPUs are rank-seconds, not wall seconds.

## 3. Ranked inventory: strongest to weakest

Budget groups: S=surface; P=PBL; B=boundaries/tendencies; M=microphysics/finish; H=halo/MPI; D=dycore/diagnostics; X=cross-cutting. Entries within a group overlap.

| Rank / ID | Candidate | Evidence | Relevant budget or signal | Possible remedy |
| --- | --- | --- | --- | --- |
| 1 / R01 | Noah-MP host mapping and late zero-land handling | Strong | S: part of 50.59 ms; 41.375 MB logical host traffic on largest rank | Safe earlier ocean path; omit unnecessary maps; keep required transforms on GPU |
| 2 / R02 | Surface host coefficients, accumulators, and diagnostics | Strong | S: same 50.59 ms | Port/fuse active surrounding loops; preserve field residency |
| 3 / R03 | PBL host wind preparation and tendency clears | Strong | P: part of 37.22 ms | Device preparation and clears; remove only proven redundant passes |
| 4 / R04 | Host specified-boundary tendency writes | Strong | B: 25.09 ms dry parent; 3.00 ms scalar parent | Port active spec_bdytend strips and retain tendencies on GPU |
| 5 / R05 | Host moist-physics finish | Strong | M: 20.23 ms finish section | Port updates with correct extrema and location/tie behavior |
| 6 / R06 | Halo launches and synchronous unpack | Strong | H: about 1,112 launches/rank/step | GPU-specific batching, explicit dependencies, fewer waits |
| 7 / R07 | YSU column work, scratch layout, and scratch initialization | Strong kernel cost; moderate attribution | P: 20.32 ms device proxy within 37.22 ms section | Better scratch layout and live state; reduce unnecessary traffic |
| 8 / R08 | Fragmented physical-boundary kernels | Strong | B/D: about 304 launches; 7.73 ms device proxy | Fuse compatible strips/fields; prove and remove redundant updates |
| 9 / R09 | Relaxation launches per boundary band | Strong construct; moderate payoff | B: 156 launches; 3.73 ms device proxy | Hoist bands while retaining adequate parallelism |
| 10 / R10 | Repeated small dycore kernels and field clears | Moderate to strong | D: deformation 49 launches; zero_tend 100 | Fuse compatible passes; batch initialization |
| 11 / R11 | Surface scratch allocation and residency bookkeeping | Moderate | S/X: 39 allocation-helper sites; descriptor work | Reuse scratch; cache stable mapping information |
| 12 / R12 | WSM6 allocation/deallocation churn | Moderate; historical penalty limited | M: recurring constructs, allocator-pool reuse already observed | Persistent wrapper workspace if API timing justifies it |
| 13 / R13 | Implicit whole-array copies/noncontiguous sections | Moderate clauses; weak current penalty | S/X: sfclayrev full-array clauses | Exact extents, verified presence, contiguous device-side gathers |
| 14 / R14 | Synchronous physics/dycore launch chains | Moderate | X: inspected compute regions are synchronous | Merge launches first; overlap only independent work |
| 15 / R15 | Work per GPU and decomposition geometry | Moderate | X/H: about 15.5k columns/GPU | Matched 1/2/4-GPU sweep and shape comparison |
| 16 / R16 | Exposed MPI waits, rank imbalance, transport/topology | Moderate waits; uncertain root cause | H/X: no complete current MPI budget | Fix late producers; then measured transport/overlap opportunities |
| 17 / R17 | Inactive physics still dispatches, scans, or exchanges | Moderate execution; weak payoff | S: empty PWP exchange; ice/lake/mask scans | Safe configuration/mask guards and cached decisions |
| 18 / R18 | Diagnostic preparation and auxiliary field traffic | Moderate | D: update_phys_fields proxy 4.30 ms plus recorded transfers | Keep inputs resident; compute fields at their required cadence |
| 19 / R19 | Reductions and host scalar synchronization | Weak to moderate | D/X: CFL/damping reductions in static scan | Combine compatible reductions; delay consumption safely |
| 20 / R20 | History packing, quilting, and migration after output | Conditional | X: output cadence and timer boundaries matter | GPU snapshot/host staging; assess write tail and drain |
| 21 / R21 | Other kernel register/local-memory/divergence costs | Conditional | X: resource flags alone do not establish wall cost | Tune only measured hot kernels and limiting resources |
| 22 / R22 | Locality/vectorization of retained host loops | Conditional | S/P/X: strided host columns and bottom-plane access | Improve loop order/staging where host work must remain |
| 23 / R23 | Placement, build, or hardware operating-state effects | Conditional verification | X: controlled placement evidence already exists | Verify binding, versions, sharing, clocks, and profiler overhead |

## 4. Detailed candidates

### R01 — Noah-MP mapping and late zero-land handling

**Evidence.** The fixture has no land, lake, or sea ice. In [NoahmpWRFmainMod.F90](../../phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90), host maps begin at line 544, the forcing kernel at 566, further host assignments at 587, and output maps at 783. [NoahmpGpuDriverMod.F90](../../phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90):1838 handles ncol==0 downstream by calling residency/host-availability helpers and returning before the land kernel. The retained audit counts 41.375 MB of logical host reads+writes per largest rank/step. Earlier surface profiling attributes roughly 7.1 ms/rank/step to forcing/reset work despite zero land.

**Possible solution.** Establish a safe ocean-only route before unnecessary forcing and land-state maps. Preserve required ocean initialization, fluxes, diagnostics, accumulators, masks, and restart state. For mixed domains, map only required fields/columns and execute required transformations on the device. Avoid duplicate host and device resets where a single owner can reset safely.

**What Nsight should settle.** Time input/output maps, forcing, driver preparation, zero-land helpers, API bookkeeping, and UVM service separately. Track field addresses to distinguish array-copy CPU time, migration, and allocation.

**Limits/validation.** Shares the surface budget with other entries. Test first-step ocean initialization, later steps, restarts/history, and mixed land/ice/lake masks. A blanket return from the surface driver would omit required ocean physics.

### R02 — Surface host loops around GPU physics

**Evidence.** [module_surface_driver.F](../../phys/module_surface_driver.F) retains active host work at precipitation accumulation (1651), CH=CHS (2471), nudging ratios (2835), fog-field clearing (2858), flux accumulation (3781), water-column 2 m diagnostics (3798), aerodynamic resistance (3891), precipitation reset (4913), and mask checks (4929). These access fields produced or consumed by GPU physics.

**Possible solution.** Port the active independent nests while preserving optionals and scheme guards. Fuse compatible adjacent diagnostics to avoid a launch for every tiny operation. Retain outputs on the GPU until a real host consumer needs them. Remove clears/copies only after proving complete overwrite before use.

**What Nsight should settle.** Correlate host intervals and migrations after sfclayrev and around flux/2 m diagnostics. Identify common fields with R01 so the same migration is not counted twice.

**Limits/validation.** The entire 50.59 ms section is not removable overhead. Check optional arguments, flux accumulation order, land/ocean branches, and first-step behavior.

### R03 — PBL preparation remains on the host

**Evidence.** [module_pbl_driver.F](../../phys/module_pbl_driver.F):1037 saves surface state, copies full 3-D winds into scratch, sets surface pressure, and clears several 3-D tendencies without an OpenACC compute region before device YSU. Each GPU rank owns roughly 0.9 million useful atmospheric cells. Four host compute threads perform these sweeps.

**Possible solution.** Put active YSU preparation and clears on the GPU. Fuse compatible wind translation/initialization; keep scratch present across calls if its lifetime permits. Prove complete overwrite for every relevant flag combination before deleting a clear.

**What Nsight should settle.** Split preparation, YSU, and remaining driver work inside the 37.22 ms section. Inspect CPU stacks and UVM events. Subtracting the separate 20.32 ms kernel proxy from the section is not a measured preparation budget.

**Limits/validation.** Preserve optional qc/qi/number-field behavior and the prior initialization repair. Retain other PBL/BEP fallback semantics. R03 and R07 share the PBL budget.

### R04 — Specified-boundary tendency writes remain on the host

**Evidence.** [module_bc.F](../../share/module_bc.F):1496 defines spec_bdytend; the boundary-write nests at 1560, 1575, 1592, and 1604 have no OpenACC directive. [solve_em.F](../../dyn_em/solve_em.F):943 opens a parent that runs relaxation on RK stage 1, then RK tendency assembly and specification on the RK stages. Thus device tendency work is interleaved with host boundary writes.

**Possible solution.** Port active strips with correct staggering, periodic exclusions, corner ownership, and vertical bounds. Retain boundary-input/tendency residency and update device inputs when a new boundary-time record arrives. Batch compatible field work if the resulting launch reduction is worthwhile.

**What Nsight should settle.** Separate the relaxation body, RK assembly, and specification. Attribute CPU/migration intervals to spec_bdytend and its next consumer.

**Limits/validation.** Parent times contain additional work. Test specified/nested paths, corners, staggered fields, and boundary-record changes. Do not label the entire parent's non-kernel remainder launch overhead.

### R05 — Host moist-physics finish

**Evidence.** [module_big_step_utilities_em.F](../../dyn_em/module_big_step_utilities_em.F):5885 defines moist_physics_finish_em. Active update nests at 5977 and the alternate no-heating nest at 6064 lack OpenACC. They consume GPU microphysics fields. The finish section costs 20.23 ms versus 7.71 ms for microphysics.

**Possible solution.** Port the updates with their limiting/thermodynamic expressions preserved. Treat extrema and associated grid locations explicitly: parallel min/max must preserve required tie/location behavior. Separate field work from host diagnostic consumption only where semantics allow.

**What Nsight should settle.** Measure the exact routine and both WSM6-to-finish and finish-to-next-consumer transitions. Check whether scalar diagnostics force extra synchronization.

**Limits/validation.** The section is wider than an isolated routine measurement. Check use_theta_m, no_mp_heating, tendency limits, extrema ties, and supported radar/WRFPLUS branches.

### R06 — Per-field halo launches and synchronous unpack

**Evidence.** [f_pack.F90](../../external/RSL_LITE/f_pack.F90):153 packs asynchronously on queue 1; unpack at 227 is synchronous. [c_code.c](../../external/RSL_LITE/c_code.c):1045,1092 waits for packing, posts MPI, and waits for completion. The post-port pass records 66,736 pack and 66,736 unpack launches across four ranks/30 steps. Existing GPU-aware buffers do not eliminate launch count or dependency costs.

**Possible solution.** Develop a GPU backend that batches descriptors/fields into fewer pack/unpack kernels. Use explicit phase completion before consumers. After that, overlap interior computation only where dependencies and exposed communication justify it. Section 5 gives the design.

**What Nsight should settle.** Separate CPU API gaps, pack completion, MPI transfer/wait, unpack serialization, and dependent computation. Determine whether late producers or communication itself cause waits.

**Limits/validation.** Preserve message ordering, widths, data types, buffer layout, corners, and GPU-aware MPI behavior. Async submission on one queue is not proof of kernel concurrency.

### R07 — YSU kernel layout, initialization, and serial column work

**Evidence.** [module_bl_ysu.F](../../phys/module_bl_ysu.F):374 parallelizes columns; vertical gathers/scatters at 391,396,454 and the column solver are sequential. [module_ysu_gpu_workspace.F](../../phys/module_ysu_gpu_workspace.F):116 allocates scratch as (nlev,nslot); line 176 zeros many vectors per slot. Adjacent column threads access fixed-level scratch separated by a column's vertical extent. This is a coalescing candidate, not a measured bandwidth diagnosis. Kernel cost is 20.32 ms/rank/step in the profile.

**Possible solution.** Evaluate column-first or blocked scratch storage with matching callee indexing. Audit mandatory initialization versus dead/unconditionally overwritten scratch. Reduce live state and gather/scatter traffic. Multi-lane column or vertical-solver restructuring is a larger experiment requiring dependency and numerical analysis.

**What Nsight should settle.** NCU should inspect warmed YSU occupancy, registers, local memory, useful bytes versus memory sectors, cache behavior, and stalls. Determine whether scratch layout, column dependencies, or live-state pressure actually dominates.

**Limits/validation.** The old heap-allocation problem is fixed. Changes span wrapper/workspace/physics_mmm column code and patch provenance. Preserve slot isolation, size changes, optional-field initialization, and numerical order.

### R08 — Fragmented physical-boundary kernels

**Evidence.** set_physical_bc3d records about 304 launches/rank/step and 7.73 ms/rank/step device time across all sites. Its small-step section is only one caller. Implementations are in [module_bc.F](../../share/module_bc.F).

**Possible solution.** Fuse compatible faces/fields. Remove a repeated BC update only after proving its input field has not changed and no intervening consumer needs it.

**What Nsight should settle.** Attribute kernels to each caller, active face, and stage; compare useful device time with launch/API cost.

**Limits/validation.** Preserve corner precedence, staggering, and differing boundary types. Aggregate routine time overlaps several section budgets.

### R09 — Relaxation launches per boundary band

**Evidence.** The measured binary launches once per host boundary-band iteration. Runtime normalization makes spec_zone=1 and relax_zone=14 for spec_bdy_width=15, hence 13 bands. Six fields x two active edges x 13 bands = 156 launches/rank/step. namelist.output precedes normalization and can mislead the count.

**Possible solution.** Hoist bands into device work while retaining parallelism along the boundary and vertically. The existing unbuilt edit uses outer gangs/inner vectors and predicts about 12 launches/rank/step, not four. Only 13 outer gangs may underfill the GPU; a flattened/blocked mapping may outperform that initial transformation.

**What Nsight should settle.** Compare body/parent ranges, launch count, API/device time, and occupancy after candidate correctness checks. The retained 1–3 ms saving estimate is an unvalidated working estimate.

**Limits/validation.** The whole 25.09 ms parent is not a relaxation-launch budget. Preserve dependent bounds/corners. This document does not apply or modify the unbuilt patch.

### R10 — Other small dycore kernels and repeated clearing

**Evidence.** The post-port profile records 49 launches/rank/step in cal_deform_and_div and 100 in zero_tend; small-step advance routines also contain many sites. The program repeatedly traverses fields between short kernels.

**Possible solution.** Fuse compatible operations on the same fields, batch zeroing across fields, and hoist work that is unchanged over an RK/acoustic substep. Consider wider loop parallelism where an outer host loop launches independent inner work.

**What Nsight should settle.** Identify actual per-site durations, launch gaps, bytes, and repeats in warmed steps. Locate independent work before considering fusion.

**Limits/validation.** Stage dependencies, halo freshness, staggering, reductions, and register growth can defeat fusion. Do not assume every repeated clear is redundant. Profile totals include startup.

### R11 — Host allocation and mapping bookkeeping

**Evidence.** The saved surface object contains 39 managed automatic-allocation helper call sites. The Noah residency layer also checks many member descriptors; the surface audit records 201 members. These are executed constructs, not a count of underlying CUDA allocations or measured allocator time.

**Possible solution.** Reuse wrapper scratch per domain/tile with explicit resize/invalidation rules. Cache stable residency metadata and avoid repeated data-environment setup where ownership is unchanged.

**What Nsight should settle.** Inspect CPU/API durations, allocator/pool activity, entry/exit costs, and mapping operations. Distinguish cheap pool reuse from expensive allocation.

**Limits/validation.** Account for nesting, multiple tiles, geometry changes, reentrancy, and cleanup. Do not remove presence/identity checks without another correct invalidation mechanism. Shares surface and cross-cutting budgets.

### R12 — WSM6 allocation/deallocation churn

**Evidence.** The earlier static scan identifies recurring allocation/free constructs in phys/module_mp_wsm6.F, but also reports that NVHPC pool reuse made underlying managed allocations much less frequent than the source count suggests. Current WSM6 is already fast at the section level.

**Possible solution.** Reuse wrapper arrays across calls if new API timing shows material exposed allocation cost. Retain correct size and scheme-dependent state initialization.

**What Nsight should settle.** Measure allocation/helper CPU time and true CUDA allocations in warmed calls, separate from kernel and copy time.

**Limits/validation.** Lower priority than host finish/preparation. Do not revive the old allocation count as a time estimate or confuse host wrapper allocations with device malloc inside a column routine.

### R13 — Implicit whole-array transfers and section handling

**Evidence.** sfclayrev compiler clauses reference six full atmospheric arrays although the call uses the lowest level. They are conditional “if not already present” clauses. The surface profile does not establish a corresponding physical whole-array copy. Noah forcing P8W extents were already narrowed in the inspected source.

**Possible solution.** Use exact required extents and verified persistent presence. Where Fortran sections create packing overhead, gather compact inputs on the device or use stable contiguous buffers. Extend the residency contract carefully rather than adding unconditional host copies.

**What Nsight should settle.** Correlate real copy events, allocation addresses, UVM events, and CPU temporaries with these calls. Separate explicit copies from demand migration.

**Limits/validation.** Preserve optional dummy handling, bounds, halos, and fallback routes. Compiler wording alone is insufficient to claim transfer volume; the old Noah P8W issue must not be counted again as unfixed.

### R14 — Synchronous launch chains and limited overlap

**Evidence.** Inspected physics/dycore accelerator regions are synchronous; halo packing is the documented async exception. The resulting host-driven chain exposes launch/runtime latency and dependencies.

**Possible solution.** First reduce unnecessary kernels/data-environment operations. Next enqueue groups with explicit completion at actual host or cross-stream consumers. Overlap independent diagnostics/packing/interior work only after a field dependency audit. Graph-style replay is a later option only for supported, stable regions with measured CPU submission cost.

**What Nsight should settle.** Quantify exposed host launch gaps and identify genuinely independent work. Distinguish time hidden under device work from time extending the critical path.

**Limits/validation.** Blanket async is unsafe when host loops touch managed fields, MPI consumes buffers, or scratch is reused. The runtime and MPI completion contract must remain explicit. This overlaps R06/R10/R16.

### R15 — Domain size, GPU count, and decomposition

**Evidence.** Four GPUs divide only about 62k columns; YSU has roughly 120 blocks per rank in the saved profile, with vertical work sequential within columns. Earlier scaling records suggest a growing fixed-cost fraction, but predate the latest port.

**Possible solution.** Use the Phase 15 matched 1/2/4-GPU sweep and compare supported decomposition shapes. Choose GPU count based on elapsed time and GPU-hours. Longer term, larger per-GPU work or batching independent columns can amortize overhead if the scientific workload permits.

**What Nsight should settle.** Track kernel geometry, exposed launch/MPI time, and ordinary/radiation step costs separately as GPU count changes. Quantify strong-scaling efficiency using the same executable and case.

**Limits/validation.** Do not prescribe fewer GPUs from stale scaling alone, change resolution to manufacture a speedup, or conclude every 3-D kernel is too small. Historical periodic whole-direction behavior must be distinguished from this specified-boundary case.

### R16 — MPI waiting, imbalance, and transport/topology

**Evidence.** RSL exchanges explicitly wait. Section maxima and an untimed residual do not reveal whether waits arise from a late producer, transfer latency, host/device synchronization, topology, or another rank's migration.

**Possible solution.** Fix the slow producer first when waiting is induced by imbalance. If transfer is exposed, investigate buffer/protocol/topology or overlap. Keep GPU/rank/CPU locality deliberate and preserve GPU-aware buffers.

**What Nsight should settle.** Trace all four ranks with matching phase IDs; correlate send/receive readiness and completion. Verify actual transport behavior and staging rather than inferring it from an MPI build label.

**Limits/validation.** The 66.935 ms residual is not an MPI budget. MPI “time” can overlap other work or reflect imbalance. More nonblocking calls alone will not help if dependencies force immediate waits.

### R17 — Inactive schemes that still do setup, scans, or exchanges

**Evidence.** The surface timer starts before HALO_PWP. In this fixture inactive PWP fields have dummy extents and skip packing, yet exchange calls remain. Lake/ice wrappers also scan masks even though their expensive column solvers are inactive. Some clears/diagnostics run despite disabled associated schemes.

**Possible solution.** Add safe configuration or stable-mask guards at the earliest valid point; cache invariant eligibility/mask decisions with correct invalidation. Skip zero-payload exchange phases only when all relevant ranks preserve a consistent communication schedule.

**What Nsight should settle.** Time each dispatch/scan/empty exchange before implementation. Determine whether these are microsecond noise or material host/wait costs.

**Limits/validation.** A zero payload does not imply zero synchronization cost, but no expensive lake/ice solver is active here. Masks may change with SST/sea ice or nesting in other cases; do not hard-code the ocean fixture.

### R18 — Diagnostics and auxiliary field preparation

**Evidence.** update_phys_fields accounts for roughly 4.30 ms/rank/step of device time and recurring explicit transfers in the saved profile. The existing section inventory does not fully assign every auxiliary operation to a closed wall budget.

**Possible solution.** Retain required inputs/outputs on device, fuse compatible diagnostics, and compute output-only fields at their actual output cadence when no physics consumer requires them sooner.

**What Nsight should settle.** Place the routine in the timestep timeline and identify its real consumers, copy events, and host waits. Determine whether it lies outside current section boundaries.

**Limits/validation.** Diagnostic-looking fields can feed physics or boundary logic. Verify the complete dependency chain before changing cadence. This is not evidence that all currently untimed work is diagnostics.

### R19 — Reductions and host scalar synchronization

**Evidence.** The static scan identifies CFL/damping reductions and selected physics reductions. No dominant inner-loop atomic bottleneck was established. A reduction can cost both device execution and a synchronization to consume its scalar result.

**Possible solution.** Combine compatible reductions or delay host consumption until the true decision point. Keep only required outputs current at each stage.

**What Nsight should settle.** Locate reduction kernels, scalar transfers, wait events, and consumers. Quantify exposed cost versus useful numerical work.

**Limits/validation.** Preserve damping, stability/adaptive-step decisions, extrema/ties, and diagnostics. Fixed dt does not automatically make every CFL/damping calculation dead. Changes to reduction order may affect reproducibility.

### R20 — History packing, quilting, and output-induced migration

**Evidence.** Earlier project records show host field packing for quilting and cadence-dependent cost. A separate I/O rank does not make compute-rank packing free. No isolated current contribution to this radiation-off steady-step gap is established.

**Possible solution.** Create a device-side output snapshot and stage it to host without migrating live model fields, if measurements justify the extra buffers. Retain the extra I/O rank and measure final drain.

**What Nsight should settle.** Separate solve time, output handoff, output completion, and subsequent migration tail. Compare write-adjacent and non-write steps and total wall time.

**Limits/validation.** Respect the main-step timer boundary: external history-writing time may not be included in quoted solve timing. Preserve output/restart values and account for memory and GPU-hour cost.

### R21 — Other kernel resource pressure and divergence

**Evidence.** Static scans flag high register/stack use in some kernels. The strongest historical spill examples are radiation kernels, which do not execute here. Private arrays and branch-heavy column routines remain possible non-radiation candidates.

**Possible solution.** For a measured hot kernel, reduce live ranges, restructure scratch, split only where saved resource pressure exceeds extra traffic/launch cost, or tune block/vector geometry. Consider separating work classes only when divergence is measured and classification overhead is small.

**What Nsight should settle.** NCU resource limits, local-memory transactions, occupancy, eligible warps, stalls, and branch behavior on current A100 binaries.

**Limits/validation.** Register caps can increase spilling. Low occupancy alone does not prove the limiting factor. Do not apply radiation resource counts to ordinary steps or introduce fast-math changes without the numerical acceptance process.

### R22 — Locality of host work that remains necessary

**Evidence.** Some PBL loops use a vertical inner traversal through Fortran i-k-j arrays; surface code accesses scattered bottom planes and many separate arrays. These patterns can hurt host vectorization/cache behavior and managed-memory locality.

**Possible solution.** Where host work must remain, improve traversal order and compact staging, avoiding repeated sweeps. Prefer a complete device path when the next consumer is already on the GPU.

**What Nsight should settle.** CPU sampling and migration-address analysis should identify expensive loops; compiler/vectorization review can then explain the access pattern.

**Limits/validation.** Source locality does not quantify page traffic. Preserve dependencies and evaluation order. This overlaps R01–R05 and must not be credited as an independent saving.

### R23 — Placement, build, and operating-state verification

**Evidence.** CPU mapping previously moved 32-rank timing by about 3x; the GPU placement sweep favored slot mapping on its node. CPU and GPU hosts require different validated placement policies. The saved CPU control comparison was within about 0.8%, arguing against a major CPU-path regression from later port restructuring.

**Possible solution.** Verify rather than blindly retune: one compute rank per GPU, correct local rank/device binding, quilt rank separate, expected CPU/NUMA placement, optimized build/architecture, consistent libraries, clean timing without profiling, and appropriate warmup. Check sharing/throttling only when observed variability suggests it.

**What Nsight should settle.** Validate execution placement and time variability alongside provenance. Hardware counters cannot repair a mismatched executable or CPU baseline.

**Limits/validation.** No current evidence establishes wrong binding, clock throttling, GPU sharing, or a CPU build defect as the remaining cause. These are controls, not an excuse to discount the measured gap.

## 5. Should RSL_LITE have a GPU-specific version?

**Yes: a dedicated GPU backend is justified.** The communication layer already has device buffers, device pack/unpack kernels, and asynchronous packing. The next useful specialization is at the exchange-phase level: collect work, launch fewer kernels, synchronize at real dependencies, and eventually overlap communication with interior computation.

Keep the current CPU backend available, preserve WRF's field-level numerical interface and message byte layout, and avoid a separate independently maintained full fork unless a measured limitation of the current interface requires one. Some internal begin/end hooks in generated halo wrappers may be necessary; “same user-facing behavior” does not imply every internal call remains unchanged.

### 5.1 Current critical path and what is already solved

The current pattern is:

1. Launch per-field/strip GPU pack operations, ordered on async queue 1.
2. Wait for pack completion before MPI consumes send buffers.
3. Post receives/sends, then wait for completion.
4. Launch per-field unpack operations synchronously.
5. Continue dependent computation or the next directional exchange.

GPU-aware buffers already avoid a mandatory whole-field host staging design. Async packing already removes some per-pack synchronization. These should be retained. The visible opportunities are remaining launch fragmentation, synchronous unpack, host bookkeeping, waits, and limited overlap.

Do not assume that X and Y exchanges are independent. A later directional pack can depend on a preceding exchange/unpack to propagate corners. Determine and preserve the existing directional order and data dependencies.

### 5.2 Proposed backend responsibilities

| Piece | GPU-specific responsibility | Correctness requirement |
| --- | --- | --- |
| Exchange plan | Stable field descriptors, bounds/strides, face extents, data kind, send/receive offsets, dependencies | Rebuild/invalidate when domain, fields, widths, pointers, or topology change |
| Pack dispatch | Process many fields/strips in one or a few kernels | Produce byte-identical buffer layout and offsets |
| Buffer management | Reuse persistent device send/receive buffers and descriptor arrays | No reuse until the prior send/receive/unpack no longer owns them |
| MPI handoff | Expose ready buffers after actual completion | Retain host/stream completion needed by the installed MPI stack |
| Unpack dispatch | Batch received fields with suitable parallelism | Complete before any dependent kernel, host touch, or next-axis pack |
| Optional overlap | Schedule independent interior computation while messages are in flight | No stencil or host access may read unfinished halos |
| Fallback | Existing CPU behavior and supported special cases | No change in package selection, kinds, widths, or boundary semantics |

A plan should not repeatedly copy a large descriptor list or allocate buffers every step; that would replace one overhead with another. Batch grouping can remain small and regular by type, geometry, direction, or launch shape if one giant irregular kernel performs poorly.

### 5.3 Staged development, only after the current trace is reviewed

| Stage | Proposed work | Why this stage comes here | Required evidence/gate |
| --- | --- | --- | --- |
| G0 | Establish same-run halo budget and call inventory | Prevents optimizing waits caused by unrelated host physics | All-rank readiness/pack/MPI/unpack/API timeline; clean control |
| G1 | Cache/reuse exchange metadata and buffers where current setup is expensive | Makes batching stable and avoids per-step plan overhead | CPU/API setup cost is material; pointers/lifetimes audited |
| G2 | Batch GPU packing within each existing directional phase | EXCH already provides a natural flush point before MPI | Byte-identical send buffers; fewer launches; unprofiled improvement |
| G3 | Batch unpacking, or queue compatible unpack work with one explicit completion | Synchronous per-field unpack is a concrete source pattern | Dependency audit, including next-axis corner packing; final-consumer completion |
| G4 | Remove measured empty/redundant exchange work | Can reduce fixed host/MPI cost on inactive packages | Rank-consistent guards; no changed communication schedule/deadlock |
| G5 | Overlap interior computation with exchange | Higher complexity; useful only for exposed transfer and sufficient interior work | Same-run critical-path reduction, not merely shorter MPI ranges |
| G6 | Tune batch geometry or transport details | Avoid premature hardware-specific tuning | NCU identifies an actual pack/unpack resource or access bottleneck |
| G7 | Consider broader interface restructuring or a separate implementation | Only if prior stages are blocked by the abstraction itself | Concrete limitation and measured budget large enough to justify maintenance |

G2/G3 are the most direct design targets given existing launch counts. G1 should stay small if setup is already cheap. G5 should not be the starting point.

### 5.4 Where batching would connect to the current code

- Start from the GPU branches in external/RSL_LITE/f_pack.F90 and device-buffer/exchange handling in external/RSL_LITE/c_code.c.
- Preserve the existing packed layout and byte counts. The initial implementation can change how work is submitted without changing the communication payload.
- Packing can collect descriptors while the generated wrapper enumerates fields, then flush at the existing exchange boundary.
- Unpacking needs an explicit end-of-phase/consumer contract. The final per-field unpack call cannot simply be deferred forever, and inferring the end from an unstable call count is unsafe.
- If existing APIs do not expose that boundary, add a small GPU-only begin/end/finalize hook at generated halo-wrapper boundaries, with CPU no-op behavior. Alternatively, a validated cached receive plan may allow a batch at a known exchange phase. Inspect actual generated call order before selecting the implementation.
- Keep necessary Y-to-X or X-to-Y unpack-before-pack ordering for corners. Grouping every direction together is not automatically valid.
- Do not remove acc_wait before MPI unless the selected runtime/MPI integration provides an equivalent, tested readiness guarantee.
- Do not assume that nonblocking MPI progresses during GPU compute on the installed stack; measure actual overlap.

### 5.5 Nsight evidence that decides the design

| Observed timeline | Likely interpretation | Preferred next action |
| --- | --- | --- |
| Many short kernels separated by CPU launch/API gaps | Submission/runtime granularity is exposed | G2/G3 batching and fewer data-environment operations |
| Unpack blocks the host after every small field | Per-field synchronization is exposed | Batched or queued unpack with explicit phase completion |
| MPI starts late because another rank is still in host physics/UVM service | MPI wait is induced by a producer | Prioritize R01–R05 and rank imbalance before transport changes |
| Pack/unpack kernels are long and have inefficient transactions | Device packing itself is costly | Tune geometry/accesses and grouping using NCU |
| Messages are ready early but transfer remains exposed | Genuine communication opportunity | G5 overlap, then transport/topology investigation |
| GPU stays busy and communication is mostly hidden | RSL specialization has limited immediate critical-path value | Keep batching modest; prioritize measured physics/driver costs |
| Zero-payload phases still incur meaningful waits | Inactive-package dispatch costs are real | G4 with globally consistent conditions |
| New batching reduces launches but slows kernels enough to offset it | Overly irregular batch or reduced parallelism | Split batches by geometry/type; preserve enough blocks |

### 5.6 Correctness and performance acceptance for a future implementation

Before any production change is accepted:

- Compare packed buffers/unpacked fields bitwise against the existing path for supported data kinds, layouts, halo widths, and staggerings.
- Cover uneven patches, 1/2/4 ranks, ranks without a neighbor on one side, whole-direction decomposition, specified and periodic boundaries, and supported nesting/package combinations.
- Exercise directional corner propagation, repeated RK/acoustic stages, changed boundary records, and plan invalidation after pointer/geometry changes.
- Verify no device buffer is reused before outstanding MPI/stream consumers finish; check both synchronous and optimized paths.
- Compare WRF history/restart fields against the baseline using the established project correctness criteria.
- Measure interleaved unprofiled repeats on the same allocation, then inspect a short separate profile. Report launch counts, clean ms/step, total wall time, and relevant memory/CPU cost.
- Require improvement beyond repeat variation. A better kernel count, shorter isolated MPI range, or attractive occupancy number alone is not acceptance.

This describes future validation requirements; it does not request running new tests or jobs while the current profiling campaign is underway.

## 6. Explanations to exclude or down-rank

| Explanation | Why it cannot currently carry the diagnosis |
| --- | --- |
| RRTMG runtime or radiation spills | Both radiation selectors are zero in the baseline |
| Original YSU device malloc catastrophe | The scratch-pool fix is already in the measured binary; static audit found zero reachable YSU device allocations |
| Noah-MP land-solver compute | No eligible land columns execute that solver in this fixture |
| Classic Noah device allocation | Noah-MP is selected; classic Noah is inactive |
| Expensive lake or sea-ice column physics | The fixture has no lake/ice columns; mask/dispatch cost remains possible |
| WSM6 allocator call count alone | Pool reuse can make many source allocations cheap; API timing is required |
| Whole-array compiler copy clauses as measured transfer volume | Clauses are conditional on presence; actual transfers/UVM events must be observed |
| All unassigned time equals MPI | The existing section coverage does not isolate the residual |
| All non-kernel surface time equals UVM faults | It also contains CPU work, allocation/runtime work, and an enclosed halo |
| All dry-boundary remainder equals launch overhead | The parent includes RK assembly and host specification |
| Zero explicit copies means zero migration | Managed-memory migration is not established by those copy counters |
| GPU kernel time summed over four ranks equals wall time | These are rank-seconds with different timing/statistical scopes |
| More async is automatically faster | Dependencies, host managed-memory access, MPI readiness, and scratch lifetimes must be preserved |
| Generic fast-math/register caps as a first fix | No established limiting factor or correctness basis supports blanket application |
| Historical dry-LES A100/CPU comparison describes this real case | Configuration, source revision, boundary type, and hardware differ |

## 7. How to consume the running Phase 15 campaign

The campaign should remain undisturbed. When its artifacts arrive, update this inventory with measured evidence rather than treating these priorities as a preset implementation order.

1. **Reproduce the clean baseline.** Verify executable hash/source snapshot, namelist/input hashes, GPU/rank mapping, CPU placement, and timing window. The current unbuilt relaxation patch must be identified explicitly if included in any new binary.
2. **Close a same-run budget.** Use per-rank/per-step elapsed intervals and their critical dependencies. Do not force overlapping GPU, UVM, host, and MPI intervals into disjoint buckets without an attribution rule. Keep an explicit residual.
3. **Use all four ranks.** Rank-zero alone can miss boundary geometry and late neighbors. Attribute parent-minus-child residuals per rank and step before taking maxima.
4. **Separate ordinary steps from radiation steps.** For the radiation-off question, use the explicit radiation-disabled arm. Do not substitute ordinary steps immediately following radiation without checking their migration tail.
5. **Respect the 60-step window arithmetic.** If the window is steps 4–60, it contains 57 steps. With radiation at 1,9,17,25,33,41,49,57, that window has seven radiation steps and **50 ordinary steps**. “Seven plus 53 inside the window” mixes full-run and scored-window counts.
6. **Use profiling passes for attribution.** Re-measure overhead for each pass; fault collection and kernel profiling can distort sections differently. Do not uniformly rescale every interval by the whole-step slowdown.
7. **NCU follows the current warmed-kernel ranking.** Begin with YSU and any kernels newly shown to dominate exposed time. Avoid radiation-only evidence for ordinary-step conclusions.
8. **Retain CPU comparison scope.** The old section reference is 32 ranks. A new 64/128-rank budget must be measured, not extrapolated by dividing the 32-rank sections.
9. **Re-rank after attribution.** Increase priority only for time on the actual critical path. If host residency dominates, R01–R05 lead; if launch/API gaps dominate, R06/R08/R10/G2/G3 move upward; if YSU device execution dominates, R07 leads kernel work.
10. **Change one coherent cause at a time.** Future A/Bs should preserve the configuration and scientific outputs. Measure combined effects after individual attribution because page ownership and waits couple the changes.

### Decision worksheet for each result

| Field | What to record |
| --- | --- |
| Candidate ID | R01–R23, or a newly identified cause |
| Artifact provenance | PBS job, executable hash, source snapshot, namelist/input hashes |
| Scope | Rank(s), step window, radiation status, profiler pass |
| Observed time | Exposed ms/step and interval definition; uncertainty/repeat span |
| Mechanism | Kernel execution, host work, launch/API gap, migration, transfer, allocation, or dependency wait |
| Overlap/ownership | Other candidate IDs sharing the same interval or field transitions |
| Proposed change | Specific implementation boundary and preserved semantics |
| Expected value | Evidence-based range or explicitly unknown; no unsupported precision |
| Correctness gate | Relevant boundary/physics/initialization/optional paths |
| Decision | Implement, investigate further, defer, or ruled out |

## 8. Evidence index

The paths below are the source of this draft; line numbers refer to the inspected source, not generated profiler line numbers.

- [Phase 14 results](../phase14_hotspot_20260917/RESULTS.md): current clean A/B, section comparison, mapping controls, and original attribution.
- [Post-port section CSV](../phase14_hotspot_20260917/results/sections_norad_ported.csv): section values and coverage.
- [Surface diagnosis](../phase14_hotspot_20260917/SFC_DRIVER_DIAGNOSIS.md): active all-water paths, logical traffic, allocations, conditional copy clauses, and enclosed HALO_PWP.
- [Boundary correction](../phase14_hotspot_20260917/RELAX_BDY_REPORT.md): timer scope, runtime band count, unbuilt mapping change, and limited payoff estimate.
- [Post-port kernel logs](../phase14_hotspot_20260917/runs/7507028.desched1_ported_kern/rsl.error.0000): rank 0; companion files .0001–.0003 supply the other compute ranks. Aggregate values here were recounted across those files.
- [Clean GPU repeat 1](../phase14_hotspot_20260917/runs/7507028.desched1_ported_clean_1/rsl.out.0000) and [repeat 2](../phase14_hotspot_20260917/runs/7507028.desched1_ported_clean_2/rsl.out.0000): 30-step main timings.
- [CPU64 record](../phase14_hotspot_20260917/runs/7501266.desched1_cpuplace_numa64/rsl.out.0000) and [CPU128 binding failure](../phase14_hotspot_20260917/runs/7501266.desched1_cpuplace_numa128/wrf.log).
- [Static scan](../STATIC_SCAN_20260916.md): device-allocation audit and other source/binary trap classes; some pre-action-1 findings are superseded.
- [Phase 15 plan](PLAN.md): intended new measurement campaign. New outputs supersede hypotheses only with their scope/provenance retained.

The inspected PBL driver, YSU wrapper/workspace, surface driver, moist-physics utility, Noah-MP wrapper/GPU driver, and halo-pack source were byte-compared against the saved Phase 14 build copies during the preceding analysis and matched. The separate working-tree boundary edits were identified explicitly.

## 9. Isolated implementation with a rolling subagent queue

This section records the requested execution method. **The current instruction is to write the plan first.** Adding this section does not start implementation, agents, builds, tests, or scheduler jobs. Once execution is explicitly started, the coordinator follows the loop below through implementation, validation, and isolated integration without asking again for routine steps within that authorized scope. Promotion into the main source tree remains outside this plan.

### 9.0 Development and acceptance platform: Casper / V100

**User-selected platform: development, compilation, correctness testing, performance testing, and isolated integration all take place on Casper, targeting NVIDIA V100 GPUs.** This includes every cu_RSL_LITE milestone. The folder remains diagnostics/phase15_nsight_20260917; its name and filesystem location do not select the scheduler or execution host.

Derecho/A100 remains the source of the current Nsight investigation and the historical timing tables in sections 1–8. Keep that evidence separate from Casper acceptance results. A diagnosis observed on A100 can motivate a V100 experiment, but the isolated candidate must demonstrate correctness and performance on V100. Do not claim that a Casper speedup closes the historical 77.817 ms Derecho gap without a separately authorized, matched Derecho measurement.

Platform requirements:

- Freeze the Phase 15 **source** baseline, including custom physics and instrumentation, then build a new unchanged baseline for Casper/V100 before timing any candidate. Preserve the original Derecho configuration/binary hashes as evidence; do not execute or reuse its A100-only binaries, objects, or Fortran modules as the V100 baseline.
- Use the repository's [Casper/V100 build recipe](../../README.GPU.md): explicitly select WRF_GPU_ARCH=v100 and confirm emitted device code targets cc70. Pin the compiler/CUDA combination supported by the validated Casper recipe; the recorded recipe uses cuda12.9 with lineinfo and managed memory. Baseline and candidate must use identical compiler, numerical, MPI, and library settings unless the specific experiment deliberately studies one setting.
- Use the host CPU target and MPI/NetCDF/library paths appropriate to the allocated Casper node. Do not copy Derecho's CPU target or dependency paths into a Casper configure.wrf unchanged. Record both the original source provenance and the rebuilt Casper configuration.
- Submit build/run work to the **Casper scheduler**, using the project's Casper environment and V100 resource templates. Explicitly request V100 nodes; the retained template uses gpu_type=v100_8way. Confirm the actually allocated GPU model instead of allowing an A100/L40/default-GPU substitution.
- The primary four-GPU comparison uses four compute ranks, one per V100, plus the separate quilt rank. Request enough CPU/MPI slots for all five ranks. Keep each baseline/candidate comparison on matched hardware and placement, preferably interleaved on the same verified private allocation. Validate Casper binding; do not inherit a Derecho placement result without checking it.
- Produce separate Casper CPU compatibility builds when required. Any CPU-versus-GPU speed claim requires an identified Casper CPU reference and its own placement/resource provenance; the historical 64-rank Derecho CPU timing is not a matched Casper denominator.
- Verify cu_RSL_LITE against the Casper MPI/CUDA transport and V100 memory limits. Keep all implemented device paths compatible with Volta; an A100-only feature must not become a requirement of this backend.
- Use the completed Derecho trace to prioritize work while leaving Claude's campaign untouched. Use available Casper timing/tracing for candidate attribution. Hardware-counter access on Casper V100 has previously been restricted; do not assume NCU/GPU metrics are available or move development/testing to Derecho to bypass that constraint. Record unavailable measurements and use valid Casper correctness/unprofiled A/B evidence for the gates they can establish.
- Label every executable, job, profile, and result with platform/GPU/configuration provenance. Report Casper/V100 results separately from Derecho/A100 results; never pool their repeats or infer a speedup from their raw timing difference.

### 9.1 Agent model, concurrency, and ownership

**Every task subagent must use model `gpt-6-astra` with reasoning effort `high`.** This applies to baseline preparation, candidate implementation, cu_RSL_LITE work, review, build/test diagnosis, and integration. Do not silently substitute another model or reasoning level if it is unavailable; record that availability constraint.

The explicit spawn configuration is:

```json
{
  "model": "gpt-6-astra",
  "reasoning_effort": "high",
  "fork_turns": "none"
}
```

Supply a concrete task name and a self-contained task packet with each spawn. An explicit model override must not be combined with a full-history fork. The packet supplies the baseline, source evidence, dependencies, file ownership, and required outputs rather than relying on inherited conversation history.

This session has **four concurrent agent slots in total: the coordinator plus at most three subagents**. We can use more than three workers over the lifetime of the campaign by retiring/reassigning completed workers and dispatching subsequent tasks. “More agents” does not mean more simultaneous workers than the session supports.

| Concurrent worker stream | Initial responsibility | Subsequent work |
| --- | --- | --- |
| Physics | A bounded surface/PBL/microphysics candidate | Further physics candidates, review, or test diagnosis |
| Dynamics/boundaries | A bounded boundary/dycore candidate | Further dynamics candidates, review, or test diagnosis |
| cu_RSL_LITE | One bounded GPU communication milestone | Next backend milestone or cross-cutting communication investigation |

These are queue roles, not three unlimited assignments. Assign one bounded task per worker at a time. Each source/build directory has exactly one writer. Workers with overlapping source files still use different candidate trees; the coordinator resolves dependencies and integration later.

When GPU performance measurements are serialized, other workers can continue source implementation, static review, or analysis of completed artifacts in their own directories. A running PBS job is tracked separately from an agent slot; an agent need not occupy a slot merely to wait in a queue.

### 9.2 Mandatory isolation rules

The following two requirements are part of the plan:

- **A Git worktree alone is insufficient: the custom contents of phys/noahmp and phys/physics_mmm must also be captured. They are not fully represented by the root Git checkout.**
- **Writable sources, generated files, objects, and executables must be independent copies—not hard links or symlinks back to the main tree. Read-only input data can be shared.**

Agents share a filesystem. A directory name alone does not create an operating-system sandbox. Enforce ownership through explicit write allowlists, path/link checks, isolated build variables, and before/after integrity checks. Where the runner supports narrower writable roots, restrict each worker to its assigned experiment directory.

Protected locations include the main checkout's production source, its Git metadata, all existing source modifications, and the active Phase 15 campaign's build trees, scripts, binaries, logs, and results. Read them for evidence; do not edit, clean, rebuild, reset, or replace them. In particular, preserve the existing unbuilt changes in dyn_em/module_bc_em.F and share/module_bc.F.

The future experiment machinery must:

1. Resolve every writable destination to its real path and require it to be inside the assigned candidate/attempt root. Refuse paths escaping through symlinks.
2. Verify copied writable files do not share device/inode identity with protected files. Do not use hard-link clones, cp -al, or rsync --link-dest. Ordinary independent copies are the default.
3. Audit absolute symlinks and embedded build paths. Internal build links may point within the same isolated attempt; a writable target must never resolve into the main or profiling tree.
4. Set WRF_SRC_ROOT_DIR, temporary directories, configuration, include/module search paths, libraries, generated outputs, and executable destinations to the isolated tree. Avoid borrowing writable .mod/.o/archive files from another attempt.
5. Keep CPU and GPU builds separate. Never reuse incompatible Fortran module/object products between compiler configurations.
6. Share only explicitly read-only input datasets/tables. Copy namelists, runtime scripts, restart outputs, logs, profiler databases, and other mutable run files into each run directory.
7. Use repository-root sentinels and a verified current directory before any build or clean operation. Never run cleanup against a path derived from an unchecked or empty variable.
8. Do not run submodule init/update, checkout/reset/clean, patch application, or branch/index operations in the protected main checkout. Preserve custom physics files by content, not merely by a recorded submodule SHA.
9. Snapshot and hash the protected production source, including the custom physics source trees and current uncommitted differences, before future implementation begins. Recheck at implementation/review/test milestones. Git status alone is insufficient for the uninitialized submodule contents.
10. On an unexpected protected-source change or path violation, stop the responsible worker's mutations, preserve evidence, and establish ownership of the change. **Never automatically reset or restore the main tree:** another collaborator may have made legitimate changes. Do not continue a supposedly isolated write path until the cause is corrected.

These rules protect the original code by construction and detect violations; they do not replace real write-scope enforcement where available.

### 9.3 Baseline capture and directory layout

Use the **exact completed, identified source and numerical configuration behind the accepted Phase 15 baseline**, including its instrumentation and custom physics contents. Preserve the original Derecho build configuration as provenance, then produce a separately configured **Casper/V100 baseline build** from that unchanged source. Do not silently substitute the main working tree, the older Phase 14 binary, or the Derecho executable for the Casper control. Freeze a completed source snapshot; do not copy files while that tree is being rewritten by a build.

The baseline packet records:

- Root commit and any source differences from it, including which unbuilt working-tree edits are excluded.
- Byte-level manifests of all required source files, actual phys/noahmp and phys/physics_mmm contents, and associated durable patch material.
- Any additional populated dependency/submodule source needed to reproduce the baseline.
- Original Derecho compiler/configuration and executable hashes as source/profiling provenance, kept separate from the rebuilt Casper artifacts.
- Casper compiler, MPI, CUDA/runtime and library configuration, cc70 device target, host CPU target, environment, and configure.wrf hash.
- Instrumentation source, input/namelist hashes, accepted Casper/V100 baseline executable hashes, and the exact measurement window.
- Symlink inventory and which external assets are allowed read-only inputs.

Do not recursively copy the entire main repository, including its diagnostics, into its own diagnostics descendant. Stage the required source/dependency content from a manifest or a completed, audited build snapshot; omit unrelated experiments, outputs, and Git metadata. The frozen baseline is immutable after capture.

Proposed layout, all under this Phase 15 directory:

```text
experiments/
  baseline/
    source/WRFV4.8.0/           # Complete frozen source, including custom physics
    provenance/                # Commit, source/config/input manifests, exclusions
    reference/
      derecho_a100_evidence/   # Original profiling/binary provenance; read only
      casper_v100/             # Newly rebuilt control binaries and measured results
  control/
    task_ledger.json
    job_ledger.json
    integration_order.md
    campaign_status.md
  candidates/
    R03_pbl_preparation/
      TASK.md
      patches/
      manifests/
      review/
      attempts/
        a001/
          source/WRFV4.8.0/     # Frozen source for this particular attempt
          build_gpu_v100/WRFV4.8.0/  # Independent Casper/V100 GPU tree
          build_cpu_casper/WRFV4.8.0/ # Independent Casper CPU tree
          bin/
          runs/
          logs/
          results/
  cu_RSL_LITE/
    G2_batch_pack/
      TASK.md
      patches/
      attempts/...
  integration/
    i001/
      patches/
      source/WRFV4.8.0/
      build_gpu_v100/WRFV4.8.0/
      build_cpu_casper/WRFV4.8.0/
      runs/
      results/
```

This is a proposed layout, not a statement that these directories or ledgers already exist. Existing profiling directories remain read-only dependencies.

Each patch declares its precise baseline or accepted parent patch stack. Changes inside Noah-MP/physics_mmm must be present in the candidate patch packet with normal relative paths and checksums, even when the root repository would omit them from a Git diff. A fresh independently reconstructed candidate must reproduce the manifest; relying on invisible edits in a copied tree is not acceptable.

### 9.4 Task register and dependency handling

Create one ledger entry for every R01–R23 item and every cu_RSL_LITE milestone G0–G7. All entries receive an explicit disposition; not every entry necessarily produces a code patch. Some are validation controls, inactive mechanisms, overlapping causes, or conditional optimizations.

Suggested lead ownership:

| Stream | Candidate IDs | Notes |
| --- | --- | --- |
| Physics | R01, R02, R03, R05, R07, R11, R12, R13, R17, R20, R21, R22 | Narrow cross-cutting items to measured paths; surface/PBL changes often overlap |
| Dynamics/boundaries | R04, R08, R09, R10, R18, R19 | Preserve RK/acoustic dependencies and existing boundary semantics |
| cu_RSL_LITE / communication | R06, R14, R15, R16, R23 and G0–G7 | R14/R15/R16/R23 also inform other streams; one owner prevents duplicate changes |

Map related IDs to one coherent implementation where appropriate, while retaining the evidence/disposition of every contributing ID. No agent should independently implement the same mechanism under two labels.

Start with strong, concrete candidates. For weak or conditional entries, review the running campaign's completed evidence first. A finding of “not active,” “not material,” or “already fixed” needs a specific source/measurement citation and coordinator review; “not yet measured” remains an open dependency.

Each TASK.md contains the task ID, model/reasoning requirement, **Casper/V100 execution target**, source baseline and Casper control executable/configuration hashes, parent stack, protected/write-allowed paths, intended behavioral change, code evidence, numerical invariants, patch deliverables, static checks, build targets, correctness cases, performance estimand, and dependencies on other tasks or profiling artifacts.

If two patches modify the same routine, author against declared baselines in separate trees. Integrate in a dedicated tree after individual review; do not have agents resolve conflicts by editing each other's directories. A composite candidate that depends on an earlier fix names that parent and is measured against the correct control.

### 9.5 Implement first, then test each implementation batch

Organize work in small batches so failures inform later work without waiting for every speculative optimization to be coded.

**Implementation stage for a batch:**

1. Select ready, bounded tasks with adequate evidence and resolved source dependencies.
2. Spawn up to three gpt-6-astra/high workers, each with its own directory and task packet. Keep a cu_RSL_LITE milestone active alongside physics/dynamics when ready.
3. Implement the patch in the isolated development copy. Perform source/dependency review and static checks; preserve floating-point expressions and update order unless an explicitly justified restructuring requires more analysis.
4. Have a different available gpt-6-astra/high worker review the patch and its isolation/numerical invariants. Review has read access to the candidate and writes only to its review output directory.
5. Return identified defects to the owner. Mark the implementation ready only after review issues are resolved and the patch reproduces its declared source manifest.
6. Freeze the batch's reviewed patch artifacts and attempt sources before starting its build/run gates.

**Testing stage for the reviewed batch:**

1. Build on Casper in the candidate's independent CPU/GPU trees. Confirm cc70/V100 code generation, the Casper host/library configuration, the expected compilation of changed routines, and executable provenance. The unchanged Casper/V100 control must pass its baseline gates first.
2. Run targeted correctness checks and the matched WRF case. Use the project's applicable correctness criteria and relevant edge cases, including optional physics fields, masks, boundaries, and initialization paths.
3. If correctness passes, run controlled unprofiled **Casper/V100 baseline-versus-candidate** performance A/Bs. Use equivalent inputs, decomposition, mapping, output cadence, and timing windows; separate radiation-off and radiation-on results. Do not use a Derecho timing or binary as the comparison control.
4. Collect short targeted profiles only for remaining attribution questions or to verify the intended mechanism. Profiling itself is not the speedup measurement.
5. On build, correctness, or material performance failure, diagnose the cause, return the affected candidate to implementation, and freeze a new attempt before retesting. Re-run checks invalidated by the actual change; do not repeat passing unrelated checks without a reason.
6. Accept, revise, or reject the candidate with evidence. Archive every attempt and retain the exact baseline/candidate hashes.

Implementation workers may prepare the next independent batch while completed candidates wait for scheduler resources. For any one candidate, runtime validation follows a frozen reviewed implementation. **Never edit a source tree or replace an executable while a build, model run, or profile is consuming it.**

### 9.6 cu_RSL_LITE proceeds in parallel with separate gates

Assign the communication stream a dedicated isolated backend area. All its workers also use gpt-6-astra/high. Develop, compile, and validate cu_RSL_LITE on **Casper/V100**, including its Casper MPI transport behavior; use Derecho traces as diagnostic input only.

Follow G0–G7 from section 5.3, starting with current-path attribution and a bounded batched-pack implementation, followed by batched/queued unpack with explicit phase completion. G1 metadata work should be proportional to measured setup cost. G5 overlap and G7 broader restructuring remain conditional on evidence; they are not mandatory rewrites merely because a slot is free.

Keep the CPU path and existing GPU path available as comparison controls in the candidate build. Any new selector/build flag is a proposal to implement inside the isolated copy; this document does not claim such a selector already exists.

Test buffer layout and unpacked fields before full WRF performance. Preserve directional corner propagation, data kinds, halo widths, uneven patches, buffer lifetimes, and MPI/device readiness. Any generated-wrapper or build-system hooks are patched in the candidate copy only.

Coordinate shared mechanisms: a dynamics agent must not simultaneously introduce a second halo protocol or conflicting async ownership. It can continue independent boundary/physics work; integration combines validated changes later.

### 9.7 Scheduler, tests, and the completion loop

Track agent tasks and PBS jobs separately. Three available workers do not imply permission to exceed scheduler/account allocation limits or to run conflicting performance jobs on the same devices.

- Use the **Casper PBS scheduler and Casper/V100 resource/environment templates** for compute-node builds, model tests, and available profiling. Confirm V100 allocation and adequate compute-plus-quilt slots. Do not reuse the Derecho submission target or move expensive work to login nodes to bypass the queue.
- Do not alter, cancel, or compete on the same allocation/devices with Claude's active profiling campaign.
- Record each submission's script/source/executable hashes, resources, dependencies, attempt ID, and job ID. Check the job ledger and scheduler state before resubmitting so a transient tool failure cannot create duplicate jobs.
- Queue time is not a task failure. While a job waits, dispatch other independent implementation/review/analysis tasks.
- Separate performance experiments onto controlled allocations or serialize them on a verified private allocation. Correctness/build jobs may run concurrently when resources permit and they do not contaminate measurements.
- Poll at a reasonable cadence; report useful progress and actual blockers. Retry only with a diagnosed change or a justified transient failure, not an unlimited identical resubmission loop.

Task states:

```text
REGISTERED -> EVIDENCE_READY -> IMPLEMENTING -> PATCH_REVIEW
           -> IMPLEMENTATION_READY -> BUILDING -> CORRECTNESS
           -> PERFORMANCE -> ACCEPTED -> INTEGRATION -> INTEGRATED

Review/build/correctness/performance failure -> DIAGNOSE -> IMPLEMENTING
Awaiting evidence/resources -> WAITING -> prior runnable state when ready
Requires unavailable external input -> BLOCKED (unfinished, with exact dependency)
```

A task can instead terminate as REJECTED_WITH_EVIDENCE or NOT_APPLICABLE_WITH_EVIDENCE after review. A validation-only task ends VERIFIED_WITH_EVIDENCE. A conditionally applicable milestone may end NOT_APPLICABLE_WITH_EVIDENCE when its prerequisite is demonstrably absent. Merely lacking measurements, being queued, or being difficult does not justify those outcomes.

The coordinator runs this loop after execution is authorized:

```text
register all candidate, communication, baseline, review, and integration work
freeze source baseline + protected-source integrity manifests
rebuild and validate the unchanged Casper/V100 control

repeat:
    collect worker results and scheduler completions
    verify hashes, ownership, artifact completeness, and test scope
    diagnose failures and queue only justified revised attempts
    refresh evidence, dependencies, and candidate priorities

    while a subagent slot is free and an independent task is ready:
        dispatch a bounded gpt-6-astra / high task with its own write scope

    when an implementation batch has passed review:
        freeze its attempts and queue isolated build/correctness gates

    when correctness has passed and clean resources are available:
        queue controlled Casper/V100 baseline-versus-candidate comparisons

    when related candidates pass their individual gates:
        queue integration and combined validation in a new isolated tree

    update candidate/job ledgers and campaign status
    continue independent work while other tasks wait
    if all remaining work depends on unavailable external input:
        report the exact blockers and preserve pending states
        do not declare the campaign finished
until every entry has a reviewed terminal disposition,
      all accepted changes have completed integration gates,
      and every submitted job has a recorded terminal outcome
```

“Finish all jobs” means complete the evidence and disposition for every task, not force every hypothesis into production. A candidate with no reliable improvement can be rejected with a valid A/B; a required test that never ran remains unfinished.

### 9.8 Integration, completion, and source-protection exit checks

The integration worker is also gpt-6-astra/high. It applies accepted patches in an explicit dependency order to a fresh isolated integration source tree. Resolve conflicts there, rebuild affected modules **on Casper for V100**, and repeat the combined correctness/performance checks against the rebuilt Casper control. Correctness or speedups from individual patches do not establish the behavior of their combination.

If integration regresses, identify the responsible interaction using controlled patch subsets and return only the affected tasks to the fix loop. Keep previously accepted individual artifacts and their provenance intact.

Campaign completion requires:

- Every R01–R23 and G0–G7 entry has an evidence-backed reviewed disposition; no silent omissions.
- Every adopted patch passes its relevant correctness and reproducibility gates; performance claims exceed the measured repeat uncertainty and identify their scope.
- Every accepted patch is integrated successfully, or is explicitly superseded/rejected after integration evidence. A merely accepted but unintegrated patch remains open delivery work.
- Every submitted scheduler job has a recorded terminal status, output location, and interpreted outcome; queued/running jobs are not reported as finished.
- The combined candidate has a reproducible source/patch stack, Casper/V100 compiler/config/input manifests, executable hashes, final Casper correctness/performance results, and an explanation of remaining limitations. Hardware-specific results remain separate from the Derecho/A100 evidence.
- The protected main-source manifests match the approved starting state, including custom physics content and pre-existing uncommitted changes. Any legitimate collaborator changes are identified separately; they must not be overwritten to make a checksum match.
- Existing Phase 15 profiling artifacts remain intact.
- The final report names the validated isolated executable and patch packet and states exactly which candidates were adopted, rejected, inactive, or remain externally blocked.

**Delivery ends with an isolated validated implementation and its patch packet. No automatic merge, patch application, source replacement, or cleanup is performed in the main source tree.** A later explicit request is needed to promote the selected implementation there.


**Document status:** ranked static diagnosis, proposed remedies, and isolated subagent execution plan recorded. This update changes documentation only; no implementation, subagent launch, build, scheduler job, or production-source edit was performed.
