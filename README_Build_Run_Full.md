# Build and run the GPU (OpenACC) build of this WRF tree (full version)

Short version: [README_Build_Run.md](README_Build_Run.md).

This tree is WRF v4.8.0 with an OpenACC port of the EM dycore, four microphysics schemes
(Kessler, WSM5, WSM6, WSM7), the revised MM5 surface layer, the full RRTMG longwave + shortwave
radiation chain, periodic and specified lateral boundaries, three land surface models
(thermal-diffusion slab, Noah, Noah-MP), the YSU PBL, and asynchronous execution of the dycore
and the halo unpack. The port table is in [README.md](README.md#what-is-ported); the production
binary and its status are in [README_Current_States.md](README_Current_States.md); the
development record (every phase, every measurement) is in [README.GPU.md](README.GPU.md).

**Two machines are in use and they are not interchangeable.** The port was developed on NCAR
**Casper** (V100, `cc70`, `-tp=skylake`) and is now measured primarily on NCAR **Derecho**
(A100, `cc80`, `-tp=zen3`). Sections below say which one they apply to. Everything here is
written from the failures that actually happened, so do not skip the verification steps —
several of them exist because the obvious check silently lies.

Section numbers 1–7 are the ones `README.GPU.md` used before 2026-09-30, so older references
such as "README.GPU.md §4e" or "§5a" point to the same section here.

---

## 1. Environment

**Derecho, A100 — the machine the current numbers come from.** Source the shared file rather than
typing the modules:

```bash
source real_case_multires_derecho_build/environment.sh     # every arm's environment.sh links to it
echo $WRF_MPI                                              # cray-mpich (default) or openmpi
```

**MPI stack: Cray MPICH by default, Open MPI only as the fallback** (since 2026-10-01).
`environment.sh` loads Cray MPICH 8.1.32 when the `cray-mpich/8.1.32` module exists and Open MPI 5.0.9
otherwise; set `WRF_MPI=openmpi` (or `cray-mpich`) before sourcing it to force one. It loads:

| `WRF_MPI` | modules | run-time additions |
| --- | --- | --- |
| `cray-mpich` | `ncarenv/25.10 nvhpc/25.9 cuda/12.9.0 cray-mpich/8.1.32 netcdf/4.9.3 parallel-netcdf/1.14.1` | `MPICH_GPU_SUPPORT_ENABLED=1`; `/opt/cray/pe/mpich/8.1.32/gtl/lib` on `LD_LIBRARY_PATH`; `WRF_MPI_LDFLAGS` = the GTL link flags for `./configure` (2) |
| `openmpi` | `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.9 netcdf/4.9.3 parallel-netcdf/1.14.1` | `WRF_MPI_LDFLAGS` empty |

Both then set `PNETCDF_QUILT=1 NETCDF_classic=1 WRFIO_NCD_LARGE_FILE_SUPPORT=1 WRF_GPU_ARCH=a100
OMP_NUM_THREADS=1 NVCOMPILER_ACC_POOL_THRESHOLD=100` (4e), the netcdf/PnetCDF library paths (4a) and
`ulimit -s unlimited`.

Why Cray MPICH: Derecho's `openmpi/5.0.9` module sets `FI_PROVIDER=cxi+shm:lnx`, a libfabric provider
its libfabric 2.3.0 does not contain, so Open MPI silently falls back to TCP between nodes (2.4 GB/s
between two GPUs); with `FI_PROVIDER=cxi` it reaches the Slingshot NIC but aborts on WRF's
managed-memory scatter/gather (`cxil_map: write error`). Cray MPICH with its GPU transport layer (GTL)
moves GPU buffers at 22.4 GB/s between nodes and 88 GB/s within a node, and handles managed memory.
Measured on the ADVF2 source, wrfout byte identical in every case: 1 km on 8 A100 (2 nodes) −15.6%,
5 / 2.5 / 1 km on one node −1.1 / −0.6 / −0.2%
(`diagnostics/phase21_1km_scaling_20260930/RESULTS.md` §7–12).

**A binary links one MPI.** A Cray MPICH build cannot be launched with Open MPI or the reverse.
`wrf_mpiexec` (4b) checks the binary's `ldd` against `$WRF_MPI` and refuses a mismatch; if
`cray-mpich` is unavailable the production binary must be rebuilt with `WRF_MPI=openmpi` (3).

**Casper, V100 — the machine the port was developed on.**

```bash
export WRF_GPU_ARCH=v100        # or a100 | l40 | h100: selects the flags in arch/configure.defaults
source run/environment_casper.sh
```

It loads `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3 parallel-netcdf/1.14.1` and sets the same
build and run-time variables as the Derecho file. `run/environment_derecho.sh` is a copy of the shared
Derecho file for use outside the case directories (README.md, "Environment and GPU-binding scripts").

`real_case_multires_derecho_build/environment.sh` also carries the `unset`s that stop a stray
profiling variable from silently changing a timing run. Every arm's `environment.sh` is a
**symlink** to it (edit the target; `sed -i` on a link replaces it with a copy).

**GPU architecture and the CUDA pin.** Both targets must pin the CUDA version:
`-gpu=cuda12.9,cc80,lineinfo,mem:managed` on A100, `-gpu=cuda12.9,cc70,lineinfo,mem:managed` on
V100. **CUDA 13 dropped cc70 support** — if the compile dies with an unsupported-arch error
after an nvhpc upgrade, that is why. On A100 the pin exists for a different reason: nvhpc/25.9
defaults to CUDA 13.0, which is newer than the Derecho driver is guaranteed to support and would
also move the toolkit away from the V100 reference. `-tp` takes a single value — `zen3` for the
Derecho Milan hosts, `skylake` for the Casper V100 nodes.

`nvhpc/25.9` is the same physical install on both machines (shared GLADE path), so the compiler
is not a variable between them. The MPI and netcdf builds are machine-native and are.

**H100 (run on MedicineBow, not validated against a CPU reference).** `export WRF_GPU_ARCH=h100` selects
`-gpu=cuda12.9,cc90,lineinfo,mem:managed` and `-tp=x86-64-v3` (AVX2), which runs on any current
Intel or AMD host. For a host-tuned build set `WRF_GPU_TP=<value>` before `./configure` (2)
(for example `sapphirerapids` or `znver4`; `nvfortran -help -tp` lists them; `environment_medbow.sh` sets `znver4`). nvhpc 25.9 accepts these
flags. WRF has been built and run for H100 on MedicineBow (`run/environment_medbow.sh`, `jobs/medbow/`; step
times in README.md); there is no CPU reference for those runs. On an 80 GB card re-measure
`NVCOMPILER_ACC_POOL_THRESHOLD` (4e): it is a share of device memory.

**All MedicineBow GPUs.** `run/environment_medbow.sh` takes `WRF_GPU_ARCH` = `h100` (`mb-h100`), `l40` (L40S, `mb-l40s`),
`a30` (`mb-a30`), `a6000` (RTX A6000, `mb-a6000`), `r6000` (RTX PRO 6000 Blackwell Server Edition, cc120, `mb-r6000`) or
`t4` (`teton-gpu`), all CUDA 12.9 with nvhpc-sdk 25.7 and HPC-X Open MPI 4.1.7. It sets `WRF_GPU_TP=znver4` for the AMD
EPYC hosts (Zen 4; Zen 5 on `mb-r6000`); the T4 nodes are Intel and keep the `x86-64-v3` default, as must an A30 build
for the Intel `beartooth-gpu` nodes (`export WRF_GPU_TP=x86-64-v3` before sourcing). Each GPU has its own binder,
`run/gpu_bind_<arch>_medbow.sh`. Build any of them on a CPU node with `jobs/medbow/build_em_les.slurm` and smoke-test with
`jobs/medbow/run_em_les.slurm` (test/em_les, 40x40x40, 10 min; usage in the script header);
`jobs/medbow/check_gpu_binders.sh` and `jobs/medbow/submit_em_les_all_gpus.sh` run the binder check and the smoke test
on every GPU type. Tested 2026-10-22: all six build; A30, RTX A6000, RTX PRO 6000 Blackwell and T4 complete the smoke
test on 1 GPU (no NaN) and pass the binder check; L40S and 4 x H100 not yet run. Results:
[README_Build_Run.md](README_Build_Run.md#medicinebow-every-gpu-type).

For Casper's L40 nodes, select `export WRF_GPU_ARCH=l40` in the build environment.
This uses `-gpu=cuda12.9,cc89,lineinfo,mem:managed` and `-tp=znver4` for the L40 GPU
and AMD Zen 4 host CPU. OpenACC and single precision remain enabled. NVHPC can
generate this code on a CPU node; a GPU allocation is needed for execution.
Use a separate, clean build when changing architectures, and use `em_real` as the
compile target for the supplied real case. The `phase13_real_case_1/` scripts
explicitly select V100. The separate [L40 case](phase13_real_case_1_l40/README.md)
provides `build_l40.pbs` to compile on an L40 node and `run_l40.pbs` to run with
one L40 plus one I/O rank. L40 execution has not yet been validated for this model.

**GH200 and GB10 (aarch64, SquareTop).** `run/environment_squaretop.sh` loads the aarch64 nvhpc-sdk 26.5 with its
HPC-X Open MPI 5 (CUDA-aware, CUDA 13.2, the only toolkit in that install) and netCDF/PnetCDF built with them.
`WRF_GPU_ARCH=gh200` selects `-gpu=cuda13.2,cc90` with the h100 register caps and `-tp=grace`; `WRF_GPU_ARCH=gb10`
selects `-gpu=cuda13.2,cc121` and `-tp=gb10`. Both build on a GB10 compute node (`jobs/squaretop/build_em_les.slurm`);
the stanza's `#ARCH` line lists `aarch64`, where it is configure option 23 (dmpar). SquareTop has no `/bin/csh`: the
environment file puts a tcsh (`/project/uwyo-0008/software/tcsh-6.24.16/bin`, with a `csh` link) on `PATH`, and
`compile`/`clean` are run as `csh ./compile ...`. The GB10 nodes have one GPU each, so N GPUs are N nodes; the only
GH200 is the login node, so GH200 runs are started there without Slurm. Tested 2026-10-21 with
`jobs/squaretop/run_em_les.sh` (test/em_les, 40x40x40, 10 min, no CPU reference), all SUCCESS with no NaN:
1 GH200 (8.4 ms/step); 1 GH200 + one PnetCDF quilt server, wrfout bit identical to the unquilted run; 1 GB10
(9.4 ms/step); 2 GB10 on 2 nodes (11.8 ms/step). From the same `wrfinput_d01`, GB10 vs GH200 and 1 vs 2 GPUs (1x2) differ
by at most about 2e-3 in U/W/T after 10 min; the 1-vs-2 difference is the same size on one GH200 with 2 ranks.
`ideal.exe` must run on one rank for such comparisons: em_les draws its random initial theta perturbation per patch,
so a 2-rank `wrfinput_d01` differs from the 1-rank one and the turbulent runs then differ at O(1).

**Managed memory is load-bearing.** The build uses `-gpu=mem:managed`; all WRF state lives in
managed allocations and host↔device movement is by page fault. Unported (host) physics simply
works — it faults pages back. Do not add `!$acc declare create` to data the host also writes
between kernels: that creates a *second*, separate device copy and the kernel reads stale data
(this exact bug produced `CUDA_ERROR_LAUNCH_FAILED` in the LW port).

## 2. Configure

```bash
./configure          # choose 86 (NVHPC OpenACC GPU, dmpar), nesting 1
```

### How the GPU target and the MPI link flags get into `configure.wrf`

The NVHPC OpenACC GPU menu entry (currently option 86 for dmpar) is one stanza for every machine. What differs
between machines comes from three environment variables, set by `run/environment_<machine>.sh`, which
`./configure` writes into `configure.wrf` as literal text:

| variable | meaning | Derecho | Casper | MedicineBow | SquareTop |
| --- | --- | --- | --- | --- | --- |
| `WRF_GPU_ARCH` | GPU target: `a100`, `a30`, `v100`, `l40`, `a6000`, `r6000`, `t4`, `h100`, `gh200`, `gb10` or `portable` (device code `-gpu=...,ccXX` and the default host `-tp`) | `a100` | from the caller, default `v100` | from the caller, default `h100` | from the caller, default `gb10` |
| `WRF_GPU_TP` | optional host CPU override, `-tp=<value>` (`nvfortran -help -tp` lists them); empty = the default of `WRF_GPU_ARCH` | empty (`zen3`) | empty | `znver4` (all but `t4`) | empty (`gb10` / `grace`) |
| `WRF_MPI_LDFLAGS` | extra MPI link flags, written to `LDFLAGS_LOCAL` | `-L$WRF_MPI_GTL -lmpi_gtl_cuda -Wl,-rpath,$WRF_MPI_GTL` (Cray MPICH) | empty (Open MPI) | empty (HPC-X Open MPI) | empty (HPC-X Open MPI 5) |

How it works:

1. `arch/configure.defaults` (the OpenACC stanza) has the placeholders `CONFIGURE_WRF_GPU_ARCH`,
   `CONFIGURE_WRF_GPU_TP` and `CONFIGURE_WRF_MPI_LDFLAGS`, and one `ifeq` block per target that sets `GPU_TP`,
   `GPU_TARGET` and, for `h100` and `gh200`, the per-file register caps (`REGCAP_*`).
2. `arch/Config.pl` replaces the placeholders with the values of the shell that runs `./configure`. It stops,
   and removes any older `configure.wrf`, when `WRF_GPU_ARCH` is unset or not one of the eleven targets, or when
   `WRF_MPI=cray-mpich` and `WRF_MPI_LDFLAGS` lacks `-lmpi_gtl_cuda`.
3. `configure.wrf` then holds, for example on Derecho,

   ```
   WRF_GPU_ARCH    =       a100
   WRF_GPU_TP      =
   LDFLAGS_LOCAL   =       -L/opt/cray/pe/mpich/8.1.32/gtl/lib -lmpi_gtl_cuda -Wl,-rpath,/opt/cray/pe/mpich/8.1.32/gtl/lib
   ```

   A variable set in a makefile takes precedence over the environment, so `make` ignores any `WRF_GPU_ARCH` in
   the shell: a rebuild in a fresh shell, or one with another value exported, builds the same target. To change
   the target, source the environment again, `./clean -a` and run `./configure` again.

Why the MPI link flags are needed: the halo exchange passes GPU buffers straight to MPI. Cray MPICH accepts GPU
pointers only when its GPU transport layer (`libmpi_gtl_cuda`) is linked into `wrf.exe` and
`MPICH_GPU_SUPPORT_ENABLED=1` is set at run time (the environment file sets both); without the library MPICH
reads device pointers as host memory and crashes. The stanza compiles through `mpif90`, which does not add it.
Open MPI is CUDA-aware through its own libraries and needs no extra flags. (Before phase 51 this line was added
to `configure.wrf` by hand with `sed` after every `./configure`.)

On Derecho a fresh `./configure` under `environment_derecho.sh` gives the same compiler, GPU, `-tp`, MPI-link,
CPP and library flags as the frozen production file `real_case_multires_derecho_build/provenance/configure.wrf.a100_derecho_craympich`
(26 build variables compared with `make`, 2026-10-21), so it builds the production binary's flags.

`./configure` also takes the MPI compiler wrappers (`mpif90`, `mpicc`) from the loaded MPI module and
`PNETCDFPATH` from `$PNETCDF`, so under `environment_derecho.sh` it names the cray-mpich PnetCDF. The `portable`
target keeps a generic CPU (`-tp=px`) and combined cc70/cc80 device code for V100/A100; never time it.

Everything that used to need hand-patching after `./configure` is generated (the switch block lives in
`arch/configure.defaults`; the GPU and MPI values, the netcdf `lib64` path and the `-lnetcdf` detection fix live
in `arch/Config.pl` and `configure`). After any configure, verify rather than patch:

```bash
grep -E '^(WRF_GPU_ARCH|WRF_GPU_TP|LDFLAGS_LOCAL) ' configure.wrf   # the values of your machine
grep 'lnetcdff -lnetcdf' configure.wrf                               # BOTH libraries on the link line
```

If the netcdf check fails on a future WRF version bump, the reference is
`phase0/configure.wrf.known-good-v100`. `external/io_netcdf/makefile` carries its own
`-L$(NETCDFPATH)/lib64` in-tree.

### 2a. Setting up a new machine

A new machine needs an environment file and a GPU binder; `arch/` changes only for a GPU that is not one of the
eleven targets.

1. Copy the closest environment file (`run/environment_derecho.sh` for Cray MPICH, `run/environment_casper.sh`
   or `run/environment_medbow.sh` for Open MPI; `run/environment_squaretop.sh` for aarch64) to `run/environment_<machine>.sh` and set in it:
   - the modules: NVHPC (25.9 is the tested version), CUDA 12.9 where it is a separate module, the MPI, netCDF
     and PnetCDF built with that NVHPC and MPI, and `NETCDF`/`PNETCDF` pointing at them;
   - `WRF_GPU_ARCH` (default for the machine's GPU, checked against the allowed values as in the Casper file);
   - `WRF_GPU_TP` when the host CPU is not the default of that target (for example `znver4` for AMD Zen 4,
     `sapphirerapids` for Intel Sapphire Rapids);
   - `WRF_MPI` and `WRF_MPI_LDFLAGS`: for Cray MPICH, `MPICH_GPU_SUPPORT_ENABLED=1` and
     `WRF_MPI_LDFLAGS="-L<cray-mpich>/gtl/lib -lmpi_gtl_cuda -Wl,-rpath,<cray-mpich>/gtl/lib"`
     (`<cray-mpich>` is the root of the loaded `cray-mpich` module); for Open MPI or HPC-X, `WRF_MPI_LDFLAGS=` empty;
   - the build switches and run-time settings of the other files (`PNETCDF_QUILT=1`, `NETCDF_classic=1`,
     `WRFIO_NCD_LARGE_FILE_SUPPORT=1`, `WRF_HYDRO=0`, `NVCOMPILER_ACC_POOL_THRESHOLD=100`, the library paths on
     `LD_LIBRARY_PATH`, `ulimit -s unlimited`), and `wrf_mpiexec` for the machine's launcher.
2. Copy a binder (`run/gpu_bind_a100_derecho.sh` for PBS + Cray MPICH, `run/gpu_bind_<arch>_casper.sh` for
   PBS + Open MPI, `run/gpu_bind_<arch>_medbow.sh` for Slurm + Open MPI) to `run/gpu_bind_<arch>_<machine>.sh` and check that it maps each compute rank to its own GPU (4b).
3. Build: `source run/environment_<machine>.sh`, `./configure` (option 86), check the three lines above, then 3.
4. Re-measure `NVCOMPILER_ACC_POOL_THRESHOLD` (4e) on GPUs with more than 40 GB.

A new GPU type (another compute capability) is one more `ifeq` block in the stanza and one more value in the list
that `arch/Config.pl` accepts.

## 3. Build

```bash
./compile -j 1 em_les > compile.log 2>&1
```

**`-j 1` is mandatory for a full build.** WRF's build races on `.mod` files at `-j > 1`
(`NVFORTRAN-F-0004-Unable to open MODULE file ...`). Incremental single-file rebuilds are safe
to run in parallel with nothing.

**Derecho production build.** `real_case_multires_derecho_build/build_a100.pbs` (CPU node, `develop`
queue, about 75 min) does `./clean -a`, copies the frozen configuration for the loaded MPI, compiles
`em_real` with `-j 1`, runs the checks of 3a plus an `ldd` check of the linked MPI, and stages the one
binary into all 7 arms (`stage_bins.sh`; an arm holding `HOLD_BINARY` is skipped):

```bash
qsub real_case_multires_derecho_build/build_a100.pbs                  # Cray MPICH (default)
qsub -v WRF_MPI=openmpi real_case_multires_derecho_build/build_a100.pbs   # Open MPI fallback
```

| `WRF_MPI` | frozen `configure.wrf` | linked MPI |
| --- | --- | --- |
| `cray-mpich` | `provenance/configure.wrf.a100_derecho_craympich` | `libmpi_nvidia` + `libmpi_gtl_cuda` |
| `openmpi` | `provenance/configure.wrf.a100_derecho` | Open MPI `libmpi` |

The two frozen files differ only in `PNETCDFPATH` and `LDFLAGS_LOCAL` (2). `bin/build.ok` records
`WRF_MPI`. The source tree is `build/WRFV4.8.0`, and `provenance/SOURCE_REFRESH.txt` must assert that
every tracked model source is byte identical to the repository HEAD before a build.

### 3a. VERIFYING the build — rc=0 is NOT a build check

Three independent things have each produced a "successful" build that was broken:

1. **The makefile swallows NVVM backend failures** (`Error 2 (ignored)`), so `./compile`
   returns 0 with no object produced. An NVVM failure is neither an `NVFORTRAN-S-` nor `-F-`
   diagnostic, so grepping severities also misses it.
2. **The build passes `-w`**, which hides warnings that matter — e.g. `NVFORTRAN-W-1054`
   (module variable used in an acc routine without `declare create`), which means the device
   code reads garbage while compiling "clean".
3. **A partial link can still produce an exe** — a wrf.exe ~6 MB smaller than usual came from
   a `libwrflib.a` missing the entire phys directory.

So after every build, check ALL of:

```bash
grep -cE 'NVVM|nvvmCompileProgram|Error 2 \(ignored\)' compile.log   # MUST be 0
ls -l phys/module_ra_rrtmg_sw.o phys/module_ra_rrtmg_lw.o           # objects EXIST
ls -l main/wrf.exe main/ideal.exe                                    # exes exist; wrf.exe ~78 MB
```

For any change to an OpenACC file, also recompile that one file by hand **without `-w`** and
require zero `NVFORTRAN-W` (the command line is in `phase0/SESSION_2026-08-05_HANDOFF.md` §5).

### 3b. WRF-Hydro build (separate `wrf_hydro.exe`)

The coupled WRF/WRF-Hydro executable is a second build of the same source; the GPU port of the hydro routing and of
the Noah-MP / Noah LSM hydro exchange (phase 49) is compiled only into it.

```bash
export WRF_GPU_ARCH=a100; source run/environment_derecho.sh
export WRF_HYDRO=1                  # after the environment file, which sets WRF_HYDRO=0
./configure                         # option 86; ENVCOMPDEFS gets -DWRF_HYDRO
cp hydro/arc/macros.mpp.linux.nvhpc_openacc hydro/macros   # replaces the CPU macros configure wrote
cp hydro/arc/Makefile.mpp hydro/Makefile.comm
./compile -j 1 em_real > compile.log 2>&1
grep -E 'mpif90.*-DWRF_HYDRO.*-acc=gpu' compile.log | head -1   # hydro library compiled with the GPU flags
nm main/wrf.exe | grep -ci wrf_drv_hydro                        # non-zero
```

`hydro/arc/macros.mpp.linux.nvhpc_openacc` carries the A100 flags (`-tp=zen3`, `cc80`) and Derecho's NetCDF paths;
edit them for another GPU. It drops upstream's `.IGNORE:`, so a hydro compile error stops the build. Production:
`real_case_multires_derecho_build/bin_hydro/wrf_hydro.exe`, built by
`diagnostics/phase50_integration_20261021/infra/build_hydro.pbs` from the frozen `configure.wrf` with `-DWRF_HYDRO`.
At run time, `HYDRO_GPU_FORCE_HOST=1` runs the original host routing code; `rt_option = 2` always runs on the host.

### 3c. CFBM build (`ifire = 1`, phase 60)

The Community Fire Behavior Model (`phys/fire_behavior`) is compiled into `wrf.exe` only when `WRF_CFBM=1` is set at
configure time; its GPU port is on branch `phase61_integration` (not installed as production, not merged, not in a release
tag) and was tested on A100 only. WRF's CMake route (`-DENABLE_CFBM=ON`, `doc/README.cfbm`) carries no OpenACC/GPU
flags.

```bash
export WRF_GPU_ARCH=a100; source run/environment_derecho.sh
export WRF_CFBM=1                   # ./configure adds -DWRF_CFBM to ENVCOMPDEFS (registry and cpp)
./configure                         # option 86, nesting 1
./compile -j 1 em_real > compile.log 2>&1
grep -c 'DWRF_CFBM' compile.log     # non-zero; CFBM objects are archived into libwrflib.a before frame/
```

Without `WRF_CFBM=1` the build is unchanged (same `configure.wrf`, same compile lines), and an `ifire = 1` run stops
with the upstream message "CFBM requires compilation with CMake".

Run: `ifire = 1` in `namelist.input` and a `namelist.cfbm` in the run directory (example in `doc/README.cfbm`).
Requirements (each stops the run when not met, except `interval_output`, which is not checked): Lambert conformal
projection (`MAP_PROJ = 1` in wrfinput), one fire domain, CFBM `dt` equal to the WRF dt, CFBM `num_tiles`/
`tile_strategy` equal to WRF's, `restart_interval = -1` in `namelist.cfbm` (CFBM restart files follow the WRF restart
alarm), `interval_output` a positive multiple of dt. WRF's dt/dx check
(default `reasonable_time_step_ratio` 6 s/km) applies to Lambert input; the 50 m test case (dt 0.5 s) sets
`reasonable_time_step_ratio = 11` in `&domains`.
Fuel moisture (`fmoist_run`) needs surface physics (T2, PSFC > 0). Run-time switches (environment, read once, logged
per rank in rsl.out): `WRF_CFBM_HOST=1` runs all of CFBM on the host (the original code); `WRF_CFBM_HOST_LS`,
`WRF_CFBM_HOST_PHYS`, `WRF_CFBM_HOST_COUPLING`, `WRF_CFBM_HOST_HALO`, `WRF_CFBM_HOST_OUTPUT` put one group on the
host. Gates, timing and limits: [README.GPU.md](README.GPU.md) section "Phase 60".

## 4. Running — the two things that silently void a run

### 4a. `LD_LIBRARY_PATH` needs lib64 too

```bash
export LD_LIBRARY_PATH=$NETCDF/lib:$NETCDF/lib64:$LD_LIBRARY_PATH
```

Without `lib64` the exe dies at load with **exit code 127** and no error text in rsl.

### 4b. EVERY multi-rank run must go through a GPU binder

`run/` holds one environment file per machine and one binder per machine and GPU. Every binder works on
one node or several (local rank r of `WRF_NGPU` compute ranks gets GPU r of its own node; an extra last
local rank is the quilt server on GPU 0) and refuses to start on a node whose GPU is a different model.

| machine | environment | binders |
| --- | --- | --- |
| Derecho | `run/environment_derecho.sh` (same as `real_case_multires_derecho_build/environment.sh`) | `run/gpu_bind_a100_derecho.sh` |
| Casper | `run/environment_casper.sh` (set `WRF_GPU_ARCH=v100\|a100\|l40\|h100` first; Open MPI 5.0.8) | `run/gpu_bind_v100_casper.sh`, `run/gpu_bind_a100_casper.sh`, `run/gpu_bind_l40_casper.sh`, `run/gpu_bind_h100_casper.sh` |
| MedicineBow | `run/environment_medbow.sh` (set `WRF_GPU_ARCH=h100\|l40\|a30\|a6000\|r6000\|t4` first; HPC-X Open MPI 4.1.7) | `run/gpu_bind_{h100,l40,a30,a6000,r6000,t4}_medbow.sh` |
| SquareTop | `run/environment_squaretop.sh` (set `WRF_GPU_ARCH=gb10\|gh200` first; HPC-X Open MPI 5) | `run/gpu_bind_gb10_squaretop.sh`, `run/gpu_bind_gh200_squaretop.sh` |

```bash
source run/environment_<machine>.sh
export WRF_NGPU=4                                    # GPUs per node used by compute ranks
wrf_quilt_setup 8 4 namelist.input                   # optional: quilt I/O servers (Casper: one node only)
wrf_mpiexec $WRF_NRANKS $WRF_RANKS_PER_NODE run/gpu_bind_<arch>_<machine>.sh ./wrf.exe
```

The case directories (`real_case_*`) carry their own copies, `environment.sh` and `gpu_bind_pbs.sh`, used the same way:

```bash
source <case>/environment.sh
wrf_mpiexec <total ranks> <ranks per node> <case>/gpu_bind_pbs.sh ./wrf.exe > wrf.log 2>&1
```

| `WRF_MPI` | what `wrf_mpiexec` runs |
| --- | --- |
| `cray-mpich` | PALS `mpiexec -n N --ppn P --cpu-bind core <binder> ./wrf.exe` (the environment propagates to every rank) |
| `openmpi` | `mpiexec -x <run-time variables> --bind-to core --map-by slot` (one node) or `ppr:P:node` (several) `-n N <binder> ./wrf.exe` |

It also exports `WRF_PPN=P` and refuses to start a binary linked against the other MPI.
`gpu_bind_pbs.sh` gives local rank r of `WRF_NGPU` compute ranks GPU r; an extra last local rank is
the quilt server and shares GPU 0. It takes the local rank from `OMPI_COMM_WORLD_LOCAL_RANK` (Open
MPI) or `PALS_LOCAL_RANKID` (Cray MPICH). Under PALS it reads the GPU list from the node's own
`nvidia-smi`: PALS forwards the launch node's `CUDA_VISIBLE_DEVICES` (GPU UUIDs) to every node, and on
the second node those name GPUs that do not exist ("no CUDA-capable device is detected", job 7665781).

On Casper use `run/environment_casper.sh` and `run/gpu_bind_<arch>_casper.sh` as above. They replace
`phase0/gpu_bind.sh`, which mapped local rank r to physical GPU r and so could drive another job's GPUs on
a shared 8-GPU node; the `run/` binders use only the GPUs PBS gave the job.

**This build has no internal binding**
(the `acc_set_device_num` block in `module_wrf_top.F` is behind `#ifdef _ACCEL`, which is not
defined), so without the wrapper **all ranks share GPU 0**. Measured cost of forgetting it:
2.8× slower (205.8 vs 72.3 s radiation calls), with `nvidia-smi` showing one GPU at 32 GB and
the rest at 9 MiB. It voided a whole session of measurements once. Check `nvidia-smi` early in
any long run: all GPUs should show similar memory.

### 4c. PBS templates

**Derecho, 4 x A100.** A Derecho GPU job is allocated a **whole 4-GPU node whatever it asks
for**, so any GPU job there holds the node privately — which is why the phase-14/15/16 A/B
measurements are trustworthy without a separate exclusivity check. The working scripts are
`real_case_multires_derecho_build/build_a100.pbs` (build, on a CPU node in `cpudev` — nvfortran
emits cc80 without a GPU present) and each arm's `run_a100.pbs` / `run_7day.pbs` (run, in `gpu`).
Use them; the sketch is:

```bash
#PBS -A <GPU project code>
#PBS -q gpu
#PBS -l select=1:ncpus=64:mpiprocs=5:ngpus=4
source <case>/environment.sh
export WRF_NGPU=4
cd <rundir>
wrf_mpiexec 5 5 <case>/gpu_bind_pbs.sh ./wrf.exe   # 4 compute (2x2) + 1 quilting rank
```

Two nodes (8 A100, 1 km, 4x2): `#PBS -l select=2:ncpus=64:mpiprocs=5:ngpus=4`, then in the run directory
`wrf_quilt_setup 8 4 namelist.input` and `wrf_mpiexec $WRF_NRANKS $WRF_RANKS_PER_NODE <case>/gpu_bind_pbs.sh ./wrf.exe`
(`real_case_1km_derecho_8a100/run_a100.pbs`). `wrf_quilt_setup` puts one quilt I/O server on each node
(`nio_tasks_per_group` = nodes, `MPICH_RANK_ORDER` with `MPICH_RANK_REORDER_METHOD=3`, because WRF makes the last
ranks the servers) under Cray MPICH, and leaves the run unquilted under Open MPI. At 1 km each server holds about
2.85 GB of a history frame, so this needs the 64-bit quilt buffer (phase 21); without it the servers abort with
`Possible 32-bit overflow on output server`, and adding servers does not help (WRF caps them at `nproc_y`).

On Derecho add `#PBS -l job_priority=premium` (charge factor 1.5) to shorten queue waits; it cannot
be changed with `qalter` once a job is queued.

The quilting rank shares the first compute GPU — it still needs a CUDA context in this
managed-memory build.

**Casper, 4 ranks / 4 V100.**

```bash
#PBS -q casper
#PBS -l select=1:ncpus=5:mpiprocs=5:ngpus=4:mem=200GB:gpu_type=v100_8way
export WRF_GPU_ARCH=v100
source <repo>/run/environment_casper.sh
export WRF_NGPU=4
cd <rundir>
wrf_quilt_setup 4 4 namelist.input              # 4 compute ranks + 1 I/O server
wrf_mpiexec $WRF_NRANKS $WRF_RANKS_PER_NODE <repo>/run/gpu_bind_v100_casper.sh ./wrf.exe
```

Queue notes: CPU-only queues cannot reach the GPU nodes; GPU jobs charge to the GPU project
code. RRTMG runs need `ozone_plev.formatted`, `CAMtr_volume_mixing_ratio*` etc. linked into the
run directory or WRF aborts with `FIO-F-209` before step 1.

### 4d. YSU device malloc heap — no longer needed

Binaries built after commit `7e0c0d89f` keep `bl_ysu_col`'s automatic arrays in a pre-allocated
device pool (`phys/module_ysu_gpu_workspace.F`), so YSU makes no device allocation and
`NVCOMPILER_ACC_CUDA_HEAPSIZE` needs no raising for it (the run scripts still set 1-4 GiB; harmless).
Before the pool, exceeding the 8 MiB default device heap aborted with
`cuStreamSynchronize returned error 719 (CUDA_ERROR_LAUNCH_FAILED)`, which names neither YSU nor the
heap (CUDA-GDB shows `DEVICE FORTRAN AUTO ALLOCATION FAILED (USE NVCOMPILER_ACC_CUDA_HEAPSIZE)`).
If a PBL kernel ever fails with error 719 again, that is the mechanism. The pool's `bl_ysu.F90`
half is `phys/physics_mmm/bl_ysu.F90`. History and measurements: README.GPU.md.

### 4e. `NVCOMPILER_ACC_POOL_THRESHOLD` — required at 1 km

Under `-gpu=mem:managed`, `advect_scalar_pd` and `horizontal_diffusion_s` allocate large automatic
scratch arrays on every call. While the NVHPC runtime's memory pool serves them their pages are
already on the GPU; at 1 km on A100 40 GB the run's footprint (~31 GB) is above the pool's default
threshold, so from step 4 the pool returns them to `cuMemAllocManaged`/`cuMemFree` and every
kernel first-touches fresh pages. On the phase-18 HEAD binary (job 7602402):

| threshold | default | 80 | 90 | 95 | 100 | 200 |
|---|---:|---:|---:|---:|---:|---:|
| 1 km ordinary s/step | 3.462 | 1.196 | 1.195 | 1.196 | 1.197 | 3.462 |
| peak GPU memory, GB of 40 | 31.3 | 31.4 | 31.4 | 31.5 | 32.7 | 31.3 |

Output is byte-identical for every value, 200 is silently ignored, 2.5 km gains -0.82% and 5 km
nothing. Production sets **100** in the shared `environment.sh`; `wrf_mpiexec` forwards it to every rank.
The variable is undocumented; the threshold is a share of device memory, so re-measure on any
other GPU (`real_case_multires_derecho_build/README.md`, "GPU memory pool").

### 4f. PnetCDF output (`io_form = 11`): set `nocolons = .true.`

With `nocolons = .false.` (the WRF default) a restart run opens `wrfrst_d01_<date>_HH:MM:SS`; PnetCDF/MPI-IO cannot open
a name with colons ("NetCDF error: Unknown error in file operation"), while the PnetCDF writer had produced
`wrfrst_d01_<date>_HH_MM_SS`. All Derecho run namelists carry `nocolons = .true.` in `&time_control` since 2026-10-09
(phase 32); the restart is then read and a continuation is bitwise identical to the continuous run. The setting also
renames serial-netCDF outputs (`io_form = 2`, e.g. the coastal `wrfverify` files) from colons to underscores; contents
are unchanged.

## 5. Correctness gates

```bash
bash phase0/harness/regress_correct.sh <label> <path/to/wrf.exe> <path/to/ideal.exe>
```

Runs six cases: `dry1step dry100 kesshort kessler radshort radcloud` (100³, 4 ranks, bound).
How to read them — **the PASS/FAIL word is not the signal**:

- The four non-radiation cases must reproduce the current reference vector EXACTLY for any
  order-preserving change.
- `radshort`/`radcloud` print FAIL against a stale 1e-6 tolerance regardless; judge them by
  diffing **all ~74 per-field rows against the PREVIOUS step's own gate log**, not against a
  remembered vector (a stale reference vector in the handoff once made a correct change look
  like a regression for a whole step).
- Once a change moves arithmetic onto the device, bit-identity is impossible (FMA contraction);
  the bar becomes magnitude: ~1e-12 relative is noise, near 1e-6 on radiation fields is a
  defect. SWDOWN's agreement with the independent host reference (~1e-5) is the anchor.

**Known blind spots of the gates** (things they cannot catch, learned the hard way):
uniform-surface cases hide per-column scalar bugs (`tbound`); 100³ gives ncol=50, so
launch-shape bugs that need ncol≈200 pass the gates and crash at 400³ — **smoke-test any
launch-shape change at 400³**; and RAINNC is identically zero in some cases, so those paths are
simply not exercised.

### 5a. Noah-MP options that must stay on the CPU path

**VIC surface runoff (`opt_runsrf = 6`) does not work on the GPU and must stay on the CPU path.**
`NoahmpGpuCapable` returns false for it, so every tile with `opt_runsrf = 6` runs host Noah-MP.

Reason: the upstream VIC formula (`RunoffSurfaceVicMod.F90`) is ill-conditioned in single precision.

    RunoffSurface = Inflow*dt - SoilMoistTopMax + SoilMoistTop + SoilMoistTopMax * X**(1+b)
    X = 1 - (WaterDepthInit + Inflow*dt) / WaterDepthMax

`SoilMoistTopMax` and `SoilMoistTop` (water held in the top two soil layers) are ~0.1-0.2 m, while the
runoff they produce is ~4e-8 m per step: the result is the difference of numbers ~10^6 times larger than
itself. One fp32 ULP of a 0.1 m term is 7.45e-9 m, i.e. ~20% of the answer, so any 1-ULP difference in
`X**(1+b)` becomes a 10-100% difference in the runoff. The GPU's `powf` (CUDA) and the host's (nvfortran
x86) differ by 1 ULP in ~6% of inputs, so the GPU cannot reproduce the host VIC runoff, and the port
cannot fix this without changing the science formula (an algebraic rewrite or fp64 for this expression).

Measured (land5km_wet, phase 20):
* one step from identical inputs: GPU-host surface-runoff difference = 33% of the VIC option's own
  effect (median 10% per cell, max 944,004,843 ULP); soil moisture differs in 8,279 columns (121 ULP);
* the differences are unbiased (50.7% GPU > host, mean ~0), occur only in columns with water reaching
  the soil, and are spread over all 12 soil types - the signature of rounding, not of a wrong
  parameter;
* 48 h against the ifort CPU reference: VIC subsurface runoff (UDROFF) error is 2.27x its own 1-ULP
  chaos floor, the only field of any option above 1.26x.

Detail and all other runoff options: README.GPU.md "Noah-MP runoff options on land" and
`diagnostics/phase20_noahmp_runoff_20260929/RESULTS.md`.

## 6. Measuring performance

Protocol that survives this cluster's variability:

- **Never compare timings across jobs.** Node-to-node variation once manufactured a convincing
  +9.1% regression that did not exist. Run both binaries **A-B-B-A interleaved in ONE job on
  ONE node**, and read A1-vs-A2 / B1-vs-B2 first — that spread is the noise floor; only a gap
  larger than it is real. Template: `phase0/rad_ab_sw45.pbs`; the phase-18 harness is
  `diagnostics/phase18_full_optimization_20260923/measure/ab/ab_job.pbs` (palindrome, any number of
  `bin:` / `nml:` / `env:` arms, whole-wrfout identity check). Every phase-14/15/16 number in
  README.GPU.md §0 was taken this way; phase 15 action 3's two clean passes both returned 0.17637, a
  repeat span of zero at five decimal places, against an effect of 0.0418.
- **A race can pass a single comparison by luck.** Since phase 16 the comparison set also
  includes **candidate against itself**, and an A-vs-A control so that a null result cannot be
  the test failing to detect anything. That is what caught stage 2b: two runs of the same
  binary differed in 57 variables.
- **`WRF_PROF_SYNC=1` before trusting any per-section timer on an async binary.** It drains the
  device at every clock read. On a binary with zero `async` clauses, drain ON and OFF agree to
  +0.12% on the total, which is what makes the instrumented numbers comparable across the async
  port. `diagnostics/phase16_async_overlap_20260919/STAGE0_RESULTS.md`
- Parse `rsl.out.0000`'s `Timing for main` lines and split ordinary from radiation steps by
  magnitude. Record peak GPU memory per device from `nvidia-smi` — an unbalanced pattern means
  the binding failed.
- `radt` is in **minutes**. At `radt=5` and `dt=40` s, radiation fires every 7.5 steps, which is
  the split used throughout README.GPU.md §0.
- **Size work with time, rank causes with faults.** Phase 13 measured a group accounting for
  55.3% of GPU page faults and got 3.6% of runtime for it. Phase 14 saw the reverse: the five
  ported routines gave up 0.10589 s of their own cost and the step fell 0.15981 s, because the
  host loops had been dragging pages the next kernel dragged back. Page-fault rankings predict
  direction, not magnitude, in either direction.
- **`-Minfo` cannot settle whether a data clause fires.** "implicit copyout(...) [if not already
  present]" is decided at runtime. Only an `NVCOMPILER_ACC_TIME` dump, with the previous binary
  as the control, answers it — that is how phase 14 proved the `rfield`/`rscalar` staging moved
  zero bytes and how phase 15 proved an unbounded `copy` on three `IF(PRESENT(...))` arrays
  never fires.
- **Time every refactor, including "pure enabling" ones.** A bit-identical gate says nothing
  about cost: three enabling commits once stacked into a 2.8× radiation-call regression before
  anything was timed.

Historical reference numbers (Casper, 400³/4 ranks, per radiation call): host everything 87.8 s
→ LW ported 72.9 s → SW ported (`91d9da6`) **68.3 s**; ordinary step ~0.48 s. These predate the
RRTMG column port and the A100 move; README_Current_States.md is the current picture.

## 7. Where the detail lives

[project_docs/DEVELOPMENT_HISTORY.md](project_docs/DEVELOPMENT_HISTORY.md) is the whole port in date order: what
was done, why, and what it measured, including every lever that was measured and rejected. Each step names its
evidence files; the detailed per-test records that remain are under `diagnostics/`, for example:

**Ordinary step:** `diagnostics/phase16_async_overlap_20260919/` (`PROBE_RESULTS.md` for what MPI idle is made of,
`STAGE2B_RESULTS.md` and `stage3/NOTES.md` for the two measured dead ends).

**Radiation:** `diagnostics/rrtmg_a100_changes_20260919/PROFILE_RESULTS.md` (the A100 profile and its addenda)
and the per-candidate `diagnostics/rrtmg_v100_port_20260917/candidates/*/RESULTS.md`.

**Porting another host routine:** `diagnostics/phase15_uvm_attrib_20260918/PORT_RESULTS.md` (profile with Nsight,
resolve the unified-memory fault instruction pointers to source lines, port what the faults name) and
`diagnostics/phase14_hotspot_20260917/PORT_REPORT.md` (the same method one phase earlier).

- `project_docs/reviews/UNIVERSAL_PORT_GATE.md` — what a port must prove before it lands.
- `git log` — each commit message carries its design rationale, its measurement, the repeat
  span it was judged against, and the defects found. That is the primary record; these files
  summarise it.
