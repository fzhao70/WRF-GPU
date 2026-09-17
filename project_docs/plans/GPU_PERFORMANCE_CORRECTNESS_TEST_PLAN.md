# GPU Performance and Correctness Test Plan

Status: planned, not yet executed. Written 2026-08-19 for the current WRF GPU tree.

This document is the controlling plan for a fresh, auditable performance and correctness
campaign. It covers the current unified-Noah GPU port and the existing RRTMG LW/SW GPU work. It
does not treat old validation packets, old executable timings, profiler timings, or the parallel
Noah-MP CPU study as evidence for the current GPU source.

The campaign is limited to **1, 2, 4, and 8 GPUs**. Nominal square grids of **100 x 100,
200 x 200, 400 x 400, and 600 x 600** are mandatory. An 800 x 800 extension is allowed only after
a recorded memory-fit preflight; failure to fit must be reported rather than hidden.

Detailed source diagnosis for the remaining RRTMG host/device boundaries is in
[`RRTMG_GPU_DIAGNOSIS.md`](RRTMG_GPU_DIAGNOSIS.md). This plan determines how those boundaries are
measured and how any future change is accepted.

---

## 1. Questions this campaign must answer

The final report must answer all of the following with fresh, hash-interlocked evidence:

1. Does the candidate GPU source preserve the declared numerical behavior of unified Noah and
   RRTMG relative to the appropriate CPU controls?
2. What are the end-to-end WRF and component-level speedups for each tested grid, GPU count, and
   decomposition?
3. Where is time spent inside the surface and radiation paths, including host work, GPU work,
   managed-memory migration, synchronization, and surrounding MPI/halo time?
4. How do unified Noah and RRTMG scale strongly from 1 to 8 GPUs, and how do they scale at roughly
   fixed work per GPU?
5. How does RRTMG cost change with `radt`, and how much of the cost persists on the ordinary steps
   after a radiation call?
6. Is the current RRTMG implementation host-free?

The answer to question 6 is already structurally **no**. The main standard RRTMG LW and SW
numerical chains are GPU-offloaded, but the surrounding radiation call still has CPU scheduling,
cloud/hydrometeor preparation, LW result handoff, SW daylight compaction, final tendency work, and
downstream host consumers. The measurements below must quantify these boundaries; they must not
rename the implementation as a full-GPU radiation driver.

---

## 2. Scope and terminology

### 2.1 Physics in scope

- **Unified Noah:** `sf_surface_physics=2`, principally
  `phys/module_sf_noahdrv.F`, `phys/module_sf_noahlsm.F`, the associated surface-driver kernels,
  and `SFCDIAGS`.
- **RRTMG:** `ra_lw_physics=4` and `ra_sw_physics=4`, including the selected driver preparation,
  LW, SW, McICA, output handling, radiation-tendency chain, and the next tendency consumer.
- **Whole WRF:** end-to-end step time, relevant MPI/halo time, load imbalance, and I/O-free
  time-to-solution around those components.

### 2.2 Physics explicitly separate

- **Noah-MP** (`sf_surface_physics=4`) currently has CPU phase instrumentation, not an OpenACC GPU
  port. Its background performance study must remain labeled `Noah-MP CPU` and must not be merged
  with unified-Noah GPU results.
- Slab LSM and other radiation or land-surface schemes can act as null/control paths, but this
  campaign makes no new speed claim for them.

### 2.3 Run-arm names

Every comparison uses explicit arm names:

| Arm | Meaning | Purpose |
|---|---|---|
| `P` | Frozen pre-port/pristine CPU implementation of the same physics | Detect changed physics or fixture behavior |
| `H` | Candidate source with the target GPU regions forced to run on the host | Isolate refactor/instrumentation drift |
| `G` | The same candidate source with the target regions enabled on the GPU | Measure and validate offload |

`P-H` is the refactor gate. `H-G` is the offload gate. A separate whole-application CPU-build
versus GPU-build result may also be reported, but it must not be substituted for either gate.

If a target cannot be forced to host without changing unrelated compiler code generation, create
a documented candidate-host build variant and record the exact flag/source difference. Never call
two materially different source trees `H` and `G` without disclosing it.

### 2.4 Result labels

- **Measured:** obtained from a clean run at the stated grid, GPU count, layout, and `radt`.
- **Projected:** calculated from measured ordinary-step, call, and tail costs. A projection is not
  a measurement even when validated at nearby anchors.
- **Diagnostic:** collected with phase timers, NVTX, compiler notification, Nsight Systems, or
  Nsight Compute. Diagnostic wall time is not a clean performance result.
- **Fallback:** unified Noah ran the host fallback on at least one rank. Fallback samples are not
  GPU-path samples and must be reported separately.
- **Unresolved:** the observed effect is no larger than run-to-run noise or violates a required
  gate. Do not convert this label into a speedup claim.

---

## 3. Admission gate: freeze a trustworthy source and executable set

No timing job may begin from the current mutable `main/wrf.exe`, and the old unified-Noah PASS
packet may not be reused. The most recent available Noah validation log ended in four gated
failures, the fixed validation directory was overwritten by a later rerun, and the live source and
binary identities have changed. The campaign therefore starts from a new immutable snapshot.

### 3.1 Freeze procedure

After all concurrent source work is settled:

1. Record the Git commit and the complete tracked/untracked worktree status.
2. Archive the tracked binary diff and every in-scope untracked source, build, fixture, and harness
   file.
3. Compute hashes for:
   - the source snapshot and binary diff;
   - `configure.wrf`, compiler version, CUDA toolkit, modules, and environment;
   - all in-scope Fortran sources and include/generated files;
   - every object/library and the final `ideal.exe`/`wrf.exe` in each arm;
   - tables, fixtures, namelists, input/restart files, and scripts.
4. Build clean `P`, `H`, and `G` executables from frozen, separate build directories.
5. Build both normal-codegen and strict variants where the numerical gate requires them. The
   strict GPU variant must disable FMA and flush-to-zero using the compiler's recorded flags.
6. Run the closure correctness gates in Section 7.
7. Publish a signed-off manifest that maps every accepted executable SHA-256 to its source,
   compiler, build flags, and passed correctness packet.

Only executables in this accepted manifest may establish clean speed or scaling. Rebuilding after
acceptance creates a new executable and requires at least the hash interlock and affected gates to
be rerun.

### 3.2 Immediate no-go conditions

Stop before clean performance work if any of these is true:

- a required source, build flag, executable, fixture, or table lacks a hash;
- `P-H` fails its declared exact gate;
- a current unified-Noah glacier or sea-ice failure remains open;
- any rank silently enters an unexpected Noah fallback path;
- radiation or surface physics is not demonstrably active;
- an executable differs from the one named by the correctness manifest;
- a campaign directory would overwrite an earlier result.

Diagnostic jobs may still be run to find the cause, but their output must be labeled failed
diagnostics and cannot support a speed claim.

---

## 4. Controlled machine and run configuration

### 4.1 Common model configuration

Unless a fixture explicitly tests another setting:

- `e_vert=100`;
- exactly four Noah soil layers;
- `isfflx=1`, so the surface flux path is exercised;
- fixed timestep for timing and `radt` work;
- `adaptive_time_step=.false.`;
- one MPI rank per GPU;
- `OMP_NUM_THREADS=1`;
- identical initial conditions, boundary data, tables, output schedule, and physics options across
  the arms of one comparison;
- no restart, history, diagnostic, or text output inside a scored interval unless it is itself the
  object being tested.

The vertical dimension is held fixed because Noah's main work is horizontal with four soil layers.
Changing `e_vert` changes the surrounding WRF and RRTMG context and is a separate experiment.

### 4.2 GPU placement

- Reserve an entire four-GPU node for 1-, 2-, and 4-GPU measurements so that unused GPUs are not
  occupied by another job.
- Use two entire four-GPU nodes for 8-GPU measurements.
- Bind with the PBS-aware rank-to-GPU wrapper (`gpu_bind_pbs.sh` or its frozen campaign copy).
  Do not use a wrapper that can map colocated jobs to the same physical GPU.
- Before each run, record rank, node, local rank, GPU index, GPU UUID, GPU model, driver/runtime,
  application clocks, power limit, temperature, utilization, memory use, and ECC state.
- Reject a run with duplicate UUID assignment, unintended sharing, severe clock throttling, ECC
  error, rank loss, or materially asymmetric placement.

V100 and A100 results are separate series. Rebuild for the architecture and do not pool or average
across GPU models.

### 4.3 Decompositions

| GPUs/ranks | Required primary layout | Orientation check | Optional stress layout |
|---:|---|---|---|
| 1 | `1 x 1` | n/a | n/a |
| 2 | `2 x 1` | `1 x 2` | n/a |
| 4 | `2 x 2` | selected `4 x 1` and `1 x 4` checks | both orientations when a boundary issue appears |
| 8 | `4 x 2` | `2 x 4` | `8 x 1` and `1 x 8` only for diagnosed orientation stress |

The two-GPU orientations and the two balanced eight-GPU orientations are required because WRF
tile geometry and boundary work can make orientation visible. Long, skinny layouts are diagnostic
and need not be included in the primary speedup curve unless they outperform or expose a defect.

### 4.4 Grid matrix

For a nominal square WRF grid `N x N`, the commonly active interior horizontal count is
`(N-1)^2`. The exact tile bounds and exercised column counts must still be recorded from each run.

| Nominal grid | Approximate active columns | 1 GPU | 2 GPUs | 4 GPUs | 8 GPUs | Status |
|---:|---:|:---:|:---:|:---:|:---:|---|
| `100 x 100` | 9,801 | required | required | required | required | mandatory |
| `200 x 200` | 39,601 | required | required | required | required | mandatory |
| `400 x 400` | 159,201 | required | required | required | required | mandatory |
| `600 x 600` | 358,801 | required if it fits | required if it fits | required | required | mandatory grid |
| `800 x 800` | 638,401 | preflight | preflight | optional | optional | memory-fit extension |

For a mandatory grid, a large case that does not fit on 1 or 2 GPUs is not a failed campaign if the
failure is cleanly demonstrated and archived. Report scaling from its smallest feasible GPU count;
do not invent a 1-GPU baseline or call that result 1-to-8-GPU speedup.

The primary performance matrix is the full cross-product of the four mandatory grids and the
feasible 1/2/4/8 primary layouts. Orientation repetitions are added as specified above.

### 4.5 Weak-scaling series

Use approximately 200 x 200 active columns per GPU, with exact work calculated from actual tile
bounds:

| GPUs | Global nominal shape | Required transpose |
|---:|---|---|
| 1 | about `200 x 200` | n/a |
| 2 | about `400 x 200` | about `200 x 400` |
| 4 | about `400 x 400` | n/a |
| 8 | about `800 x 400` | about `400 x 800` |

Weak-scaling results are separate from the square-grid strong-scaling curves.

---

## 5. Timing rules common to all components

### 5.1 Clocking and synchronization

- Use a double-precision monotonic wall clock, preferably WRF's high-resolution timing utility.
- Record durations locally on every MPI rank. Never insert a barrier or MPI reduction into the
  timed physics path.
- Derive rank maximum, median, minimum, imbalance, and distributions offline.
- Current OpenACC regions are synchronous unless explicitly marked `async`; a host bracket around
  them includes launch, data mapping or managed-memory faults, device execution, and completion.
  Call that a completion-inclusive host duration, not pure kernel time.
- Do not add `acc_wait_all` to a clean run. If future code becomes asynchronous, use CUDA events or
  NVTX/Nsight for diagnostic attribution, or create a separately labeled boundary-synchronized
  build whose overhead is measured.
- Buffer per-rank timing records and flush at the end or at sparse checkpoints. Do not print one
  line per phase per step to a shared file.

### 5.2 Timer modes and overhead arms

Instrumentation must have a compile-time guard and a runtime mode:

- macro absent: clean reference;
- macro present, runtime `off`: compiled instrumentation overhead;
- runtime `summary`: low-frequency component buckets;
- runtime `detail`: all diagnostic subphases.

Before accepting phase data, show that all timer modes preserve the model outputs required by the
corresponding arm, and report their overhead relative to macro-absent runs. Only macro-absent,
profiler-free jobs establish final speed.

### 5.3 Required record fields

Each local record must contain at least:

- snapshot, executable, fixture, namelist, and timing-schema IDs;
- run arm, repeat, MPI rank, node, GPU UUID, global step, local tile bounds, and layout;
- nominal grid and actual total/interior column counts;
- land, water, sea-ice, snow, glacier, cloudy, daylit, and eligible column counts as applicable;
- selected physics options, `radt`, timestep, radiation call index, and Noah path;
- optional-argument/path flags that change work;
- parent duration, every active child duration, and residual;
- timer resolution and invalid/overflow indicators.

For every parent phase, require `sum(children) <= parent + declared timer noise`. Large negative or
positive residuals must be diagnosed, not silently assigned to GPU compute.

### 5.4 Warmup and scoring

- Preserve and report startup separately: table upload, CUDA context creation, JIT, allocation,
  scratch first touch, and first managed-memory residency are not steady-state work.
- For per-step Noah statistics, exclude steps 1-3 from the steady score but retain them in the raw
  record.
- For radiation, discard calls 1 and 2 from the steady call statistic. Use the exact cadence
  windows in Section 9.
- Report interval sums divided by the number of steps for amortized cost. Do not use the median
  step to represent sparse radiation; it hides the calls being studied.

---

## 6. Phase hierarchy to measure

### 6.1 Whole application

Record:

1. WRF `Timing for main` as the final application metric. It is a monitor-rank wall time, not an
   MPI-rank maximum, so retain that limitation in every table.
2. Per-rank step time from campaign instrumentation.
3. The exact `surface_driver` call, excluding neighboring pre-halos and WRF-Hydro work.
4. The exact `radiation_driver` call.
5. MPI and halo buckets surrounding the calls, including the 8-GPU cross-node cost.
6. I/O and other physics separately so their variation cannot be misattributed to Noah or RRTMG.

The existing `BENCH_START/END(surf_driver_tim)` macros are not sufficient: in the current source
they are empty and their textual span includes work outside the exact call.

### 6.2 Unified-Noah hierarchy

Resolve source line numbers again in the frozen snapshot. The present-source landmarks are listed
to make the intended boundaries unambiguous.

#### L1: inside `surface_driver`

- initialization kernels for temporary surface arrays;
- host rain/irrigation preparation;
- surface-layer selection and the selected `SFCLAY` call;
- Noah-case preamble and fractional-ice preparation;
- inclusive unified-Noah `CALL lsm`;
- optional perturbation removal, with on/off flag;
- host `seaice_noah` tile scan and work;
- fractional-sea-ice blending;
- post-accumulation GPU kernels, grouped in summary mode and individual in detail mode;
- `SFCDIAGS`;
- L1 residual.

Current landmarks are approximately `module_surface_driver.F:1619-1717`, `:2100-2590`,
`:2735-3191`, with `CALL lsm` around `:2973-3061` and host `seaice_noah` around `:3073-3086`.

#### L2: inside unified-Noah `lsm`

- capability and scalar checks;
- irrigation host scan;
- glacial host scan;
- first-step path logging;
- managed scratch allocation/setup;
- inclusive main OpenACC region;
- optional `RC2/XLAI2` kernel and its presence flags;
- deallocation/error completion;
- fallback path as one separately labeled parent;
- L2 residual.

Current landmarks are approximately `module_sf_noahdrv.F:811-963`; the main region is around
`:884-942`, and the fallback begins around `:976`.

For each call, check `NOAH_PATH` on **every rank**. Eligibility is tile-local: one glacial or
nonzero-irrigation column can send an entire rank to the fallback. A run containing both device and
fallback ranks is a mixed-path run and cannot be included in the device speed distribution.

#### L3: source attribution without perturbing the production kernel

The logical sequence is `NOAH_COL` -> `SFLX` -> snow/albedo/roughness -> `PENMAN`/`CANRES` ->
`NOPAC` or `SNOPAC`, with descendants such as `EVAPO`, `SMFLX`, `SRT`, `SHFLX`, and the soil/snow
solves. Use line information and Nsight source attribution for this level. Do not split the
production kernel or insert per-column `clock64` calls merely to produce phase numbers; that can
change divergence, register pressure, and spills.

Unified Noah itself contains no MPI halo exchange. Attribute scaling loss from neighboring halos
to the surrounding WRF bucket, not to `lsm`.

### 6.3 RRTMG hierarchy

Time the full residency chain, not only the solver launches:

1. inclusive `radiation_driver`;
2. cadence/control and solar preparation;
3. cloud and hydrometeor preparation;
4. RRTMG LW inclusive:
   - outer staging;
   - McICA and `inatm`;
   - solver;
   - `update self` plus host copy-out;
   - outer output scatter;
5. RRTMG SW inclusive:
   - per-call allocation/first touch;
   - host daylit-column compaction and dark-column handling;
   - staging;
   - McICA and `inatm_sw`;
   - solver;
   - output scatter;
   - deallocation;
6. tendency-chain stages:
   - tendency initialization;
   - LW snapshot;
   - LW+SW accumulation;
   - SW diagnostic recomputation;
   - `calculate_phy_tend` radiation scaling;
   - next `phy_ra_ten`/`add_a2a` consumer;
7. radiation-driver residual.

For every step, classify it as:

- a radiation-call step;
- the first, second, or later step after a radiation call;
- an ordinary steady step.

This exposes the managed-memory tail that a single call can impose on later host consumers. Record
total, daylit, dark, cloudy, and active columns so solar geometry and cloud work are not mistaken
for GPU scaling.

The expected remaining host boundaries are a hypothesis to test, not a preassigned time budget:

- outer cloud/hydrometeor preparation;
- the LW device-to-host-to-device result handoff;
- SW host daylight compaction;
- final tendency loops;
- host `calculate_phy_tend` work and later host tendency consumption.

Historical phase values predate later RRTMG changes and may be shown only as historical context.
They may not be subtracted from a new call time or quoted as the current hotspot.

---

## 7. Correctness campaign

### 7.1 Gate order

Correctness runs before performance and follows this order:

1. close known failures on the frozen source;
2. direct-oracle tests;
3. small whole-model `P/H/G` controls;
4. physics-feature fixtures;
5. decomposition checks;
6. production-grid holdouts;
7. long-run invariants and determinism;
8. independent recomputation of the verdict.

### 7.2 Unified-Noah fixtures

The fresh suite must include:

- a small direct column oracle under normal and strict codegen;
- a no-LSM/null control and an accepted slab/control path;
- active all-land flux case;
- radiation-coupled land case;
- mixed-feature case;
- all-water masked proof;
- snow case;
- glacier case;
- sea-ice case;
- explicit `1 x 2` land case;
- a long case of approximately 600 steps.

The glacier and sea-ice cases are closure gates, not optional feature tests. Land ice must route to
the declared host fallback rather than be mislabeled `DEVICE`; both P/G sea-ice arms must finish
with valid output. Re-run the all-water proof because changes to routing can invalidate a previous
masked result.

Exercise and verify at least:

- `TSK`, `TSLB`, `SMOIS`, `SH2O`, and `SMAV`;
- `HFX`, `QFX`, `LH`, and `GRDFLX`;
- `CANWAT`, `SFROFF`, and `UDROFF`;
- `SNOWH` and `ACSNOM`;
- land/water/ice masks and unchanged masked state;
- the expected device/fallback path and optional feature flags.

### 7.3 RRTMG fixtures

Include:

- radiation-off/null control;
- clear-sky daylight control;
- cloudy daytime primary case;
- mixed day/night case;
- a hydrometeor-rich case using the production microphysics configuration;
- standard control with `cldovrlp=2`, `rrtmg_irng=0`, and `idcor=0`;
- the supported cloud-overlap/RNG/decorrelation option matrix when an affected RRTMG source is
  changed or when the final claim covers every supported mode.

The established complete overlap/RNG/decorrelation matrix contains 14 supported configurations;
the campaign may reuse its design but not stale outputs or executables.

Every active radiation fixture must prove nontrivial activity in `SWDOWN`, `GLW`, `OLR`, LW and SW
heating tendencies, cloud water/hydrometeors, and cloud fraction as applicable. The cloudy case
must differ meaningfully from the clear-sky control.

Correctness comparisons are always within the same `radt`. Different `radt` values invoke the
physics at different times and legitimately produce different model states.

### 7.4 Numerical policy

The policy is decided and frozen before the acceptance run:

- `P-H` is exact for all gated fields and records.
- Integers, categorical/static state, null controls, masked water state, deterministic repeat
  controls, and mathematically exact copy/zero/add/subtract port units are exact.
- Unified-Noah `STC`, `SMC`, `SH2O`, and `SMAV` are exact where the direct mechanism and strict
  build establish that expectation.
- Libm-sensitive Noah fluxes receive a separate calibration run. Freeze per-field/per-record
  changed-count, maximum-absolute, maximum-ULP, and distribution ceilings, then run a fresh
  acceptance set. Historical envelopes are context only.
- Strict supported RRTMG paths must satisfy their established strict reproducibility gate.
  Any normal-codegen transcendental difference is declared by field and mechanism, not hidden by
  a global tolerance.
- No post-hoc tolerance is permitted, and no single global relative-error threshold is used for
  fields that cross zero.

For every nonexact field, report changed fraction, maximum absolute difference and location,
maximum ULP and location, RMSE, bias, p99, and p99.9. Long runs also gate finiteness, physical
bounds, water/energy-budget diagnostics available to the fixture, and masked invariants.

### 7.5 Layout and scale coverage

Primary correctness verdicts compare `P/H/G` at the **same decomposition**. Cross-decomposition
differences are reported as difference-of-differences and never replace same-layout gates.

Required full or smoke coverage is:

- `100 x 100 x 100`: 1 GPU, both 2-GPU orientations, 4 GPUs, and both balanced 8-GPU
  orientations;
- `200 x 200 x 100`: primary 1/2/4/8-GPU smoke runs;
- `400 x 400 x 100`: production holdouts at 4 and 8 GPUs;
- `600 x 600 x 100`: production holdout at 8 GPUs plus every smaller count that fits;
- `800 x 800 x 100`: 8-GPU holdout only if the memory preflight passes.

Every timed matrix point also receives a cheaper point-level gate: completion, activity, finite
state, correct path on every rank, same-arm repeat determinism, and selected `H-G` endpoint fields.

### 7.6 Special RRTMG port hazards

Before any future cloud-preparation or tendency-chain edit is admitted, directly exercise:

- every optional `F_Q*`, `QI_BL`, `qs_cu`, `EFC*`, `icloud_bl`, shallow-cumulus, and forced-radiation
  guard reached by the selected configuration;
- the save/restore guards for `qs_save`, including the current `F_QI` versus `F_QS` mismatch
  identified by source audit;
- host-last and device-last managed-memory residency;
- an explicit synchronization proof if any new region uses `async`.

An unexercised optional path is not evidence of correctness.

---

## 8. Clean performance campaign

### 8.1 Repetition and ordering

For each core comparison, run two interleaved blocks in an `H G G H` order, preferably reversed or
node-rotated in the second block. This is an ABBA design that reduces drift from clocks,
temperature, filesystem state, and job placement.

Use more repeats when the speed difference is close to the repeat floor. Compute the repeat floor
from the spread of like-arm runs. If the claimed improvement is no larger than the larger arm's
repeat spread, report it as unresolved.

No clean run may set `NV_ACC_TIME`, `NVCOMPILER_ACC_NOTIFY`, profiler injection, detailed timers,
or per-step debug printing.

### 8.2 Required metrics

Report, by grid/GPU/layout/fixture:

- total scored interval and mean time per step;
- monitor-rank `Timing for main` and instrumented max-rank step time;
- exact surface-driver, unified-Noah, radiation-driver, LW, and SW contributions where available
  from the matched diagnostic arm;
- active-column throughput and per-GPU throughput;
- `H/G` speed ratio with repeat range or confidence interval;
- strong-scaling speedup and efficiency relative to the smallest feasible GPU count;
- weak-scaling efficiency;
- max/median and max/min rank imbalance;
- MPI/halo time outside Noah/RRTMG;
- peak and steady GPU memory;
- run-to-run determinism and point-level correctness status.

Do not average across grids, layouts, `radt`, fixtures, GPU architectures, or device/fallback paths.

### 8.3 Fixture policy for performance

- Use an active all-land Noah fixture for throughput and crossover curves.
- Add mixed, snow, glacier/fallback, and sea-ice fixtures to characterize divergence and load
  imbalance; never mix them into the all-land curve.
- Use cloudy daytime RRTMG as the primary radiation fixture and clear-sky as its controlled
  comparison.
- Keep the ordinary WRF configuration identical while changing only the variable named by a
  performance series.

---

## 9. RRTMG `radt` experiment

### 9.1 Fixed cadence definition

Use `dt=1 s`, `adaptive_time_step=.false.`, and `ra_call_offset=0`. For fixed timestep WRF,

```text
STEPRA = max(nint(radt * 60 / dt), 1)
```

Radiation runs at step 1 and then at `1 + STEPRA`, `1 + 2*STEPRA`, and so on. Therefore a short
120-step run cannot distinguish `radt=5`, `10`, or `30`; it contains only the startup call for
those choices.

### 9.2 Actual cadence cases

| `radt` (min) | Step interval | Total steps | Calls | Scored interval |
|---:|---:|---:|---|---|
| 0 | 1 | 12 | every step | calls 3-12, 10 calls; forced-call diagnostic |
| 1 | 60 | 480 | steps 1 through 421, 8 calls | steps 62-421, calls 3-8 |
| 10 | 600 | 1201 | steps 1, 601, 1201 | steps 602-1201, one complete steady interval ending at call 3 |
| 30 | 1800 | 3601 | steps 1, 1801, 3601 | steps 1802-3601, one complete steady interval ending at call 3 |

`radt=0` means radiation every step in this configuration; it does not disable radiation.

### 9.3 Required actual anchors

Run full clean `H/G` cadence measurements at:

| Grid | GPUs | Actual `radt` values (min) |
|---|---:|---|
| `400 x 400` | 4 | 1, 10, 30 |
| `400 x 400` | 8 | 10 |
| `600 x 600` | 8 | 10, 30 |

Run forced-call `radt=0` scaling at:

- `100 x 100` and `200 x 200` on 1, 2, 4, and 8 GPUs;
- `400 x 400` and `600 x 600` on 4 and 8 GPUs;
- `800 x 800` on feasible 4/8-GPU layouts only if the memory preflight passes.

These actual anchors are deliberately bounded: a 30-minute cadence at `dt=1 s` requires 3601
steps to obtain the third call. All other grid/GPU/`radt` combinations are projections until an
actual job is run.

### 9.4 Projection and validation

For an unmeasured cadence, estimate amortized step time as:

```text
measured late ordinary-step floor
  + measured post-radiation tail / STEPRA
  + measured steady radiation-call cost / STEPRA
```

Use the exact accounting appropriate to the measured tail rather than double-counting the call
step. Validate this model at every actual anchor. The projection must agree with the actual
interval mean within the larger repeat floor or approximately 2%, whichever acceptance rule is
frozen before the runs. If it does not, add actual cadence cases until the missing state or tail is
identified.

Report separately:

- radiation-call duration;
- immediate and delayed UVM/migration tail;
- late ordinary-step floor;
- RRTMG share of total interval time;
- Noah/surface time on radiation-call versus ordinary steps;
- projected and actual interval means, clearly labeled.

---

## 10. Profiling and residency diagnosis

Profiling is conducted only after representative clean and correctness results are frozen.

### 10.1 Lightweight phase/NVTX job

Use summary/detail timers and NVTX ranges to validate the phase hierarchy, rank imbalance, and
residual closure. NVTX ranges must not introduce synchronization. Compare macro-off,
macro-on/runtime-off, summary, and detail output and overhead.

### 10.2 Nsight Systems job

- Trace CUDA, MPI, NVTX, OS runtime, and CPU/GPU unified-memory faults.
- Profile every rank symmetrically. Rank-0-only MPI interception has previously caused collective
  mismatch and is prohibited.
- Write each rank's live report to node-local `/dev/shm`, then copy it to its unique campaign
  directory after the run.
- Attribute 64-KiB managed-memory pages to host symbols and device kernels where possible.
- Report kernel launch count/duration, CUDA API gaps, synchronization, CPU and GPU faults,
  migrated bytes/pages, and MPI outside the physics calls.

Nsight Systems wall time is diagnostic only.

### 10.3 Compiler runtime diagnostics

Run these separately:

- `NVCOMPILER_ACC_NOTIFY=1` for launch proof;
- `NVCOMPILER_ACC_NOTIFY=3` for launch plus data/transfer proof;
- `NV_ACC_TIME=1` for compiler runtime timing.

Do not combine their output with clean samples.

### 10.4 Nsight Compute job

On one representative warm rank/kernel, use launch skip/count and an exact kernel filter. Collect:

- kernel duration;
- achieved occupancy;
- registers per thread;
- local memory and spill traffic;
- branch efficiency/divergence;
- SM and memory throughput;
- warp stall reasons.

Replay changes cache and managed-memory residency. Never use Nsight Compute wall time or migration
counts as benchmark evidence.

---

## 11. Managed-memory checks

The GPU builds use managed memory. Interpret all host/device phase results with these rules:

- A host read immediately before a kernel can pull pages to the CPU; a later kernel then faults
  them back.
- A host read after a kernel can serialize the device and migrate entire 64-KiB pages even when the
  loop performs little arithmetic.
- Unified Noah's host irrigation/glacial scans, host `seaice_noah`, following post kernels, and
  per-call managed scratch allocation are explicit residency candidates.
- RRTMG cloud preparation, LW `update self` and copy-out, SW compaction, tendency accumulation,
  `calculate_phy_tend`, and the next tendency consumer form a residency chain. Moving one loop may
  only move the next fault.
- Compiler implicit mappings can include complete 3-D WRF fields. Data-clause source inspection is
  not a byte-transfer measurement.

For representative 100, 400, and 600 grids, report CPU/GPU fault counts, transferred pages/bytes,
the first host and device touch after each boundary, and the cost on the next one or more steps.

---

## 12. Future RRTMG changes: acceptance units, not baseline work

Do not modify these paths until the baseline above is frozen. Each future optimization gets its own
source hash, `P/H/G` correctness packet, clean ABBA comparison, phase trace, and rollback point.

### 12.1 Radiation-tendency chain

The useful optimization unit is the entire residency chain:

1. tendency initialization near current line 1745;
2. LW snapshot near line 2266;
3. LW+SW addition near line 2708;
4. SW diagnostic recomputation near line 2881;
5. `calculate_phy_tend` radiation scaling;
6. the next `phy_ra_ten`/`add_a2a` consumer.

The zero, copy, add, and subtract loops are pointwise and low-risk. With identical operands and the
current arithmetic flags, their elementary operations should meet an exact gate. The scaling path
can introduce multiply/FMA or ordering differences and needs its own normal and strict numerical
gate. Any asynchronous implementation must prove correct ordering before the next consumer.

Porting only the line-2708 addition is unlikely to reduce transfer: the next host loop reads the
same tendencies and can simply move the device-to-host fault downstream. Treat the chain as one
residency optimization while retaining individual timers for attribution.

### 12.2 Cloud and hydrometeor preparation

Port preparation, cloud diagnosis, and required save/restore work as one controlled active-path
unit rather than offloading isolated loops. Doing so can remove significant traffic when the input
microphysics fields are already device-resident and RRTMG consumes the prepared arrays on the GPU.

For scale context only, one single-precision `600 x 600 x 100` field is about 144 MB before halos
and allocator details. Several full-field host round trips can therefore reach order-gigabyte
traffic per radiation call. This is a hypothesis to verify with page-fault/transfer traces; do not
multiply every automatic scratch array by field size and call that measured transfer.

Cloud-fraction routines containing `EXP`, powers, `LOG10`, and `SQRT`, and vertically stateful
scans are not expected to be bit-identical merely because FMA is disabled. Their acceptance limits
must be calibrated and frozen before the final run. Optional hydrometeor and cumulus guards must be
fully exercised.

### 12.3 Priority rule

Rank future changes by measured completion-inclusive cost, migrated bytes, next-touch tail, and
implementation risk. A host loop is not automatically the dominant hotspot, and a dominant GPU
solver is not evidence that the complete call is host-free.

---

## 13. Artifact layout and audit trail

Each submission writes to a unique, never-reused directory such as:

```text
diagnostics/gpu_validation/results/<jobid>_<snapshot>/
  manifest/
  build/{P,H,G}/
  correctness/<case>/<grid>/<ngpu>_<npx>x<npy>/<P|H|G>/
  performance/<case>/<grid>/<ngpu>_<npx>x<npy>/<repeat>/<H|G>/
  radt/<case>/<grid>/<ngpu>_<npx>x<npy>/<radt>/<repeat>/<H|G>/
  profiles/<tool>/<case>/<grid>/<layout>/
  audit/
```

Never use a fixed validation directory that is removed before a rerun. Temporary directories must
be uniquely created and guarded before cleanup.

Retain at least:

- submitted and resolved job scripts;
- source/build/executable/fixture/table manifests and SHA-256 files;
- module list, compiler/CUDA versions, environment, PBS placement, and GPU telemetry;
- namelists, inputs or immutable input hashes, output hashes, and required raw outputs;
- `rsl.*`, scheduler stdout/stderr, completion markers, rank-to-GPU map, and memory records;
- raw per-rank timing streams and parser version/hash;
- comparison TSV/JSON, exercise reports, tolerance policy, and final verdict;
- Nsight/notification reports for diagnostic jobs;
- a machine-readable ledger linking every result to its accepted executable and correctness gate.

An independent audit must recompute every manifest hash, rerun the comparison/aggregation from raw
records, check for missing or duplicate expected runs, and reproduce the final GO/NO-GO decision.

---

## 14. Execution order

| Phase | Work | Exit condition |
|---:|---|---|
| 0 | Settle changes, freeze snapshot, build P/H/G, publish hashes | immutable executable manifest |
| 1 | Unified-Noah glacier/sea-ice/all-water closure and direct oracles | all current failures closed |
| 2 | Controlled small-fixture Noah and RRTMG P/H/G correctness | exact and frozen nonexact gates pass |
| 3 | Layout, scale, production holdout, and long-run correctness | all required scale gates pass |
| 4 | Clean mandatory grid x 1/2/4/8-GPU performance matrix | repeat floor and point gates resolved |
| 5 | RRTMG forced-call scaling and actual `radt` anchors | cadence accounting and projections validated |
| 6 | Lightweight timers, Nsight Systems, compiler diagnostics, NCU | phase closure and residency attribution complete |
| 7 | Independent audit and final report | audit reproduces all hashes, metrics, and verdicts |

Do not stack source optimizations during these phases. First publish the baseline. Then evaluate one
future change at a time using Section 12.

---

## 15. Final GO/NO-GO rule

A GPU performance claim is **GO** only when:

- all required runs completed with valid output;
- every source, binary, fixture, table, script, and result has a verified identity;
- current known Noah failures are closed;
- `P-H` exact gates pass;
- exact `H-G` gates have zero drift;
- every nonexact ceiling was frozen before acceptance and passes;
- physics activity, optional-path exercise, masked, finite, physical, and deterministic gates pass;
- every rank used the declared Noah and GPU path;
- clean timings use the same accepted executable hashes as correctness;
- repeat noise, layout, GPU architecture, cadence, and profiling status are disclosed;
- the independent audit reproduces the ledger and verdict.

Any missing output, stale packet, overwritten campaign, unexpected fallback, post-hoc tolerance,
hash mismatch, profiler-derived speed, or unvalidated cadence projection is **NO-GO** for the
affected claim.

The final report must publish failures and memory limits as first-class results. It must distinguish
measured speedups from projections, GPU computation from host/UVM boundaries, unified Noah from
Noah-MP, and component speed from end-to-end WRF speed.
