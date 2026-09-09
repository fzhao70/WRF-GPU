# WSM5 direct oracle

`driver.F90` exercises the maintained public `wsm5` interface on a deterministic
5-column by 3-row by 12-level mixed-phase state.  It forces rain, snow, and ice
fallout for five scheme calls at a 180 s step, requests effective radii, activates
the table-based radar path once, and finally omits the optional snow pair and
optional radar flags.  Disposable-state probes also pass `snow` alone and
`snowncv` alone and fail if either supplied half is modified.  The active tile is
surrounded by i/j halos and the driver fails if any halo changes.  Every
prognostic, precipitation, radius, and reflectivity value is emitted as an exact
32-bit hexadecimal word (1,875 records per execution).

## Frozen v2 validation policy

`wsm5_direct_v100.pbs` is the no-deletion V100 runner.  It builds seven isolated
arms from pinned inputs:

- pristine and ported host sources with `-Mnofma`;
- pristine and ported host sources under the normal production FMA policy;
- strict port GPU, strict forced-chunk port GPU, and production port GPU.

The gate deliberately separates source attribution from cross-target arithmetic:

1. Pristine host and port host must be byte-identical under `-Mnofma`.  This is
   the same-target source-attribution control for all 1,875 output records.
2. Strict GPU replay, full versus grouped execution, full versus forced internal
   chunking, production GPU replay, and production host replay must each be
   byte-identical.  These are 11,250 exact record comparisons.
3. Host/GPU drift is retained as complete per-field absolute/relative/ULP data and
   gated in physical units by `audit_science_drift.py`.  ULP is report-only near
   zero and across threshold-sensitive phase changes.  The production result is
   further decomposed into pristine-host/port-host layout drift, same-port-source
   host/GPU drift, and total pristine-host/port-GPU drift.
4. Every stream separately passes schema, finite-value, activation, precipitation,
   radius, reflectivity, snow-ratio, optional-pair, and halo invariants.

The physical-unit ceilings are field-specific rather than a widened global
tolerance.  They cap potential-temperature drift at 0.1 K, water-species drift at
`1e-8`--`5e-5 kg kg-1` by species, effective-radius drift at 10/10/50 micrometres,
accumulated precipitation drift at 0.002--0.006 in the driver units, and snow
ratio drift at `1e-6`.  Reflectivity is logarithmic: echoes above 0 dBZ use a 5 dB
ceiling, while weak/non-positive echoes use 16 dB.  Relative ceilings apply only
above explicit per-field floors.  A mutation that remains inside the broad
physical ranges but exceeds the TH drift ceiling is a required negative test.

The runner also proves 36 intended OpenACC constructs and 36 device entries,
confines compiler dependence messages to the deliberately serial PLM recurrences,
guards register and static stack/local usage, and requires runtime launches of the
PLM and effective-radius kernels.  Grouped and forced-chunk runs must increase the
launch count.  Every input and retained result is hashed in a unique
`results_job<id>` directory.  The EXIT trap records failure artifacts but never
deletes or reuses a result directory.

## Calibration history

Job `5565445` was a harness-only packaging failure: the isolated module set lacked
`module_wrf_error.mod`, an indirect dependency of the pinned radar module.  The
driver already supplied the needed `wrf_debug` link symbol.  The runner now pins
and copies this module explicitly.

Corrected job `5565447` compiled all five original arms, passed the 36/36 codegen
inventory with zero unexpected refused loops, and completed all nine executions.
It then stopped only because the v1 runner required blanket byte equality between
pristine host and port GPU.  The retained streams establish the v2 calibration:

- strict and production GPU replays are bitwise exact;
- strict full/grouped and default/forced-chunk streams are bitwise exact;
- pristine production-host replay is bitwise exact;
- strict host/GPU: 773 of 1,875 records differ, with maxima of 0.0482788 K,
  `1.74875e-5 kg kg-1`, 20.6304 micrometres, 9.90557 dBZ, and 0.00240596 in a
  precipitation output;
- production total: 735 records differ, with maxima of 0.0450134 K,
  `1.61615e-5 kg kg-1`, 24.1073 micrometres, 10.8014 dBZ, and 0.00231989 in a
  precipitation output.

Both retained pairs pass the frozen field-aware gate with zero values outside
absolute or above-floor relative ceilings.  The strict comparison has two
hydrometeor zero/nonzero transitions; their magnitudes are explicitly reported
and remain inside the species-specific physical-unit bounds.  A raw ULP maximum
is consequently not used as a correctness rule.

An independent host calibration compiled the pinned port source under both
policies at
`/glade/derecho/scratch/fzhao/tmp/wsm5_v2_hostcal_20260813.jRuPCV`.  Under
`-Mnofma`, the port output hash is
`8b11da284d33992afce795b7e738bb1b142c17b59eacfb2a7cb91777a113b6e8`,
byte-identical to the pristine host.  Under normal FMA, source restructuring can
change contraction/reassociation: pristine-host versus port-host differs in 467
records, but by at most 0.000213623 K, 3.2126 micrometres, 1.39291 dBZ, and
`1.43051e-6` in precipitation; that same-target production-layout comparison also
passes the field-aware gate.  Therefore the exact source claim is intentionally
limited to the strict no-FMA policy, while production is a quantified physical
gate rather than silently relabelled as bitwise.

The historical module-procedure `wsm52D` compatibility entry was separately
tested with offset i halos and both optional snow outputs present and absent.  The
pristine and port host/no-FMA streams are exact across 250 records at
`/glade/derecho/scratch/fzhao/tmp/wsm5_compat_ab_20260813.nhvAXb`; both hashes are
`ab5ec77947ba12be4572eabf22b1a27715a66ada00d86c3499b2c5b38e9cdcbd`.

The v2 direct job is necessary but not sufficient for acceptance.  Full-WRF
integration and same-node end-to-end performance remain separate gates, and no
performance improvement is inferred from this direct oracle.

`run_strict_pair.sh` remains an interactive convenience runner.  Its historical
blanket host/GPU `cmp` is intentionally stricter than the calibrated v2 policy and
must not be cited as the production acceptance gate.  It creates a new
timestamped result directory and never removes or overwrites a prior result.
