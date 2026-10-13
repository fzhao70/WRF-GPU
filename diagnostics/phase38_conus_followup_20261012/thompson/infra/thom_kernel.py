"""Thompson kernel time per call from nsys sqlite traces (one per rank).
A call = consecutive mp_gt_driver kernel launches (main kernel and, in T3+, the key kernel) separated by < 5 ms.
ksum = sum of the call's kernel durations; span = first start to last end (includes the host sort gap of T3+).
Call 1 (first touch of the managed workspace) is excluded from the steady statistics.
Prints per rank and: mean over ranks, and mean over calls of the max over ranks (critical path)."""
import sqlite3, sys, glob, os, statistics as st
d = sys.argv[1]
K, S = {}, {}
for f in sorted(glob.glob(os.path.join(d, 'rank*.sqlite'))):
    r = int(os.path.basename(f)[4:-7])
    c = sqlite3.connect(f'file:{f}?mode=ro', uri=True)
    sid = [x[0] for x in c.execute("select id from StringIds where value like 'module_mp_thompson_mp_gt_driver%'")]
    rows = c.execute(f"select start,end,gridX,blockX,registersPerThread from CUPTI_ACTIVITY_KIND_KERNEL where shortName in ({','.join(map(str, sid))}) order by start").fetchall()
    calls, cur = [], []
    for row in rows:
        if cur and row[0] - cur[-1][1] > 5e6:
            calls.append(cur); cur = []
        cur.append(row)
    if cur: calls.append(cur)
    ks = [sum(x[1] - x[0] for x in cl) / 1e6 for cl in calls]
    sp = [(cl[-1][1] - cl[0][0]) / 1e6 for cl in calls]
    K[r], S[r] = ks[1:], sp[1:]
    main = [x for x in rows if x[4] > 32]
    print('rank %d calls %d launches/call %.2f grid %s block %d regs %d first %.1f ms | steady ksum mean %.3f median %.3f span mean %.3f' % (
        r, len(calls), len(rows) / max(1, len(calls)), sorted({x[2] for x in main}), main[0][3], main[0][4], ks[0],
        st.mean(ks[1:]), st.median(ks[1:]), st.mean(sp[1:])))
n = min(len(v) for v in K.values())
print('ALL steady calls %d  ksum mean_over_ranks %.3f  max_rank %.3f | span mean_over_ranks %.3f  max_rank %.3f ms/call' % (
    n, st.mean(st.mean(v[:n]) for v in K.values()), st.mean(max(v[i] for v in K.values()) for i in range(n)),
    st.mean(st.mean(v[:n]) for v in S.values()), st.mean(max(v[i] for v in S.values()) for i in range(n))))
