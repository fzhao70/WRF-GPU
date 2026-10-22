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
  <a href="#run-layout"><b>Run layout</b></a> ·
  <a href="#what-is-ported"><b>What is ported</b></a> ·
  <a href="#the-patches-directory"><b>Patches</b></a> ·
  <a href="README.GPU.md"><b>Development record</b></a>
</p>

### WRF-ARW Modeling System — OpenACC GPU fork  ###

This is WRF v4.8.0 with the dynamical core and the main physics ported to GPUs with OpenACC. It runs real cases
with specified lateral boundaries at 5, 2.5 and 1 km. The WRF application systems are on the GPU as well:
**WRF-Solar** (FARMS, solar diagnostics, the aerosol options, Deng shallow cumulus, Thompson aerosol-aware),
**WRF-Hydro** (coupled terrain, channel and lake routing in a `WRF_HYDRO` build), **WRF-Fire** (SFIRE level set,
fuel moisture, firebrand spotting) and **WRF-LES** (periodic ideal LES with NBA subfilter stresses and 3-D
Smagorinsky); see [What is ported](#what-is-ported). It is built and developed on the NCAR supercomputing systems
(Derecho and Casper) at the NSF NCAR-Wyoming Supercomputing Center. Against pristine CPU WRF 4.8.0 its results differ
only by round-off growth (checked over 7-day runs). One GPU node (4 A100) is 3.4–3.5x faster than one CPU node at 5 km; at 1 km, two GPU
nodes are 2.04x faster than eight CPU nodes. In a regional application (CONUS 6 km, moist, Thompson microphysics),
two GPU nodes are 4.49x faster than four CPU nodes. The upstream WRF readme is at the bottom of this file.

| read this | for |
| --- | --- |
| [README_Build_Run.md](README_Build_Run.md) | build and run, short version (H100 and A30 on MedicineBow included); full version with the traps, correctness checks and timing protocol: [README_Build_Run_Full.md](README_Build_Run_Full.md) |
| [README_Current_States.md](README_Current_States.md) | the production binary today: what is in it, how fast it is, how it was verified, open items |
| [README.GPU.md](README.GPU.md) | the details behind this page: measurements, GPU sizing data, porting rules, Noah-MP options |

#### Performance: GPU vs CPU  ####

Mean time per model step, radiation on, 20-minute window. A100 rows: GPU nodes
have 4 A100 40 GB each (Derecho); the CPU reference is pristine WRF 4.8.0 (ifort) on Derecho CPU nodes (128 cores each).
Two cases on the same grids: all ocean, and a half-land coastal case (Louisiana coast).

| grid | GPUs | compared with | ocean case: GPU step, speed-up | coastal case: GPU step, speed-up |
| --- | --- | --- | --- | --- |
| 5 km, 250 × 250 × 60 | 4 A100 (1 node) | 1 CPU node | 0.0613 s, **3.49x** | 0.0639 s, **3.36x** |
| 2.5 km, 500 × 500 × 60 | 4 A100 (1 node) | 2 CPU nodes | 0.1250 s, **3.46x** | 0.1293 s, **3.39x** |
| 1 km, 1000 × 1000 × 60 | 4 A100 (1 node) | 8 CPU nodes | 0.3563 s, 1.11x | 0.3694 s, 1.11x |
| 1 km, 1000 × 1000 × 60 | 8 A100 (2 nodes) | 8 CPU nodes | 0.1941 s, **2.04x** | 0.2016 s, **2.04x** |
| 2.5 km, 500 × 500 × 60 | 1 H100 80 GB (MedicineBow) | not measured | 0.2513 s | not run |
| 1 km, 1000 × 1000 × 60 | 4 H100 80 GB (1 node, MedicineBow) | not measured | 0.2671 s | 0.2761 s |
| 1 km, 1000 × 1000 × 60 | 16 A30 24 GB (2 nodes, MedicineBow) | not measured | 0.2462 s | 0.2576 s |

The H100 and A30 rows were measured on MedicineBow (UWyo ARCC) with idealized input and a fixed time step, not the
A100 setup, and have no CPU reference, so do not read the differences between GPU types as pure hardware differences.
Measurement setup, job IDs, CPU timings and the history of these numbers:
[README.GPU.md](README.GPU.md#measurement-setup-and-history-of-the-readme-numbers).

Regional applications: total of the WRF main-loop timers (history output and boundary reads included) over the
common simulated period; per node = speed-up x CPU nodes / GPU nodes. The CPU reference is pristine WRF 4.8.0 (ifort).

| case | period | GPU | compared with | GPU time | speed-up | per node | GPU binary |
| --- | --- | --- | --- | --- | --- | --- | --- |
| WUS 45 km, 300 × 240 × 60 | 30 days | 2 A100 | 1 CPU node | 2606 s | 1.88x | 3.8 | `c42f4a4e` |
| WUS 45 km with spectral nudging | 30 days | 2 A100 | 1 CPU node | 3520 s | 1.95x | 3.9 | `c42f4a4e` |
| WUS 9 km, 651 × 701 × 60 | 7 days | 4 A100 | 1 CPU node | 3076 s | 6.14x | 6.1 | `c42f4a4e` |
| CONUS 6 km, 1130 × 800 × 51 | 7 days | 8 A100 | 4 CPU nodes | 5298 s | **4.49x** | **9.0** | `80e3ce08` |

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
| `run/environment_medbow.sh` | MedicineBow (UWyo ARCC) H100 (`WRF_GPU_ARCH=h100`), HPC-X Open MPI under Slurm; launch with `run/gpu_bind_h100_casper.sh`; Slurm jobs in `jobs/medbow/` |
| `run/environment_squaretop.sh` | SquareTop (UWyo ARCC, aarch64) GB10 compute nodes (`WRF_GPU_ARCH=gb10`) or the GH200 login node (`WRF_GPU_ARCH=gh200`), HPC-X Open MPI 5; launch with `run/gpu_bind_{gb10,gh200}_squaretop.sh`; scripts in `jobs/squaretop/` |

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

**Grid nudging (FDDA) needs more GPU.** With `grid_fdda = 2` each GPU also holds 18 more 3-D fields (10 analysis
fields `u/v/t/ph/q_ndg_old/new`, 5 nudging tendencies, 3 filter work arrays) plus the PBL weights, about
**0.006 GB per 1,000 columns per GPU** (60 levels) on top of the rule above, and every step is **6–7% slower**.
So on a 40 GB A100 the limit drops from about 250,000 to about **230,000 columns per GPU**:

| grid | columns | A100 40 GB without FDDA: fits on / recommended | with `grid_fdda = 2` *estimate* |
| --- | ---: | --- | --- |
| 5 km, 250 × 250 × 60 | 62,000 | 1 / 2–4 | 1 / 2–4 |
| 2.5 km, 500 × 500 × 60 | 249,000 | 1 / 4 | **2** / 4 |
| 1 km, 1000 × 1000 × 60 | 998,000 | 4 / 8 (2 nodes) | **5** / 8 (2 nodes) |
| 1500 × 1200 × 50 | 1,500,000 | 6 / 8 (2 nodes) | 6 / 8 (2 nodes) |

Measured (EC-Earth3 2030 CONUS, 1130 × 800 × 51 at 6 km, 8 A100, 113,000 columns per GPU): FDDA arrays 0.56 GB per
GPU, peak use 30.8 GiB (31,529 MiB) per GPU; step 0.356 s with FDDA vs 0.336 s without (6 h, mean; median +7.0%). The CPU reference
on 512 cores pays +17% for the same nudging.

#### Run layout  ####

One MPI rank per GPU on cores 0–3, one quilt (output) rank per node on core 4. Rank 0 reads the input and scatters
it with MPI, and the quilt ranks write history with PnetCDF. Halos go GPU to GPU over NVLink and Slingshot, and the
model state moves between host and GPU only by managed-memory page migration. The legend gives transfer rates
measured on Derecho. The other schematics of the port (solver, loops, memory, RRTMG, Noah-MP, asynchrony,
verification) are in [README.GPU.md](README.GPU.md#schematics-of-the-port).

<p align="center"><img src="project_docs/assets/schematics/system_topology.png" alt="System topology: disk, host memory, CPU cores, GPUs and kernel execution on two Derecho GPU nodes" width="860"></p>

#### What is ported  ####

| section | component | namelist option | where the code lives |
| --- | --- | --- | --- |
| **Dynamics** | EM dycore, periodic, specified and open lateral boundaries, 2-D Smagorinsky, horizontal diffusion, `advect_scalar_pd` | `periodic_x`/`periodic_y`, `specified = .true.` or `open_xs`/`open_xe`/`open_ys`/`open_ye`; `km_opt = 4` (`diff_opt = 1` or `2`); `moist_adv_opt = 1`, `scalar_adv_opt = 1` | `dyn_em/`, `share/` |
|  | Asynchronous dycore and halo unpack | none (always on) | `dyn_em/`, `share/`, `external/RSL_LITE/`, `main/module_wrf_top.F` |
| **WRF-LES** | 1.5-order TKE and **3-D Smagorinsky**, **NBA subfilter stresses** | `diff_opt = 2`, `km_opt = 2` or `3`; `sfs_opt = 1`, `2` | `dyn_em/module_diffusion_em.F`, `dyn_em/module_sfs_nba.F` |
| **Microphysics** | Kessler, WSM5, WSM6, WSM7 | `mp_physics = 1`, `4`, `6`, `24` | `phys/`; WSM6 in submodule `phys/physics_mmm` (via `patches/`) |
|  | **Thompson**, aerosol-aware Thompson | `mp_physics = 8`, `28` (not `38`; `do_radar_ref = 1` steps stay on the CPU) | `phys/module_mp_thompson.F`, `phys/module_radiation_driver.F` |
|  | **HAILCAST** | `hailcast_opt = 1` | `phys/module_diag_hailcast.F`, `share/{input,output}_wrf.F`, `share/mediation_wrfmain.F` |
| **Radiation** | RRTMG longwave + shortwave, full chain | `ra_lw_physics = 4`, `ra_sw_physics = 4` | `phys/` |
| **WRF-Solar** | FARMS, SW interpolation, solar diagnostics, Tegen / Ruiz-Arias / Thompson aerosol, Thompson cloud fraction | `swint_opt = 1`, `2` (+ `couple_farms`); `solar_diagnostics = 1`; `aer_opt = 1`, `2`, `3`; `icloud = 3` | `phys/module_radiation_driver.F`, `phys/module_ra_farms.F`, `phys/module_diag_solar.F`, `phys/module_ra_aerosol.F` |
| **Cumulus** | **Kain-Fritsch Eta, Betts-Miller-Janjic** | `cu_physics = 1`, `2` | `phys/module_cu_kfeta.F`, `phys/module_cu_bmj.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F` |
|  | **Tiedtke** | `cu_physics = 6` | `phys/module_cu_tiedtke.F`, `phys/module_cumulus_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F` |
|  | **Deng shallow cumulus** | `shcu_physics = 5` (with MYJ or MYNN) | `phys/module_shcu_deng.F`, `phys/module_shallowcu_driver.F`, `dyn_em/module_big_step_utilities_em.F` |
|  | **New Tiedtke** | `cu_physics = 16` | `phys/module_cu_ntiedtke.F`, `phys/module_cumulus_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F`; `cu_ntiedtke.F90` in submodule `phys/physics_mmm` (via `patches/`) |
| **Boundary layer** | **YSU PBL** | `bl_pbl_physics = 1` | wrapper in `phys/`; column routine in submodule `phys/physics_mmm` (via `patches/`) |
|  | **MYJ PBL** | `bl_pbl_physics = 2` | `phys/module_bl_myjpbl.F`, `phys/module_pbl_driver.F` |
|  | **MYNN PBL** | `bl_pbl_physics = 5` (incl. `bl_mynn_edmf = 0`, `bl_mynn_tkeadvect`) | `phys/module_bl_mynnedmf_gpu.F`, `phys/module_pbl_driver.F` |
| **Surface layer** | Revised MM5 surface layer, **MYJ surface layer**, `sst_skin`, `sst_update`, surface driver | `sf_sfclay_physics = 1`, `2`; `sst_skin = 1`; `sst_update = 1` | `phys/` |
| **Land surface** | Slab and Noah LSM | `sf_surface_physics = 1`, `2` (land-ice / irrigation columns run on the CPU) | `phys/` |
|  | **Noah-MP LSM**, incl. urban, glacier and sea-ice columns | `sf_surface_physics = 4` | submodule `phys/noahmp` (via `patches/noahmp_gpu_port/`) |
| **WRF-Hydro** | Coupled WRF/WRF-Hydro: coupling and disaggregation, subsurface and overland routing, gridded and reach channel routing with level-pool lakes, groundwater buckets, hydro init, Noah-MP and Noah LSM hydro exchange | `WRF_HYDRO=1` build; `rt_option = 1`; `channel_option = 1`, `2`, `3` (not ported: `rt_option = 2`, reservoirs, `GWBASESWCRT = 3`, hydro file I/O) | `hydro/`, `phys/module_sf_noahdrv.F` |
| **WRF-Fire** | SFIRE level set, ignition, fuel, heat and smoke release (incl. Truncated Gaussian), fuel moisture model, firebrand spotting | `ifire = 2` (all `fire_upwinding` values, `fire_upwind_split = 0`, `1`; `fire_sfc_flx = 0`, `1`; `fire_smk_scheme = 0`, `1`; `fmoist_run`; `fs_firebrand_gen_lim > 0`); `ifire = 1` not ported | `phys/module_fr_fire_*.F`, `phys/module_firebrand_spotting.F` |
| **Lake** | **CLM lake model** | `sf_lake_physics = 1` | `phys/module_sf_lake.F` |
| **Nudging (FDDA)** | **Spectral nudging** | `grid_fdda = 2` | `phys/module_fdda_spnudging.F`, `phys/module_fddagd_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/module_first_rk_step_part1.F`, `external/RSL_LITE/f_xpose.F90` |
|  | **Analysis (grid) nudging** | `grid_fdda = 1` (not surface nudging `grid_sfdda >= 1`) | `phys/module_fdda_psufddagd.F`, `phys/module_fddagd_driver.F` |

WRF-Hydro runs as a separate executable, `wrf_hydro.exe`, from a `WRF_HYDRO=1` build.

Options not in this table are not ported or validated in this fork (for example RRTM `ra_lw_physics = 1`, other cumulus
and PBL schemes, and observation nudging `obs_nudge_opt = 1`); they run their CPU code
under managed memory.

#### The `patches/` directory  ####

`phys/noahmp` and `phys/physics_mmm` are git submodules pinned at upstream commits. Git does not store edits inside a
submodule, so the GPU changes to those two submodules are kept in `patches/` and must be applied after every clone or
`git submodule update`, **before `./configure`**. Without them the build silently compiles the upstream CPU versions of
WSM6, YSU, the revised MM5 surface layer, New Tiedtke and Noah-MP. Everything outside the two submodules is committed
directly. Pinned commits and how the chain is verified: [README.GPU.md](README.GPU.md#submodule-patch-chain).

From the repository root:

```bash
git submodule update --init phys/physics_mmm phys/noahmp

# phys/physics_mmm: 11 patches on 5 files, in this order (each patch builds on the previous one for the same file)
patch --batch --fuzz=0 -p1 < patches/sfclayrev_gpu_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/phase7_wsm6_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/phase20_whole_fix/mp_wsm6_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/phase23_sync_reduction/mp_wsm6_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/physics_mmm_wsm6_effectRad_openacc.patch
patch --batch --fuzz=0 -p1 < patches/phase23_sync_reduction/mp_wsm6_effectRad_physics_mmm.patch
patch --batch --fuzz=0 -p1 < patches/phase28_ntiedtke/cu_ntiedtke_physics_mmm.patch
for p in ysu_gpu_port/01_bl_ysu_percolumn_and_acc ysu_gpu_workspace/01_bl_ysu_col_pooled_scratch \
         ysu_pool_slot_first/01_bl_ysu_pool_slot_first ysu_staged_phase19/01_bl_ysu_staged_rounded; do
  patch --batch --fuzz=0 phys/physics_mmm/bl_ysu.F90 < patches/$p.patch   # target named explicitly: headers differ
done

# phys/noahmp: the port (prepare script), then stages 01-15 (15 is the WRF-Hydro exchange, used only by a WRF_HYDRO build).
# NOAHMP_SCRATCH_ROOT is any writable directory for the script's work files; set it (the default is a Derecho path).
NOAHMP_UPSTREAM=$PWD/phys/noahmp NOAHMP_SCRATCH_ROOT=/path/to/scratch \
  bash patches/noahmp_gpu_port/prepare_noahmp_gpu_sources.sh
for i in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15; do
  patch --batch --fuzz=0 -p0 < patches/noahmp_gpu_port/${i}_*.patch
done
sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt     # must print 70 OK (15 stage patches + 55 sources)
```

Every `patch` must apply with no fuzz and no rejects; if one fails, start again from a clean
`git submodule update --init --force`. The chain is applied once per source tree: copy the patched tree to make one
build tree per GPU target.

| folder / file | what it is |
| --- | --- |
| `sfclayrev_gpu_physics_mmm.patch` | revised MM5 surface layer (`sf_sfclayrev.F90`) |
| `phase7_wsm6_physics_mmm.patch`, `phase20_whole_fix/`, `phase23_sync_reduction/`, `physics_mmm_wsm6_effectRad_openacc.patch` | WSM6 and its effective radii (`mp_wsm6.F90`, `mp_wsm6_effectRad.F90`) |
| `phase28_ntiedtke/` | New Tiedtke cumulus (`cu_ntiedtke.F90`) |
| `ysu_gpu_port/`, `ysu_gpu_workspace/`, `ysu_pool_slot_first/`, `ysu_staged_phase19/` | YSU PBL column routine (`bl_ysu.F90`); the `bl_ysu.F90.*` files are reference states for checking, not extra steps |
| `noahmp_gpu_port/` | Noah-MP: `prepare_noahmp_gpu_sources.sh` + `noahmp_gpu_port.patch` (the port), stages `01`–`15`, `SHA256SUMS.txt`; each stage is described in its `README.md` |
| `advf_inkernel_flux/`, `rrtmg_lw_column_port/`, `rrtmg_sw_column_port/` | reference only, not applied: these changes are already in the committed `dyn_em/` and `phys/` files |

A new change inside a submodule is added the same way: a new patch file (for Noah-MP the next numbered stage, with
its hashes added to `SHA256SUMS.txt` and a section in `patches/noahmp_gpu_port/README.md`).

---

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
