#!/usr/bin/env python3
"""Run the throwaway predicate probe with the W7 scratch/log/binding pattern."""
import argparse
from collections import Counter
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
WRFROOT = HERE.parent.parent.parent
SCRATCH = Path('/glade/derecho/scratch/fzhao/tmp')
BINDER = WRFROOT / 'diagnostics/noahmp_port/gpu_bind_pbs.sh'
DEFAULT_CASES = ('combo_2x2', 'null_rad_2x2')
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
    # Mask quoted strings and comments before finding the domains namelist.
    # This also avoids treating a slash or ! inside a quoted value as syntax.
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
    # Stage every regular support file, including dereferenced symlinks.
    # The fixture supplies both control inputs; run-directory backups are not inputs.
    return [path for path in sorted(canonical.iterdir()) if path.is_file()
            and path.suffix.lower() != '.exe'
            and not path.name.startswith(('namelist.input', 'input_sounding',
                                          'rsl.', 'wrfout', 'wrfinput', 'wrfbdy'))]


def invoke(command, cwd, log, timeout=1800):
    started = time.monotonic()
    error = None
    with log.open('xb') as stream:
        try:
            result = subprocess.run(command, cwd=cwd, stdout=stream,
                                    stderr=subprocess.STDOUT, timeout=timeout)
            rc = result.returncode
        except subprocess.TimeoutExpired:
            rc, error = 124, f'launch exceeded {timeout} seconds'
        except OSError as exc:
            rc, error = 127, str(exc)
        if error:
            stream.write((error + '\n').encode())
    return dict(command=command, rc=rc, elapsed_seconds=time.monotonic() - started,
                log=str(log), error=error)


def scan_probes(directory, ranks):
    per_rank = {f'{rank:04d}': Counter() for rank in range(ranks)}
    per_file = {}
    distinct = set()
    for path in sorted([*directory.glob('rsl.out.*'), *directory.glob('rsl.error.*')]):
        if not path.is_file():
            continue
        rank = path.name.rsplit('.', 1)[1]
        per_rank.setdefault(rank, Counter())
        hits = Counter()
        with path.open(errors='replace') as stream:
            for line in stream:
                position = line.find('PROBE: ')
                if position >= 0:
                    message = line[position:].strip()
                    distinct.add(message)
                    hits[message] += 1
                    per_rank[rank][message] += 1
        per_file[path.name] = dict(hits)
    values = {}
    conflicts = []
    for label, predicate, positive, negative in (
            ('residency', 'RRTMG_RESIDENCY', 'SUPPORTED', 'UNSUPPORTED'),
            ('noahmp', 'NOAHMP_GPU', 'CAPABLE', 'NOT_CAPABLE')):
        states = {match[1] for line in distinct
                  if (match := re.match(r'PROBE: ' + predicate + r'=(\w+)\b', line))}
        if states - {positive, negative}:
            conflicts.append(f'{predicate}: unknown states {sorted(states)}')
        if positive in states and negative in states:
            conflicts.append(f'{predicate}: both {positive} and {negative} observed')
        # If ranks disagree, retain both observations and flag the conflict.
        # Never report ABSENT for a predicate that did print.
        values[label] = negative if negative in states else positive if states else 'ABSENT'
    return dict(probe_lines=sorted(distinct),
                probe_count_per_rank={rank: sum(counts.values()) for rank, counts in per_rank.items()},
                probe_lines_per_rank={rank: dict(counts) for rank, counts in per_rank.items()},
                probe_lines_per_file=per_file, probe_conflicts=conflicts, **values)


def run_case(case, args, support):
    tag = re.sub(r'[^A-Za-z0-9_.-]', '_', os.environ.get('PBS_JOBID', 'manual'))
    scratch = Path(tempfile.mkdtemp(prefix=f'rrtmg-probe.{tag}.{case}.', dir=SCRATCH))
    ideal_dir, wrf_dir = scratch / 'ideal', scratch / 'wrf'
    ideal_dir.mkdir()
    wrf_dir.mkdir()
    row = dict(case=case, scratch=str(scratch), job_id=os.environ.get('PBS_JOBID'),
               node=os.uname().nodename, ideal=None, wrf=None,
               success_complete_wrf=False, wrfout_hashes={}, status='FAILED')
    ranks = 0
    try:
        frozen = args.fixture_root / case
        nx, ny, ranks = ranks_from_namelist(frozen / 'namelist.input')
        row.update(nproc_x=nx, nproc_y=ny, ranks=ranks, fixture=str(frozen))
        row['fixture_hashes'] = {name: sha(frozen / name)
                                 for name in ('namelist.input', 'input_sounding')}
        for directory in (ideal_dir, wrf_dir):
            for source in support:
                shutil.copy2(source, directory / source.name, follow_symlinks=True)
            for name in ('namelist.input', 'input_sounding'):
                shutil.copy2(frozen / name, directory / name, follow_symlinks=True)
        row['support_files'] = [path.name for path in support]
        command = ['mpiexec', '-n', str(ranks), str(BINDER)]
        row['ideal'] = invoke(command + [str(args.ideal)], ideal_dir, ideal_dir / 'launch.log')
        initial = sorted(ideal_dir.glob('wrfinput_d*'))
        if row['ideal']['rc'] == 0 and initial:
            row['initial_hashes'] = {path.name: sha(path) for path in initial}
            for source in initial + sorted(ideal_dir.glob('wrfbdy_d*')):
                shutil.copy2(source, wrf_dir / source.name)
            row['wrf'] = invoke(command + [str(args.wrf)], wrf_dir, wrf_dir / 'launch.log')
        else:
            row['error'] = 'ideal failed or produced no wrfinput_d*; WRF not launched'
    except (OSError, ValueError, RuntimeError) as exc:
        row['error'] = str(exc)
    finally:
        row.update(scan_probes(wrf_dir, ranks))
        completion = wrf_dir / 'rsl.error.0000'
        row['success_complete_wrf'] = (completion.is_file() and
            'SUCCESS COMPLETE WRF' in completion.read_text(errors='replace'))
        row['wrfout_hashes'] = {path.name: sha(path) for path in sorted(wrf_dir.glob('wrfout*'))
                                if path.is_file()}
        if row['wrf'] and row['wrf']['rc'] == 0 and row['success_complete_wrf']:
            row['status'] = 'COMPLETE'
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--wrf', type=Path, required=True)
    parser.add_argument('--ideal', type=Path, required=True)
    parser.add_argument('--fixture-root', type=Path, default=HERE.parent / 'fixtures')
    parser.add_argument('--cases', nargs='+', default=list(DEFAULT_CASES))
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    args.wrf = args.wrf.resolve(strict=True)
    args.ideal = args.ideal.resolve(strict=True)
    args.fixture_root = args.fixture_root.resolve(strict=True)
    for path in (args.wrf, args.ideal, BINDER):
        if not path.is_file() or not os.access(path, os.X_OK):
            raise RuntimeError(f'executable unavailable: {path}')
    if len(args.cases) != len(set(args.cases)) or any(
            not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]*', case) for case in args.cases):
        raise ValueError('--cases must contain unique simple fixture names')
    support = support_files()
    args.out = args.out.absolute()
    args.out.parent.mkdir(parents=True, exist_ok=True)
    pins = {str(path): sha(path) for path in (args.wrf, args.ideal, BINDER)}
    summary = dict(schema='probe_run/1', binaries_and_binder_sha256=pins,
                   canonical_support_root=str(WRFROOT / 'run'), cases={})
    # Reserve the output before launching anything; refuse an existing summary.
    with args.out.open('x') as stream:
        for case in args.cases:
            row = run_case(case, args, support)
            summary['cases'][case] = row
            print(f'PROBE_RESULT case={case} residency={row["residency"]} '
                  f'noahmp={row["noahmp"]} wrf={row["status"]}', flush=True)
        summary['binary_or_binder_changed'] = any(sha(Path(path)) != expected
                                                  for path, expected in pins.items())
        json.dump(summary, stream, indent=2, sort_keys=True)
        stream.write('\n')
    print(f'PROBE_SUMMARY={args.out}', flush=True)
    return int(summary['binary_or_binder_changed'] or any(
        row['status'] != 'COMPLETE' or row['residency'] == 'ABSENT'
        or row['noahmp'] == 'ABSENT' or row['probe_conflicts']
        for row in summary['cases'].values()))


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, ValueError, RuntimeError) as exc:
        print(f'PROBE_RUN_FAILED: {exc}', file=sys.stderr)
        raise SystemExit(1)
