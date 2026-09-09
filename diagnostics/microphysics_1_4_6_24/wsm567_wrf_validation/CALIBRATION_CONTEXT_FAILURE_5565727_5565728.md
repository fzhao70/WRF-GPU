# WSM6/7 calibration cross-rank context harness failure

Date: 2026-08-13. Jobs: `5565727.casper-pbs` (WSM6) and
`5565728.casper-pbs` (WSM7). Both exited 2 after 00:48–00:50. Their result
directories and job outputs remain retained unchanged.

## Result before the failure

Both jobs completed every warm normal H/G rank-1/rank-2/rank-4 stratum,
normal host/GPU literal repeats, every warm strict H/G rank-1/rank-2/rank-4
stratum, and strict host/GPU literal repeats. All executions passed physical,
schema, radar, effective-radius, precipitation-increment, compatible-RRTMG,
and runtime checks. WSM7's normal pristine-host versus candidate-host source
comparison was literal and all-variable exact. WSM6's base-GPU versus
candidate-GPU scope comparison changed only `RE_CLOUD` and kept every
non-radius field exact.

The first cross-rank diagnostic comparison then failed before cold or forced
layout runs:

`FAIL: global attribute NTASKS_TOTAL differs: 1 vs 2`

This is a harness-policy mismatch, not a numerical or physics failure.
Cross-rank comparisons were explicitly context-only, but the normal comparator
correctly requires all global attributes exact. WRF writes decomposition
metadata according to rank geometry. A read-only audit of both schemes' warm
rank-1/rank-2/rank-4 outputs found exactly three differing global attributes:

| Attribute | rank 1 | rank 2 | rank 4 |
|---|---:|---:|---:|
| `NTASKS_X` | 1 | 1 | 2 |
| `NTASKS_Y` | 1 | 2 | 2 |
| `NTASKS_TOTAL` | 1 | 2 | 4 |

No same-rank H/G stratum or exact-repeat comparison is affected.

## Bounded correction

Cross-decomposition context comparisons now use a separate pinned comparator.
It permits only `NTASKS_X`, `NTASKS_Y`, and `NTASKS_TOTAL` to differ, requires
their values to equal the exact left/right run geometry, and retains exact
checks for every other global attribute, complete dimension/variable schema,
every variable attribute, nonnumeric values, and integers. It still records
complete float changed/abs/rel/ULP metrics; those cross-rank metrics remain
diagnostic context and never become H/G acceptance ceilings.

The original same-rank comparator remains unchanged for all H/G calibration,
frozen checks, source attribution, scope, and repeat gates.

Evidence before resubmission:

- two synthetic positives pass (decomposition metadata-only and finite float
  context capture with exact changed counts); seven negatives fail closed:
  wrong geometry, a fourth global attribute, nonfinite numeric data, variable
  attribute, schema/dimension, nonnumeric value, and integer-variable drift;
- all sixteen available real warm cross-rank comparisons (WSM6/7 × normal/
  strict × host/GPU × rank1-vs-rank2/rank4) pass with the exact three-attribute
  scope and complete numeric rows;
- rank1-vs-rank4 numeric fields are exact in these retained outputs; rank1-vs-
  rank2 drift remains fully captured as context.

No tolerance, physics source, producer binary, input, same-rank acceptance
stratum, or literal-exact requirement was changed.
