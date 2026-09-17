# Phase 10, Track P — results: asynchronous I/O (quilting) measured

Branch `phase10-noahmp-pio`. Task P0 complete. Evidence in
`diagnostics/noahmp_p0_quilting/`, job `5874880.casper-pbs`, node `casper29`,
`exec_vnode = (casper29:ncpus=8:ngpus=4:mem=188743680kb)` unchanged across the job,
exit status 0, and **the only PBS job on the node in all 742 scheduler snapshots**.

## 0. Verdict

Quilting pays, it costs nothing in output, and **the size of the prize depends entirely on
the output cadence** — which is why it must never be quoted as a bare percentage.

| cadence | writes / 600 steps | blocking I/O in the unquilted arm | wall-time reduction, `nio_tasks_per_group=1` | resolved? |
|---|---:|---:|---:|---|
| A (`history_interval_s = 600`) | 2 | 23.307 s = **2.884%** of wall | **9.383 s = 1.161%** | yes, but only 1.22x the paired span |
| B (`history_interval_s = 60`) | 11 | 125.577 s = **13.679%** of wall | **91.340 s = 9.950%** | yes, 6.6x the paired span |

**Output identity held**: 12 comparisons (2 pairs x 2 cadences x 3 repeats) over **78 paired
history files**, all `byte_identical=True differing_variables=0`, using the unchanged
`w7_gates/compare_model.py` with no widened tolerance.

No rebuild was performed. `wrf.exe.G` and `ideal.exe` were verified against the packet's
`SHA256SUMS` (`673cd431…`, `c4d56a4a…`); one fixture (`32090122…`) was generated once and
asserted identical in all 18 run directories.

## 1. The measurement

Six cells — `nio_tasks_per_group` in {0, 1, 2} x cadence {A, B} — 3 repeats each, all 18
runs in **one exclusive allocation, interleaved within each repeat**. 4 compute ranks and
4 GPUs in every arm; `nproc_x=nproc_y=2`, 400x400x100, `dt=1 s`,
`time_step_sound=6`, 600 steps, first 3 discarded, 597 scored. The six namelists differ
only in `nio_tasks_per_group` and `history_interval_s`, proved by diff.

| cell | wall median (s) | wall span | step median (s) | step span | writes | write sum median (s) |
|---|---:|---:|---:|---:|---:|---:|
| A/q0 | 808.179 | 6.681 | 0.84709 | 0.00978 | 2 | 23.307 |
| A/q1 | 798.797 | 7.665 | 0.84413 | 0.01275 | 2 | 3.600 |
| A/q2 | 798.025 | 11.020 | 0.84414 | 0.01840 | 2 | 2.955 |
| B/q0 | 918.030 | 13.509 | 0.85235 | 0.02069 | 11 | 125.577 |
| B/q1 | 826.690 | 13.810 | 0.84896 | 0.02185 | 11 | 18.126 |
| B/q2 | 820.336 | 9.473 | 0.84204 | 0.01690 | 11 | 15.612 |

    cadence A  q1:  9.383 s (1.1610%)  paired span  7.665  RESOLVED
    cadence A  q2: 10.154 s (1.2564%)  paired span 11.020  UNRESOLVED
    cadence B  q1: 91.340 s (9.9496%)  paired span 13.810  RESOLVED
    cadence B  q2: 97.694 s (10.6417%) paired span 13.509  RESOLVED

## 2. Three things the numbers say that a single percentage would hide

**The blocking-write reduction (85-88%) overstates the benefit; the wall-time reduction is
the honest number.** Under quilting the `Timing for Writing` lines measure only rank-0's
handoff to the I/O server, not the write itself, and full-launch wall time still contains the
final drain. Recovered fraction of the available I/O:

    cadence A:  9.383 / 23.307 =  40%
    cadence B: 91.340 / 125.577 = 73%

Cadence A recovers less because both of its writes are badly placed for overlap — one at
`t=0` with nothing before it, one at the end of the run that must drain before exit.
**More frequent output is where quilting earns its keep**, which is the opposite of the
intuition that infrequent output makes I/O negligible.

**Two I/O tasks are not shown to beat one.** The interleaved design licenses a paired
within-repeat comparison, which is more powerful than comparing medians against spans:

| cadence | q0-q1 by repeat (s) | q0-q2 by repeat (s) | q1-q2 by repeat (s) |
|---|---|---|---|
| A | 9.383 / 7.711 / 6.727 | 10.154 / 10.205 / 5.866 | 0.771 / 2.494 / **-0.861** |
| B | 92.263 / 98.798 / 84.504 | 91.642 / 108.981 / 92.050 | **-0.620** / 10.183 / 7.546 |

`q0 -> q1` is positive in **all 6 repeats** across both cadences. `q1 -> q2` **flips sign** in
both cadences. One I/O task captures the entire resolved gain; a second adds nothing
demonstrable. **Take `nio_tasks_per_group = 1`.**

One boundary on that recommendation: q2's *handoff* time is consistently lower (2.955 vs
3.600 s at cadence A, 15.612 vs 18.126 s at cadence B), so a second I/O task does reduce what
the compute ranks block on. It does not reach wall time here because the binding constraint is
the end-of-run drain, not handoff. If write volume or count rose enough to make handoff the
bottleneck, q2 could begin to matter; at this geometry and these two cadences it does not.

**Quilting does not slow the compute ranks.** All four step-time ratios (0.9960, 0.9965,
0.9960, 0.9879) sit inside their paired repeat spans; no per-step effect is resolved. All
four compute ranks retained distinct GPUs, CUDA contexts, and sampled GPU activity.

## 3. The GPU-binding side effect, measured rather than assumed

`gpu_bind_pbs.sh` assigns `CUDA_VISIBLE_DEVICES = DEVS[R % N]`, so with 5 or 6 ranks and 4
GPUs the I/O ranks **wrap onto physical GPUs rather than getting none**. Measured: PBS's UUID
order put I/O rank 4 on physical GPU 1 and q2's rank 5 on physical GPU 0. Each I/O rank
created a **402 MiB CUDA context**.

| cadence | GPU-0 memory, q0 | GPU-0 memory, q2 |
|---|---:|---:|
| A | 11,801 MiB | 12,455 MiB |
| B | 11,799 MiB | 12,469 MiB |

The binder was not modified. The total difference is larger than the contexts alone account
for, and **any causal timing cost from those contexts is unresolved** — the step-time ratios
above show no resolved penalty, but this measurement does not prove there is none. At 32 GB
per V100 the headroom is ample; at a larger problem size it would need rechecking.

## 4. P2 — stating the result against the right denominator

The gain is **1.16% of wall at two writes per 600 steps** and **9.95% of wall at eleven
writes per 600 steps**, both on 400x400x100 with 4 ranks and 4 GPUs. These are different
claims about the same optimization. **Correction to an earlier draft of this section.** The production namelist
(`run/namelist.input:18,30`: `history_interval_m = 60` with `time_step = 1`) writes once
every **3600 steps** — six times **sparser** than cadence A, not denser. So at that file's own
cadence the gain is smaller than the 1.16% cadence-A figure, and **cadence B is not the
representative number for it**. Cadence B is what a frequently-writing configuration would
see. Neither number transfers to a configuration whose writes-per-step differs; the fraction
must be re-derived, not carried over.

Note the plan's 3.53-3.55% came from R7 (job 5848763, casper08) against that campaign's own
run total. Measured here on casper29 the same cadence gives 2.884%. Both are correct for
their own denominators; they are not the same quantity.

## 5. P1 — not licensed by this result

P1 (PnetCDF, `io_form_history = 11`) requires a reconfigure and rebuild, which produces new
binaries and invalidates the hash-pinned arms that R5, R6 and R7 gated on. What is left for
it to attack, after quilting, is the residual: **18.126 s = 2.201% of wall at cadence B**,
and 3.600 s = 0.451% at cadence A. That is a small target behind an expensive and
disruptive change. **Recommendation: do not run P1 now.** If output volume or cadence rises
substantially, re-derive the residual first and decide against that number.

## 6. Honest limits

* 3 repeats per cell. Wall-time spans are 6.7-13.8 s, which is why A/q2 is reported as
  unresolved and A/q1 is called resolved only at 1.22x its span. A/q1's 1.161% should be
  treated as thin; cadence B's result is the robust one.
* One node, one geometry, one binary (`wrf.exe.G`). Nothing here transfers to a different
  decomposition or a different `frames_per_outfile`.
* The 402 MiB I/O-rank CUDA context is a real allocation whose timing consequence was not
  resolved either way.
* Disclosed by the runner: submission `5874833.casper-pbs` was cancelled while queued with
  `run_count = 0`; nothing ran under it.
