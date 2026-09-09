# Numerical-policy findings (Path A pre-flight, 2026-08-22)

Findings against `integrated_correctness_20260819/numerical_policy.accepted-v2.json`
and `compare_outputs.py`.  All verified directly against the JSON, the comparator
source, and a real wrfout — not taken from any agent summary.

## 1. BUG — `refl_10cm` is written by WRF as `REFL_10CM` (fixed)

`refl_10cm` is the **only lowercase key** in the policy's 104-name
`floating.variable_categories`, and it is also the key in the comparator's
`REQUIRED_VARIABLE_CATEGORIES`.  A real wrfout
(`microphysics_1_4_6_24/.../normal_G_warm_r4_repeat/wrfout_d01_0001-01-01_00:00:00`)
contains `REFL_10CM` and does not contain `refl_10cm`.

Two consequences, both fatal to the run:
1. the comparator reports `required integrated policy variables absent:
   ['refl_10cm']` and fails regardless of the numbers;
2. the real `REFL_10CM` falls through to `default_category: other_exact`
   (atol=0, rtol=0) — bit-identity demanded of radar reflectivity, the single
   most ill-conditioned diagnostic in the set, whose intended tolerance was
   atol=7.0 dBZ.

Fixed in `numerical_policy.pathA.json` and in the Path A comparator.  No
tolerance value was changed.

## 2. RISK — 99 float variables fall through to bit-identity

The policy categorizes 104 variables; `default_category` is `other_exact`
(atol=0, rtol=0).  The expected output carries **192 float variables**, so **99**
demand CPU/GPU bit-identity.  This project has already established that
host/device bit-identity is unreachable for ported physics (device libm).

Of the 99:
- **~84 are static / grid-metric** (`MAPFAC_*`, `ZNU`, `ZNW`, `DNW`, `C[1-4][FH]`,
  `XLAND`, `LANDMASK`, `HGT`, base-state constants).  Bit-identity is genuinely
  expected for these — they are never touched by ported physics, so leaving them
  at `other_exact` is a real and useful check.
- **9 are written by ported physics** and bit-identity is implausible:
  `ALBEDO`, `EMISS`, `COSZEN`, `ZNT`, `PBLH`, `REFD_MAX`, `HAILNC`, `RAINC`,
  `RAINSH`.  (`RAINC`/`RAINSH` stay at exact zero because `cu_physics=0`, so
  they are low practical risk.)
- **6 are unclear**: the `em_scm` forcing scalars `HFX_FORCE`, `LH_FORCE`,
  `TSK_FORCE` and their `_TEND` partners — probably inert for this ideal case.

**Decision: do not pre-loosen.**  The comparator accumulates every failure and
reports them all rather than failing fast, and comparison is cheap
post-processing on saved wrfout files.  So the first comparison is run as a
**calibration**: whatever genuinely cannot be bit-identical is then categorized
with its measured magnitude as justification, and the comparison is re-run.
The expensive part — the two WRF runs — never needs repeating.

Loosening a tolerance before seeing the data would be fitting the test to the
answer.

## 3. Uncalibrated tolerance — `radiation_tendency`

`RTHRATEN`/`RTHRATLW`/`RTHRATSW`: float32 atol=1e-8 K/s, rtol=1e-4.  The policy's
own `provenance.known_evidence_limit` states these three were **absent from the
retained 20-second RRTMG calibration output**, and calls the bound "analytical,
not empirical, and requires independent acceptance."

This is the category most exposed to the RRTMG port.  The risk is a spurious
FAILURE from a bound set too tight, not a false pass.  Treated the same way as
§2: measure first, adjudicate against the measurement.

## 4. Loose rule worth knowing — `hydrometeor` zero support

`zero_support: {mode: bounded, max_mismatches: 300000, max_fraction: 0.02}`.
On the 400x400x100 = 16,000,000-point grid the count gate binds first at
**1.875%**.  Hydrometeor on/off is exactly where a GPU threshold-comparison bug
would hide, so a pass that consumes a large share of this budget should be
reported explicitly, not silently absorbed.

## 5. Harmless — 11 dead policy entries

`ACSNOW`, `NOAHRES`, `FLX1`, `FLX2`, `FLX3`, `SWDDIF`, `SWDDIR`, `SWDDNI`,
`RAINNCV`, `SNOWNCV`, `GRAUPELNCV` are categorized in the policy but will not
appear in this run's history output (Registry I/O flags lack `h`, or they are
routine-local variables never registered at all — `FLX1/2/3` are locals inside
Noah's `SFLX`).  None are in the comparator's `REQUIRED_VARIABLE_CATEGORIES`,
so they are inert.  No action; recorded so they are not mistaken for coverage.
