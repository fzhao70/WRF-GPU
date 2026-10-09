#!/usr/bin/env python3
"""P0_profile: CPU samples (nsys --sample, dwarf backtraces) of the main thread inside the LSM branch window.
usage: gap_samples.py RANK.sqlite FIRST_KERNEL LAST_KERNEL_PREFIX [--skip 5]
Window per step: end of the launch call of the kernel before FIRST_KERNEL -> launch of the kernel after the last branch kernel.
Prints sample counts by leaf function and by first WRF frame (leaf..root), and the main-thread sample period."""
import sqlite3, sys, bisect
from collections import Counter, defaultdict
db, kf, kl = sys.argv[1:4]; skip = int(sys.argv[sys.argv.index('--skip')+1]) if '--skip' in sys.argv else 5
c = sqlite3.connect(db); S = dict(c.execute('select id, value from StringIds'))
L = c.execute('select r.start, r.end, k.shortName, r.globalTid from CUPTI_ACTIVITY_KIND_KERNEL k join CUPTI_ACTIVITY_KIND_RUNTIME r on k.correlationId=r.correlationId order by r.start').fetchall()
idx = [i for i, l in enumerate(L) if S[l[2]] == kf]; tid = L[idx[0]][3]
wins = []
for i in idx[skip:]:
    j = i
    while j < len(L) and not S[L[j][2]].startswith(kl): j += 1
    wins.append((L[i-1][1], L[i][0], L[j+1][0] if j+1 < len(L) else L[j][1]))
ev = c.execute('select id, start from COMPOSITE_EVENTS where globalTid=? order by start', (tid,)).fetchall()
st = [e[1] for e in ev]
cc = defaultdict(list)
for cid, sym, mod, depth in c.execute('select id, symbol, module, stackDepth from SAMPLING_CALLCHAINS order by id, stackDepth'):
    cc[cid].append(S.get(sym, '?'))
pre_leaf = Counter(); pre_wrf = Counter(); post_wrf = Counter(); n_pre = n_post = 0
wrf_like = lambda f: f.startswith(('module_', 'solve_em', 'noahmp', 'first_rk', 'seaice', 'lsm', 'sflx', 'noah'))
for t0, tk, t1 in wins:
    for part, a, b in (('pre', t0, tk), ('post', tk, t1)):
        for e in ev[bisect.bisect_left(st, a):bisect.bisect_left(st, b)]:
            fr = cc.get(e[0], ['?'])
            first = next((f for f in fr if wrf_like(f)), '(no WRF frame)')
            chain = ' <- '.join(fr[:3])
            if part == 'pre': n_pre += 1; pre_leaf[chain] += 1; pre_wrf[first] += 1
            else: n_post += 1; post_wrf[first + ' | ' + fr[0]] += 1
gap = sum(tk - t0 for t0, tk, t1 in wins) / 1e6
print(f'{db}: {len(wins)} steps; main-thread samples in pre-kernel gaps {n_pre} over {gap:.2f} ms; in kernel+post {n_post}')
print('pre-kernel gap, by first WRF frame:'); [print(f'  {v:5d}  {k}') for k, v in pre_wrf.most_common(15)]
print('pre-kernel gap, leaf chains:'); [print(f'  {v:5d}  {k}') for k, v in pre_leaf.most_common(15)]
print('kernel+post, by first WRF frame | leaf:'); [print(f'  {v:5d}  {k}') for k, v in post_wrf.most_common(15)]
