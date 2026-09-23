#!/usr/bin/env python3
"""Regenerate a phase-17 candidate's sources from the repository HEAD.

    python3 make_candidate.py <name> [HUNKS=-tag,...]

Writes src/<name>/<path> for every file the candidate touches, starting from
`git show HEAD:<path>` so the result is reproducible from git alone and the repository
working tree is never modified.  Prints a per-hunk manifest and a sha256 per file.

GATES, applied here and again inside build_candidate.pbs:
  * every anchor must occur exactly once in HEAD's copy
  * an 'acc' hunk must differ from its anchor only by added `!$acc` lines -- proved by
    stripping every `!$acc` line from candidate and base and requiring byte equality
  * a 'stmt' hunk's diff is printed in full and its sha256 recorded, so an unintended
    executable change cannot pass unnoticed

HUNKS=-tag drops every hunk whose label starts with "tag:".  Use it to rebuild without a
sub-group that the compiler rejected, without editing candidates.py.
"""
import subprocess, sys, os, hashlib, difflib, importlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
import candidates as C


# phys/noahmp is a recorded-but-NOT-CHECKED-OUT submodule: `git submodule status` reports
# "-5da0b241...", so its files exist only on disk and `git show HEAD:phys/noahmp/...` fails.
# The 385-file GPU port lives in patches/noahmp_gpu_port/ and in the working tree, nowhere in a
# git object.  For those paths the baseline is a pristine copy pinned by sha256 under baseline/,
# and the gate is that hash rather than git.
NOGIT = 'phys/noahmp/'

def head_copy(path):
    if path.startswith(NOGIT):
        f = os.path.join(HERE, 'baseline', path)
        if not os.path.exists(f):
            sys.exit('FAIL: no pinned baseline for %s -- copy it into patches/phase17_candidates/baseline/' % path)
        want = None
        for l in open(os.path.join(HERE, 'baseline', 'SHA256SUMS')):
            h, n = l.split()
            if n == path: want = h
        live = os.path.join(ROOT, path)
        got = hashlib.sha256(open(live, 'rb').read()).hexdigest()
        if want != got:
            sys.exit('FAIL: %s in the working tree is %s, pinned baseline is %s' % (path, got[:16], (want or '?')[:16]))
        return open(f).read()
    return subprocess.run(['git', 'show', 'HEAD:' + path], cwd=ROOT,
                          capture_output=True, text=True, check=True).stdout


def strip_acc(t):
    return '\n'.join(l for l in t.split('\n') if not l.lstrip().startswith('!$acc'))


def build(name, drop):
    hunks = C.CANDIDATES[name]
    kept, dropped = [], []
    for h in hunks:
        tag = h[0].split(':')[0] if ':' in h[0] else None
        (dropped if tag in drop else kept).append(h)

    sha = subprocess.run(['git', 'rev-parse', '--short', 'HEAD'], cwd=ROOT,
                         capture_output=True, text=True).stdout.strip()
    print('candidate : %s' % name)
    print('HEAD      : %s' % sha)
    if dropped:
        print('DROPPED   : %s' % ', '.join(sorted({d[0].split(':')[0] for d in dropped})))

    files = sorted({h[1] for h in kept})
    bases = {f: head_copy(f) for f in files}
    cands = dict(bases)
    acc_added = {f: 0 for f in files}
    stmt_hunks = []

    for label, path, kind, anchor, rep in kept:
        n = cands[path].count(anchor)
        if n != 1:
            sys.exit('FAIL: anchor for "%s" occurs %d times in %s, expected 1' % (label, n, path))
        cands[path] = cands[path].replace(anchor, rep, 1)
        added = len(rep.split('\n')) - len(anchor.split('\n'))
        if kind == 'acc':
            if strip_acc(rep) != strip_acc(anchor):
                sys.exit('FAIL: "%s" is declared acc but changes a non-!$acc line' % label)
            acc_added[path] += added
        else:
            stmt_hunks.append((label, path, anchor, rep))
        print('  + [%s] %-4s %s' % (path.split("/")[-1][:22].ljust(22), kind, label))

    # whole-file gates
    for f in files:
        b, c = bases[f], cands[f]
        if strip_acc(c) != strip_acc(b) and not any(h[1] == f for h in stmt_hunks):
            sys.exit('FAIL: %s is not directives-only and declares no stmt hunk' % f)
        if any(h[1] == f for h in stmt_hunks):
            d = list(difflib.unified_diff(b.split('\n'), c.split('\n'),
                                          'HEAD:' + f, 'cand:' + f, lineterm='', n=2))
            print('\n--- statement-level diff, %s ---' % f)
            for l in d:
                print('  ' + l)
            print('  diff sha256 %s' % hashlib.sha256('\n'.join(d).encode()).hexdigest()[:16])
        else:
            got = len(c.split('\n')) - len(b.split('\n'))
            if got != acc_added[f]:
                sys.exit('FAIL: %s grew by %d lines, expected %d' % (f, got, acc_added[f]))
            print('\n  %s: directives-only, +%d !$acc lines, 0 other changes' % (f, got))

    out_root = os.path.join(HERE, 'src', name)
    if os.path.isdir(out_root):
        subprocess.run(['rm', '-rf', out_root], check=True)
    manifest = []
    for f in files:
        out = os.path.join(out_root, f)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        open(out, 'w').write(cands[f])
        manifest.append('%s  %s' % (hashlib.sha256(cands[f].encode()).hexdigest(), f))
        print('  wrote %s  (base %s -> cand %s)' % (
            f, hashlib.sha256(bases[f].encode()).hexdigest()[:12],
            hashlib.sha256(cands[f].encode()).hexdigest()[:12]))
    open(os.path.join(out_root, 'FILES.txt'), 'w').write('\n'.join(manifest) + '\n')
    print('\nfiles to recompile: %s' % ' '.join(files))
    return files


if __name__ == '__main__':
    if len(sys.argv) < 2 or sys.argv[1] not in C.CANDIDATES:
        sys.exit('usage: make_candidate.py {%s} [HUNKS=-tag,...]' % '|'.join(C.CANDIDATES))
    drop = set()
    for a in sys.argv[2:]:
        if a.startswith('HUNKS='):
            drop = {t.lstrip('-') for t in a[6:].split(',') if t.strip()}
    build(sys.argv[1], drop)
