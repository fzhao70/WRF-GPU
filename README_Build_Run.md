# Build and run (short version)

The steps to build and run the GPU (OpenACC) build of this tree. The reasons behind each step, the traps,
the correctness gates and the timing protocol are in [README_Build_Run_Full.md](README_Build_Run_Full.md).

## Machines

| machine | GPU | environment | binder | status |
| --- | --- | --- | --- | --- |
| Derecho (NCAR) | A100 40 GB | `run/environment_derecho.sh` | `run/gpu_bind_a100_derecho.sh` | production; all A100 numbers in [README.md](README.md#performance-gpu-vs-cpu) |
| Casper (NCAR) | V100 32 GB | `run/environment_casper.sh`, `WRF_GPU_ARCH=v100` | `run/gpu_bind_v100_casper.sh` | development machine of the port |
| Casper (NCAR) | A100, L40, H100 | `run/environment_casper.sh`, `WRF_GPU_ARCH=a100\|l40\|h100` | `run/gpu_bind_{a100,l40,h100}_casper.sh` | L40 and H100 not run on Casper |
| MedicineBow (UWyo ARCC) | H100 80 GB | `run/environment_medbow.sh`, `WRF_GPU_ARCH=h100` | `run/gpu_bind_h100_casper.sh` | run: 1 and 4 H100 ([README.md](README.md#performance-gpu-vs-cpu)) |
| MedicineBow (UWyo ARCC) | A30 24 GB | not in this repository | not in this repository | run: 16 A30 on 2 nodes (job 24640076, built at `11922f33`) |

Each GPU type needs its own clean build: `WRF_GPU_ARCH` selects `-gpu=ccXX` and `-tp` in `arch/configure.defaults`.
Supported values (all with CUDA 12.9 and `mem:managed`):

| `WRF_GPU_ARCH` | GPU | device code | host `-tp` | run |
| --- | --- | --- | --- | --- |
| `a100` | A100 40/80 GB | `cc80` | `zen3` | Derecho (production) |
| `v100` | V100 32 GB | `cc70` | `skylake` | Casper |
| `l40` | L40 48 GB | `cc89` | `znver4` | not run |
| `h100` | H100 80 GB | `cc90` | `x86-64-v3` (`environment_medbow.sh` sets `WRF_GPU_TP=znver4`) + per-file register caps | MedicineBow |
| `portable` | V100 and A100 | `cc70` + `cc80` | `px` | functional tests only; never time it |

Which environment file sets it:

| environment file | `WRF_GPU_ARCH` | allowed values |
| --- | --- | --- |
| `run/environment_derecho.sh` | `a100` (Derecho GPU nodes are A100 only); the file also sets it, export it anyway | `a100` |
| `run/environment_casper.sh` | from the caller, default `v100` | `v100`, `a100`, `l40`, `h100` |
| `run/environment_medbow.sh` | from the caller, default `h100` | `h100`, `l40`, `a100` |

`./configure` writes `WRF_GPU_ARCH`, the optional host override `WRF_GPU_TP` and the MPI link flags `WRF_MPI_LDFLAGS`
(Cray MPICH: its GPU transport layer) from the environment into `configure.wrf`, and stops if `WRF_GPU_ARCH` is unset.
`make` does not read them, so a rebuild in any shell builds the same target; to change it, source the environment
again, `./clean -a` and `./configure`. How it works and how to set up a new machine:
[README_Build_Run_Full.md §2, §2a](README_Build_Run_Full.md#2-configure).

## Build

```bash
# 1. once per clone (and after any submodule update): apply the GPU patches to the two submodules
#    (commands: README.md, "The patches/ directory")

# 2. environment (pick one)
export WRF_GPU_ARCH=a100; source run/environment_derecho.sh      # Derecho A100, Cray MPICH
export WRF_GPU_ARCH=v100; source run/environment_casper.sh       # Casper (v100 | a100 | l40 | h100)
export WRF_GPU_ARCH=h100; source run/environment_medbow.sh       # MedicineBow H100

# 3. configure: option 86 (NVHPC OpenACC GPU, dmpar), nesting 1
./configure                     # writes the GPU target and MPI link flags of the environment into configure.wrf
grep -E '^(WRF_GPU_ARCH|WRF_GPU_TP|LDFLAGS_LOCAL) ' configure.wrf   # check them

# 4. compile (-j 1 is required: the WRF build races on .mod files)
./compile -j 1 em_real > compile.log 2>&1        # em_les for the idealized cases

# 5. check the build (rc=0 is not enough)
grep -cE 'NVVM|nvvmCompileProgram|Error 2 \(ignored\)' compile.log   # must be 0
ls -l phys/module_ra_rrtmg_sw.o phys/module_ra_rrtmg_lw.o main/wrf.exe
```

Batch build scripts: `real_case_multires_derecho_build/build_a100.pbs` (Derecho, PBS) and
`jobs/medbow/build_em_les_h100.slurm` (MedicineBow, Slurm).

WRF-Hydro (coupled, separate executable; A100 flags only): after step 2 and before step 3

```bash
export WRF_HYDRO=1                               # the environment files set 0; ./configure adds -DWRF_HYDRO
# after ./configure, before ./compile:
cp hydro/arc/macros.mpp.linux.nvhpc_openacc hydro/macros   # WRF's GPU flags for the hydro library
cp hydro/arc/Makefile.mpp hydro/Makefile.comm
```

Batch script: `diagnostics/phase50_integration_20261021/infra/build_hydro.pbs` (production `bin_hydro/wrf_hydro.exe`).

## Run

Always launch `wrf.exe` through the binder of your machine and GPU: it gives each MPI rank its own GPU.
Without it every rank uses GPU 0.

```bash
source run/environment_<machine>.sh               # same environment as the build
cd <run directory>
export WRF_NGPU=4                                 # GPUs per node used by compute ranks
wrf_quilt_setup 8 4 namelist.input                # 8 compute ranks, 4 per node; adds the I/O servers
wrf_mpiexec $WRF_NRANKS $WRF_RANKS_PER_NODE run/gpu_bind_<arch>_<machine>.sh ./wrf.exe
```

| machine | scheduler | example script |
| --- | --- | --- |
| Derecho | PBS, queue `gpu`, `select=<nodes>:ncpus=64:mpiprocs=5:ngpus=4` | [README_Build_Run_Full.md §4c](README_Build_Run_Full.md#4c-pbs-templates) |
| Casper | PBS, queue `casper`, `gpu_type=v100_8way` (etc.) | [README_Build_Run_Full.md §4c](README_Build_Run_Full.md#4c-pbs-templates) |
| MedicineBow | Slurm, partition `mb-h100`, `--gres=gpu:h100:4` | `jobs/medbow/run_em_les_1000_h100.slurm` |

Run-directory and namelist requirements:

- RRTMG data files (`ozone_plev.formatted`, `CAMtr_volume_mixing_ratio*`, ...) linked into the run directory.
- `nocolons = .true.` in `&time_control` when writing with PnetCDF (`io_form = 11`).
- `NVCOMPILER_ACC_POOL_THRESHOLD=100` (set by the environment files; needed at 1 km on A100 40 GB).
- MedicineBow: run unquilted (`nio_tasks_per_group = 0`); the PnetCDF quilt server there writes the file header
  but no records. `mpirun` uses `--bind-to none` (set `WRF_BIND=core` to pin).
- Noah-MP `opt_runsrf = 6` (VIC) runs on the CPU.
- WRF-Hydro `rt_option = 2` runs on the CPU (its GPU port has no valid test case yet); `HYDRO_GPU_FORCE_HOST=1` runs
  all hydro routing on the CPU.

## Where to look next

| topic | section of [README_Build_Run_Full.md](README_Build_Run_Full.md) |
| --- | --- |
| modules, MPI choice (Cray MPICH vs Open MPI), CUDA pin, H100/L40 flags | §1 Environment |
| configure checks, how the GPU target and MPI link flags are set, frozen `configure.wrf` files | §2 Configure, §3 Build |
| setting up a new machine | §2a |
| why rc=0 is not a build check | §3a |
| binders, `wrf_mpiexec`, quilt servers, PBS templates | §4b, §4c |
| pool threshold, PnetCDF file names | §4e, §4f |
| correctness gates, Noah-MP options kept on the CPU | §5, §5a |
| WRF-Hydro build | §3b |
| how to time a change | §6 |
