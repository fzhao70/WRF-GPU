# Phase-18 Nsight measurements

Both jobs require **`BIN_DIR`, an absolute directory containing `wrf.exe`, `SHA256SUMS`, and `build.ok`**. Staging runs `sha256sum -c SHA256SUMS` inside that directory, requires the phase-18 `TRACK=`, `SHA=`, and `BASELINE_SHA=` metadata, and verifies that `SHA=` matches the executable and its checksum entry. Each local copy is hash-checked again. `TRACK` and `SHA` are printed in the job log and recorded with `BIN_DIR` and `BASELINE_SHA` in each run's `binary.txt` and `stage.json`.

The expected instrumented build is `diagnostics/phase18_full_optimization_20260923/tracks/PROF_nvtx/bin`. Both live runs and dry runs check the staged binary for `WRF_NVTX` and `solve_em_step` markers before proceeding. Missing markers produce exit 1 while retaining staged inputs. The budget uses `WRF_PROF=0`, `WRF_PROF_SYNC=0`, and `WRF_NVTX=1`; synchronized profiling would change the idle budget. No inferred step boundaries are used.

The phase-17 S2 directory is the negative verification control. Its older `build.ok` has `CAND`, `CAND_SHA`, and `BASE_SHA` instead of the phase-18 names. Only for that exact directory, these fields are normalized to `TRACK`, `SHA`, and `BASELINE_SHA`, with the alias mapping logged and recorded. Its checksum/provenance checks pass, then the marker check correctly fails. Other directories must use the phase-18 format written by `infra/build_tree.pbs`.

No PBS job was submitted and neither WRF nor an Nsight profiling session was run here. Everything created is under this directory; no original case, patch, export or existing file was deleted, renamed or moved.

## Files and usage

- `n2_idle_budget.pbs`: sequential 5 km / 40 min and 2.5 km / 20 min runs; 2 h allocation; all four compute ranks profiled; the quilting rank bypasses nsys.
- `n1_1km_jump.pbs`: 1 km cold start at 2020-07-15 00:00, 20 simulated minutes using the probe's adaptive 7-day template; 1 h allocation; four ranks, UVM fault flags, memory sampling every 500 ms. Summarizes exactly the first 12 complete step ranges and rejects insufficient coverage.
- `summarize_budget.py`, `summarize_jump.py`: standard-library/SQLite readers. `trace_common.py` provides shared read-only schema handling and call counting.
- `analyze_nsys.py`, `analyze_steps.py`: byte-identical copies of the phase-15 scripts (verified with `cmp`).
- `profile_common.sh`, `stage_run.py`, `check_step_markers.py`: shared staging, hash checks, rank wrappers, exports and the instrumentation check.
- `test/run_acceptance.sh`, `test/verify_real.py`, `test/verify_binary.py`: repeatable acceptance, independent SQL verification, and build-manifest/marker checks. `test/bin_dir_update/VERIFICATION.md` records this update's job diffs and verification outputs; `VERIFICATION.md` retains the original fixed-S2 verification record.

From this folder, after the instrumented build has completed:

```bash
qsub -v BIN_DIR=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/tracks/PROF_nvtx/bin n2_idle_budget.pbs
qsub -v BIN_DIR=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/tracks/PROF_nvtx/bin n1_1km_jump.pbs

export BIN_DIR=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923/tracks/PROF_nvtx/bin
DRYRUN=1 PBS_JOBID=dryA_prof bash n2_idle_budget.pbs
DRYRUN=1 PBS_JOBID=dryB_prof bash n1_1km_jump.pbs
python3 summarize_budget.py --help
python3 summarize_jump.py --help
bash test/run_acceptance.sh
```

Dry runs require no module loading, GPUs, mpiexec or nsys execution. They link inputs, copy and hash-check the executable, edit a regular local namelist, and write `binary.txt`, `cmdline.txt`, `namelist.diff`, `stage.json`, `SHA256SUMS`, and `nsys_rank.sh` in each staged directory, then run the marker preflight. A stages and checks both cases before returning the accumulated dry-run status. Without `BIN_DIR`, either job exits 1 with a usage message before staging. Repeating an unlaunched dry run preserves inputs and rewrites only its generated regular files; launched runs are refused. The scripts contain no file-deletion commands.

The intended live outputs are `results/5km_budget.md`, `results/2.5km_budget.md`, and `results/1km_jump.md`; these have not been fabricated from historical data. Historical verification reports are `test/real_budget.md` and `test/real_jump.md`. Raw reports, SQLite files and intermediate analyses stay under `runs/$PBS_JOBID/<case>/`; logs stay under `logs/`. Four exports run concurrently with a 600-second timeout and a 30-second kill grace, followed by SQLite integrity/activity validation to handle the phase-15 exporter hang.

## Configuration choices

The requested 5 km and 2.5 km `namelist.input` files have `nio_tasks_per_group=1`. They therefore use the matching `run_a100.pbs` launch with `-n 5` and the original case `gpu_bind_pbs.sh`; compute ranks 0–3 are profiled and rank 4 runs without nsys. The separate `run_7day.pbs` files use `-n 4` with different, unquilted 7-day templates. Using that rank count with the requested A templates would be inconsistent. B matches the probe's unquilted `-n 4` launch.

Current templates already enable adaptive stepping, despite stale fixed-step comments in some case scripts. Adaptive and all physics settings, including radiation, are preserved. A sets `history_begin=history_end=history_interval` to the run length, suppressing the initial history file and permitting only the final output. B retains the probe's `history_interval=60` and initial history write to preserve its initialization/memory behavior. All three start at 2020-07-15 00:00:00; d01 end dates are made consistent with the run duration. There is no restart within these short runs.

`namelist.output`, old logs, executables and output products are excluded from input linking, so a new model run cannot write through those links into an original case. All temporary/cache paths are inside the staged run. The executable is a regular copy, never a symlink.

## Analysis definitions

Budget classification excludes model steps 1–3 from both groups. Radiation means **wall time > 2 × the median of the remaining steps**, using the WRF rank-0 timing CSV when supplied. This is a heuristic, not an observed physics flag. The additive budget is exactly the unchanged analyzer's GPU busy union plus its five idle components. Copy activity is an overlapping subtotal, not independently measured copy-engine occupancy. Percentages divide each mean component by the same mean step wall, so the additive components sum to 100%.

Scalar readbacks are explicit DtoH copies of positive total size below 1024 bytes, deduplicated by process/correlation ID. UVM is excluded. Missing correlation IDs use activity starts and are reported; batched rows with unknown per-call size are excluded and counted in the limitations. Synchronization tables give raw CUDA Synchronize and OpenACC wait counts, as well as an outermost-interval count removing nested observations on the same thread. Counts are assigned by event start in half-open intervals; durations are clipped.

The jump comparison averages over all measured rank/step pairs in 1–3 and 5–12, including zero when a kernel is absent; it omits step 4 and retains radiation as requested. UVM directions are decoded from the export's enum labels. GPU fault counts sum `numberOfPageFaults`; CPU counts use explicit counts when available, otherwise event rows. Missing measurements are N/A. Transfers are attributed once using a same-process, preceding CPU fault at a migrated address, a unique active kernel, or an innermost OpenACC source interval. Temporal/address associations are labeled as such, and ambiguous/unattributed bytes remain visible. The byte partition is checked. No address map from another rank is used.

Nsight measurements in this project have shown 2.18×–9× inflation. Reports prominently limit their interpretation to ranking and attribution. GPU memory peaks cover the whole capture; the script does not pretend that nvidia-smi wall timestamps share the trace clock origin.

## Verification limits

A real, read-only fixture was found at `diagnostics/phase15_nsight_20260917/jobs/7517012.desched1/traces_g4_rad_uvm/rank0.sqlite`, so no synthetic SQLite was needed. It contains eight captured model steps (21–28), not a cold start. The budget test uses `--step-offset 20`; the jump test uses the explicit `--allow-partial` fixture option and labels the historical window. The production B job never passes that option. The independent SQL test checks launches, summed kernel time, both UVM directions and counts, both fault counts, scalar copies, sync calls, and the additive budget on every fixture step. It does not establish that the S2 binary has the missing timestep instrumentation.

`test/run_acceptance.sh` now requires both S2 dry runs to exit 1 specifically at the marker check, checks both missing-`BIN_DIR` usage failures, and verifies provenance in every staged case and job log. Manifest tests use clearly labeled non-executable fixture bytes to check arbitrary hashes and positive marker detection, plus checksum, metadata, and staged-hash rejection. These fixtures are never executed and do not stand in for an instrumented WRF run. All fixtures are retained under `test/bin_dir_update/`.
