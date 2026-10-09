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
  <a href="#performance-gpu-vs-cpu"><b>Performance</b></a> ·
  <a href="#choosing-gpus-for-a-grid"><b>Choosing GPUs</b></a> ·
  <a href="#quick-start"><b>Quick start</b></a> ·
  <a href="#what-is-ported"><b>What is ported</b></a> ·
  <a href="README.GPU.md"><b>Development record</b></a>
</p>

### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with the dynamical core and the main physics ported to GPUs with OpenACC. It runs real cases
with specified lateral boundaries at 5, 2.5 and 1 km; it was developed on NVIDIA V100s (NCAR Casper) and is
measured on A100s (NCAR Derecho). Against pristine CPU WRF 4.8.0 its results differ only by round-off growth
(checked over 7-day runs). One GPU node (4 A100) is 3.3x faster than one CPU node at 5 km; at 1 km, two GPU
nodes are 1.98x faster than eight CPU nodes. The upstream WRF readme is at the bottom of this file.

| read this | for |
| --- | --- |
| [README_Build_Run.md](README_Build_Run.md) | environment, build, run, correctness checks — read it before running anything |
| [README_Current_States.md](README_Current_States.md) | the production binary today: what is in it, how fast it is, how it was verified, open items |
| [README.GPU.md](README.GPU.md) | the details behind this page: measurements, GPU sizing data, porting rules, Noah-MP options |

#### Performance: GPU vs CPU  ####

Production binary `0493240f` (2026-10-08; these cases measured on `46b9c755`; `0493240f` gives byte-identical output and is 0.5% faster at 1 km on 8 A100). Mean time per model step, radiation on, 20-minute window. GPU nodes
have 4 A100 40 GB each; the CPU reference is pristine WRF 4.8.0 (ifort) on Derecho CPU nodes (128 cores each).
Two cases on the same grids: all ocean, and a half-land coastal case (Louisiana coast).

| grid | GPUs | compared with | ocean case: GPU step, speed-up | coastal case: GPU step, speed-up |
| --- | --- | --- | --- | --- |
| 5 km, 250 × 250 × 60 | 4 A100 (1 node) | 1 CPU node | 0.0639 s, **3.35x** | 0.0666 s, **3.22x** |
| 2.5 km, 500 × 500 × 60 | 4 A100 (1 node) | 2 CPU nodes | 0.1305 s, **3.32x** | 0.1352 s, **3.24x** |
| 1 km, 1000 × 1000 × 60 | 4 A100 (1 node) | 8 CPU nodes | 0.3649 s, 1.09x | 0.3771 s, 1.09x |
| 1 km, 1000 × 1000 × 60 | 8 A100 (2 nodes) | 8 CPU nodes | 0.2008 s, **1.98x** | 0.2084 s, **1.97x** |

The latest change (phase 23, 2026-10-04: fewer GPU synchronizations, no needless host work, less data copying
in radiation) made every row 5.5–11.7% faster, with byte-identical output. Job IDs, the CPU timings
and the per-phase history: [README.GPU.md](README.GPU.md#performance-of-the-production-binary).

#### Quick start  ####

```bash
# build (A100 on Derecho shown; on Casper: export WRF_GPU_ARCH=v100; source run/environment_casper.sh)
source run/environment_derecho.sh
./configure                                   # 86 (NVHPC OpenACC GPU, dmpar), nesting 1
# Cray MPICH only: link the GPU transport layer
sed -i "s#^LDFLAGS_LOCAL .*#LDFLAGS_LOCAL = -L$WRF_MPI_GTL -lmpi_gtl_cuda -Wl,-rpath,$WRF_MPI_GTL#" configure.wrf
./compile -j 1 em_real > compile.log 2>&1     # then the checks in README_Build_Run.md 3a

# run (in the run directory; 2 Derecho nodes x 4 A100 shown)
source run/environment_derecho.sh
export WRF_NGPU=4                             # GPUs per node used by compute ranks
wrf_quilt_setup 8 4 namelist.input            # 8 compute ranks, 4 per node; adds the I/O servers
wrf_mpiexec $WRF_NRANKS $WRF_RANKS_PER_NODE run/gpu_bind_a100_derecho.sh ./wrf.exe
```

Scripts in `run/`: source the environment file before configuring, compiling and every run, and always launch
`wrf.exe` through a GPU binder (it gives each MPI rank its own GPU).

| file | for |
| --- | --- |
| `run/environment_derecho.sh` | Derecho A100: modules (NVHPC 25.9, CUDA 12.9, Cray MPICH; Open MPI with `WRF_MPI=openmpi`), build switches, run-time settings, `wrf_mpiexec`, `wrf_quilt_setup` |
| `run/environment_casper.sh` | Casper V100 / A100 / L40 / H100 (set `WRF_GPU_ARCH`), Open MPI |
| `run/gpu_bind_a100_derecho.sh` | GPU binder for Derecho A100 |
| `run/gpu_bind_{v100,a100,l40,h100}_casper.sh` | GPU binders for Casper, one per GPU type |

What each script sets, how the binders place ranks and I/O servers, and where they were tested:
[README.GPU.md](README.GPU.md#run-scripts-in-detail).

#### Choosing GPUs for a grid  ####

Count the grid columns (x × y; scale by levels / 60 for a grid that is not 60 levels) and pick the GPU count from
this table. A100 numbers are measured; V100 and H100 are *estimates*.

| grid | columns | A100 40 GB: fits on / recommended | V100 32 GB *estimate* | H100 80 GB *estimate* |
| --- | ---: | --- | --- | --- |
| 5 km, 250 × 250 × 60 | 62,000 | 1 / 2–4 | 1 / 4 | 1 / 1–2 |
| 2.5 km, 500 × 500 × 60 | 249,000 | 1 / 4 | 2 / 4 | 1 / 2 |
| 1 km, 1000 × 1000 × 60 | 998,000 | 4 / 8 (2 nodes) | 8 / 8–16 | 2 / 4 (1 node) |
| 1500 × 1200 × 50 | 1,500,000 | 6 / 8 (2 nodes) | 12 / 16 | 3 / 4 (1 node) |

Rules of thumb:
* **Memory:** about 16 GB + 0.075 GB per 1,000 columns per GPU, so at most ~250,000 columns on a 40 GB A100.
  Beyond that the run does not fail; it pages to host memory and becomes many times slower.
* **Speed:** 60,000–250,000 columns per A100 is the efficient range. With fewer than ~30,000 per GPU, adding
  GPUs helps little.

Measured memory and step times per GPU count, and the reasoning behind the V100/H100 estimates:
[README.GPU.md](README.GPU.md#gpu-sizing-measurements).

#### What is ported  ####

| component | namelist option | where the code lives |
| --- | --- | --- |
| EM dycore, periodic and specified lateral boundaries, 2-D Smagorinsky, `advect_scalar_pd` | `periodic_x`/`periodic_y` or `specified = .true.`; `km_opt = 4` (`diff_opt = 1` or `2`); `moist_adv_opt = 1`, `scalar_adv_opt = 1` | `dyn_em/`, `share/` |
| Asynchronous dycore and halo unpack | none (always on) | `dyn_em/`, `share/`, `external/RSL_LITE/`, `main/module_wrf_top.F` |
| Microphysics: Kessler, WSM5, WSM6, WSM7 | `mp_physics = 1`, `4`, `6`, `24` | `phys/`; the WSM6 files in `phys/physics_mmm` as patches: `patches/physics_mmm_wsm6_effectRad_openacc.patch`, `patches/phase23_sync_reduction/*_physics_mmm.patch` |
| **Microphysics: Thompson** | `mp_physics = 8` (`do_radar_ref = 1` history steps and `mp_physics = 28`, `38` stay on the CPU path) | `phys/module_mp_thompson.F` |
| RRTMG longwave + shortwave, full chain | `ra_lw_physics = 4`, `ra_sw_physics = 4` | `phys/` |
| **Cumulus: Kain-Fritsch Eta, Betts-Miller-Janjic** | `cu_physics = 1`, `2` (since phase 27 KF-Eta also runs the RQVFTEN decoupling on the GPU and the RK-stage batch `t2_batch`: 5 km -8.0%) | `phys/module_cu_kfeta.F`, `phys/module_cu_bmj.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F` |
| **Cumulus: Tiedtke** | `cu_physics = 6` | `phys/module_cu_tiedtke.F`, `phys/module_cumulus_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F` |
| **Cumulus: New Tiedtke** | `cu_physics = 16` | `phys/module_cu_ntiedtke.F`, `phys/module_cumulus_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F`; the scheme file `phys/physics_mmm/cu_ntiedtke.F90` as a patch: `patches/phase28_ntiedtke/cu_ntiedtke_physics_mmm.patch` |
| Revised MM5 surface layer, `sst_skin`, `sst_update`, surface driver | `sf_sfclay_physics = 1`; `sst_skin = 1`; `sst_update = 1` | `phys/` |
| Slab and Noah LSM | `sf_surface_physics = 1`, `2` | `phys/` |
| **Noah-MP LSM** | `sf_surface_physics = 4` (urban, glacier and, since phase 31, tiles with sea-ice columns on the GPU) | submodule `phys/noahmp`, carried as `patches/noahmp_gpu_port/` (stages 01–12); `sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt` must pass |
| **CLM lake model** | `sf_lake_physics = 1` (needs `wrfinput` made by real.exe with `sf_lake_physics = 1` when `use_lakedepth = 1`) | `phys/module_sf_lake.F` |
| **YSU PBL** | `bl_pbl_physics = 1` | wrapper in `phys/`; the column routine in submodule `phys/physics_mmm`, carried as `patches/ysu_gpu_workspace/`, `patches/ysu_pool_slot_first/`, `patches/ysu_staged_phase19/` |

Options not in this table are not ported or validated in this fork (for example RRTM `ra_lw_physics = 1`, other cumulus
and PBL schemes); they run their CPU code under managed memory. Before phase 24, KF-Eta and BMJ on that path made the
5 km step about 7x slower (0.46 vs 0.065 s); before phase 26, Thompson made it about 13x slower (0.81 vs 0.063 s with WSM6); before phase 27, Tiedtke made it
about 3.4x slower (0.216 vs 0.063 s); before phase 28, New Tiedtke made it about 5.3x slower (0.335 vs 0.063 s). Before phase 30, the CLM lake model added 32% to the 5 km coastal step (0.0866 vs 0.0657 s); before phase 31, one
sea-ice column sent that rank's whole Noah-MP tile to the CPU (WUS 9 km, 4 A100: 2.24 vs 0.45 s per step).

**Submodules:** `phys/noahmp` and `phys/physics_mmm` are git submodules, so changes inside them are not stored
in this repository and are lost on a submodule update. Apply and check the patches in `patches/` before every build.

---

### Upstream WRF-ARW Modeling System  ###

We request that all new users of WRF please register. This allows us to better determine how to support and develop the model. Please register using this form:[https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php](https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php).

For an overview of the WRF modeling system, along with information regarding downloads, user support, documentation, publications, and additional resources, please see the WRF Model Users' Web Site: [https://www2.mmm.ucar.edu/wrf/users/](https://www2.mmm.ucar.edu/wrf/users/).
 
Information regarding WRF Model citations (including a DOI) can be found here: [https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html](https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html).

The WRF Model is open-source code in the public domain, and its use is unrestricted. The name "WRF", however, is a registered trademark of the University Corporation for Atmospheric Research. The WRF public domain notice and related information may be found here: [https://www2.mmm.ucar.edu/wrf/users/public.html](https://www2.mmm.ucar.edu/wrf/users/public.html).

