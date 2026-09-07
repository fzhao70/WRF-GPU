# W1 results — transplant provenance audit

## Result

The W1 audit was extended in place in `audit_transplant.py`; no second audit program was added.
It now discovers and verifies the complete on-disk generator chain rather than treating
`s9_tree/manifest.json` as a whole-tree provenance manifest.

The corrected audit still exits **1**, for a real and narrowly bounded evidence gap:

- 148 changed `.F90` files were audited.
- 146 have complete per-file chain provenance.
- 2 are marked `chain_unproven`: `src/SoaAllocMod.F90` and
  `src/WaterSoaAllocMod.F90`.
- All 140 changed files that exist in the chain root have a root `input_sha256`, and all 140
  equal the corresponding pristine-upstream SHA-256.
- Of the 8 genuinely new files, 6 have a fully verified creation-and-transform lineage. The two
  allocation modules above have a stale S1 manifest record.

This is not the old 12-record coverage failure. The original §1.2 root claim is now proved over
the whole root tree; the remaining failure is an intervening, unrecorded two-file overlay between
C0B and S1. The check was not widened or relaxed.

## Correction to the plan's manifest assumption

`soa_c10/s9_tree/manifest.json` has schema `noahmp-s4-specialized-source-v3` and contains only
10 `dispatch_files` plus 2 `support_files`. It is the inherited S4-specialization manifest carried
in the S9 tree, not a whole-tree manifest. It cannot prove provenance for 148 changed files.

The actual S9 generator manifest is `soa_c10/s9_tree/s9_manifest.json`. It records 191 input-tree
entries and explicitly names `s8_tree` as its source and `s9_tree` as its output. Equivalent
`sN_manifest.json` files establish each S1–S9 edge.

There is also an unavoidable semantic correction for the ledger: the 8 `class=new` files do not
exist in either the chain root or pristine upstream, so no root `input_sha256` exists for them.
Putting a hash in that column would fabricate the value requested by its definition. The audit
therefore:

- fills `input_sha256` for every root-backed file: 159/159 ledger rows, including all 140 changed
  existing files and all 19 unchanged files;
- leaves it empty for the 8 new files; and
- records each new file's creation edge, final standalone hash, and full chain status in `reason`.

## Actual directed generator chain

In this section, `ST` means `diagnostics/noahmp_standalone`, `W` means `ST/.work`, and `S` means
`ST/soa_c10`. Source and target paths below are the constants read from the generators or their
wrappers, cross-checked against the stage manifests on disk.

| # | Input tree | Generator / wrapper | Output tree | Primary edge evidence |
|---:|---|---|---|---|
| 1 | `W/noahmp/` | `generate_s4.sh` → `generate_s4_specialized.py` | `W/s4_specialized_tree/phys/noahmp/` | `s4_specialized_tree/manifest.json` |
| 2 | `W/s4_specialized_tree/phys/noahmp/` | `generate_s4c.sh` → `generate_s4c_specialized.py` | `W/s4c_specialized_tree/phys/noahmp/` | `s4c_specialized_tree/s4c_manifest.json` |
| 3 | `W/s4c_specialized_tree/phys/noahmp/` | `generate_c2.sh` → `generate_c2_fixed_locals.py` | `W/c2_fixed_locals_tree/phys/noahmp/` | `c2_fixed_locals_tree/c2_manifest.json` |
| 4 | `W/c2_fixed_locals_tree/phys/noahmp/` | `generate_c3.sh` → `generate_c3_status.py` | `W/c3_status_tree/phys/noahmp/` | `c3_status_tree/c3_manifest.json` |
| 5 | `W/c3_status_tree/phys/noahmp/` | `generate_c4.sh` → `generate_c4_parameters.py` | `W/c4_parameter_tree/phys/noahmp/` | `c4_parameter_tree/c4_manifest.json` |
| 6 | `W/c4_parameter_tree/phys/noahmp/` | `generate_c5.sh` → `generate_c5_device.py` | `W/c5_device_tree/phys/noahmp/` | `c5_device_tree/c5_manifest.json` |
| 7 | `W/c5_device_tree/phys/noahmp/` | `generate_c6_soil_solver.py` | `W/c6_solver_tree/phys/noahmp/` | `generated/c6_solver/manifest.json` and `DEFAULT_SOURCE`/`DEFAULT_TARGET` |
| 8 | `W/c6_solver_tree/phys/noahmp/` | `S/setup_c0b.sh` | `S/c0b_tree/phys/noahmp/` | explicit `proj_dir/.work/c6_solver_tree` and `tree_dir=c0b_tree`; exact copy plus 7 named SoA injections |
| 9 | `S/c0b_tree/` | `generate_s1_forcing.py` | `S/s1_tree/` | `s1_tree/s1_manifest.json` |
| 10 | `S/s1_tree/` | `generate_s2_biochem.py` | `S/s2_tree/` | `s2_tree/s2_manifest.json` |
| 11 | `S/s2_tree/` | `generate_s3v2_config.py` | `S/s3v2_tree/` | `s3v2_tree/s3v2_manifest.json` |
| 12 | `S/s3v2_tree/` | `generate_s4_water.py` | `S/s4_tree/` | `s4_tree/s4_manifest.json` |
| 13 | `S/s4_tree/` | `generate_s5_energy.py` | `S/s5_tree/` | `s5_tree/s5_manifest.json` |
| 14 | `S/s5_tree/` | `generate_s6_biochem.py` | `S/s6_tree/` | `s6_tree/s6_manifest.json` |
| 15 | `S/s6_tree/` | `generate_s7_config.py` | `S/s7_tree/` | `s7_tree/s7_manifest.json` |
| 16 | `S/s7_tree/` | `generate_s8_energy.py` | `S/s8_tree/` | `s8_tree/s8_manifest.json` |
| 17 | `S/s8_tree/` | `generate_s9_water.py` | `S/s9_tree/` | `s9_tree/s9_manifest.json` |

The C0B setup has no separate JSON whole-tree manifest, but its shell source and target are
explicit and its result is exactly the C6 tree plus these seven named external source files:
`ForcingSoaVarType.F90`, `ConfigSoaVarType.F90`, `EnergySoaVarType.F90`,
`BiochemSoaVarType.F90`, `WaterSoaVarType.F90`, `WaterSoaAllocMod.F90`, and
`SoaAllocMod.F90`. `NoahmpStatusMod.F90`, the eighth new file, is introduced by C2 → C3.

### Side branches

The following directories whose names are trees under `.work/` are side branches, not links in
the chain above:

- `c5_c4_compile_probe_tree`
- `c5_compile_probe_tree`
- `s4c_c5_compile_probe_tree`
- `c5_gpu_profile_tree`
- `c6_gpu_profile_input_tree`
- `c6_gpu_profile_tree`

The first three are compile-probe copies. The last three are disposable C5/C6 GPU routine-profile
inputs or instrumented outputs. `c1_syntax_probe` contains compiler products rather than a Noah-MP
source tree; the remaining `.work` directories are builds, executables, backups, fixtures, or
results.

Two important side branches also exist under `soa_c10/`:

- `c10_soa_tree` is generated directly from `W/c6_solver_tree` by
  `generate_c10b_soa.py`. Its 165-record `c10b_manifest.json` names C6 as `reference_root`
  (163 reference files plus 2 workspace SoA sources). It is not the parent of S1; S1's source is
  `c0b_tree`.
- `s3_tree` is the original `generate_s3_config.py` branch from S2. The main chain uses
  `generate_s3v2_config.py` and `s3v2_tree`.

No missing or ambiguous source/target edge was invented. The 17 links above are the only directed
path established from the root to `s9_tree` by the reviewed constants and manifests.

## Root-to-upstream proof over all files

The complete comparison was between:

- chain root: `diagnostics/noahmp_standalone/.work/noahmp/`
- pristine checkout: `diagnostics/noahmp_port/upstream/noahmp/`

Both are clean at commit `5da0b241e48ecfd9a2a1bd667ed554765856d589`. Both resolve to Git tree
`2265f8f40c04a40622850154cec8456357398c1c`, and their `git ls-files --stage` streams have the
same SHA-256, `bd28fc91f26f25aca50c17c84347aa9a738dc9d17c486b7b09eebe5552f0b6dd`.

Excluding `.git`, each contains 248 filesystem entries: 244 regular files and 4 symlinks. The
audit compared the complete inventory, regular-file bytes, symlink targets, and executable mode
bits. Differences: **0**. This includes 224 `.F90` files and 24 other entries; it is not an
`.F90`-only comparison.

A literal recursive comparison including `.git` found exactly five differences, all repository
administration rather than generator inputs:

| Differing path | Exact reason |
|---|---|
| `.git/config` | The origin URL differs only by a trailing `.git`. |
| `.git/index` | Both files are 25,031 bytes and describe the same staged entries; checkout-specific stat-cache bytes differ. |
| `.git/logs/HEAD` | Same clone/checkout commits, different clone timestamps and origin URL spelling. |
| `.git/logs/refs/heads/master` | Same cloned commit, different clone timestamp and origin URL spelling. |
| `.git/logs/refs/remotes/origin/HEAD` | Same cloned commit, different clone timestamp and origin URL spelling. |

Thus every payload byte from which the standalone chain starts is the corresponding byte in the
pinned upstream tree. The `.git` differences are fully accounted for and cannot affect what WRF
compiles.

## Classification and ledger summary

The expected class histogram is unchanged and exact.

| Class | Expected | Actual |
|---|---:|---:|
| `verbatim` | 128 | 128 |
| `new` | 8 | 8 |
| `use_rebase` | 11 | 11 |
| `reauthor` | 1 | 1 |
| `unchanged` | 19 | 19 |
| **Total** | **167** | **167** |

The regenerated ledger has 167 unique, path-sorted rows. `input_sha256` is present in 159 rows
and empty only for the 8 expected-new rows. Its `match` histogram is `yes=158`, `no=9`: the eight
new files have no WRF pre-port counterpart, and `src/NoahmpMainMod.F90` is the one ledger file
whose live WRF byte image contains the independently verified profiler carrier.

The carrier audit also confirms that the live WRF tree differs from upstream in exactly the four
files recorded by `diagnostics/noahmp_baseline/carrier/source_manifest.tsv`; all four manifest
hashes verify. Only `src/NoahmpMainMod.F90` is in the 167-file standalone ledger.

## The two `chain_unproven` files

`s1_tree/s1_manifest.json` is stale for exactly two files. For each one, both its recorded S1
input and output hashes are the old hash, while the actual C0B parent and S1 target both have the
current hash:

| File | S1 recorded input/output | Actual C0B input and S1 output |
|---|---|---|
| `src/SoaAllocMod.F90` | `e28dd46633eaa51bdd77d0282235baf5858b9aa61a9fb64a3b3f28c64fb144a3` | `6bebee75e8203dce4b7dddb3332946da9fd434fba052e9e1395612cef52bc44c` |
| `src/WaterSoaAllocMod.F90` | `459dc995b92b091a73f9ed2f6cfd327d4fa9e93cbbb93e17f19af9c80b84fdff` | `19043e55ca896fdf0a89e5a51b88e14fb2a0bb5133f875e5155c3ba17eacf8ab` |

The old hashes exactly match `SoaAllocMod.F90.prefix_bak` and
`WaterSoaAllocMod.F90.prefix_bak`. The S1 manifest was written at 10:16; at 10:29 the workspace,
C0B, and S1 copies were updated. The byte differences add the five OpenACC descriptor refreshes:
four `update device(...)` directives in `SoaAllocMod.F90` and one in
`WaterSoaAllocMod.F90`. S2 was generated later and S2 through S9 correctly record the current
hashes.

The matching standalone S1 auditor independently reaches the same result:

```text
S1_AUDIT_ERROR=s1_manifest.json: content does not match independently derived manifest
S1_AUDIT_ERROR=phys/noahmp/src/SoaAllocMod.F90: actual output SHA-256 differs from manifest
S1_AUDIT_ERROR=phys/noahmp/src/WaterSoaAllocMod.F90: actual output SHA-256 differs from manifest
S1_AUDIT_STATUS=FAIL
```

The missing evidence artifact is therefore precise: either a corrected, independently
regenerated `s1_manifest.json` for the current C0B/S1 bytes, or a recorded and replayable overlay
(generator plus input/output hashes) that inserts those five directives between the recorded S1
generation and S2. Neither artifact is present. The accepted standalone tree and manifests were
not modified to conceal the gap.

The C10b side branch has a related non-gating drift: its manifest records the old
`WaterSoaAllocMod.F90` workspace input hash `459dc9…`, while the current workspace source is
`19043e…`. That confirms the same post-generation edit but does not create an edge into S1.

## Positive replay control

The cheapest convenient main-chain generator, C6, was replayed into
`/glade/derecho/scratch/fzhao/tmp/w1-positive-final-cO3vLT/` with the committed C5 tree as input:

```text
$ python3 diagnostics/noahmp_standalone/generate_c6_soil_solver.py \
    --source diagnostics/noahmp_standalone/.work/c5_device_tree \
    --target /glade/derecho/scratch/fzhao/tmp/w1-positive-final-cO3vLT/c6_solver_tree \
    --manifest-dir /glade/derecho/scratch/fzhao/tmp/w1-positive-final-cO3vLT/c6_manifest
NOAHMP_C6_CHANGED_SOURCE_FILES=1
NOAHMP_C6_FIXED_SOIL_LAYERS=4
NOAHMP_C6_MATRIX_SOLVER=INLINE_EXACT_ORDER
NOAHMP_C6_SOIL_SUBCYCLING=UNCHANGED
NOAHMP_C6_PRODUCTION_DISPATCH=DISABLED
NOAHMP_C6_GENERATOR=PASS
POSITIVE_CONTROL_DIR=/glade/derecho/scratch/fzhao/tmp/w1-positive-final-cO3vLT
GENERATOR_EXIT=0
BYTE_DIFF_EXIT=0
```

`BYTE_DIFF_EXIT=0` is from `diff -qr` against the committed `.work/c6_solver_tree`; all 176 files
in the regenerated tree are byte-identical to the committed stage.

## One-byte negative control

A scratch copy of the root was placed at
`/glade/derecho/scratch/fzhao/tmp/w1-negative-UVsQQf/root`. Exactly one byte was changed in
`src/AtmosForcingMod.F90`, from `Process` to `Qrocess`. `cmp -l | wc -l` returned 1. Its hash
changed from `781fc368eada3c25391dd82f6a203ddf885b41f6ef2ec6753d3d366c76cfa932` to
`f45309ea496046349e47004b923a18f55065394bc951688be1e513e4a4902f2d`.

This is the verbatim terminal output from the final audit version:

```text
SIDE BRANCH FINDING: C10b side-branch input mismatch: src/WaterSoaAllocMod.F90
AUDIT PROBLEM: chain root differs from pinned upstream: src/AtmosForcingMod.F90
AUDIT PROBLEM: chain_unproven src/AtmosForcingMod.F90: root_to_s4: bytes changed without a manifest/generator record
AUDIT PROBLEM: chain_unproven src/SoaAllocMod.F90: c0b_to_s1: recorded input_sha256=e28dd46633eaa51bdd77d0282235baf5858b9aa61a9fb64a3b3f28c64fb144a3 parent=6bebee75e8203dce4b7dddb3332946da9fd434fba052e9e1395612cef52bc44c
AUDIT PROBLEM: chain_unproven src/SoaAllocMod.F90: c0b_to_s1: recorded output_sha256=e28dd46633eaa51bdd77d0282235baf5858b9aa61a9fb64a3b3f28c64fb144a3 actual=6bebee75e8203dce4b7dddb3332946da9fd434fba052e9e1395612cef52bc44c
AUDIT PROBLEM: chain_unproven src/WaterSoaAllocMod.F90: c0b_to_s1: recorded input_sha256=459dc995b92b091a73f9ed2f6cfd327d4fa9e93cbbb93e17f19af9c80b84fdff parent=19043e55ca896fdf0a89e5a51b88e14fb2a0bb5133f875e5155c3ba17eacf8ab
AUDIT PROBLEM: chain_unproven src/WaterSoaAllocMod.F90: c0b_to_s1: recorded output_sha256=459dc995b92b091a73f9ed2f6cfd327d4fa9e93cbbb93e17f19af9c80b84fdff actual=19043e55ca896fdf0a89e5a51b88e14fb2a0bb5133f875e5155c3ba17eacf8ab
AUDIT PROBLEM: changed files with chain_unproven provenance: src/AtmosForcingMod.F90, src/SoaAllocMod.F90, src/WaterSoaAllocMod.F90
AUDIT PROBLEM: changed existing files whose chain-root hash does not equal upstream: src/AtmosForcingMod.F90
AUDIT PROBLEM: new files with incomplete chain provenance: src/SoaAllocMod.F90, src/WaterSoaAllocMod.F90
AUDIT FAIL: changed=148 proven=145 chain_unproven=3
upstream HEAD: 5da0b241e48ecfd9a2a1bd667ed554765856d589 (verified pin)
upstream .F90 files: 224
chain root HEAD: 5da0b241e48ecfd9a2a1bd667ed554765856d589
chain root Git tree: 2265f8f40c04a40622850154cec8456357398c1c (upstream=2265f8f40c04a40622850154cec8456357398c1c, match)
chain root source-tree comparison (all non-.git files): root=248 upstream=248 differences=1
chain root .F90 files: 224
standalone .F90 files: 167
generator chain: 17 directed edges checked
chain side branches inspected: c10_soa_tree (165-file manifest), s3_tree; findings=1
profiler carrier: 4 entries verified; 4 live/upstream .F90 differences; 1 ledger overlap
upstream CRLF carrier paths: drivers/wrf/NoahmpDriverMainMod.F90
class histogram (actual/expected):
  verbatim: 128/128
  new: 8/8
  use_rebase: 11/11
  reauthor: 1/1
  unchanged: 19/19
match histogram: yes=157 no=10
changed-file provenance gate: total=148 proven=145 chain_unproven=3 root_existing=140 root_upstream_matches=139 expected_new=8
verbatim upstream gate: total=128 failures=1
ledger: /glade/derecho/scratch/fzhao/tmp/w1-negative-UVsQQf/negative_ledger.tsv
NEGATIVE_CONTROL_EXIT=1
```

The added failure names the corrupted file at both the root comparison and its first chain edge,
and the process exits nonzero as required.

## Final canonical audit terminal

Running `python3 diagnostics/noahmp_port/audit_transplant.py` regenerates the ledger. Its key
terminal lines are:

```text
AUDIT PROBLEM: chain_unproven src/SoaAllocMod.F90: c0b_to_s1: recorded input_sha256=e28dd46633eaa51bdd77d0282235baf5858b9aa61a9fb64a3b3f28c64fb144a3 parent=6bebee75e8203dce4b7dddb3332946da9fd434fba052e9e1395612cef52bc44c
AUDIT PROBLEM: chain_unproven src/SoaAllocMod.F90: c0b_to_s1: recorded output_sha256=e28dd46633eaa51bdd77d0282235baf5858b9aa61a9fb64a3b3f28c64fb144a3 actual=6bebee75e8203dce4b7dddb3332946da9fd434fba052e9e1395612cef52bc44c
AUDIT PROBLEM: chain_unproven src/WaterSoaAllocMod.F90: c0b_to_s1: recorded input_sha256=459dc995b92b091a73f9ed2f6cfd327d4fa9e93cbbb93e17f19af9c80b84fdff parent=19043e55ca896fdf0a89e5a51b88e14fb2a0bb5133f875e5155c3ba17eacf8ab
AUDIT PROBLEM: chain_unproven src/WaterSoaAllocMod.F90: c0b_to_s1: recorded output_sha256=459dc995b92b091a73f9ed2f6cfd327d4fa9e93cbbb93e17f19af9c80b84fdff actual=19043e55ca896fdf0a89e5a51b88e14fb2a0bb5133f875e5155c3ba17eacf8ab
AUDIT PROBLEM: changed files with chain_unproven provenance: src/SoaAllocMod.F90, src/WaterSoaAllocMod.F90
AUDIT PROBLEM: new files with incomplete chain provenance: src/SoaAllocMod.F90, src/WaterSoaAllocMod.F90
AUDIT FAIL: changed=148 proven=146 chain_unproven=2
chain root source-tree comparison (all non-.git files): root=248 upstream=248 differences=0
generator chain: 17 directed edges checked
class histogram (actual/expected):
  verbatim: 128/128
  new: 8/8
  use_rebase: 11/11
  reauthor: 1/1
  unchanged: 19/19
match histogram: yes=158 no=9
changed-file provenance gate: total=148 proven=146 chain_unproven=2 root_existing=140 root_upstream_matches=140 expected_new=8
verbatim upstream gate: total=128 failures=0
ledger: diagnostics/noahmp_port/noahmp_transplant_ledger.tsv
```

Exit status: **1**. W1's audit implementation and controls are complete, but the provenance gate
remains failed until one of the two missing S1 evidence artifacts described above is supplied.
No WRF source, standalone source, generator, or accepted standalone manifest was modified, and no
Fortran compilation was performed.
