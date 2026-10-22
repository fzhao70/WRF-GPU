#!/bin/bash

set -euo pipefail

abort () { echo "NOAHMP GPU CARRIER ABORT: $*" >&2; exit 1; }

PINNED_NOAHMP_COMMIT=5da0b241e48ecfd9a2a1bd667ed554765856d589
CRLF_PATH=phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90
NEW_SENTINEL=NEW

CARRIER_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
CARRIER_REPO=$(cd "$CARRIER_DIR/../.." && pwd)
CARRIER_TREE=${NOAHMP_TREE:-$CARRIER_REPO}
CARRIER_UPSTREAM=${NOAHMP_UPSTREAM:-$CARRIER_REPO/diagnostics/noahmp_port/upstream/noahmp}
PROFILE_DIR=$CARRIER_REPO/diagnostics/noahmp_baseline/carrier
PROFILE_PATCH=$PROFILE_DIR/noahmp_profile.patch
PROFILE_MANIFEST=$PROFILE_DIR/source_manifest.tsv
PORT_PATCH=${NOAHMP_PORT_PATCH:-$CARRIER_DIR/noahmp_gpu_port.patch}
PORT_MANIFEST=${NOAHMP_PORT_MANIFEST:-$CARRIER_DIR/source_manifest.tsv}
SCRATCH_ROOT=${NOAHMP_SCRATCH_ROOT:-/glade/derecho/scratch/fzhao/tmp}

declare -a PROFILE_PATHS=()
declare -A PROFILE_RAW=()
declare -A PROFILE_NORMAL=()
declare -A PROFILE_POST=()
declare -a PORT_PATHS=()
declare -A PORT_RAW=()
declare -A PORT_NORMAL=()
declare -A PORT_POST=()

is_sha256 () { [[ $1 =~ ^[0-9a-f]{64}$ ]]; }

safe_carrier_path () {
  local path=$1
  [[ $path == phys/noahmp/* ]] || return 1
  [[ $path != /* && $path != *"/../"* && $path != ../* && $path != *"/.." ]] || return 1
  [[ $path =~ ^[A-Za-z0-9_./+-]+$ ]]
}

hash_file () {
  sha256sum "$1" | awk '{print $1}'
}

actual_hash () {
  local path=$1
  if [[ -f $path && ! -L $path ]]; then
    hash_file "$path"
  elif [[ -L $path ]]; then
    printf 'SYMLINK:%s\n' "$(readlink "$path")"
  else
    printf 'MISSING\n'
  fi
}

hash_mismatch () {
  local stage=$1 path=$2 expected=$3 actual=$4
  abort "$stage hash mismatch for $path: expected_sha256=$expected actual_sha256=$actual"
}

load_manifest () {
  local kind=$1 manifest=$2 line=0 path raw normal post extra
  [[ -f $manifest ]] || abort "missing manifest $manifest"
  while IFS=$'\t' read -r path raw normal post extra || [[ -n ${path:-} ]]; do
    line=$((line + 1))
    [[ -z ${path:-} || $path == \#* ]] && continue
    if [[ $path == path ]]; then
      [[ $raw == raw_pre_sha256 && $normal == normalized_pre_sha256 && $post == post_sha256 && -z ${extra:-} ]] \
        || abort "unexpected columns in $manifest:$line"
      continue
    fi
    safe_carrier_path "$path" || abort "unsafe path in $manifest:$line: $path"
    [[ -z ${extra:-} ]] || abort "extra field in $manifest:$line"
    is_sha256 "$post" || abort "invalid post_sha256 in $manifest:$line: $post"
    if [[ $kind == PROFILE ]]; then
      is_sha256 "$raw" || abort "invalid raw_pre_sha256 in $manifest:$line: $raw"
      is_sha256 "$normal" || abort "invalid normalized_pre_sha256 in $manifest:$line: $normal"
      [[ ! -v PROFILE_POST["$path"] ]] || abort "duplicate path in $manifest:$line: $path"
      PROFILE_PATHS+=("$path")
      PROFILE_RAW["$path"]=$raw
      PROFILE_NORMAL["$path"]=$normal
      PROFILE_POST["$path"]=$post
    else
      if [[ $raw == "$NEW_SENTINEL" || $normal == "$NEW_SENTINEL" ]]; then
        [[ $raw == "$NEW_SENTINEL" && $normal == "$NEW_SENTINEL" ]] \
          || abort "new-file pre-hashes must both be $NEW_SENTINEL in $manifest:$line"
      else
        is_sha256 "$raw" || abort "invalid raw_pre_sha256 in $manifest:$line: $raw"
        is_sha256 "$normal" || abort "invalid normalized_pre_sha256 in $manifest:$line: $normal"
        if [[ $raw != "$normal" && $path != "$CRLF_PATH" ]]; then
          abort "undocumented normalization in $manifest:$line: $path"
        fi
      fi
      [[ ! -v PORT_POST["$path"] ]] || abort "duplicate path in $manifest:$line: $path"
      PORT_PATHS+=("$path")
      PORT_RAW["$path"]=$raw
      PORT_NORMAL["$path"]=$normal
      PORT_POST["$path"]=$post
    fi
  done < "$manifest"
}

manifest_comment () {
  local manifest=$1 key=$2
  awk -v prefix="# $key: " 'index($0,prefix)==1 {print substr($0,length(prefix)+1)}' "$manifest"
}

manifest_parent () {
  local manifest=$1
  awk '/^# Noah-MP .* carrier for parent WRF commit [0-9a-f]+$/ {print $NF}' "$manifest"
}

validate_carrier_metadata () {
  local manifest=$1 patch=$2 patch_key=$3 actual_patch recorded_patch gitlink parent
  [[ -f $patch ]] || abort "missing patch $patch"
  actual_patch=$(hash_file "$patch")
  recorded_patch=$(manifest_comment "$manifest" "$patch_key sha256")
  [[ -n $recorded_patch ]] || abort "missing $patch_key sha256 header in $manifest"
  [[ $actual_patch == "$recorded_patch" ]] \
    || hash_mismatch "carrier patch" "$patch" "$recorded_patch" "$actual_patch"
  gitlink=$(manifest_comment "$manifest" "phys/noahmp gitlink")
  [[ $gitlink == "$PINNED_NOAHMP_COMMIT" ]] \
    || abort "gitlink mismatch in $manifest: expected=$PINNED_NOAHMP_COMMIT actual=${gitlink:-MISSING}"
  parent=$(manifest_parent "$manifest")
  [[ $parent =~ ^[0-9a-f]{40}$ ]] \
    || abort "missing or invalid parent WRF commit header in $manifest"
  printf '%s\n' "$parent"
}

validate_patch_paths () {
  local kind=$1 patch_file=$2 manifest_path path
  declare -A patch_paths=()
  while IFS= read -r path; do
    [[ -n $path ]] || continue
    safe_carrier_path "$path" || abort "unsafe path in $patch_file: $path"
    patch_paths["$path"]=1
  done < <(
    awk '
      /^--- a\/phys\/noahmp\// {print substr($0,7)}
      /^\+\+\+ b\/phys\/noahmp\// {print substr($0,7)}
    ' "$patch_file" | sort -u
  )
  if [[ $kind == PROFILE ]]; then
    for path in "${PROFILE_PATHS[@]}"; do
      [[ -v patch_paths["$path"] ]] \
        || abort "$path from $manifest_path is absent from $patch_file"
    done
    for path in "${!patch_paths[@]}"; do
      [[ -v PROFILE_POST["$path"] ]] || abort "$patch_file edits unmanifested path $path"
    done
  else
    for path in "${PORT_PATHS[@]}"; do
      [[ -v patch_paths["$path"] ]] \
        || abort "$path from $manifest_path is absent from $patch_file"
    done
    for path in "${!patch_paths[@]}"; do
      [[ -v PORT_POST["$path"] ]] || abort "$patch_file edits unmanifested path $path"
    done
  fi
}

verify_profile_raw () {
  local root=$1 path actual
  for path in "${PROFILE_PATHS[@]}"; do
    actual=$(actual_hash "$root/$path")
    [[ $actual == "${PROFILE_RAW[$path]}" ]] \
      || hash_mismatch "profiler raw pre-state" "$path" "${PROFILE_RAW[$path]}" "$actual"
  done
}

normalize_profile_crlf () {
  local root=$1 actual
  actual=$(actual_hash "$root/$CRLF_PATH")
  if [[ $actual == "${PROFILE_RAW[$CRLF_PATH]}" ]]; then
    # This one pinned upstream file is CRLF.  The semantic carriers are LF: normalize
    # this file only, verify that documented intermediate hash, then apply the patch.
    sed -i 's/\r$//' "$root/$CRLF_PATH"
  fi
}

verify_profile_normal () {
  local root=$1 path actual
  for path in "${PROFILE_PATHS[@]}"; do
    actual=$(actual_hash "$root/$path")
    [[ $actual == "${PROFILE_NORMAL[$path]}" ]] \
      || hash_mismatch "profiler normalized pre-state" "$path" "${PROFILE_NORMAL[$path]}" "$actual"
  done
}

verify_profile_post () {
  local root=$1 path actual
  for path in "${PROFILE_PATHS[@]}"; do
    actual=$(actual_hash "$root/$path")
    [[ $actual == "${PROFILE_POST[$path]}" ]] \
      || hash_mismatch "profiler post-state" "$path" "${PROFILE_POST[$path]}" "$actual"
  done
}

verify_port_raw () {
  local root=$1 path actual expected
  for path in "${PORT_PATHS[@]}"; do
    expected=${PORT_RAW[$path]}
    actual=$(actual_hash "$root/$path")
    if [[ $expected == "$NEW_SENTINEL" ]]; then
      [[ $actual == MISSING ]] \
        || hash_mismatch "port new-file pre-state" "$path" "$NEW_SENTINEL" "$actual"
    else
      [[ $actual == "$expected" ]] \
        || hash_mismatch "port raw pre-state" "$path" "$expected" "$actual"
    fi
  done
}

normalize_port_crlf () {
  local root=$1 path actual
  for path in "${PORT_PATHS[@]}"; do
    [[ ${PORT_RAW[$path]} != "$NEW_SENTINEL" ]] || continue
    [[ ${PORT_RAW[$path]} != "${PORT_NORMAL[$path]}" ]] || continue
    [[ $path == "$CRLF_PATH" ]] || abort "internal error: normalization requested for $path"
    actual=$(actual_hash "$root/$path")
    if [[ $actual == "${PORT_RAW[$path]}" ]]; then
      sed -i 's/\r$//' "$root/$path"
    fi
  done
}

verify_port_normal () {
  local root=$1 path actual expected
  for path in "${PORT_PATHS[@]}"; do
    expected=${PORT_NORMAL[$path]}
    actual=$(actual_hash "$root/$path")
    if [[ $expected == "$NEW_SENTINEL" ]]; then
      [[ $actual == MISSING ]] \
        || hash_mismatch "port normalized new-file pre-state" "$path" "$NEW_SENTINEL" "$actual"
    else
      [[ $actual == "$expected" ]] \
        || hash_mismatch "port normalized pre-state" "$path" "$expected" "$actual"
    fi
  done
}

verify_port_post () {
  local root=$1 path actual
  for path in "${PORT_PATHS[@]}"; do
    actual=$(actual_hash "$root/$path")
    [[ $actual == "${PORT_POST[$path]}" ]] \
      || hash_mismatch "port post-state" "$path" "${PORT_POST[$path]}" "$actual"
  done
}

make_new_parent_directories () {
  local root=$1 path
  for path in "${PORT_PATHS[@]}"; do
    if [[ ${PORT_RAW[$path]} == "$NEW_SENTINEL" ]]; then
      mkdir -p "$root/$(dirname "$path")"
    fi
  done
}

apply_patch_checked () {
  local root=$1 patch_file=$2 label=$3
  patch --dry-run --batch --silent -d "$root" -p1 < "$patch_file" \
    || abort "$label patch dry-run failed"
  patch --batch --silent -d "$root" -p1 < "$patch_file" \
    || abort "$label patch application failed"
}

preflight_carriers () {
  local root=$1
  mkdir -p "$root/phys/noahmp"
  rsync -a --exclude='/.git/' "$CARRIER_UPSTREAM/" "$root/phys/noahmp/"
  verify_profile_raw "$root"
  normalize_profile_crlf "$root"
  verify_profile_normal "$root"
  apply_patch_checked "$root" "$PROFILE_PATCH" profiler
  verify_profile_post "$root"
  if (( PORT_MODE )); then
    verify_port_raw "$root"
    normalize_port_crlf "$root"
    verify_port_normal "$root"
    make_new_parent_directories "$root"
    apply_patch_checked "$root" "$PORT_PATCH" port
    verify_port_post "$root"
  fi
}

allowed_current_hashes () {
  local path=$1 raw_upstream=$2 values
  values=$raw_upstream
  if [[ $path == "$CRLF_PATH" ]]; then
    values+=" ${PROFILE_NORMAL[$path]}"
  fi
  [[ -v PROFILE_POST["$path"] ]] && values+=" ${PROFILE_POST[$path]}"
  if (( PORT_MODE )) && [[ -v PORT_POST["$path"] ]]; then
    values+=" ${PORT_RAW[$path]} ${PORT_NORMAL[$path]} ${PORT_POST[$path]}"
  fi
  printf '%s\n' "$values"
}

guard_current_tree () {
  local relative path upstream_path target_path upstream_hash actual allowed candidate matched
  [[ -d $CARRIER_TREE/phys/noahmp ]] || return 0
  while IFS= read -r -d '' upstream_path; do
    relative=${upstream_path#"$CARRIER_UPSTREAM/"}
    [[ $relative != .git && $relative != .git/* ]] || continue
    path=phys/noahmp/$relative
    target_path=$CARRIER_TREE/$path
    if [[ -L $upstream_path ]]; then
      upstream_hash=SYMLINK:$(readlink "$upstream_path")
    else
      upstream_hash=$(hash_file "$upstream_path")
    fi
    actual=$(actual_hash "$target_path")
    [[ $actual == MISSING ]] && continue
    allowed=$(allowed_current_hashes "$path" "$upstream_hash")
    matched=0
    for candidate in $allowed; do
      [[ $actual == "$candidate" ]] && matched=1
    done
    (( matched == 1 )) \
      || hash_mismatch "refusing to overwrite unknown current state" "$path" "$allowed" "$actual"
  done < <(find "$CARRIER_UPSTREAM" \( -path "$CARRIER_UPSTREAM/.git" -o -path "$CARRIER_UPSTREAM/.git/*" \) -prune -o \( -type f -o -type l \) -print0)

  if (( PORT_MODE )); then
    for path in "${PORT_PATHS[@]}"; do
      [[ ${PORT_RAW[$path]} == "$NEW_SENTINEL" ]] || continue
      actual=$(actual_hash "$CARRIER_TREE/$path")
      [[ $actual == MISSING || $actual == "${PORT_POST[$path]}" ]] \
        || hash_mismatch "refusing to overwrite unknown new-file state" "$path" "MISSING or ${PORT_POST[$path]}" "$actual"
    done
  fi
}

final_state_matches () {
  local path expected actual
  for path in "${PROFILE_PATHS[@]}"; do
    expected=${PROFILE_POST[$path]}
    if (( PORT_MODE )) && [[ -v PORT_POST["$path"] ]]; then
      expected=${PORT_POST[$path]}
    fi
    actual=$(actual_hash "$CARRIER_TREE/$path")
    [[ $actual == "$expected" ]] || return 1
  done
  if (( PORT_MODE )); then
    for path in "${PORT_PATHS[@]}"; do
      actual=$(actual_hash "$CARRIER_TREE/$path")
      [[ $actual == "${PORT_POST[$path]}" ]] || return 1
    done
  fi
  return 0
}

restore_upstream () {
  local path
  mkdir -p "$CARRIER_TREE/phys/noahmp"
  if (( PORT_MODE )); then
    for path in "${PORT_PATHS[@]}"; do
      if [[ ${PORT_RAW[$path]} == "$NEW_SENTINEL" ]]; then
        rm -f -- "$CARRIER_TREE/$path"
      fi
    done
  fi
  rsync -a --exclude='/.git/' "$CARRIER_UPSTREAM/" "$CARRIER_TREE/phys/noahmp/"
}

[[ -d $CARRIER_UPSTREAM ]] || abort "missing pinned upstream reference $CARRIER_UPSTREAM"
UPSTREAM_HEAD=$(git -C "$CARRIER_UPSTREAM" rev-parse HEAD 2>/dev/null) \
  || abort "cannot read pinned upstream HEAD"
[[ $UPSTREAM_HEAD == "$PINNED_NOAHMP_COMMIT" ]] \
  || abort "upstream HEAD mismatch: expected=$PINNED_NOAHMP_COMMIT actual=$UPSTREAM_HEAD"
UPSTREAM_DIRTY=$(git -C "$CARRIER_UPSTREAM" status --porcelain --untracked-files=all) \
  || abort "cannot inspect pinned upstream worktree"
[[ -z $UPSTREAM_DIRTY ]] || abort "pinned upstream worktree is dirty: $UPSTREAM_DIRTY"
PARENT_GITLINK=$(git -C "$CARRIER_REPO" ls-files --stage -- phys/noahmp 2>/dev/null) \
  || abort "cannot inspect parent phys/noahmp gitlink"
[[ $PARENT_GITLINK == "160000 $PINNED_NOAHMP_COMMIT 0"$'\t'"phys/noahmp" ]] \
  || abort "parent phys/noahmp gitlink mismatch: expected=$PINNED_NOAHMP_COMMIT actual=${PARENT_GITLINK:-MISSING}"

load_manifest PROFILE "$PROFILE_MANIFEST"
(( ${#PROFILE_PATHS[@]} > 0 )) || abort "profiler manifest has no data rows"
PROFILE_PARENT=$(validate_carrier_metadata "$PROFILE_MANIFEST" "$PROFILE_PATCH" noahmp_profile.patch)
validate_patch_paths PROFILE "$PROFILE_PATCH" "$PROFILE_MANIFEST"

if [[ -e $PORT_PATCH || -e $PORT_MANIFEST ]]; then
  [[ -f $PORT_PATCH && -f $PORT_MANIFEST ]] \
    || abort "incomplete port carrier: patch and manifest must either both exist or both be absent"
  PORT_MODE=1
  load_manifest PORT "$PORT_MANIFEST"
  (( ${#PORT_PATHS[@]} > 0 )) || abort "port manifest has no data rows"
  PORT_PARENT=$(validate_carrier_metadata "$PORT_MANIFEST" "$PORT_PATCH" noahmp_gpu_port.patch)
  validate_patch_paths PORT "$PORT_PATCH" "$PORT_MANIFEST"
else
  PORT_MODE=0
  echo "Noah-MP GPU sources: port carrier absent; profiler-only mode"
fi

mkdir -p "$SCRATCH_ROOT"
PREFLIGHT_ROOT=$(mktemp -d "$SCRATCH_ROOT/noahmp-gpu-carrier-preflight.XXXXXX") \
  || abort "cannot create preflight directory under $SCRATCH_ROOT"
trap 'rm -rf -- "$PREFLIGHT_ROOT"' EXIT
preflight_carriers "$PREFLIGHT_ROOT"
guard_current_tree

if final_state_matches; then
  if (( PORT_MODE )); then
    echo "Noah-MP GPU sources: profiler + port post-state hashes verified (idempotent)"
  else
    echo "Noah-MP GPU sources: profiler-only post-state hashes verified (idempotent)"
  fi
  exit 0
fi

restore_upstream
verify_profile_raw "$CARRIER_TREE"
normalize_profile_crlf "$CARRIER_TREE"
verify_profile_normal "$CARRIER_TREE"
apply_patch_checked "$CARRIER_TREE" "$PROFILE_PATCH" profiler
verify_profile_post "$CARRIER_TREE"

if (( PORT_MODE )); then
  verify_port_raw "$CARRIER_TREE"
  normalize_port_crlf "$CARRIER_TREE"
  verify_port_normal "$CARRIER_TREE"
  make_new_parent_directories "$CARRIER_TREE"
  apply_patch_checked "$CARRIER_TREE" "$PORT_PATCH" port
  verify_port_post "$CARRIER_TREE"
  echo "Noah-MP GPU sources: upstream restored, profiler and port patches applied, all manifest hashes verified"
else
  echo "Noah-MP GPU sources: upstream restored, profiler patch applied, all manifest hashes verified (profiler-only mode)"
fi
