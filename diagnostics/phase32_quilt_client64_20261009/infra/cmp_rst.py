#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""cmp_rst.py A B : compare two netCDF files variable by variable (bitwise) and their global attributes."""
import sys, numpy as np, netCDF4 as nc
a, b = nc.Dataset(sys.argv[1]), nc.Dataset(sys.argv[2])
dv = [v for v in a.variables if v not in b.variables or np.asarray(a[v][:]).tobytes() != np.asarray(b[v][:]).tobytes()]
da = [(k, a.getncattr(k), b.getncattr(k) if k in b.ncattrs() else None) for k in a.ncattrs() if k not in b.ncattrs() or str(a.getncattr(k)) != str(b.getncattr(k))]
print('variables: %d, differing: %d %s' % (len(a.variables), len(dv), dv[:20]))
print('global attributes differing: %s' % da)
