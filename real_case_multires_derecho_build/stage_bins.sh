#!/bin/bash
# Copy the single A100 binary into every resolution/GPU-count arm.
#
# All nine arms must run the SAME executable or the scaling and resolution comparisons mean
# nothing.  The hash file travels with it and every run script checks it before launching.
#
# The 5 km arms are included deliberately: re-running them on this binary is what makes the
# 5 km -> 2.5 km -> 1 km comparison a comparison of resolution rather than of build.  Their
# published phase-13 numbers were taken on the OLD binary (sha256 9c35494e..., commit
# 0f8242fcc) and are not comparable to anything produced here.
set -euo pipefail
SRC=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build
ROOT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
[[ -s "$SRC/bin/build.ok" ]] || { echo 'No successful build to stage.' >&2; exit 1; }
( cd "$SRC/bin" && sha256sum -c SHA256SUMS >/dev/null )
for res in 5km 2.5km 1km; do
    for n in 1 2 4 8; do
        dst="$ROOT/real_case_${res}_derecho_${n}a100/bin"
        [[ -d "$(dirname "$dst")" ]] || { echo "skip (no case): $dst"; continue; }
        # An arm holding a mid-run binary (e.g. a 7-day chain started on it) carries HOLD_BINARY;
        # build_a100.pbs calls this script, so the hold must live here, not in the caller.
        [[ -e "$(dirname "$dst")/HOLD_BINARY" ]] && { echo "HELD (HOLD_BINARY): $dst"; continue; }
        mkdir -p "$dst"
        cp -pf "$SRC/bin/wrf.exe" "$SRC/bin/real.exe" "$SRC/bin/SHA256SUMS" "$SRC/bin/build.ok" "$dst/"
        ( cd "$dst" && sha256sum -c SHA256SUMS >/dev/null )
        echo "staged -> $dst"
    done
done
