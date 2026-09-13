#!/usr/bin/env bash
# Compile device code only; every executable run below is a host-only build.
# Keep all build products and compiler temporaries inside phys; never clean up.
set -eo pipefail
oracle_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
phys_dir=$(cd -- "$oracle_dir/.." && pwd)
stage2_dir="$oracle_dir/tmp/stage2"
minfo="$oracle_dir/stage2_minfo.txt"
mkdir -p "$stage2_dir/device" "$stage2_dir/compiler"
export TMPDIR="$stage2_dir/compiler"
check=A
trap 'status=$?; printf "CHECK %s FAIL (exit %s)\n" "$check" "$status" >&2; exit "$status"' ERR

printf '%s\n' 'CHECK A - device compilation and accelerator generation'
if ! declare -F module >/dev/null; then
    source /glade/u/apps/casper/25.10/init/bash
fi
module load nvhpc/25.9
set -u
flags=(-c -O2 -acc=gpu -gpu=cuda12.9,cc70 -Minfo=accel)
cd -- "$stage2_dir/device"
printf '%s\n' 'nvhpc/25.9: nvfortran -c -O2 -acc=gpu -gpu=cuda12.9,cc70 -Minfo=accel (no -w)' >"$minfo"
compile_device() {
    local source=$1
    shift
    printf '\n=== %s ===\n' "$source" >>"$minfo"
    local status=0
    nvfortran "${flags[@]}" "$@" "$phys_dir/$source" >>"$minfo" 2>&1 || status=$?
    if [[ $status != 0 ]]; then
        cat "$minfo"
        printf 'Standalone device compilation failed for %s (exit %s).\n' "$source" "$status" >&2
        # All current dependencies are built here from their real sources.
        # Surface any missing-module diagnostic; never synthesize WRF stubs.
        grep -iE 'module.*(file|not found|unable)|unable.*module' "$minfo" >&2 || true
        return "$status"
    fi
}
compile_device ccpp_kind_types.F -Mfree -o ccpp_kind_types.o
compile_device physics_mmm/bl_ysu.F90 -o bl_ysu.o
compile_device module_bl_ysu.F -Mfree -o module_bl_ysu.o

# Assert both seq and actual NVIDIA generation within each named routine.
for routine in bl_ysu_col tridi2n_col tridin_ysu_col get_pblh; do
    if ! awk -v routine="$routine" '
        /^[[:alnum:]_]+:$/ { active=($0 == routine ":") }
        active && /Generating acc routine seq/ { seq=1 }
        active && /Generating NVIDIA GPU code/ { gpu=1 }
        END { exit !(seq && gpu) }
    ' "$minfo"; then
        cat "$minfo"
        printf 'Missing accelerator seq generation for %s.\n' "$routine" >&2
        exit 1
    fi
    awk -v routine="$routine" '
        /^[[:alnum:]_]+:$/ { active=($0 == routine ":"); if(active) print }
        active && /Generating acc routine seq|Generating NVIDIA GPU code/ { print }
    ' "$minfo"
done

# Tie the kernel assertion to the two actual outer-loop source lines.
kernel_line=$(awk '/!\$acc parallel loop gang vector collapse\(2\)/ { found=1; next }
    found && /^[[:space:]]*do j = jts,jte/ { print NR; exit }' "$phys_dir/module_bl_ysu.F")
[[ -n "$kernel_line" ]]
if ! awk '
    /^=== / { wrapper=($0 ~ /=== module_bl_ysu[.]F ===/); active=0 }
    /^ysu:$/ && wrapper { active=1 }
    active && /Generating NVIDIA GPU code/ { gpu=1 }
    END { exit !gpu }
' "$minfo"; then
    cat "$minfo"
    printf '%s\n' 'No NVIDIA kernel was generated for ysu.' >&2
    exit 1
fi
grep -E "^[[:space:]]*$kernel_line, .*loop gang, vector\([0-9]+\) collapse\(2\)" "$minfo"
grep -E "^[[:space:]]*$((kernel_line+1)), .*collapsed" "$minfo"

if grep -n 'Accelerator restriction' "$minfo"; then
    printf '%s\n' 'An accelerator restriction was reported.' >&2
    exit 1
fi
# Derive the names from the actual private clause so added scratch cannot evade
# this check. All column buffers/scalars use the _col suffix.
scratch_regex=$(python3 - "$phys_dir/module_bl_ysu.F" <<'PY'
from pathlib import Path
import re
import sys
source = Path(sys.argv[1]).read_text()
clause = re.search(r'!\$acc& private\((.*?)\)', source, re.S).group(1)
names = re.findall(r'\b\w+_col\b', clause)
assert names, 'no private column scratch found'
declared = set(re.findall(r'\b\w+_col\b', source[:source.index('   l_topdown_pblmix =')]))
assert set(names) == declared, 'column scratch missing from private clause'
print(r'(^|[^[:alnum:]_])(' + '|'.join(names) + r')([^[:alnum:]_]|$)')
PY
)
if grep 'Generating implicit copy' "$minfo" | grep -Ei "$scratch_regex"; then
    printf '%s\n' 'Private column scratch has an implicit copy.' >&2
    exit 1
fi
printf '%s\n' 'No Accelerator restriction; no implicit copies of private column scratch.'
# These pre-existing nmix=0 declarations are intentionally retained and visible.
grep '^NVFORTRAN-W-' "$minfo" || true
printf '%s\n' 'module_bl_ysu.F standalone compile: PASS (real ccpp_kind_types and bl_ysu modules; no stubs).'
printf '%s\n' 'CHECK A PASS'

check=B
printf '%s\n' 'CHECK B - unchanged host arithmetic'
python3 - "$phys_dir" <<'PY'
from pathlib import Path
import hashlib
import sys
phys = Path(sys.argv[1])
def digest(data):
    return hashlib.sha256(data).hexdigest()
scheme = (phys / 'physics_mmm/bl_ysu.F90').read_bytes().splitlines(keepends=True)
directives = [line for line in scheme if line.lstrip().lower().startswith(b'!$acc')]
assert len(directives) == 4 and all(line.strip() == b'!$acc routine seq' for line in directives)
assert digest(b''.join(line for line in scheme if line not in directives)) == \
    '951ee22117ecd6c0f02424ef68421e556f58ec211cc394adf49bb7bc2f2fd269', 'stage-1 scheme bytes changed'
assert digest((phys / 'physics_mmm/bl_ysu.F90.pre-gpu').read_bytes()) == \
    '15d76892fc6ffa5c9f8f7ebecfeb6eaa5c23d71b44e8c53a8832f49ff711ea7e', 'scheme backup changed'
before = (phys / 'module_bl_ysu.F.pre-gpu').read_bytes()
after = (phys / 'module_bl_ysu.F').read_bytes()
assert digest(before) == '46ad9d21ecc88461ec3fc06086f9cb25fdccf9fc0f9b8f122a0cc2ff7c92a662', 'wrapper backup changed'
host_before = before[before.index(b'   do j = jts,jte\n'):]
gather = b'            rthraten_hv(i,k) = rthraten(i,k,j)\n'
cloud_init = (b'            ! qctnp/qitnp are intent(inout) and unwritten when their flags are false.\n'
              b'            rqcblten_hv(i,k) = 0.\n'
              b'            rqiblten_hv(i,k) = 0.\n')
assert host_before.count(gather) == 1, 'host gather anchor changed'
assert after.endswith(host_before.replace(gather, gather + cloud_init, 1)), \
    'host fallback changed beyond cloud-tendency zero initialization'
assert after[:after.index(b'!local\n')] == before[:before.index(b'!local\n')], 'ysu interface changed'
print('Byte audit: four directives only; immutable backups and ysu interface unchanged; '
      'host fallback differs only by cloud-tendency zero initialization.')
PY
if ! bash "$oracle_dir/run_oracle.sh" >"$stage2_dir/oracle.stdout.txt" 2>"$stage2_dir/oracle.stderr.txt"; then
    cat "$stage2_dir/oracle.stdout.txt" "$stage2_dir/oracle.stderr.txt"
    exit 1
fi
[[ $(grep -c '^ORACLE: PASS$' "$stage2_dir/oracle.stdout.txt") == 4 ]]
if grep -q '^ORACLE: FAIL$' "$stage2_dir/oracle.stdout.txt"; then
    cat "$stage2_dir/oracle.stdout.txt" "$stage2_dir/oracle.stderr.txt"
    exit 1
fi
grep '^ORACLE: PASS$' "$stage2_dir/oracle.stdout.txt"
printf '%s\n' 'CHECK B PASS'

check=C
printf '%s\n' 'CHECK C - mutant detection'
if ! bash "$oracle_dir/run_mutants.sh" >"$stage2_dir/mutants.stdout.txt" 2>"$stage2_dir/mutants.stderr.txt"; then
    cat "$stage2_dir/mutants.stdout.txt" "$stage2_dir/mutants.stderr.txt"
    exit 1
fi
grep -E '^M[123]: detected|^MUTANTS: PASS$' "$stage2_dir/mutants.stdout.txt"
[[ $(grep -c '^MUTANTS: PASS$' "$stage2_dir/mutants.stdout.txt") == 1 ]]
printf '%s\n' 'CHECK C PASS'
