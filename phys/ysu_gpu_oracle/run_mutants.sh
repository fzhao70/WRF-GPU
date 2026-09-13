#!/usr/bin/env bash
set -euo pipefail
oracle_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
scheme_source="$oracle_dir/../physics_mmm/bl_ysu.F90"
before=$(sha256sum "$scheme_source")
for mutant in M1 M2 M3; do
    build_dir="$oracle_dir/tmp/$mutant"
    mkdir -p "$build_dir"
    cp -p -- "$scheme_source" "$build_dir/bl_ysu.F90"
    python3 "$oracle_dir/mutate_ysu.py" "$scheme_source" "$build_dir/bl_ysu.F90" "$mutant"
    status=0
    bash "$oracle_dir/build_oracle.sh" "$build_dir/bl_ysu.F90" "$build_dir" \
        >"$build_dir/stdout.txt" 2>"$build_dir/stderr.txt" || status=$?
    if [[ $status != 1 ]] || [[ $(grep -c '^ORACLE: FAIL$' "$build_dir/stdout.txt" || true) != 4 ]] || \
       grep -q '^ORACLE: PASS$' "$build_dir/stdout.txt"; then
        cat "$build_dir/stdout.txt" "$build_dir/stderr.txt"
        printf '%s\n' "$mutant: expected exit 1 and four ORACLE: FAIL lines; got exit $status" >&2
        exit 1
    fi
    printf '%s\n' "$mutant: detected (exit $status)"
    grep '^ORACLE: FAIL$' "$build_dir/stdout.txt"
done
[[ "$before" == "$(sha256sum "$scheme_source")" ]]
printf '%s\n' 'MUTANTS: PASS'
