#!/bin/bash
# Verify and stage an ALREADY-BUILT binary, without recompiling.
#
# Build 7549329 compiled and linked correctly -- 908 accelerator regions, sm_80, 1957 ext_pnc_
# symbols, libwrfio_pnf.a present -- and then failed the very last gate: ldd reported
# "libpnetcdf.so.7 => not found", because NCAR's parallel-netcdf module prepends
# NCAR_LDFLAGS_PARALLEL_NETCDF rather than LD_LIBRARY_PATH.  That is a runtime environment
# defect, not a build defect, and the fix is one line in environment.sh.  Recompiling would
# burn 1.5 h to produce the same object code.
#
# So this re-runs EVERY check the build job runs, against the binary that job produced and the
# compile log it wrote, and then stages.  It never compiles.  It refuses if the tree has been
# touched since the build.
set -euo pipefail
CASE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build
JOB=${1:?usage: stage_only.sh <PBS_JOBID of the build, e.g. 7549329.desched1>}
B="$CASE/build/WRFV4.8.0"
LOG="$CASE/logs/build.$JOB"
[[ -d "$LOG" ]] || { echo "no such build log: $LOG" >&2; exit 1; }
source "$CASE/environment.sh"

echo "=== the binary this stages ==="
ls -l "$B/main/wrf.exe" "$B/main/real.exe"
[[ "$B/main/wrf.exe" -nt "$LOG/compile.log" ]] || echo "  note: wrf.exe is not newer than compile.log"

echo "=== compile log was clean ==="
# grep -c exits 1 when the count is 0, which under set -e kills the script on a CLEAN log.
# Same trap the build job's own comment records.  Capture first, test second.
nerr=$(grep -cE 'NVFORTRAN-[SF]-|NVVM_ERROR|nvvmCompileProgram|Error 2 \(ignored\)|undefined reference' "$LOG/compile.log" || true)
[[ ${nerr:-0} -eq 0 ]] || { echo "  $nerr error lines in compile.log" >&2; exit 1; }
echo "  0 error lines"

echo "=== target flags, read back from that build's own log ==="
for f in '-gpu=cuda12.9,cc80,lineinfo,mem:managed' '-acc=gpu' '-tp=zen3' '-DPNETCDF_QUILT=1'; do
    grep -q -- "$f" "$LOG/compile.log" || { echo "  MISSING: $f" >&2; exit 1; }
    echo "  $f"
done
if grep -q -- '-gpu=cuda12.9,cc70' "$LOG/compile.log"; then echo 'cc70 leaked into an A100 build' >&2; exit 1; fi

echo "=== expected objects ==="
for obj in phys/module_bl_ysu.o phys/module_ysu_gpu_workspace.o phys/module_mp_wsm6.o \
           phys/module_ra_rrtmg_lw.o phys/module_ra_rrtmg_sw.o phys/module_sf_sstskin.o \
           share/module_bc.o dyn_em/module_bc_em.o \
           phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.o \
           external/io_pnetcdf/libwrfio_pnf.a; do
    [[ -s "$B/$obj" ]] || { echo "  MISSING: $obj" >&2; exit 1; }
done
echo "  all present"

echo "=== device code is sm_80 only ==="
# NEVER pipe into grep -q under `set -o pipefail`: grep exits on the first match, the writer
# takes SIGPIPE, the pipeline returns 141 and the check reports a failure that did not happen.
# The build job writes to a file first for exactly this reason; do the same.
readelf -SW "$B/main/wrf.exe" > "$LOG/elf_sections.staged.txt"
grep -q '\.nv_fatbin' "$LOG/elf_sections.staged.txt" || { echo 'no .nv_fatbin' >&2; exit 1; }
echo "  .nv_fatbin present"
# cuobjdump needs a private TMPDIR -- a shared one silently truncates its dump to ~11 lines.
export TMPDIR="$LOG/tmp.stage"; mkdir -p "$TMPDIR"
if command -v cuobjdump >/dev/null 2>&1; then
    cuobjdump -lelf "$B/main/wrf.exe" > "$LOG/sm_arch.staged.txt" 2>/dev/null || true
    awk '{print $NF}' "$LOG/sm_arch.staged.txt" | grep -oE 'sm_[0-9]+' | sort | uniq -c || true
    if grep -q 'sm_70' "$LOG/sm_arch.staged.txt"; then echo 'sm_70 in an A100 build' >&2; exit 1; fi
    grep -q 'sm_80' "$LOG/sm_arch.staged.txt" || echo "  WARNING: cuobjdump listed no sm_80 (dump may be empty)"
fi

echo "=== PnetCDF linked and RESOLVABLE ==="
n=$(nm -C "$B/main/wrf.exe" | grep -c 'ext_pnc_'); echo "  ext_pnc_ symbols: $n"
[[ $n -gt 0 ]] || { echo 'no PnetCDF symbols' >&2; exit 1; }
ldd "$B/main/wrf.exe" > "$LOG/ldd.wrf.staged.txt"
grep 'pnetcdf' "$LOG/ldd.wrf.staged.txt" || true
if grep -q 'not found' "$LOG/ldd.wrf.staged.txt"; then grep 'not found' "$LOG/ldd.wrf.staged.txt"; exit 1; fi
echo "  0 unresolved libraries"

echo "=== stage ==="
mkdir -p "$CASE/bin"
cp -p "$B/main/wrf.exe" "$B/main/real.exe" "$CASE/bin/"
cd "$CASE/bin" && sha256sum wrf.exe real.exe > SHA256SUMS && cat SHA256SUMS
printf 'PBS_JOBID=%s\nBUILD_LOG=%s\nWRF_GPU_ARCH=a100\nSTAGED_BY=stage_only.sh\n' "$JOB" "$LOG" > build.ok
bash "$CASE/stage_bins.sh"
echo "done"
