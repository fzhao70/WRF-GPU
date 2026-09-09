# Proposed ex-ante correctness policy

Status: **PROPOSED / NOT ACCEPTED**.  This document and
`numerical_policy.proposed.json` must be reviewed and hash-pinned before either
model run.  No tolerance may be selected or changed after seeing the integrated
CPU/GPU comparison and then applied retroactively to that run.

The comparator checks every element of every variable in both history records.
Dimensions, types, attributes, integer/character variables, fill masks, and
non-finite masks are exact.  Any unmasked non-finite value fails.  Unclassified
floating variables are exact by default; this intentionally makes omitted
classification a conservative failure rather than an invisible tolerance.

The proposed WSM moisture rule is `atol=5e-8 kg kg-1`, `rtol=5e-5`, with exact
zero support.  Cloud fraction/effective-radius diagnostics have a separate
tight rule.  LW/SW fluxes and radiative tendencies are separated because their
scales differ, and both retain exact zero support.  Pressure, temperature,
wind, geopotential, Noah soil moisture, Noah temperature, snow/canopy water,
and surface fluxes each have an explicit scale-appropriate rule.  Float64
rules are independently tighter, rather than inheriting float32 values.

Every field must pass its elementwise mixed absolute/relative limit.  Reports
also retain maximum absolute error, maximum scaled relative error, RMSE, failed
element count, and the first failing value.  Exact zero-support checks prevent
small numerical tolerances from hiding creation or loss of hydrometeor or
radiative support.

The fixture adds condensate cellwise and subtracts the identical amount from
QVAPOR.  Admission independently recomputes elementwise and aggregate total
water from the raw and seeded files, enforces nonnegative finite moisture,
checks a 105% saturation ceiling, and proves warm/frozen species additions
occur only in diagnosed-temperature masks.

If this preregistered policy proves too strict, the result is **FAIL**, not a
post-hoc pass.  A scientifically justified replacement policy requires a new
hash, a new acceptance record, and fresh CPU/GPU runs.

