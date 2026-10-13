#!/bin/bash
# Per-rank nsys wrapper (called after gpu_bind_pbs.sh). = diagnostics/conus_perf_attribution_20261011/infra/rank_nsys.sh
# (fig15/fig17 recipe: cuda,mpi on every compute rank) + --cuda-um-cpu-page-faults=true (CPU faults on managed memory,
# with originalFaultPc). GPU page-fault tracing off. NSYS_DELAY (s) delays collection.
rank=${PMI_RANK:-${PALS_RANKID:?Run through PALS mpiexec}}
if [[ $rank -ge ${NTRACE:-8} ]]; then exec "$@"; fi
extra=()
[[ -n ${NSYS_DELAY:-} ]] && extra+=(--delay="$NSYS_DELAY")
exec /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/nsys profile \
     --trace=cuda,mpi --mpi-impl=mpich --sample=none --cpuctxsw=none --cuda-event-trace=false \
     --cuda-um-cpu-page-faults=true \
     --stats=false --force-overwrite=true "${extra[@]}" --output "./traces/rank${rank}" "$@"
