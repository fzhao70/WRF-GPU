#!/bin/bash
# UVM-fault variant (adds --cuda-um-gpu/cpu-page-faults; --trace=cuda only: tracing MPI on a subset of ranks aborts
# MPI collectives, job 7795259 "Message truncated"). Per-rank nsys wrapper (called after gpu_bind_pbs.sh). Same nsys options as
# diagnostics/phase23_sync_reduction_20261004/infra/rank_nsys_mpich.sh (the fig15 recipe: cuda,mpi on every
# compute rank). Additions: quilt (I/O) ranks >= NTRACE run untraced; NSYS_DELAY (s) delays collection.
rank=${PMI_RANK:-${PALS_RANKID:?Run through PALS mpiexec}}
# Traced ranks: TRACE_RANKS (space-separated), default "0".
[[ " ${TRACE_RANKS:-0} " == *" $rank "* ]] || exec "$@"
extra=()
[[ -n ${NSYS_DELAY:-} ]] && extra+=(--delay="$NSYS_DELAY")
exec /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/nsys profile \
     --trace=cuda --sample=none --cpuctxsw=none --cuda-event-trace=false \
     --cuda-um-gpu-page-faults=true --cuda-um-cpu-page-faults=true \
     --stats=false --force-overwrite=true "${extra[@]}" --output "./traces/rank${rank}" "$@"
