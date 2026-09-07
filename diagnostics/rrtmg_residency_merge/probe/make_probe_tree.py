#!/usr/bin/env python3
"""Make a throwaway arm-G probe copy; never patch the input repository.

--dry-run skips rsync and rehearses both edits in memory against the input
working tree, including hashes, count, anchors and a marked preview manifest.
--selftest copies only the two edit targets into a retained local temp directory.
"""
import argparse
import difflib
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
PACKET = HERE.parent
DEFAULT_REPO = PACKET.parent.parent
SCRATCH = Path('/glade/derecho/scratch/fzhao/tmp')
RADIATION = 'phys/module_radiation_driver.F'
NOAHMP = 'phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90'
IO_TYPE = 'phys/noahmp/drivers/wrf/NoahmpIOVarType.F90'
RADIATION_SOURCES = (RADIATION, 'phys/module_ra_rrtmg_lw.F',
                     'phys/module_ra_rrtmg_sw.F')
RADIATION_INSERT = """! PROBE ONLY -- not part of any gated arm.
      IF ( itimestep .LE. 2 ) THEN
         IF ( residency_supported ) THEN
            CALL wrf_message( 'PROBE: RRTMG_RESIDENCY=SUPPORTED' )
         ELSE
            CALL wrf_message( 'PROBE: RRTMG_RESIDENCY=UNSUPPORTED' )
         END IF
      END IF
"""
NOAHMP_INSERT = """    ! PROBE ONLY -- not part of any gated arm.
    if (NoahmpIO%ITIMESTEP <= 2) then
      if (capable) then
        call wrf_message('PROBE: NOAHMP_GPU=CAPABLE')
      else
        call wrf_message('PROBE: NOAHMP_GPU=NOT_CAPABLE')
      end if
    end if
"""


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def inside(path, root):
    return path == root or root in path.parents


def source_bytes(root, relative):
    path = root / relative
    require(inside(path.resolve(), root), f'source link escapes tree: {path}')
    return path.read_bytes()


def verify_inputs(root, pins):
    count = sum(1 for base, dirs, files in os.walk(root / 'phys/noahmp')
                for name in dirs + files if re.fullmatch(r'Gpu.*\.F90', name))
    require(count == 160, f'expected 160 Gpu*.F90 paths, found {count} in {root}')
    before = {rel: sha(source_bytes(root, rel)) for rel in RADIATION_SOURCES}
    for rel, got in before.items():
        require(got == pins[rel],
                f'arm G hash mismatch: {root / rel}: expected {pins[rel]}, got {got}')
    component = verify_timestep(source_bytes(root, IO_TYPE))
    return count, before, component


def verify_timestep(data):
    text = data.decode('utf-8')
    block = re.search(r'^\s*type\s*,\s*public\s*::\s*NoahmpIO_type\b(.*?)'
                      r'^\s*end\s+type\s+NoahmpIO_type\b', text, re.I | re.M | re.S)
    require(block is not None, 'cannot locate NoahmpIO_type definition')
    field = re.search(r'^\s*integer\s*::\s*(ITIMESTEP)\s*(?:!.*)?$',
                      block[1], re.I | re.M)
    require(field is not None, 'NoahmpIO_type has no integer ITIMESTEP component')
    return field[1]


def routine_bounds(lines, name):
    starts = [i for i, line in enumerate(lines)
              if re.match(r'\s*subroutine\s+' + name + r'\s*\(', line, re.I)]
    ends = [i for i, line in enumerate(lines)
            if re.match(r'\s*end\s+subroutine\s+' + name + r'\s*$', line, re.I)]
    require(len(starts) == len(ends) == 1 and starts[0] < ends[0],
            f'cannot uniquely bound subroutine {name}')
    return starts[0], ends[0]


def insert_bytes(data, after, insertion):
    """Keep every original byte, including Noah-MP's CRLF line endings."""
    lines = data.splitlines(keepends=True)
    anchor = lines[after]
    require(anchor.endswith(b'\n'), 'insertion anchor has no line ending')
    newline = b'\r\n' if anchor.endswith(b'\r\n') else b'\n'
    addition = insertion.encode('ascii').replace(b'\n', newline)
    offset = sum(map(len, lines[:after + 1]))
    patched = data[:offset] + addition + data[offset:]
    require(patched[:offset] + patched[offset + len(addition):] == data,
            'edit changed bytes outside insertion')
    return patched, dict(after_original_line=after + 1,
                         first_inserted_line=after + 2,
                         last_inserted_line=after + 1 + len(insertion.splitlines()),
                         inserted_line_numbers=list(range(after + 2,
                             after + 2 + len(insertion.splitlines()))),
                         newline='CRLF' if newline == b'\r\n' else 'LF')


def patch_radiation(data):
    require(b'PROBE: ' not in data, 'radiation source is already instrumented')
    lines = data.decode('utf-8').splitlines()
    start, end = routine_bounds(lines, 'radiation_driver')
    anchors = [i for i, line in enumerate(lines)
               if line == '   residency_supported = .false.']
    require(len(anchors) == 1, 'residency initialization is absent or ambiguous')
    anchor = anchors[0]
    guard = '#if (EM_CORE == 1) && (WRF_CHEM == 0) && (WRF_CMAQ == 0)'
    require(start < anchor < end and lines[anchor + 1] == guard,
            'expected residency #if immediately after initialization')
    # Scan by content. A nested conditional or alternate branch changes the
    # known guard shape and must be reviewed, not silently skipped.
    closing = None
    for i in range(anchor + 2, end):
        directive = re.match(r'\s*#\s*(\w+)\b', lines[i])
        if directive:
            require(directive[1] not in ('if', 'ifdef', 'ifndef', 'else', 'elif'),
                    f'unexpected conditional inside residency guard at line {i + 1}')
            if directive[1] == 'endif':
                closing = i
                break
    require(closing is not None, 'residency guard has no #endif in radiation_driver')
    declaration = '\n'.join(lines[start:anchor])
    require(re.search(r'^\s*integer\s*,\s*intent\(in\s*\)\s*::[^\n]*\bitimestep\b',
                      declaration, re.I | re.M), 'itimestep is not INTENT(IN) in this routine')
    return insert_bytes(data, closing, RADIATION_INSERT)


def patch_noahmp(data):
    require(b'PROBE: ' not in data, 'Noah-MP source is already instrumented')
    lines = data.decode('utf-8').splitlines()
    start, end = routine_bounds(lines, 'NoahmpDriverMain')
    anchors = [i for i, line in enumerate(lines)
               if line == '    capable = NoahmpGpuCapable(NoahmpIO)']
    require(len(anchors) == 1 and start < anchors[0] < end,
            'Noah-MP capability assignment is absent, ambiguous or outside routine')
    return insert_bytes(data, anchors[0], NOAHMP_INSERT)


def plan_edits(root):
    originals = {rel: source_bytes(root, rel) for rel in (RADIATION, NOAHMP)}
    edits = {RADIATION: patch_radiation(originals[RADIATION]),
             NOAHMP: patch_noahmp(originals[NOAHMP])}
    return originals, edits


def apply_edits(tree, originals, edits):
    for rel in edits:
        path = tree / rel
        require(not path.is_symlink() and inside(path.resolve(), tree),
                f'edit target is not an isolated regular file: {path}')
        require(path.read_bytes() == originals[rel], f'edit target changed: {path}')
    for rel, (patched, _) in edits.items():
        (tree / rel).write_bytes(patched)
        require((tree / rel).read_bytes() == patched, f'patch write failed: {rel}')


def selftest(repo):
    verify_timestep(source_bytes(repo, IO_TYPE))
    # No TemporaryDirectory: keep the evidence; never delete existing files.
    tree = Path(tempfile.mkdtemp(prefix='selftest.', dir=HERE)).resolve()
    for rel in (RADIATION, NOAHMP):
        dest = tree / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(repo / rel, dest, follow_symlinks=True)
    originals, edits = plan_edits(tree)
    apply_edits(tree, originals, edits)
    for rel in (RADIATION, NOAHMP):
        # Normalize newlines only for displaying the diff, not for file writes.
        old = originals[rel].decode('utf-8').splitlines()
        new = (tree / rel).read_bytes().decode('utf-8').splitlines()
        for line in difflib.unified_diff(old, new, fromfile='a/' + rel,
                                         tofile='b/' + rel, lineterm=''):
            print(line)
    print(f'SELFTEST OK (two inserts; original bytes preserved); retained={tree}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, default=DEFAULT_REPO)
    parser.add_argument('--tree', type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--dry-run', action='store_true')
    mode.add_argument('--selftest', action='store_true')
    args = parser.parse_args()
    repo = args.repo.resolve(strict=True)
    if args.selftest:
        require(args.tree is None, '--selftest manages its own local temporary directory')
        selftest(repo)
        return 0
    require(args.tree is not None, '--tree is required unless --selftest is used')
    tree = args.tree.absolute()
    require(tree == tree.resolve(), f'destination contains symlinks or ..: {tree}')
    allowed = (SCRATCH, PACKET) if args.dry_run else (SCRATCH,)
    require(any(inside(tree.parent, root) and tree != root for root in allowed),
            f'destination must be beneath one of: {allowed}')
    require(not inside(repo, tree), 'destination must not contain the input repository')
    require(args.dry_run or not inside(tree, repo), 'copy destination must be outside repo')
    require(not tree.exists(), f'refusing to reuse destination: {tree}')
    manifest_path = tree.parent / 'probe_tree_manifest.json'
    require(not manifest_path.exists() and not manifest_path.is_symlink(),
            f'refusing to overwrite manifest: {manifest_path}')
    pin_path = repo / 'diagnostics/rrtmg_residency_merge/r0/target_pin.json'
    pin = json.loads(pin_path.read_text())['arms']['G']
    require(set(pin['abc23_sources']) == set(RADIATION_SOURCES), 'unexpected arm G pin keys')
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
    else:
        tree.mkdir(exist_ok=False)
        subprocess.run(command, check=True)
        inspected = tree
    count, before, component = verify_inputs(inspected, pin['abc23_sources'])
    originals, edits = plan_edits(inspected)
    if not args.dry_run:
        apply_edits(tree, originals, edits)
    after = {rel: sha(edits[rel][0]) if rel in edits else before[rel]
             for rel in RADIATION_SOURCES}
    if not args.dry_run:
        require(after == {rel: sha(source_bytes(tree, rel)) for rel in RADIATION_SOURCES},
                'post-patch source hash verification failed')
    manifest = dict(schema='probe_tree/1', destination=str(tree), repo=str(repo),
                    dry_run=args.dry_run, inspected_tree=str(inspected),
                    rsync_command=command, base_arm='G', base_commit=pin['commit'],
                    pin_path=str(pin_path), pin_sha256=sha(pin_path.read_bytes()),
                    gpu_f90_count=count, noahmp_timestep_component=component,
                    pre_patch_source_hashes=before, post_patch_source_hashes=after,
                    edits={rel: dict(info, pre_patch_sha256=sha(originals[rel]),
                                     post_patch_sha256=sha(patched))
                           for rel, (patched, info) in edits.items()})
    with manifest_path.open('x') as stream:
        json.dump(manifest, stream, indent=2, sort_keys=True)
        stream.write('\n')
    if args.dry_run:
        print('DRY_RUN: validated working-tree inputs; patches rehearsed in memory; no tree copied')
        print('RSYNC_NOT_RUN=' + shlex.join(command))
    print(f'PROBE_GPU_F90_COUNT={count}')
    print(f'PROBE_TREE_MANIFEST={manifest_path}')
    return 0


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, RuntimeError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        print(f'PROBE_TREE_FAILED: {exc}', file=sys.stderr)
        raise SystemExit(1)
