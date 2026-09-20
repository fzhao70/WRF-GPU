# Phase 13 real case on 1 Derecho A100

Same case, same binary, same namelist as the other two Derecho A100 arms; only the GPU count
and the compute decomposition differ. The case exists because the Casper 4xV100 measurement of
this real case was slower than the Derecho CPU reference, and one candidate explanation was the
Casper V100 hardware rather than the port.

| | |
| --- | --- |
| GPUs used | **1 x A100 40 GB** (Derecho `deg*` node) |
| MPI ranks | 2: 1 compute (`1x1`) + 1 quilting (async I/O) rank |
| Account | `WYOM0247` (build and run) |
| Queue | `main` -> `gpu` for the run, `develop` -> `cpudev` for the build |
| Binary | built once in `real_case_5km_derecho_4a100`, staged here by `stage_bins.sh` |
| Target flags | `-tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed` |
| YSU device heap | `NVCOMPILER_ACC_CUDA_HEAPSIZE=4 GiB` (scaled with this arm's per-rank column count) |
| Timing window | 20 simulated minutes, **fixed** `time_step=40` s = 30 steps; first 3 dropped |
| Reference | Casper 4xV100, casper24, job 5950438: **1.15545 s/step** mean over the same window |

A Derecho GPU job is allocated a whole 4-GPU node whatever it asks for, so this arm holds the
node privately and leaves 3 A100s idle. `gpu_bind_pbs.sh` restricts each rank to one
device via `CUDA_VISIBLE_DEVICES`; the quilting rank shares the first compute GPU, exactly as
in the validated Casper layout, because it still needs a CUDA context for this managed-memory
build.

## Running

```bash
# once, in the 4-GPU case only -- it also stages the binary into the 2- and 1-GPU cases
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_5km_derecho_4a100
qsub build_a100.pbs

# then, in this case
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_5km_derecho_1a100
qsub run_a100.pbs
```

Each run job creates its own `runs/<jobid>/` directory, so no run can overwrite another's
products. The per-step statistics are printed at the end of `logs/run.<jobid>/job.log`.

## What is and is not controlled

Controlled: the model source (a byte copy of the Casper V100 private tree at commit
`0f8242fcc`; the eleven phase-13/YSU ported files were verified identical to the repository
HEAD before the copy), the compiler (`nvhpc/25.9`, the same physical install Casper uses), the
CUDA toolkit (pinned to 12.9, not nvhpc's 13.0 default), the namelist, the inputs (symlinked to
the same read-only files the Casper case used) and the timing statistic.

Not controlled, and therefore what this measures: the GPU (A100 cc80 vs V100 cc70), the host CPU
(`-tp=zen3` Milan vs `-tp=skylake`), the MPI (Derecho `openmpi/5.0.9` vs Casper
`openmpi/5.0.8`), and the netcdf build. Those move together with the machine and cannot be
separated within one arm.

`provenance/source_and_build.txt` (in the 4-GPU case) records the commit, the per-file hashes
and every difference between this `configure.wrf` and the frozen Casper V100 one.
