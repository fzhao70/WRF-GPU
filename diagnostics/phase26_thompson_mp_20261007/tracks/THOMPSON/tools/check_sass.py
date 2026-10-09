#!/usr/bin/env python3
"""Report malloc/free counts for every function in retained nvdisasm output."""
from pathlib import Path
import re
import sys

directory = Path(sys.argv[1]).resolve()
track = Path(__file__).resolve().parent.parent
assert directory.is_relative_to(track), 'SASS must be inside the track'
paths = sorted(directory.glob('*.cubin.sass'))
assert paths, 'No disassemblies found'
functions = total = 0
for path in paths:
    sass = path.read_text()
    entries = list(re.finditer(r'^\s*\.type\s+([^,\s]+),\s*@function\s*$', sass, re.M))
    assert entries, 'No functions found in ' + str(path)
    # Check the whole file too: no unclassified relocation/data may conceal a call.
    whole_count = len(re.findall(r'\(malloc\)|\(free\)', sass))
    for i, entry in enumerate(entries):
        end = entries[i+1].start() if i+1 < len(entries) else len(sass)
        count = len(re.findall(r'\(malloc\)|\(free\)', sass[entry.start():end]))
        print(f'{entry[1]}: malloc/free matches = {count}')
        functions += 1
    total += whole_count
print(f'Functions checked: {functions}; malloc/free matches in all SASS: {total}')
print('PASS' if total == 0 else 'FAIL')
sys.exit(total != 0)
