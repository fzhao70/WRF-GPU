# RRTMG ztdn experiment

Started 2026-09-16 at reference commit `0f8242fcc`.

Implementation, host/GPU oracles, model comparisons, and baseline/candidate
profiling are complete. The private interleaved benchmark job is
`5956945.casper-pbs`; the final audit/report job is `5956960.casper-pbs`.
See [RESULTS.md](RESULTS.md) and [results.json](results.json) for evidence and status.

Scope: profile the exact post-YSU V100 executable, audit its final linked device
code, and compare an isolated shortwave `ztdn` scratch-pool candidate with the same
reference. All experimental sources, builds, jobs, traces, and results stay here.
The live physics source and the A100 experiments are not build inputs to mutate.

Reference executable SHA-256:
`9d65e0b40d9028e5a3525c11f9d2803ac983d66b0d8d6b15e6f6cb9254cdb250`.
Case: 250x250x60 ocean real case, WSM6 + RRTMG LW/SW + pooled YSU + Noah-MP,
four V100 GPUs, four compute ranks plus one quilt rank, dt=40 s, radt=5 min.
WRF rounds STEPRA to 8. The primary 40-step fixture contains four warmed calls
(steps 9,17,25,33), with the startup call reported separately.

## Sequence and acceptance

1. Freeze the executable, complete retained build, sources, data hashes, and namelist.
2. Run the exact reference both without profiling and under Nsight Systems. Retain
   CUDA/OpenACC/MPI activity for all compute ranks; attribute LW/SW, preparation,
   McICA, solver, transfers, and host API waits without adding overlapping times.
3. Audit final linked cubin call relocations, including allocator sites and YSU.
4. Change only the standard SW module: add one `(level,column-slot)` work array,
   reuse it across sequential spectral points and clear/total-sky quadratures,
   and pass its contiguous column slice to `vrtqdr_sw`. Preserve arithmetic.
5. Run normal and no-FMA isolated host/device oracles with negative controls;
   make matched one-object model links and compare every output variable/record.
   Include radiation-off, night, and 1x2 decomposition checks.
6. Time unprofiled reference/candidate runs in interleaved B C C B B C C B order
   on one private healthy V100 node. Require validated executable hashes first.
   Report radiation-step, ordinary-step, cumulative-window, and full-launch times.
7. Re-derive acceptance with a separate auditor and publish measured results.

Profiling times are attribution evidence, never substituted for unprofiled A/B
performance. A static allocation site is not a measured dynamic allocation count.
Final speed estimates appear in RESULTS.md only after the private benchmark completes.
