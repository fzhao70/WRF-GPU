# Noah-MP GPU preparation gates

This directory prepares Noah-MP for a later GPU port without changing production dispatch or
adding directives to `phys/noahmp`.  It is intentionally separate from the active Unified Noah
and RRTMG evaluation paths.

The current evidence selects this working architecture:

- keep the saved WRF `NoahmpIO_type` in managed memory for domain and table access, with a flat
  immutable parameter pack retained as the fallback if the full surviving-field checksum fails;
- use a **separate, fully fixed GPU column type**.  NVHPC 25.9 rejects a local derived type that
  merely retains unreachable allocatable members, even though the actual managed `NoahmpIO_type`
  and a completely fixed type both compile and run;
- store the fixed per-column objects persistently in global memory.  The representative private
  local object used 127 registers and a 3,936-byte stack frame; the persistent-global form used 64
  registers and no stack/spills.  Both produced bit-identical results with finite and NaN inactive
  tails;
- retain one thread per column as the first kernel decomposition to test on the real pruned
  closure.  The V100 register-only occupancy upper bounds are 25% for private-local versus 50% for
  persistent-global storage.

These choices are preparation results, not a completed port.  S0b, S4b, and S4c now pass.  The
standalone generator removes 34 forbidden option calls, specializes the pinned USGS branch, and
then specializes all ten HRLDAS transfer modules.  The post-S4c column closure contains 72
procedures/78 modules with zero forbidden or unresolved dependencies.  Its generated contract
records 448 occurrences, 348 exact boundary IO fields (including 109 immutable parameters), and
318 column paths.  GNU, OpenMP 1-vs-2-thread, replay, fail-closed audit, and NVHPC host exactness
pass.  Semantic C1--C4 conversion, S3b, and production dispatch remain disabled; see
[`../noahmp_standalone/RESULTS_2026-08-20.md`](../noahmp_standalone/RESULTS_2026-08-20.md).

## Gates

### S0b: initializer non-regression

[`run_s0b_regression.pbs`](run_s0b_regression.pbs) makes a unique scratch copy of the working
tree, constructs the pre-L0-C Noah-only initializer with
[`s0b_l0c_to_l0b.patch`](s0b_l0c_to_l0b.patch), performs two complete `em_les` builds, and
requires exact `wrfinput_d01` bytes for `sf_surface_physics = 0, 1, 2` across the two builds.
Neither `clean` nor `compile` is run in the submitted tree.

Accepted PBS job 5650779 exited zero.  Its two clean builds produced byte-identical
`wrfinput_d01` pairs for all three schemes; the exact hashes are recorded in
[`RESULTS_2026-08-19.md`](RESULTS_2026-08-19.md).

```bash
qsub diagnostics/noahmp_prepare/run_s0b_regression.pbs
```

### S2/S3: data representation and resource screen

[`run_s2_s3_probes.pbs`](run_s2_s3_probes.pbs) runs three independent S2 controls against a
V100 and one S3 resource probe:

1. the actual 607-allocatable-component `NoahmpIO_type`, using representative 2-D/3-D domain
   arrays, 1-D/2-D table arrays, and scalar table fields with host-to-device and device-to-host
   mutations;
2. a local mixed type retaining two unreachable allocatable members;
3. a completely fixed column plus flat fixed parameter pack; and
4. private-local versus persistent-global fixed column storage, including exact finite/NaN tail
   poisoning and `ptxas`/`cuobjdump` register, stack, and spill reports.

```bash
qsub diagnostics/noahmp_prepare/run_s2_s3_probes.pbs
```

The accepted run is PBS job 5650780.  NCU counter collection is not permitted on the site GPUs
(`ERR_NVGPUCTRPERM`), so achieved occupancy is unavailable; raw `ptxas` and `cuobjdump` reports
and an architecture upper bound are retained instead.

### S4: exact capability, negative control, and specialized closure

[`s4_supported_config.json`](s4_supported_config.json) freezes all 40 Registry-exact Noah-MP
options, five dimensions, WRF/land-use constraints, and unsupported column families.  The
generator emits a shadow Fortran predicate and exhaustive mutations.  The call-tree audit treats
runtime-false branches as reachable and therefore proves that the unmodified source is not yet a
device closure.

```bash
diagnostics/noahmp_prepare/run_s4_preflight.sh
```

The current preflight passes 79 Python truth-table cases and 51 compiled Fortran mutations.  From
`NoahmpMain`, the unmodified negative control finds 104 reachable procedures, 109 modules, 39
forbidden procedures, 39 forbidden module dependencies, and the optional profiler's
`system_clock` intrinsic.  Production dispatch is hard-coded off in the contract.

The standalone generator and host oracle complete S4b:

```bash
bash diagnostics/noahmp_standalone/run_s4_cpu.sh
bash diagnostics/noahmp_standalone/run_s4_parallel.sh
```

The `NoahmpMain` specialization reaches 56 procedures/61 modules; the extracted column plus
HRLDAS transfer closure reaches 73 procedures/79 modules.  Both have zero forbidden or unresolved
dependencies, and warm/mixed host outputs remain bitwise identical to upstream.

The standalone S4c gate specializes the ten HRLDAS transfers and regenerates exact ledgers and
the post-specialization closure:

```bash
bash diagnostics/noahmp_standalone/audit_s4c.sh
bash diagnostics/noahmp_standalone/run_s4c_cpu.sh
bash diagnostics/noahmp_standalone/run_s4c_parallel.sh
bash diagnostics/noahmp_standalone/run_s4c_replay_cpu.sh
bash diagnostics/noahmp_standalone/run_s4c_nvhpc_cpu.sh
```

## Durable results

The S0b/S2/S3/S4a snapshot is [`RESULTS_2026-08-19.md`](RESULTS_2026-08-19.md).  The current
standalone S4b/S4c, replay, ABI, inventory, compile-probe, timing, and risk record is
[`../noahmp_standalone/RESULTS_2026-08-20.md`](../noahmp_standalone/RESULTS_2026-08-20.md).
Raw PBS outputs are under ignored `results/` directories.  Generated contracts and truth tables
are under [`generated`](generated/).
