#!/bin/bash
# rank 0 only: CUDA trace + CPU sampling with call stacks + unified-memory page faults (CPU and GPU side)
rank=${PMI_RANK:-${PALS_RANKID:?}}
if [[ $rank == ${TRACE_RANK:-0} ]]; then
  exec /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/nsys profile \
     --trace=cuda,openacc --sample=process-tree --cpuctxsw=none --backtrace=dwarf \
     --cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true \
     --stats=false --force-overwrite=true --output "./traces/rank0" "$@"
fi
exec "$@"
