#!/bin/bash

set -u

abort () { echo "NOAHMP MACRO-OFF VERIFY ABORT: $*" >&2; exit 1; }

VERIFY_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
VERIFY_TREE=${NOAHMP_TREE:-$(cd "$VERIFY_DIR/../../.." && pwd)}
VERIFY_PATCH=$VERIFY_DIR/noahmp_profile.patch
VERIFY_TMP=$(mktemp -d /tmp/noahmp-macro-off.XXXXXX) || abort "mktemp failed"
trap 'rm -rf "$VERIFY_TMP"' EXIT

VERIFY_PATHS=(
  phys/noahmp/drivers/wrf/NoahmpIOVarType.F90
  phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90
  phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90
  phys/noahmp/src/NoahmpMainMod.F90
)

for path in "${VERIFY_PATHS[@]}"; do
  [ -f "$VERIFY_TREE/$path" ] || abort "missing $VERIFY_TREE/$path"
  mkdir -p "$VERIFY_TMP/$(dirname "$path")" || abort "cannot create temp path"
  cp -p "$VERIFY_TREE/$path" "$VERIFY_TMP/$path" || abort "cannot copy $path"
done

patch --silent -R -d "$VERIFY_TMP" -p1 < "$VERIFY_PATCH" \
  || abort "cannot reconstruct the pinned normalized pre-patch sources"

for path in "${VERIFY_PATHS[@]}"; do
  stem=$(basename "$path")
  /lib/cpp -P -traditional-cpp "$VERIFY_TMP/$path" > "$VERIFY_TMP/$stem.pre"
  /lib/cpp -P -traditional-cpp "$VERIFY_TREE/$path" > "$VERIFY_TMP/$stem.post"
  sed '/^[[:space:]]*$/d' "$VERIFY_TMP/$stem.pre" > "$VERIFY_TMP/$stem.pre.nonblank"
  sed '/^[[:space:]]*$/d' "$VERIFY_TMP/$stem.post" > "$VERIFY_TMP/$stem.post.nonblank"
  cmp -s "$VERIFY_TMP/$stem.pre.nonblank" "$VERIFY_TMP/$stem.post.nonblank" \
    || abort "$path changes nonblank preprocessed source when NOAHMP_PROFILE is off"
done

echo "Noah-MP macro-off nonblank preprocessed source: upstream-equivalent"
