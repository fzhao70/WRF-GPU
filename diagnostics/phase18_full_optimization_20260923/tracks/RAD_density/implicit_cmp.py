#!/usr/bin/env python3
"""Compare 'Generating implicit copy' lines per (object, routine) between two WRF compile logs.
Line numbers are dropped so moved code compares equal. Usage: implicit_cmp.py base.log new.log"""
import re, sys, collections
def parse(p):
    d=collections.Counter(); obj='?'; rt='?'
    for l in open(p, errors='replace'):
        m=re.match(r'^time mpif90 -o (\S+)\.o ', l) or re.match(r'^mpif90 -o (\S+)\.o ', l)
        if m: obj=m.group(1); continue
        m=re.match(r'^(\w+):\s*$', l)
        if m: rt=m.group(1); continue
        if 'Generating implicit copy' in l:
            s=re.sub(r'^\s*\d+,\s*','',l.strip())
            d[(obj,rt,s)]+=1
    return d
a=parse(sys.argv[1]); b=parse(sys.argv[2])
objs_b={k[0] for k in b}
a={k:v for k,v in a.items() if k[0] in objs_b}   # compare only objects recompiled in the new build
print(f"objects compared: {sorted(objs_b)}")
print(f"base {sum(a.values())} lines, new {sum(b.values())} lines")
for k in sorted(set(a)|set(b)):
    if a.get(k,0)!=b.get(k,0): print(f"  {a.get(k,0)} -> {b.get(k,0)}  {k[0]} {k[1]}: {k[2][:220]}")
