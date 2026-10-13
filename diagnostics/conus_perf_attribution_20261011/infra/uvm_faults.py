#!/usr/bin/env python3
"""UVM page faults per ordinary step from the fault-traced runs (job 7795316; nsys --cuda-um-gpu/cpu-page-faults).
GPU fault groups are attributed to the kernel running at the fault start (same rank, same clock). CPU faults are
grouped by resolved source file/line (nsys columns) or raw originalFaultPc. Steps = intervals between launches of
module_small_step_em_small_step_prep_144_gpu; the first 4 steps, the last step, and any step with an rrtmg_/mcica_/
module_ra_ kernel are excluded.   usage: uvm_faults.py DB [DB ...]"""
import sqlite3, sys, bisect, collections
MARK = 'module_small_step_em_small_step_prep_144_gpu'
for db in sys.argv[1:]:
    c = sqlite3.connect(f'file:{db}?immutable=1', uri=True)
    S = dict(c.execute('select id, value from StringIds'))
    K = sorted((s, e, S[n]) for s, e, n in c.execute('select start, end, shortName from CUPTI_ACTIVITY_KIND_KERNEL'))
    ks = [k[0] for k in K]
    m = [k[0] for k in K if k[2] == MARK]
    steps = [(m[i], m[i + 1]) for i in range(4, len(m) - 1)]
    rad = set()
    for i, (a, b) in enumerate(steps):
        j = bisect.bisect_left(ks, a)
        while j < len(K) and K[j][0] < b:
            if K[j][2].startswith(('rrtmg_', 'mcica_', 'module_ra_')):
                rad.add(i); break
            j += 1
    use = [st for i, st in enumerate(steps) if i not in rad]
    starts = [a for a, _ in use]
    def step_of(t):
        i = bisect.bisect_right(starts, t) - 1
        return i if i >= 0 and t < use[i][1] else None
    gk = collections.defaultdict(lambda: [0, 0, 0])  # kernel -> events, faults, ns
    for s, e, n in c.execute('select start, end, numberOfPageFaults from CUDA_UM_GPU_PAGE_FAULT_EVENTS'):
        if step_of(s) is None: continue
        j = bisect.bisect_right(ks, s) - 1
        name = K[j][2] if j >= 0 and K[j][0] <= s <= K[j][1] else '(no kernel running)'
        g = gk[name]; g[0] += 1; g[1] += n; g[2] += e - s
    ck = collections.Counter()
    for s, pc, sf, sl in c.execute('select start, originalFaultPc, sourceFile, sourceLine from CUDA_UM_CPU_PAGE_FAULT_EVENTS'):
        if step_of(s) is None: continue
        key = f'{S.get(sf, "?")}:{sl}' if sf else f'pc=0x{(pc or 0):x}'
        ck[key] += 1
    ns = len(use)
    print(f'== {db.split("runs/")[-1]}  ordinary steps used {ns} (radiation excluded {len(rad)})')
    tot = [sum(v[i] for v in gk.values()) for i in range(3)]
    print(f'   GPU fault groups/step {tot[0]/ns:.1f}  faults/step {tot[1]/ns:.0f}  fault-group time/step {tot[2]/ns/1e6:.2f} ms')
    for k, v in sorted(gk.items(), key=lambda kv: -kv[1][1])[:8]:
        print(f'     {v[1]/ns:9.0f} faults/step {v[2]/ns/1e6:7.2f} ms/step  {k}')
    print(f'   CPU faults/step {sum(ck.values())/ns:.1f}')
    for k, v in ck.most_common(8):
        print(f'     {v/ns:9.1f} /step  {k}')
