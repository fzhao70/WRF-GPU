#!/usr/bin/env python3
"""ULP differences between two wrfout files, split by land-use class.
   ulp_by_class.py A.nc B.nc [frame=1]
Classes from A's IVGTYP/XLAND at frame 0: urban (IVGTYP 1), glacier (24), other land, water.
float32 ULP distance = |ordered_int(a) - ordered_int(b)|. Prints n, ndiff, max ULP, p99 ULP, max |a-b|.
Also prints 'IDENTICAL' if every float field of the frame is bit-identical.
"""
import sys
import numpy as np
import netCDF4 as nc

VARS = ['TSK', 'HFX', 'LH', 'QFX', 'GRDFLX', 'T2', 'Q2', 'TH2', 'TV', 'TG', 'TRAD', 'ALBEDO', 'EMISS', 'FVEG',
        'SMOIS', 'SH2O', 'TSLB', 'CANWAT', 'SNOW', 'SFROFF', 'UDROFF', 'UST', 'ZNT', 'QSFC', 'PBLH']


def ordered(a):
    i = np.ascontiguousarray(a, dtype=np.float32).view(np.int32).astype(np.int64)
    return np.where(i < 0, -(i & 0x7FFFFFFF), i)


def main():
    A, B = nc.Dataset(sys.argv[1]), nc.Dataset(sys.argv[2])
    fr = int(sys.argv[3]) if len(sys.argv) > 3 else 1
    iv = np.asarray(A['IVGTYP'][0]); xl = np.asarray(A['XLAND'][0])
    cls = {'urban': (iv == 1) & (xl < 1.5), 'glacier': (iv == 24) & (xl < 1.5),
           'land': (iv != 1) & (iv != 24) & (xl < 1.5), 'water': xl >= 1.5}
    print('frame %d  %s' % (fr, ''.join(A['Times'][fr].astype(str))))
    print('cells: ' + '  '.join('%s=%d' % (k, int(m.sum())) for k, m in cls.items()))
    alleq = True
    for v in sorted(A.variables):
        if v not in B.variables or A[v].dtype != np.float32 or A[v].ndim < 3: continue
        if not np.array_equal(np.asarray(A[v][fr]).view(np.int32), np.asarray(B[v][fr]).view(np.int32)):
            alleq = False
    print('ALL FLOAT FIELDS BIT-IDENTICAL' if alleq else 'fields differ')
    print('%-8s %-8s %8s %8s %12s %10s %11s' % ('var', 'class', 'n', 'ndiff', 'maxULP', 'p99ULP', 'max|a-b|'))
    for v in VARS:
        if v not in A.variables or v not in B.variables: continue
        a = np.asarray(A[v][fr], dtype=np.float32); b = np.asarray(B[v][fr], dtype=np.float32)
        d = np.abs(ordered(a) - ordered(b)); ad = np.abs(a.astype(np.float64) - b)
        for k, m in cls.items():
            if not m.any(): continue
            mm = np.broadcast_to(m, a.shape) if a.ndim == 2 else np.broadcast_to(m[None], a.shape)
            dd = d[mm]; aa = ad[mm]
            print('%-8s %-8s %8d %8d %12d %10.1f %11.4g' % (v, k, dd.size, int((dd > 0).sum()), int(dd.max()),
                  float(np.percentile(dd, 99)), float(aa.max())))


if __name__ == '__main__':
    main()
