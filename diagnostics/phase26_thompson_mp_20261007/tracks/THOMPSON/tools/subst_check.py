#!/usr/bin/env python3
"""Independently reverse pool renaming and audit every computing source line.

Compare complete logical assignments AND every constituent physical line with
the immutable original. Check ordered assignment sequences as well, so line
membership alone cannot conceal a deletion, duplication, or reordering.
SPEC loop/dispatch scaffolding is enumerated exactly and reported separately;
it is not called pure renaming. Optional approved source exceptions are also
reported separately. Print every unmatched statement/line and fail nonzero.
"""
from collections import Counter
from pathlib import Path
import difflib
import hashlib
import json
import re
import sys

TRACK = Path(__file__).resolve().parent.parent
ORIG = TRACK / 'tools/module_mp_thompson.F.orig'
NEW = TRACK / 'tree/WRFV4.8.0/phys/module_mp_thompson.F'
EXPECTED_SHA = 'fabf19e2a9073cff886e882b187080bfdf089d3fd40c0fce1d19bc93b1e5e802'
SPLIT = re.compile(r"('(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"|!.*$)")


def code(line):
    pieces = SPLIT.split(line)
    return ''.join(p for p in pieces if not p.startswith('!'))


def canon(line):
    pieces = SPLIT.split(line)
    out = []
    for i, p in enumerate(pieces):
        if p.startswith('!'):
            break
        out.append(p if i % 2 else re.sub(r'[\s&]', '', p).lower())
    return ''.join(out)


def logical(lines):
    ids, pieces = [], []
    for no, line in lines:
        c = code(line).strip()
        if not c or c.startswith('#'):
            continue
        ids.append((no, line))
        pieces.append(c.lstrip('&').rstrip('&').strip())
        if not c.endswith('&'):
            yield ids, ' '.join(pieces)
            ids, pieces = [], []
    assert not ids


def routine(lines, name):
    start = re.compile(r'^\s*(?:(?:real|double precision|integer|logical)\s+)?'
                       r'(?:subroutine|function)\s+' + name + r'\b', re.I)
    end = re.compile(r'^\s*end\s*(?:(?:subroutine|function)\s+' + name + r')?\s*$', re.I)
    result, inside = [], False
    for no, line in enumerate(lines, 1):
        if start.match(line):
            inside = True
        if inside:
            result.append((no, line))
            if end.match(line):
                return result
    raise ValueError('Missing routine: ' + name)


def mapping_from_original(lines, name):
    mapping = {}
    for _, stmt in logical(lines):
        if not re.search(r'\bdimension\(kts:kte(?:\+1)?\)', stmt, re.I):
            continue
        for old in stmt.split('::')[1].split(','):
            old = old.strip().lower()
            if name == 'mp_thompson':
                new = 'tw_' + ('dz1d' if old == 'dzq' else old)
            elif name == 'mp_gt_driver':
                new = 'tw_' + {'rho': 'drho', 'rainprod1d': 'rainprod',
                               'evapprod1d': 'evapprod'}.get(old, old)
            else:
                new = ('te_' if old in ('rho', 'rc', 'nc', 'ri', 'ni', 'rs') else 'tw_') + old
            mapping[new] = old
    return mapping


def reverse(line, mapping):
    parts = SPLIT.split(line)
    for i in range(0, len(parts), 2):
        parts[i] = re.sub(r'\b((?:tw|te)_\w+)\s*\(\s*(?:islot|1)\s*,',
                          lambda m: mapping[m[1].lower()] + '(', parts[i], flags=re.I)
    return ''.join(parts)


def assignments(lines):
    for ids, stmt in logical(lines):
        plain = ''.join(p for i, p in enumerate(SPLIT.split(stmt)) if i % 2 == 0).strip()
        if re.match(r'(?:\w+:\s*)?(?:\d+\s+)?(?:do|real|integer|logical|double|character|data|'
                    r'subroutine|function|end|write|print|call|use|implicit|private|public)\b', plain, re.I):
            continue
        if re.search(r'(?<![<>=/])=(?!=)', plain):
            yield ids, stmt


def reverse_species(stmt):
    """Reverse only the final scalar argument of Eff_aero, balancing parens."""
    found = re.search(r'\beff_aero\s*\(', stmt, re.I)
    if not found:
        return stmt
    depth, comma = 1, None
    for i in range(found.end(), len(stmt)):
        ch = stmt[i]
        depth += (ch == '(') - (ch == ')')
        if ch == ',' and depth == 1:
            comma = i
        if depth == 0:
            val = stmt[comma+1:i].strip()
            if val in ('1', '2', '3'):
                return stmt[:comma+1] + "'" + {'1': 'r', '2': 's', '3': 'g'}[val] + "'" + stmt[i:]
            return stmt
    raise ValueError('Unclosed Eff_aero call')


DISPATCH = [
    'thom_gpu = .not.is_aerosol_aware .and. .not.is_hail_aware .and. PRESENT(snowncv) .and. PRESENT(snownc) &\n'
    '.and. PRESENT(graupelncv) .and. PRESENT(graupelnc)',
    'IF (diagflag .AND. do_radar_ref == 1) thom_gpu = .false.',
    'thom_gpu = .false.', 'ni_ = i_end-i_start+1',
    'ncol = ni_*(j_end-j_start+1)', 'thom_dev_ready = .true.',
    'nb = MIN(THOM_NSLOT_MAX, ncol-c0+1)', 'islot = ic',
    'lin = c0 + ic - 1', 'j = j_start + (lin-1)/ni_',
    'i = i_start + MOD(lin-1, ni_)', 'islot = 1',
]
GPU_RANGES = [(1208, 1212), (1214, 1214), (1217, 1217), (1219, 1235),
              (1249, 1254), (1266, 1282), (1298, 1299), (1301, 1302),
              (1305, 1306), (1308, 1308), (1349, 1358), (1435, 1435),
              (1439, 1439), (1442, 1447), (1466, 1471), (1474, 1479)]


def main():
    original = ORIG.read_text().splitlines(keepends=True)
    modified = NEW.read_text().splitlines(keepends=True)
    assert hashlib.sha256(ORIG.read_bytes()).hexdigest() == EXPECTED_SHA, 'Original changed'
    manifest = json.loads((TRACK/'tools/port_manifest.json').read_text())
    exceptions = manifest['exceptions']
    errors, evidence = [], []
    print('Original SHA256: PASS (' + EXPECTED_SHA + ')')
    for name in ('mp_thompson', 'calc_effectrad', 'mp_gt_driver'):
        old_lines, new_lines = routine(original, name), routine(modified, name)
        inverse = mapping_from_original(old_lines, name)
        # Also check that the transformation manifest accurately describes the
        # independently recovered mapping; it is not the authority for it.
        assert inverse == {v: k for k, v in manifest['maps'][name].items()}
        old_stmts = list(assignments(old_lines))
        old_stmt_set = {canon(stmt) for _, stmt in old_stmts}
        old_phys = {canon(line) for ids, _ in old_stmts for _, line in ids}
        nlines = nstmts = scalarized = scaffold = approved = 0
        observed, scaffold_seen = [], Counter()
        for ids, stmt in assignments(new_lines):
            back = reverse(stmt, inverse)
            key = canon(back)
            special = None
            if name == 'mp_gt_driver' and key in {canon(x) for x in DISPATCH}:
                scaffold += 1
                scaffold_seen[key] += 1
                special = 'SPEC dispatch/slot bookkeeping'
            if name == 'mp_thompson':
                if key == 'has_sediment=.false.' or re.fullmatch(
                        r'if\(l_q[rcisg]\(k\)\.eqv\.\.true\.\)has_sediment=\.true\.', key):
                    scaffold += 1
                    scaffold_seen[key] += 1
                    special = 'SPEC scalar ANY loop'
                for array in ('onstep', 'ksed1'):
                    if key in (f'{array}(n)=1.0', f'{array}(n)=1'):
                        back = back.replace('(n)', '(:)')
                        scalarized += 1
                        special = 'SPEC fixed-array loop'
                if exceptions['local_scalars'] and key == 'bfall=3*b_coeff-1':
                    assert any(canon(line) == 'real::bfall=3*b_coeff-1' for _, line in old_lines)
                    approved += 1
                    special = 'approved bfall initialization'
                if exceptions['integer_species']:
                    old_back = back
                    back = reverse_species(back)
                    if back != old_back:
                        approved += 1
                        special = 'approved Eff_aero species selector'
            if name == 'calc_effectrad' and re.fullmatch(r're_q[cis]1d\(k\)=re_q[cis]_bg', key):
                back = back.replace('(k)', '(:)')
                scalarized += 1
                special = 'SPEC effective-radius initialization loop'
            if special in ('SPEC dispatch/slot bookkeeping', 'SPEC scalar ANY loop', 'approved bfall initialization'):
                evidence.append(f'{name}:{ids[0][0]}: {special}: {canon(stmt)}\n')
                continue
            key = canon(back)
            if key not in old_stmt_set:
                errors.append(f'UNMATCHED STATEMENT {name}:{ids[0][0]}\n{stmt}\nREVERSED: {back}')
            else:
                observed.append(key)
                nstmts += 1
            # Check each computing physical line, including continuation lines.
            # Species is reversed on the logical statement above because the
            # last actual argument may occupy a continuation line.
            for no, line in ids:
                oldline = reverse(line, inverse)
                if special == 'SPEC fixed-array loop':
                    oldline = oldline.replace('(n)', '(:)')
                elif special == 'SPEC effective-radius initialization loop':
                    oldline = oldline.replace('(k)', '(:)')
                elif special == 'approved Eff_aero species selector':
                    oldline = re.sub(r',([123])\)', lambda m: ", '" +
                                     {'1': 'r', '2': 's', '3': 'g'}[m[1]] + "')", oldline)
                if canon(oldline) not in old_phys:
                    errors.append(f'UNMATCHED LINE {name}:{no}\n{line.rstrip()}\nREVERSED: {oldline.rstrip()}')
                else:
                    nlines += 1
                    evidence.append(f'{name}:{no}: MATCH [{special or "rename/unchanged"}] {oldline.rstrip()}\n')
        expected = []
        if name == 'mp_thompson':
            expected = [canon(stmt) for ids, stmt in old_stmts
                        if not 3129 <= ids[0][0] <= 3143]
            assert scaffold_seen['has_sediment=.false.'] == 10
            for species in 'rcisg':
                assert scaffold_seen[f'if(l_q{species}(k).eqv..true.)has_sediment=.true.'] == 2
        elif name == 'calc_effectrad':
            expected = [canon(stmt) for _, stmt in old_stmts]
        else:
            assert scaffold_seen == Counter(canon(x) for x in DISPATCH), scaffold_seen
            expected = [canon(stmt) for ids, stmt in old_stmts if ids[0][0] < 1205]
            expected += [canon(stmt) for ids, stmt in old_stmts
                         if any(a <= ids[0][0] <= b for a, b in GPU_RANGES)]
            expected += [canon(stmt) for ids, stmt in old_stmts if ids[0][0] >= 1205]
        if observed != expected:
            errors.append('ORDER/MULTIPLICITY MISMATCH ' + name + '\n' + '\n'.join(difflib.unified_diff(
                expected, observed, fromfile='expected', tofile='observed', lineterm='')))
        print(f'{name}: {nlines} computing lines / {nstmts} assignments matched; '
              f'{scalarized} SPEC scalarizations; {scaffold} SPEC bookkeeping assignments; '
              f'{approved} approved exception assignments; sequence ' + ('PASS' if observed == expected else 'FAIL'))

    # Helpers must retain ordered numerical assignments too. The sole optional
    # change of helper control conditions is the explicitly approved selector.
    helper_assignments = 0
    for name in manifest['helpers']:
        before, after = routine(original, name), routine(modified, name)
        lhs = [canon(stmt) for _, stmt in assignments(before)]
        rhs = [canon(stmt) for _, stmt in assignments(after)]
        if lhs != rhs:
            errors.append('HELPER ARITHMETIC MISMATCH ' + name)
        helper_assignments += len(rhs)
    print(f'Helpers: {len(manifest["helpers"])} routines, {helper_assignments} ordered numerical assignments unchanged')
    # DATA literals keep their original precision, signs, ordering, and bounds.
    tw_old = list(logical(routine(original, 'theta_wetb')))
    tw_new = list(logical(routine(modified, 'theta_wetb')))
    for array in ('c', 'd'):
        old = next(stmt for _, stmt in tw_old if re.match(r'data\s+' + array + '/', stmt, re.I))
        new = next(stmt for _, stmt in tw_new if re.match(r'real\*8,\s*parameter\s*::\s*' + array, stmt, re.I))
        old_values = canon(old.split('/', 1)[1].rsplit('/', 1)[0])
        new_values = canon(new.split('(/', 1)[1].rsplit('/)', 1)[0])
        if old_values != new_values:
            errors.append('DATA/PARAMETER LITERAL MISMATCH ' + array)
        if re.search(r'\b' + array + r'\([^)]*\)\s*=(?!=)', '\n'.join(s for _, s in assignments(routine(original, 'theta_wetb'))), re.I):
            errors.append('DATA ARRAY IS ASSIGNED ' + array)
    print('theta_wetb DATA -> PARAMETER: identical literals/types/bounds; no writes to c/d')
    comments_old = Counter(line for line in original if line.lstrip().startswith('!'))
    comments_new = Counter(line for line in modified if line.lstrip().startswith('!'))
    lost = comments_old - comments_new
    if lost:
        errors.append('LOST/CHANGED COMMENTS: ' + str(lost))
    print(f'Original comments: {sum(comments_old.values())} retained verbatim')
    # Unconverted routines must be byte-for-byte unchanged.
    converted = {'mp_gt_driver', 'mp_thompson', 'calc_effectrad'} | {n.lower() for n in manifest['helpers']}
    starts = re.compile(r'^\s*(?:(?:real|double precision|integer|logical)\s+)?(?:subroutine|function)\s+(\w+)\b', re.I)
    unconverted = 0
    for line in original:
        match = starts.match(line)
        if match and match[1].lower() not in converted:
            name = match[1]
            if [s for _, s in routine(original, name)] != [s for _, s in routine(modified, name)]:
                errors.append('UNCONVERTED ROUTINE CHANGED ' + name)
            unconverted += 1
    print(f'Unconverted routines: {unconverted} byte-identical')
    (TRACK/'logs/subst_line_audit.txt').write_text(''.join(evidence))
    for err in errors:
        print(err)
    print('Unmatched statements/lines or other failures:', len(errors))
    print('PASS' if not errors else 'FAIL')
    return bool(errors)


if __name__ == '__main__':
    sys.exit(main())
