#!/bin/bash
# SquareTop (UWyo ARCC, aarch64) build and run environment.  Source it from the Slurm scripts or the login shell.
# Select the GPU before sourcing (default gb10):
#   export WRF_GPU_ARCH=gb10 | gh200
#     gb10 : compute nodes sqt-0xx (Slurm partition squaretop, --gres=gpu:gb10:1), one GB10 per node
#     gh200: the login node sqt-log1 (one GH200 480GB; no GH200 compute nodes, so no Slurm)
# Each architecture needs its own clean build (arch/configure.defaults picks -gpu=ccXX and -tp from WRF_GPU_ARCH);
# configure option 23 (NVHPC OpenACC GPU, dmpar) on the aarch64 list, nesting 1.
# Launch:  export WRF_NGPU=<GPUs per node>; wrf_mpiexec <total ranks> <ranks per node> run/gpu_bind_${WRF_GPU_ARCH}_squaretop.sh ./wrf.exe
#
# Library stack: /project/uwyo-0008/software/library/nvhpc-26.5_hpcx-ompi5/env.sh = nvhpc-sdk/26.5 (aarch64) + its
# HPC-X Open MPI 5 built with CUDA 13.2 (CUDA-aware), and hdf5 1.14.6 / netcdf 4.9.3 / pnetcdf 1.14.1 built with that
# compiler and MPI.  nvhpc/26.5 conflicts with nvhpc-hpcx-cuda13-openmpi5 in Lmod; use nvhpc-sdk/26.5.
# The cluster has no csh: ./compile and ./clean are csh scripts, so run them as "csh ./compile ..." with the tcsh below.
if ! type module > /dev/null 2>&1; then source /etc/profile.d/z00_modules.sh; fi
module -q purge
source /project/uwyo-0008/software/library/nvhpc-26.5_hpcx-ompi5/env.sh || { return 1 2>/dev/null || exit 1; }
WRF_TCSH=/project/uwyo-0008/software/tcsh-6.24.16/bin
[[ :$PATH: == *:$WRF_TCSH:* ]] || export PATH=$WRF_TCSH:$PATH
WRF_MPI=openmpi
export WRF_MPI
export WRF_MPI_LDFLAGS=        # MPI link flags for ./configure (LDFLAGS_LOCAL); Open MPI needs none
export WRF_GPU_ARCH=${WRF_GPU_ARCH:-gb10}
case $WRF_GPU_ARCH in
    # gb10: 128 GB LPDDR5X shared by CPU and GPU, so device memory is the node's memory (about 120 GB usable).
    gb10) ;;
    # gh200: same Hopper GPU as h100 with 96 GB HBM3, so the h100 RRTMG LW batch caps (environment_medbow.sh) apply.
    gh200) export RRTMG_LW_COLMAX=${RRTMG_LW_COLMAX:-16384} RRTMG_LW_CHUNK_MAX=${RRTMG_LW_CHUNK_MAX:-16384} ;;
    *) echo "environment_squaretop.sh: WRF_GPU_ARCH must be gb10 or gh200 (got '$WRF_GPU_ARCH')" >&2; return 1 2>/dev/null || exit 1 ;;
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
# re-measure on these GPUs.
export NVCOMPILER_ACC_POOL_THRESHOLD=100
export NOAHMP_PROFILE=0
unset NOAHMP_PROFILE_CPP WRF_NOAHMP_PROFILE
unset ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE
unset NVCOMPILER_ACC_TIME NVCOMPILER_ACC_NOTIFY ACC_PROFLIB
unset PGI_ACC_TIME PGI_ACC_NOTIFY CUDA_LAUNCH_BLOCKING
unset NVCOMPILER_ACC_SYNCHRONOUS
ulimit -s unlimited

# wrf_mpiexec NRANKS RANKS_PER_NODE BINDER EXE [args...]
#   HPC-X Open MPI 5: mpirun --bind-to $WRF_BIND --map-by slot (one node) | ppr:P:node (several) -x <run-time variables>.
#   Inside a Slurm job mpirun takes the nodes from the allocation; on the login node (gh200) it runs locally.
#   WRF_PPN tells the binder the ranks per node.  WRF_BIND defaults to none as on MedicineBow (each rank drives one GPU,
#   and Slurm already confines the job to its cores); WRF_BIND=core pins.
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
#   Same interface and layout as environment_medbow.sh: one node -> one quilt I/O server as the last rank;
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
