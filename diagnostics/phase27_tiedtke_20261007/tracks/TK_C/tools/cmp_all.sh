#!/bin/bash
# cmp_all.sh SUFFIX GATEJOB : compare every arm of one candidate gate job with its reference (infra/cmp_wrfout.py)
# NPAR=<n> runs the pairs in parallel; output is printed in pair order.
S=$1; J=$2
P=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase27_tiedtke_20261007
C=$P/infra/cmp_wrfout.py; G=$P/tracks/TK_C/gates/$J; TP=$P/tracks/TK_port/gates; RF=$P/tracks/TK_F1F3/gates/7756920
pairs="tk_ocean_$S:$TP/7755813/tk_ocean_port tk_ocean_${S}_rep:$G/tk_ocean_$S
tk_coast_$S:$TP/7755814/tk_coast_port tk_coast_${S}_rep:$G/tk_coast_$S
tk_moist_ocean_$S:$TP/7755815/tk_moist_ocean_port tk_moist_coast_$S:$TP/7755815/tk_moist_coast_port
tk_wet_ocean_$S:$TP/7755816/tk_wet_ocean_port tk_wet_coast_$S:$TP/7755816/tk_wet_coast_port tk_wet_coast_${S}_rep:$G/tk_wet_coast_$S
kf_ocean_$S:$RF/kf_ocean_ref kf_moist_coast_$S:$RF/kf_moist_coast_ref ocean_$S:$RF/ocean_ref coast_$S:$RF/coast_ref"
TMPD=$(mktemp -d)
one () { local l=${1%%:*} r=${1#*:}; { echo "### $l  vs  ${r#$P/tracks/}"; "$C" "$r" "$G/$l"; } > "$TMPD/$l.txt" 2>&1; }
export -f one; export C G P TMPD
echo "$pairs" | tr ' ' '\n' | grep . | xargs -P "${NPAR:-1}" -I{} bash -c 'one "$1"' _ {}
for p in $pairs; do cat "$TMPD/${p%%:*}.txt"; done
rm -rf "$TMPD"
