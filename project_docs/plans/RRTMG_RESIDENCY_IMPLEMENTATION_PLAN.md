# RRTMG GPU residency implementation plan

Date: 2026-09-05

Status: **Proposed; implementation and validation have not been run.**

This plan covers the three requested changes: remove the LW output round trip through the CPU, port the active outer radiation-driver array work, and persist SW staging/scratch allocations. It is based on the current source and retained evaluation records. Creating this document does not change Fortran, rebuild executables, or submit jobs. All execution described below is future work.

## 1. Scope, evidence, and expected benefit

| Workstream | Confirmed current behavior | Proposed change | Expected benefit, not yet measured |
|---|---|---|---|
| A: LW output transfers | The GPU solver updates twelve scratch arrays to the host; host loops copy eight outputs; existing GPU loops then scatter those outputs into WRF fields. | Copy scratch to caller outputs on the GPU and remove the twelve bulk host updates. | Less transfer/migration and host staging on radiation calls. |
| B: Outer radiation driver | Preparation and postprocessing in `module_radiation_driver.F` are host loops. Flux accumulation and CLDT diagnosis also execute between solver calls. | Offload supported-path array loops and preserve ownership across their producers and consumers. | Less host touching of GPU-produced arrays, including ordinary timesteps. |
| C: SW allocation lifetime | `RRTMG_SWRAD` allocates staging arrays on every call and releases them explicitly or implicitly on return. Lower-level solver pools are already persistent. | Reuse an exact-shape staging workspace, while refreshing all active data each call/batch. | Less allocator overhead and repeated first-touch cost; higher retained memory is the tradeoff. |

These are verified mechanisms, not measured fractions of the remaining runtime. Do not promise a percentage speedup from the old staging timings or profiler shares.

Source locations below refer to the audited snapshot; line numbers will move during implementation.

- [LW source](phys/module_ra_rrtmg_lw.F): saved pools at 12192–12247; output contract at 12555–12569; bulk updates and host copies at 13035–13058; caller output arrays at 13766–13774; chunked calls and GPU scatters at 15078–15211.
- [Outer driver](phys/module_radiation_driver.F): scheduling at 1124–1150; cloud preparation at 1189–1508; field initialization and ozone calls at 1732–1835; SW tendency addition at 2708–2714; restoration and every-call tails at 3151–3296; `calc_coszen` at 3529–3556; `cal_cldfra1` at 3776–4001; ozone helpers at 4879–5120.
- [SW source](phys/module_ra_rrtmg_sw.F): staging declarations near 12025–12068; allocations at 12362–12466; host daylight compaction at 12638–12729; whole-array solver calls at 13524–13541; deallocation at 13702–13708.
- Context: [RRTMG diagnosis](RRTMG_GPU_DIAGNOSIS.md), [current Path-A performance report](diagnostics/pathA_20260822/PHASE_C_RESULTS.md), and [universal port gate](UNIVERSAL_PORT_GATE.md).

### Initial supported configuration

Start with the retained Path-A physics: standard RRTMG LW/SW `4/4`, WSM6 `mp_physics=6`, Noah `sf_surface_physics=2`, `cu_physics=0`, `icloud=1`, and `swint_opt=0`. Its resolved configuration also has `icloud_bl=1`, `o3input=2`, and `aer_opt=0`: the BL-cloud adjustments and climatological ozone interpolation must therefore be included, not gated away to simplify the port. Use fixed vertical geometry, one domain, one tile per rank, dmpar with one MPI rank per GPU, and no OpenMP concurrency. Preserve the campaign's overlap/RNG settings for timing; test additional supported overlap/RNG combinations in the direct oracle.

The first outer-driver fast path additionally requires disabled eclipse/topographic/SW-interpolation and cumulus-aerosol extensions. Check the actual namelist and resolved configuration, including `sw_eclipse`, `solar_opt`, `slope_rad`, `topo_shading`, `icloud_cu`, and `aercu_opt`; do not infer all of these from `cu_physics=0` alone. This restriction does not disable the active ozone interpolation.

Keep existing host paths for unsupported outer-driver branches. Do not claim support for chemistry/CMAQ, RRTMG FAST/K, other cloud-fraction algorithms, alternative microphysics, nesting, or concurrent calls until they have their own ownership audit and tests. Preserve the original nonpersistent SW build as a fallback for configurations outside its initial scope.

Out of scope: changing radiation frequency, solver mathematics/precision, solver vector width or g-point parallelism, SW batching capacity, McICA random-number construction, host daylight compaction, a blanket managed-to-separate-memory conversion, Noah/NoahMP, and boundary/halo algorithm changes. Scalar scheduling, diagnostics, and required error checks may remain on the CPU. This is not a claim that all radiation becomes host-free.

## 2. Implementation sequence and controls

| Stage | Deliverable | Main source surface | Completion condition |
|---|---|---|---|
| S0 | Pinned baseline and array-ownership inventory | Evidence/build preparation only | Source, generated code, and executable identities reconciled. |
| A0 | LW partial-output contract and mapping lifetime | `module_ra_rrtmg_lw.F` | Multiple inner chunks preserve all earlier outputs. |
| A1 | Device LW output copy | `module_ra_rrtmg_lw.F` | Exact outputs; bulk output updates removed; device placement demonstrated. |
| B1 | Outer-driver postprocessing/tails | `module_radiation_driver.F` | Tendency, accumulated fluxes, and CLDT correct on radiation and intervening steps. |
| B2 | Outer-driver backup/preparation/restoration | `module_radiation_driver.F` | Matched backup/restore and scratch initialization run correctly on device. |
| B3 | Active cloud/solar/ozone helpers | `module_radiation_driver.F` and only necessary helper dependencies | Supported-path per-cell work covered; arithmetic differences resolved or explicitly assessed. |
| C | Persistent SW staging workspace | `module_ra_rrtmg_sw.F`; guarded cleanup in `main/module_wrf_top.F` | Repeated fixed-shape calls do not allocate/free staging; stale-data and cleanup checks pass. |
| D | Cumulative validation and clean timing | Existing harnesses adapted for this work | Audited result packet and scoped performance conclusion. |

Implement and validate each stage before stacking the next. A0 is an enabling correctness/interface change, not evidence for the performance effect of A1. B1–B3 are separately reviewable: completing only B1 does not complete the outer-driver port.

Use reversible, opt-in compile-time selectors during development. Suggested names are `RRTMG_LW_DEVICE_OUTPUT_COPY`, `RRTMG_OUTER_DRIVER_GPU`, and `RRTMG_SW_PERSISTENT_STAGING`; these are proposed names, not existing options. Do not expose new namelist parameters merely to conduct the experiment.

For each stage retain:

- **P:** the validated predecessor with this stage absent.
- **H:** the same restructuring/ownership changes, with only the newly moved operations on the host.
- **G:** the candidate with those operations on the device.

Existing GPU solver work stays unchanged in these arms. A whole-CPU WRF executable is not a matched control for an LW output-copy change. For C, the key comparison is per-call versus persistent lifetime with identical arithmetic and GPU placement; also test the workspace restructuring in a host isolation build. Compare final G against the pinned S0 baseline as well as each stage against its predecessor.

### S0: establish the baseline before editing

1. Preserve the dirty worktree and existing artifacts. Pin a reference commit plus a complete manifest of relevant tracked changes, untracked source dependencies, configuration, tables, and input files. A commit hash alone does not identify this working tree. Never recover the reference later from a moving `HEAD`.
2. Reconcile the executable mismatch already found in the audit:

   - Default `main/wrf.exe`, SHA-256 `c04206879c12230b8fc14d184eae7711501ca27b6c29a2db7fe9f4f78a71047b`, lacks the evaluated GPU periodic-BC implementation despite the current `.F` source containing it.
   - Evaluated Path-A `build_gpu/main/wrf.exe`, SHA-256 `44f9be8735aeda586f4e66756aef878e24dea17f9c08200b6d07319a58ef2c01`, has that implementation. Its identity is recorded in [bcport_marker.txt](diagnostics/pathA_20260822/build_gpu/bcport_marker.txt).
   - Preserve the evaluated executable as historical evidence. When implementation is authorized, build a controlled, same-source pre-change baseline in an isolated build tree, including the intended BC port. Do not silently use or overwrite the default executable.

3. Retain the existing compiler and memory policy for the normal arm: NVHPC 25.9, CUDA 12.9, V100/`cc70`, `-O2`, `-tp=skylake`, `mem:managed`, as recorded in [configure.wrf](configure.wrf). Freeze actual resolved flags, module environment, libraries, and link command; verify them rather than relying on this summary.
4. Record hashes of `.F`, preprocessed `.f90`, module dependencies, objects/archive members, `wrf.exe`, fixture `ideal.exe`, namelists, and physical input/table files. Use resolved executable targets, not only symlink names.
5. Make a compact ownership table for every affected array: allocation owner, bounds/strides, current host/device producer, next consumer, mapping lifetime, initialization, optionality, and necessary synchronization. Trace consumers through [module_first_rk_step_part1.F](dyn_em/module_first_rk_step_part1.F), which calls the driver near line 273 and supplies flux/accumulator and CLDT fields near 399–449.

Audited radiation source SHA-256 values:

```text
module_ra_rrtmg_lw.F      3be41414e85f6dc560a1355170d0985852c3a603f708e2179da4de763b050f24
module_ra_rrtmg_sw.F      dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1
module_radiation_driver.F d60003d0213f0eb69647284f85edf24bdad396acc7c74269affbd3203aefd518
```

Recompute these at implementation start. If any changed, reconcile the source before reusing the line-level plan.

## 3. A: remove LW CPU–GPU output transfers

### A0: make the partial-write and ownership contract explicit

The twelve `s_*` arrays are persistent module pools with `!$acc declare create`. The caller's eight output arrays are separate allocations/automatic storage, not aliases of those pools. Preserve the existing pool ownership; do not add a second allocation/mapping for the same pool.

`rrtmg_lw` currently receives whole output arrays as `intent(out)`, but writes only the columns starting at `icoff`. Its caller can invoke several inner chunks to fill one batch. Resolve this partial-write contract before moving copies: use `intent(inout)` where previous chunks must remain defined, or an equally explicit proven interface. Apply the repair to both matched control and candidate and validate it separately.

Give all eight caller outputs a mapping lifetime spanning every inner chunk and every downstream GPU scatter. Use the existing managed-memory behavior where applicable; if explicit mapping is required for automatic arrays, create it once around their producer/consumer lifetime, with no unnecessary copyout at region exit. Confirm actual compiler behavior instead of assuming an OpenACC clause establishes residency in every memory mode.

Preserve whole-array calls plus scalar offsets. Do not introduce leading-dimension sections such as `uflx(ic0:ic1,:)`: these can create noncontiguous temporaries. A per-chunk whole-array copyout must not overwrite columns produced by previous chunks.

### A1: replace just the copy placement

Replace the host copy loops at 13040–13058 with straightforward GPU assignment loops:

| Source layout | Destination layout | Logical loop bounds |
|---|---|---|
| `s_totuflux`, `s_totdflux`, `s_totuclfl`, `s_totdclfl`, `s_totuclnlfl`, `s_totdclnlfl` at `(k+1,iplon)` | Respectively `uflx`, `dflx`, `uflxc`, `dflxc`, `uflxcln`, `dflxcln` at `(icoff+iplon-1,k+1)` | Logical `k=0:nlayers` |
| `s_htr`, `s_htrc` at `(k+1,iplon)` | `hr`, `hrc` at `(icoff+iplon-1,k+1)` | Logical `k=0:nlayers-1` |

Use separate flux/heating loop nests if that makes bounds unambiguous. Preserve assignment precision, the existing solver, and the surface/TOA/layer-flux/heating scatter kernels at 15142–15211. No reduction, fusion, vector-width change, or asynchronous execution is needed for this stage.

Remove the unconditional `update self` at 13035–13036 only with the host copy removed from the candidate path. No host consumers were found for the other four updated pools, `s_fnet`, `s_fnetc`, `s_fnetcln`, and `s_htrcln`; the target is removal of all twelve bulk output updates, not retention of those four by default.

Keep the `ierr` reduction and existing host error/fatal handling. Keep synchronous ordering initially so a pool is not reused until its output copy has completed. Necessary scalar error synchronization is not an output-transfer regression.

### A acceptance checks

- Bitwise equality of all eight copied arrays, including clean-sky fluxes and `hrc`, in normal and no-FMA builds.
- A direct fixture with at least two inner chunks, a short final chunk, nonzero `icoff`, artificial upper LW layers, first/last valid levels, repeated calls, and sentinel-protected untouched slots. Force this in the oracle; do not change the production batch cap just to reach it.
- Clear/cloudy inputs, supported overlap/RNG modes, and optional surface/TOA/layer outputs. Check downstream tendencies and full model outputs, not only `GLW` and `OLR`.
- At least three distinct deliberate defects rejected, including a wrong offset/index constant, a skipped clean/heating branch, and an incorrect active-column mask. Additional useful defects are an off-by-one top level or premature release.
- Generated device-copy kernels and diagnostic evidence that the twelve bulk updates are gone, with no equivalent implicit whole-output copy inserted elsewhere. Exact output comparison alone does not prove this performance mechanism.

## 4. B: port the active outer radiation driver

Use a host-computed capability predicate for the supported configuration, then offload individual array loops. Keep scheduling, scheme selection, optional-argument checks, debug/error reporting, and small scalar constants on the host. Do not place one indiscriminate device region around the full multi-scheme driver.

Preserve `run_param`, `radt=0`, adaptive-step and `ra_call_offset` behavior. The initial timing fixture uses `dt=1 s`, `radt=1 min`; changing that cadence is not an optimization.

### B1: postprocessing, including intervening timesteps

1. Port the standard SW tendency addition at 2708–2714, preserving its present ordering relative to LW/SW production.
2. Port the eight LW and eight SW accumulated-flux updates at 3185–3266. Preserve each formula, its scheme/PRESENT guard, and `DTaccum=DT`. These are **every-driver-call** operations, outside the radiation scheduling condition. Do not move them inside `run_param` or gate them with `swint_opt`.
3. Port CLDT diagnosis at 3270–3296 by parallelizing columns only. Keep `cldji=1.0`, the descending sequential product `k=kte-1,kts,-1`, and the final `1.0-cldji`. Do not replace this with a parallel vertical reduction or include an extra top level.
4. Trace next consumers of `RTHRATEN`, accumulated fluxes, and `CLDT`. Preserve visibility at actual CPU/I/O boundaries. Do not introduce duplicate, stale device copies of managed WRF state or copy every result to the host immediately after each new kernel.

### B2: preparation and restoration as a matched pair

1. Port `qc_save`/`qi_save` backups at 1225–1241 together with the corresponding `qc`/`qi` restores at 3151–3169. Preserve flags and the exact scope of the saved region.
2. Port both branches of `qc_temp` initialization: copy active cloud water, or write zeros when it is absent. Port CLDFRA zero initialization at 1323–1329.
3. Port radiation-call field initialization at 1732–1773: zero `GSW`, `GLW`, `SWDOWN` and direct/diffuse fields; form `GLAT`/`GLON`; zero all five radiation tendencies and `CEMISS` through `kte+1`; preserve the optional eight layer-flux resets through `kte+2`. Keep these inside their original radiation-call guard, unlike B1's every-call tails. Preserve optional-array group presence and upper-level padding.
4. Give temporary arrays device storage covering backup through restoration and all intermediate consumers. Initialize before first device read; do not use `copyin` of undefined scratch. Preserve required values outside the active tile.
5. Leave optional cumulus, extra ice-category, and aerosol modifications on the original fallback path until explicitly supported. Never offload a restore while leaving its producing backup or intervening write on an incoherent host copy.

### B3: complete the selected cloud, solar, and ozone path

1. Port the active `icloud=1`, WSM6 branch of `cal_cldfra1`, including `cldfra1_flag`. Resolve optional logical/array presence on the host using nested checks; Fortran `.AND.` does not guarantee short-circuit evaluation. Privatize all per-cell intermediates and retain branch thresholds, formula order, and bounds. Keep the other microphysics and `icloud=2/3` paths unchanged unless separately validated.
2. Port the active `icloud_bl>0` block at 1416–1441 after `cal_cldfra1`: overwrite CLDFRA from `CLDFRA_BL` only when `itimestep /= 1`, and preserve conditional additions of `QC_BL`/`QI_BL` to `qc`/`qi`. Include these BL arrays in presence/ownership checks even with `bl_pbl_physics=0`; that setting does not remove this block. Keep this between B2's backup and restore.
3. Port the per-column loop in `calc_coszen`. Keep its scalar time/declination setup on the host and preserve the caller's `xtime+radt*0.5`, angle expressions, and clamp to `[-1,1]`.
4. Account for the disabled-eclipse branch, which still writes arrays. [module_ra_eclipse.F](phys/module_ra_eclipse.F), lines 140–145, clears the **whole** `Obscur`/`mask` arrays and sets both track scalars to `1E30`. The actual driver targets are `obscur_loc`, `mask_loc`, `elat_loc`, and `elon_loc`, not the optional public eclipse diagnostics, whose copying remains guarded by active eclipse. For the eligible no-eclipse path, reproduce the local-array assignments on the device and scalar assignments on the host, with the same full bounds. Preserve visibility for SW's retained host compaction, which reads `obscur_loc`; add a necessary narrow synchronization/refresh if the chosen mapping separates copies. Retain the original `solar_eclipse` call for fallback configurations. Do not silently reduce whole-array initialization to a tile or port active-eclipse physics in this change.
5. Port active `o3input=2`, domain-1 ozone preparation at 1815–1835 as separately validated time- and pressure-interpolation substages. Both helpers are in this same source: `ozn_time_int` at 4879–4984 and `ozn_p_int` at 4986–5120. Keep month selection and interpolation weights on the host, offload the time-interpolation array loop, and keep `ozmixt` resident into pressure interpolation. Give climatology `ozmixm` and `pin` a deliberate first-use/refresh policy and deliver `o3rad` to both GPU solvers without a host round trip. Pressure interpolation is not an independent collapsed loop: it carries `kupper`, `kkstart`, and `kount` through a vertical search and has a non-monotonic-data fatal path. Prove a column-parallel, serial-vertical restructuring in the host oracle before device placement; preserve bracket/equality, top/bottom extrapolation, vertical reversal, arithmetic order, and host-visible error semantics. Never share the original row scratch across concurrent columns/rows. If this helper remains on the host, document its synchronization explicitly and keep B3 marked partial.
6. Re-audit every array-sized loop/call actually reached by the selected configuration, including helper calls. Record the intentionally retained CPU work. Only then describe the selected outer-driver path as ported; SW's own daylight compaction and bit-sensitive host setup remain outside this workstream.

### B numerical and branch checks

Pure copies should remain exact. Arithmetic moved from CPU to GPU needs separate scrutiny: flux multiply-adds can contract differently; CLDT must preserve its product order; `cal_cldfra1` uses `EXP` and real powers; `calc_coszen` uses trigonometric functions. A no-FMA build does not guarantee identical host/device transcendental libraries.

Prefer local preservation of the existing arithmetic semantics, without changing global production compiler flags. Require exact host-restructured versus pre-port results under both codegens. Compare device results against the same inputs. If exactness fails, identify the specific operation and its effect before proposing any bound; do not silently label a bounded comparison exact or widen tolerances to pass it. If a bounded admission is necessary, use the independently frozen policy and fresh acceptance procedure referenced by the universal gate, with explicit review of the changed numerical claim.

Fixtures must cover radiation and non-radiation steps, daytime/nighttime, cloudy/clear threshold neighborhoods, first-step versus subsequent BL-cloud behavior, repeated accumulations, absent optional arguments in direct tests, unchanged hydrometeors after restoration, and untouched halos/masked cells. Ozone fixtures must include month/year wrap, exact pressure brackets, top/bottom extrapolation, and the invalid-data/error path. Guard evaluation itself must be safe for absent arguments; absent arrays must never appear in device data clauses. Unsupported configurations must exercise the preserved host fallback, not accidentally enter the fast path.

## 5. C: persist SW staging and scratch allocations

### Workspace design

Add a private, flat module-level workspace to `module_ra_rrtmg_sw`, before `CONTAINS` near 11701. Saved allocatables follow the existing lower-level pool style and avoid introducing device mapping of nested derived-type descriptors. Use distinctive workspace names and preserve existing dummy/local name resolution.

Provide `ensure_sw_staging(nslot,kts,kte)` and an idempotent `release_sw_staging()` helper. Maintain allocation status, exact shape metadata, and a busy/reentrancy check. The busy flag diagnoses accidental reentry; it is not thread synchronization. Macro-off retains the original local allocation lifetime. Enable the persistent build only for the certified single-domain, serialized configuration; validate that restriction at a caller/configuration layer before any shared workspace access. Unsupported concurrent/domain use must be rejected clearly or use the original build, not silently share one saved buffer.

Keep the existing batching calculation exactly:

```fortran
niw     = ite - its + 1
nrowmax = max(1, RRTMG_SW_COLMAX / niw)  ! existing COLMAX = 512
nslot   = niw * nrowmax
```

Do not round capacity, force `nslot=512`, change strides, or resize to `nbatch`. `nbatch` is the current active daylit-column count; allocation geometry is separate. A rank wider than 512 already follows the `nrowmax=1` case.

### Allocation and initialization inventory

Move every per-call allocatable in the current staging allocation block into the workspace, not just arrays named in the explicit deallocation block. Preserve kinds, dimension order, lower bounds, and upper-layer padding:

| Array family | Existing shape to preserve |
|---|---|
| Column maps, latitude, albedos, surface/land/snow/ice quantities | `(nslot)` |
| `plev`, `tlev`, flux and directional-flux outputs | `(nslot,kts:kte+2)` |
| Layer state, gases, cloud properties, heating rates | `(nslot,kts:kte+1)` |
| `taucld`, `ssacld`, `asmcld`, `fsfcld` | `(nbndsw,nslot,kts:kte+1)` |
| Eight McICA output arrays | `(ngptsw,kts:kte+1,nslot)` |
| `tauaer`, `ssaaer`, `asmaer` | `(nslot,kts:kte+1,nbndsw)` |
| `ecaer` | `(nslot,kts:kte+1,naerec)` |
| Pressure differences and selected cloud-water/radius intermediates | `(nslot,1:kte-kts+1)` |
| `pw1d_b`, `tw1d_b`, `o3mmr_b` | `(nslot,kts:kte+1)` |
| Remaining thirteen `_b` arrays | `(nslot,kts:kte)` |

Important correction: all **sixteen** `_b` arrays are already allocatable, not automatic-shape arrays. They are allocated at 12451–12466 but omitted from the explicit deallocation list, so local lifetime currently deallocates them on return. That is not a leak. Include all sixteen in the persistent owner and its release routine.

Before editing, expand this family table into an exact array inventory with initializer/producer, first reader, active bounds, host accesses, and release action. Preserve existing managed memory for staging; do not mechanically add `declare create` to every host-populated array. Audit the mapping mechanism for module arrays against generated code, keeping the already declare-created solver pools distinct.

### Lifetime and reuse steps

1. Replace the per-call allocation block with one lazy `ensure` call. Allocate on first use; return immediately when the exact key matches. Do not allocate inside the j-chunk loop.
2. On a supported horizontal shape change, wait for outstanding users, release the old workspace, and allocate the new **exact** shape. Prefer one bounded workspace over an unbounded cache of geometries.
3. Keep vertical geometry fixed initially. Existing `rrtmg_sw_alloc_pool` near 10272 and `spcvmc_alloc_pool` near 9461 return based on column capacity although allocations also depend on vertical extent. A staging-only vertical resize does not make the whole solver safe. Reject such reuse until a separate change coordinates all affected pools; do not advertise arbitrary geometry support. Latch the certified vertical key separately from staging-allocation metadata: `release_sw_staging()` must not erase that restriction while the lower-level pools survive. Clear it only after coordinated release/reset of all dependent pools or process reset.
4. Preserve host daylight compaction and refill `ib2i`, `ib2j`, `coszen`, scalar batch state, and all active producers each batch. If the selected mapping introduces separate device copies, explicitly refresh host-produced active data before device consumption. Retain moisture defaults, aerosol defaults, upper-layer padding, clean-atmosphere branches, and nighttime output clearing. Do not replace these with a one-time initialization or whole-capacity CPU zeroing at each call.
5. Preserve whole-array arguments to assumed-shape interfaces, with `ncol=nbatch` limiting work. Do not pass `play(1:nbatch,:)` or introduce `CONTIGUOUS`/explicit-shape reinterpretations. Leave the isolated one-column host MT oracle unchanged.
6. Remove per-return deallocation only in the persistent arm. Release host storage and any explicitly owned device mapping exactly once, after GPU completion. Add one guarded, idempotent cleanup call in [wrf_finalize](main/module_wrf_top.F) before shutdown/finalization near 2112–2127. Handle unused SW, partial allocation failure, and `no_shutdown` without relying exclusively on process exit. A reset at `rrtmg_swinit` may release old staging for reinitialization, but must not eagerly allocate for runs that never call SW or imply lower-level vertical reset support.

### C acceptance checks

- Same outputs for per-call and persistent lifetime under normal and no-FMA codegen; preserve all supported overlap/RNG behavior.
- Repeated inputs and deliberately changed inputs; large → small → zero → large `nbatch`; changing clouds/aerosols; partial final j-chunks; wholly dark calls; first-use and repeated fixed-shape calls.
- Poison inactive workspace in the oracle to catch stale reads; prove inactive capacity never contributes to reductions or outputs. Check first/last valid layers and all sixteen `_b` arrays in the ownership/bounds inventory; require consumer-output coverage where an active reader exists. `qg1d_b` is currently write-only and `rho1d_b` has no reader in the EM-core path, so do not invent consumer checks for them.
- Supported horizontal resize, explicit rejection of unsupported vertical/concurrent use, failed/partial allocation cleanup, repeated release, release before first use, and same-geometry reinitialization.
- Allocation counters in a diagnostic build: one initial workspace allocation set and **zero staging allocate/deallocate operations on later same-shape calls**. Counters must include formerly implicit `_b` deallocation.
- Retained and peak memory per rank recorded, with no growth across repeated fixed-shape calls. Persistence trades memory availability between radiation calls for reuse; it must not introduce out-of-memory failures at the validated layouts. Device resident-page counts alone are not an allocation-byte ledger.

## 6. Future correctness, build, and performance validation

No commands or jobs in this section have been executed for this plan. Reuse existing harness components; do not reconstruct the full historical campaign for every small stage.

### Correctness and controlled-build gates

Follow [UNIVERSAL_PORT_GATE.md](UNIVERSAL_PORT_GATE.md):

1. **G1 — Oracle:** pinned identical inputs, predecessor/restructured host/device arms, normal and no-FMA codegen, every owned output, and at least three distinct mutants. Include the stage-specific lifetime/index/branch fixtures above. Exactness is the default.
2. **G2 — Build:** start from a clean immutable archive, canonical module set, and frozen link command. Replace only the intended object for a single-file stage. If module-interface propagation or the C shutdown hook requires more than one object, explicitly enumerate and justify the minimal dependency closure; do not claim a single-member experiment. Preserve unrelated members/order, account for module-consistency hashes, and verify unchanged unrelated code. The link-only step must perform zero compiles and zero `ar` invocations, exactly one `ranlib`, and the canonical link command. Compile changed OpenACC sources without `-w`, require zero `NVFORTRAN-W`, inspect failures including `Error 2 (ignored)`, and retain actual generated-kernel evidence.
3. **G3 — Model:** compare every output field and record within each layout, check finite state and expected metadata, demonstrate spatially varying activity, and include a radiation-off null configuration in which the new paths cannot execute. A radiation-off namelist alone is insufficient if an unguarded new CLDT/helper kernel still runs. Include called-but-inactive/masked cases and preserve values not owned by the operation; night SW may legitimately clear its own outputs.
4. **G4 — Audit:** a separate program re-derives verdicts and artifact identities from retained evidence and rejects a deliberately corrupted input. Timing is allowed only when the executable hashes match the validated arms. Publish a compact result-reference JSON plus linked logs, not just a narrative PASS.

The retained integrated CPU/GPU all-field comparison was not a universal correctness pass. Do not use it to excuse new differences or assert all physics is exact. Same-GPU predecessor comparisons establish what these edits change; the direct host/device oracle establishes the scoped numerical claim.

### Bounded model matrix

- Start from the existing seeded `200×200×100` fixture with `dt=1 s`, `radt=1 min`, and the supported physics. Run **180 steps** with history every 60 seconds: records at 0/60/120/180 and radiation calls at steps 1/61/121. This reaches repeated scratch reuse; the existing 30-step case does not.
- Cover decompositions `1×1`, `1×2`, `2×1`, and `2×2`, comparing P/H/G **within** each layout. Do not require cross-layout bit identity, which the existing WRF baseline does not guarantee.
- Add direct or short-model fixtures for clear/cloudy, day/night, and relevant optional/masked branches; cover all overlap/RNG combinations the final claim supports. Keep rare offset/pool/threshold cases in small oracles where possible.
- After stage checks pass, compare the initial and final candidates at `400×400×100`, four GPUs, 600 steps with matching output schedules. Carry forward normal/strict evidence appropriate to each changed stage. Do not promote a cumulative binary that has only individual-stage evidence.

### Reuse existing harnesses carefully

| Existing component | Reuse and required adaptation |
|---|---|
| [run_step30.pbs](diagnostics/pathA_20260822/bcport/step30/run_step30.pbs) | Reuse `WRF_EXE`/`LABEL`/`OUT` staging and identity handling; parameterize its 30-step, one-layout assumptions for the matrix above. |
| [compare_wrfout_bitwise.py](diagnostics/pathA_20260822/bcport/step30/compare_wrfout_bitwise.py) | Reuse all-element/record comparison, including signed zeros and `Times`; add explicit finite-value and expected same-layout metadata checks because global attributes are informational. |
| [validate_run.py](diagnostics/pathA_20260822/validate_run.py) | Reuse activity/finite-state logic; adapt fixed-time, all-physics, and launch-notification assumptions for null/short/clean runs. |
| [run_perf_pathA.pbs.in](diagnostics/pathA_20260822/run_perf_pathA.pbs.in) | Reuse clean staging/binding/timing; add explicit paired executable paths and validated-hash interlock. |
| [aggregate_perf_pathA.py](diagnostics/pathA_20260822/aggregate_perf_pathA.py) | Reuse timing parsing and the scored window, not its old fixed nine-configuration campaign assumptions or stale aggregate. |
| [gpu_bind_pbs.sh](diagnostics/gpu_validation/gpu_bind_pbs.sh) | Use PBS-aware assignment and distinct GPU UUID verification; do not substitute a modulo-based binding wrapper. |

[shorthorizon/growth.py](diagnostics/pathA_20260822/shorthorizon/growth.py) is diagnostic only: it skips missing fields/times and therefore is not an acceptance comparator.

### Performance measurement and mechanism checks

For each accepted stage, time predecessor/candidate as **A B B A, twice**, in the same allocation with fresh processes and identical inputs, rank placement, output schedule, and compiler policy. Record node, GPU UUIDs, clock/power state, and distinct co-tenant PBS job IDs. Do not attribute a node-specific slow run to the radiation change.

For the final `400×400×100`, four-GPU comparison, retain the Path-A primary metric: sum of rank-0 `Timing for main` over **steps 4–599** (596 steps), with exactly 600 sequential timestamps required. This window includes the nine steady radiation calls at 61/121/…/541; it excludes startup steps 1–3 and final history-I/O step 600.

Report every run, paired differences/ratios, per-arm medians, floor–max ranges, and repeat spans. Also report ordinary-step median, the sum of radiation-containing timestep times, and total application time. A radiation-containing timestep is not a radiation-kernel timer. Ordinary-step median alone would miss A and much of C.

Use a separate short diagnostic build/run to inspect LW transfers, managed-memory migrations/page faults where available, host/device loop placement, SW allocation counts, and first-versus-later-call behavior. Scored runs must disable profilers, launch notifications, diagnostic counters/timers, and other instrumentation. Hardware-counter access is not required to complete these residency changes.

Correctness admission and performance measurement are separate. A measured regression outside repeat variation requires investigation before default enablement. An effect within repeat variation is **below the repeat floor**, not a speedup or regression; retain it only with an explicit enabling/maintenance rationale, not a performance claim. No fixed speedup target is justified by the current static evidence.

Optional scope extensions after the primary result: `200×200×100` on one GPU to examine small-batch sensitivity, and `400×400×100` on eight GPUs if making a scaling claim. Do not require the entire historical nine-configuration matrix to finish this focused task.

## 7. Completion and handoff checklist

- [ ] S0 baseline reconciled and frozen without disturbing existing user artifacts.
- [ ] LW partial-output contract and caller-output lifetime validated independently.
- [ ] All twelve LW bulk output updates removed from the candidate; eight output copies run on device and remain exact.
- [ ] Outer-driver tendency, accumulators, and CLDT ported with their original cadence and bounds.
- [ ] Backup, field initialization, restoration, active cloud/BL-cloud logic, solar geometry, disabled-eclipse initialization, and ozone interpolation covered for the declared configuration.
- [ ] Unsupported outer-driver paths preserved; persistent-workspace limitations enforced explicitly.
- [ ] All SW staging allocatables, including sixteen `_b` arrays, persist correctly with complete initialization and release ownership.
- [ ] First-use, repeated-use, partial-batch, inactive, resize/rejection, and cleanup tests pass.
- [ ] Generated code and controlled-build dependency closure verified; no hidden warnings or stale executable.
- [ ] Normal/strict oracle, mutants, all-field model, null/activity/mask, decomposition, and independent audit evidence retained.
- [ ] Final cumulative executable validated; paired clean timing and memory impact reported without unsupported attribution.
- [ ] Publish changed-file hashes, supported configuration, remaining host work, limitations, performance conclusion, and opt-in/fallback instructions in the result packet and this document.

None of these boxes is checked by writing this plan. Implementation should begin with S0, then A0/A1; B and C follow only after their predecessor evidence is preserved.
