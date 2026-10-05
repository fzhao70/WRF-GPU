# Variable-by-variable comparison of two netCDF files: exact equality, count of differing values, max |diff|.
import sys, numpy as np
from netCDF4 import Dataset
a, b = Dataset(sys.argv[1]), Dataset(sys.argv[2])
nd = 0
for v in a.variables:
    x, y = a[v][:], b[v][:]
    if x.dtype.kind in "SU" or v == "Times": continue
    x, y = np.asarray(x), np.asarray(y)
    if x.shape != y.shape: print(f"  {v}: shape {x.shape} vs {y.shape}"); nd += 1; continue
    ne = ~((x == y) | (np.isnan(x) & np.isnan(y))) if x.dtype.kind == "f" else (x != y)
    n = int(ne.sum())
    if n:
        nd += 1
        print(f"  {v}: {n} of {x.size} differ, max|d| {float(np.max(np.abs(x[ne].astype(float) - y[ne].astype(float)))):.3e}")
print(f"  variables differing: {nd} of {len(a.variables)}")
