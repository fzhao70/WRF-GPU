#!/usr/bin/env python3
"""Phase 20 W1b: per-array cost census (routine x allocation size) from an nsys run with
--cuda-memory-usage=true (table CUDA_GPU_MEMORY_USAGE_EVENTS: address + bytes of every allocation).

usage: analyze_w1b.py <run dir containing rank0.sqlite>
Steady steps only (after the 4th YSU kernel launch), per step, rank 0.
Each cuMemAllocManaged is paired with its memory-usage event (correlationId) for address and bytes; the
next release event at that address is paired with its (inner) cuMemFree, whose enclosing outer cuMemFree's call
stack names the routine (same owner rule as analyze_alloc.py). Output: one row per (routine, bytes).
"""
import bisect, collections, re, sqlite3, sys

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
        return None
    wrf = [s for _, s, m in frames if 'wrf.exe' in m]
    user = [s for s in wrf if not RUNTIME.match(s)]
    return user[0] if user else ('runtime:' + wrf[0] if wrf else 'nonwrf:' + frames[0][1])

cols = [r[1] for r in c.execute('pragma table_info(CUDA_GPU_MEMORY_USAGE_EVENTS)')]
print('memory-usage columns:', cols)
ops = dict(c.execute('select id,name from ENUM_CUDA_DEV_MEM_EVENT_OPER'))
kinds = dict(c.execute('select id,name from ENUM_CUDA_MEM_KIND'))
print('operation enum:', ops, ' kind enum:', kinds)

# runtime API rows by correlationId.  Every cuMemFree appears twice, nested (the outer call carries the call stack,
# the inner one, ~0.1 us later on the same thread, carries the release event): give each inner free the stack of
# the outer free that encloses it.
api = {}
last_stack = {}
for a, b, nm, cid, corr, tid in c.execute(
        "select start,end,nameId,callchainId,correlationId,globalTid from CUPTI_ACTIVITY_KIND_RUNTIME "
        "where nameId in (?,?) order by start", (inv['cuMemAllocManaged'], inv['cuMemFree_v2'])):
    name = S[nm].replace('_v2', '')
    if name == 'cuMemFree' and cid:
        last_stack[tid] = (a, b, cid)
    elif name == 'cuMemFree' and tid in last_stack and last_stack[tid][0] <= a <= last_stack[tid][1]:
        cid = last_stack[tid][2]
    api[corr] = (name, a, b, cid)

ev = list(c.execute('select start,address,bytes,memKind,memoryOperationType,correlationId '
                    'from CUDA_GPU_MEMORY_USAGE_EVENTS order by start'))
rel_by_addr = collections.defaultdict(list)
for t, addr, nb, k, op, corr in ev:
    if ops.get(op, '').upper().endswith('RELEASE') or 'DEALLOC' in ops.get(op, '').upper() or 'FREE' in ops.get(op, '').upper():
        rel_by_addr[addr].append((t, corr))
for v in rel_by_addr.values():
    v.sort()

cnt = collections.Counter(); free_ms = collections.Counter(); alloc_ms = collections.Counter()
unmatched = 0; kinds_seen = collections.Counter()
for t, addr, nb, k, op, corr in ev:
    if corr not in api or api[corr][0] != 'cuMemAllocManaged' or t < t_steady:
        continue
    kinds_seen[kinds.get(k, k)] += 1
    rs = rel_by_addr.get(addr, [])
    i = bisect.bisect_right(rs, (t, float('inf')))
    who = None
    if i < len(rs) and rs[i][1] in api:
        _, fa, fb, fcid = api[rs[i][1]]
        who = owner(fcid); free_ms[(who, nb)] += (fb - fa) / 1e6
    if who is None:
        who = '(unmatched)'; unmatched += 1
    key = (who, nb)
    cnt[key] += 1; alloc_ms[key] += (api[corr][2] - api[corr][1]) / 1e6

print(f'run {run}; steady steps {n_steps}; allocations {sum(cnt.values())} = {sum(cnt.values()) / n_steps:.1f}/step; '
      f'unmatched {unmatched}; memKind {dict(kinds_seen)}')
print(f'{"allocs/step":>11} {"MB":>9} {"MB/step":>9} {"alloc ms/st":>11} {"free ms/st":>10}  routine')
tot = collections.Counter()
for key, v in sorted(cnt.items(), key=lambda kv: -kv[1] * kv[0][1]):
    who, nb = key
    print(f'{v / n_steps:11.1f} {nb / 1e6:9.2f} {v * nb / 1e6 / n_steps:9.1f} {alloc_ms[key] / n_steps:11.2f} '
          f'{free_ms[key] / n_steps:10.2f}  {who}')
    tot[who] += v * nb / 1e6 / n_steps
print('\nMB allocated per step by routine:')
for who, mb in tot.most_common():
    print(f'{mb:10.1f}  {who}')
