# Predicted Noah-MP phase time per rank with column balancing, from measured inputs:
#   per-rank column kernel ms/step (NVCOMPILER_ACC_TIME, jobs 7705409 1 km 8 A100 / 7705410 5 km 4 A100, cdec3cf4),
#   land columns per rank (landsplit.py), bytes/column (gen_balance.py: in 952 B, out 820 B),
#   transport (OSU 7705418: 23.3 GB/s per pair between nodes, 4 pairs concurrent without contention; ~90 GB/s NVLink).
# Plan = the implemented count-based greedy (target = ceil(mean)) and, for comparison, a cost-weighted plan.
import math
IN_B, OUT_B = 952, 820
def model(name, n, t, inter, bw_inter, bw_intra, node_of, step):
    P = len(n); a = min(x for x, c in zip(t, n) if c > 0 and x > 0)       # launch/latency floor (fewest-column rank)
    w = [((t[r]-a)/n[r] if n[r] > 100 else None) for r in range(P)]       # us-scale cost per column of each rank's own columns
    wd = sorted(x for x in w if x)[len([x for x in w if x])//2]           # median per-column cost for tiny ranks
    w = [x if x else wd for x in w]
    def phase(flows, keep):
        rem = [0.0]*P; done = [0.0]*P
        for d, r, c in flows: rem[r] += c*w[d]
        for r in range(P):
            local = (a + keep[r]*w[r]) if keep[r] else 0.0
            done[r] = local
        # helper: local, then (inputs arrived) remote kernel, then pack+return; donor: local, then wait for helpers
        fin = [0.0]*P
        for r in range(P):
            ins = [(d, c) for d, rr, c in flows if rr == r]
            if not ins: continue
            arrive = max(c*IN_B/(bw_inter if node_of[d] != node_of[r] else bw_intra)*1e3 for d, c in ins)
            k = a + rem[r]
            back = max(c*OUT_B/(bw_inter if node_of[d] != node_of[r] else bw_intra)*1e3 for d, c in ins)
            fin[r] = max(done[r], arrive) + k + back
        for d in range(P):
            outs = [rr for dd, rr, c in flows if dd == d]
            if outs: fin[d] = max([done[d]] + [fin[rr] for rr in outs])
        for r in range(P):
            if fin[r] == 0: fin[r] = done[r]
        return fin
    base = phase([], n)
    tgt = math.ceil(sum(n)/P); sur = [max(0, x-tgt) for x in n]; de = [max(0, tgt-x) for x in n]
    flows = []; d = r = 0
    while d < P and r < P:
        if sur[d] == 0: d += 1; continue
        if de[r] == 0: r += 1; continue
        c = min(sur[d], de[r]); flows.append((d, r, c)); sur[d] -= c; de[r] -= c
    keep = [n[i] - sum(c for dd, rr, c in flows if dd == i) for i in range(P)]
    cnt = phase(flows, keep)
    ideal = sum(n[i]*w[i] for i in range(P))/P + 2*a
    print(f"{name}: per-column cost us = {[round(1e3*x,3) for x in w]}, floor {a:.2f} ms")
    print(f"  unbalanced Noah-MP phase (max over ranks) {max(base):6.1f} ms  per rank {[round(x,1) for x in base]}")
    print(f"  count plan  {flows}")
    print(f"    -> max {max(cnt):6.1f} ms  per rank {[round(x,1) for x in cnt]}  gain {max(base)-max(cnt):5.1f} ms = {100*(max(base)-max(cnt))/1e3/step:4.1f}% of {step} s")
    print(f"  ideal (perfect cost balance, no transport) {ideal:6.1f} ms  gain {max(base)-ideal:5.1f} ms = {100*(max(base)-ideal)/1e3/step:4.1f}%")
model("1 km 8 A100 4x2", [13218, 6, 1460, 0, 121315, 114653, 113514, 99330],
      [22.95, 1.51, 4.18, 0.0, 115.31, 110.46, 107.47, 97.24], True, 23.3e9, 90e9, [0,0,0,0,1,1,1,1], 0.38759)
model("5 km 4 A100 2x2", [2042, 43, 14949, 13738], [5.37, 2.11, 24.65, 23.83], False, 23.3e9, 90e9, [0,0,0,0], 0.11306)
