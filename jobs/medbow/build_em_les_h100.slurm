#!/bin/bash
#SBATCH --job-name=wrf_build_les_h100
#SBATCH --account=cowy-3exascend
#SBATCH --partition=mb
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G
#SBATCH --time=04:00:00
#SBATCH --output=%x.%j.out
# Build em_les for H100 (cc90, -tp=znver4) on a MedicineBow CPU node.  Submit from the repository root:
#   sbatch jobs/medbow/build_em_les_h100.slurm
# Assumes ./configure (option 86, nesting 1) has been run under run/environment_medbow.sh.
set -uo pipefail
cd "$SLURM_SUBMIT_DIR"
export WRF_GPU_ARCH=h100
source run/environment_medbow.sh
grep -q 'WRF_GPU_ARCH' configure.wrf || { echo "configure.wrf has no GPU switch; rerun ./configure" >&2; exit 1; }
date; hostname
./compile -j 1 em_les > compile_em_les_h100.log 2>&1
echo "compile rc=$?"; date
# README_Build_Run_Full.md 3a: rc=0 is not a build check
echo "NVVM/ignored errors: $(grep -cE 'NVVM|nvvmCompileProgram|Error 2 \(ignored\)' compile_em_les_h100.log)  (must be 0)"
grep -E 'NVFORTRAN-(S|F)-' compile_em_les_h100.log | head -20
ls -l phys/module_ra_rrtmg_sw.o phys/module_ra_rrtmg_lw.o main/wrf.exe main/ideal.exe
grep -o -- '-gpu=[^ ]*' compile_em_les_h100.log | sort | uniq -c | head
grep -o -- '-tp=[^ ]*' compile_em_les_h100.log | sort | uniq -c | head
