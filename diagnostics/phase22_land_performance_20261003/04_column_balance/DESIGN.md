# Phase 22 item 4: balance the Noah-MP land columns across MPI ranks (design, stage A)

2026-10-03. Binary under test cdec3cf4 (coastal arms). Everything below is measured on Derecho A100 unless marked
"model". Scripts and raw logs are in this folder (`runs/<jobid>/`, `logs/`).

## 1. What is movable: the Noah-MP column kernel, per rank

`NVCOMPILER_ACC_TIME=1`, even split, 20 simulated minutes, cdec3cf4 (jobs 7705409 at 1 km 8 A100, 7705410 at 5 km
4 A100; `acctime_parse.py`). Steady time per step of the column kernel (`NoahmpGpuRun`, the `parallel loop` over
`ColumnList`), first call excluded:

| 1 km 8 A100 rank | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| land columns | 13,218 | 6 | 1,460 | 0 | 121,315 | 114,653 | 113,514 | 99,330 |
| column kernel, ms/step | 22.95 | 1.51 | 4.18 | - | 115.31 | 110.46 | 107.47 | 97.24 |

| 5 km 4 A100 rank | 0 | 1 | 2 | 3 |
|---|---:|---:|---:|---:|
| land columns | 2,042 | 43 | 14,949 | 13,738 |
| column kernel, ms/step | 5.37 | 2.11 | 24.65 | 23.83 |

* The kernel costs ~1.5-2.1 ms at any column count plus 0.93-0.96 us per column on the land ranks at 1 km
  (1.5-1.6 us at 5 km, where 15k columns fill only 470 thread blocks of 32). The columns of rank 0 and 2 (the coast
  strip) cost 1.6-1.8 us each.
* Busiest rank minus the zero-land rank, all GPU kernels: 141 ms/step at 1 km. Of that, 115 ms is the Noah-MP
  column kernel and 23.6 ms is `noahmpwrfmain` (the WRF-side map kernels over the tile). The map kernels stay on the
  owner in any column scheme; they belong to 03_percol_cost.
* The phase-22 fit (penalty = 22 ms + 1.22 us x busiest-rank land columns) therefore splits into ~0.94 us/column of
  movable kernel time and ~0.28 us/column of owner-side work (map kernels and the rest).

## 2. The simpler alternative, uneven decomposition: tested, does not pay

WRF already has a non-uniform split. `lats_to_mic` (Registry.EM_COMMON, `namelist,domains`) makes
`frame/module_dm.F` pass `minx = -99, miny = lats_to_mic` to `external/RSL_LITE/task_for_point.c`, which then gives the
north process row exactly `lats_to_mic` mass rows (two process rows only; `nproc_x` columns each, even in x). Arbitrary
per-rank patch sizes would need an edit of `task_for_point.c` (a weighted cut instead of n/p) and nothing else in
RSL_LITE: every halo, patch and memory-bound computation calls `task_for_point`. The coastal 4x2 and 2x2 layouts
are exactly the case the stock option covers (land north, ocean south), so it was measured with the namelist only
(`meas.pbs`, palindrome, same binary):

| case | layout | north rows | busiest land columns | max cells | mean s/step | vs even |
|---|---|---:|---:|---:|---:|---:|
| 5 km 4 A100 (7705410) | even | 125 | 14,949 | 15,625 | 0.11306 | |
| | `lats_to_mic = 115` | 114 | 14,084 | 16,750 | 0.11187 | -1.05% |
| 1 km 8 A100 (7705409) | even | 500 | 121,315 | 125,000 | 0.38759 | |
| | `lats_to_mic = 450` | 449 | 112,549 (model) | 134,750 | 0.39170 | +1.06% |
| | `lats_to_mic = 410` | 409 | 101,439 (model) | 147,250 | 0.39387 | +1.62% |

Two models were written down before the runs (`lats_model.py`): if the step were the busiest rank's TOTAL work
(max over ranks of the sum), K = 410 would give 0.325 s (-16%); if every phase between halo exchanges waits for its
own slowest rank (sum over phases of the max), it would give 0.403 s (+4%). The measured +1.6% is close to the second.
Moving rows to the ocean ranks makes every dynamics phase slower on them, while the land work is in one phase.
**Conclusion: the land work must be balanced inside the Noah-MP phase itself; layout changes cannot do it.**
(01_decomp measures 8x1 separately.)

## 3. Column offload design

Noah-MP columns are independent and the GPU kernel runs one column per thread from `NoahmpIO(I,J)` inputs to
`NoahmpIO(I,J)` outputs. A column therefore gives bit-identical results on any GPU of the same model as long as it sees
the same inputs, payload and scalars.

### 3.1 Which state moves: ship everything each step (chosen) vs resident state on the helper

All Noah-MP prognostic state lives in the `NoahmpIO` arrays (the `*XY` members, SMOIS, TSLB, SNICE...). The
`column_state`/SoA workspace is re-initialised every step by the `*VarInitDefault` + `*VarInTransfer` calls; only its
configuration part (`ConfigVarInTransfer`) is cached, and that is rebuilt whenever `config_valid` drops. So there is no
per-column GPU state that would have to migrate.

Field sets (`gen_balance.py`, scanned from the Gpu*Var{In,Out}TransferMod sources and the two device routines that read
IO; `logs/gen_report.txt`):

| set | members | words/column | bytes/column |
|---|---:|---:|---:|
| IN = every per-column member the kernel reads or writes | 199 | 230 real + 8 int | 952 |
| OUT = every per-column member the kernel writes, + status (code, severity, stage, i, j, value1, value2) | 168 | 193 real + 5 int + 7 | 820 |
| forcing only (what a resident-state design ships in) | 17 | 18 | 72 |

Members that are only written are still shipped IN: several out-transfers are conditional (land ice vs soil) or
read-modify-write (`SFCRUNOFF`, `UDRUNOFF`, `ACSNOM`...), so the helper's copy has to start each step equal to the
owner's for the result to be exact.

* **Ship everything (chosen):** the owner's `NoahmpIO` is complete after every step, so WRF history, restart, the
  host replay of failed columns, `NoahmpGpuUpdateRequiredOutputs` and the surface driver are untouched; the helper
  holds no state, so the plan can change at any step. Cost: 1.77 KB/column/step.
* **Resident state on the helper:** 72 B in, ~120 B out (fluxes WRF reads every step), but every history/restart
  step needs a gather of ~200 members, the host replay path needs the state on the owner, and a re-plan or restart
  has to move state. Rejected for the prototype: the transport difference is ~4 ms/step at 1 km (below), against a
  large correctness surface.

### 3.2 Transport (measured, job 7705418, Cray MPICH 8.1.32 + GTL, device buffers, WRF binding)

| test | 1 MB | 4 MB | 16 MB | 32 MB | 64 MB |
|---|---:|---:|---:|---:|---:|
| 1 pair, 2 nodes, GB/s | 23.1 | 23.3 | 23.3 | 23.4 | 19.0 |
| 4 pairs at once, 2 nodes (= ranks 0-3 <-> 4-7), aggregate GB/s | 61.6 | 82.4 | 90.4 | 92.2 | 75.5 |
| 1 pair, 1 node (NVLink), GB/s | 70.9 | 87.4 | 92.3 | 93.1 | 93.6 |

Latency 2 nodes: 13.5 us (8 B), 3.9-5.2 us (256 B-16 KB). The four Slingshot NICs carry four pairs at full rate, so
the 1 km pairs do not contend. Buffers must be explicit device memory (`acc_malloc`): managed buffers move at
2.4 GB/s (phase 21, job 7665375). In the 1 km 4x2 layout all donors (4-7) are on node 2 and all helpers (0-3) on
node 1 (`wrf_quilt_setup` rank order), so every flow crosses Slingshot. The largest flow (rank 4 -> 0, 44,719
columns) is 42.6 MB in and 36.7 MB out: ~1.8 + 1.6 ms.

### 3.3 Plan and step

* Once, collectively (first `NoahmpGpuRun`): `MPI_Allgather` of the land column counts; target = ceil(mean);
  donors (count > target) ship their LAST (count - target) columns of `ColumnList`; helpers fill to the target;
  greedy in rank order. 1 km 8 A100: 4->0 44,719; 4->1 18,659; 5->1 39,272; 5->2 17,444; 6->2 39,033; 6->3 16,544;
  7->3 41,393 (each rank has at most two flows). 5 km 4 A100: 2->0 5,651; 2->1 1,605; 3->1 6,045.
* Helper: a second `NoahmpIO_type` instance (`bal_io`) with a 1-row tile (`I = 1..nremote, J = 1`), allocated only for
  the 199 IN members (+ ZSOIL) with the owner's level extents, all ~370 scalar components copied from the owner;
  the kernel scalars refreshed on the device every step (`JULIAN`, `YEARLEN`, `CALCULATE_SOIL`, `DTBL`; all 39 when
  the configuration changes). SoA, `column_state` and `status` are sized `ncol + nremote`; remote column k uses slot
  `ncol + k` and the unchanged `NoahmpGpuDriverColumn`.
* Each step, donor: gather the shipped columns into `acc_malloc` buffers (one field-major kernel per flow), `Isend`,
  `Irecv` the results, launch its kept columns `async`, wait; scatter outputs and status back into `NoahmpIO`
  (only for clean columns; a failed column is reported to the owner and replayed on its host as before).
  Helper: pre-post `Irecv`, run its own columns, unpack, configure remote columns if needed, run them, gather
  outputs + status, `Isend`.
* Everything that follows (`update self(status)`, `NoahmpGpuUpdateRequiredOutputs`, replay, WRF output map) is
  unchanged.

### 3.4 Overlap

Within the Noah-MP phase the donor's kept columns run while the helper receives and runs the shipped ones, so the
phase time becomes max(donor local, helper local + transfer in + remote + transfer out). The helper is an ocean rank
that today idles at the next halo exchange for exactly this time. Further overlap (e.g. run the kernel in chunks so
transfers pipeline, or move the shipped columns to the front of the phase) is possible but not needed for the first
measurement. The WRF-side map kernels (23.6 ms/step on rank 4) cannot overlap with this: they run on the owner's tile.

## 4. Predicted gain (model, `cost_model.py`, `logs/cost_model.txt`)

Inputs: the per-rank kernel times of section 1, the plan of 3.3, the transport of 3.2, pack/unpack neglected.

| case | Noah-MP phase today (busiest rank) | with the count plan | gain | of the mean step |
|---|---:|---:|---:|---:|
| 1 km 8 A100 (step 0.38759 s) | 115.3 ms | 68.0 ms (ranks 0 and 4 limit) | 47 ms | **-12.2%** |
| 1 km, ideal cost balance, no transport | | 59.1 ms | 56 ms | -14.5% |
| 5 km 4 A100 (step 0.11306 s) | 24.6 ms | 16.3 ms | 8.3 ms | -7.4% |

The count plan leaves rank 0 slowest: its own 13k coastal columns cost 1.6 us each, and it also takes 44.7k columns.
A cost-weighted plan (time each rank's kernel for a few steps, then re-plan; possible because the helper holds no
state) recovers most of the remaining 2.3 points.

The prediction assumes the Noah-MP phase is on the critical path step by step (supported by section 2 and by the
penalty fit). The 1 km 8 A100 prediction is above the 10% threshold, so stage B (prototype) was done; see RESULT.md.

## 5. Effort

* Prototype (this folder): ~350 hand-written lines in `NoahmpGpuDriverMod.F90` (`gen/balance_driver.inc`,
  `gen/balance_vars.inc`) + ~1,970 generated lines (`gen_balance.py` -> `gen/balance_gen.inc`: pack/unpack kernels,
  helper IO allocation, scalar copy), applied to the cdec3cf4 tree by `apply_balance.py`; one Makefile dependency
  (`module_dm`). Runtime switch `WRF_NOAHMP_BALANCE=1` (off = the original code path).
* To productionize: carrier stage patch against `patches/noahmp_gpu_port/` (the generator must run on the stage-09
  sources, and be re-run whenever a transfer module changes, with the "unknown member" assertions as the guard);
  cost-weighted re-plan; nest support (one plan per `NoahmpIOdom`, currently a single global plan, `max_dom = 1`);
  the usual 7-day gate. Estimated 1-2 days after the prototype measurement.
