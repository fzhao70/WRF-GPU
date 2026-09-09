# R6 — memory harness and reviewed results

**Requirement 2 is MEASURED AND REVIEWED** in [R6_RESULTS.md](R6_RESULTS.md)
for job `5848760.casper-pbs`: sampled busiest-GPU occupancy is H 10731 MiB
(32.75% of 32768 MiB), G 4971 MiB (15.17%). Shipped arm G is lower on every
matched GPU; rank 0's G-H is -5760 MiB, opposite the plan's additive expectation.
This is one run per arm, with no repeat span or uncertainty estimate. The process
counter peaks at 608 MiB for every rank and its zero delta cannot establish equal
memory use; framebuffer sampling can miss transients and is not an allocation
ledger. See the results record for the capacity verdict and evidence.
Original offline preparation submitted no job and executed no compiler, MPI,
ideal.exe or wrf.exe. The source/lifecycle audit is [R6_ANALYSIS.md](R6_ANALYSIS.md).
**Requirement 1 is decided:** process-wide lifetime is accepted only for one
fixed domain, `id == 1`, one tile per rank and no concurrent calls; nesting and
any second domain are excluded.
**Requirement 3 is decided as an accepted exposure:** ACCEPTED AND DOCUMENTED
by the project owner on 2026-09-07. Within the declared scope the abort is
NOT REACHABLE because saved and current vertical bounds stay equal. Outside
that scope it is REACHABLE AND UNGUARDED for vertical nesting with different
parent/nest `e_vert`, both using RRTMG SW in the same process
(`share/mediation_integrate.F:678-680`; fatal at
`phys/module_ra_rrtmg_sw.F:12375`). This exposure ships in arm G; it is not a
resolved defect. Only documentation stands between that out-of-scope user and
the abort. A stage C guard would break the R4 G1 carry for this file and void the
R3/G2 relink and R5/G3 result as evidence for changed sources; see
[R6_ANALYSIS.md, section 3](R6_ANALYSIS.md#3-requirement-3--source-paths-and-reachability-verdict)
for the source evidence, owner decision and required R8 disclosure. The decision
source is the project owner's task instruction dated 2026-09-07.
These are not R7 or R8 results.

## Human submission

**PBS job `5848760.casper-pbs` completed on `casper28`; its results have been
reviewed.** The evidence is in `r6/results.5848760.casper-pbs.szv6Sy/` and the
requirement-2 record is [R6_RESULTS.md](R6_RESULTS.md). Both arms are COMPLETE,
usable and uncontaminated in the retained observations. The owner's final PBS
report gives Exit_status 0 and walltime 00:01:52; retained scheduler snapshots
confirm the node/allocation and one observed job but precede final accounting.

The commands below document human submission from Casper. **The qsub line was
not executed during harness preparation or this documentation update.**

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6
qsub measure_r6.pbs
```

Submission from this directory also keeps PBS's default output file inside r6.
The PBS script and non-dry Python mode refuse to run without PBS_JOBID. The job
uses account WYOM0247, queue casper, the exact R5 select request
`1:ncpus=4:mpiprocs=4:ngpus=4:mem=180GB:gpu_type=v100_32gb`, and additionally
requests `place=excl`. The exclusive request is not accepted as proof of isolation;
PBS job IDs and foreign GPU PIDs are still sampled and checked.

The module loads are exactly
`ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3`, with `NETCDF_classic=1`,
`LD_LIBRARY_PATH=$NETCDF/lib:$NETCDF/lib64:${LD_LIBRARY_PATH:-}`,
`OMP_NUM_THREADS=1` and `ulimit -s unlimited`. A fresh
`r6/results.<PBS_JOBID>.<random>/` comes from mktemp. TMPDIR is a separate fresh
directory **inside that job's results**. CUDA_CACHE_PATH and XDG_CACHE_HOME also
point to fresh directories there, keeping runtime cache writes in the packet.
There is no cleanup, deletion, moving or reuse of earlier results. The model
programs may write their own outputs only in their newly staged run directories.

**R6 explicitly sets NVCOMPILER_ACC_NOTIFY=0**, and removes inherited legacy
notification aliases. R5 set it to 1 in `r5/run_r5.pbs:22` for kernel-launch
counting; a per-launch trace adds host work and can disturb execution. R6's
estimand is memory occupancy, not new launch-count evidence. The older
`r5/README.md` statement that notification is 0 is stale. Earlier R5 exercise
proof is identified as earlier evidence in R6_ANALYSIS; it is not remeasured.

## Inputs and staging

Defaults use only the preserved copies:

| Input | SHA-256 |
| --- | --- |
| `../arms/binaries/wrf.exe.H` | `92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373` |
| `../arms/binaries/wrf.exe.G` | `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17` |
| `../arms/binaries/ideal.exe` | `c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41` |

All three hashes are recomputed before staging; any mismatch prints the expected
and actual digests and exits nonzero. They are checked again before their
launches and at campaign end (H/G also immediately after each run).
`--arm-h PATH`, `--arm-g PATH`, `--ideal PATH` override the paths without changing
the expected hashes. The original purgeable build binaries are not defaults.

The only fixture is `../fixtures/combo_2x2`, 100x100x100, 2x2, 20 s. The harness
checks the explicit domain/decomposition/duration keys, both fixture input files,
the binder, PBS query tools and all support files. It follows R5's staging rule:
copy regular files from WRFROOT/run, following symlinks, except executables and
names beginning with namelist.input, input_sounding, rsl., wrfout, wrfinput or
wrfbdy. Required support patterns are checked individually. The fixture supplies
namelist.input and input_sounding. Support, fixture and harness input hashes go
to input_pins.json and are rechecked after both arms.

The shared pinned ideal.exe runs **once**, with four ranks. Its wrfinput_d01 and
optional wrfbdy_d01 are copied to both arms and each copy is checked against the
shared hashes immediately before launch. A failed ideal blocks both arms. ideal
need not execute GPU kernels: only its launch/error/output checks gate staging;
its telemetry is retained separately and excluded from H/G peaks. H then G each
run in a new process with a separate directory. A failed H does not suppress the
G attempt. Each model launch has a 1800-second timeout; the two-hour PBS request
covers the three such launches plus staging and monitoring.

R5's actual launch path is in `run_r5.py:183`, using mpiexec and
`diagnostics/noahmp_port/gpu_bind_pbs.sh`. R6 retains that binder in the same
position and adds its own small Python rank wrapper after it. The wrapper writes
rank/local-rank/PID/node/job/visibility metadata and execs the binary, preserving
the PID. No GPU probing kernel or instrumented WRF binary is introduced.
Observed compute-process PID/UUID rows must establish exactly one distinct GPU
for each of ranks 0..3. The unsafe sibling `phase0/gpu_bind.sh` is not used.
If PBS omits CUDA_VISIBLE_DEVICES, the correct binder passes the scheduler view
through unchanged; R6 does not invent a physical GPU list. Missing or colliding
observed rank/GPU mappings make the result partial.

## Sampling and the meaning of the number

The build **uses managed memory**. `configure.wrf:172,187`, both arm SW compile
logs and the controlled G relink execve log confirm
`-gpu=cuda12.9,cc70,lineinfo,mem:managed`; exact paths, line numbers and excerpts
are retained in [source_evidence.json](source_evidence.json) and discussed in
[R6_ANALYSIS.md](R6_ANALYSIS.md). NVHPC's
[25.9 managed-memory documentation](https://docs.nvidia.com/hpc-sdk/archive/25.9/compilers/hpc-compilers-user-guide/index.html#managed-memory-mode)
describes substitution for dynamic allocations; it does not make the entire
binary's storage one managed pool.

A memory thread targets **0.5 seconds between sample starts** (override with
`--interval SECONDS`). Every sample retains raw stdout/stderr/return code,
wall-clock timestamp and monotonic query start/end times for:

```text
nvidia-smi --query-gpu=uuid,name,memory.total,memory.used --format=csv,noheader,nounits
nvidia-smi --query-compute-apps=gpu_uuid,pid,used_gpu_memory --format=csv,noheader,nounits
```

A separate scheduler thread targets 10 seconds between snapshots. Both threads
start and complete their first sample before model launch and take an additional
boundary snapshot after exit. Scheduler latency does not block the memory
thread. Every scheduler snapshot records full qstat/pbsnodes responses, hostname,
exec_vnode, distinct job IDs, and their count. Repeated entries for a job's CPU
slots count once. The exact UUID/name inventory command is also recorded:
`nvidia-smi --query-gpu=uuid,name --format=csv`.

The harness defines the planned **sampled device-memory high-water** as the largest observed
`memory.used` MiB on each assigned GPU from launch through the post-exit boundary
sample. Before-launch samples are retained but excluded from that maximum.
The whole visible-GPU inventory is retained, including unassigned GPUs if
nvidia-smi exposes them; only the four observed assigned UUIDs determine the
busiest-card result. This counter describes framebuffer occupancy as documented
by [NVIDIA nvidia-smi](https://docs.nvidia.com/deploy/nvidia-smi/index.html#fb-memory-usage).

The summary is designed to report separately:

- Per visible GPU: peak MiB, reported memory.total, peak timestamp, peak/reported-total, and peak/32768 MiB (nominal 32 GiB). The queried total accounts for what the driver actually exposes; “32 GB V100” is the PBS resource name, not a promise of exactly 32,000,000,000 usable bytes.
- Per rank: the exec-preserved PID, observed GPU UUID, maximum **process-accounted** used_gpu_memory MiB, and the **whole assigned GPU's** peak MiB. The latter is explicitly not relabeled as a process-only measurement.
- Busiest assigned GPU: its UUID, whole-card peak and both fractions. It is a maximum, not a sum of four asynchronous peaks.
- H-to-G differences: signed `G-H` for every matched rank/UUID's board and process peaks, plus the difference between the two arms' busiest-board peaks. The busiest UUIDs themselves can differ and are retained. A changed rank/GPU mapping or exec_vnode prevents an accepted difference.

The PID-matched process counter can omit/differently attribute managed pages;
its sum need not equal board usage. The board counter includes migrated managed
pages, explicit device allocations, contexts, driver/background occupancy and
any other consumer. It excludes managed pages currently on the host. Therefore
neither counter is a managed virtual-allocation total or C's source ledger.
C's combo ledger is 212,214,000 bytes on ranks 0/2 and 207,969,720 on ranks 1/3,
**source-derived, not measured device use**; see the separate ledger derivation.

Finite sampling misses short peaks. Queries themselves take time and GPU/process
queries are not simultaneous. The full series and maximum observed gap during
each launch must be reviewed; the target interval is not a latency guarantee.
No time interpolation, extrapolated maximum or cudaMalloc-ledger interpretation
is supplied. H/G's single sequence controls the binary base and shared initial
state but does not quantify run-to-run spread, order effects, or cache/migration
history. Monitoring itself adds host work. These runs provide no R7 performance
result and no proof that all of C and Noah-MP's managed pages were simultaneously
on-device at one instant.

H contains Noah-MP already, supplying the baseline for ABC23's occupancy effect.
The difference cannot uniquely isolate C: A/B/C all change, H uses the same
staging shapes transiently, allocator caching can retain memory, and arm peaks
can occur at different times. A zero or negative G-H is a possible observation,
not evidence that C allocated zero bytes. The ~366 MB Noah-MP number remains an
earlier expectation from the plan; it is never added to a ledger to fabricate a
measured peak.

## Outputs and failure interpretation

A fresh results directory contains `summary.json`, `input_pins.json`, per-job
TMPDIR/cache directories, and `ideal/`, `H/`, `G/`. Each run directory retains
launch.log, all RSL/model outputs, memory.jsonl, scheduler.jsonl, ranks/rank.*.json,
and an immutable attempt.json marker initially stating PARTIAL. There is no
comparator or R7/R8 packet generator in this harness. Retain the PBS output too.

summary.json is reserved before external queries and checkpointed before model
attempts and after each outcome. Top-level partial=true and requirement_2=OPEN
are the initial state. H/G begin as NOT_RUN; an interrupted attempt stays partial
until an actual completed result is recorded. No prior summary is overwritten.

For an arm, COMPLETE requires rc=0, SUCCESS COMPLETE WRF in rsl.error.0000,
samples taken while the process was running, complete telemetry and scheduler
visibility, one stable exec_vnode, and four distinct PID/UUID assignments on V100
cards with approximately 32 GiB capacity. PARTIAL preserves observed peaks with
errors and measurement_usable=false. An unavailable per-process counter stays
null, never zero. An unchanged, nonzero model rc cannot become a usable peak.

CONTAMINATED denotes otherwise complete observations with more than one PBS job
on the node or a foreign compute PID on an assigned GPU; measurement_usable=false
and no accepted H/G difference is produced. A different job on other GPUs is
conservatively flagged as node co-tenancy too. Unknown/denied scheduler visibility
is PARTIAL, not an assertion of exclusivity. Ten-second scheduler polling can
miss shorter co-tenancy, and compute queries do not enumerate all graphics or
system consumers; exclusivity plus both records improves detection but is not
continuous proof of isolation.

A timeout terminates the launch process group, then kills it if necessary after
10 seconds. Query failures/timeouts and model failures are retained. A hard PBS
kill/SIGKILL cannot guarantee a final write or terminal line: the pre-launch
PARTIAL checkpoint and retained attempt/time-series files are the evidence,
not an implied successful partial peak. If validation fails before a result
directory is reserved, the failure appears in terminal/PBS output only.

Only two complete, uncontaminated arms with stable mapping/inputs yield
`status=MEASURED_SAMPLED`, runner exit 0, and
`requirement_2=SAMPLED_OBSERVATION_REQUIRES_REVIEW`. This is an operational
observation awaiting human review, not an R6/R8 pass. Other campaign outcomes
exit 1 and leave requirement_2=OPEN. The grep-able terminal format is:

```text
R6_MEMORY status=<status> H_peak_MiB=<value-or-None> G_peak_MiB=<value-or-None> delta_G_minus_H_MiB=<value-or-None> partial=<true|false> summary=<absolute-path>
```

The completed job's `summary.json` and supporting series have now been reviewed
in [R6_RESULTS.md](R6_RESULTS.md), closing requirement 2 for this fixture under
the stated sampled-occupancy definition. The raw runner handoff state
`SAMPLED_OBSERVATION_REQUIRES_REVIEW` is preserved in job evidence.
The historical offline validation below establishes syntax, available inputs,
hash gates and selected reporting behavior only; its dry-run `requirement_2=OPEN`
output is not the status of the reviewed job.

## Offline acceptance actually executed

From the authorized packet directory, these exact acceptance commands were run:

```bash
bash -n r6/measure_r6.pbs                      ; echo "pbs_syntax_exit=$?"
python3 -m py_compile r6/measure_r6.py         ; echo "py_compile_exit=$?"
python3 r6/measure_r6.py --dry-run             ; echo "dryrun_exit=$?"
```

--dry-run validates all on-disk input paths and all three binary hashes, prints
the planned MPI/query commands and cadence, and returns without launching any
model, query, compiler or GPU command, without PBS_JOBID and without creating an
output directory. DRY_RUN_RESULTS is an output template, not a required existing
input. Its printed interpreter is the interpreter running that dry run; a PBS
run records its actual interpreter and unique output paths. mpiexec/nvidia-smi
availability is checked after module loading in real mode, not required to query
a GPU in dry mode. PBS query executable paths are checked as files in dry mode.

Verbatim captured output, also retained in [acceptance_output.txt](acceptance_output.txt):

```text
pbs_syntax_exit=0
py_compile_exit=0
R6_HASH_OK arm_h 92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H
R6_HASH_OK arm_g 673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G
R6_HASH_OK ideal c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/ideal.exe
R6_INPUTS_OK paths=96 support_files=85 fixture=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/fixtures/combo_2x2
R6_DRY_RUN output_template=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/DRY_RUN_RESULTS (future output; no files created)
R6_COMMAND cwd=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/DRY_RUN_RESULTS/ideal mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/gpu_bind_pbs.sh /glade/u/apps/casper/25.10/opt/view/bin/python3 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/measure_r6.py --rank-exec /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/ideal.exe --rank-dir /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/DRY_RUN_RESULTS/ideal/ranks
R6_COMMAND cwd=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/DRY_RUN_RESULTS/H mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/gpu_bind_pbs.sh /glade/u/apps/casper/25.10/opt/view/bin/python3 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/measure_r6.py --rank-exec /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.H --rank-dir /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/DRY_RUN_RESULTS/H/ranks
R6_COMMAND cwd=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/DRY_RUN_RESULTS/G mpiexec -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/gpu_bind_pbs.sh /glade/u/apps/casper/25.10/opt/view/bin/python3 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/measure_r6.py --rank-exec /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G --rank-dir /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/DRY_RUN_RESULTS/G/ranks
R6_QUERY hostname
R6_QUERY /opt/pbs/bin/qstat -f -F json '${PBS_JOBID}'
R6_QUERY /opt/pbs/bin/pbsnodes -F json '${HOSTNAME_SHORT}'
R6_QUERY nvidia-smi --query-gpu=uuid,name --format=csv
R6_QUERY nvidia-smi --query-gpu=uuid,name,memory.total,memory.used --format=csv,noheader,nounits
R6_QUERY nvidia-smi --query-compute-apps=gpu_uuid,pid,used_gpu_memory --format=csv,noheader,nounits
R6_SAMPLING interval_seconds=0.5 scheduler_interval_seconds=10 window=before-launch-through-exit full_series=memory.jsonl,scheduler.jsonl units=MiB managed=true NVCOMPILER_ACC_NOTIFY=0
R6_ESTIMAND max sampled memory.used per assigned GPU; per-rank process accounting and assigned-GPU totals separate; delta=G-H; missed transients possible
R6_DRY_RUN=OK requirement_2=OPEN model_launched=false
dryrun_exit=0
```

## Hash gate negative control actually executed

A copy of preserved H was made with Python shutil.copy2 into a tempfile.mkdtemp
**under r6**, and one byte `b'X'` was appended to the copy. Nothing under
arms/binaries was changed. The path override does not disable the expected hash.
The exact rejection command was:

```bash
python3 r6/measure_r6.py --dry-run --arm-h /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/hash_negative.o8b6pbx_/wrf.exe.H.perturbed
```

The Python subprocess return code was printed as negative_hash_exit. Verbatim
output, also retained in [negative_hash_output.txt](negative_hash_output.txt):

```text
R6_RUN_FAILED: arm_h SHA256 mismatch: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/hash_negative.o8b6pbx_/wrf.exe.H.perturbed
expected 92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373
actual   ce575106ec6308f1c78815e1af85f7a39929d90d4321eed18df64079b94a17c8
negative_hash_exit=1
```

The perturbed binary is retained at
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge/r6/hash_negative.o8b6pbx_/wrf.exe.H.perturbed`.
Its name is also stored in negative_copy_path.txt. The dry run exited 1 and
printed both digests, demonstrating that the gate can fail. Do not use this copy
for a PBS measurement.

Additional offline checks use only synthetic records, no subprocess model or
GPU queries: `PYTHONDONTWRITEBYTECODE=1 python3 r6/offline_checks.py` exercises
successful aggregation, signed differences, nonzero/missing model rc, missing
completion markers, missing telemetry, missing scheduler visibility, co-tenancy,
foreign GPU PIDs, GPU collisions, unavailable process counters, baseline
exclusion, and distinct-job counting. These reporting controls supplement the
required hash negative control; they are not runtime measurements.

The source-only command `python3 r6/derive_ledger.py` emitted source_ledger.json;
it reproduces all 91 names/shapes and the exact reference byte count. Neither
this command nor Python bytecode syntax compilation invokes a Fortran compiler.
All generated bytecode and negative-control artifacts remain inside r6.

All 10 synthetic tests passed, exit 0; verbatim output is retained in
[offline_checks_output.txt](offline_checks_output.txt).
