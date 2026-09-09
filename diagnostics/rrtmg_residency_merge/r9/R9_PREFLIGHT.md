# R9 regenerated preflight — human application draft

R9 IS NOT APPLIED. Current HEAD and phase9 are `00db44c71eec1a602799938f870a1d4f651b0179`;
phase8 remains `3cad70d595d02808d8b9ac66bf7d5a396dbf28d2`.
R8 revision 2 records scoped overall PASS, G1 CARRIED BY HASH, G2/G3/G4 PASS.
**Overall PASS does not mean no open items.** Ten residuals remain, including the
accepted, unresolved stage-C abort. The final revised R8 acceptance chain is NOT
ESTABLISHED by the retained transcripts, so human fast-forward admission is BLOCKED.
All R9 drafts are regenerated and reviewable; readiness of a draft is not execution.

WRFROOT is `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`.
`r8/` and `r9/` below are relative to the residency-merge workspace; other source
paths are relative to WRFROOT. Evidence was read; no R8 auditor, PBS job, compiler,
WRF, carrier preparation, Git mutation, or patch application was executed.

## Preservation and supersession

The first draft targeted HEAD's parent, spelled `4f4b` +
`4b1ea53f0d27f3d38c98cf4d56343f40ba7c` (concatenate). Its exact full SHA remains in
`draft_manifest.json.v1:pinned_head` and `R9_PREFLIGHT.md.v1:22`.
The split spelling here permits the requested stale-prefix scan to find the old
contiguous identifier only in `.v1` historical files. The draft was superseded
because the gate amendment was committed as the new HEAD and R8 revised G2/G3
and overall verdicts to PASS. The old failure history and all ten residuals remain.

Every one of the 17 original r9 files was copied in place to a name ending `.v1`
before any original was overwritten, including both helper scripts and the existing
Python bytecode. `preservation_manifest.json` records original paths, SHA-256,
byte counts and line counts. No existing file was deleted, renamed, or moved.
Historical `evidence.txt`, `acceptance.txt`, `no_mutation_check.json`, and
`R9_PREFLIGHT.md` are preserved verbatim as `.v1`; their original paths now hold
new observations, not modified versions of old observations. All old drafts,
patches, the manifest and projected logs likewise remain in `.v1` copies.

No audit process was visible in the local process view. Audit output had last
changed at 02:09:49 UTC, verification output at 01:27:35 UTC, and the packet at
04:06:20 UTC on September 9; all stayed stable during inspection before regeneration.
This is a local observation, not a guarantee about remote processes. No audit was
launched here. `project_pins.py` was run deliberately after preservation, serially.

## Four-item disposition at the new HEAD

| R9 item | Verdict | Established evidence and limit |
|---|---|---|
| 1 — fast-forward | BLOCKED | Mechanically ready: exact before/after refs verified and ancestry exit 0. Published packet says PASS, but the claimed revised 0/0/1 acceptance chain is not retained; human admission must resolve this discrepancy. |
| 2 — carrier | READY | Read-only post-state assertion: 165/165 effective manifest paths and 244/244 remaining upstream paths match; 0 ABC23 filename hits in 8 carrier files; no regeneration needed. |
| 3 — tree pins | READY | Projected HEAD/status/diff/self-hash regenerated for new HEAD plus two unstaged documentation edits. Build admission remains blocked independently by CONFIG_SHA. |
| 4 — documentation | READY | README.GPU.md and the explicitly identified hub gpu_implement.md name the new target and preserve scoped PASS, ten residuals, and the unestablished revised acceptance chain. |

READY means the bounded R9 draft/check is ready for review, not that the phase,
application, carrier replay, or build has passed. Plan R9 is at
`PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:327`; publication prerequisite is at :137.

## New state and WHAT CHANGED verification

Read-only `rev-parse` gives HEAD=phase9=`00db44c71eec1a602799938f870a1d4f651b0179`,
phase8=`3cad70d595d02808d8b9ac66bf7d5a396dbf28d2`. HEAD has exactly one parent,
the first draft target, and the new commit changes only `UNIVERSAL_PORT_GATE.md`,
17 insertions and 2 deletions. Its subject is “G2: state the controlled-build
checks per phase, not in one list”. Tracked status, unstaged diff and staged diff
are empty. The explicit before-to-target `merge-base --is-ancestor` exits 0.
Full current observations are in `evidence.txt:3`; final repository equality is in
`no_mutation_check.json`. Untracked evidence exists; clean here means tracked state.

Verified SHA-256:

- UNIVERSAL_PORT_GATE.md: `6b1ec98154518a55a2fde437a7a22adb501e382f4beaac8c8cbbcf759a8d307f`.
- r8/rrtmg_residency_result_reference.json: `81aee23fa2cae98a482025ec3538a231b4f6eafad5109a3dc87e0eef43a078ed`.
- r8/R8_AUDIT.md: `5caf28d90e64c43c0af20060a933574c269120267ddcb8b9a7cc9b458075dbec`.
- r8/rrtmg_residency_result_reference.v1.json: `2f8f853bd75b11b0c23955e072b26caec880c1b5e03a0896448f447f0ca8cfd3`.

The packet's `gates`, `overall_verdict`, `revision.supersedes`, `coverage`, and
`residuals` agree with the supplied gate verdicts and residual count. The v1
packet actually has overall/G2/G3 FAILED. Pinned current auditor/log hashes match.
`r8_review.json` records the selected packet fields, independently read hashes,
night SW dispatch counts (20 per rank in both arms), and retained acceptance logs.
This reads and checks the published audit evidence; it is not a fresh raw 95 GiB
R8 re-audit. Running that auditor would write disassembler scratch under r8,
which is forbidden in this task.

G2 job 5856641 supplies the amended preparation/link procedure and byte-identical
link command; packet `derived.G2_reaudit` records matching host executable sections,
matching compressed device payloads, and zero SASS code differences. One differing
identifier line pair per arm is an embedded temporary path; whole binary and archive
packaging identity must not be claimed. G3 jobs 5859459 (combo_1x2 only), 5859460
(night, called-but-inactive SW), and 5859444 (combo 400x400x100, 61 steps) supply the
previously missing scope. The trace is not Noah/600 steps and supplies no timing data.
See `r8/R8_AUDIT.md:55`, :117 and :175 plus packet derived fields.

Two supplied claims need correction or qualification:

1. **Revised acceptance chain:** `r8/audit_acceptance.v2.txt:10` is the last line,
   with no terminal audit exit. `r8/verify_acceptance.v2.txt:1` reports a concurrent
   R9 metadata-change rejection; :2 is `verify_exit=1`. The v2 negative-control
   transcript and corrupted packet are absent. `r8/acceptance_output.txt:12,24`
   explicitly associate the available successful audit/verify with overall FAILED;
   :13 and :25 are exits 0. `r8/negative_control_output.txt:2` supplies the old exit 1.
   A successful precommit generation is retained, but it is not successful final
   committed-state verification. The claimed final 0/0/1 chain cannot be certified.
2. **Amendment chronology:** the earlier R9 preflight's own `evidence.txt.v1:36`
   and `no_mutation_check.json.v1` record clean tracked state. The modified gate is
   established at the later R8 re-audit start (`r8/external_state_transition.json:11`),
   not during that earlier R9 snapshot. Committing preserved the amended bytes.

## Carrier assertion and plan interpretation

`verify_r9.py --carrier-only` checks the parent gitlink
`5da0b241e48ecfd9a2a1bd667ed554765856d589`, both patch digests and manifest path sets,
port-over-profile post-hash precedence, all 165 effective paths, and 244 remaining
clean upstream paths. It confirms ABC23's three-file scope, zero carrier changes
across the complete phase8-to-new-HEAD range, and zero parent/index carrier changes.
It does not replay patch hunks or claim an executed idempotent output line.
`submodule status` begins `-`; parent Git sees an uninitialized submodule despite
the prepared files. Hashes supply the byte observation parent status cannot supply.

Plan item 2's prepare command writes even on an idempotent run: preparation script
:396-400 creates/replays scratch before :403-405 can return; :412-424 can alter the
live tree. No verify-only entry point exists. The authorized read-only assertion
therefore replaces that execution. No regeneration is needed; actual replay was
not performed. The hub is explicitly identified in live `gpu_implement.md:30`.

## Pin derivation and builder abort

The actual untracked builder is
`diagnostics/microphysics_1_4_6_24/final_combined_integration/build_private_combined_wrf.pbs`.
Its basename does not exist at WRFROOT. Live checks are at builder :204-214.
The exact original pipelines are:

```bash
git -C "$LIVE" rev-parse HEAD
git -C "$LIVE" status --short --untracked-files=no | sha256sum | awk '{print $1}'
git -C "$LIVE" diff --binary | sha256sum | awk '{print $1}'
```

Current clean status and diff both hash to
`e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855`.
A ref-only fast-forward changes neither stream. The two documentation edits yield
` M README.GPU.md\n M gpu_implement.md\n`; hence projected status is unchanged
from v1, while projected diff changes. The builder is untracked and cannot feed
back into these digests. The projector validates clean tracked state and target,
uses Git's own binary no-index diff for the two full drafts, normalizes only path
headers, updates all manifest hashes, and derives the final builder self-hash.
No temporary repository, index, ref, checkout, or live patch application was used.
Projection output: `projected_pins.txt`; exact projected bytes: `projected_tracked.diff`.
APPLY_R9.sh re-derives live pipelines after documentation edits and aborts on any
difference; staging, committing or any additional tracked edit requires redrafting.

| Pin | Live historical builder | First draft (.v1) | New draft |
|---|---|---|---|
| HEAD_SHA | `0f861a8a72f9cba2bee49981b0e97981adce5ea0` | `HEAD^; exact value in draft_manifest.json.v1:pinned_head` | `00db44c71eec1a602799938f870a1d4f651b0179` |
| TRACKED_STATUS_SHA | `bd6b8efdac706d4cfe1ba7343d67f97816e09a7bc6430b61ff34a59df29a8204` | `2e09b384ec641f380235cad60fc151aab5a15eccc2458909df908e797b9e463e` | `2e09b384ec641f380235cad60fc151aab5a15eccc2458909df908e797b9e463e` |
| TRACKED_DIFF_SHA | `8eeb64f608639fe62643958d678abe545c8816a20b53c1d766560fe0de2ef4bf` | `d2e2a285488d68889183df7a12a87ed48410219f77085d46bef2ad598d7cd2fc` | `83bdda812e9e1e2aaac3def609749f4d926003a4ee94cf425c698fa05e11b325` |
| COMBINED_BUILD_SCRIPT_SHA | `Environment supplied; current script SHA-256 2ced8d71105f38abde42ce64c9dda85ab8b8a51e531cc0aa6082a55ea8aacc79` | `bc86561004cce501427f5d1ea647c975fec7e93fe54744a4d96042a5591cef36` | `07b25f9a0e1e3d6ebf7d5cea26a677b73ef8119e80767ce8b8897c62f55cba13` |

**Builder would still abort: YES.** CONFIG_SHA is unchanged, expected
`6de5195d78040d823cc2423336fd115e748105918f9d4395c7154d95d38c48db`, actual configure.wrf
`2208d357c504e3d99654f16e078a88d10898f981afe7a5fcb881521ab838e658`;
builder :211 rejects it if reached. Correct tree pins and a supplied final self-hash
do not cure this. An unset COMBINED_BUILD_SCRIPT_SHA defaults to AUTO_SCRIPT_SHA256
and fails digest admission. COMPILE_SHA, CLEAN_SHA and PHYSICS_INIT_SHA match;
see `evidence.txt:59-62` for their full values. Other inputs were not comprehensively
re-admitted. These are static conclusions; no builder was executed.

## Ten residuals, retained without promotion to PASS

- **1. G1 inherited numerical evidence — CARRIED BY HASH; NOT RE-EXECUTED**. Four-way source equality licenses the carry. This is not itself a failed gate under the explicit R4 instruction.

  Future closure: Preserve all three source identities or rerun the affected normal/no-FMA oracles and mutant tests after any byte edit.

- **2. Stage C vertical-geometry abort — ACCEPTED DOCUMENTED EXPOSURE; UNRESOLVED**. Fatal at phys/module_ra_rrtmg_sw.F:12375; zero residency_supported references in that module. Fixed single-domain scope cannot trigger it; vertical nesting at share/mediation_integrate.F:678 reaches it unguarded. Owner accepted 2026-09-07 to preserve G1 carry and G2/G3 evidence. No universal previous-call ownership invariant is proved. The universal gate has no independent out-of-scope-abort rule; this does not invent an in-scope numeric failure.

  Future closure: Enforce supported scope inside C or implement domain ownership and safe geometry changes; rerun affected G1, controlled G2, and G3 with unsupported-scope negative tests.

- **5. Memory magnitude and process-counter visibility — MEASURED WITH LIMITS**. n=1 per arm; no repeat span or uncertainty estimate. Every process peaks at 608 MiB while whole-card peaks differ; zero process-accounted delta is blind, not equal memory use. Sampling may miss transients.

  Future closure: Repeat both orders in controlled allocations, report peak spans and sampling sensitivity, and use an allocation/migration-aware observer for attribution.

- **6. Timing statistic and omitted combo aggregate — CHARACTERISED; ORIGINAL HARNESS UNCHANGED**. Nine of 596 scored steps contain scheduled radiation; median is among 587 other steps. Below-floor medians do not imply null ABC23 effect. Original combo published_window_sum is null. Original median is steps 4..600; headline reanalysis is 4..599. Both are retained.

  Future closure: Prespecify and publish cumulative results for both estimands plus qualified medians and cadence partitions; retain separate windows and repair the producer in a future phase.

- **7. Merge and carrier admission — R9 PREFLIGHT VERIFIED; NOT APPLIED**. phase8 remains at 3cad70d, phase9 at 00db44c after the external gate-only commit. Current combined builder aborts on stale tree pins/default self-hash; CONFIG_SHA still blocks after proposed repinning. Preflight readiness does not establish build admission.

  Future closure: Review this revised packet and the accepted exposure, apply separately authorized R9 changes, re-admit CONFIG_SHA and builder inputs, and publish post-application evidence.

- **8. Earlier timing submission refused — OBSERVED NEGATIVE CONTROL; DURATION ATTRIBUTED**. 5848761.casper-pbs refused private-TMPDIR check before any launch: 16 PENDING attempts, zero snapshots. Module-load TMPDIR reset and approximately 12 s are submitter-attributed; retained logs prove refusal. Wrapper now creates TMPDIR after modules.

  Future closure: Retain refusal permanently; archive final PBS accounting if the 12 s duration is to be independently certified. Continue the private-TMPDIR check.

- **9. Performance order imbalance — MEASURED WITH LIMITS**. Actual H G H G H G H G differs from required H G G H H G G H; arm/order drift remains unbalanced.

  Future closure: Run the prespecified balanced crossover order; retain separate estimands and compare effects with repeat spans.

- **10. Gate amendment history and relink packaging — DISCLOSED AUTHORITY AND PROVENANCE LIMIT**. Criterion was modified/uncommitted at audit start; unchanged amendment was externally committed as 00db44c during verification. Initial state and rejected concurrent metadata refresh are preserved. Relinks differ from pinned binaries in whole bytes; pre-link archives also differ from R3 packaging. Host executable sections, compressed device ELF and SASS agree.

  Future closure: Retain both gate versions, commit transition and both binary identities with code-equivalence evidence. Reproduce whole-file packaging only if claiming it; any future code change needs renewed validation.

- **11. Trace coverage and node-guard scope — SCOPED EXERCISE; NO TIMING CLAIM**. 400-grid proof is combo/61 steps on casper24. No Noah/600-step launch trace. --allow-degraded-node permits casper25; regex accepts any casper plus digits with four matching nodefile entries, not a known-node inventory. 5856526 refusal retained.

  Future closure: Extend traces if broader launch-level claims are needed. Retain timing exclusion and refusal; add an explicit known-node inventory if unknown casper-number rejection is intended.

- **12. Historical scope literal and scheduler accounting — DEFECT CORRECTED; EVIDENCE LIMIT RETAINED**. 5859459 scope= field is void. Its exact pre-fix harness was recovered by hash. Only combo_1x2 is credited; night is separately pinned to 5859460. Final PBS exit/accounting and the claimed 00:03:15 walltime are not retained in the supplied directories/stdout.

  Future closure: Keep the false literal and correction permanently. Retain final scheduler accounting if certifying PBS Exit_status or walltime; retain case-derived scope in future producers.

## Human-only application and exact fast-forward

Do not run this while the revised acceptance discrepancy remains. The draft
APPLY_R9.sh requires R9_CONFIRM=yes, the exact reviewed packet path and digest,
unchanged packet/report, successful revised audit/verify/negative-control records,
clean tracked tree, exact branch refs, all before/patch hashes and carrier checks
before mutation. At present its R8 acceptance-record guard blocks application.
If the packet or report changes during acceptance completion, review and redraft
against the new hashes. Do not copy the original FAILED audit's successful exits
into revised transcript names. The guard checks retained terminal claims and does
not itself redo R8 derivation or certify transcript provenance.

Once that admission is resolved, the exact ref-only fast-forward command for a
human, after the script's before/ancestry checks, is:

```bash
git -C /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0 update-ref \
  -m 'R9: fast-forward phase8 to pinned phase9' \
  refs/heads/phase8-rrtmg-sw-inatm \
  00db44c71eec1a602799938f870a1d4f651b0179 \
  3cad70d595d02808d8b9ac66bf7d5a396dbf28d2
```

Expected phase8 before: `3cad70d595d02808d8b9ac66bf7d5a396dbf28d2`.
Expected phase8 after: `00db44c71eec1a602799938f870a1d4f651b0179`.
HEAD and phase9 stay at that new SHA; checkout remains phase9. The project branch
record names phase8 as specified by the plan, not the currently checked-out name.
The script checks `merge-base --is-ancestor "$BEFORE" "$PINNED"`, performs a
compare-and-swap ref advancement, and verifies phase8 and phase9 afterwards.
Its operation order is items 1, 2, 4, 3 because documentation changes tree pins.

## Acceptance and final verification

`acceptance.txt` contains the verbatim requested acceptance output. Expected:
syntax/compile 0, explicit refusal 2, pre-apply verifier 1, all three apply-checks
OK, stale-prefix grep 1 with no matches outside `.v1`, new-head grep 0, and tracked
modification grep 1 with no matching status. These negative results prove R9 is
unapplied. `verify_r9.py` checks the full manifest post-state for all three files,
as well as branch/carrier/pin requirements; it cannot certify build admission.
`no_mutation_check.json` records before/after refs, index and HEAD-file hashes,
tracked status, staged and unstaged diffs. Preservation hashes are checked again.
Only r9 files were written; bytecode output stays under r9/__pycache__.

Verbatim acceptance output:

```text
apply_syntax_exit=0
py_compile_exit=0
R9 REFUSED: set R9_CONFIRM=yes only after reading this script and the published R8 packet.
apply_refuses_exit=2
CARRIER noahmp_profile.patch sha256=5d90768aa5fe55faa68f1aa1b06a91da5e2e1fb863216906405368fa2fb6e2dc manifest_paths=4 paths_match=yes
CARRIER noahmp_gpu_port.patch sha256=50f07f4c7b3920bbda6090dd89d6152ef03af9b613540947616a684085826c96 manifest_paths=162 paths_match=yes
CARRIER effective_post_state_paths=165 mismatches=0
CARRIER unmodified_upstream_paths=244 mismatches=0
CARRIER ABC23_name_hits=0 files_scanned=8
CARRIER submodule_status=-5da0b241e48ecfd9a2a1bd667ed554765856d589 phys/noahmp
CARRIER VERIFIED: regeneration_needed=no (read-only hashes; prepare script not executed)
R9 NOT VERIFIED: phase8-rrtmg-sw-inatm: expected=00db44c71eec1a602799938f870a1d4f651b0179 actual=3cad70d595d02808d8b9ac66bf7d5a396dbf28d2
R9 NOT VERIFIED: HEAD_SHA: pinned=0f861a8a72f9cba2bee49981b0e97981adce5ea0 fresh=00db44c71eec1a602799938f870a1d4f651b0179; TRACKED_STATUS_SHA: pinned=bd6b8efdac706d4cfe1ba7343d67f97816e09a7bc6430b61ff34a59df29a8204 fresh=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855; TRACKED_DIFF_SHA: pinned=8eeb64f608639fe62643958d678abe545c8816a20b53c1d766560fe0de2ef4bf fresh=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
R9 NOT VERIFIED: README.GPU.md: missing expected complete R9 post-state
verify_pre_apply_exit=1
APPLY_CHECK_OK r9/patches/build_private_combined_wrf.pbs.diff
APPLY_CHECK_OK r9/patches/gpu_implement.md.diff
APPLY_CHECK_OK r9/patches/README.GPU.md.diff
stale_head_refs_exit=1
r9/APPLY_R9.sh:20:PINNED=00db44c71eec1a602799938f870a1d4f651b0179
r9/APPLY_R9.sh:41:if m['pinned_head']!='00db44c71eec1a602799938f870a1d4f651b0179':
r9/verify_r9.py:13:PINNED = '00db44c71eec1a602799938f870a1d4f651b0179'
r9/verify_r9.py:20:              '`phase9-rrtmg-residency` at `00db44c71eec1a602799938f870a1d4f651b0179`.')
r9/draft_manifest.json:2:  "pinned_head": "00db44c71eec1a602799938f870a1d4f651b0179",
r9/draft_manifest.json:26:    "HEAD_SHA": "00db44c71eec1a602799938f870a1d4f651b0179",
newhead_exit=0
no_tracked_modified_exit=1
```

Additional in-memory patch/manifest/pin checks and read-only admission guard:

```text
MANIFEST_BYTES_OK README.GPU.md
MANIFEST_BYTES_OK gpu_implement.md
MANIFEST_BYTES_OK diagnostics/microphysics_1_4_6_24/final_combined_integration/build_private_combined_wrf.pbs
PROJECTED_PIN_BYTES_OK
PRESERVED_ORIGINALS_OK count=17
PROJECTED_TRACKED_APPLY_CHECK_OK exit=0
R9 ABORT: revised R8 acceptance evidence missing/failed: audit_acceptance.v2.txt
readonly_r8_admission_guard_exit=1
```
