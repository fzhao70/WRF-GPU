# YSU heap experiment — phase13_real_case_1

**Follow-up, 2026-09-16:** Gate P0.5 has been measured and supports
**PROCEED TO P1a**. [P05_RESULTS.md](P05_RESULTS.md) contains the column-scaling,
fixed-local, and register-cap results, linked allocation proof, complete timing
provenance, numerical limitations, and the workspace-boundary incident.
The original heap experiment record below is retained.

Increasing the device heap from 1 GiB to 2 or 4 GiB did not improve timestep
performance. The recommended next experiment is reusable per-column scratch
storage, initially preserving the current arithmetic, sequential vertical
solvers and thread mapping. The model source and executable were not modified
or rebuilt in this investigation.

## Completed timing trials

Each trial advanced 24 steps with a 40-second model timestep. The first eight
steps were excluded; the remaining 16 contain two complete radiation cycles.
The reported center is the median of the completed trial means, not a median
of individual steps. These runs did not use a profiler.

| Requested device heap | Completed trials | Median mean, s/step | Range of trial means, s/step | Change vs 1 GiB |
|---|---:|---:|---:|---:|
| 1 GiB | 3 | 19.75549 | 19.72193–19.80140 | reference |
| 2 GiB | 3 | 19.82143 | 19.81787–19.83983 | +0.334% |
| 4 GiB | 2 | 19.77235 | 19.76896–19.77574 | +0.085% |

Positive changes are slower. These small differences do not support increasing
the heap as a performance fix for this case. They do not show that allocation
is cheap: heap capacity and repeated allocation work are different questions.

The selected fields `PBLH`, `TSK`, `Q2`, `U10`, `V10`, and `Times` matched across
all eight completed trials at round-trip numeric precision (`ncdump -p 9,17`).
Both initial and final model times were included. This checks those fields,
not every field in the forecast output.

## Independent kernel trace

A separate 1 GiB run used Nsight Systems with unified-memory fault collection
and CPU sampling disabled. It completed 24 steps and passed the driver's
selected-output comparison. For the 16 launches after warmup:

- YSU mean kernel duration: **17.64314 seconds**, confirming the earlier 17.62 s.
- YSU range: 17.31212–17.97870 seconds per launch.
- Corresponding profiled mean timestep: 20.16158 seconds.
- YSU duration / profiled timestep duration: **87.51%**.
- Recorded launch: 123 blocks, 128 threads per block, 255 registers per thread.

The 87.51% figure uses the timestep denominator; it is distinct from the earlier
92.69% share of summed kernel time. The trace has some remaining instrumentation
overhead, so the unprofiled table above is the performance comparison.

The installed Nsight Compute CLI (`ncu`) was version 2025.2.0 and successfully
connected to the WRF process. It then reported `ERR_NVGPUCTRPERM`: the user could not access GPU
performance counters. It continued running the model without useful counter
collection, so that attempt was stopped after three observed steps. Its partial
timings are excluded. There is no hardware-counter or source-sampling evidence
from this attempt to divide YSU time among allocation, temporary-array access,
register effects and calculation.
This is a counter-access restriction, not a missing executable; NVIDIA explains
the driver permissions in its [ERR_NVGPUCTRPERM documentation](https://developer.nvidia.com/nvidia-development-tools-solutions-err_nvgpuctrperm-permission-issue-performance-counters).

## Implications for the port

The compiled `bl_ysu_col` function contains 62 static `malloc`/`free` pairs.
Of these, 57 allocations occur on routine entry before the physics calculations;
the intervening branches check allocation failure. For rank 0's 125 × 125 tile,
that implies about 890,625 entry allocations per call of the YSU kernel. This
is a static inference for successful column calls, not a measured allocation
time. A separately emitted solver also contains an allocation/free pair.

This makes reusable scratch the first change to test. Allocate outside the
kernel, give concurrent columns separate storage, and reuse it across steps.
Inspect generated code to ensure that device allocation and hidden Fortran
argument temporaries are removed. Initially preserve the arithmetic and solver
order, then measure the resulting kernel and whole-step times and validate the
numerical output.

After that comparison, consider scratch layout, shorter-lived working sets,
smaller kernels and parallel independent level calculations. The 255-register
count is a concern, but the launch also contains relatively few columns for
this GPU; lowering registers alone does not establish a speedup. Vertical
tridiagonal dependencies must be preserved. See [PORT_REVIEW.md](PORT_REVIEW.md)
for the source locations, occupancy bounds, Fortran interface considerations
and NVIDIA documentation references.

Neither a heap sweep nor overlapping stall metrics can provide four independent
time components that sum to 17.64 seconds. Controlled implementation variants
are needed to measure optimization effects. No such source variants were built
because the user requested investigation before code changes.

## Reproducibility and run disposition

All runs used the frozen original executable on `casper08`, with four V100
32 GB GPUs, four compute MPI ranks and one quilting rank. Its SHA-256 is
`954c2877092b30c2893481f7af08ea8043519fb0a47cddfda257c8c4bf1707ea`.

Job `5941856.casper-pbs` completed seven timing trials. At the user's request,
its third 4 GiB trial was stopped after eight warmup steps and excluded. Job
`5942026.casper-pbs` resumed on the same node for the last 1 GiB baseline and
the profiler runs; the allocation boundary is recorded in its provenance.
Both PBS allocations have ended. Their cancellation exit status reflects these
deliberate stops, not failure of the completed timing or trace runs.

The combined results are in
[analysis.json](jobs/5942026.casper-pbs/analysis.json), with links to the original
completed trial directories under the same job directory. The trace database is
[rank0.sqlite](jobs/5942026.casper-pbs/trace_heap1g/rank0.sqlite), and the counter
permission error is recorded in
[launcher.log](jobs/5942026.casper-pbs/counters_heap1g/launcher.log).
