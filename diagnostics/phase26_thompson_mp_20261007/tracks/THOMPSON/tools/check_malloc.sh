#!/bin/bash
# Run only after a successful standalone compile. Retain cubins and SASS.
set -eo pipefail
THOM_TRACK=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
THOM_TMPDIR=$(mktemp -d "$THOM_TRACK/tmp/cubin.XXXXXX")
export TMPDIR="$THOM_TMPDIR"
export TMP="$TMPDIR" TEMP="$TMPDIR"
export CUDA_CACHE_PATH="$TMPDIR/cuda-cache" XDG_CACHE_HOME="$TMPDIR/cache"
mkdir -p "$CUDA_CACHE_PATH" "$XDG_CACHE_HOME"
source /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/real_case_multires_derecho_build/environment.sh
export TMPDIR="$THOM_TMPDIR" TMP="$THOM_TMPDIR" TEMP="$THOM_TMPDIR"
export CUDA_CACHE_PATH="$THOM_TMPDIR/cuda-cache" XDG_CACHE_HOME="$THOM_TMPDIR/cache"
cd "$TMPDIR"
cuobjdump -xelf all "$THOM_TRACK/tree/WRFV4.8.0/phys/module_mp_thompson.o" > extract.txt 2>&1
cat extract.txt
THOM_CUBINS=0
THOM_MATCHES=0
shopt -s nullglob
for THOM_CUBIN in *.cubin; do
    nvdisasm "$THOM_CUBIN" > "$THOM_CUBIN.sass" 2> "$THOM_CUBIN.nvdisasm.txt"
    THOM_COUNT=$(grep -E -c '\(malloc\)|\(free\)' "$THOM_CUBIN.sass" || true)
    printf '%s: malloc/free matches = %s\n' "$THOM_CUBIN" "$THOM_COUNT" >> counts.txt
    THOM_CUBINS=$((THOM_CUBINS + 1))
    THOM_MATCHES=$((THOM_MATCHES + THOM_COUNT))
done
test "$THOM_CUBINS" -gt 0
{
    printf 'Object: %s\n' "$THOM_TRACK/tree/WRFV4.8.0/phys/module_mp_thompson.o"
    sha256sum "$THOM_TRACK/tree/WRFV4.8.0/phys/module_mp_thompson.o"
    printf 'Extraction/disassembly directory: %s\n' "$TMPDIR"
    cat counts.txt
    printf 'Cubins: %s\nTotal malloc/free matches: %s\n' "$THOM_CUBINS" "$THOM_MATCHES"
    python3 "$THOM_TRACK/tools/check_sass.py" "$TMPDIR"
} | tee "$THOM_TRACK/logs/malloc_check.txt"
test "$THOM_MATCHES" -eq 0
