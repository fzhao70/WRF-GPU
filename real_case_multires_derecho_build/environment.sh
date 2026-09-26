#!/bin/bash
# Source from the PBS scripts.  Derecho toolchain, A100/cc80 target.
# nvhpc/25.9 is the same physical install Casper uses (shared GLADE path), so the
# compiler is byte-identical to the V100 reference build; openmpi and netcdf are the
# Derecho-native builds.  CUDA is pinned to 12.9 (see provenance/configure.wrf.a100_derecho):
# nvhpc/25.9 would otherwise default to CUDA 13.0, which is newer than the Derecho driver
# is guaranteed to support and would also change the toolkit away from the V100 reference.
module purge
module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.9 netcdf/4.9.3
# PnetCDF, added 2026-09-20.  At 1 km the quilted history gather aborts in
# frame/collect_on_comm.c:137 -- displace[] is a signed int and the partial sum of a 5.7 GB
# record passes INT_MAX.  PnetCDF writes the patches directly instead of gathering them.
# ./configure reads $PNETCDF (configure:322) and $PNETCDF_QUILT (configure:498); the latter
# compiles write_outbuf_pnc in frame/module_quilt_outbuf_ops.F, which is what keeps quilting
# usable.  parallel-netcdf/1.14.1 is built against this exact openmpi/nvhpc pair.
module load parallel-netcdf/1.14.1
export PNETCDF_QUILT=1
export NETCDF_classic=1
export WRFIO_NCD_LARGE_FILE_SUPPORT=1
# $PNETCDF/lib must be here too.  NCAR's spack module for parallel-netcdf prepends only
# NCAR_LDFLAGS_PARALLEL_NETCDF and PATH, NOT LD_LIBRARY_PATH, so wrf.exe links fine and then
# dies at load with "libpnetcdf.so.7 => not found" -- the same trap README.GPU.md 4a records
# for netcdf lib64, which exits 127 with no message in rsl.  Caught by build 7549329's ldd check.
export LD_LIBRARY_PATH="$NETCDF/lib64:$NETCDF/lib:$PNETCDF/lib:${LD_LIBRARY_PATH:-}"
export WRF_GPU_ARCH=a100
export WRF_EM_CORE=1 WRF_NMM_CORE=0 WRF_DA_CORE=0 WRF_CHEM=0
export WRF_HYDRO=0 WRF_KPP=0 WRF_PLUS_CORE=0
export OMP_NUM_THREADS=1 OMP_DYNAMIC=FALSE OMP_MAX_ACTIVE_LEVELS=1
# NVHPC OpenACC pool threshold (% of device memory), read by wrf.exe at start.  Required at 1 km on
# A100 40 GB: without it the per-call scratch of advect_scalar_pd/horizontal_diffusion_s leaves the
# pool and the phase-18 HEAD ordinary step slows 2.9x.  80-100 measured equal and bit identical
# (job 7602402); 100 by decision 2026-09-25.  The run scripts forward it with `mpiexec -x`.
# See README.md, "GPU memory pool: NVCOMPILER_ACC_POOL_THRESHOLD".
export NVCOMPILER_ACC_POOL_THRESHOLD=100
export NOAHMP_PROFILE=0
unset NOAHMP_PROFILE_CPP WRF_NOAHMP_PROFILE
unset ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE
unset NVCOMPILER_ACC_TIME NVCOMPILER_ACC_NOTIFY ACC_PROFLIB
unset PGI_ACC_TIME PGI_ACC_NOTIFY CUDA_LAUNCH_BLOCKING
unset NVCOMPILER_ACC_SYNCHRONOUS
ulimit -s unlimited
