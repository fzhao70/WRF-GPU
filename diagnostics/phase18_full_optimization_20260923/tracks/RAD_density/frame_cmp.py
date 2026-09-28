#!/usr/bin/env python3
"""Bit-compare every numeric variable of frame 0 (and 1 if present) of wrfout 07-16_00 against N16's 7-day run."""
import sys, netCDF4 as nc, numpy as np
ref = nc.Dataset(sys.argv[1]); new = nc.Dataset(sys.argv[2])
nf = min(len(ref.dimensions['Time']), len(new.dimensions['Time']))
for t in range(nf):
    bad = [v for v in new.variables if new.variables[v].dtype.kind in 'fiu' and
           not np.array_equal(np.asarray(ref.variables[v][t]), np.asarray(new.variables[v][t]), equal_nan=True)]
    print(f"frame {t} {bytes(new.variables['Times'][t]).decode()}: {'IDENTICAL' if not bad else 'DIFFER ' + str(len(bad)) + ' vars e.g. ' + ','.join(bad[:8])}")
