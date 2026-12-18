# Run a case from a release

For someone who takes a WRF-GPU release and wants to build it and run a first case. It covers the demo case
(em_les as shipped, one GPU, about 8 s of run time on an A100) and the changes for a real case. The full build
and run reference is [README_Build_Run.md](README_Build_Run.md); the reasons behind each step are in
[README_Build_Run_Full.md](README_Build_Run_Full.md).

## 1. What you need

| item | requirement |
| --- | --- |
| GPU | one of the supported NVIDIA GPUs: A100, A30, V100, L40/L40S, RTX A6000, RTX PRO 6000, T4, H100, GH200, GB10 ([table](README_Build_Run.md#machines)) |
| compiler | NVHPC 25.9 (`nvfortran`, OpenACC), CUDA 12.9 on x86-64 |
| MPI | Cray MPICH (with its GPU transport layer) or Open MPI, built with that NVHPC |
| libraries | netCDF and PnetCDF built with that NVHPC and MPI |
| `git` | only to get the source by clone (section 2); not needed with the release archive |

## 2. Get the source

Download the release archive and unpack it, or clone the release tag. Both give the same source tree:

```bash
tar -xzf <release tag>.tar.gz                                   # "Source code (tar.gz)" of the release
# or
git clone --branch <release tag> <repository URL> WRF-GPU
```

Release tags are named `wrf-gpu-v<WRF version>.<n>`, for example `wrf-gpu-v4.8.0.1`.

- The build needs no network access and no `git`: every source file it compiles is in the tree.
- Releases up to `wrf-gpu-v4.8.0.1` are different: their "Source code (zip / tar.gz)" files are empty and they
  need `git clone --recurse-submodules`.
- No patch step is needed. The GPU versions of Noah-MP and of the MMM physics (WSM6, YSU, revised MM5 surface
  layer, New Tiedtke) are committed in `phys/noahmp` and `phys/physics_mmm`.
- `phys/MYNN-EDMF`, `phys/MYNN-SFC`, `phys/TEMPO`, `phys/GFL` and `phys/fire_behavior` are ordinary directories
  holding unchanged upstream code (commits: [README.GPU.md](README.GPU.md#noah-mp-and-mmm-physics-sources));
  on branch `phase60_cfbm`, `phys/fire_behavior` also holds the CFBM GPU port.

## 3. Build

Each GPU type needs its own build: `WRF_GPU_ARCH` selects the device code at configure time.

```bash
# 1. environment (Derecho A100 shown; other machines: README_Build_Run.md)
export WRF_GPU_ARCH=a100; source run/environment_derecho.sh

# 2. configure: option 86 (NVHPC OpenACC GPU, dmpar; 23 on aarch64), nesting 1
printf '86\n1\n' | ./configure
grep -E '^(WRF_GPU_ARCH|WRF_GPU_TP|LDFLAGS_LOCAL) ' configure.wrf      # the GPU target and MPI link flags

# 3. compile, on a CPU node (no GPU is needed to compile); -j 1 is required
./compile -j 1 em_les > compile.log 2>&1       # demo case; em_real for a real case

# 4. check the build (a zero exit status is not enough)
grep -cE 'NVVM|nvvmCompileProgram|Error 2 \(ignored\)' compile.log      # must be 0
ls -l main/wrf.exe main/ideal.exe                                        # main/real.exe for em_real
```

Measured on Derecho (one CPU core): `em_real` compiles in 4445 s; `em_les` in the same tree afterwards takes 64 s,
because only the initialization program differs.

On a machine without an environment file in `run/`, write one and a GPU binder first:
[README_Build_Run_Full.md §2a](README_Build_Run_Full.md#2a-setting-up-a-new-machine).

## 4. Run the demo case

`test/em_les` as shipped: 40 x 40 x 40 points, dx = 100 m, dt = 1 s, doubly periodic, no radiation. The commands
below run 10 minutes of model time (600 steps) on one GPU.

```bash
SRC=<the built source tree>
export WRF_GPU_ARCH=a100; source $SRC/run/environment_derecho.sh        # same environment as the build
export WRF_NGPU=1                                                        # GPUs per node used by compute ranks
BIND=$SRC/run/gpu_bind_a100_derecho.sh                                   # the binder of your machine and GPU

mkdir <run directory> && cd <run directory>
cp -p $SRC/main/ideal.exe $SRC/main/wrf.exe .
cp -p $SRC/test/em_les/namelist.input $SRC/test/em_les/input_sounding .
sed -i -e "s/^ run_hours .*/ run_hours                           = 0,/" \
       -e "s/^ run_minutes .*/ run_minutes                         = 10,/" \
       -e "s/^ history_interval_m .*/ history_interval_m                  = 5,   10,   1,/" \
       -e "s/^ nio_tasks_per_group = .*/ nio_tasks_per_group = 0,/" namelist.input

wrf_mpiexec 1 1 $BIND ./ideal.exe          # writes wrfinput_d01; always on one rank
mkdir ideal_rsl && mv rsl.* ideal_rsl/
wrf_mpiexec 1 1 $BIND ./wrf.exe
```

On Derecho, put these lines in a PBS job (any GPU job there gets a whole 4-GPU node):

```bash
#PBS -A <project code>
#PBS -q main
#PBS -l select=1:ncpus=64:mpiprocs=2:ngpus=4:mem=480GB
#PBS -l walltime=00:30:00
```

Slurm scripts for the same demo: `jobs/medbow/run_em_les.slurm` (MedicineBow) and `jobs/squaretop/run_em_les.sh`
(SquareTop).

Check the run:

```bash
tail -1 rsl.out.0000                                   # ... wrf: SUCCESS COMPLETE WRF
grep -c 'Timing for main' rsl.out.0000                 # 600
ncdump -h wrfout_d01_0001-01-01_00:00:00 | grep 'Time = UNLIMITED'      # 3 frames (0, 5, 10 min)
ncdump wrfout_d01_0001-01-01_00:00:00 | grep -ciw nan  # 0
```

Reference result (Derecho, 1 A100, 2026-11-25): 600 steps, mean step 0.0124 s after the first 10 steps, `wrf.exe`
wall time 8 s. The grid is far too small to load the GPU, so this step time says nothing about performance.

## 5. Run a real case

1. Build `em_real` (section 3); it gives `main/wrf.exe` and `main/real.exe`.
2. Make `met_em.*` files with WPS (not part of this repository) and run `real.exe` in the run directory, launched
   through `wrf_mpiexec` and the binder like `ideal.exe` above.
3. Check the run directory and the namelist:
   - link the files of `run/` that the chosen physics reads (RRTMG: `ozone_plev.formatted`,
     `CAMtr_volume_mixing_ratio*`, ...; without them WRF stops with `FIO-F-209` before step 1);
   - `nocolons = .true.` in `&time_control` when writing with PnetCDF (`io_form = 11`);
   - use schemes that are on the GPU ([README.md, "What is ported"](README.md#what-is-ported)); a scheme that is
     not ported runs on the CPU inside the same executable, much slower.
4. Choose the number of GPUs for the grid: [README_Choosing_GPUs.md](README_Choosing_GPUs.md).
5. Launch, always through the binder (2 Derecho nodes x 4 A100 shown):

```bash
export WRF_GPU_ARCH=a100; source $SRC/run/environment_derecho.sh
export WRF_NGPU=4                                 # GPUs per node used by compute ranks
wrf_quilt_setup 8 4 namelist.input                # 8 compute ranks, 4 per node; adds the I/O servers (Cray MPICH)
wrf_mpiexec $WRF_NRANKS $WRF_RANKS_PER_NODE $SRC/run/gpu_bind_a100_derecho.sh ./wrf.exe
```

## 6. If it fails

| symptom | cause |
| --- | --- |
| `./configure` stops: `WRF_GPU_ARCH` unset | the environment file was not sourced in this shell |
| missing `module_bl_mynnedmf` or other MYNN / TEMPO / GFL sources in `compile.log` | empty `phys/MYNN-EDMF`, `phys/TEMPO`, ... folders: a release up to `wrf-gpu-v4.8.0.1` cloned without `--recurse-submodules` (section 2) |
| `no kernel image is available` at start | the executable was built for another `WRF_GPU_ARCH` |
| all ranks on GPU 0, or out of GPU memory with several ranks | `wrf.exe` was launched without the binder |
| exit status 127 with nothing in `rsl.*` | a shared library is not on `LD_LIBRARY_PATH` ([Full §4a](README_Build_Run_Full.md#4a-ld_library_path-needs-lib64-too)) |
| `wrf_mpiexec: ... is linked against ...` | the environment loaded a different MPI than the one the executable was built with |
| `FIO-F-209` before step 1 | RRTMG data files not linked into the run directory |
