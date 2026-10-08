#!/bin/bash
# Standalone production preprocessing/compile; retain all explicitly created files.
set -eo pipefail
THOM_TRACK=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
THOM_TREE="$THOM_TRACK/tree/WRFV4.8.0"
THOM_TMPDIR=$(mktemp -d "$THOM_TRACK/tmp/compile.XXXXXX")
export TMPDIR="$THOM_TMPDIR"
export TMP="$TMPDIR" TEMP="$TMPDIR"
export CUDA_CACHE_PATH="$TMPDIR/cuda-cache" XDG_CACHE_HOME="$TMPDIR/cache"
mkdir -p "$CUDA_CACHE_PATH" "$XDG_CACHE_HOME"
THOM_ATTEMPT=${TMPDIR##*/}
exec > >(tee "$THOM_TRACK/logs/$THOM_ATTEMPT.txt") 2>&1
set -x
source /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/environment.sh
# Module loading resets TMPDIR on this system. Restore all scratch locations
# after sourcing and before invoking any preprocessor/compiler.
export TMPDIR="$THOM_TMPDIR" TMP="$THOM_TMPDIR" TEMP="$THOM_TMPDIR"
export CUDA_CACHE_PATH="$THOM_TMPDIR/cuda-cache" XDG_CACHE_HOME="$THOM_TMPDIR/cache"
cd "$THOM_TREE/phys"
command -v mpif90
nvfortran --version
sed -e "s/^\!.*'.*//" -e "s/^ *\!.*'.*//" module_mp_thompson.F > "$TMPDIR/module_mp_thompson.G"
/lib/cpp -P -nostdinc -I"$THOM_TREE/inc" -DEM_CORE=1 -DNMM_CORE=0 -DNMM_MAX_DIM=2600 -DDA_CORE=0 -DWRFPLUS=0 -DIWORDSIZE=4 -DDWORDSIZE=8 -DRWORDSIZE=4 -DLWORDSIZE=4 -DNONSTANDARD_SYSTEM_SUBR -DWRF_USE_CLM -DWRF_OPENACC -DDM_PARALLEL -DNETCDF -DPNETCDF -DLANDREAD_STUB=1 -DUSE_ALLOCATABLES -Dwrfmodel -DGRIB1 -DINTIO -DKEEP_INT_AROUND -DLIMIT_ARGS -DBUILD_RRTMG_FAST=0 -DBUILD_RRTMK=0 -DBUILD_SBM_FAST=1 -DSHOW_ALL_VARS_USED=0 -DCONFIG_BUF_LEN=65536 -DMAX_DOMAINS_F=21 -DMAX_HISTORY=25 -DNMM_NEST=0 -DPNETCDF_QUILT=1 -I. -traditional-cpp "$TMPDIR/module_mp_thompson.G" > "$TMPDIR/module_mp_thompson.bb"
"$THOM_TREE/tools/standard.exe" "$TMPDIR/module_mp_thompson.bb" | /lib/cpp -P -nostdinc -traditional-cpp > module_mp_thompson.f90
time mpif90 -o module_mp_thompson.o -c -O2 -tp=zen3 -acc=gpu -gpu=cuda12.9,cc80,lineinfo,mem:managed -Minfo=accel -w -Mfree -byteswapio -I../dyn_em -module "$THOM_TREE/main" -I"$THOM_TREE/external/esmf_time_f90" -I"$THOM_TREE/main" -I"$THOM_TREE/external/io_netcdf" -I"$THOM_TREE/external/io_int" -I"$THOM_TREE/frame" -I"$THOM_TREE/share" -I"$THOM_TREE/phys" -I"$THOM_TREE/wrftladj" -I"$THOM_TREE/chem" -I"$THOM_TREE/inc" -I/glade/u/apps/derecho/25.10/spack/opt/spack/netcdf/4.9.3/nvhpc/25.9/7c2b/include -r4 -i4 module_mp_thompson.f90 2>&1 | tee "$THOM_TRACK/logs/$THOM_ATTEMPT.minfo.txt" "$THOM_TRACK/logs/minfo_thompson.txt"
printf 'Standalone compile passed; attempt=%s; TMPDIR=%s\n' "$THOM_ATTEMPT" "$TMPDIR"
