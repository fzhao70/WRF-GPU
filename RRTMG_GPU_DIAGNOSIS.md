# RRTMG GPU Residency Diagnosis and Improvement Guide

Status: source audit completed 2026-08-19. This is a diagnosis and future-work guide, not a
current performance result. Re-measure every cost before making a new performance claim.

## 1. Scope and precise status

The standard RRTMG longwave and shortwave numerical chains selected by
`ra_lw_physics=4` and `ra_sw_physics=4` are GPU-offloaded in this tree. This includes the main
LW/SW solvers, `inatm`/`inatm_sw`, the driver staging and output-scatter kernels, and the supported
McICA overlap/RNG realization kernels.

That statement does **not** mean the complete WRF radiation call is host-free or persistently
device-resident. `phys/module_radiation_driver.F` still performs host scheduling, cloud and
hydrometeor preparation, scheme dispatch, and postprocessing. The RRTMG modules also retain a few
host setup and data-handoff boundaries.

The checked `run/namelist.input` currently has both radiation schemes disabled. The exercised
Noah radiation fixture is `diagnostics/noah_port/fixtures/fix2_rad/namelist.input`, which enables
both schemes with `radt=0`. In WRF, `radt=0` means radiation every timestep; it does not mean
radiation is disabled.

### Source identity for this audit

| Item | Value |
|---|---|
| Git HEAD | `afe3c7cc4f76c54fdbeff8ba371a1a00243155d1` |
| `phys/module_radiation_driver.F` | `d60003d0213f0eb69647284f85edf24bdad396acc7c74269affbd3203aefd518` |
| `phys/module_ra_rrtmg_lw.F` | `3be41414e85f6dc560a1355170d0985852c3a603f708e2179da4de763b050f24` |
| `phys/module_ra_rrtmg_sw.F` | `dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1` |

The three audited radiation sources were clean relative to this HEAD. Other parts of the worktree
were dirty. Any edit to these files requires re-running this audit and the numerical gates.

## 2. The central distinction

The dominant RRTMG arithmetic hotspot and the reason the call is not host-free are different
problems:

- The dominant steady computation is in GPU LW/SW solver kernels.
- The call is not host-free because CPU code still touches state between device kernels.
- Under `-gpu=mem:managed`, a small CPU loop can trigger synchronization and migrate many pages.
  Its wall time can therefore be much larger than its arithmetic cost.

The present call path is approximately:

```text
CPU  radiation cadence, solar geometry, cloud/hydrometeor preparation
  -> GPU  RRTMG LW staging, McICA, inatm, solver
  -> CPU  LW result update-self and copy-out
  -> GPU  LW outer scatter
  -> CPU  SW daylight compaction and dark-column handling
  -> GPU  RRTMG SW staging, McICA, inatm, solver, scatter
  -> CPU  final WRF radiation-tendency accumulation
```

This diagram is a residency map, not a time ranking. The current source has not received a fresh
phase-attribution run after RRTMG steps 16--18.

## 3. Confidence-ranked remaining host boundaries

### 3.1 LW device-to-host-to-device result handoff -- highest-confidence target

Current source:

- `phys/module_ra_rrtmg_lw.F:13032-13036` explicitly executes `!$acc update self` for the solver
  flux and heating-rate scratch pools.
- `phys/module_ra_rrtmg_lw.F:13038-13061` copies those pools into `uflx`, `dflx`, `hr`, and related
  output arrays in a host loop.
- The outer output scatter later runs on the GPU at approximately
  `phys/module_ra_rrtmg_lw.F:15142-15211`.

The resulting path can be:

```text
GPU solver scratch -> D2H synchronization/copy -> CPU output copy -> H2D migration -> GPU scatter
```

A historical nominal `400 x 400 x 100`, four-V100 phase profile measured
`update self + host copy-out` at about
**1.0 s per radiation call**. That number predates steps 16--18 and is context, not a current
performance claim, but the exact boundary remains in the current source.

Why it exists: it was a correctness repair. The RRTMG scratch pools had separate host/device
copies, and passing non-contiguous leading-dimension slices to `intent(out)` arrays caused a
compiler copy-out temporary that did not deliver correct results in the GPU build. Passing whole
arrays plus an absolute offset fixed correctness. After the outer scatter moved to the GPU, the
host copy-out became a likely obsolete residency boundary.

Optimization hypothesis: keep the copy-out on the device, or write the final absolute-index
outputs directly from the solver/device copy kernel, then remove the unconditional `update self`.
Preserve the whole-array-plus-offset rule; do not reintroduce non-contiguous chunk slices.

### 3.2 Outer `radiation_driver` preprocessing and postprocessing -- provisional high priority

`phys/module_radiation_driver.F` contains no OpenACC regions. Relevant host work includes:

- radiation scheduling at approximately `:1091-1150`;
- solar handling beginning around `:1189`;
- hydrometeor and cloud preparation loops beginning around `:1223`;
- host `cal_cldfra1`/`cal_cldfra2` implementations at approximately `:3691-4001`;
- final three-dimensional `RTHRATEN += RTHRATENSW` accumulation at `:2708-2714`.

The scalar scheduling work is expected to be small. The cloud preparation and final tendency
loops scale as columns times vertical levels and can be real CPU work. They can also migrate
microphysics, cloud, and tendency arrays between host and GPU. Their current cost has not been
isolated.

Why they remain host: the completed work ported the RRTMG scheme modules, not the surrounding WRF
radiation driver. The driver supports many microphysics, cumulus, aerosol, chemistry, optional
argument, and diagnostic combinations. A correct port needs explicit scope and exercised guards
for every compiled path rather than a directive placed only around the default branch.

Optimization hypothesis: first port the active cloud-preparation path and the final tendency
addition as independent, controlled changes. Do not claim the entire driver is ported until all
reachable selected branches have coverage evidence.

### 3.3 SW per-call allocation and managed-memory first touch -- provisional high priority

`phys/module_ra_rrtmg_sw.F:12359-12466` allocates dozens of large staging and output arrays on
every radiation call, and `:13702-13708` deallocates them. With managed memory, new allocations
are freshly faulted/touched each call and allocation/deallocation may synchronize the device.

A historical reduction of the SW slot footprint improved the complete call by 1.29 s, but that
optimization is already present and does not quantify the current residual.

Optimization hypothesis: convert the SW staging storage into a grow-on-demand persistent pool
owned by the module or domain, initialize it outside the timed loop, and release it at shutdown.
Record capacity and peak memory; persistent pools trade time for retained memory.

### 3.4 SW daylight compaction and dark-column handling -- deliberate residual

`phys/module_ra_rrtmg_sw.F:12633-12749` scans columns on the host, selects daylit columns, assigns
compact slots through `nbatch = nbatch + 1`, and zeroes outputs for dark columns.

Why it remains host:

- slot assignment is a prefix/compaction operation, not an elementwise map;
- the dark branch includes `PRESENT`-dependent outputs and CMAQ coupling paths;
- it is only O(horizontal columns), while the radiation kernels are O(columns x levels x bands);
- porting it requires a device scan plus careful reconstruction of `ib2i`/`ib2j` ordering.

Do not port this merely to make the call diagram look device-only. First measure CPU time, migrated
bytes, and solar-geometry sensitivity. It is lower priority unless those measurements resolve a
meaningful cost.

### 3.5 McICA and option-specific host setup -- correctness-sensitive, usually lower priority

The expensive stochastic walks and stochastic-array construction run on the GPU. Host setup still
includes pressure/particle conversions, cloud clipping and seeding, cached KISS jump-table
construction, cached Mersenne-Twister prefix generation, and modes 4/5 decorrelation `alpha`.
Representative locations are:

- LW: `phys/module_ra_rrtmg_lw.F:2696`, `:2761`, `:2986-3029`;
- SW: `phys/module_ra_rrtmg_sw.F:2218`, `:2378-2419`.

Some setup is cached by geometry/seed and is not paid fully on every call. The `alpha` exponential
is intentionally evaluated on the host for bit compatibility: the V100 discriminator found
312,040 differences in 1,000,000 float32 values between host and device `EXP`, in both normal and
no-FMA builds. See `diagnostics/rrtmg_overlap_all/README.md`.

Optimization rule: retain these host computations unless a fresh profile shows they matter. If
they do matter, define the numerical acceptance policy before moving them; do not silently exchange
legacy reproducibility for speed.

### 3.6 Small host control and initialization -- normally not steady hotspots

Host-only optional-argument tests, scalar prologues, CAM gas interpolation, error formatting,
table-file reads, coefficient construction, and MPI table broadcasts are valid host work. RRTMG
table initialization is startup-only. Do not charge it to steady radiation calls or prioritize it
without evidence.

## 4. The actual compute hotspot is still on the GPU

The principal solver kernels use one gang/thread per column with `vector_length(1)`:

- LW: `phys/module_ra_rrtmg_lw.F:12924`;
- SW: `phys/module_ra_rrtmg_sw.F:10970`.

This was a correctness-first response to a Volta independent-thread-scheduling race. Wider vector
execution mixed redundant and vector-partitioned loops over shared per-column scratch and could
silently zero LW output levels. The existing form removes that race but gives up intra-column
parallelism and likely underutilizes the GPU.

Earlier g-point widening attempts are not a ready-made fix: one design materialized large
per-lane, full-depth scratch through device-heap/descriptor allocation and measured about 3.2x
slower. Any renewed solver work must change the scratch/data layout, not just increase
`vector_length`.

Treat these as two separate projects:

1. remove host/UVM residency boundaries;
2. redesign solver parallelism while preserving correctness.

Combining both in one change makes performance attribution and numerical diagnosis needlessly
ambiguous.

## 5. Evidence that is current, historical, or stale

### Current structural evidence

- The source locations above exist in the audited hashes.
- The final nominal 100 x 100 x 100, four-V100 overlap matrix clusters production configurations
  near
  2.20--2.25 s per radiation call in
  `diagnostics/rrtmg_overlap_all/perf_all14_build5571391_job5579825/config_summary.tsv`.
- That matrix does not provide current phase attribution.

### Historical measurements -- context only

- The LW inner copy-back was approximately 1.0 s/call at nominal 400 x 400 x 100 on four V100s.
- Before steps 16/17, LW and SW host driver staging were large measured buckets. Those staging and
  outer-scatter loops have since been ported and must not be reported as current host costs.
- Old solver and McICA phase times predate the final source and must not be subtracted from a new
  wall time.

### Stale statements to avoid

- Comments in the LW source that say `inatm` still runs on the host are stale; the live launch is
  on the GPU around `phys/module_ra_rrtmg_lw.F:12813`.
- Comments in the SW solver that describe driver staging/scatter as host predate step 17.
- The historical statement that only SW compaction remains on the host is incomplete: the LW
  copy-back and outer radiation driver also remain host.
- Statements that non-default overlap/RNG walks remain host were superseded by step 18. Their
  setup still contains the limited host work described above.

## 6. Required diagnosis before the next optimization

Do not infer CPU work from a blank GPU timeline alone. A gap can contain CPU arithmetic, CUDA API
synchronization, allocation, page-fault service, MPI, or scheduler delay.

### Lightweight phase build

Add opt-in, per-rank timers around:

1. complete `radiation_driver`;
2. cadence/solar/cloud preprocessing;
3. complete LW call;
4. LW staging, McICA, `inatm`, solver, `update self`, host copy-out, and outer scatter;
5. SW allocation, host compaction, staging, McICA, `inatm_sw`, solver, scatter, and deallocation;
6. final tendency accumulation;
7. an explicit residual so child sums close against their parent.

Record radiation-call ID, model step, `radt`, rank, decomposition, total/daylit/dark/cloudy column
counts, and timer resolution. Write per-rank records and derive the slowest-rank time offline; do
not insert MPI barriers or reductions into the timed path.

### Nsight Systems run

Use a separate diagnostic run with CUDA, MPI, NVTX, OS runtime, and unified-memory fault tracing.
For every boundary above, report:

- CPU duration and CUDA API synchronization duration;
- D2H/H2D bytes and UVM CPU/GPU fault counts;
- allocation/deallocation duration;
- kernel launches, device duration, and gaps;
- post-radiation non-radiation-step migration tail.

Profile every rank symmetrically and use the PBS-aware GPU-binding wrapper. Write reports to
node-local storage and copy them into an immutable job-specific result directory afterward.

### Nsight Compute run

Profile representative warm LW and SW solver launches. Retain achieved occupancy, active warps,
registers/thread, local-memory/spill traffic, branch efficiency, SM and memory throughput, and
warp-stall reasons. Never use Nsight Compute replay wall time as benchmark evidence.

### Clean performance run

Use uninstrumented, same-node interleaved reference/candidate runs. Profilers, `NV_ACC_TIME`, and
`NV_ACC_NOTIFY` are diagnostic-only. Radiation-cadence performance must use interval sums/means;
a median timestep hides sparse radiation calls.

## 7. Optimization order and landing rules

Proceed only when the previous item's measurement supports it:

1. **Remove the LW result bounce.** Device copy-out/direct output, no unconditional `update self`.
2. **Port active outer-driver 3-D loops.** Start with cloud preparation and final tendency addition.
3. **Persist SW scratch storage.** Grow-on-demand allocation outside steady calls.
4. **Re-profile.** Residency costs may recharge to the next host toucher after each removal.
5. **Port daylight compaction only if measured.** Use a stable device scan and preserve exact slot
   ordering and dark-column semantics.
6. **Move bit-sensitive McICA setup only under an explicit numerical policy.** Otherwise keep it.
7. **Redesign solver parallelism separately.** Eliminate per-lane full-depth scratch before trying
   g-point/vector widening again.

Each change gets its own source hash, correctness result, clean A/B timing, UVM attribution, and
memory measurement. Do not stack several enabling changes before timing them.

## 8. Correctness gates for every change

- Compare pinned pre-port CPU (`P`), current host path (`H`), and GPU (`G`) at the same grid,
  decomposition, fixture, and `radt`.
- Require P/H exactness and use a declared field/record-specific policy for H/G libm effects.
- Exercise clear-sky, cloudy daytime, dark/nighttime, and active LW/SW fixtures.
- Re-run all supported overlap/RNG combinations for edits touching McICA or its data layout.
- Prove radiation activity through `SWDOWN`, `GLW`, `OLR`, `RTHRATENLW`, `RTHRATENSW`, cloud
  fraction/water, and clear-sky versus all-sky contrasts.
- Check all output variables and records, metadata, finite values, masks, physical bounds, and
  repeated-run determinism.
- Keep WRF_CHEM/CMAQ, FAST RRTMG, RRTMG-K, nesting, topographic shading, and eclipse behavior
  explicitly in or out of scope. Do not imply support from a default-path result.

## 9. Exit criteria for a host-free claim

Do not call the steady radiation path host-free until a supported configuration proves all of the
following after startup:

- no CPU loop reads or writes radiation/model arrays between the first device staging kernel and
  the final device tendency update;
- no steady-call `update self`, implicit copy-back, managed-memory CPU fault, or D2H/H2D transfer
  occurs except declared output/I/O boundaries;
- scratch allocation is persistent or demonstrated not to synchronize/migrate per call;
- remaining CPU work is scalar scheduling/error control that does not touch device-resident model
  arrays;
- the claim is repeated for every option named as supported.

Until then, use this precise status line:

> The supported standard RRTMG LW/SW computational chains are GPU-offloaded, but the complete WRF
> radiation call is not host-free or persistently device-resident.
