# Build and run (short version)

The steps to build and run the GPU (OpenACC) build of this tree. The reasons behind each step, the traps,
the correctness gates and the timing protocol are in [README_Build_Run_Full.md](README_Build_Run_Full.md).

## Machines

| machine | GPU | environment | binder | status |
| --- | --- | --- | --- | --- |
| Derecho (NCAR) | A100 40 GB | `run/environment_derecho.sh` | `run/gpu_bind_a100_derecho.sh` | production; all A100 numbers in [README_Performance.md](README_Performance.md) |
| Casper (NCAR) | V100 32 GB | `run/environment_casper.sh`, `WRF_GPU_ARCH=v100` | `run/gpu_bind_v100_casper.sh` | development machine of the port |
| Casper (NCAR) | A100, L40, H100 | `run/environment_casper.sh`, `WRF_GPU_ARCH=a100\|l40\|h100` | `run/gpu_bind_{a100,l40,h100}_casper.sh` | L40 and H100 not run on Casper |
| MedicineBow (UWyo ARCC) | H100 80 GB (`mb-h100`) | `run/environment_medbow.sh`, `WRF_GPU_ARCH=h100` | `run/gpu_bind_h100_medbow.sh` | run: 1 and 4 H100 ([README_Performance.md](README_Performance.md)); em_les smoke test on 4 H100 not yet run |
| MedicineBow (UWyo ARCC) | L40S 48 GB (`mb-l40s`) | `run/environment_medbow.sh`, `WRF_GPU_ARCH=l40` | `run/gpu_bind_l40_medbow.sh` | builds; em_les smoke test not yet run ([below](#medicinebow-every-gpu-type)) |
| MedicineBow (UWyo ARCC) | A30 24 GB (`mb-a30`) | `run/environment_medbow.sh`, `WRF_GPU_ARCH=a30` | `run/gpu_bind_a30_medbow.sh` | run: 16 A30 on 2 nodes ([README_Performance.md](README_Performance.md)); em_les smoke test, 1 GPU: SUCCESS, 12.1 ms/step ([below](#medicinebow-every-gpu-type)) |
| MedicineBow (UWyo ARCC) | RTX A6000 48 GB (`mb-a6000`) | `run/environment_medbow.sh`, `WRF_GPU_ARCH=a6000` | `run/gpu_bind_a6000_medbow.sh` | em_les smoke test, 1 GPU: SUCCESS, 9.4 ms/step ([below](#medicinebow-every-gpu-type)) |
| MedicineBow (UWyo ARCC) | RTX PRO 6000 Blackwell 96 GB (`mb-r6000`) | `run/environment_medbow.sh`, `WRF_GPU_ARCH=r6000` | `run/gpu_bind_r6000_medbow.sh` | em_les smoke test, 1 GPU: SUCCESS, 12.4 ms/step ([below](#medicinebow-every-gpu-type)) |
| MedicineBow (UWyo ARCC) | T4 16 GB (`teton-gpu`) | `run/environment_medbow.sh`, `WRF_GPU_ARCH=t4` | `run/gpu_bind_t4_medbow.sh` | em_les smoke test, 1 GPU: SUCCESS, 12.2 ms/step ([below](#medicinebow-every-gpu-type)) |
| SquareTop (UWyo ARCC, aarch64) | GB10 (DGX Spark, 1 per node) | `run/environment_squaretop.sh`, `WRF_GPU_ARCH=gb10` | `run/gpu_bind_gb10_squaretop.sh` | run: em_les 40x40x40, 10 min, 1 GB10 (9.4 ms/step) and 2 GB10 on 2 nodes (11.8 ms/step): SUCCESS (`jobs/squaretop/run_em_les.sh`) |
| SquareTop (UWyo ARCC, aarch64) | GH200 480GB (login node `sqt-log1`) | `run/environment_squaretop.sh`, `WRF_GPU_ARCH=gh200` | `run/gpu_bind_gh200_squaretop.sh` | run: em_les 40x40x40, 10 min, 1 GH200: SUCCESS, 8.4 ms/step; also with 1 quilt server (`jobs/squaretop/run_em_les.sh`) |

Each GPU type needs its own clean build: `WRF_GPU_ARCH` selects `-gpu=ccXX` and `-tp` in `arch/configure.defaults`.
Supported values (all with `mem:managed`; CUDA 12.9 on x86-64, 13.2 on aarch64):

| `WRF_GPU_ARCH` | GPU | device code | host `-tp` | run |
| --- | --- | --- | --- | --- |
| `a100` | A100 40/80 GB | `cc80` | `zen3` | Derecho (production) |
| `a30` | A30 24 GB | `cc80` | `x86-64-v3` (`environment_medbow.sh` sets `znver4`) | MedicineBow |
| `v100` | V100 32 GB | `cc70` | `skylake` | Casper |
| `l40` | L40 / L40S 48 GB | `cc89` | `znver4` | MedicineBow (L40S) |
| `a6000` | RTX A6000 48 GB | `cc86` | `x86-64-v3` (`environment_medbow.sh` sets `znver4`) | MedicineBow |
| `r6000` | RTX PRO 6000 Blackwell Server 96 GB | `cc120` | `x86-64-v3` (`environment_medbow.sh` sets `znver4`) | MedicineBow |
| `t4` | T4 16 GB | `cc75` | `x86-64-v3` (Intel hosts) | MedicineBow `teton-gpu` |
| `h100` | H100 80 GB | `cc90` | `x86-64-v3` (`environment_medbow.sh` sets `WRF_GPU_TP=znver4`) + per-file register caps | MedicineBow |
| `gh200` | GH200 (H100 96 GB) | `cc90`, CUDA 13.2 + h100 register caps | `grace` | SquareTop login node |
| `gb10` | GB10 (128 GB shared with the CPU) | `cc121`, CUDA 13.2 | `gb10` | SquareTop compute nodes |
| `portable` | V100 and A100 | `cc70` + `cc80` | `px` | functional tests only; never time it |

Which environment file sets it:

| environment file | `WRF_GPU_ARCH` | allowed values |
| --- | --- | --- |
| `run/environment_derecho.sh` | `a100` (Derecho GPU nodes are A100 only); the file also sets it, export it anyway | `a100` |
| `run/environment_casper.sh` | from the caller, default `v100` | `v100`, `a100`, `l40`, `h100` |
| `run/environment_medbow.sh` | from the caller, default `h100` | `h100`, `l40`, `a30`, `a6000`, `r6000`, `t4` |
| `run/environment_squaretop.sh` | from the caller, default `gb10` | `gb10`, `gh200` |

`./configure` writes `WRF_GPU_ARCH`, the optional host override `WRF_GPU_TP` and the MPI link flags `WRF_MPI_LDFLAGS`
(Cray MPICH: its GPU transport layer) from the environment into `configure.wrf`, and stops if `WRF_GPU_ARCH` is unset.
`make` does not read them, so a rebuild in any shell builds the same target; to change it, source the environment
again, `./clean -a` and `./configure`. How it works and how to set up a new machine:
[README_Build_Run_Full.md §2, §2a](README_Build_Run_Full.md#2-configure).

## Build

```bash
# 1. environment (pick one)
export WRF_GPU_ARCH=a100; source run/environment_derecho.sh      # Derecho A100, Cray MPICH
export WRF_GPU_ARCH=v100; source run/environment_casper.sh       # Casper (v100 | a100 | l40 | h100)
export WRF_GPU_ARCH=h100; source run/environment_medbow.sh       # MedicineBow (h100 | l40 | a30 | a6000 | r6000 | t4)
export WRF_GPU_ARCH=gb10; source run/environment_squaretop.sh    # SquareTop GB10 | gh200 (aarch64)

# 2. configure: option 86 (NVHPC OpenACC GPU, dmpar; option 23 on aarch64), nesting 1
./configure                     # writes the GPU target and MPI link flags of the environment into configure.wrf
grep -E '^(WRF_GPU_ARCH|WRF_GPU_TP|LDFLAGS_LOCAL) ' configure.wrf   # check them

# 3. compile (-j 1 is required: the WRF build races on .mod files)
./compile -j 1 em_real > compile.log 2>&1        # em_les for the idealized cases; SquareTop has no /bin/csh: csh ./compile ...

# 4. check the build (rc=0 is not enough)
grep -cE 'NVVM|nvvmCompileProgram|Error 2 \(ignored\)' compile.log   # must be 0
ls -l phys/module_ra_rrtmg_sw.o phys/module_ra_rrtmg_lw.o main/wrf.exe
```

Batch build scripts: `real_case_multires_derecho_build/build_a100.pbs` (Derecho, PBS) and
`jobs/medbow/build_em_les.slurm` (MedicineBow, Slurm, any `WRF_GPU_ARCH`; build on a CPU node), `jobs/squaretop/build_em_les.slurm` (SquareTop, Slurm, both targets).

WRF-Hydro (coupled, separate executable; A100 flags only): after step 1 and before step 2

```bash
export WRF_HYDRO=1                               # the environment files set 0; ./configure adds -DWRF_HYDRO
# after ./configure, before ./compile:
cp hydro/arc/macros.mpp.linux.nvhpc_openacc hydro/macros   # WRF's GPU flags for the hydro library
cp hydro/arc/Makefile.mpp hydro/Makefile.comm
```

Batch script: `diagnostics/phase50_integration_20261021/infra/build_hydro.pbs` (production `bin_hydro/wrf_hydro.exe`).

CFBM (Community Fire Behavior Model, `ifire = 1`, same `wrf.exe`; branch `phase61_integration`, not in production; tested on
A100 only): after step 1 and before step 2

```bash
export WRF_CFBM=1                                # ./configure adds -DWRF_CFBM; without it the build is unchanged
```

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
| MedicineBow | Slurm: `mb-h100 --gres=gpu:h100:N`, `mb-l40s --gres=gpu:l40s:N`, `mb-a30 --gres=gpu:a30:N`, `mb-a6000 --gres=gpu:a6000:N`, `mb-r6000 --gres=gpu:r6000:N`, `teton-gpu --gres=gpu:t4:N` | smoke test for any of them: `jobs/medbow/run_em_les.slurm`; 4 H100 at 1 km: `jobs/medbow/run_em_les_1000_h100.slurm` |
| SquareTop GB10 | Slurm, partition `squaretop`, `--nodes=N --ntasks-per-node=1 --gres=gpu:gb10:1` (one GPU per node) | `jobs/squaretop/run_em_les.sh` |
| SquareTop GH200 | none: the GH200 is the login node, `bash` directly | `WRF_GPU_ARCH=gh200 bash jobs/squaretop/run_em_les.sh <run dir>` |

Run-directory and namelist requirements:

- RRTMG data files (`ozone_plev.formatted`, `CAMtr_volume_mixing_ratio*`, ...) linked into the run directory.
- `nocolons = .true.` in `&time_control` when writing with PnetCDF (`io_form = 11`).
- `NVCOMPILER_ACC_POOL_THRESHOLD=100` (set by the environment files; needed at 1 km on A100 40 GB).
- MedicineBow: run unquilted (`nio_tasks_per_group = 0`); the PnetCDF quilt server there writes the file header
  but no records. `mpirun` uses `--bind-to none` (set `WRF_BIND=core` to pin).
- Noah-MP `opt_runsrf = 6` (VIC) runs on the CPU.
- WRF-Hydro `rt_option = 2` runs on the CPU (its GPU port has no valid test case yet); `HYDRO_GPU_FORCE_HOST=1` runs
  all hydro routing on the CPU.
- CFBM (`ifire = 1`, `WRF_CFBM=1` build): a `namelist.cfbm` in the run directory, Lambert conformal projection, one
  fire domain, CFBM `dt` equal to the WRF dt, CFBM `num_tiles`/`tile_strategy` equal to WRF's, `restart_interval = -1`
  in `namelist.cfbm`. `WRF_CFBM_HOST=1` runs all of CFBM on the CPU; `WRF_CFBM_HOST_LS`, `_PHYS`, `_COUPLING`, `_HALO`,
  `_OUTPUT` one group. Details and limits: [README.GPU.md](README.GPU.md) section "Phase 60".

### MedicineBow: every GPU type

One source tree, one build tree per GPU (the `-gpu`/`-tp` flags are compile-time only, so all six build on CPU
nodes), then the binder check and the em_les smoke test on each GPU type:

```bash
# source tree: clone; then per GPU a copy, configured and built
for a in h100 l40 a30 a6000 r6000 t4; do
    cp -a <src> <build root>/$a && cd <build root>/$a
    (export WRF_GPU_ARCH=$a; source run/environment_medbow.sh && printf '86\n1\n' | ./configure)
    sbatch --export=ALL,WRF_GPU_ARCH=$a jobs/medbow/build_em_les.slurm      # -j 1, about 1 h; checks NVVM errors
done
bash jobs/medbow/check_gpu_binders.sh <output dir>                          # 2 GPUs + a quilt rank per GPU type
bash jobs/medbow/submit_em_les_all_gpus.sh <build root> <run root>         # 1 GPU each, 4 on H100
```

Results (2026-10-22; test/em_les as shipped, 40x40x40, dt = 1 s, 10 min = 600 steps, `ideal.exe` on one rank; mean step
after the first 10; all three history frames written, no NaN; no CPU reference). This grid is far too small to load
any of these GPUs, so the step times are not a GPU comparison.

| GPU | `WRF_GPU_ARCH` | device code | build | binder (2 GPUs + quilt rank, wrong binder refused) | em_les smoke test |
| --- | --- | --- | --- | --- | --- |
| H100 80 GB | `h100` | `cc90` | OK | not yet run | not yet run (4 H100) |
| L40S 48 GB | `l40` | `cc89` | OK | not yet run | not yet run |
| A30 24 GB | `a30` | `cc80` | OK | OK | SUCCESS, 12.1 ms/step |
| RTX A6000 48 GB | `a6000` | `cc86` | OK | OK | SUCCESS, 9.4 ms/step |
| RTX PRO 6000 Blackwell 96 GB | `r6000` | `cc120` | OK | OK | SUCCESS, 12.4 ms/step |
| T4 16 GB | `t4` | `cc75` | OK | OK | SUCCESS, 12.2 ms/step |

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
| CFBM build and run (`ifire = 1`) | §3c |
| how to time a change | §6 |
