#!/usr/bin/env python3
"""N15: CPU page faults per ordinary step by host source line, for one or more traced passes.

usage: fault_lines.py LABEL=RUNDIR [LABEL=RUNDIR ...]
RUNDIR holds wrf.exe and traces/rank{0..3}.sqlite.  Ordinary steps = complete solve_em_step NVTX
ranges, first 3 dropped, wall <= 2x median.  Each CUDA_UM_CPU_PAGE_FAULT_EVENTS row inside one is
resolved with addr2line -f on originalFaultPc against that pass's wrf.exe.  Prints per-pass totals,
the top lines, and (with 2+ passes) the lines whose per-step count grows most from the first pass."""
import sqlite3, sys, os, subprocess, collections, statistics as st, bisect
passes = [a.split('=', 1) for a in sys.argv[1:]]
res = {}
for label, d in passes:
    pcs = collections.Counter(); nsteps = 0; faults = 0
    for r in range(4):
        c = sqlite3.connect(os.path.join(d, 'traces', f'rank{r}.sqlite'))
        st_ = c.execute("select start,end from NVTX_EVENTS where end is not null and "
                        "coalesce(text,(select value from StringIds where id=textId))='solve_em_step' order by start").fetchall()
        if len(st_) < 6: sys.exit(f'{label} rank{r}: only {len(st_)} steps')
        w = st_[3:]; med = st.median(e - s for s, e in w); w = [(s, e) for s, e in w if e - s <= 2 * med]
        nsteps += len(w); starts = [s for s, _ in w]
        for t, pc in c.execute('select start, originalFaultPc from CUDA_UM_CPU_PAGE_FAULT_EVENTS'):
            i = bisect.bisect_right(starts, t) - 1
            if i >= 0 and t <= w[i][1]: pcs[pc] += 1; faults += 1
    uniq = sorted(pcs)
    out = subprocess.run(['addr2line', '-f', '-e', os.path.join(d, 'wrf.exe')] + [hex(p) for p in uniq],
                         capture_output=True, text=True, check=True).stdout.split('\n')
    lines = collections.Counter(); funcs = collections.Counter()
    for k, p in enumerate(uniq):
        fn = out[2 * k]; loc = out[2 * k + 1].split('/WRFV4.8.0/')[-1].split(' ')[0]
        lines[(fn, loc)] += pcs[p]; funcs[fn] += pcs[p]
    per = nsteps / 4
    res[label] = dict(per=per, faults=faults, lines=lines, funcs=funcs)
    print(f'== {label}: {per:.0f} ordinary steps/rank, CPU faults {faults/nsteps:.1f} per rank per step')
    for (fn, loc), v in lines.most_common(15):
        print(f'   {v/nsteps:9.1f}/rank/step  {fn:45s} {loc}')
if len(passes) > 1:
    b = passes[0][0]
    for label, _ in passes[1:]:
        print(f'\n== lines that grow from {b} to {label} (faults per rank per step) ==')
        nb = res[b]['per'] * 4; nc = res[label]['per'] * 4
        keys = set(res[b]['lines']) | set(res[label]['lines'])
        delta = sorted(((res[label]['lines'][k] / nc - res[b]['lines'][k] / nb), k) for k in keys)
        for dv, (fn, loc) in reversed(delta[-25:]):
            print(f'   {dv:+9.1f}  ({res[b]["lines"][(fn,loc)]/nb:7.1f} -> {res[label]["lines"][(fn,loc)]/nc:7.1f})  {fn:45s} {loc}')
        print(f'\n== functions, {b} -> {label} ==')
        fk = set(res[b]['funcs']) | set(res[label]['funcs'])
        for f in sorted(fk, key=lambda f: -abs(res[label]['funcs'][f] / nc - res[b]['funcs'][f] / nb))[:20]:
            print(f'   {res[b]["funcs"][f]/nb:9.1f} -> {res[label]["funcs"][f]/nc:9.1f}  {f}')
