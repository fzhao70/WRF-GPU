#!/usr/bin/env python3
"""Rewrite the production compile commands of the device files so they compile from base/tree into
ptxtree/<name>/ with -gpu=keep (base/ is never written: -o and -module point into the track)."""
import re, os, sys, shlex
LOG = '/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/logs/build.7762573.desched1/compile.log'
BUILD = '/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/build/WRFV4.8.0'
S = '/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase29_byref_audit_20261008/tracks/SCAN'
BASE = os.path.normpath(S + '/../../base/tree/WRFV4.8.0')
OUT = S + '/ptxtree'
files = open(S + '/tmp/files.txt').read().split()
want = {}
for f in files:
    stem = os.path.splitext(os.path.basename(f))[0]
    want[stem] = f
cwd = BUILD
done = set()
for line in open(LOG, errors='replace'):
    m = re.search(r"Entering directory '([^']+)'", line)
    if m:
        cwd = m.group(1); continue
    if not line.startswith('time mpif90') or ' -c ' not in line:
        continue
    try:
        toks = shlex.split(line.strip())[1:]
    except ValueError:
        toks = line.split()[1:]
    src = toks[-1]
    stem = os.path.basename(src)
    for suf in ('.tmp.f90', '.f90', '.F90'):
        if stem.endswith(suf):
            stem = stem[:-len(suf)]; break
    if stem not in want or stem in done:
        continue
    done.add(stem)
    bcwd = cwd.replace(BUILD, BASE)
    out, i = [], 0
    while i < len(toks):
        t = toks[i]
        if t == '-o':
            out += ['-o', f'{OUT}/{stem}/{stem}.o']; i += 2; continue
        if t == '-module':
            out += ['-module', f'{OUT}/{stem}']; i += 2; continue
        t = t.replace(BUILD, BASE)
        if t.startswith('-I') and not t.startswith('-I/'):
            t = '-I' + os.path.normpath(os.path.join(bcwd, t[2:]))
        out.append(t)
        i += 1
    out[-1] = os.path.normpath(os.path.join(bcwd, toks[-1]))
    out.insert(1, '-gpu=keep')
    print(f'mkdir -p {OUT}/{stem} && cd {OUT}/{stem} && ' + ' '.join(shlex.quote(x) for x in out) + f' > {OUT}/{stem}/compile.log 2>&1; echo "{stem} $?"')
missing = set(want) - done
print('# missing: ' + ' '.join(sorted(missing)), file=sys.stderr)
