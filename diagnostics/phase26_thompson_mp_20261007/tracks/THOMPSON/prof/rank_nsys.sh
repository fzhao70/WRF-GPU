#!/bin/bash
# phase 26: nsys on rank TRACE_RANK only: CUDA + OpenACC trace, CPU sampling, UM CPU/GPU page faults.
rank=${PMI_RANK:-${PALS_RANKID:?}}
if [[ $rank == "${TRACE_RANK:?}" ]]; then
  exec /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/nsys profile \
     --trace=cuda,openacc --sample=cpu --cpuctxsw=none --backtrace=dwarf \
     --cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true \
     --stats=false --force-overwrite=true --output "./traces/rank$rank" "$@"
fi
exec "$@"
