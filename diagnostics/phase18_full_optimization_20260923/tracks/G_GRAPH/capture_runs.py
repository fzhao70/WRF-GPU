#!/usr/bin/env python3
"""N3 feasibility: find host-free runs of async kernel launches in an nsys sqlite (one rank).

A run is a maximal sequence of cuLaunchKernel / async memset / async memcpy calls on the step's host
thread, not interrupted by a blocking CUDA call (stream/context/event synchronize, synchronous memcpy,
alloc/free, prefetch) or any MPI call.  Only ordinary steps (wall <= 2x median).  For each run:
launches, host span (first launch start -> last launch end), GPU kernel union of its kernels, and the
GPU idle inside the run's GPU window.  A graph can at best remove the idle that launch rate causes.
Also reports runs by enclosing NVTX section.
usage: capture_runs.py rank0.sqlite
"""
import sqlite3, sys, statistics as st, collections, bisect
c = sqlite3.connect(sys.argv[1])
S = dict(c.execute('select id, value from StringIds'))
steps = c.execute("select start, end, globalTid from NVTX_EVENTS where text='solve_em_step' and end is not null order by start").fetchall()
med = st.median(e - s for s, e, _ in steps)
ordin = [(s, e) for s, e, _ in steps if e - s <= 2 * med][3:]
tid = steps[0][2]
secs = c.execute("select start, end, text from NVTX_EVENTS where text like '%_tim' and end is not null and globalTid=? order by start", (tid,)).fetchall()
rt = c.execute('select start, end, nameId, correlationId from CUPTI_ACTIVITY_KIND_RUNTIME where globalTid=? order by start', (tid,)).fetchall()
kern = {k: (s, e) for s, e, k in c.execute('select start, end, correlationId from CUPTI_ACTIVITY_KIND_KERNEL')}
mpi = []
for t in ('MPI_P2P_EVENTS', 'MPI_START_WAIT_EVENTS', 'MPI_COLLECTIVES_EVENTS', 'MPI_OTHER_EVENTS'):
    try: mpi += c.execute(f'select start, end from {t} where globalTid=?', (tid,)).fetchall()
    except sqlite3.OperationalError: pass
mpi.sort(); mpi_starts = [m[0] for m in mpi]
LAUNCH = ('cuLaunchKernel', 'cuMemsetD32Async', 'cuMemsetD8Async', 'cuMemcpyHtoDAsync_v2', 'cuMemcpyDtoDAsync_v2')
BENIGN = ('cuStreamWaitEvent', 'cuEventRecord', 'cuCtxGetCurrent', 'cuCtxSetCurrent', 'cuPointerGetAttribute', 'cuPointerGetAttributes')
def innermost(t):
    best = None
    for s, e, n in secs:
        if s > t: break
        if s <= t <= e and (best is None or s >= best[0]): best = (s, n)
    return best[1] if best else '(no section)'
def union(iv):
    iv = sorted(iv); tot = 0; cs = ce = None
    for s, e in iv:
        if cs is None or s > ce:
            if cs is not None: tot += ce - cs
            cs, ce = s, e
        else: ce = max(ce, e)
    return tot + (ce - cs if cs is not None else 0)
runs = []
for s0, e0 in ordin:
    cur = []
    def close():
        if len(cur) >= 2:
            ks = [kern[k] for _, _, k in cur if k in kern]
            if ks:
                g0 = min(k[0] for k in ks); g1 = max(k[1] for k in ks)
                runs.append(dict(n=len(cur), host=cur[-1][1] - cur[0][0], busy=union(ks), win=g1 - g0,
                                 sec=innermost(cur[0][0])))
        cur.clear()
    for s, e, nid, corr in rt:
        if s < s0: continue
        if s > e0: break
        i = bisect.bisect_left(mpi_starts, cur[-1][1]) if cur else None
        if cur and i < len(mpi) and mpi[i][0] < s: close()
        name = S.get(nid, '?')
        if name in LAUNCH: cur.append((s, e, corr))
        elif name in BENIGN: pass
        else: close()
    close()
n = len(ordin)
print(f'rank file {sys.argv[1]}: {n} ordinary steps, median step {med/1e6:.1f} ms (traced)')
tot_l = sum(r['n'] for r in runs); idle = sum(max(0, r['win'] - r['busy']) for r in runs)
print(f'runs of >=2 host-free launches: {len(runs)/n:.1f}/step, {tot_l/n:.0f} launches/step in them, '
      f'GPU idle inside run windows {idle/n/1e6:.2f} ms/step, busy {sum(r["busy"] for r in runs)/n/1e6:.2f} ms/step')
h = collections.Counter(); 
for r in runs: h[min(r['n'], 64) // 8 * 8] += 1
print('run length histogram (launches, bucket of 8):', dict(sorted((k, round(v / n, 1)) for k, v in h.items())))
by = collections.defaultdict(lambda: [0, 0, 0, 0])
for r in runs:
    b = by[r['sec']]; b[0] += 1; b[1] += r['n']; b[2] += max(0, r['win'] - r['busy']); b[3] += r['busy']
print(f"\n{'section (first launch)':26s} {'runs/st':>8s} {'launch/st':>9s} {'idle ms/st':>10s} {'busy ms/st':>10s} {'longest':>7s}")
lng = collections.defaultdict(int)
for r in runs: lng[r['sec']] = max(lng[r['sec']], r['n'])
for k, b in sorted(by.items(), key=lambda kv: -kv[1][2])[:20]:
    print(f'{k:26s} {b[0]/n:8.1f} {b[1]/n:9.0f} {b[2]/n/1e6:10.2f} {b[3]/n/1e6:10.2f} {lng[k]:7d}')
