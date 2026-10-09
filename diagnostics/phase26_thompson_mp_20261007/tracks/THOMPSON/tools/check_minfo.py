#!/usr/bin/env python3
"""Check the required compiler evidence, including implicit module/pool copies."""
from pathlib import Path
import json
import re
import sys

track = Path(__file__).resolve().parent.parent
manifest = json.loads((track/'tools/port_manifest.json').read_text())
log = (track/'logs/minfo_thompson.txt').read_text()
failures = []
errors = re.findall(r'^.*NVFORTRAN-[SF]-.*$', log, re.M)
failures.extend(errors)
names = ['mp_thompson', 'calc_effectrad'] + [s.lower() for s in manifest['helpers']]
headings = list(re.finditer(r'^([a-zA-Z_]\w*):\s*$', log, re.M))
sections = {m[1].lower(): log[m.end():headings[i+1].start() if i+1<len(headings) else len(log)]
            for i, m in enumerate(headings)}
for name in names:
    section = sections.get(name, '')
    matches = re.findall(r'^.*Generating acc routine seq.*$', section, re.M)
    if not matches:
        failures.append('Missing acc routine seq generation: ' + name)
    for line in matches:
        print(name + ':' + line)
driver = sections.get('mp_gt_driver', '')
kernels = re.findall(r'^.*(?:Generating NVIDIA GPU code|!\$acc loop gang.*vector).*$', driver, re.M)
for line in kernels:
    print('mp_gt_driver:' + line)
if not any('Generating NVIDIA GPU code' in line for line in kernels):
    failures.append('Missing mp_gt_driver NVIDIA GPU kernel')
forbidden = set(manifest['pools']) | {s.lower() for s in manifest['module_vars']}
copies = re.findall(r'^.*Generating implicit copy.*$', log, re.M)
for copy in copies:
    names_in_copy = set(re.findall(r'\b\w+\b', copy.lower()))
    bad = forbidden & names_in_copy
    if bad:
        failures.append('Implicit pool/module copy: ' + copy)
print('NVFORTRAN-S/F diagnostics:', len(errors))
print('Implicit pool/module copies:', sum('Implicit pool/module copy:' in f for f in failures))
for failure in failures:
    print('FAIL:', failure)
print('PASS' if not failures else 'FAIL')
sys.exit(bool(failures))
