# Per-variable, per-frame bit compare of two wrfout files. usage: python -I varcmp.py A B
import sys, numpy as np, netCDF4 as nc
a, b = nc.Dataset(sys.argv[1]), nc.Dataset(sys.argv[2])
nt = len(a.dimensions['Time']); ndiff = 0; first = None
for v in a.variables:
    x, y = a.variables[v][:], b.variables[v][:]
    x = np.ma.getdata(x); y = np.ma.getdata(y)
    if x.dtype.kind in 'fiu' and x.ndim >= 1 and x.shape[0] == nt:
        for t in range(nt):
            xt, yt = np.ascontiguousarray(x[t]), np.ascontiguousarray(y[t])
            if xt.tobytes() != yt.tobytes():
                ndiff += 1
                d = np.abs(xt.astype('f8') - yt.astype('f8')); n = int((xt != yt).sum())
                print(f'DIFF frame {t} {v} n={n} maxabs={d.max():.3e}')
                if first is None or t < first[0]: first = (t, v)
    elif x.tobytes() != y.tobytes():
        ndiff += 1; print(f'DIFF static {v}')
print(f'frames={nt} differing (var,frame) pairs={ndiff} first={first}')
