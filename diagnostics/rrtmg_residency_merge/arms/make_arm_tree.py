#!/usr/bin/env python3
"""Make an isolated gated arm with exactly three hash-pinned source replacements.

--dry-run skips rsync and rehearses the replacements in memory, including the
GPU path count, both arms' hash gates and a marked preview manifest.
--selftest exercises both arms in retained local fixture directories.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import stat
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
PACKET = HERE.parent
DEFAULT_REPO = PACKET.parent.parent
SCRATCH = Path('/glade/derecho/scratch/fzhao/tmp')
RADIATION_SOURCES = ('phys/module_ra_rrtmg_lw.F', 'phys/module_ra_rrtmg_sw.F',
                     'phys/module_radiation_driver.F')
COMMITS = {'H': '3cad70d595d02808d8b9ac66bf7d5a396dbf28d2',
           'G': 'a7e95a5eabeca9cad830cbcd8eacb6bcde527c5b'}


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def inside(path, root):
    return path == root or root in path.parents


def gpu_count(root):
    count = sum(1 for base, dirs, files in os.walk(root / 'phys/noahmp')
                for name in dirs + files if re.fullmatch(r'Gpu.*\.F90', name))
    require(count == 160, f'expected 160 Gpu*.F90 paths, found {count} in {root}')
    return count


def load_pins(repo):
    path = repo / 'diagnostics/rrtmg_residency_merge/r0/target_pin.json'
    data = path.read_bytes()
    pins = json.loads(data)['arms']
    for arm, commit in COMMITS.items():
        require(pins[arm]['commit'] == commit, f'unexpected arm {arm} commit')
        require(set(pins[arm]['abc23_sources']) == set(RADIATION_SOURCES),
                f'unexpected arm {arm} pin keys')
    return path, sha(data), pins


def verify_hashes(hashes, arm, pins):
    other = 'G' if arm == 'H' else 'H'
    require(set(hashes) == set(RADIATION_SOURCES), 'unexpected replacement paths')
    for rel, got in hashes.items():
        expected = pins[arm]['abc23_sources'][rel]
        require(got == expected,
                f'arm {arm} hash mismatch: {rel}: expected {expected}, got {got}')
        require(got != pins[other]['abc23_sources'][rel],
                f'arm {arm} equals opposite arm {other}: {rel}: {got}')


def plan_replacements(repo, arm, pins):
    # Capture git's stdout as BYTES: never decode or normalize source newlines.
    replacements = {
        rel: subprocess.run(['git', '-C', str(repo), 'show',
                             f'{pins[arm]["commit"]}:{rel}'],
                            check=True, capture_output=True).stdout
        for rel in RADIATION_SOURCES
    }
    verify_hashes({rel: sha(data) for rel, data in replacements.items()}, arm, pins)
    return replacements


def untouched_snapshot(tree):
    """Hash every other regular file; record directory modes and symlink targets.

    Do not follow symlinks or include access times, which reads can change.
    Only the three explicit radiation paths are exempt from this audit.
    """
    def walk_failed(error):
        raise error

    snapshot = {}
    for base, dirs, files in os.walk(tree, followlinks=False, onerror=walk_failed):
        for name in dirs + files:
            path = Path(base) / name
            rel = path.relative_to(tree).as_posix()
            if rel in RADIATION_SOURCES:
                continue
            info = path.lstat()
            if stat.S_ISLNK(info.st_mode):
                value = ('symlink', info.st_mode, os.readlink(path))
            elif stat.S_ISDIR(info.st_mode):
                value = ('directory', info.st_mode)
            elif stat.S_ISREG(info.st_mode):
                digest = hashlib.sha256()
                with path.open('rb') as stream:
                    for chunk in iter(lambda: stream.read(1024 * 1024), b''):
                        digest.update(chunk)
                value = ('file', info.st_mode, info.st_size, info.st_mtime_ns,
                         digest.hexdigest())
            else:
                raise RuntimeError(f'unsupported entry in copy: {path}')
            snapshot[rel] = value
    return snapshot


def verify_untouched(tree, before):
    after = untouched_snapshot(tree)
    changed = sorted(rel for rel in before.keys() | after.keys()
                     if before.get(rel) != after.get(rel))
    require(not changed, f'copy changed outside the three radiation sources: {changed}')


def apply_replacements(tree, replacements, arm, pins):
    require(set(replacements) == set(RADIATION_SOURCES), 'unexpected replacement paths')
    verify_hashes({rel: sha(data) for rel, data in replacements.items()}, arm, pins)
    for rel in RADIATION_SOURCES:
        path = tree / rel
        require(not path.is_symlink() and inside(path.resolve(), tree)
                and path.is_file() and path.stat().st_nlink == 1,
                f'replacement target is not an isolated regular file: {path}')
    before = untouched_snapshot(tree)
    for rel, data in replacements.items():
        (tree / rel).write_bytes(data)
        require((tree / rel).read_bytes() == data, f'byte-for-byte write failed: {rel}')
    hashes = {rel: sha((tree / rel).read_bytes()) for rel in RADIATION_SOURCES}
    verify_hashes(hashes, arm, pins)
    verify_untouched(tree, before)
    audit = dict(verified=True, entries=len(before),
                 snapshot_sha256=sha(json.dumps(before, sort_keys=True).encode('utf-8')))
    return hashes, audit


def expect_failure(action, message):
    try:
        action()
    except RuntimeError as exc:
        require(message in str(exc), f'unexpected selftest failure: {exc}')
    else:
        raise RuntimeError(f'selftest failed to reject: {message}')


def selftest(repo):
    _, _, pins = load_pins(repo)
    count = gpu_count(repo)
    replacements = {arm: plan_replacements(repo, arm, pins) for arm in COMMITS}
    # No TemporaryDirectory: keep the evidence; never delete existing files.
    retained = Path(tempfile.mkdtemp(prefix='selftest.', dir=HERE)).resolve()
    for arm in COMMITS:
        other = 'G' if arm == 'H' else 'H'
        tree = retained / arm / 'tree'
        # Seed each fixture with the OPPOSITE arm, forcing all three replacements.
        for rel, data in replacements[other].items():
            path = tree / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        sentinel = tree / 'untouched.bin'
        sentinel.write_bytes(b'unchanged fixture\x00\xff\r\n')
        (tree / 'untouched.link').symlink_to('untouched.bin')
        before = untouched_snapshot(tree)
        wrong = {rel: sha(data) for rel, data in replacements[other].items()}
        expect_failure(lambda: verify_hashes(wrong, arm, pins), 'hash mismatch')
        hashes, _ = apply_replacements(tree, replacements[arm], arm, pins)
        verify_untouched(tree, before)
        same_pins = {name: dict(pin, abc23_sources=dict(hashes))
                     for name, pin in pins.items()}
        expect_failure(lambda: verify_hashes(hashes, arm, same_pins), 'equals opposite arm')
        sentinel.write_bytes(b'intentional tamper for the negative selftest\n')
        expect_failure(lambda: verify_untouched(tree, before),
                       'copy changed outside the three radiation sources')
        print(f'SELFTEST_ARM={arm} COMMIT={pins[arm]["commit"]}')
        for rel, digest in hashes.items():
            print(f'SELFTEST_SOURCE_SHA256 arm={arm} {rel}={digest}')
    print(f'SELFTEST_GPU_F90_COUNT={count}')
    print('SELFTEST OK (both arms; exact bytes; opposite-arm/no-op rejection; '
          f'untouched-file audit and tamper rejection); retained={retained}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, default=DEFAULT_REPO)
    parser.add_argument('--tree', type=Path)
    parser.add_argument('--arm', choices=('H', 'G'))
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--dry-run', action='store_true')
    mode.add_argument('--selftest', action='store_true')
    args = parser.parse_args()
    repo = args.repo.resolve(strict=True)
    if args.selftest:
        require(args.tree is None, '--selftest manages its own local temporary directory')
        selftest(repo)
        return 0
    require(args.arm is not None, '--arm H or --arm G is required unless --selftest is used')
    require(args.tree is not None, '--tree is required unless --selftest is used')
    tree = args.tree.absolute()
    require(tree == tree.resolve(), f'destination contains symlinks or ..: {tree}')
    allowed = (SCRATCH, PACKET) if args.dry_run else (SCRATCH,)
    require(any(inside(tree.parent, root) and tree != root for root in allowed),
            f'destination must be beneath one of: {allowed}')
    require(not inside(repo, tree), 'destination must not contain the input repository')
    require(args.dry_run or not inside(tree, repo), 'copy destination must be outside repo')
    require(not tree.exists() and not tree.is_symlink(), f'refusing to reuse destination: {tree}')
    manifest_path = tree.parent / 'arm_tree_manifest.json'
    require(not manifest_path.exists() and not manifest_path.is_symlink(),
            f'refusing to overwrite manifest: {manifest_path}')
    pin_path, pin_sha256, pins = load_pins(repo)
    replacements = plan_replacements(repo, args.arm, pins)
    count = gpu_count(repo)
    # --exclude=/diagnostics/ is NOT optional and NOT a tidiness choice.  The repo is
    # 573 GB, of which 572 GB is diagnostics/ (measured 2026-09-07); the WRF source tree
    # proper is 1.3 GB.  Without this exclude the copy takes hours and can exhaust the
    # scratch quota, and it copies nothing ./compile reads.  The leading slash anchors
    # the pattern to the transfer root so a phys/diagnostics/ would still be copied.
    # This matches the house harness, whose docstring calls its copy "source-only".
    command = ['rsync', '-a', '--exclude=/diagnostics/', '--exclude=.git',
               '--exclude=*.o', '--exclude=*.mod',
               '--exclude=*.a', '--exclude=*.exe', '--', str(repo) + '/', str(tree) + '/']
    tree.parent.mkdir(parents=True, exist_ok=True)
    if args.dry_run:
        inspected = repo
        hashes = {rel: sha(data) for rel, data in replacements.items()}
        verify_hashes(hashes, args.arm, pins)
        audit = dict(verified=False, reason='dry run: no copied tree or source writes')
    else:
        tree.mkdir(exist_ok=False)
        subprocess.run(command, check=True)
        inspected = tree
        count = gpu_count(tree)
        hashes, audit = apply_replacements(tree, replacements, args.arm, pins)
    manifest = dict(schema='arm_tree/1', arm=args.arm, commit=pins[args.arm]['commit'],
                    destination=str(tree), repo=str(repo), dry_run=args.dry_run,
                    inspected_tree=str(inspected), rsync_command=command,
                    pin_path=str(pin_path), pin_sha256=pin_sha256, gpu_f90_count=count,
                    post_write_source_hashes=hashes, opposite_arm_hashes_differ=True,
                    untouched_outside_radiation=audit)
    with manifest_path.open('x') as stream:
        json.dump(manifest, stream, indent=2, sort_keys=True)
        stream.write('\n')
    if args.dry_run:
        print('DRY_RUN: validated commit bytes and both-arm hash gates; '
              'replacements rehearsed in memory; no tree copied')
        print('RSYNC_NOT_RUN=' + shlex.join(command))
    print(f'ARM_NAME={args.arm}')
    print(f'ARM_COMMIT={pins[args.arm]["commit"]}')
    for rel, digest in hashes.items():
        print(f'ARM_SOURCE_SHA256 {rel}={digest}')
    print('ARM_OPPOSITE_HASHES_DIFFER=YES')
    print(f'ARM_GPU_F90_COUNT={count}')
    print(f'ARM_TREE_MANIFEST={manifest_path}')
    return 0


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        print(f'ARM_TREE_FAILED: {exc}', file=sys.stderr)
        raise SystemExit(1)
