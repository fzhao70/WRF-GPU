#!/usr/bin/env bash
set -euo pipefail
oracle_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$oracle_dir/build_wrapper_oracle.sh" \
    "$oracle_dir/../module_bl_ysu.F" "$oracle_dir/tmp_wrap/baseline"
