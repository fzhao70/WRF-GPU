#!/usr/bin/env python3
"""Audit the device call graph, storage, pool geometry, and every changed line."""
from pathlib import Path
from collections import Counter
import json
import re
import sys

sys.dont_write_bytecode = True
from subst_check import assignments, canon, code, logical, mapping_from_original, reverse, routine

track = Path(__file__).resolve().parent.parent
old = (track/'tools/module_mp_thompson.F.orig').read_text().splitlines(keepends=True)
new = (track/'tree/WRFV4.8.0/phys/module_mp_thompson.F').read_text().splitlines(keepends=True)
manifest = json.loads((track/'tools/port_manifest.json').read_text())
full = ''.join(new)
failures = []
changed_report = []

def acc_clauses(name):
    result = []
    pat = re.compile(r'!\$acc\s+' + name + r'\(\s*&?([\s\S]*?)\)', re.I)
    for match in pat.finditer(full):
        result += re.findall(r'\b\w+\b', re.sub(r'!\$acc\s*&?', '', match[1], flags=re.I))
    return [x.lower() for x in result]

declared = Counter(acc_clauses('declare create'))
updated = Counter(acc_clauses('update device'))
for name, desc in manifest['pools'].items():
    ndeclarations = len(re.findall(r'::\s*' + name + r'\(:,:\)', full, re.I))
    allocations = len(re.findall(r'\bALLOCATE\(' + name + r'\(nslot,kts:' +
                                 re.escape(desc['upper']) + r'\)\)', full, re.I))
    deallocations = len(re.findall(r'\bDEALLOCATE\(' + name + r'\)', full, re.I))
    if (ndeclarations, allocations, deallocations, declared[name]) != (1, 1, 1, 1):
        failures.append('Pool geometry/lifecycle/declare error: ' + name)
expected_module = Counter(x.lower() for x in manifest['module_vars'])
original_module_names = set(expected_module) | set(manifest.get('shadowed', []))
if updated != expected_module:
    failures.append('Module update list differs from declared original variables')
if any(declared[x] != 1 for x in expected_module):
    failures.append('Module variable not declared exactly once')
for name in manifest.get('shadowed', []):
    if declared[name] or updated[name]:
        failures.append('Shadowed module scalar still in device lists: ' + name)
print(f'Pool geometry/lifecycle: {len(manifest["pools"])} arrays (including chemistry) checked')
print(f'Module declare/update coverage: {len(expected_module)} variables checked')

all_routines = set(re.findall(r'^\s*(?:(?:real|double precision|integer|logical)\s+)?'
                             r'(?:subroutine|function)\s+(\w+)\b', full, re.I|re.M))
device = ['mp_thompson', 'calc_effectrad'] + manifest['helpers']
for name in device:
    lines = routine(new, name)
    statements = list(logical(lines))
    local = set()
    for ids, stmt in statements:
        if re.match(r'(real|integer|logical|double precision)\b', stmt, re.I) and '::' in stmt:
            local |= {m.lower() for m in re.findall(r'\b[a-zA-Z_]\w*\b', stmt.split('::', 1)[1])}
            if re.search(r'(?<![<>=/])=(?!=)', stmt) and not re.search(r'\bparameter\b', stmt, re.I):
                failures.append(f'Initialized local in {name}:{ids[0][0]}: {stmt}')
        if re.search(r'\bdimension\([^)]*(?:kts|kte)', stmt, re.I):
            failures.append(f'Runtime local array in {name}:{ids[0][0]}: {stmt}')
        if re.match(r'(?:\d+\s+)?(?:character|write|print|data)\b', stmt, re.I):
            failures.append(f'Forbidden device statement in {name}:{ids[0][0]}: {stmt}')
        if re.search(r'\b(?:wrf_debug|wrf_message|wrf_error_fatal|any|sum|all)\s*\(', stmt, re.I):
            failures.append(f'Forbidden device operation in {name}:{ids[0][0]}: {stmt}')
        if re.search(r'\b(?:tw|te)_\w+\([^)]*:', stmt, re.I):
            failures.append(f'Device pool section in {name}:{ids[0][0]}: {stmt}')
    for ids, stmt in assignments(lines):
        match = re.match(r'\s*(\w+)\s*=', stmt)
        if match and match[1].lower() in original_module_names and match[1].lower() not in local:
            failures.append(f'Shared module write in {name}:{ids[0][0]}: {stmt}')
    body = '\n'.join(stmt for _, stmt in statements[1:] if not re.match(r'end\b', stmt, re.I))
    calls = [callee for callee in all_routines if re.search(r'\b' + callee + r'\s*\(', body, re.I)]
    for callee in calls:
        if callee.lower() not in {d.lower() for d in device}:
            failures.append(f'Host callee from device: {name} -> {callee}')
    print(name + ' -> ' + (', '.join(sorted(calls, key=str.lower)) or '(intrinsics only)'))

# Each changed line is either an exact reverse-rename match or printed for
# explicit structural review. This includes predicates, declarations, calls,
# and comments, in addition to the full assignment proof in subst_check.py.
for name in ('mp_thompson', 'calc_effectrad', 'mp_gt_driver'):
    orig = routine(old, name)
    mapping = mapping_from_original(orig, name)
    orig_codes = {canon(line) for _, line in orig}
    matched = reviewed = 0
    for no, line in routine(new, name):
        if not line.strip():
            continue
        back = reverse(line, mapping)
        if canon(back) in orig_codes:
            matched += 1
            changed_report.append(f'{name}:{no} REVERSE-RENAME/UNCHANGED {line.rstrip()}\n')
        else:
            reviewed += 1
            changed_report.append(f'{name}:{no} STRUCTURAL/EXCEPTION REVIEW {line.rstrip()}\n')
    print(f'{name}: {matched} lines reverse-match original, {reviewed} structural/exception lines recorded')
(track/'logs/changed_line_review.txt').write_text(''.join(changed_report))
for failure in failures:
    print('FAIL:', failure)
print('Source audit failures:', len(failures))
print('PASS' if not failures else 'FAIL')
sys.exit(bool(failures))
