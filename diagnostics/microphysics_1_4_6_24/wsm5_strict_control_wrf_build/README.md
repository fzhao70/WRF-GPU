# WSM5 same-build strict-host supplemental WRF producer

Status: V1 job 5565805 is retained as a fail-closed harness result.  V2 is
prepared but not submitted.

## Purpose

The accepted direct WSM5 oracle proves the source refactor is bit-exact when
both sources use strict arithmetic (`-Mnofma -Kieee`).  The first full-WRF
calibration, job 5565726, instead compared both sources under normal arithmetic
and correctly found deterministic FMA/reassociation drift.  Same-binary host
and GPU repeats were exact, so that retained failure must not be converted into
a broad source tolerance.

V2 produces the exact source-attribution pair in one fresh build:

- `wsm5_strict_control_host`: pristine WSM5 source SHA-256
  `5849cbe045213c0ce6c85fd484f1fa2cbe63e16403243d0c4016bed0ac4ed3d6`,
- `wsm5_strict_candidate_host_samebuild`: candidate source SHA-256
  `45828d40d738e343d9e9eb3f4ddcada402df40c25e5c5341333b96f4ff08065e`.

Both are compiled from the same path with the same strict host invocation,
inserted one at a time into the same freshly built base archive, and linked
through the same main-only boundary.  The retained candidate preprocessing
must also be byte-identical to producer 5565572, tying the same-build pair to
the candidate source already used for the independent H/G matrix.

Normal pristine-versus-candidate WSM5 remains context evidence only.  Fresh
warm and cold full-WRF same-build strict-control versus strict-candidate
comparisons must
be literal and complete-numeric exact before WSM5 acceptance can resume.

## Provenance and fail-closed build contract

The job reuses the complete frozen source/provenance package from the accepted
15-arm producer and pins that producer's manifest, checksums, terminal log,
independent audit, base archive tables, common link inputs, strict candidate
preprocessed source/compile log, and executable.  It reruns
the six-routine public ABI checker before compiling.

The job recreates the prior producer's now-absent private path exactly so
absolute source paths and compiler/link command lines remain directly
comparable:

`/glade/derecho/scratch/fzhao/tmp/wsm567_wrf_build.5565572.e29IpS`

V1 incorrectly assumed this would also reproduce raw base-object hashes.
Read-only evidence from running job 5565805 disproved that assumption before
its base completed: for example, fresh `module_driver_constants.o` is
`30ec6a...` while producer 5565572 retained `720b9c...`, and three other early
base objects likewise differ.  NVHPC embeds volatile metadata such as compile
records/module IDs; the prior physical archive itself was not retained, so raw
cross-build equality is neither reproducible nor reconstructable.

V2 therefore requires cross-build archive membership/order, source package,
compiler version, public ABI, a link command that is exact after normalizing
only the private-tree path, and link-input identity.  It retains row-complete
prior/fresh raw hash comparisons as diagnostic provenance; those hashes are
not acceptance gates.  All nonselected archive occurrences remain
byte-identical within this build, from its single fresh base through both arms
and both pre/post-link phases.  Full-WRF source attribution is SC versus SCH
from those two same-build arms; it never compares a fresh control binary to a
prior-build candidate binary.  Prior-build candidate object/executable hashes
remain recorded only to identify the independent H/G producer, not to claim
cross-build binary reproducibility.

Each selected compile is limited to `phys/module_mp_wsm5.o`.  Together they
must produce:

- exactly two compiler invocations and zero generated GPU kernels/images;
- `-O2 -tp=skylake -Mnofma -Kieee -Minfo=accel` with no `-acc`, `-gpu`, or
  `-w`;
- control and candidate compiler invocations byte-identical to each other;
- no severe/fatal, unclassified NVFORTRAN warning, refused accelerator loop,
  stack, or local-memory evidence.

The job restores the canonical base archive, replaces only
`module_mp_wsm5.o` for each arm, verifies every other archive occurrence by
physical ordinal before and after each link, restores the fresh clean-base
`module_mp_wsm5.mod`, and invokes only `main/Makefile`'s `em_wrf` link target.
The link must contain zero `-c` invocations and preserve all common inputs.

## Deletion scope

Submission requires notifying the user because the PBS deliberately deletes
files, but only in the exact private path above:

- `./clean -a` inside its newly recreated `wrf/` child;
- `rm -f` of private `module_mp_wsm5.o`, its generated `.f90`, and private
  `main/wrf.exe`/top-level `wrf.exe` before the controlled compile/link;
- the guarded EXIT cleanup `rm -rf --` of exactly
  `/glade/derecho/scratch/fzhao/tmp/wsm567_wrf_build.5565572.e29IpS`.

The script first refuses to run if that path exists.  It never deletes or
edits the live WRF tree, diagnostics, phase0, frozen inputs, producer 5565572,
or any persistent result.  Its result path is never reused:
`diagnostics/microphysics_1_4_6_24/wsm5_strict_control_wrf_build_job<job-tag>`.

Requested walltime is 2.5 hours.  The accepted base build took about 67
minutes; two selected compiles and main-only links add only a few minutes.
