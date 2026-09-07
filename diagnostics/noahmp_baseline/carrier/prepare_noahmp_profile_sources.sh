#!/bin/bash

set -u

abort () { echo "NOAHMP PROFILE CARRIER ABORT: $*" >&2; exit 1; }

CARRIER_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
CARRIER_TREE=${NOAHMP_TREE:-$(cd "$CARRIER_DIR/../../.." && pwd)}
CARRIER_PATCH=$CARRIER_DIR/noahmp_profile.patch

CARRIER_PATHS=(
  phys/noahmp/drivers/wrf/NoahmpIOVarType.F90
  phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90
  phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90
  phys/noahmp/src/NoahmpMainMod.F90
)
CARRIER_RAW_PRE=(
  69dfd4adad379c7cd2b8b82085ce4bce56c43676ece92e254d8a03371a475533
  5c8e24ea6c44a5d8d4ba871f72816242d1718ced1e773058220ff9de2261fe61
  b499511fcd0e3f10bee7a1f2fcbce32642aba2d4f80a1e945de7e670dbcf940b
  1c5892b4907c2b6834685ba36eff1227bb7db350c13279c4408f009427ee9029
)
CARRIER_NORMAL_PRE=(
  69dfd4adad379c7cd2b8b82085ce4bce56c43676ece92e254d8a03371a475533
  5c8e24ea6c44a5d8d4ba871f72816242d1718ced1e773058220ff9de2261fe61
  8f11367376492e2590f83b1395ea9d2db14e6fd856ac7681b08b7e3bb48365fe
  1c5892b4907c2b6834685ba36eff1227bb7db350c13279c4408f009427ee9029
)
CARRIER_POST=(
  fbcf6f68917286df6e03def0f79812504859472b52cef2442b98a06e730e6d80
  be2d3ae55f6cb8994027759f0af235a53dc5d167c7653e7ac40e9dd2baccf135
  638d7fc2179aef024fc09561dadfc818a09bac5ad6b6aa2ed3376de84532c24e
  296ee92a770df03a56ad188f7f6bfb52a29af2080b9aeb76b0125b5af1f130f4
)

[ -f "$CARRIER_PATCH" ] || abort "missing $CARRIER_PATCH"
CARRIER_PATCH_SHA=$(sha256sum "$CARRIER_PATCH" | awk '{print $1}')
[ "$CARRIER_PATCH_SHA" = 5d90768aa5fe55faa68f1aa1b06a91da5e2e1fb863216906405368fa2fb6e2dc ] \
  || abort "patch hash mismatch: $CARRIER_PATCH_SHA"

state_matches () {
  local array_name=$1 index actual expected
  for index in "${!CARRIER_PATHS[@]}"; do
    [ -f "$CARRIER_TREE/${CARRIER_PATHS[$index]}" ] || return 1
    actual=$(sha256sum "$CARRIER_TREE/${CARRIER_PATHS[$index]}" | awk '{print $1}')
    eval "expected=\${${array_name}[$index]}"
    [ "$actual" = "$expected" ] || return 1
  done
  return 0
}

if state_matches CARRIER_POST; then
  echo "Noah-MP profile sources: post-patch hashes verified"
  exit 0
fi

if state_matches CARRIER_RAW_PRE; then
  # This upstream file alone is CRLF.  apply_patch-generated carrier files are LF, so make
  # the conversion explicit, hash it, and only then apply the semantic patch.
  sed -i 's/\r$//' "$CARRIER_TREE/phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90"
fi

state_matches CARRIER_NORMAL_PRE \
  || abort "sources match neither the pinned pre-patch nor post-patch manifest"

patch --dry-run -d "$CARRIER_TREE" -p1 < "$CARRIER_PATCH" \
  || abort "patch dry-run failed"
patch -d "$CARRIER_TREE" -p1 < "$CARRIER_PATCH" \
  || abort "patch application failed"
state_matches CARRIER_POST || abort "post-patch source hashes do not match the manifest"

echo "Noah-MP profile sources: patch applied and post-patch hashes verified"
