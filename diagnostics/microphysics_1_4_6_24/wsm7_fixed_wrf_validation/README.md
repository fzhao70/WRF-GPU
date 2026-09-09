# Corrected WSM7 full-WRF consumer chain

This directory is an isolated consumer of the corrected five-arm WSM7 producer
job 5567561.  It does not call or modify the active
`wsm567_wrf_validation` scripts.  The only eligible candidate source is
SHA-256 `a02692c94611cf17c2c97061bbf8c098030fb783a9551aba4f9f15502aa05649`;
the rejected `812184d6872e6f3e09653ccacf75c69dc65571b027c51b0340cfe601f33ec86c`
source is pinned solely so artifact reuse can be rejected.

## Evidence boundary

- The corrected direct V3 job 5567442 is required and fully checksum-verified.
  It proves normal and strict control/fixed bit identity on both the small and
  99x99x99 cold/hail fixtures, exact GPU repeats/chunk/group execution, bounded
  H/G science drift, and explicit effective-radius launches.
- The controlled WRF producer must pass its independent retained audit before
  calibration can start.  The consumer pins its manifest, checksum bundle,
  final job log, audit report, normal-candidate-GPU preprocessed source, and
  selected compile log.
- The normal WRF control/fixed-host comparisons are all-variable and literal
  file exact for warm and cold.  Strict source attribution comes from direct V3;
  strict WRF H/G behavior is independently calibrated and accepted.

## Forty-run validation matrix

For warm (360 steps) and cold/hail (720 steps), normal and strict candidate H/G
arms run at 1, 2, and 4 ranks.  Four-rank H and G each repeat literally; strict
G also repeats under forced 1x4 and 4x1 layouts.  Cross-rank/layout comparisons
are retained as context only, with exactly `NTASKS_X`, `NTASKS_Y`, and
`NTASKS_TOTAL` allowed to differ as global attributes.  The fourteen H/G
strata contain complete field/record `changed`, maximum absolute, relative, and
ULP metrics.

Every run requires two history records, finite requested diagnostics, active
`RE_CLOUD`, `RE_ICE`, and `RE_SNOW`, active `REFL_10CM`, active warm rain, and
active cold rain/snow/graupel/hail increments.  It also requires `mp_physics=24`,
`use_mp_re=1`, `do_radar_ref=1`, RRTMG LW/SW 4/4, `radt=1000`, pinned RRTMG
data, exact rank counts, one-to-one GPU binding at ranks 1/2/4, and no fatal or
device-error signature.

The focused normal GPU notification stream must contain the corrected
producer's effective-radius launch at the exact retained preprocessed mapping.
The mapping helper has one positive and three fail-closed negative tests.

## Ordered workflow

1. Run `preflight_wsm7_fixed_consumer.py`.  It must report `READY` and the
   producer audit must already exist.
2. Submit `calibrate_wsm7_fixed_wrf.pbs`.  Calibration captures exact observed
   ceilings and explicitly cannot claim acceptance.
3. Independently inspect/audit the complete retained calibration, then run
   `freeze_wsm7_fixed_wrf_bounds.py CALIBRATION OUTPUT --reviewed-by NAME`.
   The freezer adds no tolerance, padding, or aggregation.
4. Pin the frozen policy hashes and submit `accept_wsm7_fixed_wrf.pbs`.  This is
   a fresh forty-run job; it does not reuse calibration outputs.
5. Run `audit_wsm7_fixed_wrf_acceptance.py ACCEPTANCE POLICY --report REPORT`,
   with `REPORT` named
   `wsm7_fixed_wrf_acceptance_audit_policy<POLICY>_job<ACCEPT>.json` in the
   microphysics diagnostics directory.  The performance gate requires that
   unambiguous path and refuses to run without its pinned hash.
6. Pin the accepted manifest, retained list, final log, and independent audit,
   then submit `perf_wsm7_fixed_wrf.pbs`.

Performance uses two symmetric interleaved blocks per estimand:
host/GPU/GPU/host.  The 720-step cold/hail fixture scores steps 4--720, requires
literal same-arm output identity across all timed and profile runs, checks each
H/G pair against the accepted cold rank-4 policy, retains four-GPU memory
telemetry, and profiles both host and GPU arms.  No WSM7 measurements are pooled
with any other microphysics scheme.

None of these files contains a cleanup trap or removal command.  Each runtime
result directory is job-ID-specific and creation fails if it already exists.
