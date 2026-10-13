"""For points where base and T1 TH2 differ: smallest pow-ULP distance k (|k_base - k_T1|) such that
TH2_base = fp32(T2*(p_cr + k_base ulp)) and TH2_T1 = fp32(T2*(p_cr + k_T1 ulp)), k in -2..2; histogram of TH2 ULP
distance against that pow distance.  usage: python -I th2_powulp.py <base wrfout> <T1 wrfout> <frame>"""
import sys, numpy as np, netCDF4, collections
def ordd(a):
    i = a.view(np.int32).astype(np.int64); return np.where(i < 0, -(i & 0x7FFFFFFF), i)
A, B, t = netCDF4.Dataset(sys.argv[1]), netCDF4.Dataset(sys.argv[2]), int(sys.argv[3])
g = lambda D, v: D.variables[v][t].astype(np.float32).ravel()
T2, PS, hb, hd = g(A, 'T2'), g(A, 'PSFC'), g(A, 'TH2'), g(B, 'TH2')
RCP = np.float32(287.0) / (np.float32(7.0) * np.float32(287.0) / np.float32(2.0))
q = np.float32(1.0e5) / PS
p = (q.astype(np.float64) ** np.float64(RCP)).astype(np.float32)
P = {0: p}
for k in (1, 2):
    P[k] = np.nextafter(P[k-1], np.float32(np.inf)); P[-k] = np.nextafter(P[-(k-1)], np.float32(-np.inf))
idx = np.where(ordd(hb) != ordd(hd))[0]
H = collections.Counter()
for i in idx:
    kb = [k for k in P if ordd(np.array([T2[i] * P[k][i]], np.float32))[0] == ordd(hb[i:i+1])[0]]
    kd = [k for k in P if ordd(np.array([T2[i] * P[k][i]], np.float32))[0] == ordd(hd[i:i+1])[0]]
    dk = min((abs(a - b) for a in kb for b in kd), default=None)
    H[(int(abs(ordd(hb[i:i+1])[0] - ordd(hd[i:i+1])[0])), dk)] += 1
print('differing', len(idx), '(TH2 ulp, min pow ulp) ->', dict(sorted(H.items(), key=lambda x: str(x))))
