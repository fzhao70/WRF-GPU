#!/bin/bash
# Phase 33 copy of phase23 infra/rank_nsys_mpich.sh (Phase 21 profile): per-rank nsys wrapper for Cray MPICH/PALS (called after gpu_bind_pbs.sh); every rank traced.
rank=${PMI_RANK:-${PALS_RANKID:?Run through PALS mpiexec}}
exec /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/nsys profile \
     --trace=cuda,mpi --mpi-impl=mpich --sample=none --cpuctxsw=none --cuda-event-trace=false \
     --stats=false --force-overwrite=true --output "./traces/rank${rank}" "$@"
