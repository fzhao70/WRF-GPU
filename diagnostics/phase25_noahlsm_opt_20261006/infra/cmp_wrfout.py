#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""cmp_wrfout.py DIR_A DIR_B : compare every wrfout_d01_* file present in both run directories.
For each file: byte-level cmp, then every variable / every frame bit-for-bit; float32 differences in ULP.
Prints one verdict line per file and 'GATE PASS' if all variables of all files are bit-identical."""
import sys, os, glob, filecmp
import numpy as np, netCDF4 as nc

def ordered(a):
    i = np.ascontiguousarray(a, dtype=np.float32).view(np.int32).astype(np.int64)
    return np.where(i < 0, -(i & 0x7FFFFFFF), i)

A, B = sys.argv[1], sys.argv[2]
fa = sorted(os.path.basename(f) for f in glob.glob(A + '/wrfout_d01_*'))
fb = sorted(os.path.basename(f) for f in glob.glob(B + '/wrfout_d01_*'))
ok = bool(fa) and fa == fb
if fa != fb: print('FILE LISTS DIFFER', fa, fb)
for f in fa:
    if f not in fb: continue
    same_bytes = filecmp.cmp(os.path.join(A, f), os.path.join(B, f), shallow=False)
    da, db = nc.Dataset(os.path.join(A, f)), nc.Dataset(os.path.join(B, f))
    nfr = len(da.dimensions['Time']); nvar = 0; bad = []
    for v in da.variables:
        nvar += 1
        if v not in db.variables: bad.append((v, 'missing')); continue
        x, y = np.asarray(da[v][:]), np.asarray(db[v][:])
        if x.shape != y.shape: bad.append((v, 'shape')); continue
        if x.tobytes() == y.tobytes(): continue
        if x.dtype == np.float32:
            d = np.abs(ordered(x) - ordered(y)); bad.append((v, 'ndiff=%d maxULP=%d' % ((d > 0).sum(), d.max())))
        else:
            bad.append((v, 'non-float differs'))
    ok = ok and not bad
    print('%s frames=%d vars=%d bytes_identical=%s %s' % (f, nfr, nvar, same_bytes, 'ALL VARIABLES BIT-IDENTICAL' if not bad else 'DIFFER: ' + '; '.join('%s %s' % b for b in bad[:40])))
print('GATE PASS' if ok else 'GATE FAIL')
