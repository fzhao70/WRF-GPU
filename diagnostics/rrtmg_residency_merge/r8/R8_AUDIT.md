# R8 — independent re-audit, revision 2

**Overall: PASS for the declared fixed single-domain universal-gate scope.** G1 is **CARRIED BY HASH**, not
re-executed. G2 and G3 change from FAILED to PASS on the evidence below; G4 remains PASS. R6 requirement 3
remains an **accepted, documented, unresolved exposure**; it has not passed a safety repair check. R9 remains
NOT APPLIED.

Audited 2026-09-08 (America/Denver). WRFROOT is `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`; packet root
is its `diagnostics/rrtmg_residency_merge` directory. `phys/`, `share/` and governing-document paths are
relative to WRFROOT; experiment paths are relative to packet root. All writes were under `r8/`. No experiment
program was imported or executed; no WRF, build, PBS command or Git mutation was performed. The only external
binary-inspection command executed was read-only `cuobjdump -sass`, with private mode-0700 TMPDIR directories
under `r8/`, retained without cleanup.

## Governing criterion and revision history

The original packet, auditor, report and audit log are preserved as
`rrtmg_residency_result_reference.v1.json`, `audit_rrtmg_residency.v1.py`, `R8_AUDIT.v1.md` and
`audit.v1.log`. The original verdicts were overall FAILED, G2 FAILED, G3 FAILED. The new JSON has a
`revision.supersedes` record and pins the prior packet:

`2f8f853bd75b11b0c23955e072b26caec880c1b5e03a0896448f447f0ca8cfd3`.

Plan `PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:312-325`, including its instruction, remains unchanged:

> **Do not round a characterised residual up to PASS.**

That instruction is applied to each residual below. Overall here aggregates the four universal gates within
their declared scope. The universal gate does not define an additional failure for the documented,
excluded-scope vertical-nesting abort; this report does not invent an in-scope comparison failure. Conversely,
the overall verdict does not resolve plan R6 requirement 3, validate nesting/concurrency, authorize a merge,
certify performance protocol compliance, or report a clean sweep of phase work.

Current authority: `UNIVERSAL_PORT_GATE.md`, SHA-256
`6b1ec98154518a55a2fde437a7a22adb501e382f4beaac8c8cbbcf759a8d307f`. At audit start, read-only Git showed
exactly ` M UNIVERSAL_PORT_GATE.md`, +17/-2: the criterion was **modified and uncommitted**. During the first
full verification it was externally committed unchanged as `00db44c71eec1a602799938f870a1d4f651b0179`
(2026-09-08 19:13:42 -0600). Current tracked status is empty. The commit changes only G2, +17/-2. Previous
criterion is preserved in `r8/UNIVERSAL_PORT_GATE.v1.md`, SHA-256
`c6df9538fe84ce136f0ffa0e7fc2149a26ea6f2d1276df464e7a5bd5a1e0012d`. The initially dirty state is preserved in
the precommit packet and `external_state_transition.json`, pinned by this packet; no Git mutation was made by
this audit.

The concurrent external refresh of three R9 draft files preserved their SHA-256 values but changed timestamps.
Verification rejected it at `r9/draft_manifest.json.stable_during_audit`; the failed output is preserved as
`verify_acceptance.v2.attempt1.txt`. The intermediate successful packet, auditor, report and log are preserved
under names containing `v2_precommit`. Full generation and verification were rerun against the committed state
with final file-stability and repository-state checks.

The amendment at `UNIVERSAL_PORT_GATE.md:67-85` is dated 2026-09-08, after the first grading. It explicitly
states it “does not lower what it requires”. Judgment: it preserves experimental isolation, forbids
compilation during linking, and retains exact command and archive invariants; it explicitly constrains
preparation. It nevertheless changes the literal admissible sequence (link ranlib=1 becomes 0). It cannot
retroactively make the old run comply. The old list could be read as applying only to the link, with
preparation outside it; the claimed logical contradiction follows only from conflating those phases. Under the
intended two-phase procedure, no experimental control is weakened. This is an acknowledged amendment to the
gate, not new evidence about the old gate text.

## What changed since the first audit and why

| Evidence | Independently derived consequence |
| --- | --- |
| `5856641.casper-pbs`, `g2_relink/run.5856641.casper-pbs.7Vbp4p/experiment/` | Correct preparation/link counts and exact relative-output command; full host/device code equivalence to pinned arms. |
| `5859459.casper-pbs`, `g3_coverage/results.5859459.casper-pbs.MSlR8A/` | combo_1x2 only, casper36, two ranks; all output bytes identical and tiles=[1]. |
| `5859460.casper-pbs`, `g3_coverage/results.5859460.casper-pbs.Ebqbk6/` | night only, casper24, four ranks; called-but-inactive SW with all output bytes identical. |
| `5859444.casper-pbs`, `r7/trace400.5859444.casper-pbs.s0ARP9/` | combo 400x400x100, 61 steps, casper24; launches and nonuniform radiation reproduced. |

| Job stdout | SHA-256 |
| --- | --- |
| 5856641.casper-pbs.OU | d2131b32d94b44f88bb7c14ef14be41cd23685dcb76a7a58483f032bfcf7c4c7 |
| g3_coverage.o5859459 | d844aef9ac81c6181e4105e6207abc244f8c9a9787e57311e6a572f9df5551bf |
| g3_coverage.o5859460 | 8d71f6b7d5f2552c43e0e503af196167d854d851eecab934cd71423ccde02979 |
| rrtmg_trace400.o5859444 | 64369917c96b1067750a2b8dee83103ace86b86f32aadf938d34ed98768b4372 |

PBS stdout for the coverage and trace jobs is at packet root: `g3_coverage.o5859459`, `g3_coverage.o5859460`,
`rrtmg_trace400.o5859444`. Relink stdout is `g2_relink/5856641.casper-pbs.OU`. Every input/result file in the
four named directories is frozen in the revision catalogue and rehashed, excluding private runtime tmp
directories. All cited stdout files and the amended authority are pinned. The full paths, digests and exact
terminal lines are in JSON `records.pbs` and `derived.G2_reaudit`.

## Independent method and historical input identity

`audit_rrtmg_residency.py` uses only Python standard-library modules. It reads archive members, ELF sections,
classic NetCDF payloads, launch logs, process traces, raw memory samples and decimal timing records
independently. It never imports `run_r5.py`, `measure_r6.py`, `run_r7.py`, `derive_r7_metrics.py`,
`verify_r4.py`, `run_g3_coverage.py`, `trace_confirm_400.py` or `relink_identical_o.py`. SASS is freshly
regenerated on each audit/verify and checked against the retained full outputs. Unsupported formats, missing
files, unexpected source changes or any hash/chain mismatch fail with a named field.

The current packet pins 4467 distinct file paths totaling 102,216,260,175 logical bytes (95.196310594 GiB).
Shared stage references are counted once per path; this is a file inventory, not a memory measurement.

The relink also pinned the then-current R8 report and packet. Their original paths now hold this revision, so
`derived.G2_reaudit.historical_input_versions` resolves those two historical job inputs to `R8_AUDIT.v1.md`
and `rrtmg_residency_result_reference.v1.json`. All declared, before and after hashes must match those
preserved bytes. This explicit version mapping prevents a self-reference to the newly emitted packet and does
not waive any old hash.

The original `evidence_catalogue.json` is unchanged. `revision_evidence_catalogue.json` explicitly records
only the gate and two trace-harness supersessions, their old hashes and exact current hashes; it does not
waive a mismatch. Both original trace files were recovered by reversing the documented changes, then matched
to the old SHA-256 pins before use as historical data. The historical G3 producer was recovered the same way.
No recovered producer was run.

| Historical file | Verified SHA-256 |
| --- | --- |
| `trace_confirm_400.v1.recovered.py` | e18facad640229856946354dcc043a1321515ed287fb98734756c7344dc96a0a |
| `trace_confirm_400.v1.recovered.pbs` | f03ec0ab31ca9bc04cb2a56d930a761c451cc2419aa61cfeffd67bc177db2db5 |
| `run_g3_coverage.5859459.recovered.py` | 80ef27c42a5bca078f3e697bb8aa8fcfd93f41ecea3f5fedba96e70989347631 |

All 3576 previous-stage output-pin occurrences are rechecked against existing unchanged files or the exact
historical versions. The new chain adds G2_REAUDIT and G3_REAUDIT before R8; each stage pins the entire
preceding stage map. This is audit assembly order, not an assertion that later documentation was a historical
runtime input. Actual job input pins and validated binary interlocks are checked separately. `--verify` leaves
packet/evidence content unchanged; only its private disassembler scratch directories are created.

## G2: amended procedure and executable identity

| Arm | Preparation compiles/ar/ranlib | Link compiles/ar/ranlib | Identical command | Raw changed members vs frozen |
| --- | --- | --- | --- | --- |
| H | 0 / 1 / 1 | 0 / 0 / 0 | True | 0 |
| G | 0 / 1 / 1 | 0 / 0 / 0 | True | 3 |

The base command is exactly `mpif90 -o wrf.exe ...`, with a relative output argument. `base.command.txt` has
no trailing newline. Its bytes equal the clean-base command captured in `g2/G2_RESULTS.json:1347`; both
retained link commands and their successful traced argv agree with it. Each link ran from its own H/G
directory. Preparation traces contain one `ar r` and one `ranlib` per arm, no compile; link traces contain one
base link, no compile/ar/ranlib. All 745 archive-member occurrences, including duplicate `track_driver.o`,
retain order. Only the three intended RRTMG member contents differ between arms; selected object and archive
contents remain unchanged across each link.

Both `matches_R3_archive_bytes` flags are **False** and remain recorded as a packaging deviation. Against the
frozen base, H changed_raw=0, G changed_raw=3; every member raw-content hash and `.text` hash also equals its
own R3 arm. Whole archive identity is not inferred from member identity. The revised gate requires
member/order/isolation invariants, not byte equality to the prior relink archive packaging.

| Arm | Pinned binary SHA-256 | Corrected relink SHA-256 |
| --- | --- | --- |
| H | 92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373 | 5abb9be860d17bf5e90dfe4a49f7d349c756820abba1e86063bb8636454ab654 |
| G | 673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17 | 56c48810ef679353bd0d54fd534a06695f91ce0efadbfa418052d456f95ce9b0 |

Shared ideal SHA-256 remains `c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41`; corrected
ideal whole-file identity is MATCH. H/G whole-file identities are MISMATCH, host `.text` identities are MATCH.
`.text` alone does not establish GPU code identity.

| Arm | SASS lines on each side | Changed line pairs | Removed + added lines | Code differences |
| --- | --- | --- | --- | --- |
| H | 825808 | 1 | 2 | 0 |
| G | 836248 | 1 | 2 | 0 |

Arm H, line 9, sole differing SASS line:

```text
identifier = /glade/derecho/scratch/fzhao/tmp/pgcudafat_xXz6vqrmars.o
identifier = /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/g2_relink/run.5856641.casper-pbs.7Vbp4p/tmp.fiZ2Ek/pgcudafatf5flpVfapmb0.o
```

Full retained SASS SHA-256: pinned `4710f51f459f07472486c5287896c0c8f0c4c63a09d7eb8660e8771eb1c3f5ab`; relink
`21189f7201519b92cb7d1da7778fad05f346d538a526d42dcc2551ab037efc21`.

Arm G, line 9, sole differing SASS line:

```text
identifier = /glade/derecho/scratch/fzhao/tmp/pgcudafatA5YzoC69ivp9.o
identifier = /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/g2_relink/run.5856641.casper-pbs.7Vbp4p/tmp.fiZ2Ek/pgcudafat9Dgl3Nchh23s.o
```

Full retained SASS SHA-256: pinned `f6f9649654c66f9bbb3a3a1a66f3a20887f1b1abc9170b48bde8ace36645f73f`; relink
`a8af154f0ad512f9d304e3b62f708bc31d331ceb06ba6f8363c9edbe6ec8cbb6`.

The fresh disassemblies contain the complete expected line counts, and only the identifier differs. Every host
section with the ELF executable flag is byte-identical and at the same address. The complete compressed device
ELF payloads inside `.nv_fatbin` are also byte-identical, including device data; thus the conclusion does not
rest solely on disassembly formatting. The differing header is 128 versus 224 bytes, yielding +96 bytes
overall. `.eh_frame` and `.eh_frame_hdr` addresses and file offsets move +96. `.data` and `.data1`
addresses/offsets do **not** move; their changed 64-bit words all target byte-identical `__nv_relfatbin` and
shift +96.

| Arm | Fatbin sizes pinned/relink | Unchanged compressed payload SHA-256 | Changed pointer words .data/.data1 |
| --- | --- | --- | --- |
| H | 6915328 / 6915424 | ba92d5c47810c01a491ee631342280f4e19325498a6321630b6ce76f4bd40ac3 | [150, 149] |
| G | 6976320 / 6976416 | dd3005aeb2925c2f9e055b6823b96809b5b43e42c7fb423b05208999bc1b85ce | [150, 149] |

Verbatim relink terminal:

```text
G2_RELINK_TERMINAL outcome=TEXT_ONLY_MATCH_OWNER_DECISION protocol=PASS command_byte_identity=MATCH H_preparation_compiles=0 H_preparation_ar=1 H_preparation_ranlib=1 H_link_compiles=0 H_link_ar=0 H_link_ranlib=0 G_preparation_compiles=0 G_preparation_ar=1 G_preparation_ranlib=1 G_link_compiles=0 G_link_ar=0 G_link_ranlib=0 H_whole=MISMATCH H_text=MATCH G_whole=MISMATCH G_text=MATCH ideal_whole=MATCH ideal_text=MATCH
```

The controlled corrected procedure produces the same executable host and device code as the binaries R5/R6/R7
validated. Those pinned binaries remain valid evidence; no code change demands a revalidation cascade. This is
code equivalence, not whole-file reproducibility. Original R3 command deviations remain in `derived.G2_build`
and the immutable v1 report. The individual compiler diagnostics are re-read: LW/SW/driver GPU regions
H=67/64/0, G=69/64/19; selected-source warnings=0 without `-w`, while full-build warning occurrences remain
1307 per arm.

## G3: exactness, decomposition, mask and exercise

R5 remains job 5847896, geometry 100x100x100, 20 seconds. Its combo_2x2, noah_rrtmg_2x2 and null_rad_2x2 have
281, 200 and 249 variables per one-record file respectively, two times per fixture, six whole-file H/G
matches. The null has no G-only residency functions and zero radiation; the active fixtures have nine
nonuniform radiative fields. Those original inputs, launch logs and output hashes were rechecked.

`combo_1x2`: node casper36, 2 ranks, decomposition [1, 2]; status EXACT. Each of two outputs contains 281
variables and one record: 562 variable-record comparisons, zero differing variables/elements. H and G have
identical file digests and all rank completion literals. Every rank has tiles=[1], preserving `num_tiles == 1`
in `phys/module_radiation_driver.F:1197-1202`.

| Output | Identical H/G SHA-256 |
| --- | --- |
| wrfout_d01_0001-01-01_12:00:00 | 79c88a7d9cf10fb6e756814adf8d84f937c11e64338a31c66339355e567241b0 |
| wrfout_d01_0001-01-01_12:00:20 | 0cdaa0c3e18f271c12c826f7bf4bd99fca905d3561587a4339670134034338f5 |

| Field at 20 s | Minimum | Maximum | Elements | Unique |
| --- | --- | --- | --- | --- |
| COSZEN | 0.9204934239387512 | 0.9204934239387512 | 9801 | 1 |
| GLW | 369.2104187011719 | 369.4779357910156 | 9801 | 5258 |
| SWDNB | 972.9420166015625 | 972.9544067382812 | 9801 | 44 |
| SWDOWN | 972.9420166015625 | 972.9544067382812 | 9801 | 41 |
| SWUPB | 109.18180847167969 | 109.18317413330078 | 9801 | 37 |

`night`: node casper24, 4 ranks, decomposition [2, 2]; status EXACT. Each of two outputs contains 281
variables and one record: 562 variable-record comparisons, zero differing variables/elements. H and G have
identical file digests and all rank completion literals. Every rank has tiles=[1], preserving `num_tiles == 1`
in `phys/module_radiation_driver.F:1197-1202`.

| Output | Identical H/G SHA-256 |
| --- | --- |
| wrfout_d01_0001-01-01_00:00:00 | e0d4615a60c3bca59f99f7aed22ad5311557f091afff84c79c11a3d57ca96d4b |
| wrfout_d01_0001-01-01_00:00:20 | eb58acedd81da119b8df61a25228f4a5ae9422c3eaf75f1332343fb8f1a387fb |

| Field at 20 s | Minimum | Maximum | Elements | Unique |
| --- | --- | --- | --- | --- |
| COSZEN | -0.9202165603637695 | -0.9202165603637695 | 9801 | 1 |
| GLW | 368.670654296875 | 368.94293212890625 | 9801 | 4802 |
| SWDNB | 0.0 | 0.0 | 9801 | 1 |
| SWDOWN | 0.0 | 0.0 | 9801 | 1 |
| SWUPB | 0.0 | 0.0 | 9801 | 1 |

Both new cases have G-only `[ozn_p_int_resident, ozn_time_int, radiation_driver]`, H-only `[]`. For night,
every rank in both arms records **20 SW dispatches**. COSZEN is negative, SWDOWN/SWDNB/SWUPB are zero over all
9801 points, and GLW remains nonzero/nonuniform. `phys/module_ra_rrtmg_sw.F:12692` sets `dorrsw=.false.` for
`coszrs<=0`; only daylit columns increment `nbatch` at :12698, and :13535 guards the compute batch with `if
(nbatch .gt. 0)`. Night has wrapper `rrtmg_swrad` launches but no `rrtmg_sw` compute kernel. This satisfies G3
clause 3: SW is called and masked off while every output, including unowned outputs, agrees bit-for-bit
between arms.

400x400x100 exercise: H rank-zero launches=264745, functions=82; G rank-zero launches=265114, functions=85.
These are rank-zero launch counts, not all-rank sums. Each arm completes 4/4 ranks and 61 sequential steps.
G-only is the same three functions, H-only empty. The initial input is hash-equal to the R7 combo initializer
output; every staged input and H/G binary is checked. All four GPU bindings independently identify casper24.

At the final trace output, all nine radiative fields vary spatially. Whole-file H/G SHA-256:
`6887f353544324118b99ac30a34609784dad9177e493fae94dc56661cf931113`.

| Field | Minimum | Maximum | Unique |
| --- | --- | --- | --- |
| ACLWUPT | 15197.0185546875 | 15197.3759765625 | 229 |
| ACSWUPT | 9986.03515625 | 9986.0791015625 | 44 |
| GLW | 369.12896728515625 | 369.4312438964844 | 9736 |
| LWDNB | 369.12896728515625 | 369.4312438964844 | 9736 |
| LWUPB | 493.73956298828125 | 494.1702880859375 | 4223 |
| OLR | 251.74606323242188 | 251.82562255859375 | 2704 |
| SWDNB | 973.7926635742188 | 973.958251953125 | 776 |
| SWDOWN | 973.792724609375 | 973.958251953125 | 690 |
| SWUPB | 109.27723693847656 | 109.29582214355469 | 691 |

The original residual #3 (absence of any 400-grid launch exercise proof) is closed for combo/61 steps.
Original residual #4 (missing decomposition and inactive SW fixtures) is closed by the separate two cases. The
trace does not cover Noah at this geometry or all 600 timed steps. It is not timing evidence; the original R7
performance logs still have ACC_NOTIFY unset and zero launch traces.

## Harness changes and scope defect

`r7/trace_confirm_400.py:110-123` adds `--allow-degraded-node` plumbing and the timing-hazard rationale.
`r7/trace_confirm_400.pbs:7-8,32` removes the active `place=excl` requirement and passes the flag. The source
cites approximately 25% slowdown on casper25; that magnitude is attributed, not independently timed here.
Speed/co-tenancy cannot manufacture an observed function launch, but completion, function sets and output
identity still must be checked. The successful trace ran on casper24; the allowance was unnecessary for its
node.

The guard rejects non-casper-number hostnames and any nodefile not containing four copies of the actual node.
It does not reject an arbitrary unlisted casper number: e.g. casper999 with four matching entries satisfies
its tests when allowed. Also, the source comment says the allowance is recorded in execution output/summary;
it is actually printed only in dry-run, and the execution confirmation has no allowance field. The PBS source
pins establish that the flag was passed. Earlier job `5856526.casper-pbs` retains the literal `TRACE400
FAILED: casper25 refused`; earlier R7 job `5848761.casper-pbs` retains `R7_RUN_FAILED: TMPDIR must be private
under this results directory`. Both refusals remain evidence of functioning checks.

`g3_coverage/run_g3_coverage.py:471-489` adds `--cases`; its PBS wrapper :31-33 forwards `G3_CASES`, allowing
a 2-rank allocation separately from the 4-rank night allocation. A defect followed: the prior terminal
hardcoded both cases at old :544. `g3_coverage/SCOPE_LITERAL_CORRECTION.md:1-21` records the correction. The
false literal remains in the original stdout and its `scope=` field is **VOID**; it contributes no coverage.
Actual case keys, staged inputs and raw results determine coverage. Current source :544-548 derives the field
from cases run; the separately pinned night job correctly prints `scope=night`.

Verbatim terminal evidence; the first terminal’s scope field is VOID, and the other two describe separate
jobs:

```text
G3_COVERAGE_TERMINAL=COMPLETE_EXACT scope=combo_1x2,night
G3_COVERAGE_TERMINAL=COMPLETE_EXACT scope=night
TRACE400 EXERCISE CONFIRMED; combo only; traced timings are not performance evidence
```

The exact pre-fix producer SHA-256 is preserved in the recovered file above, and matches the first job’s
historical pin. The current corrected producer SHA-256 is
`03d9a9f46666e82779a3a50ccf6bbddf45a6d6c9152c81ed27c8345ed0a4958b`; it matches the night job. This is a defect
found and corrected, with both versions and false output retained, not an unexplained hash exemption.

## Unchanged G1 and R6 findings

G1 is **carried by hash, not re-executed** under plan R4:242-256. For all three sources, live = R0 arm G =
assessment ABC23 = isolated patch result. R2 remains option (a), validating the combination with the guard
unchanged. Normal/strict oracle results and all six rejecting mutants are inherited and re-read, not rerun.
Any byte edit invalidates the affected carry and requires renewed oracle/build/model evidence.

| Source | Four-way equal SHA-256 |
| --- | --- |
| phys/module_ra_rrtmg_lw.F | b95fba0406425938ce985e68a17a01ccc82faec76a3271a54c1d8b689e19d8c6 |
| phys/module_ra_rrtmg_sw.F | 4281d3206047e840626db7445d196133fe648bc12d60b4d59cd64017b238338f |
| phys/module_radiation_driver.F | abfcd5db97d97fe21400fff2751878f92ff490c7b57a0d3b1aaaaae8b244ed7a |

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

Explicit process metric: `process_accounted_peak_delta_mib = 0.0`. All eight process peaks are 608 MiB. The
metric cannot see the whole-card difference; it does not establish equal memory use. R6 remains n=1 per arm,
sampled peaks with no repeat span.

## Unchanged R7 estimands and R9 admission

| Estimand | Metric, steps 4..599 | H seconds | G seconds | G−H percent | Span seconds | Comparison |
| --- | --- | --- | --- | --- | --- | --- |
| combo | window_sum | 780.64009 | 771.292485 | -1.197428% | 4.12945 | decrease exceeds repeat span |
| combo | step_median | 0.893215 | 0.890370 | -0.318512% | 0.004935 | below the repeat floor |
| noah | window_sum | 640.853675 | 630.664835 | -1.589886% | 3.51565 | decrease exceeds repeat span |
| noah | step_median | 0.622440 | 0.6189425 | -0.561902% | 0.005545 | below the repeat floor |

R7 job 5848763 on casper08 retains 16 runs, 64 successful rank logs, 9600 timing records, 648 scheduler
snapshots and 32 hashed history outputs. The STEPRA=60 step median is structurally blind to the nine
radiation-containing steps among 596 scored values; its below-repeat-floor verdict is a property of the
statistic, not a null ABC23 result. Original producer medians use steps 4..600; the independent headline uses
4..599. Original combo cumulative publication remains null; the independent sum above remains valid. Actual H
G H G H G H G order differs from prescribed H G G H H G G H; drift/order is not balanced. Timings from the
trace job are excluded.

History equality remains within each configuration/timestamp group of eight files, not across all
configurations or timestamps. Earlier R7 refusal retains 16 PENDING attempts and no snapshots; its approximate
12-second duration is attributed, not final PBS accounting. R7’s reported final 03:35:15/exit 0 likewise
remains distinct from the last retained running-state scheduler snapshot and independently checked WRF
completions.

R9 is **NOT APPLIED**. Phase8 remains `3cad70d595d02808d8b9ac66bf7d5a396dbf28d2`, phase9
`00db44c71eec1a602799938f870a1d4f651b0179`. The combined builder still would abort; CONFIG_SHA remains
mismatched even after proposed tree repinning. The external gate commit changes the current HEAD requirement;
tracked status/diff are now clean. The commit did not apply R9. No carrier preparation or admission was
executed by this audit.

| Builder requirement | Configured | Observed |
| --- | --- | --- |
| CONFIG_SHA | 6de5195d78040d823cc2423336fd115e748105918f9d4395c7154d95d38c48db | 2208d357c504e3d99654f16e078a88d10898f981afe7a5fcb881521ab838e658 |
| HEAD_SHA | 0f861a8a72f9cba2bee49981b0e97981adce5ea0 | 00db44c71eec1a602799938f870a1d4f651b0179 |
| TRACKED_DIFF_SHA | 8eeb64f608639fe62643958d678abe545c8816a20b53c1d766560fe0de2ef4bf | e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855 |
| TRACKED_STATUS_SHA | bd6b8efdac706d4cfe1ba7343d67f97816e09a7bc6430b61ff34a59df29a8204 | e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855 |

## Per-gate verdicts and overall criterion

| Gate | Verdict | Criterion |
| --- | --- | --- |
| G1 | CARRIED BY HASH | Plan R4:242-252 explicitly licenses carry on source identity; universal G1:43 normal/no-FMA/mutant evidence is inherited. |
| G2 | PASS | UNIVERSAL_PORT_GATE.md:62-85 (amended after first grading, committed externally as 00db44c during re-audit): per arm preparation ar r=1/ranlib=1/compiles=0; link compiles/ar/ranlib=0, one byte-identical base command; only intended members change, order and selected hashes stable. Job 5856641 meets these; host/device code identity preserves the validated pins. |
| G3 | PASS | UNIVERSAL_PORT_GATE.md:95-106,188: all output bytes agree, R5 null and varying work retained; 5859459 supplies 1x2, 5859460 called-but-inactive SW, 5859444 combo 400x400x100 launch and spatial-work proof. No tolerance and no coverage from the void scope field. |
| G4 | PASS | UNIVERSAL_PORT_GATE.md:109-123,177-178: independent standard-library raw derivation, exact binary/stage pins, recovered historical harness hash, and rejection of corrupted input. Experiment programs are neither imported nor executed. |

Overall PASS: all four universal gates are met or explicitly carried for the declared scope. G2 changes only
because of the disclosed gate amendment plus corrected relink and host/device identity; G3 changes only
because all three specific missing evidence items now exist and were independently re-derived. No remaining
exposure or measurement limitation is assigned PASS. Plan R6 requirement 3 remains unresolved, and this is not
unrestricted phase completion or R9 admission.

## Full remaining residuals and what a future phase must do

- **Residual 1: G1 inherited numerical evidence — CARRIED BY HASH; NOT RE-EXECUTED**. Four-way source equality
licenses the carry. This is not itself a failed gate under the explicit R4 instruction.

   Criterion: Plan R4:242-252 and R8:318; UNIVERSAL_PORT_GATE.v1.md:43,94. Future closure: Preserve all three
   source identities or rerun the affected normal/no-FMA oracles and mutant tests after any byte edit.

- **Residual 2: Stage C vertical-geometry abort — ACCEPTED DOCUMENTED EXPOSURE; UNRESOLVED**. Fatal at
phys/module_ra_rrtmg_sw.F:12375; zero residency_supported references in that module. Fixed single-domain scope
cannot trigger it; vertical nesting at share/mediation_integrate.F:678 reaches it unguarded. Owner accepted
2026-09-07 to preserve G1 carry and G2/G3 evidence. No universal previous-call ownership invariant is proved.
The universal gate has no independent out-of-scope-abort rule; this does not invent an in-scope numeric
failure.

   Criterion: Plan R6 requirement 3:292; UNIVERSAL_PORT_GATE.v1.md:80,87 scope must not exceed exercised
   fixtures. Future closure: Enforce supported scope inside C or implement domain ownership and safe geometry
   changes; rerun affected G1, controlled G2, and G3 with unsupported-scope negative tests.

- **Residual 5: Memory magnitude and process-counter visibility — MEASURED WITH LIMITS**. n=1 per arm; no
repeat span or uncertainty estimate. Every process peaks at 608 MiB while whole-card peaks differ; zero
process-accounted delta is blind, not equal memory use. Sampling may miss transients.

   Criterion: Plan R6 requirement 2:288; UNIVERSAL_PORT_GATE.v1.md:94 (measure what is claimed). Future
   closure: Repeat both orders in controlled allocations, report peak spans and sampling sensitivity, and use
   an allocation/migration-aware observer for attribution.

- **Residual 6: Timing statistic and omitted combo aggregate — CHARACTERISED; ORIGINAL HARNESS UNCHANGED**.
Nine of 596 scored steps contain scheduled radiation; median is among 587 other steps. Below-floor medians do
not imply null ABC23 effect. Original combo published_window_sum is null. Original median is steps 4..600;
headline reanalysis is 4..599. Both are retained.

   Criterion: UNIVERSAL_PORT_GATE.v1.md:119,121,94. Future closure: Prespecify and publish cumulative results
   for both estimands plus qualified medians and cadence partitions; retain separate windows and repair the
   producer in a future phase.

- **Residual 7: Merge and carrier admission — R9 PREFLIGHT VERIFIED; NOT APPLIED**. phase8 remains at 3cad70d,
phase9 at 00db44c after the external gate-only commit. Current combined builder aborts on stale tree
pins/default self-hash; CONFIG_SHA still blocks after proposed repinning. Preflight readiness does not
establish build admission.

   Criterion: Plan R9:327; UNIVERSAL_PORT_GATE.v1.md:33-34 hash-pinned admission. Future closure: Review this
   revised packet and the accepted exposure, apply separately authorized R9 changes, re-admit CONFIG_SHA and
   builder inputs, and publish post-application evidence.

- **Residual 8: Earlier timing submission refused — OBSERVED NEGATIVE CONTROL; DURATION ATTRIBUTED**.
5848761.casper-pbs refused private-TMPDIR check before any launch: 16 PENDING attempts, zero snapshots.
Module-load TMPDIR reset and approximately 12 s are submitter-attributed; retained logs prove refusal. Wrapper
now creates TMPDIR after modules.

   Criterion: UNIVERSAL_PORT_GATE.v1.md:94,162. Future closure: Retain refusal permanently; archive final PBS
   accounting if the 12 s duration is to be independently certified. Continue the private-TMPDIR check.

- **Residual 9: Performance order imbalance — MEASURED WITH LIMITS**. Actual H G H G H G H G differs from
required H G G H H G G H; arm/order drift remains unbalanced.

   Criterion: UNIVERSAL_PORT_GATE.md:133. Future closure: Run the prespecified balanced crossover order;
   retain separate estimands and compare effects with repeat spans.

- **Residual 10: Gate amendment history and relink packaging — DISCLOSED AUTHORITY AND PROVENANCE LIMIT**.
Criterion was modified/uncommitted at audit start; unchanged amendment was externally committed as 00db44c
during verification. Initial state and rejected concurrent metadata refresh are preserved. Relinks differ from
pinned binaries in whole bytes; pre-link archives also differ from R3 packaging. Host executable sections,
compressed device ELF and SASS agree.

   Criterion: UNIVERSAL_PORT_GATE.md:67-85; G4 artifact identity. Future closure: Retain both gate versions,
   commit transition and both binary identities with code-equivalence evidence. Reproduce whole-file packaging
   only if claiming it; any future code change needs renewed validation.

- **Residual 11: Trace coverage and node-guard scope — SCOPED EXERCISE; NO TIMING CLAIM**. 400-grid proof is
combo/61 steps on casper24. No Noah/600-step launch trace. --allow-degraded-node permits casper25; regex
accepts any casper plus digits with four matching nodefile entries, not a known-node inventory. 5856526
refusal retained.

   Criterion: UNIVERSAL_PORT_GATE.md:102; section 2. Future closure: Extend traces if broader launch-level
   claims are needed. Retain timing exclusion and refusal; add an explicit known-node inventory if unknown
   casper-number rejection is intended.

- **Residual 12: Historical scope literal and scheduler accounting — DEFECT CORRECTED; EVIDENCE LIMIT
RETAINED**. 5859459 scope= field is void. Its exact pre-fix harness was recovered by hash. Only combo_1x2 is
credited; night is separately pinned to 5859460. Final PBS exit/accounting and the claimed 00:03:15 walltime
are not retained in the supplied directories/stdout.

   Criterion: UNIVERSAL_PORT_GATE.md:109-123 G4. Future closure: Keep the false literal and correction
   permanently. Retain final scheduler accounting if certifying PBS Exit_status or walltime; retain
   case-derived scope in future producers.

## Claims not reproduced literally

1. The reported “2 differing SASS lines” is one differing line pair per arm (line 9); a diff shows two lines
only when counting its removed and added lines. Counts 825808/836248 and zero code differences are reproduced.

2. `.data` and `.data1` do not shift in section address or file offset (both deltas 0). Their changed
device-registration pointers shift +96. The two unwind sections shift +96, and fatbinary size increases 96.

3. Unknown-node refusal is not an inventory check: arbitrary casper-number names with four matching entries
pass the allowed branch. Nonmatching names and rank allocations remain refused. The claimed approximately 25%
slowdown is source attribution only; no timing experiment was run.

4. The claimed final PBS exit statuses and combo decomposition walltime 00:03:15 have no retained final
accounting in the supplied new result directories/stdout. WRF completion, zero launch return codes, wrapper
JOB_EXIT=0, nodes and field comparisons were reproduced. Walltime is not substituted from file timestamps.

5. The old gate was contradictory only under a conflated-phase reading. Its list could be read as link-only;
the amendment explicitly changes that list. “Does not lower” is defensible for experimental control, not
literal equivalence of old and new acceptance procedures.

6. The claim that the gate is currently uncommitted ceased to hold during the audit: initial status ` M`,
current tracked status empty, committed as `00db44c71eec1a602799938f870a1d4f651b0179`. Gate SHA-256 remained
unchanged; this external transition was preserved and the full checks rerun.

Additional finding: the trace source’s comment promises an allowance field in execution stdout/summary, but no
such execution field is present; only the dry-run prints it. PBS source passes the flag, and four raw bindings
prove casper24. These qualifications preclude saying “all reproduced”.

## Historical discrepancies retained

Original D1–D19 remain in the new JSON and immutable v1 report, with their original file:line references. D1
refers to the old G2 run and archived v1 authority; it is not the current grading. Timing, probe, geometry,
builder and precedent distinctions are unchanged. New D20 records the false scope literal. No evidence file
was edited to repair a discrepancy.

## Acceptance and corrupted-packet negative control

The verbatim acceptance transcript below is from the final commands run at packet root. Exit zero means
successful audit verification; the overall verdict is explicitly printed. The copied-packet control changes
only `binaries.H.sha256` to 64 zeroes in `r8/corrupted_packet.v2.json`; the real packet and evidence are
unchanged. Earlier development attempts remain in `reaudit_attempt1.txt` and `revision_recheck_attempt*.txt`;
their failures were parser expectations corrected in the auditor, not alterations to experiment evidence.
`audit_acceptance.v2.interrupted_state_review.txt` retains a deliberate interruption (wrapper exit 130) while
removing a stale phase9 reference from the residual text after the external commit.

### Concurrent-change verification failure, retained verbatim

```text
R8_AUDIT FAILED: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r9/draft_manifest.json.stable_during_audit: expected=(1897, 1788881968000000000, 1788881968000000000) recomputed=(1897, 1788916472000000000, 1788916472000000000)
verify_exit=1
```

### Historical-report-pin rejection, retained verbatim

The first committed-state generation rejected the changed report at its old relink input pin. The auditor was
corrected to resolve both historical R8 inputs to their exact v1 files; the full run was repeated. New
evidence checks now precede the large R7 hash pass.

```text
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
R8_CHECK amended gate and corrected relink, including fresh private-TMPDIR SASS
R8_AUDIT FAILED: relink.declared_input./glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r8/R8_AUDIT.md: expected='32973fdaf49755199495262bd01af0e6ceecd7435de8c6a33ed05352206c7ffc' recomputed='5b595a8db90dbaf8b0e989628d88c293be76a467ea0e1d1c42378f9118461046'
audit_exit=1
```

