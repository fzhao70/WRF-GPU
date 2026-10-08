#!/usr/bin/env python3
"""Reproduce the SPEC conversion from the immutable original; no dependencies.

Substitutions are whole-word, case-insensitive, scoped to the three converted
routines, and exclude strings and comments. The two optional switches describe
source/SPEC conflicts and must only be used with explicit user authorization.
"""
from pathlib import Path
from collections import Counter
import argparse
import difflib
import hashlib
import json
import re

TRACK = Path(__file__).resolve().parent.parent
ORIGINAL = TRACK / 'tools/module_mp_thompson.F.orig'
SOURCE = TRACK / 'tree/WRFV4.8.0/phys/module_mp_thompson.F'
SHA256 = 'fabf19e2a9073cff886e882b187080bfdf089d3fd40c0fce1d19bc93b1e5e802'
SCOPES = {'mp_gt_driver': (1070, 1500), 'mp_thompson': (1513, 4082),
          'calc_effectrad': (5594, 5699)}
HELPERS = ['Eff_aero', 'activ_ncloud', 'RSLF', 'RSIF', 'iceDeMott',
           'iceKoop', 'theta_e', 't_lcl', 't_dew', 'theta_wetb', 'compT_fr_The']


def code_parts(line):
    """Keep strings and comments opaque, including doubled Fortran quotes."""
    return re.split(r"('(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"|!.*$)", line)


def code_only(line):
    return ''.join(p for i, p in enumerate(code_parts(line)) if i % 2 == 0)


def statements(lines):
    """Logical free-form statements, with their physical line indices."""
    ids, pieces = [], []
    for i, line in enumerate(lines):
        code = code_only(line).strip()
        if not code or code.startswith('#'):
            continue
        ids.append(i)
        pieces.append(code.lstrip('&').rstrip('&').strip())
        if not code.endswith('&'):
            yield ids, ' '.join(pieces)
            ids, pieces = [], []
    assert not ids, ids


def dimensions(lines):
    result = []
    for ids, stmt in statements(lines):
        m = re.match(r'(REAL|DOUBLE PRECISION|INTEGER|LOGICAL),\s*'
                     r'DIMENSION\(kts:(kte(?:\+1)?)\).*?::\s*(.*)', stmt, re.I)
        if m:
            for name in m[3].split(','):
                name = name.strip()
                assert re.fullmatch(r'\w+', name), name
                result.append((name.lower(), m[1].upper(), m[2].lower(), ids))
    return result


def rename(lines, mapping):
    """Only replace NAME( with POOL(islot, inside the supplied routine."""
    pat = re.compile(r'\b(' + '|'.join(mapping) + r')\b(\s*)\(', re.I)
    output = []
    for line in lines:
        parts = code_parts(line)
        for i in range(0, len(parts), 2):
            parts[i] = pat.sub(lambda m: mapping[m[1].lower()] + m[2] + '(islot,', parts[i])
        output.append(''.join(parts))
    return output


def acc_list(clause, names):
    lines = ['!$acc ' + clause + '( &\n']
    for i in range(0, len(names), 6):
        end = ', &\n' if i + 6 < len(names) else ')\n'
        lines.append('!$acc& ' + ', '.join(names[i:i+6]) + end)
    return lines


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--integer-species', action='store_true')
    parser.add_argument('--local-scalars', action='store_true')
    args = parser.parse_args()
    data = ORIGINAL.read_bytes()
    assert hashlib.sha256(data).hexdigest() == SHA256, 'original changed'
    orig = data.decode().splitlines(keepends=True)

    def part(a, b):
        return orig[a-1:b]

    dims = {scope: dimensions(part(*bounds)) for scope, bounds in SCOPES.items()}
    maps, pools = {}, {}
    for scope in ('mp_thompson', 'mp_gt_driver', 'calc_effectrad'):
        mapping = {}
        for name, typ, upper, ids in dims[scope]:
            if scope == 'mp_thompson':
                pool = 'tw_' + ('dz1d' if name == 'dzq' else name)
            elif scope == 'mp_gt_driver':
                pool = 'tw_' + {'rho': 'drho', 'rainprod1d': 'rainprod',
                               'evapprod1d': 'evapprod'}.get(name, name)
            else:
                pool = ('te_' if name in ('rho', 'rc', 'nc', 'ri', 'ni', 'rs') else 'tw_') + name
            mapping[name] = pool
            desc = {'type': typ, 'upper': upper,
                    'chem': pool in ('tw_rainprod', 'tw_evapprod')}
            if pool in pools:
                assert pools[pool] == desc
            pools[pool] = desc
        maps[scope] = mapping

    # Original module non-PARAMETER numerical variables, except the four
    # per-column scalars localized with the approved exception below.
    # Nothing from module_mp_radar.
    module_vars = []
    for ids, stmt in statements(part(1, 422)):
        if '::' not in stmt or re.search(r'\bPARAMETER\b', stmt, re.I):
            continue
        if not re.match(r'(REAL|DOUBLE PRECISION|INTEGER|LOGICAL)\b', stmt, re.I):
            continue
        rhs = stmt.split('::', 1)[1]
        # Initializers here are scalars or parenthesized constructors.
        depth, start, fields = 0, 0, []
        for i, char in enumerate(rhs):
            depth += (char == '(') - (char == ')')
            if char == ',' and depth == 0:
                fields.append(rhs[start:i])
                start = i + 1
        fields.append(rhs[start:])
        module_vars += [re.match(r'\s*(\w+)', field)[1] for field in fields]
    assert len(module_vars) == len(set(x.lower() for x in module_vars))
    shadowed = ['rho_s', 't1_qg_qc', 't2_qg_sd', 't2_qg_me'] if args.local_scalars else []
    module_vars = [name for name in module_vars if name.lower() not in shadowed]

    normal = [name for name, desc in pools.items() if not desc['chem']]
    chem = [name for name, desc in pools.items() if desc['chem']]
    declarations = ['\n! Persistent slot-first column scratch; allocated on the host.\n']
    for names in (normal, chem):
        if names is chem:
            declarations.append('#if ( WRF_CHEM == 1 )\n')
        for name in names:
            declarations.append('      ' + pools[name]['type'] +
                                ', ALLOCATABLE, PRIVATE, SAVE :: ' + name + '(:,:)\n')
        declarations += acc_list('declare create', names)
        if names is chem:
            declarations.append('#endif\n')
    declarations += ['      INTEGER, PRIVATE, SAVE :: thom_ws_nslot = 0, thom_ws_kts = 0, thom_ws_kte = -1\n',
                     '      LOGICAL, PRIVATE, SAVE :: thom_dev_ready = .false.\n',
                     '      PRIVATE :: thom_ws_alloc\n',
                     '\n! Module constants and lookup tables used by the column routines.\n']
    declarations += acc_list('declare create', module_vars)

    allocator = ['\n      SUBROUTINE thom_ws_alloc(kts, kte, nslot)\n',
                 '      IMPLICIT NONE\n',
                 '      INTEGER, INTENT(IN) :: kts, kte, nslot\n',
                 '\n      IF (ALLOCATED(tw_qv1d)) THEN\n',
                 '         IF (thom_ws_kts == kts .AND. thom_ws_kte == kte .AND. thom_ws_nslot >= nslot) RETURN\n',
                 '      ENDIF\n']
    for operation in ('deallocate', 'allocate'):
        for names in (normal, chem):
            if names is chem:
                allocator.append('#if ( WRF_CHEM == 1 )\n')
            for name in names:
                if operation == 'deallocate':
                    allocator.append(f'      IF (ALLOCATED({name})) DEALLOCATE({name})\n')
                else:
                    allocator.append(f'      ALLOCATE({name}(nslot,kts:{pools[name]["upper"]}))\n')
            if names is chem:
                allocator.append('#endif\n')
    allocator += ['      thom_ws_nslot = nslot\n', '      thom_ws_kts = kts\n',
                  '      thom_ws_kte = kte\n', '      END SUBROUTINE thom_ws_alloc\n']

    def without_arrays(scope):
        a, b = SCOPES[scope]
        remove = {i for _, _, _, ids in dims[scope] for i in ids}
        return [line for i, line in enumerate(part(a, b)) if i not in remove]

    mp = ''.join(without_arrays('mp_thompson'))
    header = ''.join(part(1513, 1521))
    new_header = ('      subroutine mp_thompson (aer_init_opt, wif_input_opt, &\n'
                  '                          pptrain, pptsnow, pptgraul, pptice, &\n'
                  '#if ( WRF_CHEM == 1 )\n'
                  '                          wetscav_on, &\n'
                  '#endif\n'
                  '                          kts, kte, dt, ii, jj, islot)\n'
                  '!$acc routine seq\n')
    assert header in mp
    mp = mp.replace(header, new_header, 1)
    mp = mp.replace('      INTEGER, INTENT(IN):: kts, kte, ii, jj\n',
                    '      INTEGER, INTENT(IN):: kts, kte, ii, jj\n'
                    '      INTEGER, INTENT(IN):: islot\n'
                    '      LOGICAL :: has_sediment\n')
    # Remove only active debug code; every commented-out line is preserved.
    for a, b in ((1641, 1644), (3129, 3143)):
        block = ''.join(part(a, b))
        assert block in mp
        mp = mp.replace(block, '')
    mp = mp.replace('      CHARACTER*256:: mp_debug\n', '')
    if args.local_scalars:
        mp = mp.replace('      REAL:: bfall = 3*b_coeff - 1\n',
                        '      REAL:: bfall\n'
                        '      REAL:: rho_s, t1_qg_qc, t2_qg_sd, t2_qg_me\n')
        mp = mp.replace('      debug_flag = .false.\n',
                        '      bfall = 3*b_coeff - 1\n'
                        '      debug_flag = .false.\n')
    else:
        mp = mp.replace('      REAL:: bfall = 3*b_coeff - 1\n',
                        '      REAL, PARAMETER:: bfall = 3*b_coeff - 1\n')
    for name, value in (('onstep', '1.0'), ('ksed1', '1')):
        old = f'      {name}(:) = {value}\n'
        assert old in mp
        mp = mp.replace(old, f'      DO n = 1, 5\n         {name}(n) = {value}\n      ENDDO\n')
    any_pattern = re.compile(r'^( +)if \(ANY\((L_q[rcisg]) \.eqv\. \.true\.\)\) then$', re.I|re.M)
    def scalar_any(match):
        indent, name = match.groups()
        return (indent + 'has_sediment = .false.\n' + indent + 'DO k = kts, kte\n' +
                indent + f'   IF ({name}(k) .eqv. .true.) has_sediment = .true.\n' +
                indent + 'ENDDO\n' + indent + 'if (has_sediment) then')
    mp, count = any_pattern.subn(scalar_any, mp)
    assert count == 10, count
    mp = ''.join(rename(mp.splitlines(keepends=True), maps['mp_thompson']))
    if args.integer_species:
        # Only the nine Eff_aero call arguments, never arithmetic literals.
        mp, count = re.subn(r"(?i)(\bEff_aero\([\s\S]*?)'([rsg])'(?=\))",
                            lambda m: m[1] + str({'r': 1, 's': 2, 'g': 3}[m[2]]), mp)
        assert count == 9, count

    effect = ''.join(without_arrays('calc_effectrad'))
    effect = effect.replace(''.join(part(5594, 5595)),
                            '      subroutine calc_effectRad (kts, kte, islot)\n'
                            '!$acc routine seq\n')
    effect = effect.replace('      INTEGER, INTENT(IN):: kts, kte\n',
                            '      INTEGER, INTENT(IN):: kts, kte\n'
                            '      INTEGER, INTENT(IN):: islot\n')
    for name in ('qc', 'qi', 'qs'):
        old = f'      re_{name}1d(:) = RE_{name.upper()}_BG\n'
        assert old in effect
        effect = effect.replace(old, f'      DO k = kts, kte\n'
                                f'         re_{name}1d(k) = RE_{name.upper()}_BG\n'
                                '      ENDDO\n')
    effect = ''.join(rename(effect.splitlines(keepends=True), maps['calc_effectrad']))

    def mp_call(slot, chemistry):
        call = ['         call mp_thompson(aer_init_opt, wif_input_opt, &\n',
                '                      pptrain, pptsnow, pptgraul, pptice, &\n']
        if chemistry:
            call += ['#if ( WRF_CHEM == 1 )\n', '                      wetscav_on, &\n', '#endif\n']
        call += [f'                      kts, kte, dt, i, j, {slot})\n']
        return ''.join(call)

    effect_call = '          call calc_effectRad (kts, kte, {slot})\n'
    gpu = []
    for a, b in ((1208, 1212), (1214, 1214), (1217, 1217), (1219, 1235),
                 (1249, 1254), (1256, 1259), (1266, 1282)):
        gpu += part(a, b)
    # WRF_CHEM always dispatches to the host; omit the unreachable kernel in
    # that build so its call has the required chemistry-free signature.
    gpu += mp_call('islot', False).splitlines(keepends=True)
    for a, b in ((1298, 1299), (1301, 1302), (1305, 1306), (1308, 1308),
                 (1349, 1358), (1435, 1435), (1439, 1439), (1442, 1447),
                 (1466, 1471)):
        gpu += part(a, b)
    gpu += [effect_call.format(slot='islot')]
    gpu += part(1474, 1479)
    gpu = rename(gpu, maps['mp_gt_driver'])

    host = ''.join(part(1205, 1498))
    host = host.replace(''.join(part(1285, 1292)), mp_call('1', True))
    host = host.replace(''.join(part(1472, 1473)), effect_call.format(slot='1'))
    # Host-only radar uses pool-row sections; no device array actuals.
    radar = ''.join(part(1458, 1459))
    radar_new = re.sub(r'\b(' + '|'.join(maps['mp_gt_driver']) + r')\b',
                       lambda m: maps['mp_gt_driver'][m[1].lower()] + '(islot,:)', radar, flags=re.I)
    host = host.replace(radar, radar_new)
    host = ''.join(rename(host.splitlines(keepends=True), maps['mp_gt_driver']))

    driver = ''.join(without_arrays('mp_gt_driver'))
    driver = driver[:driver.index('      j_loop:')]
    driver = driver.replace('      integer :: kediagloc\n',
                            '      integer :: kediagloc\n'
                            '      INTEGER, PARAMETER :: THOM_NSLOT_MAX = 32768\n'
                            '      INTEGER :: ni_, ncol, c0, nb, ic, islot, lin\n'
                            '      LOGICAL :: thom_gpu\n')
    driver += ('      thom_gpu = .not.is_aerosol_aware .and. .not.is_hail_aware .and. PRESENT(snowncv) .and. PRESENT(snownc) &\n'
               '                 .and. PRESENT(graupelncv) .and. PRESENT(graupelnc)\n'
               '      IF (PRESENT(diagflag) .AND. PRESENT(do_radar_ref)) THEN\n'
               '         IF (diagflag .AND. do_radar_ref == 1) thom_gpu = .false.\n'
               '      ENDIF\n'
               '#if ( WRF_CHEM == 1 )\n'
               '      thom_gpu = .false.\n'
               '#endif\n'
               '      ni_ = i_end-i_start+1\n'
               '      ncol = ni_*(j_end-j_start+1)\n'
               '      IF (thom_gpu) THEN\n'
               '         CALL thom_ws_alloc(kts, kte, MIN(ncol, THOM_NSLOT_MAX))\n'
               '         IF (.NOT. thom_dev_ready) THEN\n')
    driver += ''.join(acc_list('update device', module_vars))
    driver += ('            thom_dev_ready = .true.\n'
               '         ENDIF\n'
               '#if ( WRF_CHEM != 1 )\n'
               '         DO c0 = 1, ncol, THOM_NSLOT_MAX\n'
               '            nb = MIN(THOM_NSLOT_MAX, ncol-c0+1)\n'
               '!$acc parallel loop gang vector &\n'
               '!$acc& private(i, j, k, islot, lin, pptrain, pptsnow, pptgraul, pptice, &\n'
               '!$acc&         ygra1, zans1, N0_exp, lam_exp, lamg)\n'
               '            DO ic = 1, nb\n'
               '               islot = ic\n'
               '               lin = c0 + ic - 1\n'
               '               j = j_start + (lin-1)/ni_\n'
               '               i = i_start + MOD(lin-1, ni_)\n')
    driver += ''.join(gpu)
    driver += ('            ENDDO\n'
               '         ENDDO\n'
               '#endif\n'
               '      ELSE\n'
               '         CALL thom_ws_alloc(kts, kte, 1)\n'
               '         islot = 1\n')
    driver += host
    driver += '      ENDIF\n\n      END SUBROUTINE mp_gt_driver\n'

    chunks = {1070: (1500, driver), 1513: (4082, mp), 5594: (5699, effect)}
    output, line_no = [], 1
    while line_no <= len(orig):
        if line_no == 414:
            output += declarations
        if line_no in chunks:
            last, body = chunks[line_no]
            output.append(body)
            line_no = last + 1
        else:
            output.append(orig[line_no-1])
            if line_no == 422:
                allocator_at = len(output)
                output += allocator
            line_no += 1
    new = ''.join(output)
    for helper in HELPERS:
        pat = re.compile(r'^( +real function ' + re.escape(helper) + r'\([^\n]*\)\n)', re.I|re.M)
        new, count = pat.subn(r'\1!$acc routine seq\n', new)
        assert count == 1, (helper, count)

    # Immutable DATA tables become PARAMETERs with the original default-real
    # literals and original REAL*8 destination type (no kind/literal changes).
    old_data = ''.join(part(6124, 6130))
    new_data = ('      real*8, parameter :: c(0:6) = (/ -1.00922292e-10, -1.47945344e-8, -1.7303757e-6 &\n'
                '     &      ,-0.00012709,      1.15849867e-6, -3.518296861e-9           &\n'
                '     &      ,3.5741522e-12 /)\n'
                '      real*8, parameter :: d(0:6) = (/ 0.00000000,   -3.5223513e-10, -5.7250807e-8 &\n'
                '     &     ,-5.83975422e-6, 4.72445163e-8, -1.13402845e-10              &\n'
                '     &     ,8.729580402e-14 /)\n')
    assert old_data in new
    new = new.replace(old_data, new_data)
    if args.integer_species:
        new = new.replace('      character(LEN=1):: species\n', '      integer, intent(in):: species\n')
        for species, value in (('r', 1), ('s', 2), ('g', 3)):
            new = new.replace(f"species .eq. '{species}'", f'species .eq. {value}')

    # Never alter a commented-out line, including any old array names in it.
    old_comments = Counter(l for l in orig if l.lstrip().startswith('!'))
    new_comments = Counter(l for l in new.splitlines(keepends=True) if l.lstrip().startswith('!'))
    assert not (old_comments - new_comments), old_comments - new_comments
    SOURCE.write_text(new)
    manifest = {'original_sha256': SHA256, 'maps': maps, 'pools': pools,
                'module_vars': module_vars, 'shadowed': shadowed, 'helpers': HELPERS,
                'exceptions': vars(args)}
    (TRACK/'tools/port_manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    (TRACK/'logs/thompson.diff').write_text(''.join(difflib.unified_diff(
        orig, new.splitlines(keepends=True), fromfile='tools/module_mp_thompson.F.orig',
        tofile='tree/WRFV4.8.0/phys/module_mp_thompson.F')))
    print('Original SHA256 verified:', SHA256)
    print('Pool arrays (WRF_CHEM=0):', dict(Counter(pools[n]['type'] for n in normal)))
    print('Additional WRF_CHEM=1 pool arrays:', dict(Counter(pools[n]['type'] for n in chem)))
    print('Module declare/update variables:', len(module_vars))
    print('Original comment lines preserved:', sum(old_comments.values()))
    print('Source/SPEC exception switches:', vars(args))


if __name__ == '__main__':
    main()
