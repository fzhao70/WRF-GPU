#!/bin/bash
# MedicineBow (UWyo ARCC) build and run environment.  Source it from the Slurm scripts.
# Select the GPU before sourcing (default h100).  Every GPU type on MedicineBow has a target and a binder:
#   WRF_GPU_ARCH  GPU (Slurm gres)                          partition(s)                      device  host -tp set here
#   h100          H100 SXM 80 GB   (gpu:h100:1-8)           mb-h100                           cc90    znver4
#   l40           L40S 48 GB       (gpu:l40s:1-8)           mb-l40s, non-investor-gpu         cc89    znver4
#   a30           A30 24 GB        (gpu:a30:1-8)            mb-a30, non-investor-gpu          cc80    znver4
#                                  (gpu:a30:1-2)            beartooth-gpu (Intel Ice Lake)            -> export WRF_GPU_TP=x86-64-v3
#   a6000         RTX A6000 48 GB  (gpu:a6000:1-4)          mb-a6000                          cc86    znver4
#   r6000         RTX PRO 6000 Blackwell Server 96 GB (gpu:r6000:1-4)  mb-r6000               cc120   znver4 (Zen 5 host)
#   t4            T4 16 GB         (gpu:t4:1-3)             teton-gpu, non-investor (Intel)   cc75    x86-64-v3 (configure default)
# Each architecture needs its own clean build (arch/configure.defaults picks -gpu=ccXX and -tp from WRF_GPU_ARCH).
# Launch:  export WRF_NGPU=<GPUs per node>; wrf_mpiexec <total ranks> <ranks per node> run/gpu_bind_${WRF_GPU_ARCH}_medbow.sh ./wrf.exe
#   (jobs/medbow/run_em_les.slurm is the smoke test for every GPU type)
#
# Library stack: /project/cowy-3exascend/library/env.sh = nvhpc-sdk/25.7 + its HPC-X (Open MPI 4.1.7, CUDA 12.9)
# and netcdf 4.9.3 / pnetcdf 1.14.1 / hdf5 1.14.6 built with that compiler.
# MedicineBow GPU hosts are AMD EPYC Zen 4 (mb-h100, mb-l40s, mb-a30, mb-a6000) or Zen 5 (mb-r6000), so the host
# target is znver4; the T4 and beartooth-gpu A30 nodes are Intel and use x86-64-v3.
module purge
source /project/cowy-3exascend/library/env.sh
WRF_MPI=openmpi
export WRF_MPI
export WRF_MPI_LDFLAGS=        # MPI link flags for ./configure (LDFLAGS_LOCAL); Open MPI needs none
export WRF_GPU_ARCH=${WRF_GPU_ARCH:-h100}
case $WRF_GPU_ARCH in
    # RRTMG LW batch caps (read by rrtmg_lwinit; defaults 4096/1024 are the 40 GB A100 values).
    # 16384/16384 on the 80 GB H100: incremental radiation -9.1%, wrfout byte identical, +23 GB
    # peak GPU memory at 250,000 columns per GPU (job 24652103). Not for smaller GPUs.
    h100) export WRF_GPU_TP=${WRF_GPU_TP:-znver4}      # host -tp written into configure.wrf (default x86-64-v3)
          export RRTMG_LW_COLMAX=${RRTMG_LW_COLMAX:-16384} RRTMG_LW_CHUNK_MAX=${RRTMG_LW_CHUNK_MAX:-16384} ;;
    l40|a30|a6000|r6000) export WRF_GPU_TP=${WRF_GPU_TP:-znver4} ;;
    t4) ;;
    *) echo "environment_medbow.sh: WRF_GPU_ARCH must be h100, l40, a30, a6000, r6000 or t4 (got '$WRF_GPU_ARCH')" >&2; return 1 2>/dev/null || exit 1 ;;
esac
# Same build switches as Derecho (see environment_derecho.sh): PnetCDF quilt writer, classic netCDF, large files.
export PNETCDF_QUILT=1
export NETCDF_classic=1
export WRFIO_NCD_LARGE_FILE_SUPPORT=1
export LD_LIBRARY_PATH="$NETCDF/lib:$PNETCDF/lib:$HDF5/lib:${LD_LIBRARY_PATH:-}"
export WRF_EM_CORE=1 WRF_NMM_CORE=0 WRF_DA_CORE=0 WRF_CHEM=0
export WRF_HYDRO=0 WRF_KPP=0 WRF_PLUS_CORE=0
export OMP_NUM_THREADS=1 OMP_DYNAMIC=FALSE OMP_MAX_ACTIVE_LEVELS=1
# NVHPC OpenACC pool threshold (% of device memory).  Value measured on A100 40 GB (README_Build_Run_Full.md 4e);
# it is a share of device memory, so re-measure on the 80 GB H100.
export NVCOMPILER_ACC_POOL_THRESHOLD=100
export NOAHMP_PROFILE=0
unset NOAHMP_PROFILE_CPP WRF_NOAHMP_PROFILE
unset ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE
unset NVCOMPILER_ACC_TIME NVCOMPILER_ACC_NOTIFY ACC_PROFLIB
unset PGI_ACC_TIME PGI_ACC_NOTIFY CUDA_LAUNCH_BLOCKING
unset NVCOMPILER_ACC_SYNCHRONOUS
ulimit -s unlimited

# wrf_mpiexec NRANKS RANKS_PER_NODE BINDER EXE [args...]
#   HPC-X Open MPI under Slurm: mpirun --bind-to $WRF_BIND --map-by slot (one node) | ppr:P:node (several) -x <run-time variables>.
#   WRF_PPN tells the binder the ranks per node.
#   WRF_BIND defaults to none: on a shared mb-h100 node --bind-to core binds rank 0 to CPU 0, which need not be in the
#   job's cpuset, and every rank dies with "hwloc_set_cpubind returned Error for bitmap 0" (jobs 24611246, 24616121).
#   Slurm already confines the job to its cores, and each rank drives one GPU.  WRF_BIND=core restores pinning.
wrf_mpiexec () {
    local nr=$1 ppn=$2 binder=$3 exe=$4; shift 4
    export WRF_PPN=$ppn
    local v x=() map=slot
    for v in NVCOMPILER_ACC_POOL_THRESHOLD NVCOMPILER_ACC_POOL_SIZE NVCOMPILER_ACC_POOL_ALLOC_MAXSIZE \
             NVCOMPILER_ACC_POOL_ALLOC_MINSIZE NVCOMPILER_ACC_DEBUG_POOLMEM RRTMG_LW_COLMAX RRTMG_LW_CHUNK_MAX WRF_ACC_QUEUES \
             WRF_NGPU WRF_PPN ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE \
             NVCOMPILER_ACC_CUDA_HEAPSIZE TMPDIR TMP TEMP CUDA_CACHE_PATH LD_LIBRARY_PATH; do
        [[ -n ${!v+x} ]] && x+=(-x "$v")
    done
    [[ $nr -gt $ppn ]] && map="ppr:${ppn}:node"
    mpirun "${x[@]}" --bind-to "${WRF_BIND:-none}" --map-by "$map" -n "$nr" "$binder" "$exe" "$@"
}

# wrf_quilt_setup NCOMPUTE PPN_COMPUTE NAMELIST   (run in the run directory, before wrf_mpiexec)
#   Same interface and layout as environment_casper.sh: one node -> one quilt I/O server as the last rank;
#   several nodes -> quilting off.  Exports WRF_NRANKS / WRF_RANKS_PER_NODE for the launch.
wrf_quilt_setup () {
    local nc=$1 ppn=$2 nml=$3 nodes
    nodes=$(( nc / ppn ))
    if [[ $nodes -eq 1 ]]; then
        sed -i "s/^ nio_tasks_per_group = .*/ nio_tasks_per_group = 1,/" "$nml"
        grep -qE "^ nio_tasks_per_group = 1," "$nml" || { echo "wrf_quilt_setup: no nio_tasks_per_group line in $nml" >&2; return 1; }
        export WRF_NRANKS=$(( nc + 1 )) WRF_RANKS_PER_NODE=$(( ppn + 1 ))
        echo "wrf_quilt_setup: 1 I/O server; $WRF_NRANKS ranks on one node"
    else
        sed -i "s/^ nio_tasks_per_group = .*/ nio_tasks_per_group = 0,/" "$nml"
        export WRF_NRANKS=$nc WRF_RANKS_PER_NODE=$ppn
        echo "wrf_quilt_setup: $nodes nodes, quilting off ($nc ranks, $ppn per node)"
    fi
}
