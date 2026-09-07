#!/bin/bash
# Copy the Noah port's harness into the WRF repo so it is tracked, matching the convention
# the slab port set: `diagnostics/` holds a small, byte-identical snapshot of the scripts that
# actually ran, while the 10s of GB of wrfout, run directories and arm binaries stay in the
# untracked working area under phase0/.
#
# The six large oracle module copies (noah_ref/noah_new/noah_mut1..4, ~200 KB each) are
# DELIBERATELY NOT tracked.  They are derived: make_oracle_sources.py regenerates all six
# byte-for-byte from the two tracked sources, and the audit re-runs it and requires byte
# equality.  A generator plus pinned hashes proves more than the blobs would -- it proves the
# compiled sources are the tracked sources with the named edits and no others -- and it keeps
# 1.3 MB of near-duplicate Fortran out of the diff where it would bury the actual change.
set -eu
SRC=/glade/derecho/scratch/fzhao/WRF-GPU/phase0/noah_port
DST=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noah_port

rm -rf "$DST"
mkdir -p "$DST/oracle" "$DST/fixtures"

for f in build_noah_arms.pbs validate_noah.pbs perf_noah.pbs audit_noah_port.py \
         snapshot_harness.sh; do
  cp -p "$SRC/$f" "$DST/$f"
done

for f in noah_oracle.F90 noah_oracle_v100.pbs noah_trans_probe.F90 noah_tables.inc \
         make_oracle_sources.py make_oracle_tables.py oracle_provenance.txt; do
  cp -p "$SRC/oracle/$f" "$DST/oracle/$f"
done

cp -p "$SRC/fixtures/input_sounding" "$DST/fixtures/"
for d in "$SRC"/fixtures/*/; do
  b=$(basename "$d")
  mkdir -p "$DST/fixtures/$b"
  cp -p "$d/namelist.input" "$DST/fixtures/$b/"
done

echo "tracked snapshot written to $DST"
find "$DST" -type f | sort | while read -r f; do
  printf '%s  %s\n' "$(sha256sum "$f" | awk '{print $1}')" "${f#$DST/}"
done
echo
echo "total size: $(du -sh "$DST" | awk '{print $1}')"
