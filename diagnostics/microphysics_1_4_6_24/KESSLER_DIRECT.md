# Kessler direct V100 proof

`kessler_direct_v100.pbs` is a four-arm strict comparison of the frozen current
Kessler source and the isolated candidate correction, with a second execution of
each V100 arm:

- baseline host and two deterministic V100 executions;
- fixed host and two deterministic V100 executions;
- baseline versus fixed state for three ordinary `kts=1` fixtures;
- fixed host versus V100 with the legal non-unit lower bound `kts=3`.

The forced-rain fixture drives multiple sedimentation substeps.  The baseline must
reproduce the known nonzero `RAINNCV` contract violation, while every fixed host and
V100 case must satisfy `RAINNCV == RAINNC_after - RAINNC_before` exactly.  The
driver now retains that delta as an independent raw record.  Every prognostic field,
`RAINNC`, and rain delta must remain byte-identical across the correction for the
three normal fixtures; only forced-case `RAINNCV` changes.  Dry output is exact
across source, target, and repeated execution.  Both compilation arms disable
contraction explicitly (`-Mnofma` on the host and `-gpu=...,nofma` on the V100).

Job `5565339` falsified the original blanket host/V100 byte-identity rule.  The job
completed all four physics executions and each arm passed its internal contract,
but the gate stopped at baseline `forced_rainncv.bin`.  Independent inspection also
found low-bit drift in wet fixed output: at most 16 ULP in `qr`, 8 ULP in `qc`,
3 ULP in precipitation, and 1 ULP in `qv`; the largest absolute and relative
differences were `1.46484375e-3` and `9.89612777e-7`.  Dry output was byte exact.
That is arithmetic target drift, not a failure of the correction.

`compare_kessler_fixed.py` therefore splits each retained state stream into its
logical float32 fields and emits one TSV row for every case/field pair: 28 field
records and 1,752 values.  Every row records value count, changed-value count,
maximum absolute difference, maximum relative difference, maximum ULP distance,
the three field-specific ceilings, and pass/fail.  The ceilings are the smallest
simple decimal bounds covering job `5565339`: `t` and all dry records remain exact;
`qv` is bounded by 1 ULP, `qc` by 8, `qr` by 16, and each precipitation record by
3.  Absolute and relative bounds are enforced independently, so the drift is
quantified and cannot silently widen.

The compiler guard requires two generated kernels, the mapped collapsed column and
point loops, and the intentional sequential sedimentation loops.  NVFORTRAN's
dependence notes for those inner recurrences are expected evidence, not refused
outer loops.  Each V100 run must launch exactly two kernels per fixture (six for
baseline and eight for fixed); the repeat must reproduce every output byte and the
complete runtime launch log.

The PBS script pins the reviewed driver, retains and hashes the exact running spool
copy, driver, and comparator.  Corrected-policy job `5565350` passed; its concise
accepted record is `KESSLER_DIRECT_RESULT_5565350.md`.  The harness performs no
cleanup: frozen baseline/fixed sources, all four objects and executables, six
execution outputs, raw binary streams, exact comparison rows, bounded metric rows,
inventory, and compiler/runtime logs remain under `kessler_direct_job<jobid>/`.
The terminal gates require 61 explicit relation rows, 28 numerical field rows, and
an exact 101-file retained inventory/checksum list; an unexpected or missing
artifact is a failure.

Subsequent full-WRF calibration exposed that the old candidate's unchanged
source expression was contracted into two rain-update FMAs in production mode,
causing low-bit `RAINNC` drift relative to baseline.  It is now superseded by
shared-rounded-increment direct job `5565742`, documented in
`KESSLER_SHARED_INCREMENT_DIRECT_RESULT.md`.  That candidate restores the
production baseline's separately rounded multiply, feeds the same increment to
both counters, and passes exact same-target normal and strict source-attribution
gates.  Full-WRF integration and performance remain separate pending claims;
their ordered contract is in `KESSLER_WRF_PLAN.md`.
