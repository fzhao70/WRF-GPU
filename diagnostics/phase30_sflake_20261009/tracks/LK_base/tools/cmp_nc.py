#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""cmp_nc.py A B : variable-by-variable bit comparison of two netCDF files (float32 ULP), plus global attrs."""
import sys, numpy as np, netCDF4 as nc
def ordered(a):
    i = np.ascontiguousarray(a, dtype=np.float32).view(np.int32).astype(np.int64)
    return np.where(i < 0, -(i & 0x7FFFFFFF), i)
a, b = nc.Dataset(sys.argv[1]), nc.Dataset(sys.argv[2])
nd = 0
for v in a.variables:
    if v not in b.variables: print('MISSING in B', v); nd += 1; continue
    x, y = np.asarray(a[v][:]), np.asarray(b[v][:])
    if x.shape != y.shape: print(v, 'shape', x.shape, y.shape); nd += 1; continue
    if x.tobytes() == y.tobytes(): continue
    nd += 1
    if x.dtype == np.float32:
        d = np.abs(ordered(x) - ordered(y)); print('%-14s ndiff=%d maxULP=%d' % (v, (d > 0).sum(), d.max()))
    else: print('%-14s non-float differs: %s -> %s' % (v, np.unique(x)[:5], np.unique(y)[:5]))
for v in b.variables:
    if v not in a.variables: print('MISSING in A', v); nd += 1
ga, gb = a.__dict__, b.__dict__
for k in sorted(set(ga) | set(gb)):
    if str(ga.get(k)) != str(gb.get(k)): print('ATTR', k, ga.get(k), '->', gb.get(k))
print('variables differing:', nd, 'of', len(a.variables))
