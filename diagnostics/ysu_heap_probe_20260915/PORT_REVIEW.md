# YSU GPU port review

**Follow-up, 2026-09-16:** The mandatory discrimination gate now supports
**PROCEED TO P1a**; see [P05_RESULTS.md](P05_RESULTS.md) for measured evidence,
limitations, and the workspace-boundary incident. This review preserves the
earlier investigation. No production arena has been implemented.

This is an investigation and a proposed sequence of changes, not an implementation.
The model sources and executable have not been changed by this experiment.

## What the existing port does

The frozen case's `build/WRFV4.8.0/phys/module_bl_ysu.F`, lines 359–460,
launches an OpenACC loop over horizontal columns. Each GPU thread gathers one
column, calls `bl_ysu_col`, and scatters its tendencies. The column routine in
`phys/physics_mmm/bl_ysu.F90` is marked `routine seq` and has many automatic
arrays whose sizes depend on the vertical bounds. Its tridiagonal recurrences
have dependencies along the vertical dimension.

The compiled `bl_ysu_col` function contains 62 static `malloc` and 62 `free` call sites.
The separately emitted `tridin_ysu_col` function contains one further pair.
In its PTX, lines 204–1064 contain 57 allocations before the first physics
calculation. Each intervening branch checks for allocation failure; these are
not physics-option branches. Thus a successful column call traverses 57 entry
allocations, with additional allocation sites later in the routine. The total
62 is a static count, not a measured runtime count. A 125 by 125 tile, as logged
for rank 0 here, implies about 0.89 million entry allocations per YSU invocation
if each tile column calls the routine once. This is a static inference, not a
hardware-counter measurement or a time attribution.

The final executable reports 255 registers per thread and 1,808 bytes of stack
for `module_bl_ysu_ysu_364_gpu`. The original trace reports 128 threads per block
and 123 blocks. With Volta's 65,536 registers and 64 maximum resident warps per
SM, register use alone permits at most two such blocks (eight warps), giving an
upper bound of 12.5% theoretical warp occupancy. This is not measured achieved
occupancy and does not mean 87.5% of execution time is wasted. See NVIDIA's
[Volta occupancy specifications](https://docs.nvidia.com/cuda/volta-tuning-guide/index.html#occupancy).
There is also a stricter whole-GPU concurrency bound from this small launch:
the trace records 80 SMs, so 123 blocks of four warps provide only 492 warps
against a hardware capacity of 5,120. Even if all blocks are resident, that is
about 9.6% of the GPU's warp capacity, before accounting for partial warps or
the tail of execution. The current register allowance can already accommodate
these 123 blocks across 80 SMs. Therefore lowering register count alone cannot
be assumed to increase the number of concurrent columns in this case; register
spills, instruction behavior and a different parallel decomposition are separate
questions. Neither bound measures achieved occupancy or useful instruction rate.
The nonzero stack and runtime heap arrays must not be dismissed because the
resource listing also prints `LOCAL:0`.

These observations establish expensive implementation mechanisms to investigate.
They do not establish which mechanism accounts for most of the measured 17.62 s.

## Recommended order of changes, after measurement

1. Replace automatic arrays inside the device column routine and its solvers
   with explicit scratch allocated outside the kernel and reused across steps.
   Give every concurrent column its own storage; account for separate domains,
   tiles, dimensions and any asynchronous invocations. Keep the existing physics
   expressions and vertical solver order for the first comparison.
2. Inspect the generated code to verify that device `malloc`/`free` have actually
   disappeared. Passing noncontiguous Fortran array sections to the existing
   column interface can cause new temporaries. A persistent buffer alone does
   not guarantee allocation-free execution.
3. Compare kernel and whole-step timings and numerical output against the frozen
   baseline. This measures the benefit of the workspace change, including any
   changes it causes to layout, register use and compiler optimization; it is
   not automatically a pure measurement of allocator contention.
4. Then tune scratch layout and working-set lifetime. For a one-thread-per-column
   mapping, adjacent columns at a fixed level should ideally have adjacent
   addresses. A layout with contiguous vertical storage per column is simpler
   for the existing interface but may have strided accesses across a warp.
   Changing layout needs an interface that avoids hidden packing temporaries.
5. If measurements still show substantial register or execution bottlenecks,
   split suitable phases into smaller kernels and expose parallelism in the
   independent level calculations. Preserve dependencies in the tridiagonal
   solves; a warp-per-column or parallel solver is a separate experiment with
   additional numerical validation.

The existing RRTMG scratch pools provide a local precedent for reusable storage.
One thread per column is a reasonable first baseline and is not, by itself,
evidence that the whole mapping must be replaced. Likewise, declaring the
entire column routine sequential does not prevent independent columns from
running in parallel.

## What changing heap size establishes

CUDA device heap capacity is a limit on dynamic allocation. Increasing it does
not remove the compiled calls, change the vertical algorithm, or increase the
register file. See NVIDIA's [heap allocation documentation](https://docs.nvidia.com/cuda/archive/12.9.0/cuda-c-programming-guide/index.html#heap-memory-allocation).
An observed heap-size speedup could involve allocator behavior or memory layout;
an absent speedup would not show that allocation is cheap. The repeated 1, 2
and 4 GiB trials test this configuration choice, not the causal division of
kernel time.

Hardware counters and source/SASS samples, if available, can identify allocator
instructions, memory stalls, arithmetic and occupancy. Their percentages overlap
and should not be presented as four independent seconds that sum to 17.62.
Controlled implementation variants are needed to test the optimization effects.
