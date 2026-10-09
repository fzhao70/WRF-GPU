#!/usr/bin/env python3
"""gpuir_heldacross.py - lost-store signature in the NVHPC device IR (*.gpu from -gpu=keep), i.e.
BEFORE NVVM inlines same-file helpers (the PTX check is blind to inlined calls).

Signature (per function, per straight-line block between labels): a call takes pointer P as an
argument; the last access to P before the call in the block is a LOAD; the next access to P after
the call in the block is a STORE.  (The optimizer kept X in a temporary across a call that receives
&X: any source store between that load and the call has been dropped.)  A load and the call coming
from the same source line (`!dbg` line) is reported as SAMESTMT (normally legal: X = X + f(X)).
Usage: gpuir_heldacross.py file.gpu [...]
"""
import re, sys


def main():
    for path in sys.argv[1:]:
        txt = open(path, errors='replace').read()
        # debug line table: !N = !DILocation(line: L, ...)
        dl = {m.group(1): int(m.group(2)) for m in re.finditer(r'^!(\d+) = !DILocation\(line: (\d+)', txt, re.M)}
        for fm in re.finditer(r'^define[^\n]*@([\w$.]+)\(.*?\n\}', txt, re.M | re.S):
            fname = fm.group(1)
            body = fm.group(0).split('\n')
            alias = {}
            events = []

            def base(v):
                while v in alias:
                    v = alias[v]
                return v
            for l in body:
                l = l.strip()
                if re.match(r'^[\w.$]+:', l) or l.startswith('br ') or l.startswith('ret '):
                    events.append(('bb',))
                    continue
                dbg = re.search(r'!dbg !(\d+)', l)
                line = dl.get(dbg.group(1), 0) if dbg else 0
                m = re.match(r'(%[\w.$]+) = bitcast \S+ (%[\w.$]+) to', l)
                if m:
                    alias[m.group(1)] = m.group(2)
                    continue
                m = re.match(r'(%[\w.$]+) = getelementptr i8, i8\* (%[\w.$]+), i64 0\b', l)
                if m:
                    alias[m.group(1)] = m.group(2)
                    continue
                m = re.match(r'(%[\w.$]+) = load [^,]+, [^ ]+ (%[\w.$]+)', l)
                if m:
                    events.append(('ld', base(m.group(2)), line))
                    continue
                m = re.match(r'store [^,]+, [^ ]+ (%[\w.$]+)', l)
                if m:
                    events.append(('st', base(m.group(1)), line))
                    continue
                m = re.search(r'call [^@]*@([\w$.]+)\((.*)\)', l)
                if m and not m.group(1).startswith('llvm.') and not m.group(1).startswith('__nv_'):
                    args = [base(a.split()[-1]) for a in re.findall(r'i8\* (?:noalias )?(%[\w.$]+)', m.group(2))]
                    events.append(('call', m.group(1), args, line))
            for k, ev in enumerate(events):
                if ev[0] != 'call':
                    continue
                for p in set(ev[2]):
                    prev = nxt = None
                    for e in reversed(events[:k]):
                        if e[0] == 'bb':
                            break
                        if e[0] in ('ld', 'st') and e[1] == p:
                            prev = e
                            break
                    for e in events[k + 1:]:
                        if e[0] == 'bb':
                            break
                        if e[0] in ('ld', 'st') and e[1] == p:
                            nxt = e
                            break
                    if prev and nxt and prev[0] == 'ld' and nxt[0] == 'st':
                        tag = 'SAMESTMT' if prev[2] == ev[3] else 'HELD'
                        print(f'{tag}\t{path}\t{fname}\tld_line={prev[2]}\tcall_line={ev[3]}\tst_line={nxt[2]}\t{ev[1]}\t{p}')


if __name__ == '__main__':
    main()
