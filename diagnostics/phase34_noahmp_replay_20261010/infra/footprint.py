#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""footprint.py RUN_ON RUN_OFF : where do the forced-replay run (RUN_ON) and the unforced run (RUN_OFF) differ?
Forced columns = the NOAHMP_GPU_HOST_COLUMN i/j lines in RUN_ON/rsl.out.* (1-based grid indices).
Per frame: number of variables that differ, and for each differing variable the number of differing (x,y) points and
the largest Chebyshev distance (grid cells) from a differing point to the nearest forced column."""
import sys, glob, re, os
import numpy as np, netCDF4 as nc
on, off = sys.argv[1], sys.argv[2]
cols = set()
for f in glob.glob(on + '/rsl.out.*'):
    for m in re.finditer(r'NOAHMP_GPU_HOST_COLUMN .* i=(\d+) j=(\d+)', open(f, errors='replace').read()):
        cols.add((int(m.group(1)), int(m.group(2))))
cols = sorted(cols); print('forced columns (i,j):', cols)
ci = np.array([c[0] - 1 for c in cols]); cj = np.array([c[1] - 1 for c in cols])
for fn in sorted(os.path.basename(f) for f in glob.glob(on + '/wrfout_d01_*')):
    a, b = nc.Dataset(os.path.join(on, fn)), nc.Dataset(os.path.join(off, fn))
    times = [''.join(t.astype(str)) for t in a['Times'][:]]
    for k, t in enumerate(times):
        rows = []
        for v in a.variables:
            if v == 'Times' or a[v].dimensions[0] != 'Time': continue
            x, y = np.asarray(a[v][k]), np.asarray(b[v][k])
            if x.tobytes() == y.tobytes(): continue
            dims = a[v].dimensions[1:]
            if len(dims) >= 2 and dims[-1].startswith('west_east') and dims[-2].startswith('south_north'):
                d = (x != y)
                d2 = d.reshape(-1, d.shape[-2], d.shape[-1]).any(axis=0)
                jj, ii = np.nonzero(d2)
                dist = np.max(np.min(np.maximum(np.abs(ii[:, None] - ci[None, :]), np.abs(jj[:, None] - cj[None, :])), axis=1)) if len(cols) else -1
                rel = np.max(np.abs(x - y) / np.maximum(np.abs(y), 1e-30)) if x.dtype.kind == 'f' else -1
                rows.append((v, int(d2.sum()), int(dist), float(rel)))
            else:
                rows.append((v, -1, -1, -1.0))
        print('%s frame %d %s: %d variables differ' % (fn, k, t, len(rows)))
        for r in sorted(rows, key=lambda r: -r[2])[:int(os.environ.get("TOPN", "12"))]:
            print('   %-12s points=%6d  max_dist_to_forced=%4d  max_rel=%.3e' % r)
