"""Decompose the TH2 base(host) vs T1(device) differences.
usage: python -I th2_ulp.py <base wrfout> <T1 wrfout> <frame>
Recomputes q = 1e5/PSFC (fp32 IEEE), p = q**RCP and TH2 = T2*p from the identical T2/PSFC, with p either
correctly rounded (pow in float64, rounded once to fp32) or p +- 1 ULP, and reports which candidate reproduces
the base and the T1 values; also the ULP distance of each to the correctly rounded TH2 (float64 T2*q**RCP)."""
import sys, numpy as np, netCDF4
def ordd(a):
    i = a.view(np.int32).astype(np.int64); return np.where(i < 0, -(i & 0x7FFFFFFF), i)
A, B, t = netCDF4.Dataset(sys.argv[1]), netCDF4.Dataset(sys.argv[2]), int(sys.argv[3])
g = lambda D, v: D.variables[v][t].astype(np.float32).ravel()
T2, PS = g(A, 'T2'), g(A, 'PSFC')
assert (T2.view(np.int32) == g(B, 'T2').view(np.int32)).all() and (PS.view(np.int32) == g(B, 'PSFC').view(np.int32)).all()
hb, hd = g(A, 'TH2'), g(B, 'TH2')
RCP = np.float32(287.0) / (np.float32(7.0) * np.float32(287.0) / np.float32(2.0))
q = np.float32(1.0e5) / PS
p_cr = (q.astype(np.float64) ** np.float64(RCP)).astype(np.float32)
exact = (T2.astype(np.float64) * q.astype(np.float64) ** np.float64(RCP)).astype(np.float32)
pm = np.nextafter(p_cr, np.float32(-np.inf)); pp = np.nextafter(p_cr, np.float32(np.inf))
cand = {'p_cr': T2 * p_cr, 'p-1ulp': T2 * pm, 'p+1ulp': T2 * pp}
d = ordd(hb) != ordd(hd)
print('RCP', repr(RCP), 'points', T2.size, 'differ', d.sum())
for name, h in (('base', hb), ('T1', hd)):
    m = {k: (ordd(c) == ordd(h)) for k, c in cand.items()}
    print(name, 'all points: matches', {k: int(v.sum()) for k, v in m.items()},
          'none', int((~(m['p_cr'] | m['p-1ulp'] | m['p+1ulp'])).sum()),
          '| ulp to correctly rounded TH2: max', int(np.abs(ordd(h) - ordd(exact)).max()),
          'n>0', int((ordd(h) != ordd(exact)).sum()))
    print(name, 'differing points: matches', {k: int((v & d).sum()) for k, v in m.items()})
u = np.abs(ordd(hb) - ordd(hd))
for i in np.where(u >= 2)[0][:5]:
    print('2ULP pt', i, 'T2', repr(T2[i]), 'PSFC', repr(PS[i]), 'q', repr(q[i]), 'p_cr', repr(p_cr[i]),
          'base', repr(hb[i]), 'T1', repr(hd[i]), 'exact', repr(exact[i]),
          'T2*p_cr', repr(cand['p_cr'][i]), 'T2*pm', repr(cand['p-1ulp'][i]), 'T2*pp', repr(cand['p+1ulp'][i]))
