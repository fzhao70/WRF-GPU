# Phase 20 — Whole fix for per-call managed allocations (plan, 2026-09-29)

Branch `phase20_whole_fix`, from `phase19_idle_optimization_II` at `27577ac27` plus the uncommitted OVH source
(`dyn_em/adapt_timestep_em.F`, `dyn_em/module_em.F`). Baseline binary: **OVH** `8567a1b6`
(`diagnostics/phase19_idle_optimization_II_20260927/tracks/OVH/bin`). Evidence:
`diagnostics/phase19_idle_optimization_II_20260927/RESULTS.md` (sections 19b, RAD4, WSMS) and
`measure/alloc/runs/ovh.7640717.desched1/alloc_summary.txt`.

## 1. Problem

Under `-gpu=mem:managed`, every automatic (per-call) array in a GPU-ported routine is served by the NVHPC runtime
memory pool. When the pool cannot serve it, the runtime makes a real `cuMemAllocManaged` / `cuMemFree` per call, and
the GPU then first-touches fresh pages (page faults). The pool's behaviour is controlled by the undocumented
`NVCOMPILER_ACC_POOL_THRESHOLD` (silently ignored above 100).

Measured:

| case | setup | mean step |
| --- | --- | ---: |
| 1 km, 4 A100, OVH | threshold 100 (production) | 0.632 s |
| 1 km, 4 A100, OVH | threshold unset | 2.968 s (4.7x) |
| 1 km, 4 A100, WSMS (WSM6 scratch only) | threshold 100 / unset | 1.011 / 1.012 s |
| 2.5 km, RAD4 (+280 MB persistent SW pool) | threshold 100 | +4.4% (WSM6 re-faults after every radiation call) |
| 2.5 km, RAD5 (RAD4 + WSM6 scratch) | threshold 100 | +12.4% |

Every piecemeal fix so far (SCR, RAD4, WSMS, RAD5) **moved** the pool failure to other routines instead of removing
it. Production is fast today only because the threshold is 100; the step is fragile to any change in device-memory
use (new persistent arrays, compiler version, larger domain).

Allocation census (job 7640717: 1 km, OVH, threshold unset, rank 0, 30 steps): **6,361 `cuMemAllocManaged` and
12,486 `cuMemFree`**, ~11 s of free time (~0.4 s/step) plus the first-touch faults. Half of the frees have a WRF
call stack, from **29 routines**:

| routine (file) | frees | free ms |
| --- | ---: | ---: |
| horizontal_diffusion_s (module_diffusion_em) | 1,540 | 1,088 |
| advect_scalar_pd (module_advect_em) | 1,320 | 1,035 |
| rk_update_scalar (module_em) | 486 | 400 |
| advect_scalar (module_advect_em) | 405 | 328 |
| radiation_driver (module_radiation_driver) | 363 | 23 |
| advance_w (module_small_step_em) | 270 | 222 |
| pbl_driver (module_pbl_driver) | 191 | 65 |
| horizontal_diffusion_u_2 / _v_2 / _w_2 (module_diffusion_em) | 163 each | ~135 each |
| rk_update_scalar_pd (module_em) | 162 | 132 |
| cal_titau_12_21 / _13_31 / _23_32 (module_diffusion_em) | 114 / 57 / 57 | 104 / 261 / 46 |
| cal_deform_and_div, calculate_n2, compute_diff_metrics, smag2d_km (module_diffusion_em) | 81 / 81 / 27 / 27 | |
| advect_u / _v / _w (module_advect_em), curvature (module_big_step_utilities_em) | 81 each | ~65 each |
| solve_em | 58 | 293 |
| surface_driver, shallowcu_driver, relax_bdy_dry / _scalar (module_bc_em) | 54 / 81 / 27 / 27 | |

The other **6,243 frees have no call stack** (frame-pointer unwinding failed) — half the problem is unattributed.

## 2. Goal and acceptance

Remove the costly per-call managed allocations from the time step (the W1b-selected arrays), so the model no longer
depends on the pool threshold.

1. **~Zero real per-call allocations**: in steady steps (step >= 4) on rank 0 at 1 km with the threshold unset,
   `cuMemAllocManaged` ~ 0 per step (census re-run). Not every array has to be persistent: only the W1b-selected set;
   the rest stays with the pool as long as the pool serves it.
2. **Threshold-independent**: 1 km mean step with the threshold unset within noise of threshold 100, and both no
   slower than OVH at threshold 100 (0.632 s).
3. **No regression** at 5 km and 2.5 km (threshold 100 and unset), palindrome A/B vs OVH in one job.
4. **Byte identical** to OVH at 5 / 2.5 / 1 km (every wrfout `cmp`), same-binary repeat identity, and the 5 km 7-day
   run byte identical to the COMB2 7-day run (`phase19.../gpu7day_5km_comb2`; OVH is byte identical to COMB2).
5. **Memory fits**: peak GPU memory at 1 km on 4 A100 <= 85% of device memory = **34,800 MiB** of 40,960 MiB
   (`nvidia-smi` memory.used, 1 s sampling, every GPU of the node; OVH: 31,355 MiB = 76.6%). The 15% margin covers
   spikes the 1 s sampling misses, restart/history writes, and the pool's sensitivity near full memory. The same 85%
   rule applies to any GPU-count sizing (V100 32 GB: 27,800 MiB).

Then (W6): the RAD4 column-first SW inputs are retried on top and must pass the same A/B without the WSM6 side effect.

## 3. Steps

### W0 — Finish the census (measurement only; no code)
* Re-run `measure/alloc/alloc_census.pbs` with `--backtrace=dwarf` (and `--cudabacktrace=memory:0`) so the 6,243
  unattributed frees get stacks; check in particular WSM6, Noah-MP, YSU, RRTMG drivers.
* Also run it at 2.5 km with threshold unset and at 1 km with threshold 100, to see which allocations the pool
  already serves and which it never does.
* Output: `ALLOC_INVENTORY.md` — routine, calls/step, share of free time.

### W1 — Array inventory (Codex, read-only scan; Claude verifies against the files)
For every routine from W0: list each automatic array (name, type, bounds expression) and its size at 1 km per rank
(500 x 500 x 60 tile, 4 bytes); mark whether the routine is called with different bounds in one step (chunking,
staggered u/v/w bounds, nested domains) and whether any host (non-kernel) code touches the array.
Output: `ARRAY_INVENTORY.csv` + the total persistent bytes if every array became persistent.
**Done 2026-09-29:** `ARRAY_INVENTORY.md` (245 active arrays, 9.86 GB summed at 1 km; raw scan in `w1/`).

### W1b — Per-array cost census: keep only the arrays that pay (measurement only; no code)
Rule: an array is made persistent only if keeping it saves more than the GPU memory it costs. Rarely used or cheap
arrays stay with the NVHPC pool as today.

Existing routine-level data already separates them (1 km, threshold unset, per steady step):

| routine | allocations/step | free ms/step | array set | first verdict |
| --- | ---: | ---: | ---: | --- |
| horizontal_diffusion_s | 56 | 40.2 | 483 MB | persist |
| advect_scalar_pd | 48 | 37.8 | 486 MB | persist |
| solve_em | 2 | 10.2 | 3,661 MB | persist only its 2 allocating arrays |
| radiation_driver | 12.5 | 0.5 | 829 MB | leave to the pool (cheap) |
| shallowcu_driver | 3 | 0.09 | 190 MB | leave to the pool |

What is missing is per-array data: the census names the freeing routine, not the array or its bytes, and the
allocations carry no call stack. Steps:
1. Re-run the census (`measure/alloc/alloc_census.pbs`, 1 km, threshold unset) with nsys memory-usage tracking
   (`--cuda-memory-usage=true`), which records the address and byte size of every allocation.
2. Match each allocation to its array by routine (the free's call stack, paired by address) plus byte size (the W1
   inventory gives the exact size of every array at 1 km).
3. Rank arrays by cost = allocations/step x (free time + first-touch fault time), against their memory (MB).

Selection rule:
1. Make persistent the arrays allocated on most steps with the highest cost per MB, starting from the top.
2. Stop when the census shows ~0 real allocations per steady step, or when the next array would push the peak over
   the memory limit (acceptance 5: 34,800 MiB).
3. Everything else stays in the pool.

Caveat: the pool's behaviour depends on what is kept — removing the big frequent arrays frees pool room, so the rest
may then be served. The selected set is confirmed by a census re-run, not predicted.
Output: `W1B_ARRAY_COST.md` (ranked list, selected set, its persistent MB).

**Target set (user decision 2026-09-29)** — ranked by re-allocations per array per step (first-touch cost scales with
bytes allocated per step; free time is only ~0.17 s of the 2.3 s the 1 km step loses without the threshold). Sizes at
1 km per GPU from `ARRAY_INVENTORY.md`; "which arrays" assumes only each routine's large arrays allocate — W1b confirms.

| routine | file | arrays kept | MB kept | re-allocations / array / step |
| --- | --- | ---: | ---: | ---: |
| horizontal_diffusion_s | dyn_em/module_diffusion_em.F | 8 | 483.4 | 7 |
| advect_scalar_pd | dyn_em/module_advect_em.F | 8 | 485.8 | 6 |
| solve_em (moist_tend, moist_old — inferred) | dyn_em/solve_em.F | 2 | 880.8 | 1 |
| rk_update_scalar | dyn_em/module_em.F | 1 | 60 | 18 |
| advect_scalar | dyn_em/module_advect_em.F | 1 | 62 | 15 |
| advance_w | dyn_em/module_small_step_em.F | 1 | 60 | 10 |
| rk_update_scalar_pd | dyn_em/module_em.F | 1 | 60 | 6 |
| advect_u, advect_v, advect_w | dyn_em/module_advect_em.F | 1 each | 3 x 62 | 3 |
| curvature | dyn_em/module_big_step_utilities_em.F | 1 | 60 | 3 |
| cal_titau_12_21 | dyn_em/module_diffusion_em.F | 2 | 121 | 2 |
| **total** | 6 files, 12 routines | | **~2,450 MB = ~2,340 MiB** | |

Expected 1 km peak (upper bound; the pool already holds part of this at the peak today):
31,355 MiB (OVH) + ~2,340 MiB = **~33,700 MiB = ~82%** of 40,960 MiB, below the 34,800 MiB limit (acceptance 5).

Left to the pool: horizontal_diffusion_u_2/_v_2/_w_2 (484 MB each, <1 re-allocation per array per step),
calculate_n2, cal_deform_and_div, cal_titau_13_31/_23_32, smag2d_km, compute_diff_metrics, relax_bdy_dry/_scalar,
and the four physics drivers (pbl, radiation, surface, shallowcu). They are added only if the census re-run after W3
shows the pool still failing on them, and only while the peak stays under 34,800 MiB.

### W2 — Design decision (Claude)
* If the W1b-selected set fits the memory budget (acceptance 5): **per-routine persistent scratch** (the SCR pattern:
  module-level `SAVE` allocatables with the same bounds, allocated once, re-allocated only on a bounds change,
  `!$acc data create` -> `data present`, or `declare create` where the routine had no data region).
* If not: a **shared scratch arena** (one module, a few large buffers, routines that never run concurrently take
  slices), so memory is the maximum per phase of the step, not the sum.
* Rules learned in phase 19:
  - one shape per array per step: routines called with varying bounds need either equal-shape calls (the WSM6
    equal-chunk fix) or one buffer per distinct shape — never a free/re-allocate on a bounds change inside a step;
  - convert all routines of one file together, and judge the change only as a whole (piecemeal moves the failure);
  - persistent arrays keep stale values where automatic arrays had undefined ones: the byte-identity gate catches a
    read-before-write; do not add initialisation;
  - `phys/physics_mmm` is a submodule: edits there are carried as a root patch file.

### W3 — Implement in file batches (Codex edits, Claude verifies each diff; one track per batch, cumulative)
Scope: the W1b target set only (12 routines, 6 files). Order by measured free time:
1. `dyn_em/module_diffusion_em.F` (horizontal_diffusion_s, cal_titau_12_21)
2. `dyn_em/module_advect_em.F` (advect_scalar_pd, advect_scalar, advect_u/_v/_w)
3. `dyn_em/module_em.F` (rk_update_scalar, rk_update_scalar_pd), `dyn_em/module_small_step_em.F` (advance_w),
   `dyn_em/module_big_step_utilities_em.F` (curvature), `dyn_em/solve_em.F` (the 2 allocating arrays)
4. Only if the census after batch 3 still shows real allocations: the left-to-the-pool routines, in cost order,
   within the 34,800 MiB limit.
Per batch: build (`infra/build_tree.pbs`), 5 km `cmp` smoke test, and a 1 km threshold-unset allocation count. The
count must fall batch by batch; timing is judged only after the last batch.

### W4 — Whole A/B and verification
* Palindrome A/B vs OVH: 5 km and 2.5 km (threshold 100), 1 km (threshold 100 and unset, as `wsm_1km.pbs`).
* Census re-run: acceptance 1.
* 5 km 7-day run, byte identity against the COMB2 7-day run (43 wrfout files).

### W5 — Production (user decisions)
* Build production from the branch, stage (check `HOLD_BINARY` first).
* Whether to remove `NVCOMPILER_ACC_POOL_THRESHOLD=100` from `environment.sh` — only after acceptance 2 holds.

### W6 — Retry RAD4 on top
Apply the RAD4 SW change (column-first solver inputs, `tracks/RAD4`, solver -27% at 2.5 km) to the W4 tree and A/B
at 5 / 2.5 / 1 km. Accept only with no regression at any resolution.

## 4. Gates and measurement rules (unchanged from phase 19)
* Byte identity by `cmp` of every wrfout against OVH; same-arm repeats identical; 7-day identity before production.
* Timing only by palindrome A/B in one job; never compare across jobs.
* nsys / ncu jobs one at a time; ncu dynamic metrics only with application replay of a single process
  (`measure/radk/ncu_app.pbs` recipe).
* Every job with `-l job_priority=premium`; builds with `-j 1`; check `qstat -x` before resubmitting.

## 5. Out of scope
Radiation algorithm changes (fused SW solver, 1-ULP oracle), land-domain case, CPU-comparison runs.
