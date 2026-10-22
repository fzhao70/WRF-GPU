#!/bin/bash
#SBATCH --job-name=wrf_les_gb10
#SBATCH --account=uwyo-0008
#SBATCH --partition=squaretop
#SBATCH --nodes=1                  # one GB10 per node: --nodes=N runs on N GPUs
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=4
#SBATCH --gres=gpu:gb10:1
#SBATCH --mem=64G
#SBATCH --time=00:30:00
#SBATCH --output=%x.%j.out
# em_les smoke test (test/em_les as shipped: 40 x 40 x 40, dx=100 m, dt=1 s, doubly periodic, no radiation),
# RUN_MINUTES (default 10) of model time, history every 5 min.  One script for both SquareTop GPUs:
#   GB10  (compute nodes, Slurm):  cd <build tree>; sbatch --nodes=1 --chdir=<new run dir> jobs/squaretop/run_em_les.sh
#   GH200 (login node sqt-log1) :  cd <build tree>; WRF_GPU_ARCH=gh200 bash jobs/squaretop/run_em_les.sh <new run dir>
# WRF_SRC (default: the directory sbatch/bash was started from) is the build tree; ideal.exe and wrf.exe come from
# WRF_BIN (default $WRF_SRC/main), which must be built for the same WRF_GPU_ARCH.
set -uo pipefail
if [[ -n ${SLURM_JOB_ID:-} ]]; then
    WRF_SRC=${WRF_SRC:-$SLURM_SUBMIT_DIR}
    export WRF_GPU_ARCH=${WRF_GPU_ARCH:-gb10}
    NGPU=${SLURM_NNODES:-1}                   # one GB10 per node
else
    WRF_SRC=${WRF_SRC:-$PWD}
    export WRF_GPU_ARCH=${WRF_GPU_ARCH:-gh200}
    NGPU=1
    mkdir -p "${1:?usage: bash run_em_les.sh <run dir>}" && cd "$1" || exit 1
fi
WRF_BIN=${WRF_BIN:-$WRF_SRC/main}
RUN_MINUTES=${RUN_MINUTES:-10}
source $WRF_SRC/run/environment_squaretop.sh || exit 1
export WRF_NGPU=1                            # GPUs per node
BIND=$WRF_SRC/run/gpu_bind_${WRF_GPU_ARCH}_squaretop.sh

echo "job ${SLURM_JOB_ID:-none} on $(hostname)  WRF_GPU_ARCH=$WRF_GPU_ARCH  GPUs=$NGPU  run dir $PWD"; date
nvidia-smi --query-gpu=index,name,memory.total,driver_version --format=csv
grep -E '^WRF_GPU_ARCH ' $WRF_SRC/configure.wrf
grep -qE "^WRF_GPU_ARCH += +$WRF_GPU_ARCH\$" $WRF_SRC/configure.wrf || { echo "$WRF_SRC is not built for $WRF_GPU_ARCH" >&2; exit 1; }
cp -p $WRF_BIN/ideal.exe $WRF_BIN/wrf.exe .
cp -p $WRF_SRC/test/em_les/namelist.input $WRF_SRC/test/em_les/input_sounding .
md5sum ideal.exe wrf.exe
sed -i -e "s/^ run_hours .*/ run_hours                           = 0,/" \
       -e "s/^ run_minutes .*/ run_minutes                         = $RUN_MINUTES,/" \
       -e "s/^ history_interval_m .*/ history_interval_m                  = 5,   10,   1,/" namelist.input
# One GPU per node, so a 1 x N decomposition; nio_tasks_per_group = 0 (no quilt server).
sed -i "s/^ nio_tasks_per_group = .*/ nio_tasks_per_group = 0,/" namelist.input

rm -f rsl.* wrfinput_d01 wrfout_d01_*
# ideal.exe on ONE rank: em_les draws its random theta perturbation per patch (dyn_em/module_initialize_ideal.F), so
# wrfinput_d01 from N ranks differs from the 1-rank one and runs on different GPU counts could not be compared.
t0=$(date +%s)
wrf_mpiexec 1 1 $BIND ./ideal.exe
echo "ideal.exe rc=$? wall=$(( $(date +%s) - t0 )) s"
tail -1 rsl.out.0000
mkdir -p ideal_rsl && mv rsl.* ideal_rsl/
[[ -s wrfinput_d01 ]] || { echo "no wrfinput_d01" >&2; exit 1; }

t0=$(date +%s)
wrf_mpiexec $NGPU 1 $BIND ./wrf.exe
rc=$?
echo "wrf.exe rc=$rc wall=$(( $(date +%s) - t0 )) s"
tail -1 rsl.out.0000
grep -q 'SUCCESS COMPLETE WRF' rsl.out.0000 || { echo "wrf.exe did not complete" >&2; exit 1; }
# Mean step time, excluding the first 10 steps (warm-up)
grep 'Timing for main' rsl.out.0000 | awk '{n++; t=$(NF-2); if(n>10){s+=t; m++}} END{printf "steps=%d  mean step (after 10) = %.4f s over %d steps\n", n, s/m, m}'
ls -l wrfout_d01_*
date
