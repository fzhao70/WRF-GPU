#!/bin/bash
#SBATCH --job-name=wrf_les
#SBATCH --account=cowy-3exascend
#SBATCH --nodes=1
#SBATCH --ntasks=2                 # 1 compute rank + 1 for QUILT=1
#SBATCH --cpus-per-task=4
#SBATCH --mem=32G
#SBATCH --time=00:30:00
#SBATCH --output=%x.%j.out
# em_les smoke test (test/em_les as shipped: 40 x 40 x 40, dx=100 m, dt=1 s, doubly periodic, no radiation),
# RUN_MINUTES (default 10) of model time, history every 5 min, on NGPU GPUs of one node (default 1).
# One script for every MedicineBow GPU; give the partition, the GPU gres and the matching WRF_GPU_ARCH:
#   cd <build tree for that WRF_GPU_ARCH>
#   sbatch -p mb-h100   --gres=gpu:h100:1  --export=ALL,WRF_GPU_ARCH=h100  --chdir=<new run dir> jobs/medbow/run_em_les.slurm
#   sbatch -p mb-l40s   --gres=gpu:l40s:1  --export=ALL,WRF_GPU_ARCH=l40   ...
#   sbatch -p mb-a30    --gres=gpu:a30:1   --export=ALL,WRF_GPU_ARCH=a30   ...
#   sbatch -p mb-a6000  --gres=gpu:a6000:1 --export=ALL,WRF_GPU_ARCH=a6000 ...
#   sbatch -p mb-r6000  --gres=gpu:r6000:1 --export=ALL,WRF_GPU_ARCH=r6000 ...
#   sbatch -p teton-gpu --gres=gpu:t4:1    --export=ALL,WRF_GPU_ARCH=t4    ...
# NGPU=N (with --gres=gpu:<type>:N --ntasks=N+1) runs N compute ranks; QUILT=1 adds one PnetCDF quilt server.
# WRF_SRC (default: the directory sbatch was started from) is the build tree; ideal.exe and wrf.exe come from
# WRF_BIN (default $WRF_SRC/main), which must be built for the same WRF_GPU_ARCH.
set -uo pipefail
WRF_SRC=${WRF_SRC:-$SLURM_SUBMIT_DIR}
export WRF_GPU_ARCH=${WRF_GPU_ARCH:-h100}
NGPU=${NGPU:-1}
WRF_BIN=${WRF_BIN:-$WRF_SRC/main}
RUN_MINUTES=${RUN_MINUTES:-10}
source $WRF_SRC/run/environment_medbow.sh || exit 1
export WRF_NGPU=$NGPU
BIND=$WRF_SRC/run/gpu_bind_${WRF_GPU_ARCH}_medbow.sh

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
# ideal.exe on the compute ranks only (no quilt server)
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

# QUILT=1: + 1 PnetCDF quilt I/O server sharing GPU 0 (wrf_quilt_setup); default: rank 0 writes history.
if [[ ${QUILT:-0} == 1 ]]; then
    wrf_quilt_setup $NGPU $NGPU namelist.input
else
    export WRF_NRANKS=$NGPU WRF_RANKS_PER_NODE=$NGPU
fi
t0=$(date +%s)
wrf_mpiexec $WRF_NRANKS $WRF_RANKS_PER_NODE $BIND ./wrf.exe
rc=$?
echo "wrf.exe rc=$rc wall=$(( $(date +%s) - t0 )) s"
tail -1 rsl.out.0000
grep -q 'SUCCESS COMPLETE WRF' rsl.out.0000 || { echo "wrf.exe did not complete" >&2; exit 1; }
# Mean step time, excluding the first 10 steps (warm-up)
grep 'Timing for main' rsl.out.0000 | awk '{n++; t=$(NF-2); if(n>10){s+=t; m++}} END{printf "steps=%d  mean step (after 10) = %.4f s over %d steps\n", n, s/m, m}'
for f in wrfout_d01_*; do ls -l $f; ncdump -h $f | grep "Time = UNLIMITED"; done
date
