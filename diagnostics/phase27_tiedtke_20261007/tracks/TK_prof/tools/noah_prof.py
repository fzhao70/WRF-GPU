#!/usr/bin/env python3
"""P25 P0_profile: per-step cost of the LSM branch of surface_driver from one rank's nsys sqlite.

usage: noah_prof.py RANK.sqlite WRF_EXE [--marker PREFIX] [--first 5] [--last -3] [--ctx]

Window: launches first..last of the marker kernel (once per model step).
Prints: (1) kernel time per step, top kernels and every LSM/surface kernel; (2) the launch sequence of one step around the
LSM kernel (--ctx); (3) the host interval of the LSM branch per step = from the end of the launch call of the last kernel
before the first branch kernel to the start of the launch call of the first kernel after the last branch kernel, with the
GPU time of branch kernels, the API time inside it by API name, CPU/GPU UM faults and UM migrations inside it;
(4) CPU UM faults in the whole window by host function (addr2line on originalFaultPc against WRF_EXE), and GPU faults
by the kernel that was running.
Branch kernels: names matching --branch (regex).
"""
import sqlite3, sys, argparse, re, bisect, subprocess
from collections import defaultdict, Counter
ap = argparse.ArgumentParser(); ap.add_argument('db'); ap.add_argument('exe')
ap.add_argument('--marker', default='module_diagnostics_driver_update_phys_fields_1264')
ap.add_argument('--first', type=int, default=5); ap.add_argument('--last', type=int, default=-3)
ap.add_argument('--branch', default=r'^(module_sf_noahdrv_lsm_|module_surface_driver_surface_driver_33[0-3]\d_|module_sf_sfcdiags_)')
ap.add_argument('--ctx', action='store_true'); ap.add_argument('--top', type=int, default=25)
a = ap.parse_args()
c = sqlite3.connect(a.db)
S = dict(c.execute('select id, value from StringIds'))
kern = c.execute('select start, end, correlationId, shortName from CUPTI_ACTIVITY_KIND_KERNEL order by start').fetchall()
api = c.execute('select start, end, globalTid, correlationId, nameId from CUPTI_ACTIVITY_KIND_RUNTIME order by start').fetchall()
mk = [k for k in kern if S[k[3]].startswith(a.marker)]
if not mk: sys.exit('marker not found')
lo, hi = mk[a.first][0], mk[a.last][0]; nst = len(mk[a.first:a.last]) if a.last < 0 else a.last - a.first
nst = (a.last if a.last >= 0 else len(mk) + a.last) - a.first
print(f'{a.db}\nmarker {a.marker}: {len(mk)} launches; window launches {a.first}..{a.last} = {nst} steps, {(hi-lo)/1e6/nst:.2f} ms/step wall')
kname = lambda k: re.sub(r'_gpu(__red)?$', lambda m: m.group(0).replace('_gpu', ''), S[k[3]])
# (1) kernel sums in window
ks = defaultdict(float); kn = Counter()
for k in kern:
    if lo <= k[0] < hi: ks[S[k[3]]] += (k[1]-k[0])/1e6; kn[S[k[3]]] += 1
tot = sum(ks.values())
print(f'\n(1) GPU kernel time {tot/nst:.3f} ms/step; top {a.top}:')
for n in sorted(ks, key=lambda n: -ks[n])[:a.top]:
    print(f'   {ks[n]/nst:9.3f} ms/step  {kn[n]/nst:5.2f}/step  {n}')
br = re.compile(a.branch)
print('   branch / surface / LSM kernels:')
for n in sorted(ks, key=lambda n: -ks[n]):
    if br.search(n) or re.search(r'noah|surface_driver|sfcdiags|seaice', n, re.I):
        print(f'   {ks[n]/nst:9.3f} ms/step  {kn[n]/nst:5.2f}/step  per-launch {1e3*ks[n]/max(kn[n],1):8.1f} us  {n}')
# correlation -> api row (launch call) and kernel
corr_api = {r[3]: r for r in api}
lk = [k for k in kern if lo <= k[0] < hi]
lk_launch = sorted([(corr_api[k[2]][0], corr_api[k[2]][1], k) for k in lk if k[2] in corr_api])
# (2)/(3) per step: find branch kernel runs in launch order
seqs = []; cur = []
for i, (ls, le, k) in enumerate(lk_launch):
    if br.search(S[k[3]]): cur.append(i)
    elif cur: seqs.append(cur); cur = []
if cur: seqs.append(cur)
# merge runs separated by <=0 non-branch launches: runs are already maximal; group per step by marker
print(f'\n(3) branch runs found: {len(seqs)} ({len(seqs)/nst:.2f}/step)')
if a.ctx and seqs:
    s0 = seqs[len(seqs)//2]; i0, i1 = max(0, s0[0]-8), min(len(lk_launch), s0[-1]+9)
    t0 = lk_launch[i0][0]
    print('   launch sequence of one step (host launch start ms rel., launch call us, GPU start rel., GPU dur us):')
    for ls, le, k in lk_launch[i0:i1]:
        print(f'   {"*" if br.search(S[k[3]]) else " "} {(ls-t0)/1e6:9.3f} {(le-ls)/1e3:8.1f}  {(k[0]-t0)/1e6:9.3f} {(k[1]-k[0])/1e3:9.1f}  {S[k[3]]}')
# APIs, faults, migrations in branch intervals
apis_by_start = api
api_starts = [r[0] for r in api]
cpuf = c.execute('select start, address, originalFaultPc from CUDA_UM_CPU_PAGE_FAULT_EVENTS order by start').fetchall()
gpuf = c.execute('select start, end, numberOfPageFaults, address from CUDA_UM_GPU_PAGE_FAULT_EVENTS order by start').fetchall()
mig = c.execute('select start, end, bytes, copyKind, migrationCause from CUPTI_ACTIVITY_KIND_MEMCPY where migrationCause is not null order by start').fetchall()
allcp = c.execute('select start, end, bytes, copyKind, migrationCause, correlationId from CUPTI_ACTIVITY_KIND_MEMCPY order by start').fetchall()
cf_st = [f[0] for f in cpuf]; gf_st = [f[0] for f in gpuf]; mg_st = [m[0] for m in mig]
def rng(st, t0, t1): return bisect.bisect_left(st, t0), bisect.bisect_left(st, t1)
host = 0.0; gk = 0.0; apit = Counter(); apin = Counter(); ncf = 0; ngf = 0; migb = Counter(); pcs_branch = Counter()
for s in seqs:
    i0, i1 = s[0], s[-1]
    t0 = lk_launch[i0-1][1] if i0 > 0 else lk_launch[i0][0]
    t1 = lk_launch[i1+1][0] if i1+1 < len(lk_launch) else lk_launch[i1][1]
    host += (t1-t0)/1e6
    gk += sum((lk_launch[i][2][1]-lk_launch[i][2][0])/1e6 for i in s)
    j0, j1 = rng(api_starts, t0, t1)
    for r in api[j0:j1]: apit[S[r[4]]] += (r[1]-r[0])/1e6; apin[S[r[4]]] += 1
    j0, j1 = rng(cf_st, t0, t1); ncf += j1-j0
    for f in cpuf[j0:j1]: pcs_branch[f[2]] += 1
    j0, j1 = rng(gf_st, t0, t1); ngf += sum(f[2] for f in gpuf[j0:j1])
    j0, j1 = rng(mg_st, t0, t1)
    for m in mig[j0:j1]: migb[(m[3], m[4])] += m[2]
ns = max(len(seqs), 1)
print(f'   branch host interval {host/ns:.3f} ms/run; branch kernel GPU time {gk/ns:.3f} ms/run; host-not-covered-by-branch-kernels {(host-gk)/ns:.3f} ms/run')
print(f'   CPU UM faults {ncf/ns:.1f}/run, GPU UM faults {ngf/ns:.1f}/run, UM migrations (copyKind,cause): ' +
      ', '.join(f'{k}: {v/ns/1e6:.3f} MB' for k, v in migb.items()))
print('   API time inside the branch interval (ms/run, calls/run):')
for n in sorted(apit, key=lambda n: -apit[n])[:12]: print(f'     {apit[n]/ns:8.3f} {apin[n]/ns:7.1f}  {n}')
# (4) whole-window faults
def a2l(pcs):
    pcs = [p for p in pcs if p and p < 0x10000000]
    if not pcs: return {}
    out = subprocess.run(['addr2line', '-f', '-C', '-e', a.exe] + [hex(p) for p in pcs], capture_output=True, text=True).stdout.split('\n')
    return {p: (out[2*i] + ' ' + out[2*i+1].split('/')[-1]) for i, p in enumerate(pcs)}
j0, j1 = rng(cf_st, lo, hi)
pcs = Counter(f[2] for f in cpuf[j0:j1])
m = a2l(list(pcs) + list(pcs_branch))
byfun = Counter(); byfun_b = Counter()
for p, n in pcs.items(): byfun[m.get(p, f'(shared lib pc {p:#x})' if p else '(no pc)')] += n
for p, n in pcs_branch.items(): byfun_b[m.get(p, f'(shared lib pc {p:#x})' if p else '(no pc)')] += n
print(f'\n(4) CPU UM faults in window: {(j1-j0)/nst:.1f}/step; by host function+line (faults/step):')
for f_, n in byfun.most_common(a.top): print(f'   {n/nst:8.2f}  {f_}')
print(f'   inside the LSM branch interval (faults/run):')
for f_, n in byfun_b.most_common(a.top): print(f'   {n/ns:8.2f}  {f_}')
# GPU faults by kernel running at that time
kst = [k[0] for k in lk]
gbyk = Counter(); j0, j1 = rng(gf_st, lo, hi)
for f in gpuf[j0:j1]:
    i = bisect.bisect_right(kst, f[0]) - 1
    nm = S[lk[i][3]] if i >= 0 and lk[i][0] <= f[0] <= lk[i][1] + 1000 else '(no kernel running)'
    gbyk[nm] += f[2]
print(f'   GPU UM faults in window: {sum(gbyk.values())/nst:.1f}/step; by kernel (faults/step):')
for n, v in gbyk.most_common(15): print(f'   {v/nst:8.2f}  {n}')
cpk = Counter(); cpn = Counter()
for cp in allcp:
    if lo <= cp[0] < hi: cpk[(cp[3], cp[4])] += cp[2]; cpn[(cp[3], cp[4])] += 1
print('   memcpy in window by (copyKind 1=HtoD 2=DtoH 8=DtoD 10=PtoP, migrationCause): ' + ', '.join(f'{k}: {cpk[k]/nst/1e6:.3f} MB/step {cpn[k]/nst:.1f}/step' for k in cpk))
