# BIN_DIR update verification

Both jobs now require an absolute BIN_DIR. The shared staging helper runs sha256sum -c SHA256SUMS in that directory, checks build.ok SHA against wrf.exe, checks the local copy, and records TRACK/SHA/BASELINE_SHA in binary.txt and the job log. WRF_PROF=0, WRF_PROF_SYNC=0, and WRF_NVTX=1 remain set.

S2 has the older CAND/CAND_SHA/BASE_SHA manifest. The aliases are accepted only for its exact directory, logged explicitly, and recorded in binary.txt. Other build directories require the phase-18 manifest fields.

## PBS script diffs

```diff
--- a/n2_idle_budget.pbs
+++ b/n2_idle_budget.pbs
@@ -8,21 +8,28 @@
 #PBS -o /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/logs/n2_idle_budget.pbs.log
 # namelist.input has one quilt rank: match run_a100.pbs (-n 5), not the
 # unquilted namelist.input.7day / run_7day.pbs pairing (-n 4).
-# DRYRUN=1 stages both cases, verifies binary hashes and records exact commands.
+# BIN_DIR is required (absolute; wrf.exe, SHA256SUMS, build.ok).
+# DRYRUN=1 stages both cases and runs the hash and NVTX-marker preflights.
 set -euo pipefail
 ROOT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
 W="$ROOT/diagnostics/phase18_full_optimization_20260923/measure/nsys"
 JOB_KIND=n2_idle_budget
 source "$W/profile_common.sh"
 job_init
+preflight_rc=0
 for resolution in 5km 2.5km; do
     minutes=20
     [[ $resolution != 5km ]] || minutes=40
     stage_case "$resolution" budget "$minutes" 5
     if [[ ${DRYRUN:-0} == 1 ]]; then
-        echo "DRYRUN_STOP $resolution: staged, no mpiexec or nsys executed"
+        if binary_preflight; then
+            echo "DRYRUN_STOP $resolution: preflight passed, no mpiexec or nsys executed"
+        else
+            preflight_rc=1
+        fi
         continue
     fi
+    binary_preflight
     run_environment
     "${MPI_CMD[@]}" > wrf.log 2>&1
     check_run
@@ -33,3 +40,4 @@
         --expect-ranks 4 --out "$W/results/${resolution}_budget.md"
     cp "$W/results/${resolution}_budget.md" "$D/analysis/${resolution}_budget.md"
 done
+exit "$preflight_rc"
```

```diff
--- a/n1_1km_jump.pbs
+++ b/n1_1km_jump.pbs
@@ -9,6 +9,8 @@
 # Cold start as in regime_probe.pbs: adaptive, 2020-07-15_00, 20 simulated min.
 # Capture startup on every compute rank; analyze only steps 1-12 and require all 12.
 # UVM instrumentation is for ranking/attribution; observed inflation is 2.18x-9x.
+# BIN_DIR is required (absolute; wrf.exe, SHA256SUMS, build.ok).
+# DRYRUN=1 stages the run and runs the hash and NVTX-marker preflights.
 set -euo pipefail
 ROOT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
 W="$ROOT/diagnostics/phase18_full_optimization_20260923/measure/nsys"
@@ -16,8 +18,9 @@
 source "$W/profile_common.sh"
 job_init
 stage_case 1km jump 20 4
+binary_preflight
 if [[ ${DRYRUN:-0} == 1 ]]; then
-    echo 'DRYRUN_STOP 1km: staged, no mpiexec, nsys or GPU sampler executed'
+    echo 'DRYRUN_STOP 1km: preflight passed, no mpiexec, nsys or GPU sampler executed'
     exit 0
 fi
 run_environment
```

## Commands executed

```bash
bash -n n2_idle_budget.pbs && bash -n n1_1km_jump.pbs && echo SYNTAX_OK
bash test/run_acceptance.sh > test/bin_dir_update/acceptance.log 2>&1
```

The acceptance script ran these dry-run cases (with the exit codes asserted):

```bash
BIN_DIR=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase17_surface_driver_port_20260920/bin_S2 DRYRUN=1 PBS_JOBID=dryA_bin_dir bash n2_idle_budget.pbs
BIN_DIR=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase17_surface_driver_port_20260920/bin_S2 DRYRUN=1 PBS_JOBID=dryB_bin_dir bash n1_1km_jump.pbs
env -u BIN_DIR DRYRUN=1 PBS_JOBID=missing_bin_n2_idle_budget bash n2_idle_budget.pbs
env -u BIN_DIR DRYRUN=1 PBS_JOBID=missing_bin_n1_1km_jump bash n1_1km_jump.pbs
```

## Verification outputs

```text
SYNTAX_OK
rcA=1 (expected 1: S2 lacks NVTX markers)
rcB=1 (expected 1: S2 lacks NVTX markers)
MISSING_BIN_DIR n2_idle_budget: rc=1 (expected 1)
MISSING_BIN_DIR n1_1km_jump: rc=1 (expected 1)
MARKER_FIXTURE_OK: arbitrary verified SHA accepted; marker bytes detected; fixture not executed
REJECTION_OK metadata_mismatch: build.ok SHA mismatch
REJECTION_OK checksum_mismatch: checksum verification failed
REJECTION_OK missing_track: missing required TRACK=
REJECTION_OK legacy_outside_S2: missing required TRACK=
REJECTION_OK bin: must be an absolute
REJECTION_OK: staged hash mismatch rejected before marker check
BINARY_PARAMETER_CHECKS_OK
PHASE15_COPIES_UNCHANGED
BUDGET_OK /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/test/real_budget.md: ranks=1 steps=8 ordinary=7 radiation=1
JUMP_OK /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/test/real_jump.md: ranks=1 steps=8 early_rank_steps=3 late_rank_steps=4 kernels=432 migration_locations=154
REAL_SQL_CHECKS_OK: 8 steps; kernels, UVM bytes/counts, faults, scalar copies, sync calls, budget partition
STAGE_OK 5km: start=2020-07-15_00:00:00 minutes=40 ranks=5 history=40 hash=OK TRACK=S2 binary.txt=OK isolation=OK
STAGE_OK 2.5km: start=2020-07-15_00:00:00 minutes=20 ranks=5 history=20 hash=OK TRACK=S2 binary.txt=OK isolation=OK
STAGE_OK 1km: start=2020-07-15_00:00:00 minutes=20 ranks=4 history=60 hash=OK TRACK=S2 binary.txt=OK isolation=OK
MARKDOWN_OK test/real_budget.md: 9160 bytes
MARKDOWN_OK test/real_jump.md: 9966 bytes
ACCEPTANCE_CHECKS_OK
acceptance_exit=0
```

S2 marker failure (same for all three staged cases):

```text
FAILED: the selected binary lacks phase-15 timestep instrumentation.
Binary: /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/measure/nsys/runs/dryB_bin_dir/1km/wrf.exe
SHA256: d417be8d5f956d71e4efbc956f36c10c35e940cf7ed33dba1ccbed09336d7be4
Missing markers: WRF_NVTX, solve_em_step
Setting WRF_NVTX=1 cannot enable instrumentation absent from this executable.
Set BIN_DIR to an NVTX-instrumented build with complete timestep ranges.
Stopped before mpiexec/nsys; staged inputs have been retained.
JOB_END job=dryB_bin_dir kind=n1_1km_jump status=1
```

Missing-parameter usage message:

```text
Usage: BIN_DIR=/absolute/build/bin DRYRUN=1 PBS_JOBID=dry bash n2_idle_budget.pbs
BIN_DIR is required and must be absolute; it must contain wrf.exe, SHA256SUMS and build.ok.
```

Example staged binary.txt:

```text
BIN_DIR=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase17_surface_driver_port_20260920/bin_S2
TRACK=S2
SHA=d417be8d5f956d71e4efbc956f36c10c35e940cf7ed33dba1ccbed09336d7be4
BASELINE_SHA=adf1584708903e9db8c73c03990ad75dc83335887c85aa73e7cd921b2121bbcd
MANIFEST_FORMAT=legacy_S2:CAND/CAND_SHA/BASE_SHA
```

The expected PROF_nvtx build was not yet available during verification. The positive marker test used clearly labeled, non-executable fixture bytes with a different verified SHA; the fixture was never executed. It validates marker/hash handling, not a completed WRF build.

No jobs were submitted. No mpiexec, nsys capture, or WRF execution was performed. All new files are inside this workspace, and no files were deleted, renamed, or moved.
