#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""cmp_prof.py A.sqlite B.sqlite [--marker PREFIX] [--first 5] [--last -3]
Per-step comparison of two nsys traces of one rank (A = cu_physics=0, B = cu_physics=6, same binary).
Window per trace: launches first..last of the marker kernel (once per model step).
Prints per step: wall, GPU kernel time, CUDA API time by API (sync calls), CPU/GPU UM faults, memcpy bytes,
and the kernels whose per-step time differs most between A and B (incl. kernels present in only one trace)."""
import sqlite3, sys, argparse
from collections import Counter
ap = argparse.ArgumentParser(); ap.add_argument('a'); ap.add_argument('b')
ap.add_argument('--marker', default='module_diagnostics_driver_update_phys_fields')
ap.add_argument('--first', type=int, default=5); ap.add_argument('--last', type=int, default=-3)
ap.add_argument('--top', type=int, default=25)
o = ap.parse_args()

def load(db):
    c = sqlite3.connect(db); S = dict(c.execute('select id, value from StringIds'))
    kern = c.execute('select start, end, shortName from CUPTI_ACTIVITY_KIND_KERNEL order by start').fetchall()
    mk = [k[0] for k in kern if S[k[2]].startswith(o.marker)]
    lo, hi = mk[o.first], mk[o.last]; n = (len(mk) + o.last if o.last < 0 else o.last) - o.first
    r = {'n': n, 'wall': (hi - lo) / 1e6 / n, 'k': Counter(), 'kn': Counter(), 'api': Counter(), 'apin': Counter(),
         'mc': Counter()}
    for s, e, nm in kern:
        if lo <= s < hi: r['k'][S[nm]] += (e - s) / 1e6 / n; r['kn'][S[nm]] += 1 / n
    for s, e, nm in c.execute('select start, end, nameId from CUPTI_ACTIVITY_KIND_RUNTIME'):
        if lo <= s < hi: r['api'][S[nm]] += (e - s) / 1e6 / n; r['apin'][S[nm]] += 1 / n
    r['cpuf'] = c.execute('select count(*) from CUDA_UM_CPU_PAGE_FAULT_EVENTS where start>=? and start<?', (lo, hi)).fetchone()[0] / n
    r['gpuf'] = (c.execute('select sum(numberOfPageFaults) from CUDA_UM_GPU_PAGE_FAULT_EVENTS where start>=? and start<?', (lo, hi)).fetchone()[0] or 0) / n
    for s, b, kind in c.execute('select start, bytes, copyKind from CUPTI_ACTIVITY_KIND_MEMCPY'):
        if lo <= s < hi: r['mc'][kind] += b / 1e6 / n
    return r

A, B = load(o.a), load(o.b)
print(f'A {o.a}: {A["n"]} steps\nB {o.b}: {B["n"]} steps')
print(f'{"per step":32s} {"A":>10s} {"B":>10s} {"B-A":>10s}')
row = lambda name, a, b: print(f'{name:32s} {a:10.3f} {b:10.3f} {b - a:10.3f}')
row('wall ms', A['wall'], B['wall'])
row('GPU kernel ms', sum(A['k'].values()), sum(B['k'].values()))
row('kernel launches', sum(A['kn'].values()), sum(B['kn'].values()))
row('CPU UM faults', A['cpuf'], B['cpuf'])
row('GPU UM faults', A['gpuf'], B['gpuf'])
for kind in sorted(set(A['mc']) | set(B['mc'])): row(f'memcpy MB kind {kind}', A['mc'][kind], B['mc'][kind])
print('\nCUDA API (ms/step, calls/step), largest |B-A| time:')
for nm in sorted(set(A['api']) | set(B['api']), key=lambda x: -abs(B['api'][x] - A['api'][x]))[:12]:
    print(f'  {A["api"][nm]:9.3f} {B["api"][nm]:9.3f} {B["api"][nm]-A["api"][nm]:9.3f}   {A["apin"][nm]:8.1f} {B["apin"][nm]:8.1f}  {nm}')
print(f'\nkernels, largest |B-A| ms/step (A ms, B ms, B-A, A n/step, B n/step):')
for nm in sorted(set(A['k']) | set(B['k']), key=lambda x: -abs(B['k'][x] - A['k'][x]))[:o.top]:
    print(f'  {A["k"][nm]:8.3f} {B["k"][nm]:8.3f} {B["k"][nm]-A["k"][nm]:8.3f}  {A["kn"][nm]:6.1f} {B["kn"][nm]:6.1f}  {nm}')
