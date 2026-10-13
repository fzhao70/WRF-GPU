#!/bin/bash
# Per-rank nsys wrapper (called after gpu_bind_pbs.sh). Same nsys options as
# diagnostics/phase23_sync_reduction_20261004/infra/rank_nsys_mpich.sh (the fig15 recipe: cuda,mpi on every
# compute rank). Additions: quilt (I/O) ranks >= NTRACE run untraced; NSYS_DELAY (s) delays collection.
rank=${PMI_RANK:-${PALS_RANKID:?Run through PALS mpiexec}}
if [[ $rank -ge ${NTRACE:-8} ]]; then exec "$@"; fi
extra=()
[[ -n ${NSYS_DELAY:-} ]] && extra+=(--delay="$NSYS_DELAY")
exec /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/nsys profile \
     --trace=cuda,mpi --mpi-impl=mpich --sample=none --cpuctxsw=none --cuda-event-trace=false \
     --stats=false --force-overwrite=true "${extra[@]}" --output "./traces/rank${rank}" "$@"
