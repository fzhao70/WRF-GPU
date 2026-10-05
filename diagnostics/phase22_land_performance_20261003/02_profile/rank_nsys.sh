#!/bin/bash
# Trace the world ranks listed in TRACE_RANKS: CUDA/OpenACC trace, CPU sampling with stacks, UM faults (CPU and GPU side).
rank=${PMI_RANK:-${PALS_RANKID:?}}
for t in ${TRACE_RANKS:?}; do
  if [[ $rank == "$t" ]]; then
    exec /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/nsys profile \
       --trace=cuda,openacc --sample=process-tree --cpuctxsw=none --backtrace=dwarf \
       --cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true \
       --stats=false --force-overwrite=true --output "./traces/rank$rank" "$@"
  fi
done
exec "$@"
