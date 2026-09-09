# Final integrated GPU performance campaign

Status: **BLOCKED -- configuration prepared, no performance jobs submitted**

This directory describes a bounded final-`G` integrated scaling subset requested on 2026-08-19. It
does not make a plan-level GO, component, mixed-physics, snow, or general-performance claim. It replaces,
for this campaign only, the obsolete broad matrix in `diagnostics/gpu_validation/`. It does not
modify that earlier harness and does not treat any of its component fixtures, `H` arms, or old
executables as evidence.

## Scope

Only the final, fully integrated GPU (`G`) executable is measured. Every run uses the same physics
recipe:

- WSM6 microphysics (`mp_physics=6`)
- RRTMG longwave and shortwave (`ra_lw_physics=4`, `ra_sw_physics=4`)
- Unified Noah (`sf_surface_physics=2`) with four soil layers
- MM5 similarity (`sf_sfclay_physics=1`) and surface fluxes (`isfflx=1`)
- no PBL or cumulus parameterization
- `icloud=1`, `cldovrlp=2`, `rrtmg_irng=0`, `idcor=0`, `use_mp_re=1`, and
  `do_radar_ref=1`
- fixed one-second timestep, `radt=1` minute, daylight start, and 600 steps (ten simulated minutes)

There are no component fixtures, host-forced arms, intermediate ports, profiled runs, or alternate
physics options in this campaign.

## Matrix and reuse

| Configuration ID | Series membership | Grid | GPUs | WRF layout |
|---|---|---:|---:|---:|
| `s400_g1` | strong | `400 x 400 x 100` | 1 | `1 x 1` |
| `s400_g2` | strong | `400 x 400 x 100` | 2 | `2 x 1` |
| `s400_g4_shared` | strong and weak | `400 x 400 x 100` | 4 | `2 x 2` |
| `s400_g8` | strong | `400 x 400 x 100` | 8 | `4 x 2` |
| `w200x200_g1` | weak | `200 x 200 x 100` | 1 | `1 x 1` |
| `w400x200_g2` | weak | `400 x 200 x 100` | 2 | `2 x 1` |
| `w800x400_g8` | weak | `800 x 400 x 100` | 8 | `4 x 2` |
| `l600_g4` | large-production | `600 x 600 x 100` | 4 | `2 x 2` |
| `l600_g8` | large-production | `600 x 600 x 100` | 8 | `4 x 2` |

The `400 x 400 / 4-GPU / 2 x 2` measurement is one configuration and is reused in both the strong-
and weak-scaling summaries. Thus the campaign has nine distinct configurations, not ten. Three
clean repeats per configuration produce 27 timed run records.

## Admission gate

No PBS script may be rendered or submitted until all fields under `admission` in
`campaign.json` are resolved and independently checked. In particular:

1. The packet must have exact status `CORRECTNESS_PASS` and scope
   `single final integrated nominal case`; its `gpu_executable_sha256` must equal the immutable
   accepted executable SHA-256 used here.
2. The accepted final `G` executable, its source/build manifest, and the correctness packet must be
   immutable files, never mutable `main/wrf.exe` or `run/wrf.exe` paths.
3. Each of the five distinct shapes has its own accepted input manifest, and every WRF table must
   have an accepted manifest. Every configuration names exactly one manifest ID whose dimensions,
   namelist layout, raw/seed lineage, accepted `ideal.exe` build, seeder, and validator are pinned.
   Cross-shape input reuse is forbidden. The four
   strong-scaling points must use the identical `400 x 400` input bytes; the two `600 x 600` points
   must use the identical `600 x 600` input bytes.
4. NetCDF dimensions and the complete physics namelist must be checked before launch. Physics
   activity must be established from the run itself.
5. The selected GPU architecture must match the accepted build. Memory fit must be established for
   every point, including `400 x 400` on one GPU and `800 x 400` on eight GPUs.
6. The PBS account and queue must be explicitly accepted.
7. The physical results root and its marker, a create-only campaign-ID manifest, freeze/snapshot
   manifests, GPU `BUILD_COMPLETE`, integrated artifact report, and executable checksum manifest
   must all be immutable path/hash pairs before any renderer runs.

The currently visible `main/wrf.exe` is not eligible: it is mutable, its SHA-256 is
`c04206879c12230b8fc14d184eae7711501ca27b6c29a2db7fe9f4f78a71047b`, and it contains
`WRF_NOAHMP_PROFILE`/`NOAHMP_PROFILE_*` strings. No currently found input has been admitted for the
integrated WSM6 + RRTMG + Unified-Noah configuration.

## Clean-run and evidence contract

- One MPI rank is bound to one unique physical GPU; `OMP_NUM_THREADS=1`.
- The proposed target is Casper V100 32-GB nodes with exclusive-node placement. This remains gated
  on the architecture recorded by the accepted build.
- `NV_ACC_TIME`, `NVCOMPILER_ACC_NOTIFY`, `NSYS_PROFILING_SESSION_ID`, profiler wrappers,
  `CUDA_LAUNCH_BLOCKING`, and diagnostic timing modes are forbidden.
- Each repeat is a separate PBS allocation and a fresh process. Repeat directories are never
  reused.
- The job checks the accepted executable, input, namelist, table, binding-wrapper, and correctness-
  packet hashes before launch and again records the staged hashes.
- Every rank's RSL output is retained, but WRF's monitor `Timing for main` record is a rank-0 metric;
  no per-rank timing or rank-imbalance claim is made. Rank 0 must have exactly 600 sequential
  one-second timestamps. The primary value is the sum over exact steps 4 through 599 (with the mean
  secondary), excluding the generic first-three-step warmup and final history-I/O step. Because this
  is full-step timing with pinned `radt=1`, it automatically includes every RRTMG invocation in
  those scored steps; no radiation-call ordinal is identified or filtered. The campaign reports the
  median of three repeat sums while retaining all three values.
- Retain the submitted and resolved scripts, PBS job ID, module/environment capture, rank/host/local-
  rank/GPU UUID map, GPU telemetry, namelist, raw stdout/stderr, every rank's RSL files, final model
  output, completion marker, and SHA-256 manifest.
- A run is rejected if it lacks `SUCCESS COMPLETE WRF`, has non-finite state, inactive required
  physics, duplicate GPU UUIDs, a forbidden environment variable, missing ranks/steps, hash drift,
  or an existing result path.

Future result directories belong under `results/<campaign-id>/runs/<configuration-id>/` and must
be created with exclusive `mkdir` semantics. A repeat directory should include both the repeat
number and PBS job ID. Nothing in this prepared directory authorizes deletion or overwrite.

## Provisional resources

The PBS server is `casper-pbs`. Jobs are submitted to the enabled routing queue `casper` and are
expected to run in the enabled execution queue `nvgpu`; both names must be captured because they
have different meanings. The select requests below use exclusive placement on four-GPU V100
nodes. Walltimes are deliberately provisional and configuration-specific; they must be calibrated
from the accepted correctness run and memory/performance preflight before any script is rendered.
In particular, an old non-admissible 400-grid estimate indicates that one hour is unsafe for
`s400_g1`, so that point starts at two hours.

| Configuration | PBS select proposal | Repeats | Walltime/repeat | Exclusive node-hours | Active GPU-hours |
|---|---|---:|---:|---:|---:|
| `s400_g1` | `1:ncpus=4:mpiprocs=1:ngpus=1:mem=200GB:gpu_type=v100_32gb` | 3 | `02:00:00` | 6 | 6 |
| `s400_g2` | `1:ncpus=8:mpiprocs=2:ngpus=2:mem=200GB:gpu_type=v100_32gb` | 3 | `01:30:00` | 4.5 | 9 |
| `s400_g4_shared` | `1:ncpus=16:mpiprocs=4:ngpus=4:mem=200GB:gpu_type=v100_32gb` | 3 | `01:00:00` | 3 | 12 |
| `s400_g8` | `2:ncpus=16:mpiprocs=4:ngpus=4:mem=200GB:gpu_type=v100_32gb` | 3 | `01:00:00` | 6 | 24 |
| `w200x200_g1` | `1:ncpus=4:mpiprocs=1:ngpus=1:mem=200GB:gpu_type=v100_32gb` | 3 | `01:00:00` | 3 | 3 |
| `w400x200_g2` | `1:ncpus=8:mpiprocs=2:ngpus=2:mem=200GB:gpu_type=v100_32gb` | 3 | `01:00:00` | 3 | 6 |
| `w800x400_g8` | `2:ncpus=16:mpiprocs=4:ngpus=4:mem=200GB:gpu_type=v100_32gb` | 3 | `01:00:00` | 6 | 24 |
| `l600_g4` | `1:ncpus=16:mpiprocs=4:ngpus=4:mem=200GB:gpu_type=v100_32gb` | 3 | `01:30:00` | 4.5 | 18 |
| `l600_g8` | `2:ncpus=16:mpiprocs=4:ngpus=4:mem=200GB:gpu_type=v100_32gb` | 3 | `01:00:00` | 6 | 24 |
| **Total** | | **27** | | **42** | **126** |

Exclusive placement physically reserves 168 GPU-hours on four-GPU nodes. For every eight-GPU
point PBS must allocate two exclusive nodes with four MPI ranks and four GPUs per node. Launch is
frozen as `mpiexec -n 8 --map-by ppr:4:node` followed by the accepted local-rank-to-GPU binding
wrapper. Preflight must prove eight globally unique `(rank, host, GPU UUID)` rows and eight distinct
physical GPU UUIDs; comparing node-local index labels is not sufficient.
