#!/usr/bin/env python3
"""Phase-20 48 h verification of the GPU Noah-MP runoff options against the CPU reference.

CPU: pristine WRF 4.8.0 (ifort, 128 ranks; verify48/cpu_<opt>).  GPU: track RUNOFF 37ca457d (4xA100;
cases/land5km_wet/runs/<job>/g48_<opt>).  Same inputs, namelist physics, fixed dt 30 s.  Not a bit
gate: chaotic integrations.  Frames paired by Times; t=0 skipped; statistics are time means over
the hourly frames of the per-frame grid RMSE / domain-mean bias.

Per option X and field:
  err     = RMSE(GPU_X  - CPU_X)       the port's distance from the CPU
  base    = RMSE(GPU_33 - CPU_33)      the same distance for the accepted default GPU Noah-MP
  floor   = RMSE(GPU_Xp  - GPU_X)       chaos floor of option X: same GPU binary, THM/T perturbed by 1 ULP
  cfloor  = RMSE(CPU_33p - CPU_33)     CPU chaos floor of the default (reported only)
  effect  = RMSE(CPU_X  - CPU_33)      how much option X changes the answer
Verdict: PASS if err <= 1.10 * max(base, floor)  (the phase-18 rule, HEAD vs S2, with the option's own floor).
usage: verify48.py --pert <pert_run_dir> [...] -- <gpu_run_dir> [...]
"""
import glob, os, sys
import numpy as np
from netCDF4 import Dataset

P20 = '/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase20_noahmp_runoff_20260929'
OPTS = os.environ.get('OPTS', '33,11,22,44,55,66,77,88i1').split(',')   # '33' is always the base
# fields present in both outputs (the CPU build writes no HFX/LH/GRDFLX/SMOIS): fluxes via QFX and
# the ACHFX/ACLHF accumulations, soil water via SH2O (layers 1 and 4)
FIELDS = ['T2', 'Q2', 'PSFC', 'TSK', 'QFX', 'ACHFX', 'ACLHF', 'SH2O1', 'SH2O4', 'SFROFF', 'UDROFF',
          'ZWT', 'SMCWTD', 'RECH', 'SNOWH', 'CANWAT', 'RAINNC']
TOL = 1.10

def index(pattern):
    idx = {}
    for f in sorted(glob.glob(pattern)):
        with Dataset(f) as ds:
            for k, t in enumerate(ds.variables['Times'][:]):
                idx[b''.join(t).decode()] = (f, k)
    return idx

_cache = {}
def get(loc, name):
    f, k = loc
    lay = None
    if name.startswith('SH2O'): lay = int(name[4:]) - 1; name = 'SH2O'
    if (f, name) not in _cache:
        with Dataset(f) as ds:
            _cache[(f, name)] = np.asarray(ds.variables[name][:], dtype=np.float64)
    a = _cache[(f, name)][k]
    return a[lay] if lay is not None else a

def stats(ia, ib, name):
    times = sorted(set(ia) & set(ib))[1:]
    if not times: return None
    r, b = [], []
    for t in times:
        d = get(ia[t], name) - get(ib[t], name)
        r.append(np.sqrt(np.mean(d * d))); b.append(np.mean(d))
    return float(np.mean(r)), float(np.mean(b)), len(times)

def main():
    args = sys.argv[1:]; i = args.index('--')
    pdirs, gdirs = [a for a in args[:i] if a != '--pert'], args[i + 1:]
    gpu, pert = {}, {}
    for d in gdirs:
        for o in OPTS:
            p = os.path.join(d, f'g48_{o}')
            if os.path.isdir(p): gpu[o] = index(os.path.join(p, 'wrfout_d01_*'))
    for d in pdirs:
        for o in OPTS:
            p = os.path.join(d, f'p48_{o}')
            if os.path.isdir(p): pert[o] = index(os.path.join(p, 'wrfout_d01_*'))
    cpudir = lambda o: f'{P20}/verify48/cpu_r{o}' if os.path.isdir(f'{P20}/verify48/cpu_r{o}') else f'{P20}/verify48/cpu_{o}'
    cpu = {o: index(f'{cpudir(o)}/wrfout_d01_*') for o in OPTS}
    try:
        cpup = index(f'{P20}/verify48/cpu_r33_pert/wrfout_d01_*') if os.environ.get('CPU_FLOOR', '1') == '1' else {}
    except OSError:
        cpup = {}   # control run still being written
    print(f"{'opt':5s} {'field':8s} {'frames':>6s} {'err':>11s} {'base':>11s} {'floor':>11s} {'cfloor':>11s} {'effect':>11s} {'bias':>11s}  verdict")
    fails = []
    for o in OPTS:
        if o not in gpu or not cpu[o]:
            print(f'{o:5s} missing GPU or CPU output'); continue
        for fld in FIELDS:
            _cache.clear()   # bound memory: one field at a time
            e = stats(gpu[o], cpu[o], fld); bs = stats(gpu['33'], cpu['33'], fld)
            fl = stats(pert[o], gpu[o], fld) if o in pert else None
            cf = stats(cpup, cpu['33'], fld) if cpup else None; ef = stats(cpu[o], cpu['33'], fld)
            if e is None or bs is None or fl is None: continue
            cfv = cf[0] if cf else float('nan')
            lim = TOL * max(bs[0], fl[0])
            v = 'PASS' if e[0] <= lim or e[0] == 0.0 else 'FAIL'
            if v == 'FAIL': fails.append((o, fld))
            print(f'{o:5s} {fld:8s} {e[2]:6d} {e[0]:11.4g} {bs[0]:11.4g} {fl[0]:11.4g} {cfv:11.4g} {ef[0]:11.4g} {e[1]:11.3g}  {v}')
        print()
    print('FAILS:', fails if fails else 'none')

if __name__ == '__main__':
    main()
