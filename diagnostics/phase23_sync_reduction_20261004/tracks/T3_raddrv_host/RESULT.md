# T3: host work after the every-step `radiation_driver` kernel (phase 23, 2026-10-04)

Verdict: **PASS, byte identical, 1 km 8 A100 -3.67% ocean / -3.24% coast** (binary C = `2d3ed4a3`, two source edits).
The named lever (radiation_driver line 3144) was only ~0.5 ms/step, a third of the 1.5 ms estimate; the larger gain
came from a second host loop of the same kind found in the same traces (`zero_tend2d`).

## 1. What the 3144 site really was (base d87a3cd0, profile job 7708773)

* Line 3144 of `phys/module_radiation_driver.f90` is the last kernel of `radiation_driver` (`cldt` from `cldfra`); it runs every
  step and is not the problem. The 3 syncs charged to it are the kernel's own end-of-region sync plus the two `acc_wait(1)` in
  `RSL_LITE_EXCH_Y/X` of `HALO_PWP` (empty exchange, `sf_ocean_physics=0`; MPI already skipped). All three are followed by the
  **same** gap, so `sync_sites.py` counts it three times (base: 2.33-2.52 ms "idle" at ocean ranks 0/1).
* True gap 3144 kernel end -> next GPU op (`analysis/gap_timeline.py`, `analysis/host_gaps.py`): median 0.48-0.56 ms, 0.52-0.53 ms/step
  (gaps >= 100 us, rank 0, ocean and coast). The next GPU op is the first kernel of `surface_driver` (line 1549); no CUDA API
  call in between, i.e. pure host work.
* The host work: `q_ref2m = 0.0` at the top of `surface_driver` (`phys/module_surface_driver.F:1581`). `q_ref2m` is an automatic
  array `(ims:ime, maxpatch=10, jms:jme)` (5.3 MB per rank at 1 km 8 A100, allocated managed: `pgf90_auto_alloc04m`), zeroed on the
  host every step and read only inside `CASE (CLMSCHEME)`.

## 2. The second lever found in the same traces: `zero_tend2d` on the host

`analysis/um_bursts.py` (UM migrations, nsys memcpy kind 12 = DtoH, 11 = HtoD) on the base trace, per step, rank 0, 1 km 8 A100 ocean:

| burst (last kernel -> next kernel) | DtoH MB | HtoD MB | burst to next kernel, us |
|---|---:|---:|---:|
| `rk_tendency_375 -> ieva ww_split_302` (3/step) | 5.51 | 0 | 3887 |
| `init_zero_tendency_2034 -> 2058` | 1.05 | 0 | 555 |
| `rk_addtend_dry_1065 -> spec_bdytend_1570` (2/step) | 0 | 1.57 | 509 |
| `small_step_prep_229/200 -> 242` (3/step) | 0 | 3.15 | 1351 |

Cause: `zero_tend2d` (`dyn_em/module_big_step_utilities_em.F`) is a host loop, called on `mu_tend`, `mu_save` (rk_tendency, every RK
substep) and `mu_tendf` (init_zero_tendency). Those are GPU-resident managed arrays: each call migrated them to the host, the next
GPU kernels migrated them back. `zero_tend` (3-D) was already on the device; `zero_tend2d` was not.

## 3. Change (patch `T3_raddrv_host.patch` vs base/tree)

1. `phys/module_surface_driver.F`: `IF ( sf_surface_physics .EQ. CLMSCHEME ) q_ref2m = 0.0` (was unconditional).
2. `dyn_em/module_big_step_utilities_em.F` `zero_tend2d`: `!$acc parallel loop collapse(2) async(1)` + the same
   `IF (.NOT. ser_skip_exit_drain) !$acc wait(1)` as `zero_tend` (no data clauses; stores of 0.0 only, no arithmetic).

## 4. Builds

| arm | content | build job | sha256 (first 8) |
|---|---|---|---|
| A | base d87a3cd0 | - | d87a3cd0 |
| B | change 1 only (`bin/`) | 7708805 | 7a853e1e |
| C | changes 1 + 2 (`bin_b/`, the deliverable) | 7708856 | 2d3ed4a3 |

## 5. Identity

| test | job | result |
|---|---|---|
| 5 km gate B: ocean vs base, coast vs base, coast repeat | 7708854 | GATE PASS x3 (4 frames, 279 vars) |
| 5 km gate C: ocean vs base, coast vs base, coast repeat (+ base vs base across jobs) | 7708885 | GATE PASS x4 |
| 1 km 8 A100 KEEP=1 (A r1 vs A r2, B r1/r2, C r1/r2; ocean + coast) | 7708887 | GATE PASS x10, but the arm namelist writes history hourly, so the 20-min run holds only the t=0 frame (vacuous) |
| 1 km 8 A100, history every 20 min (frame at t=20 min): A vs C, C repeat, ocean + coast | 7709626 | **GATE PASS x4** (2 frames, 279 vars: A vs C and C r1 vs r2, ocean and coast). Same job, mean: ocean 0.21865 -> 0.21045 (-3.75%), coast 0.22570 -> 0.21816 (-3.34%) |
| 5 km 7-day, C vs COMB2 reference | 7708964 | **43/43 byte identical**, mean 0.09323 s/step (base 7708774: 0.09533, other node) |

## 6. Timing (mean s/step of the 20-min window, first 3 steps dropped)

1 km 8 A100 (2 nodes), job 7708887, ORDER A B C C B A:

| case | A base | B (q_ref2m) | C (both) | B - A | C - A |
|---|---:|---:|---:|---:|---:|
| ocean | 0.21853 / 0.21846 | 0.21702 / 0.21695 | 0.21059 / 0.21034 | -1.51 ms (-0.69%) | **-8.03 ms (-3.67%)** |
| coast | 0.22556 / 0.22565 | 0.22453 / 0.22473 | 0.21807 / 0.21854 | -0.98 ms (-0.43%) | **-7.30 ms (-3.24%)** |

Repeats agree within 0.04% (A), 0.09% (B), 0.22% (C). Ordinary steps: ocean 0.19062 -> 0.18265 (-4.2%), coast 0.19781 -> 0.19039 (-3.8%).

1 node 4 A100, ORDER A C C A:

| grid, job | case | A base | C | C - A |
|---|---|---:|---:|---:|
| 1 km 4 A100, 7709355 | ocean | 0.38648 / 0.38682 | 0.37618 / 0.37617 | -10.48 ms (-2.71%) |
| 1 km 4 A100, 7709355 | coast | 0.40017 / 0.40014 | 0.38938 / 0.38865 | -11.14 ms (-2.78%) |
| 5 km 4 A100, 7709358 | ocean | 0.07241 / 0.07210 | 0.07077 / 0.07066 | -1.54 ms (-2.13%) |
| 5 km 4 A100, 7709358 | coast | 0.07585 / 0.07574 | 0.07414 / 0.07430 | -1.58 ms (-2.08%) |

2.5 km was not run.

## 7. Trace check of C (job 7708888, traced 1 km 8 A100, same passes as 7708773)

* 3144 -> `surface_driver` gap: gone from the gap table (>= 100 us); `sync_sites` idle at the 3144 site 2.33 -> 0.16 ms (ocean rank 0).
* `rk_tendency -> ww_split`, `init_zero_tendency`, `rk_addtend_dry -> spec_bdytend`, `small_step_prep` UM bursts: gone.
* `sync_sites` total GPU idle after syncs: ocean rank 0 32.57 -> 30.52, rank 1 24.23 -> 22.01; coast rank 0 35.38 -> 28.92, rank 1 35.57 -> 27.81 ms/step.
* Traced ordinary median: ocean 0.20751 -> 0.20017, coast 0.21217 -> 0.20790.

## 8. Open issues (not changed here)

* `surface_driver` lines ~3719-3817 (`.f90`): host loop `TH2 = T2*(1.E5/PSFC)**RCP` after the Noah-MP T2/Q2 kernel: 3.15 MB DtoH,
  ~2.0-2.3 ms burst per step. Porting it needs device `powf`, which may differ from host libm (the calc_coszen precedent); would
  need an identity test.
* `sfclayrev_187 -> surface_driver_2372`: 2.10 MB HtoD per step (GPU faulting host-written data), ~0.86 ms.
* Remaining UM bursts: `bl_ysu -> f_pack` 0.66 MB DtoH, `moist_physics_prep_em_5721 -> f_pack` 0.79 MB DtoH, Noah-MP driver ones (not touched: Noah-MP rule).
* `HALO_PWP` still issues two `acc_wait(1)` per step with nothing packed (~2 us each; not worth a change).

## Files

`T3_raddrv_host.patch`; `analysis/` (gap_timeline.py, host_gaps.py, um_bursts.py and their outputs on base 7708773 and C 7708888);
`specs/` (ab.txt, gate.txt, gate_b.txt); `ab_hist.pbs` (ab.pbs + history_interval override, identity only); `prof.pbs`; `w7d_b/` (7-day of C).
