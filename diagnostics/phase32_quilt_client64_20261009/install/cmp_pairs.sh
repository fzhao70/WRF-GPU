#!/bin/bash
# cmp_pairs.sh "DIR_A DIR_B" ... : infra/cmp_wrfout.py on each pair (in parallel), full output to logs/cmp_<A>_vs_<B>.txt,
# one verdict line per pair appended to cmp_identity.txt ("<A> vs <B> GATE PASS|FAIL"). Paths relative to diagnostics/.
D=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics; I=$D/phase32_quilt_client64_20261009/install
PY=/glade/u/apps/opt/conda/envs/npl/bin/python; C=$D/phase31_seaice_20261009/infra/cmp_wrfout.py
short () { echo "$1" | sed -E 's#.*/(gates|runs)/##'; }
PAIRS=("$@")
for p in "${PAIRS[@]}"; do set -- $p
  a=$(short "$1"); b=$(short "$2"); out=$I/logs/cmp_$(echo "${a}_vs_${b}" | tr '/' '_').txt
  ( $PY $C "$D/$1" "$D/$2" > "$out" 2>&1; v=$(grep -q '^GATE PASS' "$out" && echo 'GATE PASS' || echo 'GATE FAIL'); echo "$a vs $b $v" > "$out.verdict" ) &
done; wait
for p in "${PAIRS[@]}"; do set -- $p; a=$(short "$1"); b=$(short "$2"); f=$I/logs/cmp_$(echo "${a}_vs_${b}" | tr '/' '_').txt.verdict; cat "$f" | tee -a $I/cmp_identity.txt; rm -f "$f"; done
