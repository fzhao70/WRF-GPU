I downloaded and read the requested 2016 PDF in memory; no files were written.

**Reading convention:** Each section links its sources. Quoted fragments and exact numbers are the supporting evidence. **NR** means the requested detail was not established by the material I could inspect—not that the implementation necessarily lacks it. “Lessons” are my inferences.

**1. NVIDIA/SSEC/NCAR WRF workshop talk, 2016**

Source: [Posey and Ponder, *GPU Developments for the WRF Model*](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2016/oral_presentations/4.4.pdf), particularly slides 8–17 and 22.

- **Scope/model:** Two independent developments: SSEC CUDA physics and NVIDIA/NCAR OpenACC Fortran. The integrated CUDA experiment used WRF **3.6.1**, with **WSM6 and RRTMG LW/SW** on GPU; other code remained on CPUs. The OpenACC effort covered **35+ routines**, including dynamics, microphysics, RRTM/Dudhia, YSU and Noah.
- **Memory:** Transfers surrounded the accelerated physics. Managed memory was future work: “**Working towards unified memory capability**.”
- **Benchmark:** **6 km, 41 levels, 600 steps**. CPU: two Xeon IVB sockets, **20 total cores at 2.8 GHz**, **20 MPI ranks**. GPU configuration: the same host, **19 OpenMP threads + one MPI rank**, and **one GPU—half a K80**.

| Timed component | CPU | CPU+GPU |
|---|---:|---:|
| Whole model | 1,136 s | 1,078 s |
| WSM6, including transfers | 64 s | 114 s |
| RRTMG SW | 267 s | 79 s |
| RRTMG LW, including transfers | 186 s | 53 s |

- **Launch strategy, layout, precision, reproducibility:** NR for this benchmark.
- **Lesson:** The reported whole-model gain was **1.05×**. The authors attribute it to “**excessive data transfer**.” This is direct evidence that fast isolated physics kernels can coexist with poor integrated performance.

**2. AceCAST: current documentation, restrictions and operational choices**

**Scope and build.** The [homepage](https://acecast-docs.readthedocs.io/en/latest/) explicitly says “**implemented with CUDA and OpenACC**.” The [release history](https://acecast-docs.readthedocs.io/en/latest/Releases.html) identifies **AceCAST 4.7.0** as based on **WRF 4.6.0**. Its version number therefore should not be interpreted as its upstream WRF version. The [FAQ](https://acecast-docs.readthedocs.io/en/latest/FAQS.html) identifies the supported model as “**WRF-ARW**”; WRF-Chem/WRFDA support is not established by these docs.

**Installation.** The [installation guide](https://acecast-docs.readthedocs.io/en/latest/InstallationGuide.html) specifies **NVHPC 25.9**, GPU compute capability **5.0+**, and **CUDA 12.0+** compatibility reported by `nvidia-smi`. Its environment setup includes **CUDA 12.9**, HPC-X MPI and NCCL library paths. The supplied package is for Linux x86-64; the guide documents binaries and runtime setup, rather than a public source-build recipe. The prescribed setup includes `acecast_env.sh` and `ulimit -s unlimited`.

**Supported physics and restrictions.** I read the embedded support application’s [actual data](https://nml-support-table-app.herokuapp.com/_dash-layout), whose heading is “**AceCAST version: 4.7.0**,” rather than relying on older example namelists.

| Namelist setting | Exact supported values in that table |
|---|---|
| `mp_physics` | `0,1,2,6,8,10,28,30,38,40` |
| `ra_lw_physics`, `ra_sw_physics` | `0,4` |
| `sf_sfclay_physics` | `0,1,2,5` |
| `sf_surface_physics` | `0,1,2,3,4` |
| `bl_pbl_physics` | `0,1,2,5,229` |
| `cu_physics` | `0,1,2,6,11,14` |
| `shcu_physics`, `sf_urban_physics`, `sf_lake_physics`, `sf_ocean_physics`, `chem_opt` | `0` |
| `cldovrlp` | `2` |
| `opt_run` | `1,2,3,4,6,7,8` |
| `opt_crop` | `0,1` |
| `numtiles`; `numtiles_x`, `numtiles_y` | `1`; `0,0` |
| `nproc_x`, `nproc_y` | All values; default `-1` |
| `grid_fdda`; `obs_nudge_opt` | `0,2`; `0,1` |

The [namelist documentation](https://acecast-docs.readthedocs.io/en/latest/NamelistConfiguration.html) cautions that AceCAST “**does not support every single namelist option**.” The [running guide](https://acecast-docs.readthedocs.io/en/latest/RunningAcecast.html) provides `./acecast-advisor.sh --tool support-check`.

**Host/GPU division and launch.** The [running guide](https://acecast-docs.readthedocs.io/en/latest/RunningAcecast.html) runs `real.exe` on CPU and prescribes “**one MPI task per each GPU**,” for example:

```bash
mpirun -n 4 ./gpu-launch.sh ./acecast.exe
```

The [product presentation](https://acecast-docs.readthedocs.io/en/latest/_static/About_AceCAST.pdf) says it “**uses one core per GPU for job control and IO**.” This documents host responsibilities, but does not establish whether current allocations use CUDA managed memory.

**Communication, profiling and I/O.** The [Advanced Topics page](https://acecast-docs.readthedocs.io/en/latest/AdvancedTopics.html) documents:

- Default **“CUDA-aware MPI”**; optional NCCL communication in **4.7**, selected by `ACECAST_USE_NCCL=true`.
- The launch wrapper assigns `ACC_DEVICE_NUM`; GPU selection uses `--gpu-list` or `ACECAST_GPU_LIST`.
- `ACECAST_USE_TIMERS=true` and `ACECAST_USE_NVTX_RANGES=true` expose timing and profiling.
- `ACECAST_TIMERS_MPI_SYNC=true` inserts MPI synchronization for measurement; it changes overlap and should be treated as a diagnostic setting.
- `io_form_history=102` writes separate patch files. The subsequent `joinwrf` workflow requires the actual `nproc_x`/`nproc_y` decomposition.

**Launch overhead, allocation and radiation memory.** The [release history](https://acecast-docs.readthedocs.io/en/latest/Releases.html) supplies unusually relevant evidence:

- **4.6/4.6.1:** “**reducing GPU kernel-launch and synchronization overheads**,” especially for small patches.
- **4.6.1:** communication improvements included “**removing per-call allocation overhead**.”
- **4.5:** tiled YSU and WSM6; **4.0.2:** tiled Thompson; **3.2.2:** automatic MYNN tiling.
- **2.0/2.1:** radiation tiles executed sequentially to fit GPU memory.
- Historical **3.1** troubleshooting exposed `ACECAST_RRTMG_LW_NUM_TILES`, with values **1–20**, around a CUDA LW implementation.
- Historical **2.1** tips included `ACECAST_NPROC_X=1` and `ACECAST_ALIGN_OPT_LEVEL=0`; the latter traded performance for reduced memory.
- Quilting appears in bug fixes and licensing changes, including **3.0.1** and **4.3.4**.

These are version-specific observations. The release notes do **not** identify the modern synchronization changes as CUDA graphs or a particular fusion algorithm.

**Precision, layout and validation.** Current global AoS/SoA layout, field indexing and precision policy are **NR**. The [verification page](https://acecast-docs.readthedocs.io/en/latest/Verification.html) describes thousands of small tests, CPU references, RMS/RMSE comparisons, V100/A100 testing, “**bit-for-bit tests**,” and acceptance “**within a specific range**.” That supports a mixture of exact and tolerance-based checks, rather than universal CPU/GPU bit identity.

**Benchmark definitions.** The [benchmark page](https://acecast-docs.readthedocs.io/en/latest/Benchmarks.html) lists **CONUS12: 425×300, 12 hours**, **CONUS2.5: 1501×1201, 6 hours**, and Easter cases spanning **100², 500² and 1500²** horizontal grids. It does not provide a complete matched timing table for those cases.

- **Lessons:** AceCAST’s public evidence points toward persistent allocations, physics-specific tiling, controlled GPU/rank placement and explicit attention to small-patch overhead. It does **not** provide evidence that `-gpu=mem:managed` is its current memory strategy.
- **Documentation limit:** I could not complete retrieval of the separate external validation presentation linked below; I have not used its numerical results.

**3. Early TempoQuest architecture: batching columns while preserving physics structure**

Source: [Abdi, *Acceleration of WRF on the GPU*](https://www.cisl.ucar.edu/sites/default/files/2021-10/Abdi-Acceleration%20of%20WRF%20on%20the%20GPU.pdf).

- **Scope/model:** WRF **3.8.1**, GPU dynamics and physics, using CUDA/OpenACC. Although hosted by CISL, this presentation describes TempoQuest’s work.
- **Memory/launch/layout:** The stated strategy was “**Process multiple tiles and columns in a kernel**” and “**Tiling to reduce memory consumption for radiation**.” It retained column-oriented physics while batching work, reduced allocation frequency, and handled halo packing on GPU.
- **Precision:** The benchmark explicitly used **single precision**.
- **Performance:** CONUS2.5, **1501×1201×35**, **60 steps**, WSM6, **radiation disabled**: approximately **5× with four P100s** and **7× with four V100s**, compared with **four Haswell sockets, 16 cores/socket**.
- **Managed-memory choice, exact global layout and numerical acceptance criteria:** NR.
- **Lesson:** This is relevant evidence for batching beyond individual columns, but its speedups cannot establish RRTMG performance because radiation was disabled.

**4. AceCAST’s later whole-model benchmarks**

**A100 product benchmark.** The [About AceCAST presentation](https://acecast-docs.readthedocs.io/en/latest/_static/About_AceCAST.pdf) reports **15.6×** for **four A100s versus two Xeon Gold 6248 CPUs**. Its Easter1500 configuration is **1500×1500×51**, **3 km**, **one simulated hour**, with physics codes **microphysics 6, LW/SW 4, PBL 1, surface 2**, and radiation interval **3 minutes**.

- This is a whole-model comparison with radiation enabled. The presentation’s validation language is “**statistically equivalent**.”
- Managed memory, detailed launch scheduling, layout and precision for this result: **NR**.
- **Lesson:** Match the actual namelist and case definition before comparing its result with either your runs or the differently defined downloadable Easter cases.

**2023 workshop scaling.** The [WRF/MPAS 2023 presentation](https://acecast-docs.readthedocs.io/en/latest/_static/AceCAST-WRFMPAS2023.pdf) uses **1501×1201×50**, a **three-hour** forecast, and CONUS physics:

- CPU node: Dell C6525, **two EPYC 7713 CPUs, 128 cores, 256 GB**.
- GPU node: Dell XE8545, **four A100 SXM4 80 GB GPUs**, two EPYC 7713 CPUs, **512 GB**.
- At the chart’s “**26X simulation speed**” target, it compares **one GPU node with twelve CPU nodes**.
- Roughly **50% scaling efficiency** is reached around **four GPU nodes versus twenty-four CPU nodes**. The text identifies “**underutilization of the GPUs**” as patches shrink.
- Validation brackets GPU differences using CPU **`-O0` versus `-O3`** differences.
- **Lesson:** Their own results expose a local-workload limit to strong scaling.

**Azure benchmark.** A [2023 NVIDIA article authored by project participants](https://developer.nvidia.com/blog/?p=64091) reports approximately **9×** for AceCAST **2.1** on one **ND96amsr_A100_v4 VM—eight A100 80 GB GPUs—versus WRF 4.2.2 on one HB120rs_v3 VM with 120 EPYC 7V73X cores**. It also reports requiring **18 CPU VMs** to match the GPU VM.

- **Lesson:** This is a much more relevant baseline category than a GPU-versus-one-core physics benchmark, though its software versions differ from yours.
- The related [GTC 2023 session](https://www.nvidia.com/en-us/on-demand/session/gtcspring23-s51589/) opened as a landing page; I did not retrieve its video or slides.

**5. NVIDIA/PGI OpenACC WRF: historical implementation and scaling**

**2013/2017 development.** The [2013 Ponder/Posey presentation](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2013/posters/p1.pdf) describes WRF **3.5**, “**Standard Fortran**” and “**OpenACC directives**.” The [2017 update](https://www.cisl.ucar.edu/sites/default/files/2021-10/NVIDIA_Posey_ESM_Update16SOct17.pdf) labels the collaboration “**OpenACC: NVIDIA + NCAR (guidance)**” and identifies its RRTMG as a “**modified AER version from 3.7.1 trunk**.”

- These sources establish historical NCAR participation, not present-day NCAR support.
- Exact managed-memory policy, layout and reproducibility guarantees: **NR**.

**2018 WRFg.** The [2018 workshop talk](https://www2.mmm.ucar.edu/wrf/site_linked_files/workshops/slides/2018/5.1.pdf) reports a **WRF 3.7.1** GPU configuration including WSM5/6/Thompson and radiation options including **RRTMG-fast 24**. Its modified CONUS2.5 benchmark gives:

| Configuration | Reported time |
|---|---:|
| One Xeon E5-2698 v4 socket | 10 h 42 min |
| One V100 | 2 h 45 min |
| Four V100s | 41 min |
| Eight V100s | Under 21 min |

Memory policy, precision and detailed validation for that timing: **NR**.

**2019 scaling.** The [NVIDIA/Argonne workshop presentation](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2019/oral_presentations/3.3.pdf) explicitly advises “**keep data on GPU for reuse wherever possible**.” It tested **512 nodes/3,072 V100s**, but states: “**Scaling above 64 nodes (384 GPUs) limited by model size (GPU Occupancy)**.”

- **Lesson:** Residence across calls and sufficient work per GPU were explicit design concerns; increased GPU count alone did not preserve efficiency.
- **Maintenance lesson:** The [GTC 2018 program entry](https://www.openacc.org/events/gpu-technology-conference-2018) reports **143,000 modified lines** in the WRF 3.7.1 port, illustrating the upstream-integration burden.
- I did not verify a separate Jeff Larkin WRF implementation; I have not attributed these Ponder/Posey results to him.

**6. Michalakes and Vachharajani, 2008: WSM5 CUDA**

Sources: [conference manuscript](https://www2.mmm.ucar.edu/wrf/WG2/michalakes_lspp.pdf) and [author-uploaded extended paper](https://www.researchgate.net/publication/224316865_GPU_acceleration_of_numerical_weather_prediction).

- **Scope/model:** Approximately **1,500 Fortran lines** of WSM5 translated to CUDA C; “**thread-per-column decomposition**.”
- **Memory/layout:** Explicit CPU/GPU transfers, flattened arrays with indexing macros, and selected moisture arrays copied into shared memory. Evidence includes `ikj` indexing and “**movement of data … is managed explicitly**.”
- **Precision/validation:** **32-bit** physics; CPU/GPU field comparisons, including the potential-temperature comparison in Figure 3. Whole-model bit identity is not established.
- **Extended-paper benchmark:** One **2.4 GHz Opteron core** versus one **Quadro 5600**: **192 ms CPU**, **25.1 ms GPU**, **35.4 ms including transfers**.
- **Integrated benchmark:** **48 MPI ranks**, each assigned a GPU, on NCSA nodes containing two dual-core Opterons and four Quadro 5600s: **166→135 s**, approximately **1.23× calculated**, excluding initialization/I/O.
- **Synchronization:** Timers explicitly used `cudaThreadSynchronize`; the paper observed fixed CPU invocation costs dominating some launches.
- **Lesson:** Launch overhead and transfer-dominated integration were already measurable in this first-generation port.

The conference manuscript reports a different comparison—**935 ms on a 2.8 GHz Pentium D versus 42 ms kernel/55 ms including transfers on an 8800 GTX**—so its larger ratios should not be substituted for the Opteron result.

The [subsequent NCAR WSM5 update](https://www2.mmm.ucar.edu/wrf/WG2/GPU/WSM5.htm) documents loops “**jammed into a single large loop**,” promoting temporary arrays into registers, with a further **1.67×** improvement on Quadro 5600. That is concrete fusion evidence.

**7. SSEC WSM5 optimization: reducing arrays and pointer bookkeeping**

Source: [SSEC SC13 optimization slides](https://mailman.ucar.edu/pipermail/wrf-users/attachments/20160225/02afb9aa/attachment-0005.pdf), subsequently circulated through wrf-users.

- **Scope/model:** CUDA WSM5, **433×308×35**; “**Each thread computes one column**.”
- **Memory/layout/launch:** “**Four additional loop fusions**”; removal of **seven temporary arrays and seven 64-bit pointers**, scalar/register reuse, prefetching and alias information.
- **Performance:** On K20, **29.6→25.4 ms**; registers/thread **56→62**, reported occupancy **0.47→0.47**, L2 hit rate **46.18%→57.31%**. K40 timing: **16.5 ms**.
- **Validation:** “**bit-exact output**” using adapted GNU mathematics and disabled FMA contraction.
- **Managed memory, full-model speedup and global AoS/SoA conversion:** NR.
- **Lesson:** This is particularly relevant to your address-arithmetic issue: they removed temporary arrays and pointer state while retaining a column-thread algorithm. It does not establish a Noah-MP-specific improvement or quantify your particular derived-type overhead.

**8. SSEC WSM6, Huang et al., 2015**

Source: [full author-uploaded paper](https://www.researchgate.net/publication/278742600_Parallel_GPU_architecture_framework_for_the_WRF_Single_Moment_6-class_microphysics_scheme). The publisher’s ScienceDirect page was inaccessible.

- **Scope/model/layout:** CUDA C; one horizontal-column thread processes “**all vertical levels**.” Optimizations include scalar temporaries, padded/coalesced access, **224 threads/block** and **70 registers/thread**.
- **Memory/synchronization:** Explicit transfers from “**pinned or page locked host memory**,” `cudaMemcpyAsync`, and “**two streams**.”
- **Hardware/baseline:** K40 GPUs versus **one Xeon E5-2603 core at 1.8 GHz**.

| Configuration | Time | Reported speedup |
|---|---:|---:|
| CPU, one core | 39,710 ms | 1× |
| CPU, four cores | 10,600 ms | 3.7× |
| One GPU, coalesced kernel only | 183.5 ms | 216.4× |
| Two GPUs, coalesced kernel only | 89.1 ms | 445.7× |
| One GPU, asynchronous transfers, noncoalesced | 240.7 ms | 165.0× |
| Two GPUs, same transfer mode | 282.2 ms | 140.7× |

- **Validation:** `-fmad=false` plus modified math functions; three output variables still differed by **one floating-point encoding bit**. A universal bit-exact claim would overstate this result.
- **Precision declaration:** NR.
- **Lesson:** Two GPUs improved kernel time but worsened transfer-inclusive time. Coalescing and device scaling must be evaluated at the integration boundary.

**9. SSEC YSU PBL, 2015**

Source: [Huang et al., *Development of efficient GPU-based WRF Yonsei PBL scheme*](https://gmd.copernicus.org/articles/8/2977/2015/gmd-8-2977-2015.pdf).

- **Scope/model:** CUDA C YSU, with column-based parallelism.
- **Memory/layout:** Temporary arrays reduced **68→14**, with “**scalar variables**” replacing suitable intermediates; explicit transfers and coalesced/noncoalesced alternatives.
- **Launch/overlap:** Loop restructuring/fusion and “**three streams**” to overlap copies and computation.
- **Precision/validation:** The paper examines **32-bit** arithmetic, ports GNU C math functions and uses `-fmad=false`. Table 6 reports **zero RMSE** for the listed validated outputs.
- **Hardware:** One K40 versus one **Xeon E5-2603 core at 1.8 GHz**.

| Measurement | Time | Speedup versus one CPU core |
|---|---:|---:|
| CPU | 1,800 ms | 1× |
| Coalesced GPU kernel | 9.29 ms | 193.8× |
| Coalesced GPU, asynchronous transfers included | 54.66 ms | 32.9× |
| Noncoalesced GPU, asynchronous transfers included | 52.55 ms | 34.3× |

- **Managed memory/global AoS–SoA policy:** NR.
- **Lesson:** Scalarization substantially changed the implementation, but transfer-inclusive performance remained far below the kernel-only headline. The nominally better kernel layout did not produce the best complete call.

**10. Other SSEC physics: Kessler, Goddard, WSM5 and land-surface coverage**

Source: [Bormin Huang’s 2015 SSEC presentation](https://www.ssec.wisc.edu/meetings/cspp/2015/Agenda%20PDF/Wednesday/Huang_DB_RealTimeApps.pdf), especially slides 27–29.

The presentation reports the following CUDA physics results:

| Scheme | Speedup including I/O | Excluding I/O |
|---|---:|---:|
| Kessler | 70× | 816× |
| WSM5 | 202× | 350× |
| WSM6 | 165× | 216× |
| Goddard GCE microphysics | 348× | 361× |
| WDM6 | 150× | 206× |
| RRTMG LW | 123× | 127× |
| RRTMG SW | 202× | 207× |
| Thermal-diffusion land surface | 10× | 311× |

- **Baseline qualification:** The deck describes “**one thread on 1.8Ghz Sandy Bridge**,” but does not unambiguously attach an exact GPU model to every row. I therefore cannot provide a verified hardware pairing for every headline.
- **Conflicting headline:** Another slide reports **1,311×** for Goddard microphysics; the deck does not reconcile that number with **348×/361×**.
- **Missing details:** Per-scheme layout, precision, streams and validation require the individual papers; they cannot safely be inherited from neighboring implementations.
- **Lesson:** Treat these as a research inventory, not comparable whole-WRF performance results.

For [Kessler’s individual paper](https://www.researchgate.net/publication/256938792_Compute_Unified_Device_Architecture_CUDA-based_parallelization_of_WRF_Kessler_cloud_microphysics_scheme), I could read the abstract, but not retrieve the full paper. It reports **70× on one GPU** and **132× on four GPUs** against one CPU thread; exact hardware and implementation details remain **NR**.

I did **not** verify a separate SSEC CUDA **Noah LSM** paper. The table’s “**Thermal Diffusion LS**” is not evidence for Noah. Noah appears explicitly in the NVIDIA OpenACC sources and AceCAST’s supported-physics documentation.

**11. Price et al. RRTMG LW, and Mielikainen et al. RRTMG SW**

**Longwave.** Source: [Price et al., 2014, full paper text](https://www.researchgate.net/publication/273395467_GPU-Accelerated_Longwave_Radiation_Scheme_of_the_Rapid_Radiative_Transfer_Model_for_General_Circulation_Models_RRTMG).

- **Scope/model:** RRTMG LW translated from Fortran to CUDA C.
- **Memory/layout:** Explicit host/device transfers, coalesced access and asynchronous copy/computation overlap.
- **Launch/code organization:** Major improvements came from a “**single compilation unit**” and “**loop fusion**” with “**scalarizing some local arrays**.”
- **Precision/validation:** **Single precision**, GNU math routines and `fmad=false`; the paper reports “**bit-exact outputs**” for its tested comparison.
- **Hardware:** One **K40**, compared with one **Xeon E5-2603 core**; CPU reference time **113,754 ms**. The optimized configuration used **128 threads/block, 63 registers/thread**.
- **Speedup:** The authors’ [2015 presentation](https://www.ssec.wisc.edu/meetings/cspp/2015/Agenda%20PDF/Wednesday/Huang_DB_RealTimeApps.pdf) supplies the legible **123× including transfers / 127× excluding transfers** figures.
- **Exact thread mapping and managed-memory use:** NR from the accessible text.
- **Lesson:** Their optimization changed compilation boundaries, loop structure and intermediate storage—not merely offload directives.

**Shortwave.** Source: [Mielikainen et al., RRTMG SW abstract](https://www.researchgate.net/publication/279156243_GPU_Compute_Unified_Device_Architecture_CUDA-based_Parallelization_of_the_RRTMG_Shortwave_Rapid_Radiative_Transfer_Model).

- CUDA implementation; **K40 versus a single-threaded Xeon E5-2603 Fortran baseline**.
- The author presentation gives **202× including transfers / 207× excluding transfers**.
- The source explicitly says “**No full-text available**.” Thread mapping, memory allocation, fusion, precision and detailed validation remain **NR**.
- **Lesson:** This headline provides no verified evidence that the same mapping would perform well against your 256-rank reference.

**12. AER/NCAR RRTMGPU, 2014: spectral parallelism is the important difference**

Sources: [DOE poster](https://eesm.science.energy.gov/sites/default/files/presentations/Iacono_RRTMGPU_WRF_DOE_2014_Poster.pdf) and [full AMS manuscript](https://ams.confex.com/ams/14CLOUD14ATRAD/webprogram/Manuscript/Paper250104/Iacono_RRTMGPU_WRF_AMS_CAR_2014.pdf). Both were read; the AMS PDF was retrieved directly into memory.

- **Scope/model:** RRTMG LW/SW in **WRF 3.5.1**, using **CUDA Fortran and OpenACC**, PGI **13.9**, CUDA **5**.
- **Parallelism:** The poster explicitly states “**g-points can be run in parallel**.” The manuscript also discusses “**horizontal grid cells, vertical layers**.” This exposes more parallel work than horizontal columns alone.
- **Memory/layout:** Explicit transfers, reordered/coalesced arrays, padding to multiples of **32**, and “**multiple streams**.”
- **Algorithm:** “**Look-up tables were removed**,” replacing selected table accesses with calculations.
- **Precision:** Poster compiler configuration includes **`-r4`**.
- **Validation:** The manuscript reports LW flux differences generally below **0.1 W m⁻²**, with an LW physics-version change involved. This is not a pure bit-reproducibility experiment.

The poster’s integrated test used **4,380 columns, 29 levels**, one **Xeon E5-2670 core at 2.6 GHz**, and one **Tesla M2070-Q**:

| Component | CPU | GPU version | Reported speedup |
|---|---:|---:|---:|
| LW | 119.6 s | 10.3 s | 11.56× |
| SW | 85.2 s | 6.5 s | 13.17× |
| Radiation total | 204.8 s | 16.8 s | 12.18× |
| Whole WRF | 411.4 s | 241.4 s | 1.70× |

The manuscript separately reports approximately **2× versus 16 CPU cores** for offline radiation; that is a different benchmark.

- **Lesson:** For your LW bottleneck, this is the clearest primary-source precedent for parallelizing spectral work, changing layout and removing lookup costs rather than relying solely on one thread per column.

**13. CAS-ESM/IAP RRTMG LW, 2020: three-dimensional decomposition**

Source: [full publisher PDF, accessible mirror](https://pdfs.semanticscholar.org/2c73/1ee34dcabb72f2b2bd63b601c9c1bac0dea8.pdf). The [MDPI landing page](https://www.mdpi.com/2076-3417/10/2/649) could not be opened successfully.

- **Scope/model:** CUDA Fortran RRTMG LW for IAP AGCM/CAS-ESM, rather than a demonstrated WRF integration.
- **Mapping/layout:** Progressed from columns to column/layer/spectral decomposition; **140 g-points**, horizontal columns in the first array dimension.
- **Memory/launch:** Explicit transfers; K40 processing limited to **2,048 columns per batch**. The implementation retained **five `inatm` kernels** and **eleven `rtrnmc` kernels**. `taumol` retained a **2-D** implementation because additional decomposition introduced redundant work.
- **Precision, streams and graphs:** NR.
- **Validation:** Compared fluxes and reported “**minor and negligible differences**”; bit identity was not established.
- **Performance:** For **256×128×51**, K40 versus one **E5-2680 v2 core at 2.8 GHz**: **647.12→20.8876 s**, **30.98× excluding transfers**; **80.19 s**, **8.07× including transfers**. A separate K20 comparison against **ten CPU cores** gave **2.35×**.
- **Lesson:** Spectral parallelism helped, but the best decomposition differed by radiation routine. More parallel dimensions were not uniformly beneficial.

**14. SC-W 2024: WRF fast spectral-bin microphysics with OpenMP offload**

Source: [*Optimizing the Weather Research and Forecasting Model with OpenMP Offload and Codee*](https://conferences.computer.org/sc-wpub/pdfs/SC-W2024-6oZmigAQfgJ1GhPL0yE3pS/555400b934/555400b934.pdf).

- **Scope/model:** WRF **4.5.2**, FSBM collision routine `coal_bott_new`; OpenMP target offload, NVHPC **23.9**. Other work remained on host.
- **Memory/layout:** Explicit allocation “**once at the start**”; automatic arrays became external scratch arrays with pointer slices, enabling **`collapse(3)`**. Accesses remained “**strided by b elements**,” with **33 bins**.
- **Kernel improvement:** **335.85→29.11 ms**; occupancy **4.63%→35.67%**.
- **Hardware:** Perlmutter, **A100 40/80 GB**, EPYC **7763 at 2.45 GHz**; GPU nodes had **four GPUs**.
- **Precision/validation:** Mostly single precision with some double precision. After **2,160 steps**, agreement retained **3–6 digits** in state variables and **1–5 digits** in microphysics.

| Whole-run comparison, including I/O | CPU time | GPU-version time | Speedup |
|---|---:|---:|---:|
| 16 CPU ranks versus 16 ranks + 16 GPUs | 1,211.45 s | 581.2 s | 2.08× |
| 256 CPU ranks versus 40 ranks + 8 GPUs | 379.8 s | 397.1 s | 0.956× |

- **Radiation/graphs:** Not part of the demonstrated port.
- **Lesson:** This modern A100 result directly demonstrates why the baseline matters: substantial kernel acceleration did not beat the fully populated 256-rank CPU comparison.

**15. NCAR support status and a separate 2026 academic effort**

**NCAR status.** In [March 2025](https://forum.mmm.ucar.edu/threads/building-and-running-wrf-on-nvidia-gpus-%E2%80%93-recommended-compilers-and-steps.21168/), NCAR staff described GPU versions as “**none that are supported by NCAR**.” In [May 2026](https://forum.mmm.ucar.edu/threads/wrf-gpu-port-fahrenheitresearch.26779/), staff wrote that “**it is not our priority to involve in WRF-GPU implementation**.”

- **Lesson:** Historical NCAR collaboration, CISL-hosted slides and current supported WRF releases should be distinguished. These statements do not erase the earlier development work.

**Uppsala project.** The [NAISS project record](https://supr.naiss.se/public/project/38989/), starting **2026-08-28**, describes OpenACC work on Thompson, RRTMG LW/SW, YSU, revised MM5 and Noah.

- A local **6 GB NVIDIA GPU** test is described as validated, but “**performance gain was minimal**.”
- GH200 evaluation is planned; a numerical speedup against that hardware is not reported.
- Memory ownership, layout, synchronization, precision and validation tolerances: **NR**.
- **Lesson:** This is evidence of ongoing academic work, not an established GH200 performance result.

**16. ArWen/FahrenheitResearch, 2026: relevant synchronization experiment, limited equivalence evidence**

Sources: [repository](https://github.com/FahrenheitResearch/arwen), [performance survey](https://github.com/FahrenheitResearch/arwen/blob/main/PERF-SURVEY.md), [physics documentation](https://github.com/FahrenheitResearch/arwen/blob/v2.7.5/docs/public/PHYSICS.md), [verification documentation](https://github.com/FahrenheitResearch/arwen/blob/v2.7.5/docs/public/VERIFICATION.md).

- **Scope/model:** A Python/CuPy/CUDA WRF-class implementation. Its own documentation says its tests “**do not establish universal equivalence with WRF**.”
- **Memory/layout:** The performance work reuses scratch and persistent driver storage. Managed-memory selection and global AoS/SoA policy are **NR**.
- **Precision:** Verification documentation states “**The model state is FP32**” and “**No end-to-end bit-exactness with WRF**.”
- **Radiation:** It documents a selectable legacy RRTMG path, `ra_rrtmg_variant="rrtmg_legacy"`, alongside an RTE+RRTMGP path. The legacy path reports **maximum ULP 0** against scoped oracle fixtures; this does not establish unrestricted WRF equivalence.

The **2026-07-31** performance survey is particularly relevant to your synchronization measurements:

| Metric | Before | After |
|---|---:|---:|
| Projected wall time | 41.345 ms/step | 37.514 ms/step |
| Kernel launches | 1,281.4/step | 1,203.2/step |
| Scalar D2H / stream synchronizations | 27.6/step | 3.2/step |
| GPU-empty gap | 10.852 ms/step | 7.631 ms/step |

Its test used **RTX 5090**, CuPy **14.0.1**, CUDA runtime **12.9**, **250×200×49**, two warmup and five captured steps, with output disabled. The reported improvement was **9.27%**, against its own previous GPU implementation.

- **Method:** “**Batch YSU output validation**” and “**Batch canonical microphysics validation**,” plus scratch reuse. Scoped equality checks covered **137 fields**.
- **CUDA graphs:** **Deferred**. A candidate could reduce **54 launches to three**, but its measured available gap was only **0.111922 ms/step, 0.287%**.
- **Lesson:** Batch status reductions/readbacks before assuming every synchronization requires a graph solution. These are repository-authored measurements, not independently reproduced results or a CPU-speedup claim.

**17. What upstream WRF actually contains: options 4, 14 and 24**

**Namelist and releases.** The [WRF v4.8.0 namelist documentation](https://raw.githubusercontent.com/wrf-model/WRF/v4.8.0/run/README.namelist) identifies radiation option **24** as:

> “fast rrtmg scheme for GPU and MIC (since 3.7)”

Thus it predates WRF v4.x. The same file and [Registry](https://raw.githubusercontent.com/wrf-model/WRF/v4.8.0/Registry/Registry.EM_COMMON) distinguish **4: RRTMG**, **14: RRTMG-K**, and **24: RRTMG-fast**.

- [WRF v4.0 release notes](https://github.com/wrf-model/WRF/releases/tag/v4.0) introduced the KIAPS option and explicitly say: “**Overall speed of the code isn't changed.**”
- [WRF v4.2 release notes](https://github.com/wrf-model/WRF/releases/tag/v4.2) describe disabling FAST/KIAPS by default because of GNU **6.3–8** issues and list `-DBUILD_RRTMG_FAST=1` and `-DBUILD_RRTMK=1` for reenabling them. This is a historical release instruction, not a verified v4.8 build recipe.
- I found **zero `RRTMGP` matches** in the inspected v4.8.0 namelist and Registry files. That is a scoped source inspection, not a claim about every external WRF fork.

**The actual fast-radiation code is worth inspecting.**

- [v4.8.0 LW-fast source](https://raw.githubusercontent.com/wrf-model/WRF/v4.8.0/phys/module_ra_rrtmg_lwf.F): guarded by `BUILD_RRTMG_FAST`; includes CUDA Fortran constructs, device storage and `cudaMemCpyAsync`. Its local enable line is commented: `!#define _ACCEL`, preceded by “**Uncomment to use GPU, or comment to use CPU**.”
- [v4.8.0 SW-fast source](https://raw.githubusercontent.com/wrf-model/WRF/v4.8.0/phys/module_ra_rrtmg_swf.F): contains explicit `!$acc data copyout` regions, `create`, `copyin`, `deviceptr`, and device updates. GPU arrays put `ncol` first. Memory-based batch choices include **512, 1,024, 2,048 and 4,096 columns**.
- **Precision, modern A100 speedups and validated current build combinations:** NR; I did not compile these paths.
- **Lesson:** Upstream supplies concrete historical examples of explicit memory management and different radiation layouts. The presence of this source does not establish a supported, ready-to-run full-GPU WRF build.

**What most directly answers your five bottlenecks**

- **Synchronization:** AceCAST explicitly targeted launch/synchronization costs; ArWen’s concrete experiment reduced readbacks **27.6→3.2 per step**. Inspect the reasons for synchronization before selecting fusion, batching or graphs.
- **UVM storms:** The strongest historical architectural instruction is “**keep data on GPU for reuse wherever possible**.” None of the inspected sources establishes that current AceCAST relies on your managed-memory policy.
- **LW parallelism:** AER explicitly parallelized **g-points**; CAS-ESM used **140 g-points** in its decomposition. These are stronger precedents for your radiation redesign than the single-core SSEC speedup headlines.
- **Address arithmetic:** SSEC WSM5 eliminated **seven arrays and seven pointers**; this supports investigating scalarization and simpler kernel arguments. A measured Noah-MP AoS→SoA comparison remains unverified.
- **Strong scaling:** Published results report occupancy limits and GPU underutilization; the SC-W A100 experiment achieved only **0.956×** against **256 CPU ranks**. Preserve the full CPU baseline when evaluating changes.

The evidence and source links for these inferences are in the corresponding sections above.

**Source-access audit**

“Yes” means the indicated material opened; qualifications distinguish full text from abstracts or landing pages.

| Source | URL | Opened successfully |
|---|---|---|
| Required WRF workshop talk, 2016 | [PDF](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2016/oral_presentations/4.4.pdf) | Yes—downloaded/read |
| AceCAST homepage | [Documentation](https://acecast-docs.readthedocs.io/en/latest/) | Yes |
| AceCAST Before You Begin | [Page](https://acecast-docs.readthedocs.io/en/latest/BeforeYouBegin.html) | Yes |
| AceCAST installation | [Page](https://acecast-docs.readthedocs.io/en/latest/InstallationGuide.html) | Yes |
| AceCAST running | [Page](https://acecast-docs.readthedocs.io/en/latest/RunningAcecast.html) | Yes |
| AceCAST namelist configuration | [Page](https://acecast-docs.readthedocs.io/en/latest/NamelistConfiguration.html) | Yes |
| AceCAST support-table wrapper | [Page](https://acecast-docs.readthedocs.io/en/latest/NmlSupportTbl.html) | Yes |
| AceCAST live support-table data | [Data](https://nml-support-table-app.herokuapp.com/_dash-layout) | Yes—direct retrieval |
| AceCAST namelist advisor | [Page](https://acecast-docs.readthedocs.io/en/latest/NmlAdvisorApp.html) | Yes |
| AceCAST advanced topics | [Page](https://acecast-docs.readthedocs.io/en/latest/AdvancedTopics.html) | Yes |
| AceCAST releases | [Page](https://acecast-docs.readthedocs.io/en/latest/Releases.html) | Yes |
| AceCAST benchmarks | [Page](https://acecast-docs.readthedocs.io/en/latest/Benchmarks.html) | Yes |
| AceCAST verification | [Page](https://acecast-docs.readthedocs.io/en/latest/Verification.html) | Yes |
| AceCAST FAQ | [Page](https://acecast-docs.readthedocs.io/en/latest/FAQS.html) | Yes |
| AceCAST common issues | [Page](https://acecast-docs.readthedocs.io/en/latest/CommonIssues.html) | Yes |
| AceCAST containers | [Page](https://acecast-docs.readthedocs.io/en/latest/Containers.html) | Yes |
| AceCAST input generation | [Page](https://acecast-docs.readthedocs.io/en/latest/GeneratingInputData.html) | Yes |
| AceCAST licensing | [Page](https://acecast-docs.readthedocs.io/en/latest/License.html) | Yes |
| AceCAST extras | [Page](https://acecast-docs.readthedocs.io/en/latest/Extras.html) | Yes |
| About AceCAST | [PDF](https://acecast-docs.readthedocs.io/en/latest/_static/About_AceCAST.pdf) | Yes |
| Additional AceCAST results | [PDF](https://acecast-docs.readthedocs.io/en/latest/_static/About_AceCAST_Results.pdf) | Yes |
| External AceCAST validation presentation | [PDF](https://acecast-docs.readthedocs.io/en/latest/_static/AceCast_Validation.pdf) | Yes—partial initial access; full retrieval failed |
| TempoQuest architecture presentation | [PDF](https://www.cisl.ucar.edu/sites/default/files/2021-10/Abdi-Acceleration%20of%20WRF%20on%20the%20GPU.pdf) | Yes |
| AceCAST WRF/MPAS 2023 | [PDF](https://acecast-docs.readthedocs.io/en/latest/_static/AceCAST-WRFMPAS2023.pdf) | Yes |
| NVIDIA/Azure benchmark article | [Article](https://developer.nvidia.com/blog/?p=64091) | Yes |
| GTC 2023 AceCAST session | [Session](https://www.nvidia.com/en-us/on-demand/session/gtcspring23-s51589/) | Yes—landing page only |
| NVIDIA/PGI WRF, 2013 | [PDF](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2013/posters/p1.pdf) | Yes |
| NVIDIA ESM update, 2017 | [PDF](https://www.cisl.ucar.edu/sites/default/files/2021-10/NVIDIA_Posey_ESM_Update16SOct17.pdf) | Yes |
| WRFg workshop talk, 2018 | [PDF](https://www2.mmm.ucar.edu/wrf/site_linked_files/workshops/slides/2018/5.1.pdf) | Yes |
| NVIDIA/Argonne WRF, 2019 | [PDF](https://www2.mmm.ucar.edu/wrf/users/workshops/WS2019/oral_presentations/3.3.pdf) | Yes |
| OpenACC GTC 2018 program | [Program](https://www.openacc.org/events/gpu-technology-conference-2018) | Yes—program |
| OpenACC GTC 2020 program | [Program](https://www.openacc.org/events/gpu-technology-conference-2020) | Yes—program; poster not retrieved |
| Michalakes/Vachharajani conference manuscript | [PDF](https://www2.mmm.ucar.edu/wrf/WG2/michalakes_lspp.pdf) | Yes—direct download |
| Michalakes/Vachharajani extended paper | [Author upload](https://www.researchgate.net/publication/224316865_GPU_acceleration_of_numerical_weather_prediction) | Yes—full text |
| NCAR WSM5 optimization update | [Page](https://www2.mmm.ucar.edu/wrf/WG2/GPU/WSM5.htm) | Yes |
| SSEC WSM5 optimization slides | [PDF](https://mailman.ucar.edu/pipermail/wrf-users/attachments/20160225/02afb9aa/attachment-0005.pdf) | Yes |
| SSEC WSM6 publisher page | [ScienceDirect](https://www.sciencedirect.com/science/article/abs/pii/S0098300415001454) | No |
| SSEC WSM6 author upload | [Full text](https://www.researchgate.net/publication/278742600_Parallel_GPU_architecture_framework_for_the_WRF_Single_Moment_6-class_microphysics_scheme) | Yes |
| SSEC YSU paper | [PDF](https://gmd.copernicus.org/articles/8/2977/2015/gmd-8-2977-2015.pdf) | Yes |
| SSEC physics portfolio, 2015 | [PDF](https://www.ssec.wisc.edu/meetings/cspp/2015/Agenda%20PDF/Wednesday/Huang_DB_RealTimeApps.pdf) | Yes—direct download |
| Kessler CUDA paper | [Abstract](https://www.researchgate.net/publication/256938792_Compute_Unified_Device_Architecture_CUDA-based_parallelization_of_WRF_Kessler_cloud_microphysics_scheme) | Yes—abstract; full paper unavailable |
| Price et al. RRTMG LW | [Full text](https://www.researchgate.net/publication/273395467_GPU-Accelerated_Longwave_Radiation_Scheme_of_the_Rapid_Radiative_Transfer_Model_for_General_Circulation_Models_RRTMG) | Yes |
| Mielikainen et al. RRTMG SW | [Abstract](https://www.researchgate.net/publication/279156243_GPU_Compute_Unified_Device_Architecture_CUDA-based_Parallelization_of_the_RRTMG_Shortwave_Rapid_Radiative_Transfer_Model) | Yes—abstract only |
| AER RRTMGPU DOE poster | [PDF](https://eesm.science.energy.gov/sites/default/files/presentations/Iacono_RRTMGPU_WRF_DOE_2014_Poster.pdf) | Yes |
| AER RRTMGPU AMS manuscript | [PDF](https://ams.confex.com/ams/14CLOUD14ATRAD/webprogram/Manuscript/Paper250104/Iacono_RRTMGPU_WRF_AMS_CAR_2014.pdf) | Yes—direct download |
| Earlier PGI/NVIDIA RRTM paper | [Original PDF](http://www.pgroup.com/lit/articles/nvidia_paper_rrtm.pdf) | No |
| Earlier PGI/NVIDIA RRTM mirror | [Mirror](https://pdfs.semanticscholar.org/6844/d70506d1f79ce7a70fa505a4625febd2dec2.pdf) | No |
| CAS-ESM RRTMG LW publisher page | [MDPI](https://www.mdpi.com/2076-3417/10/2/649) | No |
| CAS-ESM RRTMG LW full paper | [PDF mirror](https://pdfs.semanticscholar.org/2c73/1ee34dcabb72f2b2bd63b601c9c1bac0dea8.pdf) | Yes |
| SC-W 2024 FSBM offload | [PDF](https://conferences.computer.org/sc-wpub/pdfs/SC-W2024-6oZmigAQfgJ1GhPL0yE3pS/555400b934/555400b934.pdf) | Yes |
| NCAR GPU support statement, 2025 | [Forum](https://forum.mmm.ucar.edu/threads/building-and-running-wrf-on-nvidia-gpus-%E2%80%93-recommended-compilers-and-steps.21168/) | Yes |
| NCAR GPU discussion, 2026 | [Forum](https://forum.mmm.ucar.edu/threads/wrf-gpu-port-fahrenheitresearch.26779/) | Yes |
| Uppsala GPU project, 2026 | [Project record](https://supr.naiss.se/public/project/38989/) | Yes |
| ArWen repository | [Repository](https://github.com/FahrenheitResearch/arwen) | Yes |
| ArWen performance survey | [Report](https://github.com/FahrenheitResearch/arwen/blob/main/PERF-SURVEY.md) | Yes |
| ArWen physics | [Documentation](https://github.com/FahrenheitResearch/arwen/blob/v2.7.5/docs/public/PHYSICS.md) | Yes |
| ArWen verification | [Documentation](https://github.com/FahrenheitResearch/arwen/blob/v2.7.5/docs/public/VERIFICATION.md) | Yes |
| WRF v4.8.0 namelist | [Source](https://raw.githubusercontent.com/wrf-model/WRF/v4.8.0/run/README.namelist) | Yes |
| WRF v4.8.0 Registry | [Source](https://raw.githubusercontent.com/wrf-model/WRF/v4.8.0/Registry/Registry.EM_COMMON) | Yes |
| WRF v4.8.0 LW-fast | [Source](https://raw.githubusercontent.com/wrf-model/WRF/v4.8.0/phys/module_ra_rrtmg_lwf.F) | Yes |
| WRF v4.8.0 SW-fast | [Source](https://raw.githubusercontent.com/wrf-model/WRF/v4.8.0/phys/module_ra_rrtmg_swf.F) | Yes |
| WRF v4.0 release notes | [Release](https://github.com/wrf-model/WRF/releases/tag/v4.0) | Yes |
| WRF v4.2 release notes | [Release](https://github.com/wrf-model/WRF/releases/tag/v4.2) | Yes |
| WRF v4.3 release notes | [Release](https://github.com/wrf-model/WRF/releases/tag/v4.3) | Yes |
| WRF v4.8.0 release notes | [Release](https://github.com/wrf-model/WRF/releases/tag/v4.8.0) | Yes |