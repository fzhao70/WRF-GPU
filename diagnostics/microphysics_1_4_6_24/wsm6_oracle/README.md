# Direct WSM6 host/V100 oracle

Status: review-ready and **not submitted** as of 2026-08-13.  Everything created by
the harness stays below this directory.  It does not compile from, copy from, or
compare against the pristine `physics_mmm` source in the microphysics development
worktree.

## What this proves

The harness compiles the same six live production sources twice for a strict
host/device oracle and twice with the normal production optimization policy.  In
particular, the active ported core is frozen at:

```text
phys/physics_mmm/mp_wsm6.F90
1c32aece2a88a46af4e302df0b35800b1a6fd56ef16dd69a55dc1fe98ae37940
```

`SOURCE_MANIFEST.sha256` freezes that core, the flattened production wrapper,
effective-radius module, radar module, vector-math compatibility module, and kind
module.  `build_oracle.sh` refuses changed sources and refuses an existing output
directory.  It copies the verified files into the retained build directory before
compilation, uses isolated module/object directories for every arm, and records
commands, compiler output, module environment, executables, and hashes.

The direct driver calls the public `module_mp_wsm6:wsm6` wrapper, not a reduced or
reimplemented kernel.  Its deterministic suite covers:

| Case | Thermodynamic/process coverage | Optional/output coverage |
|---|---|---|
| `warm_full_re` | warm cloud/rain plus melting of seeded frozen water and fallout | all precipitation pairs, effective radii on, radar off |
| `cold_full_re_radar` | branch-rich cold ice/snow/graupel, rain, and fallout | all pairs, all radii, reflectivity |
| `cold_hailopt1_multistep` | same cold stress under the hail-density/size constants; 240 s forces two internal minor loops | all pairs, all radii, radar off |
| `warm_no_surface` | warm prognostic path | snow/graupel output pairs omitted, radii/radar off |
| `cold_snow_only` | cold prognostic path | snow pair present, graupel pair omitted |
| `cold_graupel_only` | cold prognostic path | graupel pair present, snow pair omitted |
| `dry_no_hydrometeors` | zero-condensate no-precipitation control | snow/graupel pairs omitted, radii/radar off |

Every case serializes `th`, `q`, `qc`, `qi`, `qr`, `qs`, `qg`, the before/after and
timestep rain/snow/graupel accumulators, `sr`, three effective radii, reflectivity,
and error status.  The checker rejects malformed/truncated/duplicate streams,
non-finite values, negative water, invalid `sr`, inactive required categories,
surface accumulation residuals, changed omitted outputs, invalid effective-radius
bounds/background behavior, and invalid reflectivity behavior.

The chunk fixture has `97 * 64 * 323 = 2,005,184` points.  The wrapper therefore
uses `njchunk=322` and crosses its 2,000,000-point boundary.  Each executable
compares the one-call result bitwise with calls over groups `1:107`, `108:215`, and
`216:323`; all mismatch counters must be zero.  The retained whole result is also
part of the strict host/device comparison.

## Comparison policy

- `host_strict` uses `-O2 -tp=skylake -Mnofma`.
- `gpu_strict` additionally uses OpenACC and
  `-gpu=cuda12.9,cc70,lineinfo,mem:managed,nofma`.
- The strict small and chunk streams must be bit-for-bit identical.  The GPU small
  suite is repeated and must also be bit-for-bit deterministic.
- `host_prod` and `gpu_prod` use the normal WRF contraction policy.  Their complete
  numerical drift is reported per field (`bit_differences`, maximum absolute and
  relative difference), while structural and physical checks remain gates.  No
  arbitrary tolerance is silently substituted for the strict oracle.

The effective-radius and radar work is included end-to-end.  In the current live
source those routines remain host work inside the GPU executable; the oracle still
checks the inputs emerging from the device prognostic path and every resulting
diagnostic value.

## Known OPTIONAL-contract negative test

The public wrapper declares `diagflag` and `do_radar_ref` optional but dereferences
them unconditionally at `phys/module_mp_wsm6.F:292`.  A local strict-host probe of
the frozen source returned status 139 when both were omitted, confirming the audit
finding.  The PBS harness runs this case in separate host and GPU processes so it
cannot destroy the positive suite.  With the current source it records the expected
defect; after the defect is fixed, run with `REQUIRE_OPTIONAL_CONTRACT=1` to promote
that case to a mandatory strict gate.

This negative case is distinct from the valid precipitation-pair combinations in
the positive suite.  The existing optional-pair semantic defects and the snow-only
core dereference are detailed in `../ARCHITECTURE_AUDIT.md` and should be fixed as a
separate interface patch.

## Review and execution

Syntax and host checks already completed without a batch submission:

- NVFORTRAN 25.9 compiled the standalone dependency chain and the driver.
- All four final arm definitions compiled; each GPU compile emitted 37 accelerator
  generation messages.
- The final seven-case strict and production host suites passed all physical checks
  (205 records and 86,310 floating values per stream).  That includes the dry and
  two-minor-loop additions.
- Shell syntax and Python bytecode compilation passed.

After review, submit exactly one V100 job from the WRF root:

```bash
qsub diagnostics/microphysics_1_4_6_24/wsm6_oracle/run_v100_oracle.pbs
```

The job requests one V100-32GB, eight CPU cores, 64 GB host memory, and one hour.
The final four-arm build took 2 minutes 18 seconds on the current login environment;
allow roughly 10--20 minutes for the retained V100 run as a conservative first-job
estimate, with the one-hour request covering queue-node/filesystem variability.

The job uses NVFORTRAN 25.9 and a `v100_32gb`, creates a new
`results_job<jobid>/`, freezes the running PBS script and all harness inputs there,
then builds and runs.  A successful positive suite ends with:

```text
WSM6 DIRECT V100 ORACLE: PASS
```

Do not interpret that line as fixing the OPTIONAL-contract defect unless
`optional_contract_required=1` also appears in `result_manifest.txt`.
