# WSM5/6/7 full-WRF validation and performance

Status: **producer independently audited; corrected consumer calibration
ready for scheme-separated submission**.  The frozen combined WRF builder, PBS job
`5565572.casper-pbs`, exited 0 after 1:26:53.  Its retained manifest, checksum
bundle, terminal job log, 15 WRF executables, one ideal executable, 25 selected
objects, 30 archive phases, 281 selected kernels, and main-only link evidence
passed `audit_wsm567_wrf_build.py`.  The producer manifest/checksum/job-log
SHA-256 values are respectively `3069a33e...`, `ca7a230f...`, and
`b168c1a2...`; the durable audit report SHA-256 is `24b0aa07...`.

The first consumer submissions (`5565704`, `5565705`, and `5565706`) are
retained negative fixture evidence.  Each completed one otherwise healthy
control execution and then failed the unchanged effective-radius gate because
all three radius fields were zero.  This was expected from the submitted
namelist, not a WSM source result: WRF initializes `has_reqc`, `has_reqi`, and
`has_reqs` only when `use_mp_re=1` is paired with compatible longwave and
shortwave radiation.  Those jobs inherited `ra_lw_physics=0` and
`ra_sw_physics=0`.  Their exit status is 2 and their result paths are never
reused.

## Why the jobs are scheme-separated

WSM5, WSM6, and WSM7 share one build provenance boundary but do not share one
numerical or performance policy.  WSM7 needs a 720-second natural cold case to
form hail; combining it with the shorter schemes would create unnecessary
walltime coupling.  Calibration, acceptance, and performance are therefore
submitted once per scheme (`WSM_SCHEME=5`, `6`, or `7`) and publish distinct,
never-reused result directories.

The namelist selections are WSM5 `mp_physics=4`, WSM6 `6`, and WSM7 `24`.
Every scheme uses the same proven ideal-case-9 warm and cold sounding sources,
but `ideal.exe` regenerates and hashes a scheme-specific `wrfinput_d01`.  The
same resulting input is then linked into every arm for that scheme/regime.

## Layered correctness contract

Every WRF execution must satisfy all of these gates before a numerical
comparison is considered:

1. Exactly one successful WRF completion, the requested timestep count, the
   requested MPI-rank count, and no crash, fatal, CUDA, NaN, or illegal-address
   signature.  Separate one-, two-, and four-rank probes must first show a
   one-to-one mapping from local MPI ranks to the PBS-assigned devices.
2. `namelist.output` must report the requested `MP_PHYSICS`, `USE_MP_RE=1`,
   `DO_RADAR_REF=1`, standard RRTMG `RA_LW_PHYSICS=4` and
   `RA_SW_PHYSICS=4`, `RADT=1000`, the pinned I/O-fields file, and
   fail-on-I/O-field-warning.  Since every run is at most twelve minutes, the
   long radiation interval permits the required initialization call but no
   later scheduled call.
3. The frozen `check_wsm_wrf.py` runs with `--require-radii` and exactly two
   history records.  It checks the complete numeric output for finite values,
   physical theta/pressure and water bounds, zero-hydrometeor natural input,
   final required species/accumulator activation, monotonic accumulated
   precipitation, and active bounded effective radii.
4. `REFL_10CM` must be present, finite, and rise above its background floor.
   The I/O-fields file additionally retains `RAINNCV`, `SNOWNCV`,
   `GRAUPELNCV`, and `HAILNCV`.  Each scheme/regime must activate its physical
   subset (rain for every run; snow in each cold run; graupel for cold WSM6/7;
   hail for cold WSM7), so source attribution cannot silently omit timestep
   precipitation increments.
5. The frozen complete-NetCDF comparator checks global and variable
   attributes, dimension/variable schema, nonnumeric variables, integer fields,
   and every numeric field at every history record.  Changed count, maximum
   absolute difference, maximum relative difference, and maximum ULP are
   retained per field and record; no blanket tolerance is used.

The twelve coefficient/climatology inputs needed by RRTMG are named and
SHA-256-pinned in `wsm_rrtmg_inputs.sha256`: both precision variants of the LW
and SW coefficient files, the three ozone files, the four aerosol files, and
`CAMtr_volume_mixing_ratio`.  Each job verifies the canonical bundle, copies
it into both warm/cold templates, verifies each staged copy, and verifies the
template-linked bundle before every WRF execution.  Thus active radii prove
the actual `has_req*` path rather than merely proving that `USE_MP_RE` echoed.

Natural durations are 360 s warm and 120 s cold for WSM5/6, and 360 s warm and
720 s cold for WSM7.  History is written only at time zero and the final time,
including in the hail-active WSM7 cold case.

## Calibration matrix

Calibration is evidence capture, never acceptance.  Each scheme gets a
separate four-V100 job with these arms in both warm and cold regimes:

- normal candidate host and GPU at one, two, and four ranks;
- strict candidate host and GPU at one, two, and four ranks;
- independent normal and strict-four-rank host and GPU repeats, which must be
  literal-file and all-variable exact;
- cross-rank host and GPU comparisons retained as context, not silently made
  into within-rank acceptance limits.

The warm strict pair is also run at forced `nproc_x,nproc_y=1,4` and `4,1`.
Each forced GPU layout is independently repeated exactly.  Those layouts test
full-WRF decomposition/tiling; the already-accepted direct jobs remain the
separate proof of each scheme's internal forced chunk/group invariant.

The row-complete capture strata are therefore:

- normal H/G, warm and cold, one/two/four ranks;
- strict H/G, warm and cold, one/two/four ranks;
- strict H/G warm at forced 1x4 and 4x1 layouts.

One normal warm candidate-GPU execution enables `NVCOMPILER_ACC_NOTIFY=1`.
The retained launch stream must contain every radius-specific accelerator
region.  The mapping is tied to producer 5565572's exact preprocessed sources
and compile logs: WSM5 `effectrad_wsm5_flat` at line 2031; WSM6 all six
`mp_wsm6_effectrad_run` regions at lines 125/135/151/161/171/184 plus wrapper
staging at lines 228/245; and WSM7 `wsm7` at line 263.  The checker has three
positive and six fail-closed absent/wrong-line tests.  Active radius output
alone is not treated as launch proof.  Jobs 5565830/5565831 retained the
original source-line/compiled-line mapping failure and are not accepted.

## Source attribution

Each scheme first rechecks and freezes its already-accepted direct V100 bundle;
the full retained checksum list, terminal PASS, candidate source identity, and
same-target host attribution are prerequisites rather than background notes.

WSM7 runs its normal pristine control-host and candidate-host WRF binaries on
both regimes; complete numeric and literal NetCDF comparison must be exact.
WSM5's first full-WRF calibration proved that normal arithmetic exposes the
same deterministic FMA/reassociation drift already documented by its direct
oracle.  That normal comparison is retained as context only and is never
frozen as an acceptance ceiling.  A supplemental producer instead builds both
the pristine and candidate sources in one fresh build with identical strict
host flags, one shared canonical base archive, identical common link inputs,
selected-member-only replacement, and main-only links.  Fresh warm/cold
same-build strict-control versus same-build strict-candidate WRF outputs must
be complete-numeric and literal exact.  Neither supplemental output is
compared scientifically with an executable from producer 5565572; those prior
candidate host/GPU arms remain solely the target H/G matrix.  This 44-run
contract is the active WSM5 source-attribution gate.

WSM6 instead has a full-WRF same-target control.  The normal base-GPU and
candidate-GPU outputs must be exactly equal for every schema, attribute,
nonnumeric and integer value, prognostic, cumulative and timestep
precipitation field, `SR`, and `REFL_10CM`.  Only `RE_CLOUD`, `RE_ICE`, and
`RE_SNOW` may differ.  Any other difference is a source blocker, not a
tolerance.  The direct base-host/candidate-host standard suite remains a
pinned prerequisite; it proved 89 records and 36,990 real32 values bit-exact.
The long radiation interval prevents repeated radius/radiation feedback from
turning the three-field source-attribution scope into a broad coupled-model
tolerance; the exact non-radius gate is unchanged.

## Freeze and independent acceptance

After an independent review of activation, launch, attribution, and all fourteen capture
tables, the freezer copies the complete calibration evidence and freezes the
exact observed per-row maxima without padding.  It also pins the producer
build and scheme-specific `wrfinput_d01` hashes.  Missing/extra rows, integer
drift, nonfinite metrics, or evidence paths outside the calibration result are
fatal.

The independent acceptance job regenerates the same scheme inputs and first
requires their hashes to match the policy.  It repeats the attribution, replay,
rank, layout, physical, and launch gates, and checks each H/G stratum against
its own frozen row-complete table.  Calibration output is never reused as an
acceptance output.

Cross-rank comparisons are context only.  Their dedicated comparator permits
exactly WRF's three decomposition globals (`NTASKS_X`, `NTASKS_Y`, and
`NTASKS_TOTAL`) to differ and requires their values to match the run geometry.
Every other attribute/schema/nonnumeric/integer contract remains exact and all
numeric fields retain complete changed/abs/rel/ULP metrics.  The normal
same-rank comparator remains unchanged.  Jobs 5565727/5565728 retained the
original fail-closed `NTASKS_TOTAL` mismatch that motivated this separation.

## Performance after acceptance

Performance is submitted only after the corresponding independent acceptance
PASS is pinned.  Each scheme uses its active cold case, four ranks bound to four
V100s, identical output policy, three discarded warm-up steps, and two
interleaved `H/G/G/H` blocks.  WSM5 and WSM7 report only the same-source port
estimand (candidate host versus candidate GPU).  WSM6 reports that estimand and
a separate base-GPU versus candidate-GPU fix/effective-radius estimand.  They
are never pooled.

For every arm, retain all scored whole-step timings, run medians/IQRs, output
hashes and exact same-arm replay, activation reports, assigned-GPU memory
telemetry, `NV_ACC_TIME` selected-region totals, `NVCOMPILER_ACC_NOTIFY` launch
counts, and upload/download records.  End-to-end WRF time and selected-scheme
accelerator time are reported separately.

The retained helper test bundle `helper_tests_20260813T0645` passes 9/9:
positive selected-profile parsing for schemes 5/6/7, exact host-zero parsing,
four-rank coverage rejection, positive WSM5/6/7 timing summaries, and bad
interleave rejection.  Its `results.json` SHA-256 is
`581ea4f86f9d0038cd345abd32fa34020689f128b1bfcfe412be659c5cf8af29`.

## Final landed integration gate

The isolated arms above establish attribution; they are not the final landed
configuration.  After accepted candidates are installed, a separate clean
production build must compile WSM5, WSM6, and WSM7 together in one WRF tree,
pin every landed selected source/object and all nonselected archive inputs,
and rerun warm/cold activation for namelist options 4, 6, and 24.  For the
same frozen fixture, each combined-binary output must also be complete-output
exact to that scheme's accepted normal candidate-GPU isolated arm; this is the
cross-scheme interference guard.  The same
combined-tree gate must include Kessler option 1 once its accepted candidate is
installed.  Only that combined binary represents the integration claim.

## Safety and submission state

Consumer templates create only new job-ID-specific result directories.  They
contain no cleanup trap or file-removal command; interrupted results are
retained.  Namelist edits and generated inputs occur only below the new result
directory.  No consumer is eligible for submission while any producer pin is
an `AUTO_*` sentinel.
