#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""samples_by_func.py A.sqlite B.sqlite [--marker PREFIX] [--first 5] [--last -3]
CPU samples (nsys --sample=cpu, dwarf backtraces) of the thread that launches the marker kernel, inside the marker
window, attributed to (first WRF frame, line-less) = first frame whose symbol looks like WRF Fortran (ends with '_').
Prints samples/step for A and B and B-A, largest differences first, plus the sampling period estimate."""
import sqlite3, argparse
from collections import Counter, defaultdict
ap = argparse.ArgumentParser(); ap.add_argument('a'); ap.add_argument('b')
ap.add_argument('--marker', default='module_diagnostics_driver_update_phys_fields')
ap.add_argument('--first', type=int, default=5); ap.add_argument('--last', type=int, default=-3)
ap.add_argument('--top', type=int, default=25)
o = ap.parse_args()

def load(db):
    c = sqlite3.connect(db); S = dict(c.execute('select id, value from StringIds'))
    L = c.execute('select k.start, r.globalTid, k.shortName from CUPTI_ACTIVITY_KIND_KERNEL k join CUPTI_ACTIVITY_KIND_RUNTIME r '
                  'on k.correlationId=r.correlationId order by k.start').fetchall()
    mk = [l for l in L if S[l[2]].startswith(o.marker)]
    lo, hi, tid = mk[o.first][0], mk[o.last][0], mk[0][1]
    n = (len(mk) + o.last if o.last < 0 else o.last) - o.first
    ev = c.execute('select id from COMPOSITE_EVENTS where globalTid=? and start>=? and start<?', (tid, lo, hi)).fetchall()
    cc = defaultdict(list)
    for cid, sym, depth in c.execute('select id, symbol, stackDepth from SAMPLING_CALLCHAINS order by id, stackDepth'):
        cc[cid].append(S.get(sym, '?'))
    cnt = Counter()
    for (cid,) in ev:
        fr = cc.get(cid, ['?'])
        first = next((f for f in fr if f.endswith('_') and not f.startswith('_')), '(no WRF frame) ' + fr[0])
        cnt[first] += 1
    return n, len(ev), (hi - lo) / 1e6, cnt

na, ea, wa, A = load(o.a); nb, eb, wb, B = load(o.b)
print(f'A: {na} steps, {ea} samples over {wa:.0f} ms ({wa/max(ea,1):.3f} ms/sample)')
print(f'B: {nb} steps, {eb} samples over {wb:.0f} ms ({wb/max(eb,1):.3f} ms/sample)')
print(f'{"A/step":>8s} {"B/step":>8s} {"B-A":>8s}  first WRF frame (samples per step)')
for f in sorted(set(A) | set(B), key=lambda x: -abs(B[x]/nb - A[x]/na))[:o.top]:
    print(f'{A[f]/na:8.2f} {B[f]/nb:8.2f} {B[f]/nb - A[f]/na:8.2f}  {f}')
