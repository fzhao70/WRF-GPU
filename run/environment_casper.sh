#!/bin/bash
# Casper build and run environment.  Source it from the PBS scripts.
# Select the GPU before sourcing (default v100):
#   export WRF_GPU_ARCH=v100 | a100 | l40 | h100      (PBS gpu_type v100_8way/v100_4way/v100_32gb, a100_80gb, l40, h100)
# Each architecture needs its own clean build (arch/configure.defaults picks -gpu=ccXX and -tp from WRF_GPU_ARCH).
# Launch:  export WRF_NGPU=<GPUs per node>; wrf_mpiexec <total ranks> <ranks per node> run/gpu_bind_${WRF_GPU_ARCH}_casper.sh ./wrf.exe
#
# Casper has no Cray MPICH; Open MPI 5.0.8 is the MPI the V100 port was developed and validated with.
# nvhpc/25.9 is the same physical install as on Derecho (shared GLADE path).  A Derecho binary cannot run
# here (different MPI); build on Casper with this file sourced.
# The port was developed on Casper V100 (one node, 4 compute ranks + 1 quilt rank) with these modules minus
# parallel-netcdf.  L40, H100 and multi-node Casper runs have not been run.
module purge
module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3 parallel-netcdf/1.14.1
WRF_MPI=openmpi
export WRF_MPI
export WRF_MPI_LDFLAGS=        # MPI link flags for ./configure (LDFLAGS_LOCAL); Open MPI needs none
export WRF_GPU_ARCH=${WRF_GPU_ARCH:-v100}
case $WRF_GPU_ARCH in
    v100|a100|l40|h100) ;;
    *) echo "environment_casper.sh: WRF_GPU_ARCH must be v100, a100, l40 or h100 (got '$WRF_GPU_ARCH')" >&2; return 1 2>/dev/null || exit 1 ;;
esac
# Same build switches as Derecho (see environment_derecho.sh): PnetCDF quilt writer, classic netCDF, large files.
export PNETCDF_QUILT=1
export NETCDF_classic=1
export WRFIO_NCD_LARGE_FILE_SUPPORT=1
# $NETCDF/lib64 and $PNETCDF/lib must be on LD_LIBRARY_PATH or wrf.exe exits 127 at load with no rsl text
# (README_Build_Run_Full.md 4a).
export LD_LIBRARY_PATH="$NETCDF/lib64:$NETCDF/lib:$PNETCDF/lib:${LD_LIBRARY_PATH:-}"
export WRF_EM_CORE=1 WRF_NMM_CORE=0 WRF_DA_CORE=0 WRF_CHEM=0
export WRF_HYDRO=0 WRF_KPP=0 WRF_PLUS_CORE=0
export OMP_NUM_THREADS=1 OMP_DYNAMIC=FALSE OMP_MAX_ACTIVE_LEVELS=1
# NVHPC OpenACC pool threshold (% of device memory).  Value measured on A100 40 GB (README_Build_Run_Full.md 4e);
# it is a share of device memory, so re-measure on 32 GB V100 / 48 GB L40 / 80 GB A100 and H100.
export NVCOMPILER_ACC_POOL_THRESHOLD=100
export NOAHMP_PROFILE=0
unset NOAHMP_PROFILE_CPP WRF_NOAHMP_PROFILE
unset ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE
unset NVCOMPILER_ACC_TIME NVCOMPILER_ACC_NOTIFY ACC_PROFLIB
unset PGI_ACC_TIME PGI_ACC_NOTIFY CUDA_LAUNCH_BLOCKING
unset NVCOMPILER_ACC_SYNCHRONOUS
ulimit -s unlimited

# wrf_mpiexec NRANKS RANKS_PER_NODE BINDER EXE [args...]
#   Open MPI: mpiexec --bind-to core --map-by slot (one node) | ppr:P:node (several) -x <run-time variables>.
#   WRF_PPN tells the binder the ranks per node.  Refuses a binary linked against Cray MPICH.
wrf_mpiexec () {
    local nr=$1 ppn=$2 binder=$3 exe=$4; shift 4
    export WRF_PPN=$ppn
    if ldd "$exe" 2>/dev/null | grep -q 'libmpi_nvidia'; then
        echo "wrf_mpiexec: $exe is linked against Cray MPICH (a Derecho build); rebuild on Casper" >&2
        return 2
    fi
    local v x=() map=slot
    for v in NVCOMPILER_ACC_POOL_THRESHOLD WRF_NGPU WRF_PPN ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE \
             NVCOMPILER_ACC_CUDA_HEAPSIZE TMPDIR TMP TEMP CUDA_CACHE_PATH; do
        [[ -n ${!v+x} ]] && x+=(-x "$v")
    done
    [[ $nr -gt $ppn ]] && map="ppr:${ppn}:node"
    mpiexec "${x[@]}" --bind-to core --map-by "$map" -n "$nr" "$binder" "$exe" "$@"
}

# wrf_quilt_setup NCOMPUTE PPN_COMPUTE NAMELIST   (run in the run directory, before wrf_mpiexec)
#   Same interface as environment_derecho.sh.  One node: one quilt I/O server as the last rank
#   (nio_tasks_per_group = 1, the validated Casper layout).  Several nodes: quilting off
#   (nio_tasks_per_group = 0), because Open MPI fills nodes in rank order and WRF would put every
#   I/O server on the last node.  Exports WRF_NRANKS / WRF_RANKS_PER_NODE for the launch.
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
        echo "wrf_quilt_setup: $nodes nodes under Open MPI, quilting off ($nc ranks, $ppn per node)"
    fi
}
