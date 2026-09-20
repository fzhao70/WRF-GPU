# RRTMG column parallelism and transport optimization on V100

Date: 2026-09-17. Status: **EXECUTION IN PROGRESS; completion remains unproven.**

The original planning scope below is unchanged. Current execution evidence is in
[campaign status](control/campaign_status.md), [task ledger](control/task_ledger.json)
and [job ledger](control/job_ledger.json). Statements about the planning stage
describe the starting state, not the present execution state.

Campaign root:
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_v100_port_20260917`

The requested outcome is an isolated RRTMG implementation that addresses all four diagnosed bottlenecks, preserves numerical behavior, and demonstrates its performance on Casper V100 GPUs. The main checkout and the ongoing non-radiation Phase 15 campaign remain protected. This plan adopts Phase 15's source isolation, review and controlled-testing method; it does not join its patch stack or reuse its running allocations.

The deliverable of this planning step is this document and a task ledger. All source copies, harnesses, PBS scripts and results described below are future deliverables. Creating the plan does not launch the implementation campaign.

Scope is the existing standard RRTMG LW/SW chain (`ra_lw_physics=4`, `ra_sw_physics=4`, `BUILD_RRTMG_FAST=0`) and its supported configuration branches. Other radiation schemes and chemistry/FAST implementations are not implicitly covered by tests of these modules.

## 1. The four problems and the evidence needed to resolve them

These measurements come from the existing **Derecho A100** report, not a new V100 measurement. Its case is 250 x 250 x 60, four compute ranks and one quilting rank. The warmed radiation host range averages 3.7531 s/rank/call: SW solver 2.1672 s (57.74%), LW solver 1.2159 s (32.40%). Source and raw-counter inspection confirm the launch structure.

| ID | Problem | Planned changes | Required evidence |
| --- | --- | --- | --- |
| P1 | One-thread blocks waste 31 warp lanes. | Assign independent columns to `gang vector` iterations; use sequential per-column callees and exclusive scalar/scratch ownership. | Correct results at multiple supported vector lengths; actual multi-thread launch geometry and useful column coverage. |
| P2 | Long instruction/memory dependency chains are poorly hidden; both kernels use 255 registers/thread and LW has substantial local-memory traffic. | Improve scratch access across columns, reduce live state, and separate suitable solver stages while retaining arithmetic order. | Linked device-resource audit, per-stage V100 timing, traffic evidence where available, and clean end-to-end results. Lower register count alone does not establish improvement. |
| P3 | Current batches expose only about 500 SW / 1,000 LW columns in the primary case. | Tune solver batch capacity together with column mapping, with explicit memory accounting and invariant McICA streams. | Recorded grids, complete/partial chunk counts, memory peaks, exact batch-invariance checks, and matched V100 timing. |
| P4 | Most solver work remains serial spectral/vertical transport within each column. | First distribute independent full-column transport across lanes; then optimize measured SW/LW transport stages. Consider spectral-task decomposition only if significant transport time remains. | V100 attribution for `spcvmc_sw` / `vrtqdr_sw` / `reftra_sw` and `rtrnmc`; exact output comparisons and measured benefit for each adopted change. |

P1-P4 overlap; their potential savings must not be added. The vertical transport recurrences have real dependencies. Resolving P4 means improving and measuring the transport implementation, not declaring every level independent or removing required physics.

Evidence and constraints:

- [A100 Nsight report](../rrtmg_nsight_derecho_20260917/RESULTS.md): achieved occupancy 7.02% SW / 10.91% LW, roughly 21% issue-active scheduler cycles, below 1% peak DRAM throughput. Source samples identify transport hotspots; sample fractions are not routine wall-time fractions.
- [Accepted V100 ztdn experiment](../rrtmg_ztdn_20260916/RESULTS.md): pooling already removed SW device allocator calls. Preserve that improvement. Its existing binaries are evidence, not the new campaign control.
- [Earlier V100 LW batch experiment](../rrtmg_lw_colmax_20260913/RESULTS.md): 1024 was best among 512/1024/2048 for the previous mapping and a different case. Larger batches are not assumed faster; the new mapping justifies a new bounded experiment.
- [Overlap/RNG contract](../rrtmg_overlap_all/README.md): preserve both RNGs, all supported overlap modes, seed advancement, cloud ordering and host computations retained for numerical compatibility.
- The LW output copy already executes on the GPU and SW staging is already persistent. Reimplementing these completed changes is outside this campaign.

## 2. Baseline and strict isolation

Use the completed, frozen **source snapshot** at:
`../phase15_nsight_20260917/experiments/baseline/source/WRFV4.8.0/`.

Import an independent copy into this campaign before making any change. This is a source reuse decision, not a claim that the Phase 15 runtime acceptance has completed. Build and validate this campaign's own unchanged controls; do not depend on or change Phase 15's queued jobs.

Planning-time source identity:

| Item | Pinned identity |
| --- | --- |
| Root reference commit | `ec6c1eb32487823d977e9c842d0a1d6e98b3d9f4` |
| Phase 15 source-manifest SHA-256 | `cbc1da9d484532fe17d4c843ed8bcfd95ab26c77175003a9423c734ae0564319` |
| `phys/module_ra_rrtmg_sw.F` | `ca6348f98c292d53fe38207cea1bc549645729f40cbca0e7b9ff5d181c115514` |
| `phys/module_ra_rrtmg_lw.F` | `b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6` |
| Current `phys/module_radiation_driver.F` | `abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a` |

The SW/LW hashes were verified against both the main source and the frozen snapshot while writing this plan. At import, verify the complete manifest, driver identity, actual custom physics contents, instrumentation and source origin. A mismatch is investigated before selecting a baseline; never silently replace the reference with moving `HEAD`.

Isolation requirements:

1. Only this campaign root is writable for campaign artifacts. Each development/build/run attempt has its own narrower write scope and one owner.
2. Copy actual populated `phys/noahmp`, `phys/physics_mmm`, required dependencies and generated-source inputs. A root Git checkout or worktree alone does not capture the custom physics.
3. Source, generated includes, `.mod`, objects, archives, executables, scripts, namelists and runtime outputs must be independent files. No hard-link copies or writable symlinks back to main, Phase 15, historical RRTMG experiments, or another attempt. Input tables/datasets may be shared read-only with hashes.
4. Stage only manifest-listed build content. Do not recursively copy the repository and its diagnostics into a descendant of itself. Do not import an unrelated build's compiler products.
5. Resolve paths before writes. Audit `WRF_SRC_ROOT_DIR`, include/module/library search paths, Makefiles, generated links, `TMPDIR` and compiler/profiler caches. Any temporary scratch exception must be a unique job-private path recorded by the attempt, never another campaign's directory.
6. Keep CPU and GPU build trees separate. Every clean/build operation checks its campaign-root sentinel and working directory first. No Git reset, checkout, clean, submodule update, patch application or index changes in the protected main checkout.
7. Record protected source hashes and pre-existing differences before implementation, including `dyn_em/module_bc_em.F` and `share/module_bc.F`. Compare at import, review, build and integration checkpoints. Legitimate edits by the other agent are recorded separately; never restore main files to force a checksum match.
8. Freeze an attempt before a compiler, model or profiler consumes it. Repairs create a new attempt. Existing experiment artifacts are read-only evidence; no cancellation or reuse of another campaign's jobs/devices.
9. Integration occurs only under this campaign. Promotion to main is a separate future action, outside this plan.

Proposed layout; only `PLAN.md` and the initial ledger exist at the planning stage:

```text
rrtmg_v100_port_20260917/
  PLAN.md
  control/
    task_ledger.json
    job_ledger.json             # created before the first submission
    campaign_status.md
  baseline/
    source/WRFV4.8.0/           # immutable complete source import
    provenance/                # hashes, exclusions, inputs, environment
    build_cpu/WRFV4.8.0/
    build_gpu_v100/WRFV4.8.0/
    bin/                       # immutable controls and manifests
  harnesses/                   # owned copies of selected validation machinery
  candidates/<task_id>/
    TASK.md
    patches/
    review/
    attempts/a001/
      source/WRFV4.8.0/
      build_cpu/WRFV4.8.0/
      build_gpu_v100/WRFV4.8.0/
      bin/ runs/ logs/ results/
  integration/i001/             # fresh combined source/build/run trees
  reports/                     # P1-P4 dispositions and final evidence packet
```

## 3. The target execution model

Each horizontal column is one independent GPU loop iteration. Every mutable scalar belongs to that iteration, and every scratch element has one column owner. Device callees process that column sequentially, including its vertical recurrences and original spectral accumulation order.

Schematic only; the implementation must supply all audited private/reduction and data clauses:

```fortran
!$acc parallel loop gang vector
do col = 1, ncol
   call solve_column_seq(..., col, ...)
end do
```

- Remove the forced one-gang-per-column mapping when introducing the vector column loop. Merely changing the old `vector_length(1)` value is not this transformation.
- Sequential callees must not introduce nested vector ownership. Review the complete call graph, automatic arrays, module scratch, compiler loop decisions and reductions. SW is the first candidate; LW's existing `routine vector` chain needs an explicit sequential specialization or conversion.
- Audit scalar outputs such as layer indices, cloud flags and per-column error codes. Preserve the existing error aggregation and host fatal behavior. No shared descriptor or scalar may carry one column's state into another.
- Scratch is allocated outside device column routines and indexed by logical column identity. Retain `ztdn` pooling and all existing device residency/copy-out repairs. Keep `inatm` in its separate preparation kernel because this code records a backend failure when fused into the solver.
- Correctness must hold for compiler-default vector length and supported explicit lengths 32, 64 and 128. Length 1 is a diagnostic comparison where supported, not the performance target. A fixed width may ultimately be selected for performance, but must not be required for numerical correctness.
- Block and lane IDs never define RNG identity, physical column order, output indexing or pool capacity. A width change must change only scheduling/grouping.

### Mapping, batch size and layout must be designed together

With straightforward 32-thread blocks, 500 columns provide only 16 blocks; with 128-thread blocks they provide four. Record actual V100 SM count and compiler-generated grids. Removing idle lanes while leaving very small batches can still underfill the device.

Use staged small experiments, not an exhaustive full-model Cartesian sweep:

1. Prove ownership and exactness at the existing batch size.
2. In the radiation harness, compare old/new mapping at existing/larger safe capacity so batch effects can be distinguished from mapping effects. Initially consider existing, approximately 2048 and approximately 8192 column capacities; prune by the memory budget and actual tile size before allocating. These are exploratory capacities, not selected defaults.
3. Screen default/32/64/128 widths in that harness. Freeze a small set of correct promising configurations for full-model evaluation; validate the selected production default on a fresh holdout sequence.
4. Size pools using the actual radiation layer count, including added upper-atmosphere levels, not merely `e_vert`. Inventory persistent, staging, coefficient and non-RRTMG memory plus peak temporary workspace. Proposed admission ceiling: predicted total device working set below 80% of assigned device memory, with measured headroom verification. Host RAM is not extra GPU capacity.
5. Preserve McICA's global column order and seed advancement across chunk sizes. If enlarging outer stochastic batches changes streams, keep the original stochastic batching and explicitly stage owned inputs for a larger solver batch, or reject that variant. Never assume a deterministic solver makes its stochastic wrapper batch-invariant.
6. Test final partial chunks, dark-column compaction, pool growth and reuse. Preserve existing supported geometry/lifecycle guards; no new vertical-nesting support is implied.

For scratch layout, evaluate column-first or blocked storage so neighboring column threads access neighboring data. **Do not transpose `(level, column)` to `(column, level)` while retaining contiguous per-column dummy slices:** `array(col,:)` is strided in Fortran and may create temporaries or allocator calls. Change internal interfaces to whole owned pools plus a column index, or another demonstrably allocation-free representation. Preserve public WRF interfaces wherever possible. Audit the final linked device call graph after each such change.

## 4. Implementation sequence and ownership

Every task has a declared parent source manifest, write scope, patch, independent review, relevant oracle/model checks, and V100 timing comparison. SW and LW work may occupy separate trees, but only one writer owns a particular attempt. No concurrent edits to a shared RRTMG module. The implementation uses the agent configuration below; this planning step launches no agents.

### Agent model and work allocation

**Every task subagent must use `gpt-6-astra` with reasoning effort `high`, matching the Phase 15 implementation plan.** This applies to baseline/harness preparation, SW/LW implementation, independent review, build/test diagnosis, performance analysis, integration and final audit. If this configuration is unavailable, record the constraint; do not silently substitute another model or reasoning setting.

Use this explicit spawn configuration with a concrete task name and a self-contained task packet:

```json
{
  "model": "gpt-6-astra",
  "reasoning_effort": "high",
  "fork_turns": "none"
}
```

The session permits four concurrent agents in total: the coordinator and at most three subagents. Use a rolling queue of bounded tasks, assigning only tasks whose dependencies are ready. Suggested worker streams are:

| Stream | Work |
| --- | --- |
| SW | SW column mapping, scratch layout and transport candidates in its assigned private tree. |
| LW | LW ownership audit, sequential column mapping, live state and transport candidates in its assigned private tree. |
| Validation/review | Controls, targeted harnesses, independent patch review, completed-run analysis and audit as dependencies permit. |

These streams are scheduling roles, not permanent ownership of every listed task. A patch reviewer must be a different agent from its author; rotate or replace workers when needed. Every packet supplies the plan, parent source/input hashes, task dependencies, allowed write paths, protected paths, numerical invariants, required V100 checks and expected artifacts. No worker edits another worker's attempt or the main/Phase 15 sources.

The coordinator owns the task/job ledgers and integration order, checks returned evidence and dispatches the next ready work. A queued PBS job does not require an agent to remain occupied waiting. Serialize performance runs on verified private resources even when source/review workers proceed concurrently.

### Candidate sequence

The production patch scope starts with `phys/module_ra_rrtmg_sw.F` and `phys/module_ra_rrtmg_lw.F` in the private trees. Any required supporting source/build change is declared in the candidate manifest and reviewed for its dependent-object closure. Non-radiation physics and dynamics remain the common frozen control; optional diagnostic markers have separate probe identities.

| Task | Work | Problems | Dependency / exit evidence |
| --- | --- | --- | --- |
| BASE | Import/protect source; build and validate unchanged Casper CPU/GPU controls; establish current V100 timing. | All | Source manifests, stable controls, runtime exercise and null proofs. |
| ORACLE | Create retained-input radiation/transport harness and independent comparator. | All | Normal/no-FMA reference checks, GPU activity, guards and deliberate-error rejection. |
| SW_MAP | Column-vector SW mapping with sequential callees and explicit ownership. | P1, P4 | Width-invariant correctness, generated grids, initial batch-paired measurement. |
| LW_MAP | Audit/convert LW vector callees, establish sequential-column equivalence, then map columns to vectors. | P1, P4 | Repeated-call GLW/full-profile checks, error/scratch ownership, width-invariant correctness. |
| BATCH | Tune SW/LW solver capacities jointly with mapping and memory limits. | P3, P1 | Safe selected capacities, exact RNG/output invariance, partial chunks, measured V100 benefit. |
| SW_LAYOUT | Improve SW scratch access and shorten live state using whole-pool interfaces. | P2, P4 | No new device allocation; exactness; resource/traffic/timing comparison. |
| LW_STATE | Improve LW scratch access and reduce live state; separate suitable setup/transport/output stages if useful. | P2, P4 | No recreation of the old race; resource and total solver timing, including added launches. |
| SW_TRANSPORT | Optimize measured work in `spcvmc_sw`, `vrtqdr_sw`, `reftra_sw`. | P4, P2 | Exact intermediate/output comparisons; stage attribution and clean benefit. |
| LW_TRANSPORT | Optimize measured `rtrnmc` transport and its scratch lifetime. | P4, P2 | Exact clear/all-sky profiles and band totals; V100 attribution and clean benefit. |
| SPECTRAL | If needed, prototype independent `(column, g-point)` transport after the column design is measured. | P4, P3 | Reviewed dependency/reduction design and bounded workspace; own oracle and performance verdict. |
| INTEGRATE | Combine accepted changes in a fresh isolated tree; rerun combined correctness and performance. | All | Reproducible accepted patch stack and final V100 comparisons. |
| AUDIT | Independently recompute verdicts and document P1-P4 disposition and remaining costs. | All | Hash-pinned final packet, interpreted terminal jobs, protected-source check. |

Recommended order: BASE/ORACLE, then SW_MAP with a bounded batch experiment, then LW_MAP, then the selected BATCH configurations, then layout/state and transport candidates informed by their profiles. Validate and measure each coherent candidate before building on it. SW_MAP and LW_MAP may be developed independently against the same frozen control; combinations explicitly name both parents. Record both incremental benefit against the declared parent and final benefit against BASE.

Transport work starts with unchanged mathematics: reuse already-computed identical intermediates when equivalence is proved, reduce unnecessary scratch reads/writes, and separate dependency-free preparation from dependent vertical passes. Do not enable fast math, alter precision, change cloud physics or radiation cadence, fuse `inatm`, or change spectral reduction order as a shortcut.

SPECTRAL is a conditional deeper refactor, not an automatic requirement to materialize all g-points at once. Each `(column,g-point)` needs distinct mutable transport scratch; the current one-column workspace is reused sequentially and cannot be shared between simultaneous spectral tasks. Use bounded preallocated workspace, retain vertical dependencies, and reconstruct the legacy band/clear-sky accumulation order explicitly. An ordinary parallel floating-point reduction is not an exact substitute. Earlier widening attempts allocated excessive per-lane scratch and were slower. If exactness or capacity cannot be established, keep this task unresolved/rejected with evidence and report the remaining P4 cost honestly.

## 5. Casper / V100 build and runtime contract

All future compilation, GPU correctness, performance and integration runs use the Casper scheduler and V100 hardware. A100 measurements motivate the work but are never the V100 speedup denominator.

- Starting recipe: `ncarenv/25.10`, `nvhpc/25.9`, `openmpi/5.0.8`, `netcdf/4.9.3`, `WRF_GPU_ARCH=v100`, CUDA 12.9, cc70, line information and managed memory; use the Casper host target appropriate to the allocation. Verify availability and actual compiler/link lines at implementation time. Baseline and candidate use identical flags/libraries. The primary real case uses `em_real`; full builds use `-j 1`.
- Read [the build contract](../../README.GPU.md) and [universal port gate](../../project_docs/reviews/UNIVERSAL_PORT_GATE.md). Compile changed OpenACC sources without suppressed warnings; inspect NVVM errors, ignored make errors, missing objects and actual kernels. Exit code zero alone is insufficient.
- Each experiment restores a campaign-owned immutable archive, replaces only its declared SW/LW members, and performs a link-only operation with the canonical link command. Preserve archive order and pin object identities. If a module-interface change forces other objects to rebuild, enumerate that closure and review the deviation before treating the experiment as controlled; never substitute stale `.mod` files to force a one-object comparison.
- New runtime jobs request V100 resources explicitly, with four compute ranks plus one quilt rank for the primary case. Verify physical GPU UUIDs, allocation membership, unique compute-rank mapping, memory capacity and actual GPU architecture. Do not inherit or overwrite another allocation's `CUDA_VISIBLE_DEVICES`.
- Performance runs are serialized on a verified private allocation, with equivalent CPU/MPI binding and environment. Check distinct PBS job IDs and GPU processes, not the number of per-slot scheduler entries. Record clocks, power/thermal state and memory before/after each run using identical monitoring settings.
- Create `job_ledger.json` before submitting anything. Record source/script/binary hashes, resources, job ID, attempts, outputs and terminal outcome. Avoid duplicate submissions and never change an active attempt.

## 6. Correctness: prove ownership and preserve the numerical contract

Exactness is the default. No tolerance widening, fast-math switch or post-result numerical threshold is part of this plan. A nonexact result triggers diagnosis; it does not become acceptable because a whole-model error appears small.

Use the project's G1 oracle, G2 controlled build, G3 model and G4 independent audit. For each candidate compare against both its immutable parent and the frozen baseline as appropriate. Keep normal and no-FMA codegen comparisons separate. Changing GPU mapping must also preserve the corresponding CPU behavior.

### Targeted coverage

Build a compact branch/edge-case matrix; do not multiply every dimension into unnecessary full-model runs:

- Single/tiny columns and widths around warp/block boundaries: 1, 7, 31/32/33, 63/64/65, 127/128/129, current batch sizes, and capacity minus/equal/plus one. Use asymmetric, spatially varying inputs to expose column aliasing.
- Valid shallow, primary-case and deep radiation profiles, including actual added atmospheric levels; first call, at least four repeated calls, capacity growth and later smaller batches, and scratch/halo sentinels. Unsupported geometry changes must retain the baseline's documented rejection behavior.
- Daylight, night and mixed daylight columns; clear/fractional/overcast clouds; clear/all-sky differences; active liquid/ice/snow and supported aerosol branches. Include solar-angle boundaries and supported optical-property switches.
- Both RNGs and the retained 14 meaningful overlap/RNG/decorrelation configurations when exercising batching and the completed solver chain. Compare seeds, stochastic cloud realizations and physical-column ordering as well as final radiation fields.
- Default and explicit supported vector lengths for the same logical inputs. For full-model acceptance, at least two distinct explicit widths plus the compiler default must exercise recurring radiation; width 1 is an optional diagnostic.
- Compare flux/heating arrays at every level, surface/TOA diagnostics, owned scratch when meaningful, error codes, and untouched regions. Include the LW repeated-call failure signature: GLW or interior levels silently becoming zero while OLR appears normal.
- Negative controls must demonstrate detection of distinct defects: a column-slot alias, a missed final partial column/level, and a changed transport boundary/constant. Pin mutant and comparator identities.

For new scratch and ownership code, include small targeted memory/race checks with the tools supported on the allocation. Treat sanitizer evidence as supplemental; exact repeated-call and guard tests are mandatory even if a sanitizer reports no issue.

### Whole-model coverage

1. Primary all-water 250 x 250 x 60 case, WSM6, repaired YSU, Noah-MP, standard RRTMG LW/SW, `dt=40 s`, `radt=5 min`, 60 steps. Match 2x2 decomposition and four compute ranks plus quilting.
2. Correctness outputs must cover initialization and states after the first and multiple subsequent radiation calls, including the final state. Use a dedicated, identical high-output correctness fixture across arms. Do not reuse a fixture whose last output precedes the calls being claimed as validated.
3. Radiation-off null control, LW-only and SW-only isolation where supported, synthetic night and mixed daylight. Do not require a night SW field to be positive; verify its prescribed zero/update behavior and preservation of fields outside its ownership.
4. Nonuniform cloudy land or mixed-surface case, plus 1x1, 1x2, 2x1 and 2x2 decompositions with valid inputs. Compare baseline/candidate on each matched decomposition; cross-decomposition bit identity is claimed only where already supported by the baseline RNG contract.
5. A larger/deeper retained fixture, such as the existing nominal 400 x 400 x 100 case, to exercise memory and longer columns. Verify its actual dimensions and radiation layers. Include split restart versus continuous execution if persistent lifecycle or invocation state changes.

Compare every variable and every declared history/restart record, shapes, timestamps, metadata and raw values, including signed zeros and integer/character fields. Assert finite physical fields and reject used fill/missing data. Exercise proofs report spatially varying fluxes/heating and cloud effects in appropriate fixtures, actual radiation call counts and device launches. Null/masked branches have their own expected behavior.

Candidate GPU versus unchanged GPU and candidate CPU versus unchanged CPU are explicit comparisons. Preserve the established host/device RRTMG oracle contract under each codegen; unrelated CPU/GPU full-model differences must be characterized in BASE and cannot be silently attributed to or forgiven for the new candidate. Nonexact incremental comparisons remain unaccepted.

## 7. Performance and attribution

First establish a new unchanged V100 baseline. The old A100 report, the earlier pre-pooling V100 executable and the other agent's changing candidates are not timing controls.

For finalists, use unprofiled baseline/candidate order **B C C B B C C B** on matched resources. Discard startup steps 1-3. The primary run has 60 steps: **57 scored steps (4-60), with 7 radiation steps (9,17,25,33,41,49,57) and 50 ordinary steps** when the confirmed cadence is STEPRA=8. Determine radiation membership from actual scheduling/markers, never from a timing threshold. Keep step 33 and other naturally slower valid calls; exclude runs only using predefined integrity/contamination criteria.

Freeze performance inputs and output cadence before measuring. Retain the primary 20-minute history interval identically across arms; identify its output steps separately. Correctness and high-output diagnostic runs are separate from the clean timing fixture.

Report distinct quantities:

- Radiation-timestep median and sum in the scored window. These timesteps include other physics and dynamics.
- Complete scored-window sum/mean, including radiation and output activity; complete launch time including initialization and quilting drain.
- Ordinary-step median, with output-step inclusion/exclusion stated, and a radiation-off clean control for unintended regressions.
- Solver/radiation phase times from separate attributed runs, rank mean and maximum, per-rank launch counts/grids, transfers and memory high-water marks. Never add overlapping waits, page-fault service and kernel time.
- Per-run results, median of run medians, minimum/maximum, and the larger within-arm repeat span. An effect inside that span is unresolved, not an improvement.

Correctness acceptance and optimization selection are separate: a correct change with no resolved benefit is retained as evidence, not automatically selected. Adopt a performance candidate only with reproducible benefit in its target and no unexplained material regression in the complete scored window. Report ordinary-step and memory tradeoffs even if the total improves. Confirm the selected configuration in fresh runs after tuning.

Casper previously denied Nsight Compute counters (`ERR_NVGPUCTRPERM`). Use valid Nsight Systems traces, compiler reports and final linked sm70 resource/call-graph audits where available. Check counter availability once on the actual allocation; do not repeatedly retry a permission denial, change driver permissions, or move acceptance to A100. Distinguish static register/stack/spill information from measured dynamic local traffic/occupancy. Missing counters do not block sound exactness or clean timing evidence, but limit mechanism claims.

Separate clean, lightweight timeline and UVM-fault runs and quantify their overhead. If temporary fine-grained markers are needed, use a distinct probe executable with a field-exact bridge to the timed executable. Score complete solver stages as well as kernels so a register-saving split cannot hide extra launch or intermediate-memory cost.

## 8. Integration, completion and reporting

After separate review and validation, apply selected patches to a fresh integration copy. Resolve conflicts there, rebuild on Casper/V100 and repeat the combined correctness and final performance checks. Individual speedups do not prove the combination's speedup. A later combination with the non-radiation Phase 15 patches requires its own baseline and validation campaign; neither tree is modified by this plan.

The final report must give one evidence-backed disposition for **each P1-P4**, identify what improved, and quantify remaining transport and memory costs. A candidate can be rejected or a deeper approach deferred with evidence, but a problem that remains material must be reported as remaining. Do not claim all four solved merely because all planned patches were authored.

An integrated improvement may be delivered as a partial result. If a required P1-P4 investigation or remedy remains unresolved, the overall four-problem objective stays **PARTIAL** even when that patch stack has passed its own checks.

Completion requires:

- All adopted changes pass their declared oracle/build/model/audit checks and the multi-width correctness contract.
- An immutable integrated V100 source/patch stack, compiler/configuration/input manifests, binaries and reproducible clean timing results exist entirely under this campaign.
- The independent auditor re-reads raw comparison/timing records, catches corrupted identity/comparison fixtures, and verifies that timed binaries are the validated binaries. Each stage pins the preceding stage's artifacts.
- Every task has a recorded disposition and every submitted job a terminal interpreted outcome; queued runs and unfinished validation are not completion.
- Protected-source checks find no campaign-attributable mutation outside the allowed paths; legitimate concurrent work is documented without overwriting it.
- The final packet links correctness, performance, resource/launch evidence, unresolved limitations and P1-P4 dispositions. No main-source promotion occurs.

Useful starting references: [Phase 15 isolation/implementation method](../phase15_nsight_20260917/NONRADIATION_BOTTLENECKS_RANKED.md), [universal port gate](../../project_docs/reviews/UNIVERSAL_PORT_GATE.md), [V100 ztdn evidence and harness](../rrtmg_ztdn_20260916/RESULTS.md), [A100 source/counter attribution](../rrtmg_nsight_derecho_20260917/RESULTS.md), [overlap/RNG validation](../rrtmg_overlap_all/README.md), and [Casper counter limitation](../rrtmg_ncu_20260917/RESULTS.md).
