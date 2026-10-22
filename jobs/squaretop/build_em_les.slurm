#!/bin/bash
#SBATCH --job-name=wrf_build_les
#SBATCH --account=uwyo-0008
#SBATCH --partition=squaretop
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=4
#SBATCH --mem=48G
#SBATCH --time=06:00:00
#SBATCH --output=%x.%j.out
# Build em_les on a SquareTop GB10 node for WRF_GPU_ARCH=gb10 (default) or gh200 (the -tp/-gpu flags are
# compile-time only, so the GH200 binary is built here too: the GH200 is the login node).  Submit from the tree root:
#   sbatch --export=ALL,WRF_GPU_ARCH=gb10 jobs/squaretop/build_em_les.slurm
# Assumes ./configure (option 23 on aarch64, nesting 1) has been run under run/environment_squaretop.sh with the
# same WRF_GPU_ARCH.  Build outside the repository checkout: configure.wrf is tracked.
set -uo pipefail
cd "$SLURM_SUBMIT_DIR"
export WRF_GPU_ARCH=${WRF_GPU_ARCH:-gb10}
source run/environment_squaretop.sh
grep -qE "^WRF_GPU_ARCH += +$WRF_GPU_ARCH\$" configure.wrf || { echo "configure.wrf is not for WRF_GPU_ARCH=$WRF_GPU_ARCH; rerun ./configure" >&2; exit 1; }
log=compile_em_les_$WRF_GPU_ARCH.log
date; hostname
csh ./compile -j 1 em_les > $log 2>&1          # no /bin/csh on SquareTop: run the csh script through tcsh
echo "compile rc=$?"; date
# README_Build_Run_Full.md 3a: rc=0 is not a build check
echo "NVVM/ignored errors: $(grep -cE 'NVVM|nvvmCompileProgram|Error 2 \(ignored\)' $log)  (must be 0)"
grep -E 'NVFORTRAN-(S|F)-' $log | head -20
ls -l phys/module_ra_rrtmg_sw.o phys/module_ra_rrtmg_lw.o main/wrf.exe main/ideal.exe
grep -o -- '-gpu=[^ ]*' $log | sort | uniq -c | head
grep -o -- '-tp=[^ ]*' $log | sort | uniq -c | head
