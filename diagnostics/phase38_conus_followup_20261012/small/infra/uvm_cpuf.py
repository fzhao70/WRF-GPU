#!/usr/bin/env python3
"""CPU page faults on CUDA managed memory per step type, mapped to routine:line.

Input: one pass dir with traces/rank<r>.sqlite from nsys --cuda-um-cpu-page-faults=true (+ cuda[,mpi] trace).
Steps = half-open intervals between starts of the per-step marker kernel (small_step_prep_144, once per model
step). The first and last intervals are edges (dropped). Type: 'radiation' if an rrtmg_/mcica_/module_ra_ kernel
starts in it; else 'long' if wall >= 2x the median non-radiation wall (history output, input); else 'ordinary'.
With --rsl, interval i is mapped to model step N-(M-1)+i (last marker = last rsl step, as fig17_attrib_nsys.py),
and each long/radiation interval is printed with its rsl sim time.

Fault key: for PCs inside wrf.exe -> routine:file:line from `addr2line -f -C -i -e EXE` (innermost line, outermost
routine); for PCs in shared libraries (libnvc __c_mcopy*, libc memcpy, ...) -> lib:function plus the name of the
kernels launched by the host just before and just after the fault (CUPTI runtime correlationId -> kernel),
which places the caller between two launches.

Idle attribution: kernel-idle gaps (no kernel running on this rank's GPU, clipped to step bounds) that contain
>= 1 CPU fault; the gap length is split over the keys in proportion to their fault counts in that gap (an upper
bound: the host would spend some of that time anyway). Gaps with > 50 % MPI overlap are reported separately.
usage: uvm_cpuf.py --pass-dir D --exe wrf.exe --label L --out OUTDIR [--ranks 0 1 ...] [--rsl timing_main.txt]
"""
import argparse, bisect, collections, csv, os, re, sqlite3, statistics, subprocess, sys

RAD = ('rrtmg_', 'mcica_', 'module_ra_')
MARK = 'module_small_step_em_small_step_prep_144_gpu'
ap = argparse.ArgumentParser()
ap.add_argument('--pass-dir', required=True); ap.add_argument('--exe', required=True)
ap.add_argument('--label', required=True); ap.add_argument('--out', required=True)
ap.add_argument('--ranks', nargs='+', type=int, default=list(range(8)))
ap.add_argument('--rsl', default=None)
a = ap.parse_args()
os.makedirs(a.out, exist_ok=True)
log = open(os.path.join(a.out, 'stdout.txt'), 'w')
def P(*x):
    s = ' '.join(str(v) for v in x); print(s); log.write(s + '\n'); log.flush()

def union(iv):
    out = []
    for s, e in sorted(iv):
        if out and s <= out[-1][1]:
            if e > out[-1][1]: out[-1][1] = e
        else:
            out.append([s, e])
    return out

def overlap(u, us, s, e):
    """overlap of [s,e) with sorted disjoint union u (us = starts)"""
    j = max(0, bisect.bisect_right(us, s) - 1); t = 0
    while j < len(u) and u[j][0] < e:
        t += max(0, min(e, u[j][1]) - max(s, u[j][0])); j += 1
    return t

rsl_times = None
if a.rsl:
    rsl_times = [re.search(r'time (\S+) on', l).group(1) for l in open(a.rsl) if 'Timing for main' in l]
    rsl_wall = [float(re.search(r'([0-9.]+) elapsed', l).group(1)) for l in open(a.rsl) if 'Timing for main' in l]

per_rank = {}          # rank -> dict
all_pcs = set()
for r in a.ranks:
    db = os.path.join(a.pass_dir, 'traces', f'rank{r}.sqlite')
    c = sqlite3.connect(f'file:{db}?immutable=1', uri=True)
    S = dict(c.execute('select id, value from StringIds'))
    tables = {t for (t,) in c.execute("select name from sqlite_master where type='table'")}
    K = sorted(c.execute('select start, end, shortName, correlationId from CUPTI_ACTIVITY_KIND_KERNEL'))
    kname = {k[3]: S[k[2]] for k in K}
    M = [k[0] for k in K if S[k[2]] == MARK]
    nint = len(M) - 1
    # step types
    rad = set()
    for k in K:
        if S[k[2]].startswith(RAD):
            i = bisect.bisect_right(M, k[0]) - 1
            if 0 <= i < nint: rad.add(i)
    wall = [M[i + 1] - M[i] for i in range(nint)]
    med = statistics.median([wall[i] for i in range(1, nint - 1) if i not in rad])
    stype = {}
    for i in range(1, nint - 1):
        stype[i] = 'radiation' if i in rad else ('long' if wall[i] >= 2 * med else 'ordinary')
    # kernel-busy union, MPI union
    KU = union([(k[0], k[1]) for k in K]); KUs = [u[0] for u in KU]
    mpi = []
    for t in ('MPI_P2P_EVENTS', 'MPI_START_WAIT_EVENTS', 'MPI_COLLECTIVES_EVENTS', 'MPI_OTHER_EVENTS'):
        if t in tables: mpi += list(c.execute(f'select start, end from {t}'))
    MU = union(mpi); MUs = [u[0] for u in MU]
    # host launches -> kernel name (next launch after a fault)
    L = sorted((s, kname[cid]) for s, cid in c.execute('select start, correlationId from CUPTI_ACTIVITY_KIND_RUNTIME')
               if cid in kname)
    Ls = [x[0] for x in L]
    # UVM copies
    cp = collections.defaultdict(lambda: [0, 0, 0])  # (type, kind) -> count, ns, bytes ; per type summed
    causes = collections.Counter()
    for s, e, kind, b, mc in c.execute('select start, end, copyKind, bytes, migrationCause from CUPTI_ACTIVITY_KIND_MEMCPY where copyKind in (11, 12)'):
        i = bisect.bisect_right(M, s) - 1
        if i in stype:
            v = cp[(stype[i], kind)]; v[0] += 1; v[1] += e - s; v[2] += b
            if kind == 12: causes[(stype[i], mc)] += 1
    # faults
    F = []
    for s, pc, mod, fn in c.execute('select start, originalFaultPc, module, CpuInstruction from CUDA_UM_CPU_PAGE_FAULT_EVENTS'):
        i = bisect.bisect_right(M, s) - 1
        if i not in stype: continue
        modb = os.path.basename(S.get(mod, '?'))
        if modb == 'wrf.exe':
            key = ('exe', pc or 0); all_pcs.add(pc or 0)
        else:
            j = bisect.bisect_right(Ls, s)
            nxt = L[j][1] if j < len(L) else '(none)'
            prv = L[j - 1][1] if j > 0 else '(none)'
            key = ('lib', f'{modb}:{S.get(fn, "?")} [after {prv} / before {nxt}]')
        F.append((s, i, key))
    F.sort(); Fs = [f[0] for f in F]
    # idle gaps with faults, per step
    idle = collections.defaultdict(float)        # (type, key, mpi_flag) -> ns
    idle_tot = collections.defaultdict(float)    # (type, what) -> ns
    for i, t in stype.items():
        a0, b0 = M[i], M[i + 1]
        # kernel-idle gaps inside [a0, b0)
        j = max(0, bisect.bisect_right(KUs, a0) - 1); cur = a0; gaps = []
        while j < len(KU) and KU[j][0] < b0:
            if KU[j][1] > cur:
                if KU[j][0] > cur: gaps.append((cur, KU[j][0]))
                cur = max(cur, KU[j][1])
            j += 1
        if cur < b0: gaps.append((cur, b0))
        for gs, ge in gaps:
            g = ge - gs; idle_tot[(t, 'kernel_idle')] += g
            lo, hi = bisect.bisect_left(Fs, gs), bisect.bisect_left(Fs, ge)
            if hi == lo: continue
            mflag = 'mpi' if overlap(MU, MUs, gs, ge) > 0.5 * g else 'nompi'
            idle_tot[(t, 'idle_with_faults_' + mflag)] += g
            cnt = collections.Counter(F[x][2] for x in range(lo, hi))
            n = hi - lo
            for k, v in cnt.items(): idle[(t, k, mflag)] += g * v / n
    nsteps = collections.Counter(stype.values())
    fc = collections.Counter((stype[f[1]], f[2]) for f in F)
    per_step_fc = collections.Counter((f[1], f[2]) for f in F)
    per_rank[r] = dict(nsteps=nsteps, fc=fc, idle=idle, idle_tot=idle_tot, cp=cp, causes=causes, stype=stype,
                       wall=wall, M=M, per_step_fc=per_step_fc, med=med, nint=nint,
                       nfault_step=collections.Counter(f[1] for f in F))
    P(f'rank {r}: markers {len(M)}, intervals {nint}, types {dict(nsteps)}, median non-rad wall {med/1e6:.1f} ms, '
      f'faults in typed steps {len(F)}, mpi tables {"yes" if MU else "no"}')

# resolve PCs
pcs = sorted(all_pcs); res = {}
if pcs:
    out = subprocess.run(['addr2line', '-f', '-C', '-i', '-a', '-e', a.exe] + [hex(p) for p in pcs],
                         capture_output=True, text=True, check=True).stdout.splitlines()
    cur = None; frames = []
    def flush():
        if cur is not None:
            fn_in, ln_in = frames[0]; fn_out = frames[-1][0]
            res[cur] = (fn_out, ln_in.replace('/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/', ''),
                        ' < '.join(f[0] for f in frames))
    k = 0
    while k < len(out):
        if out[k].startswith('0x'):
            flush(); cur = int(out[k], 16); frames = []; k += 1
        else:
            frames.append((out[k], out[k + 1])); k += 2
    flush()
def kname_of(key):
    if key[0] == 'exe':
        fn, ln, chain = res.get(key[1], ('?', '?', '?'))
        return f'{fn} | {ln}'
    return key[1]
with open(os.path.join(a.out, 'pc_map.csv'), 'w', newline='') as f:
    w = csv.writer(f); w.writerow(['pc', 'routine', 'file_line', 'inline_chain'])
    for p in pcs: w.writerow([hex(p)] + list(res.get(p, ('?', '?', '?'))))

# aggregate per (type, routine|line) : mean over ranks of per-rank per-step means
types = ['ordinary', 'radiation', 'long']
agg = collections.defaultdict(lambda: collections.defaultdict(float))  # (type,name) -> metric
for r, d in per_rank.items():
    for (t, key), n in d['fc'].items():
        agg[(t, kname_of(key))][f'f{r}'] += n / d['nsteps'][t]
    for (t, key, m), ns in d['idle'].items():
        agg[(t, kname_of(key))][f'i_{m}_{r}'] += ns / d['nsteps'][t] / 1e6
R = list(per_rank)
rows = []
for (t, name), m in agg.items():
    fr = [m.get(f'f{r}', 0.0) for r in R]
    rows.append(dict(label=a.label, type=t, key=name, faults_per_step_mean=sum(fr) / len(R),
                     faults_per_step_max=max(fr),
                     idle_ms_per_step_nompi=sum(m.get(f'i_nompi_{r}', 0.0) for r in R) / len(R),
                     idle_ms_per_step_mpi=sum(m.get(f'i_mpi_{r}', 0.0) for r in R) / len(R),
                     **{f'faults_r{r}': round(m.get(f'f{r}', 0.0), 2) for r in R}))
rows.sort(key=lambda x: (types.index(x['type']), -x['faults_per_step_mean']))
with open(os.path.join(a.out, 'faults_by_line.csv'), 'w', newline='') as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)

# per-type summary
summ = []
for t in types:
    rk = [r for r in R if per_rank[r]['nsteps'][t]]
    if not rk: continue
    def mean(fn): return sum(fn(per_rank[r]) for r in rk) / len(rk)
    n = lambda d: d['nsteps'][t]
    s = dict(label=a.label, type=t, steps_per_rank=per_rank[rk[0]]['nsteps'][t],
             cpu_faults=mean(lambda d: sum(v for (tt, _), v in d['fc'].items() if tt == t) / n(d)),
             uvm_dtoh_count=mean(lambda d: d['cp'][(t, 12)][0] / n(d)),
             uvm_dtoh_ms=mean(lambda d: d['cp'][(t, 12)][1] / n(d) / 1e6),
             uvm_dtoh_MB=mean(lambda d: d['cp'][(t, 12)][2] / n(d) / 1e6),
             uvm_htod_count=mean(lambda d: d['cp'][(t, 11)][0] / n(d)),
             uvm_htod_ms=mean(lambda d: d['cp'][(t, 11)][1] / n(d) / 1e6),
             wall_ms=mean(lambda d: sum(d['wall'][i] for i, tt in d['stype'].items() if tt == t) / n(d) / 1e6),
             kernel_idle_ms=mean(lambda d: d['idle_tot'][(t, 'kernel_idle')] / n(d) / 1e6),
             idle_with_faults_nompi_ms=mean(lambda d: d['idle_tot'][(t, 'idle_with_faults_nompi')] / n(d) / 1e6),
             idle_with_faults_mpi_ms=mean(lambda d: d['idle_tot'][(t, 'idle_with_faults_mpi')] / n(d) / 1e6),
             cpu_faults_rank_min=min(sum(v for (tt, _), v in per_rank[r]['fc'].items() if tt == t) / n(per_rank[r]) for r in rk),
             cpu_faults_rank_max=max(sum(v for (tt, _), v in per_rank[r]['fc'].items() if tt == t) / n(per_rank[r]) for r in rk))
    summ.append(s)
with open(os.path.join(a.out, 'summary_by_type.csv'), 'w', newline='') as f:
    w = csv.DictWriter(f, fieldnames=list(summ[0].keys())); w.writeheader(); w.writerows(summ)
P('\n== per step type (mean over ranks of per-step means)')
for s in summ: P('  ' + ', '.join(f'{k}={v:.3f}' if isinstance(v, float) else f'{k}={v}' for k, v in s.items()))
P('\n== UVM DtoH migrationCause counts (all ranks, by type)')
cc = collections.Counter()
for d in per_rank.values(): cc.update(d['causes'])
for k, v in sorted(cc.items(), key=lambda x: str(x)): P(f'  {k}: {v}')
for t in types:
    P(f'\n== top keys, {t} steps (faults/step mean over ranks; max rank; idle ms/step no-MPI / MPI)')
    for x in [x for x in rows if x['type'] == t][:25]:
        P(f"  {x['faults_per_step_mean']:8.2f} {x['faults_per_step_max']:8.2f} {x['idle_ms_per_step_nompi']:7.3f} {x['idle_ms_per_step_mpi']:7.3f}  {x['key']}")
# long / radiation intervals with rsl mapping (rank 0 of the list)
r0 = R[0]; d = per_rank[r0]
P(f'\n== rank {r0}: radiation and long intervals (interval, rsl step, sim time, rsl wall, trace wall ms, faults, top keys)')
for i, t in sorted(d['stype'].items()):
    if t == 'ordinary': continue
    st = tm = rw = '?'
    if rsl_times:
        s_i = len(rsl_times) - (len(d['M']) - 1) + i   # 1-based rsl step of interval i
        st = s_i; tm = rsl_times[s_i - 1]; rw = rsl_wall[s_i - 1]
    top = sorted(((v, k) for (ii, k), v in d['per_step_fc'].items() if ii == i), reverse=True)[:4]
    P(f'  {i:4d} {t:9s} step {st} {tm} rsl {rw} trace {d["wall"][i]/1e6:.1f} faults {d["nfault_step"][i]}  ' +
      '; '.join(f'{v} {kname_of(k)}' for v, k in top))
