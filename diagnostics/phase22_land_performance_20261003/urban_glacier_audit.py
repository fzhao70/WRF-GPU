#!/usr/bin/env python3
"""Static urban/glacier port audit. Python 3 stdlib only; does not build WRF.

The call graph resolves USE ONLY imports, CALLs, and imported function
expressions. Data/type imports are not calls. In particular, the existing
NoahmpStatusHostReport is a host entry point, not a glacier callee.
Physics comparisons normalize only SoA addressing, device scratch storage,
status reporting, and branches excluded by the unchanged capability envelope.
They do not establish binary or numerical equivalence; that needs the batch run.
"""

from collections import Counter, deque
from dataclasses import dataclass, field
import difflib
import filecmp
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
REFERENCE = Path('/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/'
                 'phase21_1km_scaling_20260930/combo/tree/WRFV4.8.0/phys/noahmp')
OUT = ROOT / 'urban_glacier_audit'
DRIVER = 'drivers/wrf/NoahmpGpuDriverMod.F90'
PAYLOAD = 'drivers/wrf/GpuC4ParameterTypeMod.F90'
NEW_FIELDS = {'isurban_table', 'urbtype_beg', 'albice_table'}
REMOVED_RETURNS = {
    '    if (has_urban .eqv. .true.) return ! control: urban_column',
    '    if (has_glacier .eqv. .true.) return ! control: glacier_column',
    '    if (has_urban .neqv. .false.) return ! envelope: domain.has_urban',
    '    if (has_glacier .neqv. .false.) return ! envelope: domain.has_glacier',
}
LOG = []
RESULTS = []


def emit(s=''):
    LOG.append(s)
    print(s, flush=True)


def check(label, fn):
    try:
        detail = fn()
        RESULTS.append('PASS ' + label + ': ' + str(detail))
    except (AssertionError, ValueError, KeyError) as exc:
        RESULTS.append('FAIL ' + label + ': ' + str(exc))


def need(test, message):
    if not test:
        raise AssertionError(message)


def read(path, base=ROOT):
    return (base / path).read_text()


def uncomment(line):
    """Respect Fortran strings (including doubled quote escapes)."""
    return re.split(r"!(?=(?:[^'\"]|'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\")*$)", line, 1)[0]


def statements(text):
    """Return (first physical line, last physical line, logical statement)."""
    result, pending, start = [], '', 0
    for n, line in enumerate(text.splitlines(), 1):
        code = uncomment(line).strip()
        if not code:
            continue
        if not pending:
            start = n
        pending += ' ' + code.lstrip('&').rstrip('&').strip()
        if not code.endswith('&'):
            result.append((start, n, pending.strip()))
            pending = ''
    need(not pending, 'unterminated continuation')
    return result


def compact(s):
    return re.sub(r'\s+', '', s).lower()


def code(text):
    return [compact(s) for _, _, s in statements(text)]


def host_form(s):
    s = compact(s)
    s = s.replace('(noahmp%config%domain%columnindex)', '')
    s = s.replace('(soa_icol_)', '').replace('(soa_icol_,', '(')
    s = re.sub(r'(config|water|energy|biochem)_soa%', r'noahmp%\1%', s)
    s = s.replace('forcing_soa%', 'noahmp%forcing%')
    s = s.replace('parameters%', 'noahmpio%')
    # Whole arrays and explicit full sections denote the same column elements.
    s = re.sub(r'(?<!dimension)\((?::|:,:)\)', '', s)
    return s


def if_end(items, start):
    depth = 0
    for i in range(start, len(items)):
        s = items[i]
        if s.startswith('if(') and s.endswith('then'):
            depth += 1
        elif s == 'endif':
            depth -= 1
            if depth == 0:
                return i
    raise AssertionError('unclosed IF: ' + items[start])


def filter_conditions(items, predicate):
    """Remove a false branch; unwrap the ELSE, when one exists."""
    result, i = [], 0
    while i < len(items):
        s = items[i]
        if s.startswith('if(') and predicate(s):
            if s.endswith('then'):
                end = if_end(items, i)
                depth, alternate = 0, None
                for j in range(i + 1, end):
                    t = items[j]
                    if t.startswith('if(') and t.endswith('then'):
                        depth += 1
                    elif t == 'endif':
                        depth -= 1
                    elif depth == 0 and t == 'else':
                        alternate = j
                if alternate is not None:
                    result.extend(filter_conditions(items[alternate + 1:end], predicate))
                i = end + 1
            else:
                i += 1
        else:
            result.append(s)
            i += 1
    return result


def no_hydro(items):
    result, active, stack = [], True, []
    for s in items:
        if s in ('#ifdefwrf_hydro', '#ifndefwrf_hydro'):
            stack.append((active, s == '#ifndefwrf_hydro'))
            active = active and stack[-1][1]
        elif s == '#else' and stack:
            parent, branch = stack[-1]
            active = parent and not branch
        elif s == '#endif' and stack:
            active = stack.pop()[0]
        elif active:
            result.append(s)
    need(not stack, 'unclosed WRF_HYDRO preprocessor block')
    return result


@dataclass
class Routine:
    module: str
    name: str
    display: str
    path: str
    first: int
    last: int
    text: str
    imports: dict = field(default_factory=dict)
    edges: list = field(default_factory=list)


class FortranIndex:
    def __init__(self, base):
        self.routines, self.modules, self.unresolved = {}, {}, []
        for folder in ('src', 'utility', 'drivers/wrf'):
            for p in sorted((base / folder).glob('*.F90')):
                self.parse(p.relative_to(base).as_posix(), p.read_text())

    def parse(self, path, text):
        module, imports, current = None, {}, None
        lines = text.splitlines()
        # The reference main has alternate profiled/unprofiled signatures.
        # Select the unprofiled declaration while retaining physical line numbers.
        selected, active, stack = [], True, []
        for line in lines:
            directive = line.strip()
            if directive == '#ifdef NOAHMP_PROFILE':
                stack.append(active)
                active = False
            elif directive == '#else' and stack:
                active = stack[-1] and not active
            elif directive == '#endif' and stack:
                active = stack.pop()
            selected.append(line if active and not (stack and directive.startswith('#')) else '')
        for first, last, raw in statements('\n'.join(selected)):
            s = raw.lower()
            m = re.match(r'module\s+(?!procedure\b)(\w+)$', s)
            if m:
                module, imports = m[1], {}
                self.modules[module] = path
            m = re.match(r'use\s+(\w+)\s*,\s*only\s*:\s*(.*)', s)
            if m:
                for name in m[2].split(','):
                    pair = name.strip().split('=>')
                    imports[pair[0].strip()] = (m[1], pair[-1].strip())
            m = re.match(r'(?:(?:pure|elemental|recursive|real(?:\([^)]*\))?|integer(?:\([^)]*\))?|logical)\s+)*'
                         r'(subroutine|function)\s+(\w+)\s*\(', s)
            if m:
                need(current is None, 'nested routine parser ambiguity in ' + path)
                current = (m[2], re.search(r'(?:subroutine|function)\s+(\w+)', raw, re.I)[1], first)
            if re.match(r'end\s*(subroutine|function)\b', s) and current:
                name, display, begin = current
                need(module, 'routine outside module: ' + path)
                key = (module, name)
                need(key not in self.routines, 'duplicate routine: ' + str(key))
                self.routines[key] = Routine(module, name, display, path, begin, last,
                                             '\n'.join(lines[begin - 1:last]), dict(imports))
                current = None

    def graph(self, root):
        seen, queue = set(), deque([root])
        while queue:
            key = queue.popleft()
            if key in seen:
                continue
            need(key in self.routines, 'unresolved root/callee: ' + str(key))
            seen.add(key)
            routine = self.routines[key]
            edges = []
            for _, _, raw in statements(routine.text):
                s = raw.lower()
                if re.match(r'\s*(end\s*)?(subroutine|function)\b', s):
                    continue
                calls = re.findall(r'\bcall\s+(\w+)\s*\(', s)
                # Imported/local function expressions, as well as CALL statements.
                expressions = re.findall(r'\b(\w+)\s*\(', s)
                for name in calls + expressions:
                    target = routine.imports.get(name, (routine.module, name))
                    if target in self.routines:
                        if target != key and target not in edges:
                            edges.append(target)
                    elif name in calls:
                        self.unresolved.append((routine.path, routine.display, name))
            routine.edges = edges
            queue.extend(edges)
        return seen


def physics_form(routine):
    """Compare executable physics without rewriting/reassociating expressions."""
    items = [host_form(s) for _, _, s in statements(routine.text)]
    items = no_hydro(items)
    items = filter_conditions(items, lambda s: bool(re.search(r'optsnowalbedo==[13]|optsnowcompaction==1', s)))
    result, status_call = [], False
    for s in items:
        if s.startswith('callnoahmpstatusset('):
            status_call = True
            continue
        if s == 'return' and status_call:
            status_call = False
            continue
        status_call = False
        if (s.startswith(('use', 'write(', 'print', 'stop', 'errorstop', 'deallocate(',
                          'callnoahmpstatusclear(', 'callnoahmpstatushostreport(')) or
                'allocated(' in s or 'if(noahmpstatusfailed(' in s or
                s.startswith('type(noahmp_status_type)') or
                s == 'integer::soa_icol_' or s.startswith('soa_icol_=')):
            continue
        s = s.replace(',column_status', '').replace(',status)', ')')
        s = s.replace(',allocatable', '')
        s = re.sub(r'dimension\([^)]*\)', 'dimension(*)', s)
        result.append(s)
    # Diagnostic-only IFs and conditional allocation blocks become empty.
    old = None
    while old != result:
        old = list(result)
        i = 0
        while i < len(result):
            if result[i].startswith('if(') and result[i].endswith('then'):
                end = if_end(result, i)
                if all(s == 'else' for s in result[i + 1:end]):
                    del result[i:end + 1]
                    continue
            i += 1
    return result


def compare_sequences(left, right, message):
    if left != right:
        delta = '\n'.join(difflib.unified_diff(left, right, fromfile='reference', tofile='current', n=2))
        raise AssertionError(message + '\n' + delta)


def a1():
    paths = set()
    for base in (ROOT, REFERENCE):
        for folder in ('src', 'utility', 'drivers/wrf'):
            paths.update(p.relative_to(base).as_posix() for p in (base / folder).glob('*.F90')
                         if not p.name.startswith(('Gpu', 'NoahmpGpu')))
    bad = [p for p in sorted(paths) if not (ROOT / p).is_file() or not (REFERENCE / p).is_file()
           or (ROOT / p).read_bytes() != (REFERENCE / p).read_bytes()]
    need(not bad, 'host file differences: ' + ', '.join(bad))
    return f'{len(paths)} upstream files byte-identical'


def capability(text):
    return re.search(r'  logical function NoahmpGpuCapable\(.*?  end function NoahmpGpuCapable', text, re.S)[0]


def a2():
    old, new = capability(read(DRIVER, REFERENCE)), capability(read(DRIVER))
    returns = lambda s: Counter(l for l in s.splitlines() if re.search(r'\breturn\b', uncomment(l), re.I))
    before, after = returns(old), returns(new)
    need(before - after == Counter(REMOVED_RETURNS) and not after - before,
         'capability RETURN changes differ from the four requested lines')
    need(new.splitlines() == [l for l in old.splitlines() if l not in REMOVED_RETURNS],
         'other capability statements changed')
    return 'exactly four urban/glacier returns removed; all other gates unchanged'


def a3():
    cfg = ''.join(code(read('drivers/wrf/GpuConfigVarInTransferMod.F90')))
    need('noahmpio%ivgtyp(i,j)==parameters%isurban_table' in cfg and
         'noahmpio%ivgtyp(i,j)>parameters%urbtype_beg' in cfg and
         'if(noahmpio%sf_urban_physics==0)then' in cfg and
         'config_soa%domain%vegtype(soa_icol_)=parameters%isurban_table' in cfg and
         'config_soa%domain%flagurban(soa_icol_)=.true.' in cfg, 'missing U1 treatment')
    eng = code(read('drivers/wrf/GpuEnergyVarInTransferMod.F90'))
    need('if(flagurban.eqv..true.)energy_soa%param%soilheatcapacity(soa_icol_)=3.0e6' in eng,
         'missing guarded U2 heat capacity')
    wat = code(read('drivers/wrf/GpuWaterVarInTransferMod.F90'))
    start = wat.index('if(flagurban.eqv..true.)then')
    expected = ['water_soa%param%' + name + '(soa_icol_,:)=' + value for name, value in
                [('soilmoisturesat', '0.45'), ('soilmoisturefieldcap', '0.42'),
                 ('soilmoisturewilt', '0.40'), ('soilmoisturedry', '0.40')]]
    need(wat[start + 1:start + 5] == expected and wat[start + 5] == 'endif', 'U3 all-layer values/guard')
    need(start < next(i for i, s in enumerate(wat) if s.startswith('water_soa%param%soilimpervfraccoeff')),
         'U3 must precede SoilImpervFracCoeff')
    need('config_soa%domain%flagurban(soa_icol_)=.false.' in code(read('src/GpuConfigVarInitMod.F90')),
         'urban flag default missing')
    return 'bulk urban mapping, 3.0e6 heat capacity, four all-layer moisture overrides'


def a4(index):
    r = index.routines[('noahmpgpudrivermod', 'noahmpgpudrivercolumn')]
    items = code(r.text)
    start = next(i for i, s in enumerate(items) if s.startswith('if(config_soa%domain%vegtype('))
    block = items[start:if_end(items, start) + 1]
    col = 'noahmp%config%domain%columnindex'
    expected = [f'if(config_soa%domain%vegtype({col})==config_soa%domain%indexicepoint({col}))then',
                f'config_soa%domain%indicatoricesfc({col})=-1',
                f'forcing_soa%temperaturesoilbottom({col})=min(forcing_soa%temperaturesoilbottom({col}),263.15)',
                'callnoahmpmainglacier(noahmp,column_status)', 'else',
                f'config_soa%domain%indicatoricesfc({col})=0', 'callnoahmpmain(noahmp,column_status)', 'endif']
    compare_sequences(expected, block, 'incorrect glacier/land split')
    need(items.index('callbiochemvarintransfer(noahmp,noahmpio,payload)') < start, 'split precedes in-transfers')
    gate = 'if(column_status%code/=noahmp_status_ok.or.column_status%severity/=noahmp_status_ok)return'
    need(items.index(gate) > start + len(block) - 1 and
         items.index(gate) < items.index('callconfigvarouttransfer(noahmp,noahmpio)'), 'status gate before output missing')
    return 'IndexIcePoint split, -1/0 indicators, 263.15 cap, status argument and replay gate'


def a5(index, reachable):
    need(not index.unresolved, 'unresolved calls: ' + str(index.unresolved))
    missing = []
    files = {index.routines[k].path for k in reachable}
    for k in reachable:
        r = index.routines[k]
        if not re.search(r'^\s*!\$acc\s+routine\s+seq\b', r.text, re.I | re.M):
            missing.append(r.path + ':' + str(r.first) + ' ' + r.display)
    need(not missing, 'missing routine seq: ' + ', '.join(missing))
    # Check all other routines in reached physics files too. The sole existing
    # host reporter lives beside the device status functions; prove it is neither
    # imported nor called by any reachable routine instead of marking it device.
    others = [(k, r) for k, r in index.routines.items() if r.path in files and k not in reachable]
    for k, r in others:
        if k == ('noahmpgpustatusmod', 'noahmpstatushostreport'):
            need(all(k not in index.routines[x].imports.values() for x in reachable),
                 'host reporter imported into glacier closure')
        else:
            need('!$acc routine seq' in r.text.lower(), 'unannotated helper in reached file: ' + r.display)
    return f'{len(reachable)} reachable routines in {len(files)} files are seq; host reporter unreachable'


def payload_fields():
    text = read(PAYLOAD).lower()
    body = re.search(r'type, public :: noahmp_c4_parameter_payload_type(.*?)end type', text, re.S)[1]
    fields = {}
    for line in body.splitlines():
        m = re.search(r'\b(real|integer).*?::\s*(\w+)(?:\(([^)]*)\))?', line)
        if m:
            size = 1
            if m[3]:
                for dim in m[3].split(','):
                    lo, hi = map(int, dim.split(':'))
                    size *= hi - lo + 1
            fields[m[2]] = (m[1], size)
    return fields


def a6():
    fields = payload_fields()
    c4 = ''.join(code(read(PAYLOAD)))
    pack = ''.join(code(read(DRIVER)))
    need(fields.get('isurban_table') == ('integer', 1) and fields.get('urbtype_beg') == ('integer', 1)
         and fields.get('albice_table') == ('real', 2), 'new payload fields have wrong type/shape')
    for name in NEW_FIELDS:
        for token in ('left%' + name, 'right%' + name, 'payload%' + name, 'candidate%' + name):
            need(token in c4, 'missing payload equality/checksum/mutation coverage: ' + token)
        need('payload%' + name + '=io%' + name in pack, 'missing pack: ' + name)
    counts = {'fields': len(fields), 'elements': sum(n for _, n in fields.values()),
              'real_elements': sum(n for k, n in fields.values() if k == 'real'),
              'integer_elements': sum(n for k, n in fields.values() if k == 'integer')}
    for name, count in counts.items():
        m = re.search(r'noahmp_c4_parameter_' + name + r'=(\d+)', c4)
        need(m and int(m[1]) == count, 'payload count mismatch: ' + name)
    mutations = re.findall(r'candidate%(\w+)(?:\([^)]*\))?=', c4)
    need(Counter(mutations) == Counter(fields.keys()), 'mutation self-test must cover each field exactly once')
    need('if(.not.allocated(io%albice_table))then' in pack and 'if(size(io%albice_table,1)<2)then' in pack,
         'missing glacier table allocation/size checks')
    return f'isurban_table, urbtype_beg, albice_table packed/compared/checksummed; {len(fields)} mutation cases'


def ordinary_projection(path, text):
    items = code(text)
    if path == DRIVER:
        items = [s for s in items if s not in
                 ('usenoahmpgpuforcingsoavartype,only:forcing_soa',
                  'usenoahmpgpumainglaciermod,only:noahmpmainglacier')]
        # Parameter additions are independently checked by A6; remove just the
        # three new copies and the two validation blocks when comparing paths.
        items = filter_conditions(items, lambda s: 'io%albice_table' in s)
        items = [s for s in items if not any(s.startswith('payload%' + f + '=') for f in NEW_FIELDS)]
        items = filter_conditions(items, lambda s: s.startswith('if(config_soa%domain%vegtype('))
        items = [s for s in items if not s.startswith('config_soa%domain%indicatoricesfc(')]
        items = [s for s in items if s not in [compact(uncomment(l)) for l in REMOVED_RETURNS]]
    else:
        items = filter_conditions(items, lambda s: 'flagurban' in s or
                                  ('noahmpio%ivgtyp(i,j)' in s and 'isurban' in s) or
                                  ('vegtype==' in s and 'indexicepoint' in s) or 'indicatoricesfc==-1' in s)
        # The existing non-glacier LH/QFX expressions are now under their
        # upstream IndicatorIceSfc==0 guard. Compare the unwrapped statements.
        i = 0
        while i < len(items):
            if items[i] == 'if(indicatoricesfc==0)then':
                end = if_end(items, i)
                del items[end]
                del items[i]
            i += 1
    return items


def ordinary_check():
    paths = [DRIVER] + ['drivers/wrf/Gpu' + x + 'Var' + y + 'TransferMod.F90'
                       for x, y in [('Config', 'In'), ('Energy', 'In'), ('Water', 'In'),
                                    ('Energy', 'Out'), ('Water', 'Out')]]
    for path in paths:
        compare_sequences(ordinary_projection(path, read(path, REFERENCE)),
                          ordinary_projection(path, read(path)), 'ordinary path changed: ' + path)
    return 'ordinary column statements and arithmetic match reference after guarded additions'


def glacier_physics(index, host_index, reachable):
    compared = []
    for k in sorted(reachable):
        r = index.routines[k]
        if r.module == 'noahmpgpustatusmod':
            continue
        module = r.module.replace('noahmpgpu', '', 1)
        if module == 'mainglaciermod':
            module = 'noahmpmainglaciermod'
        original = host_index.routines[(module, r.name)]
        compare_sequences(physics_form(original), physics_form(r), 'upstream glacier physics differs: ' + r.path)
        compared.append(r.path)
    return f'{len(compared)} routines match upstream physics within the capability envelope'


def device_safety(index, reachable):
    for k in reachable:
        r = index.routines[k]
        body = '\n'.join(s for _, _, s in statements(r.text))
        need(not re.search(r'\b(?:write\s*\(|print\s*[,*(]|stop\b|allocate\s*\(|deallocate\s*\(|allocatable\b|noahmpstatushostreport)',
                           body, re.I), 'host I/O/heap/stop in ' + r.path)
        bad = re.findall(r'noahmp%(?:water|energy|forcing|biochem)%\w+|noahmp%config%nmlist%\w+', body, re.I)
        need(not bad, 'unconverted AoS physics access in ' + r.path + ': ' + str(bad))
        aos_config = set(re.findall(r'noahmp%config%domain%(\w+)', body.lower()))
        need(aos_config <= {'columnindex', 'gridindexi', 'gridindexj'}, 'AoS config access: ' + str(aos_config))
        # Every array alias is a complete SoA array; every use in executable
        # expressions must select this column as its leading index.
        aliases = re.findall(r'(\w+)\s*=>\s*\w+_soa%(?:\w+%)*\w+\s*[,)&]', body, re.I)
        executable = body.split('end associate')[0]
        if 'associate(' in executable.replace(' ', '').lower():
            pos = next((i for i, (_, _, s) in enumerate(statements(r.text))
                        if s.lstrip().lower().startswith('associate')), None)
            if pos is not None:
                executable = '\n'.join(s for _, _, s in statements(r.text)[pos + 1:])
        for name in aliases:
            for m in re.finditer(r'\b' + name + r'\s*\(([^)]*)\)', executable, re.I):
                need(m[1].strip().lower().startswith('soa_icol_'), 'missing SoA column index in ' + r.path + ': ' + m[0])
        if 'Glacier' in r.path:
            declarations = re.findall(r'dimension\(([^)]*)\)(?:,intent\(inout\))?::(\w+)',
                                      ''.join(code(r.text)))
            for bounds, name in declarations:
                expected = ('1:4' if r.name in ('watermainglacier', 'surfaceenergyfluxglacier') else
                            '-2:1,1:2' if r.name == 'surfaceradiationglacier' else '-2:4')
                need(bounds == expected, f'glacier scratch {name}: {bounds} != {expected}')
    return 'no host I/O, stops, heap allocation, or unconverted physics data in glacier callees'


def parameter_coverage(index, reachable):
    reads = set()
    for k in reachable:
        reads.update(re.findall(r'(\w+)_soa%param%(\w+)', index.routines[k].text.lower()))
    inputs = '\n'.join(read('drivers/wrf/Gpu' + x + 'VarInTransferMod.F90')
                       for x in ('Energy', 'Water', 'Biochem')).lower()
    host_inputs = '\n'.join(read('drivers/wrf/' + x + 'VarInTransferMod.F90')
                            for x in ('Energy', 'Water', 'Biochem')).lower()
    fields = payload_fields()
    mappings = []
    for kind, name in sorted(reads):
        match = re.search(kind + r'_soa%param%' + name + r'\s*\([^\n=]*\)\s*=\s*parameters%(\w+)', inputs)
        need(match, 'missing parameter transfer: ' + kind + '.' + name)
        table = match[1]
        need(table in fields, 'missing table payload: ' + table)
        need(re.search(r'noahmp%' + kind + '%param%' + name + r'\s*(?:\([^\n=]*\))?\s*=\s*noahmpio%' + table,
                       host_inputs), 'table differs from upstream: ' + name)
        need(re.search(r'payload%' + table + r'\s*=\s*io%' + table, read(DRIVER), re.I), 'unpacked table: ' + table)
        mappings.append(kind + '.' + name + ' <- ' + table)
    emit('G2 table coverage:\n' + '\n'.join('  ' + m for m in mappings))
    return f'{len(reads)} glacier/shared table parameters have upstream-matching transfers and payload entries'


def out_transfers():
    for kind in ('Energy', 'Water'):
        bodies = []
        for prefix in ('', 'Gpu'):
            text = read('drivers/wrf/' + prefix + kind + 'VarOutTransferMod.F90')
            items = [host_form(s) for _, _, s in statements(text)]
            start = items.index('if(indicatoricesfc==-1)then')
            first_end = if_end(items, start)
            second = items.index('if(indicatoricesfc==0)then')
            bodies.append(items[start:first_end + 1] + items[second:if_end(items, second) + 1])
        compare_sequences(*bodies, kind + ' glacier output differs from upstream')
    return 'energy and water -1/0 branches match upstream, including runoff timestep conversion'


def urban_audit(index):
    paths = [p.relative_to(ROOT).as_posix() for p in (ROOT / 'src').glob('*.F90') if not p.name.startswith('Gpu')]
    paths += ['drivers/wrf/' + x + 'Var' + y + 'TransferMod.F90'
              for x in ('Config', 'Energy', 'Water', 'Forcing', 'Biochem') for y in ('In', 'Out')]
    paths += ['drivers/wrf/NoahmpDriverMainMod.F90']
    rows, errors = [], []
    land = index.graph(('noahmpgpumainmod', 'noahmpmain'))
    land_files = {index.routines[k].path for k in land}
    for path in sorted(paths):
        host = read(path)
        gpu_path = str(Path(path).with_name('Gpu' + Path(path).name))
        for line, raw in enumerate(host.splitlines(), 1):
            if not re.search(r'FlagUrban|ISURBAN|URBTYPE_beg', raw, re.I):
                continue
            status, note = 'present', ''
            if path.endswith('NoahmpDriverMainMod.F90'):
                gpu_path, target, status = DRIVER, next(n for n, l in enumerate(read(DRIVER).splitlines(), 1)
                                                       if 'SF_URBAN_PHYSICS /= 0' in l), 'out-of-scope'
                note = 'explicit urban irrigation; SF_URBAN_PHYSICS>0 rejected'
            elif path.endswith('WaterVarInTransferMod.F90') and 'OptSoilProperty == 3' in raw:
                gpu_path, target, status = DRIVER, next(n for n, l in enumerate(read(DRIVER).splitlines(), 1)
                                                       if 'IOPT_SOIL /= 1' in l), 'out-of-scope'
                note = 'soil property 3 rejected'
            else:
                gpu = read(gpu_path)
                # Locate a matching logical statement or association fragment.
                normalized = host_form(uncomment(raw)).strip('&')
                if raw.lstrip().startswith('!'):
                    matches = [(n, n, l) for n, l in enumerate(gpu.splitlines(), 1)
                               if host_form(raw) == host_form(l)]
                else:
                    matches = [(a, b, s) for a, b, s in statements(gpu) if normalized in host_form(s)]
                if matches:
                    a, b, _ = matches[0]
                    target = next((n for n in range(a, b + 1) if re.search(r'FlagUrban|ISURBAN|URBTYPE_beg',
                                                                                       gpu.splitlines()[n - 1], re.I)), a)
                else:
                    target = 0
                    errors.append(path + ':' + str(line) + ' missing GPU counterpart')
                if path.endswith('BiochemCropMainMod.F90'):
                    status, note = 'out-of-scope', 'crop call pruned; IOPT_CROP=0'
                elif path.endswith('ConfigVarInTransferMod.F90') or (path.endswith('EnergyVarInTransferMod.F90') and line == 189) or (
                        path.endswith('WaterVarInTransferMod.F90') and line == 281):
                    status = 'restored'
                elif raw.lstrip().startswith('!'):
                    note = 'inactive upstream comment remains inactive'
                if path.startswith('src/') and status != 'out-of-scope' and 'VarType' not in path and 'VarInit' not in path:
                    if gpu_path not in land_files:
                        errors.append(gpu_path + ' not reachable from NoahmpMain')
            rows.append(f'| {path}:{line} | {gpu_path}:{target} | {status}' + ('; ' + note if note else '') + ' |')
        # Compare complete reachable urban IF bodies, not just matching tokens.
        if path.startswith('src/') and 'BiochemCrop' not in path and (ROOT / gpu_path).exists():
            old, new = [[host_form(s) for _, _, s in statements(t)] for t in (host, read(gpu_path))]
            for i, s in enumerate(old):
                if s.startswith('if(') and 'flagurban' in s:
                    block = old[i:if_end(old, i) + 1] if s.endswith('then') else [s]
                    need(any(new[j:j + len(block)] == block for j in range(len(new))), 'urban branch differs: ' + path)
    emit('U4 exhaustive urban references:')
    emit('| Upstream file:line | GPU file:line | Status |')
    emit('| --- | --- | --- |')
    for row in rows:
        emit(row)
    (OUT / 'urban_references.txt').write_text('\n'.join(rows) + '\n')
    need(not errors, '\n'.join(errors))
    return f'{len(rows)} references classified; active urban branches reachable and equivalent'


def status_check(index):
    expected = {'noahmpmainglacier': ['EnergyMainGlacier', 'WaterMainGlacier', 'BalanceWaterCheckGlacier', 'BalanceEnergyCheckGlacier'],
                'energymainglacier': ['SurfaceEnergyFluxGlacier'],
                'surfaceenergyfluxglacier': ['ResistanceBareGroundMOST']}
    for name, callees in expected.items():
        routine = next(r for r in index.routines.values() if r.name == name and r.module.startswith('noahmpgpu'))
        need('column_status' in routine.text, 'missing status dummy in ' + name)
        for callee in callees:
            need(re.search(r'call\s+' + callee + r'\([^\n]*column_status\)', routine.text, re.I), 'status not passed to ' + callee)
        need('NoahmpStatusFailed(column_status)' in routine.text, 'missing status propagation in ' + name)
    need('NOAHMP_WARN_GLACIER_MELTED' in read('src/GpuWaterMainGlacierMod.F90'), 'melt warning lost')
    for err in ('WATER_BALANCE', 'SHORTWAVE_BALANCE', 'ENERGY_BALANCE'):
        need('NOAHMP_ERR_' + err in read('src/GpuBalanceErrorCheckGlacierMod.F90'), 'missing balance status: ' + err)
    need('NOAHMP_ERR_NONPOSITIVE_EMITTED_LONGWAVE' in read('src/GpuEnergyMainGlacierMod.F90'), 'missing longwave status')
    for filename, triggers in {
        'GpuBalanceErrorCheckGlacierMod.F90': ['if(abs(waterbalanceerror)>0.1)then',
                                             'if(abs(radswbalanceerror)>0.01)then',
                                             'if(abs(energybalanceerror)>0.01)then'],
        'GpuEnergyMainGlacierMod.F90': ['if(radlwemitsfc<=0.0)then'],
        'GpuWaterMainGlacierMod.F90': ['if(maxval(soilice(soa_icol_,:))<0.0001)then'],
    }.items():
        items = code(read('src/' + filename))
        for trigger in triggers:
            start = items.index(trigger)
            need(items[start + 1].startswith('callnoahmpstatusset(column_status,'), 'status trigger lost: ' + trigger)
    return 'glacier errors and melt warning reach the unchanged host replay boundary'


def tree_report(index, root):
    seen, rows = set(), []
    def walk(key, indent=''):
        r = index.routines[key]
        seq = 'seq' if '!$acc routine seq' in r.text.lower() else 'MISSING SEQ'
        rows.append(f'{indent}{r.display} [{seq}{", shared" if key in seen else ""}] {r.path}:{r.first}')
        if key in seen:
            return
        seen.add(key)
        for edge in r.edges:
            walk(edge, indent + '  ')
    walk(root)
    emit('G2 device call tree:\n' + '\n'.join(rows))
    (OUT / 'glacier_call_tree.txt').write_text('\n'.join(rows) + '\n')


def payload_projection(text):
    items = code(text)
    i = 0
    while i < len(items):
        if any(items[i].startswith('candidate%' + name) for name in NEW_FIELDS):
            need(items[i - 1] == 'candidate=baseline' and items[i + 1] == 'fields_tested=fields_tested+1' and
                 items[i + 2] == 'if(noahmpc4payloadequal(candidate,baseline))failures=failures+1',
                 'unexpected new mutation test structure')
            del items[i - 1:i + 3]
            i -= 1
        else:
            i += 1
    items = [s for s in items if not any(re.search(r'\b' + f + r'\b', s) for f in NEW_FIELDS)]
    return [re.sub(r'(noahmp_c4_parameter_(?:fields|elements|real_elements|integer_elements)=)\d+', r'\1COUNT', s)
            for s in items]


def a7(index, glacier):
    allowed = {index.routines[k].path for k in glacier if 'Glacier' in index.routines[k].path}
    allowed |= {DRIVER, PAYLOAD, 'src/GpuStatusMod.F90'}
    allowed |= {'drivers/wrf/Gpu' + k + 'Var' + way + 'TransferMod.F90'
                for k, way in [('Config', 'In'), ('Energy', 'In'), ('Water', 'In'), ('Energy', 'Out'), ('Water', 'Out')]}
    # Check all existing files, including compiled artifacts: no deletions or
    # unexpected non-source changes can hide behind a source-only glob.
    def inventory(base):
        return {p.relative_to(base).as_posix() for p in base.rglob('*') if p.is_file()
                and p.relative_to(base).parts[0] not in ('urban_glacier_audit', '.git')}
    old, new = inventory(REFERENCE), inventory(ROOT)
    need(not old - new, 'deleted files: ' + str(sorted(old - new)))
    changed = [p for p in sorted(old | new) if p not in old or p not in new or
               not filecmp.cmp(REFERENCE / p, ROOT / p, shallow=False)]
    diffs = []
    for path in changed:
        before = (REFERENCE / path).read_bytes() if path in old else b''
        after = (ROOT / path).read_bytes() if path in new else b''
        try:
            diffs.extend(difflib.unified_diff(before.decode().splitlines(keepends=True), after.decode().splitlines(keepends=True),
                                             fromfile='reference/' + path, tofile='current/' + path))
        except UnicodeDecodeError:
            diffs.append('Binary files differ: ' + path + '\n')
    # Include the audit implementation; generated reports/diff/output are
    # derived artifacts and intentionally not recursively diffed into themselves.
    for artifact in ('audit.py', 'dependencies.mk'):
        audit = read('urban_glacier_audit/' + artifact)
        diffs.extend(difflib.unified_diff([], audit.splitlines(keepends=True), fromfile='/dev/null',
                                         tofile='current/urban_glacier_audit/' + artifact))
    (OUT / 'diff.txt').write_text(''.join(diffs))
    need(set(changed) <= allowed, 'changes outside urban/glacier source scope: ' + str(sorted(set(changed) - allowed)))
    ordinary_check()
    compare_sequences(payload_projection(read(PAYLOAD, REFERENCE)), payload_projection(read(PAYLOAD)),
                      'existing payload fields/operations changed')
    status = read('src/GpuStatusMod.F90')
    need(status.replace('  integer, parameter, public :: NOAHMP_WARN_GLACIER_MELTED = 101\n', '') ==
         read('src/GpuStatusMod.F90', REFERENCE), 'shared status code changed beyond glacier warning constant')
    emit('Changed source files:\n' + '\n'.join('  ' + p for p in changed))
    return f'{len(changed)} source files; guarded/shared changes checked; full diff in urban_glacier_audit/diff.txt'


def main():
    need(REFERENCE.is_dir(), 'reference tree missing: ' + str(REFERENCE))
    index, host_index = FortranIndex(ROOT), FortranIndex(REFERENCE)
    root = ('noahmpgpumainglaciermod', 'noahmpmainglacier')
    glacier = index.graph(root)
    tree_report(index, root)
    check('A1', a1)
    check('A2', a2)
    check('A3', a3)
    check('A4', lambda: a4(index))
    check('A5', lambda: a5(index, glacier))
    check('A6', a6)
    check('A7', lambda: a7(index, glacier))
    check('U4', lambda: urban_audit(index))
    check('G2 physics', lambda: glacier_physics(index, host_index, glacier))
    check('G2 device', lambda: device_safety(index, glacier))
    check('G2 tables', lambda: parameter_coverage(index, glacier))
    check('G3', out_transfers)
    check('Ordinary path', ordinary_check)
    check('Glacier status', lambda: status_check(index))
    for result in RESULTS:
        emit(result)
    success = all(r.startswith('PASS ') for r in RESULTS)
    emit('ALL PASS' if success else 'AUDIT FAILED')
    (OUT / 'output.txt').write_text('\n'.join(LOG) + '\n')
    return 0 if success else 1


if __name__ == '__main__':
    sys.exit(main())
