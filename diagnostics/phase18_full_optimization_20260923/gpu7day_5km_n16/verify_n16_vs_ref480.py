#!/usr/bin/env python3
"""Phase-18 N16 7-day verification (arm label HEAD = the N16 run, gpu7day_5km_n16), 5 km: HEAD and S2 (both 4xA100) against pristine WRF 4.8.0 on
128 CPU ranks (ref480_7day).  Not a bit-identity gate: three chaotic integrations of the same
model, same inputs and namelist physics.  The question is whether HEAD's distance from the CPU
reference is the same as S2's (the GPU arm that is already in use).

Frames are paired by the Times variable (the reference writes colons in file names, the GPU arms
underscores).  Reference fields come from wrfout, except SWDOWN/OLR/HFX/LH, which its field list
moves to the hourly wrf2d stream.  t=0 is skipped.  For each field and arm: time-mean of the
grid RMSE (arm - ref), time-mean of the domain-mean bias, and HEAD vs S2 for scale.
Verdict per field: PASS if RMSE(HEAD) <= 1.10 x RMSE(S2).

Run: module load conda && conda activate npl && python3 verify_head_vs_ref480.py
"""
import glob, os, sys
os.environ.setdefault('MPI4PY_RC_INITIALIZE', '0')
import numpy as np
from netCDF4 import Dataset

P18 = '/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase18_full_optimization_20260923'
REF = f'{P18}/ref480_7day/run'
ARMS = {'S2': f'{P18}/gpu7day_5km/run', 'HEAD': f'{P18}/gpu7day_5km_n16/run'}
F2D = {'SWDOWN', 'OLR', 'HFX', 'LH'}
FIELDS = ['T2', 'Q2', 'PSFC', 'U10', 'V10', 'GLW', 'SWDOWN', 'OLR', 'HFX', 'LH', 'RAINNC', 'CLDFRA', 'QCLOUD']
GATED = ['T2', 'Q2', 'PSFC', 'GLW', 'SWDOWN', 'OLR']
TOL = 1.10

def index(pattern):
    idx = {}
    for f in sorted(glob.glob(pattern)):
        with Dataset(f) as ds:
            for k, t in enumerate(ds.variables['Times'][:]):
                idx[b''.join(t).decode()] = (f, k)
    return idx

def get(loc, name):
    f, k = loc
    with Dataset(f) as ds:
        return np.asarray(ds.variables[name][k], dtype=np.float64)

ref_out = index(f'{REF}/wrfout_d01_*'); ref_2d = index(f'{REF}/wrf2d_d01_*')
arm_idx = {a: index(f'{d}/wrfout_d01_*') for a, d in ARMS.items()}
times = sorted(set(ref_out) & set.intersection(*(set(v) for v in arm_idx.values())))[1:]
if not times: sys.exit('no common frames')
print(f'common hourly frames (t=0 skipped): {len(times)}  {times[0]} .. {times[-1]}')
acc = {n: {k: [] for k in ('rS2', 'rHEAD', 'bS2', 'bHEAD', 'rHS')} for n in FIELDS}
for t in times:
    for n in FIELDS:
        rloc = ref_2d.get(t) if n in F2D else ref_out.get(t)
        if rloc is None: continue
        r = get(rloc, n); v = {a: get(arm_idx[a][t], n) for a in ARMS}
        for a in ARMS:
            d = v[a] - r
            acc[n]['r' + a].append(np.sqrt(np.mean(d * d))); acc[n]['b' + a].append(d.mean())
        dh = v['HEAD'] - v['S2']; acc[n]['rHS'].append(np.sqrt(np.mean(dh * dh)))
print(f"\n{'field':8s} {'frames':>6s} {'RMSE S2':>11s} {'RMSE HEAD':>11s} {'HEAD/S2':>8s} "
      f"{'bias S2':>11s} {'bias HEAD':>11s} {'RMSE H-S2':>11s}  verdict")
fails = []
for n in FIELDS:
    a = acc[n]
    if not a['rS2']:
        print(f'{n:8s}  (not in both streams)'); continue
    rs, rh = np.mean(a['rS2']), np.mean(a['rHEAD'])
    ratio = rh / rs if rs > 0 else (float('nan') if rh == 0 else float('inf'))
    verdict = ('PASS' if ratio <= TOL else 'FAIL') if n in GATED else '(info)'
    if verdict == 'FAIL': fails.append(n)
    print(f'{n:8s} {len(a["rS2"]):6d} {rs:11.4e} {rh:11.4e} {ratio:8.3f} {np.mean(a["bS2"]):+11.4e} '
          f'{np.mean(a["bHEAD"]):+11.4e} {np.mean(a["rHS"]):11.4e}  {verdict}')
last = times[-24:]
print(f'\nlast 24 frames only ({last[0]} .. {last[-1]}):')
for n in GATED:
    k = len(acc[n]['rS2']); s = slice(max(0, k - 24), k)
    rs, rh = np.mean(acc[n]['rS2'][s]), np.mean(acc[n]['rHEAD'][s])
    print(f'  {n:8s} RMSE S2 {rs:11.4e}  HEAD {rh:11.4e}  HEAD/S2 {rh/rs:6.3f}')
print('\nOVERALL:', 'PASS' if not fails else 'FAIL (' + ', '.join(fails) + ')',
      f'-- gate: RMSE(HEAD vs ref) <= {TOL} x RMSE(S2 vs ref) for {", ".join(GATED)}')
