# Kessler direct V100 result — job 5565350

Superseded for final source selection by shared-rounded-increment job 5565742;
see `KESSLER_SHARED_INCREMENT_DIRECT_RESULT.md`.  This record remains valid
evidence for the original accounting fix and measured host/V100 drift, but its
source candidate must not be used for full-WRF acceptance or performance.

Status: **PASS**, accepted 2026-08-13.  PBS finished with exit status 0 on a
Tesla V100-SXM2-32GB using NVFORTRAN 25.9; wall time was 13 seconds.

The frozen baseline source (`dc0cd498...`) reproduced the forced multi-split
`RAINNCV` accounting defect on both host and V100.  The frozen corrected source
(`f0c1ad28...`) satisfied `RAINNCV == RAINNC_after - RAINNC_before` byte for byte
for forced, warm, dry, and legal non-unit-`kts` (`3:16`) fixtures in both arms.
For every normal fixture, baseline and corrected state/rain-delta streams were
byte-identical; only forced-case `RAINNCV` changed.  Dry output was exact across
source, target, and repeat.

Both GPU compilations generated exactly two kernels, two mapped outer loops, and
seven intentional sequential vertical loops, with no severe/fatal diagnostic,
warning suppression, or refused guarded loop.  Runtime traces contained exactly
six launches for each baseline run and eight for each corrected run.  The second
execution of each GPU binary reproduced every output byte and its complete launch
log.

All 61 declared relations passed: 57 expected-exact and four expected-different.
The corrected host/V100 comparison covered 28 logical field records and 1,752
float32 values; 71 values differed and every difference remained inside all three
independent bounds.  Observed maxima were:

| Field | Changed | Max absolute | Max relative | Max ULP |
|---|---:|---:|---:|---:|
| `t` | 0/420 | 0 | 0 | 0 |
| `qv` | 19/420 | 9.313225746154785e-10 | 7.247179778107299e-8 | 1 |
| `qc` | 31/420 | 1.164153218269348e-9 | 5.529304873485081e-7 | 8 |
| `qr` | 9/420 | 9.5367431640625e-7 | 9.896127768905624e-7 | 16 |
| `RAINNC` | 4/24 | 1.46484375e-3 | 2.239349597331352e-7 | 3 |
| rain delta | 4/24 | 1.46484375e-3 | 2.239349597331352e-7 | 3 |
| `RAINNCV` | 4/24 | 1.46484375e-3 | 2.239349597331352e-7 | 3 |

The retained inventory is exact: 101 listed artifacts plus `job.log` and the
checksum list itself, with 101/101 retained checksums and 8/8 object/executable
checksums verified.  There were no missing, extra, empty, linked, or special files
and no destructive command in the submitted harness.

Authoritative hashes:

- submitted PBS: `54a70484a6a50e670a3847805c798c3e820f81f18683855057a3776131e875c0`
- driver: `ffe1eafe042f3a805799586445b247684be48504388feafd0a3a9bfea4d57a3d`
- comparator: `464db1ecd75de8abb8fbf4b0551592b301ae25b1a722939f60a721cbe2af74e7`
- manifest: `9cad1634a6a243d532fc9d2fda36a4b742c424968d4572a475c92f3e44cc724c`
- relation table: `c379391fdc6960e94785012f0c0be4c95682a12a9f90e0f485eb03c208e222d1`
- metric table: `6427baea561c5ce6deceb96eee74fd5bd62bfddd6a5bba86ec2ba7afcaf221fb`
- retained checksum list: `03676ae830603356fe21cdd9d32da4a43dec9dcae004a2ce23008175038f0207`
- final retained `job.log`: `a29117e2f26796a32ef77b1eafd2c44477259797679287a53621fd5990ca582b`
- PBS spool output: `6b0d96e198118c93a2d2405dd9f6c6d99791549c3f9792e9768a6ffb3ce8cbb0`

This accepts the direct kernel/contract correction.  It does **not** yet accept
full-WRF integration or performance; those require the separately staged
same-source WRF H/G build and run harness described in `KESSLER_WRF_PLAN.md`.
