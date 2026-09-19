# Phase 15 — the GPU step, measured

Derecho, account `WYOM0247`, 2026-09-17/18.  Phase-13 real case (250×250×60, specified BC,
all-water, WSM6, repaired YSU, Noah-MP, RRTMG LW/SW), **60 timesteps**, fixed `dt=40` s.

Jobs: **7508458** GPU build, **7508503** CPU build, **7508538** all six GPU timing arms on one
node, **7508598** CPU 64 ranks, **7519860** CPU 128 ranks, **7517012** eleven Nsight passes,
**7519861** export and analysis.  Binaries: GPU `6af974cc…`, CPU `5e61e6c9…`, both from
committed `ec6c1eb32`.

## Headline

**Four A100s are 1.36× slower than a Derecho CPU node with radiation off, and the reason is not
overhead around the kernels — it is the kernels.  The GPU is busy 48.9% of an ordinary step, and
its busy time alone (0.15140 s) is already two-thirds of the CPU's entire step (0.22734 s).**

The A100 issues an instruction on **1.41% of cycles** and uses **1.36% of its DRAM read
bandwidth**.  The host thread spends **45.5% of its non-profiler CPU time inside
`libcuda.so`** — the unified-memory fault handler — and only **9.3% inside WRF's own code**.
Managed memory moves **245 MB onto the device and 245 MB off it, per rank, every step**, in
9,529 separate transfers.

## The 60-step curve

`Timing for main`, clean (uninstrumented) passes.  Step 1 is startup (6–9 s), steps 2–4 ramp,
**step 31 carries the 20-minute history write** (1.72 s at 4 GPUs), and with radiation on
`STEPRA=8` puts radiation on steps 9, 17, 25, 33, 41, 49 and 57.  "Ordinary step" below is the
mean over steps 5–60 excluding those seven radiation steps and step 31: **48 steps**.

| ordinary step, s | 1×A100 | 2×A100 | 4×A100 | CPU 64 | CPU 128 |
| --- | ---: | ---: | ---: | ---: | ---: |
| radiation off | 0.83997 | 0.47609 | **0.30953** | 0.22960 | **0.22734** |
| radiation on | 0.83603 | 0.50355 | 0.37446 | 0.23157 | 0.22827 |
| radiation step | 14.9374 | 7.7100 | 4.0257 | 1.95364 | **1.78235** |

Repeat span between the two clean passes of an arm is ≤ 0.00127 s everywhere (≤ 0.4%).
`WRF_PROF=1` costs ≤ 0.21%.  The 4×A100 radiation-off figure reproduces phase 14's 0.30571 to
within 1.25%, and the 64-rank CPU figure reproduces phase 14's 0.22789 to within 0.75%, on
different nodes and from independently rebuilt binaries.

| verdict, radiation off | |
| --- | --- |
| CPU 128 ranks vs 4×A100 | **CPU 1.362× faster** |
| CPU 64 ranks vs 4×A100 | CPU 1.348× faster |
| CPU 64 → 128 ranks | 1.010× — **the CPU is already saturated at half a node** |
| radiation step, CPU 128 vs 4×A100 | **CPU 2.259× faster** |

Half a Derecho CPU node beats the whole 4-GPU node, and adding the other half buys the CPU
nothing, so this is not a case of the CPU winning on core count.

### Scaling, measured within one node

Phase 13 ran its 1-, 2- and 4-GPU arms on three different nodes; these all share one node and
one binary.

| radiation off | 1→2 | 2→4 | 1→4 |
| --- | --- | --- | --- |
| ordinary step | 1.764× | 1.538× | 2.714× (68% of ideal) |
| radiation step | 1.937× | 1.915× | **3.711× (93% of ideal)** |

Radiation scales almost perfectly and still loses to the CPU by 2.26×.  Scaling is not the
problem with radiation; throughput is.

## Where an ordinary 4-GPU step goes

Nsight Systems, radiation off, rank 0, the eight steps 21–28 selected by an NVTX range the model
pushes itself.  **GPU columns are device timestamps, which host-side tracing does not inflate**;
they are quoted against the *clean* step, never the profiled one.

| | 1×A100 | 2×A100 | 4×A100 |
| --- | ---: | ---: | ---: |
| clean ordinary step | 0.83997 | 0.47609 | 0.30953 |
| GPU kernels (union) | 0.42322 | 0.21499 | **0.12937** |
| GPU copy engine | 0.12101 | 0.07667 | **0.04711** |
| GPU busy (union of all device activity) | 0.46953 | 0.24711 | **0.15140** |
| GPU busy as a fraction of the step | 55.9% | 51.9% | **48.9%** |
| GPU idle | 0.37044 | 0.22898 | 0.15813 |

Component scaling 1→4: kernels 3.27×, copy engine 2.57×, busy 3.10×, **idle only 2.34×**.  The
idle fraction therefore grows with GPU count, which is the whole of the scaling shortfall.

### The ceiling this puts on any further optimisation

| if we could … | 4×A100 step | vs CPU 128 (0.22734) |
| --- | ---: | --- |
| remove **all** GPU idle — every launch gap, host touch and MPI wait | 0.15140 | 1.50× faster |
| …and also remove **all** managed-memory copying | 0.12937 | 1.76× faster |
| …and also make YSU's kernel free | 0.10921 | 2.08× faster |

So the answer to "why is 4×A100 still slower than the CPU without RRTMG" is not a missing port
or a fixable stall: **a perfect port of the current kernels would win by 1.5×, and only by
attacking the kernels themselves does the margin become interesting.**

## Why the device is idle: the host is in the CUDA driver

CPU sampling (`--sample=process-tree`), rank 0, 10,126 samples over the window:

| module | share | excluding the profiler's own libraries |
| --- | ---: | ---: |
| `libcuda.so` (NVIDIA driver / UVM fault handler) | 39.6% | **45.5%** |
| `libopen-pal.so` + `libmpi.so` (MPI progress engine) | 25.9% | 29.8% |
| Nsight injection + CUPTI (profiler overhead) | 13.0% | — |
| **`wrf.exe` (the model's own host code)** | **8.1%** | **9.3%** |
| libc, vdso, `ld-linux`, kernel | 10.4% | 12.0% |
| OpenACC runtime (`libacchost`, `libaccdevice`) | 2.1% | 2.4% |
| other | 0.9% | 1.0% |

The named WRF leaf symbols are `noahmpwrfmain` and `pbl_driver`; the MPI leaves are
`mca_btl_sm_component_progress`, `opal_progress` and `ompi_request_default_wait`, i.e. spinning
inside `MPI_Wait`.  **The host is not slow because WRF's host code is slow.  It is slow because
it is servicing the unified-memory fault path.**

## Managed memory: the pages ping-pong

Unified-memory transfers and page faults, per rank per step, from the `--cuda-um-*-page-faults`
passes:

| arm | H2D | D2H | transfers | copy-engine time | GPU page faults | CPU page faults |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1×A100, rad off | 843.5 MB | 843.9 MB | 27,503 | 0.1236 s | 17,035 | 2,604 |
| 2×A100, rad off | 466.5 MB | 466.5 MB | 16,998 | 0.0719 s | 9,785 | 1,523 |
| 4×A100, rad off | 244.8 MB | 245.1 MB | 9,529 | 0.0410 s | 7,591 | 910 |
| 4×A100, rad **on** | 280.2 MB | 274.7 MB | 11,077 | 0.0450 s | 14,427 | 1,236 |

Three things follow.

* **H2D and D2H are equal to three significant figures in every arm.**  Nothing is being staged
  once and kept; the same pages are dragged to the host and back every step.
* **The node-aggregate volume barely falls with decomposition** — 0.84 GB each way at 1 GPU,
  0.93 at 2, 0.98 at 4.  Splitting the domain does not reduce the migration; it only spreads it.
  At 4 GPUs the node moves **1.96 GB across PCIe every 0.31 s**.
* Phase 14 reported "explicit data movement is 0.5% of device time" from
  `NVCOMPILER_ACC_TIME`.  That was true and misleading: the copy-engine time measured here is
  **36.4% of kernel time**, nearly two orders of magnitude more, because `NVCOMPILER_ACC_TIME`
  reports only explicit data clauses and cannot see page migration at all.  This is the first
  direct measurement of the `mem:managed` cost that phases 3–14 could only infer.

## The kernels are not using the machine

GPU hardware-metric sampling at 10 kHz, 45,020 samples, 4×A100 radiation off, rank 0.  These are
averages over the whole window, so they include GPU-idle time.

| metric | % of peak |
| --- | ---: |
| SMs Active | 17.13 |
| Compute Warps in Flight | 5.60 (7.15 of 128 warps per cycle) |
| **SM Issue** | **1.41** |
| DRAM Read Bandwidth | 1.36 |
| DRAM Write Bandwidth | 1.05 |
| PCIe TX / RX | 2.70 / 2.07 |
| Tensor Active | 0.17 |

**Neither compute-bound nor bandwidth-bound.**  This is the hardware confirmation of phase 13's
inference from the A100-vs-V100 null result: a device with twice the bandwidth gave 1.5% because
the code was using 1% of the first device's bandwidth.

Kernel inventory, rank 0, 4×A100, radiation off: **337 distinct kernels, 3,188 launches per rank
per step, 0.12937 s of kernel time.  The median kernel's mean duration is 15.2 µs; 61.5% of all
launches are under 20 µs and together carry 9.9% of the kernel time.**

| kernel | launches/step | s/step | % of kernel time | mean |
| --- | ---: | ---: | ---: | ---: |
| `module_bl_ysu_ysu_373` | 1 | 0.02016 | **15.8%** | 20.16 ms |
| `f_pack_int_ikj_152` (halo pack) | 552 | 0.01279 | 10.1% | 23.2 µs |
| `module_bc_set_physical_bc3d_924` | 151 | 0.00689 | 5.4% | 45.7 µs |
| `noahmpwrfmain_545` | 1 | 0.00663 | 5.2% | 6.63 ms |
| `advance_mu_t_1181` | 10 | 0.00471 | 3.7% | 471 µs |
| `update_phys_fields_1264` | 1 | 0.00442 | 3.5% | 4.42 ms |
| `curvature_4554` | 3 | 0.00427 | 3.3% | 1.42 ms |
| `advance_w_1407` | 10 | 0.00411 | 3.2% | 411 µs |
| `moist_physics_prep_em` | 1 | 0.00345 | 2.7% | 3.45 ms |
| `f_unpack_int_ikj_200` (halo unpack) | 552 | 0.00196 | 1.5% | 3.6 µs |

**YSU is one kernel of 123 blocks × 128 threads with 254 registers per thread** — about one wave
on 108 SMs, and the register count caps residency at two blocks per SM.  It is 15.8% of all
kernel time in a single launch that cannot fill the device.

**Noah-MP costs 6.63 ms per step on a domain with no land at all** (`LANDMASK=0` everywhere),
which phase 14 also found and which is still unfixed.

## Nsight Compute: the port is two different codes

Jobs 7522066 and 7526406, eight kernels chosen by the nsys ranking, rank 0, one launch window
inside step 25.  **Occupancy, grid, block and register counts are exact.  The throughput
percentages are measured under `--cache-control all`, which flushes between replay passes, so
read them as a comparison between kernels and not as absolute steady-state figures; the ncu
durations are sums over replay passes and are not comparable with the nsys times above, which
is why no time in this document comes from ncu.**

| kernel | grid | regs | achieved occupancy | issue active | SM throughput | DRAM | top stall (cycles/instruction) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| `update_phys_fields` | 7,203 | 39 | 61.6% | 65.0% | 56.4% | 31.6% | long scoreboard 4.4 |
| `advance_mu_t` | 7,088 | 38 | 60.0% | 64.4% | 53.4% | 41.4% | long scoreboard 6.0 |
| `curvature` | 7,145 | 38 | 59.1% | 52.3% | 42.9% | **70.5%** | long scoreboard 9.4 |
| `advance_w` | 7,088 | 43 | 52.1% | 51.7% | 44.6% | 62.0% | long scoreboard 10.1 |
| `f_pack_int_ikj` (halo) | 242 | 37 | 13.1% | 13.6% | 6.5% | 2.3% | long scoreboard 4.3 |
| `noahmpwrfmain` | 123 | 116 | **7.2%** | 10.3% | 5.5% | 11.5% | long scoreboard 4.9 |
| `ysu` | 123 | **254** | **7.2%** | **1.6%** | 1.4% | 18.1% | **long scoreboard 65.6** |
| `set_physical_bc3d` | 62 | 34 | **5.5%** | 3.6% | 1.1% | 8.1% | long scoreboard 10.7 |

**The dycore port is healthy and the physics port is not.**  The four cell-parallel dycore
kernels run at 52–62% occupancy, issue on half to two-thirds of cycles, and pull 32–70% of DRAM
peak — that is a bandwidth-bound kernel doing its job.  The column-parallel physics kernels run
at 5–13% occupancy and issue on 1.6–13.6% of cycles.  They are the same model, compiled by the
same compiler, on the same device, in the same step.

YSU is the extreme: **65.6 cycles of memory-dependency stall per issued instruction**, with 4.62
resident warps per SM to hide them.  Its 254 registers cap theoretical occupancy at 12.5%, but
that cap never binds — see the census below.

## The occupancy census: 105 kernels, and the limiter is grid size

`results/kernel_occupancy_census.csv` derives, for all 337 kernels in the 4-GPU radiation-off
trace, the threads launched, the register-limited blocks per SM, and the occupancy the grid can
actually deliver on 108 SMs.

| family | kernels | s/step | share of kernel time | occupancy the grid can deliver |
| --- | ---: | ---: | ---: | ---: |
| one thread per **cell** (dycore) | 193 | 0.04553 | 35.8% | **71.7%** |
| one thread per **column** (physics) | 105 | 0.05264 | **41.4%** | **7.1%** |

**For all 105 column-parallel kernels the limiter is grid size, not registers.**  YSU launches
123 blocks onto 108 SMs, so most SMs receive one block: 1.14 waves x 4 warps / 64 = 7.12%, and
ncu measured 7.22% achieved.  The register limit (2 blocks per SM) would only bind on the 15
SMs that receive two.  **Cutting register pressure buys nothing until the thread count rises.**

Corroboration from the arms: the node executes **22% more kernel time on 4 GPUs than on 1**
(4 x 0.12937 = 0.517 rank-s against 0.423 rank-s).  That surcharge is the column family losing
waves as the domain is decomposed - at 1 GPU YSU has 4.5 waves, at 4 GPUs 1.14.

## Which host code drags the pages back

The CPU page-fault records carry the faulting instruction pointer, and `wrf.exe` is a
non-relocatable executable, so `addr2line` resolves them with no extra run.  Rank 0, the same
eight steps, 6,663 CPU faults inside `wrf.exe`:

| routine | file | share of CPU faults | `!$acc` in body | host DO-loops |
| --- | --- | ---: | ---: | ---: |
| `spec_bdytend` | `share/module_bc.F:1496` | 21.25% | **0** | 12 |
| `moist_physics_finish_em` | `dyn_em/module_big_step_utilities_em.F:5885` | 16.43% | **0** | 6 |
| `spec_bdy_final` | `share/module_bc.F:2146` | 13.33% | **0** | 12 |
| `phy_prep_part2` | `dyn_em/module_big_step_utilities_em.F:5253` | 12.19% | **0** | **78** |
| `pbl_driver` | `phys/module_pbl_driver.F` | 10.93% | ported | — |
| `surface_driver` | `phys/module_surface_driver.F` | 10.09% | ported | — |
| `noahmpwrfmain` | `phys/noahmp/...` | 7.43% | ported | — |
| `curvature` | `dyn_em/module_big_step_utilities_em.F:4427` | 6.12% | 6 | — |
| `cal_deform_and_div` | `dyn_em/module_diffusion_em.F:17` | 1.64% | 64 | — |

**Four routines carrying zero OpenACC directives and 108 host DO-loops between them account for
63.2% of all CPU page faults.**  They are the same class phase 14 ported for five *other*
routines, which returned -34.18%.  Phase 14 stopped at five; these are the next four.

The remaining 34.6% comes from routines that *are* ported, i.e. residual host touches inside
partially ported code.  Naming the arrays those touch needs the address map, which is phase 16.

Migration cause tells us the volume is amplification, not fault volume: of the 1,965 MB moved
each way per rank per eight steps, only 288 MB host-to-device and 28 MB device-to-host are
charged to page faults; **the rest is the driver's speculative prefetch**, roughly a 7x
amplification of each fault.  Killing faults therefore kills most of the volume, which is the
argument for trying `cudaMemAdvise` before restructuring allocation.

## Sections, and the part no timer covers

Per-section timers (upstream WRF's own 55 `BENCH_*` boundaries, made real), mean over steps of
the max across compute ranks, radiation off:

| section | 1×A100 | 2×A100 | 4×A100 | % of the 4-GPU step |
| --- | ---: | ---: | ---: | ---: |
| `surface_driver` (+ LSM) | 0.14883 | 0.08385 | 0.05107 | **16.1%** |
| `pbl_driver` (YSU) | 0.12699 | 0.07597 | 0.03804 | 12.0% |
| `relax_bdy_dry` | 0.07704 | 0.04739 | 0.02631 | 8.3% |
| moist physics finish | 0.05424 | 0.03177 | 0.01990 | 6.3% |
| RK tendencies | 0.05779 | 0.03025 | 0.01956 | 6.2% |
| **leaf coverage** | **89.0%** | **81.5%** | **77.0%** | |
| **untimed remainder** | 0.0927 | 0.0895 | **0.0732** | 23.0% |

The untimed remainder is nearly independent of GPU count (it falls only 1.27× from 1 to 4 GPUs
while the timed work falls 3.06×), which is the Amdahl term behind the 68% scaling efficiency.
Subtracting the NVTX section ranges from the step in the timeline shows what it contains: at 4
GPUs it holds `MPI_Wait`, the 416 halo-pack and 416 halo-unpack launches that sit outside any
timer, and `update_phys_fields`.  At 1 GPU there are no halos at all and the remainder is still
0.0927 s, so it is not only halos.

## Two findings that are new to this phase

**Enabling radiation costs the GPU 21% on its *ordinary* steps, and costs the CPU nothing.**
At 4 GPUs the ordinary step goes 0.30953 → 0.37446 when `ra_lw_physics`/`ra_sw_physics` are
switched on, and at 2 GPUs 0.47609 → 0.50355, while the CPU moves 0.22960 → 0.23157 (+0.9%) and
**1 GPU shows no penalty at all** (0.83997 → 0.83603).  The radiation-on UVM pass shows the
mechanism's signature: GPU page faults per rank per step nearly double, 7,591 → 14,427, on steps
that do no radiation.  Radiation's managed allocations are evidently being migrated back and
forth between the calls that use them, and only when the domain is decomposed.  Not explained.

**The step time is not stationary across the run.**  At 4 GPUs radiation off, steps 5–30 average
0.3013 s and steps 32–60 average 0.3167 s (+5.1%); with radiation on the drift runs the other
way, 0.4091 → 0.3435 (−16%).  The 20-minute history write at step 31 sits on the boundary in
both cases.  Any measurement shorter than ~30 steps samples only one side of this and phase 13's
30-step runs did exactly that.

## Ranked actions

1. **Kill the managed-memory ping-pong.**  245 MB each way per rank per step, 9,529 transfers,
   0.041 s of copy-engine time, and the `libcuda.so` fault handling that is 45.5% of host CPU
   time.  This is one mechanism costing both the largest slice of GPU busy time (31% of it) and
   the largest slice of host time.  Direction: true device residency for the prognostic state
   (explicit `!$acc enter data` for the grid, `mem:separate`), not more directives on loops.
   Note that phase 12 found `mem:separate` blocked four ways for Noah-MP; that assessment was
   made without this measurement and should be re-taken against it.
2. **Give YSU more than one wave.**  15.8% of kernel time in a single 123-block launch with 254
   registers per thread.  Either split the column loop so the grid is ≥ 4 waves, or cut the
   register count so more blocks are resident.
3. **Batch the 3,188 launches per rank per step.**  61.5% of them are under 20 µs.  The 1,104
   halo pack/unpack launches and the 151 `set_physical_bc3d` launches are the two structured
   families; both are already known and neither has been batched.
4. **Explain the radiation tax on ordinary steps** (finding above).  It is 21% of the 4-GPU
   ordinary step and appears only with decomposition.
5. **Stop running Noah-MP on water.**  6.63 ms/step, 5.2% of kernel time, on a domain with
   `LANDMASK=0` in all 62,001 cells.

## What this establishes, and what it does not

Establishes, by measurement rather than inference: the GPU-vs-CPU deficit is in kernel
throughput, not in launch overhead or host code; the `mem:managed` migration is real, symmetric,
and 26× larger than the explicit copies; the device runs at 1.41% issue rate and 1.36% DRAM
bandwidth; the ordinary-step scaling shortfall is a ~0.08 s/step rank-independent remainder.

Does not establish: which specific arrays are migrating (the fault records carry addresses, not
symbols — that needs a targeted pass); why radiation taxes ordinary steps; whether
`mem:separate` is reachable for this tree.  Nsight Compute per-kernel counters were not run in
this phase — `scripts/profile_ncu.pbs` and `scripts/ncu_targets.txt` are ready and the kernel
ranking above is the input they need.

### Caveats

* Profiled-run wall clocks are inflated (0.30953 → 0.46363 at 4 GPUs, +50%) because tracing every
  CUDA API call inflates exactly the launch path under study.  No s/step figure in this document
  comes from a profiled run; the GPU busy/kernel/copy figures are device timestamps and the
  host-sampling shares are given with the profiler's own 13.0% shown separately.
* The GPU build is `-O2` and the CPU build `-O3 -fast`, each as it would be deployed.
* The CPU arm carries one quilting rank, as every GPU arm does; at 128 ranks that needs
  `--bind-to core:overload-allowed`, since 129 processes do not fit 128 cores.
* Rank placement: GPU node `--map-by slot`, CPU node `--map-by numa`.  The two are opposite and
  either default costs a factor of three (phase-14 jobs 7501266 and 7501400).
