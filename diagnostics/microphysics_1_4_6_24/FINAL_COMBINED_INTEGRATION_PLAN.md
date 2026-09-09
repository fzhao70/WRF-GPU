# Final combined microphysics integration handoff and gate

Status snapshot: **2026-08-16 11:00 MDT**.  This document records completed
work, evaluation results, active work, rejected/superseded evidence, and the
remaining integration procedure.

Overall disposition: **THE ADMISSION LAYER IS CLOSED; THE COMBINED BUILD IS NOT
YET RUN, AND NOTHING IS LANDED.**  Kessler, WSM5, WSM6 and corrected WSM7 have
each individually completed direct, controlled-build, calibration,
fresh-acceptance, performance and durable-reference gates.  The RRTMG LW/SW work
exposed a deterministic mixed-periodic rank-2 boundary defect outside the
radiation outputs; the privately repaired `module_bc` + RRTMG build (5571391)
closed PASS and **all five repaired consumer gates were rerun from scratch on
2026-08-15 and closed PASS**.  As of 2026-08-16 all five packets are published
and audited, all 16 source-ledger rows are final, the four-packet ledger binding
passes, and both the 26-record prerequisite manifest and the combined runtime
references are rendered, audited and pinned into the build script.

**What is still unproven is the only thing that matters next:** every result
above comes from a binary in which a single scheme changed.  No executable has
ever contained all four microphysics schemes, the RRTMG port and the `module_bc`
repair together.  That is the private combined build, and it has not been run.

Live-tree status, stated exactly.  `phys/physics_mmm` remains the
parent-repository mode-160000 gitlink and none of the accepted microphysics
candidates has been landed; live `share/module_bc.F` is still upstream baseline
`61b9235004b2a7799faabaa928276af8a7ef2e4672619c8ad120c857461301ad`, so the
boundary repair exists in evidence but not in runnable code.  Two live-tree
changes have been made deliberately and are recorded below: RRTMG step 18 was
committed as `ae17b88` (it was already validated and had been sitting
uncommitted), and `run/CAMtr_volume_mixing_ratio` was converted from a tracked
symlink to a byte-identical physical copy so the runtime-reference renderer
would accept it.

## Executive completion table

| Component | Direct oracle | Controlled build | Calibration | Fresh acceptance | Performance | Current evaluation |
| --- | --- | --- | --- | --- | --- | --- |
| Kessler, option 1 | PASS, 5565742 | PASS, 5565778 | PASS, 5567027 | PASS, 5567451 | PASS, 5567563 | Individually accepted; combined gate pending |
| WSM5, option 4 | PASS, 5568734 | PASS, 5569394 | PASS, 5571042 | PASS, 5571198 | PASS, 5571396 | Individually accepted; combined gate pending |
| WSM6, option 6 | PASS, 5565443 | PASS, 5565572 | PASS, 5566178 | PASS, 5567501 | PASS, 5567895 | Individually accepted; combined gate pending |
| WSM7, option 24 | PASS, 5567442 | PASS, 5567561 | PASS, 5567898 | PASS, 5571039 | PASS, 5579776 | Accepted in the ledger 2026-08-15; combined gate pending |
| RRTMG LW/SW + `module_bc` | Direct module-boundary oracle PASS | PASS, 5571391 | N/A | PASS — gate 5579822, matrix 5580381, decomposition 5579824, boundary 5579826 | PASS, 5579825 | Five repaired gates closed, six-record packet published, all eight ledger rows accepted 2026-08-16; combined gate pending |

“Individually accepted” means the isolated scheme chain is closed and its
physical reference packet is valid.  It does not mean the scheme is landed or
that the combined options 1/4/6/24 executable has passed.

## Completed microphysics work and evaluation

### Kessler, option 1

- Accepted source:
  `diagnostics/microphysics_1_4_6_24/kessler_wrf_build_job5565778/sources/module_mp_kessler.candidate.F`,
  SHA-256
  `cb4a7543fc0a0c1ec38d21d754f100c1f8e90d72f3a190e818bfabaa4f5e1dca`.
  The GPU branch uses a compiler-safe rounded multiplication for the shared
  precipitation increment; host behavior and public interfaces remain pinned.
- Direct normal/strict GPU and host oracles, five-arm controlled WRF build,
  15-run calibration, independent no-margin policy freeze, fresh 15-run
  acceptance, repeat/dry/context checks, and separated performance all PASS.
- Natural warm baseline/fixed GPU output is all-variable and literal exact.
  The separate correction-stress fixture changes exactly 25 final-record
  `RAINNCV` cells, every corrected value is greater than baseline, and every
  other field/record including `RAINNC` is bit-exact.  The raw input oracle
  independently preserves `QVAPOR + QRAIN` bit-for-bit.
- Performance 5567563 keeps the correction and port estimands separate.  The
  correction B-to-G ratio is 0.998316 (-0.1684%), smaller than the baseline run
  range and therefore interpreted as **no measurable correction cost**, not a
  speedup claim.  The port H-to-G ratio is 0.626635, or 1.595824x and
  -37.3365%.
- Durable physical packet:
  `diagnostics/microphysics_1_4_6_24/kessler_wrf_result_reference_job5567563.json`,
  SHA-256
  `b8766e50f08ce1d88fda08a822771aa3d428f5e825ddbe3b809557dabfed41ad`.
  Its independent packet audit is
  `final_combined_integration/kessler_result_reference.audit.json`, SHA-256
  `ad4851718bf9c8519744812bcd16171b4ca63959713eaa12a8d5a50edea06b60`.
  All five phase records and eight runtime files are physical, non-symlinked,
  hash-matched, and contain their required terminal literals.

### WSM5, option 4

- Accepted corrected source:
  `diagnostics/microphysics_1_4_6_24/wsm5_fixed_wrf_build_job5569394/sources/frozen_inputs/wsm5/module_mp_wsm5.candidate.F`,
  SHA-256
  `1624e24aabda0522729ac5c67a1232fa2be0e70f73a1b266af1c3431cbceddc3`.
  The correction restores the reference REAL temperature
  divide/store/multiply/store round trip before the flattened radius launch.
- Corrected direct V100 gate, six-arm same-build controlled producer, 44-run
  calibration, independent no-margin freeze, fresh 44-run acceptance, and
  separated performance all PASS.  Strict same-build pristine-control versus
  fixed-host source attribution is literal/all-variable exact in both warm and
  cold regimes.  Normal pristine-versus-port host is deliberately retained as
  context only because normal compiler FMA/layout changes are not a valid
  source-attribution oracle.
- Direct normal/strict warm and expanded-cold fixtures pass activation,
  repeats, grouped/chunk execution, source isolation, resource, and launch
  gates.  The rejected implementation's cold error was isolated to `RE_SNOW`;
  the corrected strict pristine/fixed streams are literal exact.
- Performance 5571396 reports reference-to-candidate ratio
  0.5017317302, speedup 1.9930969873x, and -49.826827% elapsed time.
- Durable physical packet:
  `diagnostics/microphysics_1_4_6_24/wsm5_fixed_wrf_result_reference_job5571396.json`,
  SHA-256
  `20f40276194f363cd09c4be559faa1bd4d1627dcd6d879acb27b5917ee6151c0`.
  Its independent packet audit is
  `final_combined_integration/wsm5_result_reference.audit.json`, SHA-256
  `857e0d0bdd85e9b132e8d03a4c9cdb84830c47523776644b591e8552793c40ca`.
  All five phase records and 13 runtime files are physical, non-symlinked,
  hash-matched, and contain their required terminal literals.

### WSM6, option 6

- The accepted source is a three-file wrapper/core/effectRad bundle.  Its
  durable bundle manifest is
  `diagnostics/microphysics_1_4_6_24/wsm6_accepted_source_bundle_build5565572.sha256`,
  SHA-256
  `1d132e601c37640c11cd56f12bfdb2c92927193e9163f6fb4ef59e2db6487648`;
  all three listed source hashes replay exactly.
- **Bundle reissued 2026-08-15 (paths only, content unchanged).**  The bundle
  originally named the job-tagged evidence copies under
  `wsm567_wrf_build_job5565572/sources/frozen_inputs/wsm6/`, while the source
  ledger names the authoring copies under `wsm567_wrf_build/frozen_inputs/wsm6/`.
  Both sets are physical files, byte-identical, and hash to the same three
  values `619d2002…`, `31caf5e5…`, `118befbd…`; the authoring copies are also
  covered by `wsm567_wrf_build/FROZEN_INPUTS.sha256`.  Because
  `check_scheme_packets_match_source_ledger.py` compares bundle rows to ledger
  rows as exact path strings, the two conventions could not both stand.  The
  bundle was reissued to the ledger convention so that all four schemes cite the
  candidate in its authoring directory.  **No source content changed and no job
  was rerun.**  Superseded hashes, retained for traceability: bundle
  `e2eccd7472c7f8ca72a20395887e8d3a8a1800f55a3c155a67f00d148ab97ff0`
  (kept as `…sha256.superseded_20260815`), packet
  `893bd5031579d2234db0965e5e60f1b810a1b7aa99917821bb43983a82b32312`, audit
  `469ed49f09ce7f5f7f932ca13f610cb10176b7b92f75c59c7a3313bbc8342e23`
  (kept as `…audit.json.superseded_20260815`).
- Direct V100 oracle, the 15-arm/25-selected-object producer 5565572,
  corrected 40-run calibration, independent no-margin freeze, fresh 40-run
  acceptance, and performance all PASS.  The accepted jobs verify radii,
  radar, precipitation, all eight radius launch regions, rank/context
  comparisons, same-arm repeat exactness, telemetry, and source-scope rules.
- Performance 5567895 reports the port H-to-G change as 2.86868x
  (-65.1408%) and the correction B-to-G change as 1.22220x (-18.1800%).
- Durable physical packet:
  `diagnostics/microphysics_1_4_6_24/wsm6_wrf_result_reference_job5567895.json`,
  SHA-256
  `365c15eb883798ea6944435e9d513cf1bd3ec14b436a60ccc5467117a03f816b`.
  Its independent packet audit is
  `final_combined_integration/wsm6_result_reference.audit.json`, SHA-256
  `44038614a756ca4ab03be03c75cb8ee0ba6553076593b438b121e55bef7f7580`.
  All five phase records and 13 runtime files are physical, non-symlinked,
  hash-matched, and contain their required terminal literals.

### Corrected WSM7, option 24

- Proposed corrected source SHA-256:
  `a02692c94611cf17c2c97061bbf8c098030fb783a9551aba4f9f15502aa05649`.
  It explicitly materializes `temp_l=th*pii` before the cold supersaturation
  calculation, reproducing pristine reference rounding.
- Direct V100 job 5567442 and its independent 237-file audit PASS.  Corrected
  five-arm producer 5567561 PASS with 41 kernels, 46 device functions, maximum
  130 registers, and zero stack/local memory.  Corrected 40-run calibration
  5567898 and its no-margin policy freeze PASS.
- Fresh acceptance 5571039 is running.  At the snapshot it has 31/40 run
  directories: all warm, all normal-cold, and strict-cold ranks 1 and 2 are
  complete; strict-cold rank-4 host is active.  The eleven completed
  frozen-policy TSV strata are byte-identical to calibration.  The latest
  strict-cold rank-2 table SHA-256 is
  `3e213a4f96cf0c57042e83633a2c6711672e91bab786cb984b709428be230e65`:
  412 field-records, 45,580,494 values, 37 changed records and 17,396,693
  changed values, all within exact no-margin bounds.  The preceding rank-1
  table SHA-256 is
  `45ac6fb8fc80e2d10f9bae8dce4f9f295de647020cfdcbbd37b59db6bc4b9177`.
  The 20:47 validation sweep covered 54 active comparison/activation JSONs and
  found no unintended failure.
- The direct-reference wrapper is
  `diagnostics/microphysics_1_4_6_24/wsm7_direct_job5567442_reference`.
  Its `manifest`, `retained.sha256`, and `job.log` hashes are respectively
  `2b911e8e337c3c35ae9da1234f8e5c564ef4fd4b2eb2a0d9f24e6f603f114b72`,
  `d5b2f084fb730c0f9c5f5819e38ac14bbb2ea39cbdcba5f63a71c265854337a2`,
  and `8e9b21c1b4a6fabefb0c488a7cd438ce521c2c83dd9a54c5c990f62b108eddd0`.
- **2026-08-15 closure.**  Acceptance 5571039 finished `WSM7 FIXED WRF
  ACCEPTANCE PASS` with 40/40 runs, and its independent audit
  `wsm7_fixed_wrf_acceptance_audit_policy5567898_job5571039.json`, SHA-256
  `5b54e9dd83c9f92f0c76e8c877e860750a2dcd9996a72c6c7a75bc4943437364`, is
  `WSM WRF ACCEPTANCE AUDIT PASS scheme=7 files=884 strata=14
  field_records=5768 values=638126916`.
- Fresh scheme-separated performance 5579776 PASS on one four-V100-SXM2-32GB
  node, 720-step cold/hail fixture, steps 4--720 scored, host/GPU/GPU/host
  interleaved twice plus two profile runs.  The single port estimand
  (candidate host versus candidate GPU) is reference-to-candidate ratio
  **0.2762121212**, speedup **3.6204059243x**, **-72.378788%** elapsed time.
  Host and GPU run-median floors are 0.39198 and 0.10925 s; the two blocks
  agree at -72.343% and -72.330%, and the effect is about 40 times the larger
  (host) 0.00700 s repeat span.  Its independent audit
  `wsm7_fixed_wrf_performance_audit_policy5567898_job5579776.json`, SHA-256
  `9f4fb91fb15fe2b23d48795ff8b30ed96679c631ab7bb587460cf113d48e1261`, is
  `WSM WRF PERFORMANCE AUDIT PASS scheme=7 files=302 runs=8 profiles=2
  timing_rows=5760` and re-verified 884 acceptance, 210 build, and 78 policy
  files.
- Durable physical packet:
  `diagnostics/microphysics_1_4_6_24/wsm7_fixed_wrf_result_reference_job5579776.json`,
  SHA-256
  `9ce13d69ee26ae771342f99ccf680f85f1d23c2bded142c1ba70dc2fc4810ca6`.
  Its independent packet audit is
  `final_combined_integration/wsm7_result_reference.audit.json`, SHA-256
  `d19764293cf735662195a03975c096fa05d30db415119a0280988d5689e7a182`.
  All five phase records and 13 runtime files are physical, non-symlinked,
  hash-matched, and contain their required terminal literals.
- The isolated WSM7 chain is therefore closed.  It is **not landed**, and the
  source ledger still carries `wsm7` as
  `direct-and-producer-pass-wrf-pending`; flipping that row to `accepted` is
  the next deliberate gate transition and has not been made.

## RRTMG overlap and mixed-periodic boundary evaluation

### What passed before the boundary defect was found

- Controlled selected-LW/SW-only producer 5567888 PASSed its clean build,
  module/interface, archive-ordinal, link, codegen, resource, and provenance
  gates.
- Normal reference gate 5570562 PASSed all 92 frozen rows.  The apparent
  `radshort` internal FAIL rows are the intentionally frozen historical
  signature; the gate required that exact signature and an empty row diff.
- All-14 strict matrix 5570561 PASSed: 14 configurations, 56 H/L/S/B runs,
  42 direct numeric-exact comparisons, 42 transitive rows, 84 literal PASS
  rows, 14 nonvacuous activity records, and all sensitivity checks active.
- Separated performance 5570563 PASSed and has a verified post-close
  provenance supplement.  These results remain valid evidence for their stated
  rank-4 scope, but they do not override the decomposition failure below.

### Blocking result and diagnosis

- Representative decomposition 5570596 PASSed `c1_r1_d0` at ranks 1/2/4 but
  failed `c5_r0_d1` at rank 2.  H/B differed only in final-record `QRAIN`:
  53/970,299 cells, maximum absolute difference `2.53520e-22`; the other 193
  numeric fields and every saved radiation/tendency field were exact, and H/B
  activity fingerprints matched.
- No-delete forensic job 5571029 proved deterministic endpoint repeats:
  H1=H2 and B1=B2, S=B exactly, and all retained differences were `QRAIN` only.
  The first H/B divergence appeared at minute 5 as positive float32 subnormals
  at the outer north/east periodic corner, then propagated to 80 values over
  minutes 5-8.  There were zero saved-radiation or other changed fields.
- Synchronization discriminators did not change the signature:
  `NVCOMPILER_ACC_SYNCHRONOUS=1` and `CUDA_LAUNCH_BLOCKING=1` reproduced it
  exactly.  Radiation-off 1x2 H/B was literal/raw-bit exact, and radiation-on
  orthogonal 2x1 H/B was exact across all 194 fields.  This ruled out a launch
  race and simple link-layout-only drift and isolated a radiation-call-
  conditioned exposure of asymmetric mixed-periodic corner state.
- Source tracing found the uncovered X sweep over Y halos in
  `share/module_bc.F` when Y is MPI-decomposed.  The official WRF source is
  byte-identical here; an older upstream corner fix did not cover this mixed
  orientation.

### Repaired boundary oracle and active controlled build

- Live `share/module_bc.F` remains unchanged, SHA-256
  `61b9235004b2a7799faabaa928276af8a7ef2e4672619c8ad120c857461301ad`.
  The frozen private candidate is
  `diagnostics/rrtmg_overlap_all/module_bc_corner_oracle_smoke_v3/candidate/module_bc.F`,
  SHA-256
  `44e322e963ada9d87d52c4612a9d6be0172d8a58332e01760daf4a89c6aab355`;
  the patch SHA-256 begins `02460da2`.
- The direct compiled oracle PASSed: all 16 unaffected case-variable outputs
  are byte-exact, all eight mixed outputs change exactly the intended 272
  X-halo x outer-Y-halo targets, there are no extra/interior changes, public
  consumer ABI/sections/relocations/symbols are unchanged, and three independent
  negative mutations are rejected.  Its 230-entry evidence bundle verifies.
- **Repaired controlled builder 5571391 CLOSED PASS.**  `scheduler_state=F`,
  `exit_status=0`, walltime 01:35:37.  Its independent post-close audit
  `diagnostics/rrtmg_overlap_all/overlap_build_post_close_audit_5571391/POST_CLOSE_AUDIT.txt`
  ends `RRTMG_REPAIRED_BUILD_POST_CLOSE_AUDIT: PASS` and verifies 6 controlled
  arms, 584 archive members per arm, 3 selected and 581 nonselected physical
  ordinals per arm, one common `module_bc` object across arms, 7 main-only
  relinks with **0 relink compile commands**, 23 native consumers, 76 semantic
  ELF evidence pairs, 24 build-bundle entries and 780 provenance entries.
  Manifest SHA-256 `7948000bca62dd7526a2228b9a8895b5e1472cb91324b8f90b7a72aa02521ab3`;
  build bundle `24bd9cbce12b466a46c4c7e85a028432b070d36e4995b49273e7feab87aa95c9`.
- Retained candidate `module_bc.o` SHA-256
  `d0c37e32b0ecc3a9f970cd799b97f143b5da130ed5936a1dd48527485e8b773e`
  and `.mod` SHA-256
  `a294950686e263476da32ec1cd17ea8a8c3a3ad0982b51b45569bddba1e3009a`.

### 2026-08-15 — all five repaired consumer gates CLOSED PASS

Every gate was rerun from scratch against build 5571391; no 5567888 result was
reused.  Each script carries `EXPECTED_BUILD_TAG=5571391` and its own frozen
self-SHA, supplied at submission.

| gate | job | result |
|---|---|---|
| normal 92-row production gate | 5579822 | PASS — 92/92 rows byte-identical, reference and test row hash both `954c312a…cedd485`, empty row diff |
| dedicated 1x2 boundary acceptance | 5579826 | PASS — reference `0b23b8d7…446b73f` |
| ranks 1/2/4 strict decomposition | 5579824 | PASS — 9/9 H/B comparisons numeric-exact and literal |
| separated performance | 5579825 | PASS — 14 configs, 56 runs |
| all-14 strict matrix | 5580381 | PASS — 42 exact comparisons, 84 literal pair checks |

- **Normal gate 5579822.**  The `radshort`/`radcloud` internal FAIL rows are the
  intentionally frozen historical signature; the gate asserts
  `gate_rc -eq 1` and would abort if the legacy harness had *passed*.  Default
  `cldovrlp=2`, `rrtmg_irng=0`, `idcor=0` verified active in both radiation
  cases' `namelist.output`.
- **Boundary 5579826.**  `nproc_x=1, nproc_y=2` asserted at runtime,
  `run_minutes=8`, exactly the minute-0/minute-8 records, config `c5_r0_d1`.
  Two independent runs: 194 matching numeric variables,
  `EXACT_COMPARISON: PASS field-records=388`, literal `cmp` identical, identical
  activity JSON, matching fingerprints `LW 5a45ac17…`, `SW 5c0ac310…`, with
  490,050 fractional CLDFRA points and 9,801 nonzero LW and SW cloud-effect
  points.
- **Decomposition 5579824.**  3 high-risk configurations x 3 rank counts x H/B =
  18 runs.  All 9 H/B pairs are numeric-exact **and** literal, including
  `c5_r0_d1` at rank 2 — the exact row where pre-repair job 5570596 stopped.  H
  and B produce byte-identical outputs at every rank.  Cross-rank diagnostics
  are retained without acceptance: 1-vs-2 `DIFFERENT`, 1-vs-4 numerically
  `SAME`, **identical before and after the repair and identical between H and
  B**, so that residual is an upstream decomposition property, not a port
  defect.  The repair did change rank-2 values, as expected.
- **Performance 5579825.**  `irng0_vs_pre18`: 7.32568 → 2.23298 s,
  **-5.09271 s (-69.518%)**, 7/7 resolved.  `irng1_vs_host_oracle`:
  7.15264 → 2.21296 s, **-4.93969 s (-69.061%)**, 7/7 resolved.  No mixed-RNG
  aggregate is emitted.  **Read with the default path in view:** `c2_r0_d0`
  (`cldovrlp=2, irng=0`, already ported before step 18) moves only **-0.766%**,
  inside noise; the ~70% gains belong to the overlap modes and `irng=1` that
  were previously host-only.  Activity fingerprints match between reference and
  production for every config.  **One contaminated row:** `c5_r0_d1` has
  reference MAD 0.57024 s and a 1.14790 s repeat floor with blocks disagreeing
  at -6.38964 vs -7.54126 s, because the job shared casper30 with decomposition
  job 5579824 for most of its window.  Its effect still exceeds its own inflated
  floor, and the other 13 configs agree to within ~1-2%, but do not quote
  `c5_r0_d1` alone without a rerun on an unshared node.
- **Strict matrix 5580381.**  14 configurations, 56 runs, 224 `rsl.out` and 224
  `rsl.error` logs, 42 numeric-exact comparisons at 2,522 field-records each, 84
  literal pair checks, 66 sensitivity rows, 15 input-contract files.  Ran
  2:16:04, matching the 2:14:42 reference run.  **Two earlier attempts were
  discarded for scheduling reasons, not science:** 5579823 was killed at
  walltime 10846 s vs its 10800 s limit with 36/42 done and zero failures, and
  5580088 was deleted after reaching only 6/42 in 3:17 while sharing a node.
  Neither produced a verdict and neither is cited as evidence.

## Significant rejected and superseded evidence

All of these artifacts are retained for diagnosis but are excluded from final
admission:

- Kessler calibration 5565674 failed a shell `set -u` local-declaration bug
  before science.  Job 5566126 correctly showed that the natural warm fixture
  did not activate the correction; the accepted 5567027 chain added a separate
  stress fixture and bit-scope oracle without widening natural-output rules.
- WSM5's earlier cold implementation changed `RE_SNOW` because it skipped the
  reference temperature round trip.  Calibration 5570877 also incorrectly
  treated normal pristine/candidate host as an exact source gate; 5571042
  corrected the contract while retaining normal context.  Performance 5571390
  stopped before timing because the audit was stored at the wrong physical
  path; unchanged 5571396 is authoritative.
- Initial WSM6 full-WRF jobs produced zero radii because the fixture left
  `RA_LW/RA_SW=0`; the accepted fixture uses 4/4 and `RADT=1000`.  Later jobs
  used unpreprocessed source line numbers for launch evidence and one perf job
  had a `set -u` local-declaration bug.  Corrected jobs 5566178/5567501/5567895
  are authoritative.
- Superseded WSM7 source SHA beginning `812184d6` changed cold `RE_SNOW` in
  827,554/970,299 cells (maximum 10 ULP); jobs 5565831 and 5566184 are
  ineligible.  Corrected source `a02692c9...` eliminates that difference.
  Job 5567437 was a pre-science `qstat` provenance-harness failure; 5567442 is
  the accepted direct result.
- Early RRTMG producer 5565338 recompiled ten nonselected consumers per arm and
  was not a controlled two-object experiment.  Subsequent smoke/build previews
  caught module metadata, include-path, `rg` portability, checksum, relative
  archive-path, and `ranlib` raw-archive false-oracle issues.  Those fail-closed
  artifacts are diagnostic only.  Producer 5567888 fixed provenance, but its
  rank-2 boundary result is a real NO-GO until the repaired 5571391 chain and
  downstream reruns close.

## Live workspace state

- Repository HEAD is
  `fa63ecafe0795ef15f0b8c905142809c3ad6dfbb`; the index has no staged change.
- **Updated 2026-08-16: eight tracked changes, not seven.**  The eighth is a
  `T` typechange on `run/CAMtr_volume_mixing_ratio` (symlink replaced with a
  byte-identical physical copy so the runtime-reference renderer would accept
  it; see the admission-layer section).  The original seven `M` entries are
  unchanged and belong to the existing RRTMG work under evaluation:
  `Registry/Registry.EM_COMMON`,
  `dyn_em/module_first_rk_step_part1.F`,
  `phys/module_ra_rrtmg_lw.F`,
  `phys/module_ra_rrtmg_sw.F`,
  `phys/module_radiation_driver.F`,
  `run/README.namelist`, and
  `share/output_wrf.F`.  Preserve them; do not reset, broaden, or confuse them
  with a final combined landing.
- `phys/physics_mmm` is still gitlink mode 160000 at
  `550b5b494758ad2756394e93cb08b5709b8feb83`.
- Live `phys/module_mp_kessler.F` is still the baseline source, SHA-256
  `dc0cd498352394a41773d520e4b257c9bc5f92c7ff670e57122c0ae6cfefe067`;
  live `share/module_bc.F` is still baseline SHA-256
  `61b9235004b2a7799faabaa928276af8a7ef2e4672619c8ad120c857461301ad`.
- The result trees, validators, packets, candidate sources, and this handoff are
  retained diagnostic/integration artifacts.  They are not a staged or landed
  production-source change.

## Durable combined-integration admission layer already prepared

The reusable admission tooling lives in
`diagnostics/microphysics_1_4_6_24/final_combined_integration/`.

- `accepted_source_inputs.tsv` freezes 16 source targets, including the
  accepted microphysics sources, seven RRTMG-adjacent inputs, and the pending
  candidate `module_bc.F`.
- `accepted_codegen_contract.json` and the private-build auditor require nine
  selected archive objects: six microphysics codegen objects, `module_bc.o`,
  and the RRTMG LW/SW objects.  The final prerequisite set contains 26 records:
  20 microphysics records plus RRTMG build, normal gate, strict matrix,
  decomposition, performance, and boundary acceptance.
- Scheme packet, packet-to-source-ledger, prerequisite-rendering,
  runtime-reference-rendering, archive, codegen, private-build, runtime,
  launch-isolation, exact-NetCDF, vendor-boundary, source-staging, and
  performance-summary validators are implemented with positive and independent
  fail-closed mutation tests.  The current combined admission batch passes all
  seven positive paths and 64 negative mutations.
- Kessler, WSM5, WSM6, and WSM7 packet audits are all published as listed
  above, and the six-record RRTMG packet is published and validated.  **All five
  packets now exist.**
- **2026-08-15: the `wsm7` ledger row was flipped to `accepted`** on the closed
  WSM7 chain.  At that point the ledger was
  `0d0ce34f458d03b9f6b428970c6ddf7c97b930776379eef0c4c90d94d76b0e98` and
  re-audited PASS across all 16 sources: six `accepted`, two
  `accepted-existing-port`, and eight then-pending `rrtmg-controlled-pending`
  rows, which were themselves accepted the next day (see below).
- **The flip immediately exposed a latent path-convention defect in the WSM6
  bundle**, which the earlier `wsm7` state check had been masking.  It is fixed
  as described in the WSM6 section above.  With both changes,
  `check_scheme_packets_match_source_ledger.py` now returns
  `status=PASS, schemes=4, bound_sources=6`, retained as
  `final_combined_integration/scheme_packet_ledger_binding.json`.  Three
  fail-closed mutations of the reissued bundle are rejected, and a fourth test
  that mutates bundle and packet together still trips the row-comparison branch
  with `WSM6 packet bundle differs from three ledger sources`.
- **2026-08-16: both manifests are rendered and independently validated.**
  - `final_combined_integration/final_prerequisites.json`, SHA-256
    `cfb1ec85e036ff5b63187df5b9061a00cca56291d099436abd2b4b4132e930e6` —
    `FINAL PREREQUISITE RENDER PASS entries=26` (20 scheme phase records + 6
    RRTMG records).  Audit
    `final_prerequisites.audit.json`, SHA-256
    `97179e125ae97e10ecd156a12de05d94b822c3da73cd21af2cdcf511f6a9bdb4`, PASS.
  - `final_combined_integration/combined_runtime_references.json`, SHA-256
    `e3e4e02dc385c93d0c53adc50f2e61dfa3935a4875c61688b0c712da878624ac` —
    `COMBINED RUNTIME REFERENCES RENDER PASS schemes=4 fixtures=7`.  Audit
    `combined_runtime_references.audit.json`, SHA-256
    `8730c1d0ec7c34b9d3e631c301fd86b82598a936602b71e71c09e5ee184665d3`, PASS.
  - Note the renderer's two overloaded argument names: `--rrtmg-manifest` wants
    the 12-row runtime-input checksum list
    (`wsm7_fixed_wrf_validation/wsm_rrtmg_inputs.sha256`), **not** the RRTMG
    result packet; and `--binder` wants the GPU binder *script*, **not** the
    scheme/ledger binding JSON.  Because `gpu_bind_pbs.sh` lives in `phase0/`,
    outside the workspace, the in-workspace physical copy from Kessler's
    accepted performance job
    (`kessler_wrf_perf_policy5567027_job5567563/frozen_harness/gpu_bind_pbs.sh`,
    `f18884c0…5942a0d45d`) was cited instead.
- **Live-tree exception introduced to render the runtime references.**
  `run/CAMtr_volume_mixing_ratio` shipped as a tracked symlink (mode 120000) to
  `CAMtr_volume_mixing_ratio.SSP245`, and the admission layer's `physical_file()`
  rejects symlinks by design.  It was replaced with a byte-identical physical
  copy; content hash is unchanged at
  `9a427fd106f8e36b30e0b29266bff1398b025b82af5b878e5a7a8e9dfe268ca7` and
  `CAMtr_volume_mixing_ratio.SSP245` is untouched.  **The working tree therefore
  now carries eight tracked changes, not seven:** the original seven `M` entries
  plus one `T` (typechange) on `run/CAMtr_volume_mixing_ratio`.  It is reverted
  with `git checkout -- run/CAMtr_volume_mixing_ratio`.
- **2026-08-16: the admission layer is closed.**
  - The eight `rrtmg-controlled-pending` rows were flipped to `accepted` on the
    closed RRTMG chain (build 5571391 plus five rerun gates plus the published
    six-record packet).  **All 16 ledger rows are now final**: fourteen
    `accepted`, two `accepted-existing-port`.  Ledger SHA-256
    `50ebc7ce1683dc1a75f32fc20c601655384c0e962d7e82de1f461282f1a412d2`, and
    `check_accepted_source_inputs.py --require-accepted` now returns PASS over
    all 16 — a check that could not pass at all before this flip.
  - The scheme-packet binding was re-rendered against the new ledger:
    `scheme_packet_ledger_binding.json`, SHA-256
    `9aed61d934ca4a17c08f89a0f1ea3c21b07c62a851039d52044dea642ac6f5a1`, PASS,
    4 schemes, 6 bound sources.
  - **Both manifests are now frozen into the build script**, not merely
    rendered.  `build_private_combined_wrf.pbs` previously carried
    `PREREQUISITE_MANIFEST_SHA=AUTO_…` and `SOURCE_LEDGER_SHA=AUTO_…`, and it
    aborts on any value still beginning `AUTO_`.  These are pinned to
    `cfb1ec85…e930e6` and `50ebc7ce…f1a412d2`, and the closure auditor is pinned
    to `759840d7…049c717d`.  The only remaining `AUTO_` is
    `EXPECTED_SCRIPT_SHA`, which is supplied at submission by design.  New build
    script SHA-256
    `5a4fd86882084ec78f80bc43f84fbb5135a1856bbc4bcd502bc76054288ff26b`;
    `bash -n` passes.
  - **Tree-state pins repinned.**  The script pinned `HEAD_SHA=fa63eca` (step
    17); step 18 is now committed, so the pins move to
    `HEAD_SHA=ae17b88737ec06b48648d6c15874bcb0ef0c8b51`,
    `TRACKED_STATUS_SHA=bd6b8efd…f29a8204`,
    `TRACKED_DIFF_SHA=8eeb64f6…de2ef4bf`.  The seven staged sources are
    byte-identical to what build 5571391 compiled — verified against the ledger
    hashes before committing — so only their git state changed.
- **Step 18 is in version control.**  Commit `ae17b88` on
  `phase8-rrtmg-sw-inatm` lands the `cldovrlp`/`rrtmg_irng` port (7 files, 559
  insertions, 55 deletions) with all five gate job IDs and both performance
  comparators in its message.  It deliberately excludes the
  `run/CAMtr_volume_mixing_ratio` typechange and the `module_bc` repair.

## Currently running at the snapshot

1. **5571391, repaired `module_bc` + RRTMG controlled producer**: running on
   casper36; strict-B was the last of six selected-object arms and was in its
   archive/relink stage.  **Closed 2026-08-15**: exit 0, post-close audit PASS,
   and all five repaired consumer gates rerun and PASSed.  **Nothing is running
   as of 2026-08-15 20:25 MDT.**
2. ~~**5571039, corrected WSM7 fresh acceptance**~~: **closed 2026-08-15.**
   Acceptance, its independent audit, performance 5579776, its independent
   audit, and the WSM7 result packet all PASS.  Nothing WSM7 is running.

No Kessler, WSM5, or WSM6 job remains necessary.  No final combined build,
combined runtime, combined performance, landed build, or landing job is
running.

## Required continuation order

1. ~~Close and independently audit WSM7 acceptance 5571039 ... publish and
   validate the WSM7 physical reference packet.~~  **DONE 2026-08-15** (jobs
   5571039 and 5579776, both audits, and the packet, all PASS).
2. ~~Close and independently audit repaired builder 5571391.  Repin and rerun the
   repaired normal gate, all-14 strict matrix, ranks 1/2/4 decomposition,
   separated performance, and dedicated 1x2 boundary acceptance.~~
   **DONE 2026-08-15** — builder 5571391 plus jobs 5579822, 5580381, 5579824,
   5579825 and 5579826 all closed PASS, and the six-record RRTMG packet is
   published:
   `diagnostics/rrtmg_overlap_all/rrtmg_overlap_result_reference_build5571391.json`,
   SHA-256
   `a4e5d2558dc5bb118dc4d46473a6ec977e821452b5d8c864d44438843deb9259`.
   It is `format=rrtmg-overlap-result-reference-v1`, `status=PASS`, with records
   `rrtmg_build`, `rrtmg_gate`, `rrtmg_strict`, `rrtmg_decomposition`,
   `rrtmg_performance`, `rrtmg_boundary`, each `{path, sha256, required_lines}`
   over one physical evidence file.  All six validate under
   `final_combined_integration/render_final_prerequisites.rrtmg_entries`, and
   four fail-closed negative mutations (corrupted hash, absent required line,
   missing record, downgraded status) are each rejected.
3. ~~Validate all four scheme packets against the source ledger; render and
   freeze the 26-record prerequisite manifest and combined runtime
   references.~~  **DONE 2026-08-15/16** — binding PASS (4 schemes, 6 bound
   sources), `final_prerequisites.json` PASS at 26 entries, and
   `combined_runtime_references.json` PASS at 4 schemes / 7 fixtures, each with
   an independent audit.  The eight `rrtmg-controlled-pending` ledger rows were
   accepted on 2026-08-16 and both manifests are now frozen into
   `build_private_combined_wrf.pbs`, so **step 4 is unblocked**.
4. Build one private combined production executable with all 16 source targets
   and nine selected archive objects.  Independently audit source, preprocess,
   codegen, modules, physical archive ordinals, link inputs, and zero-compile
   main link.
5. Run the four-option combined warm/cold matrix, exact comparisons to accepted
   candidate-GPU references, repeat determinism, launch isolation, option-switch
   test, the dedicated 1x2 boundary gate, and separated combined performance.
6. Only after private combined PASS: notify the user immediately before the
   exact gitlink/vendor cleanup, vendor the exact 16-name `physics_mmm` tree,
   land the accepted parent sources and `module_bc`, remove the stale
   `.gitmodules` stanza, clean-build from the landed tree, and repeat the
   combined gates.
7. Publish the final checksummed handoff/result and commit only the reviewed
   landed source/vendor/index changes.  Any failed gate stops this sequence;
   no tolerance or scope is widened in place.

## Normative final integration specification

### Entry criteria

The integration build may start only after Kessler/WSM5/WSM6/WSM7 each has a
pinned direct oracle, a complete full-WRF calibration, a separately rerun and
independently audited acceptance, and a scheme-separated performance result.
The RRTMG LW/SW acceptance used by the fixtures must also remain pinned.  A
failure in one scheme cannot be hidden by the other three.

### Exact source landing set

Freeze all accepted source hashes into a never-reused integration result before
touching a private build tree.  The selected parent sources are the accepted
Kessler option-1 source, WSM5 option-4 candidate, WSM6 option-6 wrapper, and
WSM7 option-24 candidate.  WSM6 additionally includes its accepted
`mp_wsm6.F90` and `mp_wsm6_effectRad.F90` inner sources.  Preserve the accepted
RRTMG tree and the tracked `module_sf_sfclayrev.F` wrapper unchanged.

The current proposed WSM7 landing input is the durable diagnostic source
`diagnostics/microphysics_1_4_6_24/wsm7_cold_radius_fix/module_mp_wsm7.candidate.temp_round.F`,
SHA-256
`a02692c94611cf17c2c97061bbf8c098030fb783a9551aba4f9f15502aa05649`.
Its revised direct, controlled-build, and calibration gates have finished
PASS; it becomes the accepted landing input only after fresh acceptance
5571039 and its subsequent performance/audit finish.  The superseded WSM7
source SHA `812184d6…` and every binary from its producer/job chain are
explicitly ineligible for landing, reference, or performance comparison.

The proposed mixed-periodic boundary input is the durable candidate
`diagnostics/rrtmg_overlap_all/module_bc_corner_oracle_smoke_v3/candidate/module_bc.F`,
SHA-256
`44e322e963ada9d87d52c4612a9d6be0172d8a58332e01760daf4a89c6aab355`.
Its direct compiled oracle is PASS, but it remains pending until controlled
builder 5571391 and every repaired RRTMG/boundary consumer close and audit PASS.
The live `share/module_bc.F` must remain unchanged until then.

The 16-file upstream/live boundary is frozen in
`final_combined_integration/physics_mmm_upstream_550b.tsv`, SHA-256
`70cba5c1afe1657adff3ab16bb146f1135069c7381065b8e177f238d32b0ec52`.
The private and landed vendor checks must pin this exact table rather than
deriving an upstream baseline from the mutable or build-contaminated live
directory.

`phys/physics_mmm` must be handled as an explicit vendor conversion, not as an
ordinary file replacement.  The parent currently records gitlink mode 160000
at `550b5b494758ad2756394e93cb08b5709b8feb83`, while the working directory has
no inner repository.  The retained upstream proof tree contains exactly these
16 names:

```
LICENSE
Makefile.mpas
README.md
bl_gwdo.F90
bl_mynn.F90
bl_mynn_subroutines.F90
bl_shinhong.F90
bl_ysu.F90
cu_ntiedtke.F90
module_libmassv.F90
mp_radar.F90
mp_wsm6.F90
mp_wsm6_effectRad.F90
mynn_shared.F90
sf_mynn.F90
sf_sfclayrev.F90
```

Vendor only those names.  Thirteen remain byte-identical to upstream 550b;
the final provenance manifest must therefore record
`upstream_identical_files=13` and exactly three overlays:
`mp_wsm6.F90`, `mp_wsm6_effectRad.F90`, and `sf_sfclayrev.F90`.  Overlay the
accepted WSM6 core/effectRad and preserve the existing hidden
`sf_sfclayrev.F90` GPU port (SHA-256 `1fdbdef2…`).  Bind the latter to tracked
wrapper `module_sf_sfclayrev.F` (`f781f1c0…`) and reversible patch
`sfclayrev_gpu_physics_mmm.patch` (`7717e98e…`).  Retain the WSM6 hidden-patch
provenance (`phase7_wsm6_physics_mmm.patch`, `5f8171b2…`).  Never vendor `.o`,
`.mod`, `.tmp.f90`, `.pre-gpu`, logs, or an inner `.git` directory.

Before any eventual repository mutation, emit a manifest that proves the old
gitlink, the 16-file upstream tree, all overlays and coupled parent wrappers.
When the mode-160000 gitlink is replaced by tracked files, remove the
`phys/physics_mmm` stanza from `.gitmodules` in the same vendor/index change and
fail if any stale submodule declaration remains.  Before the landed clean build,
compare the physical directory's complete name set against the 16-name list
above and require exact equality: no ignored `.o`, `.mod`, `.tmp.f90`,
`.pre-gpu`, inner `.git`, or any other extra entry may remain.  The cleanup that
removes generated/gitlink contents must be reported to the user immediately
before it runs.  The vendor/index change and selected parent-source changes
should be reviewable as separate logical hunks even if they land in one
coordinated commit.

### Private combined production build

Build first in a new private tree.  Use the accepted normal production flags,
NVHPC 25.9, cc70, no warning suppression, WRF_CHEM=0, and the frozen RRTMG
configuration.  Retain exact preprocessed sources, compiler invocations,
objects, module interfaces, link command, executable, `cuobjdump -lelf`, and
`cuobjdump -res-usage` for every selected object.

The gate must prove:

- all four accepted candidates are in one executable, not four isolated arm
  binaries;
- the accepted `module_bc`, RRTMG LW, and RRTMG SW objects are compiled from
  the exact frozen inputs in that same build; the nine selected archive members
  are byte-bound to their retained objects and every nonselected physical
  ordinal remains unchanged;
- the public WRF interfaces and consumer-symbol set are unchanged;
- kernel/function/resource counts match each final accepted producer (Kessler
  2 kernels, corrected WSM5 38, WSM6 45, and corrected WSM7 41), with cc70
  images, zero refused loops, zero
  device stack/local memory, and the accepted per-object register ceilings;
- archive membership/order is complete, selected members equal the retained
  selected objects, and no unselected source in the frozen tree changed;
- the final link performs no compilation and all common inputs are pinned;
- a second clean build from the proposed landed source tree succeeds without
  relying on stale modules or private archive surgery.  NVHPC volatile object
  metadata is recorded; raw cross-build equality is not an acceptance claim.

### Runtime matrix

Use the frozen warm and cold fixtures, RRTMG LW/SW 4/4 with one initialization
call, and the pinned iofields.  Run the single combined executable at four
ranks for `mp_physics=1,4,6,24`; repeat each GPU run exactly.  For each option:

- require schema, physical bounds, finite fields, radar, cumulative and
  timestep precipitation increments, and the scheme-specific warm/cold
  activation contract;
- require `RE_CLOUD`, `RE_ICE`, and `RE_SNOW` present/finite/active for options
  4/6/24; do not invent a radius requirement for Kessler option 1;
- compare all output fields and literal files against the corresponding
  independently accepted candidate-GPU binary on the identical fixture;
  any difference is an integration blocker, not a new tolerance;
- require same-binary repeats to be literal and all-variable exact;
- retain one focused `NVCOMPILER_ACC_NOTIFY` stream per option and replay the
  accepted launch checker/mapping (including all eight WSM6 radius regions).

In addition to the four-rank scheme matrix, run the dedicated repaired-boundary
case at exact 1x2 geometry: `c5_r0_d1` through minute 8 with at least two output
records.  Require raw/all-variable and literal equality to the accepted repaired
production reference, same-binary repeat determinism, and independent matching
LW/SW activity fingerprints.  A generic rank-4 PASS cannot substitute for this
mixed-periodic boundary gate.

Also run one short option-switch sequence using the same combined executable.
For each option, pin the accepted routine/source launch signatures for all four
selected schemes, require the intended scheme's launches, and require zero
launch records matching the other three schemes' routine or module/source
signatures.  A foreign Kessler, WSM5, WSM6, or WSM7 launch is an integration
failure even when output activation passes.  This proves selection as well as
detecting a cross-scheme module/archive collision.

### Publication and landing

Publish a never-reused result with a complete filesystem inventory and
checksum bundle, source/object/module/archive/link provenance, activation and
comparison reports, and explicit option-to-binary identity.  Only after that
result and an independent audit both PASS may the live source/vendor change be
applied and committed.  Rebuild once from the clean landed tree and rerun the
four-option smoke/activation/exact-reference gate before calling options
1/4/6/24 landed.
