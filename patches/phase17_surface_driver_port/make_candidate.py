#!/usr/bin/env python3
"""Regenerate the phase-17 surface_driver candidate from the repository HEAD.

The candidate is NEVER installed in the live tree.  This script writes it to
src_candidate/phys/module_surface_driver.F, starting from `git show HEAD:<file>` so the
result is reproducible from git alone, exactly as the phase-16 async port was
(diagnostics/phase16_async_overlap_20260919/stage2/).

DIRECTIVES ONLY.  Every line this adds is an `!$acc` line.  verify() strips every `!$acc`
line from the candidate and from HEAD's copy and requires the remainder to be byte-identical,
so the port cannot change an executable statement, a bound, a guard or an expression by
construction.  build_candidate.pbs runs the same check again before compiling.
"""
import subprocess, sys, os, hashlib

SRC = 'phys/module_surface_driver.F'
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'src_candidate', SRC)
ACC = '!$acc parallel loop gang vector collapse(2)'

# (label, anchor, indent).  The anchor must occur EXACTLY ONCE in HEAD's copy; the directive
# is inserted immediately before it.  Anchors carry their loop head so they cannot drift onto
# a different nest.
LOOPS = [
 # The ch=chs block appears four times, once per surface-layer CASE arm.  Only the
 # SFCLAYREVSCHEME one runs here (sf_sfclay_physics=1), and the only text that tells the
 # arms apart is the tail of the CALL above it, so the anchor carries it.
 ('ch=chs, sfclayrev arm (SFCLAYREVSCHEME)',
  "               scm_force_flux,errmsg,errflg                        ) \n"
  "#if ( EM_CORE==1)\n"
  "           DO j = j_start(ij),j_end(ij)\n"
  "           DO i = i_start(ij),i_end(ij)\n"
  "             ch(i,j) = chs (i,j)\n", '           '),
 ('vdfg=0, fog block, grav_settling==0 path',
  "        DO j=j_start(ij),j_end(ij)\n"
  "        DO i=i_start(ij),i_end(ij)\n"
  "           vdfg(i,j)=0.\n", '        '),
 ('RAINBL=0, reset between PBL calls',
  "         DO j=j_start(ij),j_end(ij)\n"
  "         DO i=i_start(ij),i_end(ij)\n"
  "            RAINBL(i,j) = 0.\n", '         '),
 ('Q2 cap against the lowest model level',
  "         DO j=j_start(ij),j_end(ij)\n"
  "         DO i=i_start(ij),i_end(ij)\n"
  "            IF (XLAND(I,J).LT.1.5) THEN\n"
  "            Q2(i,j) = MIN(Q2(i,j),1.05*QV_CURR(i,1,j))\n", '         '),
]

def head_copy():
    return subprocess.run(['git','show','HEAD:'+SRC], cwd=os.path.join(HERE,'..','..'),
                          capture_output=True, text=True, check=True).stdout

def strip_acc(t):
    return '\n'.join(l for l in t.split('\n') if not l.lstrip().startswith('!$acc'))

def build():
    base = head_copy()
    cand = base
    for label, anchor, indent in LOOPS:
        n = cand.count(anchor)
        if n != 1:
            sys.exit('anchor for "%s" occurs %d times, expected 1' % (label, n))
        # insert before the loop head, which is the last three (or four) lines of the
        # anchor -- i.e. after any preamble the anchor carried only for disambiguation.
        head = anchor[anchor.index('           DO j') if '           DO j' in anchor
                      else anchor.index('DO j'):] if anchor.lstrip().startswith(('scm_force','#if')) \
               or 'scm_force_flux,errmsg' in anchor else anchor
        pre = anchor[:len(anchor)-len(head)]
        cand = cand.replace(anchor, pre + indent + ACC + '\n' + head)
    if strip_acc(cand) != strip_acc(base):
        sys.exit('NOT directives-only: the candidate changes a non-!$acc line')
    added = len(cand.split('\n')) - len(base.split('\n'))
    if added != len(LOOPS):
        sys.exit('added %d lines, expected %d' % (added, len(LOOPS)))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT,'w').write(cand)
    print('HEAD      %s' % subprocess.run(['git','rev-parse','--short','HEAD'],
          cwd=os.path.join(HERE,'..','..'), capture_output=True, text=True).stdout.strip())
    print('base sha  %s' % hashlib.sha256(base.encode()).hexdigest()[:16])
    print('cand sha  %s' % hashlib.sha256(cand.encode()).hexdigest()[:16])
    print('added     %d !$acc lines, 0 other changes' % added)
    for label,_,_ in LOOPS:
        print('  + %s' % label)
    print('wrote     %s' % OUT)

if __name__ == '__main__':
    build()
