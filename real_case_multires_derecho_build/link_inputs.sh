#!/bin/bash
# (Re)create inputs/ and run/ for the six phase-17 arms at 2.5 km and 1 km.
#
# Both directories are symlinks only -- nothing is copied and nothing here is writable by this
# project.  They are NOT tracked in git (hundreds of links into two other trees), so this script
# is the tracked definition of the wiring: if the links are missing or broken, run this.
#
#   inputs/   the four supplied files, plus a link to the shared asset set
#   run/      everything the model opens in its working directory: the 81 shared assets
#             (RRTM/CAM tables, ozone, land tables, ...) plus the three files WRF reads at run
#             time.  run_a100.pbs links every entry of run/ into the per-job run directory.
#
# vario.txt is deliberately NOT linked.  The namelists leave iofields_filename unset, so the
# runs write standard wrfout fields only; a copy is kept in each arm's provenance/.
#
# wrfbdy/wrfinput/wrflowinp go in run/; wrffdda_d01 does NOT, because it is the 5 km file at
# every resolution and grid_fdda=0 means nothing opens it.  It is linked in inputs/ only,
# because it was named as a supplied input.  See PLAN.md.
set -euo pipefail
ROOT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
SRCIN=/glade/derecho/scratch/srahimi/GPUTesting
ASSETS=$ROOT/phase13_real_case_1/inputs/assets
[[ -d "$ASSETS" ]] || { echo "missing shared asset set: $ASSETS" >&2; exit 1; }

for res in 2.5km 1km; do
    src="$SRCIN/$res/em_real"
    [[ -d "$src" ]] || { echo "missing source inputs: $src" >&2; exit 1; }
    for f in wrfinput_d01 wrfbdy_d01 wrflowinp_d01 wrffdda_d01; do
        [[ -r "$src/$f" ]] || { echo "unreadable: $src/$f" >&2; exit 1; }
    done
    for n in 1 2 4; do
        case="$ROOT/real_case_${res}_derecho_${n}a100"
        [[ -d "$case" ]] || { echo "no such arm: $case" >&2; exit 1; }
        mkdir -p "$case/inputs" "$case/run"
        for f in wrfinput_d01 wrfbdy_d01 wrflowinp_d01 wrffdda_d01; do
            ln -sfn "$src/$f" "$case/inputs/$f"
        done
        ln -sfn "$ASSETS" "$case/inputs/assets"
        for f in "$ASSETS"/*; do ln -sfn "$f" "$case/run/$(basename "$f")"; done
        for f in wrfinput_d01 wrfbdy_d01 wrflowinp_d01; do
            ln -sfn "$src/$f" "$case/run/$f"
        done
        broken=$(find "$case/inputs" "$case/run" -xtype l | wc -l)
        [[ $broken -eq 0 ]] || { echo "$case: $broken broken link(s)" >&2; exit 1; }
        printf '%-44s %3d links in run/, %d in inputs/\n' "$case" \
               "$(ls -1 "$case/run" | wc -l)" "$(ls -1 "$case/inputs" | wc -l)"
    done
done
