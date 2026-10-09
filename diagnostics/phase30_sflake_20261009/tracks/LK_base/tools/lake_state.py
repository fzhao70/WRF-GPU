#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""lake_state.py DIR : per frame, lake-point state of the first wrfout file: T_LAKE3D min/max, LAKE_ICEFRAC3D min/max and
#columns with ice, SNL2D min / #columns with snow layers, H2OSNO2D max, T_GRND2D min/max, TSK at lake pts, HFX/LH ranges, NaN count."""
import sys, glob, numpy as np, netCDF4 as nc
fs = sorted(glob.glob(sys.argv[1] + '/wrfout_d01_*')); d = nc.Dataset(fs[0])
lm = np.asarray(d['LAKEMASK'][0]) == 1
print('files', len(fs), 'lake points', lm.sum())
print('fr time                 Tlake_min Tlake_max  ice_min ice_max ncol_ice snl_min ncol_snl h2osno_max Tgrnd_min Tgrnd_max  TSKmin  TSKmax  HFXmin  HFXmax   LHmin   LHmax nNaN')
for f in fs:
  d = nc.Dataset(f)
  for t in range(len(d.dimensions['Time'])):
      g = lambda v: np.asarray(d[v][t])
      tl = g('T_LAKE3D')[:, lm]; ic = g('LAKE_ICEFRAC3D')[:, lm]; snl = g('SNL2D')[lm]; hs = g('H2OSNO2D')[lm]; tg = g('T_GRND2D')[lm]
      tsk = g('TSK')[lm]; hfx = g('HFX')[lm]; lh = g('LH')[lm]
      nnan = sum(int(np.isnan(x).sum()) for x in (tl, ic, snl, hs, tg, tsk, hfx, lh))
      print('%2d %s %9.3f %9.3f %8.4f %7.4f %8d %7.1f %8d %10.4f %9.3f %9.3f %7.2f %7.2f %7.2f %7.2f %7.2f %7.2f %4d' % (t, ''.join(np.asarray(d['Times'][t]).astype(str)),
          tl.min(), tl.max(), ic.min(), ic.max(), int((ic.max(axis=0) > 0).sum()), snl.min(), int((snl < 0).sum()), hs.max(), tg.min(), tg.max(),
          tsk.min(), tsk.max(), hfx.min(), hfx.max(), lh.min(), lh.max(), nnan))
