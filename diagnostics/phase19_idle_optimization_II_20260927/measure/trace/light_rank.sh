#!/bin/bash
# Called after the unchanged production GPU-binding wrapper.
set -euo pipefail
trace_set=${1:?Expected trace set}
shift
[[ $trace_set == mpi,nvtx || $trace_set == cuda,mpi,nvtx ]] || exit 1
rank=${OMPI_COMM_WORLD_RANK:?Run through Open MPI}
[[ $rank =~ ^[0-4]$ ]] || { echo "Unexpected rank: $rank" >&2; exit 1; }
if [[ $rank == 4 ]]; then
    if [[ ${PRINT_NSYS:-0} == 1 ]]; then
        printf 'exec '; printf '%q ' "$@"; printf '# quilt: no profiler\n'
        exit 0
    fi
    exec "$@"
fi
cmd=(nsys profile "--trace=$trace_set" --mpi-impl=openmpi
     --sample=none --cpuctxsw=none --cuda-event-trace=false
     --stats=false --force-overwrite=false --output "./traces/rank${rank}")
if [[ ${PRINT_NSYS:-0} == 1 ]]; then
    printf 'nsys profile --trace=%s ' "$trace_set"
    printf '%q ' "${cmd[@]:3}" "$@"; printf '\n'
    exit 0
fi
exec "${cmd[@]}" "$@"
