# Final combined integration helpers

This directory contains fail-closed helpers for the eventual option
`1/4/6/24` combined landing.  Nothing here modifies production source or the
current `phys/physics_mmm` gitlink.

`check_physics_mmm_vendor.py` validates the post-conversion physical directory
before a clean build.  It requires exactly the 16 files from upstream commit
`550b5b494758ad2756394e93cb08b5709b8feb83`, exactly 13 upstream-identical
files, and only these three caller-pinned overlays:

- `mp_wsm6.F90`
- `mp_wsm6_effectRad.F90`
- `sf_sfclayrev.F90`

`physics_mmm_upstream_550b.tsv` is the durable 16-row upstream/live boundary
record consumed by that validator.  Its two historically modified live rows
(`mp_wsm6.F90` and `sf_sfclayrev.F90`) bind the pre-integration hidden-port
state; `mp_wsm6_effectRad.F90` is upstream-identical before the final accepted
WSM6 overlay is applied.

It also verifies the historical manifest's live hashes/classifications rather
than treating its unused columns as decoration.  It rejects directories or
entries implemented as symlinks and any extra
generated `.o`, `.mod`, `.tmp.f90`, `.pre-gpu`, log, or inner `.git` entry by
enforcing the complete physical name set.  The upstream TSV and each overlay
are SHA-256 pinned by the caller.  `test_check_physics_mmm_vendor.py` exercises
one positive and nine required fail-closed cases.

The current live gitlink working directory is expected to fail this validator:
it still contains generated build products and the not-yet-landed WSM6
sources.  A PASS is permitted only in an isolated proposed tree first, then in
the live tree after all scheme acceptances and performance gates have passed
and the user has been notified immediately before cleanup/vendor conversion.

`check_physics_mmm_git_boundary.py` separately verifies the repository
boundary.  In `pre` mode it requires the exact mode-160000 gitlink at the
pinned upstream commit and exactly one matching `.gitmodules` path stanza.  In
`post` mode it requires exactly 16 stage-zero mode-100644 paths under
`phys/physics_mmm` and no remaining matching path or stale
`phys/physics_mmm` submodule section.

`check_combined_launch_isolation.py` audits focused
`NVCOMPILER_ACC_NOTIFY` logs from the one-binary runtime matrix.  With a
caller-pinned four-scheme signature manifest, it requires the selected option
to launch every accepted required signature (including the WSM6 core and all
eight wrapper/effective-radius regions), rejects any Kessler/WSM5/WSM6/WSM7
foreign launch, and rejects an ambiguous record that matches multiple schemes.
Unmatched WRF and RRTMG kernels are retained and counted rather than
misclassified as microphysics.
`combined_launch_signatures.json` supplies the filename-level signatures used
for the four accepted source families; its hash must be pinned by the final
runner and it must be replayed against each accepted scheme's retained notify
stream before the combined job is submitted.

`accepted_source_inputs.tsv` is the single source-to-target ledger for the
combined build.  Rows whose state starts with `accepted` are closed; rows whose
state ends in `pending` are deliberately non-promotable until their independent
WRF/RRTMG chains finish.  The combined builder must reject any non-accepted row
at freeze time and must rehash each source both before staging and after the
private build.  Its suite passes two modes and twelve negative cases, including
intermediate-path and ledger symlinks, malformed row widths, pending state, and
report reuse.

`check_staged_source_targets.py` independently binds that accepted ledger to a
private or landed WRF tree.  It requires all 16 target paths to be physical,
non-symlink regular files with the accepted bytes, revalidates every ledger
source and state, and pins the ledger itself.  Its suite covers the positive
case and twelve stale, missing, symlink, pending-state, provenance, and report
reuse failures.

`stage_private_combined_sources.py` is the guarded mutating counterpart used
only inside a marker-protected private build root.  It refuses source/private
overlap, a reused `physics_mmm` target, symlinked paths, stale temporary files,
or any pending source; it creates the exact 16-file vendor tree and atomically
replaces only the accepted parent targets.  It then invokes both independent
validators on the staged result.  Its suite passes one complete fixture and
twelve boundary, provenance, state, and reuse failures.

`check_final_prerequisites.py` is the last admission gate.  Its final JSON
manifest must contain exactly five direct/build/calibration/acceptance/
performance records for each microphysics family plus the controlled RRTMG
build/gate/strict/decomposition/performance records and the independently
accepted mixed-periodic boundary repair (26 total).  Each record is
content-hashed and must contain its own
caller-pinned terminal PASS literals; missing phases, stale files, symlinks,
and merely renamed failures are rejected.  Its suite passes one complete
26-record fixture and fourteen fail-closed mutations, including duplicate JSON
keys, manifest/intermediate symlinks, and output reuse.

`render_final_prerequisites.py` derives those twenty-six rows without manual
transcription: twenty phase rows come from the four independently revalidated
scheme packets, and six rows come from one exact RRTMG result packet.  The
end-to-end suite passes its output through `check_final_prerequisites.py` and
rejects seven missing/duplicate scheme, RRTMG record/hash/literal, forged
scheme-terminal, and output-reuse cases.

`accepted_codegen_contract.json` freezes the per-object normal-production
kernel, device-function, and register profile derived from the accepted direct
and isolated WRF producers.  `check_accepted_codegen_contract.py` rejects
silent count/ceiling changes before the combined build consumes that contract;
the builder must then reproduce every row from its retained compiler and
`cuobjdump` evidence.  Its contract suite passes one positive and twenty
fail-closed mutations, including duplicate JSON keys, numeric type coercion,
symlinks, and output reuse.

`audit_combined_codegen.py` performs that build-side reproduction.  For all
six selected objects it requires exactly one normal-production compiler
invocation, the accepted generated-region count, cc70 managed-memory flags,
zero unexpected accelerator restrictions, the exact accepted device-function
and maximum-register profile, one `sm_70` architecture, and zero device stack
or local memory.  It retains each compile block and both `cuobjdump` reports.
Its parser suite passes six accepted-object positives and fourteen negative
codegen/resource/architecture mutations; the resource parser has also been
replayed successfully against the six independent accepted producer records.

`audit_combined_archive.py` parses every physical `libwrflib.a` occurrence in
archive order, including duplicate basenames, and requires nine selected
members—the six accelerator-audited microphysics objects plus `module_bc` and
the two RRTMG objects—to be unique and byte-identical to their clean-build
objects. It retains the complete ordinal table and rejects changed, absent,
duplicated, symlinked, corrupt, undersized, or output-reuse fixtures.

`compare_exact_netcdf.py` is the final runtime comparator.  It checks the full
dimension, global-attribute, variable schema/attribute, and value sets,
including nonnumeric variables, and can additionally require literal file
identity.  It is used both against each accepted isolated candidate output and
between combined-binary repeats; its suite rejects eight independent schema,
metadata, value, symlink, and report-reuse mutations.

`audit_private_combined_build.py` is the post-scheduler closure auditor.  It
requires `F/exit0`, a terminal PASS, an exact inventory/checksum bijection with
no symlinks or special files, the frozen prerequisite/source hashes, all PASS
JSON contracts, cross-consistency among retained objects/codegen/archive
members, ELF executables, and the literal accepted ideal initialization.  The
private result retains the actual linked `libwrflib.a`, a target-path-preserving
physical copy of every accepted source, and all sixteen vendored source files;
closure reparses the source ledger and archive, rebinds every retained staged
source plus all nine selected members, and rehashes the complete
13-upstream/3-overlay source partition after the private work tree has been
removed.
It also reruns the retained, caller-pinned vendor validator against the
retained upstream manifest and the three hashes embedded in the submitted
script, rather than trusting a rewriteable in-job JSON summary.  Closure also
independently reparses all six retained compiler blocks, resource tables, and
architecture reports for the six GPU-codegen objects, requiring normal-production flags, accepted GPU-region/
function/register counts, `sm_70`, and zero stack/local memory instead of
trusting the in-job codegen JSON.  Its synthetic suite passes one complete
closure and rejects nine scheduler, terminal-state, helper, codegen-evidence,
retained-source, vendor-source, accelerated-object, `module_bc`-object, and
archive mutations even when the attacker refreshes the local checksum bundle
and related reports.

`check_combined_runtime_references.py` freezes the exact seven-fixture runtime
matrix: one Kessler warm case and warm/cold cases for WSM5/6/7.  It pins the
four accepted isolated executables, activation checkers, rank-4 namelists,
wrfinputs, iofields, reference outputs, RRTMG inputs, and GPU binder.  Its suite
passes one complete matrix and rejects seventeen identity, schema, path,
symlink, hash, option, regime, and file-signature mutations.

`check_scheme_result_reference.py` validates each scheme's durable handoff
before that matrix is rendered.  It independently binds the physical source;
the direct/build/calibration/acceptance/performance roots, manifests, immutable
bundles, job logs, and exact terminal literals; the frozen policy and
performance report; and every physical runtime reference/checker/executable/
binder file.  Its suite passes one complete packet and rejects sixteen packet,
phase-root, hash, symlink, terminal-state, runtime, namelist, executable, and
report-reuse mutations.

`render_combined_runtime_references.py` consumes exactly four packets that pass
that checker, requires their binder hashes to match one physical workspace
copy, adds the exact twelve pinned RRTMG assets to every WSM fixture, and emits
the seven-fixture manifest accepted by `check_combined_runtime_references.py`.
Its end-to-end suite passes the rendered manifest through that downstream
checker and rejects six missing/duplicate-packet, binder, RRTMG, packet-hash,
and output-reuse cases.

`check_scheme_packets_match_source_ledger.py` closes the other half of that
handoff: Kessler, WSM5, and WSM7 packet source hashes must equal their accepted
ledger rows, while the WSM6 packet must contain an exact three-row physical
wrapper/core/effective-radius source bundle matching the ledger paths and
hashes.  Its suite rejects seven single-source, missing/extra/repointed bundle,
pending-state, duplicate-packet, and report-reuse cases.

`render_combined_runtime_matrix.py` consumes that validated manifest and emits
write-once, shell-safe fixture and RRTMG TSV tables.  It requires exactly seven
unique fixture keys and the complete 72-row six-fixture RRTMG Cartesian set;
its test also rejects output reuse and paths outside the runtime root.

`summarize_combined_performance.py` gates the interleaved
isolated/combined/combined/isolated runs for every fixture.  It discards the
first initialization step in each run, requires identical timestep sequences,
and compares pooled steady-step medians against the frozen combined/isolated
ratio ceiling.  Raw per-run means, medians, extrema, logs, and hashes remain in
the report; its suite rejects seven slow, incomplete, mismatched, duplicated,
invalid-policy, and output-reuse cases.

`run_private_combined_runtime.pbs` is the deliberately unfreezable-until-ready
seven-fixture consumer.  It runs the accepted isolated and one-binary combined
executables in `I1/C1/C2/I2` order, requires every output to be literally and
all-variable exact to its accepted reference, requires isolated and combined
repeats, independently checks each NetCDF `Time` record count, checks physical
activation, gates per-fixture performance, and runs
four separate notify profiles through required-launch and foreign-scheme
isolation.  Its private cleanup is marker- and prefix-guarded; persistent
evidence is write-once.  All 28 isolated/combined runtime outputs are retained
and checksum-pinned, so every reference and repeat claim remains independently
hash-replayable after the private run tree is removed.  All four focused-
profile outputs and all sixteen raw rank notify logs are retained too; launch
isolation is computed directly from those persistent copies.
The result also retains physical copies of the combined-build manifest,
checksum bundle, terminal job log, post-close build audit, and the independently
accepted runtime-reference audit.  Their submitted-script pins are rechecked
both before and after the model runs, so runtime evidence remains bound to the
exact accepted producer even if the external build directory later changes.
Every timed and profile run also retains all four `rsl.out` files, all four
`rsl.error` files, and the `mpiexec` wrapper log.  Closure therefore rechecks
288 persistent logs for per-rank success and fatal/crash signatures after the
private run tree has been removed.

`audit_private_combined_runtime.py` independently closes that result after PBS
exit.  It requires scheduler `F/exit0`, an exact inventory/checksum bijection,
all 28 output/reference SHA identities and retained runtime-output hashes, all
four retained profile-output hashes, all sixteen notify-log inputs,
all 224 timed-run rank logs, all 32 profile rank logs, all 32 wrapper logs,
and 32 record-count proofs, the complete activation/comparison/
performance/profile JSON sets, bounded finite performance ratios, and exactly
one foreign-free required-launch PASS for each option.  It extracts the helper
and producer hashes from the externally pinned submitted script, requires an
exact runtime-manifest field set/job identity, and cross-binds the retained
build manifest/job log/closure plus retained and recomputed reference audits.
It then independently
recomputes all seven performance reports and all four launch classifications
from the retained raw inputs.  Its synthetic closure suite also rejects freshly
rechecksummed retained-output, record-count, timing-report, helper-code, and
required-launch mutations, plus a fully rehashed but semantically forged build
closure and a fully repinned malformed producer-checksum bundle (one positive
and eleven required-negative cases).
