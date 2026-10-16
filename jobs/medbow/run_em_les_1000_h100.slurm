#!/bin/bash
#SBATCH --job-name=wrf_les1000_h100
#SBATCH --account=cowy-3exascend
#SBATCH --partition=mb-h100
#SBATCH --nodes=1
#SBATCH --ntasks=5                 # 4 compute + 1 spare for QUILT=1
#SBATCH --cpus-per-task=4
#SBATCH --gres=gpu:h100:4
#SBATCH --mem=320G
#SBATCH --time=02:00:00
#SBATCH --output=%x.%j.out
# em_les 1000 x 1000 x 60 (e_we=e_sn=1001, e_vert=61), dx=100 m, dt=1 s, 10 min, on 4 H100 (QUILT=1 adds 1 quilt rank).
#   sbatch --chdir=<run dir> jobs/medbow/run_em_les_1000_h100.slurm      (run dir holds namelist.input, input_sounding)
# WRF_SRC (default: this repository) supplies the run scripts; WRF_BIN (default: $WRF_SRC/main) supplies ideal.exe, wrf.exe.
set -uo pipefail
WRF_SRC=${WRF_SRC:-/project/cowy-3exascend/fzhao/WRF-GPU/WRF-GPU}
NGPU=${NGPU:-4}
WRF_BIN=${WRF_BIN:-$WRF_SRC/main}
export WRF_GPU_ARCH=h100
source $WRF_SRC/run/environment_medbow.sh
export WRF_NGPU=$NGPU
BIND=$WRF_SRC/run/gpu_bind_h100_casper.sh
# sbatch --chdir puts the job in the run directory; SLURM_SUBMIT_DIR is where sbatch was typed
[[ -f namelist.input && -f input_sounding ]] || { echo "$PWD has no namelist.input/input_sounding; submit with --chdir=<run dir>" >&2; exit 1; }
echo "job $SLURM_JOB_ID on $(hostname)  CUDA_VISIBLE_DEVICES=${CUDA_VISIBLE_DEVICES:-}"; date
nvidia-smi --query-gpu=index,name,memory.total,driver_version --format=csv
lscpu | grep -E 'Model name|^CPU\(s\)'
cp -p $WRF_BIN/ideal.exe $WRF_BIN/wrf.exe .
md5sum ideal.exe wrf.exe
( cd $WRF_SRC && git rev-parse --short HEAD ) | sed 's/^/source HEAD /'

# ideal.exe on the compute ranks only (no quilt server)
sed -i "s/^ nio_tasks_per_group = .*/ nio_tasks_per_group = 0,/" namelist.input
rm -f rsl.* wrfinput_d01 wrfout_d01_*
t0=$(date +%s)
wrf_mpiexec $NGPU $NGPU $BIND ./ideal.exe
echo "ideal.exe rc=$? wall=$(( $(date +%s) - t0 )) s"
tail -2 rsl.out.0000
mkdir -p ideal_rsl && mv rsl.* ideal_rsl/
[[ -s wrfinput_d01 ]] || { echo "no wrfinput_d01" >&2; exit 1; }

# wrf.exe.  QUILT=0 (default): NGPU compute ranks, history written by rank 0.
# QUILT=1: + 1 quilt I/O server.  On MedicineBow (HPC-X Open MPI 4.1.7) the PnetCDF quilt server writes the header
# but no records, with no error (jobs 24608387/398/405/411); keep QUILT=0 until that is fixed.
if [[ ${QUILT:-0} == 1 ]]; then
    wrf_quilt_setup $NGPU $NGPU namelist.input
else
    sed -i "s/^ nio_tasks_per_group = .*/ nio_tasks_per_group = 0,/" namelist.input
    export WRF_NRANKS=$NGPU WRF_RANKS_PER_NODE=$NGPU
fi
nvidia-smi --query-gpu=timestamp,index,memory.used,utilization.gpu --format=csv,noheader -l 10 > gpu_usage.csv &
SMI=$!
t0=$(date +%s)
wrf_mpiexec $WRF_NRANKS $WRF_RANKS_PER_NODE $BIND ./wrf.exe
rc=$?
kill $SMI 2>/dev/null
echo "wrf.exe rc=$rc wall=$(( $(date +%s) - t0 )) s"
tail -3 rsl.out.0000
# Mean step time, excluding the first 10 steps (warm-up) and output steps
grep 'Timing for main' rsl.out.0000 | awk '{n++; t=$(NF-2); if(n>10){s+=t; m++}} END{printf "steps=%d  mean step (after 10) = %.4f s over %d steps\n", n, s/m, m}'
grep -E 'Timing for Writing' rsl.out.0000
for f in wrfout_d01_*; do ls -l $f; ncdump -h $f | grep "Time = UNLIMITED"; done
echo "peak GPU memory (MiB): $(awk -F, '{gsub(/ MiB/,"",$3); if($3+0>m)m=$3+0} END{print m}' gpu_usage.csv)"
date
