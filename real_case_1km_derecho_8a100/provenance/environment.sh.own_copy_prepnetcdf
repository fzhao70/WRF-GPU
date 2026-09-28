#!/bin/bash
# Source from the PBS scripts.  Derecho toolchain, A100/cc80 target.
# nvhpc/25.9 is the same physical install Casper uses (shared GLADE path), so the
# compiler is byte-identical to the V100 reference build; openmpi and netcdf are the
# Derecho-native builds.  CUDA is pinned to 12.9 (see provenance/configure.wrf.a100_derecho):
# nvhpc/25.9 would otherwise default to CUDA 13.0, which is newer than the Derecho driver
# is guaranteed to support and would also change the toolkit away from the V100 reference.
module purge
module load ncarenv/25.10 nvhpc/25.9 openmpi/5.0.9 netcdf/4.9.3
export NETCDF_classic=1
export WRFIO_NCD_LARGE_FILE_SUPPORT=1
export LD_LIBRARY_PATH="$NETCDF/lib64:$NETCDF/lib:${LD_LIBRARY_PATH:-}"
export WRF_GPU_ARCH=a100
export WRF_EM_CORE=1 WRF_NMM_CORE=0 WRF_DA_CORE=0 WRF_CHEM=0
export WRF_HYDRO=0 WRF_KPP=0 WRF_PLUS_CORE=0
export OMP_NUM_THREADS=1 OMP_DYNAMIC=FALSE OMP_MAX_ACTIVE_LEVELS=1
export NOAHMP_PROFILE=0
unset NOAHMP_PROFILE_CPP WRF_NOAHMP_PROFILE
unset ACC_DEVICE_TYPE NVCOMPILER_ACC_DEVICE_TYPE
unset NVCOMPILER_ACC_TIME NVCOMPILER_ACC_NOTIFY ACC_PROFLIB
unset PGI_ACC_TIME PGI_ACC_NOTIFY CUDA_LAUNCH_BLOCKING
unset NVCOMPILER_ACC_SYNCHRONOUS
ulimit -s unlimited
