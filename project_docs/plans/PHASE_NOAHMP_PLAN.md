# PHASE LSM / C — porting Noah-MP (`sf_surface_physics = 4`) to the GPU

Written 2026-08-17 and revised through 2026-08-20 after standalone implementation and device
compile probes.  Companion to
`PHASE_LSM_PLAN.md` (slab and Noah), `NOAH_PORT_RESULTS.md` (what Noah actually cost), and
`UNIVERSAL_PORT_GATE.md` (the acceptance procedure, unchanged).

> **STATUS 2026-08-20:** the baseline infrastructure and safe standalone preparation through S4c
> are complete.  Full macro-off/profile builds, the strict 100x100x100 smoke, and the
> repeated/interleaved 400x400x100 target campaign passed (PBS jobs 5648097, 5648129, and
> 5649134).  All 16 target outputs were bit-identical; Noah-MP measured 90.85% of the target WRF
> step, while both profiler effects were below the repeat floor.  This passes the **performance**
> go criterion.  No Noah-MP production GPU directive has been added.  Isolated preparation job
> 5650780 passes the S2 descriptor/fixed-type controls and the S3 representation screen; it selects
> managed `NoahmpIO`, a separate fixed GPU column type, and persistent-global per-column storage.
> S4a passes 79 truth cases and 51 Fortran mutations.  S4b generates a host-exact
> 73-procedure/79-module column closure.  S4c now specializes all ten HRLDAS transfers, freezes 448
> active occurrences into 348 exact IO fields (including 109 immutable parameters) and 318
> column paths, and reduces the closure to 72 procedures/78 modules.  Its fail-closed audit, generated
> poison/mutation tests, GNU/OpenMP/NVHPC exactness, and replay gates pass with production dispatch
> off.  Deterministic replay, a fixed boundary ABI, V100 ABI job 5651551, post-S4c inventory, and a
> post-S4c real-closure compile probe are complete.  That probe still finds six C1/C3 blockers, so
> no physics kernel was linked or run.  Durable records are
> `diagnostics/noahmp_baseline/RESULTS_2026-08-19.md` and
> `diagnostics/noahmp_standalone/RESULTS_2026-08-20.md`.
> Section 4.1 ranks the independently gateable changes from safest to riskiest; that risk order is
> intentionally different from their dependency-constrained implementation order.

---

## 0. The one-paragraph verdict

Noah-MP is **not** "Noah, but bigger".  Noah was one subroutine tree over a flat argument list
and it took a week.  Noah-MP is a refactored derived-type model: the column state is one local
`type(noahmp_type)` with **160 allocatable array components**.  The type is declared outside
the column loops, so its guarded component allocations occur on the **first eligible land
column of each `NoahmpDriverMain` invocation**, not once per column; the object is then reused
and finalized on return.  The full tree has about 159 routine-local allocatables, while the
post-S4c column closure contains 67 local allocatable declarations across 72 procedures and 78
compile modules.  Measurements show that the column driver is 83.74% of the target WRF step and
Noah-MP as a whole is 90.85%, so the port is performance-justified.  It is still primarily a
type/lifetime job.  S2/S3a establish the data/storage architecture; S4b supplies the exact
host-run structural fallback; and S4c freezes the transfer contract.  **Semantic conversion now
starts with independently gated C1--C4; device execution then requires C5 and S3b on the linked
real closure.**

### 0.1 Corrections through the 2026-08-20 standalone audit

- Type-component allocation is first-land-column/per-driver-call; routine-local workspace can
  still allocate per reached call/column.  No module-scope allocatable working arrays were found.
- The full driver static closure is about 146 routines, not 134.
- `694 write` is a whole-source grep dominated by host-only SNICAR initialization; the default
  timestep closure is roughly 130 `write`, 9 `print`, and 20 `stop` sites before S4 pruning; the
  post-S4c specialized column closure has 57 combined executable I/O/stop sites.
- `NoahmpIOdom` is saved static state with 467 domain and 139 table allocations.  Handwritten
  deep copy is rejected as the baseline design.
- The default `opt_alb = 2` fixture does not require SNICAR NetCDF input.
- L0-C, observation invariance, stage timing, and the patch carrier now precede every semantic
  type conversion or device directive.
- The five configuration-component allocations are in `ConfigVarInTransferMod.F90`, not
  `ConfigVarInitMod.F90`; the other 155 type-component allocation sites are in the energy,
  water, and biochemistry initializers.  C1's file and rebuild closure is corrected below.
- Noah-MP's parameter arrays are not free module arrays like unified Noah's tables.  They are
  139 allocatable components of the saved `NoahmpIOdom(5)` object, with scalar table fields
  beside them.  S4b's broad closure referenced 280 parameter/table fields; S4c freezes 109 exact
  immutable fields.  C4 therefore cannot copy Noah's `declare create` recipe without creating
  and checksumming an explicit typed device parameter image or proving nested managed access.
- A maximum-sized array is not automatically semantically equivalent to today's exactly-sized
  allocation.  The post-S4c closure still has 160 whole-component section sites, while the exact
  boundary ledger contains 318 column paths.  C1/C2 require active extents and poisoned inactive
  tails; the S4c generator already exercises seven fields with inactive tails at the boundary.
- S2/S3 show that the shared host type cannot simply retain excluded allocatable components in a
  local device object; C1 therefore uses a separate fixed representation.  A blanket rewrite that
  breaks the unchanged SNICAR/crop/glacier host fallback is prohibited.
- The static-audit module parser originally omitted whitespace in ordinary `use ModuleName`
  statements.  Its negative and specialized controls now count complete module closures: 109
  modules for the raw tree, 61/79 modules for the S4b roots, and 61/78 after S4c.
- S4b alone did not prune unsupported HRLDAS transfer branches and exposed 664 `NoahmpIO` and
  280 parameter references.  S4c now specializes all ten transfers and freezes 448 occurrences,
  348 exact boundary IO fields (including 109 immutable parameters) and 318 column paths with a
  fail-closed auditor and five negative controls.

---

## 1. What the reconnaissance found — facts, with evidence

### 1.1 There is no `phys/module_sf_noahmpdrv.F` any more

WRF 4.8 calls the refactored NCAR Noah-MP v5 exclusively, as a **submodule**:

| item | evidence |
|---|---|
| call site | `phys/module_surface_driver.F:3236` `CASE (NOAHMPSCHEME)` → `:3325` `CALL NoahmpWRFmain(NoahmpIOdom(inest), …)` |
| driver | `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90` → `NoahmpDriverMainMod.F90`; currently 977 and 327 lines including the opt-in profiler |
| column model | `phys/noahmp/src/` — 135 `.F90`, 25 257 lines total including the opt-in core profiler |
| build | `phys/Makefile:262` `NOAHMP_MODULES`; compiled by `configure.wrf:412` `.F90.o`, i.e. with the **same** `FCFLAGS` (`-O2 -acc=gpu -gpu=…,mem:managed`) as everything else |

### 1.2 `phys/noahmp` is a submodule, and it is not even a git checkout here

`.gitmodules` records `phys/noahmp → github.com/NCAR/noahmp`, gitlink
`5da0b241e48ecfd9a2a1bd667ed554765856d589`, but `phys/noahmp/.git` **does not exist** — the
directory is populated without being a repository, and `git status` reports nothing for it.

**Consequence, and it is the single most dangerous logistical fact in this document:** every
edit this port makes is invisible to the parent repo *and* has no submodule repo to be
committed into.  This is the `physics_mmm` trap (`PHASE_LSM_PLAN.md` §5 rule 5) in a worse
form.  The port must carry its Noah-MP changes as a **root-level patch file with a pinned
pre-patch SHA-256 manifest of every file it touches**, applied and verified by the build
script, or the work will be silently lost the first time anyone re-syncs the submodule.
Noah needed no such thing (`NOAH_PORT_RESULTS.md` §0: "`phys/physics_mmm` is untouched").

### 1.3 The column loop — the thing to parallelise

`NoahmpDriverMainMod.F90:159–307`: `JLOOP`/`ILOOP` over the tile.  Per column it calls, in
order, five `…VarInitDefault` + five `…VarInTransfer` routines, then `NoahmpMain` (or
`NoahmpMainGlacier` for `VegType == IndexIcePoint`), then five `…VarOutTransfer`.  Sea-ice
(`XICE >= XICE_THRESHOLD`) and open-water columns `cycle`.

Structurally this is the same shape as Noah's `ILOOP` and wants the same treatment — one
`parallel loop gang vector collapse(2)` calling a `NOAHMP_COL` `routine seq`.  What is
different is everything inside.

### 1.4 The blocker: 160 allocatable type components, allocated once per driver call

`src/NoahmpVarType.F90` — `noahmp_type` = `forcing` + `config` + `energy` + `water` + `biochem`.

| sub-type | declarations | allocatable components |
|---|---|---|
| `ConfigVarType.F90` | 88 | 5 |
| `EnergyVarType.F90` | 304 | 84 |
| `WaterVarType.F90` | 256 | 59 |
| `BiochemVarType.F90` | 136 | 12 |
| `ForcingVarType.F90` | 27 | 0 |
| **total** | **811** | **160** |

The component split is exactly 84 energy + 59 water + 12 biochemistry + 5 configuration.
Allocation shapes, from `ConfigVarInTransferMod.F90` (the five configuration arrays) and
`EnergyVarInitMod.F90`, `WaterVarInitMod.F90`, and `BiochemVarInitMod.F90` (the other 155
`allocate` sites, counted; the configuration and forcing initializers allocate none):

```
 34  (-NumSnowLayerMax+1:0)            NSNOW = 3
 31  (1:NumSwRadBand)                  NUMRAD = 2
 29  (1:NumSnicarRadBand)              5 or 480          <-- SNICAR only
 27  (1:NumSoilLayer)                  NSOIL = 4
 12  (1:NumCropGrowStage)              8
  7  (-NumSnowLayerMax+1:NumSoilLayer) 3+4 = 7
  6  (1:NumRadiusSnwMieSnicar,1:NumSnicarRadBand)   1471 x 480   <-- SNICAR only
  3  (NumDensity/TempGrad/Temp SnwAgeSnicar)  8 x 31 x 11        <-- SNICAR only
  2  (-NumSnowLayerMax+1:1,1:NumSwRadBand)
  2  (1:12)   1 (-NumSnowLayerMax+1:1)   1 (1:2)
```

Dimension values: `drivers/wrf/ConfigVarInTransferMod.F90:82,84,87` and `:114–118`;
`drivers/wrf/NoahmpIOVarType.F90:392–396` (`idx_Mie_snw_mx = 1471`, `idx_T_max = 11`,
`idx_Tgrd_max = 31`, `idx_rhos_max = 8`); `NoahmpIOVarInitMod.F90:326,328`
(`snicar_numrad_snw = 5` or `480`).

Three facts follow.

1. **Inside an `acc routine seq` an allocatable component cannot be allocated at all.**  This
   is strictly worse than Noah's twelve run-time-sized locals, which at least *compiled* (into
   per-thread device-heap mallocs).  Every component reached by the device column therefore
   needs a fixed-size or otherwise device-legal representation.  It does **not** follow that the
   shared upstream host type may blindly lose all 160 allocatable components: excluded SNICAR,
   crop, and glacier configurations must still run through the unchanged host fallback.  Job
   5650780 resolves the architecture choice: the mixed local type is compiler-illegal, while a
   separate fixed type passes, so C1 must not rewrite the shared host type.  The host cost is not
   160 allocations times every land
   column: `noahmp` is declared before `JLOOP`/`ILOOP`, the initializers guard with
   `.not. allocated`, and the same object is reused.  Allocation cost is paid on the first
   eligible land column of each driver invocation.
2. **The six `SsAlbSnwRadDir`-class components are Mie lookup tables held per column**
   (`EnergyVarInitMod.F90:419–429`, `1471 x 480` reals each ≈ 2.8 MB, six of them ≈ 17 MB
   **per column**).  They are `%param`, i.e. read-only table data that has no business being
   per-column at all.  Fixed-sizing them is impossible; they must move outside the per-column
   device state into an explicit immutable parameter image, or SNICAR must be excluded from the
   device capability envelope.  The unchanged host fallback retains them.
3. **The host still pays managed-allocation setup, but once per driver call.**
   `-gpu=…,mem:managed` can make those first-column allocations expensive, followed by
   finalization/deallocation on driver return.  The new detail profiler samples the first two
   adjacent land columns per rank: sample 1 includes first-use component allocation; sample 2
   approximates steady state.  This is an attribution aid, not a substitute for a dedicated
   allocation trace if the difference is material.

There is a second correctness constraint on fixed sizing.  An allocated `(:)` currently has the
exact active lower and upper bounds; a maximum-sized fixed array has inactive tails.  The audit
now manifests 160 whole-component initializer sections, one for every allocatable component,
plus whole-array `sum`, `any`, and `maxval` uses.  Each site must be classified as safe-full,
rewritten to an active section, or structurally excluded.  A mutant that fills every inactive
element with a large finite poison must leave every supported output unchanged; NaN poison is a
second diagnostic but cannot be the only one because masked or unordered operations can hide it.

The earlier bookkeeping estimate for a default-tuple fixed column, **excluding** SNICAR table
storage, was about **7.6 KB per column** in single precision.  S3's descriptor-free capacity
envelope is 2,884 bytes, but it is not yet the semantic C1 map.  Both are far below the 512
KB/thread ceiling that killed one-thread-per-column for RRTMG; the earlier estimate was roughly
100 times a Noah column.  C1 must measure the final semantic representation and S3b must report
the linked kernel's registers, stack, spills, local memory, and occupancy.

### 1.5 Local allocatables — full tree versus exact specialized closure

25 compute modules declare routine-local `allocatable` arrays and allocate them behind
`if (.not. allocated(X)) allocate(X(-NumSnowLayerMax+1:NumSoilLayer))`, then `deallocate` at
the end — e.g. `src/SoilSnowTemperatureSolverMod.F90:35–36,48–49,77–78`.  The audit found 159
local workspace declarations outside the `*VarType`/`*VarInit` files, plus 24 allocatable dummy
declarations, for 183 allocatable declarations in those 25 modules.  The earlier inference that the
`.not. allocated` idiom implied module-scope working arrays was wrong: the audited working
allocatables are routine-local.  They are still per-call/per-column device-allocation blockers,
but not module-scope cross-column races.

The post-S4c 78-module column closure reduces the device-relevant count from S4b's 70 to 67
local allocatable declarations.  C2 is generated from the post-S4c manifest, not a full-tree grep.

Some are **allocatable dummy arguments** (`SoilSnowTemperatureSolverMod.F90:28–31`,
`intent(inout)`), which forces the caller's variable to be allocatable too — so these convert
in caller/callee pairs, not one at a time.

### 1.6 I/O and aborts in the device tree

| construct | count | note |
|---|---|---|
| `write(...)` in the whole source tree | 694 | not the number that must be converted for the default timestep path |
| raw default timestep closure | about 130 `write`, 9 `print`, 20 `stop` | pre-specialization static audit |
| exact post-S4c column closure | 57 combined executable I/O/stop sites | generated manifest; C3 source of truth |
| dominant whole-tree outlier | about 570 sites in `SnowInputSnicar` | host-only SNICAR table initialization, not reached by `opt_alb = 2` timestep physics |
| `recursive`, `goto` | 0 | good |

Same remedy as Noah: an `IERR` bitmask `IOR`-reduced across the tile, raised on the host
(`NOAH_RAISE_IERR`).  Scope this conversion from the **device timestep closure**, not a grep of
all 135 sources.  Host initialization I/O remains host code; unsupported static branches must
still be removed from the device closure rather than merely skipped at runtime.

### 1.7 Shared-scalar races

`NoahmpIO%J`, `NoahmpIO%I`, and `NoahmpIO%ICE` are written **per column**
(`NoahmpDriverMainMod.F90:161,186,191`).  In a per-column kernel every gang races on them.
`CALCULATE_SOIL`, `SOIL_UPDATE_STEPS`, `YEARLEN` are loop-invariant and safe.  This is exactly
Noah's `iloc`/`jloc` finding, and the audit must be repeated over the whole `NoahmpIO` type,
not just the driver.

### 1.8 `NoahmpIO` itself

`NoahmpIOdom(inest)` is one element of the saved static `NoahmpIOdom(5)` array.  Its type has
607 allocatable component declarations; WRF initializes **467 domain/state arrays plus 139
table arrays** (the remaining WRF-unused declaration is `soil_thick_input`).  The transfer
routines read and write it element-wise (`NoahmpIO%SMOIS(I,K,J)` etc.).

S2 resolves compiler feasibility; S4c resolves the supported host transfer boundary but not the
final device representation:

- **(a) managed nested access is compiler-viable.**  Job 5650780 compiles and runs representative
  domain and table components in both mutation directions from an `acc routine seq`.
- **(b) generated host pack/unpack remains the containment design.**  S4c supplies an auditable
  exact boundary—348 IO fields including 109 immutable parameters, plus 318 column paths—instead
  of a handwritten copy of S4b's broad 664/280 reference set.  C1/C4 can now gate managed access
  against a generated fixed/flat fallback field by field.

Manual deep copy is no longer a credible baseline option: 606 allocated components is too
large and too fragile to maintain field-by-field.  It can be revisited only if a generated,
audited deep-copy mechanism exists.

`LandUseDataName` is normalized to the validated USGS enum and its string dispatch is
structurally specialized in the shadow tree.  Explicit `I/J` column values remove the identified
saved-index mutation from the standalone column path.

The highest remaining uncertainty is mapping the exact S4c contract into the separate fixed C1
column and typed C4 payload without semantic or active-extent drift.  The generated ledgers,
negative controls, and host oracle now make those conversions independently gateable.

### 1.9 L0-C fixture and profiler infrastructure

`NoahmpInitMainMod.F90` derives the Noah-MP prognostic state (`TVXY`, `ISNOWXY`, `ZSNSOXY`,
snow layers, …) from `TSK`/`SNOW`/`SMOIS`/`TSLB` at init (`:138–140` and around), and
`NoahmpWRFinit` is called from `phys/module_physics_init.F:3577,3582`.  So L0-B's ideal-case land
state — already written, formerly **guarded on `sf_surface_physics == 2`** — is most of what
Noah-MP needs.  L0-C now extends the same statements to `== 4`; the `== 2` execution path is
unchanged.  `diagnostics/noahmp_baseline/fixtures/em_les` pins four soil layers, the complete
current 40-field `&noah_mp` option tuple, USGS land state, and `opt_alb = 2`.  A preflight
validator requires that tuple to remain key-for-key and value-for-value identical to the
Registry defaults and checks the seven LES physics pins before either PBS job.  The required
tables are
`NoahmpTable.TBL`, `VEGPARM.TBL`, `SOILPARM.TBL`, `GENPARM.TBL`, and `LANDUSE.TBL`.  The three
SNICAR `.nc` files are **not required** for this default non-SNICAR baseline; the harness links
them opportunistically for later experiments.  Full-build runs must still re-prove `= 0`, `= 1`
and `= 2` fixture identity across L0-C.

The same directory carries the compile-time `NOAHMP_PROFILE`/runtime
`WRF_NOAHMP_PROFILE=summary|detail` profiler.  It reports per WRF timestep: surface-driver
call/postprocessing, wrapper scalar/input/output mapping, driver reset/setup/column loop, two
sampled land columns, and the internal `NoahmpMain` process stages.  The run job executes the
macro-off reference plus the macro-on binary with profiling off and on, and requires exact
`wrfout` hashes across all three arms.

### 1.10 Measured baseline -- 2026-08-19

The full evidence is in `diagnostics/noahmp_baseline/RESULTS_2026-08-19.md`; the raw local
tables are under `diagnostics/noahmp_baseline/results/`.  The strict smoke passed all 20 steps
on four ranks and measured a 48.12% Noah-MP call share.  The target campaign used 400x400
horizontal cells, 100 vertical levels, 120 steps, four ranks/V100s, two `A B B A` blocks per
contrast, and no node co-tenancy.  Its four detailed replicates measured:

- **90.8518%** median Noah-MP call share of a 2.93404 s profiled WRF step;
- 2.45686 s in the max-rank column driver, **83.74% of the WRF step** and about 92.2% of the
  wrapper; 99.970% of driver time was the column loop rather than reset/setup;
- 0.17064 s input mapping, 0.03717 s output mapping, and 0.00281 s WRF postprocessing;
- only 1.00286 max/median rank ratio for column work;
- +0.398% compiled-in profiler effect and -0.087% runtime clock/write effect, both below their
  measured repeat floors; and
- one exact model-output digest across all 16 target runs.

The first sampled land column cost 0.612 ms versus 0.080 ms for the adjacent second sample,
but their 0.533 ms difference is only 0.022% of the 2.45686 s driver.  Therefore the
once-per-call type allocation/cold path does **not** dominate.  Fixed sizing remains required
to make the device closure legal and is independently A/B gated, but the measurements do not
support selling it as a standalone CPU performance fix.  In the steady second sample, energy
plus water were 96.7% of `NoahmpMain` time; this prioritizes the S3 resource study and oracle
coverage, not a partial semantic port.

---

## 2. Stage 0 — baseline and go/no-go before semantic port work

**Rule, satisfied by S1/S1a/S1b: no fixed-sizing, call-tree rewrite, or GPU directive starts
until the baseline returns numbers.**  "Expensive per column" is not "expensive per WRF
step", and a profiled run is not automatically an unbiased timing.  The returned numbers now
authorize S2--S4; those technical gates still precede semantic port work.

| id | task | output | status |
|---|---|---|---|
| **S0** | L0-C fixture, Registry-exact preflight validator, opt-in profiler, parser, PBS build/run jobs, and hash-verified patch carrier | reproducible way to call Noah-MP from `em_les` and observe every major boundary | **complete; full dual build and both measurement jobs pass** |
| **S0b** | Full-build regression of `sf_surface_physics = 0`, `1`, and `2` initial files across L0-C | proof that extending the fixture did not move prior cases | **complete: isolated two-build job 5650779, all three `wrfinput_d01` pairs byte-identical** |
| **S1** | 100² smoke over macro-off reference, macro-on/runtime-off, and macro-on/runtime-detail; exact `wrfout`, stage-record coverage and count checks | proves the fixture and instrumentation are live and observational; separates both profiler overhead classes | **complete: job 5648129, 48.12% share, exact outputs** |
| **S1a** | Target run using the existing Noah "400³" protocol—400×400 horizontal cells and 100 vertical levels—on `gpu_bind_pbs.sh`; repeat/interleave unprofiled arms, score WRF steps, and quantify profile overhead | Noah-MP call share, rank imbalance, timestep stability, and profiler perturbation | **complete: job 5649134, 90.85% share, 16/16 exact** |
| **S1b** | Attribute wrapper mapping, driver reset/setup/columns, WRF postprocessing, and internal process stages; compare adjacent sample 1/2, then use an allocation trace only if their difference is material | separates reusable type setup, per-column work, and physics | **complete: columns dominate; first/second delta is 0.022% of driver, so no once-per-call allocation trace** |
| **S2** | On V100, test the actual nested managed `NoahmpIO` descriptor patterns from an `acc routine seq`; separately test a local derived type that retains unreachable allocatable components, a completely fixed device type, and representative allocatable/scalar table fields; include host-to-device and device-to-host mutation controls | chooses managed nested access versus generated host unpacking, and shared/mixed versus separate device-column representation; manual 606-component deep copy is not the baseline | **complete: job 5650780 selects managed `NoahmpIO` + separate fixed GPU column; flat pack retained as fallback** |
| **S3** | Measure the **S2-selected** representation with a shape/resource spike, kept PTX/ptxas register, stack, spill, and local-memory reports, plus poisoned inactive tails | screens one-thread-per-column and private-local versus persistent-global storage before C1 | **pre-C1 screen complete: persistent-global 64 registers/0 stack versus private-local 127 registers/3,936 B; exact tail controls; one-thread-per-column retained** |
| **S3b** | Re-run S3 on the linked real S4-pruned energy+water closure after C1/C2/C3/C4, before C6 | prevents independent-routine resource reports from being mistaken for final kernel evidence | **pending; compile-only C5 probe has partial ptxas records but is not S3b** |
| **S4a** | Freeze every supported scalar option and dimension bound; generate an observation-only predicate and positive-control upstream fallback for every exclusion | truth-table-tested capability specification, still executing upstream in shadow mode | **complete: 79 truth cases, 51 compiled Fortran mutations; production dispatch disabled** |
| **S4b** | Build the dedicated structurally specialized default call tree and run it first on the host | host oracle with zero forbidden static callees and mechanically regenerated device closure | **complete: 34 calls removed; 56/61 main and 73/79 column procedure/module closures; zero forbidden/unresolved; GNU/OpenMP/NVHPC exact** |
| **S4c** | Specialize HRLDAS input/output transfers or generate direct fixed pack/unpack, then regenerate supported field maps | turns the broad S4b transfer closure into exact C1/C4 manifests | **complete: ten transfers; 88 transforms; 448 occurrences; 348 IO fields including 109 immutable parameters; 318 column paths; 72/78 closure; five negative controls; GNU/OpenMP/NVHPC/replay exact** |

**Go criterion.**  The performance half is **PASS**: a 90.85% recoverable share is far above
the +0.40% compile-time profiler perturbation and the run-repeat floor.  S2, the pre-C1 S3 screen,
S4b, and S4c now select and validate the standalone architecture and freeze the supported
transfer boundary.  This authorizes independently gated C1--C4 work, not unconditional device
execution.  C1--C4, a complete C5 device library/caller, and S3b still block kernel execution.
S1b rejects once-per-call setup as the dominant cost, so fixed sizing remains a separately
measured **device-enabling refactor**, not a performance-only prerequisite.  Run exact
host-vs-host A/B gates after C1 and C2 so any CPU effect remains separate from the GPU result.

---

## 3. Scope — what gets ported, and what is excluded by capability test

Noah-MP's option space is far wider than Noah's.  The port supports the **default LES
configuration only**; everything else routes to the unchanged upstream loop through a host-side
test, exactly as Noah does for urban/FASDAS/WRF_HYDRO/irrigation/land-ice.

The measured fixture was deliberately warm and all-land (`159201` target land columns; zero
water/sea-ice).  Its performance result chooses the project priority but is **not branch
coverage**.  S4 and G1 still have to prove every supported/excluded branch and fallback.

Excluded, and each needs an explicit host-side test (S4):

- **SNICAR** (`OptSnowAlbedo == 3`) — §1.4 item 2 makes it structurally incompatible with a
  fixed-size column.  This is the largest single exclusion and it removes
  `SnowRadiationSnicarMod` (1 700+ lines), `SnowAgingSnicarMod`, `SnowAerosolSnicarMod`,
  `SnowAlbedoSnicarMod`, `SnowInputSnicarMod` from the device tree.
- **Crop** (`OptCropModel == 1`), **dynamic vegetation** beyond the default option, **MMF
  groundwater** (`RunoffSubSurfaceShallowMmf`, `ShallowWaterTableMmf`, `GroundWaterMmfMod`),
  **VIC / XinAnJiang / dynamic-VIC / wetland runoff**, **tile drainage**, **irrigation**,
  **urban** (`NoahmpUrbanDriverMainMod`), **glacier** (`NoahmpMainGlacier`), **sea-ice**.

**The catch, and it is not optional:** excluding an option at *run time* does not remove it from
the device *compile*.  Any routine statically reachable from `NOAHMP_COL` still needs
`routine seq` and fixed local storage, even on a branch that never executes.  S4b structurally
removes option-call boundaries and yields 73 procedures/79 modules.  S4c now specializes all ten
HRLDAS transfer modules, removes the unused pedotransfer dependency, and yields 72 procedures/78
modules with zero forbidden or unresolved dependencies.  Its 448-occurrence contract freezes
348 exact IO fields (including 109 immutable parameters) and 318 column paths for the capability.

---

## 4. The port, if Stage 0 says go

| id | task | note |
|---|---|---|
| **L0-C** | fixture: extend L0-B's ideal land state to `sf_surface_physics == 4`; re-prove `= 0`, `= 1`, `= 2` bit-identity | **complete: job 5650779, two clean builds and three exact initial-file comparisons** |
| **C0** | root-level `phys/noahmp` patch + raw/normalized/post SHA-256 manifest, dry-run/apply/post-verify in the build | **implemented for the profiler; extend it before every later Noah-MP edit** |
| **C0a** | Add the complete capability predicate and compile-time-bound checks in **shadow mode**: record the decision, but always execute the upstream host path | **standalone complete:** 79/51 mutations pass and `LandUseDataName` is normalized; production carrier/dispatch unchanged |
| **C0b** | Remove per-column mutation of saved `NoahmpIO%I/J/ICE`: pass `I,J` explicitly and derive the land/glacier indicator in column state.  Extract a host-run one-column helper with the existing `noahmp` object passed in, preserving its current once-per-driver allocation lifetime | **standalone complete:** warm/mixed host exact and 1-vs-2-thread exact; production WRF patch remains later |
| **S4c** | **Specialize all ten HRLDAS transfer modules and regenerate IO, parameter, active-section, and ownership manifests.** | **standalone complete:** 88 source transforms; 448 occurrences; 348 IO fields including 109 immutable parameters; 318 column paths; fail-closed audit/self-test and GNU/OpenMP/NVHPC/replay exact; production dispatch off |
| **C1** | **Implement the S2-selected separate fixed GPU column representation with persistent-global per-column storage.**  Add compile-time `NSNOW_MAX`, `NSOIL_MAX`, `NUMRAD_MAX`, `NCROP_MAX`; convert the 318 S4c boundary paths.  Preserve the shared upstream host type and excluded fallback, classify all 160 whole-component sections, and poison inactive tails | the bulk of the work; four current device compile blockers are allocation-related; **host-only exact A/B before C2; no promised CPU speedup** |
| **C2** | **Fixed-size the surviving routine-local allocatables** in the post-S4c closure, including allocatable-dummy caller/callee pairs; use active sections rather than implicit maximum extent | exact post-S4c closure has 67 local allocatable declarations; partial ptxas shows up to 872 B stack and 504 B spills before conversion; exact/performance A/B separate from C1 |
| **C3** | **`NOAHMP_IERR` bitmask** replacing executable I/O/abort sites in the frozen device timestep closure; `NOAHMP_RAISE_IERR` on the host | fixed 24-byte record and V100 routines pass; convert the 57 manifested sites, including the two current balance-check compiler blockers |
| **C4** | **Build immutable parameter access from the S4c manifest.**  Managed representative fields pass, and a fixed 52-byte descriptor exists; generate/checksum every typed payload field and retain flat pack fallback | 109 exact immutable fields; every read needs host/device checksum and mutation coverage |
| **C5** | Add **`routine seq` to the mechanically regenerated surviving call tree** only after C1–C4 make it device-legal; compile device variants while dispatch remains host-only | post-S4c probe annotates all 72 reached procedures/69 files; 60 property occurrences are parseable across 59 Noah-MP routines, but six exact C1/C3 blockers prevent a library/kernel; host `.text` comparison still required |
| **C6a** | **`NOAHMP_COL` + the driver kernel**: one column of `NoahmpDriverMain`'s `ILOOP` as a `routine seq`; start with one thread per persistent-global column as selected by S3, subject to S3b on the real closure; host capability test; upstream loop retained verbatim as fallback; S2 managed-I/O strategy | first GPU increment targets the measured 83.74% WRF-step column driver; theoretical driver-only ceiling 6.15x, about 4.06x at 10x driver speedup |
| **C6b** | Move or fuse wrapper input/output mapping only after the C6a A/B and residency trace | mapping is about 7.1% of the WRF step; do it when remeasurement or managed-memory migration proves it material, not by default |

### 4.1 Safest-to-riskiest modification ranking

This ranks the chance and blast radius of a **silent wrong answer after the code builds**.  It is
not a ranking of effort, expected speedup, or dependency order.  Each row is deliberately small
enough to gate and revert independently.

| rank | independently gateable modification | risk | code-backed reason | mandatory containment |
|---:|---|---|---|---|
| **1 (safest)** | **C0 patch carrier and manifests** | very low, logistical | `phys/noahmp` has no nested repository, so the main failure is losing edits rather than changing physics | pre/raw/normalized/post hashes, dry-run, exact patch apply, macro-off source and `.text` equivalence |
| **2** | **C0a shadow capability predicate and bound assertions** | very low | it reads the 40-option/dimension tuple but does not redirect execution | exhaustive predicate truth table; flip every field one at a time; always call upstream in this increment |
| **3** | **C5 directive-only device variants, with dispatch disabled** | low | `routine seq` changes device code generation but not the selected host model path; omitted callees normally fail at compile/link rather than silently | controlled rebuild without `-w`, host `.text` comparison, macro-off binary, no kernel dispatch |
| **4** | **C0b pass `I,J` explicitly and eliminate saved `I/J/ICE` mutation** | low–medium | the race is localized to `NoahmpDriverMainMod.F90:161,186,191` and `ConfigVarInTransferMod.F90:31–32,90–98`; column indices then live in private `noahmp` state | exact host A/B, 1-thread/2-thread comparison, index/land/glacier unit cases |
| **5** | **C0b host-only one-column helper extraction** | medium | it moves the large `ILOOP` body (`NoahmpDriverMainMod.F90:184–306`) and its 15 init/in/out calls; transcription is plausible even though arithmetic is unchanged | source-body accounting, direct column oracle, exact whole-model A/B, preserve the driver-owned `noahmp` lifetime in this increment |
| **6** | **C3 device-safe error bitmask and host raise** | medium | the fixed 24-byte record is GPU-safe, but 57 reached I/O/stop sites can change fatal-path ordering or allow invalid follow-on arithmetic | one forced mutant per bit, first-error coordinates, immediate returns, exact host fatal-path checks |
| **7** | **S4 generated host structural specialization** | medium–high | 34 option calls and one USGS string dispatch are cloned; drift can silently select different physics even though dispatch remains host-only | generated drift hashes, zero-forbidden audit, GNU/NVHPC warm+mixed exactness, positive upstream fallback for every exclusion |
| **8** | **S4c specialized HRLDAS transfers** | high | 448 active occurrences span 348 IO fields (including 109 immutable parameters) and 318 column paths; one wrong direction, extent, or ownership rule can silently stale state | **complete containment:** generated occurrence ledger, five missing/duplicate/direction/extent/ownership negative controls, poison/mutation tests, 10/10 direct-family checks, two-compiler exactness |
| **9** | **C2 fixed local workspaces in the pruned closure** | high | 67 reached local allocatable declarations include caller/callee pairs; partial routine reports already reach 872 B stack and 504 B spills | convert paired interfaces together; bounds/runtime checking; finite/NaN tail poison; exact normal/`-Mnofma` host A/B per batch |
| **10** | **C4 immutable parameter payload** | high | 109 exact immutable fields remain; one uncovered or stale value biases every column without an obvious crash | S4c-generated typed manifest, host/device checksums, both-direction mutation controls, per-field coverage, flat-pack fallback |
| **11** | **C1 separate fixed column-state representation** | very high | it maps 318 exact boundary paths involving up to 160 allocatable components and 160 whole sections into a second representation; active-extent drift is a silent-answer risk | S4c-generated map; dependency-derived rebuild; inactive-tail poison; option/fallback matrix; exact C1-only host A/B |
| **12** | **C6a execute the linked column closure on GPU** | very high | this activates parallel state, data boundary, parameter reads, device math, and energy/water routines together; no physics kernel has run yet | replay CPU/GPU matrix, S3b, race checks, error mutants, G1–G4, upstream fallback in the same binary |
| **13 (riskiest)** | **C6b WRF mapping/fusion and longer residency** | highest | WRF maps hundreds of fields around a saved type with 607 allocatable declarations; an ownership/update error can contaminate later physics | post-C6a migration trace, explicit ownership ledger, separate A/B, decomposition tests, one-switch rollback to C6a |

Two consequences are binding.  First, rank is **not** schedule: rank 3 cannot compile successfully
until the higher-risk legality work has produced a frozen closure.  Second, job 5650780 selects a
clean separate fixed device type, and S4c now freezes the component/active-slice contract; C1
remains rank 11 because it must implement that second representation without drift.  If C1
requires an unmaintainable duplicate physics tree, stop with the validated standalone host path
rather than sacrificing the upstream fallback.

### 4.2 Revised dependency-constrained execution order

1. Freeze the completed S0b/S2/S3a/S4a/S4b/S4c, replay, ABI, both inventories, and post-S4c
   compile-probe evidence; keep production dispatch disabled.
2. Implement and exact-gate C1, then C2, as separate standalone host increments.
3. Add C3 and C4 independently; retain the host specialized oracle and disabled dispatch.
4. Regenerate C5 and require the complete 72-procedure device library plus linked column caller to
   compile without unsupported runtime calls.
5. Run S3b and the deterministic replay CPU/GPU correctness and standalone performance matrices.
6. Only then carry C6a into WRF with the untouched upstream fallback and pass G1–G4.
7. Leave C6b unimplemented unless the C6a residency trace proves migration/mapping is material.

---

## 5. Gates — `UNIVERSAL_PORT_GATE.md`, unchanged, with these specifics

- **G1 oracle.**  A direct oracle over `NoahmpMain` with a case matrix + **branch coverage
  check** — the Noah oracle's coverage check caught three unreached branches on first use
  (`PHASE_LSM_PLAN.md` §4.8), and Noah-MP's option space makes that far more likely, not less.
  Mutants must include the new compile-time bound overflow (Noah's M4), finite and NaN inactive
  tails, every reachable `IERR` bit, and at least one field in each parameter-pack class.
  Host-vs-host is gated on **exactness** under normal *and* `-Mnofma`; host-vs-device is
  **reported and attributed**, never gated — the device-libm `EXP`/`ALOG10`/`**` floor is
  established and no flag removes it.
- **G2 controlled build.**  The rebuild closure must come from `main/depend.common`, **not** an
  `nm` symbol scan (Noah's five-vs-eight finding).  Expect it to be large if C1 changes the
  shared `NoahmpVarType` layout; a separate device type still needs the dependency-derived
  closure of every new consumer.  Recompile changed sources **without `-w`**; compare `.text`,
  never whole objects (nvfortran objects are not byte-reproducible).
- **G3 model.**  Whole-model runs over the fixture set, both identity proofs, decomposition
  **1×2** specifically, and one positive execution of the upstream fallback for each excluded
  capability family.
- **G4 audit.**  Independent auditor + packet.  This is the load-bearing gate.
- **Performance** is measured, not gated, on same-node repeated/interleaved A/B runs with
  pinned arm hashes.  Measure C1, C2, C6a, and C6b as separate increments.  Baseline S1b found
  once-per-driver setup negligible; do not combine host fixed-sizing effects with the GPU win.

---

## 6. Honest effort estimate

| stage | estimate |
|---|---|
| Stage 0 + safe standalone infrastructure | **implemented and measured through 2026-08-20; S0b/S1/S2/S3a/S4a/S4b/S4c pass** |
| C0 patch carrier | implemented for baseline; budget updates with every source expansion |
| S4c transfer specialization | **implemented and measured; exact C1/C4 input ledgers frozen** |
| C1 + C2 (318 boundary paths + 67 local allocatables) | **1–2 weeks** |
| C3 + C4 + C5 | 3–5 days |
| linked S3b + standalone GPU correctness/performance | 3–5 days, several V100 jobs |
| C6a driver kernel + optional C6b mapping | 2–4 days |
| G1–G4 + performance | 1–2 weeks, ~10 jobs |

Noah was estimated at 3–5 days for the port and 2 days for the gate; the port held roughly, and
**every overrun was the harness, not the physics** (`PHASE_LSM_PLAN.md` §6, and six build aborts
recorded in `SESSION_2026-08-17_HANDOFF.md` §8).  Noah-MP is 10–20× Noah's conversion surface
and adds a submodule with no repository behind it.  Budget for the harness accordingly.  C1
remains independently deliverable, but retain it only if its exactness gate passes and report
its measured CPU effect rather than assuming a speedup.

---

## 7. Not claimed

Full WRF baselines and safe standalone gates through S4c now pass.  This includes a direct
warm/mixed column oracle, phase timing, deterministic replay, race matrices, two-compiler host
exactness, a fixed-boundary V100 probe, and an exact generated transfer contract.  It is **not**
full option-branch coverage, a semantic C1 fixed column, a complete C4 device payload, a linked
real-physics GPU kernel, S3b, achieved occupancy, CPU/GPU physics correctness, WRF integration
correctness, or GPU speedup.

The 60 parseable function-property occurrences cover 59 unique Noah-MP routines and are partial
independent compilation evidence.  Six exact C1/C3 blockers prevent the device library and caller
from completing.  The fixed 2,884-byte column object is a capacity envelope rather than the
318-path physics representation, and the 52-byte parameter descriptor has no complete typed
payload for the 109 immutable fields.  The fixture is one pinned default LES capability.  The
evidence validates the architecture and safe next representation work; it does not make
production dispatch legal.

---

# STATUS 2026-09-03 — the standalone track is closed. Next phase is WRF-LES integration.

Two results documents supersede §7's "Not claimed" list, which was written 2026-08-20 and predates
C1-C10, the SoA conversion and everything below:

- `diagnostics/noahmp_standalone/A1_A2_RESULTS_2026-09-02.md` — kernel acceleration, closed.
- `diagnostics/noahmp_standalone/COST_DECOMP_RESULTS_2026-09-03.md` — the host-side cost gap, priced.

## What is now settled

**§4.2 steps 1-5 are complete.** The standalone port runs the full linked physics closure on a
V100, bit-identical through nine gated SoA steps.

**Kernel acceleration is closed (2026-09-02).** Hypothesis H1 is refuted: removing 37.05% of the
kernel's static instruction stream bought 1.0167x, and adding the same work back bit-identically
cost 1.0000x. B1 (flatten the SoA) is dead on its own arithmetic. A3's ceiling is measured at 1.7%.
Every lever named in `phase0/PLAN_NOAHMP_ACCELERATION.md` now has a measured refutation.

**S3b is satisfied in substance.** The register/stack/spill report on the real linked closure is
`REG:255 STACK:2024 SHARED:0`, verified twice on 2026-09-02 across 162 device functions. It should
be recorded as S3b rather than re-run.

**A2 answered the go/no-go, favourably.** Four concurrent V100s deliver 3.941x one GPU (98.5% of
linear), per-GPU slowdown 0.07%. Four V100s are 1.612x the 36-core node.

**The host side is priced (2026-09-03).** Noah-MP costs 7.55x more per column inside WRF than in the
standalone harness. Build flags and source tree explain 2.66x; 2.84x is unexplained and needs a
WRF-side experiment. The dominant isolated factor is **OpenACC managed memory: 1.48x on the
unmodified tree, 1.03x on the C1/C5 fixed-shape tree**, because C5 deleted all 160 runtime
allocations so its state never reaches the managed heap.

## Corrections to this plan

1. **§6 is wrong to decline a CPU claim for C1.** It says "report its measured CPU effect rather
   than assuming a speedup". The measured effect exists and is favourable: the C1/C5 representation
   is worth roughly **1.5x on the host with no GPU involved**, by making Noah-MP immune to the
   managed-memory tax that WRF applies to every object. That is rank 7-8 risk, not C6a's rank 12.

2. **§2's Amdahl framing needs the fair denominator.** The port's alternative in WRF is **4 cores**,
   not 36: `configure.wrf` is a dmpar build with `OMP`/`OMPCPP`/`OMPCC` all commented out, so there
   is no OpenMP path for Noah-MP, and `run_noahmp_target.pbs` runs 4 single-threaded ranks on 4
   GPUs. The node's other 32 cores are not used by WRF at all.

3. **The standalone port is built on `drivers/hrldas/`; WRF builds `drivers/wrf/`.** The standalone
   tree contains no `drivers/wrf` directory. This costs less than it appears: the ten transfer
   modules are functionally identical between the two layers (one `use ... only` clause and one
   comment's whitespace), and WRF's `ILOOP` has the same ten-call init/transfer sequence
   (`drivers/wrf/NoahmpDriverMainMod.F90:216-285`). The real deltas C6a must absorb are
   `NoahmpIOVarType.F90` (107 differing lines) and the driver wrapper (327 vs 216 lines: sea-ice and
   open-water `cycle ILOOP` guards, a `NoahmpMainGlacier` branch, the profiler hook).

4. **§2's fixture note has the wrong sign.** Warm columns cost *more* than snowy/frozen ones: `warm`
   is slower than `mixed` in all eight arms of job 5818403. WRF's fixture is warm all-land.

5. Recorded on 2026-09-02: the init/transfer family is not "branch-free" (both large routines carry
   `if (OptSnowAlbedo == 3)` branches) and does not write only sentinels (live literal `0.0` writes
   to `AlbedoSoilDir`, `AlbedoSoilDif`, `HeatLatentIrriEvap`, and six irrigation and tile-drain
   fluxes). Any A3-style default deletion must preserve the `0.0` writes.

## The ceiling, and why ~10x is the target

The column loop is 83.71% of the profiled WRF step (2.456105 s of 2.934040 s), so:

| column-loop speedup | WRF step |
|---:|---:|
| 5x | 3.03x |
| 10x | 4.06x |
| 20x | 4.88x |
| infinite | **6.14x** |

Past ~10x the curve is flat. Two independent contributions reach it: the GPU kernel, and the ~1.5x
the host-side C1/C5 representation recovers by escaping the managed-memory tax.

## Next phase — carry the port into WRF-LES and evaluate WRF-LES as a whole

This is §4.2 step 6, and it is now the only remaining Noah-MP work. It is deliberately scoped as a
**whole-model** exercise rather than a Noah-MP-only one, because Noah-MP is the last major host
holdout and the integration question has outgrown the scheme:

1. **The combined build must exist first.** No binary has ever held all four microphysics schemes,
   RRTMG and `share/module_bc.F` together — the private combined build is still unrun
   (`diagnostics/microphysics_1_4_6_24/FINAL_COMBINED_INTEGRATION_PLAN.md` step 4, submit
   `build_private_combined_wrf.pbs` with `COMBINED_BUILD_SCRIPT_SHA=2ced8d71...`). A whole-LES
   evaluation on a binary that does not contain the whole port would measure nothing.

2. **C6a**: extract WRF's `ILOOP` body into the column routine exactly as C0b did for HRLDAS,
   dispatch it behind the existing shadow capability predicate, keep the upstream loop verbatim in
   the same binary, and pass G1-G4 per `UNIVERSAL_PORT_GATE.md`.

3. **Then evaluate the whole WRF-LES step**, not the scheme: end-to-end 400x400x100 timing and
   exactness with every ported scheme active simultaneously, against the CPU reference. The
   per-scheme numbers on record (slab -7.404%, radiation call 61.8 -> 42.23 s, sfclayrev -29.3%,
   Noah-MP's projected share) have never been measured together, and they will not simply add:
   they share the same managed heap, the same 4 ranks and the same 4 GPUs.

4. **Re-examine `mem:managed` at whole-model scale.** The 1.48x host tax measured for Noah-MP
   applies to every remaining host holdout. `mem:separate` was attempted four ways and blocked
   (`MEMSEP_AND_HOTSPOTS_2026-08-31.md`), but its value is now quantified rather than assumed, and
   the C5 result shows fixed-shape conversion is an alternative route to the same immunity.

5. **Do not pursue** further kernel micro-optimisation (closed 2026-09-02), the dead AoS component
   deletion as a performance item (A1b showed extra stores are free; it is a device-memory-capacity
   item at 9,208 B/column), or C6b mapping fusion until a C6a residency trace proves it material
   (input mapping is 5.8% of the step, output 1.3%).
