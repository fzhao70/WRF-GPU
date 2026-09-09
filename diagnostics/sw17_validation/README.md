# SW17 validation evidence (2026-08-12)

This directory validates the final step-17 RRTMG-SW driver-staging/scatter port against the
accepted fixed-LW16 + SW15 state. The live SW17 source is
`phys/module_ra_rrtmg_sw.F`, SHA-256
`bc31844cd8aacd375c6c456456e98f4a7f3c17ae4be13574b1e60cb54d8565c2`; the baseline backup is
`phys/module_ra_rrtmg_sw.F.pre-sw17`, SHA-256
`cf5630320659f0451438f39c3bc9d72059da5eb772b9b4c4f39e909e5d2d7889`.

## Arithmetic correction found during validation

The first SW17 K6 used a left-to-right 31-term ozone sum. That repeats the strict-arithmetic bug
found and fixed in LW16 K11: the old host `O3DATA` is vectorized into eight accumulation lanes,
combines them in a fixed horizontal tree, then appends terms 25:31 serially. `!$acc loop seq`
does not recreate that optimizer-selected host tree.

The final source spells out the same eight scalar lanes and horizontal tree, with ordinary
operators so normal host/device FMA policy is preserved. The already-validated 1,216,512-case K11
micro-harness applies directly to this identical ozone calculation: zero numerator and normalized
mismatches in both normal and no-FMA modes. In the full normal build, SW K6 uses 60 registers and
zero stack/local/shared memory (`normal_sw17_resources_5564440.log`).

## Static and compile acceptance

`audit_sw17.py` checks the final source structure and has six mutation tests proving that the
guards reject a lost kernel, a device `PRESENT`, the old `pdel` dependence, the wrong ozone tree,
a residual helper call, and an accidental LW-style unused-slot zero-fill.

Normal build job 5564440 passed:

- fixed LW16 and final SW17 source hashes pinned;
- Fortran warning suppression disabled;
- `WRF_CHEM=0` and `WRF_CMAQ` disabled;
- 36 LW driver kernels and 33 SW driver kernels;
- zero refused driver loops and no severe/fatal compiler diagnostics;
- normal `wrf.exe`: 73,014,168 bytes, SHA-256
  `effb9842b1b804a1837c915b3fcaf2dcd0f2bb069d4a87a8a22304cc40fdd368`.

The build contract is `normal_sw17_build_5564440.manifest` plus `.sha256`; compiler and resource
evidence are `normal_sw17_build_5564440.log` and `normal_sw17_resources_5564440.log`.

## Full normal gate

Job 5564446 exited 0. The accepted reference and SW17 test each produced exactly 92 formatted
rows. They are byte-identical at SHA-256
`954c312a9b6ba669779450f830d42d3773e816f593f26aa412add40f9cedd485`, and
`normal_sw17_rowdiff_build5564440_job5564446.txt` is empty. The harness's visible
`OVERALL: FAIL` is inherited from the accepted reference's known radiation FAIL rows; exact
92-row reproduction is the gate verdict.

## Direct strict identity

Build job 5564443 passed with the SW object compiled using host `-Mnofma` and device
`-gpu=...,nofma` in both arms. It produced checksum-bound SW15 and SW17 executables with the same
fixed LW16 and all other source/flags held constant; see `strict_sw_binaries_5564443.manifest`.

Run job 5564453 then generated one shared `wrfinput` per case and passed every exact comparison:

| case | fields | records | field-records | paired file SHA-256 |
|---|---:|---:|---:|---|
| `radshort` | 194 | 11 | 2,134 | `14ba3e00b04c07236a506c02c0ed69085fb888bcda86101d3a8616f6396c5d9e` |
| `radcloud` | 194 | 13 | 2,522 | `19abf2b8f761033500699c39884a9cc366a71998ffe34ddbff093b4ba251d485` |

Every numeric value at every record is identical, and each paired complete NetCDF file also
passes `cmp`. Logs and all four output files are retained under
`strict_verify_build5564443_job5564453/`. The explicit acceptance wording is therefore:

> **SW17 is bit-identical to SW15 with FMA contraction disabled on both host and device.**

## Same-node performance

Job 5564447 ran A/B/A/B on one four-V100-SXM2-32GB node, where A is fixed LW16 + SW15 and B is
fixed LW16 + final SW17. Each run completed 360 steps and six radiation calls; call 1 was
discarded, leaving ten steady calls per variant.

| variant | steady call mean | median | MAD | repeat floor | peak GPU |
|---|---:|---:|---:|---:|---:|
| A -- SW15 | 36.49434 s | 36.52038 s | 0.42325 s | 0.52149 s | 11,991 MiB |
| B -- SW17 | 33.32783 s | 33.52479 s | 0.20762 s | 0.16728 s | 12,119 MiB |

The within-job effect is **-3.16650 s/radiation call (-8.677%)**. The saving is about 6.1 times
the larger repeat floor. The two matched blocks save 3.51089 and 2.82212 s/call, so the result is
resolved despite the noisier first baseline arm.

Across all 360 main-loop timing records, the two-run mean falls from 411.96491 to 392.86087 s:
**-19.10404 s (-4.637%)** for this six-minute simulation. Ordinary-step means are A=0.52536 and
B=0.52309 s; that small difference is below the A arm's between-repeat floor and is reported as
no resolved ordinary-step change. Peak assigned-GPU telemetry is +128 MiB for SW17. Raw call,
ordinary-step, rank-log, and memory data are under `perf_build5564440_job5564447/`.

## Reproduction scripts

- `build_normal_sw17.pbs` -- isolated normal build and code-generation/resource evidence.
- `gate_normal_sw17.pbs` -- isolated six-case/92-row gate.
- `build_strict_sw15_sw17.pbs` -- paired host+device no-FMA executables.
- `run_strict_sw15_sw17.pbs` -- all numeric fields at every record plus literal-file identity.
- `perf_sw15_sw17_ab.pbs` -- interleaved same-node timing and memory telemetry.

All runtime harnesses use `phase0/gpu_bind_pbs.sh` and unique node-local run trees. Shared phase0
run directories and references are read-only.
