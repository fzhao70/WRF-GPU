#!/bin/bash
# Apply the GPU changes to the phys/physics_mmm and phys/noahmp submodules.  Run once per source tree, after
# clone or `git submodule update` and before ./configure:   bash patches/apply_patches.sh
# Each patch is one `git diff` from the pinned upstream commit to the GPU version of that file (Noah-MP: of the
# whole submodule, 5 changed + 161 new files).  A patch that is already applied is skipped; one that does not
# apply stops the script with nothing changed in that submodule (git apply is atomic).  At the end every patched
# file is checked against SHA256SUMS.txt and against its full copy in patches/external/.
set -euo pipefail
top=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$top"
git submodule update --init phys/physics_mmm phys/noahmp

apply () {   # apply SUBMODULE PATCH
    local sub=$1 patch=$top/patches/$2
    if git -C "$sub" apply --reverse --check "$patch" 2> /dev/null; then
        echo "already applied: patches/$2"
    else
        git -C "$sub" apply --whitespace=nowarn "$patch" || { echo "patches/$2 does not apply to $sub; reset it with: git submodule update --init --force $sub" >&2; exit 1; }
        echo "applied:         patches/$2"
    fi
}
apply phys/physics_mmm sfclayrev/sf_sfclayrev.patch
apply phys/physics_mmm wsm6/mp_wsm6.patch
apply phys/physics_mmm wsm6/mp_wsm6_effectRad.patch
apply phys/physics_mmm ntiedtke/cu_ntiedtke.patch
apply phys/physics_mmm ysu/bl_ysu.patch
apply phys/noahmp      noahmp/noahmp.patch

sha256sum --quiet -c patches/SHA256SUMS.txt || { echo "patched sources do not match patches/SHA256SUMS.txt" >&2; exit 1; }
while read -r _ f; do
    cmp -s "$f" "patches/external/${f#phys/}" || { echo "$f differs from patches/external/${f#phys/}; run patches/update_patches.sh" >&2; exit 1; }
done < patches/SHA256SUMS.txt
echo "OK: $(wc -l < patches/SHA256SUMS.txt) patched files match patches/SHA256SUMS.txt and patches/external/"
