PASS

W3 source authoring and static audit, 2026-09-05. The authored sources are staged here;
no live `phys/noahmp` source was modified, and no compiler, linker, PBS job, or GPU run was
invoked. This PASS is not a W5 build result or a numerical-equivalence claim.

The Option A dispatcher retains canonical upstream physics and its full `noahmp_type` in
`NoahmpDriverHostLoop`. The device implementation has its own reduced type, private packed
list, cached configuration, status array, and SoA allocation. The shared boundary is
`NoahmpIOVarType::NoahmpIO_type`; host callbacks also receive ordinary integer grid indices.
Neither flavor's `noahmp_type` appears in the dispatcher/GPU entry or callback interfaces.

| Harness construct | New home and WRF behavior |
|---|---|
| `StandaloneCapabilityMod::assert_s4_io` / `evaluate_s4_io` | `NoahmpGpuDriverMod.F90:12`, `NoahmpGpuCapabilityMod::NoahmpGpuCapable`: logical, read-only, no terminating call; 27 explicit positive controls plus all 51 envelope inputs. |
| `StandaloneC4ParameterPackMod::NoahmpC4PackParameters` | `NoahmpGpuDriverMod.F90:166`, `NoahmpGpuParameterPackMod::NoahmpGpuPackParameters`: original validation and all 109 assignments, with only the procedure name changed. Table-pack rejection returns to the complete host loop. |
| `NoahmpC4ParameterTypeMod` | Copied unchanged to `phys/noahmp/drivers/wrf/GpuC4ParameterTypeMod.F90` by INSTALL; one nominal, GPU-internal 109-field / 2,296-element / 9,184-byte payload definition. |
| C5/C7 initial preparation and per-step preparation | `NoahmpDriverMainMod.F90:26`, `NoahmpDriverPrepare`: verbatim WRF tile-loop ACC resets, soil timestep decisions, YEARLEN and ZSOIL. `NoahmpDriverPrepareOcean` at line 102 retains first-step ocean initialization and the host skip/write sequence. |
| Fixture `first_column:last_column`, allocation of `column_state`, `SoaAllocateAll` | `NoahmpBuildColumnList` at line 899 and `NoahmpGpuRun` at line 961. `ColumnList(1:2,c)` stores `(I,J)`; only `c` is a SoA index. `NoahmpGpuRelease` at line 948 releases the old cache on owner/tile/mask change. |
| Three nested `!$acc data` regions | `NoahmpGpuRun`: IO parent first, preparation arrays second, remaining IO arrays third; inverse exit order. State/status/list/payload use cache-lifetime `enter data`/`exit data`. IO mappings have call lifetime in this W3 baseline. |
| C6 `initialize_hoisted_config` / `NoahmpC6InitializeColumnConfig` | `NoahmpGpuInitializeColumnConfig` at line 1104: one init launch per valid cache lifetime. It repeats after mask, tile, owner, immutable table/static configuration changes or a non-clean column. |
| C6 `NoahmpC6RefreshDynamicConfig` | `NoahmpGpuRefreshDynamicConfig` at line 1124: original seven scalar/two array refreshes, with every SoA subscript changed from `grid_i` to the saved `ColumnIndex`. `(grid_i,grid_j)` continues to address IO. |
| Per-step `parallel loop gang vector vector_length(...)` and C6 column routine | `NoahmpGpuRun` launches exactly `vector_length(32)` over the packed list; `NoahmpGpuDriverColumn` at line 1163 performs dynamic transfers, `NoahmpMain`, and the five output transfers after a clean-status check. |
| `update_changed_inputs` | `NoahmpGpuUpdateChangedInputs`, line 1219: all 19 original whole forcing arrays. `NoahmpGpuUpdateWRFInputs`, line 1229, refreshes the remaining WRF state/static/cumulative arrays. |
| `update_required_outputs` | `NoahmpGpuUpdateRequiredOutputs`, line 1281: all 168 arrays written by the WRF-flavor output transfers return synchronously. The actual harness lists 20 arrays, despite the plan/task's 17-array summary. |
| `update_parent_scalars` (`julian`, `calculate_soil`) | `NoahmpGpuUpdateParentScalars`, line 1203: retains those updates and refreshes the remaining scalar transfer inputs, including YEARLEN and variable timestep/geometry inputs. |
| `NoahmpGpuStatusMod`, `update self(status)`, host report | Status returns after init and after the timestep kernel. `NoahmpGpuReportStatus`, line 1192, reports original code, severity, stage, coordinates and values without invoking the generated terminating reporter. |
| Harness fatal exit on a failed column | Replaced by `NoahmpDriverHostColumn`, `NoahmpDriverMainMod.F90:151`, invoking the same byte-preserved upstream loop with a temporary one-cell tile. Non-clean initialization skips the device step; non-clean physics skips all IO output transfers. |
| Harness-owned timestep loop and forcing fixture | WRF owns the timestep and host IO mapping; `NoahmpDriverMain(NoahmpIO)` remains the public entry at line 9. No forced `itimestep=1`, frozen Julian date, synthetic forcing, or harness step loop is carried into WRF. |
| Tail guards, replay/CSV oracle, timing switches, CLI stages/vector-length option | Remain test-harness responsibilities. They do not enter production sources; no namelist option or tolerance was added. Runtime regression and performance evidence remain W6–W8 work. |
| Six SoA `declare create` objects and allocator descriptor refreshes | Stay in the existing `NoahmpGpu*Soa*` tree. W3 calls its unchanged allocator; it does not copy either internal physics type across the IO boundary. |

The list is scanned on the host each call and rebuilt when XLAND, XICE, XICE_THRESHOLD,
tile bounds, or the IO allocation owner changes. Sea ice is tested first, then open water,
using the exact upstream condition text. A zero-column tile performs only host mask handling
and never calls the SoA allocator with zero. The single cache trades repeated initialization
on alternating tiles/domains for simple ownership of the generated process-global SoA arrays.
Table payloads are repacked on the host and compared bitwise; unchanged tables stay on device.
Static configuration snapshots include soil/vegetation classes, latitude, soil geometry,
timestep, grid spacing, runoff slope, and soil update steps.

The live WRF boundary requires three adaptations to the harness contract. `NoahmpIO_type`
has neither `sf_surface_physics` nor `noahmp_acc_dt`, and WRF does not initialize the inactive
SNICAR members or `NOAHMP_OUTPUT` through this driver. The capability adapter resolves the
actual `NoahmpIOdom(inest)` allocation through `LOC(XLAND)` and reads those facts from the
initialized `module_configure::model_config_rec`. Unrecognized IO ownership returns false.
This follows `module_surface_driver.F:3325`; no guessed domain ID or hard-coded surface scheme
is used. `sf_surface_physics=2` normally bypasses Noah-MP in the outer surface selection.
OpenMP teams larger than one also retain the host path because generated SoA objects have
process-global ownership. This is a conservative execution restriction, not a new physics
setting. It does not certify thread safety of the existing upstream WRF caller.

W3 deliberately uses synchronous IO mappings with call lifetime. WRF updates host state between
calls and consumes substantially more outputs than the fixture oracle. The current source
maps and refreshes 201 IO arrays, including the original 19 forcing arrays, and returns all
168 output arrays. Returning only the fixture's 20 sampled arrays would leave WRF state and
accumulators stale. This is a conservative WRF transfer baseline; W4 still owns the independent
WRF ledger, array-section/deep-copy attachment audit, and persistent-parent optimization.
The existing managed-memory build policy is retained. No performance claim follows from this
source-only transfer design.

The status path is transactional with respect to IO. The input-transfer sources contain no IO
assignment, physics receives only GPU state plus status, and the first output-transfer call is
after an explicit test of both status code and severity. Warnings and fatal status both select
host replay. Full-array copyback preserves failed cells because they retain their input bytes
on device. The host callback runs after all three data regions exit, restores tile bounds and
I/J bookkeeping, and invalidates cached config for the next call. It does not copy GPU state
into upstream state. An error diagnosed again by upstream physics retains upstream's own
behavior; this design does not suppress upstream error handling.

The upstream baseline is the exact file requested by the task, commit
`5da0b241e48ecfd9a2a1bd667ed554765856d589`, raw SHA-256
`b499511fcd0e3f10bee7a1f2fcbce32642aba2d4f80a1e945de7e670dbcf940b`.
The retained USE block (22 lines), preparation block (69 lines), and complete JLOOP/ILOOP
block (99 lines) compare byte for byte, including CRLF. The host loop retains all ten
initialization/input calls, urban irrigation, glacier split, five output calls, ocean block,
and sea-ice writes. Unsupported capability goes directly to that loop after the identical
host preparation, before any GPU-path mutation. `NoahmpWRFmainMod` is untouched.
The dispatcher replaces the old profiled driver, so W5/W7 must align profiling treatment when
comparing with a pre-port binary; this is not a claim of profiled-source byte identity.

The host loop imports only its original unprefixed upstream modules. The GPU launch/physics
scope imports only `NoahmpGpu*` implementation modules plus canonical `NoahmpIOVarType`.
The source auditor lists the separately scoped support dependencies explicitly:
`Machine` and the existing C4 payload module in the host pack adapter; `module_configure`
and optional `omp_lib` in the read-only capability adapter. None is an upstream physics
implementation or a second internal state boundary.

The index-before-use guarantee is executable, not a comment convention:
`column_state(c)%config%domain%ColumnIndex = c` is line **1114**, and the first converted call,
`ConfigVarInitDefault`, is line **1117** in the same unconditional loop body. The subsequent
`ConfigVarInTransfer` receives `c, ColumnList(1,c), ColumnList(2,c)` as distinct arguments.
The auditor checks dominance, rejects a reset of ColumnIndex in the generated default init,
and rejects grid_i-indexed SoA writes in the refresh. The generated routine's local capture
protects its own accesses while GridIndexI/J are reset and restored.

The auditor reads source text, strips comments/quoted strings for executable-token checks,
checks exact executable expressions for the 27 control annotations and 51 envelope guards,
compares the retained regions against upstream bytes, verifies parameter-pack preservation,
and independently derives the IO mapping/output inventory from the generated transfers.
It does not invoke the authoring script or any compiler. Command and exit:

```text
python3 diagnostics/noahmp_port/w3_driver/audit_w3_driver.py
exit=0
W3_AUDIT_HOST_MODULES=Machine,NoahmpVarType,NoahmpIOVarType,ConfigVarInitMod,EnergyVarInitMod,ForcingVarInitMod,WaterVarInitMod,BiochemVarInitMod,ConfigVarInTransferMod,EnergyVarInTransferMod,ForcingVarInTransferMod,WaterVarInTransferMod,BiochemVarInTransferMod,ConfigVarOutTransferMod,ForcingVarOutTransferMod,EnergyVarOutTransferMod,WaterVarOutTransferMod,BiochemVarOutTransferMod,NoahmpMainMod,NoahmpMainGlacierMod,module_ra_gfdleta
W3_AUDIT_DISPATCH_MODULES=NoahmpGpuCapabilityMod,NoahmpGpuDriverMod
W3_AUDIT_DEVICE_MODULES=NoahmpGpuBiochemVarInitMod,NoahmpGpuBiochemVarInTransferMod,NoahmpGpuBiochemVarOutTransferMod,NoahmpGpuConfigSoaVarType,NoahmpGpuConfigVarInitMod,NoahmpGpuConfigVarInTransferMod,NoahmpGpuConfigVarOutTransferMod,NoahmpGpuEnergyVarInitMod,NoahmpGpuEnergyVarInTransferMod,NoahmpGpuEnergyVarOutTransferMod,NoahmpGpuForcingVarInitMod,NoahmpGpuForcingVarInTransferMod,NoahmpGpuForcingVarOutTransferMod,NoahmpGpuMainMod,NoahmpGpuParameterPackMod,NoahmpGpuSoaAllocMod,NoahmpGpuStatusMod,NoahmpGpuVarType,NoahmpGpuWaterVarInitMod,NoahmpGpuWaterVarInTransferMod,NoahmpGpuWaterVarOutTransferMod
W3_AUDIT_SHARED_AND_HOST_SERVICES=Machine,module_configure,NoahmpC4ParameterTypeMod,NoahmpIOVarType,omp_lib
W3_AUDIT_CAPABILITY_CONTROLS=27
W3_AUDIT_CAPABILITY_ENVELOPE_INPUTS=51
W3_AUDIT_CAPABILITY_CONTROL_NAMES=snicar,crop,dynamic_vegetation,mmf_runoff,vic_runoff,xinanjiang_runoff,dynamic_vic_runoff,groundwater_topmodel,equilibrium_water_table,mmf_groundwater,wetland,tile_drainage,irrigation,bats_snow_albedo,ar25_snow_cover,anderson_snow_compaction,chen97_surface_drag,jarvis_stomata,koren_supercool,urban_option,urban_column,glacier_column,seaice_column,wrf_hydro,landuse,soil_bound,surface_scheme
W3_AUDIT_UPSTREAM_USES_SHA256=7003b2f4f98d0c4b80e569cfe072dc36abb84134eb1d5ff15e2eb7df9189482c
W3_AUDIT_UPSTREAM_PREPARE_SHA256=592b397a2fadb7036eb68c29765a99c2f3acef6e37b30e1e7209177855431a78
W3_AUDIT_UPSTREAM_LOOP_SHA256=09fea9c40bc0249dfb4dc7b4db0df11c05698f6416f53ae6b518b5213339254f
W3_AUDIT_MASK_PREDICATES=EXACT_UPSTREAM_TEXT
W3_AUDIT_COLUMNINDEX_ORDER=NoahmpGpuDriverMod.F90:1114 before 1117
W3_AUDIT_PARAMETER_FIELDS=109
W3_AUDIT_FORCING_ARRAYS=19
W3_AUDIT_MAPPED_IO_ARRAYS=201
W3_AUDIT_RETURNED_IO_ARRAYS=168
W3_AUDIT_STATUS_FALLBACK=NONCLEAN_BEFORE_OUTPUT_TRANSFERS;HOST_AFTER_DATA_EXIT
W3_AUDIT_FILE_LINES=NoahmpGpuDriverMod.F90:1536,NoahmpDriverMainMod.F90:315
W3_AUDIT_STATUS=PASS
```

One negative control was run. Both sources were copied to
`/glade/derecho/scratch/fzhao/tmp/w3-author.MFir0N/columnindex_negative/`; only the assignment
at line 1114 was changed from `ColumnIndex` to `GridIndexI`. The final auditor ran with
`--source-dir` pointing to that scratch copy. No accepted source was mutated. Literal:

```text
W3_NEGATIVE_CONTROL_MUTATION=NoahmpGpuDriverMod.F90:1114 ColumnIndex -> GridIndexI
W3_AUDIT_PROBLEM=NoahmpGpuDriverMod.F90:1117: ColumnIndex must be assigned before the first converted-routine call in init kernel
W3_AUDIT_STATUS=FAIL
W3_NEGATIVE_CONTROL_EXIT=1
```

The complete positive and negative transcripts are `audit_w3_driver_final.log` and
`negative_control.log`. The first development run of the auditor is retained as
`audit_w3_driver.log`; it reported three parser findings:

```text
W3_AUDIT_PROBLEM=NoahmpGpuDriverMod.F90:11: capability must not assign to IO
W3_AUDIT_PROBLEM=NoahmpGpuDriverMod.F90:911: water predicate differs from exact upstream text
W3_AUDIT_PROBLEM=NoahmpGpuDriverMod.F90:166: parameter pack differs from original validation and 109 assignments
```

Inspection found that the initial assignment matcher consumed the second `=` in a comparison,
the skip selector also selected the separate saved-mask comparison, and the routine extractor
included preceding blank lines. Those lexical selectors were corrected: assignment checks now
require a statement LHS, skip checks require the IO predicate as the condition's subject, and
procedure extraction starts at its declaration. The source and all required acceptance
conditions remained unchanged; no failing source check was bypassed or disabled. The single
negative control was run only after these corrections and further scope checks were complete.

INSTALL accounts for another source finding: S9GPU's generated wrapper still imports two
harness modules, and its driver files physically occupy `drivers/hrldas/` despite the WRF
transfer rebase. The recipe projects all 159 GPU file paths into WRF locations, preserves 158
byte for byte, and replaces the obsolete wrapper with the reviewed six-line re-export of
`NoahmpGpuRun`. It also supplies the otherwise missing nominal C4 payload definition. This
avoids importing any identifier named `Standalone*` into WRF. The recipe's Python composition
was executed only in scratch and produced 162 source files with zero such identifiers;
`carrier_composition_review.log` records the literal. The carrier builder/application commands
are documented but were not executed. No `patches/` file was modified.

Authored line counts: **NoahmpGpuDriverMod.F90 = 1,536**; **NoahmpDriverMainMod.F90 = 315**.
Both the auditor and embedded installation-composition Python passed AST parsing without
creating compiler products. Source hashes:

| File | SHA-256 |
|---|---|
| `NoahmpGpuDriverMod.F90` | `f355490a01a40ad4d85c534ae9062caa1a7495b4e2eed0ce1bc225f0c818e1fa` |
| `NoahmpDriverMainMod.F90` | `5f49618fc821db561cd4ea82817d8cb056e1e1e643bf343e35c0a8eb22614c78` |
| `audit_w3_driver.py` | `bf7afcb0c78a561203915efedb79536bfdd8d3676f217d73fb0a356875c74564` |

Everything requiring compilation and execution remains unverified:

- Fortran preprocessing, syntax/semantics, explicit callback and nominal payload interfaces,
  `LOC` allocation identity, conditional OpenMP imports, WRF dependency order and same-archive
  linkage. No syntax-only compiler check was attempted.
- NVFORTRAN's handling of these two launches and the folded C6 procedure, including the prior
  duplicate nominal-LLVM-global defect and long-path identifier/warning issue. Status clearing
  moved to the host, but that is a source design choice, not a demonstrated compiler fix.
  W5 must compile changed OpenACC units without `-w`, require zero `NVFORTRAN-W`, and pin
  generated-loop counts and archive membership/order.
- Actual OpenACC attachment/deep-copy behavior for the IO parent and all allocatable components;
  correctness of the persistent SoA/list/state/payload mappings, allocator descriptor refreshes,
  device selection, synchronous updates, masks, cache invalidation and reallocation. Device
  allocation/launch failures are runtime failures, not recoverable Noah-MP column status.
- The complete WRF transfer ledger and its runtime visibility, including accumulated outputs,
  fields overwritten by WRF host mapping, inactive fields, halos, and snow bounds. The source
  inventory check is not the independent W4 residency gate or a race detector.
- Runtime exercise of all 27 capability controls and all supported-envelope inputs, actual
  nested-domain ownership, the outer surface-scheme null control, WRF-Hydro preprocessing, and
  host fallback under changing options, tables, masks, geometry and timesteps.
- Warning/fatal status injection before output commit, untouched input recovery, and upstream
  per-column replay results, including the possibility of an upstream fatal diagnostic. Neither
  the host nor GPU numerical result was compared in this task.
- Dedicated mixed-mask behavior: fractional/threshold sea ice, open water, glacier and urban
  fallback, first-step row ordering, offset I/J tiles, multi-row packed indexing, empty/all-water
  tiles, restart entry, year rollover, and multiple tiles/domains. The accepted one-row fixture
  cannot establish these WRF properties.
- G1 host/device comparisons on mixed/snowy fixtures, frozen output MD5 reproduction for this
  new driver, G2 clean WRF build/archive/link gates, G3 full-field model/null/fallback controls
  and 1x2/2x2 decompositions. The existing job 5824997 proves only the input S9GPU fixture;
  its `d6d92ffb318070873bbe224f5bc9fe5c` is not a W3 runtime result.
- Memory use, end-to-end cost of the conservative full IO synchronization and alternating-tile
  cache rebuilds, kernel occupancy/throughput, multi-rank GPU binding/scaling, and model speedup.

Separately, carrier generation, independent patch replay, promotion, and human installation
remain undone; these can be checked without a compiler and were not part of source installation
in this task. The documented recipe makes those later actions concrete. The W4 persistent IO
optimization and W5 Makefile/build integration remain their own tasks.
