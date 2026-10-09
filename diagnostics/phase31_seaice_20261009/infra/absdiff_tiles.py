#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""absdiff_tiles.py DIR_A DIR_B NPX NPY FRAME VAR... : per tile x cell class (ice/water/land), max |A-B| and the
fraction of cells that differ, for the lowest level of each variable (2-D fields as is)."""
import sys, glob, os
import numpy as np, netCDF4 as nc
A, B, px, py, fr = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
fa = sorted(glob.glob(A + '/wrfout_d01_*'))[0]; fb = os.path.join(B, os.path.basename(fa))
da, db = nc.Dataset(fa), nc.Dataset(fb)
xice = np.asarray(da['SEAICE'][0]); xland = np.asarray(da['XLAND'][0]); ny, nx = xice.shape
ice = xice >= 0.5; water = (xland > 1.5) & ~ice; land = (xland < 1.5) & ~ice
sp = lambda n, p: [n * k // p for k in range(p + 1)]; xs, ys = sp(nx, px), sp(ny, py)
for v in sys.argv[6:]:
    x = np.asarray(da[v][fr], dtype=np.float64); y = np.asarray(db[v][fr], dtype=np.float64)
    if x.ndim == 3: x, y = x[0], y[0]
    x, y = x[:ny, :nx], y[:ny, :nx]
    d = np.abs(x - y); out = []
    for j in range(py):
        for i in range(px):
            t = np.zeros((ny, nx), bool); t[ys[j]:ys[j+1], xs[i]:xs[i+1]] = True
            for n, c in (('ice', ice), ('water', water), ('land', land)):
                s = d[t & c]
                if s.size: out.append('r%d.%s %.2e (%.0f%%)' % (j*px+i, n, s.max(), 100.0*(s > 0).mean()))
    print('%-7s %s' % (v, '; '.join(out)))
