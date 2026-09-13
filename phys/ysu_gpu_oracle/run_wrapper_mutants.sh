#!/usr/bin/env bash
set -euo pipefail
oracle_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
phys_dir=$(cd -- "$oracle_dir/.." && pwd)
wrapper_source="$phys_dir/module_bl_ysu.F"
export PYTHONDONTWRITEBYTECODE=1
protected=("$wrapper_source" "$phys_dir/module_bl_ysu.F.pre-gpu"
           "$phys_dir/physics_mmm/bl_ysu.F90" "$phys_dir/physics_mmm/bl_ysu.F90.pre-gpu")
before=$(sha256sum "${protected[@]}")

check_run() {
    python3 - "$@" <<'PY'
from pathlib import Path
import re
import sys

mode, directory, status = sys.argv[1:]
directory = Path(directory)
stdout = (directory / 'stdout.txt').read_text()
stderr = (directory / 'stderr.txt').read_text()
sections = {}
profile = None
for line in stdout.splitlines():
    match = re.match(r'^P([1-4]): ', line)
    if match:
        profile = int(match[1])
        sections[profile] = {'rows': {}, 'excluded': {}, 'zero': {}, 'result': None}
    elif line.startswith('P6:'):
        profile = None
    elif profile is not None:
        match = re.fullmatch(r'(\w+) (\d+) (\d+) (\d+)', line)
        if match:
            sections[profile]['rows'][match[1]] = tuple(map(int, match.groups()[1:]))
        match = re.fullmatch(r'(\w+) EXCLUDED \((.*)\)', line)
        if match:
            sections[profile]['excluded'][match[1]] = match[2]
        match = re.fullmatch(r'(\w+) ZERO-CHECK nelem=(\d+) nbad=(\d+)', line)
        if match:
            sections[profile]['zero'][match[1]] = tuple(map(int, match.groups()[1:]))
        elif line.startswith('WRAPPER: '):
            sections[profile]['result'] = line

try:
    assert set(sections) == {1, 2, 3, 4}, 'missing profiles (build failure or crash)'
    fields = set('rublten rvblten rthblten rqvblten rqcblten rqiblten rqmixblten '
                 'exch_h exch_m hpbl kpbl2d wstar delta u10 v10'.split())
    reasons = {
        'rqcblten': 'flag_qc=F: reference wrapper leaves rqcblten_hv uninitialized',
        'rqiblten': 'flag_qi=F: reference wrapper leaves rqiblten_hv uninitialized',
    }
    for p, s in sections.items():
        excluded = reasons if p in (3, 4) else {}
        assert s['excluded'] == excluded, f'P{p}: missing or excessive exclusions'
        assert set(s['rows']) == fields - excluded.keys(), f'P{p}: missing output comparisons'
        assert set(s['zero']) == excluded.keys(), f'P{p}: missing zero checks'
        assert all(row[0] == 2*32*60*32 for row in s['zero'].values()), f'P{p}: incomplete zero checks'
    assert all(s['result'] is not None for s in sections.values()), 'missing profile verdict'
    assert 'P6 SMOKE: PASS (completed; every tile output element finite; no identity claim)' in stdout, \
        'P6 smoke test failed or missing'
    if mode == 'CONTROL':
        assert status == '0', 'control failed'
        for p in (1, 2, 3, 4):
            assert sections[p]['result'] == 'WRAPPER: PASS', f'control P{p} is not identical'
            assert all(row[1:] == (0, 0) for row in sections[p]['rows'].values()), 'control differs'
            assert all(row[1] == 0 for row in sections[p]['zero'].values()), 'control zero check failed'
        print('CONTROL: P1/P2/P3/P4 PASS (exit 0; P3/P4 cloud ZERO-CHECKs PASS)')
    elif mode == 'W4':
        evidence = []
        for p in (1, 2):
            if sections[p]['rows']['rqiblten'][1] > 0:
                assert sections[p]['result'] == 'WRAPPER: FAIL', f'P{p}: identity failure not propagated'
                evidence.append(f'rqiblten identity P{p}')
        for p in (3, 4):
            nbad = sections[p]['zero']['rqiblten'][1]
            if nbad > 0:
                assert sections[p]['result'] == 'WRAPPER: FAIL', f'P{p}: zero-check failure not propagated'
                evidence.append(f'rqiblten ZERO-CHECK P{p} nbad={nbad}')
        assert evidence, ('W4 NOT DETECTED: uninitialized rqiblten_col happened to contain '
                          'positive zero in this host run; removing initialization was not exposed')
        assert status == '1', 'expected ordinary exit 1; crashes/build failures do not count'
        print(f'W4: detected (exit 1; {"; ".join(evidence)})')
    else:
        assert status == '1', 'expected ordinary exit 1; crashes/build failures do not count'
        assert stdout.count('WRAPPER: FAIL\n') == 4, 'expected four WRAPPER: FAIL lines'
        assert 'WRAPPER: PASS' not in stdout, 'a mutant profile survived'
        target = {'W1': 'rublten', 'W2': 'exch_h', 'W3': 'rqvblten'}[mode]
        for p in (1, 2):
            assert sections[p]['rows'][target][1] > 0, f'P{p} did not detect {mode} in {target}'
        print(f'{mode}: detected (exit 1; additional P1/P2 differences in {target})')
        for line in stdout.splitlines():
            if line == 'WRAPPER: FAIL':
                print(line)
except (AssertionError, KeyError) as error:
    sys.stdout.write(stdout)
    sys.stderr.write(stderr)
    sys.exit(f'{mode}: {error}; exit status was {status}')
PY
}

control_dir="$oracle_dir/tmp_wrap/control"
mkdir -p "$control_dir"
status=0
bash "$oracle_dir/build_wrapper_oracle.sh" "$wrapper_source" "$control_dir" \
    >"$control_dir/stdout.txt" 2>"$control_dir/stderr.txt" || status=$?
check_run CONTROL "$control_dir" "$status"

for mutant in W1 W2 W3 W4; do
    build_dir="$oracle_dir/tmp_wrap/$mutant"
    mkdir -p "$build_dir"
    python3 "$oracle_dir/prepare_wrapper_sources.py" "$mutant" "$wrapper_source" "$build_dir"
    status=0
    bash "$oracle_dir/build_wrapper_oracle.sh" "$build_dir/module_bl_ysu.F" "$build_dir" \
        >"$build_dir/stdout.txt" 2>"$build_dir/stderr.txt" || status=$?
    check_run "$mutant" "$build_dir" "$status"
done
[[ "$before" == "$(sha256sum "${protected[@]}")" ]]
printf '%s\n' 'WRAPPER MUTANTS: PASS'
