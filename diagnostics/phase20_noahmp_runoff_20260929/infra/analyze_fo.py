#!/usr/bin/env python3
"""First-order (1-step) analysis of the phase-20 runoff arms.
   analyze_fo.py <run_dir>     (run_dir holds r<opt>_gpu / r<opt>_host / ... subdirs)
For each option and field: GPU-vs-host max ULP / #diff / max|d|, and the option's effect relative
to 3/3 on each path (max|X-33|), with err/effect = max|gpu_X-host_X| / max|host_X-host_33|.
Also: repeat identity and host-path invariance vs the production binary.
"""
import sys, os
import numpy as np
import netCDF4 as nc

R = sys.argv[1]
F = os.environ.get('WRFOUT', 'wrfout_d01_2020-07-15_00_00_00')
FIELDS = ['SMOIS', 'SH2O', 'SFROFF', 'UDROFF', 'ZWT', 'WA', 'WT', 'SMCWTD', 'RECH', 'QRFS', 'QSPRINGS',
          'QSLAT', 'TSK', 'HFX', 'LH', 'EAH']
OPTS = ['33', '11', '22', '44', '55', '66', '77', '88i1', '88i2', '88i3']

def load(arm):
    p = os.path.join(R, arm, F)
    if not os.path.exists(p): return None
    d = nc.Dataset(p); out = {v: np.asarray(d[v][-1], dtype=np.float32) for v in FIELDS if v in d.variables}
    d.close(); return out

def ordered(a):
    i = a.view(np.int32).astype(np.int64); return np.where(i < 0, -(i & 0x7FFFFFFF), i)

def ulp(a, b): return np.abs(ordered(a) - ordered(b))

def whole_identical(a, b):
    pa, pb = os.path.join(R, a, F), os.path.join(R, b, F)
    if not (os.path.exists(pa) and os.path.exists(pb)): return 'missing'
    A, B = nc.Dataset(pa), nc.Dataset(pb); nd = []
    for v in A.variables:
        if v == 'Times': continue
        x, y = np.asarray(A[v][:]), np.asarray(B[v][:])
        if x.shape != y.shape or not np.array_equal(x.view(np.uint8) if x.dtype.kind == 'f' else x,
                                                     y.view(np.uint8) if y.dtype.kind == 'f' else y):
            nd.append(v)
    A.close(); B.close()
    return 'IDENTICAL (all variables)' if not nd else f'{len(nd)} variables differ: {nd[:8]}'

h33 = load('r33_host'); g33 = load('r33_gpu')
print(f"{'opt':5s} {'field':8s} {'ndiff':>7s} {'maxULP':>9s} {'p99.9':>8s} {'max|g-h|':>10s} {'eff_host':>10s} {'eff_gpu':>10s} {'err/eff':>8s}")
for o in OPTS:
    g, h = load(f'r{o}_gpu'), load(f'r{o}_host')
    if g is None or h is None: print(f'{o}: missing'); continue
    for v in FIELDS:
        if v not in g: continue
        u = ulp(g[v], h[v]); err = float(np.max(np.abs(g[v] - h[v])))
        eh = float(np.max(np.abs(h[v] - h33[v]))); eg = float(np.max(np.abs(g[v] - g33[v])))
        r = err / eh if eh > 0 else float('nan')
        print(f"{o:5s} {v:8s} {int((u>0).sum()):7d} {int(u.max()):9d} {np.percentile(u,99.9):8.1f} {err:10.3g} {eh:10.3g} {eg:10.3g} {r:8.3g}")
    print()
print('repeat r33_gpu vs r33_gpu_rep :', whole_identical('r33_gpu', 'r33_gpu_rep'))
print('repeat r55_gpu vs r55_gpu_rep :', whole_identical('r55_gpu', 'r55_gpu_rep'))
print('host path r55 new vs prod     :', whole_identical('r55_host', 'r55_prod_host'))
print('host path r77 new vs prod     :', whole_identical('r77_host', 'r77_prod_host'))
print('r33 gpu new vs prod gpu       :', whole_identical('r33_gpu', 'r33_prod_gpu'))
