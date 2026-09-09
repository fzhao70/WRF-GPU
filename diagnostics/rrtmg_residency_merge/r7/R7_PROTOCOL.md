# R7 execution protocol — historical contract and post-run corrections

Post-run note, 2026-09-08: job `5848763.casper-pbs` completed on `casper08`.
[R7_RESULTS.md](R7_RESULTS.md) is the measured record; the prospective language
below preserves the original contract. Job evidence and `run_r7.py` are unchanged.
The original implementation published a window sum only for Noah, omitting
combo's cumulative result. The independent `derive_r7_metrics.py` supplies it.
Its headline metrics both score steps 4–599 (596 values), as requested for this
review; section 6's original median scores 4–600 (597 values) and is retained
separately in the measured record. R8 must not conflate these windows.

The original "below the repeat floor" literals lack the essential runtime
caveat: with STEPRA=60, only nine scored steps contain radiation. Changing
those slow steps leaves the median among the other 587 steps. The median
verdict cannot resolve ABC23's per-call effect and is not evidence of no effect.
Both metrics and the all-run partition must accompany the literals.
The unsubmitted `trace_confirm_400.*` scripts are a separate 61-step exercise
confirmation with tracing; they do not alter the untraced timing protocol.

Written 2026-09-07. No R7 model launch or PBS submission has occurred in this
preparation. This is the protocol the human-submitted harness will execute.
The scope is R7 only. R6 and the independent R8/G4 audit remain separate work.

Source authority: `WRFROOT=../../../` from this directory;
`WRFROOT/PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:295` (R7), `:258` (R5), `:278`
(R6), `:312` (R8), `:341` (risks); `WRFROOT/UNIVERSAL_PORT_GATE.md:112`;
`WRFROOT/diagnostics/noahmp_port/w8_performance/aggregate.py:122` (reduction).
Implementation references below are relative to this directory.

## 1. Frozen prospective experiments

Every prospective timing has this geometry and schedule: **400x400x100 WRF
namelist dimensions, dx=dy=100 m, ztop=4000 m, 2x2 MPI, four ranks, four
V100 32GB GPUs, 600 steps at dt=1 s, radt=1 minute, time_step_sound=6**.
These are planned settings, not observed R7 execution. The grid is not 400 cubed.

| Prospective estimand | Namelist | Meaning of H versus G |
| --- | --- | --- |
| `combo`, 400x400x100 / 600 steps | `namelists/combo_400.input:1` | Incremental ABC23 with Noah-MP active (`sf_surface_physics=4`). Both arms already contain the Noah-MP GPU port. New measurement, no prior expected percentage. |
| `noah`, 400x400x100 / 600 steps | `namelists/noah_400.input:1` | Incremental ABC23 with retained WSM6/Noah/RRTMG (`sf_surface_physics=2`), Noah-MP inactive but present in both binaries. Prospective transfer experiment. |

H has no ABC23; G has ABC23. Binary pins in `run_r7.py:29` are mandatory,
including the shared ideal binary even though the retained Noah initial file is
reused. The expected hashes are the earlier R5 values, rehashed offline here:

```text
H     92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
G     673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17
ideal c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41
```

Default N=4 runs per arm **per estimand**: combo `H G H G H G H G`, then Noah
`H G H G H G H G`, all in one exclusive allocation. `schedule()` at
`run_r7.py:225` is the only schedule constructor. `--runs-per-arm N` requires
N>=2. This explicitly follows the task's alternating H/G order. Universal §2
and earlier W8 use `H G G H H G G H`; R7's alternating order is interleaved
but is not that balanced crossover order. H always precedes G in each pair;
systematic drift within pairs remains a design limitation. Never pool cases,
reorder after observing timings, substitute successful retries, or import runs
from another PBS job to finish an incomplete schedule.

## 2. Input derivation and staging

`build_inputs.py:30` was run offline once. It uses exclusive creation and will
refuse a rerun over the generated files. `input_pins.json:1` contains all 109
input hashes, including the 85 historical runtime assets. No wildcard search
at execution time can silently change the staged asset set.

The retained Noah namelist is byte-identical to the published
`rrtmg_residency/perf/perf_grid400.5835096.casper-pbs/run_01_P/namelist.input`.
Its initial file is that same run's `wrfinput_d01`, hash
`1e6cf379824ec5ab921aa53186233259e9929e8bc710c6bb2d8f701813c9d35d`, rechecked
against the earlier `manifest.json:7`. No new ideal run replaces this input.
This preserves the published atmosphere, land state, vertical levels, physics,
output schedule and data tables for the prospective Noah transfer experiment.

The combo namelist starts from `../fixtures/combo_2x2/namelist.input`. Exactly
nine assignments change: run_minutes=10, run_seconds=0, end_minute=10,
end_second=0, history_interval_s=600, e_we=e_sn=400, ztop=4000.0, radt=1.
The one added key is `iofields_filename="iofields.txt"`, with the published
six-field history addition copied exactly. All 40 `&noah_mp` options, all
other keys, the four soil/three snow/seven combined/two radiation layers,
sf_surface_physics=4, ideal_xland=1, and the sound-step stability comment
remain. `offline_checks.py:36` checks the full assignment delta and absence
of dropped keys. Radiation every step from the 20-second R5 fixture is
deliberately replaced with the published 60-second cadence; R7 does not time
the R5 correctness fixture.

`stage()` / `prepare_initial()` at `run_r7.py:419` / `:427` copy into fresh
directories, with exclusive destination creation and a hash of every copy.
One pinned ideal invocation creates combo initial files; every combo run gets
the same `wrfinput_d01` and optional `wrfbdy_d01`. Every Noah run gets the
same preserved published input. Both cases use the 85 assets verified against
the published asset ledger, including `NoahmpTable.TBL`, rechecked equal to
the current table. Executables remain the preserved `../arms/binaries/`
copies; overrides change the path, never the expected digest.

Land-state inference is source-based, not a new runtime observation.
`WRFROOT/dyn_em/module_initialize_ideal.F:667` admits both surface schemes;
`:674` and `:685` set/read ISICE=24; `:1827` sets selector-1 land state;
`:1846` branches between XICE=1 and XICE=0. Selectors 6 and 7 now create sea
ice (`:2013`); the claim that current LES XICE is unconditionally zero is
wrong. Selector 1 is retained. `WRFROOT/share/output_wrf.F:303` and `:980`
read and write ISICE from the configuration record. No field or metadata is
patched by R7; the stale-ideal risk is addressed by the fixed ideal hash and
the preserved Noah input hash, not by assuming newly observed metadata.

## 3. Refusals before execution

`main()` / `validate_inputs()` / `Campaign.execute()` are at `run_r7.py:548`,
`:236`, `:509`. An ordinary launch requires nonempty PBS_JOBID and a fresh
`--results` directory under this `r7/`, basename `results.*`, containing only
its private nonsymlink `tmp.*` directory. Reuse of a results directory,
existing destination file, missing path, unreadable input, missing executable
permission, malformed manifest, wrong geometry pin or hash mismatch refuses.
All three binaries are hashed before any MPI; a mismatch prints path,
expected SHA-256 and actual SHA-256. Every asset, namelist, source/evidence
pin and the PBS binder is also checked before launch. Binaries, binder and
harness hashes are rechecked before/after every model process; all input pins
are checked again at campaign end. Copy hashes are checked immediately before
each WRF run. No automatic repinning or rebuilding is permitted.

The shell uses account WYOM0247, submission queue casper, select
`1:ncpus=4:mpiprocs=4:ngpus=4:mem=180GB:gpu_type=v100_32gb`, `place=excl`,
six hours by default, the four specified modules, NETCDF_classic=1,
`$NETCDF/lib:$NETCDF/lib64:${LD_LIBRARY_PATH:-}`, one OpenMP thread, and
unlimited stack. Private TMPDIR is created after module loads: ncarenv/25.10
overwrites TMPDIR. The previous ordering caused job 5848761 to self-refuse
before model work; see `run_r7.pbs:16` and the measured record.
`NVCOMPILER_ACC_NOTIFY` is unset; **never set it to 1 for timing**. The Python
runner rejects nonzero/nonempty tracing, profiling and forced-synchronization
environment keys listed at `run_r7.py:41`, and refuses LD_PRELOAD other than
empty/"0". OMP_NUM_THREADS=1 and NETCDF_classic=1 are required. Missing
mpiexec/nvidia-smi/python3 at execution also refuses. Loading modules is not
compiling. Only the human-submitted job may execute MPI or CUDA.

`--dry-run` is the explicit offline exception to PBS_JOBID: it only reads and
hashes inputs and prints all launch command lines plus recurring snapshot
commands. It does not call subprocess, query PBS, load CUDA, create run
directories, or stage files. GPU libraries and PATH commands are runtime
dependencies, not required for this mode; absolute PBS-tool and binder paths
are checked for existence. It cannot certify runtime conditions. The
dry-run-only `--test-nodes` sequence calls the **same** `enforce_node()` used
by live snapshots. Supplying it for actual execution refuses; it cannot mask
an allocated node. `--arm-h`, `--arm-g`, `--ideal` are hash-enforced path
overrides in either mode.

## 4. Allocation and contamination refusals

`snapshot()` at `run_r7.py:325` captures both raw commands and hashes:

```text
/opt/pbs/bin/qstat -f -F json <PBS_JOBID>
/opt/pbs/bin/pbsnodes -F json <node>
```

Before the campaign, before/after each ideal or WRF invocation, approximately
every 20 seconds while it runs, and after the campaign, require all of:

1. qstat returns exactly this PBS job. Account is WYOM0247. Execution queue
   is casper or its observed GPU route nvgpu (earlier W8 qstat
   `.../w8_performance/runs/5832676.casper-pbs/node_0001_campaign_before.qstat.json:18`).
2. `Resource_List.place` contains `excl`; one select chunk requests exactly
   four CPUs/four MPI processes/four v100_32gb GPUs/180GB. Walltime is at least
   `5400*N` seconds (21600 seconds at N=4); larger schedules require an
   increased human submission walltime.
3. Parse every vnode in `exec_vnode`, normalize hostname/FQDN to the short
   name, and require exactly one node matching the local hostname. The set
   of nodes seen over the entire allocation must remain a singleton.
   An unrecognized node, empty vnode set, hostname mismatch, multivnode
   allocation or changed node between runs refuses the whole campaign.
4. `casper25`, including its FQDN, refuses before any model. The reason
   (~25% slower and a false repeat spread) is **earlier project evidence**
   recorded in phase plan `:306`, not a new R7 calibration.
5. pbsnodes returns exactly the same node. Split the `jobs` list or
   comma-separated string into entries, strip each `/slot` suffix, and count
   the set of **full distinct PBS job IDs**. Require the set to be exactly
   `{PBS_JOBID}`. Zero jobs, any other job, an unparsable entry or failed
   scheduler query refuses. CPU slot entries are never a co-tenancy count.

The real code paths are `enforce_node()` at `run_r7.py:179`, `distinct_jobs()`
at `:192`, and `enforce_jobs()` at `:205`. Snapshots record exec_vnode, node,
job IDs and distinct count; each launched run records its endpoints and
co-tenancy counts. Polls detect sampled co-tenancy; transient sharing entirely
between polls is not ruled out. Exclusivity is requested as well as checked.

`gpus()` at `run_r7.py:360` runs
`nvidia-smi --query-gpu=uuid,name --format=csv` before/after the campaign and
each model invocation, retaining `gpu_initial.txt` / `gpu_final.txt` and
hashes. Require at least four distinct visible V100 32GB UUIDs, valid CSV,
and the same inventory throughout. An exclusive eight-GPU node may expose
all eight. One unscored four-rank probe uses `gpu_probe.py:10` through
`phase0/gpu_bind_pbs.sh`: CUDA must actually see one device per rank, all
four UUIDs must differ and belong to the inventory, and all ranks must report
the allocation node. No CUDA call occurs in dry-run or the self-test.

The binder is mandatory: `phase0/gpu_bind_pbs.sh:21` indexes PBS's inherited
CUDA_VISIBLE_DEVICES list and `:28` selects the rank entry. By direct reading,
`phase0/gpu_bind.sh:2` instead overwrites visibility with the local rank.
The original binder is never invoked by R7.

## 5. Completion, partial runs and field comparison

`invoke()` at `run_r7.py:379` launches fresh processes and stops the campaign
on an error. Nonzero model exit, a 1800-second timeout, signal interruption,
or failed during/after snapshot marks the attempt partial/refused. If a
guard fails while MPI is alive, terminate that launch's process group,
wait at most 10 seconds, then kill that group if needed. Do not retry or
delete any artifacts.

`read_timings()` at `run_r7.py:151` reads only rank zero and requires
SUCCESS COMPLETE WRF plus exactly 600 finite, positive timing values in
strict timestamp order, 0001-01-01_12:00:01 through 12:10:00. The observed
format was read directly from the published run_01_P/rsl.error.0000:45:

```text
Timing for main: time 0001-01-01_12:00:01 on domain   1:   43.20515 elapsed seconds
```

That 43.20515 seconds is **earlier evidence at 400x400x100/four GPUs**, not
an R7 measurement. The same stream occurs in rsl.out.0000:41. If both logs
contain timings, they must agree exactly; use one stream, never concatenate
them. A malformed timing line, other domain, missing/duplicate/reordered
timestamp, nonfinite/nonpositive time, truncation or missing success marker
refuses. The final output step remains in the required median statistic.

Every run must produce exactly the initial and final `wrfout_d01` files
(12:00:00, 12:10:00). Before publishing either prospective estimand,
`finish()` at `run_r7.py:466` requires equal nonempty filename-to-SHA256
mappings across **all** H/G runs within each case. This is a conservative
whole-file identity requirement, covering every stored byte, variable and
record. It does not substitute for a finite-field analysis or prove device
predicates at 400x400x100; those limitations remain explicit. Any difference
is recorded and suppresses aggregate performance; no tolerance is introduced.
Earlier R5 field/execution evidence is only 100x100x100, 2x2, 20 seconds
(`../r5/R5_RESULTS.md:84`). Its hashes are the required binary interlock;
it is not claimed as a validated 400-grid integration.

summary.json is reserved before runtime input checking, initialized PARTIAL
with every scheduled attempt PENDING, and checkpointed after status changes.
An unfinished run never gets a usable score. A failed campaign retains
complete run scores as observations but publishes **null aggregate metrics**
and PARTIAL_OR_REFUSED terminal literals for both cases. No surviving subset
becomes the campaign estimate. If PBS forcibly kills Python, RUNNING/PENDING
or a missing/truncated summary remains invalid; neither may be accepted as
COMPLETE. Errors before a usable results path or before Python starts cannot
create a Python summary and must be read as setup failures in the PBS log.

## 6. Arithmetic definitions

Implementation: `score_run()` at `run_r7.py:78`, `reduce_runs()` at `:91`.
Indices here are one-based; Python slices below are zero-based. All future
metrics in this section are at **400x400x100/four GPUs/600 steps**, separately
for combo and Noah. No R7 values have yet been measured.

For a complete run r, let t[r,i] be WRF's rank-zero elapsed time for step i.
Discard exactly i=1,2,3. Required R7 run statistic:

```text
m[r] = median(t[r,4], ..., t[r,600])       # values[3:], 597 times
M[a] = median(m[r] for complete runs in arm a)  # N run medians, equal weights
F[a] = min(m[r]); U[a] = max(m[r])         # floor-max range [F[a], U[a]]
S[a] = U[a] - F[a]                        # within-arm repeat span
S = max(S[H], S[G])                       # comparison repeat span/floor
delta = M[G] - M[H]
delta_percent = 100 * delta / M[H]        # negative means lower time
```

For a sorted odd-length series use its central value. For even length use
the arithmetic mean of the two central values, including N=4 arm reduction.
Per-run scored-step min/max are separate diagnostic fields; they are not
F/U or S. No pooling of steps, best-run selection, outlier removal or averaging
of percentages is allowed. `score_run(complete=False)` or a wrong-length
series has no usable statistic. `reduce_runs()` excludes every non-COMPLETE
row even if it contains a numerical score; insufficient counts leave its
delta and verdict unset as an estimate. The live campaign suppresses the
entire aggregate on any incomplete case or contamination.

For the **Noah transfer experiment only**, additionally compute:

```text
q[r] = fsum(t[r,4], ..., t[r,599])        # values[3:-1], 596 times
Q[a] = median(q[r] for the N complete runs in arm a)
```

Use q in place of m in the exact same F/U/S/delta/percentage arithmetic.
Report this under `published_window_sum`, separately from `step_median`.
The final history-write step 600 is omitted only from this additional metric,
exactly as `rrtmg_residency/RRTMG_RESIDENCY_RESULTS.md:10` specifies. This
captures the nine scored radiation-containing steps; the median metric can
largely ignore infrequent radiation work and cannot alone answer the
published sum-based transfer question.

## 7. Interpretation and audit obligations

For each prospective metric independently, `abs(delta) <= S` prints the exact
verdict **"below the repeat floor"**. Equality is inside. Do not describe it
as an effect, speedup or regression, even if the signed percentage is nonzero.
For abs(delta)>S use "decrease exceeds repeat span" or "increase exceeds
repeat span". This is observed repeat variation, not a confidence interval,
a significance test, correctness PASS, or a guarantee of resolving a small
effect. If S=0 and delta=0, the verdict is still below the repeat floor.

The earlier published **-1.520% at 400x400x100/four GPUs/600 steps** is the
relative change in the median of per-run sums of steps 4–599, P versus ABC23
in job 5835096. Only the future Noah `published_window_sum` relative change
has the matched geometry, physics, state, cadence, assets, output schedule
and statistic needed to discuss its transfer to this combined base. Compare
each experiment's within-job percentage against that experiment's own span.
Do not subtract the old and new absolute medians; do not borrow the old
span to classify R7. Differences in nodes, software environment, build base
and sequence remain; exact numerical replication is not promised. A future
unresolved result cannot refute the published measurement. A different
geometry or statistic cannot confirm or refute that published number.

The combo experiment at 400x400x100/four GPUs/600 steps has no published
performance expectation. It estimates ABC23's increment when Noah-MP is
active; it does not measure Noah-MP's own port benefit. **Never add ABC23's
and Noah-MP's percentages. Never compare absolute medians across PBS jobs.**
Never combine the two estimands or substitute the R5 100x100x100/20-second
fixture's timing for either R7 experiment.

The runner will print one grep-able `R7_ESTIMAND estimand=combo ...` and one
`R7_ESTIMAND estimand=noah ...`, including geometry, steps, job ID, status,
each available metric's H/G values, signed percentage, span and quoted
verdict. The exact literals are also in summary.json. Success exit 0 means
the prospective protocol completed; it asserts no correctness PASS or speed
threshold. R8 must independently re-read raw logs and PBS evidence, check
all artifact hashes, derive every reduction and retain the terminal
literals. This runner and its importing self-test are not that independent
G4 auditor. R6 memory/lifecycle measurements and deferred 1x2/night coverage
remain outside R7.
