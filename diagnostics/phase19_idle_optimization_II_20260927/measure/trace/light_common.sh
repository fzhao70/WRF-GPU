#!/bin/bash
# Only run_environment, binary_preflight and check_run are called from phase 18.
# They read W/CASE and write only the current local D (and D/analysis).
# Never call phase-18 job_init, stage_case, or export_ranks here.
ROOT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
W="$ROOT/diagnostics/phase18_full_optimization_20260923/measure/nsys"
CASE="$ROOT/real_case_5km_derecho_4a100"
source "$W/profile_common.sh"

light_print() { printf '%q ' "$@"; printf '\n'; }

light_local() {
    python3 -B - "$AUTHORIZED" "$@" <<'PY'
from pathlib import Path
import sys
root = Path(sys.argv[1]).resolve(strict=True)
for value in sys.argv[2:]:
    p = Path(value).absolute()
    if not p.resolve().is_relative_to(root):
        raise SystemExit(f'Output outside authorized folder: {p}')
    q = p
    while q != root:
        if q.is_symlink():
            raise SystemExit(f'Refusing output through symlink: {q}')
        q = q.parent
PY
}

light_init() {
    DRYRUN=${DRYRUN:-0}
    [[ $DRYRUN == 0 || $DRYRUN == 1 ]] || { echo 'DRYRUN must be 0 or 1' >&2; exit 1; }
    [[ ${PBS_JOBID:-} =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]] || {
        echo 'Set PBS_JOBID (e.g. PBS_JOBID=dry1 with DRYRUN=1).' >&2; exit 1;
    }
    BIN_DIR=${BIN_DIR:-$ROOT/diagnostics/phase18_full_optimization_20260923/tracks/PROF_FINAL3/bin}
    [[ $BIN_DIR == /* ]] || { echo 'BIN_DIR must be absolute' >&2; exit 1; }
    MINUTES=40
    JOB_KIND=light_trace
    J="$AUTHORIZED/runs/$PBS_JOBID"
    LOG="$AUTHORIZED/logs/$PBS_JOBID"
    export PYTHONDONTWRITEBYTECODE=1
    light_local "$J" "$LOG/$JOB_KIND.log" "$AUTHORIZED/results"
    mkdir -p "$J" "$LOG" "$AUTHORIZED/results"
    exec > >(tee -a "$LOG/$JOB_KIND.log") 2>&1
    trap 'rc=$?; echo "JOB_END job=$PBS_JOBID kind=light_trace status=$rc"' EXIT
    echo "JOB_BEGIN job=$PBS_JOBID kind=light_trace dryrun=$DRYRUN"
    echo "BIN_DIR=$BIN_DIR MINUTES=$MINUTES"
}

light_stage() {
    PASS=$1
    case $PASS in
        p1_clean|p4_clean) TRACE_SET= ;;
        p2_mpi) TRACE_SET=mpi,nvtx ;;
        p3_cudampi) TRACE_SET=cuda,mpi,nvtx ;;
        *) echo "Unknown pass: $PASS" >&2; return 1 ;;
    esac
    D="$J/$PASS"
    light_local "$D" "$D/traces" "$D/analysis" "$D/tmp"
    # This small adapter imports the original stager with HERE=AUTHORIZED;
    # the original CLI and every staging operation remain unchanged.
    light_print python3 -B "$AUTHORIZED/light_stage.py" --case 5km --mode budget \
        --minutes "$MINUTES" --dir "$D" --bin-dir "$BIN_DIR"
    python3 -B "$AUTHORIZED/light_stage.py" --case 5km --mode budget \
        --minutes "$MINUTES" --dir "$D" --bin-dir "$BIN_DIR"
    cd "$D"
    mkdir -p traces analysis tmp
    export TMPDIR="$D/tmp" TMP="$D/tmp" TEMP="$D/tmp" NSYS_TMPDIR="$D/tmp"
    export CUDA_CACHE_PATH="$D/tmp/cuda_cache" XDG_CACHE_HOME="$D/tmp/cache"
    export WRF_NGPU=4 WRF_PROF=0 WRF_PROF_SYNC=0 WRF_NVTX=1
    # Phase 19: optional CUDA-context-before-MPI_Init shim (acts only inside wrf.exe).
    if [[ -n ${WRF_PRELOAD:-} ]]; then export LD_PRELOAD=$WRF_PRELOAD; echo "LD_PRELOAD=$LD_PRELOAD"; fi
    unset WRF_NVTX_CAPTURE
    light_local "$D/cmdline.txt" "$D/wrf.log" "$D/gpus.txt" "$D/launched.txt" \
        "$D/analysis/steps.csv" "$D/analysis/steps.csv.stats.csv" \
        "$D/analysis/timing_input/rsl.error.0000"
    MPI_CMD=(mpiexec --bind-to core --map-by slot -n 5 "$CASE/gpu_bind_pbs.sh")
    if [[ -n $TRACE_SET ]]; then
        MPI_CMD+=(bash "$AUTHORIZED/light_rank.sh" "$TRACE_SET")
    fi
    MPI_CMD+=(./wrf.exe)
    {
        printf '# Working directory: %s\n' "$D"
        printf 'export WRF_NGPU=4 WRF_PROF=0 WRF_PROF_SYNC=0 WRF_NVTX=1\n'
        printf 'unset WRF_NVTX_CAPTURE\n'
        printf '%q ' "${MPI_CMD[@]}"; printf '> wrf.log 2>&1\n'
        if [[ -n $TRACE_SET ]]; then
            for r in 0 1 2 3 4; do
                printf '# Rank %s after gpu_bind_pbs.sh:\n' "$r"
                PRINT_NSYS=1 OMPI_COMM_WORLD_RANK=$r bash "$AUTHORIZED/light_rank.sh" "$TRACE_SET" ./wrf.exe
            done
        fi
    } > cmdline.txt
    cat cmdline.txt
    light_print binary_preflight
    binary_preflight
}

light_export() {
    local r rc
    local -a pids=()
    for r in 0 1 2 3; do
        [[ -s "$D/traces/rank$r.nsys-rep" ]] || { echo "Missing rank $r report" >&2; return 1; }
        light_local "$D/traces/rank$r.sqlite" "$LOG/$PASS.rank$r.export.log"
        [[ ! -e "$D/traces/rank$r.sqlite" ]] || { echo "Preserving existing rank$r.sqlite" >&2; return 1; }
        timeout --kill-after=30s 600s nsys export --type=sqlite --force-overwrite=false \
            --output "$D/traces/rank$r.sqlite" "$D/traces/rank$r.nsys-rep" \
            > "$LOG/$PASS.rank$r.export.log" 2>&1 &
        pids+=("$!")
    done
    for r in 0 1 2 3; do
        rc=0
        wait "${pids[$r]}" || rc=$?
        echo "EXPORT pass=$PASS rank=$r exit=$rc; validating database"
        # Like phase 18, accept a timed-out exporter only if its database validates.
        python3 -B "$AUTHORIZED/light_analyze.py" --validate-sqlite "$D/traces/rank$r.sqlite" \
            --trace-set "$TRACE_SET" --rank "$r"
    done
}

light_dry_plan() {
    echo "DRYRUN_PLAN pass=$PASS (commands below are printed, not executed)"
    # Print the exact shared implementation; no module, GPU, MPI, or nsys commands run.
    declare -f run_environment check_run
    light_print run_environment
    printf '%q ' "${MPI_CMD[@]}"; printf '> wrf.log 2>&1\n'
    light_print check_run
    if [[ -n $TRACE_SET ]]; then
        for r in 0 1 2 3; do
            printf '%q ' timeout --kill-after=30s 600s nsys export --type=sqlite --force-overwrite=false \
                --output "$D/traces/rank$r.sqlite" "$D/traces/rank$r.nsys-rep"
            printf '> %q 2>&1 &\n' "$LOG/$PASS.rank$r.export.log"
            light_print python3 -B "$AUTHORIZED/light_analyze.py" --validate-sqlite "$D/traces/rank$r.sqlite" \
                --trace-set "$TRACE_SET" --rank "$r"
        done
    fi
    echo "DRYRUN_STOP $PASS: staged and preflight passed; no WRF, MPI, nsys, or GPU work executed"
}
