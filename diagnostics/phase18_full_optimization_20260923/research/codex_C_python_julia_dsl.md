I used web sources only and wrote no files. **NR** below means *not established by the sources I could inspect*, rather than evidence that a technique is absent. “Lesson” bullets are my inferences for your WRF port; their supporting evidence is linked. I distinguish historical papers from current documentation, and component speedups from full-model throughput.

## 1. Pace — Python, GT4Py and DaCe

- **Port and programming model.** Pace v0.2 covers the “nonhydrostatic FV3 dynamical core and GFDL cloud microphysics,” using Python with GT4Py and DaCe. This is the scope documented in the [2023 GMD paper](https://gmd.copernicus.org/articles/16/2719/2023/); it does not establish a port of the complete radiation/physics suite.
- **Removing Python overhead.** DaCe constructs a “single SDFG” across the program, enabling compilation of orchestration, optimization across function boundaries, persistent layout decisions and allocation outside the critical path. GPU/CPU array interfaces map “CuPy arrays to GPU pointers” and “NumPy to CPU.” These are compiler-managed device arrays; the paper does not establish CUDA managed-memory allocation. [SC22, §V-B](https://spcl.inf.ethz.ch/Publications/.pdf/pyfv3-sc22.pdf)
- **Fusion and layout.** The implementation fuses compatible stencil regions, caches vertical values in registers and replaces suitable temporaries with “local scalars.” Its GPU layout is “I-contiguous.” Alignment/padding improved one measured stencil by **20 μs, approximately 5%**. [SC22, §§VI–VII](https://spcl.inf.ethz.ch/Publications/.pdf/pyfv3-sc22.pdf)
- **Measured gains.** On Piz Daint, the comparison used a **P100 16 GB** versus the node’s **12-core Xeon E5-2690 v3**, with a tuned Fortran configuration of **6 MPI ranks × 4 threads**. For **192×192×80 FP64** cells per node, Table III reports **16.36 s Fortran → 4.61 s optimized Python/GT4Py/DaCe: 3.55×**. Within the Python implementation, scheduling changes reduced **10.87 → 5.56 s**, reported as **1.96×**. These are different comparisons. [SC22, Tables II–III](https://spcl.inf.ethz.ch/Publications/.pdf/pyfv3-sc22.pdf)
- **Validation.** The GMD version was validated in **double precision**, using hierarchical comparisons with serialized Fortran states; the default relative tolerance was **10⁻¹⁴**, adjusted where numerical transformations required it. [GMD, §4](https://gmd.copernicus.org/articles/16/2719/2023/)

**Lessons / differences**

- Compile and optimize the orchestration around kernels as well as individual stencils. The evidence is Pace’s program-wide SDFG and the **10.87 → 5.56 s** scheduling improvement—not a claim that Python itself accelerates Fortran. [SC22](https://spcl.inf.ethz.ch/Publications/.pdf/pyfv3-sc22.pdf)
- Avoid allocations and repeated per-level dispatch in the timestep: the GMD implementation explicitly discusses allocation during initialization and “merged stencils.” [GMD](https://gmd.copernicus.org/articles/16/2719/2023/)

**NR:** a CUDA-graph contribution, managed-memory allocator details, or a radiation speedup in these Pace papers.

## 2. NDSL and NASA GEOS — a hybrid migration

- **Port/model.** NDSL is the NOAA/GFDL–NASA DSL infrastructure, using “GT4Py (the `cartesian` flavor)” and “DaCe.” It supplies infrastructure around computational kernels, rather than constituting an entire atmosphere model itself. [NDSL repository](https://github.com/NOAA-GFDL/NDSL)
- **Hybrid implementation.** NASA’s GEOS work combines the Python DSL FV3 core with Fortran physics ported through OpenACC: “Development remains in Fortran.” The benchmark explicitly labels the application “Hybrid GPU/CPU.” [NASA’s 2023 presentation](https://ntrs.nasa.gov/api/citations/20230014914/downloads/GEOS%20DSL%20Adoption%20-%20ECMWF%202023.pdf)
- **Work granularity.** Their strategy uses NVIDIA MPS and considers different physics/dynamics decompositions. The stated objective is that the “GPU is given the entire problem at once,” while CPUs receive smaller pieces. Separate decompositions were identified as work in progress, not a completed optimization. [Slides 18–19](https://ntrs.nasa.gov/api/citations/20230014914/downloads/GEOS%20DSL%20Adoption%20-%20ECMWF%202023.pdf)
- **Hardware and gains.** Discover nodes contained **2×24-core AMD EPYC 7402 + 4×A100 40 GB**. The aquaplanet chart compares **96 CPU cores / 0 GPUs** against **96 CPU cores / 8 GPUs**:

| Configuration | Dycore speedup | FV component | Full application |
|---|---:|---:|---:|
| C180–L72 | 2.79× | 1.96× | 1.24× |
| C360–L72 | 5.66× | 2.97× | 1.37× |

These are the exact chart values, not interchangeable measures. [Slide 21](https://ntrs.nasa.gov/api/citations/20230014914/downloads/GEOS%20DSL%20Adoption%20-%20ECMWF%202023.pdf)

- **Validation.** The presentation reports **18-month** aquaplanet integrations: **6 months spin-up + 12 months analysis**, comparing time-averaged atmospheric quantities. [Slide 15](https://ntrs.nasa.gov/api/citations/20230014914/downloads/GEOS%20DSL%20Adoption%20-%20ECMWF%202023.pdf)

**Lesson / difference**

- Treat GPU work size and the remaining CPU application as separate optimization targets: the same experiment delivered **5.66× dycore** but **1.37× application** acceleration. [NASA slides](https://ntrs.nasa.gov/api/citations/20230014914/downloads/GEOS%20DSL%20Adoption%20-%20ECMWF%202023.pdf)

**NR:** managed versus explicit allocation, physical index order, precision, bitwise reproducibility, or a complete radiation-solver gain in this benchmark.

## 3. ICON4Py, GT4Py and EXCLAIM / “Blue Line”

Two implementations must be distinguished.

- **Terminology.** The GT4Py community notes identify Green Line as pure Python and Blue Line as “Fortran + Python dycore+diffusion.” [Project meeting notes, 2025-07-29](https://hackmd.io/Y9qXSmypSXGBMtzzY0PvZQ)
- **Earlier EXCLAIM integration.** The 2026 GMD paper describes generated kernels integrated into ICON’s Fortran structure. The dycore was approximately **10% faster** than the original Fortran/OpenACC version on **GH200** hardware near the tested capacity limit. It used **120 levels**; ecRAD remained the radiation scheme. Validation included **FP64**, approximately **10⁻¹²** stencil comparisons and Probtest with **19 perturbed reference simulations**. Fusion was still discussed as further work for this integration. [GMD, §§4–6](https://gmd.copernicus.org/articles/19/713/2026/)
- **Newer whole-dycore integration.** The August 2026 preprint describes invoking the Python dycore as a larger component. It lists “Global Kernel Fusion,” layout transformation, iteration-range splitting and hardware-specific caching. [Preprint, §4.2](https://arxiv.org/html/2608.21150v1)
- **Memory and interfaces.** It states that “arrays are not copied from Fortran to Python,” with a setup exception for boolean arrays. Derived types are unpacked into array arguments, and array descriptors are cached. This establishes an interface that avoids data copies; it does **not** establish whether the underlying allocation uses managed memory. [Preprint, §4.3](https://arxiv.org/html/2608.21150v1)
- **Launch/synchronization.** Python launches GPU operations asynchronously; synchronization occurs at the Fortran/Python component boundaries. The interpreter’s scheduling work can overlap GPU execution. [Evidence: “asynchronous”; §4.3](https://arxiv.org/html/2608.21150v1)
- **Newer measured gains.** At **2.5 km, 120 levels, 480–1600 GPUs**, on nodes with **4×GH200**, the preprint reports **20–30% faster dynamics**, up to **50% faster diffusion**, and **10–15% faster atmosphere–land execution**, against the existing GPU Fortran/OpenACC implementation. Stencil tolerances range from **10⁻¹² to 10⁻⁷**; these are not bitwise comparisons. [Preprint, §§4.4–5](https://arxiv.org/html/2608.21150v1)

**Lesson / difference**

- Move the interface outward to a whole computational component and pass arrays directly. This is relevant to both launch overhead and complicated field descriptors; the evidence is the copy-free interface and **10–15% application improvement**, not an isolated measurement of address-arithmetic savings. [Preprint](https://arxiv.org/html/2608.21150v1)

**NR:** exact array index order, managed allocator choice, or an independently measured gain from each compiler transformation.

## 4. CliMA ClimaAtmos and ClimaCore — Julia field expressions

- **Scope and radiation.** ClimaAtmos composes atmosphere dynamics and physics libraries. Its documented radiation implementation is a “GPU-capable Julia implementation” of RRTMGP; surface fluxes and cloud microphysics are separate packages. [ClimaAtmos ecosystem documentation](https://clima.github.io/ClimaAtmos.jl/stable/ecosystem/)
- **Kernel engineering.** ClimaCore turns “broadcast expressions” into fused CPU loops or CUDA kernels. Finite-difference work distributes levels among threads; spectral-element work stages slabs in “shared memory” and specializes on polynomial degree. [Performance documentation](https://clima.github.io/ClimaCore.jl/dev/explanation/performance/)
- **Memory/layout.** Device storage uses `Array` or `CuArray`. The documented `VIJFH` layout orders **vertical level, horizontal node I, horizontal node J, field component, element**, fastest to slowest. This illustrates a different mapping from a sequential-column radiation kernel. [Evidence: “VIJFH”; same documentation](https://clima.github.io/ClimaCore.jl/dev/explanation/performance/)
- **Precision/validation.** Year-long conservation tests report relative dry-mass/total-water drift of approximately **10⁻¹³ in FP64** and **10⁻⁴ in FP32**. This is conservation evidence, not bitwise equivalence. [Same documentation](https://clima.github.io/ClimaCore.jl/dev/explanation/performance/)
- **Performance.** The September 2025 moist-baroclinic benchmark used **43 levels**. Reported GPU weak-scaling efficiency exceeds **92% from 1 to 256 GPUs**, and strong-scaling efficiency exceeds **95% while retaining about 5400 elements/GPU**. Throughput is **0.20 simulated years/day at 6 km on 256 H100s**, including one-moment microphysics. These are scaling/throughput results, not a matched CPU speedup. [Same documentation](https://clima.github.io/ClimaCore.jl/dev/explanation/performance/)

**Lesson / difference**

- Choose layout together with thread mapping. ClimaCore’s **VIJFH** and **5400-elements/GPU** scaling condition are useful counterexamples to assuming one universal GPU layout or unlimited strong scaling. [Documentation](https://clima.github.io/ClimaCore.jl/dev/explanation/performance/)

**NR:** full host partition, allocator-level managed-memory behavior, isolated fusion speedup, or CUDA-graph gain.

## 5. Oceananigans — Julia ocean model

- **Historical benchmark.** The 2024 preprint reports **9.9 simulated years/day on 68 A100s at approximately 10 km**, **0.95 on 576 A100s at 1.7 km**, and **0.041 on 768 A100s at 488 m**. These are throughput measurements, not equivalent-grid CPU speedups. [2024 preprint](https://arxiv.org/pdf/2309.06662)
- **Implementation.** The subsequent paper describes the Julia/KernelAbstractions hydrostatic ocean core. Each prognostic tendency is evaluated in a “single kernel,” avoiding intermediate fields. At **1/12°, 100 levels, FP64**, it reports approximately **150 GB total memory**, of which **25 GB** is prognostic state. [2025 paper, §3](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004465)
- **Column layout.** Vertical diffusion uses one thread per column with a serial Thomas solve. Vertical `k` is the “slowest moving index in memory”; adjacent threads access adjacent horizontal `i` values. [§3](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004465)
- **Communication.** Interior computation overlaps halo exchange. Barotropic halos expand to cover **30–50 substeps**, trading redundant computation for fewer communications. A “sparse compute” list excludes inactive cells: with **42% immersed cells**, the reported gain reaches **2×**. [§§3.2–3.3](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004465)
- **“Near 100 years/day” qualification.** The published values are approximately **75 SYPD at ¼° on 16 A100s**, **10 SYPD at 1/12° on 64 A100s**, and **over 1 SYPD at 1/48° on 512 GPUs**. [§5](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004465)
- **Validation/precision.** The paper presents a **20-year** ocean integration and cautions against assuming FP32 suitability without validation. [§§3.1, 4, 6](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004465)

**Lesson / difference**

- Consider communication-avoiding subcycling as well as overlap: their enlarged **30–50-step halos** change communication frequency itself. [Paper](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004465)

**NR:** allocator-level managed memory, complete host partition or bitwise guarantees. Atmospheric radiation is outside this ocean benchmark.

## 6. RRTMGP.jl — directly relevant to your LW bottleneck

- **Port/model.** This is Julia’s implementation of RTE and RRTMGP gas optics for LW/SW radiation, with CUDA GPU support. The project identifies itself as the CliMA radiation implementation. [Evidence: “radiation scheme”; documentation](https://clima.github.io/RRTMGP.jl/dev/)
- **Memory residency.** The GPU guide states that “every array the solver owns lives on that device.” It uses device-array views, explicit host copies when requested, and allocation-free repeated flux updates. [GPU guide](https://clima.github.io/RRTMGP.jl/dev/howto/gpu/)
- **Thread mapping and fusion.** Each CUDA thread processes one column, loops through g-points and accumulates broadband flux locally, with “no atomics” and “no synchronization between threads.” [GPU guide](https://clima.github.io/RRTMGP.jl/dev/howto/gpu/)
- **All-column launch: verified from code.** The accessible LW CUDA source calls `_configure_threadblock(ncol)` and makes one `@cuda` solver launch. Inside that kernel, `for igpt in 1:n_gpt` contains optical-property computation, transfer solution and accumulation. **Code inference:** the solver launch covers all columns; it is not a loop over 1024-column launch chunks. This does not mean the entire radiation update contains only one kernel. [LW CUDA source](https://raw.githubusercontent.com/CliMA/RRTMGP.jl/main/ext/cuda/rte_longwave_2stream.jl)
- **Layout optimization.** The v0.22.0 release documents GPU column-first scratch/output storage and a `TransposedStateCache`, refreshed per solve. CPU storage remains vertical-first. The release reports **25–36% lower LW time** and **14–20% lower all-sky SW time** on **A100 DYAMOND benchmarks**, relative to the earlier layout. [Release notes](https://github.com/CliMA/RRTMGP.jl/releases)

The current GPU guide reports the following **LW+SW** results for **86,400 columns, 63 layers, 256 LW + 224 SW g-points**:

| Precision / case | Intel Xeon, 12 threads | A100 40 GB | Reported speedup |
|---|---:|---:|---:|
| FP32 clear sky | 80.05 s | 0.95 s | 84.3× |
| FP32 all sky | 99.44 s | 1.40 s | 71.0× |
| FP64 clear sky | 81.88 s | 1.30 s | 63.0× |
| FP64 all sky | 103.97 s | 1.92 s | 54.2× |

These are project-reported numbers; the CPU SKU is unspecified, and the baseline is **12 threads**, not your 256-rank CPU reference. [Benchmark table](https://clima.github.io/RRTMGP.jl/dev/howto/gpu/)

- **Validation/reproducibility.** The README reports FP32/FP64 flux differences of a few **10⁻⁴ W m⁻² LW** and a few **10⁻² W m⁻² SW**. GPU partially cloudy McICA calculations are “statistically but not deterministically reproducible”; clear/overcast columns remain deterministic. [README](https://github.com/CliMA/RRTMGP.jl), [GPU guide](https://clima.github.io/RRTMGP.jl/dev/howto/gpu/)

**Lessons / differences**

- One thread per column can be effective when the launch spans enough columns and the g-point work stays inside the kernel. The supporting code sizes its launch from **`ncol`**. [CUDA source](https://raw.githubusercontent.com/CliMA/RRTMGP.jl/main/ext/cuda/rte_longwave_2stream.jl)
- Test column-contiguous internal radiation buffers independently of the external WRF layout: the closest isolated result here is the **25–36% LW time reduction**. [Release notes](https://github.com/CliMA/RRTMGP.jl/releases)

**Version caveat:** I opened the `main` CUDA source and current documentation, but could not open the attempted v0.22.0-pinned raw source. I therefore do not claim they represent one identical revision.

## 7. KernelAbstractions.jl — a kernel portability layer

- **Model.** KernelAbstractions supports writing “GPU-like kernels” for different execution backends. Its CUDA backend is supplied through CUDA.jl. [Official documentation](https://juliagpu.github.io/KernelAbstractions.jl/stable/)
- **Ordering.** Version **0.9** removed its explicit event system: kernels are now “implicitly ordered.” This establishes ordering semantics, not automatic whole-model fusion or elimination of every synchronization. [Changelog](https://juliagpu.github.io/KernelAbstractions.jl/stable/)
- **Memory/precision/validation.** These remain application decisions; this documentation provides no weather-model speedup to attribute to KernelAbstractions alone.

**Lesson / difference**

- Separate portability from the performance policy. Oceananigans’ **up-to-2× sparse-compute gain** belongs to its algorithm and mapping, not simply to using KernelAbstractions. [Oceananigans paper](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004465)

## 8. NeuralGCM and dinosaur — JAX dynamics with learned physics

- **Port/model.** Dinosaur supplies differentiable atmospheric dynamics in “JAX,” including primitive-equation models and GPU/TPU execution. NeuralGCM combines that numerical core with learned physical tendencies. [Dinosaur repository](https://github.com/neuralgcm/dinosaur), [Nature paper](https://www.nature.com/articles/s41586-024-07744-y)
- **Radiation.** Radiation is among the processes represented by the learned physics; this is not an accelerated RRTMG/RRTMGP implementation. Supporting term: “radiation” in the description of learned physical processes. [Nature, model description](https://www.nature.com/articles/s41586-024-07744-y)
- **Execution frequency.** The learned physics costs approximately **1.5× one dycore step** and is typically evaluated every **30 minutes**, with tendencies held between evaluations. [Nature, Methods](https://www.nature.com/articles/s41586-024-07744-y)
- **Performance boundary.** The paper reports **70,000 simulated days per 24 hours on one TPU**, versus **19 simulated days on 13,824 CPU cores** for X-SHiELD. It also explicitly identifies **8–40× coarser horizontal resolution**. This cannot be interpreted as a same-equations, same-grid GPU-port speedup. [Nature, Discussion](https://www.nature.com/articles/s41586-024-07744-y)
- **Validation.** Weather evaluation includes **732 forecasts**; long-term stability includes **22 of 37 integrations remaining stable for 40 years**. These evaluate forecast/climate behavior, not bit-reproducibility. [Nature](https://www.nature.com/articles/s41586-024-07744-y)

**Lesson / difference**

- Algorithmic replacement and less-frequent physics evaluation are major parts of the comparison. The **30-minute** cadence and **8–40× resolution difference** must accompany any speed headline. [Nature](https://www.nature.com/articles/s41586-024-07744-y)

**NR:** allocator choice, host-residency boundary, exact index layout, working precision, model-specific CUDA graphs, or TPU generation from the accessible benchmark text. The supplementary PDF failed to open.

## 9. Veros — a particularly useful JAX comparison

- **Scope/model.** Veros translates the PyOM2 ocean core to Python and supplies a JAX backend. XLA performs “loop fusion,” redundant-computation elimination and layout optimization; kernels are “executed asynchronously.” [2021 paper, §3](https://doi.org/10.1029/2021MS002717)
- **Memory and specialization.** A **16×A100 40 GB** configuration holds the model state and diagnostics in **FP64**. A custom CUDA Thomas solver, accessed through JAX’s “custom call mechanism,” improves overall model performance by approximately **10%**. [§§3, 5](https://doi.org/10.1029/2021MS002717)
- **Matched numerical comparison.** One **P100 16 GB** is approximately **2× faster** than the equivalent Fortran computation on **24 cores across two Xeon E5-2650 v4 CPUs**, when the problem sufficiently fills the GPU. [§4, Table A1](https://doi.org/10.1029/2021MS002717)
- **Strong scaling warning.** For **2×10⁷ cells**, **16 A100s** were only **3.4× faster** than one. With the same workload *per GPU*, weak-scaling elapsed time increased only approximately **20%**. [§4.3](https://doi.org/10.1029/2021MS002717)
- **Precision/validation.** The global experiment delivered **1.3 SYPD FP32 versus 0.77 FP64**. An “automated testing suite” compares subroutines and whole configurations against Fortran. [§§3.1, 5](https://doi.org/10.1029/2021MS002717)

**Lesson / difference**

- Poor strong scaling can coexist with good weak scaling: Veros’ **16 GPUs → 3.4×** result makes workload per device a critical diagnostic. [Paper](https://doi.org/10.1029/2021MS002717)

**NR:** physical index order, managed allocator, complete host partition or a radiation-kernel comparison.

## 10. jax-cfd — compiled timestepping and algorithmic acceleration

- **Scope/model.** The repository includes JAX finite-volume/difference and spectral CFD implementations. It now states “no longer maintained.” [Repository](https://github.com/google/jax-cfd)
- **Orchestration.** Its repeated-step and trajectory utilities use `jax.lax.scan(f, init, xs, length)`. **Code inference:** the iteration is represented as a JAX control-flow operation rather than requiring a Python call for every timestep. This alone does not prove fusion of the entire solver into one kernel. [Source](https://raw.githubusercontent.com/google/jax-cfd/main/jax_cfd/base/funcutils.py)
- **Quantified result and baseline.** The associated PNAS work reports **40–80× acceleration** using learned discretizations matching baseline accuracy at **8–10× coarser spatial resolution**. Benchmarks used **one Google Cloud TPU v4 core**. At equal resolution, the learned solver was approximately **12× slower**, despite **12.5× higher FLOP throughput**. [PNAS, computational efficiency](https://www.pnas.org/doi/10.1073/pnas.2101784118)

**Lesson / difference**

- Separate compiled control flow from changed numerical resolution: **40–80×** is an accuracy-equivalent algorithmic result, not an isolated JIT or kernel-fusion speedup. [PNAS](https://www.pnas.org/doi/10.1073/pnas.2101784118)

**NR:** managed-memory strategy, physical layout, complete working-precision policy, bitwise guarantees or radiation. The paper mentions **bfloat16** hardware capability but that does not establish bfloat16 for all solver state. [PNAS](https://www.pnas.org/doi/10.1073/pnas.2101784118)

## 11. LEX — JAX atmospheric LES

- **Model/validation.** LEX is a JAX LES model tested against CM1 using thermal-bubble cases and different initial conditions. The paper’s validation scope is a “simple thermal case.” [2026 GMD paper](https://gmd.copernicus.org/articles/19/1103/2026/)
- **Hardware and fair timestep comparison.** At equal **2 s timesteps** for a **20-minute** simulation, CM1 took **789 s on 64 Threadripper 3990X cores**, versus **548 s on one RTX A6000** for LEX. [§5.1](https://gmd.copernicus.org/articles/19/1103/2026/)
- **Why the larger headline differs.** LEX permitted a **12 s** timestep where CM1 required **2 s** at **100 m** resolution; the resulting approximately **9×** comparison includes this numerical advantage. Compilation/setup was significant for the short experiment. [§5.1](https://gmd.copernicus.org/articles/19/1103/2026/)
- **Precision gain.** For its learned-SGS case, switching inference from FP64 to FP32 reduced computing time by **76%**, reaching **1.48 s after compilation**, at **600×600×300 m spacing**, **15 s timesteps**, and **20 minutes simulated time** on the RTX A6000. [§5.2](https://gmd.copernicus.org/articles/19/1103/2026/)

**Lesson / difference**

- Report timestep and compilation treatment alongside throughput. Here **789 versus 548 s** and the **9×** headline answer different questions. [Paper](https://gmd.copernicus.org/articles/19/1103/2026/)

**NR:** explicit versus managed memory, physical layout, isolated fusion gain, bitwise reproducibility or radiation.

## 12. PyTorch and Kokkos comparison — neXtSIM-DG sea-ice dynamics

- **Port/model.** The study evaluates a sea-ice stress kernel in CUDA, SYCL, Kokkos and PyTorch; the complete momentum iteration ultimately uses Kokkos. PyTorch treats mesh elements as the “batch dimension.” [2025 GMD paper](https://gmd.copernicus.org/articles/18/3017/2025/)
- **Fusion mattered.** The direct C++ PyTorch implementation launched a “separate kernel” per operation. TorchInductor provided fusion, but remained slower than the OpenMP CPU baseline for every tested problem size. [§§3.5, 4.1](https://gmd.copernicus.org/articles/18/3017/2025/)
- **Specific gain.** Replacing tiny batched matrix products with elementwise multiplication plus reduction was **4–5× faster** across tested PyTorch backends; Figure 1 uses an **A100**. [§3.5](https://gmd.copernicus.org/articles/18/3017/2025/)
- **Device residency and full iteration.** The Kokkos implementation keeps **100 mEVP substeps** on-device. In **FP64**, it achieved approximately **6×** over **48 physical CPU cores / 96 OpenMP threads**, including transfers; transfers still cost approximately **10%** on larger meshes. The CPU SKU was not recoverable from the table I could open. [§5.1](https://gmd.copernicus.org/articles/18/3017/2025/)
- **Validation.** Results are compared with the validated CPU implementation; the paper notes that deviations can become visible over long integrations. [Evidence: “CPU version”; §4](https://gmd.copernicus.org/articles/18/3017/2025/)

**Lesson / difference**

- Keep subiterations resident and inspect tensor lowering: **4–5×** came from changing how a small algebraic operation was expressed. [Paper](https://gmd.copernicus.org/articles/18/3017/2025/)

**NR:** managed allocator, bitwise guarantee or radiation; the PyTorch experiment is not a complete PyTorch atmosphere model.

## 13. PSyclone — LFRic/NEMO, plus the xDSL comparison

- **Programming model.** PSyclone transforms Fortran through a Python transformation layer. Its documentation supplies OpenACC examples for “NEMO” and “LFRic,” and OpenMP target transformations. [Transformation guide](https://psyclone.readthedocs.io/en/latest/user_guide/transformations.html)
- **Explicit residency.** `ACCDataTrans` and `ACCEnterDataTrans` create “statically- and dynamically-scoped data regions.” The latter supports retaining data across routine invocations. [Guide, OpenACC section](https://psyclone.readthedocs.io/en/latest/user_guide/transformations.html)
- **Direct match to your UVM problem.** The guide warns about managed-memory “thrashing,” especially with “Fortran code containing derived types,” when CPU and GPU touch the same pages. [Same section](https://psyclone.readthedocs.io/en/latest/user_guide/transformations.html)
- **Quantified allocation result.** An ASPLOS 2024 comparison uses PSyclone kernels from MONC-style Piacsek–Williams advection and NEMO tracer advection. On a **V100-SXM2 16 GB**, xDSL’s explicit allocation outperformed the managed-memory PSyclone/NVIDIA baseline by **24.14×, 14.60× and 11.01×** for the PW problems of **8, 33 and 134 million points**. The authors identify “unified memory GPU page faults” in the baseline. [Paper, Fig. 10 and §6.2](https://steuwer.info/files/publications/2024/ASPLOS-A-Shared-Compilation-Stack-For-Distributed-Memory-Parallelism-In-Stencil-DSLs.pdf)
- **Counterexample for synchronization.** On NEMO tracer advection, the same xDSL pipeline delivered only **0.62×, 0.83× and 0.95×** baseline throughput. The stated cause is “synchronous kernel execution” after each parallel loop. [Same paper](https://steuwer.info/files/publications/2024/ASPLOS-A-Shared-Compilation-Stack-For-Distributed-Memory-Parallelism-In-Stencil-DSLs.pdf)
- **Reproducibility.** PSyclone offers an OpenMP reduction reproducibility mode, but its guarantee is restricted to the same resource/thread configuration. Supporting option: `reprod`. [Guide, reductions](https://psyclone.readthedocs.io/en/latest/user_guide/transformations.html)

**Lessons / differences**

- This is the strongest directly documented analogue of your first two bottlenecks: avoiding page faults produced **11–24×** in one kernel suite, while forced synchronization defeated another compiler improvement. [ASPLOS paper](https://steuwer.info/files/publications/2024/ASPLOS-A-Shared-Compilation-Stack-For-Distributed-Memory-Parallelism-In-Stencil-DSLs.pdf)
- These are extracted-kernel results. I found no basis here for assigning those factors to an entire LFRic or NEMO simulation.

**NR:** benchmark precision, whole-model host partition, fixed data layout or radiation.

## 14. ECMWF Loki and GT4Py CLOUDSC — column physics and k-caching

- **Scope/model.** The comparison covers CLOUDSC/CLOUDSC2 microphysics, including Fortran/OpenACC, Loki-generated code, CUDA/HIP and Python/GT4Py. Loki can generate GPU code by “automatically adding OpenACC directives.” [2025 GMD paper](https://gmd.copernicus.org/articles/18/529/2025/)
- **Main transformation.** The optimized OpenACC comparator combines “single-column coalesced” layout with “k-caching”: loop fusion removes dependencies, permitting “temporaries to be demoted to scalars.” The authors associate this with lower register pressure and memory traffic. [§5](https://gmd.copernicus.org/articles/18/529/2025/)
- **Performance boundary.** Tests use **65,536 columns × 137 levels**, averaged over **50 runs**. GT4Py/DaCe is reported comparable to tuned OpenACC across Piz Daint, MeluXina and LUMI, and faster than the tested Loki variants. The paper reports approximately **2×** between **A100** and **one MI250X GCD** for GT4Py—this is a hardware comparison, not a Loki optimization gain. [§5](https://gmd.copernicus.org/articles/18/529/2025/)
- **Transfers.** CLOUDSC’s repository warns that “data transfer overheads will dominate timings”; many variants optimize kernel time, and it exposes separate whole-run and kernel measurements. [Repository](https://github.com/ecmwf-ifs/dwarf-p-cloudsc)
- **Precision/validation.** FP64 GT4Py comparisons use absolute/relative tolerances **10⁻¹² / 10⁻¹⁸**. FP32 needs looser tolerances, and one ice-enthalpy-flux field still fails the stated GPU comparison. [§5](https://gmd.copernicus.org/articles/18/529/2025/)

**Lesson / difference**

- Inspect vertical temporaries and fusion opportunities before changing languages: “k-caching” explicitly targets their storage and lifetime. [Paper](https://gmd.copernicus.org/articles/18/529/2025/)

**NR:** an isolated numerical k-caching/Loki gain, a whole-IFS speedup, managed allocator, or radiation performance.

## 15. CLAW — Fortran source transformation, including RRTMGP

- **Model/scope.** CLAW is a “Source-to-source translator.” Its RRTMGP example generates OpenACC for GPUs and OpenMP for CPUs from one Fortran source. [PASC18 author slides](https://claw-project.github.io/resources/20180702_claw_pasc18.pdf)
- **Memory choices.** The compiler exposes different policies: assume data `present`, generate movement per kernel, or generate no data region. Thus data-region strategy is explicit and configurable. [Slide 26](https://claw-project.github.io/resources/20180702_claw_pasc18.pdf)
- **Layout/parallelism.** The illustrated GPU code accesses `tau(icol,ilev,igpt)`, uses `collapse(2)` on the column/g-point loops and sequential vertical sweeps. This differs from RRTMGP.jl’s g-point loop inside a column-owning thread. [Slide 28](https://claw-project.github.io/resources/20180702_claw_pasc18.pdf)
- **Quantified restructuring.** The SW solver example lists **35 demoted arrays**, **15 removed DO statements**, **3 CLAW directives**, and **81% original code retained**. It claims “similar performance” to handwritten implementations. [Slide 34](https://claw-project.github.io/resources/20180702_claw_pasc18.pdf)
- **Benchmark hardware.** The GPU/CPU chart compares **P100** with **12 Xeon E5-2690 v3 cores** on Piz Daint, for **16,384×42** and **14 spectral bands**. I could read these labels, but PDF screenshots failed; I will not invent exact bar-height speedups. [Slides 32–33](https://claw-project.github.io/resources/20180702_claw_pasc18.pdf)

**Lesson / difference**

- Generated layout and temporary-array restructuring can be substantial: **35 array demotions** in this radiation example. [Slides](https://claw-project.github.io/resources/20180702_claw_pasc18.pdf)

**NR:** precision, bitwise validation, asynchronous queues or an exact readable runtime ratio.

## 16. SCREAM/EAMxx and HOMMEXX — C++/Kokkos

- **Scope and radiation.** EAMxx rewrites the atmosphere in C++/Kokkos. The documented implementation integrates the C++ RRTMGP port using the “YAKL” portability layer, alongside dynamics, physics and tracer transport. [E3SM project report](https://e3sm.org/exascale-performance-of-the-simple-cloud-resolving-e3sm-atmosphere-model/)
- **Kernel/memory engineering.** SCREAM emphasizes “hierarchical parallelism” and “shared/reusable workspace data structures.” Teams share intermediate results, allowing stages to stay within a kernel rather than requiring extra global storage and launches. [Donahue et al., §2.4](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2024MS004314)
- **What stays on host.** On Summit, atmosphere computation runs on GPUs; land, thermodynamic sea ice, coupling and I/O run on CPUs. Using host MPI buffers imposed an estimated **10% dycore / 5–7% overall** penalty; Perlmutter and Frontier runs used GPU buffers. [§3](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2024MS004314)
- **Layout/addressing.** The HOMMEXX paper explicitly discusses Kokkos multidimensional-view “integer arithmetic.” It uses architecture-dependent layouts, FP64 packs and thread-count-sized workspaces. Pack length is **1 on GPU**, with larger CPU vector packs. The port moved interfaces outward until Fortran/C++ transfers remained only for I/O and diagnostics. [HOMMEXX, §3](https://gmd.copernicus.org/articles/12/1423/2019/)
- **Bit reproducibility.** HOMMEXX uses distinct correctness and performance builds. Correctness builds disable contraction and serialize reductions/scans for bitwise comparison; performance builds permit numerical differences. Supporting controls include `--fmad=false` and `--fpmodel=strict`. [§3.2](https://gmd.copernicus.org/articles/12/1423/2019/)
- **Throughput.** DOE reports **1.26 SYPD at 3.25 km on 27,000 AMD MI250 GPUs** on Frontier. This is full-model throughput, not an A100-versus-CPU ratio. [DOE presentation abstract](https://eesm.science.energy.gov/presentations/scream-simple-cloud-resolving-e3sm-atmosphere-model-running-frontier-exascale-system)

**Lessons / differences**

- GPU-aware MPI should be measured rather than presumed sufficient: the documented host-buffer penalty is **5–7% overall**, with platform-dependent behavior. [SCREAM paper](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2024MS004314)
- Separate strict port verification from production arithmetic policy; HOMMEXX’s correctness build explicitly uses `--fmad=false`. [HOMMEXX paper](https://gmd.copernicus.org/articles/12/1423/2019/)

**NR:** an isolated reduction in address-instruction percentage, CUDA-graph gain or managed-memory allocator selection for the cited SCREAM runs.

## 17. GRIST and AP3ESM — mixed precision and OpenMP offload

- **Precision strategy.** GRIST retains higher precision mainly for “pressure gradient and gravity terms,” while lowering precision for “advective terms.” Validation includes idealized, weather and climate experiments. [2024 GMD paper](https://gmd.copernicus.org/articles/17/6301/2024/)
- **Quantified gain.** Mixed precision reduced dry hydrostatic, dry nonhydrostatic and tracer runtimes by **24%, 27% and 44%**, respectively. A **5 km** experiment using **3248 MPI processes on 58 nodes**, each providing **56 Xeon Gold 6348 cores at 2.60 GHz**, reduced dynamics-plus-physics/coupling time by **25.5%**. These are CPU results, not A100 measurements. [§2.3](https://gmd.copernicus.org/articles/17/6301/2024/)
- **Validation qualification.** The paper reports greater precision sensitivity in long climate integrations than short weather forecasts; it does not claim bitwise equivalence. Supporting comparison: approximately **12%** speed improvement for the separate **120 km** climate configuration. [§§2.3, 5](https://gmd.copernicus.org/articles/17/6301/2024/)
- **Offload/coupled extension.** AP3ESM uses Fortran/OpenMP for atmosphere, land and sea ice, and C++/Kokkos for the ocean. GRIST targets Sunway CPEs through SWGOMP and `!$omp target`, compatible with **OpenMP 4.5**. [SC25 paper, §5](https://yuyue.github.io/res/paper/AP3ESM-SC2025-GB.pdf)
- **Further techniques.** Removing **3-D non-ocean points** reduced required computational resources by about **30%**. The coupler uses point-to-point MPI to overlap communication/computation. Its AI physics includes diagnosed LW/SW surface fluxes, changing the radiation algorithm. [§5.2](https://yuyue.github.io/res/paper/AP3ESM-SC2025-GB.pdf)
- **Throughput/hardware.** The **1 km** standalone atmosphere reaches **0.85 SYPD on 34,078,720 Sunway cores**; coupled **1 km atmosphere/1 km ocean** reaches **0.54 SYPD on 37,172,980 cores**. These are Sunway offload results, not NVIDIA GPU benchmarks. [Table 2](https://yuyue.github.io/res/paper/AP3ESM-SC2025-GB.pdf)

**Lesson / difference**

- Use term-selective precision with scientific validation, rather than assuming all variables tolerate FP32: the directly measured full-physics benefit is **25.5%** in the cited GRIST configuration. [GMD paper](https://gmd.copernicus.org/articles/17/6301/2024/)

**NR:** transferable A100 speedup, exact array index order, managed-memory behavior or isolated launch/synchronization gain.

## Source-access audit

This table covers the sources used above and substantive failed retrievals. **No** means I could not open that document; it was not used to fill missing technical details. Several PDFs opened as text while screenshot rendering failed, as noted.

| Source | URL | Opened successfully |
|---|---|---|
| Pace SC22 paper | [Author PDF](https://spcl.inf.ethz.ch/Publications/.pdf/pyfv3-sc22.pdf) | Yes |
| Pace v0.2 GMD paper | [GMD 2023](https://gmd.copernicus.org/articles/16/2719/2023/) | Yes |
| NDSL repository | [GitHub](https://github.com/NOAA-GFDL/NDSL) | Yes |
| GEOS DSL adoption presentation | [NASA PDF](https://ntrs.nasa.gov/api/citations/20230014914/downloads/GEOS%20DSL%20Adoption%20-%20ECMWF%202023.pdf) | Yes; screenshot failed |
| NASA GEOS SC24 report | [NASA](https://www.nas.nasa.gov/SC24/research/project14.php) | Yes |
| GT4Py community notes / Blue Line definition | [Project notes](https://hackmd.io/Y9qXSmypSXGBMtzzY0PvZQ) | Yes |
| EXCLAIM phase-I paper | [GMD 2026](https://gmd.copernicus.org/articles/19/713/2026/) | Yes |
| Whole-dycore ICON4Py integration | [August 2026 preprint](https://arxiv.org/html/2608.21150v1) | Yes |
| ICON4Py build documentation | [ICON docs](https://icon.gitlab-pages.dkrz.de/icon/documentation/buildrun/buildrun_icon4py.html) | Yes |
| EXCLAIM project vision | [ETH Zürich](https://exclaim.ethz.ch/the-project/the-vision.html) | Yes |
| Earlier Blue Line planning notes | [Objectives 2024](https://hackmd.io/P8UkfMz9Sky-xiJyysYAKw) | No |
| ClimaAtmos ecosystem | [Official docs](https://clima.github.io/ClimaAtmos.jl/stable/ecosystem/) | Yes |
| ClimaAtmos repository | [GitHub](https://github.com/CliMA/ClimaAtmos.jl) | Yes |
| ClimaCore performance/layout/scaling | [Official docs](https://clima.github.io/ClimaCore.jl/dev/explanation/performance/) | Yes |
| CliMA dycore manuscript | [Author PDF](https://clima.caltech.edu/wp-content/uploads/2025/12/CliMA_Dycore.pdf) | Yes |
| ClimaCore separate layout reference | [Reference page](https://clima.github.io/ClimaCore.jl/dev/reference/datalayouts/) | No |
| ClimaAtmos separate radiation page | [Radiation page](https://clima.github.io/ClimaAtmos.jl/stable/radiation/) | No |
| Oceananigans 2024 preprint | [arXiv PDF](https://arxiv.org/pdf/2309.06662) | Yes |
| Oceananigans published paper | [JAMES 2025](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004465) | Yes |
| RRTMGP.jl overview | [Official docs](https://clima.github.io/RRTMGP.jl/dev/) | Yes |
| RRTMGP.jl README | [GitHub](https://github.com/CliMA/RRTMGP.jl) | Yes |
| RRTMGP.jl GPU design/benchmarks | [GPU guide](https://clima.github.io/RRTMGP.jl/dev/howto/gpu/) | Yes |
| RRTMGP.jl layout optimization | [Release notes](https://github.com/CliMA/RRTMGP.jl/releases) | Yes |
| RRTMGP.jl LW CUDA source | [Raw `main` source](https://raw.githubusercontent.com/CliMA/RRTMGP.jl/main/ext/cuda/rte_longwave_2stream.jl) | Yes |
| Attempted pinned LW CUDA source | [Raw v0.22.0 source](https://raw.githubusercontent.com/CliMA/RRTMGP.jl/v0.22.0/ext/cuda/rte_longwave_2stream.jl) | No |
| RRTMGP.jl precision guide | [Precision page](https://clima.github.io/RRTMGP.jl/dev/precision/) | No |
| RRTMGP.jl Fortran concordance | [Concordance page](https://clima.github.io/RRTMGP.jl/dev/concordance/) | No |
| RRTMGP linked validation/cache guides | [Links from GPU guide](https://clima.github.io/RRTMGP.jl/dev/howto/gpu/) | No; linked pages failed |
| KernelAbstractions | [Official docs](https://juliagpu.github.io/KernelAbstractions.jl/stable/) | Yes |
| NeuralGCM paper | [Nature 2024](https://www.nature.com/articles/s41586-024-07744-y) | Yes |
| NeuralGCM supplementary PDF | [Supplementary-information link on article](https://www.nature.com/articles/s41586-024-07744-y) | No; linked PDF failed |
| Dinosaur | [GitHub](https://github.com/neuralgcm/dinosaur) | Yes |
| Veros JAX performance paper | [JAMES 2021](https://doi.org/10.1029/2021MS002717) | Yes |
| jax-cfd | [GitHub](https://github.com/google/jax-cfd) | Yes |
| jax-cfd timestep utilities | [Raw source](https://raw.githubusercontent.com/google/jax-cfd/main/jax_cfd/base/funcutils.py) | Yes |
| ML-accelerated CFD | [PNAS 2021](https://www.pnas.org/doi/10.1073/pnas.2101784118) | Yes |
| LEX | [GMD 2026](https://gmd.copernicus.org/articles/19/1103/2026/) | Yes |
| neXtSIM-DG GPU comparison | [GMD 2025 HTML](https://gmd.copernicus.org/articles/18/3017/2025/) | Yes |
| neXtSIM-DG PDF / hardware-table download | [Paper PDF](https://gmd.copernicus.org/articles/18/3017/2025/gmd-18-3017-2025.pdf) | No |
| PSyclone transformations | [Official guide](https://psyclone.readthedocs.io/en/latest/user_guide/transformations.html) | Yes |
| xDSL/PSyclone allocation and synchronization results | [ASPLOS 2024 author PDF](https://steuwer.info/files/publications/2024/ASPLOS-A-Shared-Compilation-Stack-For-Distributed-Memory-Parallelism-In-Stencil-DSLs.pdf) | Yes |
| Loki/GT4Py CLOUDSC comparison | [GMD 2025](https://gmd.copernicus.org/articles/18/529/2025/) | Yes |
| CLOUDSC implementations/timing guidance | [ECMWF repository](https://github.com/ecmwf-ifs/dwarf-p-cloudsc) | Yes |
| CLAW/RRTMGP presentation | [PASC18 PDF](https://claw-project.github.io/resources/20180702_claw_pasc18.pdf) | Yes; screenshots failed |
| SCREAM implementation report | [E3SM](https://e3sm.org/exascale-performance-of-the-simple-cloud-resolving-e3sm-atmosphere-model/) | Yes |
| SCREAM model/performance paper | [JAMES 2024](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2024MS004314) | Yes |
| SCREAM Frontier throughput | [DOE abstract](https://eesm.science.energy.gov/presentations/scream-simple-cloud-resolving-e3sm-atmosphere-model-running-frontier-exascale-system) | Yes |
| HOMMEXX | [GMD 2019](https://gmd.copernicus.org/articles/12/1423/2019/) | Yes |
| SCREAM performance/maintainability paper | [OSTI PDF](https://www.osti.gov/servlets/purl/2372966) | No |
| Alternate SCREAM preprint PDF | [Preprint mirror](https://d197for5662m48.cloudfront.net/documents/publicationstatus/201005/preprint_pdf/f8c44004be8ef4cadad31141efc8d9ae.pdf) | No |
| GRIST mixed precision | [GMD 2024](https://gmd.copernicus.org/articles/17/6301/2024/) | Yes |
| AP3ESM / GRIST OpenMP offload | [SC25 author PDF](https://yuyue.github.io/res/paper/AP3ESM-SC2025-GB.pdf) | Yes |