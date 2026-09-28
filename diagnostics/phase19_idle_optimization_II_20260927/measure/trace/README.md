# Phase-19 light trace

`light_trace.pbs` runs the 5 km, 40 model-minute case in this order: p1_clean,
p2_mpi (`mpi,nvtx`), p3_cudampi (`cuda,mpi,nvtx`), p4_clean. The default binary is
phase-18 `PROF_FINAL3/bin`. All passes use the original `run_environment`,
`WRF_NVTX=1`, and the production GPU-binding wrapper. Only compute ranks 0–3
are profiled; rank 4 executes WRF directly. No PBS job was submitted during
implementation or verification.

Files:

- `light_trace.pbs`: PBS header, pass order, execution, success checks and analysis.
- `light_common.sh`: local staging/export mechanics; sources the original
  `profile_common.sh` and calls only `binary_preflight`, `run_environment`, and
  `check_run`. These read the original sources and write in the local pass directory.
- `light_stage.py`: imports the unchanged phase-18 `stage_run.py`, sets its
  in-memory `HERE` to this authorized folder, then invokes its original CLI.
  This adapter is necessary because the actual phase-18 stager rejects paths
  outside its own `runs` folder. Its source is never changed.
- `light_rank.sh`: compute-rank profiler wrapper and quilt-rank bypass.
- `light_analyze.py`: standard-library-only analyzer, plus export validation mode.
- `verification/setup_layout.py`: read-only input symlinks and phase-18 source hashes.
- `verification/check_results.py`: acceptance checks and comparison of every
  ordinary rank/step against previously saved phase-18 JSON results.
- `verification/check_edge_cases.py`: MPI-only schema, NVTX attribution,
  unequal Isend counts, clock offsets/ties, Waitall/Waitany and quilt bypass checks.
- `verification/run_verification.sh`: repeatable complete verification, without submission.

Run from this directory:

```bash
bash verification/run_verification.sh
```

The core commands, also executed by that script, are:

```bash
python3 -B verification/setup_layout.py
bash -n light_trace.pbs light_common.sh light_rank.sh
DRYRUN=1 PBS_JOBID=dry1 bash light_trace.pbs
v=verification/7622045.desched1
python3 -B light_analyze.py "$v/p1_clean" "$v/p2_mpi" "$v/p3_cudampi" "$v/p4_clean" \
    --jobid 7622045_verification --verification-fixture
python3 -B verification/check_results.py
python3 -B verification/check_edge_cases.py
```

For analysis of a completed light job, use its four `runs/<PBS_JOBID>/<pass>`
directories in the same order, omit `--verification-fixture`, and set
`--jobid <PBS_JOBID>`. The PBS script performs this analysis automatically.
Do not reuse a job ID whose pass has `launched.txt`; staging preserves launched runs.
Dry-run IDs can be reused without deleting files. Python imports disable bytecode
writes into phase 18. SQLite inputs are opened read-only and immutable, with
temporary storage in memory.

Verification completed with exit 0. `runs/dry1/` contains all four staged passes;
the printed commands contain the two requested trace sets and all required nsys
flags. `logs/dry1/light_trace.log` preserves dry-run logs and
`verification/verification.log` records the complete final verification.
The generated report is `results/light_7622045_verification.md`; CSVs are in
`verification/7622045.desched1/<pass>/analysis/`.

The fixture links the original `7622045.desched1/5km` RSL files and four SQLite
files into every role. The clean roles are proxies: its 1.0 inflation ratios and
zero clean-repeat noise are fixture identities, not measurements of clean runs.

| Metric | Measured | Expected |
| --- | --- | --- |
| Ordinary model steps | 51 of 60 | phase-18 timing rule |
| Rank-0 MPI_Wait | 76.133819 ms/step | about 76.1 ms/step |
| Rank-0 Isend / Irecv / Wait counts | 116 / 116 / 232 per step | 116 / 116 / 232 |
| Rank-0 wait median | 20.349 microseconds | about 20 microseconds |
| Rank-0 wait time in waits >1 ms | 60.842% | about 61% |
| Rank-0 MPI_Allgather | 6 calls, 2.577223 ms/step | 6 calls, about 2.6 ms |
| GPU busy, mean over ranks/ordinary steps | 59.935309 ms | 59.935 ms |
| GPU busy, rank 0 | 59.783855 ms | 59.935 ms is the all-rank mean |

All 204 ordinary GPU rank/step values agree with the saved phase-18 JSON to
floating-point precision (maximum discrepancy 2.84e-14 ms). Every per-step MPI
count/duration also agrees, and the NVTX attribution totals equal the wait totals.

Session starts come from `TARGET_INFO_SESSION_START_TIME.utcEpochNs`. Adding them
as integers reduces the median collective-end spread from 467.826771 ms to
0.027582 ms; p90 is 0.052301 ms and maximum is 0.211534 ms, across 306 matched
Allgather calls. No offsets are fitted. Collective return times are not guaranteed
to be simultaneous, so the residual spread contains both clock uncertainty and
real completion/scheduling differences.

All 51 ordinary steps have equal Isend counts; none is skipped. The skew table
covers 116 ordinals and 5,916 exchange observations. Sum of exchange spreads is
103.705743 ms per analyzed step; it is not additive recoverable wall time. The
following-wait probe uses the first same-thread wait-family call after the send
ends in that step, rather than claiming a matched MPI request.

Two numerical distinctions explain differences from the context figures. The
specified rank-0 RSL wall mean is 186.781961 ms; the existing budget's 186.470227 ms
(about 186.5 ms) is the mean NVTX range duration across four ranks. They measure
different intervals and averaging scopes. Likewise, 59.935309 ms GPU busy is the
all-rank mean; rank 0 alone is 59.783855 ms. The ordinary selection is unchanged,
including model step 33 under the prescribed threshold of 355.740 ms. No method
was adjusted to fit the reference numbers.

The MPI-only export validator intentionally does not require CUDA tables. A local
probe database containing only MPI/NVTX/session/string tables passed validation
and reproduced the wait metric. Its CUDA validation was correctly rejected.
Probe databases, synthetic CSVs, staged binaries, and all logs have been retained.
No existing files were deleted, renamed, or moved; phase-18 sources and real cases
were not modified.
