#!/bin/bash
# Phase 19: create an isolated build tree for one track from the BUILT FINAL3 tree
# (production d548df21 source, objects included, so the first build is incremental).
#   bash make_track.sh <name>      then edit tracks/<name>/tree/WRFV4.8.0
#   qsub -v TRACK=<name> infra/build_tree.pbs
set -euo pipefail
P18=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923
P19=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase19_idle_optimization_II_20260927
N=${1:?track name}; T="$P19/tracks/$N"
# optional 2nd arg: source track in phase 19 (default: phase-18 FINAL3)
SRC=${2:+$P19/tracks/$2}; SRC=${SRC:-$P18/tracks/FINAL3}
[[ -s "$SRC/bin/build.ok" ]] || { echo "$SRC not built" >&2; exit 1; }
[[ -e "$T/tree" ]] && { echo "$T/tree exists" >&2; exit 1; }
mkdir -p "$T"/{bin,logs,runs}
echo "copying $SRC/tree -> $T/tree ..."; cp -a "$SRC/tree" "$T/tree"; chmod -R u+w "$T/tree"
echo "track $N ready: $T/tree/WRFV4.8.0"
