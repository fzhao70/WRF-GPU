#!/usr/bin/env python3
"""Phase 20 W0: attribute per-call managed allocations (cuMemAllocManaged / cuMemFree) to WRF routines.

usage: analyze_alloc.py <run dir containing rank0.sqlite>
Steady steps only: calls after the 4th YSU kernel launch (one YSU launch per model step), per step.
Attribution: innermost frame in wrf.exe that is not an NVHPC runtime helper.
"""
import collections, re, sqlite3, sys

run = sys.argv[1]
c = sqlite3.connect(f'{run}/rank0.sqlite')
S = dict(c.execute('select id,value from StringIds'))
inv = {v: k for k, v in S.items()}

ysu = [a for (a,) in c.execute(
    "select start from CUPTI_ACTIVITY_KIND_KERNEL k join StringIds s on k.shortName=s.id "
    "where s.value like 'bl_ysu_bl_ysu_gpu_staged_2709%' order by start")]
t_steady = ysu[3]
n_steps = len(ysu) - 3

CH = collections.defaultdict(list)
for i, sym, mod, d in c.execute('select id,symbol,module,stackDepth from CUDA_CALLCHAINS'):
    CH[i].append((d, S.get(sym, '?'), S.get(mod, '?')))

RUNTIME = re.compile(r'(__pgi|__c_|__fort|pgf90|__nv|__hpf|f90_|__acc|acc_|_mp_|pghpf|__kmpc|__cuda)')

def owner(cid):
    frames = sorted(CH.get(cid, []))
    if not frames:
        return '(no call stack)'
    wrf = [s for _, s, m in frames if 'wrf.exe' in m]
    user = [s for s in wrf if not RUNTIME.match(s)]
    if user:
        return user[0]
    if wrf:
        return 'runtime:' + wrf[0]
    return 'nonwrf:' + frames[0][1]

names = [inv[n] for n in ('cuMemAllocManaged', 'cuMemFree_v2') if n in inv]
cnt = collections.Counter(); ms = collections.Counter()
for a, b, nm, cid in c.execute(
        f"select start,end,nameId,callchainId from CUPTI_ACTIVITY_KIND_RUNTIME where nameId in "
        f"({','.join('?' * len(names))}) and start >= ?", (*names, t_steady)):
    key = (S[nm].replace('_v2', ''), owner(cid))
    cnt[key] += 1; ms[key] += (b - a) / 1e6

print(f'run {run}')
print(f'steady steps analysed: {n_steps}')
tot = collections.Counter()
for (api, _), v in cnt.items():
    tot[api] += v
for api in sorted(tot):
    print(f'{api}: {tot[api]} calls = {tot[api] / n_steps:.1f} per step')
print(f'{"per step":>9} {"ms/step":>8}  api                owner')
for key, v in sorted(cnt.items(), key=lambda kv: -ms[kv[0]]):
    print(f'{v / n_steps:9.1f} {ms[key] / n_steps:8.2f}  {key[0]:18s} {key[1]}')
