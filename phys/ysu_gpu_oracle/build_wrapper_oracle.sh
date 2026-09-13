#!/usr/bin/env bash
# Every executable is host-only; OpenACC directives are ignored.
set -eo pipefail
oracle_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
wrapper_source=${1:?wrapper source is required}
build_dir=${2:?build directory is required}
case "$build_dir" in
    "$oracle_dir"/tmp_wrap/*) ;;
    *) printf '%s\n' 'Build directory must be under ysu_gpu_oracle/tmp_wrap.' >&2; exit 2 ;;
esac
mkdir -p "$build_dir/compiler"
export TMPDIR="$build_dir/compiler"
export PYTHONDONTWRITEBYTECODE=1
if ! declare -F module >/dev/null; then
    source /glade/u/apps/casper/25.10/init/bash
fi
module load nvhpc/25.9
set -u
flags=(-O0 -Mnofma -Kieee -Mfree)
# Full-memory TRANSFER/RESHAPE comparisons need more than an 8 MiB stack.
ulimit -s unlimited
ulimit -c 0
python3 "$oracle_dir/prepare_wrapper_sources.py" probes "$wrapper_source" "$build_dir"
cd -- "$build_dir"
nvfortran "${flags[@]}" -c "$oracle_dir/ccpp_kind_types.F" -o ccpp_kind_types.o
nvfortran "${flags[@]}" -c "$oracle_dir/bl_ysu_ref.F90" -o bl_ysu_ref.o
nvfortran "${flags[@]}" -c "$oracle_dir/../physics_mmm/bl_ysu.F90" -o bl_ysu.o
nvfortran "${flags[@]}" -c "$oracle_dir/module_bl_ysu_ref.F" -o module_bl_ysu_ref.o
nvfortran "${flags[@]}" -c "$wrapper_source" -o module_bl_ysu.o
nvfortran "${flags[@]}" -c module_bl_ysu_ref_tracers.F -o module_bl_ysu_ref_tracers.o
nvfortran "${flags[@]}" -c module_bl_ysu_tracers.F -o module_bl_ysu_tracers.o
nvfortran "${flags[@]}" -c "$oracle_dir/wrapper_oracle.F90" -o wrapper_oracle.o
nvfortran "${flags[@]}" ccpp_kind_types.o bl_ysu_ref.o bl_ysu.o \
    module_bl_ysu_ref.o module_bl_ysu.o module_bl_ysu_ref_tracers.o module_bl_ysu_tracers.o \
    wrapper_oracle.o -o wrapper_oracle
./wrapper_oracle
