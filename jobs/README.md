# jobs — batch scripts per machine

Environment files and GPU binders are in `run/` (`run/environment_<machine>.sh`, `run/gpu_bind_<arch>_<machine>.sh`);
the scripts here build and run with them. Derecho production scripts are in `real_case_multires_derecho_build/`;
scripts of a finished experiment live with its record under `diagnostics/<experiment>/`.

## `medbow/` — MedicineBow (UWyo ARCC), Slurm, account `cowy-3exascend`

All six MedicineBow GPU types: `WRF_GPU_ARCH` = `h100`, `l40` (L40S), `a30`, `a6000`, `r6000` (RTX PRO 6000 Blackwell), `t4`.

| script | what it does | how to run |
| --- | --- | --- |
| `build_em_les.slurm` | builds em_les for one `WRF_GPU_ARCH` on a CPU node (`-j 1`) and checks for NVVM errors | in a configured build tree: `sbatch --export=ALL,WRF_GPU_ARCH=<arch> jobs/medbow/build_em_les.slurm` |
| `run_em_les.slurm` | em_les smoke test (test/em_les, 40x40x40, 10 min) on `NGPU` GPUs of one node | `sbatch -p <partition> --gres=gpu:<type>:1 --export=ALL,WRF_GPU_ARCH=<arch> --chdir=<run dir> jobs/medbow/run_em_les.slurm` (partition/gres per GPU in the header) |
| `submit_em_les_all_gpus.sh` | submits `run_em_les.slurm` on every GPU type (1 GPU each, 4 on H100) | `bash jobs/medbow/submit_em_les_all_gpus.sh <build root> <run root>` (`<build root>/<arch>` = build tree) |
| `check_gpu_binders.sh` | runs each `run/gpu_bind_<arch>_medbow.sh` on 2 GPUs + a quilt rank, and checks a wrong binder is refused | `bash jobs/medbow/check_gpu_binders.sh <output dir>` |
| `run_em_les_1000_h100.slurm` | em_les 1000x1000x60 on 4 H100 (timing case) | `sbatch --chdir=<run dir> jobs/medbow/run_em_les_1000_h100.slurm` |

Step by step and the test results: [README_Build_Run.md, "MedicineBow: every GPU type"](../README_Build_Run.md#medicinebow-every-gpu-type).

## `squaretop/` — SquareTop (UWyo ARCC, aarch64), Slurm, account `uwyo-0008`

| script | what it does | how to run |
| --- | --- | --- |
| `build_em_les.slurm` | builds em_les for `gb10` or `gh200` on a GB10 node | `sbatch --export=ALL,WRF_GPU_ARCH=<gb10\|gh200> jobs/squaretop/build_em_les.slurm` |
| `run_em_les.sh` | em_les smoke test: GB10 under Slurm (one GPU per node), GH200 on the login node | GB10: `sbatch --nodes=N --chdir=<run dir> jobs/squaretop/run_em_les.sh`; GH200: `WRF_GPU_ARCH=gh200 bash jobs/squaretop/run_em_les.sh <run dir>` |

`logs/`, `pbs_output/` and `ids/` (local job logs and IDs) are git-ignored.
