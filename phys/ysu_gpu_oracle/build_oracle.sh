#!/usr/bin/env bash
set -eo pipefail
oracle_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
scheme_source=${1:?scheme source is required}
build_dir=${2:?build directory is required}
mkdir -p "$build_dir" "$oracle_dir/tmp/compiler"
export TMPDIR="$oracle_dir/tmp/compiler"
if ! declare -F module >/dev/null; then
    source /glade/u/apps/casper/25.10/init/bash
fi
module load nvhpc/25.9
set -u
flags=(-O0 -Mnofma -Kieee)
if [[ ${YSU_ORACLE_BOUNDS:-0} == 1 ]]; then
    flags+=(-Mbounds)
fi
cd -- "$build_dir"
if [[ "$scheme_source" != "$build_dir/bl_ysu.F90" ]]; then
    cp -p -- "$scheme_source" bl_ysu.F90
fi
nvfortran "${flags[@]}" -c -Mfree "$oracle_dir/ccpp_kind_types.F" -o ccpp_kind_types.o
nvfortran "${flags[@]}" -c "$oracle_dir/bl_ysu_ref.F90" -o bl_ysu_ref.o
nvfortran "${flags[@]}" -c bl_ysu.F90 -o bl_ysu.o
nvfortran "${flags[@]}" -c "$oracle_dir/ysu_oracle.F90" -o ysu_oracle.o
nvfortran "${flags[@]}" ccpp_kind_types.o bl_ysu_ref.o bl_ysu.o ysu_oracle.o -o ysu_oracle
./ysu_oracle
