#!/bin/bash
# Phase 20: create an isolated build tree for one track.
#   bash make_track.sh <name> [<phase-20 source track>]   (default source: phase-19 OVH, built, objects included)
#   then edit tracks/<name>/tree/WRFV4.8.0 and   qsub -v TRACK=<name> infra/build_tree.pbs
set -euo pipefail
P19=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase19_idle_optimization_II_20260927
P20=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase20_whole_fix_20260929
N=${1:?track name}; T="$P20/tracks/$N"
SRC=${2:+$P20/tracks/$2}; SRC=${SRC:-$P19/tracks/OVH}
[[ -s "$SRC/bin/build.ok" ]] || { echo "$SRC not built" >&2; exit 1; }
[[ -e "$T/tree" ]] && { echo "$T/tree exists" >&2; exit 1; }
mkdir -p "$T"/{bin,logs,runs}
echo "copying $SRC/tree -> $T/tree ..."; cp -a "$SRC/tree" "$T/tree"; chmod -R u+w "$T/tree"
echo "$SRC" > "$T/SOURCE"
echo "track $N ready: $T/tree/WRFV4.8.0"
