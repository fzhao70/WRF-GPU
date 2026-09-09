# G3 decomposition and inactive-SW coverage

Authored 2026-09-08. **No new model result is measured. No job was submitted.**
This packet supplies the two deferred fixtures named by R8/G3. It does not rerun
R5's three accepted fixtures or author/submit the separate 400x400x100 trace job.
The user reports that trace job as PBS 5856526; its status was not queried.

| Fixture | Delta from combo_2x2 | Intended evidence and clause |
| --- | --- | --- |
| combo_1x2 | nproc_x: 2 -> 1; nproc_y remains 2 | Both arms on another decomposition, per phase plan R5 lines 267-270 and UNIVERSAL_PORT_GATE.md:188. Two MPI ranks, one tile per rank, with Noah-MP and residency active. |
| night | start_hour/end_hour: 12 -> 0; debug_level: 0 -> 100 | SW selected but solar calculation inactive, per plan R5:270 and G3 masked-off clause, UNIVERSAL_PORT_GATE.md:104-105. Four MPI ranks. Existing debug messages expose SW dispatch. |

Both retain 100x100x100, dt=1 s, duration=20 s, history every 20 s,
frames_per_outfile=1, WSM6, Noah-MP, ra_sw_physics=ra_lw_physics=4, radt=0.
Each fixture contains namelist.input and input_sounding, matching the parent shape,
plus PROVENANCE.md. The provenance files contain SHA256s, source citations, and the
actual unified diff against combo_2x2, including every changed key:
[combo_1x2 provenance](../fixtures/combo_1x2/PROVENANCE.md),
[night provenance](../fixtures/night/PROVENANCE.md).

The rank product is distinct from intra-rank tiles. frame/module_dm.F:154-168
requires MPI size=nproc_x*nproc_y. frame/module_tiles.F:363-365 uses the explicit
numtiles_x=numtiles_y=1, and assigns the resulting nonempty tile to grid%num_tiles
at 452-457. The residency num_tiles==1 guard is at
phys/module_radiation_driver.F:1197. The harness observes the actual layout and
tile count on every rank and requires the G-only residency functions; it does
not label the static prediction as a runtime predicate observation.

For night, the relevant coordinates are the ideal LES arrays XLAT=XLONG=0,
not its CEN_LAT/CEN_LON metadata. Allocation/source evidence is in the provenance.
The simulation clock sets GMT=0 (frame/module_domain.F:2439-2449); the Jan 1
midnight geometry in calc_coszen (phys/module_radiation_driver.F:3599-3610)
stays well below the horizon throughout 20 s. Source-formula predictions are
COSZEN approximately -0.92076, not measured values or tolerances.
phys/module_ra_rrtmg_sw.F:12692 rejects coszrs<=0, leaving nbatch=0; the guard
at 13535 skips the solar solver call at 13567. Empty SW staging kernels may
still launch (12797 onward); their presence does not imply solar work.

Runtime night evidence requires ALL of the following:

- Completion and parseable ACC notifications on all four ranks in each arm.
- At least 20 existing `CALL rrtmg_sw` debug messages per rank. debug_level=100
  admits the message at phys/module_radiation_driver.F:2600 immediately before
  its SW call at 2639. Both pinned binaries contain this existing message.
- No `rrtmg_sw` solver kernel in either arm on any rank; named SW McICA helper
  kernels are also rejected. The daytime combo_1x2 requires `rrtmg_sw` on every
  rank, providing a positive control for that discriminator.
- Live Noah-MP and LW kernels in both arms; radiation_driver, ozn_time_int, and
  ozn_p_int_resident in G on every rank, with these functions absent from H.
- Actual XLAT/XLONG uniformly zero and every SWDOWN/SWDNB/SWUPB value exactly
  zero at both saved records (9801 mass-grid elements per field per record).
  Final COSZEN must be negative everywhere and final GLW nonzero. Initial
  COSZEN may still be the zero initialization. All extrema/counts are retained.
- Exact H/G comparison of every output variable and record, including fields
  outside SW ownership. Fields may evolve from their initial state: this
  compares arms within a fixture, not midnight versus noon or final versus initial.

For combo_1x2, final COSZEN must be positive, SWDOWN nonzero everywhere, and GLW
nonzero and spatially varying, in addition to the all-rank kernel evidence.
Per-arm complete GPU function sets, launch counts by function and rank, and
G-only/H-only sets are saved. Empty-work rrtmg_swrad launches are reported normally.
The source evidence snapshots in source_pins.json are checked during preflight.

## Submission and resource choice

A human submits from this directory so PBS stdout also stays here:

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/g3_coverage
python3 run_g3_coverage.py --dry-run
qsub run_g3_coverage.pbs
```

No qsub or qstat was executed while preparing this packet. The PBS script uses
WYOM0247, casper, select=1:ncpus=4:mpiprocs=4:ngpus=4:mem=180GB:gpu_type=v100_32gb;
modules ncarenv/25.10, nvhpc/25.9, openmpi/5.0.8, netcdf/4.9.3;
NETCDF_classic=1, OMP_NUM_THREADS=1, unlimited stack, NVCOMPILER_ACC_NOTIFY=1.
TMPDIR is made private inside the per-job results directory AFTER module loads,
following r7/run_r7.pbs's account of the ncarenv TMPDIR overwrite failure.
Every ideal/WRF launch uses gpu_bind_pbs.sh, with -n 2 or -n 4 from the namelist.
The two fixtures and two arms run sequentially, each ideal invoked exactly once.

Walltime is 02:00:00, matching R5's allocation. Retained R5 summary.json reports
combo ideal=3.425 s, H=46.488 s, G=44.130 s (old measured launch durations only).
Two ranks increase work per rank, and night debug logging adds overhead; no new
runtime is predicted as a measurement. The two-hour request allows staging,
shared-filesystem delays, and exact comparison with substantial headroom over R5.
Timeouts are 900 s for each of six model launches, 300 s for each of two whole-case
comparisons, and 60 s per ncdump inspection (eight output files): a combined
launch-time allowance of 6480 s leaves 720 s for preflight/staging/checkpoints.
A timeout kills the launch process group and prevents a success terminal; queue
walltime termination without a terminal must be treated as partial.

The only model executables used are these preserved binaries, with mandatory pins:

```text
arms/binaries/wrf.exe.H  92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
arms/binaries/wrf.exe.G  673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17
arms/binaries/ideal.exe  c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41
```

The standard-library runner gates hashes before any staging, rechecks each binary
immediately before launch, and checks pins after the runs. --arm-h, --arm-g and
--ideal accept alternate paths with the SAME required hashes; none bypass the gate.
Preflight validates the two fixture hashes and all 85 R5-style runtime support files,
the PBS binder, comparator, interpreter, ncdump, source evidence, and oracle inputs.
The dry run invokes only the comparator's --help to check its installed dependencies;
it performs no model execution, GPU queries, PBS calls, output creation, or staging.
Execution additionally requires PBS_JOBID and a private TMPDIR under --results.

The runner uses Python's standard library. It calls the existing project comparator
under /glade/work/fzhao/conda-envs/export_data/bin/python, where that comparator's
existing netCDF4 and NumPy dependencies are installed. The existing sibling ncdump
reads record/geometry/flux diagnostics at -p 9,17; these checks are NOT an H/G
comparator. The only H/G comparison is the unchanged
WRFROOT/diagnostics/noahmp_port/w7_gates/compare_model.py, receiving H.json and G.json
manifests containing BOTH output files and an initially nonexistent output directory.
No variable filter or tolerance argument is passed. The comparator traverses every
variable and record, checks bits, structures and attributes, and requires file-byte
identity for EXACT. Its Noah-MP oracle envelope remains annotation only.

## Retained evidence and terminal interpretation

PBS creates g3_coverage/results.<job>.<unique>/, with tmp.<unique>/, append-only
checkpoints/, combo_1x2/ and night/. Each fixture contains ideal/, H/wrf/, G/wrf/,
and comparisons/{H.json,G.json,compare.log,comparison/}. Inputs/support files are
copied into the new directories without replacement. Both WRF arms receive the
same one-time ideal input/boundary bytes, verified before either launch and again
before each arm. The comparator sees the hashes of the actual copies.

Completion requires return code 0, SUCCESS COMPLETE WRF on EVERY expected rank,
exactly steps 01 through 20 on rank 0, the expected rank/tile logs, nonempty parsed
ACC traces, exactly the two expected output filenames and exactly their two Time
records. Both arms must meet these checks before the comparator is invoked.
A missing final record, even if missing in both arms, is PARTIAL and NOT_COMPARED.
There is no comparison from a partial pair. A completed other fixture may retain
its valid scoped comparison when the overall job is partial.

Read summary.json and the unchanged comparator's summary.json and
all_variable_records.tsv. differing_variables is the unique variable-name union
over both files; differing_elements is summed over all variable records. Structural,
attribute or byte-layout differences can yield DIFFERENT even with zero differing
elements. The runner checks the comparator's JSON status because its exit code can
be zero for DIFFERENT. Any difference, missing evidence, changed pin or partial run
causes runner exit 1; exit 0 requires COMPLETE_EXACT for this two-fixture scope.

Grep-able output literals:

```text
G3_COVERAGE_HASH_GATE=OK
G3_COVERAGE_STARTED status=PARTIAL comparison=NOT_COMPARED
G3_COVERAGE_FIXTURE case=... H=... G=... status=... comparison=... differing_variables=... differing_elements=... evidence=...
G3_COVERAGE_FUNCTIONS case=... G_only=[...] H_only=[...]
G3_COVERAGE_GPU case=... arm=... functions=[...]
G3_COVERAGE_TRACE case=... arm=... rank=... launches=... sw_dispatches=... tiles=... complete=...
G3_COVERAGE_FIELDS case=... arm=... records=...
G3_COVERAGE_NIGHT_SW_INACTIVE=PROVEN
G3_COVERAGE_SUMMARY=...
G3_COVERAGE_TERMINAL=COMPLETE_EXACT scope=combo_1x2,night
G3_COVERAGE_JOB_EXIT=0
```

These are literal formats, not results from a model run. Failure alternatives are
G3_COVERAGE_FAILED, PARTIAL, FAILED, UNPROVEN, NOT_COMPARED, UNAVAILABLE and nonzero
job exit. A missing final summary/terminal is partial even if an earlier fixture
printed EXACT. The checkpoints exist before the first launch and after each stage;
a killed job cannot inherit a prior job's success because results directories cannot
be reused. All scratch, traces and failed attempts remain; nothing is cleaned up.

## Acceptance output

Run from diagnostics/rrtmg_residency_merge. Exact commands are in
acceptance.commands.sh. Verbatim final output (acceptance.final.log):

```text
pbs_syntax_exit=0
py_compile_exit=0
dryrun_exit=0
combo1x2_exit=0
night_exit=0
21:BINDER = WRFROOT / 'diagnostics/noahmp_port/gpu_bind_pbs.sh'
bind_exit=0
16:# Create TMPDIR AFTER module loads: ncarenv/25.10 overwrites it to shared scratch.
19:export TMPDIR=$(mktemp -d "$G3_RESULTS/tmp.XXXXXX")
tmpdir_exit=0
```

## Hash-gate negative control

A new 81,652,496-byte copy was created at
`g3_coverage/hash_negative_control/wrf.exe.H.corrupt`; only byte 0 was XORed with
0x01. The original arms/binaries files were not changed. The corrupt copy is
retained, never executed. Copy preparation was equivalent to:

```python
from pathlib import Path
import shutil
p = Path('g3_coverage/hash_negative_control/wrf.exe.H.corrupt')
# For a fresh attempt use a NEW directory/name; never replace the retained copy.
assert not p.exists()
p.parent.mkdir()
shutil.copy2('arms/binaries/wrf.exe.H', p)
with p.open('r+b') as f:
    first = f.read(1)
    f.seek(0)
    f.write(bytes([first[0] ^ 1]))
```

The documented flag is --arm-h; it substitutes a path, never the required hash.
The following can be rerun read-only against the retained corrupt copy:

```bash
python3 g3_coverage/run_g3_coverage.py --dry-run --arm-h g3_coverage/hash_negative_control/wrf.exe.H.corrupt 2>&1
echo "hash_negative_exit=$?"
```

Verbatim final output (hash_negative_control.final.log):

```text
G3_COVERAGE_FAILED: HASH_MISMATCH label=arm_h path=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/g3_coverage/hash_negative_control/wrf.exe.H.corrupt
expected=92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
actual=d2e63897913b91f7507f8bdad8cc02c1ea1cad8ad8f5b9d75e9e2acdd4ef696c
hash_negative_exit=1
```

## Additional CPU-only checks

`python3 g3_coverage/test_g3_coverage.py` exercises retained R5 trace/CDL parsing
without rerunning R5 or its comparator, rejects missing/extra/wrong-time records,
ensures incomplete pairs never invoke comparison, rejects absent notifications,
and rejects synthetic SW launches, missing SW dispatch messages, nonzero SW fluxes
and positive night COSZEN. Test artifacts are kept under parser_checks.*.
One intermediate test run failed because a test assertion for the SW-launch mutant
was placed after resetting the mutant to the missing-dispatch case. That assertion
was moved to its matching case; the failure log parser_checks.final.log is retained.
The runner's rejection behavior did not fail that test. Final verbatim test output:

```text
test_missing_final_output_prevents_inspection (__main__.CoverageChecks.test_missing_final_output_prevents_inspection) ... ok
test_night_solver_and_flux_positive_controls (__main__.CoverageChecks.test_night_solver_and_flux_positive_controls) ... ok
test_notification_absence_is_not_inactivity (__main__.CoverageChecks.test_notification_absence_is_not_inactivity) ... ok
test_partial_pair_never_invokes_comparator (__main__.CoverageChecks.test_partial_pair_never_invokes_comparator) ... ok
test_retained_r5_diagnostics_and_record_rejections (__main__.CoverageChecks.test_retained_r5_diagnostics_and_record_rejections) ... ok
test_retained_r5_trace_parser (__main__.CoverageChecks.test_retained_r5_trace_parser) ... ok

----------------------------------------------------------------------
Ran 6 tests in 4.849s

OK
parser_checks_exit=0
```

## Remaining obligations and checked corrections

A human must submit the job and inspect its retained evidence. Only then can these
two coverage gaps be established as closed. The separate 400x400x100 exercise
confirmation (reported job 5856526) still needs its owner's result and review.
The existing R5 null_rad_2x2 null control and combo/noah exercise evidence remain
part of G3; this packet replaces none of them. An independent audit must recompute
and integrate the new evidence before a full G3 verdict or R8/R9 packet amendment.
G2 relink work and all other gate obligations remain with their owners.

No statement in the prompt was found false. Two easy source/document traps were
checked: the existing r5/README.md says NVCOMPILER_ACC_NOTIFY=0, but the actual
r5/run_r5.pbs sets 1, as the prompt correctly requires; and LES CEN_LAT/CEN_LON
metadata do not locate its solar-coordinate arrays. Night does not imply absence
of all SW-named GPU launches because empty driver staging can still launch.
No PBS status query, WRF compilation, model invocation, rebuild, git command, or edits
outside the three authorized new directories were performed. The fixture namelist
diffs and binary gates are static evidence, not a new whole-model measurement.
