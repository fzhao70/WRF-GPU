"""Summarize RESULT lines of ab.pbs jobs: per case and arm, mean of repeats for ordinary median / mean step,
the repeat spread, change vs base, and the set of wrfout md5 digests."""
import sys, re, collections, statistics as st
rows = collections.defaultdict(list)
for f in sys.argv[1:]:
    for l in open(f):
        m = re.match(r'RESULT (\S+)\s+(\S+)\s+r(\d+) steps\s+(\d+) mean (\S+) ord_median (\S+) ord_mean (\S+) rad_mean (\S+) \((\d+)\) wrfout_md5set (\S+) gpumem_peak (\S+)', l)
        if m: rows[(m[1], m[2])].append((float(m[5]), float(m[6]), m[10], m[11]))
for cs in ['ocean', 'ocean_thompson', 'coast', 'conus', 'conus7']:
    arms = [a for (c, a) in rows if c == cs]
    if not arms: continue
    b = rows[(cs, 'base')]
    bm, bo = st.mean(x[0] for x in b), st.mean(x[1] for x in b)
    for a in sorted(arms, key=lambda a: (a != 'base', a)):
        v = rows[(cs, a)]
        mm, oo = st.mean(x[0] for x in v), st.mean(x[1] for x in v)
        print('%-15s %-5s n=%d ord_median %.5f (%+.1f%%, spread %.5f)  mean %.5f (%+.1f%%)  md5 %s  mem %s' % (
            cs, a, len(v), oo, 100 * (oo / bo - 1), max(x[1] for x in v) - min(x[1] for x in v), mm, 100 * (mm / bm - 1),
            ','.join(sorted({x[2] for x in v})), v[0][3]))
