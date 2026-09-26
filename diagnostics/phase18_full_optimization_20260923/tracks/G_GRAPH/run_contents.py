#!/usr/bin/env python3
"""List the kernel-name signatures of host-free launch runs (same run definition as capture_runs.py),
aggregated over ordinary steps: signature -> occurrences/step, launches, GPU idle inside run window."""
import sqlite3, sys, statistics as st, collections, bisect
c = sqlite3.connect(sys.argv[1]); S = dict(c.execute('select id, value from StringIds'))
steps = c.execute("select start,end,globalTid from NVTX_EVENTS where text='solve_em_step' and end is not null order by start").fetchall()
med = st.median(e - s for s, e, _ in steps); ordin = [(s, e) for s, e, _ in steps if e - s <= 2 * med][3:]; tid = steps[0][2]
rt = c.execute('select start,end,nameId,correlationId from CUPTI_ACTIVITY_KIND_RUNTIME where globalTid=? order by start', (tid,)).fetchall()
kern = {k: (s, e, S.get(n, '?')) for s, e, k, n in c.execute('select start,end,correlationId,shortName from CUPTI_ACTIVITY_KIND_KERNEL')}
mpi = []
for t in ('MPI_P2P_EVENTS', 'MPI_START_WAIT_EVENTS', 'MPI_COLLECTIVES_EVENTS', 'MPI_OTHER_EVENTS'):
    try: mpi += c.execute(f'select start,end from {t} where globalTid=?', (tid,)).fetchall()
    except sqlite3.OperationalError: pass
mpi.sort(); ms = [m[0] for m in mpi]
LAUNCH = ('cuLaunchKernel', 'cuMemsetD32Async', 'cuMemsetD8Async', 'cuMemcpyHtoDAsync_v2', 'cuMemcpyDtoDAsync_v2')
BENIGN = ('cuStreamWaitEvent', 'cuEventRecord', 'cuCtxGetCurrent', 'cuCtxSetCurrent', 'cuPointerGetAttribute', 'cuPointerGetAttributes')
agg = collections.defaultdict(lambda: [0, 0, 0.0])
def close(cur):
    ks = [kern[k] for _, _, k in cur if k in kern]
    if len(cur) >= 2 and ks:
        names = [k[2] for k in sorted(ks)]
        sig = names[0] + (f' .. {names[-1]}' if len(names) > 1 else '') + f' [{len(names)}k]'
        iv = sorted((k[0], k[1]) for k in ks); busy = 0; cs = ce = None
        for s, e in iv:
            if cs is None or s > ce:
                if cs is not None: busy += ce - cs
                cs, ce = s, e
            else: ce = max(ce, e)
        busy += ce - cs
        a = agg[sig]; a[0] += 1; a[1] += len(cur); a[2] += max(0, iv[-1][1] - iv[0][0] - busy) if False else max(0, max(k[1] for k in ks) - min(k[0] for k in ks) - busy)
    cur.clear()
for s0, e0 in ordin:
    cur = []
    for s, e, nid, corr in rt:
        if s < s0: continue
        if s > e0: break
        if cur:
            i = bisect.bisect_left(ms, cur[-1][1])
            if i < len(mpi) and mpi[i][0] < s: close(cur)
        nm = S.get(nid, '?')
        if nm in LAUNCH: cur.append((s, e, corr))
        elif nm not in BENIGN: close(cur)
    close(cur)
n = len(ordin)
print(f"{'idle ms/st':>10s} {'runs/st':>8s} {'launch/run':>10s}  signature (first .. last kernel)")
for sig, a in sorted(agg.items(), key=lambda kv: -kv[1][2])[:30]:
    print(f'{a[2]/n/1e6:10.3f} {a[0]/n:8.1f} {a[1]/a[0]:10.1f}  {sig}')
