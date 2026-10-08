#!/usr/bin/env python3
"""P0_profile: per-step segment times of the Noah LSM branch (LSM=2) from one rank's nsys sqlite, using CPU UM fault
timestamps as markers for the host loops.  usage: segments.py RANK.sqlite WRF_EXE [--skip 5]
t0 = end of the launch call of the kernel before module_sf_noahdrv_lsm_859_gpu.
Segments (ms, mean and median over steps):
  A  t0 -> first CPU fault not from surface_driver:2963            (RA host loop, surface_driver.F:3121-3125)
  B  -> first CPU fault from noahdrv lsm .f90:821                   (lsm entry; SLDPTH=DZS copy = __c_mcopy4)
  C  -> first CPU fault from lsm .f90:829                           (IRR_CHAN scan, noahdrv.F:845-851)
  D  -> launch of lsm_859                                           (glacier scan noahdrv.F:854-860, ALLOCATE, reduction setup)
  K  lsm_859 GPU duration                                           (column kernel; GPU faults during it reported)
  E  lsm_859 end -> launch of lsm_924                               (reduction download + sync)
  F  lsm_924 launch -> its end                                      (rc2/xlai2 kernel)
  G  lsm_924 end -> launch of surface_driver_3304                   (DEALLOCATE, NOAH_RAISE_IERR, seaice_noah host loop)
  H  surface_driver_3304 launch -> launch of the kernel after sfcdiags_59 (4 accumulators + SFCDIAGS, 5 sync kernels)
"""
import sqlite3, sys, subprocess, bisect, statistics as st
db, exe = sys.argv[1:3]; skip = int(sys.argv[sys.argv.index('--skip')+1]) if '--skip' in sys.argv else 5
c = sqlite3.connect(db); S = dict(c.execute('select id, value from StringIds'))
L = c.execute('select r.start, r.end, k.shortName, k.start, k.end from CUPTI_ACTIVITY_KIND_KERNEL k join CUPTI_ACTIVITY_KIND_RUNTIME r on k.correlationId=r.correlationId order by r.start').fetchall()
tabs = {r[0] for r in c.execute("select name from sqlite_master where type='table'")}
light = 'CUDA_UM_CPU_PAGE_FAULT_EVENTS' not in tabs   # light trace: no fault markers, A..D reported as one pre-kernel gap
F = [] if light else c.execute('select start, originalFaultPc from CUDA_UM_CPU_PAGE_FAULT_EVENTS order by start').fetchall()
G = [] if light else c.execute('select start, numberOfPageFaults from CUDA_UM_GPU_PAGE_FAULT_EVENTS order by start').fetchall()
pcs = sorted({p for _, p in F if p and p < 0x10000000})
out = subprocess.run(['addr2line', '-f', '-e', exe] + [hex(p) for p in pcs], capture_output=True, text=True).stdout.split('\n')
nm = {p: out[2*i] + ':' + out[2*i+1].split(':')[-1] for i, p in enumerate(pcs)}
fs = [f[0] for f in F]; gs = [g[0] for g in G]
seg = {k: [] for k in 'ABCDKEFGH'}; gk = []
for i, l in enumerate(L):
    if S[l[2]] != 'module_sf_noahdrv_lsm_859_gpu': continue
    t0 = L[i-1][1]; tl = l[0]
    fl = [(f[0], nm.get(f[1], 'lib')) for f in F[bisect.bisect_left(fs, t0):bisect.bisect_left(fs, tl)]]
    tA = next((t for t, n in fl if not n.endswith('surface_driver_:2963')), None)
    tB = next((t for t, n in fl if n.endswith(':821')), None)
    tC = next((t for t, n in fl if n.endswith(':829')), None)
    j = i
    while not S[L[j][2]].startswith('module_sf_noahdrv_lsm_924'): j += 1
    k = j
    while not S[L[k][2]].startswith('module_surface_driver_surface_driver_3304'): k += 1
    m = k
    while not S[L[m][2]].startswith('module_sf_sfcdiags'): m += 1
    if light: tA = tB = tC = t0
    if None in (tA, tB, tC): continue
    seg['A'].append(tA-t0); seg['B'].append(tB-tA); seg['C'].append(tC-tB); seg['D'].append(tl-tC)
    seg['K'].append(l[4]-l[3]); seg['E'].append(L[j][0]-l[4]); seg['F'].append(L[j][4]-L[j][0])
    seg['G'].append(L[k][0]-L[j][4]); seg['H'].append(L[m+1][0]-L[k][0])
    gk.append(sum(g[1] for g in G[bisect.bisect_left(gs, l[3]):bisect.bisect_left(gs, l[4])]))
n = len(seg['A'])
print(f'{db}: {n} steps used (skip {skip})' + ('  [light trace: D = whole pre-kernel gap A..D]' if light else ''))
tot = 0
for k in 'ABCDKEFGH':
    v = [x/1e6 for x in seg[k][skip:]]; tot += st.mean(v)
    print(f'  {k}  mean {st.mean(v):7.3f}  median {st.median(v):7.3f} ms')
print(f'  total A..H mean {tot:.3f} ms;  GPU faults during lsm_859 mean {st.mean(gk[skip:]) if G else 0:.1f}')
