#!/usr/bin/env python3
"""Show the radiative work is SPATIALLY VARYING, not merely non-zero.

Plan R5 requires, for the exercise proof: "combo_2x2 with both device paths confirmed
active, and stated numbers showing spatially varying radiative work -- not just non-zero."

compare_model.py's exercise() reports HFX/LH/TSK, which are SURFACE fluxes and say nothing
about radiation, and its CUDA-launch counter matches only 'function=noahmpgpurun'.  Neither
establishes that RRTMG did spatially varying work.  This script supplies that and nothing
else; it is deliberately separate so the published Noah-MP comparator is not modified.

A field is 'spatially varying' only if it has >1 distinct value across the horizontal
domain in a record.  A field that is uniformly non-zero is NOT evidence of radiative work
being computed per column -- a constant would pass a mere non-zero test.

Run with the netCDF4 interpreter:
  /glade/work/fzhao/conda-envs/export_data/bin/python r5/radiative_exercise.py <wrfout>...
"""
import json
import sys
from pathlib import Path

import netCDF4
import numpy as np

# 3-D heating rates and 2-D surface radiative fluxes written by the RRTMG path.
FIELDS = ['RTHRATEN', 'RTHRATLW', 'RTHRATSW', 'GLW', 'SWDOWN', 'OLR',
          'ACSWUPT', 'ACLWUPT', 'SWDNB', 'LWDNB', 'SWUPB', 'LWUPB']


def stats(a):
    a = np.asarray(a, dtype=np.float64)
    finite = np.isfinite(a)
    u = int(np.unique(a).size)
    return dict(elements=int(a.size), unique_values=u,
                spatially_varying=bool(u > 1),
                nonzero=int(np.count_nonzero(a)),
                all_finite=bool(finite.all()),
                min=float(a.min()) if a.size else None,
                max=float(a.max()) if a.size else None,
                mean=float(a.mean()) if a.size else None,
                std=float(a.std()) if a.size else None)


def main(paths):
    out = {}
    for p in paths:
        p = Path(p)
        entry = {'present': [], 'absent': [], 'records': []}
        with netCDF4.Dataset(p) as d:
            d.set_auto_maskandscale(False)
            n = len(d.dimensions['Time'])
            for f in FIELDS:
                (entry['present'] if f in d.variables else entry['absent']).append(f)
            for t in range(n):
                rec = {'record': t, 'fields': {}}
                for f in entry['present']:
                    rec['fields'][f] = stats(d[f][t])
                entry['records'].append(rec)
        varying = sorted({f for r in entry['records']
                          for f, s in r['fields'].items() if s['spatially_varying']})
        entry['spatially_varying_fields'] = varying
        entry['spatially_varying_count'] = len(varying)
        out[str(p)] = entry
        print(f'RAD_EXERCISE file={p.name} present={len(entry["present"])} '
              f'spatially_varying={len(varying)} fields={",".join(varying) or "NONE"}',
              flush=True)
    print(json.dumps(out, indent=1, sort_keys=True))
    return 0


if __name__ == '__main__':
    if len(sys.argv) < 2:
        print(__doc__)
        raise SystemExit(2)
    raise SystemExit(main(sys.argv[1:]))
