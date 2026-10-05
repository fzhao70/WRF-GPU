#!/bin/bash
# Login-node single-file compile check of the track's NoahmpGpuDriverMod.F90 (1 core, nice). Writes only to $S.
set -uo pipefail
H=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase22_land_performance_20261003/04_column_balance
T=$H/track/tree/WRFV4.8.0; U=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/coast_land_perf_20261002/tracks/URBAN/tree/WRFV4.8.0
S=${S:-$H/logs/syntax}; mkdir -p "$S"; rm -f "$S"/*
source /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/environment.sh >/dev/null 2>&1
cd "$T/phys"
f=noahmp/drivers/wrf/NoahmpGpuDriverMod
cmd=$(sed -n 2p $H/logs/driver_compile_cmd.txt | sed "s|$U|$T|g")
sed -e "s/^\!.*'.*//" -e "s/^ *\!.*'.*//" $f.F90 > $S/x.G
cmd=${cmd%%>*}; eval "${cmd/noahmp\/drivers\/wrf\/NoahmpGpuDriverMod.G/$S/x.G}" > $S/x.bb
$T/tools/standard.exe $S/x.bb | /lib/cpp -P -nostdinc -traditional-cpp > $S/x.tmp.f90
fc=$(sed -n 5p $H/logs/driver_compile_cmd.txt | sed "s|$U|$T|g; s|^time ||; s|-o noahmp/drivers/wrf/NoahmpGpuDriverMod.o|-o $S/x.o|; s|-module $T/main|-module $S|; s| -w | |; s|noahmp/drivers/wrf/NoahmpGpuDriverMod.tmp.f90|$S/x.tmp.f90|")
echo "$fc" > $S/fc.txt
nice -n 19 bash -c "$fc" > $S/compile.out 2>&1; echo "rc=$?"
grep -nE "NVFORTRAN-[SFEW]-" $S/compile.out | head -30
