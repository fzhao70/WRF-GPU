# Parse NVCOMPILER_ACC_TIME dumps (rsl.error.NNNN): per rank, kernel device time per (routine, line).
# Usage: acctime_parse.py RUNDIR [nsteps]
import re, sys, glob, os, collections
run = sys.argv[1]
rows = {}
for fn in sorted(glob.glob(f"{run}/rsl.error.0*")):
    r = int(fn.rsplit(".", 1)[1]); routine = None; line = None; k = {}
    txt = open(fn, errors="replace").read()
    if "Accelerator Kernel Timing data" not in txt: continue
    txt = txt.split("Accelerator Kernel Timing data", 1)[1]
    for L in txt.splitlines():
        m = re.match(r"^  (\S+)  NVIDIA", L)
        if m: routine = m.group(1); continue
        m = re.match(r"^\s+(\d+): kernel launched (\d+) times", L)
        if m: line = (routine, int(m.group(1)), int(m.group(2))); continue
        m = re.match(r"^\s+device time\(us\): total=([\d,]+) max=([\d,]+)", L)
        if m and line and "kernel" not in L:
            tot = int(m.group(1).replace(",", "")); mx = int(m.group(2).replace(",", ""))
            k[line] = (tot, mx); line = None
    rows[r] = k
for r, k in sorted(rows.items()):
    tot = sum(v[0] for v in k.values())
    nm = [(key, v) for key, v in k.items() if key[0] == "noahmpgpurun"]
    s = "  ".join(f"line{key[1]} n={key[2]} total={v[0]/1e3:.1f}ms steady_avg={(v[0]-v[1])/(key[2]-1)/1e3:.2f}ms" for key, v in nm)
    print(f"rank {r}: all kernels {tot/1e6:.3f} s | noahmpgpurun {s}")
# per-routine difference: busiest-Noah-MP rank minus least
if len(rows) > 1:
    def nmt(r): return sum(v[0] for key, v in rows[r].items() if key[0] == "noahmpgpurun")
    hi = max(rows, key=nmt); lo = min(rows, key=nmt)
    agg = collections.defaultdict(lambda: [0, 0])
    for key, v in rows[hi].items(): agg[key[0]][0] += v[0]
    for key, v in rows[lo].items(): agg[key[0]][1] += v[0]
    print(f"\nkernel time by routine, rank {hi} (most Noah-MP) vs rank {lo} (least), seconds over the run:")
    for name, (a, b) in sorted(agg.items(), key=lambda x: -abs(x[1][0] - x[1][1]))[:15]:
        print(f"  {name:45s} {a/1e6:8.3f} {b/1e6:8.3f}  diff {(a-b)/1e6:+.3f}")
