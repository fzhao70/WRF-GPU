R5 / G3 whole-model comparison harness for the three requested fixtures in
[the residency merge plan](../../../PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md).
Creating and checking this harness does not execute or pass G3. No job has been
submitted as part of its preparation.

**Two constraints that would invalidate the gate if broken:**

1. **Use the G2 RELINKED wrf.exe binaries.** They come from one frozen archive
   and differ in exactly three objects. Never substitute the full-build H/G
   wrf.exe binaries: their embedded tree paths also differ, confounding attribution
   to ABC23. The runner checks all three binary hashes before staging or launching.
2. **Run the pinned H ideal.exe exactly ONCE per fixture.** Copy that one
   `wrfinput_d01`, and `wrfbdy_d01` if produced, to both arms. ABC23 changes only
   radiation code that ideal.exe never executes. Per-arm ideal runs would confound
   every field comparison. The runner hashes both actual copies before either arm
   starts, requires equality with the shared original, and rechecks each arm's
   initial files immediately before its launch.

The binary pins used by `run_r5.pbs` are:

```text
H /glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/H/wrf.exe
  92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
G /glade/derecho/scratch/fzhao/tmp/rrtmg-g2-relink.oyk954qv/G/wrf.exe
  673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17
ideal /glade/derecho/scratch/fzhao/tmp/rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/main/ideal.exe
  c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41
```

Expected outcomes below are **predictions**, not measured results:

| Fixture | What it proves | Prediction and interpretation |
| --- | --- | --- |
| `null_rad_2x2` | Null control: `ra_lw_physics=0`, `ra_sw_physics=0`; the radiation driver returns at `module_radiation_driver.F:1069`, before ABC23 can execute. | Every matching wrfout SHA256 must be equal, with identical nonempty filename sets. Anything else is a **FAILURE of the null control**: the arms differ where ABC23 cannot run. |
| `combo_2x2` | Exercise configuration: Noah-MP and RRTMG residency both engaged; tests their coexistence on the combined base. | Arms **may differ** because ABC23 reorganizes computation. Preserve ABC23's incremental exactness criterion; report every difference exactly. Do not widen tolerances or call any nonzero difference a pass. Characterize, do not judge. |
| `noah_rrtmg_2x2` | Unified Noah (`sf_surface_physics=2`) plus RRTMG residency, with Noah-MP off; retains the physics configuration of the published ABC23 -1.520% measurement. | Same interpretation as `combo_2x2`: differences may occur and must be reported exactly, without a tolerance or pass label. This correctness run does not remeasure performance. |

All three supplied namelists use 2x2 MPI decompositions. The runner reads
`nproc_x` and `nproc_y` from each staged namelist and launches all model programs as:

```text
mpiexec -n <nproc_x*nproc_y> /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/gpu_bind_pbs.sh <exe>
```

**Always use `gpu_bind_pbs.sh`; never `gpu_bind.sh`.** The PBS binder respects the
allocation's GPU visibility; the other binder can silently make two jobs share
the same GPUs. The PBS file uses the probe's modules and environment, with
`NVCOMPILER_ACC_NOTIFY=0`, four V100 32 GB GPUs, and a two-hour walltime. It prints
the node and GPU UUID/name list and creates a unique `r5/results.<job>.*` directory.

`run_r5.py --help` describes the arguments. `--fixture-root` defaults to
`../fixtures` relative to the script, regardless of the working directory;
`--cases` defaults to the three table entries. `--out` must name a new JSON file
inside the authorized packet. Each fixture gets a unique scratch directory beside
that JSON, containing `ideal/`, `H/wrf/`, `G/wrf/`, and `comparisons/`.
All artifacts are retained; there is no cleanup, deletion, or replacement of
existing results. PBS temporary files also stay under its results directory.

Staging follows `probe/run_probe.py`: copy every regular file from `WRFROOT/run`,
following symlinks, except `*.exe` (case insensitive) and names starting with
`namelist.input`, `input_sounding`, `rsl.`, `wrfout`, `wrfinput`, or `wrfbdy`.
The fixture supplies the two control inputs. Both arms receive copies of that
one staged support/input set after ideal completes. If ideal fails or does not
produce `wrfinput_d01`, neither arm starts. A failed H run does not prevent G
from running. Model and comparison launches have the probe's 1800-second timeout.

The runner reuses the existing comparator unchanged. Its actual interface takes
**JSON manifests**, rather than netCDF paths, for `--reference` and `--candidate`.
Its `--output` argument must be a **new directory**, rather than a JSON file.
For each matching wrfout filename, the runner creates a separate numbered pair
directory and invokes exactly this command (absolute paths are recorded in JSON):

```bash
/glade/work/fzhao/conda-envs/export_data/bin/python \
  /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w7_gates/compare_model.py \
  --reference <fixture-scratch>/comparisons/<NNN>/H.json \
  --candidate <fixture-scratch>/comparisons/<NNN>/G.json \
  --output <fixture-scratch>/comparisons/<NNN>/comparison
```

Each manifest maps the fixture name to `arm`, `status`, `scratch`,
`initial_sha256`, and a one-file `outputs` mapping containing `path` and `sha256`.
The existing interpreter supplies netCDF4 and NumPy. The comparator additionally
requires its existing `G1_WRF_field_map.json` and
`../w6_oracle/matched_control_envelope.tsv` (169 fields selected for scenario
`all`, steps `300`); these are available and recorded by hash. Its exercise
report requires `Time`, `XLAND`, `SEAICE`, `HFX`, `LH`, and `TSK` in the history
files. Any missing input or comparator error is retained as a failure with its
launch log; no alternate netCDF comparison is substituted.

Read the results as follows:

- The top-level `--out` JSON records binary pins, fixture hashes, ranks, scratch
  paths, ideal launch result, and `cases.<case>.arms.H/G`. Each arm records `rc`,
  `success_complete_wrf`, `initial_sha256`, all initial/boundary hashes, and
  `wrfout_hashes`. `shared_initial_identical` proves the actual copies matched.
- `R5_RUN case=<case> H=<COMPLETE|FAILED> G=<COMPLETE|FAILED> wrfout_identical=<true|false>`
  reports model completion and byte equality. `COMPLETE` requires rc 0 and
  `SUCCESS COMPLETE WRF` in `rsl.error.0000`; it says nothing about exactness.
  `wrfout_identical` requires equal nonempty filename-to-SHA256 mappings.
  Missing filenames are listed explicitly.
- `cases.<case>.comparisons.<wrfout-name>` records the comparator's command, rc,
  log, `summary_json` path, and unmodified case result. Open that comparison's
  `summary.json`: `status=EXACT` requires byte-identical files, no structural or
  attribute issues, and no differing variable records. `DIFFERENT` must remain
  a difference even if its magnitude is small. Inspect `issues`,
  `differing_variables`, `differing_elements`, and each file's `byte_identical`.
- `all_variable_records.tsv` gives every variable/record and bit-difference
  count, absolute/relative maxima, nonfinite differences, and signed-zero
  differences. Magnitudes describe differences; they are not tolerances.
  `G1_excesses.tsv` and the `G1_*` summary fields refer to the comparator's
  existing Noah-MP oracle context and do not define ABC23 acceptance thresholds.
  `input_pins.json` records comparator/manifests/oracle hashes.
- `exercise.json` describes land/water/ice coverage and HFX/LH/TSK variation.
  With ACC notification disabled, its kernel-launch counts are not evidence
  that a device path was inactive. This report does not itself prove spatially
  varying radiation or both capability predicates; retain the R1/probe evidence
  when interpreting the combo exercise. The plan's 1x2 and night coverage remains
  outside these three requested fixtures.

The comparator exits zero even when it reports `DIFFERENT`, so its JSON status
must be read. The runner likewise characterizes differences in the two radiation
fixtures without assigning a gate pass/fail. Runner exit 1 denotes execution,
input, comparison-tool, missing-output, changed-pin, or null-control failure;
exit 0 means execution finished without those errors, **not that G3 passed**.
The null control also has an explicit `null_control_failed` flag. No tolerance
is supplied or widened, and no nonzero difference is labeled PASS.
