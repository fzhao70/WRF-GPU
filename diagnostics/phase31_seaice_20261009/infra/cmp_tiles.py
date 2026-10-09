#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""cmp_tiles.py DIR_A DIR_B NPX NPY [FRAME ...] : per MPI tile and per cell class, which wrfout variables differ.
Cell classes from DIR_A frame 0: ice = SEAICE (= XICE) >= 0.5, water = XLAND > 1.5 and not ice, land = XLAND < 1.5 and not ice.
Tiles follow WRF's patch split (rank = i + j*NPX, j from the south). 2-D/3-D float fields on the mass grid only
(staggered fields are reported whole-domain). FRAME defaults to 1 (first frame after step 1) and the last frame."""
import sys, glob, os
import numpy as np, netCDF4 as nc

def ordered(a):
    i = np.ascontiguousarray(a, dtype=np.float32).view(np.int32).astype(np.int64)
    return np.where(i < 0, -(i & 0x7FFFFFFF), i)

A, B, px, py = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
fa = sorted(glob.glob(A + '/wrfout_d01_*'))[0]; fb = os.path.join(B, os.path.basename(fa))
da, db = nc.Dataset(fa), nc.Dataset(fb)
nt = len(da.dimensions['Time'])
frames = [int(x) for x in sys.argv[5:]] or sorted({min(1, nt - 1), nt - 1})
xice = np.asarray(da['SEAICE'][0]); xland = np.asarray(da['XLAND'][0]); ny, nx = xice.shape
ice = xice >= 0.5; water = (xland > 1.5) & ~ice; land = (xland < 1.5) & ~ice
sp = lambda n, p: [n * k // p for k in range(p + 1)]
xs, ys = sp(nx, px), sp(ny, py)
tiles = []
for j in range(py):
    for i in range(px):
        m = np.zeros((ny, nx), bool); m[ys[j]:ys[j+1], xs[i]:xs[i+1]] = True; tiles.append(m)
print('tiles:', ' '.join('r%d ice=%d water=%d land=%d' % (r, (t & ice).sum(), (t & water).sum(), (t & land).sum()) for r, t in enumerate(tiles)))
for fr in frames:
    print('== frame %d (%s)' % (fr, ''.join(c.decode() for c in da['Times'][fr])))
    nbad = 0
    for v in da.variables:
        x, y = np.asarray(da[v][fr]), np.asarray(db[v][fr])
        if x.tobytes() == y.tobytes(): continue
        nbad += 1
        if x.dtype != np.float32: print('  %-12s non-float differs' % v); continue
        d = np.abs(ordered(x) - ordered(y))
        if x.shape[-2:] != (ny, nx):
            print('  %-12s (staggered) ndiff=%d maxULP=%d' % (v, (d > 0).sum(), d.max())); continue
        dd = d.reshape(-1, ny, nx).max(axis=0)
        cells = []
        for r, t in enumerate(tiles):
            for name, cm in (('ice', ice), ('water', water), ('land', land)):
                s = dd[t & cm]
                if s.size and s.max() > 0: cells.append('r%d.%s %d/%d max%d' % (r, name, (s > 0).sum(), s.size, s.max()))
        print('  %-12s %s' % (v, '; '.join(cells)))
    print('  variables differing: %d' % nbad)
