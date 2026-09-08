#!/usr/bin/env python3
"""Stage and compare the three R5 whole-model fixtures with pinned H/G binaries."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
PACKET = HERE.parent
WRFROOT = PACKET.parent.parent
BINDER = WRFROOT / 'diagnostics/noahmp_port/gpu_bind_pbs.sh'
COMPARATOR = WRFROOT / 'diagnostics/noahmp_port/w7_gates/compare_model.py'
COMPARE_PYTHON = Path('/glade/work/fzhao/conda-envs/export_data/bin/python')
COMPARE_INPUTS = (
    COMPARATOR.parent / 'G1_WRF_field_map.json',
    COMPARATOR.parent.parent / 'w6_oracle/matched_control_envelope.tsv',
)
EXPECTED_SHA256 = {
    'arm_h': '92b401f5d6d42a432a7118f47fc55040c525ddf5e97f3ff336a250c2ab327373',
    'arm_g': '673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17',
    'ideal': 'c4d56a4a77b14f7c3c6b1919a6e2b636615622c5bd6e589210b6cad0b833ae41',
}
DEFAULT_CASES = ('combo_2x2', 'null_rad_2x2', 'noah_rrtmg_2x2')
CONTROL_INPUTS = ('namelist.input', 'input_sounding')
SUPPORT_PATTERNS = ('*.TBL', 'RRTMG_LW_DATA', 'RRTMG_SW_DATA', 'CAM_ABS_DATA',
                    'CAM_AEROPT_DATA', 'CAMtr_volume_mixing_ratio',
                    'ozone*.formatted', 'aerosol*.formatted', 'NoahmpTable.TBL',
                    'snicar_*.nc')


def sha(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def ranks_from_namelist(path):
    # Same parsing as run_probe.py: ignore quoted strings and comments.
    text = re.sub(r"'(?:[^']|'')*'|\"(?:[^\"]|\"\")*\"|![^\n]*",
                  ' ', path.read_text())
    blocks = re.findall(r'&domains\b(.*?)(?:/|&end\b)', text, re.I | re.S)
    if len(blocks) != 1:
        raise ValueError(f'{path}: expected one &domains block')
    values = []
    for key in ('nproc_x', 'nproc_y'):
        found = re.findall(r'\b' + key + r'\s*=\s*([+-]?\d+)(?=\s|,|$)', blocks[0], re.I)
        if len(found) != 1 or int(found[0]) <= 0:
            raise ValueError(f'{path}: {key} must be an explicit positive integer')
        values.append(int(found[0]))
    return values[0], values[1], values[0] * values[1]


def support_files():
    canonical = WRFROOT / 'run'
    for pattern in SUPPORT_PATTERNS:
        matches = list(canonical.glob(pattern))
        if not matches or any(not path.is_file() for path in matches):
            raise RuntimeError(f'missing or broken support file: {canonical / pattern}')
    return [path for path in sorted(canonical.iterdir()) if path.is_file()
            and path.suffix.lower() != '.exe'
            and not path.name.startswith(('namelist.input', 'input_sounding',
                                          'rsl.', 'wrfout', 'wrfinput', 'wrfbdy'))]


def copy_files(sources, directory):
    for source in sources:
        destination = directory / source.name
        # Never overwrite or remove a prior artifact, including dangling symlinks.
        if os.path.lexists(destination):
            raise FileExistsError(f'refusing to overwrite {destination}')
        shutil.copy2(source, destination, follow_symlinks=True)


def write_json(path, value):
    with path.open('x') as stream:
        json.dump(value, stream, indent=2, sort_keys=True)
        stream.write('\n')


def invoke(command, cwd, log, timeout=1800):
    started = time.monotonic()
    error = None
    env = dict(os.environ, PYTHONDONTWRITEBYTECODE='1')
    with log.open('xb') as stream:
        try:
            result = subprocess.run(command, cwd=cwd, stdout=stream,
                                    stderr=subprocess.STDOUT, timeout=timeout, env=env)
            rc = result.returncode
        except subprocess.TimeoutExpired:
            rc, error = 124, f'launch exceeded {timeout} seconds'
        except OSError as exc:
            rc, error = 127, str(exc)
        if error:
            stream.write((error + '\n').encode())
    return dict(command=command, rc=rc, elapsed_seconds=time.monotonic() - started,
                log=str(log), error=error)


def new_arm(arm, scratch):
    # compare_model.exercise looks for logs under <scratch>/wrf.
    return dict(arm=arm, scratch=str(scratch / arm),
                run_dir=str(scratch / arm / 'wrf'), rc=None, launch=None,
                success_complete_wrf=False, initial_sha256=None,
                initial_hashes={}, wrfout_hashes={}, status='FAILED')


def run_arm(row, executable, command):
    directory = Path(row['run_dir'])
    try:
        # Recheck the actual copy immediately before this arm starts.
        if any(sha(directory / name) != expected
               for name, expected in row['initial_hashes'].items()):
            raise RuntimeError(f'{row["arm"]}: shared initial files changed before launch')
        row['launch'] = invoke(command + [str(executable)], directory, directory / 'launch.log')
        row['rc'] = row['launch']['rc']
    except (OSError, ValueError, RuntimeError) as exc:
        row['error'] = str(exc)
    finally:
        completion = directory / 'rsl.error.0000'
        row['success_complete_wrf'] = (completion.is_file() and
            'SUCCESS COMPLETE WRF' in completion.read_text(errors='replace'))
        row['wrfout_hashes'] = {path.name: sha(path)
                                for path in sorted(directory.glob('wrfout_d01*'))
                                if path.is_file()}
        if row['rc'] == 0 and row['success_complete_wrf']:
            row['status'] = 'COMPLETE'


def compare_output(case, filename, arms, directory):
    directory.mkdir(parents=True)
    for arm, row in arms.items():
        manifest = {case: dict(
            arm=arm, status=row['status'], scratch=row['scratch'],
            initial_sha256=row['initial_sha256'],
            outputs={filename: dict(path=str(Path(row['run_dir']) / filename),
                                    sha256=row['wrfout_hashes'][filename])})}
        write_json(directory / f'{arm}.json', manifest)
    # These arguments are manifests and a NEW DIRECTORY, as required by its parser.
    output = directory / 'comparison'
    command = [str(COMPARE_PYTHON), str(COMPARATOR),
               '--reference', str(directory / 'H.json'),
               '--candidate', str(directory / 'G.json'), '--output', str(output)]
    result = invoke(command, directory, directory / 'compare.log')
    result.update(summary_json=str(output / 'summary.json'), status='FAILED')
    if result['rc'] == 0:
        try:
            record = json.loads((output / 'summary.json').read_text())[case]
            if record['status'] not in ('EXACT', 'DIFFERENT'):
                raise ValueError(f'unexpected comparison status: {record["status"]}')
            result.update(status=record['status'], result=record)
        except (OSError, ValueError, KeyError, TypeError) as exc:
            result['error'] = f'cannot read comparator summary: {exc}'
    return result


def run_case(case, args, support):
    tag = re.sub(r'[^A-Za-z0-9_.-]', '_', os.environ.get('PBS_JOBID', 'manual'))
    scratch = Path(tempfile.mkdtemp(prefix=f'rrtmg-r5.{tag}.{case}.', dir=args.out.parent))
    ideal_dir = scratch / 'ideal'
    ideal_dir.mkdir()
    arms = {arm: new_arm(arm, scratch) for arm in ('H', 'G')}
    row = dict(case=case, scratch=str(scratch), job_id=os.environ.get('PBS_JOBID'),
               node=os.uname().nodename, ideal=None, arms=arms, errors=[],
               shared_initial_sha256=None, shared_initial_hashes={},
               shared_initial_identical=False, wrfout_identical=False, comparisons={})
    try:
        fixture = args.fixture_root / case
        copy_files(support, ideal_dir)
        copy_files([fixture / name for name in CONTROL_INPUTS], ideal_dir)
        nx, ny, ranks = ranks_from_namelist(ideal_dir / 'namelist.input')
        row.update(fixture=str(fixture), nproc_x=nx, nproc_y=ny, ranks=ranks,
                   fixture_hashes={name: sha(ideal_dir / name) for name in CONTROL_INPUTS},
                   support_files=[path.name for path in support])
        command = ['mpiexec', '-n', str(ranks), str(BINDER)]
        # Exactly one ideal invocation per fixture, using the pinned H ideal.exe.
        row['ideal'] = invoke(command + [str(args.ideal)], ideal_dir, ideal_dir / 'launch.log')
        if row['ideal']['rc'] != 0 or not (ideal_dir / 'wrfinput_d01').is_file():
            raise RuntimeError('ideal failed or produced no wrfinput_d01; neither arm launched')
        initial = [ideal_dir / 'wrfinput_d01']
        if (ideal_dir / 'wrfbdy_d01').is_file():
            initial.append(ideal_dir / 'wrfbdy_d01')
        shared = {path.name: sha(path) for path in initial}
        row.update(shared_initial_hashes=shared, shared_initial_sha256=shared['wrfinput_d01'])
        # Both arms receive copies of this one staged set before either WRF runs.
        staged = [ideal_dir / path.name for path in support]
        staged += [ideal_dir / name for name in CONTROL_INPUTS]
        for arm in arms.values():
            directory = Path(arm['run_dir'])
            directory.mkdir(parents=True)
            copy_files(staged + initial, directory)
            arm['initial_hashes'] = {path.name: sha(directory / path.name) for path in initial}
            arm['initial_sha256'] = arm['initial_hashes']['wrfinput_d01']
        # Explicit runtime checks remain active even under python -O.
        if not (arms['H']['initial_sha256'] == arms['G']['initial_sha256']
                == row['shared_initial_sha256']):
            raise RuntimeError('shared wrfinput SHA256 mismatch; neither arm launched')
        if any(arm['initial_hashes'] != shared for arm in arms.values()):
            raise RuntimeError('shared initial/boundary SHA256 mismatch; neither arm launched')
        row['shared_initial_identical'] = True
        run_arm(arms['H'], args.arm_h, command)
        run_arm(arms['G'], args.arm_g, command)
    except (OSError, ValueError, RuntimeError) as exc:
        row['errors'].append(str(exc))

    h, g = (arms[arm]['wrfout_hashes'] for arm in ('H', 'G'))
    # Compare filename -> SHA256 mappings; two absent output sets are not evidence.
    row['wrfout_identical'] = bool(h) and h == g
    row['missing_outputs'] = {'H': sorted(set(g) - set(h)), 'G': sorted(set(h) - set(g))}
    if not h or not g:
        row['errors'].append('one or both arms produced no wrfout_d01* files')
    if set(h) != set(g):
        row['errors'].append('H/G output filename sets differ')
    for index, filename in enumerate(sorted(set(h) & set(g)), start=1):
        try:
            row['comparisons'][filename] = compare_output(
                case, filename, arms, scratch / 'comparisons' / f'{index:03d}')
        except (OSError, ValueError, RuntimeError) as exc:
            row['comparisons'][filename] = dict(status='FAILED', error=str(exc), rc=None)
    row['null_control_failed'] = (case == 'null_rad_2x2' and not row['wrfout_identical'])
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--arm-h', type=Path, required=True, help='G2 relinked H wrf.exe (SHA256 enforced)')
    parser.add_argument('--arm-g', type=Path, required=True, help='G2 relinked G wrf.exe (SHA256 enforced)')
    parser.add_argument('--ideal', type=Path, required=True, help='pinned H full-build ideal.exe; run once per fixture')
    parser.add_argument('--fixture-root', type=Path, default=PACKET / 'fixtures',
                        help='fixture directory (default: ../fixtures relative to this script)')
    parser.add_argument('--cases', nargs='+', default=list(DEFAULT_CASES),
                        help='fixture names (default: %(default)s)')
    parser.add_argument('--out', type=Path, required=True, help='new summary JSON path inside the authorized packet')
    args = parser.parse_args()

    # Verify all three gates before creating output or staging anything.
    binaries = {}
    for name, expected in EXPECTED_SHA256.items():
        path = getattr(args, name).resolve(strict=True)
        actual = sha(path)
        if actual != expected:
            raise RuntimeError(f'{name} SHA256 mismatch: {path}\nexpected {expected}\nactual   {actual}')
        if not os.access(path, os.X_OK):
            raise RuntimeError(f'executable unavailable: {path}')
        setattr(args, name, path)
        binaries[name] = dict(path=str(path), sha256=actual, expected_sha256=expected)
    for path in (BINDER, COMPARE_PYTHON):
        if not path.is_file() or not os.access(path, os.X_OK):
            raise RuntimeError(f'executable unavailable: {path}')
    for path in (COMPARATOR, *COMPARE_INPUTS):
        if not path.is_file():
            raise RuntimeError(f'comparator input unavailable: {path}; no substitute comparator is used')
    if len(args.cases) != len(set(args.cases)) or any(
            not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]*', case) for case in args.cases):
        raise ValueError('--cases must contain unique simple fixture names')
    args.fixture_root = args.fixture_root.resolve(strict=True)
    for case in args.cases:
        for name in CONTROL_INPUTS:
            if not (args.fixture_root / case / name).is_file():
                raise RuntimeError(f'missing fixture input: {args.fixture_root / case / name}')
        ranks_from_namelist(args.fixture_root / case / 'namelist.input')
    support = support_files()
    args.out = args.out.resolve()
    try:
        args.out.relative_to(PACKET)
    except ValueError:
        raise ValueError(f'--out must be inside the authorized packet: {PACKET}') from None
    args.out.parent.mkdir(parents=True, exist_ok=True)
    pins = {str(path): sha(path) for path in (BINDER, COMPARATOR, *COMPARE_INPUTS)}
    pins.update({value['path']: value['sha256'] for value in binaries.values()})
    summary = dict(schema='r5_run/1', binaries=binaries, pinned_files_sha256=pins,
                   comparator_python=str(COMPARE_PYTHON),
                   canonical_support_root=str(WRFROOT / 'run'), cases={})
    # Reserve a new summary before any MPI. Checkpoint only this newly created file.
    with args.out.open('x') as stream:
        def checkpoint():
            stream.seek(0)
            json.dump(summary, stream, indent=2, sort_keys=True)
            stream.write('\n')
            stream.truncate()
            stream.flush()

        checkpoint()
        for case in args.cases:
            row = run_case(case, args, support)
            summary['cases'][case] = row
            checkpoint()
            print(f'R5_RUN case={case} H={row["arms"]["H"]["status"]} '
                  f'G={row["arms"]["G"]["status"]} '
                  f'wrfout_identical={str(row["wrfout_identical"]).lower()}', flush=True)
        summary['changed_pinned_files'] = [path for path, expected in pins.items()
                                            if not Path(path).is_file() or sha(Path(path)) != expected]
        # Exit status reports execution/control errors only. DIFFERENT is never PASS.
        summary['execution_failed'] = bool(summary['changed_pinned_files']) or any(
            row['errors'] or not row['shared_initial_identical'] or row['null_control_failed']
            or any(arm['status'] != 'COMPLETE' for arm in row['arms'].values())
            or any(comp['status'] == 'FAILED' for comp in row['comparisons'].values())
            for row in summary['cases'].values())
        checkpoint()
    print(f'R5_SUMMARY={args.out}', flush=True)
    return int(summary['execution_failed'])


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, ValueError, RuntimeError) as exc:
        print(f'R5_RUN_FAILED: {exc}', file=sys.stderr)
        raise SystemExit(1)
