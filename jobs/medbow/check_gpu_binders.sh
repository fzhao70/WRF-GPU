#!/bin/bash
# Check every MedicineBow GPU binder on 2 GPUs of its own node type (no WRF needed).  Per GPU type one Slurm job runs
# 3 ranks through run/gpu_bind_<arch>_medbow.sh (2 compute ranks must get different GPUs, the 3rd -- the quilt
# layout -- GPU 0), then the T4 binder (the H100 one on T4 nodes), which must refuse the node.
#   bash jobs/medbow/check_gpu_binders.sh <output dir>        (output: bind_<arch>.<jobid>.out)
set -euo pipefail
WRF_SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
O=${1:?usage: check_gpu_binders.sh <output dir>}; mkdir -p "$O"
for spec in h100:mb-h100:h100 l40:mb-l40s:l40s a30:mb-a30:a30 a6000:mb-a6000:a6000 r6000:mb-r6000:r6000 t4:teton-gpu:t4; do
    IFS=: read -r a p g <<< "$spec"
    wrong=t4; [[ $a == t4 ]] && wrong=h100
    sbatch --parsable -A cowy-3exascend -p $p --gres=gpu:$g:2 -n 3 -c 1 --mem=8G -t 10 -J bind_$a -o "$O/bind_$a.%j.out" \
        --wrap "export WRF_GPU_ARCH=$a; source $WRF_SRC/run/environment_medbow.sh > /dev/null 2>&1; export WRF_NGPU=2
                wrf_mpiexec 3 3 $WRF_SRC/run/gpu_bind_${a}_medbow.sh true
                echo 'wrong binder (must refuse):'; wrf_mpiexec 2 2 $WRF_SRC/run/gpu_bind_${wrong}_medbow.sh true" \
        | sed "s/^/$a: job /"
done
