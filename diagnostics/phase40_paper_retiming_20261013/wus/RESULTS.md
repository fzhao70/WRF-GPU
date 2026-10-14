# Phase 40: WUS application cases retimed on production c42f4a4e (2026-10-13)

Binary: `c42f4a4ee28d420c9e25dc8c208c7234bc970b782bc2f8f249c222739b905e06` (sha256 of every run dir's wrf.exe;
equal to `real_case_multires_derecho_build/bin/wrf.exe` and to the three case dirs' `bin/wrf.exe`).

## Runs

| case | job | run dir | nodes | wall (job.log) | steps | wrfout files |
|---|---|---|---|---|---|---|
| WUS 45 km 30 d, 2 A100 | 7812482 | `wus45/runs/7812482` | deg0026 | 2630 s | 10453 | 31 |
| WUS 45 km 30 d nudging, 2 A100 | 7812483 | `wus45fdda/runs/7812483` | deg0046 | 3546 s | 16593 | 31 |
| WUS 9 km 7 d, 4 A100 | 7812484 | `wus9_7d/runs/7812484` | deg0020 | 3112 s | 8721 | 8 |

All three: exit 0, `SUCCESS COMPLETE WRF`. Launch scripts `infra/run_*.pbs` are copies of each case's `run_a100.pbs`
(same select line, ranks, quilt rank, environment.sh, gpu_bind_pbs.sh, case `run/` links, case `bin/wrf.exe`);
only the job name, `-o`, lock file, log dir and run dir point into this folder. Input md5s (`logs/run.*/inputs.md5`)
equal those of the earlier runs 7777047, 7792724, 7777682. Namelist = current case namelist; the 9 km copy
changes only `run_days 30 -> 7` and `end_day 31 -> 08` (diff printed in its job.log). The current 45 km and 9 km case
namelists carry `nocolons = .true.`, which the earlier runs 7777047/7777682 did not (file names only).

## Timing (`infra/timing.py` = `compare_performance.parse()/summarize()`, window 2013-08-01_00 to end; `timing.csv`)

The script reproduces the paper's old values exactly (3189.90, 4350.95, 4152.74 s). CPU runs unchanged:
`CPU_WRF/wus_45km_30d`, `CPU_WRF/wus_45km_30d_fdda`, `CPU_WRF/wus_9km` (128 ranks = 1 node).

| case | end | CPU total s | old GPU total s (binary) | new GPU total s | old speedup | new speedup | GPU nodes | old per node | new per node |
|---|---|---|---|---|---|---|---|---|---|
| WUS 45 km | 2013-08-31_00 | 4905.21 | 3189.90 (6f31f38a) | 2605.58 | 1.538 | 1.883 | 0.5 | 3.075 | 3.765 |
| WUS 45 km nudging | 2013-08-31_00 | 6866.23 | 4350.95 (b86d691f) | 3520.13 | 1.578 | 1.951 | 0.5 | 3.156 | 3.901 |
| WUS 9 km | 2013-08-08_00 | 18895.23 | 4152.74 (6f31f38a) | 3076.30 | 4.550 | 6.142 | 1.0 | 4.550 | 6.142 |

New/old GPU total: 45 km -18.3%, nudging -19.1%, 9 km -25.9%. Main-step counts are identical to the earlier runs
(10453, 16593, 8721).

## Correctness (`infra/cmp_th2.py`, phase 38 rule: all variables bit identical except TH2 <= 2 ULP; batch job 7813945)

| case | reference | files | result | TH2 max ULP | non-TH2 differences |
|---|---|---|---|---|---|
| WUS 45 km | runs/7777047 | 31/31 | GATE PASS | 2 | none |
| WUS 45 km nudging | runs/7792724 | 31/31 | GATE PASS | 2 | none |
| WUS 9 km (7 d) | runs/7777682 | 8/8 | GATE PASS | 2 | none |

No file is byte identical (TH2 differs from frame 2 of the first file on; frame 1, the initial time, has TH2 identical).
Every other variable of every frame, and the global attributes, are bit identical. Only change to the copied
`cmp_th2.py`: when the new file has fewer frames than the reference (the 9 km 2013-08-08 file: 1 vs 8), the reference
is cut to the new file's frames. Per-file output: `cmp/*.txt`, `cmp/verdicts.txt`.
