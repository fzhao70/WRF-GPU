#!/usr/bin/env python3
"""ptx_heldacross.py - binary-side check for the lost-store defect (phase 29, track SCAN).

Signature in a PTX .func/.entry: a call receives pointer P as a parameter, the last memory access to
the address P before the call is a LOAD (so any store the source made between that load and the call
is missing), and the next memory access to P after the call is a STORE (the value was held in a
register across the call instead of being reloaded).  NVHPC normally reloads after a call that
receives &X (tests A02/A05/F02/F05), so this pattern marks the promoted-store defect.

Addresses are tracked symbolically through add/mov/cvta chains: (base register, constant offset).
Usage: ptx_heldacross.py file.ptx [...]   -> one line per hit: file  function  call#  callee  param
"""
import re, sys

FUNC_RE = re.compile(r'^\.(?:visible\s+|weak\s+|extern\s+)*\.(?:func|entry)\s+(?:\([^)]*\)\s*)?([\w$]+)\s*\(', re.M)


def funcs(txt):
    for m in FUNC_RE.finditer(txt):
        start = txt.find('{', m.end())
        if start < 0:
            continue
        # skip declarations without body (.extern ... ;)
        hdr_end = txt.find(')', m.end())
        semi = txt.find(';', hdr_end)
        if 0 <= semi < start and txt[hdr_end:semi].strip(' \n\t)') == '':
            continue
        depth = 0
        for k in range(start, len(txt)):
            if txt[k] == '{':
                depth += 1
            elif txt[k] == '}':
                depth -= 1
                if depth == 0:
                    yield m.group(1), txt[start:k + 1]
                    break


def analyse(name, body):
    sym = {}   # reg -> (base, off)

    def addr(reg, off=0):
        if reg == '%SPL':
            reg = '%SP'      # local window and generic stack pointer address the same frame
        b, o = sym.get(reg, (reg, 0))
        return (b, o + off)

    events = []   # ('ld'|'st', addr) or ('call', callee, [addrs])
    lines = [l.strip() for l in body.split('\n')]
    i = 0
    params = {}
    cur_line = 0
    while i < len(lines):
        l = lines[i]
        ml = re.match(r'\.loc\s+\d+\s+(\d+)', l)
        if ml:
            cur_line = int(ml.group(1))
            i += 1
            continue
        if not l or l.startswith('//'):
            i += 1
            continue
        m = re.match(r'(?:add|sub)\.(?:s|u)64\s+(%rd\d+),\s*(%rd\d+|%SP|%SPL),\s*(-?\d+);', l)
        if m:
            d, s, c = m.groups()
            c = int(c) if l.startswith('add') else -int(c)
            sym[d] = addr(s, c)
            i += 1
            continue
        m = re.match(r'or\.b64\s+(%rd\d+),\s*(%rd\d+|%SP|%SPL),\s*(\d+);', l)
        if m:
            sym[m.group(1)] = addr(m.group(2), int(m.group(3)))
            i += 1
            continue
        m = re.match(r'mov\.(?:u|b)64\s+(%rd\d+),\s*(%rd\d+|%SP|%SPL);', l) or re.match(r'cvta\.(?:to\.)?\w+\.u64\s+(%rd\d+),\s*(%rd\d+|%SP|%SPL);', l)
        if m:
            sym[m.group(1)] = addr(m.group(2))
            i += 1
            continue
        if re.match(r'(?:\w+\.)*(?:s|u|b)64\s+(%rd\d+),', l) and not re.match(r'(ld|st)\.', l):
            # any other definition of a 64-bit register: fresh base
            m = re.match(r'[\w.]+\s+(%rd\d+),', l)
            if m:
                sym.pop(m.group(1), None)
        m = re.match(r'st\.param\.b64\s+\[(param\d+)(?:\+0)?\],\s*(%rd\d+);', l)
        if m:
            params[m.group(1)] = addr(m.group(2))
            i += 1
            continue
        m = re.match(r'call(?:\.uni)?(\s|$)', l)
        if m:
            callee = lines[i + 1].strip().rstrip(',') if i + 1 < len(lines) else '?'
            events.append(('call', callee, list(params.values()), cur_line))
            params = {}
            i += 1
            continue
        m = re.match(r'(ld|st)\.(?:global\.|local\.|shared\.)?(?:volatile\.)?(?:v([24])\.)?[a-z]+(\d+)\s+(.*);', l)
        if m and '.param' not in l:
            op, vw, bits, rest = m.groups()
            mm = re.search(r'\[(%rd\d+|%SP|%SPL)(?:\+(-?\d+))?\]', rest)
            if mm:
                a0 = addr(mm.group(1), int(mm.group(2) or 0))
                for e in range(int(vw or 1)):
                    events.append((op, (a0[0], a0[1] + e * int(bits) // 8), cur_line))
        if re.match(r'(?:@%p\d+\s+)?bra|ret;|\$L__\w+:|^\w+:', l):
            events.append(('bb',))
        i += 1
    hits = []
    for k, ev in enumerate(events):
        if ev[0] != 'call':
            continue
        for p in ev[2]:
            prev = None
            for e in reversed(events[:k]):
                if e[0] == 'bb':
                    break
                if e[0] in ('ld', 'st') and e[1] == p:
                    prev = e[0]
                    prevline = e[2]
                    break
                if e[0] == 'call' and p in e[2]:
                    continue
            nxt = None
            for e in events[k + 1:]:
                if e[0] == 'bb':
                    break
                if e[0] in ('ld', 'st') and e[1] == p:
                    nxt = e[0]
                    break
                if e[0] == 'call' and p in e[2]:
                    continue
            if p[0] == '%SP' and not any((e[0] == 'st' and e[1] == p) or (e[0] == 'call' and p in e[2]) for e in events[:k]):
                hits.append((k, ev[1], p, -1, ev[3], ev[2].index(p)))
                continue
            if prev == 'ld' and nxt == 'st':
                hits.append((k, ev[1], p, prevline, ev[3], ev[2].index(p)))
    return hits


def main():
    for f in sys.argv[1:]:
        txt = open(f, errors='replace').read()
        for name, body in funcs(txt):
            for k, callee, p, ldl, cl, pos in analyse(name, body):
                tag = 'NOSTORE_LOCAL' if ldl == -1 else ('SAMESTMT' if ldl == cl else 'HELD')
                print(f'{tag}\t{f}\t{name}\tld_line={ldl}\tcall_line={cl}\t{callee}\t{p[0]}{p[1]:+d}\targpos={pos}')


if __name__ == '__main__':
    main()
