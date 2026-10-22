#!/bin/bash
#SBATCH --job-name=wrf_build_les
#SBATCH --account=cowy-3exascend
#SBATCH --partition=mb
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=2
#SBATCH --mem=64G
#SBATCH --time=08:00:00
#SBATCH --output=%x.%j.out
# Build em_les on a MedicineBow CPU node for any MedicineBow GPU (the -gpu/-tp flags are compile-time only, so no GPU
# is needed).  WRF_GPU_ARCH = h100 (default) | l40 | a30 | a6000 | r6000 | t4.  Submit from the build tree root:
#   sbatch --export=ALL,WRF_GPU_ARCH=a30 jobs/medbow/build_em_les.slurm
# Assumes ./configure (option 86, nesting 1) has been run under run/environment_medbow.sh with the same WRF_GPU_ARCH.
# Build outside the repository checkout, one tree per WRF_GPU_ARCH: configure.wrf is tracked.
set -uo pipefail
cd "$SLURM_SUBMIT_DIR"
export WRF_GPU_ARCH=${WRF_GPU_ARCH:-h100}
source run/environment_medbow.sh || exit 1
grep -qE "^WRF_GPU_ARCH += +$WRF_GPU_ARCH\$" configure.wrf || { echo "configure.wrf is not for WRF_GPU_ARCH=$WRF_GPU_ARCH; rerun ./configure" >&2; exit 1; }
log=compile_em_les_$WRF_GPU_ARCH.log
date; hostname
./compile -j 1 em_les > $log 2>&1     # -j 1 is required: the WRF build races on .mod files
echo "compile rc=$?"; date
# README_Build_Run_Full.md 3a: rc=0 is not a build check
echo "NVVM/ignored errors: $(grep -cE 'NVVM|nvvmCompileProgram|Error 2 \(ignored\)' $log)  (must be 0)"
grep -E 'NVFORTRAN-(S|F)-' $log | head -20
ls -l phys/module_ra_rrtmg_sw.o phys/module_ra_rrtmg_lw.o main/wrf.exe main/ideal.exe
grep -o -- '-gpu=[^ ]*' $log | sort | uniq -c | head
grep -o -- '-tp=[^ ]*' $log | sort | uniq -c | head
