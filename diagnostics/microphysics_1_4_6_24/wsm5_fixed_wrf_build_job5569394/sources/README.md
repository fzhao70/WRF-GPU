# Corrected WSM5 controlled WRF producer

This producer builds six WSM5 arms from one fresh, private, canonical WRF
base after restoring the maintained temperature round-trip before the
effective-radius calculation:

1. normal pristine control host,
2. normal corrected candidate host,
3. normal corrected candidate GPU,
4. strict pristine control host,
5. strict corrected candidate host, and
6. strict corrected candidate GPU.

The corrected source is
`wsm5_cold_radius_fix/module_mp_wsm5.candidate.roundtrip.F`, SHA-256
`1624e24aabda0522729ac5c67a1232fa2be0e70f73a1b266af1c3431cbceddc3`.
It first stores the post-microphysics temperature as potential temperature,
then reconstructs temperature in a distinct device kernel before calling the
flattened effective-radius routine. This preserves the two REAL
materialization boundaries in standard WRF. The rejected pre-fix source is
SHA-256
`45828d40d738e343d9e9eb3f4ddcada402df40c25e5c5341333b96f4ff08065e`;
no object or executable built from it is reused.

Every arm starts from the same byte-exact clean archive, replaces only the
unique physical `module_mp_wsm5.o` archive member, restores the canonical
consumer-facing module, and invokes the main-only WRF link target. The job
requires archive order and every nonselected physical archive occurrence to
remain byte-identical to the clean base before and after each link. It also
requires zero link-time compilations, identical common link inputs, exact
normal and strict control/candidate compiler invocations, and the frozen
public ABI.

Each corrected GPU arm must produce exactly 38 NVIDIA code-generation records
and 42 device functions with zero device stack/local memory. The normal
production ceiling remains 128 registers (the accepted direct build observed
121). The strict `-Mnofma -Kieee` diagnostic arm has a separately calibrated
ceiling of 168 registers; this does not raise the production ceiling.

The corrected no-deletion direct V100 job 5568734 is a mandatory, pinned
prerequisite. Its independently audited retained bundle established pristine
versus corrected host literal identity on the standard and expanded cold/hail
fixtures, exact GPU repeat/group/chunk results, case-aware radius/radar/precip
activation, 38 code-generation entries, and separately frozen field-aware
cross-target policies. The build pins both that bundle and its independent
audit; it does not recalibrate or widen any numerical policy.

## Deletion inventory

Submission requires notifying the user because the job performs deletions.
All deletion targets are in a newly created private tree whose path must match
`${TMPDIR:-/tmp}/wsm5_fixed_wrf_build.<numeric-job-tag>.<mktemp-suffix>`:

- `./clean -a` removes generated build products only from the private WRF
  copy;
- each arm removes private `phys/module_mp_wsm5.o` and
  `phys/module_mp_wsm5.f90` before its selected compile;
- each main-only link removes private `main/wrf.exe` and `wrf.exe`; and
- the EXIT trap recursively removes the validated private mktemp directory.

The live WRF source, durable corrected source, direct-oracle evidence, and
never-reused producer result directory are never deletion targets. The job
fails if the persistent result directory already exists or if the private
cleanup path does not match the exact job-scoped pattern.

Expected runtime is approximately 85--115 minutes on one Casper V100; the PBS
ceiling is 2:45. Expected durable output is seven executables (six WRF arms
plus the clean-base `ideal.exe`), six selected objects and preprocessed
sources, and the complete archive/link/codegen/provenance audit, normally
below 2 GiB.
