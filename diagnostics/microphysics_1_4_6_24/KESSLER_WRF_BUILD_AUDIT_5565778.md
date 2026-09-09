# Kessler controlled WRF build audit — job 5565778

Audit completed 2026-08-13 after the scheduler closed
`5565778.casper-pbs` with `Exit_status=0` (`walltime=01:20:46`).  This
supersedes the binaries and calibration evidence from jobs 5565570, 5565674,
and 5565677.  It does not install or modify the live Kessler source.

## Verdict

**PASS for downstream calibration.**  The retained `job.log` terminates with
`KESSLER WRF BUILD PASS`; all five controlled arms and the common `ideal.exe`
are present, executable, and have distinct WRF binary hashes.

## Provenance and retained bundle

- submitted PBS SHA-256: `06b9e65dff57abf1b8b6dd8f554babd5c5e5a0c508778a93a5b0c132e2302b0e`;
- manifest SHA-256: `0af099abf23c8721e602513fcc8af099345a104000d347b91b2eb2df69b4480d`;
- retained checksum-table SHA-256: `56fc6cba04b4fda8d87da1626dca690b8762d676bb3aa7f1b135a3b6a720d6cd`;
- final job-log SHA-256: `55ece9e7ddb64348fb449642aa928064324a15e2369a0e9364c06c3cca6262cc`;
- PBS output SHA-256: `afb911aa013e3e6e1f45a1672b9dfb510885c88e35991541872548a6e903a7b3`.
  It differs from `job.log` only by the four pre-redirection module-purge
  lines.
- 103/103 retained checksums independently replayed.  The 103-row inventory,
  checksum targets, and actual retained files are identical.  The result has
  106 regular files, zero symlinks, and zero special files; only the finalized
  `job.log`, checksum table, and its verifier log are deliberately outside the
  closed table.
- the unique private build tree was removed after completion.  No live or
  prior retained path was deleted.

The live tree still matches the build's frozen provenance: HEAD
`fa63ecafe0795ef15f0b8c905142809c3ad6dfbb`, tracked-status SHA
`ea140051...`, tracked-diff SHA `7536ae3c...`, baseline Kessler SHA
`dc0cd498...`, physics_mmm gitlink `550b5b49...`, hidden `mp_wsm6.F90` SHA
`1c32aece...`, hidden `sf_sfclayrev.F90` SHA `1fdbdef2...`, and both wrapper
hashes exactly match the manifest.

The accepted direct job 5565742 is pinned by its job log, manifest, and
retained-table hashes; its 246/246 checksum replay is retained in this build.
The candidate source SHA is
`cb4a7543fc0a0c1ec38d21d754f100c1f8e90d72f3a190e818bfabaa4f5e1dca`.

## Isolation, ABI, and link audit

- clean archive membership: 584 ordered members;
- clean non-Kessler ordinal table: 583 rows;
- explicit common link inputs: 9 rows;
- for every one of the five arms, pre-link and post-link archive membership is
  byte-identical to the clean base; every non-Kessler ordinal/hash and every
  common explicit link input is byte-identical to the clean base;
- every arm's main-only link log has exactly one WRF link and zero compiler
  `-c` invocations;
- source public interface: 41 rows, exact baseline/candidate, SHA
  `34b254fb06624575a435196ba1e685f69956e823ead247933fe4a3f10368667d`;
- compiled module interface: 79 rows, exact clean base versus all five arms,
  SHA `d122cbaf0efe8a37f2c9115c73704fc85e55793823f495d73cd57e58ce3a62ea`.

Each arms-table object, preprocessed source, and module hash independently
matches its retained file.  The candidate GPU preprocessing contains exactly
one `cudadevice` import and one `__fmul_rn(ppt,1000.)`; the candidate host
preprocessing contains neither and contains exactly one ordinary
`ppt=ppt*1000.`.  Both branches then add the same rounded `ppt` to `RAINNCV`
and `RAINNC`.

## Compiler, device, and binary audit

Every arm has exactly one selected-object compile, no `-w`, and no selected
Kessler NVFORTRAN warning/severe/fatal diagnostics.  GPU arms generate exactly
two kernels with two guarded outer gang/vector mappings and seven intentional
sequential sedimentation loops; host arms generate no device code.  Strict
host and GPU arms contain both `-Mnofma` and `-Kieee`; normal arms contain
neither.

Both candidate GPU phase-1 SASS files have exactly one rain-path multiply by
1000 followed immediately by two ordinary adds (`FMUL,FADD,FADD`) and zero
1000-path FFMA.  Normal and strict candidate resource rows are identical:

- phase 1: REG 125, CONST 624, STACK/SHARED/LOCAL 0;
- phase 2: REG 48, CONST 512, STACK/SHARED/LOCAL 0.

The baseline rows are REG 128/CONST 608 and REG 48/CONST 512.  Binary SHA-256
values are:

- `ideal.exe`: `6c662a0608296cb2f37a78843cdb25616c4db7b4f126176911415283d6b85450`;
- normal baseline GPU: `bd144610385a20fc5ccb0900a3fc6cd494dfd188343aa1e3577a693fd8a1657c`;
- normal fixed GPU: `436c415f652dcb465886cf80961b4c3a63fc6538390ce4df382ef518500dacfc`;
- normal fixed host: `6c43ec21e53e2b991c38bdfa8ef6a46ed033bb72e6b7f985b74871f5b940cf9c`;
- strict fixed GPU: `5a2adb9b697a785b1825bb72bb677dbac574688b346af08349b25760993923ed`;
- strict fixed host: `f94b32d2d4b8fa9d628208c9c5b7c31815eae744268e46aad9ae06a892899e6e`.

## Downstream gate

`calibrate_kessler_wrf.pbs` is pinned to the three audited build hashes above.
Its frozen pre-submission SHA-256 is
`1f860d95058e6f4da1522053c7c1252079927e7b2c98f722987c23e40623ac38`.
It contains no deletion command, passes `bash -n`, uses the checksum-pinned
narrow context comparator (`dc8f90a0...`) plus its 2-positive/7-negative test
(`6d6d7f3e...`), and requires active one-sided `RAINNCV` correction while every
other numeric field-record remains exact.  The expanded synthetic helper and
freezer audit passed 37/37 expected outcomes and 222/222 retained checksums,
including stale-evidence, ceiling-widening, missing/extra-row, wrong-direction,
zero-correction, reverse-correction, out-of-scope, geometry, metadata, schema,
NaN, and integer rejection.
