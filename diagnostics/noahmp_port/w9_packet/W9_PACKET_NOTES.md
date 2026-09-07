# W9 packet assembly notes

Written 2026-09-06. This is the "different program" from the ones that ran W0-W8: it was
assembled by reading each stage's *_RESULTS.md report, then independently re-deriving every
hash, byte count, and cross-stage claim directly from the files on disk in this session,
using `sha256sum`/`md5sum`/`git show`/Python, before writing `port_result_reference_v1.json`.
Where a recomputed value disagreed with a report's claim, both are recorded (see "Disagreements
found" below) rather than silently trusting either one.

## What was recomputed vs. quoted

**Recomputed directly from disk in this session** (not copied from any report):

- `sha256sum` of `phys/Makefile`, `dyn_em/module_initialize_ideal.F`, `share/output_wrf.F` (live).
- `git show HEAD:<path>` + `sha256sum` for the same three files, to get a pre-port reference
  independent of any report.
- `sha256sum` of the protected, never-modified copies at
  `diagnostics/pathA_20260822/build_cpu/{dyn_em/module_initialize_ideal.F,share/output_wrf.F}`,
  used as a second, disk-grounded pre-port reference for `module_initialize_ideal.F` specifically
  (see disagreement #1 below).
- A full walk of every file under `phys/noahmp/` (409 regular files, excluding the W0-established
  build-artifact exclusion set `*.o`, `*.tmp.f90`, `*.mod`, `*.a`) and every file under
  `diagnostics/noahmp_port/upstream/noahmp/` (244 files at the pinned commit), sha256'd and
  compared path-by-path. Written to `phys_noahmp_changed_files.json` in this same directory (409 records
  + 0 removed-relative-to-upstream + summary block). This is what produced the `changed=4 /
  unchanged=244 / new=161` counts and the "224 -> 385 .F90" cross-check in the main packet — I did
  not copy the "224 -> 385" number from any report; I derived it from the walk and then noticed it
  matched the number the task prompt asserted.
- `sha256sum` of the four byte-identity-gate result CSVs (jobs 5824340, 5824449, 5824630, 5824997)
  plus `md5sum` of each, confirming all four are 74,641,117 bytes with md5
  `d6d92ffb318070873bbe224f5bc9fe5c` — independently, not by reading the number out of
  `W3_2_NAMESPACE_RESULTS.md` or the plan and assuming it still held.
- `sha256sum` of the three retained binaries in `w8_performance/binaries/` (`wrf_H.exe`,
  `wrf_G.exe`, `ideal.exe`), then a Python string-equality check (not visual comparison) against
  the task's stated H and G hashes. Both matched exactly, character for character.
- `sha256sum` of `phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90`,
  `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90`, and
  `phys/noahmp/drivers/wrf/GpuDriverMainMod.F90` (live), compared against the staged sources at
  `diagnostics/noahmp_port/w3_driver/`. The live GPU driver is byte-identical to the final,
  W4c-PASS-audited staged source; `GpuDriverMainMod.F90` was read in full and matches the described
  6-line compatibility re-export exactly.
- `sha256sum` of `diagnostics/noahmp_port/w5_build/install_manifest.json`,
  `diagnostics/noahmp_port/w4_residency/w4c/audit_evidence.json`, and a handful of representative
  per-stage evidence logs (`comparison.json`, `analysis.json`, `solver_iterations.tsv`,
  `G2_RESULTS.md`/`G3_RESULTS.md`/`W7B_RESULTS.md`, `clean_build_text_comparison.tsv`,
  `finding.json`, `G3_exceeding_G1.tsv`, `aggregation.json`, `timings.tsv`, `run_medians.tsv`,
  `pins.json`), all cited by path+hash in the packet's `records.*.log_files`.
- NOAHMP_MODULES entry count in the live `phys/Makefile` (321), counted directly with `awk`.
- Node names for jobs 5831866 and 5831885 (both `casper29`), read directly from their retained
  `job.txt` files, since the *_RESULTS.md prose didn't state them inline.

**Quoted from reports, not independently re-derived** (the underlying experiment cannot be
re-run without a compiler/PBS submission, which this task forbids):

- All PBS exit codes, field-by-field numerical envelopes (the full 169-field G1 table, the
  13-field G3 excess table), mutant descriptions, and the W6D matched-control methodology.
- The "P" binary hash (`368a1e9...`) named in `G2_RESULTS.md` — no retained copy of this specific
  binary was found under `diagnostics/noahmp_port/` (only H/P0 and G survive in
  `w8_performance/binaries/`), so it is recorded as reported-only and flagged as such in the
  packet (`binaries.P_and_P0_g2_only`).
- The W6/W6D device-envelope mechanism attributions (M1/M2, FMA-contraction reconstructions) —
  these rest on disassembly/PTX evidence retained in the W6 directories that I did not re-derive
  (re-deriving them would require recompiling with a disassembler, out of scope here).

## Disagreements found

1. **`dyn_em/module_initialize_ideal.F`: git HEAD is not a valid pre-port reference.**
   `git show HEAD:dyn_em/module_initialize_ideal.F` hashes to
   `fb6bb301f621d8dae9ecca856ffa6f0a8d2e1cd6341f52ab94f577776ced2a0`, but
   `FIXTURE_RESULTS.md`/`REBUILD_RESULTS.md` both cite the pre-Noah-MP-patch state as
   `71bbf5e5c7caf12bce29c5b18acfb1d239a974cd39138587455c6f6dd455cb31`. These are genuinely
   different files. The explanation, confirmed by `git log`: current HEAD (`02d6e63`, the Slab
   LSM commit) already carries earlier, unrelated committed edits to this file, and the
   working tree carried still-further uncommitted edits (present before this session started —
   `git status` showed this file as modified at the very start of the conversation) on top of
   that commit, before the Noah-MP mixed-mask selectors (patches 0001/0002) were ever added. So
   there are (at least) three distinct states of this one file in play: pristine-upstream, HEAD,
   and "HEAD plus prior uncommitted edits" (= the reports' "pre-patch" reference). I verified the
   reports' claimed hash independently by finding a still-untouched protected copy at
   `diagnostics/pathA_20260822/build_cpu/dyn_em/module_initialize_ideal.F` and hashing it myself —
   it matches `71bbf5e5c7...` exactly. **For `share/output_wrf.F` and `phys/Makefile`, git HEAD
   DOES match the reports' cited pre-port hash** — the discrepancy above is specific to
   `module_initialize_ideal.F`, not a general problem with using `git show HEAD` in this repo.
2. **No other disagreement was found.** Every other hash, byte count, job ID, node name, and
   headline number checked against disk (see "Recomputed" above) matched the reports exactly,
   including the two hashes the task explicitly asked me to distrust (H and G in the binaries
   section) — both are correct as given.

## What I could not verify

- The "P" G2-arm binary hash (see above) — reported only.
- The W6/W6D elementary-math mechanism attributions (M1 EXP/LOG/TANH/power ULP differences, M2
  integer-power precision) rest on retained disassembly/PTX files I did not re-disassemble or
  re-derive; I only confirmed the summary numbers quoted from `W6_RESULTS.md`/`W6D_RESULTS.md`
  are self-consistent with the retained TSVs I did hash (`solver_iterations.tsv`).
- Whether `diagnostics/noahmp_port/w5_build/install_manifest.json`'s "already installed" /
  dry-run claims still hold for a hypothetical *re-run* today — I only confirmed its stored
  hash and the live `phys/Makefile`/`phys/noahmp` state are mutually consistent with a completed
  install, not that re-running the installer script itself would still report "already installed"
  (running it was out of scope: "Do not run builds or PBS jobs").
- The exact provenance chain between W3's original driver hashes (`f355490a...`, `5f49618f...`)
  and W4's/W4b's intermediate revisions — I confirmed the FINAL W4c hash matches disk; I did not
  re-derive the W4->W4b->W4c intermediate diffs byte-by-byte (they are documented in the reports
  via `.callframe`/`.perstep` sidecar files, which I did not re-hash).
- I did not read or write anything under `diagnostics/noahmp_port/w9_audit/independent_catalogue/`,
  per the task's isolation instruction; one grep incidentally matched a filename inside that
  directory (a search for "224 -> 385" while trying to locate the source of that number) — I did
  not open the file, and I derived the number independently from my own file walk instead.

## Composite status

The packet's top-level `status` is `FAILED`, not `PASS`. This reflects the actual, current,
disk-verified state of the four gates: G1 ORACLE is FAILED at the host-normal level (only
`soilenergy` differs, contraction-only, but the universal port gate's own rule is "no tolerance
introduced" so this is not waived); G2 BUILD is FAILED on its raw check (fully explained by W7b as
a benign absolute-path-length artifact, but not upgraded to PASS by that explanation, per the same
no-waiver rule); G3 MODEL is FAILED (13-field envelope excess, with 8 of 13 now mechanistically
explained and 5 still open, plus the sea-ice list-exclusion gap). Only W5 BUILD INTEGRATION and
the final W4c residency audit reach a clean PASS. W8 PERFORMANCE is a measurement, not a gate, and
it validly ran to protocol (its own "PASS" label means exactly that, per its own first line: "PASS
means the measurement ran to protocol. It does not assert speed or additional correctness.").

I did not soften, round up, or otherwise present this as closer to a pass than the retained
evidence supports.

## Final consolidation pass (2026-09-06, same session)

This packet was assembled cooperatively by several instances working in the same session
(sharing this conversation's context); more than one independently arrived at the same
`w9_packet/` deliverable and reconciled with each other's work along the way, cross-checking
hashes rather than assuming agreement. This final pass made two small, targeted corrections
on top of that converged content, both re-verified against disk immediately before and after
editing:

- **Companion-file name mismatch, fixed.** `changed_files.'phys/noahmp/**'.companion_file` had
  drifted to name a stale intermediate filename (`noahmp_file_hashes.json`, since removed) while
  its accompanying `companion_file_sha256` already matched the actual file on disk,
  `phys_noahmp_changed_files.json`. Corrected the path field to match; the hash was already
  correct and was re-verified with `sha256sum` before the fix.
- **Two missing PBS job rows added to `records.oracle.pbs_jobs`.** The `sequence` field named
  four stages (W6/W6b/W6c/W6d) but the job table only listed W6 and W6d's job IDs; W6b
  (`5831640.casper-pbs`) and W6c (`5831821.casper-pbs`) were missing entirely. Added both, with
  node names independently confirmed by grepping `noahmp_w6b.o5831640` and `noahmp_w6c.o5831821`
  for a `casperNN` pattern (`casper36` and `casper29` respectively) -- the same method already
  used elsewhere in this file for jobs 5831866/5831885.

No other content was changed in this pass. `port_result_reference_v1.json` re-validated as
well-formed JSON after both edits (`python3 -c "import json; json.load(open(...))"`), and the
`phys_noahmp_changed_files.json` companion's own file/summary counts (409 total, 244 matched,
4 differ, 161 new) were independently recomputed from that file and cross-checked against the
main packet's `changed_files_summary`-equivalent fields -- exact agreement, no further
discrepancy found.
