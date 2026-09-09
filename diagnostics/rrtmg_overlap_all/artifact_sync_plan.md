# Step 18 overlap/RNG artifact synchronization plan

Drafted 2026-08-12 while the NVHPC/V100 build and validation were still in
progress.  This file is a plan, not acceptance evidence.  Do not copy the
provisional worktree hashes below into a final manifest until the validated
source is frozen.

## Audit result

The existing step-16/17 reconstruction record is healthy and should remain
immutable:

- `phase0/step16_17_src/splice_lw16.py`, applied in dry-run mode to
  `phys/module_ra_rrtmg_lw.F.pre-lw16`, reconstructs the LW source at commit
  `fa63eca` exactly: SHA-256
  `04b2701d1677c4ad4d778213f81c9d62befe539105af07101e326535230d6bef`.
- `phase0/step16_17_src/splice_sw17.py`, applied in dry-run mode to
  `phys/module_ra_rrtmg_sw.F.pre-sw17`, reconstructs the SW source at commit
  `fa63eca` exactly: SHA-256
  `bc31844cd8aacd375c6c456456e98f4a7f3c17ae4be13574b1e60cb54d8565c2`.
- The corresponding pre-port backup hashes are
  `892512d429ad32cf301d84afd29305feb89abb634f3c91fbeda45f854ab7ab1d`
  (LW pre-16) and
  `cf5630320659f0451438f39c3bc9d72059da5eb772b9b4c4f39e909e5d2d7889`
  (SW pre-17).

Do **not** fold the overlap/RNG edits into `step16_17_src`.  That directory is
the reproducible record for commits `a099ba8` and `fa63eca`; changing it would
make the old steps no longer independently reconstructible.

The current 08-12 handoff is no longer the 347-line initial document.  It is a
618-line chronological record with later resolution sections 8 (LW16) and 9
(SW17).  Its SHA-256 at audit time was
`81f6ade1446c2b74afa73c6f892eca54e91d54db189b49e8873a1b6b04869280`.
The 08-11 handoff remains the 681-line reference for steps 10--15, the 42.23 s
budget, and kernel geometry; it should stay historical.

## Recommended durable source record

Create a new sibling directory only after source and validation are frozen:

```text
phase0/step18_overlap_src/
  README.md
  source_manifest.sha256
  step18_overlap.patch
  apply_step18.py
  build_contract.txt
  minfo_lw18.txt
  minfo_sw18.txt
  validation_manifest.txt
  performance_summary.txt
```

Use **one exact full-index patch**, based on WRF commit `fa63eca`, rather than
trying to extend the large step-16/17 splice fragments.  Step 18 changes a
cross-file interface and seven tracked files; one atomic patch captures those
dependencies and is less likely to create a half-applied configuration than a
collection of independent snippets.  The patch must contain only:

```text
Registry/Registry.EM_COMMON
dyn_em/module_first_rk_step_part1.F
phys/module_ra_rrtmg_lw.F
phys/module_ra_rrtmg_sw.F
phys/module_radiation_driver.F
run/README.namelist
share/output_wrf.F
```

`source_manifest.sha256` should record:

1. base commit `fa63ecafe0795ef15f0b8c905142809c3ad6dfbb`;
2. the seven exact base hashes below;
3. the seven final validated hashes;
4. the patch hash and apply-script hash;
5. final commit ID once written.

Exact base hashes:

```text
78aa665d0488da08b7441b8a7802c5c774cb21b24f64e99b8ef6cf805c84b0eb  Registry/Registry.EM_COMMON
d4c6407227ce1e497eb3ffdc018db3f907186dd8c316437eb269ef8b8fb26902  dyn_em/module_first_rk_step_part1.F
04b2701d1677c4ad4d778213f81c9d62befe539105af07101e326535230d6bef  phys/module_ra_rrtmg_lw.F
bc31844cd8aacd375c6c456456e98f4a7f3c17ae4be13574b1e60cb54d8565c2  phys/module_ra_rrtmg_sw.F
5e92bef51e06fb40c6f7191ec93c898b7a5144dc8df2d465b610651d6f6bde1d  phys/module_radiation_driver.F
83ba363bc151274603fc356995dd7454eb1766bfc0e456881dc78d71bed18174  run/README.namelist
741f627ffba1a8743a0be01dae695daea5bc845d096e166fcb63ff1f29089e71  share/output_wrf.F
```

`apply_step18.py` should be a strict wrapper, not a second implementation of
the edit.  It should:

- accept `--root`, `--dry-run`, and `--expect-root`;
- refuse unless every input file matches its recorded base SHA-256;
- require every patch path to be in the seven-file allow-list;
- run the equivalent of `git apply --check` before changing anything;
- apply the patch, then require all seven final SHA-256 values;
- in dry-run/expect mode, prove that reconstruction from `fa63eca` is byte-for-
  byte identical to the validated tree.

Round-trip acceptance for the artifacts is not merely “patch applies.”  In a
private copy of `fa63eca`, apply it and compare all seven files with the live
validated source, then verify that `git diff --binary --full-index fa63eca`
regenerates `step18_overlap.patch` byte-for-byte.  Record that command output
in `validation_manifest.txt`.

The worktree source snapshot seen during this audit had provisional LW/SW
hashes
`2d987c9199bf4c3fb6f785eab53a18f8f8585bc53a7174cbe5bca4b6aad33d79`
and
`09698fa453f74fe8fa9895beccf26a9421928319bde751f2b0cf18ddf2352fa3`.
They agree with `diagnostics/rrtmg_overlap_all/review_impl_findings.md`, but
they are **not final manifest values** until the queued build/matrix finishes
and no repair is needed.

## Evidence to synchronize

Do not duplicate large executables or NetCDF output in the source-artifact
directory.  Preserve their paths, sizes, mtimes, SHA-256 values, job IDs, and
the validation result in `validation_manifest.txt`; retain the actual evidence
under `WRFV4.8.0/diagnostics/rrtmg_overlap_all/`.

The final manifest should bind at least:

- normal production and strict H/L/S/B executable hashes;
- normal build LW/SW kernel counts, zero refused-loop counts, and the fact that
  touched OpenACC sources were compiled without Fortran `-w`;
- the default six-case gate: exactly 92 extracted rows and its row-table hash;
- all 14 strict configurations, each with requested `cldovrlp`, `rrtmg_irng`,
  and `idcor` echoed in `namelist.output`;
- H/L, H/S, and H/B exact comparisons over 194 numeric fields x 13 records,
  plus literal paired-file identity;
- activation evidence (cloud fraction/water and nonzero, varying LW/SW cloud
  effects), so a clear or inactive atmosphere cannot produce a vacuous pass;
- the `idcor` alpha micro-result and its nonuniform-latitude/date/reset fixture;
- the direct current-source 14-case oracle comparison and independent semantic
  model already mapped by `review_impl_findings.md`;
- performance job order, node/GPU binding, per-arm calls, discarded startup
  call, raw per-call values, repeat floor, and within-job deltas.

Prefer `.txt` for compiler/result copies under `phase0/step18_overlap_src`:
`phase0/.gitignore` ignores `*.log`.  Never treat the small host preparation as
if it were absent: the defensible implementation statement is that every
supported overlap/RNG stochastic walk and its output construction runs on the
device, while cached KISS/MT jump or prefix data and the bit-sensitive `alpha`
control table are prepared on the host.

## Handoff synchronization

Keep the 08-11 handoff chronological.  Its section 6 (“only `icld==2`,
`irng==0` reaches the device”) and section 9.3 (“non-default `icld` on GPU” is
outstanding) describe the state at step 15 and are still correct history.  At
most add a one-line top pointer to the new 08-12 section; do not rewrite those
measurements.

Append a new section 10 to `phase0/SESSION_2026-08-12_HANDOFF.md` after
validation.  The top warning should then say to read sections 8, 9, and 10.
Section 10 should explicitly supersede:

- section 7's status line saying four non-default modes and `irng==1` are not
  ported;
- section 9.6's scope sentence limiting validation to `icld=2, irng=0` and its
  statement that non-default overlap/RNG paths remain outside coverage.

Suggested section-10 structure:

1. **Scope and semantics.** Five `cldovrlp` modes x two RNGs are executable on
   the device; modes 4/5 consume `idcor`.  State that MT intentionally preserves
   historical one-column seed-reset semantics, rather than the dormant batched
   fallback's single shared sequence.
2. **Implementation.** Preserve the specialized `(2,0)` KISS fast path; explain
   the generic `(column,subcolumn)` device walk, exact KISS jump strides, cached
   immutable MT prefix, and host-generated alpha table.  Mention the new
   `rrtmg_irng` namelist/metadata plumbing and 0/1 validation.
3. **Static/build result.** Source hashes, job IDs, kernel/refusal counts,
   compiler flags, binary hashes.
4. **Correctness.** Full 14-row configuration table with H/L/S/B exact results,
   literal-file checks, default 92-row gate, activation/contrast checks, and
   micro-harness evidence.  Label any inference as such.
5. **Performance.** Only same-node, within-job changes; include repeat floors.
6. **Artifacts.** Map diagnostics and the new reconstruction directory.
7. **Defensible status and remaining scope.** Do not claim all RRTMG/WRF
   radiation configurations are finished: SW daylit compaction remains host by
   design, cached control-table preparation remains host, and CHEM/CMAQ,
   nesting, A100, 8-GPU, and broader microphysics coverage are still separate.

Do not edit the original section 3/4 diagnostic narrative or the step-16/17
tables; the additive supersession pattern used by sections 8 and 9 preserves
why decisions were made.

After the handoff is final, update the project-memory pointer from “08-12
sections 8/9; non-default overlap pending” to “08-12 section 10 first,” and add
one result entry containing the final commit, validation job IDs, 14-case
identity result, and performance headline.

## Commit strategy

Use one atomic WRF source commit for step 18 after all correctness and
performance gates are complete.  Do **not** commit `rrtmg_irng` plumbing by
itself: merely exposing `irng=1` without the new per-column MT semantics would
make the old batched shared-stream behavior selectable and decomposition/batch
dependent.  The seven source/documentation files therefore belong together.

Suggested subject, with no performance number unless one result summarizes the
matrix honestly:

```text
RRTMG step 18: port all cloud-overlap and RNG modes to GPU
```

The body should state:

- modes 1--5 x KISS/MT and the 14 validation configurations;
- preserved historical per-column MT stream semantics;
- unchanged specialized default `(cldovrlp=2, rrtmg_irng=0)` path;
- strict bit-identity wording actually established by the final jobs;
- exact default-gate and matrix counts;
- same-node performance results, including repeat floors;
- the intentional small host setup boundary.

Stage only the seven allow-listed files.  In particular, do not add generated
or transient files currently visible as untracked, including
`Registry/Registry`, `Registry/io_boilerplate_temporary.inc`, preprocessed
`.f90/.G/.bb` files, objects, executables, rank logs, or the whole
`diagnostics/` tree.  Verify the staged diff and `git diff --cached --check`
before committing.

`phase0/` is a separate, already-dirty Git repository.  Source code and phase-0
evidence should not be combined in one Git operation.  If the phase-0 record is
committed later, stage only the exact new step-18 directory and the 08-12
handoff (plus an intentional 08-11 pointer if added); never use a broad add in
that repository.
