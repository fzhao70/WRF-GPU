#!/glade/u/apps/opt/conda/envs/npl/bin/python
"""parse_prof.py RUN_DIR : per-rank mean (ms) of the NOAHMP_PROFILE timers over steps >= 4.
GPURUN sections (NoahmpGpuRun): d1 pack params, d2 BuildColumnList, d3 HostMask, d4 config-cache check+refill,
d5 status reset+update device, d6 ResidencyInit, d7 parent scalars+ChangedInputs+WRFInputs, d8 ResetTileAccumulators(+config),
d9 column kernel, d10 update self(status), d11 UpdateRequiredOutputs, d12 status scans/replay.
WRAPPER (NoahmpWRFmain): scalar, input_map, driver (=NoahmpDriverMain), output_map. SURFACE: driver_call (whole NoahmpWRFmain)."""
import sys, glob, re, collections
import numpy as np
d = sys.argv[1]
kv = re.compile(r'(\w+)=\s*([-0-9.Ee+]+)')
rows = []
for f in sorted(glob.glob(d + '/rsl.out.*')):
    r = int(f.rsplit('.', 1)[1])
    acc = collections.defaultdict(list); ncol = 0
    for line in open(f, errors='replace'):
        if 'NOAHMP_PROFILE_' not in line: continue
        tag = line.split()[0]
        vals = dict(kv.findall(line))
        if int(vals.get('step', 0)) < 4: continue
        if tag.startswith('NOAHMP_PROFILE_GPURUN'):
            ncol = int(vals['ncol'])
            for k in range(1, 13): acc['d%d' % k].append(float(vals['d%d' % k]))
        elif tag.startswith('NOAHMP_PROFILE_WRAPPER'):
            for k in ('scalar_s', 'input_map_s', 'driver_s', 'output_map_s', 'total_s'): acc['w_' + k].append(float(vals[k]))
        elif tag.startswith('NOAHMP_PROFILE_SURFACE'):
            for k in ('driver_call_s', 'post_s'): acc['s_' + k].append(float(vals[k]))
    if not acc: continue
    rows.append((r, ncol, {k: 1e3 * np.mean(v) for k, v in acc.items()}, len(acc.get('w_total_s', []))))
keys = ['d%d' % k for k in range(1, 13)] + ['w_input_map_s', 'w_driver_s', 'w_output_map_s', 'w_total_s', 's_driver_call_s']
print('rank   ncol steps ' + ' '.join('%8s' % k.replace('w_', '').replace('s_driver_call_s', 'call').replace('_s', '') for k in keys))
for r, n, m, ns in rows:
    print('%4d %6d %5d ' % (r, n, ns) + ' '.join('%8.3f' % m.get(k, float('nan')) for k in keys))
