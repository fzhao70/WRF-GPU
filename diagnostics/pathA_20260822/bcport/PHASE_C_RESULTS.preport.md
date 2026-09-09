# Path A — Phase C: GPU performance matrix (27 runs)

Campaign definition: `../integrated_performance_20260819/campaign.json`
Aggregate: `results_perf/AGGREGATE.json` — status **PERFORMANCE_SUMMARY_COMPLETE**, 27 valid / 0 invalid.
Executable: `build_gpu/main/wrf.exe` (OpenACC, sm_70, `-tp=skylake`), same source as the CPU arm.

## Metric

Primary = sum of rank-0 `Timing for main` over **steps 4–599** (596 steps). Steps 1–3 excluded as
startup, step 600 excluded as history I/O — justified by the data: step 1 costs 48.76 s and step 600
costs 9.94 s. Median of 3 repeats, all repeats retained. Fail-closed: rank 0 must show exactly 600
sequential timestamps.

Radiation (`radt = 1 min`) fires at steps 61, 121, 181 … exactly every 60, and is **37.6 %** of the
scored sum. Non-radiation median step at 8 GPUs is 0.387 s. The metric includes every RRTMG call by design.

## Measured results

| config | shape | GPUs | layout | repeat sums (s) | median | s/step | spread |
|---|---|---|---|---|---|---|---|
| s400_g1 | 400x400x100 | 1 | 1x1 | 4799.2 / 4850.8 / 5708.9 | 4850.8 | 8.139 | 19.0 % |
| s400_g2 | 400x400x100 | 2 | 2x1 | 1516.4 / 1334.0 / 1329.0 | 1334.0 | 2.238 | 14.1 % |
| s400_g4_shared | 400x400x100 | 4 | 2x2 | 643.4 / 640.1 / 613.4 | 640.1 | 1.074 | 4.9 % |
| s400_g8 | 400x400x100 | 8 | 4x2 | 365.9 / 366.1 / 379.2 | 366.1 | 0.614 | 3.6 % |
| w200x200_g1 | 200x200x100 | 1 | 1x1 | 1226.2 / 1420.4 / 1414.1 | 1414.1 | 2.373 | 15.8 % |
| w400x200_g2 | 400x200x100 | 2 | 2x1 | 823.0 / 692.9 / 827.5 | 823.0 | 1.381 | 19.4 % |
| w800x400_g8 | 800x400x100 | 8 | 4x2 | 680.6 / 715.9 / 679.8 | 680.6 | 1.142 | 5.3 % |
| l600_g4 | 600x600x100 | 4 | 2x2 | 1325.1 / 1405.1 / 1334.1 | 1334.1 | 2.238 | 6.0 % |
| l600_g8 | 600x600x100 | 8 | 4x2 | 760.7 / 761.8 / 782.3 | 761.8 | 1.278 | 2.8 % |

## DO NOT QUOTE the 1- and 2-GPU points as scaling

The aggregator reports strong speedups of 3.64x (2 GPU), 7.58x (4), 13.25x (8) — "efficiency" 1.66–1.89.
Superlinear is impossible; the 1-GPU baseline is the broken leg.

**Cause: the periodic-BC host holdout**, already documented 2026-07-26
(`WRF-GPU/phase0/PERIODIC_BC_HOST_HOLDOUT.md`). When a rank owns a full domain direction, WRF wraps
periodicity with HOST code in `share/module_bc.F` — which still has **zero** OpenACC directives —
instead of the GPU-aware `RSL_LITE/period.c`. Layouts 1x1 and 2x1 land exactly on that path.
Proven then by fixing GPUs and work and varying only shape: at 4 GPUs, 2x2 = 0.09217 s/step
vs 1x4 = 0.43499 s/step.

Corroborated here by repeat spread: 14–19 % at the affected 1–2 GPU layouts vs 2.8–5.3 % at 4x2.

A model-independent check from this campaign's own data: `s400_g2` gives each GPU 200x400 columns —
twice the work of `w200x200_g1`'s 200x200 — yet runs FASTER per step (2.238 vs 2.373 s). No
well-behaved code does that.

## What IS defensible

- **Large-production strong scaling, 4 -> 8 GPUs (1 node -> 2 nodes):**
  `l600_g4` 1334.1 s -> `l600_g8` 761.8 s = **1.751x speedup, 87.6 % efficiency**.
  Both layouts are 2x2 / 4x2 (unaffected), spreads 6.0 % and 2.8 %.
  This is the project's **first inter-node scaling measurement**.
- **Absolute throughput:** 400x400x100 at **0.614 s/step on 8 GPUs**; 600x600x100 at 1.278 s/step on 8 GPUs.
- Weak-scaling and strong-scaling tables in `AGGREGATE.json` are **invalid** wherever they reference
  a 1x1 or 2x1 baseline.

## GPU binding verified

`l600_g8` rank map: 8 ranks across casper28 + casper08, 4 GPUs each, **8 distinct GPU UUIDs**.
No node-local index collision — the failure mode that would silently halve apparent per-GPU throughput.

## RDMA / GPUDirect — capability present, use NOT proven

- UCX 1.19.0 is built with `--with-cuda`, `--with-gdrcopy=.../gdrcopy/2.5.1`, `--with-rdmacm`,
  `--with-verbs`, `--with-mlx5`, `--with-rc/--with-dc/--with-ud`; `HAVE_CUDA=1`,
  `HAVE_CUDA_FABRIC=1`, `ucm_MODULES=":cuda"`. IB devices `mlx5_2`, `mlx5_3`, `mlx5_bond_0`.
- **No run set any `UCX_*` variable and no transport evidence was retained**, so there is no proof
  any inter-node halo used GPUDirect RDMA rather than staging through host memory.
- Obstacle for a future check: this UCX is configured `--disable-logging`, so `UCX_LOG_LEVEL=info`
  will likely emit nothing. Try `UCX_PROTO_INFO=y`, and run it as a SEPARATE untimed diagnostic —
  the campaign's clean-environment contract forbids diagnostic modes in timed runs.

## Aggregator defect fixed

The job captures the environment with `env | sort`. `env` emits exported shell functions whose bodies
span several lines, and sorting interleaves those body lines with variable lines, destroying the
record structure — the file's first line is already a function fragment. The parser assumed one
`KEY=VALUE` per line and rejected all 27 valid repeats.

Before changing anything it was verified directly that all 27 runs had `OMP_NUM_THREADS=1` exactly
once and **zero** forbidden timing variables. The parser now reads assignments and ignores fragments;
the `OMP_NUM_THREADS`, forbidden-variable and forbidden-mode assertions are unchanged.
Original retained as `aggregate_perf_pathA.py.orig`.

## Next

1. **Port `share/module_bc.F`** (periodic BC) to OpenACC — that is what makes the 1- and 2-GPU points
   meaningful, and it is the last known host holdout on this path.
2. **Prove the inter-node transport** with a separate untimed `UCX_PROTO_INFO=y` run.
3. Re-run only `s400_g1`, `s400_g2`, `w200x200_g1`, `w400x200_g2` after (1); the 4- and 8-GPU points
   stand as measured.
