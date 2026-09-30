#!/usr/bin/env python3
"""ULP comparison of two wrfout files (same frame index), for Noah-MP land fields.
   compare_ulp.py A.nc B.nc [frame=-1] [csv_out]
Prints, per variable: elements, differing elements, max ULP, 99.9th percentile ULP, max |abs diff|.
float32 ULP distance = |ordered_int(a) - ordered_int(b)| on the IEEE-754 bit patterns.
"""
import sys
import numpy as np
import netCDF4 as nc

VARS = ['SMOIS', 'SH2O', 'TSLB', 'TSK', 'HFX', 'LH', 'GRDFLX', 'SFROFF', 'UDROFF', 'ZWT', 'WA', 'WT',
        'SMCWTD', 'DEEPRECHXY', 'RECH', 'QRFS', 'QSPRINGS', 'QSLAT', 'CANWAT', 'SNOW', 'TV', 'TG', 'T2', 'Q2',
        'ACRUNSF', 'ACRUNSB', 'ACQRF', 'ACQSPRING', 'ACQLAT', 'ACRECH', 'QINTS', 'ETRAN', 'EDIR', 'ECAN',
        'FVEG', 'SAG', 'SAV', 'QTDRAIN', 'EAH', 'TAH', 'CHV', 'CHB']

def ordered(a):
    i = a.astype(np.float32).view(np.int32).astype(np.int64)
    return np.where(i < 0, -(i & 0x7FFFFFFF), i)

def main():
    fa, fb = sys.argv[1], sys.argv[2]
    frame = int(sys.argv[3]) if len(sys.argv) > 3 else -1
    out = sys.argv[4] if len(sys.argv) > 4 else None
    A, B = nc.Dataset(fa), nc.Dataset(fb)
    rows = []
    for v in VARS + sorted(set(A.variables) - set(VARS)):
        if v not in A.variables or v not in B.variables: continue
        va, vb = A[v], B[v]
        if va.dtype != np.float32 or va.ndim < 3 or va.dimensions[0] != 'Time': continue
        a = np.asarray(va[frame]).ravel(); b = np.asarray(vb[frame]).ravel()
        d = np.abs(ordered(a) - ordered(b))
        nd = int((d > 0).sum())
        rows.append((v, a.size, nd, int(d.max()), float(np.percentile(d, 99.9)), float(np.nanmax(np.abs(a - b)))))
    A.close(); B.close()
    only = [r for r in rows if r[0] in VARS]
    print(f"{'var':12s} {'n':>9s} {'ndiff':>9s} {'maxULP':>12s} {'p99.9ULP':>10s} {'maxabs':>11s}")
    for r in only:
        print(f"{r[0]:12s} {r[1]:9d} {r[2]:9d} {r[3]:12d} {r[4]:10.1f} {r[5]:11.4g}")
    ndv = [r[0] for r in rows if r[2] > 0]
    print(f"variables compared: {len(rows)}; differing: {len(ndv)}")
    if out:
        with open(out, 'w') as f:
            f.write('var,n,ndiff,maxulp,p999ulp,maxabs\n')
            for r in rows: f.write(','.join(map(str, r)) + '\n')

if __name__ == '__main__':
    main()
