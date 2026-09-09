# Corrected WSM7 controlled WRF producer

This producer builds five WSM7 arms from one fresh, private, canonical WRF
base after the effective-snow-radius operation-boundary correction:

1. normal pristine control host,
2. normal corrected candidate host,
3. normal corrected candidate GPU,
4. strict corrected candidate host, and
5. strict corrected candidate GPU.

The fixed source is
`wsm7_cold_radius_fix/module_mp_wsm7.candidate.temp_round.F`, SHA-256
`a02692c94611cf17c2c97061bbf8c098030fb783a9551aba4f9f15502aa05649`.
The rejected source SHA-256 is
`812184d6872e6f3e09653ccacf75c69dc65571b027c51b0340cfe601f33ec86c`;
no object or executable built from it is reused.

Every arm starts from the same byte-exact clean archive, replaces only the
unique physical `module_mp_wsm7.o` archive member, restores the canonical
consumer-facing module, and invokes the main-only WRF link target.  The job
requires archive order and every nonselected physical archive occurrence to
remain byte-identical to the clean base before and after each link.  It also
requires zero link-time compilations, identical common link inputs, exact
normal control/candidate compiler invocations, the frozen public ABI, 41 GPU
code-generation records, 46 device functions, at most 130 registers, and zero
device stack/local memory.

The corrected direct V100 oracle job 5567442 is a mandatory pinned input.  Its
retained bundle established pristine/fixed host bit identity on the small and
99x99x99 cold/hail fixtures, exact GPU repeats/chunk/group checks, bounded
field-aware host/GPU drift, and explicit radius-kernel launches.

## Deletion inventory

Submission requires notifying the user because the job performs deletions.
All deletion targets are in a newly created private tree whose path must match
`${TMPDIR:-/tmp}/wsm7_fixed_wrf_build.<numeric-job-tag>.<mktemp-suffix>`:

- `./clean -a` removes generated build products only from the private WRF
  copy;
- each arm removes private `phys/module_mp_wsm7.o` and
  `phys/module_mp_wsm7.f90` before its selected compile;
- each main-only link removes private `main/wrf.exe` and `wrf.exe`; and
- the EXIT trap recursively removes the validated private mktemp directory.

The live WRF source, durable corrected source, direct-oracle evidence, and
never-reused producer result directory are never deletion targets.  The job
fails if the persistent result directory already exists or if the private
cleanup path does not match the exact job-scoped pattern.

Expected runtime is approximately 80--105 minutes on one Casper V100; the PBS
ceiling is 2:45.  Expected durable output is six executables (five WRF arms
plus the clean-base `ideal.exe`), five selected objects/preprocessed sources,
and the complete archive/link/provenance audit, normally below 2 GiB.
