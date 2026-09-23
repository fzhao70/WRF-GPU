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
set -euo pipefail
ngpu=${WRF_NGPU:?WRF_NGPU must be 1, 2 or 4}
[[ $ngpu == 1 || $ngpu == 2 || $ngpu == 4 ]] || { echo "bad WRF_NGPU=$ngpu" >&2; exit 1; }
rank=${OMPI_COMM_WORLD_LOCAL_RANK:?Run through Open MPI}
size=${OMPI_COMM_WORLD_LOCAL_SIZE:?Run through Open MPI}
# Two layouts are valid: ngpu+1 ranks when quilting is on (the last rank is the I/O server),
# and ngpu ranks when nio_tasks_per_group=0.  The 1 km arms run unquilted because the quilt
# server's whole-record gather overflows a signed int at that domain size.
[[ $size -eq $((ngpu + 1)) || $size -eq $ngpu ]] \
    || { echo "expected $ngpu or $((ngpu+1)) local ranks, got $size" >&2; exit 1; }
IFS=',' read -r -a devices <<< "${CUDA_VISIBLE_DEVICES:-0,1,2,3}"
[[ ${#devices[@]} -ge $ngpu ]] || { echo "PBS exposed ${#devices[@]} GPUs, need $ngpu" >&2; exit 1; }
export CUDA_VISIBLE_DEVICES="${devices[$((rank % ngpu))]}"
export ACC_DEVICE_NUM=0 NVCOMPILER_ACC_DEVICE_NUM=0
role=compute
[[ $size -eq $((ngpu + 1)) && $rank -eq $ngpu ]] && role=quilt
printf 'rank=%s role=%s CUDA_VISIBLE_DEVICES=%s\n' "$rank" "$role" "$CUDA_VISIBLE_DEVICES" >&2
exec "$@"
