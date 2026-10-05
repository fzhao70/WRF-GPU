#!/usr/bin/env python3
"""Aggregate `ncu --page source --csv --print-source sass` output by device function.
Usage: sass_by_function.py source_sass.csv [groups]
Prints per-function share of warp-stall samples, executed warp instructions, thread-instructions/inst (lane use),
long-scoreboard share, local-memory instructions and L2 local/global sectors; then per routine group."""
import csv, sys, collections, re

f = sys.argv[1]
agg = collections.defaultdict(collections.Counter)
fn = None; hdr = None
with open(f, newline='') as fh:
    for row in csv.reader(fh):
        if not row:
            continue
        if row[0] == 'Kernel Name':
            fn = row[1]; hdr = None; continue
        if row[0] == 'Address':
            hdr = {k: i for i, k in enumerate(row)}; continue
        if hdr is None or fn is None:
            continue
        def g(k):
            i = hdr.get(k)
            if i is None or i >= len(row) or row[i] in ('', '-'):
                return 0.0
            try:
                return float(row[i].replace(',', ''))
            except ValueError:
                return 0.0
        c = agg[fn]
        c['samples'] += g('Warp Stall Sampling (All Samples)')
        c['inst'] += g('Instructions Executed')
        c['tinst'] += g('Thread Instructions Executed')
        c['long_sb'] += g('stall_long_sb')
        c['wait'] += g('stall_wait')
        c['l2_local'] += g('L2 Theoretical Sectors Local')
        c['l2_global'] += g('L2 Theoretical Sectors Global')
        c['l2_global_ideal'] += g('L2 Theoretical Sectors Global Ideal')
        sp = row[hdr['Address Space']] if 'Address Space' in hdr and hdr['Address Space'] < len(row) else ''
        if sp == 'Local':
            c['local_inst'] += g('Instructions Executed')
        elif sp == 'Global':
            c['global_inst'] += g('Instructions Executed')
        elif sp == 'Generic':
            c['generic_inst'] += g('Instructions Executed')

tot = collections.Counter()
for c in agg.values():
    tot.update(c)
def short(n):
    n = re.sub(r'^noahmpgpu', '', n)
    return n[:60]
print(f'functions={len(agg)} samples={tot["samples"]:.0f} warp-inst={tot["inst"]:.3e} lane-use={tot["tinst"]/max(tot["inst"],1):.2f}/32 '
      f'long_sb={100*tot["long_sb"]/tot["samples"]:.1f}% local-inst={100*tot["local_inst"]/tot["inst"]:.1f}% '
      f'global-inst={100*tot["global_inst"]/tot["inst"]:.1f}% generic-inst={100*tot["generic_inst"]/tot["inst"]:.1f}% '
      f'L2 sectors local/global={tot["l2_local"]:.3e}/{tot["l2_global"]:.3e} global excess={tot["l2_global"]/max(tot["l2_global_ideal"],1):.2f}x')
print('%7s %7s %6s %6s %6s %s' % ('stall%', 'inst%', 'lanes', 'lsb%', 'loc%', 'function'))
for n, c in sorted(agg.items(), key=lambda x: -x[1]['samples'])[:int(sys.argv[2]) if len(sys.argv) > 2 else 40]:
    print('%7.2f %7.2f %6.1f %6.0f %6.1f %s' % (100 * c['samples'] / tot['samples'], 100 * c['inst'] / tot['inst'],
          c['tinst'] / max(c['inst'], 1), 100 * c['long_sb'] / max(c['samples'], 1),
          100 * c['local_inst'] / max(c['inst'], 1), short(n)))
