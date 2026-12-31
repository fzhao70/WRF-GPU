<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="project_docs/assets/wrf_gpu_banner_dark.svg">
    <img src="project_docs/assets/wrf_gpu_banner.svg" alt="WRF-GPU: Weather Research and Forecasting model on GPUs using OpenACC" width="860">
  </picture>
</p>

<p align="center">
  <img alt="WRF v4.8.1" src="https://img.shields.io/badge/WRF-v4.8.1-492F24?style=for-the-badge&labelColor=2B1B14">
  <img alt="OpenACC" src="https://img.shields.io/badge/OpenACC-NVHPC%2025.9-FFC425?style=for-the-badge&labelColor=492F24">
  <img alt="GPUs" src="https://img.shields.io/badge/GPU-A100%20%7C%20V100%20%7C%20H100-FFC425?style=for-the-badge&labelColor=492F24">
</p>

<p align="center">
  <a href="README_Run_From_Release.md"><b>Run a case from a release</b></a> ·
  <a href="README_Build_Run.md"><b>Build &amp; run</b></a> ·
  <a href="README_Current_States.md"><b>Current state</b></a> ·
  <a href="README_Performance.md"><b>Performance</b></a> ·
  <a href="README_Choosing_GPUs.md"><b>Choosing GPUs</b></a> ·
  <a href="#quick-start"><b>Quick start</b></a> ·
  <a href="#run-layout"><b>Run layout</b></a> ·
  <a href="#what-is-ported"><b>What is ported</b></a> ·
  <a href="README.GPU.md#noah-mp-and-mmm-physics-sources"><b>Noah-MP and MMM physics</b></a> ·
  <a href="README.GPU.md"><b>Development record</b></a>
</p>

### WRF-ARW Modeling System — OpenACC GPU fork  ###

**First time here?** [README_Run_From_Release.md](README_Run_From_Release.md) goes from getting a release to a
finished demo run on one GPU.

This is WRF v4.8.1 with the dynamical core and the main physics ported to GPUs with OpenACC, including WRF-Solar,
WRF-Hydro, WRF-Fire and WRF-LES ([What is ported](#what-is-ported)); Morrison 2-moment microphysics
(`mp_physics = 10`) and the Community Fire Behavior Model (CFBM, `ifire = 1`) are ported on the integration branch
`phase61_integration` (not installed, not merged into `gpu-porting`). It runs real cases with specified lateral
boundaries at 5, 2.5 and 1 km. One GPU node (4 A100) is 3.4–3.5x faster than one CPU node at 5 km, and two GPU nodes
are 4.49x faster than four CPU nodes in a CONUS 6 km application ([README_Performance.md](README_Performance.md)).
These numbers, and the check that the results differ from CPU WRF only by round-off growth over 7-day runs, come from
the port on WRF v4.8.0 (release `wrf-gpu-v4.8.0.1`). On 4.8.1 the 5 km 7-day ocean and coastal runs differ from CPU
WRF 4.8.1 as little as the 4.8.0 port did from CPU WRF 4.8.0
([record](diagnostics/phase56_wrf481_20261125/README.md)); performance has not been re-measured. The upstream WRF
readme is at the bottom of this file.

| read this | for |
| --- | --- |
| [README_Build_Run.md](README_Build_Run.md) | build and run, short version (H100 and A30 on MedicineBow included); full version with the traps, correctness checks and timing protocol: [README_Build_Run_Full.md](README_Build_Run_Full.md) |
| [README_Run_From_Release.md](README_Run_From_Release.md) | first run from a release: get the source, build, run the demo case on one GPU |
| [README_Performance.md](README_Performance.md) | performance: GPU vs CPU step times and speed-ups, controlled cases and regional applications |
| [README_Choosing_GPUs.md](README_Choosing_GPUs.md) | how many GPUs a grid needs: memory and speed rules, with and without grid nudging |
| [README_Current_States.md](README_Current_States.md) | the production binary today: what is in it, how fast it is, how it was verified, open items |
| [README.GPU.md](README.GPU.md) | the details behind this page: measurements, GPU sizing data, porting rules, Noah-MP options |

#### Quick start  ####

```bash
# build (A100 on Derecho shown; on Casper: export WRF_GPU_ARCH=v100; source run/environment_casper.sh)
export WRF_GPU_ARCH=a100; source run/environment_derecho.sh
./configure                                   # 86 (NVHPC OpenACC GPU, dmpar), nesting 1; GPU target + MPI link flags from the environment
./compile -j 1 em_real > compile.log 2>&1     # then the checks in README_Build_Run.md

# run (in the run directory; 2 Derecho nodes x 4 A100 shown)
export WRF_GPU_ARCH=a100; source run/environment_derecho.sh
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
| `run/environment_medbow.sh` | MedicineBow (UWyo ARCC): H100, L40S, A30, RTX A6000, RTX PRO 6000 Blackwell, T4 (`WRF_GPU_ARCH=h100\|l40\|a30\|a6000\|r6000\|t4`), HPC-X Open MPI under Slurm; launch with `run/gpu_bind_<arch>_medbow.sh`; Slurm jobs in `jobs/medbow/` |
| `run/environment_squaretop.sh` | SquareTop (UWyo ARCC, aarch64) GB10 compute nodes (`WRF_GPU_ARCH=gb10`) or the GH200 login node (`WRF_GPU_ARCH=gh200`), HPC-X Open MPI 5; launch with `run/gpu_bind_{gb10,gh200}_squaretop.sh`; scripts in `jobs/squaretop/` |

What each script sets, how the binders place ranks and I/O servers, and where they were tested:
[README.GPU.md](README.GPU.md#run-scripts-in-detail).

#### Run layout  ####

One MPI rank per GPU on cores 0–3, one quilt (output) rank per node on core 4. Rank 0 reads the input and scatters
it with MPI, and the quilt ranks write history with PnetCDF. Halos go GPU to GPU over NVLink and Slingshot, and the
model state moves between host and GPU only by managed-memory page migration. The legend gives transfer rates
measured on Derecho. The other schematics of the port (solver, loops, memory, RRTMG, Noah-MP, asynchrony,
verification) are in [README.GPU.md](README.GPU.md#schematics-of-the-port).

<p align="center"><img src="project_docs/assets/schematics/system_topology.png" alt="System topology: disk, host memory, CPU cores, GPUs and kernel execution on two Derecho GPU nodes" width="860"></p>

#### What is ported  ####

| section | component | namelist option |
| --- | --- | --- |
| **Dynamics** | EM dycore, periodic, specified and open lateral boundaries, 2-D Smagorinsky, horizontal diffusion, `advect_scalar_pd` | `periodic_x`/`periodic_y`, `specified = .true.` or `open_xs`/`open_xe`/`open_ys`/`open_ye`; `km_opt = 4` (`diff_opt = 1` or `2`); `moist_adv_opt = 1`, `scalar_adv_opt = 1` |
|  | Asynchronous dycore and halo unpack | none (always on) |
| **WRF-LES** | 1.5-order TKE and **3-D Smagorinsky**, **NBA subfilter stresses** | `diff_opt = 2`, `km_opt = 2` or `3`; `sfs_opt = 1`, `2` |
| **Microphysics** | Kessler, WSM5, WSM6, WSM7 | `mp_physics = 1`, `4`, `6`, `24` |
|  | **Thompson**, aerosol-aware Thompson | `mp_physics = 8`, `28` (not `38`; `do_radar_ref = 1` steps stay on the CPU) |
|  | **Morrison 2-moment** | `mp_physics = 10` (not `40`; `do_radar_ref = 1` history steps stay on the CPU); branch `phase61_integration` only (not in production or a release) |
|  | **HAILCAST** | `hailcast_opt = 1` |
| **Radiation** | RRTMG longwave + shortwave, full chain | `ra_lw_physics = 4`, `ra_sw_physics = 4` |
| **WRF-Solar** | FARMS, SW interpolation, solar diagnostics, Tegen / Ruiz-Arias / Thompson aerosol, Thompson cloud fraction | `swint_opt = 1`, `2` (+ `couple_farms`); `solar_diagnostics = 1`; `aer_opt = 1`, `2`, `3`; `icloud = 3` |
| **Cumulus** | **Kain-Fritsch Eta, Betts-Miller-Janjic** | `cu_physics = 1`, `2` |
|  | **Tiedtke** | `cu_physics = 6` |
|  | **Deng shallow cumulus** | `shcu_physics = 5` (with MYJ or MYNN) |
|  | **New Tiedtke** | `cu_physics = 16` |
| **Boundary layer** | **YSU PBL** | `bl_pbl_physics = 1` |
|  | **MYJ PBL** | `bl_pbl_physics = 2` |
|  | **MYNN PBL** | `bl_pbl_physics = 5` (incl. `bl_mynn_edmf = 0`, `bl_mynn_tkeadvect`) |
| **Surface layer** | Revised MM5 surface layer, **MYJ surface layer**, `sst_skin`, `sst_update`, surface driver | `sf_sfclay_physics = 1`, `2`; `sst_skin = 1`; `sst_update = 1` |
| **Land surface** | Slab and Noah LSM | `sf_surface_physics = 1`, `2` (land-ice / irrigation columns run on the CPU) |
|  | **Noah-MP LSM**, incl. urban, glacier and sea-ice columns | `sf_surface_physics = 4` |
| **WRF-Hydro** | Coupled WRF/WRF-Hydro: coupling and disaggregation, subsurface and overland routing, gridded and reach channel routing with level-pool lakes, groundwater buckets, hydro init, Noah-MP and Noah LSM hydro exchange | `WRF_HYDRO=1` build; `rt_option = 1`; `channel_option = 1`, `2`, `3` (not ported: `rt_option = 2`, reservoirs, `GWBASESWCRT = 3`, hydro file I/O) |
| **WRF-Fire** | Level set, ignition, fuel, heat and smoke release (incl. Truncated Gaussian), fuel moisture model, firebrand spotting | `ifire = 2` (all `fire_upwinding` values, `fire_upwind_split = 0`, `1`; `fire_sfc_flx = 0`, `1`; `fire_smk_scheme = 0`, `1`; `fmoist_run`; `fs_firebrand_gen_lim > 0`); `ifire = 1`: next row |
|  | **CFBM** (Community Fire Behavior Model): atmosphere-fire interpolation, level set, ignition, fuel, heat and smoke release, fuel moisture model, fire-atmosphere feedback | `ifire = 1` with `namelist.cfbm`, `WRF_CFBM=1` build; branch `phase61_integration` only (not in production or a release); perimeter ignition not supported when coupled ([README.GPU.md](README.GPU.md), Phase 60) |
| **Lake** | **CLM lake model** | `sf_lake_physics = 1` |
| **Nudging (FDDA)** | **Spectral nudging** | `grid_fdda = 2` |
|  | **Analysis (grid) nudging** | `grid_fdda = 1` (not surface nudging `grid_sfdda >= 1`) |
| **Nesting** | **Static one-way and two-way nests**: forcing interpolation, couple/uncouple, feedback and smoothing on the GPU; per-value pack/unpack stays on the CPU | `max_dom > 1`, `feedback = 0`, `1`, `smooth_option = 0`, `1`, `2` (same `e_vert` on every domain; moving nests, vertical refinement and `ndown` not ported) |

Source files of each component: [README.GPU.md](README.GPU.md#where-the-ported-code-lives). Noah-MP and the MMM
physics are in the tree (`phys/noahmp`, `phys/physics_mmm`) with their GPU versions, so there is no patch step:
[README.GPU.md](README.GPU.md#noah-mp-and-mmm-physics-sources).

WRF-Hydro runs as a separate executable, `wrf_hydro.exe`, from a `WRF_HYDRO=1` build.

**Input file format for long runs.** Write `wrfbdy_d01` and the `wrflowinp_d0*` files in classic or 64-bit-offset
netCDF, not netCDF-4 (for example `nccopy -k 64-bit-offset in out`). Rank 0 reads them serially every boundary
interval, and with netCDF-4 (HDF5) files each read leaves about 0.1 GB of host heap on rank 0 (about 0.4 GB per day
with 6-hourly boundaries). The data and the model output are the same in either format. This is in the serial input
path, not in the GPU port, so it applies to single-domain and nested runs alike
([README.GPU.md](README.GPU.md#phase-62-nesting-on-the-gpu-2026-12-18-to-12-30)).

Options not in this table are not ported or validated in this fork (for example RRTM `ra_lw_physics = 1`, other cumulus
and PBL schemes, and observation nudging `obs_nudge_opt = 1`); they run their CPU code
under managed memory.

---

#### License  ####

WRF-GPU is licensed under the [GNU General Public License, version 3](LICENSE-GPL-3.0.txt) (`GPL-3.0-only`). Copyright © 2026 University of Wyoming and UCAR, who jointly own the GPU port. Upstream WRF stays under its public-domain notice ([LICENSE.txt](LICENSE.txt)); Noah-MP, the MMM physics, WRF-Fire, TEMPO and other third-party parts keep their own licenses. Details: [LICENSING.md](LICENSING.md).

### Upstream WRF-ARW Modeling System  ###

We request that all new users of WRF please register. This allows us to better determine how to support and develop the model. Please register using this form:[https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php](https://www2.mmm.ucar.edu/wrf/users/download/wrf-regist.php).

For an overview of the WRF modeling system, along with information regarding downloads, user support, documentation, publications, and additional resources, please see the WRF Model Users' Web Site: [https://www2.mmm.ucar.edu/wrf/users/](https://www2.mmm.ucar.edu/wrf/users/).
 
Information regarding WRF Model citations (including a DOI) can be found here: [https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html](https://www2.mmm.ucar.edu/wrf/users/citing_wrf.html).

The WRF Model is open-source code in the public domain, and its use is unrestricted. The name "WRF", however, is a registered trademark of the University Corporation for Atmospheric Research. The WRF public domain notice and related information may be found here: [https://www2.mmm.ucar.edu/wrf/users/public.html](https://www2.mmm.ucar.edu/wrf/users/public.html).

---

### Acknowledgements  ###

We would like to acknowledge the use of the Derecho system (doi:10.5065/qx9a-pg09) and the Casper system
(https://ncar.pub/casper), supported by the NSF National Center for Atmospheric Research (NCAR) at the NSF
NCAR-Wyoming Supercomputing Center, sponsored by the National Science Foundation and the State of Wyoming.

---

<p align="center">
  <a href="https://www.uwyo.edu/"><img src="project_docs/assets/logos/uwyo_logo.svg" alt="University of Wyoming" height="70"></a>
  &nbsp;&nbsp;&nbsp;&nbsp;
  <a href="https://ral.ucar.edu/"><img src="project_docs/assets/logos/ncar_logo.png" alt="NSF NCAR Research Applications Laboratory" height="70"></a>
</p>
<p align="center">
  <b>University of Wyoming</b> &nbsp;·&nbsp; <b>NSF NCAR Research Applications Laboratory</b>
</p>
