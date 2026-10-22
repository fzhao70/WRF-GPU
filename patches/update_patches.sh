#!/bin/bash
# Regenerate everything in patches/ from the current phys/physics_mmm and phys/noahmp working trees, after editing a
# submodule file (apply_patches.sh first, then edit, then run this):   bash patches/update_patches.sh
# Writes the per-file patches (one git diff from the pinned upstream commit each), SHA256SUMS.txt and the full copies
# in patches/external/.  A changed physics_mmm file needs its own patch line below; Noah-MP is one patch.
set -euo pipefail
top=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$top"
M=phys/physics_mmm N=phys/noahmp
for pf in sfclayrev/sf_sfclayrev.patch:sf_sfclayrev.F90 wsm6/mp_wsm6.patch:mp_wsm6.F90 \
          wsm6/mp_wsm6_effectRad.patch:mp_wsm6_effectRad.F90 ntiedtke/cu_ntiedtke.patch:cu_ntiedtke.F90 \
          ysu/bl_ysu.patch:bl_ysu.F90; do
    git -C $M diff --full-index -- "${pf#*:}" > "patches/${pf%%:*}"
done
others=$(git -C $M status --porcelain | awk '{print $2}' | grep -vxE 'sf_sfclayrev.F90|mp_wsm6.F90|mp_wsm6_effectRad.F90|cu_ntiedtke.F90|bl_ysu.F90' || true)
[[ -z $others ]] || { echo "physics_mmm files without a patch in this script: $others" >&2; exit 1; }
git -C $N add -A -N . && git -C $N diff --full-index --binary > patches/noahmp/noahmp.patch && git -C $N reset -q
{ git -C $M status --porcelain | awk -v m=$M '{print m"/"$2}'
  git -C $N status --porcelain -uall | awk -v n=$N '{print n"/"$2}'; } | sort | xargs sha256sum > patches/SHA256SUMS.txt
rm -rf patches/external
while read -r _ f; do
    mkdir -p "patches/external/$(dirname "${f#phys/}")"; cp -p "$f" "patches/external/${f#phys/}"
done < patches/SHA256SUMS.txt
echo "patches, SHA256SUMS.txt ($(wc -l < patches/SHA256SUMS.txt) files) and patches/external/ regenerated; review with git diff patches/"
