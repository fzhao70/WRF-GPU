#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""cmp_th2.py DIR_REF DIR_NEW [PREFIX ...] : phase 38 combined gate (TH2 exception).
Compares every PREFIX_d01_* file (default prefix wrfout) present in DIR_NEW with the file of the same time in DIR_REF
(colon or underscore time names). Every variable of every frame must be bit identical, except TH2, which may differ by
<= 2 ULP (float32). Prints one line per file (bytes identical?, frames, TH2 differing points / max ULP per frame,
other differing variables) and a final 'GATE PASS n/n' or 'GATE FAIL'."""
import sys, os, glob, re, filecmp
import numpy as np, netCDF4 as nc

def ordered(a):
    i = np.ascontiguousarray(a, dtype=np.float32).view(np.int32).astype(np.int64)
    return np.where(i < 0, -(i & 0x7FFFFFFF), i)

REF, NEW = sys.argv[1], sys.argv[2]
prefixes = sys.argv[3:] or ['wrfout']
EXC, MAXULP = 'TH2', 2
files = sorted(os.path.basename(f) for p in prefixes for f in glob.glob('%s/%s_d01_*' % (NEW, p)))
nref = sum(len(glob.glob('%s/%s_d01_*' % (REF, p))) for p in prefixes)
npass = 0; th2max = 0; th2pts = 0
for f in files:
    r = os.path.join(REF, f)
    if not os.path.exists(r):
        r = os.path.join(REF, re.sub(r'_(\d\d)_(\d\d)_(\d\d)$', r'_\1:\2:\3', f))
    if not os.path.exists(r):
        print('%s NO REFERENCE FILE -> FAIL' % f); continue
    same = filecmp.cmp(r, os.path.join(NEW, f), shallow=False)
    if same:
        npass += 1; print('%s bytes_identical=True PASS' % f); continue
    da, db = nc.Dataset(r), nc.Dataset(os.path.join(NEW, f))
    nfr = len(da.dimensions['Time']); bad = []; th2 = []
    if set(da.variables) != set(db.variables): bad.append('variable lists differ')
    for v in da.variables:
        if v not in db.variables: continue
        x, y = np.asarray(da[v][:]), np.asarray(db[v][:])
        if x.shape != y.shape: bad.append('%s shape' % v); continue
        if x.tobytes() == y.tobytes():
            if v == EXC: th2 = [(0, 0)] * nfr
            continue
        if v == EXC and x.dtype == np.float32:
            for t in range(nfr):
                d = np.abs(ordered(x[t]) - ordered(y[t])); th2.append((int((d > 0).sum()), int(d.max())))
            continue
        if x.dtype == np.float32:
            d = np.abs(ordered(x) - ordered(y))
            fr = [t for t in range(nfr) if x[t].tobytes() != y[t].tobytes()] if x.ndim and x.shape[0] == nfr else []
            bad.append('%s ndiff=%d maxULP=%d frames=%s' % (v, (d > 0).sum(), d.max(), fr[:5]))
        else:
            bad.append('%s non-float differs' % v)
    # global attributes must match too
    ga = {k: str(da.getncattr(k)) for k in da.ncattrs()}; gb = {k: str(db.getncattr(k)) for k in db.ncattrs()}
    if ga != gb: bad.append('global attributes differ: %s' % [k for k in set(ga) | set(gb) if ga.get(k) != gb.get(k)][:5])
    tmax = max((m for _, m in th2), default=0); th2max = max(th2max, tmax); th2pts += sum(n for n, _ in th2)
    ok = not bad and tmax <= MAXULP
    npass += ok
    print('%s bytes_identical=False frames=%d TH2(ndiff,maxULP)/frame=%s others=%s %s' % (
        f, nfr, th2, 'ALL BIT-IDENTICAL' if not bad else 'DIFFER: ' + '; '.join(bad[:40]), 'PASS' if ok else 'FAIL'))
print('SUMMARY files %d (reference has %d), pass %d, TH2 max ULP %d, TH2 differing point-frames %d' % (
    len(files), nref, npass, th2max, th2pts))
print('GATE PASS %d/%d' % (npass, len(files)) if files and npass == len(files) else 'GATE FAIL %d/%d' % (npass, len(files)))
