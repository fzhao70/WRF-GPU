#!/usr/bin/env python3
"""Print the memory/call sequence of one PTX .func (st/ld to non-param space, calls with args)."""
import re, sys
ptx, fn = sys.argv[1], sys.argv[2]
txt = open(ptx).read()
m = re.search(r'\.(?:func|entry)[^\n]*\b' + re.escape(fn) + r'\(.*?\n\}', txt, re.S)
if not m: print('NOFUNC'); sys.exit()
lines = m.group(0).split('\n')
out = []; i = 0; pend = []
while i < len(lines):
    l = lines[i].strip()
    if l.startswith('st.param') : pend.append(l.split(',')[-1].strip(' ;'))
    elif l.startswith('call'):
        name = lines[i+1].strip(' ,'); out.append(f'CALL {name}({",".join(pend)})'); pend = []
    elif re.match(r'(st|ld)\.(global\.|local\.|shared\.)?(v[24]\.)?[a-z0-9]+\s', l) and 'param' not in l:
        out.append(re.sub(r'\s+', ' ', l.rstrip(';')))
    i += 1
print('\n'.join(out))
