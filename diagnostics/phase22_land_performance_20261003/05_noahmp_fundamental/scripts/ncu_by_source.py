#!/usr/bin/env python3
"""Aggregate per-PC (SASS) metrics of one ncu report by source FILE and by FILE:LINE.
Run with: LD_PRELOAD=/glade/u/apps/opt/conda/envs/npl/lib/libstdc++.so.6 \
  PYTHONPATH=<ncu>/extras/python python3 ncu_by_source.py report.ncu-rep [outprefix]
Writes <outprefix>_by_file.csv and <outprefix>_by_line.csv; prints the top files and stall mix."""
import sys, collections, os
import ncu_report

rep = sys.argv[1]; pre = sys.argv[2] if len(sys.argv) > 2 else os.path.splitext(rep)[0]
ctx = ncu_report.load_report(rep)
act = ctx.range_by_idx(0).action_by_idx(0)
names = act.metric_names()
inst = [n for n in names if act.metric_by_name(n).num_instances() > 0]
# per-PC metrics of interest
want = [n for n in inst if n.startswith('smsp__pcsamp_warps_issue_stalled_') or n in (
    'smsp__pcsamp_sample_count', 'inst_executed', 'sass__inst_executed_per_opcode',
    'smsp__sass_inst_executed', 'sass__inst_executed', 'smsp__sass_thread_inst_executed',
    'sass__thread_inst_executed', 'memory_l1_wavefronts_shared', 'memory_l2_theoretical_sectors_global',
    'memory_l2_theoretical_sectors_local', 'derived__memory_l1_wavefronts_shared_excessive',
    'smsp__sass_inst_executed_op_ld', 'sass__inst_executed_global_loads', 'sass__inst_executed_local_loads',
    'sass__inst_executed_local_stores', 'sass__inst_executed_global_stores',
    'memory_l2_theoretical_sectors_global_excessive', 'smsp__branch_targets_threads_divergent',
    'smsp__thread_inst_executed_pred_on', 'derived__smsp__inst_executed_op_branch')]
print('instanced metrics:', len(inst))
print('\n'.join(sorted(inst)))
by_file = collections.defaultdict(lambda: collections.Counter())
by_line = collections.defaultdict(lambda: collections.Counter())
cache = {}
for n in want:
    m = act.metric_by_name(n)
    cids = m.correlation_ids()
    for i in range(m.num_instances()):
        pc = cids.as_uint64(i)
        v = m.as_double(i) if hasattr(m, 'as_double') else m.value(i)
        try:
            v = m.as_double(i)
        except Exception:
            v = float(m.value(i))
        if pc not in cache:
            si = act.source_info(pc)
            cache[pc] = (os.path.basename(si.file_name()), si.line()) if si else ('?', 0)
        f, l = cache[pc]
        by_file[f][n] += v
        by_line[(f, l)][n] += v
key = 'smsp__pcsamp_sample_count' if 'smsp__pcsamp_sample_count' in want else want[0]
tot = sum(c[key] for c in by_file.values())
cols = sorted(want)
with open(pre + '_by_file.csv', 'w') as o:
    o.write('file,' + ','.join(cols) + '\n')
    for f, c in sorted(by_file.items(), key=lambda x: -x[1][key]):
        o.write(f + ',' + ','.join('%g' % c[k] for k in cols) + '\n')
with open(pre + '_by_line.csv', 'w') as o:
    o.write('file,line,' + ','.join(cols) + '\n')
    for (f, l), c in sorted(by_line.items(), key=lambda x: -x[1][key]):
        o.write(f'{f},{l},' + ','.join('%g' % c[k] for k in cols) + '\n')
print(f'\nTOP FILES by {key} (total {tot:.0f})')
stalls = [k for k in cols if k.startswith('smsp__pcsamp_warps_issue_stalled_') and not k.endswith('_not_issued')]
for f, c in sorted(by_file.items(), key=lambda x: -x[1][key])[:30]:
    top = sorted(((c[k], k.replace('smsp__pcsamp_warps_issue_stalled_', '')) for k in stalls), reverse=True)[:3]
    print('%6.2f%%  %-45s %s' % (100 * c[key] / tot, f, ' '.join('%s=%.0f%%' % (n, 100 * v / max(c[key], 1)) for v, n in top)))
print('\nSTALL MIX (whole kernel, % of samples)')
allc = collections.Counter()
for c in by_file.values():
    allc.update(c)
for k in sorted(stalls, key=lambda k: -allc[k])[:14]:
    print('%6.2f%%  %s' % (100 * allc[k] / tot, k.replace('smsp__pcsamp_warps_issue_stalled_', '')))
