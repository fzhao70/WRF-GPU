# R7 — timing completed; independent results record

Updated 2026-09-08. Job `5848763.casper-pbs` completed on `casper08`.
Read [R7_RESULTS.md](R7_RESULTS.md) for the independent reductions, both
estimands, the earlier `5848761` refusal, and the limits of the output-identity
result. `derive_r7_metrics.py` reads all 16 raw timing streams and 32 history
files. It adds the combo window sum omitted by the original terminal literal
and reports the radiation partition that the step median cannot resolve.
The job's `summary.json` and stdout remain unchanged.

The new headline window is steps 4–599 for both metrics. The original harness
used steps 4–600 for its step median; the results record retains that statistic
too, so R8 can compare like windows and cite two agreeing implementations.
`trace_confirm_400.pbs` / `trace_confirm_400.py` prepare a **61-step**, both-arm,
combo confirmation with `NVCOMPILER_ACC_NOTIFY=1`. They are **not submitted**;
`python3 r7/trace_confirm_400.py --dry-run` validates inputs without execution.
Launch-level exercise at 400x400x100 remains open until traced evidence exists.

The sections below are the **historical 2026-09-07 preparation record**.
Their prospective statements and "not measured" literals describe that date,
not the current status. The TMPDIR ordering text has been corrected to match
the wrapper used by the successful job; the old ordering caused job 5848761
to self-refuse.

Prepared 2026-09-07. The four requested offline commands passed; the three
mandatory negative controls refused. Their verbatim commands and outputs
are retained below. No PBS job was submitted, no model or ideal binary was
executed, and no compiler was invoked. Python's requested `py_compile` is
bytecode syntax validation. All new files are under this `r7/`; no existing
project file or `r6/` artifact was changed.

Read [R7_PROTOCOL.md](R7_PROTOCOL.md) as the prospective execution contract.
It gives the refusal conditions, arithmetic and interpretation rules with
implementation references. This README describes preparation and earlier
evidence; neither document supplies an R7 performance measurement.

## 1. Scope, inputs and the geometry decision

Rechecked read-only: branch `phase9-rrtmg-residency`, HEAD `4f4b4b1`.
The three preserved binaries rehash to the values recorded by **earlier R5**
at `../r5/R5_RESULTS.md:5`. That earlier job's output agreement is scoped to
100x100x100, 2x2, 20 s (`../r5/R5_RESULTS.md:84`); its 400-grid performance
and longer-integration items remain explicitly open (`:88`). R7 does not
round that evidence up to a 400-grid correctness pass.

| Binary used prospectively | SHA-256 recomputed offline |
| --- | --- |
| `../arms/binaries/wrf.exe.H` | `92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373` |
| `../arms/binaries/wrf.exe.G` | `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17` |
| `../arms/binaries/ideal.exe` | `c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41` |

Both arms already contain the Noah-MP GPU port. G adds ABC23. All three
digests are required even though ideal is executed only for the combo
initial condition. A path override never changes the required digest.

Every planned result uses **400x400x100, four V100 32GB GPUs, four ranks,
2x2 decomposition, 600 one-second steps, dx=dy=100 m, ztop=4000 m,
radt=1 minute, time_step_sound=6**. The two prospective estimands are:

| Prospective estimand and geometry | Planned report | Comparability |
| --- | --- | --- |
| `combo`, 400x400x100 / 600 steps / four GPUs, `sf_surface_physics=4` | Median of per-run step medians, H versus G, with ranges and repeat span | New incremental ABC23 measurement with Noah-MP active. No prior percentage expectation; does not measure the Noah-MP port's own gain. |
| `noah`, 400x400x100 / 600 steps / four GPUs, `sf_surface_physics=2` | Required step-median report **and** separately labeled median of per-run sums over steps 4–599 | Only the latter within-job relative change is comparable in configuration/statistic to the earlier published -1.520% at 400x400x100 / 600 steps / four GPUs. Neither report exists yet. |

The published **-1.520% at 400x400x100/four GPUs/600 steps** is a sum-based
quantity, not a step-median quantity. Read directly:
`/glade/derecho/scratch/fzhao/WRF-GPU/rrtmg_residency/RRTMG_RESIDENCY_RESULTS.md:10`
specifies sums of rank-zero steps 4–599; `:63` records the earlier result;
`ABC23_CHANGES_AND_MERGE_READINESS.md:58` records the earlier medians
611.491200 s and 602.196220 s **at that same 400x400x100/four-GPU geometry**.
They must not be compared to new absolute medians across PBS jobs. R7's
required median largely ignores infrequent radiation-containing steps, so
it alone cannot answer the sum-based transfer question even at matched grid
size. The supplemental sum reduction prevents that second mismatch.

For the prospective Noah test, [namelists/noah_400.input](namelists/noah_400.input)
is a byte-identical copy of the published `run_01_P/namelist.input`, including
its history schedule and acoustic-CFL comment. The published initial file
is also reused, SHA-256
`1e6cf379824ec5ab921aa53186233259e9929e8bc710c6bb2d8f701813c9d35d`, checked
against the earlier manifest. This avoids introducing a newly generated
atmosphere or land state into the transfer experiment.

For the prospective combo test,
[build_inputs.py:40](build_inputs.py) starts with the entire R5 combo namelist
and changes only nine assignments to the published grid/time/cadence values;
it adds the published iofields setting. All 40 Noah-MP options and all other
keys survive. [offline_checks.py:36](offline_checks.py) checks the exact delta,
including no dropped keys. The resulting
[namelists/combo_400.input](namelists/combo_400.input) preserves sf_surface=4,
four soil layers, three snow layers, seven combined layers, two radiation
layers, all explicit guard options, and ideal_xland=1. One R5-pinned ideal
invocation will generate one shared combo input, copied and hashed for all
eight prospective runs. No R7 initial file has yet been generated.

Both prospective cases stage the **85 original runtime assets**, verified
against the historical ledger and frozen in [input_pins.json](input_pins.json).
They are read from the published run_01_P directory, not regenerated scratch
paths. The current and historical NoahmpTable.TBL were checked byte-equal.
Noah uses the retained initial condition and needs no input_sounding;
combo uses the unmodified R5 combo sounding. All output paths and private
temporary directories will be under r7. Staging and hashing occur outside
the WRF per-step timing interval.

## 2. Run schedule and resource budget — not observed runtime

Default: N=4 per arm per estimand, **16 prospective WRF runs** total.
Combo: `H G H G H G H G`; then Noah: `H G H G H G H G`, in the same
exclusive allocation. This implements the explicitly requested alternating
order; it differs from earlier W8's `H G G H H G G H` order. No best-run
selection or post hoc reordering is allowed. The fixed H-before-G order
retains a possible within-pair drift bias; repeat spans are not confidence
intervals. N=4 matches the published repeat count and exposes within-arm
repeat variation, without promising resolution
of the earlier 400x400x100/four-GPU -1.520% effect.

Requested walltime: **06:00:00**. The earlier published
`perf_grid400.5835096.casper-pbs/summary.json` records application walls from
674.049185 to 691.582587 seconds per **400x400x100/four-GPU/600-step** run.
Using its slowest recorded wall, 16 runs would cost 11065.321392 seconds
(3.074 hours) at that historical rate. The prospective budget instead allows
2x that rate for the eight unmeasured combo runs and 1x for eight retained
Noah runs: `8*2*691.582587 + 8*691.582587 = 16597.982088 s` (4.611 hours).
The remaining 5002.017912 seconds (1.389 hours) covers the one combo ideal
run, startup, file staging/checks and uncertainty. The 2x factor is a
planning allowance, not a measured combo slowdown. Each ideal/WRF process
also has a 1800-second timeout. A timeout produces a partial campaign.

`--runs-per-arm N` / PBS variable `R7_RUNS_PER_ARM` changes both cases,
minimum N=2. The live walltime check requires at least `5400*N` seconds;
N>4 requires a larger human-submitted walltime. It never splices a second
PBS job into a partial schedule.

## 3. Human submission and refusal rules

The following submission command is documentation for the human. It was
**not run** during preparation:

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r7
qsub run_r7.pbs
```

To choose a different count, the human may use
`qsub -v R7_RUNS_PER_ARM=6 -l walltime=09:00:00 run_r7.pbs` from that same
directory (also not run here). The PBS wrapper requests WYOM0247/casper,
`1:ncpus=4:mpiprocs=4:ngpus=4:mem=180GB:gpu_type=v100_32gb`, place=excl,
and modules `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3`.
It sets NETCDF_classic=1, constructs
`$NETCDF/lib:$NETCDF/lib64:${LD_LIBRARY_PATH:-}`, uses unlimited stack and
one OpenMP thread, and creates both results and TMPDIR with mktemp under
r7 after module loads, because ncarenv/25.10 overwrites TMPDIR.

**Unlike R5, do not enable NVCOMPILER_ACC_NOTIFY=1.** It adds per-launch
host trace work and distorts timing. R5's actual `../r5/run_r5.pbs:22`
enables it; the earlier R5 README's claim that it was disabled is stale.
R7 unsets it, rejects inherited instrumentation in direct Python launches,
and makes no 400-grid kernel-activity claim from absent trace output.

The harness refuses missing PBS_JOBID except in dry-run. Before model work
it verifies all binaries and input paths/hashes. It checks qstat and
pbsnodes before/after each run and approximately every 20 seconds during
execution, requires exclusivity, and records exec_vnode and node per run.
**casper25 is refused** using the phase plan's earlier ~25% node anomaly
record (`../../../PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:306`); no new node
calibration was done. Any mixture of node names across the allocation is
also refused. Distinct full PBS job IDs, with CPU-slot suffixes removed,
must equal exactly this job's ID; other jobs, zero jobs or unavailable
metadata invalidate the campaign. The earlier W8 raw qstat queue is nvgpu
after Casper routing, so that execution queue is accepted and recorded.

`/glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh:21` reads PBS's
visible-device list and `:28` indexes it by rank. Direct inspection of
`phase0/gpu_bind.sh:2` confirmed that it instead overwrites the list with
the local-rank number. R7 uses only gpu_bind_pbs.sh. Before/after GPU
UUID/name inventories are retained globally and per model run. A separate
unscored four-rank ctypes/CUDA probe verifies actual visible-device UUIDs
are distinct; it runs only inside a human-submitted job.

## 4. Future results and what remains open

The harness will reserve `results.<job>.<unique>/summary.json` as PARTIAL
before runtime input checks and keep every attempted run/log/initial file.
Complete runs require rc=0, WRF success, 600 strictly sequential timing
records and the two scheduled history files. It requires full history-file
byte identity across all repeats/arms within each prospective case before
publishing either aggregate. Any failed run, output discrepancy, missing
timing or contamination leaves aggregate fields null and status
PARTIAL_OR_REFUSED; incomplete runs are never folded into a median.
No existing results or temporary files are deleted, moved or replaced.

Future successful summaries will contain separate combo/noah reductions,
per-run medians after exactly three warmups, per-arm medians of those
medians, floor-max ranges and repeat spans, and the separate Noah
`published_window_sum`. An absolute signed difference no greater than the
larger within-arm span is labeled **"below the repeat floor"**, never a
speedup/regression. Two grep-able `R7_ESTIMAND` literals include geometry,
job ID, status, metrics and verdicts. Performance is measured, not gated:
no speed threshold is a correctness criterion.

Until a human submits and completes the job, neither prospective estimand
has a measured value; 400-grid stability, field identity, actual node and
GPU binding, co-tenancy, completion, repeat floors and transfer of the
earlier **-1.520% at 400x400x100/four GPUs/600 steps** remain unestablished.
The conservative whole-file check does not itself establish finite physical
fields or active predicates at this new geometry. The independent R8/G4
program must rederive results from raw evidence; the importing self-test
is not that independent auditor. R6 memory/lifecycle work, 1x2, night,
nesting and other geometry/physics coverage remain outside this task.
No conclusion here closes those gaps.

Never add ABC23 and Noah-MP percentages; never compare absolute medians
across PBS jobs. For the future Noah transfer test, only its matched-window
within-job relative change may be compared descriptively to the published
relative change, each judged against its own repeats. A new unresolved
result cannot refute the older result; matching geometry does not promise
the same percentage on another node/base. A result at 100x100x100 or using
the step-median statistic cannot confirm or refute the published sum-based
number at 400x400x100.

## 5. Corrections to supplied context and older documentation

**WRONG for the current source: "LES cannot create sea ice; XICE is
unconditionally zero."** Directly read
`../../../dyn_em/module_initialize_ideal.F:1846`: the sea-ice branch assigns
XICE=1 at `:1847`, else XICE=0 at `:1849`. The function at `:2013` admits
selectors 6 and 7. The land initialization guard already includes surface
schemes 2 and 4 at `:667`. ISICE is set/read at `:674`/`:685`, and
`../../../share/output_wrf.F:303`/`:980` reads/writes the configuration
value. The historical stale-ISICE incident is still recorded in source,
but it is not evidence that the current pinned ideal has that defect.
R7 keeps selector 1 and performs no land/ice-state edits.

The R5-to-published mismatch also includes **radt=0 versus 1 minute and
ztop=2000 versus 4000 m**, not just horizontal grid and duration:
`../fixtures/noah_rrtmg_2x2/namelist.input:42,68` versus the copied
published `namelists/noah_400.input:40,58`. Retaining the same named physics
schemes is not retaining those cadence/depth settings. R7 restores the
published settings in both prospective 400x400x100/600-step cases.

No discrepancy was found in the supplied branch/HEAD, the three preserved
binary hashes, or the published 400x400x100/four-GPU/600-step geometry.
The published quantity is explicitly the sum-based statistic described
above. The small R5 fixture results are earlier evidence, read rather than
re-executed here. R1_VERIFICATION.md's not-yet-run statements precede R5
and are not treated as a current performance status.

The additional offline failure-path check retained
`results.OFFLINE_REFUSAL.jxa3pe4e/summary.json`. Its job ID is the explicit
synthetic label `OFFLINE_REFUSAL_TEST`, not a PBS observation. The harness's
subprocess.run and subprocess.Popen were patched to raise if called; the
altered H-copy hash rejected first. All 16 attempts remain PENDING,
status is PARTIAL_OR_REFUSED, measured=false and both aggregate metrics
are null. No model, CUDA or scheduler call occurred. Empty tmp directories,
the perturbed copy and Python's generated bytecode are retained. Missing
PBS_JOBID refusals in both entry points and a missing binary-path refusal
were also exercised offline. The final file inventory is
[FILE_INVENTORY.tsv](FILE_INVENTORY.tsv); binary artifacts have byte sizes
instead of text line counts.

## 6. Verbatim offline acceptance and negative controls

All commands below ran from
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge`.
`offline_evidence/*.command` and `*.log` retain the same text. Exit-code
echoes report the immediately preceding command; expected refusals exit 1.
The three negative controls use the actual harness, not duplicated demo
logic. Node injection is a dry-run-only seam into live `enforce_node()`.
The damaged H copy is retained under r7; `arms/binaries/` was not modified.

```bash
bash -n r7/run_r7.pbs; echo "pbs_syntax_exit=$?"
```

```text
pbs_syntax_exit=0
```

```bash
python3 -m py_compile r7/run_r7.py; echo "py_compile_exit=$?"
```

```text
py_compile_exit=0
```

```bash
python3 r7/stats_selftest.py; echo "selftest_exit=$?"
```

```text
CASE warmup_even PASSED
CASE real_effect PASSED
CASE below_floor PASSED
CASE equality_floor PASSED
CASE partial_excluded PASSED
CASE no_pooling PASSED
CASE sum_metric PASSED
CASE refusal_helpers PASSED
STATS SELFTEST PASSED
selftest_exit=0
```

```bash
python3 r7/run_r7.py --dry-run; echo "dryrun_exit=$?"
```

```text
R7 DRY RUN: NOT MEASURED; no subprocesses, staging, PBS queries or GPU access
BINARY arm_h /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H sha256=92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
BINARY arm_g /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G sha256=673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17
BINARY ideal /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/ideal.exe sha256=c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41
INPUTS verified=109 manifest=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r7/input_pins.json
ROOT=<new r7/results.PBS_JOBID.XXXXXX>; TMPDIR=<ROOT>/tmp.XXXXXX
GEOMETRY every run: 400x400x100 dx=dy=100m ztop=4000m 2x2 4 V100-32GB 600x1s radt=1min sound=6
SCHEDULE runs_per_arm_per_estimand=4 total_wrf_runs=16
NAMELISTS combo=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r7/namelists/combo_400.input noah=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r7/namelists/noah_400.input
STAGING Python copies each manifest asset/control to a new run directory; verifies each copy.
INITIAL combo: pinned ideal once; noah: reuse pinned published wrfinput_d01 (no ideal).
COMMAND campaign and each launch before/after; also every 20s while MPI is alive:
  /opt/pbs/bin/qstat -f -F json <PBS_JOBID>
  /opt/pbs/bin/pbsnodes -F json <single_exec_vnode_node>
COMMAND campaign/each launch before and after: nvidia-smi --query-gpu=uuid,name --format=csv
COMMAND campaign before first model: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh python3 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r7/gpu_probe.py
PROBE each rank uses ctypes/libcuda.so.1 to verify one visible CUDA device and its UUID (no subprocess).
COMMAND cwd=<ROOT>/combo_ideal: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/ideal.exe
RUN combo_01_H geometry=400x400x100 steps=600 sf_surface_physics=4 cwd=<ROOT>/combo_01_H: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
RUN combo_02_G geometry=400x400x100 steps=600 sf_surface_physics=4 cwd=<ROOT>/combo_02_G: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
RUN combo_03_H geometry=400x400x100 steps=600 sf_surface_physics=4 cwd=<ROOT>/combo_03_H: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
RUN combo_04_G geometry=400x400x100 steps=600 sf_surface_physics=4 cwd=<ROOT>/combo_04_G: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
RUN combo_05_H geometry=400x400x100 steps=600 sf_surface_physics=4 cwd=<ROOT>/combo_05_H: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
RUN combo_06_G geometry=400x400x100 steps=600 sf_surface_physics=4 cwd=<ROOT>/combo_06_G: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
RUN combo_07_H geometry=400x400x100 steps=600 sf_surface_physics=4 cwd=<ROOT>/combo_07_H: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
RUN combo_08_G geometry=400x400x100 steps=600 sf_surface_physics=4 cwd=<ROOT>/combo_08_G: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
RUN noah_01_H geometry=400x400x100 steps=600 sf_surface_physics=2 cwd=<ROOT>/noah_01_H: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
RUN noah_02_G geometry=400x400x100 steps=600 sf_surface_physics=2 cwd=<ROOT>/noah_02_G: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
RUN noah_03_H geometry=400x400x100 steps=600 sf_surface_physics=2 cwd=<ROOT>/noah_03_H: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
RUN noah_04_G geometry=400x400x100 steps=600 sf_surface_physics=2 cwd=<ROOT>/noah_04_G: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
RUN noah_05_H geometry=400x400x100 steps=600 sf_surface_physics=2 cwd=<ROOT>/noah_05_H: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
RUN noah_06_G geometry=400x400x100 steps=600 sf_surface_physics=2 cwd=<ROOT>/noah_06_G: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
RUN noah_07_H geometry=400x400x100 steps=600 sf_surface_physics=2 cwd=<ROOT>/noah_07_H: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
RUN noah_08_G geometry=400x400x100 steps=600 sf_surface_physics=2 cwd=<ROOT>/noah_08_G: mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/phase0/gpu_bind_pbs.sh /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
FAILURE COMMAND: SIGTERM, then SIGKILL if needed, to this launch process group only (Python os.killpg).
OUTPUT Python writes raw snapshots/logs, run scores, summary.json and two R7_ESTIMAND literals.
R7 DRY RUN PASSED: runtime exclusivity, GPU binding, completion and output identity remain untested
dryrun_exit=0
```

```bash
R7_BAD_DIR=$(mktemp -d "$PWD/r7/negative_hash.XXXXXX")
cp -- arms/binaries/wrf.exe.H "$R7_BAD_DIR/wrf.exe.H"
printf X >> "$R7_BAD_DIR/wrf.exe.H"
python3 r7/run_r7.py --dry-run --arm-h "$R7_BAD_DIR/wrf.exe.H"
echo "hash_control_exit=$?"
echo "retained_copy=$R7_BAD_DIR/wrf.exe.H"
```

```text
R7_RUN_FAILED: arm_h SHA256 mismatch: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r7/negative_hash.WIyP9N/wrf.exe.H
expected 92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
actual   ce575106ec6308f1c78815e1af85f7a39929d90d4321eed18df64079b94a17c8
hash_control_exit=1
retained_copy=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r7/negative_hash.WIyP9N/wrf.exe.H
```

```bash
python3 r7/run_r7.py --dry-run --test-nodes casper25; echo "casper25_control_exit=$?"
```

```text
R7_RUN_FAILED: casper25 refused: approximately 25% slower than peers; creates a false repeat spread
casper25_control_exit=1
```

```bash
python3 r7/run_r7.py --dry-run --test-nodes casper30 casper31; echo "mixed_node_control_exit=$?"
```

```text
TEST_NODE run=1 node=casper30 accepted
R7_RUN_FAILED: mixed-node runs refused: casper30, casper31
mixed_node_control_exit=1
```

```bash
python3 r7/offline_checks.py; echo "evidence_checks_exit=$?"
```

```text
PUBLISHED_REPARSE geometry=400x400x100 run=run_01_P steps=600 streams_agree=True sum_matches_earlier_audit=True
PUBLISHED_REPARSE geometry=400x400x100 run=run_02_ABC23 steps=600 streams_agree=True sum_matches_earlier_audit=True
PUBLISHED_REPARSE geometry=400x400x100 run=run_03_ABC23 steps=600 streams_agree=True sum_matches_earlier_audit=True
PUBLISHED_REPARSE geometry=400x400x100 run=run_04_P steps=600 streams_agree=True sum_matches_earlier_audit=True
PUBLISHED_REPARSE geometry=400x400x100 run=run_05_P steps=600 streams_agree=True sum_matches_earlier_audit=True
PUBLISHED_REPARSE geometry=400x400x100 run=run_06_ABC23 steps=600 streams_agree=True sum_matches_earlier_audit=True
PUBLISHED_REPARSE geometry=400x400x100 run=run_07_ABC23 steps=600 streams_agree=True sum_matches_earlier_audit=True
PUBLISHED_REPARSE geometry=400x400x100 run=run_08_P steps=600 streams_agree=True sum_matches_earlier_audit=True
NOAH_NAMELIST byte_identical_to_published=True geometry=400x400x100 steps=600
COMBO_DERIVATION replacements=9 additions=1 dropped_keys=0 noah_mp_options_preserved=40 geometry=400x400x100 steps=600
EARLIER_PBS_SCHEMA queue=nvgpu slot_entries=1 distinct_job_ids=1 node=casper30
OFFLINE EVIDENCE CHECKS PASSED; no R7 performance measurement
evidence_checks_exit=0
```
