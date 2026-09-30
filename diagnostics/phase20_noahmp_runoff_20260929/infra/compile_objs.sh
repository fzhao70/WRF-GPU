#!/bin/bash
# Compile objects of the phase-20 RUNOFF track tree with the tree's own configure.wrf flags,
# through phys/Makefile (so declared dependencies are rebuilt first).  Login-node safe: -j 1.
#   bash compile_objs.sh noahmp/src/GpuSoilWaterMainMod.o noahmp/drivers/wrf/NoahmpGpuDriverMod.o ...
# Paths are relative to phys/.  Exit 0 only if every make succeeded and the log has no
# NVFORTRAN-S/-F diagnostics.  Log: $T/phys/compile_objs.log (overwritten each call).
set -uo pipefail
T=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase20_noahmp_runoff_20260929/tracks/RUNOFF/tree/WRFV4.8.0
source /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/environment.sh >/dev/null 2>&1
export WRF_SRC_ROOT_DIR=$T
cd "$T/phys" || exit 2
LOG="$T/phys/compile_objs.log"; : > "$LOG"
rc=0
for o in "$@"; do
    echo "=== make $o" >> "$LOG"
    make -j 1 "$o" >> "$LOG" 2>&1 || { rc=1; echo "MAKE FAILED: $o" >> "$LOG"; }
done
if grep -nE 'NVFORTRAN-[SF]-|Error [0-9]' "$LOG"; then rc=1; fi
[[ $rc -eq 0 ]] && echo "COMPILE OK ($# targets)" || { echo "COMPILE FAILED, see $LOG"; tail -30 "$LOG"; }
exit $rc
