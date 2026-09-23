“Not established” below means I could not verify that detail in the opened material. Lessons are **inferences for your WRF port**, not predicted speedups. No files were written.

**1. MPAS-Atmosphere: distinguish the older GPU branch from the v8 releases**

- **Port/model:** The older OpenACC branch was based on **“MPAS v6.x”** and supported only **“mesoscale_reference”** physics. Its architecture should not be attributed wholesale to current MPAS releases. [Branch notes](https://mpas-dev.github.io/atmosphere/OpenACC/about.html)
- **Radiation, memory and concurrency:** RRTMG remained on CPUs; dynamics and other physics ran on GPUs. Following the initial synchronous radiation calculation, CPU MPI ranks calculated radiation concurrently using state lagged by **one radiation calling interval**. States and tendencies were explicitly exchanged at radiation intervals. Evidence: **“Overlap of radiation executing on CPUs with other physics and dynamics executing on GPUs.”** [Lagged-radiation documentation](https://mpas-dev.github.io/atmosphere/OpenACC/lagged_radiation.html)
- **Performance:** The Kumar/Duda/Suresh collaboration reported **“several times faster”** execution on one NVIDIA V100 versus a dual-socket Intel Broadwell system. The opened abstract does not supply an exact factor or sufficient benchmark configuration for comparison with your 256-rank reference. [AMS 2020 abstract](https://ams.confex.com/ams/2020Annual/webprogram/Paper371223.html)
- **Current v8 scope/data movement:** The official guide identifies **v8.3.0** as the GPU-enabled dycore release. In **v8.4.0**, transfers moved outside individual dycore routines to **“once per time step”**, with GPU-aware halo exchanges. Physics remains on CPUs: **“not for the physics suites.”** [Current model guide, §8.5](https://www2.mmm.ucar.edu/projects/mpas/site/documentation/users_guide/model_options.html)
- **Precision/validation:** MPAS supports **`PRECISION=single`**. Current GPU documentation describes conditional CPU/GPU bitwise verification using **`-Mnofma`** and **`-gpu=math_uniform`**, with a performance cost. These do not establish the precision or validation of the older performance claim. [Build guide](https://www2.mmm.ucar.edu/projects/mpas/site/documentation/users_guide/building_mpas.html), [GPU verification guide](https://www2.mmm.ucar.edu/projects/mpas/site/documentation/users_guide/model_options.html)
- **Not established:** Managed-memory use, exact array layout, kernel fusion/graphs, and scientific validation of the lagged-radiation approximation in the opened branch documentation.
- **Lesson:** CPU radiation overlap is a documented architectural alternative, but it changes the age of radiation inputs. The directly transferable memory lesson is the v8.4 move away from transfers at every dycore subroutine. Evidence: **one radiation interval** versus **once-per-timestep** transfers in the two guides above.

**2. ICON-A, Giorgetta et al. 2022: full timestep residency and GPU-specific radiation**

- **Port/model:** Fortran/OpenACC dynamics, transport and **“Sapphire physics”**: radiation, vertical diffusion, microphysics and land. [Paper, §§2–4](https://gmd.copernicus.org/articles/15/6985/2022/)
- **Memory/host/layout:** Explicit **“selective deep copy”** before the time loop; relevant fields and mesh connectivity reside on device. Remaining CPU calculations produce at most **one-dimensional** updates. Typical ordering is **`(nproma,nlev,nblocks)`**, preferably **`nblocks=1`**. [§§4.1–4.2](https://gmd.copernicus.org/articles/15/6985/2022/)
- **Launches/radiation:** They use **“ASYNC”**, **“scalarization”** and **“fusing adjacent similar loops”**. RTE+RRTMGP kernels expose column × level × spectral parallelism; vertical recurrences retain parallelism over **“column and spectral point”**. [§§4.1, 4.4.1](https://gmd.copernicus.org/articles/15/6985/2022/)
- **Precision/validation:** **64-bit** calculations; mixed precision was excluded from this study. Component tolerances were **10⁻¹²**, supplemented by perturbed-reference tolerance testing. [§5 and §8](https://gmd.copernicus.org/articles/15/6985/2022/)
- **Performance:** **6.4×** complete integration and **7.4×** radiation: one P100 versus one **12-core Xeon E5-2690 v3**, using **20,480 columns × 191 levels**, **180 timesteps**. [§6.3](https://gmd.copernicus.org/articles/15/6985/2022/)
- **Lesson:** Radiation required architectural change. Their initial PSrad OpenACC attempt **“did not reach any acceptable speedup”**, prompting replacement with RTE+RRTMGP. That is unusually close to your RRTMG situation. [Authors’ review response](https://gmd.copernicus.org/articles/15/6985/2022/gmd-15-6985-2022-discussion.html)

**3. Operational ICON NWP: ecRad, asynchronous queues and CUDA Graphs**

- **Port/memory/host:** Fortran/OpenACC NWP with explicit residency: **“all data are copied to the GPU”** after initialization. CPU output and infrequent observation operators remain; observation transfers cost **0.09%** of runtime. [Paper, §§3–4](https://gmd.copernicus.org/articles/19/755/2026/)
- **Launches:** Async execution reduced **117.0 → 115.3 s**. CUDA Graphs accelerated soil **3×**, turbulence **3.5×**, and the whole benchmark **5%**. Alternating time-level pointers require **“two graphs”**; captured operations must be asynchronous. [§§6.2.3–6.2.5](https://gmd.copernicus.org/articles/19/755/2026/)
- **Radiation/layout:** This configuration uses **ecRad**, with ordering **`(ng,nlev,nproma_sub)`**: spectral-vector and horizontal-gang parallelism. Radiation sub-blocking controls memory consumption. [§3.6](https://gmd.copernicus.org/articles/19/755/2026/)
- **Precision/validation:** Mixed-precision dynamics improved total runtime **8%**; single-precision ecRad added **0.9%**. Validation used **“probtest”** and meteorological comparisons against observations. [§4.1, §§6.2.8–6.2.9](https://gmd.copernicus.org/articles/19/755/2026/)
- **Performance:** Reported **5.5×**, comparing **8 A100 GPUs** with **8 AMD EPYC 7713 64-core CPUs / 512 MPI ranks**, for a one-hour ICON-CH1 forecast. [§6.2](https://gmd.copernicus.org/articles/19/755/2026/)
- **Lesson:** Repeated soil/turbulence kernel sequences are demonstrated graph candidates; the measured **5% overall** gain is the appropriate application-level expectation to compare against, rather than the **3–3.5×** component gains.

**4. ICON-EXCLAIM: Python DSL dycore inside the existing Fortran application**

- **Port/model/host:** The initial deliverable places a GT4Py dycore inside **“the original Fortran+OpenACC”** ICON. It uses ahead-of-time compilation and GTFN/DaCe backends; this paper does not demonstrate replacement of the complete application by Python. [Paper, §§2–3](https://gmd.copernicus.org/articles/19/713/2026/)
- **Memory/layout/launches:** Broader architecture-dependent layout freedom accompanies the planned Python driver. Additional stencil fusion is **“currently ongoing”**, not a demonstrated cause of the reported speedup. A managed-memory strategy or graph implementation was not established. [§§3, 5.3](https://gmd.copernicus.org/articles/19/713/2026/)
- **Radiation/validation:** The benchmark calls existing radiation every **15 minutes**. Validation has **three** levels: component comparisons, probabilistic comparisons and scientific cases; component tolerance is typically **10⁻¹²** for double precision. [§§4–5](https://gmd.copernicus.org/articles/19/713/2026/)
- **Performance:** About **10% faster dycore** than Fortran/OpenACC near minimum-memory configurations on **GH200**. The **2.5 km**, **120-level** configuration achieved **213 simulated days/day on 2,560 GPUs**, with output disabled. [§5](https://gmd.copernicus.org/articles/19/713/2026/)
- **Lesson:** The authors recommend the **640-GPU** “just-fits” configuration for that case: increasing GPU count eventually loses utilization. A DSL does not automatically remove the strong-scaling limit. [§5.2](https://gmd.copernicus.org/articles/19/713/2026/)

**5. COSMO: STELLA dynamics, OpenACC physics, resident data**

- **Port/model:** Fuhrer et al. 2014 describe having **“rewritten the dynamical core and refactored the remaining Fortran code.”** The developer account identifies STELLA with **C++/x86 and CUDA** backends, OpenACC physics, and `host_data` interoperability. [2014 paper abstract](https://superfri.org/index.php/superfri/article/view/17), [OpenACC developer account](https://www.openacc.org/success-stories/cosmo)
- **Memory/launches:** Developers **“kept it resident”** using OpenACC data directives and `present`, and **“fused some imperfectly nested loops”** to avoid extra launches. The same resident data fed the CUDA dycore. MeteoSwiss operational deployment began in **April 2016**. [Developer account](https://www.openacc.org/success-stories/cosmo)
- **Precision/validation:** The 2018 benchmarks used **single precision**; the paper verifies the dry baroclinic-wave solution against Jablonowski–Williamson. The 2016 real-case study includes a **week-long** Kyrill simulation and **three-month** summer simulation. These are scientific checks, not an established CPU/GPU bitwise guarantee. [2018 paper](https://gmd.copernicus.org/articles/11/1665/2018/), [2016 abstract](https://gmd.copernicus.org/articles/9/3393/2016/)
- **Performance/baseline:** The **930 m** moist case achieved **0.043 simulated years/day on 4,888 P100 nodes**, taking **15.3 hours for ten simulated days**. This is throughput, not a CPU speedup. Enabling full physics at **1.9 km** increased runtime **27%** relative to the moist benchmark. [2018 paper, §4](https://gmd.copernicus.org/articles/11/1665/2018/)
- **Scaling:** P100 single-precision scaling began saturating near **200 × 200 horizontal points/GPU**. At **38 × 38 points/node**, the **12-rank Haswell CPU** configuration was faster. [§4.2](https://gmd.copernicus.org/articles/11/1665/2018/)
- **Not established:** Exact physical array ordering, radiation kernel decomposition, or CUDA Graphs in these opened sources.
- **Lesson:** COSMO’s integration boundary preserved device residency across different programming models; its **200 × 200** saturation result also argues for measuring work per GPU before blaming MPI.

**6. E3SM / SCREAM: C++/Kokkos, cooperative teams and reusable workspaces**

- **Port/model:** Full atmospheric dynamics, microphysics, turbulence and radiation were rewritten in C++/Kokkos. The project abstract calls it a **“full featured atmospheric global circulation model.”** [DOE project abstract](https://eesm.science.energy.gov/presentations/scream-simple-cloud-resolving-e3sm-atmosphere-model-running-frontier-exascale-system)
- **Memory/host/layout:** EAMxx documents device Views, host mirrors and explicit **`Kokkos::deep_copy`**. Its chosen layout is **“LayoutRight”**, with the rightmost dimension contiguous. Land, thermodynamic sea ice, coupling and I/O remained on CPUs in the reported coupled configuration: **“I/O run on the CPU.”** [Developer documentation](https://docs.e3sm.org/scream/developer/kokkos_ekat/), [SCREAMv1 paper, §4](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004314)
- **Launches/synchronization:** Hierarchical teams cooperate inside kernels using local barriers and **“shared/reusable workspace data structures”**. The paper explicitly contrasts this with splitting work into separate kernels requiring an **“extra kernel launch on GPU.”** [§2.4](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004314)
- **Radiation:** In the 2024 paper, RTE+RRTMGP was rewritten in C++ using **“YAKL”**; radiation updates every **300 s**, versus a **100 s** atmospheric timestep. [§§2.1, 2.5](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004314)
- **Precision/validation:** Build configuration supports **`SCREAM_DOUBLE_PRECISION`**. Component Fortran/C++ implementations were tested **“bit-for-bit”**; full-model validation used **40-day simulations in four seasons**. The build option alone does not establish the precision of every published benchmark. [Build documentation](https://docs.e3sm.org/scream/common/installation/), [Paper](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004314)
- **Performance:** The Frontier result is **1.26 simulated years/day at 3.25 km**, using **27,000 AMD MI250 GPUs**, as stated by the DOE abstract. That is throughput, without a matched CPU denominator. [DOE abstract](https://eesm.science.energy.gov/presentations/scream-simple-cloud-resolving-e3sm-atmosphere-model-running-frontier-exascale-system)
- **Communication lesson:** Summit runs used CPU MPI buffers after GPU-buffer problems; estimated penalty was **5–7% overall**. Frontier and Perlmutter used GPU buffers. GPU-aware MPI therefore remained a measured platform choice. [Paper, §4](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004314)

**7. E3SM-MMF: accelerate the embedded cloud models and pool allocations**

- **Port/model:** The embedded CRM was rewritten as **“C++ (SAM++)”**, using YAKL, following an earlier Fortran/OpenACC implementation. Other MMF calculations retained CPU/OpenMP execution. [MMF paper, §3.2](https://gmd.copernicus.org/articles/15/8999/2022/index.html)
- **Memory/launches:** Refactoring minimized CPU/GPU transfers. YAKL supplies a **“pooled memory allocator”** to reduce repeated allocation/free costs, plus Fortran interoperability. These sources do not establish CUDA managed memory or graphs as the production strategy. [Paper](https://gmd.copernicus.org/articles/15/8999/2022/index.html), [ECP project account](https://www.exascaleproject.org/highlight/e3sm-mmf-addresses-a-significant-source-of-uncertainty-in-climate-projection-models-with-exascale-capable-software/)
- **Radiation:** They reduced radiation work algorithmically: calculations use the average state of **four groups of 16 adjacent CRM columns**, with each group receiving common radiative tendencies. [Paper, §3.2](https://gmd.copernicus.org/articles/15/8999/2022/index.html)
- **Performance/baseline:** The project reports **10 simulated years/day** for an **84 km global model with 1 km CRMs**, using Summit configurations with **six MPI ranks and six V100 GPUs/node**. It reports one V100 outperforming a dual-POWER9 node, but the opened prose does not give a precise ratio or node count for the 10-SYPD point. [ECP account](https://www.exascaleproject.org/highlight/e3sm-mmf-addresses-a-significant-source-of-uncertainty-in-climate-projection-models-with-exascale-capable-software/)
- **Precision/layout/validation:** Exact benchmark precision, array ordering and CPU/GPU bitwise criteria were not established from these sources. The detailed performance paper did not open.
- **Lesson:** MMF deliberately targets communication-independent CRMs; the project says their **“decoupled nature”** eliminates inter-CRM communication. Its scaling should not be treated as evidence that a halo-intensive dycore will scale similarly. [ECP account](https://www.exascaleproject.org/highlight/e3sm-mmf-addresses-a-significant-source-of-uncertainty-in-climate-projection-models-with-exascale-capable-software/)

**8. RTE+RRTMGP: architecture-specific kernels beneath Fortran interfaces**

- **Scope/model:** The upstream package supports GPU execution through **“OpenACC or OpenMP”**; its current contributor documentation qualifies OpenMP with **“OpenMP is still unreliable.”** [Upstream documentation](https://github.com/earth-system-radiation/rte-rrtmgp/blob/main/Contributing.md)
- **Layout/parallelism:** The original design states **“The column dimension is innermost”** and identifies both horizontal and spectral independence. The ICON implementation above exploits column × spectral parallelism even when vertical sweeps remain sequential. [Pincus et al. 2019, §2](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2019MS001621), [ICON radiation implementation](https://gmd.copernicus.org/articles/15/6985/2022/)
- **Memory:** Hillman’s porting slides explicitly proceed to **“Add explicit data management to directives.”** Managed memory appears under future work: **“We plan to use managed memory.”** That is a proposal, not a measured managed-memory success. [Hillman slides, pp. 6–7, 15](https://www.cisl.ucar.edu/sites/default/files/2021-10/Hillman%20-%20MC9%20-%20Presentation%20Slides.pdf)
- **Precision/validation:** A Fortran KIND parameter selects **“single- or double-precision”**. The scheme was tuned against benchmark radiation calculations. Hillman’s GPU tests were **“not bit-for-bit”** because of atomic-update ordering; one reported maximum absolute flux difference was **3.051758e-05**. [2019 paper](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2019MS001621), [Porting slides](https://www.cisl.ucar.edu/sites/default/files/2021-10/Hillman%20-%20MC9%20-%20Presentation%20Slides.pdf)
- **Performance:** The verified Fortran/OpenACC application result here is ICON’s **7.4× radiation speedup, P100 versus 12-core E5-2690 v3**. I could not open the RRTMGPxx standalone performance slides and do not report a ratio from them. [ICON benchmark](https://gmd.copernicus.org/articles/15/6985/2022/)
- **Integration status:** CESM-based EarthWorks slides list **“RRTMGP (PR under SW code review)”** and report **“GPU-based results now match CPU version.”** This establishes that project’s 2024 work, not universal GPU RRTMGP support in stock CESM. I did not verify standard-release WRF or MPAS RRTMGP GPU integration. [EarthWorks slides, pp. 5–7](https://www.cesm.ucar.edu/sites/default/files/2024-03/2024-cesm-amwg-drandall.pdf)
- **Lesson:** Expose spectral work and control data lifetime together; changing the radiation package’s name alone is not the relevant optimization.

**9. Additional radiation comparison: RRTMGP.jl**

This is outside the Fortran/C++ core scope, but directly tests the interpretation of “one thread per column.”

- **Model/memory/layout:** Julia/CUDA, with device-resident state/workspaces and column-first GPU buffers **`(ncol,nlev)`**. The documentation says **“each CUDA thread owns one column”** and loops over g-points without inter-thread synchronization. [GPU documentation](https://clima.github.io/RRTMGP.jl/latest/howto/gpu/)
- **Precision/validation:** Both Float32/Float64 are benchmarked. Partially cloudy McICA GPU results are **“statistically but not deterministically reproducible.”** [Same source](https://clima.github.io/RRTMGP.jl/latest/howto/gpu/)
- **Performance:** For **86,400 columns × 63 layers**, clear-sky LW+SW takes **0.95 s on A100 40 GB versus 80.05 s on 12-thread Intel Xeon: 84.3×, Float32**. Float64 is **1.30 versus 81.88 s: 63.0×**. The exact Xeon SKU is not supplied. [Benchmark table](https://clima.github.io/RRTMGP.jl/latest/howto/gpu/)
- **Lesson:** One-thread-per-column can work with sufficiently large, coalesced workloads. This **86,400-column** benchmark does not validate your **1,024-column launch limit**, nor isolate its effect.

**10. IFS/ECMWF: SCC, k-caching, blocked offload and field_api**

**SCC transformation**

- **Scope/model:** Loki transforms Fortran single-column physics, including CLOUDSC, into accelerator code. Its documented sequence is **“Remove CPU-style vector loops over horizontal”**, demote temporaries, then **“Re-insert horizontal vector loops around kernel.”** This moves horizontal parallelism outside the column computation for GPU execution. [Nawab 2023 slides](https://ecmwfevents.com/assets/presentations/hpcws2023-nawab1697037255.pdf)
- **Scratch storage:** SCC-hoist allocates surviving temporaries in the driver. SCC-stack instead uses **“a single memory pool and Cray pointers”**. The documentation identifies SCC-stack as the variant closest to expected full-IFS use. [CLOUDSC variant documentation](https://hpcw.gitlab-pages.dkrz.de/hpcw/md_doc_2cloudsc.html)
- **k-caching:** More aggressive fusion shrinks intermediate arrays to scalars; loop-carried vertical dependencies become **“2- or 3-entry stencils.”** This is distinct from merely changing vector length. [Same documentation](https://hpcw.gitlab-pages.dkrz.de/hpcw/md_doc_2cloudsc.html)

**Measured effects of k-caching and layout**

The ETH CLOUDSC thesis provides a particularly useful controlled comparison on **one A100 40 GB**, with **137 levels**. Timings exclude transfers and layout-conversion costs. At **65,536 NBLOCKS**, **KLON=1**, Figure 5.3 reports:

| DaCe variant | Kernel time | Reported speedup |
|---|---:|---:|
| Baseline | 53.9 ms | 1.0× |
| k-caching only | 60.6 ms | 0.9× |
| Changed array order only | 28.2 ms | 1.9× |
| Both | 13.5 ms | 4.0× |

These are **GPU-to-GPU implementation comparisons**, not CPU speedups. The thesis accepts relative output errors around **10⁻¹¹%** and explicitly assumes data already reside on the GPU in the selected layout. Its conclusion is conditional: **“K-caching alone only improves the runtime for small values of NBLOCKS.”** [Thesis, §§5.1–5.3, Figure 5.3](https://www.research-collection.ethz.ch/bitstreams/03ca70c7-5e1d-4b3e-9b79-60032acd08b3/download)

**Column blocking, data movement and overlap**

- **Memory/host:** `field_api` manages explicit host/device transfers, pinned host pools and partial-device buffers. Its blocked driver allocates **`NQUEUES*BLOCK_SIZE`** device storage and reuses it while processing column chunks. Evidence: **“Support for partial offload of fields into smaller device memory buffers.”** [Ericsson poster](https://events.ecmwf.int/event/460/contributions/5184/attachments/3181/5314/HPC2025_Ericsson.pdf)
- **Async measurement:** Nawab reports **“~40% reduction in CLOUDSC dwarf walltime using 3 streams”**; transfers were approximately **10×** computation time. The companion poster compares synchronous/blocked/asynchronous variants on **A100 40 GB**, overlapping transfers and computation. [Nawab 2025 slides, p. 20](https://events.ecmwf.int/event/460/contributions/5186/attachments/3230/5381/HPC-WS_Nawab.pdf), [Poster](https://events.ecmwf.int/event/460/contributions/5184/attachments/3181/5314/HPC2025_Ericsson.pdf)
- **Allocation:** Their prescription is **“pre-allocate all temporaries before GPU kernel launch.”** This directly addresses allocation inside deep physics call trees. [Nawab 2025, p. 8](https://events.ecmwf.int/event/460/contributions/5186/attachments/3230/5381/HPC-WS_Nawab.pdf)

**Radiation, precision and full-model status**

- **ecRad/full IFS:** ECMWF’s 2026 account includes **“ecRad (radiation)”** and describes porting most atmospheric timestepping so data stay **“resident in the GPU memory.”** It describes Loki plus explicit CUDA/HIP-backed data infrastructure and automated GPU testing. It does not provide a text-readable ecRad-specific speedup that I can safely quote. [ECMWF account](https://www.ecmwf.int/sites/default/files/elibrary/012026/81710-gpu-adaptation-of-the-ifs-for-eurohpc-machines.pdf)
- **Precision/validation:** CLOUDSC supports single and double precision. The GT4Py study used double-precision absolute/relative tolerances **10⁻¹² / 10⁻¹⁸**. GPU single precision required **10⁻² / 10⁻⁷**, and ice enthalpy flux **“still does not pass validation.”** [CLOUDSC study, §4](https://gmd.copernicus.org/articles/18/529/2025/)
- **Lessons:** Benchmark fusion, layout and scratch allocation jointly—the **0.9× versus 4.0×** result demonstrates their interaction. Blocked asynchronous transfer is useful when CPU/device exchange remains necessary; persistent whole-timestep residency addresses a different boundary.

**11. NOAA FV3/UFS: unsuccessful OpenACC attempt and the later Pace alternative**

- **Historical OpenACC result:** NOAA’s account says its **2016–2018** FV3 effort **“was not ultimately successful.”** It should not be cited as a successful complete UFS GPU port. [UFS seminar page](https://ufs.epic.noaa.gov/2021/03/fv3-applications-on-gpu/)
- **Transformation evidence:** Govett’s slides show a `c_sw` GPU example changing from **105.3 s with IJ parallelism to 0.81 s with IJK parallelism**. This is a kernel transformation comparison; the slide does not establish a complete hardware/baseline description. [Slides, p. 6](https://ufs.epic.noaa.gov/wp-content/uploads/2021/04/Govett-UFS-Seminar-Mar2021.pdf)
- **Historical gaps:** Managed-memory policy, radiation, production validation, exact precision and complete-model speedup were not established.

**Pace v0.2**

- **Scope/model:** Python/GT4Py FV3 dycore and GFDL microphysics; evidence: **“written entirely in Python.”** This is a different implementation, not the earlier OpenACC port. [Pace paper](https://gmd.copernicus.org/articles/16/2719/2023/)
- **Memory/layout/launches:** Backend-selected layout, smaller intermediate buffers and **“Fusion”** replace isolated stencil calls. DaCe compiles **“the entire loop over time steps into a single executable”**, removing repeated Python/C call overhead. Managed-memory use is not established. [§5.2](https://gmd.copernicus.org/articles/16/2719/2023/)
- **Radiation/precision/validation:** No radiation implementation is established in this paper. Benchmarks use **double precision**; dycore differences were around **10⁻¹¹ after three model days**, with baroclinic-wave validation. [§4](https://gmd.copernicus.org/articles/16/2719/2023/)
- **Performance:** **3.6×** weak-scaling dycore speedup on Piz Daint: **one P100/rank per node**, versus Fortran using **six MPI ranks × four threads** on the node’s **12-core E5-2690 v3**. Local work was **192 × 192 × 79**. [§5](https://gmd.copernicus.org/articles/16/2719/2023/)
- **Lesson:** The successful comparison changed computational decomposition, temporary storage and orchestration together; the **3.6×** result cannot be attributed solely to Python or CUDA.

**12. NOAA NIM: simple Fortran, vertical locality and resident dynamics**

- **Port/model:** Dycore using Fortran with OpenACC/F2C-ACC; CPU parallelism used OpenMP. The code **“does not use derived types”** or pointers. [Govett et al. 2017, pp. 3–5](https://repository.library.noaa.gov/view/noaa/18039/noaa_18039_DS1.pdf)
- **Memory/host/radiation:** **“Model state remains resident in GPU global memory.”** Physics remained on CPU, requiring transfers every physics timestep; this was not a GPU radiation port. [p. 4](https://repository.library.noaa.gov/view/noaa/18039/noaa_18039_DS1.pdf)
- **Layout/precision/validation:** **“vertical dimension innermost”** amortized indirect horizontal indexing over **96 levels**, with reported indexing penalty **<1%**. Dynamics used **single precision**; tracer conservation reached its roundoff limit. CPU/GPU bitwise equivalence was not established. [p. 4](https://repository.library.noaa.gov/view/noaa/18039/noaa_18039_DS1.pdf)
- **Performance:** **2.5×**, NVIDIA Pascal **3,584 cores** versus dual-socket Broadwell **30 CPU cores**, for **10,242 columns × 96 levels**, **100 steps**, **240 km** resolution. The paper does not give precise chip SKUs for that comparison. [Figure 2/Table 1](https://repository.library.noaa.gov/view/noaa/18039/noaa_18039_DS1.pdf)
- **Launch strategy:** A specific fusion/graphs implementation was not established.
- **Lesson:** Address-computation cost was addressed through simpler data structures and reuse across **96 vertical levels**. This provides a relevant alternative to repeatedly resolving nested fields, without establishing that vertical-first is universally optimal.

**13. NOAA/CCPP physics: Thompson and Grell–Freitas**

- **Scope/model:** OpenACC ports of aerosol-aware Thompson microphysics and Grell–Freitas convection—**two modules**, not the full GFS physics suite. Evidence: **“OpenACC directive programming language.”** [Abdi and Jankov 2024 abstract](https://journals.sagepub.com/doi/abs/10.1177/10943420241238711)
- **Memory/launch issue:** Automatic arrays in inner subroutines caused **“serialized memory allocations.”** The accessible abstract does not establish the final memory-residency/layout solution, managed-memory use or graphs. [Same source](https://journals.sagepub.com/doi/abs/10.1177/10943420241238711)
- **Performance/scaling:** Up to **10×** versus a **“comparable multi-core CPU”**; acceptable weak scaling with **eight GPUs/node**, and perfect weak scaling with **one GPU/node**. Exact hardware is absent from the accessible abstract, so this is not an auditable A100 comparison. [Same source](https://journals.sagepub.com/doi/abs/10.1177/10943420241238711)
- **Radiation/precision/validation:** Radiation is outside this port; precision and detailed numerical validation were not accessible.
- **Lesson:** Audit automatic arrays in called physics routines. The abstract also attributes scaling to absence of inter-node communication, limiting its applicability to whole-model strong scaling.

**14. JMA ASUCA / Hybrid Fortran**

- **Port/model:** Hybrid Fortran was applied to **“both dynamical core and physical processes of ASUCA.”** Its source transformation supports CUDA Fortran/OpenMP, with OpenACC also identified among its supported approaches. [Müller and Aoki abstract](https://arxiv.org/abs/1802.05839), [Project repository](https://github.com/muellermichel/Hybrid-Fortran)
- **Memory/launch decomposition:** The repository describes CPU parallelism at the wrapper level and GPU parallelism at **“the callgraph leaf level.”** Device copying and privatization are generated by the framework: **“handled by the Hybrid Fortran preprocessor framework.”** This establishes generated transfer management, not CUDA managed memory. [Repository](https://github.com/muellermichel/Hybrid-Fortran)
- **Performance:** A real-weather **1,581 × 1,301 × 58**, **2 km** run on **24 Tesla P100s** replaced more than **50 18-core Xeon E5-2695 v4** CPUs running the reference implementation. This is a resource-equivalence claim, not a 50× speedup. [Paper abstract](https://arxiv.org/abs/1802.05839)
- **Not established:** Radiation internals, precise production layout, precision, numerical tolerances, async/graphs. The full paper PDF failed to open; I have not imported details from its search snippets.
- **Lesson:** The framework generates different parallelization boundaries for CPU and GPU; preserving the CPU call-tree decomposition was not a requirement.

**15. NICAM: early CUDA Fortran and recent Kokkos microphysics**

- **Early port:** The 2013 source identifies **“CUDA Fortran”** and reports **3×** versus its parallel CPU version, tested up to **320 GPUs**. Its **4.5×** figure is explicitly **“potential acceleration”** from a performance model. Exact hardware and detailed memory/precision/radiation policies were not accessible in the abstract. [Demeshko et al. abstract](https://link.springer.com/chapter/10.1007/978-3-642-36949-0_20)
- **Recent scope/model:** The 2026 study ports standalone NICAM microphysics from Fortran to C++/Kokkos, using OpenMP and CUDA backends. [Paper](https://www.jstage.jst.go.jp/article/ipsjjip/34/0/34_503/_pdf/-char/en)
- **Memory/validation:** The development sequence first used a **“pure serial C++ version to verify”** results, then added Kokkos and data transfers. It groups parameters into structures; this does not establish that eliminating all structures is necessary. Exact benchmark precision and array ordering were not established. [§§3–4](https://www.jstage.jst.go.jp/article/ipsjjip/34/0/34_503/_pdf/-char/en)
- **Performance:** For **16,641 × 96** points, **one V100: 2.53×; one H100: 5.31×**, relative to Fortran on **one A64FX CMG, 12 cores**—not an entire A64FX chip. [§5](https://www.jstage.jst.go.jp/article/ipsjjip/34/0/34_503/_pdf/-char/en)
- **Launch/radiation lesson:** Radiation is outside this kernel port. The remaining precipitation bottleneck involves **“many small parallel loops.”** Kokkos does not remove launch overhead merely by changing the programming model. [§5.4](https://www.jstage.jst.go.jp/article/ipsjjip/34/0/34_503/_pdf/-char/en)

**16. CAM-SE: direct evidence about derived-type addressing**

- **Scope/model:** A tracer-advection kernel, comparing CUDA Fortran and OpenACC; this was not a full atmosphere/radiation port. [Norman et al. 2015](https://www.aaronvose.net/cam-se.pdf)
- **Layout/synchronization:** Arrays were reordered so the **`np × np × nlev`** thread dimensions varied fastest. Loops were transformed to **“remove the synchronization between them.”** Profiled successive kernels had no intervening transfers. Managed memory was discussed as a possible future simplification. [§§2–3](https://www.aaronvose.net/cam-se.pdf)
- **Precision/validation:** **Double precision**; reported output differences were **10⁻²¹ or smaller**. [§§2–3](https://www.aaronvose.net/cam-se.pdf)
- **Performance:** On Titan, **one K20X versus one 16-core AMD Interlagos**, CUDA achieved **2.75× kernel speedup**; OpenACC variants achieved **1.77–2.05×**. These are kernel timings, not whole-model acceleration. [Table 1](https://www.aaronvose.net/cam-se.pdf)
- **Derived types:** Removing **“additional addressing lookups for the derived types”** yielded **1.13×**. CUDA used **1,768 bytes shared memory**; the tested OpenACC variants used **0 bytes**. [§3/Table 1](https://www.aaronvose.net/cam-se.pdf)
- **Lesson:** This supports an isolated experiment replacing hot nested field accesses with plain-array arguments. It does not establish a gain from globally dismantling Noah-MP types, or describe current NVHPC behavior.

**17. What the evidence suggests testing in your WRF port**

These are experiment priorities inferred from the cited precedents:

| Your bottleneck | Experiment suggested by the literature | Supporting evidence |
|---|---|---|
| Frequent host synchronization | Async kernel sequences, then graph capture of stable repeated physics sequences | ICON: **3× soil, 3.5× turbulence, 5% overall**. [Source](https://gmd.copernicus.org/articles/19/755/2026/) |
| Host touches of managed arrays | Establish explicit ownership/lifetimes; move frequent diagnostics onto the device and copy output deliberately | COSMO **“kept it resident”**; ICON explicitly copies initial state. [COSMO](https://www.openacc.org/success-stories/cosmo), [ICON](https://gmd.copernicus.org/articles/19/755/2026/) |
| Small radiation launches | Compare larger column batches and column × spectral decomposition; separately evaluate CPU lagged overlap | ICON radiation **7.4×**; MPAS lag **one radiation interval**. [ICON](https://gmd.copernicus.org/articles/15/6985/2022/), [MPAS](https://mpas-dev.github.io/atmosphere/OpenACC/lagged_radiation.html) |
| Integer/addressing overhead | Test plain-array arguments, scalarized temporaries, hoisted scratch and layout jointly | CAM-SE **1.13×**; CLOUDSC combined changes **4.0×**, k-caching alone **0.9×**. [CAM-SE](https://www.aaronvose.net/cam-se.pdf), [CLOUDSC](https://www.research-collection.ethz.ch/bitstreams/03ca70c7-5e1d-4b3e-9b79-60032acd08b3/download) |
| Poor 2→4-GPU scaling | Separate communication time from declining local occupancy and increasing launch fraction | Operational ICON stopped scaling around **12 A100s / 100,000 columns per GPU**, attributing the physics limit to utilization. [Source](https://gmd.copernicus.org/articles/19/755/2026/) |

**Managed-memory evidence limit:** I did not verify a controlled A100 weather-model comparison isolating managed memory versus explicit memory. The strongest evidence here concerns successful residency/transfer designs. Hillman’s managed-memory discussion is explicitly future work; it should not be presented as a measured performance result.

**Source access log**

“Yes—abstract” below means the page opened, but implementation claims were limited to its accessible abstract. Failed sources supplied no unmarked factual findings.

| Source | URL | Opened successfully |
|---|---|---|
| MPAS older branch notes | [URL](https://mpas-dev.github.io/atmosphere/OpenACC/about.html) | Yes |
| MPAS lagged radiation | [URL](https://mpas-dev.github.io/atmosphere/OpenACC/lagged_radiation.html) | Yes |
| MPAS AMS 2020 | [URL](https://ams.confex.com/ams/2020Annual/webprogram/Paper371223.html) | Yes—abstract |
| MPAS current GPU guide | [URL](https://www2.mmm.ucar.edu/projects/mpas/site/documentation/users_guide/model_options.html) | Yes |
| MPAS precision/build guide | [URL](https://www2.mmm.ucar.edu/projects/mpas/site/documentation/users_guide/building_mpas.html) | Yes |
| MPAS 2019 talk 3.2 | [URL](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2019/oral_presentations/3.2.pdf) | No |
| MPAS 2019 talk 3.4 | [URL](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2019/oral_presentations/3.4.pdf) | No |
| ICON-A 2022 | [URL](https://gmd.copernicus.org/articles/15/6985/2022/) | Yes |
| ICON-A author responses | [URL](https://gmd.copernicus.org/articles/15/6985/2022/gmd-15-6985-2022-discussion.html) | Yes |
| Operational ICON | [URL](https://gmd.copernicus.org/articles/19/755/2026/) | Yes |
| ICON-EXCLAIM | [URL](https://gmd.copernicus.org/articles/19/713/2026/) | Yes |
| COSMO 2014 | [URL](https://superfri.org/index.php/superfri/article/view/17) | Yes—abstract |
| COSMO developer account | [URL](https://www.openacc.org/success-stories/cosmo) | Yes |
| COSMO 2016 | [URL](https://gmd.copernicus.org/articles/9/3393/2016/) | Yes—abstract |
| COSMO 2016 PDF | [URL](https://gmd.copernicus.org/articles/9/3393/2016/gmd-9-3393-2016.pdf) | No |
| COSMO 2018 | [URL](https://gmd.copernicus.org/articles/11/1665/2018/) | Yes |
| SCREAMv1 paper | [URL](https://agupubs.onlinelibrary.wiley.com/doi/full/10.1029/2024MS004314) | Yes |
| SCREAM Frontier project abstract | [URL](https://eesm.science.energy.gov/presentations/scream-simple-cloud-resolving-e3sm-atmosphere-model-running-frontier-exascale-system) | Yes |
| EAMxx Kokkos documentation | [URL](https://docs.e3sm.org/scream/developer/kokkos_ekat/) | Yes |
| EAMxx build documentation | [URL](https://docs.e3sm.org/scream/common/installation/) | Yes |
| SCREAM performance/maintainability paper | [URL](https://www.osti.gov/servlets/purl/2372966) | No |
| E3SM-MMF scientific paper | [URL](https://gmd.copernicus.org/articles/15/8999/2022/index.html) | Yes |
| E3SM-MMF project account | [URL](https://www.exascaleproject.org/highlight/e3sm-mmf-addresses-a-significant-source-of-uncertainty-in-climate-projection-models-with-exascale-capable-software/) | Yes |
| E3SM-MMF performance paper | [URL](https://journals.sagepub.com/doi/full/10.1177/10943420211027539) | No |
| RTE+RRTMGP upstream | [URL](https://github.com/earth-system-radiation/rte-rrtmgp) | Yes |
| RTE+RRTMGP contributor documentation | [URL](https://github.com/earth-system-radiation/rte-rrtmgp/blob/main/Contributing.md) | Yes |
| Pincus et al. 2019 | [URL](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2019MS001621) | Yes |
| Hillman porting slides | [URL](https://www.cisl.ucar.edu/sites/default/files/2021-10/Hillman%20-%20MC9%20-%20Presentation%20Slides.pdf) | Yes |
| RRTMGPxx performance slides | [URL](https://www.osti.gov/servlets/purl/2005353) | No |
| EarthWorks/CESM slides | [URL](https://www.cesm.ucar.edu/sites/default/files/2024-03/2024-cesm-amwg-drandall.pdf) | Yes |
| RRTMGP.jl GPU documentation | [URL](https://clima.github.io/RRTMGP.jl/latest/howto/gpu/) | Yes |
| Loki/SCC 2023 slides | [URL](https://ecmwfevents.com/assets/presentations/hpcws2023-nawab1697037255.pdf) | Yes |
| CLOUDSC variant documentation | [URL](https://hpcw.gitlab-pages.dkrz.de/hpcw/md_doc_2cloudsc.html) | Yes |
| ETH CLOUDSC thesis | [URL](https://www.research-collection.ethz.ch/bitstreams/03ca70c7-5e1d-4b3e-9b79-60032acd08b3/download) | Yes |
| field_api poster | [URL](https://events.ecmwf.int/event/460/contributions/5184/attachments/3181/5314/HPC2025_Ericsson.pdf) | Yes |
| Loki/field_api 2025 slides | [URL](https://events.ecmwf.int/event/460/contributions/5186/attachments/3230/5381/HPC-WS_Nawab.pdf) | Yes |
| IFS GPU adaptation 2026 | [URL](https://www.ecmwf.int/sites/default/files/elibrary/012026/81710-gpu-adaptation-of-the-ifs-for-eurohpc-machines.pdf) | Yes |
| CLOUDSC/GT4Py study | [URL](https://gmd.copernicus.org/articles/18/529/2025/) | Yes |
| UFS GPU seminar | [URL](https://ufs.epic.noaa.gov/2021/03/fv3-applications-on-gpu/) | Yes |
| Govett FV3 slides | [URL](https://ufs.epic.noaa.gov/wp-content/uploads/2021/04/Govett-UFS-Seminar-Mar2021.pdf) | Yes |
| Pace v0.2 | [URL](https://gmd.copernicus.org/articles/16/2719/2023/) | Yes |
| NIM, Govett et al. | [URL](https://repository.library.noaa.gov/view/noaa/18039/noaa_18039_DS1.pdf) | Yes |
| CCPP GPU physics | [URL](https://journals.sagepub.com/doi/abs/10.1177/10943420241238711) | Yes—abstract |
| ASUCA/Hybrid Fortran paper | [URL](https://arxiv.org/abs/1802.05839) | Yes—abstract |
| ASUCA/Hybrid Fortran PDF | [URL](https://arxiv.org/pdf/1802.05839) | No |
| ASUCA/Hybrid Fortran author copy | [URL](https://www.researchgate.net/publication/323257421_New_High_Performance_GPGPU_Code_Transformation_Framework_Applied_to_Large_Production_Weather_Prediction_Code) | No |
| Hybrid Fortran repository | [URL](https://github.com/muellermichel/Hybrid-Fortran) | Yes |
| Earlier ASUCA CUDA paper | [URL](https://www.sciencedirect.com/science/article/pii/S1877050911002249) | No |
| NICAM 2013 | [URL](https://link.springer.com/chapter/10.1007/978-3-642-36949-0_20) | Yes—abstract |
| NICAM Kokkos 2026 | [URL](https://www.jstage.jst.go.jp/article/ipsjjip/34/0/34_503/_pdf/-char/en) | Yes |
| CAM-SE author-hosted paper | [URL](https://www.aaronvose.net/cam-se.pdf) | Yes |
| CAM-SE publisher copy | [URL](https://www.sciencedirect.com/science/article/pii/S1877750315000605) | No |
| CAM-SE OSTI copy | [URL](https://www.osti.gov/servlets/purl/1462913) | No |