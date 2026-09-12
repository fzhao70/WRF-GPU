**WRF LES GPU performance review, 2026-09-10**

The strongest next code experiment is to reduce the atmospheric forcing copied into Noah-MP, followed by moving its wrapper mappings onto the GPU. Radiation remains a substantial target at the measured one-minute cadence. Smaller dynamics changes can follow without reopening the scratch-allocation experiments that previously regressed the full model. A wholesale communication rewrite needs a new multi-node timing budget first.

Three subagents independently read dynamics, Noah-MP/physics, and residency/MPI/I/O code. This review also re-extracted the eight R7 combo timing series from their original logs. No model source was changed, no binaries were rebuilt, and no new WRF performance jobs were run. Benefits of the proposed changes are unmeasured unless explicitly identified as historical results below.

The reviewed checkout is `83507e160` on `phase10-noahmp-pio`. The representative integrated fixture is R7 combo: 400x400x100, four V100 GPUs, four compute ranks, 2x2 decomposition, WSM6, Noah-MP, RRTMG LW/SW, dt=1 s, acoustic setting 6, and radt=1 minute. `run/namelist.input` instead selects 40x40x40 with land surface, microphysics and radiation disabled. It cannot establish performance of the integrated physics configuration.

Source and executable identity need separate treatment. The physics reviewer verified that the current Noah-MP wrapper/driver/forcing sources match the retained R7 build source, and the three radiation sources match its G pins. However, `main/wrf.exe` has SHA-256 `c04206879c12230b8fc14d184eae7711501ca27b6c29a2db7fe9f4f78a71047b`; the retained R7 G binary at `diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G` has SHA-256 `673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17`. Both were rehashed during this review. Use the latter as the reference for a new combined experiment, and construct a matching candidate from its recorded source. The performance records retain their existing scope and numerical limitations.

The following measurements set the priorities. Each row has its own experiment and denominator; they are not additive speedups.

| Evidence | Recorded result | Implication |
| --- | --- | --- |
| W8 Noah-MP port, four V100s, 400x400x100 | H 1.201240 s/step; G 0.516645; H/G 2.3251x | The column port already delivers a large measured improvement. |
| Phase 10 healthy-node reanchor | Host column-loop share 0.65733; about 19.6578 us/column-step on three exclusive nodes | The old 61.71 us, 83.71% share and 2.84x unexplained gap are superseded. |
| R7 incremental radiation residency, combo | Median window sum 780.640090 -> 771.292485 s over 596 steps; -1.197428% | Some residency work is already implemented; its gain is resolved in cumulative time. |
| R7 G, re-extracted here | Median of run medians 0.890370 s; median of run means 1.294115 s | Median timestep alone hides infrequent expensive work. |
| Phase 10 quilting, 600 steps | One I/O task reduces wall time 1.161% at two writes and 9.950% at eleven writes | Keep quilting, and evaluate its value at the actual output cadence. |

References: [W8 results](diagnostics/noahmp_port/w8_performance/W8_RESULTS.md), [Phase 10 N](PHASE10_TRACK_N_RESULTS.md), [R7 results](diagnostics/rrtmg_residency_merge/r7/R7_RESULTS.md), and [Phase 10 P](PHASE10_TRACK_P_RESULTS.md). Some older documents use `400^3` for 400x400x100; it does not mean 400x400x400.

Under the Phase 10 Amdahl model, making only the remaining column-loop work infinitely fast yields about `1 / ((1 - 0.65733) * 2.3251) = 1.255x` further speedup relative to W8 G. This assumes the rest of the step is unchanged. It does **not** bound improvements to the external wrapper, dynamics, radiation, communication or I/O. The W8 observer measured a narrower accelerator interval of 0.082213 s/step, including transfers and gaps but excluding preceding wrapper/preparation work. That interval is not the complete Noah-MP cost.

**1. Reduce Noah-MP atmospheric forcing to the levels its consumers read.**

`phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:558` copies every vertical level of DZ8W, T_PHY, QV_CURR, U_PHY and V_PHY; line 567 does the same for P8W. `NoahmpGpuDriverMod.F90:2087` then requests whole-array device updates for these six components.

The selected GPU consumers require much less:

| Field | Required levels | Consumer |
| --- | --- | --- |
| T_PHY, QV_CURR, U_PHY, V_PHY | 1 | `GpuForcingVarInTransferMod.F90:46` |
| P8W | 1, KTS, KTS+1 | `GpuForcingVarInTransferMod.F90:50` |
| DZ8W | 1 | `GpuConfigVarInTransferMod.F90:108`; dynamic refresh in `NoahmpGpuDriverMod.F90:1953` |

For the pinned KTS=1 case, 100 levels and a halo-padded 212x212 allocation give:

- Full six-array extent: `6 * 100 * 44,944 * 4 = 107,865,600 bytes/rank`.
- Required samples, retaining the same horizontal extent: `(5 + 2) * 44,944 * 4 = 1,258,432 bytes/rank`.
- Difference: 106.61 MB/rank, or **98.83% less logical payload for these six arrays**.

These are source-shape calculations, not measured PCIe traffic or a timestep-speedup prediction. The host mapping covers the tile, while the device-update directives name whole components; managed-memory behavior also affects actual movement.

Start with a GPU-path specialization that prepares only the required levels and transfers a compact, contiguous forcing buffer. Preserve the existing humidity conversion and pressure averaging, including their evaluation order. Keep full preparation available for any fallback that requires it. Check section lowering: replacing a whole array with a noncontiguous Fortran section can introduce a temporary and erase the benefit. A subsequent version can gather the required values directly from WRF fields on the device, avoiding the CPU read and re-upload altogether.

Measure the complete wrapper input map, requested/actual transfer bytes, host and GPU page migrations, and cumulative model time. This experiment differs from N0: N0 changed allocation bounds and found essentially no effect; this removes unused copying and data movement.

**2. Extend device ownership across the Noah-MP wrapper.**

Internal persistence is already present in `NoahmpGpuDriverMod.F90:918`. The remaining boundary includes host mapping in `NoahmpWRFmainMod.F90:533`, per-step input refresh in `NoahmpGpuDriverMod.F90:2094`, output return in `NoahmpGpuDriverMod.F90:2124`, and host output mapping in `NoahmpWRFmainMod.F90:754`.

[W4c](diagnostics/noahmp_port/w4_residency/W4C_RESULTS.md) documents an ordinary boundary of 107 H2D arrays and 162 D2H arrays, with 34,337,216 bytes/rank/step of D2H source payload. Those outputs currently have real wrapper consumers, so deleting updates alone is incorrect.

Port the corresponding wrapper gather/scatter operations together with the ownership change. Maintain a field-by-field record of the last writer, next consumer, and required synchronization point. Keep prognostic state and accumulators on the device; synchronize for actual host consumers, history/restart handling and fallback transitions. Retain initialization, mask changes, partial tiles and exceptional-column replay behavior. Existing per-step exported accumulations must still have the same values when consumed.

The old healthy-host input/output mapping times, 0.15471 and 0.03272 s, motivate examining this boundary but do not measure the current G wrapper. Price the current boundary before estimating a saving. Implement the six-field forcing reduction separately so the effects can be attributed.

**3. Target radiation using cumulative time and a fresh per-call breakdown.**

The R7 reanalysis below uses steps 4 through 599, exactly 596 samples per run. Each has nine radiation-containing steps at 61, 121, 181, 241, 301, 361, 421, 481 and 541. Their membership also matches R7's fixed timing threshold of 1.339822500 s. The input's radt=1 minute and dt=1 s independently explain this cadence.

| R7 G run | Window sum, s | Radiation-containing steps, s | Other 587 steps, s |
| --- | ---: | ---: | ---: |
| combo_02_G | 770.388300 | 247.342150 | 523.046150 |
| combo_04_G | 771.167790 | 247.061960 | 524.105830 |
| combo_06_G | 772.587250 | 247.467150 | 525.120100 |
| combo_08_G | 771.417180 | 248.219550 | 523.197630 |

The median per-run fraction on radiation-containing steps is **32.0718%**. These are whole-model steps, not isolated radiation times. Subtracting nine ordinary-step medians from each run's radiation-step sum gives an **estimated** radiation-associated excess of 31.0322% of the window. That subtraction assumes the other work on radiation steps resembles ordinary work. It is useful for prioritization, not causal attribution to a particular radiation kernel. The primary data are `diagnostics/rrtmg_residency_merge/r7/results.5848763.casper-pbs.yJbTKd/combo_*/rsl.error.0000`.

The source exposes a specific experiment: longwave's outer wrapper still has large automatic staging arrays at `phys/module_ra_rrtmg_lw.F:13725`, including five `(ngptlw,nslot,nlayers)` arrays at line 13767 and further staging at line 13798. Its inner solver pools already reuse allocations (`:12246`). Shortwave already retains its outer staging workspace (`phys/module_ra_rrtmg_sw.F:12025`, `:12373`).

Measure LW/SW driver preparation, outer allocation, staging, solver execution and scatter separately. If recurring LW allocation or page migration is material, compare a persistent outer LW workspace against the current implementation. Keep the same capacity, initialization, and field arithmetic; account for retained memory and the existing fixed-domain/geometry restrictions. Measure the following ordinary steps as well, since an allocation change can move faults elsewhere. An automatic array declaration alone does not establish expensive runtime allocation.

As a scale illustration, halving a verified component that consumes 31% of a run would reduce total time by 15.5%, or give about 1.18x speedup. There is no evidence yet that persistent LW staging could halve that component. Hold radiation cadence and physics fixed while testing implementation changes.

**4. Run narrow dynamics experiments that preserve storage behavior.**

| Candidate | Current source | Experiment |
| --- | --- | --- |
| Broader parallel mapping of Y-advection | `dyn_em/module_advect_em.F:552`, `:616`; corresponding pairs 1988/2057, 3501/3565, 4915/5017 | The full 3D fqy arrays already exist, but gangs are distributed over j alone. Test a periodic H5 path distributing independent (j,k,i) work over more gangs, keeping i contiguous, separate face-flux/divergence phases, and unchanged scratch allocations. Start with one scalar path. |
| Same-cell acoustic fusion | `dyn_em/module_small_step_em.F:862` -> 871, 921 -> 930, 1181 -> 1205 | Combine pre-add and subsequent cell update where bounds and dependencies allow it. Preserve t_ave and floating-point operation order. Avoid recombining the large kernels that were successfully split earlier. |
| Shared diffusion setup across tracers | `dyn_em/module_diffusion_em.F:3944`, `:3997`; caller loop at `:3096` | Price repeated xkxavg/geometry passes, then test one coefficient-stage fusion or reuse across moisture species. TKE uses a different diffusivity and needs separate treatment. |

With the fixed acoustic setting, RK3 performs 1+3+6 acoustic iterations per outer step (`dyn_em/solve_em.F:612`). The three small pre-add fusions could remove 30 launches per outer step and associated array passes. Historical profiled time in those pre-add kernels was only about 2.5 ms/step, so this is a modest candidate. Neither this number nor the historical Y-kernel timings are percentages of today's integrated unprofiled step.

For each change, collect launch geometry, register usage, kernel time, complete timestep time and whole-step page migrations. Faster kernels are insufficient if the model slows down.

**5. Improve scaling and GPU resource efficiency with the current integrated workload.**

CUDA-aware halo buffers already use `acc_malloc` in `external/RSL_LITE/buf_for_proc.c:66`; the four-byte ikj pack kernels already use async(1) in `f_pack.F90:153`. MPI posts are followed immediately by waits in `c_code.c:1041`; unpack at `f_pack.F90:227` remains synchronous. Thus overlap is possible structurally, but is not an unimplemented prerequisite for GPU-aware communication.

First compare supported domain decompositions and CPU/GPU placement using the same executable and compute-rank count. Then measure strong scaling at a fixed global domain and weak scaling at fixed work per GPU. Report both elapsed time and GPU-hours per simulated hour. For fixed simulated duration, GPU cost is proportional to `N_GPU * wall_time`; more GPUs can shorten a run while increasing this cost. Use one compute rank per GPU as the established starting point, and add the I/O rank separately.

Use low-overhead rank-wise MPI timing to distinguish waiting for late producers from actual transfer. Only develop interior/boundary overlap if the current exposed communication budget warrants its extra launches, buffers and dependencies. Do not sum overlapping GPU and CPU intervals into an artificial total.

A smaller source candidate is avoiding whole diagnostic halo exchanges when the associated feature is globally disabled. `dyn_em/module_after_all_rk_steps.F:140` includes tornado/hailcast exchanges unconditionally; generated `inc/HALO_EM_PHYS_HCW_inline.inc:23` guards inactive arrays but still calls exchange at line 45. First attribute zero-byte sends to these call sites. Any guard must agree across communicating ranks and preserve the enabled path; the historical empty-message fraction alone does not establish a saving. Make durable changes in the caller or generation source, not only generated include files.

**6. Retain quilting and optimize its remaining boundary only when output volume warrants it.**

One I/O task already captures the resolved gain. A second task did not show a consistent wall-time benefit in Phase 10. Keep four compute ranks/four GPUs plus one I/O rank when reproducing that setup.

Quilting still packs fields on the compute-rank host: `frame/module_io_quilt_old.F:5004` passes a field section to `int_pack_data`, and `frame/pack_utils.c:63` copies it on the CPU. A GPU snapshot buffer followed by explicit host staging could avoid migrating original model fields during output, but this needs evidence from the write step, subsequent fault tail and final drain. Current q1 handoff time is 2.201% of full wall time at frequent cadence and 0.451% at sparse cadence; these are not measurements of the entire asynchronous I/O critical path.

I/O workers also created 402 MiB GPU contexts in the measured binder arrangement. Trace their first accelerator API before changing worker binding. They enter quilting during `share/init_modules.F:75`, before the later compute initialization. Removing unwanted contexts is a memory-capacity opportunity; no timing penalty was established.

The prior experiments rule out several tempting starting points:

| Proposed shortcut | Existing evidence |
| --- | --- |
| Remove Noah-MP default initialization or flatten structures to save instructions | A1 removed 37.05% of static instructions for only 1.0167x kernel speedup; A1b duplicated the same calls with essentially no timing effect. Existing dead AoS removal is already present in `GpuVarType.F90:20`. See [A1/A2](diagnostics/noahmp_standalone/A1_A2_RESULTS_2026-09-02.md). |
| Repeat the N0 layout or N1 iteration explanation of the old host gap | Phase 10 established a degraded-node comparison. N0 found 1.0048x; N1 did not explain the old target. Neither establishes a remaining current gap. |
| Turn on -Mstack_arrays | The current `dyn_em/Makefile:82` records a 3x slowdown and failed numerical gates. |
| Remap the first advance_mu_t recurrence or persist a few scratch arrays in isolation | Historical local improvements moved UM faults to other routines; the recurrence/diffusion trial changed clean step time 0.16449 -> 0.16648 s. |
| Assume MPI is about 42% of the step | Historical Nsight collection inflated total step time 2.18x and MPI about 9x. Direct MPI timing found only 12-21 ms/step in the old dry case. This is a reason to remeasure, not a current integrated share. |
| Disable GPUDirect RDMA based on a bandwidth microbenchmark | The real eight-GPU/two-node WRF A/B was about 4.5% slower with GDR disabled; two repeats per arm limit the magnitude claim. Keep it enabled. |
| Reapply RRTMG g-point vectorization or blindly enlarge batches | LW source at `:14169` records a 3.2x regression; SW at `:12041` records the completed 512/1024/2048 sweep. |

The retained dynamics/MPI history is in the sibling directory `/glade/derecho/scratch/fzhao/WRF-GPU/phase0`, not a `phase0` directory inside this checkout. Particularly relevant files are `KERNEL_EFFICIENCY.md`, `HALO_AND_STEP_BUDGET.md`, `PROFILE_AT_HEAD_2026-07-26.md`, and `halo_msgsize/RESULTS_gdr_ab.md`. These campaigns constrain hypotheses but do not supply current full-physics timings.

The next measurement should use the pinned integrated fixture and four or more interleaved reference/candidate repeats in the same exclusive allocation. Verify physical GPU assignment, node identity, clocks and source/executable/input hashes; retain disturbed samples with their evidence rather than silently selecting favorable runs. Hold dt, acoustic substeps, physics, radiation cadence and output volume fixed. Preserve the existing exactness/numerical contracts and exercise affected fallback, mask, tile and output behavior; use the repository's existing validation infrastructure and [port procedure](UNIVERSAL_PORT_GATE.md) when implementing changes.

Record full launch wall time including startup and final I/O drain, a fixed cumulative stepping window, ordinary-step statistics, radiation-containing steps, peak memory, and resource cost. For the immediate forcing experiment, add wrapper input/output, GPU dispatcher and host/device boundary timings. Compare instrumented and uninstrumented output and step time before interpreting the instrumentation.

Use a short Nsight Systems trace to locate dependencies and transfers. CPU/GPU unified-memory fault collection can materially perturb runtime, so use a separate unprofiled run for performance claims; NVIDIA documents this overhead in its [Nsight Systems guide](https://docs.nvidia.com/nsight-systems/UserGuide/index.html). `NVCOMPILER_ACC_TIME=1` is another diagnostic pass and should not be combined with CUDA profiler collection, as documented in the [HPC SDK 25.9 guide](https://docs.nvidia.com/hpc-sdk/archive/25.9/compilers/hpc-compilers-user-guide/index.html#profiling-accelerator-kernels).

If reliable hardware counters become available, measure memory throughput, local-memory traffic, achieved occupancy and dependency stalls for only the remaining top kernels. Earlier Casper runs reported `ERR_NVGPUCTRPERM`, and their occupancy tables were theoretical estimates. Also select a tool version that supports V100: current [Nsight Compute release notes](https://docs.nvidia.com/nsight-compute/ReleaseNotes/index.html#gpu-support) list Volta as unsupported. Counter access and GPU support must both be established before planning counter-based experiments.

Async execution and CUDA graphs are later options if a fresh timeline demonstrates substantial launch gaps. Begin with a bounded region and explicit consumer waits. Graph replay requires stable addresses and captured scalar/control-flow semantics; ordinary host computation is not replayed. These constraints are documented in the [HPC SDK 25.9 graph guidance](https://docs.nvidia.com/hpc-sdk/archive/25.9/compilers/hpc-compilers-user-guide/index.html). A graph around the complete timestep, including MPI, changing buffers and host physics, is not the first experiment.

The recommended implementation order is: establish the current integrated timing budget; prototype thin Noah-MP atmospheric forcing; extend wrapper/device ownership if its measured cost warrants it; investigate LW outer staging; then evaluate the narrow advection/acoustic changes and the production scaling matrix. Keep only changes whose whole-model benefit exceeds paired run variability while satisfying the existing numerical contract.
