# R8 — independent G4 audit and result packet

Audited 2026-09-08. **Overall: FAILED.** G1 is **CARRIED BY HASH**, G2 is **FAILED** under the literal
controlled-link protocol, G3 is **FAILED** for the full required scope, and G4 is **PASS** for the
independent audit. Exit zero means that the auditor completed and its evidence pins agreed; it does not mean
that the phase passed.

`WRFROOT = /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`; the two authority documents, `diagnostics/...`
paths and source locations are relative to WRFROOT. Paths beginning `r0/` through `r9/`, `g2/`, `arms/`,
`fixtures/`, `probe/`, and PBS stdout filenames are relative to `WRFROOT/diagnostics/rrtmg_residency_merge`.
The retained phase evidence was read only. R8 wrote only into this directory. No PBS command, build, WRF
execution, or Git state change was performed.

## 1. Specification and precedents

The following is `PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:312–325`, quoted from the file:

> ### R8 — G4 audit and packet
> 
> One `port-result-reference-v1` JSON produced by a **different program** from the one that ran the
> experiments, each stage pinning the previous stage's artifact hashes.
> 
> Must record honestly:
> - that G1 was **carried by hash**, not re-executed, and the hash equality licensing it;
> - the R2 decision and its consequences;
> - the R6 lifecycle decision and the measured memory high-water mark;
> - every arm binary hash, job id, log hash and verbatim terminal literal.
> 
> **Do not round a characterised residual up to PASS.**  The Noah-MP packet records overall FAILED
> for three characterised residuals and is the better model to follow than a packet that reports a
> clean sweep.

Authority: `UNIVERSAL_PORT_GATE.md`, SHA-256
`c6df9538fe84ce136f0ffa0e7fc2149a26ea6f2d1276df464e7a5bd5a1e0012d`. The plan explicitly licenses the carry
at lines 242–256 and calls the deferred shortest path **not the full gate** at lines 398–403.

Before designing the audit, both `diagnostics/slab_port/audit_slab_port.py` (708 lines) and
`diagnostics/slab_port/slab_port_result_reference.json` were read. The Noah-MP model used was
**`diagnostics/noahmp_port/w9_packet/port_result_reference_v1.json`**, whose overall FAILED and three
characterised residuals are the reporting precedent. These precedents supply method and format; their
PASS/FAILED values are not imported as evidence for this phase. Their actual file hashes are pinned in R0 of
this packet. The live slab hashes differ from the historical hashes printed in the gate document (D17).

## 2. Independent method and chain

`audit_rrtmg_residency.py` uses the Python standard library. It does not import or execute any producer,
prior verifier, metric derivation script, WRF binary, or scheduler command. The frozen
`evidence_catalogue.json` pins 121 initial evidence files; its own digest is embedded in the auditor. The
auditor also follows recorded producer input, binary, source, log and output mappings, rehashes their files,
and pins every consumed artifact. The finished packet covers 3,526 distinct paths totaling 86,883,848,961
logical bytes (80.91688990686089 GiB). Missing files, digest mismatches and chain mismatches raise named
exceptions and exit 1. Unsupported NetCDF, archive, ELF or trace syntax fails rather than being skipped.

R5 uses a separate classic NetCDF header/field reader, streaming whole-file byte comparisons and
spatial-field reductions. G2 uses separate archive-member and ELF `.text` readers plus retained process
traces and individual compiler diagnostics. R6 parses the raw GPU/process CSV strings and scheduler JSON
strings inside the retained JSONL and independently evaluates source allocation extents. R7 reads all raw
decimal timing literals, validates timestamps, recomputes both statistics/windows, reads all scheduler
snapshots, and hashes all staged inputs and 32 history files. No retained summary verdict is accepted as a
substitute for those operations. Model exactness is whole-file byte equality, with no numerical tolerance.
The auditor’s 1e-9 allowance applies only when comparing stored floating-point summary numbers with newly
derived decimal statistics; it is not a field-comparison tolerance. Packet verification itself compares the
complete newly derived JSON exactly.

The chain order is `R0 → R1 → R2 → R3 → R4 → R5 → R6 → R7 → R9_PREFLIGHT → R8`. Each stage stores its file
digest map and an exact copy of the preceding stage map. This is the chain assembled by the R8 audit over
retained artifacts; it does not assert that later-written review reports were historical experiment inputs.
The actual historical source/fixture/binary input pins are checked separately. R9 remains a preflight stage.

| Stage | Output file pins | Previous-stage file pins |
| --- | --- | --- |
| R0 | 8 | 0 |
| R1 | 110 | 8 |
| R2 | 1 | 110 |
| R3 | 66 | 1 |
| R4 | 16 | 66 |
| R5 | 162 | 16 |
| R6 | 168 | 162 |
| R7 | 3034 | 168 |
| R9_PREFLIGHT | 7 | 3034 |
| R8 | 4 | 7 |

`--verify` rehashes existing packet pins, checks the chain, recomputes the complete packet and performs an
exact recursive comparison. `--packet r8/copy.json` selects another packet under R8. A built-in negative
control corrupts a previous-stage pin and exercises the same validator; the external copied-packet control
below corrupts `binaries.H.sha256`. The audit log and auditor source are themselves file-hashed in the
packet. Development reductions are retained for traceability and are not inputs to packet generation or
verification. In particular, the earlier source/build reduction predates the corrected acceptance citation
(line 88 versus lines 78,94–101 in the final packet); it is not the audit of record.

## 3. Target, binaries, G1 carry and R2

Live branch `phase9-rrtmg-residency`, HEAD `4f4b4b1ea53f0d27f3d38c98cf4d56343f40ba7c`; tracked status and
diff are empty. Frozen H reference is `3cad70d595d02808d8b9ac66bf7d5a396dbf28d2`; frozen G source commit is
`a7e95a5eabeca9cad830cbcd8eacb6bcde527c5b`. These commit source blobs were read with read-only Git and
compared with the retained build sources.

| Arm | SHA-256 |
| --- | --- |
| H | `92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373` |
| G | `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17` |
| ideal | `c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41` |

These are the R5-validated binary identities; each R6/R7 expected and actual binary field and each executed
binary path rehashes to the same identity. The packet also preserves the ancillary full-build/probe binary
hashes and their jobs; those binaries are not silently substituted for this controlled pair.

G1 was **carried by hash, not re-executed**. For each row below, `live source == r0 pin arm G ==
assessment.source_files[path].ABC23 == assessment.isolated_patch_result_sha256[path]`. Assessment:
`/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/work/abc23_merge_review_20260907/assessment.json`,
SHA-256 `4b448bbee5dee57c279f14090eb431d5c301f942a88e60cb2956b923676798f1`.

| Source | Four-way equal SHA-256 |
| --- | --- |
| phys/module_ra_rrtmg_lw.F | `b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6` |
| phys/module_ra_rrtmg_sw.F | `4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f` |
| phys/module_radiation_driver.F | `abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a` |

The inherited LW oracle job `5834955.casper-pbs` has normal/strict difference counts `0/0` and mutant counts
`918/32/112`. Ozone job `5834970.casper-pbs` has time counts `[0,0,0,0,6720]` and pressure counts
`[0,0,8400,5320,0]`; all three mutants in each oracle return 1, while normal/strict return 0. Their logs and
verbatim terminals are in `records.oracle`. The normal/no-FMA designation is inherited from the readiness
assessment, not a new compilation in R8.

R2 selected **(a)**: validate the Noah-MP/RRTMG combination, leave the guard unchanged. Editing any of the
three carried files would invalidate that file’s carry and require renewed G1 evidence and new controlled
G2/G3 binaries. That consequence also explains the owner’s documented acceptance of the R6 exposure;
acceptance did not repair the source.

## 4. G2: isolation reproduced, protocol not met

All 745 archive-member occurrences remain in order, including the duplicate `track_driver.o`. Controlled H
equals the frozen archive. Controlled G differs in exactly `module_ra_rrtmg_lw.o`, `module_ra_rrtmg_sw.o`,
and `module_radiation_driver.o`, both raw and `.text`. The selected G members equal the retained G objects.
The two original full builds differ in 745 raw members but only those three `.text` members. Source and
archive before/after pins agree.

| Arm | Link compiles | Link ar | Link ranlib | Raw base command equal | Changed-source warnings |
| --- | --- | --- | --- | --- | --- |
| G | 0 | 0 | 0 | False | 0 |
| H | 0 | 0 | 0 | False | 0 |

`UNIVERSAL_PORT_GATE.md:44,67–69` and plan `:232–233` require a byte-identical base command and exactly one
ranlib per link. The only argument change is argument 2 after `-o`: base `wrf.exe` becomes the absolute H or
G relink output path. Normalization explains the historical PASS but is not the stated rule. One ar/ranlib
pair belongs to G archive preparation, not either link. Hence **G2 FAILED** under the unchanged authority.
Empty successful linker logs are hashed with `terminal_literal=null`; no PASS literal or PBS job is invented
for the local relink.

| Arm | LW GPU regions | SW GPU regions | Driver GPU regions | Full-build warning occurrences |
| --- | --- | --- | --- | --- |
| G | 69 | 64 | 19 | 1307 |
| H | 67 | 64 | 0 | 1307 |

Each selected compiler invocation returned 0 without `-w`, with zero warnings. Whole-build warning counts
are reported separately; the selected-source zero cannot be generalized.

## 5. R5/G3 scoped model evidence

Job `5847896.casper-pbs`, 100x100x100, 2x2, 20 s. Each of six arm runs has four rank completion literals.
Each fixture has two output times, each with one record; all six H/G file pairs are byte-identical. All
variables/attributes/records therefore agree without a tolerance.

| Fixture | Variables per file | Differing variables | G-only functions | Final GLW range / unique values |
| --- | --- | --- | --- | --- |
| combo_2x2 | 281 | 0 | ozn_p_int_resident, ozn_time_int, radiation_driver | 369.2104187011719 .. 369.4784851074219 / 5164 |
| noah_rrtmg_2x2 | 200 | 0 | ozn_p_int_resident, ozn_time_int, radiation_driver | 369.17889404296875 .. 369.4503479003906 / 5100 |
| null_rad_2x2 | 249 | 0 | none | 0.0 .. 0.0 / 1 |

The radiative fixtures each have nine spatially varying radiation fields at 20 s; their initial fields have
zero varying fields. Null radiation has zero G-only functions and zero varying radiation fields. The combo
traces also contain Noah-MP device functions. This establishes device-path and nonuniform-work evidence at
the tested 100x100x100 geometry. A further cross-check against the retained mixed text/JSON artifact
reproduced all 84 field records’ extrema, element/unique counts and spatial-variation flags. Deferred
`combo_1x2` and `night` were never run: **full-scope G3 FAILED**, despite this scoped PASS.

## 6. R6 lifecycle and measured memory

Job `5848760.casper-pbs`, node `casper28`. The raw observer reports sampled whole-card framebuffer occupancy
at approximately 0.5 s cadence through the first post-exit sample; it is not a continuous maximum or a
source-allocation total. All eight rank completion logs agree with the reported successful runs.

| Arm | Peak MiB | Percent of 32768 MiB | Repeats | Repeat span |
| --- | --- | --- | --- | --- |
| G | 4971.0 | 15.17028809 | 1 | not estimated |
| H | 10731.0 | 32.74841309 | 1 | not estimated |

Same-UUID G−H rank deltas are `[-5760.0, -5632.0, -5632.0, -5634.0] MiB`. All eight process-accounted peaks
are exactly 608 MiB. Their delta zero is a blind counter result, not evidence of equal device memory. n=1
per arm supplies no uncertainty estimate for the magnitude.

The 91-array source ledger is 168,922,344 bytes = 161.0969009399414 MiB at 398 slots; at the measured
small-combo 500/490 slots it is 212,214,000 / 207,969,720 bytes = 202.38304138183594 / 198.33538055419922
MiB. H and G allocate the same shapes. H explicitly releases 75 arrays and implicitly releases 16 local
non-SAVE allocatables; G retains them. The measured direction is opposite the plan’s additive expectation.
Per-call allocation/release under `-gpu=mem:managed` is a source-supported explanation; the experiment
changes ABC23 together and does not isolate C as the sole cause.

R6 requirement 3 is an **accepted, documented exposure**, unresolved. `phys/module_ra_rrtmg_sw.F:12375`
contains `call wrf_error_fatal('RRTMG SW persistent staging: vertical geometry changed')`; that module has
**zero** `residency_supported` references. Fixed single-domain geometry cannot trigger it; vertical nesting
at `share/mediation_integrate.F:678` can reach it **unguarded**. `id==1` restricts a driver call and is not
a global `max_dom==1` safeguard for C. The owner accepted process-wide lifetime and this exposure on
2026-09-07, as attributed in `r6/R6_ANALYSIS.md:78,94–101`. This is not a fixed defect. The universal gate
has no separate rule turning an excluded-scope abort into an in-scope numeric failure; the broader safety
claim still lacks the safeguard required by plan R6:292–293.

## 7. R7 reduction, identity and limitations

Job `5848763.casper-pbs`, node `casper08`, 400x400x100, 600 steps, four runs/arm/estimand: 16 launches, 64
successful rank logs, 9,600 sequential rank-zero timings. All 648 retained scheduler snapshots show the same
node and one distinct PBS job ID. These are sampled exclusivity checks, not continuous observation or final
PBS accounting.

For each run, the headline window is steps 4–599 (596 values). Compute its median and its sum independently.
Each arm result is the median of four run results; delta=G−H, percent=100·delta/H, comparison span=max(H
range,G range). No pooling, sample removal or averaging of percentages is used.

| Estimand | Metric | H s | G s | Delta s | Percent | Span s | Comparison |
| --- | --- | --- | --- | --- | --- | --- | --- |
| combo | window_sum | 780.640090000 | 771.292485000 | -9.347605000 | -1.197428% | 4.129450 | decrease exceeds repeat span |
| combo | step_median | 0.893215000 | 0.890370000 | -0.002845000 | -0.318512% | 0.004935 | below the repeat floor |
| noah | window_sum | 640.853675000 | 630.664835000 | -10.188840000 | -1.589886% | 3.515650 | decrease exceeds repeat span |
| noah | step_median | 0.622440000 | 0.618942500 | -0.003497500 | -0.561902% | 0.005545 | below the repeat floor |

The step-median result is structurally insensitive to the radiation work at STEPRA=60: each run has nine
slow radiation-containing steps, `61,121,181,241,301,361,421,481,541`, among 596 scored steps. The median
lies among 587 other steps. “Below the repeat floor” is not a null ABC23 result. The original harness used
steps 4–600 for its medians, yielding combo −0.317950785% and Noah −0.560692109%; the packet preserves that
separate reduction. Its `estimands.combo.published_window_sum` remains null and its original terminal lacks
the primary cumulative aggregate. R8 derives it without changing that evidence.

| Configuration | Timestamp | Identical files | MD5 |
| --- | --- | --- | --- |
| combo | 12:00:00 | 8 | `3eec6a8a689c5e21ca6c813e62e62208` |
| combo | 12:10:00 | 8 | `4ad6bead2b2dc0e1f3b5146e2dfe6e54` |
| noah | 12:00:00 | 8 | `2520c2c05c6bb24ea09006941b83dcb4` |
| noah | 12:10:00 | 8 | `0a37c46899443c3ceee5b1b52eaeceba` |

Identity holds across arms and repeats **within each configuration and timestamp** (eight files per row, 32
total). It is not one common byte string across different configurations or times. SHA-256 is independently
recomputed and retained alongside these MD5s.

There is **no launch-level exercise proof at 400x400x100**: `NVCOMPILER_ACC_NOTIFY` was unset and the R7
rank logs have zero launch traces. Byte identity cannot establish use of the changed device path at this
geometry. `r7/trace_confirm_400.pbs` and `.py` are authored and pinned but have not been submitted. R5
proves exercise only at 100x100x100. The actual sequence `H G H G H G H G` also differs from the gate’s `H G
G H H G G H`; order/drift remain unbalanced. These qualifications travel with the reported effects.

Independent reparse of eight retained prior timing logs gives `-1.520051310632%`, reproducing the published
−1.520% at matched geometry on the earlier tree without the Noah-MP GPU port. That tree context is pinned
documentary provenance; R8 does not rebuild it or subtract absolute times between jobs.

R7_RESULTS.md reports a submitter-supplied final walltime 03:35:15 and Exit_status=0. The retained last
snapshot instead records state R, sampled walltime 03:35:00 and no Exit_status key. Start-to-final-snapshot
elapsed time reproduces 03:35:15, but does not manufacture a final PBS accounting record. All 16 application
return codes and 64 rank completion literals are independently checked.

The earlier job `5848761.casper-pbs` retains 16 PENDING attempts and zero scheduler snapshots. Its root
stdout contains exactly `R7_RUN_FAILED: TMPDIR must be private under this results directory`. This is a
functioning refusal, not a dropped timing sample. The approximately 12-second duration and direct
module-reset observation are submitter-attributed; retained final accounting is absent. The corrected
wrapper sets private TMPDIR after module loads.

## 8. R9 preflight and builder admission

R9 is **VERIFIED, NOT APPLIED**. Read-only refs show phase8 still at
`3cad70d595d02808d8b9ac66bf7d5a396dbf28d2`, with phase9 at the audited HEAD. Carrier idempotence is the
retained R9 read-only post-state verification; R8 did not execute the preparation script. This is not build
admission.

| Builder requirement | Configured | Observed |
| --- | --- | --- |
| CONFIG_SHA | `6de5195d78040d823cc2423336fd115e748105918f9d4395c7154d95d38c48db` | `2208d357c504e3d99654f16e078a88d10898f981afe7a5fcb881521ab838e658` |
| HEAD_SHA | `0f861a8a72f9cba2bee49981b0e97981adce5ea0` | `4f4b4b1ea53f0d27f3d38c98cf4d56343f40ba7c` |
| TRACKED_DIFF_SHA | `8eeb64f608639fe62643958d678abe545c8816a20b53c1d766560fe0de2ef4bf` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| TRACKED_STATUS_SHA | `bd6b8efdac706d4cfe1ba7343d67f97816e09a7bc6430b61ff34a59df29a8204` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

The live combined builder SHA-256 is `2ced8d71105f38abde42ce64c9dda85ab8b8a51e531cc0aa6082a55ea8aacc79`; its
default `COMBINED_BUILD_SCRIPT_SHA=AUTO` is also refused. Repinning the tree alone leaves CONFIG_SHA
mismatched. None of these proposed changes was applied.

## 9. Verdicts against the authority

| Gate | Verdict | Criterion |
| --- | --- | --- |
| G1 | CARRIED BY HASH | Plan R4:242-252 explicitly licenses carry on source identity; universal G1:43 normal/no-FMA/mutant evidence is inherited. |
| G2 | FAILED | UNIVERSAL_PORT_GATE.md:44,67-69: byte-identical base link and exactly one ranlib per link. Observed -o normalization and zero per-link ranlib violate the literal protocol. |
| G3 | FAILED | UNIVERSAL_PORT_GATE.md:80,87-90,173: every fixture, exercise/masked-off proof and 1x2. Missing combo_1x2/night and 400-grid exercise prevent full-scope PASS. |
| G4 | PASS | UNIVERSAL_PORT_GATE.md:94-108,162-163: separate raw-evidence derivation, binary/stage interlocks, and corrupted-input rejection; does not upgrade other gates. |

**Overall FAILED:** the literal G2 command/ranlib requirements and the full G3
fixture/decomposition/exercise requirements are not met (`UNIVERSAL_PORT_GATE.md:44,67–90,173`; plan §7:401
and R8:323). The explicit G1 carry is licensed and is not itself a failure. Accepted exposure is not
resolved safety. Timing does not gate correctness (§2), and R9 preflight is not a merge. G4 PASS means these
distinctions and the artifact identities were independently audited; it does not convert the phase to PASS.

## 10. Residuals and what a future phase must do

1. **G1 inherited numerical evidence — CARRIED BY HASH; NOT RE-EXECUTED**. Four-way source equality licenses
   the carry. This is not itself a failed gate under the explicit R4 instruction. Criterion: `Plan
   R4:242-252 and R8:318; UNIVERSAL_PORT_GATE.md:43,94`. Future closure: Preserve all three source
   identities or rerun the affected normal/no-FMA oracles and mutant tests after any byte edit.

2. **Stage C vertical-geometry abort — ACCEPTED DOCUMENTED EXPOSURE; UNRESOLVED**. Fatal at
   phys/module_ra_rrtmg_sw.F:12375; zero residency_supported references in that module. Fixed single-domain
   scope cannot trigger it; vertical nesting at share/mediation_integrate.F:678 reaches it unguarded. Owner
   accepted 2026-09-07 to preserve G1 carry and G2/G3 evidence. No universal previous-call ownership
   invariant is proved. The universal gate has no independent out-of-scope-abort rule; this does not invent
   an in-scope numeric failure. Criterion: `Plan R6 requirement 3:292; UNIVERSAL_PORT_GATE.md:80,87 scope
   must not exceed exercised fixtures`. Future closure: Enforce supported scope inside C or implement domain
   ownership and safe geometry changes; rerun affected G1, controlled G2, and G3 with unsupported-scope
   negative tests.

3. **400x400x100 residency exercise — OPEN**. R7 has ACC_NOTIFY unset and zero launch traces. Output
   identity is established; changed-device-path execution and spatial radiation work at this geometry are
   not. Prepared trace confirmation has not been submitted. Criterion: `UNIVERSAL_PORT_GATE.md:83,87; plan
   R5 exercise requirement:265`. Future closure: Run the reviewed trace confirmation with pinned binaries,
   prove both paths and nonuniform radiation at 400x400x100; extend to Noah and the intended duration. Keep
   traced timings out of performance samples.

4. **Deferred fixture matrix — OPEN**. combo_1x2 decomposition and night inactive-SW runs do not exist.
   Exactness on the three 2x2 fixtures is a scoped result, not the full G3 matrix. Criterion:
   `UNIVERSAL_PORT_GATE.md:80,89,173; plan R5:268 and section 7:398`. Future closure: Author and run H/G
   combo_1x2 and inactive-SW night with common inputs, all-field exactness, device/masked-off proof, and
   renewed binary interlocks.

5. **Memory magnitude and process-counter visibility — MEASURED WITH LIMITS**. n=1 per arm; no repeat span
   or uncertainty estimate. Every process peaks at 608 MiB while whole-card peaks differ; zero
   process-accounted delta is blind, not equal memory use. Sampling may miss transients. Criterion: `Plan R6
   requirement 2:288; UNIVERSAL_PORT_GATE.md:94 (measure what is claimed)`. Future closure: Repeat both
   orders in controlled allocations, report peak spans and sampling sensitivity, and use an
   allocation/migration-aware observer for attribution.

6. **Timing statistic and omitted combo aggregate — CHARACTERISED; ORIGINAL HARNESS UNCHANGED**. Nine of 596
   scored steps contain scheduled radiation; median is among 587 other steps. Below-floor medians do not
   imply null ABC23 effect. Original combo published_window_sum is null. Original median is steps 4..600;
   headline reanalysis is 4..599. Both are retained. Criterion: `UNIVERSAL_PORT_GATE.md:119,121,94`. Future
   closure: Prespecify and publish cumulative results for both estimands plus qualified medians and cadence
   partitions; retain separate windows and repair the producer in a future phase.

7. **Merge and carrier admission — R9 PREFLIGHT VERIFIED; NOT APPLIED**. phase8 remains at 3cad70d, phase9
   at 4f4b4b1. Current combined builder aborts on stale tree pins/default self-hash; CONFIG_SHA still blocks
   after proposed repinning. Preflight readiness does not establish build admission. Criterion: `Plan
   R9:327; UNIVERSAL_PORT_GATE.md:33-34 hash-pinned admission`. Future closure: Review this FAILED packet,
   decide disposition, then apply authorized R9 changes and re-admit CONFIG_SHA and all builder inputs;
   publish actual post-application evidence.

8. **Earlier timing submission refused — OBSERVED NEGATIVE CONTROL; DURATION ATTRIBUTED**.
   5848761.casper-pbs refused private-TMPDIR check before any launch: 16 PENDING attempts, zero snapshots.
   Module-load TMPDIR reset and approximately 12 s are submitter-attributed; retained logs prove refusal.
   Wrapper now creates TMPDIR after modules. Criterion: `UNIVERSAL_PORT_GATE.md:94,162`. Future closure:
   Retain refusal permanently; archive final PBS accounting if the 12 s duration is to be independently
   certified. Continue the private-TMPDIR check.

Additional protocol closure: rerun controlled links meeting the literal G2 command and ranlib rules, or
obtain an explicit prospective authority revision before claiming compliance. Renew G3/interlocks for any
changed binaries. A future timing campaign must use the specified balanced order, or prospectively justify
and disclose an alternate design.

## 11. Record-to-record discrepancies and scope distinctions

The packet retains the following structured entries. Historical transitions and differently scoped counters
are identified as such; they are not all newly discovered defects.

- **D1** — G2 reports PASS, but commands differ from base in -o path and per-link ranlib=0, versus literal
   byte identity and exactly one. Three-member raw/.text isolation is reproduced. Records:
   `g2/G2_RESULTS.md:3`; `g2/G2_SUPERVISOR_VERIFICATION.md:29`; `UNIVERSAL_PORT_GATE.md:44,67`.

- **D2** — Mixed LW/SW probe table says Noah-MP CAPABLE; both terminal rows say noahmp=ABSENT, wrf=FAILED.
   Do not use these aborted runs as Noah-MP exercise. Records: `probe/PROBE_RESULTS.md:22`;
   `rrtmg_probe_diag3.o5846500:8`.

- **D3** — R1 requested/predicted H-plus-prints; actual retained probe is G-plus-prints. Earlier R1
   not-yet-run status is historical, superseded by later probe/R5 evidence. Records:
   `R1_VERIFICATION.md:55`; `probe/PROBE_RESULTS.md:6`; `PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:201`.

- **D4** — R5 README says NVCOMPILER_ACC_NOTIFY=0; submission script sets 1 and retained logs contain launch
   traces. Records: `r5/README.md:48`; `r5/R5_RESULTS.md:31`.

- **D5** — Both .json files begin with RAD_EXERCISE text before the JSON object; json.load on the entire
   file fails. They are equal mixed text/JSON artifacts, not standalone JSON. Records:
   `r5/evidence/5847896/radiative_exercise.json`;
   `r5/results.5847896.casper-pbs.jE4ROt/radiative_exercise.json`.

- **D6** — Additive +161.097 MiB expectation opposes measured G-H negative on all four cards. Reference
   398-slot ledger is not the small combo ledger (500/490 slots). Records:
   `PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:280`; `r6/R6_RESULTS.md:23`.

- **D7** — id==1 is current-call restriction, not max_dom==1, and does not protect C. Documentation-only
   scope is not a code guard. Records: `PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:285`; `r6/R6_ANALYSIS.md:66`.

- **D8** — Original combo cumulative aggregate is null and absent from terminal literal; independent
   reduction supplies it. Bare median literal omits cadence blindness. Records: `r7/R7_RESULTS.md:108`;
   `r7/results.5848763.casper-pbs.yJbTKd/summary.json`.

- **D9** — Original medians use steps 4..600: combo -0.317950785%, Noah -0.560692109%; headline 4..599:
   -0.318512%, -0.561902%. These are distinct reductions, not a rounding discrepancy. Records:
   `r7/R7_RESULTS.md:122`; `r7/results.5848763.casper-pbs.yJbTKd/summary.json`.

- **D10** — Required H G G H H G G H differs from actual H G H G H G H G per estimand; alternating order
   leaves arm/order drift unbalanced. Records: `UNIVERSAL_PORT_GATE.md:118`; `r7/R7_PROTOCOL.md:52`.

- **D11** — Older 400^3 shorthand is not literal geometry: retained runs are 400x400x100. No 400x400x400
   result exists. Records: `r5/R5_RESULTS.md:91`; `r7/R7_RESULTS.md:12`.

- **D12** — Inherited environment PBS_ACCOUNT=WYOM0200 differs from scheduler Account_Name=WYOM0247. PBS
   script routing queue casper differs from execution queue nvgpu; scheduler values identify actual
   allocation. Records: `r6/R6_RESULTS.md:95`; `r7/R7_RESULTS.md:39`.

- **D13** — Plan says builder was unblocked by 74f3829 and merge moves status/diff hashes; live builder
   still pins 0f861a8 and stale dirty hashes. A clean ref-only fast-forward leaves empty status/diff hashes
   unchanged; documentation edits change them. CONFIG_SHA is also stale. Records:
   `PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:335`; `r9/R9_PREFLIGHT.md:201`.

- **D14** — Earlier preflight says R7_RESULTS.md exists=false; late section records its arrival. This is an
   explicitly timestamped transition, not current absence. Records: `r9/R9_PREFLIGHT.md:715`;
   `r9/R9_PREFLIGHT.md:797`.

- **D15** — Real gitlink is tracked but submodule status has leading minus (uninitialized to parent Git).
   Prepared files exist; parent clean status cannot certify them. R9 used read-only post-state hashes, not
   the prescribed prepare-script execution. Records: `PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:330`;
   `r9/R9_PREFLIGHT.md:104`.

- **D16** — Plan nominal H=74f3829 was superseded by frozen H=3cad70d after six tracked files were
   committed; actual builds use 3cad70d. G=a7e95a5; current HEAD=4f4b4b1. Records:
   `PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:154`; `r0/target_pin.json:5`.

- **D17** — The gate document names historical slab packet/auditor digests that differ from the supplied
   live precedent. Precedent is used for method/format only, not as this phase acceptance evidence. Records:
   `UNIVERSAL_PORT_GATE.md:200`; `diagnostics/slab_port/slab_port_result_reference.json`.

- **D18** — The old H source comment says 15 _b arrays; declarations contain 16. H frees 75 arrays
   explicitly and 16 local allocatables implicitly, total 91. Records: `phys/module_ra_rrtmg_sw.F (H
   source):12064`; `r6/R6_RESULTS.md:204`.

- **D19** — ARM_NVFORTRAN_W_COUNT=0 is a selected-source warning count, not the whole build warning count.
   R8 separately reads the three compiler invocations and reports full-build counts; zero must not be
   generalized. Records: `rrtmg_arm.o5846345:13`; `arms/build_arm.pbs:112`.

D17 exact historical/live pairs: slab packet
`7f81962a8d215861f25dad186b075ac5f14076fe49707c7f6e356408146614a1` /
`d73e8b585b99a8be70fb9076c3f7ca6ea94adddb470010328fc0e6f561ce8c9e`; slab auditor
`dd29d558f2f272576a9d607b311b05bf369357877e83c4e1347706e3e7a8cf60` /
`1328a83b73ef83e2616f5d6939f8b999623b7d52461c31263361e0e301cc67a0`.

All supplied numeric/binary-hash KEY FACT values are reproduced to their stated precision. Two broad
readings are not established: attributing the entire R6 delta uniquely to C (the retained contrast changes
ABC23 together), and reading “every wrfout byte-identical” as equality across all configurations/timestamps
(observed: four distinct identity groups). The approximate failed-job duration is attributed, not
independently measured. No source evidence was changed to repair any discrepancy.

## 12. Acceptance and corrupted-packet control

An earlier generation attempt was interrupted to correct the R6 acceptance citation. Its output remains in
`acceptance_attempt1.txt`; the runner returned a synthetic-mount cleanup error, retained verbatim in
`interrupted_attempt.txt`. The final transcript below belongs to the corrected complete run.

The commands were run from the packet root. The unmodified packet is the default output. The copied-packet
control uses `--verify --packet r8/corrupted_packet.json`, after changing only that copy’s
`binaries.H.sha256` to 64 zeros. All expected positive exits must be zero; the negative exit must be nonzero
and name that field. The corrupted copy is retained; no evidence or real packet was modified for the
control.

### Acceptance output, verbatim

```text
py_compile_exit=0
R8_CHECK sources, inherited oracles, fixtures and probe
R8_CHECK controlled archive, ELF .text and retained process traces
R8_CHECK R5 full-file comparisons and spatial radiation values
R8_CHECK R6 raw GPU/process samples and source lifecycle
R8_CHECK R7 raw times, scheduler snapshots and all 32 history files
R8_CHECKED R7 scheduler_snapshots=648
R8_HASHED R7 runs=4/16 history_files=8/32
R8_HASHED R7 runs=8/16 history_files=16/32
R8_HASHED R7 runs=12/16 history_files=24/32
R8_HASHED R7 runs=16/16 history_files=32/32
R8_AUDIT: PASS; overall=FAILED
audit_exit=0
R8_CHECK sources, inherited oracles, fixtures and probe
R8_CHECK controlled archive, ELF .text and retained process traces
R8_CHECK R5 full-file comparisons and spatial radiation values
R8_CHECK R6 raw GPU/process samples and source lifecycle
R8_CHECK R7 raw times, scheduler snapshots and all 32 history files
R8_CHECKED R7 scheduler_snapshots=648
R8_HASHED R7 runs=4/16 history_files=8/32
R8_HASHED R7 runs=8/16 history_files=16/32
R8_HASHED R7 runs=12/16 history_files=24/32
R8_HASHED R7 runs=16/16 history_files=32/32
R8_VERIFY: PASS; overall=FAILED
verify_exit=0
port-result-reference-v1
schema_exit=0
10633
packet_nonempty_exit=0
independence_exit=0
3:Audited 2026-09-08. **Overall: FAILED.** G1 is **CARRIED BY HASH**, G2 is **FAILED** under the literal
24:> - that G1 was **carried by hash**, not re-executed, and the hash equality licensing it;
108:G1 was **carried by hash, not re-executed**. For each row below, `live source == r0 pin arm G ==
287:| G1 | CARRIED BY HASH | Plan R4:242-252 explicitly licenses carry on source identity; universal G1:43 normal/no-FMA/mutant evidence is inherited. |
300:1. **G1 inherited numerical evidence — CARRIED BY HASH; NOT RE-EXECUTED**. Four-way source equality licenses
g1_carry_exit=0
199:R6 requirement 3 is an **accepted, documented exposure**, unresolved. `phys/module_ra_rrtmg_sw.F:12375`
202:at `share/mediation_integrate.F:678` can reach it **unguarded**. `id==1` restricts a driver call and is not
203:a global `max_dom==1` safeguard for C. The owner accepted process-wide lifetime and this exposure on
294:and R8:323). The explicit G1 carry is licensed and is not itself a failure. Accepted exposure is not
305:2. **Stage C vertical-geometry abort — ACCEPTED DOCUMENTED EXPOSURE; UNRESOLVED**. Fatal at
307:   scope cannot trigger it; vertical nesting at share/mediation_integrate.F:678 reaches it unguarded. Owner
exposure_exit=0
244:There is **no launch-level exercise proof at 400x400x100**: `NVCOMPILER_ACC_NOTIFY` was unset and the R7
315:3. **400x400x100 residency exercise — OPEN**. R7 has ACC_NOTIFY unset and zero launch traces. Output
378:- **D4** — R5 README says NVCOMPILER_ACC_NOTIFY=0; submission script sets 1 and retained logs contain launch
exercise_exit=0
```

### Corrupted-packet output, verbatim

```text
R8_AUDIT FAILED: packet.binaries.H.sha256: expected='0000000000000000000000000000000000000000000000000000000000000000' recomputed='92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373'
negative_control_exit=1
```

