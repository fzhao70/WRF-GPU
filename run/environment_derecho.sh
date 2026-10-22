#!/bin/bash
# Derecho (A100, cc80) build and run environment.  Source it from the PBS scripts.
# Same content as real_case_multires_derecho_build/environment.sh (the file every case links to).
# Launch:  export WRF_NGPU=4; wrf_mpiexec <total ranks> <ranks per node> run/gpu_bind_a100_derecho.sh ./wrf.exe
# nvhpc/25.9 is the same physical install Casper uses (shared GLADE path), so the
# compiler is byte-identical to the V100 reference build; the MPI and netcdf builds are the
# Derecho-native ones.  CUDA is pinned to 12.9 (see provenance/configure.wrf.a100_derecho):
# nvhpc/25.9 would otherwise default to CUDA 13.0, which is newer than the Derecho driver
# is guaranteed to support and would also change the toolkit away from the V100 reference.
#
# MPI STACK (2026-10-01).  Cray MPICH 8.1.32 is the default; Open MPI 5.0.9 is used only when the
# cray-mpich module is not available, or when the caller sets WRF_MPI=openmpi before sourcing.
# Why: Derecho's openmpi/5.0.9 module sets FI_PROVIDER=cxi+shm:lnx, a libfabric provider its
# libfabric 2.3.0 does not have, so Open MPI falls back to TCP between nodes (2.4 GB/s); with
# FI_PROVIDER=cxi it aborts on WRF's managed-memory scatter/gather (cxil_map: write error).
# Cray MPICH + GTL moves GPU buffers at 22.4 GB/s between nodes and 88 GB/s within a node, and
# managed buffers work: 1 km on 8 A100 -15.6%, 5/2.5 km -1.1/-0.6%, wrfout byte identical
# (diagnostics/phase21_1km_scaling_20260930/RESULTS.md sections 7-12).
# A binary links one MPI; wrf_mpiexec (below) refuses to launch a binary built against the other.
module purge
module load ncarenv/25.10 nvhpc/25.9
if [[ -z ${WRF_MPI:-} || ${WRF_MPI} == auto ]]; then
    if module is-avail cray-mpich/8.1.32 >/dev/null 2>&1; then WRF_MPI=cray-mpich; else WRF_MPI=openmpi; fi
fi
case $WRF_MPI in
    cray-mpich)
        module load cuda/12.9.0 cray-mpich/8.1.32 netcdf/4.9.3 parallel-netcdf/1.14.1
        # GPU-aware MPI: the GTL is linked into wrf.exe (configure.wrf.a100_derecho_craympich) and
        # switched on here.  Without it MPICH reads device pointers as host memory and crashes.
        export MPICH_GPU_SUPPORT_ENABLED=1
        WRF_MPI_GTL=/opt/cray/pe/mpich/8.1.32/gtl/lib ;;
    openmpi)
        module load openmpi/5.0.9 netcdf/4.9.3
        # PnetCDF, added 2026-09-20.  At 1 km the quilted history gather aborts in
        # frame/collect_on_comm.c:137 -- displace[] is a signed int and the partial sum of a 5.7 GB
        # record passes INT_MAX.  PnetCDF writes the patches directly instead of gathering them.
        module load parallel-netcdf/1.14.1
        WRF_MPI_GTL= ;;
    *) echo "environment.sh: WRF_MPI must be cray-mpich, openmpi or auto (got '$WRF_MPI')" >&2; return 1 2>/dev/null || exit 1 ;;
esac
export WRF_MPI
# MPI link flags that ./configure writes into configure.wrf (LDFLAGS_LOCAL): Cray MPICH needs its GPU transport
# layer linked into wrf.exe for GPU-aware MPI; Open MPI needs nothing.
export WRF_MPI_LDFLAGS=${WRF_MPI_GTL:+"-L$WRF_MPI_GTL -lmpi_gtl_cuda -Wl,-rpath,$WRF_MPI_GTL"}
# ./configure reads $PNETCDF (configure:322) and $PNETCDF_QUILT (configure:498); the latter
# compiles write_outbuf_pnc in frame/module_quilt_outbuf_ops.F, which is what keeps quilting
# usable.  parallel-netcdf/1.14.1 is the build against the MPI loaded above.
export PNETCDF_QUILT=1
export NETCDF_classic=1
export WRFIO_NCD_LARGE_FILE_SUPPORT=1
# $PNETCDF/lib must be here too.  NCAR's spack module for parallel-netcdf prepends only
# NCAR_LDFLAGS_PARALLEL_NETCDF and PATH, NOT LD_LIBRARY_PATH, so wrf.exe links fine and then
# dies at load with "libpnetcdf.so.7 => not found" -- the same trap README_Build_Run_Full.md 4a records
# for netcdf lib64, which exits 127 with no message in rsl.  Caught by build 7549329's ldd check.
export LD_LIBRARY_PATH="$NETCDF/lib64:$NETCDF/lib:$PNETCDF/lib${WRF_MPI_GTL:+:$WRF_MPI_GTL}:${LD_LIBRARY_PATH:-}"
export WRF_GPU_ARCH=a100
export WRF_EM_CORE=1 WRF_NMM_CORE=0 WRF_DA_CORE=0 WRF_CHEM=0
export WRF_HYDRO=0 WRF_KPP=0 WRF_PLUS_CORE=0
export OMP_NUM_THREADS=1 OMP_DYNAMIC=FALSE OMP_MAX_ACTIVE_LEVELS=1
# NVHPC OpenACC pool threshold (% of device memory), read by wrf.exe at start.  Required at 1 km on
# A100 40 GB: without it the per-call scratch of advect_scalar_pd/horizontal_diffusion_s leaves the
# pool and the phase-18 HEAD ordinary step slows 2.9x.  80-100 measured equal and bit identical
# (job 7602402); 100 by decision 2026-09-25.  wrf_mpiexec forwards it to every rank.
# See README_Build_Run_Full.md 4e.
export NVCOMPILER_ACC_POOL_THRESHOLD=100
export NOAHMP_PROFILE=0
unset NOAHMP_PROFILE_CPP WRF_NOAHMP_PROFILE
unset ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE
unset NVCOMPILER_ACC_TIME NVCOMPILER_ACC_NOTIFY ACC_PROFLIB
unset PGI_ACC_TIME PGI_ACC_NOTIFY CUDA_LAUNCH_BLOCKING
unset NVCOMPILER_ACC_SYNCHRONOUS
ulimit -s unlimited

# wrf_mpiexec NRANKS RANKS_PER_NODE BINDER EXE [args...]
#   Launches EXE through BINDER (gpu_bind_a100_derecho.sh) with the loaded MPI's launcher:
#     cray-mpich: PALS  mpiexec -n N --ppn P --cpu-bind core            (environment propagates)
#     openmpi   : prterun mpiexec --bind-to core --map-by slot|ppr:P:node -x <run-time variables>
#   Both bind ranks to cores 0..P-1 of each node, as the Open MPI launch lines did before.
#   WRF_PPN tells the binder the ranks per node (PALS has no local-size variable).
wrf_mpiexec () {
    local nr=$1 ppn=$2 binder=$3 exe=$4; shift 4
    export WRF_PPN=$ppn
    local linked=openmpi
    ldd "$exe" 2>/dev/null | grep -q 'libmpi_nvidia' && linked=cray-mpich
    if [[ $linked != "$WRF_MPI" ]]; then
        echo "wrf_mpiexec: $exe is linked against $linked but environment.sh loaded $WRF_MPI;" \
             "rebuild, or set WRF_MPI=$linked before sourcing environment.sh" >&2
        return 2
    fi
    if [[ $WRF_MPI == cray-mpich ]]; then
        mpiexec -n "$nr" --ppn "$ppn" --cpu-bind core "$binder" "$exe" "$@"
    else
        local v x=() map=slot
        for v in NVCOMPILER_ACC_POOL_THRESHOLD WRF_NGPU WRF_PPN ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE \
                 NVCOMPILER_ACC_CUDA_HEAPSIZE TMPDIR TMP TEMP CUDA_CACHE_PATH; do
            [[ -n ${!v+x} ]] && x+=(-x "$v")
        done
        [[ $nr -gt $ppn ]] && map="ppr:${ppn}:node"
        mpiexec "${x[@]}" --bind-to core --map-by "$map" -n "$nr" "$binder" "$exe" "$@"
    fi
}

# wrf_quilt_setup NCOMPUTE PPN_COMPUTE NAMELIST   (run in the run directory, before wrf_mpiexec)
#   One quilt (asynchronous output) server per node: sets nio_tasks_per_group = number of nodes in NAMELIST and
#   writes MPICH_RANK_ORDER so each node runs its PPN compute ranks then its own I/O server (WRF makes the LAST
#   ranks the I/O servers; Cray MPICH places ranks by this file with MPICH_RANK_REORDER_METHOD=3). Exports
#   WRF_NRANKS / WRF_RANKS_PER_NODE for the launch. The binder gives each I/O server GPU 0 of its node.
#   Needs the 64-bit quilt buffer (phase 21; frame/module_io_quilt_old.F, frame/collect_on_comm.c): with
#   nproc_y = 2 each server holds about 2.85 GB of a 1 km history frame, which overflowed the 32-bit buffer.
#   Cray MPICH only: under Open MPI it leaves the run unquilted (nio_tasks_per_group = 0).
wrf_quilt_setup () {
    local nc=$1 ppn=$2 nml=$3 nodes n r order=
    nodes=$(( nc / ppn ))
    if [[ $WRF_MPI != cray-mpich ]]; then
        sed -i "s/^ nio_tasks_per_group = .*/ nio_tasks_per_group = 0,/" "$nml"
        export WRF_NRANKS=$nc WRF_RANKS_PER_NODE=$ppn
        echo "wrf_quilt_setup: WRF_MPI=$WRF_MPI, quilting off ($nc ranks, $ppn per node)"; return 0
    fi
    sed -i "s/^ nio_tasks_per_group = .*/ nio_tasks_per_group = $nodes,/" "$nml"
    grep -qE "^ nio_tasks_per_group = $nodes," "$nml" || { echo "wrf_quilt_setup: no nio_tasks_per_group line in $nml" >&2; return 1; }
    for (( n = 0; n < nodes; n++ )); do
        for (( r = n*ppn; r < (n+1)*ppn; r++ )); do order+="${order:+,}$r"; done
        order+=",$(( nc + n ))"
    done
    echo "$order" > MPICH_RANK_ORDER
    export MPICH_RANK_REORDER_METHOD=3
    export WRF_NRANKS=$(( nc + nodes )) WRF_RANKS_PER_NODE=$(( ppn + 1 ))
    echo "wrf_quilt_setup: $nodes I/O server(s), one per node; $WRF_NRANKS ranks, $WRF_RANKS_PER_NODE per node; MPICH_RANK_ORDER=$order"
}
