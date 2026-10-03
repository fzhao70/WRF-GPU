<p align="center">
  <img src="project_docs/assets/wrf_gpu_banner.svg" alt="WRF-GPU: Weather Research and Forecasting model on GPUs using OpenACC" width="860">
</p>

<p align="center">
  <img alt="WRF v4.8.0" src="https://img.shields.io/badge/WRF-v4.8.0-492F24?style=for-the-badge&labelColor=2B1B14">
  <img alt="OpenACC" src="https://img.shields.io/badge/OpenACC-NVHPC%2025.9-FFC425?style=for-the-badge&labelColor=492F24">
  <img alt="GPUs" src="https://img.shields.io/badge/GPU-A100%20%7C%20V100%20%7C%20H100-FFC425?style=for-the-badge&labelColor=492F24">
</p>

<p align="center">
  <a href="README_Build_Run.md"><b>Build &amp; run</b></a> ·
  <a href="README_Current_States.md"><b>Current state</b></a> ·
  <a href="#performance-gpu-vs-cpu-2026-10-01-cray-mpich--advf2"><b>Performance</b></a> ·
  <a href="#choosing-gpus-for-a-grid"><b>Choosing GPUs</b></a> ·
  <a href="#what-is-ported"><b>What is ported</b></a> ·
  <a href="README.GPU.md"><b>Development record</b></a>
</p>

### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with an OpenACC GPU port. It was developed on NVIDIA V100s (NCAR Casper) and is
now measured on NVIDIA A100s (NCAR Derecho). The driving case since phase 13 is a **real case with
specified lateral boundaries** at 5, 2.5 and 1 km. The upstream WRF readme is preserved at the bottom
of this file.

| document | contents |
| --- | --- |
| [README_Build_Run.md](README_Build_Run.md) | environment, configure, build, run, correctness gates, measuring performance — read it before running anything |
| [README_Current_States.md](README_Current_States.md) | the production binary, its performance and verification, open items |
| [README.GPU.md](README.GPU.md) | development record: every phase, acceptance rule, Noah-MP option details, upstream defects fixed, records by phase |

#### Performance: GPU vs CPU (2026-10-02, phase 21 kernel fusion + radiation)  ####

Production binary `b526870f` (Cray MPICH 8.1.32, Noah-MP stages 01-09, ADVF2 advection, 64-bit quilt output, phase 21
dynamics kernel fusion, RAD4 SW solver inputs, LW chunk 4096; timings from the byte-identical tested build faa3ab67), 4 x A100 40 GB
per node, radiation on (`radt=5`), adaptive dt, whole-step mean. CPU: Derecho CPU nodes (128 cores,
128 MPI ranks each), pristine WRF built with ifort, same case, same dt and same window.

| case | GPU | GPU mean step | CPU | CPU mean step | GPU vs CPU |
| --- | --- | ---: | --- | ---: | --- |
| 5 km, 250x250x60 | 4 A100 (1 node) | **0.07259 s** | 1 node | 0.2143 s | **2.95x faster** |
| 2.5 km, 500x500x60 | 4 A100 (1 node) | **0.14231 s** | 2 nodes | 0.43278 s | **3.04x faster** |
| 1 km, 1000x1000x60 | 4 A100 (1 node) | **0.38686 s** | 8 nodes | 0.39676 s | 1.03x faster |
| 1 km, 1000x1000x60 | 8 A100 (2 nodes) | **0.21849 s** | 8 nodes | 0.39676 s | **1.82x faster** |

All rows: jobs 7689046 (1 node) and 7689047 (2 nodes), 20-min windows, two or three passes each; the same jobs
measured the previous production 42fe1a2e at 0.07359 / 0.14914 / 0.40907 / 0.22914 s.

Measurement details and the history by phase: [README.GPU.md](README.GPU.md#performance-by-phase-4-x-a100-per-node-whole-step-mean).

#### Choosing GPUs for a grid  ####

**Measured on A100 40 GB** (Derecho, 4 per node), 60 levels, radiation on, whole-step mean. Memory is
the peak `nvidia-smi memory.used` per GPU. 1–2 GPU rows are the phase-19 scaling runs (jobs
7624132/7624133); 4–8 GPU rows are the current production `b526870f` (2026-10-02): step times from the A/B jobs
7689046/7689047, peak memory (largest GPU of the node, MiB/1000) from jobs 7690976/7690977. Rows marked *estimate*
were not run.

| grid (x × y × 60) | columns | GPUs | columns per GPU | peak memory per GPU | mean step | note |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| 5 km, 250 × 250 | 62,000 | 1 | 62,000 | 21.6 GB | 0.224 s | fits easily |
| | | 2 | 31,000 | 19.5 GB | 0.134 s | |
| | | 4 | 15,500 | 17.7 GB | 0.0726 s | fastest, but only ~75% efficient: too few columns per GPU |
| 2.5 km, 500 × 500 | 249,000 | 1 | 249,000 | 34.5 GB | 0.816 s | fits, near the 40 GB limit |
| | | 2 | 124,500 | 35.0 GB | 0.342 s | |
| | | 4 | 62,250 | 22.1 GB | 0.142 s | recommended |
| 1 km, 1000 × 1000 | 998,000 | 4 | 249,500 | 32.7 GB | 0.387 s | fits (1 node) |
| | | 8 (2 nodes) | 124,750 | 27.2 GB | 0.218 s | recommended; 1.77x from 4 GPUs |
| | | 1 or 2 | 998,000 / 499,000 | > 40 GB *estimate* | – | does not fit a 40 GB A100 |

**Recommendation by GPU type** (A100 from the table above; V100 and H100 are *estimates*, not run on
this case):

| grid | columns (60-level equivalent) | A100 40 GB: fits on / recommended | V100 32 GB *estimate*: fits on / recommended | H100 80 GB *estimate*: fits on / recommended |
| --- | ---: | --- | --- | --- |
| 5 km, 250 × 250 × 60 | 62,000 | 1 / 2–4 | 1 / 4 | 1 / 1–2 |
| 2.5 km, 500 × 500 × 60 | 249,000 | 1 / 4 | 2 / 4 | 1 / 2 |
| 1 km, 1000 × 1000 × 60 | 998,000 | 4 / 8 (2 nodes) | 8 / 8–16 | 2 / 4 (1 node) |
| 1500 × 1200 × 50 | 1,500,000 | 6 / 8 (2 nodes, ~29–30 GB per GPU) | 12 / 16 | 3 / 4 (1 node) |

How to read it:
* **Memory.** Measured on A100, peak memory per GPU is about **16 GB + 0.075 GB per 1,000 columns**
  (60 levels; 15,500 columns -> 17.1 GB, 249,000 -> 32–34.5 GB). Keeping below ~85% of the card gives a
  limit of about **250,000 columns per 40 GB A100** (measured), **~150,000 per 32 GB V100** and
  **~650,000 per 80 GB A100/H100** (*estimates*). Scale the column count by `levels / 60` for other
  vertical grids. Beyond the limit the managed-memory build does not fail cleanly: it pages to host
  memory and runs many times slower — check the `nvidia-smi` peak in the job log first.
* `memory.used` is an **upper bound**: the NVHPC runtime pool keeps freed memory
  (`NVCOMPILER_ACC_POOL_THRESHOLD=100`), so it grows toward the available memory (2.5 km reads ~35 GB on
  1 and on 2 GPUs). A small grid still uses ~16 GB (CUDA context, lookup tables, pool).
* **Speed on A100:** aim for roughly **60,000–250,000 columns per GPU**. Below ~30,000 per GPU, extra
  GPUs add little (5 km: 1 -> 4 GPUs is about 3.0x). Across 2 nodes, 1 km scales 1.79x from 4 to 8 GPUs with
  Cray MPICH (halos over Slingshot); with Open MPI it was 1.51x because its halos between nodes go over TCP
  ([README_Build_Run.md §1](README_Build_Run.md#1-environment)).
* **V100 (*estimate*):** about 1.7–1.8x slower per GPU than A100 (HBM2 900 vs 1,555 GB/s; an earlier
  LES comparison put 10 V100 at 5–6 A100). Aim for ~40,000–150,000 columns per GPU; one 8-way Casper
  V100 node (8 x 32 GB) holds the 1 km grid at ~125,000 columns per GPU. Build with `-gpu=cc70` and
  CUDA 12.9 (CUDA 13 dropped Volta; [README_Build_Run.md](README_Build_Run.md)).
* **H100 (*estimate*):** about 1.5–2x faster per GPU than A100 (HBM3 ~3.35 TB/s on SXM; less on PCIe),
  but the fixed per-step cost (~42 ms of launches and syncs at 5 km) does not shrink, so an H100 needs
  more columns per GPU to pay: aim for ~150,000–650,000. Needs a `cc90` build, and
  `NVCOMPILER_ACC_POOL_THRESHOLD` must be re-measured (it is a share of device memory).
* All three measured domains are open water; land costs more time (Noah-MP: +37 ms per step for
  62,000 land columns on 4 A100), and its memory cost was not measured.

#### What is ported  ####

| Component | Where the code lives |
| --- | --- |
| EM dycore, periodic and specified lateral boundaries, 2-D Smagorinsky, `advect_scalar_pd` | tracked in `dyn_em/`, `share/` |
| Asynchronous dycore and halo unpack (queue 1; the sync queue is merged into it) | tracked in `dyn_em/`, `share/`, `external/RSL_LITE/`, `main/module_wrf_top.F` |
| Microphysics: Kessler, WSM5, WSM6, WSM7 | tracked, except the WSM6 effectRad change: `patches/physics_mmm_wsm6_effectRad_openacc.patch` |
| RRTMG longwave + shortwave, full chain | tracked in `phys/` |
| Revised MM5 surface layer, `sst_skin`, `sst_update`, surface driver | tracked in `phys/` |
| Slab and Noah LSM | tracked in `phys/` |
| **Noah-MP LSM** | **submodule `phys/noahmp`**: carried as `patches/noahmp_gpu_port/` (port + stages 01–09, all in production `b526870f`); `sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt` must pass |
| **YSU PBL** | wrapper and scratch pool tracked in `phys/`; the column routine is in **submodule `phys/physics_mmm`**, carried as `patches/ysu_gpu_workspace/`, `patches/ysu_pool_slot_first/` and `patches/ysu_staged_phase19/` |

`phys/noahmp` and `phys/physics_mmm` are **git submodules**: edits inside them are invisible to
this repository and are lost on a submodule init/update. Always apply and check the carriers in
`patches/` before building, and after any refresh of a build tree.

---

### Upstream WRF-ARW Modeling System  ###

We request that all new users of WRF please register. This allows us to better determine how to support and develop the model. Please register using this form:[https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php](https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php).

For an overview of the WRF modeling system, along with information regarding downloads, user support, documentation, publications, and additional resources, please see the WRF Model Users' Web Site: [https://www2.mmm.ucar.edu/wrf/users/](https://www2.mmm.ucar.edu/wrf/users/).
 
Information regarding WRF Model citations (including a DOI) can be found here: [https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html](https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html).

The WRF Model is open-source code in the public domain, and its use is unrestricted. The name "WRF", however, is a registered trademark of the University Corporation for Atmospheric Research. The WRF public domain notice and related information may be found here: [https://www2.mmm.ucar.edu/wrf/users/public.html](https://www2.mmm.ucar.edu/wrf/users/public.html).

