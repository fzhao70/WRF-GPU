# C7 persistent preparation/IO file guide

## Scope

C7 is standalone stage 5. It extends the accepted C6 fixed-four-layer executable with persistent
preparation storage and an explicitly present `NoahmpIO_type` parent. It does not add a WRF call,
wrapper, registry change, build target, or dispatch path.

## New implementation and control files

| file | purpose |
|---|---|
| `src/StandaloneC7PrepareMod.F90` | Splits preparation into one-time immutable initialization and exact-order per-step work. Its reset and first-step water kernels require the already-mapped parent/components as `present`. |
| `c7_persistent_mapping_contract.tsv` | Field-by-field lifetime, direction, cadence, and ownership ledger for the parent, dynamic scalars, preparation state, forcing, outputs, and status. |
| `audit_c7.py` | Fail-closed source audit. It verifies preparation arithmetic/order, persistent mappings, selective scalar updates, stage-5 restrictions, CMake isolation, contract completeness, long-run floors, and dispatch-off markers. |
| `build_c7_persistent_gpu.sh` | Runs isolation/C7 audits, builds the four existing C6 NVHPC variants, and exposes strict/optimized fixed-solver executables for stage 5. |
| `run_c7_persistent_gpu.pbs` | Exact-gated V100 runner. It performs three zero-tolerance stage-4/stage-5 comparisons, a negative base-build gate, 20 alternated one-day timings, OpenACC stage-4/stage-5 traces, provenance hashes, and tail-guard checks. |
| `summarize_c7_long_runs.py` | Requires full-column, dispatch-off, timing-only, >=4,096-column, >=1,000-step passing logs; pairs repeats; writes medians, MAD/ranges, speedups, TSV, JSON, Markdown, and machine pass markers. |
| `C7_PERSISTENT_IO_RESULTS_2026-08-21.md` | Accepted implementation, correctness, long-duration performance, mapping evidence, hotspot interpretation, limitations, and next-step decision. |
| `C7_PERSISTENT_IO_FILE_GUIDE.md` | This file-by-file guide. |

## Modified standalone files

| file | C7 change |
|---|---|
| `src/noahmp_c6_gpu.F90` | Adds stage 5; maps the parent and preparation components around the existing resident region; selects C7 preparation; refreshes only `julian`/`calculate_soil`; requires `io` present in config/physics kernels; records initial, parent-update, and amortized timers; keeps stages 1–4 behavior selectable. |
| `CMakeLists.txt` | Adds `StandaloneC7PrepareMod.F90` only to the isolated `noahmp_c6_gpu` executable. No upstream or WRF target receives it. |
| `run_standalone_tests.sh` | Adds `build-c7` and `submit-c7-long` commands while retaining the standalone isolation audit. |
| `README.md` | Links the C7 result/guide, records stage 5, accepted job, commands, and persistent-mapping boundary. |
| `HOTSPOTS_2026-08-20.md` | Adds the long-duration C7 outcome and clarifies that the in-kernel hotspot ranking is unchanged. |

The accepted C6 generator, solver shadow source, 3/6 subcycling caller, C4 payload, C5 device
closure, and upstream pinned checkout are not modified by C7.

## Stage-5 data boundary

```text
one-time host preparation
  soil_update_steps, yearlen, zsoil
        |
        v
data copyin: NoahmpIO parent
data copy:   10 accumulator arrays, smstav, smstot
data copyin: xland, zsoil
existing resident region:
  column_state, status, C4 parameters, selected IO components
        |
        +-- one-time config kernel: present(parent/state/status/parameters)
        |
        +-- each timestep
              C7 reset/first-step kernels: present(parent/components)
              update parent: julian, calculate_soil only
              update changed forcing components
              fused C6 physics kernel: present(parent/state/status/parameters)
              update status; final required outputs only in timing mode
        |
        v
copy out preparation in/out state at region exit
```

Stage 4 follows the previous implicit preparation and parent mapping path in the same executable,
which makes it a controlled exact/performance reference.

## Result directory

Accepted job `results/c7_persistent_5663420.casper-pbs/` contains:

| family | meaning |
|---|---|
| `exact_<case>_s4/s5.csv/.log` | warm, mixed-branch, and 1,440-step final-state outputs and runtime markers. |
| `compare_<case>.tsv/.log` | Zero-tolerance comparison details and pass markers. |
| `negative_base_stage5.log` | Proof that the upstream-looped/base executable rejects stage 5. |
| `long_<variant>_s<4/5>_r<1-5>.csv/.log` | Twenty one-day strict/optimized paired measurements. |
| `c7_long_performance_summary.tsv` | Per-stage medians, MAD, minimum, and maximum for every timer/rate. |
| `c7_long_paired_speedups.tsv` | Repeat-paired stage-5/stage-4 speedup rows. |
| `c7_long_performance_summary.json` | Machine-readable configuration, stage summaries, and paired statistics. |
| `C7_LONG_PERFORMANCE.md` | Compact generated performance table. |
| `acc_time_s4.log`, `acc_time_s5.log` | NVHPC mapping, launch, and runtime-data accounting for the two stages. |
| `solver_*_resources.log` | Linked strict/optimized CUDA resource dumps. |
| `isolation_audit.log`, `c6_audit.log`, `c7_audit.log` | Fail-closed structural and mapping audit evidence. |
| `gpu.txt`, `compiler.txt` | V100 and NVHPC identity. |
| `sources.sha256` | Source, contract, runner, summarizer, and executable provenance. |

## Commands

From this directory:

```bash
./run_standalone_tests.sh build-c7
./run_standalone_tests.sh submit-c7-long
```

Direct source audit:

```bash
python3 audit_standalone_isolation.py
python3 audit_c7.py
```

Default long-run controls:

```text
NOAHMP_C7_LONG_COLUMNS=8192
NOAHMP_C7_LONG_STEPS=1440
NOAHMP_C7_LONG_WARMUP_STEPS=60
NOAHMP_C7_LONG_REPETITIONS=5
```

All paths and generated results remain under `diagnostics/noahmp_standalone`, and production WRF
dispatch remains disabled.
