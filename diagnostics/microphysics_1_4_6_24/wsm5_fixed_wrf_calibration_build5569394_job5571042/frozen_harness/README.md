# Corrected WSM5 full-WRF validation (frozen calibration package)

This isolated consumer package is pinned to corrected WSM5 producer job
5569394. Its six-arm retained build passed the independent audit: 236 files,
six selected objects, 38 generated kernels per GPU arm, 42 device functions,
zero device stack/local memory, exact nonselected archive ordinals, and
main-only links with zero compile invocations. The production-normal GPU
object used 121 registers (ceiling 128); the strict diagnostic GPU object used
168 (its independently calibrated strict ceiling).

The producer manifest/checksum/job-log hashes are respectively
`9e5af34ba3caf5959c60745c7db6f656cfe2904e66f4e5a4a23411d4138a45a6`,
`2ac411d65147ed26818b453e47dbf66fd6e6d962d9cb2a1c82649f3834de4cae`,
and `dfe5422c1e444e66990f87d0c442ba053f444faba183fd8bff1e64b8d9e9a948`.
The independent producer-audit SHA-256 is
`e9dc9ba0094607171d6123cf8efcfaaf5b968e1b9c37ba83beb1369e468d6440`.
The radius launch map is bound to the retained normal GPU preprocessed source
and compile log at line 2054, not to an unpreprocessed source line.

The eligible source is
`module_mp_wsm5.candidate.roundtrip.F`, SHA-256
`1624e24aabda0522729ac5c67a1232fa2be0e70f73a1b266af1c3431cbceddc3`.
The rejected source SHA-256 is
`45828d40d738e343d9e9eb3f4ddcada402df40c25e5c5341333b96f4ff08065e`.
The independently accepted direct prerequisite is V100 job 5568734.

The calibration and fresh acceptance each require 44 executions:

- warm and cold normal pristine host, corrected host, and corrected GPU;
- warm and cold strict pristine host and corrected host source-attribution
  pairs;
- normal and strict corrected host/GPU at ranks 1, 2, and 4;
- exact rank-4 repeats for both corrected host and GPU;
- strict forced 1x4 and 4x1 layouts with exact GPU repeats; and
- all numeric-field metrics plus exact schema/non-numeric metadata, active
  cloud/ice/snow radii as appropriate, radar, and precipitation increments.

The same-build strict pristine-versus-corrected host results are the literal
exact source-attribution gates. Normal pristine-versus-corrected host is
row-complete diagnostic context only: the normal compiler/layout difference
can amplify over a full WRF lead, so it is neither a literal gate nor an
acceptance bound. Same-arm repeats and forced-layout GPU repeats remain literal
exact. Cross-target host/GPU comparisons use complete per-field capture during
calibration, then a separately frozen no-margin policy in a fresh acceptance
job. Cross-decomposition comparisons permit only the three known WRF task
geometry globals and otherwise remain fail-closed.

Calibration job 5570877 is retained as harness-policy evidence. It completed
the warm normal H/G rank matrix and exact repeats, then correctly exposed that
the draft had promoted normal pristine-versus-corrected context to an exact
gate. No strict source arm was reached. The corrected contract keeps that
normal comparison row-complete in capture mode while leaving the subsequent
strict SC/SCH comparison exact; no numeric tolerance or H/G ceiling was
changed in response.

After acceptance, production performance is a separate cold, normal-arithmetic
H/G/G/H x2 experiment (eight timed runs), followed by one host and one GPU
profile run.  Strict arithmetic remains a correctness diagnostic in the full
calibration and acceptance matrices; it is not presented as production
performance. No live WRF source is modified, and these consumer jobs contain
no deletion commands.
