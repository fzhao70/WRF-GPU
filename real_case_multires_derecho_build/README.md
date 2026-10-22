# Shared A100 build for every Derecho arm

This folder builds the one `wrf.exe` that every Derecho run arm uses (ocean 5 / 2.5 / 1 km on 1-8 A100, and
the coastal arms). Grid size, `dx` and GPU count are run-time namelist settings, so a single executable serves all
of them. **If two arms run different executables, comparing them means nothing**, so the hash travels with the
binary and every run script checks it before launching.

## Current production

| item | value |
| --- | --- |
| binary | `wrf.exe` `f01e2f83` (installed 2026-10-21, build job 7899456, staged by `stage_only.sh` 7900267), `real.exe` `a034f8d5`; WRF-Hydro build `bin_hydro/wrf_hydro.exe` `db84adae` |
| what is in it | `53327d25` + phase 44 (MYJ PBL + surface layer, MYNN PBL, HAILCAST) + phase 46 WRF-Solar + phase 47 WRF-Fire and open-boundary advection + phase 48 LES NBA and 3-D Smagorinsky + phase 49 WRF-Hydro (branch `phase50_integration`; `rt_option = 2` on the host); `53327d25` = `08fc4a2a` + phase 42 PnetCDF quilt server writes io_form 2 output (repo 6cbce9c0f: `frame/module_quilt_outbuf_ops.F`, `frame/module_io_quilt_old.F`); `08fc4a2a` = `c42f4a4e` + phase 41 periodic_y edge rows of `compute_diff_metrics` on the GPU; `c42f4a4e` = `80e3ce08` + phase 39 analysis nudging on the GPU; `80e3ce08` = `54f923a7` + phase 38 C1; `54f923a7` = `b86d691f` + phase 37 CONUS scalar fix; `b86d691f` = `6432b880` + phase 33 spectral nudging on the GPU; earlier history in [README_Current_States.md](../README_Current_States.md) |
| source tree | `build/WRFV4.8.0` (per-file hashes of the last installs: `provenance/PHASE22_INSTALL.txt`, `provenance/PHASE23_INSTALL.txt`, `provenance/PHASE24_INSTALL.txt`, `provenance/PHASE25_INSTALL.txt`, `provenance/PHASE26_INSTALL.txt`, `provenance/PHASE27_INSTALL.txt`, `provenance/PHASE28_INSTALL.txt`, `provenance/PHASE31_INSTALL.txt`, `provenance/PHASE32_INSTALL.txt`, `provenance/PHASE34_INSTALL.txt`, `provenance/PHASE41_INSTALL.txt`, `provenance/PHASE42_INSTALL.txt`, `provenance/PHASE50_INSTALL.txt`) |
| previous builds | kept as `bin.<hash>/` and `build.<hash>/` (latest: `53327d25`) |
| WRF-Hydro build | `bin_hydro/wrf_hydro.exe`: the same source built with `WRF_HYDRO=1`, `-DWRF_HYDRO` in `ENVCOMPDEFS`, `hydro/macros` = `hydro/arc/macros.mpp.linux.nvhpc_openacc` and `hydro/Makefile.comm` = `hydro/arc/Makefile.mpp` (job 7899459, script `diagnostics/phase50_integration_20261021/infra/build_hydro.pbs`); `stage_bins.sh` does not touch it |
| install record | `diagnostics/phase50_integration_20261021/INSTALL_f01e2f83.md` (previous: `diagnostics/phase42_quilt_ioform2_20261015/INSTALL_53327d25.md`) |

## What is in this folder

Tracked in git:

| file | what it does |
| --- | --- |
| `build_a100.pbs` | clean build on a CPU node (`./clean -a`, frozen `configure.wrf`, `compile -j 1`), then every check: no NVVM errors, `sm_80` only, PnetCDF linked, the expected MPI linked (make's `Error N (ignored)` lines fail the build, except the `submodules` git line `Error 128 (ignored)` that every build logs); copies the binaries to `bin/` and **runs `stage_bins.sh`** |
| `stage_bins.sh` | copies `bin/` into every ocean arm `real_case_<res>_derecho_<n>a100/bin/`, skipping arms that contain a `HOLD_BINARY` file |
| `stage_only.sh` | re-runs all build checks on an already-built binary and stages it, without compiling |
| `refresh_sources.sh` | creates `build/WRFV4.8.0` from scratch: a byte copy of the phase-13 private tree updated to the repository HEAD, with a manifest (`provenance/SOURCE_REFRESH.txt`) that every tracked source equals HEAD |
| `environment.sh` | the shared Derecho environment (Cray MPICH default, Open MPI with `WRF_MPI=openmpi`, `NVCOMPILER_ACC_POOL_THRESHOLD=100`, `wrf_mpiexec`, `wrf_quilt_setup`); the arms' `environment.sh` are symlinks to it |
| `gpu_bind_pbs.sh` | rank -> GPU binder used by the arms (one A100 per compute rank; an I/O rank shares GPU 0) |
| `link_inputs.sh` | recreates the arms' `inputs/` and `run/` symlink folders |
| `provenance/` | frozen `configure.wrf` files (Cray MPICH and Open MPI) with their hashes, the source manifest and the install hash lists |

Not tracked: `build/`, `bin/`, `logs/`, the archived `bin.<hash>/`, `build.<hash>/`, and the run arms themselves
(`real_case_*_derecho_*a100/`, `real_case_coast_*`). The arms live only on Derecho scratch
(`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/`).

## How a new production binary is installed

The procedure used for `806196dd`, `46b9c755`, `a51ed82d`, `0db34dbe`, `87a91a8f`, `78e0a820`, `0493240f`, `6f31f38a`, `d2f854ed`, `6432b880`, `08fc4a2a`, `53327d25` and `f01e2f83`:

1. Keep the current production: `cp -a build build.<old hash>; cp -a bin bin.<old hash>`.
2. Copy the changed source files into `build/WRFV4.8.0` (the same files are committed in the repository; files in
   the `phys/noahmp` and `phys/physics_mmm` submodules go in as patches under `patches/`). Write their before/after
   hashes to `provenance/PHASE<n>_INSTALL.txt`.
3. Put a `HOLD_BINARY` file into every ocean arm, because `build_a100.pbs` stages automatically when it succeeds.
4. `qsub build_a100.pbs` (about 1.5 h, single core, `develop` queue).
5. Check the new `bin/wrf.exe` against the previous production: 5 km byte identity (ocean, coastal, glacier, Noah
   LSM, with repeats), 1 km 8 A100 byte identity with `history_interval = 20`, the 5 km ocean 7-day (43/43 vs the
   COMB2 reference) and the coastal 7-day (37/37), and a timing A/B.
6. When all pass: remove the `HOLD_BINARY` files, `bash stage_bins.sh` for the ocean arms, and copy `bin/` into
   the four coastal arms and the WUS arms (`real_case_wus_*`) by hand. Write the install record.

Traps:
* `bin/SHA256SUMS` lists `wrf.exe` **and** `real.exe`; a script that reads "the" hash from it must pick the
  `wrf.exe` line (`awk '$2=="wrf.exe"'`), or its hash check fails before WRF starts.
* The 1 km arms write history hourly, so a 20-minute run leaves only the t=0 frame: it cannot show a difference.
* `build_a100.pbs` takes a lock (`.job.lock`); a second build in this folder refuses to start.

## Choosing nproc_x and nproc_y

`nproc_x * nproc_y` must equal the number of GPU compute ranks (one per GPU; quilting I/O ranks
are not counted). The arms use 1x1, 2x1 and 2x2.

Measured (phase 18 N4, job 7582443; 5 km 250x250x60, 4xA100, S2 binary, palindrome A/B, same-arm
repeats bit identical; record in
`diagnostics/phase18_full_optimization_20260923/measure/ab/RESULT_N4_decomposition.md`):

| layout | mean step | vs 2x2 |
| --- | ---: | ---: |
| 2x2 | 0.29621 s | — |
| 4x1 (`nproc_x = 4, nproc_y = 1`) | 0.30632 s | +3.4% |
| 1x4 (`nproc_x = 1, nproc_y = 4`) | 0.31636 s | +6.8% |

Rule for other GPU counts:

1. Use the most square split: 6 GPUs 3x2, 8 GPUs 4x2, 12 GPUs 4x3, 16 GPUs 4x4.
2. A GPU count with no two-way split (a prime: 2, 3, 5, 7, ...) has only strips. Use
   `nproc_x = N, nproc_y = 1` — e.g. **7 GPUs: 7x1** — because splitting along x was the faster
   strip layout (+3.4% against +6.8%).
3. When two splits are equally square, put the larger factor in `nproc_x`.

Only 4 GPUs at 5 km has been measured. Rules 2 and 3 extrapolate the one strip comparison, so
re-measure at any other GPU count or resolution before a production run. The A/B harness
(`diagnostics/phase18_full_optimization_20260923/measure/ab/ab_job.pbs`, namelist-only `nml:` arms)
compares layouts at 4 GPUs on one node; it is hard-wired to 4 GPUs + 1 I/O rank, so a 7-GPU
comparison needs a two-node variant of it. More than 4 GPUs spans more than one Derecho node
(4 A100 per node), which adds inter-node halo traffic the 4-GPU measurement does not contain.

## GPU memory pool: `NVCOMPILER_ACC_POOL_THRESHOLD`

**Status: adopted 2026-09-25, value 100.** Set in the shared `environment.sh` (every arm's
`environment.sh` is a symlink to it) and forwarded to every rank by `wrf_mpiexec` (each arm's `run_a100.pbs` and `run_7day.pbs` launch
through it). Any job that sources
an arm's `environment.sh` (including the phase-18 A/B harnesses) now runs with it.

What it is. A run-time environment variable of the NVHPC OpenACC runtime (read when `wrf.exe`
starts; no rebuild). Its name is in `libaccdevice.so` of NVHPC 25.9, next to
`NVCOMPILER_ACC_POOL_ALLOC`, `_POOL_SIZE`, `_POOL_ALLOC_MAXSIZE`, `_POOL_ALLOC_MINSIZE`. **None of
these is described in the NVHPC compiler user guide or the OpenACC getting-started guide**, so its
default and its exact semantics are not documented. What follows is measured.

Why it matters here. Under `-gpu=mem:managed`, `advect_scalar_pd` and `horizontal_diffusion_s`
(`dyn_em/`) allocate large automatic scratch arrays on every call (~60 MB each per GPU at 1 km). While
the runtime's pool serves them, the pages are already mapped on the GPU. At 1 km with the default,
from step 4 the pool stops serving them: 3-5 -> 96 real `cuMemAllocManaged`/`cuMemFree` calls per
step, GPU kernels first-touch the fresh pages, and the ordinary step jumps from ~1.4 s to ~2.2 s.
(Trace analysis: `diagnostics/phase18_full_optimization_20260923/measure/nsys/n1_followup/`.)

Measured (4 x A100 40 GB, S2 binary, jobs 7583905 and 7585616, `measure/pool1km/`):

| run | peak GPU memory (of 40 GB) | default | `NVCOMPILER_ACC_POOL_THRESHOLD=95` |
| --- | ---: | --- | --- |
| 2.5 km, 62.5k columns/GPU | 19.4 GB (48%) | no jump | not measured |
| 1 km, 250k columns/GPU | 29.9 GB (73%) default / 31.7 GB (79%) with 95 | ordinary step 2.227 s | **1.387 s (−37.7%)**, output **bit identical** |

On the phase-18 HEAD binary (radiation rewrite + YSU N8, sha `1dc82e79`; jobs 7602400/01/02,
`diagnostics/phase18_full_optimization_20260923/measure/{ab,pool1km}/`):

| run | default | 80 | 90 | 95 | 100 | 200 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 km ordinary step (s) | 3.462 | 1.196 | 1.195 | 1.196 | 1.197 | 3.462 |
| 1 km mean step (s) | 3.549 | 1.281 | 1.284 | 1.282 | 1.281 | 3.547 |
| 1 km peak GPU memory (GB of 40) | 31.3 | 31.4 | 31.4 | 31.5 | 32.7 | 31.3 |
| 2.5 km mean step vs default | — | | | −0.82% | | |
| 5 km mean step vs default | — | | | +0.01% (noise) | | |

Every value is byte-identical to the default at 1 km, 2.5 km and 5 km. 200 behaves exactly like the
default: an out-of-range value is ignored, not clamped.

Reading (inference, consistent with the numbers, not documented): the value is a percentage of
device memory above which the pool stops keeping freed memory; the default lies between 48% and
73%.

Rule, for this GPU and **any other device**:

1. The threshold is a percentage of the device's memory, so the value needed changes with the
   device. What matters is the run's peak GPU memory as a fraction of the device total.
2. Measure the peak with the fix on: `nvidia-smi --query-gpu=memory.used --format=csv -lms 1000`
   during the first ~20 steps. The threshold must be above that fraction (1 km on A100 40 GB:
   79%, so 95 works).
3. On A100 40 GB, 80-100 all remove the jump at the same speed; 100 holds ~1.2 GB more at peak at
   1 km (32.7 vs 31.4-31.5 GB). Production uses 100.
4. **Do not use values above 100.** Measured: 200 is silently ignored and gives the default
   behaviour, i.e. the slow path, with no warning.
5. A device with more memory (e.g. 80 GB) puts the same run at a lower fraction, so the default may
   already suffice there; a device with less memory needs a higher value, or may not fit at all.
   Re-measure on every new device with `measure/pool1km/pool_ab.pbs` (default vs value, palindrome)
   and `pool_identity.pbs` (bit identity at a history write).
6. The code-level alternative that needs no variable: keep those scratch arrays allocated for the
   whole run (module scratch, as the YSU pool does), so no per-call allocation exists.
