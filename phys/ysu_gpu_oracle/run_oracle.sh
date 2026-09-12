#!/usr/bin/env bash
set -euo pipefail
oracle_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
exec bash "$oracle_dir/build_oracle.sh" \
    "$oracle_dir/../physics_mmm/bl_ysu.F90" "$oracle_dir/tmp/baseline"
