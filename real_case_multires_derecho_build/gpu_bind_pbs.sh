#!/bin/bash
# Rank -> GPU binding for the Derecho A100 arms.
#
# WRF_NGPU compute ranks (local ranks 0 .. NGPU-1) each get one distinct A100.
# The last rank is the single quilting (async I/O) rank; as in the validated Casper
# layout it shares the first compute GPU so it can create a CUDA context for this
# managed-memory build.  It is not a compute rank.
#
# A Derecho GPU job always holds the whole 4-GPU node, so the 1- and 2-GPU arms
# simply leave the remaining devices unused rather than sharing a node with anyone.
#
# Works under both launchers (environment.sh wrf_mpiexec):
#   Open MPI : local rank/size from OMPI_COMM_WORLD_LOCAL_RANK/SIZE; GPUs from PBS's CUDA_VISIBLE_DEVICES.
#   Cray MPICH (PALS): local rank from PALS_LOCAL_RANKID, ranks per node from WRF_PPN; GPUs from this
#     node's nvidia-smi, because PALS forwards the launch node's CUDA_VISIBLE_DEVICES (UUIDs) to every
#     node and on the second node those name GPUs that do not exist (job 7665781).
set -euo pipefail
ngpu=${WRF_NGPU:?WRF_NGPU must be 1, 2 or 4}
[[ $ngpu == 1 || $ngpu == 2 || $ngpu == 4 ]] || { echo "bad WRF_NGPU=$ngpu" >&2; exit 1; }
if [[ -n ${OMPI_COMM_WORLD_LOCAL_RANK:-} ]]; then
    rank=$OMPI_COMM_WORLD_LOCAL_RANK
    size=${OMPI_COMM_WORLD_LOCAL_SIZE:?Open MPI did not set OMPI_COMM_WORLD_LOCAL_SIZE}
    IFS=',' read -r -a devices <<< "${CUDA_VISIBLE_DEVICES:-0,1,2,3}"
elif [[ -n ${PALS_LOCAL_RANKID:-} ]]; then
    rank=$PALS_LOCAL_RANKID
    size=${WRF_PPN:?WRF_PPN = ranks per node (set by wrf_mpiexec)}
    mapfile -t devices < <(nvidia-smi --query-gpu=uuid --format=csv,noheader)
else
    echo 'gpu_bind_pbs.sh: run through Open MPI or Cray MPICH (PALS) mpiexec' >&2; exit 1
fi
# Two layouts are valid: ngpu+1 ranks when quilting is on (the last rank is the I/O server),
# and ngpu ranks when nio_tasks_per_group=0.  The 1 km arms run unquilted because the quilt
# server's whole-record gather overflows a signed int at that domain size.
[[ $size -eq $((ngpu + 1)) || $size -eq $ngpu ]] \
    || { echo "expected $ngpu or $((ngpu+1)) local ranks, got $size" >&2; exit 1; }
[[ ${#devices[@]} -ge $ngpu ]] || { echo "node exposes ${#devices[@]} GPUs, need $ngpu" >&2; exit 1; }
export CUDA_VISIBLE_DEVICES="${devices[$((rank % ngpu))]}"
export ACC_DEVICE_NUM=0 NVCOMPILER_ACC_DEVICE_NUM=0
role=compute
[[ $size -eq $((ngpu + 1)) && $rank -eq $ngpu ]] && role=quilt
printf 'rank=%s role=%s CUDA_VISIBLE_DEVICES=%s\n' "$rank" "$role" "$CUDA_VISIBLE_DEVICES" >&2
exec "$@"
