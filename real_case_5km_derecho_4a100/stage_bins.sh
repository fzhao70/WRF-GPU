#!/bin/bash
# SUPERSEDED FOR PHASE 17 -- this stages the phase-13 binary into the 5 km arms only.
# real_case_multires_derecho_build/stage_bins.sh stages the phase-17 binary into all nine.
# Copy the single A100 binary built in the 4-GPU case into the 2-GPU and 1-GPU cases.
# All three arms must run the SAME executable, or the scaling comparison means nothing;
# the hash file travels with it and every run script checks it before launching.
set -euo pipefail
SRC=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_5km_derecho_4a100
[[ -s "$SRC/bin/build.ok" ]] || { echo 'No successful 4a100 build to stage.' >&2; exit 1; }
( cd "$SRC/bin" && sha256sum -c SHA256SUMS >/dev/null )
for n in 2 1; do
    dst=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_5km_derecho_${n}a100/bin
    mkdir -p "$dst"
    cp -pf "$SRC/bin/wrf.exe" "$SRC/bin/real.exe" "$SRC/bin/SHA256SUMS" "$SRC/bin/build.ok" "$dst/"
    ( cd "$dst" && sha256sum -c SHA256SUMS >/dev/null )
    echo "staged -> $dst"
done
