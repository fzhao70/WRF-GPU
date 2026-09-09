# Kessler same-source WRF integration and performance plan

Status on 2026-08-13: **completed**.  The controlled build, revised stress
calibration, independent bounds freeze, fresh acceptance, and both separated
performance estimands passed.  Final jobs, hashes, numerical results, and the
explicit not-yet-landed source status are recorded in
`KESSLER_WRF_RESULT_5567027.md`.  The ordered procedure and staged hashes below
are retained as historical planning/provenance, not as the current status.

## Scientific contract

The corrected source is the frozen shared-increment copy with SHA-256
`cb4a7543fc0a0c1ec38d21d754f100c1f8e90d72f3a190e818bfabaa4f5e1dca`.
The correction changes lower-bound handling (`1`/`rho(1)` to
`kts`/`rho(kts)`), makes `RAINNCV` the full split-step increment, and uses one
separately rounded millimetre increment for both `RAINNCV` and `RAINNC`.  The
baseline source is `dc0cd498...`.  Accepted direct job 5565742 proves the exact
`RAINNCV == delta RAINNC` contract, non-unit `kts=3:16`, correction scope,
dry identity, two generated kernels, runtime launches, repeat determinism, and
bounded target arithmetic drift.

Wet fixed host/V100 output is not bit-identical, including under noFMA.  Full
WRF therefore must not use a made-up blanket tolerance or falsely require bit
identity.  It uses these distinct rules:

- fixed H/G wet: complete NetCDF schema and metadata exact, every numeric value
  finite, integer fields exact, and every floating field/record measured by
  changed count, maximum absolute difference, maximum symmetric relative
  difference, and maximum ULP;
- calibration first: retain those measurements without calling them accepted;
- acceptance second: an independent job must remain at or below all four exact
  observed pilot maxima in a separately reviewed, checksum-frozen table;
- dry H/G and same-arm repeats: every field and literal NetCDF file exact;
- baseline-GPU/fixed-GPU correction scope: every numeric field exact except the
  explicitly permitted `RAINNCV`; this also proves `RAINNC` and all evolved
  model state are unchanged on the same target;
- 1/2/4-rank strict H/G: separate strata with separate ceilings; host and GPU
  cross-rank behavior is captured and reported, not assumed exact.

`check_kessler_wrf.py` additionally proves `mp_physics=1` in the namelist and
both NetCDF files, zero initial cloud/rain, finite and bounded thermodynamic and
water state, exactly two expected history records, monotone `RAINNC`, active
final `QCLOUD/QRAIN/RAINNC` in the warm fixture, and exact zero cloud/rain/
precipitation in the explicitly dry fixture.  `RAINNCV` is added to history by
a fail-closed `iofields_filename` request.

The final helper replay retained at
`/glade/derecho/scratch/fzhao/tmp/kessler_wrf_helper_tests_20260813_c` passed
21/21 outcomes: eight positive controls and thirteen required rejections.  In
addition to one-ULP capture/check, two-ULP ceiling violation, unapproved scope
drift, integer/metadata/NaN/wrong-scheme/inactive-physics rejection, it proves
the four-rank/eight-region `NV_ACC_TIME` parser, launch-count rejection, a
positive frozen-policy construction, overwrite refusal, and rejection of an
unlisted calibration artifact.  Its checksum inventory contains 126 retained
files and reverified exactly.  This tests the gates; it does not substitute for
V100 WRF execution.

## Ordered execution

1. `build_kessler_wrf_pair.pbs` makes one clean private WRF build and publishes
   five executables: normal baseline GPU (`B`), normal fixed host (`H`), normal
   fixed GPU (`G`), strict fixed host (`SH`), and strict fixed GPU (`SG`), plus
   their one common `ideal.exe`.  Each arm compiles only Kessler, restores the
   clean-base archive, replaces only that archive member, and invokes the
   main-only link target with zero compile commands.  The baseline/fixed
   source interface and every compiled module interface must match the clean
   base exactly before its unchanged consumers are reused.  The build requires
   0/2 host/GPU Kessler kernels, both collapsed GPU mappings,
   at least seven intentional sequential loops, no refused outer loop, no
   Fortran `-w`, correct host/device noFMA flags, host objects with no device
   code, exact archive-object identity, base-identical archive membership, and
   byte-identical hashes for every clean-base non-Kessler archive member and
   every explicit common link input before and after all five links.
   Every durable build artifact other than the still-open `job.log` is in the
   closed checksum inventory; the final job log is pinned separately downstream.
2. Audit the completed build, then replace the three build `AUTO_...` hashes in
   `calibrate_kessler_wrf.pbs`.  That job runs normal B/G/H at four ranks, strict H/G at
   one, two, and four ranks, separate strict H/G repeats, and a strict dry H/G
   pair: 13 executions.  It emits four wet H/G ceiling candidates, exact
   correction-scope/dry/repeat evidence, activation JSON, all raw outputs/logs,
   and cross-rank reports.  Its terminal status explicitly says calibration,
   not acceptance.
3. A human reviews the four complete metric tables.  Only then,
   `freeze_kessler_wrf_bounds.py` copies them to a never-existing policy
   directory, records their counts and hashes, pins both generated wrfinputs,
   and states `exact_observed_maxima_no_margin`.  It refuses overwrite.
4. Replace only the two policy `AUTO_...` hashes in
   `accept_kessler_wrf.pbs`.  The independent acceptance repeats normal H/G,
   strict H/G at 1/2/4 ranks, same-target baseline/fixed scope, and dry H/G.
   Four wet strata enforce changed/absolute/relative/ULP ceilings.  Normal H
   and G repeats and dry H/G are literal and all-variable exact.
5. After that job passes and its manifest/checksum list is independently
   audited, replace only the three acceptance `AUTO_...` hashes in
   `perf_kessler_wrf.pbs`.  Performance then runs two separate same-node
   estimands; they must never be pooled:

   - correction overhead: baseline-GPU versus fixed-GPU, `B/G/G/B` twice;
   - existing port effect: fixed-host versus fixed-GPU, `H/G/G/H` twice.

   Each arm advances the active 100-cubed warm fixture for 300 one-second
   steps.  Steps 1--3 are retained warm-up and the other 297 calls are scored.
   The report retains all 4,800 raw timing rows, per-run median/Q1/Q3/IQR/floor/
   maximum, four run medians per arm, block effects, and repeatability floors.
   Same-arm outputs are literal exact and every run passes activation.  Separate
   non-scored `NV_ACC_TIME=1` B/G executions must report one Kessler section in
   each of four `rsl.error.*` rank logs, two regions per section, and exactly 300
   launches per region (eight rows and 2,400 launches per arm); their output must
   reproduce the corresponding unprofiled arm exactly.  Whole-step H/G measures
   the port effect; the GPU region report is kernel timing and is not mislabelled
   as a host-region timer.

The NPL Python interpreter is resolved in a subshell.  No WRF MPI launch shell
activates conda.  Every four-rank run uses the checksum-pinned PBS-aware GPU
binder and records all four assigned GPU UUIDs and memory telemetry.

## Deletion and overwrite scope

No job has been submitted from this staged plan.

The build is the only staged job with deletion commands.  Before its eventual
`qsub`, notify the user.  It runs `./clean -a`, removes intermediate Kessler and
link products, extracts archives, and finally runs guarded `rm -rf` **only**
under the scheduler-created path matching
`${TMPDIR:-/tmp}/kessler_wrf_build.<numeric-job-tag>.*`.  It never writes to a
live WRF source or `phase0`; all durable outputs go to a never-reused
`kessler_wrf_build_job<tag>` directory.

Calibration, acceptance, and performance contain no deletion command or cleanup
trap.  They write only to never-reused job-tagged result directories.  Their
`sed`, `awk`, and `mv` operations replace only newly copied namelists in those
directories.  The bound freezer refuses an existing output path.  Acceptance
and performance fail before creating a result directory while their upstream
hash placeholders remain unresolved.

## Current staged hashes

Review-ready SHA-256 values from the final syntax/static/helper audit are:

- build PBS: `40fef7c52dc5ea6f5127425e52c4a366cb618b28d513b3d8016b7886896afefd`;
- calibration PBS: `0a91ce3d110aa31153e0a380914f3f399615749002c91befd52f1b1e42743e16`;
- acceptance PBS: `e6bb882219e9dc52193335e5448960258197ea15d188daa3dbe4fbb0f49123ee`;
- performance PBS: `585a9b2af72cdee8fedd7efcb3ec871226a3deffa53ea90f4b6fdab4a71edaa3`;
- all-field comparator: `b06dbaa460476a058b09661711a4fad8baaaac7579d8146302a79040ddb192f1`;
- activation checker: `0e1140eb640f070a709c652d1910ec6a3df38049a40e5fbe4f15387594a34ee8`;
- policy freezer: `06753d262a7d70361d636bf3f5427615323cc788adca128457752562e411406d`;
- performance summarizer: `1995b6b4d67b79ecaf98c915e47545eb489bd282f289d6ac0a7297aa52fe1341`;
- four-rank `NV_ACC_TIME` extractor: `6f46c9a202e2f3dd7536ba3efdc4127d79acb60414d89b0b6f4bc7c1935903ff`;
- helper replay: `b8c013410da0602c7e761d3cbace4c4f4b6a78405d18e50edae81c854fdfc902`.

The full values are recorded by `sha256sum` at review/submission.  Any helper
change requires repinning every downstream script that records it.  The
currently reviewed direct evidence hashes remain in
`KESSLER_SHARED_INCREMENT_DIRECT_RESULT.md`.  The integration harness is intentionally
not labelled accepted until the ordered execution above completes.
