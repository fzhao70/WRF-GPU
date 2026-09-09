# Review-only harness for narrowed final-G integrated scaling

Status: **PREPARED / BLOCKED / NOT RENDERED / NOT SUBMITTED**

## Current binary disposition and v11 prerequisite

**REJECT: no performance render or submission is admissible from the frozen v9/v10 build.** The
terminal v10 CPU allocation `5657659.casper-pbs` exited 2 before producing `ideal.exe` or `wrf.exe`:
the read-only staged `tools/gen_comms.c` (mode `0444`, 507-byte placeholder) could not receive the
generated RSL source that the WRF make rules append. No GPU build or retry was run.

That operational failure is not the only blocker. The v9/v10 build launcher uses
`#!/usr/bin/env bash`; inherited `PATH` selects Bash and `BASH_ENV` can execute before the script's
own checks or environment capture. Compiler-wrapper records retain argv and output hashes but no
preprocessed-input hash. A pre-start hook can therefore unset itself and replace an allowed
generated `.f90` input without changing frozen `.F` bytes or any retained claim. This evidence
cannot prove frozen-source derivation retroactively, so an accepted render lock must not be created
for v9/v10.

A future v11 build prerequisite must provide all of the following before this performance harness
can be re-audited:

- an absolute, trusted shell entered through a clean `env -i` launcher before any user startup hook,
  with exact environment and tool/config closure captured before work begins;
- a read-only accepted source snapshot copied into a separately controlled writable build worktree,
  with an exact policy for generated mutable paths (including `tools/gen_comms.c`) that never
  weakens immutable-source verification;
- per-invocation hashes of every physical/preprocessed compiler input, compiler implementation,
  argv, environment, and output, plus exact archive/link input and ordered library-search replay;
- a complete recursive MPI installation/plugin/config manifest, launcher shared-library closure,
  disabled or pinned user/system MCA parameter files, and a clean non-writable runtime `HOME`;
- successful CPU and GPU `BUILD_COMPLETE` packets and the existing full correctness/PREPASS chain,
  all from that same v11 freeze.

Until those bytes exist, passing unit tests mean only that known rejection and adversarial paths
fail closed; they do not authorize a benchmark.

This additive harness implements only the bounded final-`G` experiment in `campaign.json`. It is
not a general WRF benchmark, a component benchmark, or a correctness campaign. No file in this
directory authorizes a build, input generation, PBS submission, result reuse, or deletion.

## Exact allocation set

The renderer accepts exactly nine unique configurations and three fresh PBS allocations for each:

| Series | Grid | GPUs | Layout | Unique configuration |
|---|---:|---:|---:|---|
| strong | `400 x 400 x 100` | 1 | `1 x 1` | `s400_g1` |
| strong | `400 x 400 x 100` | 2 | `2 x 1` | `s400_g2` |
| strong + weak | `400 x 400 x 100` | 4 | `2 x 2` | `s400_g4_shared` |
| strong | `400 x 400 x 100` | 8 | `4 x 2` | `s400_g8` |
| weak | `200 x 200 x 100` | 1 | `1 x 1` | `w200x200_g1` |
| weak | `400 x 200 x 100` | 2 | `2 x 1` | `w400x200_g2` |
| weak | `800 x 400 x 100` | 8 | `4 x 2` | `w800x400_g8` |
| large-production | `600 x 600 x 100` | 4 | `2 x 2` | `l600_g4` |
| large-production | `600 x 600 x 100` | 8 | `4 x 2` | `l600_g8` |

The shared 400-grid/four-GPU allocation set is measured once and referenced by both summaries.
There are 27 job scripts, not 30.

Every point is fixed at 600 one-second steps beginning at hour 12, with WSM6, RRTMG LW/SW 4/4,
`radt=1`, MM5 similarity surface layer 1, unified Noah 2 with four soil layers, and final ten-minute
history output. Adaptive stepping and all profiler/notification/component-timer modes are refused.

## Admission and lineage

Do not edit or replace the retained blocked `campaign.json`. Independent review must create a new
accepted campaign JSON at a new path and a new accepted render lock from `render_lock.template.json`.
The accepted campaign must resolve every admission path/hash pair and name exactly:

- a `CORRECTNESS_PASS` packet scoped to `single final integrated nominal case`;
- the identical immutable final-`G` executable named by that packet;
- the accepted source/build, freeze, snapshot, GPU `BUILD_COMPLETE`, GPU artifact-report, and GPU
  executables manifests;
- the identical accepted numerical-policy hash carried by the correctness packet;
- five separately validated shape inputs and their raw/seed/accepted-`ideal.exe`/validator lineage;
- one exact namelist for every layout that uses a shape, while reusing identical input bytes within
  the 400-grid and 600-grid series;
- one immutable runtime-table manifest, physical result root and marker, and campaign-ID manifest.

The accepted render lock separately pins the campaign, numerical policy, local-rank GPU binder,
template, renderer, shared contract library, one physical Python executable with `netCDF4`/NumPy,
an exact isolated-Python environment manifest (package, extension, and loaded shared-library
paths/hashes), one exact CUDA binary inspector, absolute/hash-pinned PBS `qstat`, MPI launcher,
`nvidia-smi`, `/usr/bin/ldd`, every absolute system utility used by the job, run validator,
aggregator, accepted module labels, an explicitly reconstructed exact runtime environment, NVIDIA
driver, and complete executable shared-library closure. Modulefiles are not evaluated by the PBS
script. Its status
must be exact
`INDEPENDENT_REVIEW_ACCEPTED`. All configurations inherit this single lock, so mixed executable,
freeze, build, source, policy, validator, or NetCDF-runtime lineage is impossible.

The validator does not accept lineage merely because a report contains a claimed hash. The policy
must be schema 2 with exact `ACCEPTED` status. The correctness packet must be schema 2 and bind the
physical final-G ELF, freeze and snapshot paths/hashes, exact 400x400x100/2x2/four-rank nominal
case, exact physics/duration, a directly checked input NetCDF, and a physical PREPASS evidence
SHA-256 manifest whose individual entries are all rehashed. The source/build lineage has format
`wrf-final-g-source-build-lineage-v1`, exact
`FINAL_G_LINEAGE_ACCEPTED` status and arm `G`, an exact path/hash map for every accepted artifact,
and physical source-inventory and GPU-build-log evidence. The admitted freeze must be the real
`integrated-correctness-private-freeze-v2`; all entries and the canonical aggregate in its
`integrated-frozen-filesystem-v2` snapshot are replayed against the physical tree. The key/value
`integrated-private-build-v2` GPU `BUILD_COMPLETE`, postbuild source-immutability proof, retained
build manifest, `integrated-build-artifact-proof-v2`, and two-entry executable checksum manifest
are parsed and cross-bound at their canonical freeze/build paths. Both linked ELF64 executables are
structurally inspected, forbidden custom profiling symbols are rejected, and the accepted CUDA
inspector must observe only `sm_70`. Every material `BUILD_COMPLETE` field is replayed against its
canonical control, one-time claim, validation, snapshot, configure, compiler/module, qstat, ldd,
log, script, and result bytes. The complete compiler-wrapper record directory is matched one-for-one
with every retained compiler command; exact source paths, live compiler implementations, object
hashes, static-archive members, direct link objects, runtime archives, dynamic NetCDF libraries,
and both executable outputs are recomputed rather than searched as text or accepted as booleans.
Those checks cannot manufacture the compiler-input and clean-launch evidence missing from v9/v10;
the current disposition above therefore overrides this otherwise-required admission replay.

An input-manifest JSON has format `wrf-final-g-performance-input-v1`, exact status
`INPUT_VALIDATION_PASS`, its three-element `shape`, all path/hash pairs listed in
`performance_contract.INPUT_FILE_PAIRS`, and a `namelists_by_layout` object. Each layout entry is
`{"layout":[x,y],"path":"...","sha256":"..."}`. The referenced schema-2 validation report must
itself have exact `INPUT_VALID`, the same shape, and bind both the immutable and raw input
SHA-256. The one CPU `ideal.exe` and its real `integrated-private-build-v2` BUILD_COMPLETE must be
shared by all five inputs and belong to the same freeze. The locked NetCDF Python is run with `-I`
and a minimal environment; its live interpreter, package extensions, and shared libraries must
equal the accepted environment manifest. It directly opens both files, checks exact
staggered/unstaggered and soil dimensions, a real daylight `Times` record, exact dimensions/dtypes
for core WRF state plus WSM6/Noah fields, all floating state for
masked/non-finite values, non-negative hydrometeors, and nonzero seeded hydrometeors. Five distinct
shape identities are required; configurations of one shape reuse the one exact immutable hash.

The table-manifest JSON has format `wrf-final-g-runtime-tables-v1` and a non-empty `files` array.
Each row is `{"source_path":"...","target_name":"basename","sha256":"..."}`. Targets are
unique basenames and may not replace `wrfinput_d01` or `namelist.input`.

## Rendered script-set acceptance

Rendering is only the first of two review gates. `rendered_jobs.json` has exact status
`RENDERED_AWAITING_SCRIPT_SET_ACCEPTANCE`; it fixes the ordered 27-job matrix, each script filename
and SHA-256, configuration/repeat, job name, select request, and allowlisted walltime. The renderer
does not authorize submission.

A separate reviewer must inspect those physical files and create a new immutable acceptance JSON
with format `wrf-final-g-rendered-script-set-acceptance-v1`, status
`RENDERED_SCRIPT_SET_ACCEPTED`, reviewer, real review date, accepted campaign and render-lock
hashes, the exact `rendered_jobs.json` path/hash, and the ordered projection of all 27
configuration/repeat/script/hash rows. Before any run directory is created, `script-preflight`
rehashes the acceptance, manifest, all 27 scripts, and the current PBS spool script. The runtime
also reruns the lock-pinned deterministic renderer and requires the accepted manifest and every
script byte to equal that replay; coordinated replacement of script, manifest, acceptance, and
caller-supplied hashes cannot authorize a different body. The runtime
must explicitly provide these four pins:

- `PERFORMANCE_SCRIPT_SET_ACCEPTANCE_PATH`
- `PERFORMANCE_SCRIPT_SET_ACCEPTANCE_SHA256`
- `PERFORMANCE_RENDERED_JOBS_MANIFEST_PATH`
- `PERFORMANCE_RENDERED_JOBS_MANIFEST_SHA256`

Missing, malformed, mutable, mismatched, injected, or unreviewed values refuse the job.

## PBS and run evidence

The accepted site identity is account `WYOM0247`, server `casper-pbs`, routing queue `casper`,
execution queue `nvgpu`, and V100 32-GB (`gpu_type=v100_32gb`). There is one MPI rank per GPU and
`OMP_NUM_THREADS=1`. Eight-GPU points request two exclusive nodes and launch exactly eight ranks
with `--map-by ppr:4:node`; the accepted binder maps each local rank to one scheduler-provided GPU.

Before WRF starts, the job retains and parses exact `qstat -f` account, server, running state,
execution queue, select, place, walltime, exact server-qualified job identity, job name, and
allocated host/vnode evidence.
The allocated host set must equal the rank-map host set. It records global rank, host,
local rank, scheduler device token, and physical GPU UUID, then queries every mapped device for a
V100 model from the exact Casper allowlist, 32-GB memory, the exact lock-pinned shared driver, and a canonical physical
UUID. An eight-GPU preflight passes only with ranks 0..7,
two hosts, four local ranks per host, and eight distinct physical UUIDs. Node-local device indices
are never treated as globally unique GPU identities. The post-run telemetry must bind the same
rank/host/local-rank/UUID map.

Every repeat directory is a direct, non-symlink child of the admitted physical result root and has
the exact name `run-CONFIGURATION-repeat-REPEAT-job-ID.casper-pbs`. Every path component is checked
with `lstat`; external symlink targets and nested run layouts are refused. The directory is created
by an exclusive `mkdir` and never reused. The job retains both submitted/resolved copies of the
exact accepted script, the script-set acceptance and rendered manifest, exact qstat,
environment/modules, pinned-linker library closure, UUID map, before/after GPU
telemetry, scheduler streams, all RSL logs, staged input/namelist/tables, final WRF output, raw timing
records, validation report, raw SHA-256 manifest, and completion marker. It never removes or reuses
a directory.

Before the first MPI launch, preflight compares the accepted module-label evidence and every
non-scheduler environment variable exactly with the reviewed manifest, rehashes the full reviewed
system-tool and executable-library sets,
and requires pinned `/usr/bin/ldd` evidence for the exact executable to resolve to exactly that set.
It rejects all
PGI/NVHPC timing/notification, profiler, diagnostic, Python-import/control, injection, and preload
environment variables. The same evidence is parsed again after WRF. PBS provenance and the exact
raw qstat query selected by it are required. The run validator requires exact physical
`rsl.out.NNNN` and `rsl.error.NNNN` sets
for every rank, one `SUCCESS COMPLETE WRF` per rank, and no fatal/non-finite signature in any rank
or scheduler stream. It requires exactly 600 sequential rank-0 `Timing for main` timestamps aligned
to the staged-input/final-output NetCDF chronology. Its primary
score is the rank-0 sum of full-step elapsed seconds for steps 4 through 599 inclusive (596 values).
Steps 1--3 are generic startup warmup; step 600 contains final history I/O. With `radt=1`, radiation
work inside scored full steps remains included. No radiation-call ordinal is inferred, labeled, or
filtered. The end-to-end application timer cannot be shorter than the complete 600-step rank-zero
sum. Required core WRF, WSM6, RRTMG, surface-layer, and Noah variables must have exact WRF
dimensions/dtypes; activity, hydrometeor non-negativity, masked values, and finite final state are
checked from the staged input and final NetCDF output in the isolated pinned environment.

The aggregator requires exactly 27 direct run children, three repeats per configuration, and 27
unique PBS job IDs. Each job validates the exact sorted direct-file raw manifest before it may
create `COMPLETE`, and that marker binds both the validation-report and raw-manifest hashes. The
aggregator replays the current campaign/lock/admission/input/script-set gates and the
entire run validator for every allocation, reopens NetCDF evidence, rehashes every raw artifact,
and requires the retained validation JSON to equal the recomputed report byte-for-field. A mutable
`RUN_VALIDATION_PASS` or `COMPLETE` claim cannot substitute for raw evidence. It reports the median
of the three independently recomputed sums while retaining every raw value. Throughput fields are
explicitly labeled configured horizontal-point steps (the preserved `shape_x * shape_y * 596`
formula), not mass-grid cell counts. Its label is always
`NARROWED_FINAL_G_INTEGRATED_SCALING`, and it refuses component,
per-rank-timing, or general-performance claims.

## Independent review commands

Contract tests do not build, generate production inputs, retain rendered scripts, or submit jobs.
The complete-fixture test renders only synthetic files inside an automatically removed temporary
directory so it can verify the exact 27-script hashes and adversarial script-set acceptance. The
suite also attacks coordinated self-acceptance, Python import injection, PGI instrumentation,
numeric qstat identity, malformed UUIDs, duplicate same-line namelist assignments, fake ELF files,
module drift, dirty MPI/UCX/library environments, incomplete linker closure, pre-completion raw-file
injection, and valid-NetCDF-but-scalar or float64 fake WRF fields:

```bash
PYTHONDONTWRITEBYTECODE=1 python -m unittest discover \
  -s diagnostics/integrated_performance_20260819 -p 'test_*.py'
```

The unresolved retained files must fail the admission check:

```bash
PYTHONDONTWRITEBYTECODE=1 python diagnostics/integrated_performance_20260819/validate_performance_run.py \
  campaign --campaign diagnostics/integrated_performance_20260819/campaign.json \
  --render-lock diagnostics/integrated_performance_20260819/render_lock.template.json
```

Only after two new independently accepted files exist may a reviewer render into a new directory:

```bash
PYTHONDONTWRITEBYTECODE=1 python diagnostics/integrated_performance_20260819/render_performance_jobs.py \
  --campaign /absolute/path/to/new.accepted.campaign.json \
  --render-lock /absolute/path/to/new.accepted.render-lock.json \
  --output-dir /absolute/path/to/new-render-directory
```

Rendering creates files with exclusive creation and prints `RENDERED_NOT_SUBMITTED`. It never calls
`qsub`. Those scripts remain blocked until the separately hashed script-set acceptance above exists.
Submission remains a separate, explicitly authorized human action outside this harness.
