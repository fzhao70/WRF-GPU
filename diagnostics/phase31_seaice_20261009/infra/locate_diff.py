#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""locate_diff.py DIR_A DIR_B FRAME VAR THRESH : cells with |A-B| > THRESH in VAR (lowest level), with IVGTYP/ISLTYP/
XLAND/SEAICE/SNOW/lat, plus a summary by IVGTYP of the cells above threshold and of all land cells."""
import sys, glob, os, collections
import numpy as np, netCDF4 as nc
A, B, fr, v, th = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], float(sys.argv[5])
fa = sorted(glob.glob(A + '/wrfout_d01_*'))[0]; fb = os.path.join(B, os.path.basename(fa))
da, db = nc.Dataset(fa), nc.Dataset(fb)
x = np.asarray(da[v][fr], dtype=np.float64); y = np.asarray(db[v][fr], dtype=np.float64)
if x.ndim == 3: x, y = x[0], y[0]
d = np.abs(x - y)
g = {k: np.asarray(da[k][0]) for k in ('IVGTYP', 'ISLTYP', 'XLAND', 'SEAICE', 'XLAT')}
g['SNOW'] = np.asarray(da['SNOW'][fr])
idx = np.argwhere(d > th)
print('%s: %d cells > %g' % (v, len(idx), th))
for j, i in idx[np.argsort(-d[tuple(idx.T)])][:15]:
    print('  j=%d i=%d |d|=%.3g A=%.4g B=%.4g ivg=%d isl=%d xland=%g seaice=%g snow=%.3g lat=%.2f' % (
        j, i, d[j, i], x[j, i], y[j, i], g['IVGTYP'][j, i], g['ISLTYP'][j, i], g['XLAND'][j, i], g['SEAICE'][j, i], g['SNOW'][j, i], g['XLAT'][j, i]))
land = (g['XLAND'] < 1.5) & (g['SEAICE'] < 0.5)
print('by IVGTYP (above / land cells):', dict(sorted(collections.Counter(g['IVGTYP'][d > th]).items())), '/',
      dict(sorted(collections.Counter(g['IVGTYP'][land]).items())))
