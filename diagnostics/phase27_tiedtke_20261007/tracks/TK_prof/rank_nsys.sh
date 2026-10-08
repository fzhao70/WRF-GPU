#!/bin/bash
# phase 27 TK_prof: used as the BINDER of wrf_mpiexec (so its MPI-linkage check sees wrf.exe). Runs $GPU_BINDER
# (gpu_bind_pbs.sh) for every rank; on rank TRACE_RANK it wraps the program in nsys: CUDA + OpenACC trace, CPU
# sampling with dwarf backtraces, UM CPU/GPU page faults.
rank=${PMI_RANK:-${PALS_RANKID:?}}
if [[ $rank == "${TRACE_RANK:?}" ]]; then
  exec "${GPU_BINDER:?}" /glade/u/apps/common/25.10/spack/opt/spack/cuda/12.9.0/b74h/bin/nsys profile \
     --trace=cuda,openacc --sample=cpu --cpuctxsw=none --backtrace=dwarf \
     --cuda-um-cpu-page-faults=true --cuda-um-gpu-page-faults=true \
     --stats=false --force-overwrite=true --output "./traces/rank$rank" "$@"
fi
exec "${GPU_BINDER:?}" "$@"
