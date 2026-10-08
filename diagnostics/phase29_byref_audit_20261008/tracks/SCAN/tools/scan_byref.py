#!/usr/bin/env python3
"""scan_byref.py - find device-code sites matching the NVHPC 25.9 lost-store trigger (phase 29, track SCAN).

Trigger (BUG.md section 2): inside ONE basic block of device code
    S1: store to X            (X not a local scalar)
    C : a call that can read/write X (X by reference, whole array of X, a parent derived-type object
        of X, or the callee (transitively) references X's module variable)
    S2: another store to X     (C may sit in the RHS of S2)
=> S1 is lost on the GPU.

Device code = bodies of procedures carrying `!$acc routine`, plus statements inside OpenACC compute
constructs (parallel/kernels/serial, combined `... loop` -> the following DO construct).

Usage: scan_byref.py [--tsv out.tsv] <tree root> [subdirs...]
Prints one line per candidate: kind  file:S1line  file:Cline  file:S2line  unit  callee  arg  X
"""
import os, re, sys, argparse
from collections import defaultdict

TYPE_RE = r'(?:real|integer|logical|complex|double\s*precision|character|type|class|doubleprecision)'
UNIT_RE = re.compile(r'^(?:(?:pure|elemental|recursive|impure|module|attributes\([^)]*\))\s+|' + TYPE_RE +
                     r'\s*(?:\*\s*\d+|\((?:[^()]|\([^()]*\))*\))?\s+)*(subroutine|function)\s+(\w+)\s*(?:\(([^)]*)\))?', re.I)
END_UNIT_RE = re.compile(r'^end\s*(subroutine|function|program)\b|^end$', re.I)
MODULE_RE = re.compile(r'^module\s+(\w+)\s*$', re.I)
DECL_RE = re.compile(r'^' + TYPE_RE + r'\b', re.I)
KEYWORDS = set('''if then else elseif endif end do enddo while select case default call return goto go to cycle exit
stop continue where elsewhere endwhere forall endforall associate block contains use implicit none
intent in out inout value dimension parameter save allocatable pointer target optional private public
real integer logical complex character type class kind len print write read open close allocate deallocate
nullify format data common equivalence external intrinsic module procedure interface endselect not and or
eqv neqv true false result recursive pure elemental function subroutine'''.split())


def strip_comment(line):
    """remove a trailing ! comment (outside quotes); keep !$acc directives intact by caller."""
    q = None
    for i, ch in enumerate(line):
        if q:
            if ch == q:
                q = None
        elif ch in ('"', "'"):
            q = ch
        elif ch == '!':
            return line[:i]
    return line


def logical_lines(path):
    """yield (lineno, text, is_directive) for each logical statement (continuations joined, ';' split)."""
    with open(path, errors='replace') as f:
        raw = f.read().split('\n')
    i = 0
    n = len(raw)
    while i < n:
        line = raw[i]
        s = line.strip()
        start = i + 1
        if not s or s.startswith('#'):
            i += 1
            continue
        low = s.lower()
        if low.startswith('!$acc'):
            text = s[5:].strip()
            while text.endswith('&') and i + 1 < n:
                i += 1
                nxt = raw[i].strip()
                if nxt.lower().startswith('!$acc'):
                    nxt = nxt[5:].strip()
                if nxt.startswith('&'):
                    nxt = nxt[1:]
                text = text[:-1] + ' ' + nxt
            yield start, text, True
            i += 1
            continue
        if s.startswith('!') or (len(line) > 0 and line[0] in 'cC*' and not path.lower().endswith(('.f90',)) and False):
            i += 1
            continue
        text = strip_comment(line).rstrip()
        while text.rstrip().endswith('&') and i + 1 < n:
            i += 1
            nxt = raw[i]
            ns = nxt.strip()
            if not ns or ns.startswith('!') or ns.startswith('#'):
                text = text.rstrip()  # keep the & and look at the next line
                continue
            nxt = strip_comment(nxt).strip()
            if nxt.startswith('&'):
                nxt = nxt[1:]
            text = text.rstrip()[:-1] + ' ' + nxt
        i += 1
        for part in split_semicolons(text):
            if part.strip():
                yield start, part.strip(), False


def split_semicolons(text):
    out, depth, q, cur = [], 0, None, ''
    for ch in text:
        if q:
            cur += ch
            if ch == q:
                q = None
            continue
        if ch in ('"', "'"):
            q = ch
        elif ch == '(':
            depth += 1
        elif ch == ')':
            depth -= 1
        elif ch == ';' and depth == 0:
            out.append(cur)
            cur = ''
            continue
        cur += ch
    out.append(cur)
    return out


def norm(e):
    return re.sub(r'\s+', '', e).lower()


def match_paren(s, i):
    """s[i]=='(' -> index of matching ')'"""
    depth = 0
    q = None
    for k in range(i, len(s)):
        ch = s[k]
        if q:
            if ch == q:
                q = None
            continue
        if ch in ('"', "'"):
            q = ch
        elif ch == '(':
            depth += 1
        elif ch == ')':
            depth -= 1
            if depth == 0:
                return k
    return len(s) - 1


def split_args(s):
    out, depth, q, cur = [], 0, None, ''
    for ch in s:
        if q:
            cur += ch
            if ch == q:
                q = None
            continue
        if ch in ('"', "'"):
            q = ch
        elif ch in '([':
            depth += 1
        elif ch in ')]':
            depth -= 1
        elif ch == ',' and depth == 0:
            out.append(cur.strip())
            cur = ''
            continue
        cur += ch
    if cur.strip():
        out.append(cur.strip())
    return out


def top_assign(stmt):
    """return (lhs, rhs) if stmt is an assignment, else None"""
    depth = 0
    q = None
    for k, ch in enumerate(stmt):
        if q:
            if ch == q:
                q = None
            continue
        if ch in ('"', "'"):
            q = ch
        elif ch == '(':
            depth += 1
        elif ch == ')':
            depth -= 1
        elif ch == '=' and depth == 0:
            prev = stmt[k - 1] if k else ''
            nxt = stmt[k + 1] if k + 1 < len(stmt) else ''
            if prev in '=<>/' or nxt in '=>':
                return None
            lhs = stmt[:k].strip()
            if re.match(r'^[a-z_]\w*(\s*%\s*\w+)*\s*(\((.*)\))?(\s*%\s*\w+(\s*\(.*\))?)*$', lhs, re.I | re.S):
                if lhs.split('(')[0].strip().lower() in ('if', 'do', 'where', 'forall', 'while'):
                    return None
                return lhs, stmt[k + 1:].strip()
            return None
    return None


class Unit:
    def __init__(self, name, kind, args, path, line, module):
        self.name = name.lower()
        self.kind = kind
        self.args = [a.strip().lower() for a in args.split(',')] if args else []
        self.path = path
        self.line = line
        self.module = module
        self.decl = {}          # name -> dict(dim=bool, value=bool)
        self.stmts = []         # (lineno, text, is_dir)
        self.device = False
        self.idents = set()
        self.parent = None


def parse_file(path):
    units = []
    modvars = {}   # module-scope declared names -> dim
    stack = []
    module = None
    in_iface = 0
    for ln, text, isdir in logical_lines(path):
        low = text.lower()
        if isdir:
            if stack:
                stack[-1].stmts.append((ln, text, True))
                if re.match(r'routine\b', low):
                    stack[-1].device = True
            continue
        if re.match(r'^(abstract\s+)?interface\b', low):
            in_iface += 1
            continue
        if re.match(r'^end\s*interface\b', low):
            in_iface -= 1
            continue
        if in_iface:
            continue
        m = MODULE_RE.match(low)
        if m and not low.startswith('module procedure'):
            module = m.group(1)
            continue
        if re.match(r'^end\s*module\b', low):
            module = None
            continue
        mp = re.match(r'^program\s+(\w+)', low)
        if mp:
            u = Unit(mp.group(1), 'program', '', path, ln, module)
            stack.append(u); units.append(u)
            continue
        m = UNIT_RE.match(text)
        if m and not low.startswith('end'):
            u = Unit(m.group(2), m.group(1).lower(), m.group(3), path, ln, module)
            if stack:
                u.parent = stack[-1]
            stack.append(u)
            units.append(u)
            continue
        if END_UNIT_RE.match(low.strip()):
            if stack:
                stack.pop()
            continue
        if stack:
            stack[-1].stmts.append((ln, text, False))
        elif module and DECL_RE.match(low):
            for nm, info in parse_decl(text).items():
                modvars[nm] = info
    for u in units:
        for ln, text, isdir in u.stmts:
            if not isdir and DECL_RE.match(text.lower()) and '::' in text or (not isdir and re.match(TYPE_RE + r'\s+\w', text, re.I) and not top_assign(text) and not UNIT_RE.match(text)):
                if DECL_RE.match(text.lower()):
                    u.decl.update(parse_decl(text))
            elif not isdir and re.match(r'^dimension\b', text, re.I):
                for e in split_args(text[9:].replace('::', '')):
                    nm = re.match(r'(\w+)', e)
                    if nm:
                        u.decl.setdefault(nm.group(1).lower(), {}).update(dim=True)
            if not isdir:
                u.idents.update(w.lower() for w in re.findall(r'[A-Za-z_]\w*', text))
    return units, modvars


def parse_decl(text):
    out = {}
    if '::' in text:
        attrs, ents = text.split('::', 1)
    else:
        m = re.match(TYPE_RE + r'\s*(?:\*\s*\d+|\((?:[^()]|\([^()]*\))*\))?', text, re.I)
        attrs, ents = text[:m.end()], text[m.end():]
    al = attrs.lower()
    dim_attr = 'dimension' in al
    value = re.search(r'\bvalue\b', al) is not None
    param = 'parameter' in al
    for e in split_args(ents):
        e2 = e.split('=')[0].strip()
        mm = re.match(r'(\w+)\s*(\()?', e2)
        if not mm:
            continue
        out[mm.group(1).lower()] = dict(dim=dim_attr or bool(mm.group(2)), value=value, param=param)
    return out


CTRL_RE = re.compile(r'^(\d+\s+)?(\w+\s*:(?!:)\s*)?(if\s*\(.*\)\s*then$|else\b|elseif\b|else\s+if\b|end\s*if\b|endif\b|do\b|end\s*do\b|enddo\b|'
                     r'select\b|case\b|end\s*select\b|endselect\b|where\s*\(.*\)$|elsewhere\b|end\s*where\b|'
                     r'go\s*to\b|cycle\b|exit\b|return\b|stop\b|continue\b|block\b|end\s*block\b|associate\b|end\s*associate\b|'
                     r'forall\b|end\s*forall\b|do\s*while\b)', re.I)


def device_blocks(u):
    """yield basic blocks (list of (lineno, text)) of device statements of unit u"""
    blocks = []
    cur = []
    in_region = 0          # explicit parallel/kernels/serial ... end region depth
    pend_loop = False      # combined construct waiting for its DO
    do_depth = None        # depth counter for a combined-construct DO
    lbl_end = None
    depth = 0

    def flush():
        nonlocal cur
        if cur:
            blocks.append(cur)
        cur = []

    for ln, text, isdir in u.stmts:
        low = text.lower().strip()
        if isdir:
            flush()
            m = re.match(r'(parallel|kernels|serial)\b(.*)', low)
            if m:
                if re.search(r'\bloop\b', m.group(2)) or re.match(r'\s*loop\b', m.group(2)):
                    if in_region == 0:
                        pend_loop = True
                else:
                    in_region += 1
            elif re.match(r'end\s*(parallel|kernels|serial)\b', low):
                in_region = max(0, in_region - 1)
            continue
        if DECL_RE.match(low) and '::' in low:
            continue
        is_do = re.match(r'^(\d+\s+)?(\w+\s*:\s*)?do\b', low) is not None
        is_enddo = re.match(r'^(\d+\s+)?end\s*do\b|^(\d+\s+)?enddo\b', low) is not None
        if pend_loop and is_do:
            pend_loop = False
            do_depth = 0
            mlab = re.match(r'^(?:\w+\s*:\s*)?do\s+(\d+)', low)
            lbl_end = mlab.group(1) if mlab else None
        active = u.device or in_region > 0 or do_depth is not None
        if do_depth is not None:
            if is_do:
                do_depth += 1
            if is_enddo:
                do_depth -= 1
            if lbl_end and re.match(r'^' + lbl_end + r'\s', low):
                do_depth = 0 if do_depth > 0 else do_depth
                do_depth -= 1 if do_depth == 0 else 0
        if CTRL_RE.match(low) or re.match(r'^\d+\s', low):
            flush()
            if do_depth is not None and do_depth <= 0 and (is_enddo or (lbl_end and re.match(r'^' + lbl_end + r'\s', low))):
                do_depth = None
                lbl_end = None
            continue
        m = re.match(r'^if\s*\(', low)
        if m and LOOSE:
            # loose mode: a one-line IF does not end the block; its statement is kept as a conditional
            # statement (calls count, its store never counts as S1/S2)
            k = match_paren(text, text.index('('))
            inner = text[k + 1:].strip()
            if active and inner:
                cur.append((ln, '__COND__' + inner))
            continue
        if m:
            # one-line IF: its statement is an isolated block
            flush()
            k = match_paren(text, text.index('('))
            inner = text[k + 1:].strip()
            if active and inner:
                blocks.append([(ln, inner)])
            continue
        if active:
            cur.append((ln, text))
    flush()
    return blocks


class Registry:
    def __init__(self):
        self.procs = defaultdict(list)   # name -> [Unit]
        self.modvars = {}                # name -> info (union over modules)
        self.closure_cache = {}

    def add(self, units, modvars):
        for u in units:
            self.procs[u.name].append(u)
        for k, v in modvars.items():
            self.modvars[k] = v

    def is_value(self, callee, pos, kw):
        defs = self.procs.get(callee, [])
        if not defs:
            return False
        for d in defs:
            if kw:
                nm = kw
            else:
                if pos >= len(d.args):
                    return False
                nm = d.args[pos]
            info = d.decl.get(nm)
            if not info or not info.get('value'):
                return False
        return True

    def closure(self, name, depth=0, seen=None):
        """identifiers referenced by procedure `name` and its callees (transitive)"""
        if name in self.closure_cache:
            return self.closure_cache[name]
        if seen is None:
            seen = set()
        if name in seen:
            return set()
        seen.add(name)
        ids = set()
        for d in self.procs.get(name, []):
            local = set(d.decl) | set(d.args)
            ids |= {i for i in d.idents if i not in local}
            for i in list(d.idents):
                if i in self.procs and i != name:
                    ids |= self.closure(i, depth + 1, seen)
        self.closure_cache[name] = ids
        return ids


def find_calls(text, u, reg, is_call_stmt=False):
    """return list of (callee, [args]) for user procedure references in text"""
    calls = []
    low = text
    if is_call_stmt:
        m = re.match(r'^call\s+(\w+)\s*(\()?', text, re.I)
        if m:
            nm = m.group(1).lower()
            args = []
            if m.group(2):
                k = match_paren(text, m.end() - 1)
                inner = text[m.end():k]
                args = split_args(inner)
                for a in args:
                    calls += find_calls(a, u, reg)
            calls.insert(0, (nm, args))
            return calls
    for m in re.finditer(r'(?<![%\w])([A-Za-z_]\w*)\s*\(', low):
        nm = m.group(1).lower()
        if nm in KEYWORDS:
            continue
        if nm not in reg.procs:
            continue
        if nm in u.decl and u.decl[nm].get('dim'):
            continue
        if nm in u.args and nm not in reg.procs:
            continue
        k = match_paren(low, m.end() - 1)
        args = split_args(low[m.end():k])
        calls.append((nm, args))
    return calls


def base_of(x):
    """'a%b(i,k)%c(j)' -> ('a%b(i,k)%c', 'a') ; returns (array-base text, first identifier)"""
    xn = norm(x)
    m = re.match(r'^(.*?)(\([^()]*(?:\([^()]*\)[^()]*)*\))?$', xn)
    arr = m.group(1) if m else xn
    first = re.match(r'[a-z_]\w*', xn).group(0)
    return arr, first


def classify_target(x, u, reg):
    """return storage class of X: 'localscalar', 'local', 'dummy', 'module'"""
    _, first = base_of(x)
    if first in u.args:
        return 'dummy'
    # host association for contained procedures
    uu = u
    while uu is not None:
        if first in uu.decl and not uu.decl[first].get('param'):
            if uu is u:
                if '%' in norm(x) or uu.decl[first].get('dim') or '(' in norm(x):
                    return 'local'
                return 'localscalar'
            return 'host'
        if first in uu.args and uu is not u:
            return 'host'
        uu = uu.parent
    return 'module'


DESIG_RE = re.compile(r'^[a-z_]\w*(\([^=]*\))?(%[a-z_]\w*(\([^=]*\))?)*$')


def reads_x(rec, xn):
    """True if the statement reads X directly (not only as an exact call argument)"""
    _, lhs, calls, text = rec
    asg = top_assign(text)
    t = norm(asg[1]) if asg else norm(text)
    n = len(re.findall(r'(?<![\w%])' + re.escape(xn) + r'(?![\w(])', t))
    for callee, args in calls:
        n -= sum(1 for a in args if norm(a) == xn)
    return n > 0


def touches(x, xcls, callee, args, reg):
    """how a call (callee, args) can access X; returns (kind, arg) or None"""
    xn = norm(x)
    arr, first = base_of(x)
    res = None
    for pos, a in enumerate(args):
        kw = None
        an = norm(a)
        mk = re.match(r'^([a-z_]\w*)=(?!=)(.*)$', an)
        if mk:
            kw, an = mk.group(1), mk.group(2)
        if not DESIG_RE.match(an):
            continue            # expression / parenthesised argument -> passed as a temporary
        if an == xn:
            if reg.is_value(callee, pos, kw):
                return ('value-safe', a)
            return ('elem', a)
        if an == arr and arr != xn:
            res = res or (('whole-array-local' if xcls == 'local' else 'whole-array'), a)
        elif '%' in xn and (xn.startswith(an + '%') or arr.startswith(an + '%')):
            res = res or ('parent-object', a)
        elif an.startswith(arr + '(') and arr != xn:
            if ':' in an:
                res = res or ('section', a)
            elif not reg.is_value(callee, pos, kw):
                res = res or ('same-array-other-index', a)
    if res:
        return res
    if xcls in ('module', 'host'):
        if first in reg.closure(callee):
            return ('callee-references-module-var', first)
    return None


PAIRS = False
LOOSE = False


def scan_unit(u, reg, out):
    for blk in device_blocks(u):
        recs = []
        for ln, text in blk:
            cond = text.startswith('__COND__')
            if cond:
                text = text[8:]
                recs.append((ln, None, find_calls(text, u, reg, text.lower().startswith('call')), text))
                continue
            low = text.lower()
            if re.match(r'^call\b', low):
                recs.append((ln, None, find_calls(text, u, reg, True), text))
                continue
            asg = top_assign(text)
            if asg:
                lhs, rhs = asg
                calls = find_calls(rhs, u, reg)
                # subscripts of lhs may contain calls
                if '(' in lhs:
                    calls += find_calls(lhs[lhs.index('('):], u, reg)
                recs.append((ln, lhs, calls, text))
            else:
                recs.append((ln, None, find_calls(text, u, reg), text))
        for i, (l1, x, _, _) in enumerate(recs):
            if not x:
                continue
            xcls = classify_target(x, u, reg)
            if xcls == 'localscalar':
                continue
            xn = norm(x)
            if ':' in xn:
                continue
            hit = None
            for j in range(i + 1, len(recs)):
                lj, xj, callsj, _ = recs[j]
                if hit is None:
                    for callee, args in callsj:
                        t = touches(x, xcls, callee, args, reg)
                        if t and t[0] != 'value-safe':
                            hit = (lj, callee, t)
                            break
                if hit is not None and xj is not None and norm(xj) == xn:
                    loaded = any(reads_x(r, xn) for r in recs[:j + 1])
                    out.append(dict(kind=hit[2][0] + ('' if loaded else '-noload'), path=u.path, s1=l1, c=hit[0], s2=lj, unit=u.name,
                                    callee=hit[1], arg=hit[2][1], x=x, xcls=xcls, device=('implicit' if getattr(u, 'implicit', False) else 'routine') if u.device else 'construct'))
                    break
                if xj is not None and norm(xj) == xn and hit is None:
                    break   # a new S1 starts at j
            else:
                if hit is not None and PAIRS:
                    out.append(dict(kind='PAIR-' + hit[2][0], path=u.path, s1=l1, c=hit[0], s2=0, unit=u.name,
                                    callee=hit[1], arg=hit[2][1], x=x, xcls=xcls, device=('implicit' if getattr(u, 'implicit', False) else 'routine') if u.device else 'construct'))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('root')
    ap.add_argument('files', nargs='*')
    ap.add_argument('--tsv')
    ap.add_argument('--loose', action='store_true', help='one-line IF statements do not end a basic block')
    ap.add_argument('--pairs', action='store_true', help='also list S1 -> call pairs with no S2 (diagnostic)')
    ns = ap.parse_args()
    global PAIRS, LOOSE
    PAIRS = ns.pairs
    LOOSE = ns.loose
    reg = Registry()
    parsed = []
    paths = []
    for f in ns.files:
        p = os.path.join(ns.root, f)
        paths.append(p)
    for p in paths:
        units, modvars = parse_file(p)
        reg.add(units, modvars)
        parsed.append(units)
    # procedures called from device code are device code too (implicit acc routine)
    changed = True
    while changed:
        changed = False
        for units in parsed:
            for u in units:
                if not (u.device or device_blocks(u)):
                    continue
                for blk in device_blocks(u):
                    for ln, text in blk:
                        t = text[8:] if text.startswith('__COND__') else text
                        for callee, _ in find_calls(t, u, reg, t.lower().startswith('call')):
                            for d in reg.procs.get(callee, []):
                                if not d.device:
                                    d.device = True
                                    d.implicit = True
                                    changed = True
    out = []
    for units in parsed:
        for u in units:
            scan_unit(u, reg, out)
    rows = []
    for r in out:
        rel = os.path.relpath(r['path'], ns.root)
        rows.append('\t'.join([r['kind'], f"{rel}:{r['s1']}", f"{rel}:{r['c']}", f"{rel}:{r['s2']}", r['unit'],
                               r['device'], r['callee'], r['arg'], r['x'], r['xcls']]))
    hdr = 'kind\tS1\tcall\tS2\tunit\tdevice\tcallee\targ\tX\tXclass'
    if ns.tsv:
        with open(ns.tsv, 'w') as f:
            f.write(hdr + '\n' + '\n'.join(rows) + '\n')
    print(hdr)
    print('\n'.join(rows))
    print(f'# {len(rows)} candidates', file=sys.stderr)


if __name__ == '__main__':
    main()
