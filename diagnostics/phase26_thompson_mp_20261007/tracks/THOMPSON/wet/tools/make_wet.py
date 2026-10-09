"""make_wet.py SRC_RUN DST_RUN : exercise input for the Thompson gate (phase 26).
The real_case_* wrfinput_d01 files are dry (QVAPOR ~1e-6) and the phase 24 moist inputs (RH <= 0.85) leave Thompson
nearly idle for 10 min. This writes DST_RUN = symlinks to every file of SRC_RUN except wrfinput_d01, which is a copy
with QVAPOR = RH(p) qsat_liq(T,p) (Bolton; RH 0.95 at 1000 hPa, 1.02 from 900 to 450 hPa, 0.80 at 300 hPa, 0.30 at
200 hPa and above), seeded hydrometeors (QCLOUD 2e-4 for 850-700 hPa, QRAIN 3e-4 for 950-750 hPa where T>275 K,
QGRAUP 5e-5 for 650-500 hPa where T<268 K, QSNOW 1e-4 for 550-350 hPa where T<268 K, QICE 2e-5 for 400-250 hPa
where T<250 K) and THM recomputed from the unchanged dry theta. Synthetic: used only to exercise the scheme
identically in the base and port binaries. Lateral boundaries stay dry."""
import sys, os, shutil, numpy as np, netCDF4 as nc
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
for n in os.listdir(src):
    if n == 'wrfinput_d01': continue
    p = os.path.join(dst, n)
    if not os.path.lexists(p): os.symlink(os.path.realpath(os.path.join(src, n)), p)
out = os.path.join(dst, 'wrfinput_d01')
shutil.copyfile(os.path.realpath(os.path.join(src, 'wrfinput_d01')), out)
d = nc.Dataset(out, 'r+')
t = np.asarray(d['T'][0], dtype=np.float64); p = np.asarray(d['P'][0] + d['PB'][0], dtype=np.float64)
T = (t + 300.) * (p / 1.e5) ** (287. / 1004.5)
es = 611.2 * np.exp(17.67 * (T - 273.15) / (T - 29.65)); qs = 0.622 * es / np.maximum(p - es, 1.)
rh = np.interp(-p, [-100000., -90000., -45000., -30000., -20000.], [0.95, 1.02, 1.02, 0.80, 0.30])
q = np.maximum(rh * qs, 1.e-6)
def band(pt, pb): return (p <= pb) & (p >= pt)
seed = {'QCLOUD': (2e-4, band(70000., 85000.)),
        'QRAIN':  (3e-4, band(75000., 95000.) & (T > 275.)),
        'QGRAUP': (5e-5, band(50000., 65000.) & (T < 268.)),
        'QSNOW':  (1e-4, band(35000., 55000.) & (T < 268.)),
        'QICE':   (2e-5, band(25000., 40000.) & (T < 250.))}
for v, (val, m) in seed.items():
    a = np.asarray(d[v][0]).copy(); a[m] = val; d[v][0] = a.astype(np.float32)
    print(v, 'cells', int(m.sum()))
d['QVAPOR'][0] = q.astype(np.float32)
d['THM'][0] = ((t + 300.) * (1. + 1.6077 * q) - 300.).astype(np.float32)
d.close()
print(out, 'QVAPOR mean k=0,10,20:', [float(q[k].mean()) for k in (0, 10, 20)], 'max', float(q.max()))
