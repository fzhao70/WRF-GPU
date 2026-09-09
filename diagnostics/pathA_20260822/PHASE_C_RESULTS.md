# Path A — Phase C: GPU performance matrix

Campaign definition: `../integrated_performance_20260819/campaign.json`
Aggregate: `results_perf/AGGREGATE.json` — status **PERFORMANCE_SUMMARY_COMPLETE**, 27 valid / 0 invalid.
**That aggregate covers the original pre-port campaign only**; the 15 post-port runs are not in it.
The tables in this document are the current record.
Executable: `build_gpu/main/wrf.exe` (OpenACC, sm_70, `-tp=skylake`), same source as the CPU arm.

> **Revised 2026-08-29.** The original version of this document marked the 1- and 2-GPU points
> **DO NOT QUOTE**, because the periodic boundary conditions still ran on the host whenever a rank
> owned a whole domain direction (layouts `1x1` and `2x1`). **That holdout has been ported to
> OpenACC and the four affected configurations were re-measured.** The 1- and 2-GPU points are now
> quotable. The 4- and 8-GPU points were **not** re-run and are unchanged from the original
> campaign. Pre-port numbers are retained throughout for comparison, and the superseded document is
> kept verbatim at `bcport/PHASE_C_RESULTS.preport.md`.
>
> Port and validation record: `bcport/BCPORT_RESULTS.md`.

## Metric

Primary = sum of rank-0 `Timing for main` over **steps 4–599** (596 steps). Steps 1–3 excluded as
startup, step 600 excluded as history I/O — justified by the data: step 1 costs 48.76 s and step 600
costs 9.94 s. Median of repeats, all repeats retained. Fail-closed: rank 0 must show exactly 600
sequential timestamps.

Radiation (`radt = 1 min`) fires at steps 61, 121, 181 … exactly every 60. Non-radiation median step
at 8 GPUs is 0.387 s. The metric includes every RRTMG call by design.

## Measured results

Post-port for the four re-measured configurations; as-scored for the rest.

| config | shape | GPUs | layout | repeat sums (s) | median | s/step | spread |
|---|---|---|---|---|---|---|---|
| s400_g1 | 400x400x100 | 1 | 1x1 | 2355.9 / 2358.5 / 2365.7 / 2385.9 / 2959.9 / 2960.7 | 2375.8 | **3.986** | 25.5 %† |
| s400_g2 | 400x400x100 | 2 | 2x1 | 1140.0 / 1215.3 / 1218.8 | 1215.3 | **2.039** | 6.5 % |
| s400_g4_shared | 400x400x100 | 4 | 2x2 | 643.4 / 640.1 / 613.4 | 640.1 | 1.074 | 4.9 % |
| s400_g8 | 400x400x100 | 8 | 4x2 | 365.9 / 366.1 / 379.2 | 366.1 | 0.614 | 3.6 % |
| w200x200_g1 | 200x200x100 | 1 | 1x1 | 563.3 / 563.5 / 589.2 | 563.5 | **0.945** | 4.6 % |
| w400x200_g2 | 400x200x100 | 2 | 2x1 | 588.6 / 606.0 / 607.4 | 606.0 | **1.017** | 3.1 % |
| w800x400_g8 | 800x400x100 | 8 | 4x2 | 680.6 / 715.9 / 679.8 | 680.6 | 1.142 | 5.3 % |
| l600_g4 | 600x600x100 | 4 | 2x2 | 1325.1 / 1405.1 / 1334.1 | 1334.1 | 2.238 | 6.0 % |
| l600_g8 | 600x600x100 | 8 | 4x2 | 760.7 / 761.8 / 782.3 | 761.8 | 1.278 | 2.8 % |

Bold = re-measured after the periodic-BC port (6 repeats for `s400_g1`, 3 for the others).
The other five rows are the original campaign values, unchanged.

† `s400_g1`'s spread is **a degraded node, not code variance** — see "The `s400_g1` spread" below.
Excluding that node: median 2362.1 s, **3.963 s/step, 1.27 % spread**. Every conclusion here holds
under either baseline (they differ by 0.58 %); the conservative all-6 median is used above.

### Effect of the port

| config | layout | pre s/step | post s/step | speedup | pre spread | post spread |
|---|---|---|---|---|---|---|
| s400_g1 | 1x1 | 8.139 | 3.986 | **2.04x** | 18.8 % | 25.5 %† |
| s400_g2 | 2x1 | 2.238 | 2.039 | 1.10x | 14.0 % | 6.5 % |
| w200x200_g1 | 1x1 | 2.373 | 0.945 | **2.51x** | 13.7 % | 4.6 % |
| w400x200_g2 | 2x1 | 1.381 | 1.017 | 1.36x | 16.4 % | 3.1 % |

Three of the four fell into the 3.1–6.5 % band that the unaffected `2x2`/`4x2` layouts always
occupied (2.8–5.3 %) — the spread signature the host-holdout diagnosis predicted.

## The 1- and 2-GPU points are now quotable

The original document's case for excluding them rested on three observations. All three have
reversed.

**1. Superlinear scaling is gone.** 400x400x100 strong scaling:

| GPUs | pre s/step | pre speedup | pre efficiency | post s/step | post speedup | post efficiency |
|---|---|---|---|---|---|---|
| 1 | 8.139 | 1.00x | 100 % | 3.986 | 1.00x | 100 % |
| 2 | 2.238 | 3.64x | **182 %** | 2.039 | 1.95x | **98 %** |
| 4 | 1.074 | 7.58x | **189 %** | 1.074 | 3.71x | **93 %** |
| 8 | 0.614 | 13.26x | **166 %** | 0.614 | 6.49x | **81 %** |

Every point is now sublinear and monotonically degrading with GPU count.

**2. The model-independent check has flipped.** `s400_g2` gives each GPU 200x400 columns — twice the
work of `w200x200_g1`'s 200x200:

- pre-port: 2.238 vs 2.373 s/step — the 2x-work case ran **faster**. No well-behaved code does that.
- post-port: 2.039 vs 0.945 s/step — the 2x-work case is slower, as physics requires.

This uses only the campaign's own two data points and no model of the machine, so it is the
strongest single piece of evidence that the diagnosis was right and the fix worked.

**3. Repeat spread has collapsed** at three of four affected configurations, from 13.7–18.8 % to
3.1–6.5 %, and to 1.27 % at `s400_g1` on healthy nodes.

### What was changed

12 OpenACC directives added to `share/module_bc.F` — the periodic copies in `set_physical_bc2d` and
`set_physical_bc3d`, **including the doubly-periodic corner-fix block**, which
`port_bc_plan.md` §2's edit surface omits and which fires on exactly these `1x1`/`2x1` layouts.
Diff is +12 / −0, every added line an `!$acc` directive; the `symmetry_*` / `open_*` branches are
untouched.

The nests are pure copies with no arithmetic, so the acceptance bar was **bit identity**, not
tolerance. All three gates passed bit-exact:

| gate | result |
|---|---|
| halo dump fixture, ported vs unported | `IDENTICAL` — 120 records, 8,782,500 elements |
| 30-step `wrfout` vs the pre-port binary | `IDENTICAL` — 206/206 variables bitwise |
| 600-step completion, CFL warnings | complete, **0** |

Full record, including the fixture's power check and the independent audits:
`bcport/BCPORT_RESULTS.md`.

### The `s400_g1` spread is one degraded node

Six repeats of `s400_g1` are bimodal, not noisy: 2355.9 / 2358.5 / 2365.7 / 2385.9 s versus
2959.9 / 2960.7 s. **Both slow runs ran on `casper25`; every run on another node was fast.** All six
staged the identical binary (`44f9be87…`) and inputs, with byte-identical `modules.txt` and
`scatter:excl` placement; the host is confirmed by WRF's own `rsl.out.0000` hostname line.
`casper29` was drawn twice in separate submission waves and was fast both times; `casper25` twice
and slow both times. `casper25` appears in no other configuration, so no other row is affected.

The degradation is broad rather than GPU-kernel-specific: ordinary steps ~+44 %, radiation steps
only ~+5 %, and WRF's own input read (2.08 → 12.31 s) and initial history write (7.52 → 25.80 s) are
degraded too.

**The cause is not determinable from these artifacts.** The campaign records only a pre-launch plain
`nvidia-smi`, never `nvidia-smi -q`, so SM/memory clocks, throttle reasons and under-load telemetry
were never captured. Thermal throttling, clock capping or defective hardware would all be guesses.
Future timing campaigns on this path should capture `nvidia-smi -q` and record the execution node
per run.

## What is defensible

- **Strong scaling, 1 → 8 GPUs at 400x400x100:** 3.986 → 0.614 s/step, **6.49x on 8 GPUs, 81 %
  efficiency**, with every intermediate point sublinear. Previously unquotable.
- **Large-production strong scaling, 4 → 8 GPUs (1 node → 2 nodes):** `l600_g4` 1334.1 s →
  `l600_g8` 761.8 s = **1.751x, 87.6 % efficiency**. Unchanged; the project's first inter-node
  scaling measurement.
- **Absolute throughput:** 400x400x100 at **0.614 s/step on 8 GPUs**; 600x600x100 at 1.278 s/step on
  8 GPUs.
- Weak- and strong-scaling tables in `AGGREGATE.json` were computed **before** the port and are
  still invalid wherever they reference a 1x1 or 2x1 baseline. `AGGREGATE.json` has not been
  regenerated; use the tables in this document.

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

1. ~~Port `share/module_bc.F` (periodic BC) to OpenACC~~ — **done 2026-08-29**, this document
   revised accordingly.
2. **Prove the inter-node transport** with a separate untimed `UCX_PROTO_INFO=y` run. Still open.
3. ~~Re-run `s400_g1`, `s400_g2`, `w200x200_g1`, `w400x200_g2`~~ — **done**; 4- and 8-GPU points
   stand as measured.
4. Regenerate `AGGREGATE.json` from the post-port runs, or retire its scaling tables — they are
   currently stale with respect to this document.
5. Capture `nvidia-smi -q` and the execution node in future timing runs, so a repeat of the
   `casper25` effect is diagnosable rather than merely locatable.
