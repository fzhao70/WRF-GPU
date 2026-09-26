# Verification and handoff

**Status: local acceptance checks pass; live measurement remains blocked by missing timestep instrumentation in the required S2 binary.**

No PBS submission, WRF execution, or nsys profiling session was performed. No files outside this workspace were created. No existing files were deleted, renamed, or moved.

## Files created

`n2_idle_budget.pbs`, `n1_1km_jump.pbs`, `summarize_budget.py`, `summarize_jump.py`, `analyze_nsys.py` (unchanged phase-15 copy), `analyze_steps.py` (unchanged phase-15 copy), `profile_common.sh`, `stage_run.py`, `trace_common.py`, `check_step_markers.py`, `README.md`, `VERIFICATION.md`, `test/run_acceptance.sh`, `test/verify_real.py`.

Generated artifacts are retained under `runs/dryA/{5km,2.5km}/`, `runs/dryB/1km/`, `logs/dryA/`, `logs/dryB/`, and `test/` (including phase-15 analysis JSON/CSV, Markdown reports, diffs and verification logs). `results/` is reserved for the requested new measurements and contains no fabricated measurement results.

## Usage

```bash
DRYRUN=1 PBS_JOBID=dryA bash n2_idle_budget.pbs
DRYRUN=1 PBS_JOBID=dryB bash n1_1km_jump.pbs
python3 summarize_budget.py --help
python3 summarize_jump.py --help
bash test/run_acceptance.sh
```

The jobs currently stop before mpiexec on a live invocation because the exact required binary lacks timestep markers. The unresolved choice is an instrumented binary with a different hash or an explicitly approved approximate OpenACC boundary method. Approximate boundaries have not been substituted.

## Exact staged launch commands

The following blocks are copied verbatim from each cmdline.txt. Bash escaping of commas is intentional. Each file shows the MPI launch and all four per-rank nsys invocations after the production GPU binding wrapper.

### 5km: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/dryA/5km/cmdline.txt

```bash
# Working directory: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/dryA/5km
export WRF_NGPU=4 WRF_PROF=0 WRF_PROF_SYNC=0 WRF_NVTX=1
unset WRF_NVTX_CAPTURE
mpiexec --bind-to core --map-by slot -n 5 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_5km_derecho_4a100/gpu_bind_pbs.sh ./nsys_rank.sh ./wrf.exe > wrf.log 2>&1
# Rank 0, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi\,osrt --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --output ./traces/rank0 ./wrf.exe 
# Rank 1, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi\,osrt --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --output ./traces/rank1 ./wrf.exe 
# Rank 2, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi\,osrt --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --output ./traces/rank2 ./wrf.exe 
# Rank 3, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi\,osrt --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --output ./traces/rank3 ./wrf.exe 
# Rank 4 (quilting): exec ./wrf.exe; no profiler.
```

### 2.5km: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/dryA/2.5km/cmdline.txt

```bash
# Working directory: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/dryA/2.5km
export WRF_NGPU=4 WRF_PROF=0 WRF_PROF_SYNC=0 WRF_NVTX=1
unset WRF_NVTX_CAPTURE
mpiexec --bind-to core --map-by slot -n 5 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_2.5km_derecho_4a100/gpu_bind_pbs.sh ./nsys_rank.sh ./wrf.exe > wrf.log 2>&1
# Rank 0, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi\,osrt --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --output ./traces/rank0 ./wrf.exe 
# Rank 1, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi\,osrt --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --output ./traces/rank1 ./wrf.exe 
# Rank 2, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi\,osrt --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --output ./traces/rank2 ./wrf.exe 
# Rank 3, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi\,osrt --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --output ./traces/rank3 ./wrf.exe 
# Rank 4 (quilting): exec ./wrf.exe; no profiler.
```

### 1km: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/dryB/1km/cmdline.txt

```bash
# Working directory: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/dryB/1km
export WRF_NGPU=4 WRF_PROF=0 WRF_PROF_SYNC=0 WRF_NVTX=1
unset WRF_NVTX_CAPTURE
mpiexec --bind-to core --map-by slot -n 4 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_1km_derecho_4a100/gpu_bind_pbs.sh ./nsys_rank.sh ./wrf.exe > wrf.log 2>&1
# Rank 0, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true --output ./traces/rank0 ./wrf.exe 
# Rank 1, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true --output ./traces/rank1 ./wrf.exe 
# Rank 2, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true --output ./traces/rank2 ./wrf.exe 
# Rank 3, after the production GPU binding wrapper:
nsys profile --trace=cuda\,nvtx\,openacc\,mpi --mpi-impl=openmpi --sample=none --cpuctxsw=none --cuda-event-trace=false --stats=false --force-overwrite=false --cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true --output ./traces/rank3 ./wrf.exe
```

## Actual diff -u output against source templates

### 5km

```diff
--- /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_5km_derecho_4a100/namelist.input	2026-09-21 10:40:45.000000000 -0600
+++ runs/dryA/5km/namelist.input	2026-09-23 17:10:17.000000000 -0600
@@ -1,7 +1,7 @@
  &time_control
  run_days                            = 0,
  run_hours                           = 0,
- run_minutes                         = 20,
+ run_minutes                         = 40,
  run_seconds                         = 0,
  start_year                          = 2020, 2020, 2020, 2020
  start_month                         = 07,   08,   08, 08,
@@ -9,8 +9,12 @@
  start_hour                          = 00,   00,   00, 00,
  end_year                            = 2020, 2021, 2021, 2021
  end_month                           = 07,   09,   09, 09,
- end_day                             = 22,   01,   01, 01,
+ end_day                             = 15,   01,   01, 01,
  end_hour                            = 00,   00,   00, 00,
+ start_minute                        = 0,
+ start_second                        = 0,
+ end_minute                          = 40,
+ end_second                          = 0,
  interval_seconds                    = 21600
  input_from_file                     = .true.,.true.,.true.,.true.,
  ! Output frequency matches the reference CPU namelist exactly
@@ -21,7 +25,9 @@
  ! (1.15545 s/step on 4xV100 job 5950438, 1.00787 on 4xA100 job 7499011) were taken with
  ! history_interval=20, which put one write inside the window.  They are not comparable to
  ! anything measured with this file.
- history_interval                    = 60,  360,   360, 360,
+ history_interval                    = 40,  360,   360, 360,
+ history_begin                       = 40,
+ history_end                         = 40,
  frames_per_outfile                  = 4, 1, 1, 1,
  restart                             = .false.,
  restart_interval                    = 14400,
```

### 2.5km

```diff
--- /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_2.5km_derecho_4a100/namelist.input	2026-09-21 10:40:45.000000000 -0600
+++ runs/dryA/2.5km/namelist.input	2026-09-23 17:10:18.000000000 -0600
@@ -9,8 +9,12 @@
  start_hour                          = 00,   00,   00, 00,
  end_year                            = 2020, 2021, 2021, 2021
  end_month                           = 07,   09,   09, 09,
- end_day                             = 22,   01,   01, 01,
+ end_day                             = 15,   01,   01, 01,
  end_hour                            = 00,   00,   00, 00,
+ start_minute                        = 0,
+ start_second                        = 0,
+ end_minute                          = 20,
+ end_second                          = 0,
  interval_seconds                    = 21600
  input_from_file                     = .true.,.true.,.true.,.true.,
  ! Output frequency matches the reference CPU namelist exactly
@@ -21,7 +25,9 @@
  ! (1.15545 s/step on 4xV100 job 5950438, 1.00787 on 4xA100 job 7499011) were taken with
  ! history_interval=20, which put one write inside the window.  They are not comparable to
  ! anything measured with this file.
- history_interval                    = 60,  360,   360, 360,
+ history_interval                    = 20,  360,   360, 360,
+ history_begin                       = 20,
+ history_end                         = 20,
  frames_per_outfile                  = 4, 1, 1, 1,
  restart                             = .false.,
  restart_interval                    = 14400,
```

### 1km

```diff
--- /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_1km_derecho_4a100/namelist.input.7day	2026-09-23 10:01:34.000000000 -0600
+++ runs/dryB/1km/namelist.input	2026-09-23 17:10:18.000000000 -0600
@@ -1,21 +1,25 @@
  &time_control
  run_days                            = 0,
- run_hours                           = @SEG_HOURS@,
- run_minutes                         = 0,
+ run_hours                           = 0,
+ run_minutes                         = 20,
  run_seconds                         = 0,
- start_year                          = @SY@, 2020, 2020, 2020
- start_month                         = @SM@,   08,   08, 08,
- start_day                           = @SD@,   01,   01, 01,
- start_hour                          = @SH@,   00,   00, 00,
+ start_year                          = 2020, 2020, 2020, 2020
+ start_month                         = 07,   08,   08, 08,
+ start_day                           = 15,   01,   01, 01,
+ start_hour                          = 00,   00,   00, 00,
  end_year                            = 2020, 2021, 2021, 2021
  end_month                           = 07,   09,   09, 09,
- end_day                             = 22,   01,   01, 01,
+ end_day                             = 15,   01,   01, 01,
  end_hour                            = 00,   00,   00, 00,
+ start_minute                        = 0,
+ start_second                        = 0,
+ end_minute                          = 20,
+ end_second                          = 0,
  interval_seconds                    = 21600
  input_from_file                     = .true.,.true.,.true.,.true.,
  history_interval                    = 60,  360,   360, 360,
  frames_per_outfile                  = 4, 1, 1, 1,
- restart                             = @RESTART@,
+ restart                             = .false.,
  restart_interval                    = 720,
 
  write_hist_at_0h_rst                = .true.,
```

## Acceptance output

Complete log: `test/acceptance.log`. The key lines are:

```text
SYNTAX_OK
rcA=0
rcB=0
PHASE15_COPIES_UNCHANGED
RANK 0: steps=8 budget_max_error_s=0 cpu_faults=9781 gpu_faults=112111 fault_tables_absent=[]
NSYS_ANALYSIS_COMPLETE test/real_analysis/real_phase15.summary.json
BUDGET_OK /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/test/real_budget.md: ranks=1 steps=8 ordinary=7 radiation=1
JUMP_OK /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/test/real_jump.md: ranks=1 steps=8 early_rank_steps=3 late_rank_steps=4 kernels=432 migration_locations=154
REAL_SQL_CHECKS_OK: 8 steps; kernels, UVM bytes/counts, faults, scalar copies, sync calls, budget partition
STAGE_OK 5km: start=2020-07-15_00:00:00 minutes=40 ranks=5 history=40 hash=OK isolation=OK
STAGE_OK 2.5km: start=2020-07-15_00:00:00 minutes=20 ranks=5 history=20 hash=OK isolation=OK
STAGE_OK 1km: start=2020-07-15_00:00:00 minutes=20 ranks=4 history=60 hash=OK isolation=OK
MARKDOWN_OK test/real_budget.md: 9160 bytes
MARKDOWN_OK test/real_jump.md: 9966 bytes
ACCEPTANCE_CHECKS_OK
```

## Summarizer test tables

Fixture: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase15_nsight_20260917/jobs/7517012.desched1/traces_g4_rad_uvm/rank0.sqlite` (read-only, eight captured model steps 21–28). No synthetic SQLite was needed. These are historical data, not new S2 or 1 km measurements.

Budget fixture (`--step-offset 20`): seven ordinary steps and one radiation step. Rule: discard model steps 1–3 and classify radiation only when wall time exceeds twice the retained median. Full report: `test/real_budget.md`.

| Component | Mean seconds / rank / step | % of step |
| --- | --- | --- |
| Step wall | 0.606860 | 100.000 |
| gpu_busy | 0.236327 | 38.943 |
| copy activity (overlapping subtotal) | 0.045940 | 7.570 |
| idle_in_mpi | 0.157473 | 25.949 |
| idle_in_cuda_sync | 0.016193 | 2.668 |
| idle_in_cuda_launch | 0.013354 | 2.201 |
| idle_in_cuda_other | 0.009256 | 1.525 |
| idle_in_host | 0.174258 | 28.715 |

| Rank | Steps | Kernel launches/step | Explicit DtoH &lt;1024 B calls/step | CUDA sync calls/step | OpenACC waits/step | Sync operations/step (nested removed) |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 7 | 3199.000 | 10.000 | 6476.000 | 4488.000 | 6476.000 |

Jump fixture uses `--allow-partial` and explicitly labels its eight historical capture ordinals. The production job requires 12 and never passes this fixture option. Full report: `test/real_jump.md`.

| Step | Rank | Wall s | Sum kernel s | Launches | UVM HtoD B | HtoD count | UVM DtoH B | DtoH count | GPU page faults | CPU page faults |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 0 | 0.548525 | 0.221433 | 3199 | 263757824 | 7263 | 259710976 | 2376 | 9768 | 943 |
| 2 | 0 | 0.647119 | 0.207450 | 3199 | 269422592 | 7511 | 258342912 | 2363 | 9281 | 946 |
| 3 | 0 | 0.511490 | 0.217823 | 3199 | 262135808 | 7354 | 260411392 | 2348 | 11669 | 935 |
| 4 | 0 | 0.714636 | 0.208216 | 3199 | 268468224 | 7374 | 259125248 | 2367 | 11974 | 948 |
| 5 | 0 | 4.304244 | 3.650416 | 4876 | 484741120 | 11979 | 478334976 | 7156 | 30643 | 3217 |
| 6 | 0 | 0.609127 | 0.218395 | 3199 | 260571136 | 7318 | 261353472 | 2353 | 12594 | 934 |
| 7 | 0 | 0.535186 | 0.212034 | 3199 | 242368512 | 6874 | 255143936 | 2279 | 11904 | 924 |
| 8 | 0 | 0.681941 | 0.221865 | 3199 | 265420800 | 7564 | 259006464 | 2355 | 14278 | 934 |

Independent SQL verification:

```text
STEP 1: launches=3199 scalar=10 cuda_sync=6476 acc_wait=4488 SQL_MATCH
STEP 2: launches=3199 scalar=10 cuda_sync=6476 acc_wait=4488 SQL_MATCH
STEP 3: launches=3199 scalar=10 cuda_sync=6476 acc_wait=4488 SQL_MATCH
STEP 4: launches=3199 scalar=10 cuda_sync=6476 acc_wait=4488 SQL_MATCH
STEP 5: launches=4876 scalar=5883 cuda_sync=9947 acc_wait=7959 SQL_MATCH
STEP 6: launches=3199 scalar=10 cuda_sync=6476 acc_wait=4488 SQL_MATCH
STEP 7: launches=3199 scalar=10 cuda_sync=6476 acc_wait=4488 SQL_MATCH
STEP 8: launches=3199 scalar=10 cuda_sync=6476 acc_wait=4488 SQL_MATCH
REAL_SQL_CHECKS_OK: 8 steps; kernels, UVM bytes/counts, faults, scalar copies, sync calls, budget partition
```

## Assumptions and limitations

- A uses -n 5, matching the requested namelist.input and its one quilting rank. The distinct unquilted 7-day templates use -n 4; B matches that layout.
- Current adaptive and physics settings are retained. A suppresses initial history using history_begin; B keeps the probe's initial output and 60-minute history interval.
- Budget percentages use a common mean traced wall-time denominator; copy activity is already part of GPU busy.
- Counts use half-open step intervals and event starts. Scalar copies exclude UVM. Raw CUDA/OpenACC sync counts and a nested-interval-deduplicated count are both shown.
- Migration associations use same-process address/timing evidence and are labeled as associations. Ambiguous/unattributed bytes and missing measurements remain visible.
- Profiling inflation (2.18x–9x in this project) prevents interpreting these as clean absolute timings.
- S2 cannot produce the solve_em_step NVTX ranges the unchanged analyzer requires. WRF_NVTX=1 has no effect when its instrumentation was not built into the executable.

## Full preflight error (exit 1)

```text
FAILED: the required S2 binary lacks phase-15 timestep instrumentation.
Binary: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/dryA/5km/wrf.exe
SHA256: d417be8d5f956d71e4efbc956f36c10c35e940cf7ed33dba1ccbed09336d7be4 (matches the required binary)
Missing markers: WRF_NVTX, solve_em_step
Setting WRF_NVTX=1 cannot enable instrumentation absent from this executable.
Exact per-step analysis needs an instrumented executable; alternatively, explicitly
authorize approximate OpenACC-derived boundaries while retaining this binary.
Stopped before mpiexec/nsys; staged inputs have been retained.
```
