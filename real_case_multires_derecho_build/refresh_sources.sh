#!/bin/bash
# Build the private source tree for the multi-resolution A100 arms.
#
# WHY A PRIVATE TREE.  The phase-13 Derecho arms were built from a byte copy of the tree, not
# from the live repository, so the binary's provenance is a fixed set of file hashes rather
# than "whatever the working tree happened to be".  This keeps that property.
#
# HOW THIS ONE IS MADE.  It starts as a copy of the phase-13 private tree
# (real_case_5km_derecho_4a100/build/WRFV4.8.0, frozen at commit 0f8242fcc and known to build
# and run on A100), and then every file that differs between 0f8242fcc and the repository HEAD
# is replaced by `git show HEAD:<path>`.  Nothing else is touched.  That is 14 model source
# files: the phase-14, phase-15 and phase-16 ports plus the RRTMG SW/LW column work.
#
# WHAT IS DELIBERATELY NOT REFRESHED.  Makefile, arch/configure.defaults and configure.wrf are
# the build configuration the phase-13 A100 build used; the frozen
# provenance/configure.wrf.a100_derecho is copied over configure.wrf by build_a100.pbs anyway.
# run/*.TBL, run/namelist.input, test/ and var/test/ are run-time data and fixtures, not
# compiled.
#
# KNOWN PROPERTY OF THE SOURCE TREE, INHERITED: external/fftpack/fftpack5/*.f90 (87 files) are
# tracked in the repository but absent from the phase-13 private tree, and that tree built and
# ran.  They are NOT restored here, because restoring source the verified build did not contain
# would change the build rather than reproduce it.
set -euo pipefail
CASE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
SRC="$REPO/real_case_5km_derecho_4a100/build/WRFV4.8.0"
DST="$CASE/build/WRFV4.8.0"
BASE=0f8242fcc                       # the commit the phase-13 private tree was copied at

[[ -d "$SRC" ]] || { echo "missing phase-13 private tree: $SRC" >&2; exit 1; }
[[ -e "$DST" ]] && { echo "$DST already exists; remove it first" >&2; exit 1; }

cd "$REPO"
HEAD_SHA=$(git rev-parse HEAD)
# The refresh is only meaningful against a clean index for the paths it copies.
git diff --quiet HEAD -- $(git diff --name-only "$BASE" HEAD -- '*.F' '*.F90' 'external/RSL_LITE/*.c' 'external/RSL_LITE/*.h' 'tools/*.c') \
    || { echo 'working tree differs from HEAD in a file being refreshed' >&2; exit 1; }

mkdir -p "$CASE/build"
echo "copying the phase-13 private tree (1.5 GB) ..."
cp -a "$SRC" "$DST"
touch "$DST/.phase13_private_build"

MAN="$CASE/provenance/SOURCE_REFRESH.txt"
{
  printf 'multi-resolution A100 build tree\n'
  printf 'generated  : %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf 'base tree  : %s   (commit %s)\n' "$SRC" "$BASE"
  printf 'refreshed  : repository HEAD %s\n\n' "$HEAD_SHA"
  printf '%-52s %-16s %-16s\n' 'path' 'sha256(base)' 'sha256(HEAD)'
} > "$MAN"

n=0
while read -r f; do
    [[ -f "$DST/$f" ]] || { echo "refresh target missing from the tree: $f" >&2; exit 1; }
    before=$(sha256sum "$DST/$f" | cut -c1-16)
    git show "HEAD:$f" > "$DST/$f"
    after=$(sha256sum "$DST/$f" | cut -c1-16)
    git show "HEAD:$f" | cmp -s - "$DST/$f" || { echo "refresh failed for $f" >&2; exit 1; }
    printf '%-52s %-16s %-16s\n' "$f" "$before" "$after" >> "$MAN"
    n=$((n+1))
done < <(git diff --name-only "$BASE" HEAD -- '*.F' '*.F90' 'external/RSL_LITE/*.c' 'external/RSL_LITE/*.h' 'tools/*.c' | grep -vE '^(diagnostics|patches|project_scripts)/')

printf '\nrefreshed %d file(s)\n' "$n" >> "$MAN"

# Now assert the property the build depends on: every model source file the repository tracks
# and the tree contains is byte-identical to HEAD.  Build configuration and run-time data are
# excluded by the path filter, not by exception.
bad=0
while read -r f; do
    [[ -f "$DST/$f" ]] || continue
    git show "HEAD:$f" | cmp -s - "$DST/$f" || { echo "DIVERGES FROM HEAD: $f"; bad=$((bad+1)); }
done < <(git ls-files -- 'dyn_em/*.F' 'phys/*.F' 'share/*.F' 'frame/*.F' 'main/*.F' \
                         'external/RSL_LITE/*.F90' 'external/RSL_LITE/*.c' 'tools/*.c')
[[ $bad -eq 0 ]] || { echo "$bad model source file(s) differ from HEAD" >&2; exit 1; }

printf 'all tracked model sources byte-identical to HEAD %s\n' "$HEAD_SHA" >> "$MAN"
cat "$MAN"
echo "tree ready: $DST"
