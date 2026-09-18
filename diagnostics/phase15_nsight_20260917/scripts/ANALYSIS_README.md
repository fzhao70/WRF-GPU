# Phase 15 analysis

All scripts use Python 3's standard library, including `sqlite3`, and accept
`--help`. Inputs are read only. Nsight exports are opened with
`mode=ro&immutable=1`; SQLite temporary sorting stays in memory. Use a completed,
static export, not a database another process is changing. Verification outputs
are under this `scripts/verification/` directory.

## Commands and outputs

```bash
python3 analyze_nsys.py --sqlite /path/to/rank0.sqlite --sqlite /path/to/rank1.sqlite --tag lite --out ./results
python3 analyze_steps.py --run /path/to/run --run /path/to/another_run --out ./results/steps.csv
python3 analyze_sections15.py --run /path/to/profile_run --out ./results/sections.csv
```

`analyze_nsys.py` writes `<tag>.rank<N>.json`, `<tag>.summary.json`, and
`<tag>.{budget,kernels,sections,uvm}.csv`. Rank JSON includes each step's budget,
UVM measurements, section statistics, MPI function statistics, and kernel
statistics; its rank inventory also retains every kernel configuration variant.
CSV configuration cells contain JSON when values vary between launches.

`analyze_steps.py` preserves **every** main timing in file order, numbered from
one. `<csv>.stats.csv` reports total/retained counts, mean, median, minimum,
maximum, midpoint, and fast/slow counts and means. All statistics use records
4..end by default (`--skip 3`); the main CSV retains the skipped records. Empty
statistics are blank. The split uses the retained minimum/maximum midpoint:
`fast <= midpoint`, `slow > midpoint`. This is a timing heuristic, not a detected
radiation flag: a radiation-off run can still have a slow outlier. Multiple
domains or appended runs remain one ordered sequence; no records are filtered by
domain or timestamp. Fortran `D` exponents are accepted.

`analyze_sections15.py` writes one row per run/section and a companion
`<csv>.coverage.csv`. Default `--skip 3` excludes WRFPROF step numbers <= 3.
Compute ranks are those reporting `SOLVE_EM_TOTAL`; quilt logs without that
timer are excluded. For each step it takes the section maximum and mean over
the reporting compute ranks, then averages those values over all retained steps.
Absent sections in an otherwise reported rank/step are assumed to have zero
calls/time. Missing rank totals are excluded and counted in the coverage CSV;
complete logs should have `missing_total_rank_steps=0`. Duplicate records or a
missing total timer produce a clear error. Unmatched fields are summed as a
diagnostic, without trying to repair unmatched timers.

`calls_per_step` is the mean over steps of the rank-mean call count;
`max_rank_calls_per_step` is also provided. Imbalance is the ratio of the two
time reductions. Step percentage divides mean maximum section time by mean
maximum total time. Zero denominators produce blank values.

The exact phase-14 parent set and conditional child exclusions are retained:
`physics_block_tim`, `relax_bdy_dry_tim`, `relax_dry_body_tim`,
`relax_dry_nest_tim`, `rlx_bdy_scalar_tim`, `relax_scalar_tim`, `chem_adv_tim`,
`tracer_adv_tim`. A relaxation parent remains a leaf if its known children are
absent, as in phase 14. `SOLVE_EM_TOTAL` is never a leaf. Coverage is the sum of
the leaf sections' mean maxima divided by the total's mean maximum. Different
maxima can come from different ranks, and remaining overlapping timers can
overcount; coverage is a diagnostic, not a disjoint timeline partition.

## SQLite tables and schema handling

`sqlite_master` and `PRAGMA table_info` are read before activity queries. The
rank JSON's `schema` records all discovered columns, columns actually selected,
absent expected tables, and ignored incomplete/nonpositive intervals. Optional
columns are selected only if present; missing values remain null. No numeric
copy-kind IDs, event-type IDs, kernel names, rank counts, or step counts are
built into the analyzer.

Tables read in the supplied exports:

| Table | Use |
| --- | --- |
| `StringIds` | Decode NVTX `textId`, CUDA `nameId`, MPI `textId`, kernel `demangledName` |
| `NVTX_EVENTS` | `start`, `end`, inline `text`/`textId`, `globalTid`, `endGlobalTid`, `eventType` |
| `MPI_RANKS` | Rank ID; filename/input ordinal are documented fallbacks |
| `CUPTI_ACTIVITY_KIND_KERNEL` | GPU spans and kernel launch/resource metadata |
| `CUPTI_ACTIVITY_KIND_RUNTIME` | Host CUDA API spans and thread IDs |
| `CUPTI_ACTIVITY_KIND_MEMCPY` | GPU spans, `bytes`, `copyKind` |
| `CUPTI_ACTIVITY_KIND_MEMSET` | GPU spans |
| `MPI_OTHER_EVENTS`, `MPI_COLLECTIVES_EVENTS`, `MPI_P2P_EVENTS`, `MPI_START_WAIT_EVENTS` | Host MPI spans and names |
| `ENUM_CUDA_MEMCPY_OPER` | Resolve unified transfer kinds/directions from actual names/labels |
| `ENUM_CUDA_UNIF_MEM_MIGRATION` | Preserve migration-cause labels in schema metadata |
| `CUDA_UM_CPU_PAGE_FAULT_EVENTS` (UVM fixture only) | Timestamped CPU faults (`start`); no duration column |
| `CUDA_UM_GPU_PAGE_FAULT_EVENTS` (UVM fixture only) | `start`, `end`, `numberOfPageFaults` |

`CUPTI_ACTIVITY_KIND_DRIVER` and `CUPTI_ACTIVITY_KIND_CONCURRENT_KERNEL` are
supported when present and recorded as absent in these fixtures. MPI event
tables are discovered by the `MPI_*_EVENTS` pattern; CPU/GPU page-fault tables
are discovered among `CUDA_UM_*PAGE_FAULT*` tables. Unrecognized schema variants
stay visible in `tables_found`; unknown metrics are not inferred. OpenACC and
OSRT tables are discovered but not read for the requested budget.

## Timeline and aggregation assumptions

- A file represents one rank and its GPU assignment. Multiple MPI rank IDs in
  one file are rejected. GPU spans are unioned across all recorded streams and
  devices, and observed device IDs are reported.
- A completed `solve_em_step` NVTX range defines a step. Both PushPop and
  StartEnd records work through their exported start/end columns, without
  nesting assumptions. `wrf_capture` is optional. Step numbers are capture
  ordinals, not model step numbers. No Nsight warm-up samples are dropped.
- With no selected step ranges, the step list/CSV is empty. Kernel/UVM totals
  explicitly use `wrf_capture` if available, otherwise the observed activity
  extent. A separate `trace_budget` diagnoses that observed extent; it is never
  presented as a model step. Missing `_tim` ranges give empty section outputs.
- All spans are half-open integer nanosecond intervals, clipped to each window.
  The additive identity is **GPU busy union + MPI idle + sync idle + launch idle
  + other-CUDA idle + host idle = wall time**. Integer equality and <= 1e-6 s
  floating-point error are asserted. Kernel/copy/memset unions can overlap each
  other; adding those three fields is invalid.
- Host attribution uses the NVTX range's start/end thread IDs. If NVTX thread
  IDs are unavailable, all recorded threads are used. APIs with missing thread
  IDs are included with a scope flag. Overlap precedence is MPI, CUDA APIs whose
  names contain `Synchronize`, those containing `Launch`, other CUDA, then the
  remainder. The host remainder is absence of recorded selected APIs, not a CPU
  execution measurement. Missing tables make the budget an attribution of
  recorded work only; an absent table does not establish zero real activity.
- Counts/bytes are assigned by event start; durations crossing a boundary are
  clipped. MPI total seconds sum clipped calls and can overlap GPU activity.
  Section `wall_s` sums complete contained calls; `wall_union_s` merges calls of
  the same name. Section kernel time is the union inside those windows; launch
  count means GPU kernel starts there. This is temporal attribution, not CUDA
  correlation-ID attribution. Different named sections may overlap.
- Kernel inventory seconds sum individually clipped kernel durations over the
  union of the selected steps. They are not GPU busy seconds. `mean_us` is that
  clipped total divided by the number of GPU kernel starts in the windows;
  carry-in kernels can have time but no counted start (then the mean is null).
  Missing demangled names fall back to recorded short/mangled names, with the
  fallback count reported. Missing resource fields remain null.
- UVM CPU fault count is the event count when no explicit count column exists.
  GPU counts sum the observed `numberOfPageFaults`; its presence identifies
  grouped records, whose count is reported separately. Absent fault tables mean
  null, not zero. CPU timestamp-only events have null duration. Unified transfers
  require UVM/unified copy-kind labels in the discovered enum; ordinary copies
  involving managed memory are excluded. `duration_union_s` merges all available
  fault intervals and unified transfers. It is observational, not an additive
  fault-service cost. Fault capture has its own instrumentation overhead.
- Rank UVM totals use the union of the selected steps; CSV totals are not
  per-step means. Summary JSON separately reduces each numeric budget/UVM,
  section, MPI, and kernel count/time quantity: per-rank mean over steps, mean
  over steps of the rank mean, and mean over steps of the rank maximum. Sections
  and functions absent in a step contribute zero; unknown UVM metrics stay null.
  Static launch configurations and per-launch averages remain in inventories.
- Across-rank summaries align capture ordinals and assume identical capture
  windows. Unequal counts warn and use only ordinals present on every rank for
  across-rank reductions; per-rank means use that rank's own steps. Independently
  maximized components need not sum to maximum wall time. File timestamps are
  not assumed to share a clock origin across ranks.

## Real-fixture verification

The original SQLite files are under
`diagnostics/rrtmg_nsight_derecho_20260917/jobs/7505849.desched1/`, in
`traces_P_timeline/` and `traces_P_uvm/`. Every rank in both directories was
analyzed with the default range name and with the explicit generic override
`--step-range RRTMG/driver`. The latter produces **driver-range budgets**, not
whole model-step measurements. The fixture's 40 such ranges per rank are
discovered from NVTX, never assumed. The fixtures contain neither phase-15
`solve_em_step` nor `_tim` ranges; those specific instrumented boundaries cannot
be validated from this campaign. No fixture was edited or fabricated.

Output tags are `timeline_default`, `uvm_default`, `timeline_driver`, and
`uvm_driver`. Recheck the saved outputs directly against their original SQLite:

```bash
python3 verify_analysis.py --out verification --case timeline_driver --case uvm_driver --case timeline_default --case uvm_default
```

The verifier independently sweeps raw event boundaries to check every budget
component, including whole-trace diagnostics that exercise MPI, and checks
kernel counts/times, MPI totals, UVM counts/bytes, CSV row counts, and rank
reductions. Results and real example budget rows are in
`verification/verification.txt`. Both fixtures contain unified transfers; only
the UVM fixture has page-fault tables.

`verification/steps.csv` also exercises the real `P_control` run and phase-14
`7507028.desched1_ported_clean_1`. `verification/sections.csv` exercises phase-14
`7507028.desched1_ported_prof` (4 compute ranks) and
`7501303.desched1_cpu32_numa_prof` (32 compute ranks). Section time reductions
and the parent/child exclusion sets were compared directly with the phase-14
analyzer.
