#!/usr/bin/env python3
"""Host gaps adjacent to UVM DtoH migrations (memcpy kind 12), per step type, same gap rule as
paper/figures/compute/fig17_attrib_nsys.py: busy = union of kernels, memcpys, memsets; a gap is the space between
two busy components, clipped to the step, kept if > 20 us; 'prev' = op ending the earlier component, 'next' = op
starting the later one; MPI flag = > 50 % of the gap inside the union of MPI calls. Step types as uvm_cpuf.py
(radiation / long (>= 2x median non-radiation wall) / ordinary; first and last intervals dropped). The 'cycle'
row averages over all radiation + ordinary steps (the fig17 radcycles window is such a mix).
usage: gaps_by_type.py LABEL PASS_DIR [ranks...]"""
import bisect, collections, os, sqlite3, statistics, sys
RAD = ('rrtmg_', 'mcica_', 'module_ra_'); MARK = 'module_small_step_em_small_step_prep_144_gpu'
label, pdir = sys.argv[1], sys.argv[2]
ranks = [int(x) for x in sys.argv[3:]] or list(range(8))
def union(iv):
    out = []
    for s, e in sorted(iv):
        if out and s <= out[-1][1]: out[-1][1] = max(out[-1][1], e)
        else: out.append([s, e])
    return out
acc = collections.defaultdict(lambda: collections.defaultdict(float))  # type -> metric -> sum over ranks of per-step means
for r in ranks:
    c = sqlite3.connect(f'file:{pdir}/traces/rank{r}.sqlite?immutable=1', uri=True)
    S = dict(c.execute('select id, value from StringIds'))
    ops = [(s, e, S[n]) for s, e, n in c.execute('select start, end, shortName from CUPTI_ACTIVITY_KIND_KERNEL')]
    M = sorted(s for s, e, n in ops if n == MARK); nint = len(M) - 1
    rad = {bisect.bisect_right(M, s) - 1 for s, e, n in ops if n.startswith(RAD)}
    ops += [(s, e, f'memcpy{k}') for s, e, k in c.execute('select start, end, copyKind from CUPTI_ACTIVITY_KIND_MEMCPY')]
    ops += [(s, e, 'memset') for s, e in c.execute('select start, end from CUPTI_ACTIVITY_KIND_MEMSET')]
    ops.sort()
    wall = [M[i + 1] - M[i] for i in range(nint)]
    med = statistics.median([wall[i] for i in range(1, nint - 1) if i not in rad])
    st = {i: ('radiation' if i in rad else 'long' if wall[i] >= 2 * med else 'ordinary') for i in range(1, nint - 1)}
    tables = {t for (t,) in c.execute("select name from sqlite_master where type='table'")}
    mpi = []
    for t in ('MPI_P2P_EVENTS', 'MPI_START_WAIT_EVENTS', 'MPI_COLLECTIVES_EVENTS', 'MPI_OTHER_EVENTS'):
        if t in tables: mpi += list(c.execute(f'select start, end from {t}'))
    MU = union(mpi); MUs = [u[0] for u in MU]
    def mpi_ov(s, e):
        j = max(0, bisect.bisect_right(MUs, s) - 1); t = 0
        while j < len(MU) and MU[j][0] < e:
            t += max(0, min(e, MU[j][1]) - max(s, MU[j][0])); j += 1
        return t
    # busy components: (start, end, first-op name, last-ending op name)
    comps = []
    for s, e, n in ops:
        if comps and s <= comps[-1][1]:
            if e >= comps[-1][1]: comps[-1][1] = e; comps[-1][3] = n
        else:
            comps.append([s, e, n, n])
    n_by = collections.Counter(st.values())
    sums = collections.defaultdict(float)
    for a, b in zip(comps, comps[1:]):
        gs, ge = a[1], b[0]
        i0 = bisect.bisect_right(M, gs) - 1; i1 = bisect.bisect_right(M, ge - 1) - 1
        for i in range(max(i0, 0), i1 + 1):
            if i not in st: continue
            s, e = max(gs, M[i]), min(ge, M[i + 1])
            if e - s <= 20000: continue
            prev = a[3] if s == gs else 'step_edge'; nxt = b[2] if e == ge else 'step_edge'
            flag = 'mpi' if mpi_ov(s, e) > 0.5 * (e - s) else 'nompi'
            t = st[i]
            sums[(t, 'all_gaps_ms')] += (e - s) / 1e6
            if prev == 'memcpy12' and nxt == 'memcpy12':
                sums[(t, f'm12_m12_{flag}_n')] += 1; sums[(t, f'm12_m12_{flag}_ms')] += (e - s) / 1e6
            if (prev == 'memcpy12' or nxt == 'memcpy12') and flag == 'nompi':
                sums[(t, 'adj_m12_nompi_n')] += 1; sums[(t, 'adj_m12_nompi_ms')] += (e - s) / 1e6
    for (t, m), v in sums.items():
        acc[t][m] += v / n_by[t] / len(ranks)
        acc['cycle'][m] += v / (n_by['ordinary'] + n_by['radiation']) / len(ranks) if t != 'long' else 0
    for t in n_by: acc[t]['steps'] = n_by[t]
    acc['cycle']['steps'] = n_by['ordinary'] + n_by['radiation']
cols = ['steps', 'm12_m12_nompi_n', 'm12_m12_nompi_ms', 'm12_m12_mpi_n', 'm12_m12_mpi_ms', 'adj_m12_nompi_n',
        'adj_m12_nompi_ms', 'all_gaps_ms']
print('label,type,' + ','.join(cols))
for t in ('ordinary', 'radiation', 'long', 'cycle'):
    if t in acc: print(f'{label},{t},' + ','.join(f'{acc[t].get(k, 0):.3f}' for k in cols))
