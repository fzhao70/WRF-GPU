#!/bin/bash
# Submit the em_les smoke test (jobs/medbow/run_em_les.slurm) on every MedicineBow GPU type.
#   bash jobs/medbow/submit_em_les_all_gpus.sh <build root> <run root> [NGPU]
# <build root>/<arch> is a build tree configured and compiled for that WRF_GPU_ARCH (jobs/medbow/build_em_les.slurm);
# arches without a build tree are skipped.  Each test runs in <run root>/<arch>_<N>gpu (recreated).  NGPU (default 1)
# GPUs per test; H100_NGPU (default 4) for H100.
set -euo pipefail
B=$(cd "${1:?usage: submit_em_les_all_gpus.sh <build root> <run root> [NGPU]}" && pwd)
R=${2:?usage: submit_em_les_all_gpus.sh <build root> <run root> [NGPU]}
NG1=${3:-1}
mkdir -p "$R"; R=$(cd "$R" && pwd)
#        WRF_GPU_ARCH  partition   gres type
for spec in h100:mb-h100:h100 l40:mb-l40s:l40s a30:mb-a30:a30 a6000:mb-a6000:a6000 r6000:mb-r6000:r6000 t4:teton-gpu:t4; do
    IFS=: read -r a p g <<< "$spec"
    [[ -x $B/$a/main/wrf.exe ]] || { echo "skip $a: no $B/$a/main/wrf.exe"; continue; }
    ng=$NG1; [[ $a == h100 ]] && ng=${H100_NGPU:-4}
    d=$R/${a}_${ng}gpu; rm -rf "$d"; mkdir -p "$d"
    id=$(cd "$B/$a" && sbatch --parsable -p $p --gres=gpu:$g:$ng --ntasks=$((ng + 1)) --job-name=les_$a --chdir="$d" \
         --export=ALL,WRF_GPU_ARCH=$a,NGPU=$ng jobs/medbow/run_em_les.slurm)
    echo "$a: job $id, $ng x $g on $p, run dir $d"
done
