# Phase 17: the shared A100 build for every multi-resolution arm

One executable serves all nine arms. `e_we`, `e_sn` and `dx` are run-time namelist values, so a
single `wrf.exe` runs 5 km, 2.5 km and 1 km at 1, 2 and 4 GPUs. **If the arms ever run different
executables, neither the scaling comparison nor the resolution comparison means anything**, so
the hash travels with the binary and every run script verifies it before launching.

## What the source tree is

`build/WRFV4.8.0` is produced by `refresh_sources.sh`. It starts as a byte copy of the phase-13
private tree (`real_case_5km_derecho_4a100/build/WRFV4.8.0`, frozen at commit `0f8242fcc`, known
to build and run on A100) and then replaces every `.F`/`.F90` file that differs between
`0f8242fcc` and the repository HEAD with `git show HEAD:<path>`. That is 14 files — the phase-14,
phase-15 and phase-16 ports plus the RRTMG SW/LW column work. The script then asserts that every
tracked model source in `dyn_em/`, `phys/`, `share/`, `frame/`, `main/` and
`external/RSL_LITE/` is byte-identical to HEAD, and writes the whole thing to
`provenance/SOURCE_REFRESH.txt`. `build_a100.pbs` refuses to compile without that manifest.

Deliberately **not** refreshed: `Makefile`, `arch/configure.defaults` and `configure.wrf` (build
configuration — the frozen `provenance/configure.wrf.a100_derecho` is copied over `configure.wrf`
by the build job anyway), and `run/*.TBL`, `run/namelist.input`, `test/`, `var/test/` (run-time
data and fixtures, not compiled).

Inherited property, stated rather than fixed: `external/fftpack/fftpack5/*.f90` (87 files) are
tracked in the repository but absent from the phase-13 private tree, which nonetheless built and
ran. They are not restored, because restoring source the verified build did not contain would
change the build rather than reproduce it.

## Order of operations

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build
bash refresh_sources.sh      # ~1.5 GB copy, then 14 file replacements and the HEAD assertion
qsub build_a100.pbs          # compiles on a CPU node, verifies, and runs stage_bins.sh
```

`build_a100.pbs` keeps every check the phase-13 build job had, and they are there because each
one has caught a broken "successful" build before: NVVM failures the makefile swallows, a missing
`phys/` half of `libwrflib.a`, a `cc70` fatbin in an A100 build, an unresolved shared library.
See README.GPU.md §3a.

`stage_bins.sh` copies the binary into all nine arms, **including the three 5 km ones**. That is
deliberate: re-running 5 km on this binary is what makes 5 km → 2.5 km → 1 km a comparison of
resolution rather than of build. The published phase-13 5 km numbers (1.00787 s/step on 4×A100,
job 7499011) were taken on the OLD binary, sha256 `9c35494e…` at commit `0f8242fcc`, before
phases 14, 15 and 16 — **they are not comparable to anything produced here** and the ordinary
step alone has since fallen 64.98% at 250×250×60.

## What this has not established

Nothing here has been built or run. The tree, the scripts and the checks exist; no job has been
submitted.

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
`environment.sh` is a symlink to it) and forwarded to every rank by `mpiexec -x
NVCOMPILER_ACC_POOL_THRESHOLD` in each arm's `run_7day.pbs` and `run_a100.pbs`. Any job that sources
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
