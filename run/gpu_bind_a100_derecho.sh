#!/bin/bash
# Rank -> GPU binding for A100 on derecho.  One node or several.
#
# Usage (through environment_derecho.sh):
#   export WRF_NGPU=<GPUs per node used by compute ranks>
#   wrf_mpiexec <total ranks> <ranks per node> run/gpu_bind_a100_derecho.sh ./wrf.exe
#
# On every node, local compute rank r (0 .. WRF_NGPU-1) gets GPU r of that node.  When a node runs
# WRF_NGPU+1 ranks, the last one is a quilt (asynchronous I/O) server; it shares GPU 0 because this
# managed-memory build needs a CUDA context in every rank.  It is not a compute rank.
#
# Local rank and GPU list:
#   Open MPI         : OMPI_COMM_WORLD_LOCAL_RANK/SIZE.  GPUs from PBS's CUDA_VISIBLE_DEVICES when every
#                      entry exists on this node (Casper shares 8-GPU nodes between jobs, so the job must use
#                      only the GPUs PBS gave it); otherwise from this node's nvidia-smi.
#   Cray MPICH (PALS): PALS_LOCAL_RANKID; ranks per node from WRF_PPN (set by wrf_mpiexec).  GPUs from this
#                      node's nvidia-smi, because PALS forwards the launch node's CUDA_VISIBLE_DEVICES (UUIDs)
#                      to every node and on the second node those name GPUs that do not exist (job 7665781).
# The binder also checks that the node's GPU model is A100: a binary built for another
# WRF_GPU_ARCH fails on it with "no kernel image" or runs untuned.
set -euo pipefail
arch=A100
ngpu=${WRF_NGPU:?WRF_NGPU = GPUs per node used by compute ranks}
[[ $ngpu =~ ^[1-9][0-9]*$ ]] || { echo "bad WRF_NGPU=$ngpu" >&2; exit 1; }
mapfile -t node_uuids < <(nvidia-smi --query-gpu=uuid --format=csv,noheader)
mapfile -t node_names < <(nvidia-smi --query-gpu=name --format=csv,noheader)
name=${node_names[0]:-none}
[[ $name == *"$arch"* ]] || { echo "$(hostname): GPU is '$name', this binder is for $arch" >&2; exit 1; }
if [[ -n ${OMPI_COMM_WORLD_LOCAL_RANK:-} ]]; then
    rank=$OMPI_COMM_WORLD_LOCAL_RANK
    size=${OMPI_COMM_WORLD_LOCAL_SIZE:?Open MPI did not set OMPI_COMM_WORLD_LOCAL_SIZE}
    devices=()
    if [[ -n ${CUDA_VISIBLE_DEVICES:-} ]]; then
        IFS=',' read -r -a devices <<< "$CUDA_VISIBLE_DEVICES"
        for d in "${devices[@]}"; do
            if [[ $d =~ ^[0-9]+$ ]]; then
                (( d < ${#node_uuids[@]} )) || { devices=(); break; }
            else
                printf '%s\n' "${node_uuids[@]}" | grep -qxF "$d" || { devices=(); break; }
            fi
        done
    fi
    (( ${#devices[@]} > 0 )) || devices=("${node_uuids[@]}")
elif [[ -n ${PALS_LOCAL_RANKID:-} ]]; then
    rank=$PALS_LOCAL_RANKID
    size=${WRF_PPN:?WRF_PPN = ranks per node (set by wrf_mpiexec)}
    devices=("${node_uuids[@]}")
else
    echo "gpu_bind_a100_derecho.sh: run through Open MPI or Cray MPICH (PALS) mpiexec" >&2; exit 1
fi
# Two layouts are valid: ngpu+1 ranks per node when quilting is on (the last is the I/O server),
# and ngpu ranks per node when nio_tasks_per_group=0.
[[ $size -eq $((ngpu + 1)) || $size -eq $ngpu ]] \
    || { echo "$(hostname): expected $ngpu or $((ngpu+1)) local ranks, got $size" >&2; exit 1; }
[[ ${#devices[@]} -ge $ngpu ]] || { echo "$(hostname): job has ${#devices[@]} GPUs here, need $ngpu" >&2; exit 1; }
export CUDA_VISIBLE_DEVICES="${devices[$((rank % ngpu))]}"
export ACC_DEVICE_NUM=0 NVCOMPILER_ACC_DEVICE_NUM=0
role=compute
[[ $size -eq $((ngpu + 1)) && $rank -eq $ngpu ]] && role=quilt
printf 'host=%s rank=%s role=%s CUDA_VISIBLE_DEVICES=%s\n' "$(hostname)" "$rank" "$role" "$CUDA_VISIBLE_DEVICES" >&2
exec "$@"
