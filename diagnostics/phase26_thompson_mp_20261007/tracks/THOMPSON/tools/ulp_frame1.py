#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""ulp_frame1.py DIR_A DIR_B : first frame after step 1 (frame index 1 of the first wrfout file); per float32 variable:
number of differing values, max ULP, and counts at 1/2/3/>3 ULP."""
import sys, glob, numpy as np, netCDF4 as nc
def o(a):
    i = np.ascontiguousarray(a, dtype=np.float32).view(np.int32).astype(np.int64); return np.where(i < 0, -(i & 0x7FFFFFFF), i)
fa = sorted(glob.glob(sys.argv[1] + '/wrfout_d01_*'))[0]; fb = sorted(glob.glob(sys.argv[2] + '/wrfout_d01_*'))[0]
a, b = nc.Dataset(fa), nc.Dataset(fb); n = 0
print('frame', ''.join(np.asarray(a['Times'][1]).astype(str)))
for v in a.variables:
    x, y = np.asarray(a[v][1:2]), np.asarray(b[v][1:2])
    if x.dtype != np.float32 or x.tobytes() == y.tobytes(): continue
    d = np.abs(o(x) - o(y)); n += 1
    print('%-12s ndiff %8d max %12d  1:%d 2:%d 3:%d >3:%d' % (v, (d > 0).sum(), d.max(), (d == 1).sum(), (d == 2).sum(), (d == 3).sum(), (d > 3).sum()))
print('variables differing:', n)
