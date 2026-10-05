#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""Compare ALL frames of two wrfout/wrfrst files: every float variable, report identical / max ULP (float32).
Usage: cmp_wrfout.py ref.nc new.nc [label]"""
import sys
import numpy as np
import netCDF4 as nc

a = nc.Dataset(sys.argv[1]); b = nc.Dataset(sys.argv[2]); lab = sys.argv[3] if len(sys.argv) > 3 else ''
ndiff = 0; nvar = 0; worst = []
for v in a.variables:
    x = a[v]
    if x.dtype != np.float32 or v not in b.variables or 'Time' not in x.dimensions[:1]:
        continue
    p = np.asarray(x[:]).ravel(); q = np.asarray(b[v][:]).ravel()
    if p.size != q.size: print('size mismatch', v); ndiff += 1; continue
    nvar += 1
    if p.tobytes() == q.tobytes():
        continue
    ndiff += 1
    pi = p.view(np.int32).astype(np.int64); qi = q.view(np.int32).astype(np.int64)
    pi = np.where(pi < 0, -(pi & 0x7fffffff), pi); qi = np.where(qi < 0, -(qi & 0x7fffffff), qi)
    ulp = np.abs(pi - qi)
    worst.append((int(ulp.max()), v, int((ulp > 0).sum()), int((ulp > 1).sum())))
worst.sort(reverse=True)
print(f'{lab} frames={len(a.dimensions["Time"])}/{len(b.dimensions["Time"])} vars={nvar} differing={ndiff}' + ('  IDENTICAL' if ndiff == 0 else ''))
for w in worst[:12]:
    print(f'   {w[1]:12s} maxULP={w[0]:>12d} npts>0={w[2]:>8d} npts>1={w[3]:>8d}')
