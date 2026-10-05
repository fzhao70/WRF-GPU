# Phase 22 item 4: Noah-MP column balance across MPI ranks (result)

2026-10-04. Design and stage-A measurements: `DESIGN.md`. Base binary cdec3cf4 (coastal arms). Nothing committed,
installed or staged in any arm; binaries live only in `track/bin` (v1) and `track/bin_v2` (v2).

## 1. Summary

| | 1 km 8 A100 (4x2) | 5 km 4 A100 (2x2) |
|---|---:|---:|
| predicted (stage A, count plan) | -12.2% | -7.4% |
| measured, count plan (`WRF_NOAHMP_BALANCE=1`) | **-10.7%** (v1), -10.0% (v2) | **-5.6%** (v1), -5.8% (v2) |
| measured, cost plan (`WRF_NOAHMP_BALANCE=2`, v2) | **-11.4%** | -5.8% |
| coastal GPU vs 8 CPU nodes (0.41093 s) | 1.06x -> 1.19x | |
| gates | byte-identical to cdec3cf4 (coastal 1 km and 5 km, ocean 5 km, restart file at 5 km, repeats) | |

Extra arm, not gated (same code, intra-node flows): coastal 1 km 4 A100 (job 7705827) -12.1% (count plan),
-12.4% (cost plan); GPU vs 8 CPU nodes 0.59x -> 0.67x.

Uneven decomposition (stock `lats_to_mic`) was measured first and does not pay (+1.1 to +1.6% at 1 km, -1.0% at
5 km; DESIGN.md section 2).

## 2. What was built

Track tree `track/tree/WRFV4.8.0` = copy of the URBAN (cdec3cf4) tree. Only two files differ:
`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90` and `phys/Makefile` (one dependency on `../frame/module_dm.o`).
`apply_balance.py` rebuilds the driver from the pristine cdec3cf4 file plus `gen/balance_vars.inc`,
`gen/balance_driver.inc` (hand written, ~400 lines) and `gen/balance_gen.inc` (`gen_balance.py`, ~1,970 lines:
pack/unpack kernels for 199 IN / 168 OUT members, helper IO allocation, scalar copy). Snapshots and diffs against
cdec3cf4: `versions/v1/column_balance_v1.patch`, `versions/v2/column_balance_v2.patch`.

| binary | build job | contents |
|---|---|---|
| `track/bin/wrf.exe` c623c6bf | 7705618 | v1: count plan at the first call (`WRF_NOAHMP_BALANCE=1`) |
| `track/bin_v2/wrf.exe` 7ce28c74 | 7705708 | v2: v1 + cost plan (`=2`: time each rank's unbalanced kernel at call 2, plan at call 3, resize the SoA) + timing line for zero-land helpers |

Unset or any other value of `WRF_NOAHMP_BALANCE` runs the original code path. `WRF_NOAHMP_BALANCE_TIMING=1` prints
per-rank phase times every 10 calls (`NOAHMP_BALANCE_TIMING` in rsl.error.*).

## 3. Gates (`gate.pbs`, fixed dt, history at start and end, io_form 2, unquilted; byte comparison with `cmp`)

| job | case | arms vs base cdec3cf4 | files | result |
|---|---|---|---|---|
| 7705619 | coastal 5 km 4 A100, 3 steps, + restart | v1 BAL=0, v1 BAL=1, v1 BAL=1 repeat | wrfout (2 frames), wrfrst (841 variables) | all BYTE-IDENTICAL |
| 7705620 | ocean 5 km 4 A100, 3 steps, + restart | v1 BAL=1 (plan reports 0 land, stays off) | wrfout, wrfrst | BYTE-IDENTICAL |
| 7705621 | coastal 1 km 8 A100 (2 nodes), 10 steps | v1 BAL=1, v1 BAL=1 repeat | wrfout (frames 0 s, 80 s) | both BYTE-IDENTICAL |
| 7705736 | coastal 5 km 4 A100, 3 steps, + restart | v2 BAL=2 (plan + SoA resize at call 3), v2 BAL=0 | wrfout, wrfrst | all BYTE-IDENTICAL |
| 7705735 | coastal 1 km 8 A100, 10 steps | v2 BAL=2, v2 BAL=2 repeat, v2 BAL=1 | wrfout | all BYTE-IDENTICAL |

As expected: the same kernel runs the same column from the same inputs, and the owner's `NoahmpIO` holds every member
the kernel writes after every step. The 1 km gates exercise inter-node flows and a zero-land helper (rank 3). The
restart files cover the members not in history. Large output files were deleted after comparison
(`runs/gate_*/output_files_compared.txt` lists them). Not run: 7-day gate, host-replay path (no column failed in any
run), nests.

## 4. Performance (`ab.pbs`: the arm's own namelist, 20 simulated minutes, adaptive dt, first 3 steps dropped, palindrome)

| job | case | arm | mean s/step | vs A | ordinary steps | vs A |
|---|---|---|---:|---:|---:|---:|
| 7705672 | 1 km 8 A100 (quilted, as the arm) | A cdec3cf4 | 0.38784 | | 0.36008 | |
| | | B v1 count plan | 0.34621 | **-10.73%** | 0.31844 | -11.57% |
| 7705737 | 1 km 8 A100 | A cdec3cf4 | 0.38886 | | 0.36107 | |
| | | B v2 count plan | 0.34990 | -10.02% | 0.32186 | -10.86% |
| | | C v2 cost plan | 0.34450 | **-11.41%** | 0.31674 | -12.28% |
| 7705827 | 1 km 4 A100 (unquilted) | A cdec3cf4 | 0.69547 | | 0.64327 | |
| | | B v2 count plan | 0.61117 | -12.12% | 0.55887 | -13.12% |
| | | C v2 cost plan | 0.60904 | -12.43% | 0.55669 | -13.46% |
| 7705671 | 5 km 4 A100 (2 palindromes) | A cdec3cf4 | 0.11298 | | 0.09318 | |
| | | B v1 count plan | 0.10665 | **-5.60%** | 0.08694 | -6.70% |
| 7705738 | 5 km 4 A100 | A cdec3cf4 | 0.11415 | | 0.09437 | |
| | | B v2 count plan | 0.10750 | -5.83% | 0.08775 | -7.01% |
| | | C v2 cost plan | 0.10756 | -5.77% | 0.08773 | -7.04% |

Every B and C run is faster than every A run of its job (ranges in `runs/ab_*/results.txt`). The v2 count-plan
pair at 1 km has one slow run (0.35254 vs 0.34726); the v1 job (0.34609/0.34633) is the cleaner count-plan number.

### 4.1 Where the time goes (ms per call over 150 calls, 1 km 8 A100, `runs/ab_*/B_r1a/timing.txt`)

| rank | role | own kernel | wait for inputs | serve (unpack, remote kernel, pack, send) | phase |
|---|---|---:|---:|---:|---:|
| 4 (v1 count) | donor, keeps 57.9k of 121k | 74.4 (incl. waiting for its helpers) | | | ~75 |
| 0 (v1 count) | helper, own 13.4k + 44.6k | 23.1 | 0.0 | 52.0 | ~75 |
| 1 (v1 count) | helper, own 10 + 57.9k | 1.7 | 6.1 | 66.1 | ~74 |
| 3 (v2 cost) | helper, own 0 + 62.5k | 0 | 4.5 | 67.4 | ~72 |
| 4-7 (v2 cost) | donors | 67.0-70.4 (incl. wait) | | | ~70 |

Unbalanced, the busiest rank's column kernel takes 115.3 ms (ACC_TIME, DESIGN.md section 1); balanced, the phase
takes ~70-75 ms, i.e. 40-45 ms/step saved, which is the measured step gain (41.6 ms with v1, 44.4 ms with the cost
plan). The model predicted 68 ms (count plan) and 59 ms (perfect balance). The difference is helper overhead the
model left out: waiting 4.5-6 ms for the inputs (two donors' 55-60 MB into one NIC plus the donors' pack, ~1 ms) and
~6 ms of unpack/pack/return inside `serve`. Helper-side remote kernels run at the donor's per-column cost, as
modelled.

At 5 km the helpers limit (rank 1: 2.4 ms own + 16.0 ms serve for 7.6k remote columns); the phase drops from 24.6 to
~18 ms (model 16.3).

The cost plan helps at 1 km because the coast columns of rank 0 cost 1.6 us each against 0.94 us on the land ranks;
it moves fewer columns to rank 0 (34.4k instead of 44.6k). At 5 km per-column costs are uniform and the two plans
are equal.

## 5. Remaining overhead and next steps (not done)

1. Chunked pipelining of each flow (helper starts on the first chunk while the rest arrives, returns chunks as they
   finish): would hide most of the 10-12 ms of transfer/pack on the helper side, worth up to ~2.5% at 1 km.
2. Trim the IN set: write-only members that every path writes need not be shipped in (113 of 199 members are
   write-only; only the conditional and read-modify-write ones are needed). Needs a per-member audit like the urban
   audit; halves the input transfer.
3. Weight the plan with the helper overhead (the cost plan still ends with helpers ~2-5 ms behind the donors).
4. The owner-side `noahmpwrfmain` map kernels (25.0 ms/step on rank 4 vs 1.3 ms on the zero-land rank 3, ACC_TIME)
   are untouched by this scheme; they are 03_percol_cost's item and are now a large part of what is left of the land
   penalty on the donor ranks.

## 6. Effort to productionize

* Convert to a carrier stage (`patches/noahmp_gpu_port/`), with `gen_balance.py` run on the stage-09 sources at
  stage-generation time; the generator's assertions (every member the kernel references is classified; every
  written member is per-column) are the guard against transfer-module drift.
* Decide the default: cost plan (`=2`) is the better and still deterministic-in-results choice (the plan depends on a
  timing, the results do not).
* Nests: one plan per `NoahmpIOdom` (the prototype has one global plan and a single `bal_io`; `max_dom = 1` only).
  A column-list rebuild after planning stops the run with a message (it does not happen with a static land mask).
* Gates still owed: 7-day coastal 5 km byte identity vs cdec3cf4 with `=2`, a forced host-replay test (a failed
  remote column must be replayed on the owner), and the ocean 1 km arms.
* Estimate: 1-2 days, plus the 7-day gate.

## 7. Files

| what | path (this folder) |
|---|---|
| design, cost model inputs | `DESIGN.md`, `landsplit.py`, `lats_model.py`, `cost_model.py`, `fieldbytes.py`, `acctime_parse.py`, `logs/*.txt` |
| measurement jobs | `meas.pbs` (7705409, 7705410), `osu_offload.pbs` (7705418) |
| generator, driver code, apply | `gen_balance.py`, `gen/`, `apply_balance.py`, `versions/v1`, `versions/v2`, `syntax_check.sh` |
| build | `track/build.pbs` (7705593 superseded, 7705618 v1, 7705673 superseded, 7705708 v2), `track/logs/` |
| gates | `gate.pbs`, `ncdiff.py`, `runs/gate_<job>/` |
| A/B | `ab.pbs` (7705671, 7705672, 7705737, 7705738, 7705827), `runs/ab_<job>/` |
