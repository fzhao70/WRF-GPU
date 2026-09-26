Phase 18 palindrome A/B harness
==============================

`ab_job.pbs` generalizes the read-only phase 17 harness. It runs one node with
four A100 GPUs, five MPI ranks, and the original account, queue, resources and
three-hour walltime. No PBS jobs were submitted during development.

From this directory, validate staging on a login node:

```bash
DRYRUN=1 PBS_JOBID=my_dryrun \
  ARMS="npx=nml:$PWD/example_overrides/nproc_1x4.txt npy=nml:$PWD/example_overrides/nproc_4x1.txt" \
  bash ab_job.pbs
```

`ARMS` is a space-separated list of distinct `name=spec` entries; `base` is
reserved. Names use letters, digits, `_` and `-`, starting with a letter. Specs:

- `bin:/absolute/dir`: verified `wrf.exe`, `SHA256SUMS` and nonempty `build.ok`.
  A binary matching the baseline hash is rejected, including in combined arms.
- `nml:/absolute/file`: the fixed baseline binary with namelist overrides.
- `bin:/absolute/dir+nml:/absolute/file`: both changes.

Paths in `ARMS` must not contain whitespace. Each override line is `key = value`;
blank lines and lines starting with `!` or `#` are ignored. Keys must exist in the
case namelist with its leading-space formatting. Replacements preserve the key's
spacing and are verified with literal `grep`. The example decompositions use
scalar values with trailing commas, matching both cases' existing `2,` entries.
The harness forces `run_minutes=MINUTES` and all four `history_interval` values to
`MINUTES` after the arm overrides to retain the common timing/output window.
`overrides_applied.txt` records each replacement in application order;
`namelist.diff` compares the final copy with the case namelist.

`MINUTES` defaults to 40 and `CASE` to `real_case_5km_derecho_4a100`. An absolute
`CASE` can select `real_case_2.5km_derecho_4a100`. Every arm runs twice in palindrome
order. Logs are in `logs/ab.$PBS_JOBID`; passes are in `runs/$PBS_JOBID/pNN_arm`.
Dry runs validate hashes, copy binaries, stage every pass, and apply/check/diff
namelists. GPU/toolchain setup, MPI execution and output-dependent analysis are
skipped. Use a new job ID to retain earlier pass directories.

Both cases set `nio_tasks_per_group=1` and `nio_groups=1`. With `WRF_NGPU=4`,
`gpu_bind_pbs.sh` maps local ranks 0, 1, 2 and 3 to the four entries of the
incoming `CUDA_VISIBLE_DEVICES` list (default `0,1,2,3`). Rank 4 is the quilting
I/O server and shares the first listed GPU for its managed-memory CUDA context.
Each rank sees only its assigned GPU and sets `ACC_DEVICE_NUM=0` and
`NVCOMPILER_ACC_DEVICE_NUM=0`. The binder accepts either four or five local ranks;
this harness always launches five with the original MPI binding command.

Timing retains the three-step warm-up discard, radiation threshold above twice
the median, and the largest within-arm repeat span as each metric's noise floor.
Whole-file comparisons use `shallow=False` for every `wrfout_d01_*`, including
later files if an override changes file splitting. Same-arm controls must be
identical; any mismatch invalidates the timing verdicts and fails the job.
Cross-arm differences are labeled expected only when the applied namelist
actually changes `nproc_x` or `nproc_y`, including combined binary/namelist arms.

For those arms, only after all MPI passes, the analysis loads `conda` and activates
`npl` for NumPy/netCDF4; no toolchain restoration follows. It disables automatic
MPI initialization/finalization in that Python analysis process because the
NetCDF reads are serial. It compares the last
time record in the last history file against the first baseline pass, requiring
matching timestamps, shapes and missing-value masks. For T, QVAPOR, U, V, W, PH,
MU and QCLOUD it prints `max(abs(candidate-base))` and
`max(abs(candidate-base)/abs(base))`. Equal zeros give relative error 0; a nonzero
change at a baseline zero gives infinity. Common masked values are excluded;
unmasked nonfinite values fail analysis.

`verification/check_analysis.py` checks the embedded analysis with small synthetic
NetCDF files, including final-time selection, zero denominators and repeat-control
failure. Run it with `module load conda && conda activate npl`, then
`python3 verification/check_analysis.py`. Files in `verification/`, and the
`dry*` logs/runs, are retained validation artifacts; the binary fixtures are
synthetic scripts used only for staging and must never be used for WRF runs.
