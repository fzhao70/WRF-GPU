#!/usr/bin/env python3
"""Fault-address spans per fault key in ONE radiation interval of one rank (same process => addresses comparable).
Key = wrf.exe routine:line (addr2line) or lib:function [after prev launch / before next launch]. For each key: faults,
distinct 64 KiB blocks, address span; then which keys touch the same 64 KiB blocks (shared arrays).
usage: addr_groups.py DB EXE [interval_number_among_radiation_intervals=0]"""
import bisect, collections, os, sqlite3, subprocess, sys
RAD = ('rrtmg_', 'mcica_', 'module_ra_'); MARK = 'module_small_step_em_small_step_prep_144_gpu'
db, exe = sys.argv[1], sys.argv[2]; which = int(sys.argv[3]) if len(sys.argv) > 3 else 0
c = sqlite3.connect(f'file:{db}?immutable=1', uri=True)
S = dict(c.execute('select id, value from StringIds'))
K = sorted(c.execute('select start, end, shortName, correlationId from CUPTI_ACTIVITY_KIND_KERNEL'))
kname = {k[3]: S[k[2]] for k in K}
M = [k[0] for k in K if S[k[2]] == MARK]
rad = sorted({bisect.bisect_right(M, k[0]) - 1 for k in K if S[k[2]].startswith(RAD)} - {-1, len(M) - 1})
i = rad[which]; a, b = M[i], M[i + 1]
L = sorted((s, kname[cid]) for s, cid in c.execute('select start, correlationId from CUPTI_ACTIVITY_KIND_RUNTIME') if cid in kname)
Ls = [x[0] for x in L]
F = list(c.execute('select start, address, originalFaultPc, module, CpuInstruction from CUDA_UM_CPU_PAGE_FAULT_EVENTS '
                   'where start >= ? and start < ? order by start', (a, b)))
pcs = sorted({pc for s, ad, pc, m, fn in F if os.path.basename(S[m]) == 'wrf.exe'})
res = {}
if pcs:
    out = subprocess.run(['addr2line', '-f', '-C', '-a', '-e', exe] + [hex(p) for p in pcs], capture_output=True,
                         text=True, check=True).stdout.splitlines()
    for k in range(0, len(out), 3):
        res[int(out[k], 16)] = out[k + 1] + ' ' + out[k + 2].split('WRFV4.8.0/')[-1]
groups = collections.defaultdict(list)
for s, ad, pc, m, fn in F:
    if os.path.basename(S[m]) == 'wrf.exe':
        key = res[pc]
    else:
        j = bisect.bisect_right(Ls, s)
        key = f'{os.path.basename(S[m])}:{S[fn]} [after {L[j-1][1]} / before {L[j][1]}]'
    groups[key].append(ad)
print(f'{db}: radiation interval {i} ({(b-a)/1e6:.1f} ms), faults {len(F)}')
blk = {k: {ad >> 16 for ad in v} for k, v in groups.items()}
names = sorted(groups, key=lambda k: -len(groups[k]))
for n, k in enumerate(names):
    v = groups[k]
    print(f'[{n:2d}] {len(v):5d} faults {len(blk[k]):5d} blocks span {(max(v)-min(v))/2**20:8.1f} MiB '
          f'[{min(v):#x}, {max(v):#x}]  {k}')
print('shared 64 KiB blocks between keys (>= 5):')
for x in range(len(names)):
    for y in range(x + 1, len(names)):
        sh = len(blk[names[x]] & blk[names[y]])
        if sh >= 5: print(f'  [{x:2d}] & [{y:2d}]: {sh}')
