# WSM7 direct V100 oracle

## Status and acceptance boundary

This directory contains the retained v1 result and a submission-ready,
deliberately **unsubmitted** v2 direct oracle for the WSM7 candidate at
`/glade/derecho/scratch/fzhao/tmp/wrf_wsm7_dev_20260813/phys/module_mp_wsm7.F`.
It does not modify that candidate or the pristine WRF tree.

V1 job `5565453.casper-pbs` built all five arms and proved pristine-host versus
candidate-host and candidate-GPU versus candidate-GPU replay byte-identical.  It
then failed an obsolete blanket host/GPU equality gate.  The retained audit in
`V100_V1_RESULT_5565453.md` shows that all 162 values outside the old generic
tolerance are the same diagnostic `re_ice` branch switch between the exact
binary32 background `4.99e-6` and active minimum `10.01e-6`.  No prognostic,
schema, optional, physical, compile, or repeat gate failed.  Because the old
runner used `set -e`, v1 did not execute its already-built production and chunk
arms.

V2 preserves exact gates where exactness has a semantic basis and separates
cross-target arithmetic into per-field physical units.  Acceptance requires
every command in `run_v100_oracle_v2.pbs` to complete and its final
`result_manifest.txt` to say `status=PASS`.  V1's exit status is not GPU
acceptance, and a field-aware pass cannot replace source attribution, replay,
chunk/group, compile, launch, or exact-contract gates.

## Frozen source set

`SOURCE_MANIFEST.sha256` pins all production inputs:

| Role | Path | SHA-256 |
|---|---|---|
| pristine scheme | `phys/module_mp_wsm7.F` | `2124461e8fc75eba737cb8333a034a2f539b9588837966fa661d4c109d3d1dc6` |
| port candidate | `/glade/derecho/scratch/fzhao/tmp/wrf_wsm7_dev_20260813/phys/module_mp_wsm7.F` | `812184d6872e6f3e09653ccacf75c69dc65571b027c51b0340cfe601f33ec86c` |
| radar support | `phys/module_mp_radar.F` | `fa5e06a4d64bbc32089a1357bfa5c57e6c682e5b68c706842698c2b0f292e68e` |
| radius backgrounds | `share/module_model_constants.F` | `5b80377fecdc18a5f0ad38d3b6c15cfc86ad5d76701adbbbb08a08698d0f7062` |
| pristine vector intrinsics | `frame/libmassv.F` | `449be0d252beba8c5a42ade42fceb2e582239d1a36db79ef3ad902f0ed82ede1` |

The v2 PBS runner separately pins the driver, comparator, field-aware auditor,
negative-test mutator, stub, source manifest, and build script before copying
them.  `V2_MANIFEST.sha256` freezes those inputs plus the v2 runner and README.
The submitted spool file is resolved from `$0`, copied as
`frozen_harness/submitted_script.pbs`, hashed, and accompanied by `qstat -f`, the
full sorted environment, job identifiers, execution host, source copies, compile
commands, executable hashes, and a retained-artifact manifest.

## Candidate audit

The candidate is 3,163 lines versus 3,067 pristine lines; the semantic diff is
288 insertions and 192 deletions.  The port has these structural changes:

1. Module `SAVE` constants receive OpenACC device shadows at candidate lines
   72-85 and are published after `wsm7init` at lines 2053-2066.
2. The public three-dimensional wrapper resolves paired surface optionals and
   optional radar flags on the host at lines 142-149.  It flattens independent
   `(i,j)` columns, limits each allocation to about 1,000,000 column-level points,
   and packs/calls/unpacks at lines 150-251.
3. The pointwise effective-radius implementation at lines 269-304 is the scalar
   expansion of the pristine `effectRad_wsm7`; the strict CPU oracle checks every
   resulting radius bit.
4. The physics core uses explicit pointwise OpenACC loops.  The two vertically
   recurrent sedimentation solvers use one GPU thread per complete column at
   lines 2385 and 2655, preserving serial vertical order inside a column.
5. The legacy `VREC`, multiply, `VSQRT` sequence is expressed as
   `sqrt((1.0/den)*den0)` at lines 637-643.  The parentheses intentionally retain
   the original operation order; the strict host preflight confirms the
   transformation under the oracle flags.

No prognostic, hail, precipitation, `SR`, radius, or radar equation was otherwise
changed.  Flattened columns are independent: the core's `lat` argument is used
only to address optional surface output arrays, and the candidate supplies the
single packed row.  Scratch snow/graupel/hail arrays are always passed to the
core, but presence only controls accumulation output, not prognostic physics;
copy-back remains guarded by the original paired-presence semantics.

Two inherited interface/diagnostic facts are explicitly not port defects:

- Pristine WSM7 reads `do_radar_ref` inside a `PRESENT(diagflag)` block without
  first requiring `PRESENT(do_radar_ref)` (pristine lines 226-244).  The candidate
  fixes that optional contract at lines 145-148.  The common strict suite tests
  both flags present and both absent; it does not intentionally execute the
  pristine undefined case where only `diagflag` is present.
- `refl10cm_wsm7` accepts rain, snow, and graupel but no hail mixing ratio
  (candidate lines 2884-3056).  This is unchanged legacy WSM7 diagnostic behavior,
  not a reason to alter physics in this port.  `QHAIL` itself and `HAIL/HAILNCV`
  remain fully covered by the oracle.

WSM7 exposes no scheme error/status dummy arguments.  The stream records
`meta/scheme_error_arguments=0` and `call_returned=1` for every case rather than
inventing an interface the production routine does not have.  The production
radar implementation is compiled and used; the tiny `module_wrf_error` stub only
satisfies its framework import and keeps unexpected `wrf_debug` calls visible.

## Oracle coverage

The `small` stream contains nine deterministic calls:

| Case | Purpose |
|---|---|
| `warm_full_re` | warm rain/cloud, all surface outputs, effective radii |
| `cold_full_re_radar` | ice/snow/graupel/hail, all outputs, radii, full radar |
| `hail_full_multistep` | hail-rich state and two 120-second minor loops |
| `dry_none` | exact dry-zero and all optional surface outputs absent |
| `warm_none` | active warm physics with all optional surface outputs absent |
| `cold_snow_only` | only the snow/snowncv pair present |
| `cold_graupel_only` | only the graupel/graupelncv pair present |
| `hail_only` | only the hail/hailncv pair present |
| `cold_omit_diag` | both optional radar-control arguments omitted |

Every stream serializes final `TH`, vapor `Q`, `QC`, `QI`, `QR`, `QS`, `QG`, and
`QH`; before/final/incremental rain, snow, graupel, and hail accumulators; `SR`;
cloud/ice/snow effective radii; reflectivity; branch metadata; minor-loop count;
return status; and the error-interface count.  The comparator rejects malformed,
truncated, reordered, duplicate, non-finite, negative-water, inactive-branch,
bad-accumulator, bad-sentinel, bad-radius, and bad-radar streams.

The `chunk` case has `67*48*312 = 1,003,392` column-level points.  A whole call
therefore uses internal `njchunk=310` and crosses the candidate threshold.  The
driver independently repeats the same state as three calls over `j=1:104`,
`105:208`, and `209:312`, emitting bit-mismatch counters for every prognostic,
all four surface totals/increments, and `SR`.  All counters must be zero
independently in the host and GPU streams.  The GPU chunk stream is repeated
byte-for-byte; host/GPU continuous fields then pass the strict per-field
physical-unit audit while disabled diagnostics and initial/metadata contracts
remain byte-exact.

## Build and run matrix

`build_oracle.sh NEW_DIRECTORY` refuses an existing output path, verifies the
live hashes, copies exact sources, and builds five isolated executables with
NVFORTRAN 25.9:

| Arm | Source | Relevant numeric policy |
|---|---|---|
| `pristine_host_strict` | pristine | `-O2 -tp=skylake -Mnofma` |
| `port_host_strict` | candidate | `-O2 -tp=skylake -Mnofma` |
| `port_gpu_strict` | candidate | host strict plus `-acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,nofma` |
| `port_host_prod` | candidate | `-O2 -tp=skylake` |
| `port_gpu_prod` | candidate | normal host plus `-acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed` |

The v2 comparison matrix is:

- pristine strict host versus candidate strict host: byte-exact same-target
  source attribution under `nofma`;
- candidate strict and production host replays: byte-exact;
- candidate strict and production GPU replays: byte-exact;
- candidate strict GPU chunk versus its independent replay: byte-exact, with
  every internal whole-call/grouped-call mismatch counter equal to zero;
- strict small, production small, and strict chunk host/GPU pairs: complete
  physical/schema audit plus per-field absolute and scaled-relative limits;
- on every cross-target pair, metadata, before-fields, disabled radii, disabled
  radar, absent optional outputs, and all dry-case payloads: byte-exact.

The field-aware policy treats theta in K, prognostic water in kg kg-1, radii in
m, reflectivity in dBZ, and surface precipitation/`SR` in their emitted units.
Relative tests are disabled below field-specific floors, hydrometeor zero flips
have a separate absolute ceiling, and ULP distance is report-only.  The sole
discontinuous exception is `re_ice`: only exact `4.99e-6`/`10.01e-6` binary32
endpoint pairs are classified, and they may cover at most 15% of active radius
values.  Any non-endpoint radius drift uses the ordinary radius limits.  Three
mutated-stream negative tests prove these paths fail closed.

The pristine source contains no OpenACC port.  Consequently, compiling it with
`-acc` would still execute scheme physics on the host and would not be an honest
pristine-GPU control.  V2 uses exact pristine/candidate host attribution and
records this limitation explicitly; it does not label host execution as a
same-device baseline.

GPU compile acceptance is exactly 41 `Generating NVIDIA GPU code` messages per
candidate GPU arm, zero `Accelerator restriction`/`Scalar last value needed`
messages, no blanket `-w`, and no severe/fatal compiler diagnostics.  `cuobjdump`
must report zero nonzero static stack/local storage.  The strict PLM and PLM6
kernels are pinned at respectively 128 and 130 registers with zero stack, shared,
and local storage.  `NVCOMPILER_ACC_NOTIFY=1` supplies the independent runtime
proof that the strict executable actually launched device kernels.
V2 pins 395 launches at 37 distinct source locations for each small GPU arm and
requires explicit launches from the effective-radius, PLM, and PLM6 kernels.

## Preflight evidence and scheduler request

On 2026-08-13, a compile-only preflight of this exact build script passed all five
arms with NVFORTRAN 25.9: 41/41 GPU-code messages, zero refused loops, and the
128/130-register resource pins.  The final `-O2 -Mnofma` pristine and port host
small streams were byte-identical:

- 282 records and 121,905 serialized `REAL32` values;
- zero bit differences and zero physical-contract errors;
- identical stream SHA-256
  `a899572cdbb90c795a47432064bcd54511f5721d1b952d027fdff285b4d340e1`.

The strict candidate host chunk self-audit also passed all group-invariance and
physical checks: 55 records, 12,312,456 serialized floats, zero mismatches,
6.99 seconds elapsed, and about 543 MiB maximum resident memory on the latest
v2 preflight host.  The new field-aware auditor passed a self-comparison of that
49,255,909-byte stream.  All three mutated negative streams were rejected for
their intended reasons.  These CPU facts do not imply a V100 result.

The supplied PBS request is account `WYOM0247`, Casper, one V100-SXM2-32GB,
8 CPUs, 64 GB RAM, and a 30-minute ceiling.  Expected elapsed time is about
3-10 minutes, dominated by five isolated compilations, three chunk executions,
and the full-stream Python audits; the ceiling leaves substantial diagnostic
margin.  The runner refuses a non-V100 assignment, an NVFORTRAN version other
than 25.9, changed source/harness hashes, an existing result directory, or
missing scheduler provenance.

After review, an authorized operator can submit from the WRF root with:

```bash
qsub diagnostics/microphysics_1_4_6_24/wsm7_oracle/run_v100_oracle_v2.pbs
```

No v2 job was submitted while preparing this oracle.
