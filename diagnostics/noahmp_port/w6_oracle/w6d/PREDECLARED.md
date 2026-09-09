W6d matched control, fixed before execution, 2026-09-05.

Use the frozen W6b no-FMA host physics and output object without recompilation.
Run seeds 104729, 130363, 155921 and seed 0 (unperturbed baseline) for each of
warm, mixed, snowy, patchy and independent horizons 1, 2, 5, 10, 30, 100, 300.
All runs have 128 columns, original layers/options/tables and 60-second timestep.

Perturb all elements of all 193 real arrays in the frozen mapped-input inventory,
including forcing, diagnostic/restart inputs, static spatial fields, inactive
layers, zero values and zsoil. This is the complete real array state exposed by
the existing input writer. Leave the eight integer arrays and every appended
scalar configuration/time value unchanged: integer categories have no floating
ULP; timestep, clock and grid configuration must stay matched. The fixture and
physics sources and all compilation/comparison flags remain unchanged.

Inject once after the step-1 forcing update, immediately before the input stream
is written and the port is called. At later steps the original forcing function
runs normally with no reinjection. Static/state perturbations persist according
to the original scheme. This matches spatial support, not the repeated temporal
injection of target arithmetic.

For every real word, choose the immediately adjacent IEEE binary32 value toward
positive or negative infinity, with a pseudorandom equiprobable sign. Use integer
bit operations, including zero -> +/-2^-149, so compiler NEAREST/subnormal behavior
cannot enlarge or erase the stored impulse. No clipping, floors, zero exemptions,
or rejected seeds. Any nonfinite input/output or incomplete dispatch is a finding.

Signs use Park-Miller's 48271 generator: s=(48271*s) mod 2147483647 in int64,
positive iff s>1073741823, negative otherwise. No overflow occurs. Reset to the
specified seed per fixture/horizon and visit fields in frozen inventory order,
elements in Fortran storage order in source-column coordinates. Patchy uses the
fixture's existing source-to-physical permutation, retaining mixed/patchy as
permutations of the same experiment rather than inventing extra spatial samples.
Each draw advances the stream even for zero/inactive entries. Audit every initial
input word against an independent Python reproduction, full column support,
unchanged integer/scalar inputs, and forcing equality from step 2 onward.

Use the unchanged compare_w6b_steps.py metrics, merge and classify functions.
For each seed separately, E(n) is the domain/level/four-fixture maximum at step n;
C(n) is the maximum through n. Preserve individual-fixture rows too. Report seed
min/median/max of these per-seed envelopes (never pool seeds before the median).
Reuse the retained independent device envelope, verifying its baseline and hashes.
Ratios are device/control, zero denominators remain infinity or undefined 0/0.

Primary verdict per field is on C(300): exact both; within spread when the device
is in [min,max]; below spread if below min (no excess); comparable when above max
but <=2 times the control median; materially outside otherwise. These descriptive
labels implement the user's criterion and are never output tolerances. Report
all horizons, absolute and relative extrema, and distribution across all fields.

Apply the original growth classifier separately to every seed and to the
pointwise seed-median E(n) series, and additionally to the pointwise maximum for
direct comparison with W6c's pooled method. Report field membership confusion
counts against the device's 67/102 and W6c's 35 disagreements; closeness of totals
alone is not agreement. Three seeds give an observed spread, not a confidence bound.

If practical, add integer stores of the final canopy/ground loop indices to a
scratch copy of the vegetated energy module and run host/device mixed for 300
steps. Confirm all output words reproduce the uninstrumented arms before using
counts as evidence about those arms. Report differing counts and their relation
to original worst events. Do not change solver conditions or arithmetic.

Carry forward contraction proof, integer-power probe, mutant and coverage tables,
and the unreached list with original hashes. No WRF build work, deletions, renames,
moves, modifications outside the diagnostic/scratch directories, or tolerances.
