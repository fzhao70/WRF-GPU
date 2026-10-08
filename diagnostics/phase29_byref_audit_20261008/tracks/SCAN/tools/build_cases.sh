#!/bin/bash
# usage: tools/build_cases.sh <flagset> [case ...]   (login node, serial)
# flagsets: P (production) O1 O0 O3 nolin Minl (P + -Minline) 
set -u
S=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase29_byref_audit_20261008/tracks/SCAN
source /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/environment.sh >/dev/null 2>&1
export TMPDIR=$S/tmp TMP=$S/tmp TEMP=$S/tmp
TAIL="-tp=zen3 -acc=gpu -Minfo=accel -w -Mfree -byteswapio -r4 -i4"
G="-gpu=cuda12.9,cc80,lineinfo,mem:managed"
fs=$1; shift
case $fs in
  P)     F="-O2 $TAIL $G";;
  O1)    F="-O1 $TAIL $G";;
  Oplain) F="-O $TAIL $G";;
  O2nofma) F="-O2 $TAIL -gpu=cuda12.9,cc80,lineinfo,mem:managed,nofma";;
  O0)    F="-O0 $TAIL $G";;
  O3)    F="-O3 $TAIL $G";;
  nolin) F="-O2 $TAIL -gpu=cuda12.9,cc80,mem:managed";;
  Minl)  F="-O2 -Minline $TAIL $G";;
  nolre) F="-O2 -Mnolre $TAIL $G";;
  Ppgir) F="-O2 $TAIL $G";;
  *) echo bad flagset; exit 1;;
esac
d=$S/cases/b_$fs; mkdir -p $d; cd $d
echo "$F" > FLAGS
nvfortran $F -gpu=keep -c ../fm.f90 -o fm.o > fm.minfo 2>&1 || { echo FM FAIL; cat fm.minfo; exit 1; }
cases=${*:-$(cut -f1 ../CASES.txt)}
for c in $cases; do
  mkdir -p $c
  src=../../$c.f90
  if [[ $fs == Ppgir ]]; then sed 's/^  subroutine adj(n, nk, kk, k2, pt, pq, ts, j, o)$/&\n  !pgi$r opt=1/' ../$c.f90 > $c/$c.f90; src=$c.f90; fi
  ( cd $c; nvfortran $F -I.. -gpu=keep -c $src -o m.o > minfo.txt 2>&1 && nvfortran $F m.o ../fm.o -o t.exe >> minfo.txt 2>&1 && echo "built $fs/$c" || { echo "FAIL $fs/$c"; tail -5 minfo.txt; } )
done
