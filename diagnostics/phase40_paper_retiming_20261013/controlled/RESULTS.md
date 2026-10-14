# Phase 40: re-timing the six controlled cases (paper Table 5) with production c42f4a4e (2026-10-13)

Method: identical to phase 23 (`diagnostics/phase23_sync_reduction_20261004/INSTALL_46b9c755.md`, jobs 7713168-7713171).
`ab.pbs` here is `phase23.../infra/ab.pbs` with only `#PBS -N` and the default `P` changed (diff checked).
Arms `real_case_{,coast_}{5km,2.5km,1km}_derecho_{4,8}a100` as-is (only change since phase 23: `nocolons=.true.`);
20-min window, adaptive dt, `steps[3:]` mean; NG=4 unquilted, NG=8 quilted (2 nodes, 1 I/O server/node); `gpu_bind_pbs.sh`;
palindrome A N N A per configuration on one allocation; ocean then coast. Binaries copied to `bin_A/`, `bin_N/` (`SHA256SUMS`):
- A = `real_case_multires_derecho_build/bin.46b9c755/wrf.exe` (sha256 46b9c755..., the phase 23 binary itself)
- N = `real_case_multires_derecho_build/bin/wrf.exe` (sha256 c42f4a4e...)

Jobs: 7812379 (1 km 8 A100, deg0025+deg0052), 7813215 (1 km 4 A100, deg0066), 7812382 (2.5 km, deg0008), 7812383 (5 km, deg0020).
Excluded: 7812380 (1 km 4 A100 on deg0043): both binaries ~3x slow with erratic steps (A ocean 1.159/1.094 s, N 0.742/0.755 s,
published A 0.365 s), arm env/namelist unchanged -> degraded node; deleted after 5 passes and rerun as 7813215.
All used passes rc=0, SUCCESS COMPLETE, same step count for A and N.

Values: mean s/step, mean of the two passes. Speedup = CPU / N; per node = speedup x CPU nodes / GPU nodes (GPU node = 4 A100).
CPU references unchanged: ocean 0.2143 / 0.43278 / 0.39676 s, coastal 0.21466 / 0.43847 / 0.41093 s (1 / 2 / 8 CPU nodes).
Produced by `summarize.py` from `runs/<job>/results.txt`.

| case | GPUs | job | A 46b9c755 (this run) | published | A vs published | N c42f4a4e | N vs A | speedup vs CPU | per node | passes A r1/r2, N r1/r2 | steps |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| ocean 1 km | 8 A100 | 7812379 | 0.20044 | 0.20080 | -0.2% | **0.19408** | -3.2% | 2.04x | 8.18x | 0.20040/0.20048, 0.19413/0.19403 | [147] |
| coastal 1 km | 8 A100 | 7812379 | 0.20816 | 0.20839 | -0.1% | **0.20157** | -3.2% | 2.04x | 8.15x | 0.20807/0.20824, 0.20155/0.20159 | [147] |
| ocean 1 km | 4 A100 | 7813215 | 0.36523 | 0.36492 | +0.1% | **0.35631** | -2.4% | 1.11x | 8.91x | 0.36500/0.36547, 0.35639/0.35624 | [147] |
| coastal 1 km | 4 A100 | 7813215 | 0.37792 | 0.37713 | +0.2% | **0.36941** | -2.3% | 1.11x | 8.90x | 0.37823/0.37761, 0.36938/0.36944 | [147] |
| ocean 2.5 km | 4 A100 | 7812382 | 0.13039 | 0.13049 | -0.1% | **0.12500** | -4.1% | 3.46x | 6.92x | 0.13058/0.13020, 0.12495/0.12505 | [57] |
| coastal 2.5 km | 4 A100 | 7812382 | 0.13506 | 0.13517 | -0.1% | **0.12932** | -4.3% | 3.39x | 6.78x | 0.13509/0.13504, 0.12931/0.12933 | [57] |
| ocean 5 km | 4 A100 | 7812383 | 0.06412 | 0.06393 | +0.3% | **0.06132** | -4.4% | 3.49x | 3.49x | 0.06409/0.06414, 0.06136/0.06129 | [27] |
| coastal 5 km | 4 A100 | 7812383 | 0.06665 | 0.06659 | +0.1% | **0.06393** | -4.1% | 3.36x | 3.36x | 0.06659/0.06671, 0.06415/0.06370 | [27] |

## Proposed fig16_trajectory.csv row (not applied)

```
13,Phase 24-39: physics ports; Noah-MP; quilt 64-bit; Thompson; nudging (production),c42f4a4e,N,0.06132,2026-10-13,7812383,diagnostics/phase40_paper_retiming_20261013/controlled/RESULTS.md
```
(5 km ocean 4 A100, mean of N r1 0.06136 / r2 0.06129; same-node A = 0.06412 vs published 0.06393.)
