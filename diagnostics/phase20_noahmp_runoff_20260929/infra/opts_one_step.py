#!/usr/bin/env python3
"""Stage-09 one-step table: per option value, GPU vs host (porting error) and GPU vs default
(size of the option's physics effect), on the last wrfout frame.
   opts_one_step.py RUN_DIR > table.txt
RUN_DIR holds <opt><v>_gpu, <opt><v>_host, <opt><v>_gpu_rep and def_opts (from arms/opts_rst33.txt)."""
import sys, glob, os
import numpy as np
import netCDF4 as nc

FIELDS = ['TSK', 'HFX', 'LH', 'T2', 'TG', 'TV', 'EAH', 'SMOIS', 'SH2O', 'SNOW', 'SNOWH', 'SFROFF', 'UDROFF']
VALUES = ['tksno2', 'tksno3', 'tksno4', 'tksno5', 'btr2', 'btr3', 'inf2', 'stc2', 'stc3', 'gla2',
          'rsf2', 'rsf3', 'rsf4', 'snf2', 'snf3', 'snf4', 'snf5']

def ordered(a):
    i = a.astype(np.float32).view(np.int32).astype(np.int64)
    return np.where(i < 0, -(i & 0x7FFFFFFF), i)

def wrfout(d):
    return sorted(glob.glob(os.path.join(d, 'wrfout_d01_*')))[-1]

def compare(fa, fb):
    A, B = nc.Dataset(fa), nc.Dataset(fb)
    out = {}
    for v in FIELDS:
        if v not in A.variables or v not in B.variables:
            continue
        a = np.asarray(A[v][-1]).ravel(); b = np.asarray(B[v][-1]).ravel()
        d = np.abs(ordered(a) - ordered(b))
        out[v] = (int((d > 0).sum()), int(d.max()), float(np.max(np.abs(a - b))))
    A.close(); B.close()
    return out

def main():
    run = sys.argv[1]
    dflt = wrfout(os.path.join(run, 'def_opts'))
    print(f'# stage-09 one-step gates, run {run}')
    print(f'# gh = GPU vs NOAHMP_GPU_FORCE_HOST=1 ; gd = GPU vs default GPU (option effect)')
    print(f"{'value':8s} {'field':7s} {'gh_ndiff':>9s} {'gh_maxULP':>11s} {'gh_max|d|':>10s} "
          f"{'gd_ndiff':>9s} {'gd_max|d|':>10s}")
    for val in VALUES:
        g = wrfout(os.path.join(run, val + '_gpu'))
        gh = compare(g, wrfout(os.path.join(run, val + '_host')))
        gd = compare(g, dflt)
        for v in FIELDS:
            if v not in gh:
                continue
            print(f'{val:8s} {v:7s} {gh[v][0]:9d} {gh[v][1]:11d} {gh[v][2]:10.3g} {gd[v][0]:9d} {gd[v][2]:10.3g}')
        print()

if __name__ == '__main__':
    main()
