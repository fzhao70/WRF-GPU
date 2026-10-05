#!/usr/bin/env python3
"""Attribute ncu PC-sampling (per-PC, from the report via ncu_report) and executed instructions (per function,
from the `--page source --print-source sass --csv` export) to device functions, using the function address ranges
of the CSV export. Usage (env: LD_PRELOAD=npl libstdc++, PYTHONPATH=<ncu>/extras/python):
  pcsamp_by_function.py report.ncu-rep source_sass.csv [top]"""
import sys, csv, bisect, collections, re
import ncu_report

rep, src = sys.argv[1], sys.argv[2]; top = int(sys.argv[3]) if len(sys.argv) > 3 else 40
fn = None; rng = {}; inst = collections.Counter(); tinst = collections.Counter(); loc = collections.Counter()
hdr = None
for row in csv.reader(open(src, newline='')):
    if not row: continue
    if row[0] == 'Kernel Name': fn = row[1]; hdr = None; continue
    if row[0] == 'Address': hdr = {k: i for i, k in enumerate(row)}; continue
    try: a = int(row[0], 16)
    except ValueError: continue
    lo, hi = rng.get(fn, (a, a)); rng[fn] = (min(lo, a), max(hi, a))
    def g(k):
        i = hdr.get(k)
        try: return float(row[i].replace(',', ''))
        except (TypeError, ValueError, IndexError): return 0.0
    inst[fn] += g('Instructions Executed'); tinst[fn] += g('Thread Instructions Executed')
    if row[hdr['Address Space']] == 'Local': loc[fn] += g('Instructions Executed')
starts = sorted((v[0], v[1], k) for k, v in rng.items()); s0 = [x[0] for x in starts]
lo_all = min(s0); hi_all = max(x[1] for x in starts)
DELTA = 0
def owner(pc):
    if not (lo_all <= pc <= hi_all + 16): pc += DELTA
    i = bisect.bisect_right(s0, pc) - 1
    if i >= 0 and pc <= starts[i][1] + 16: return starts[i][2]
    return '?'
act = ncu_report.load_report(rep).range_by_idx(0).action_by_idx(0)
# samples of callee code can carry another load base; the low 28 bits agree (checked: energyvarintransfer
# at ...d0c6700 in the CSV, a sample at ...90c6700). Infer DELTA from the high bits of the sampled PCs.
_m = act.metric_by_name('smsp__pcsamp_sample_count'); _ids = _m.correlation_ids()
_out = [_ids.as_uint64(i) for i in range(_m.num_instances()) if not (lo_all <= _ids.as_uint64(i) <= hi_all + 16)]
if _out:
    # anchor: the lowest outside PC is the first instruction of the lowest-addressed CSV function
    DELTA = lo_all - min(_out)
    print('remapping %d PCs outside the CSV range by delta %#x' % (len(_out), DELTA))
stalls = [n for n in act.metric_names() if n.startswith('smsp__pcsamp_warps_issue_stalled_') and not n.endswith('not_issued')]
per = collections.defaultdict(collections.Counter)
for n in stalls + ['smsp__pcsamp_sample_count']:
    m = act.metric_by_name(n); ids = m.correlation_ids()
    for i in range(m.num_instances()):
        per[owner(ids.as_uint64(i))][n] += m.as_double(i)
key = 'smsp__pcsamp_sample_count'
T = sum(c[key] for c in per.values()); TI = sum(inst.values())
allc = collections.Counter()
for c in per.values(): allc.update(c)
print(f'samples={T:.0f} unattributed={100*per["?"][key]/T:.2f}%  warp-inst={TI:.3e}  lane-use={sum(tinst.values())/TI:.2f}/32  local-inst={100*sum(loc.values())/TI:.1f}%')
print('stall mix: ' + '  '.join('%s %.1f%%' % (k.replace('smsp__pcsamp_warps_issue_stalled_', ''), 100 * allc[k] / T)
                                for k in sorted(stalls, key=lambda k: -allc[k])[:6]))
print('%7s %7s %6s %6s %6s  %s' % ('time%', 'inst%', 'lanes', 'lsb%', 'loc%', 'function'))
for f, c in sorted(per.items(), key=lambda x: -x[1][key])[:top]:
    print('%7.2f %7.2f %6.1f %6.0f %6.1f  %s' % (100 * c[key] / T, 100 * inst[f] / TI, tinst[f] / max(inst[f], 1),
          100 * c['smsp__pcsamp_warps_issue_stalled_long_scoreboard'] / max(c[key], 1), 100 * loc[f] / max(inst[f], 1),
          re.sub('^noahmpgpu', '', f)[:70]))
