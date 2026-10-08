#!/bin/bash
# usage: tools/seq.sh <flagset> <case...> : compact memory/call sequence of cm_adj_
S=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase29_byref_audit_20261008/tracks/SCAN
fs=$1; shift
for c in "$@"; do echo -n "$c: "; python3 $S/tools/ptxseq.py $S/cases/b_$fs/$c/$c.n001.ptx ${FN:-cm_adj_} | grep -v "st.u32 \[%rd[0-9]*+[0-9]*\], %r[12]$\|st.u32 \[%rd[0-9]*\], %r[12]$\|ld.u32 %r[0-9]*, \[%rd[0-9]*\]\|ld.s32 %rd[0-9]*, \[%rd[0-9]*\]\|st.u64 .*, %rd[0-9]*$\|0f00000000" | tr '\n' ';' | sed 's/\t//g' | cut -c1-${W:-400}; echo; done
