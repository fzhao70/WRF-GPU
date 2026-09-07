# W0 results — carrier and baseline reconstruction

Date: 2026-09-03

**Outcome: PASS — the 248-entry live source proposition is exactly pinned upstream + profiler.**

## Outcome

The carrier programs are implemented and the required live-tree proof passes.  The verifier scans
all 568 non-directory entries, reports 320 regular live-only generated artifacts in a separate
named exclusion set, and keeps all remaining entry types in the source proposition.  Its upstream
denominator remains 248; all 248 entries are present, the only four changes are exactly the
profiler post-state, and reverse reconstruction has zero byte mismatches.

No file under `phys/` was changed and none of the 320 build products was removed.  The proof below
therefore establishes the source claim (“pinned commit + profiler”) while separately and plainly
reporting that the live directory also contains build output.

Delivered programs:

- `diagnostics/noahmp_port/verify_live_tree_is_upstream_plus_profiler.py`
- `patches/noahmp_gpu_port/build_port_carrier.py`
- `patches/noahmp_gpu_port/prepare_noahmp_gpu_sources.sh`

The final `noahmp_gpu_port.patch` and its `source_manifest.tsv` are intentionally absent.  Their
input is the post-W2 WRF-indexed tree, which does not exist yet.  In their absence, the prepare
script enters profiler-only mode.

## Pinned upstream and live-tree proof

The upstream checkout reports HEAD
`5da0b241e48ecfd9a2a1bd667ed554765856d589`, is clean according to
`git status --porcelain --untracked-files=all`, and the parent gitlink reports the same object.

This is the verbatim terminal literal from running deliverable 1 on the live tree:

```text
$ diagnostics/noahmp_port/verify_live_tree_is_upstream_plus_profiler.py; printf 'exit_code=%s\n' "$?"
Pinned upstream HEAD: 5da0b241e48ecfd9a2a1bd667ed554765856d589
CRLF policy: upstream phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90 is raw CRLF; only that file is normalized to LF before profiler patching and reverse-reconstruction comparison. No other byte normalization is allowed.
Scanned all non-directory entries: upstream=248 live=568
=== GENERATED-ARTIFACT EXCLUSION SET (reported separately) ===
Definition: regular files present only in live tree whose basenames match one named pattern
Named patterns: *.o, *.tmp.f90, *.mod, *.a
Excluded count: 320
Pattern histogram:
  *.o: 160
  *.tmp.f90: 160
  *.mod: 0
  *.a: 0
Excluded-path assertion: PASS — every excluded path is a regular live-only file matching exactly one named pattern
=== SOURCE-TREE PROPOSITION (all remaining entries) ===
Source proposition denominator: upstream=248; live_after_exclusions=248
Changed common entries: drivers/wrf/NoahmpDriverMainMod.F90, drivers/wrf/NoahmpIOVarType.F90, drivers/wrf/NoahmpWRFmainMod.F90, src/NoahmpMainMod.F90
Reverse profiler patch: PASS; common-entry byte mismatches after reverse=0
Reverse reconstruction: PASS — every upstream entry reproduced byte-for-byte under the stated one-file CRLF policy
RESULT: PASS — all source entries in live phys/noahmp are exactly pinned upstream + profiler
LIVE BUILD OUTPUT: PRESENT — 320 generated artifacts are reported separately above
exit_code=0
```

Important separation of findings:

- The semantic/common-file part passes: the only four common files that differ are the four named
  by `noahmp_profile.patch`, every live post-hash equals `source_manifest.tsv`, reverse patching
  succeeds, and all 248 reconstructed common entries compare with zero byte mismatches.
- The live directory also contains 320 regular build products.  All match the explicit named set:
  160 `*.o`, 160 `*.tmp.f90`, zero `*.mod`, and zero `*.a`; there are no unmatched live-only paths.
  They are reported separately and are not merged into the 248-entry source proposition.
- The sole byte-normalization exception is explicit: pinned upstream
  `drivers/wrf/NoahmpDriverMainMod.F90` has CRLF bytes with raw hash
  `b499511fcd0e3f10bee7a1f2fcbce32642aba2d4f80a1e945de7e670dbcf940b`; it is converted to LF and
  checked against normalized hash
  `8f11367376492e2590f83b1395ea9d2db14e6fd856ac7681b08b7e3bb48365fe` before patching.  No other
  normalization is permitted.

For completeness, this is the positive control on a scratch tree copied from the pinned upstream
reference and prepared with the profiler carrier.  It remains additional regression evidence; the
live-tree proof itself now passes above:

```text
$ diagnostics/noahmp_port/verify_live_tree_is_upstream_plus_profiler.py --live-tree /glade/derecho/scratch/fzhao/tmp/noahmp-w0-apply.HhXjXR/phys/noahmp; printf 'exit_code=%s\n' "$?"
Pinned upstream HEAD: 5da0b241e48ecfd9a2a1bd667ed554765856d589
CRLF policy: upstream phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90 is raw CRLF; only that file is normalized to LF before profiler patching and reverse-reconstruction comparison. No other byte normalization is allowed.
Scanned all non-directory entries: upstream=248 live=248
=== GENERATED-ARTIFACT EXCLUSION SET (reported separately) ===
Definition: regular files present only in live tree whose basenames match one named pattern
Named patterns: *.o, *.tmp.f90, *.mod, *.a
Excluded count: 0
Pattern histogram:
  *.o: 0
  *.tmp.f90: 0
  *.mod: 0
  *.a: 0
Excluded-path assertion: PASS — every excluded path is a regular live-only file matching exactly one named pattern
=== SOURCE-TREE PROPOSITION (all remaining entries) ===
Source proposition denominator: upstream=248; live_after_exclusions=248
Changed common entries: drivers/wrf/NoahmpDriverMainMod.F90, drivers/wrf/NoahmpIOVarType.F90, drivers/wrf/NoahmpWRFmainMod.F90, src/NoahmpMainMod.F90
Reverse profiler patch: PASS; common-entry byte mismatches after reverse=0
Reverse reconstruction: PASS — every upstream entry reproduced byte-for-byte under the stated one-file CRLF policy
RESULT: PASS — all source entries in live phys/noahmp are exactly pinned upstream + profiler
LIVE BUILD OUTPUT: ABSENT — no generated artifacts were excluded
exit_code=0
```

## Prepare script: profiler-only live run

The script first reconstructs the carrier stages in a scratch preflight, verifies every profiler
raw/normalized/post hash and the patch's self-hash, then checks the target.  The live tree already
has all four profiler post-hashes, so the script takes its idempotent path and does not write the
tree.  Verbatim terminal literal:

```text
$ patches/noahmp_gpu_port/prepare_noahmp_gpu_sources.sh; printf 'exit_code=%s\n' "$?"
Noah-MP GPU sources: port carrier absent; profiler-only mode
Noah-MP GPU sources: profiler-only post-state hashes verified (idempotent)
exit_code=0
```

The prepare script deliberately does not use arbitrary extra files to decide carrier idempotence;
it validates all upstream counterparts against allowed upstream/intermediate/post hashes and all
manifest paths.  The independent deliverable-1 verifier proves every one of the 248 source entries
and separately reports the 320 named build products above.

## Deliberately corrupted negative control

The negative target is a scratch copy under `/glade/derecho/scratch/fzhao/tmp/`.  The `sed` command
changes exactly the first byte of `NoahmpIOVarType.F90` from `m` to `n` (`module` to `nodule`).  The
script refuses the unknown state before restoration, leaves the corrupted hash unchanged, names
the path, and prints both allowed hashes plus the observed hash.

```text
$ negative_root=$(mktemp -d /glade/derecho/scratch/fzhao/tmp/noahmp-w0-negative.XXXXXX)
$ mkdir -p "$negative_root/phys"
$ rsync -a phys/noahmp/ "$negative_root/phys/noahmp/"
$ sed -i '1s/module/nodule/' "$negative_root/phys/noahmp/drivers/wrf/NoahmpIOVarType.F90"
$ printf 'negative_root=%s\n' "$negative_root"
negative_root=/glade/derecho/scratch/fzhao/tmp/noahmp-w0-negative.pd2Vtv
$ sha256sum "$negative_root/phys/noahmp/drivers/wrf/NoahmpIOVarType.F90"
abeb80852c9036cc6de489ff66addce55d83be23e0ec52d4619df15230500a49  /glade/derecho/scratch/fzhao/tmp/noahmp-w0-negative.pd2Vtv/phys/noahmp/drivers/wrf/NoahmpIOVarType.F90
$ NOAHMP_TREE="$negative_root" patches/noahmp_gpu_port/prepare_noahmp_gpu_sources.sh; printf 'exit_code=%s\n' "$?"
Noah-MP GPU sources: port carrier absent; profiler-only mode
NOAHMP GPU CARRIER ABORT: refusing to overwrite unknown current state hash mismatch for phys/noahmp/drivers/wrf/NoahmpIOVarType.F90: expected_sha256=69dfd4adad379c7cd2b8b82085ce4bce56c43676ece92e254d8a03371a475533 fbcf6f68917286df6e03def0f79812504859472b52cef2442b98a06e730e6d80 actual_sha256=abeb80852c9036cc6de489ff66addce55d83be23e0ec52d4619df15230500a49
exit_code=1
```

## Port carrier generator

`build_port_carrier.py PORTED_TREE UPSTREAM_REFERENCE` performs these checks before emitting
anything:

1. resolves either a Noah-MP root or a tree containing `phys/noahmp`;
2. verifies the pristine upstream checkout HEAD and the parent WRF gitlink against the pin;
3. discovers the ported tree's manifest (or accepts `--input-manifest`), requires a generator input
   record for every file supplied by that tree, compares every existing counterpart's recorded
   input hash to the raw upstream byte hash, requires `NEW` for files absent upstream, and checks
   recorded output hashes when present;
4. reconstructs and hash-verifies the profiled-upstream pre-state, including the explicit CRLF to
   LF conversion;
5. emits a deterministic unified patch against that pre-state, with `/dev/null` hunks for new
   files, then applies the generated patch to a fresh scratch baseline and verifies every post-hash;
6. writes `noahmp_gpu_port.patch` and `source_manifest.tsv` atomically.  The manifest has the same
   four columns and three pin/self-hash comment lines as the profiler carrier.  New files use
   `NEW` in both pre-hash columns.

A two-file scratch test (one changed file and one new file) generated a carrier, restored
upstream, applied profiler then port, verified all hashes, and passed a second idempotent run.  A
second test changed the existing file's recorded input hash to 64 zeroes; the generator exited 1
with:

```text
NOAHMP PORT CARRIER BUILD ABORT: provenance mismatch for phys/noahmp/src/AtmosForcingMod.F90: manifest_input_sha256=0000000000000000000000000000000000000000000000000000000000000000; upstream_actual_sha256=781fc368eada3c25391dd82f6a203ddf885b41f6ef2ec6753d3d366c76cfa932; record=bad_input_manifest.json/files[0]
```

This test is only a program mechanics test.  It does not stand in for the absent post-W2 tree and
its hashes are not a port result.

## Trap: a clean `patch` exit is not evidence the profiler survived the port

Almost all profiler hunks have zero context, so `patch` can accept them at line-number locations
without proving their semantic anchors.  Here `patch --dry-run --fuzz=0` reported 29/29 hunks as
“succeeded,” yet 28/29 placements were semantically wrong; only driver hunk 1 remained textually
valid.  The W2/W3 operational rule is therefore regeneration against the ported text with real
context, never re-application of the existing profiler hunks.

## Profiler/port conflict decision

Decision: **retain the profiler, but regenerate its shared-file instrumentation against the ported
text.  Do not apply the existing shared-file hunks directly and do not drop profiling.**

The evidence is stronger than an ordinary context conflict.  Almost all profiler hunks have zero
context.  Against copies of the actual s9 files, `patch --dry-run --fuzz=0` reported all 14
`src/NoahmpMainMod.F90` hunks and all 15 driver hunks as successful.  The result is nevertheless
invalid:

- Main hunks 1–2 put a conditional `subroutine NoahmpMain(noahmp, ProfileDetail, ...)` before
  `contains`, while leaving the port's real `subroutine NoahmpMain(noahmp, status)` in place.
- Main hunk 3 lands before the port routine's `implicit none` and real dummy declarations.
- Main hunks 4–7 land before, rather than after, the first stage calls.  Hunks 9–14 likewise drift
  to earlier stage boundaries; hunk 14 prints the “balance_check” record before the port's balance
  calls.
- Driver hunk 2 lands inside the serial `do i` loop, hunk 3 lands after the per-column call, hunks
  4–8 land in unrelated parts of `NoahmpDriverPrepare`/`NoahmpDriverColumn`, and hunks 9–15 are
  placed after `end module` or otherwise outside their intended scope.

The staged tree has no `drivers/wrf/NoahmpDriverMainMod.F90`; as directed by the plan's flavour
identity finding, this inspection used its corresponding
`drivers/hrldas/NoahmpDriverMainMod.F90`.  Exact locations in the eventual W2 WRF-indexed driver
remain unverified.

### Actual hunk disposition

Hunk numbers below are per file in `noahmp_profile.patch`.

| file | hunk(s) | on-disk disposition |
|---|---:|---|
| `src/NoahmpMainMod.F90` | 1–2 | Conflict.  The port added mandatory `status`; regenerate the conditional declarations as `NoahmpMain(noahmp, status, ProfileDetail, ProfileTimeStep, ProfileSample)` versus `NoahmpMain(noahmp, status)`. |
| | 3 | Conflict as a hunk; most payload is reusable.  Optional dummies and timing locals must follow the port's `implicit none`, `noahmp`, `status`, and `soa_icol_` declarations. |
| | 4–6 | Conflict as positioned hunks; their clock payload survives and must be re-anchored after `ProcessAtmosForcing`, `GeneralInit`, and `BalanceWaterInit`. |
| | 7 | Conflict.  `PhenologyMain(noahmp, status)` and its early failure return replaced the old call boundary; timestamp/failure policy must be explicit. |
| | 8 | The clock payload can represent the now-empty specialized irrigation stage, but the old line-number hunk is not safe and must be regenerated at the end of that empty stage. |
| | 9–10 | Conflict as positioned hunks; re-anchor after the surviving canopy and precipitation calls. |
| | 11 | Conflict.  `EnergyMain` now takes `status` and can return early; timestamp/failure handling must follow the accepted status path. |
| | 12 | Payload survives; regenerate it after the surviving `WaterMain` call. |
| | 13 | Conflict as positioned.  Crop work is removed but generic biochemistry remains; put clock 10 after the remaining biochemistry stage. |
| | 14 | Conflict.  The balance-check calls now carry `status`; emit the final clock/record after the accepted balance path, not before it. |
| `drivers/wrf/NoahmpDriverMainMod.F90` | 1 | Survives textually: the guarded `use NoahmpIOVarType, only : NoahmpProfile...` block remains valid in the port's use list.  It still needs regeneration in the final patch so it has real context. |
| | 2–3 | Conflict as hunks.  Declarations/initialization are reusable only after assigning state to the new serial/parallel entry points; the old insertion lands in executable loop code. |
| | 4–5 | Conflict.  Reset/setup were split into `NoahmpDriverPrepare` and parameter packing, so the timing boundaries need new anchors or explicit timing returned from the helper. |
| | 6 | Conflict.  The specialized driver rejects sea ice in `assert_s4_io`; there is no old sea-ice branch to instrument.  The specialized count is therefore zero, while fallback accounting belongs to the host/fallback arm. |
| | 7–8 | Conflict.  The water skip is now `io%xland(i,j) >= 1.5_kind_noahmp`, and the serial and parallel loops are separate.  Land/water counts and sample selection must be race-free in both. |
| | 9 | Conflict.  Input transfers moved into `NoahmpDriverColumn`; the input timestamp must move with them. |
| | 10 | Conflict.  The specialized driver has no glacier branch; its sample kind cannot be copied from the old split. |
| | 11–12 | Conflict.  The core call is now `NoahmpMain(noahmp, status)`; regenerated optional profile arguments must follow `status` while macro-off retains that exact call. |
| | 13 | Conflict.  Core timing belongs in `NoahmpDriverColumn` after status handling. |
| | 14 | Conflict.  Output timing/logging also belongs in `NoahmpDriverColumn` and must use `grid_i/grid_j`, not the removed `I/J` scope. |
| | 15 | Conflict.  Summary timing must be emitted by the new entry point after the serial loop or after completion/synchronization of parallel/device work. |

Thus no existing `NoahmpMainMod` hunk is mechanically safe, although much of hunks 3–14's
instrumentation payload can be retained at new semantic anchors.  In the driver, only hunk 1 is
textually reusable as-is; hunks 2–15 require re-authoring.

### Required shape of the regenerated profiler patch

The regenerated profiler patch must:

- preserve the port's mandatory `status` argument and all status checks while appending the three
  optional detail arguments only in the `NOAHMP_PROFILE` signature;
- keep the existing `NOAHMP_PROFILE_CORE_V1`, `COLUMN_V1`, `DRIVER_V1`, and `WRAPPER_V1` record
  schemas if historical parser/result comparability is required;
- preserve an explicit zero-duration/empty irrigation stage if the 12-field core schema is kept;
- put column input/core/output clocks in the new column helper, pass sample metadata explicitly,
  use `grid_i/grid_j`, and define deterministic/race-free sampling for parallel execution;
- put reset/setup/columns summary clocks around the new helper/packing/loop boundaries and wait for
  asynchronous device work before claiming elapsed kernel time;
- leave the macro-off port text byte-equivalent after preprocessing.

There is also a device-specific issue visible on disk: ported `NoahmpMain` is marked
`!$acc routine seq`, while the old core profiler calls `system_clock`.  Whether NVHPC accepts that
combination was not tested (compilation is forbidden in W0), and launch timing without a device
wait would measure only enqueue time.  The regeneration must therefore either confine
`system_clock` detail profiling to a host execution arm or replace it with device-valid,
synchronized instrumentation.

Because the mandated restore order is upstream → profiler → port, the generator's patch pre-state
is profiled upstream.  After W2 and profiler regeneration, its input must be the accepted combined
ported+profiled final tree.  The generated port carrier will then transform the two old profiled
shared files into their regenerated ported+profiled forms while leaving the other two profiler
files intact.

## Remaining unverified items

- The post-W2 WRF-indexed source tree does not exist.  Therefore the final
  `noahmp_gpu_port.patch` and its `source_manifest.tsv` remain intentionally absent; their expected
  148 changed/8 new row counts and real hashes are unverified and were not fabricated.
- The current s9 standalone tree is not a generator input.  It lacks a WRF driver path and its
  discovered top-level manifest does not provide upstream generator-input records for every
  supplied source; a direct probe correctly refused it rather than emitting a carrier.
- The exact regenerated profiler diff, macro-off equivalence on the port, GPU compiler legality,
  and synchronized runtime timing are unverified until the W2/W3 text exists.  No compilation was
  performed.
