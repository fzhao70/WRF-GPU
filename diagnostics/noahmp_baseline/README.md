# Noah-MP `em_les` baseline and stage profiler

This directory is the first gate before any Noah-MP GPU port.  It provides a reproducible
`sf_surface_physics = 4` LES fixture, an opt-in CPU profiler, a parser, and PBS build/run jobs.
It does not add OpenACC directives to Noah-MP.  The 2026-08-19 smoke and target campaigns are
complete; see [`RESULTS_2026-08-19.md`](RESULTS_2026-08-19.md) for the measured result and
decision.

## What is timed

Every MPI rank emits one record per WRF timestep for each of these boundaries:

- surface driver: the `NoahmpWRFmain` call and the WRF postprocessing after it;
- WRF wrapper: scalar setup, 2-D/3-D input mapping, the Noah-MP driver, and output mapping;
- Noah-MP driver: accumulator reset, driver setup, and the complete column loop;
- sampled columns in `detail` mode: type initialization/input transfer, `NoahmpMain`, and
  output transfer;
- sampled `NoahmpMain` stages: atmospheric forcing, general initialization, balance
  initialization, phenology, irrigation, canopy interception, precipitation heat advection,
  energy, water, biochemistry, and balance checks.

Detail mode samples the first two eligible land columns on every rank.  Upstream declares one
local `type(noahmp_type)` per `NoahmpDriverMain` call, so its 160 allocatable components are
allocated on the first land column and then reused.  The sample-1 versus sample-2 input timing
is therefore an intentionally local estimate of first-column allocation cost versus steady
state.  It is not a claim that allocations occur on every column.

`summary` mode records only the surface/wrapper/driver boundaries and land/water/sea-ice
counts.  With no `WRF_NOAHMP_PROFILE` environment variable, the profiled binary executes no
clock reads or profile writes.

## Fixture

[`fixtures/em_les/namelist.input`](fixtures/em_les/namelist.input) pins:

- `sf_surface_physics = 4`, `isfflx = 1`, four soil layers, three snow layers, seven combined
  snow/soil layers, and two radiation bands;
- all 40 fields in the current `&noah_mp` default option tuple, including `opt_alb = 2`
  (no SNICAR), crop/irrigation/wetland/tile drainage off, and `soiltstep = 0`.  Inactive
  SNICAR options are still pinned so a Registry default change cannot silently alter the
  fixture contract;
- a warm, all-land USGS LES state.  `dyn_em/module_initialize_ideal.F` extends the existing
  scheme-2 fixture block to scheme 4 without changing the statements executed by schemes
  0, 1, or 2.

The run directory requires `VEGPARM.TBL`, `SOILPARM.TBL`, `GENPARM.TBL`, `LANDUSE.TBL`, and
`NoahmpTable.TBL`.  SNICAR NetCDF files are linked when available but are not used by this
fixture.

Both PBS jobs run `validate_fixture.py` before doing expensive work.  It requires the fixture's
`&noah_mp` key set and values to match `Registry/Registry.EM_COMMON` exactly and checks the
seven LES/Noah-MP physics pins.  Under PBS they resolve the source tree from
`PBS_O_WORKDIR`—the submitted script itself is copied into the PBS spool directory—while a
direct shell invocation resolves relative to the script.  The validator can also be run
directly:

```bash
python3 diagnostics/noahmp_baseline/validate_fixture.py
```

## Build and run

The build hook is enabled with the make environment variable `NOAHMP_PROFILE=1`; the runtime
mode uses the distinct variable `WRF_NOAHMP_PROFILE=summary|detail`.

```bash
qsub diagnostics/noahmp_baseline/build_noahmp_profile.pbs
```

The build job performs two clean `em_les` builds: a macro-off reference and a macro-on profile
build.  It verifies that timing tags are absent/present as appropriate and saves both binary
pairs and source hashes under `diagnostics/noahmp_baseline/results/`.  Because `phys/noahmp` is
a populated gitlink rather than a checkout, the job first verifies/applies
[`carrier/noahmp_profile.patch`](carrier/noahmp_profile.patch) against pinned hashes.

After the build, submit the run with `NOAHMP_BIN_DIR` pointing at the reported build output:

```bash
qsub diagnostics/noahmp_baseline/run_noahmp_baseline.pbs
```

Useful submission overrides are `NOAHMP_BIN_DIR`, `NOAHMP_NX` (default 100), `NOAHMP_NSTEP`
(20), `NOAHMP_NRANK` (4), `WRF_NOAHMP_PROFILE` (`detail`), `NOAHMP_GPU_BIND`, and
`NOAHMP_RUN_OUT`.  A target-resolution characterization should use `NOAHMP_NX=400` and enough
steps to discard warmup and observe drift; this changes both horizontal dimensions while the
fixture retains 100 vertical levels, matching the prior Noah protocol.

The run job executes three arms: macro-off reference, macro-on/runtime-off, and
macro-on/runtime-detail (or summary).  All three `wrfout` SHA-256 values must be exact.  This
separates compiled-in branch/argument overhead from clock/write overhead while preserving a
direct observation-invariance check.  Before accepting the profile, the parser also requires
every requested step and MPI rank, exactly one surface/wrapper/driver record at each pair,
and—in detail mode—both ordinary-land column/core samples with matching coordinates.  It then
creates:

- `parsed/events.tsv`: every raw rank/scope/metric record in long form;
- `parsed/steps.tsv`: one row per timestep, rank min/median/max and max/median imbalance for
  wall-clock boundaries, summed column counts, and medians of sampled-column stages;
- `parsed/summary.tsv`: median/min/max after the first three warmup steps;
- `parsed/wrf_variants.tsv` and `wrf_variants_summary.tsv`: reference/profile-off/profile-on
  WRF step times and ratios;
- binary, fixture, and model-output hashes.

The parser has no non-standard Python dependencies:

```bash
python3 diagnostics/noahmp_baseline/parse_noahmp_profile.py --self-test
```

After the smoke passes, the target job defaults to the prior Noah protocol: 400×400
horizontal cells, 100 vertical levels, 120 steps, four ranks/GPUs, three warmup steps, and two
balanced `A B B A` blocks for each of two contrasts.  The first contrast measures compiled-in
instrumentation overhead (`reference` versus `profile_off`); the second measures clock/write
overhead (`profile_off` versus `profile_on`).  Every detailed run must pass record coverage,
and every run must produce the same model-output hash.  The job also counts distinct PBS job
IDs on its node and aborts rather than timing under co-tenancy; `NOAHMP_ALLOW_SHARED=1` is an
explicit diagnostic-only override.

```bash
qsub -v NOAHMP_BIN_DIR=/path/from/build/job \
  diagnostics/noahmp_baseline/run_noahmp_target.pbs
```

The target job produces `run_medians.tsv`, `contrast_summary.tsv`, and
`profile_stage_summary.tsv`; `analyze_noahmp_target.py` creates these using only the Python
standard library.

## Measured result

PBS jobs 5648097 (dual build), 5648129 (100x100x100 smoke), and 5649134
(400x400x100 target) all exited zero.  The target ran 16 balanced arms on one unshared node;
every model-output digest was identical.  Its aggregate result was 90.85% Noah-MP call share,
83.74% of the WRF step in the column driver, +0.40% compiled-in profiler effect, and -0.09%
runtime profile effect.  Both profiler effects were below the repeat floor.  Full hashes,
stage numbers, validation scope, and the conditional go decision are recorded in
[`RESULTS_2026-08-19.md`](RESULTS_2026-08-19.md).

The subsequent full-source risk review is recorded in `PHASE_NOAHMP_PLAN.md` §4.1.  It ranks the
patch carrier and shadow capability predicate as the safest changes, the shared/fixed column
representation as the highest pre-kernel risk, and wrapper mapping/residency (C6b) as the
riskiest overall.  C6b remains conditional on a post-C6a residency trace.

## Interpretation gate

Do not start the GPU conversion from a single total.  First establish all of the following:

1. the unprofiled WRF step distribution on the existing project's "400-cubed" protocol
   (400×400 horizontal cells and 100 vertical levels);
2. the Noah-MP wrapper share of that step and the rank imbalance;
3. the split between mapping, driver setup, column work, and WRF postprocessing;
4. the sample-1/sample-2 initialization difference, which bounds the once-per-call allocation
   effect;
5. the internal energy/water/biochemistry distribution and its timestep stability;
6. exact reference/profile-off/profile-on model output.

Those measurements pass for the pinned fixture.  The subsequent isolated preparation is under
[`../noahmp_prepare`](../noahmp_prepare/): V100 job 5650780 selects managed `NoahmpIO`, a
separate fixed persistent-global GPU column, and a provisional one-thread-per-column
decomposition.  S0b job 5650779 passes two clean builds and exact scheme-0/1/2 initial files.
S4's shadow contract passes, but its negative control still finds 39 excluded routines in the
static closure; the host-run structurally specialized closure is the remaining semantic-port
blocker.  Fixed sizing and the GPU kernel remain conditional on that gate and on an S3b resource
recheck of the real pruned physics closure.
