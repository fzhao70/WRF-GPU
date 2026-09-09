# WRF GPU correctness/performance campaign harness

This directory implements the auditable campaign controlled by
`GPU_PERFORMANCE_CORRECTNESS_TEST_PLAN.md`.  It is infrastructure only: it does not claim that a
source freeze, build, correctness gate, benchmark, profile, or final audit has run.

The current WRF tree has concurrent edits.  Do **not** allocate/freeze a campaign until they are
settled.  The allocator and freezer require both an explicit `--source-settled YES` assertion and
the exact content-sensitive status token.  The harness never submits PBS work; it only renders a
script after provenance gates pass.

## Safety and evidence model

- Every write uses an exclusive new file or a collision-checked
  `results/<jobid>_<snapshot>/` directory.  Existing results are never reused or cleaned.
- Paths in records are campaign-relative, reject `..`, and reject symlinks escaping their
  declared root.
- The status token includes `HEAD`, the tracked binary diff, complete status names, and hashes of
  in-scope untracked source/fixture/harness files.  Freeze hashes before and after archiving and
  remains `INCOMPLETE` if any byte moves.
- `P`, `H`, and `G`, normal and strict, are separate accepted identities.  Strict manifests must
  explicitly record FMA disabled and flush-to-zero disabled.  All H/G variants must name the same
  candidate source manifest.
- Correctness PBS scripts may use a frozen provisional build manifest.  Clean performance,
  cadence, weak-scaling, and profiling scripts require a signed-off accepted executable manifest
  linked to passed correctness packets.
- A final GO is derived, not trusted: the audit regenerates the full matrix, rehashes artifacts,
  replays endpoint comparisons and timing aggregation, checks every expected comparison, and
  reproduces the performance summary.

There are no cleanup commands in this harness.  A partial result stays visible and cannot become
accepted evidence.

## Safe local workflow

These commands are read-only or write only a caller-chosen new output:

```bash
python diagnostics/gpu_validation/gpuval.py spec-check
python diagnostics/gpu_validation/gpuval.py matrix --kind all --output /tmp/expected-runs.jsonl
python diagnostics/gpu_validation/gpuval.py project-radt \
  --ordinary-seconds 0.1 --tail-seconds 0.4 --call-excess-seconds 2.0 --radt 10
python diagnostics/gpu_validation/gpuval.py deletion-check --repo "$PWD"
```

After concurrent work is settled, obtain and preserve the token printed by:

```bash
python diagnostics/gpu_validation/gpuval.py status-token --repo "$PWD"
```

Then allocate and freeze exactly that state (replace the example IDs/token):

```bash
python diagnostics/gpu_validation/gpuval.py init --repo "$PWD" \
  --job-id reservation123 --snapshot-id candidate01 \
  --expected-status-token SHA256_TOKEN --source-settled YES
python diagnostics/gpu_validation/gpuval.py freeze --repo "$PWD" \
  --campaign diagnostics/gpu_validation/results/reservation123_candidate01 \
  --expected-status-token SHA256_TOKEN --source-settled YES
```

Any state change between these commands refuses the freeze; allocate a different result directory
rather than retrying into the partial one.

Other commands:

- `validate --kind timing|run|comparison|build|expected`: dependency-free record validation.
- `compare-json`: field-wise exact/nonexact comparison using a policy frozen before acceptance;
  reports changed fraction, max absolute/ULP and locations, RMSE, bias, p99, and p99.9.
- `aggregate`: offline per-rank raw/scored aggregation with complete rank/step and exact `radt`
  cadence checks.
- `hash-manifest` / `verify-manifest`: relative file inventory and replay.
- `render-job`: produces but does not submit a PBS script.  Correctness uses a provisional build
  manifest; later phases require `manifest/accepted-executables.json`.
- `audit`: independently regenerates the expected matrix and GO/NO-GO verdict from the ledger.

All output arguments are create-only.  Reusing one produces `GPUVAL REFUSAL`.

## Frozen run matrix

`campaign_spec.json` encodes the complete mandatory 100/200/400/600 square grid matrix, 1/2/4/8
GPUs, primary and required transposed layouts, a frozen selected 4-GPU orientation, weak scaling,
Noah and RRTMG fixtures, the established 14 RRTMG overlap/RNG/decorrelation cases, ABBA order,
forced-call points, and actual `radt` anchors.  The spec and controlling plan have separately pinned
SHA-256 identities.  The 800 grid remains an optional extension and is admitted only by structured
FIT evidence.  A clean structured NO_FIT record may remove conditional 600 points without hiding
the memory limit.

The `radt` stream is exact and fail-closed: a `rank_step` record is required for every rank and
every step (12, 480, 1201, or 3601); call indices/classes and scored windows are recomputed.  Calls
1–2 and Noah steps 1–3 cannot enter steady scores.

## Records and scoring

Schemas live under `schemas/`.  Python validators enforce cross-field rules JSON Schema cannot,
including `npx*npy==ngpu`, all-rank unique GPU UUIDs, P/H/G execution paths, clean instrumentation,
phase closure/residual consistency, exact repeat and P-H gates, and relative-path containment.

Endpoint JSON carries the run/snapshot/executable identity, the hashed source output, and the
hashed extractor.  A comparison must use exactly the endpoint declared by each run.  Integer,
masked/null, declared Noah soil-state, repeat, P-H, and strict supported RRTMG exactness cannot be
weakened by a permissive policy.  Non-finite JSON or ceilings are rejected.

Each timed run retains raw per-rank records, its reproducible aggregate, monitor-rank RSL, and a
rank-complete memory record. Audit rederives `Timing for main`, active columns, peak/steady memory,
H/G ratios and per-block ranges, independent repeat labels for rank-step and `Timing for main`,
strong curves for both metrics, weak efficiency from exact per-GPU throughput, and disjoint
calibration/validation cadence checks. Component timings are not inferred from macro-absent clean
runs; they require matched diagnostic evidence. Profiler records remain diagnostic and never
establish clean speed.

## Decisions that must be frozen

The plan intentionally leaves site/source-specific facts open: the exact P source, H forcing
mechanism, actual compiler flags, normal/strict variants, run lengths outside fixed cadence cases,
activity and placement thresholds, endpoint field set, and sign-off mechanism.  A ledger cannot GO
without a hashed `wrf-gpu-campaign-decisions-v1` containing every required decision.  The example
in `templates/` is deliberately `UNRESOLVED`; copying it unchanged must fail.

Source instrumentation in WRF Fortran is not installed by this infrastructure because those live
files are under concurrent work.  Before phase 0, the settled candidate must provide the timer
schema/records described here and pass macro-absent/runtime-off/summary/detail output and overhead
gates.  No performance or correctness evidence exists in this directory yet.

## Pre-execution hard gates

The harness deliberately does not guess source-specific adapters while another Codex window is
editing WRF. A final ledger must retain structured, hash-replayed phase/gate evidence; a generic
`PASS` file is rejected. In particular, execution is blocked until the settled tree supplies and
self-tests:

- a collector that parses PBS outputs, placement, environment, telemetry, RSL, memory, and timing
  records into the schemas without trusting claimed booleans;
- an independently replayable field extractor tied to raw WRF output, exact per-fixture
  dtype/domain/mask schemas, direct oracles, decomposition difference-of-differences, and long-run
  physical invariants;
- matched H/G macro-on diagnostic arms plus macro-absent/runtime-off/summary/detail output and
  overhead equivalence; component ratios may not be sourced from clean records;
- scheduler-bound, non-overlapping timestamps, a frozen extension/retry policy for unresolved
  repeats, and signed acceptance chronology before clean jobs;
- per-rank profile parsing for Nsight, ACC notify/time, UVM, and representative filtered NCU jobs;
  and
- provenance-ledgered projected claims. The standalone projection command labels output
  `NON_CLAIM_UNTIL_INDEPENDENT_ANCHOR_VALIDATION`.

These requirements appear as exact phase check names in the independent audit. Until their
source-specific evidence producers exist and pass, the campaign remains deliberately NO-GO.
