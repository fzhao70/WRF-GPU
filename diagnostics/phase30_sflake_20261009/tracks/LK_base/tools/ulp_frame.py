#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""ulp_frame.py DIR_A DIR_B [frame ...] : per frame (default 1 and last) and per float32 variable of the first wrfout file:
number of differing values, max ULP and counts at 1/2/3/>3 ULP; also the same restricted to lake points (LAKEMASK==1)
for 2-D/3-D fields on the mass grid. Non-float variables: 'differs'."""
import sys, glob, numpy as np, netCDF4 as nc
def o(a):
    i = np.ascontiguousarray(a, dtype=np.float32).view(np.int32).astype(np.int64); return np.where(i < 0, -(i & 0x7FFFFFFF), i)
fa = sorted(glob.glob(sys.argv[1] + '/wrfout_d01_*'))[0]; fb = sorted(glob.glob(sys.argv[2] + '/wrfout_d01_*'))[0]
a, b = nc.Dataset(fa), nc.Dataset(fb); nt = len(a.dimensions['Time'])
frames = [int(x) for x in sys.argv[3:]] or [1, nt - 1]
lm = np.asarray(a['LAKEMASK'][0]) == 1
for fr in frames:
    print('== frame %d %s' % (fr, ''.join(np.asarray(a['Times'][fr]).astype(str)))); n = 0
    for v in a.variables:
        x, y = np.asarray(a[v][fr]), np.asarray(b[v][fr])
        if x.tobytes() == y.tobytes(): continue
        n += 1
        if x.dtype != np.float32: print('%-16s non-float differs' % v); continue
        d = np.abs(o(x) - o(y))
        s = '%-16s ndiff %8d max %12d  1:%d 2:%d 3:%d >3:%d' % (v, (d > 0).sum(), d.max(), (d == 1).sum(), (d == 2).sum(), (d == 3).sum(), (d > 3).sum())
        if x.shape[-2:] == lm.shape:
            dl = d[..., lm]; dn = d[..., ~lm]
            s += ' | lake pts ndiff %d max %d | non-lake ndiff %d max %d' % ((dl > 0).sum(), dl.max(), (dn > 0).sum(), dn.max() if dn.size else 0)
        print(s)
    print('variables differing:', n)
