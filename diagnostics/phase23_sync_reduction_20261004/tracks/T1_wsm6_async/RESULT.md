# T1: WSM6 chunk loop on one async queue (phase 23, 2026-10-04)

Base: d87a3cd0 (`base/bin`). Candidate: **v2, wrf.exe `3383232c`** (`bin/`, same file as `bin_v2/`), patch
`T1_wsm6_async.patch` (3 files, applies cleanly to `base/tree`). v1 (`c6acaf6c`, `bin_v1/`, `v1.patch`) is an
intermediate step, kept for the attribution. Chunk size and chunk count logic are unchanged.

## Change

Files: `phys/module_mp_wsm6.F` (WRF driver `wsm6`), `phys/physics_mmm/mp_wsm6.F90`, `phys/physics_mmm/mp_wsm6_effectRad.F90`.

| step | what | why |
|---|---|---|
| v1 | `async(1)` on all 48 WSM6 kernels (driver pack/unpack 9, `mp_wsm6_run` 30, `slope_wsm6` 1, `nislfv_rain_plm(6)` 2, effectRad 6) | no sync after each kernel |
| v1 | effectRad: the `has_qc/has_qi/has_qs` reduction and its `if` guards removed | the reduction is a device-to-host read (a sync + memset + D2H per flag). Each guarded loop `CYCLE`s exactly the points that made its flag false, so running it unconditionally gives the same values |
| v1 | driver chunk buffers allocated once before the chunk loop; one `!$acc wait(1)` after the loop | buffers must not be freed while queued kernels use them |
| v1 | `!$acc wait(1)` at the end of `mp_wsm6_run` and of effectRad (per chunk) | their work arrays were automatic arrays, freed on return |
| v2 | `mp_wsm6_run` and `mp_wsm6_effectRad_run` become thin wrappers: the scheme moves unchanged to `mp_wsm6_run_body` / `mp_wsm6_effectRad_body`, whose 59 + 5 former automatic arrays are now dummy arguments backed by persistent module scratch (`wsm6_scr2d/scr1d/scri1d/scrl1d`, `wsm6re_scr2d`, `enter data create` once); the effectRad `data create` region is gone | freeing an automatic array that queued async kernels may still use makes the NVHPC pool synchronize (v1 trace: 58 `cuEventSynchronize` after every per-chunk wait) |
| v2 | driver buffers `save` (allocated at the first call, reallocated only if ncolc/kts/kte change); the per-chunk waits removed | the only wait left is the one after the chunk loop |
| v2 | `!$acc wait(1)` added before every reallocation (`exit data delete` + `deallocate`) of WSM6 persistent arrays | never runs in practice (bounds are fixed in a run); keeps a reallocation safe under async |

No explicit data clauses were added. Queue 1 is the tree's existing convention (`async(1)` + `wait(1)` in dynamics and YSU).

## Syncs and GPU idle (nsys, 1 km 8 A100, 4 min, steps 6-25, `infra/sync_sites.py`; tables in `sync/`)

| binary (trace job) | WSM6 syncs/step | WSM6 idle ms/step, rank 0 / rank 1 | all syncs/step | all idle ms/step, rank 0 / rank 1 |
|---|---:|---:|---:|---:|
| base d87a3cd0 (7708773 p1_n2) | 371 | 4.87 / 4.83 | 1164 | 32.57 / 24.23 |
| v1 c6acaf6c (7708840) | 13 | 0.67 / 0.67 | 793 | 29.94 / 21.83 |
| v2 3383232c (7708962) | **1** | 0.46 / 0.43 | 781 | 27.42 / 20.38 |

Coastal rank 0 (p4_coast): base 371 syncs, 4.83 ms; v1 13; v2 1.
WSM6 sites in base: `mp_wsm6_run` 232, `wsm6` driver 75, `slope_wsm6` 24, `nislfv_rain_plm` 16, effectRad 16 (incl. 12 memset + 12 D2H of the flags), `nislfv_rain_plm6` 8.

What is left in v2 after the single wait (0.46 ms GPU idle/step): 232 `cuEventSynchronize` (+232 `cuEventRecord` at launch).
They come from the **runtime-sized private arrays** of the three `nislfv` kernels per chunk (18 + 22 + 18 private arrays of size km):
for an async launch the runtime records one event per private-array buffer and frees them at the wait.

## Identity

| test | job | result |
|---|---|---|
| v1 5 km gate: ocean, coast vs base; coast repeat | 7708830 | all byte identical (279 vars, 4 frames) |
| v2 5 km gate: ocean, coast vs base; coast repeat | 7708961 | all byte identical |
| v1 1 km 8 A100 KEEP=1: B vs A, B r1 vs r2, A r1 vs r2, ocean + coast | 7708841 | all byte identical |
| v2 1 km 8 A100 KEEP=1: B vs A, B r1 vs r2, A r1 vs r2, ocean + coast | 7709266 | all byte identical |
| v2 5 km 7-day vs COMB2 reference (15,120 steps) | 7709607 | **43/43 byte identical** |

## Timing (mean s/step, 20-min window, ORDER A B B A; A = base d87a3cd0)

| grid, GPUs | case | A (base) | B | delta | job |
|---|---|---:|---:|---:|---|
| 1 km, 8 A100 | ocean | 0.21768 | v1 0.21672 | -0.96 ms (-0.44%) | 7708841 |
| 1 km, 8 A100 | coast | 0.22521 | v1 0.22416 | -1.06 ms (-0.47%) | 7708841 |
| **1 km, 8 A100** | **ocean** | 0.21781 | **v2 0.21353** | **-4.28 ms (-1.97%)** | 7709266 |
| **1 km, 8 A100** | **coast** | 0.22544 | **v2 0.22114** | **-4.31 ms (-1.91%)** | 7709266 |
| 1 km, 4 A100 | ocean | 0.38695 | v2 0.38567 | -1.29 ms (-0.33%) | 7709608 |
| 1 km, 4 A100 | coast | 0.39979 | v2 0.39866 | -1.14 ms (-0.28%) | 7709608 |
| 2.5 km, 4 A100 | ocean | 0.14185 | v2 0.14121 | -0.65 ms (-0.45%) | 7709610 |
| 2.5 km, 4 A100 | coast | 0.14648 | v2 0.14572 | -0.76 ms (-0.52%) | 7709610 |
| 5 km, 4 A100 | ocean | 0.07229 | v2 0.07191 | -0.39 ms (-0.53%) | 7709609 |
| 5 km, 4 A100 | coast | 0.07597 | v2 0.07474 | -1.23 ms (-1.62%) | 7709609 |

Palindrome repeats agree within 0.2% at 1 km (A 0.21781/0.21781, B 0.21349/0.21357; coast B 0.22093/0.22134); the 5 km
ocean B repeats differ by 1.6% (0.07133/0.07248), so the 5 km ocean delta is inside noise.

Where the 1 km 8 A100 gain comes from (v2, ocean): ordinary step 0.19003 -> 0.18712 (-2.9 ms); radiation step
1.5512 -> 1.4810 (-70 ms, -4.5%, 3 of 147 steps). On 1 node the radiation step does not change (2.897 -> 2.894).

Attribution (job 7710662, 1 km 8 A100 ocean, ORDER A S B B S A; S = `scr/bin` `e318be2f` = v2 with every `async(1)` and
`wait(1)` removed, i.e. persistent scratch + effectRad guard removal, all synchronous; timing control only, not identity-gated):

| arm | mean | delta vs A | ordinary | radiation step |
|---|---:|---:|---:|---:|
| A base | 0.21776 | - | 0.18997 | 1.5518 |
| S scratch only, synchronous | 0.21470 | -3.06 ms (-1.41%) | 0.18833 | 1.4806 |
| B v2 (scratch + async) | 0.21337 | -4.39 ms (-2.01%) | 0.18701 | 1.4788 |

* Persistent scratch alone gives 70% of the gain, including all of the radiation-step gain (WSM6 no longer allocates and
  frees about 60 large arrays per chunk; on radiation steps that churn is expensive).
* The async queue adds -1.33 ms/step (mean) / -1.32 ms (ordinary step) on top: the part due to the 370 removed syncs.
* v1 (async without persistent scratch, 13 syncs) gave -0.96 ms: the event syncs from freeing automatic arrays ate
  part of the async gain.

## Notes

* The phase-21 estimate (4.9 ms/step of GPU idle charged to WSM6 syncs) was an upper bound: the sync removal itself is
  worth about 1.0-1.3 ms/step at 1 km 8 A100 (v1; v2 minus S). The rest of the v2 gain is the persistent scratch.
* Memory: v2 keeps the WSM6 work arrays (about 46 x ncolc x nk x 4 B + driver buffers) allocated between calls instead
  of returning them to the pool. The 1 km 1-node run (tightest memory) shows no slowdown.
* The build recompiled the Noah-MP glacier/driver modules too (`logs/build.7708797/recompiled.txt`): the base tree's
  reverted sources were newer than their objects. No Noah-MP source was edited; the 5 km and 1 km byte identity vs
  `base/bin` covers it.
* Open: the 232 event syncs/step from runtime-sized private arrays in the `nislfv` kernels (about 0.4 ms/step of idle
  after the final wait). Removing them needs compile-time-sized private arrays or explicit (i,k) scratch in
  `nislfv_rain_plm(6)`; not done.

## Files

`T1_wsm6_async.patch` (v2), `v1.patch`, `src_v1/` (v1 sources), `specs/`, `gates/`, `runs/`, `sync/`, `prof/` (track
profile script + traces 7708840 v1, 7708962 v2), `scr/` (attribution control: v2 without async).
Build: v1 job 7708797 (`c6acaf6c`), v2 job 7708940 (`3383232c`), scratch-only control job 7710645 (`e318be2f`).
