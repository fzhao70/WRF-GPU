# T2_dyn_async: dynamics sync reduction (phase 23)

Verdict: **PASS.** Output is byte identical to d87a3cd0, the 7-day is 43/43, and the 1 km 8 A100 step is
**-11.0 ms (-5.0%) on the ocean case and -10.7 ms (-4.7%) on the coastal case**. About 6.5 ms of that comes
from one edit, `zero_tend2d`: a host loop moved to the GPU. T3 found the same edit independently. Not
installed, not committed.

## Change

Patch: `T2_dyn_async.patch`, a diff against `base/tree`. It touches 9 files and adds 309 lines. No
arithmetic changes. Edit scripts are in `tools/`.

1. **One SER batch per RK stage (`solve_em`).**
   - The batch runs from `rk_step_prep` to the end of each RK stage. The physics in `first_rk_step_part1/2`
     stays outside the batch.
   - A second batch covers the end-of-step boundary section, from `calc_p_rho_phi` to `set_w_surface`.
   - Both batches use the existing phase-18 mechanism: queue 1 shares the synchronous stream, and the
     `ser_skip_exit_drain` flag skips routine-exit waits. Each batch ends with one `!$acc wait(1)`.
     `RSL_LITE_EXCH_*` still waits on queue 1 before MPI.
   - The batches turn on only when `t2_batch` is true, which holds only for the configuration whose call tree
     I audited for host statements on device data:
     - non-hydrostatic, not polar or periodic;
     - moist and scalar advection option 0 or 1, momentum advection not WENO, no IEVA;
     - diff_opt≠1, no 6th-order diffusion, damp_opt≠2, no rad_nudge, no pert_coriolis, no Held–Suarez;
     - no perturb_bdy, no q_diabatic, km_opt not 2 or 5, no chem/tracer/scalar species;
     - none of the cumulus schemes that set `RQVFTEN`.

     Any other configuration runs the phase-18 batches unchanged.
2. **Advection.** `advect_u/v/w/scalar` had 5 synchronous regions per call.
   - On the all-GPU path (horizontal order 5, vertical order 3, no open or polar boundaries) the regions are
     now `async(1)` and the exit wait is gated.
   - On any other path the routine waits before its host code.
3. **Exit waits gated** (skipped inside a batch) in about 25 routines:
   - `advect_scalar_pd`, `WW_SPLIT`, `rk_update_scalar(_pd)`, `rk_addtend_dry`;
   - the `rk_step_prep` utilities, `rhs_ph`, `pg_buoy_w`, `coriolis`, `curvature`, `w_damp` (exit wait only);
   - `calc_p_rho_phi` (the hydrostatic branch now waits first);
   - `flow_dep_bdy`, `relax_bdytend_core`, `spec_bdytend`, `spec_bdy_final`, `mass_weight`;
   - `advance_w`, `set_w_surface`.

   Other changes in the same group:
   - The internal batches in `rk_tendency` and `rk_scalar_tend` now nest inside the stage batch.
   - When IEVA is on, these routines still wait at exit, because their local arrays are read by deferred
     kernels.
   - `zero_tend2d` was a host loop and is now one async kernel that writes the same 0.
   - Unchanged on purpose:
     - `calc_ww_cp` and `horizontal_pressure_gradient` keep their exit waits, because their local arrays are
       read on the device.
     - The `w_damp` reduction wait stays, because the host reads the CFL values.
4. **Present-only `!$acc data present(...)` regions removed** around managed module scratch arrays: advection,
   `rk_update_scalar(_pd)`, `relax_bdy_dry/scalar`, `curvature`, and 9 diffusion routines.
   - A unit test (`unit/`, job 7708869) showed that each such region costs one H2D descriptor copy and one
     `cuStreamSynchronize` per call.
   - Without the region the test made no copy and no sync, and gave identical results.
   - Before removing a scratch array, the code now waits (`!$acc wait(1)`) in case a deferred call still uses it.

Two increments were built:

| binary | build job | contents |
|---|---|---|
| inc1 = `bin_inc1` (2441a429) | 7708910 | items 1–4, RK-stage batch only |
| inc2 = `bin` = `bin_inc2` (4a4fd299) | 7708965 | inc1 plus the end-of-step batch, `advance_w`, `set_w_surface` |
| `zt2d/bin` (4d0350ed) | 7712200 | base plus only the `zero_tend2d` change, for attribution |

## Syncs per step

1 km 8 A100, traced, steps 6..25. Base is profile 7708773 and inc2 is profile 7709270. Tables are in `sync/`.

| | base ocean | inc2 ocean | base coast | inc2 coast |
|---|---:|---:|---:|---:|
| `cuStreamSynchronize`/step | 1164 | 677 | 1177 | 690 |
| GPU idle after syncs, rank 0 / rank 1 (ms/step) | 32.57 / 24.23 | 24.76 / 18.45 | 35.38 / 28.92 | 28.83 / 23.27 |
| dynamics syncs: scalar + boundary + other, rank 0 | 482 (6.91 ms) | 95 (1.46 ms) | 482 (6.67 ms) | 95 (1.47 ms) |
| synchronous H2D copies, rank 0 | 102 (1.23 ms) | 3 (0.07 ms) | 102 (1.21 ms) | 3 (0.07 ms) |

The remaining dynamics syncs are 28 in `set_physical_bc3d`, which sits outside the batches in
`first_rk_step_part2`, plus `calc_ww_cp`, `horizontal_pressure_gradient`, the diffusion routines and the
`w_damp` reduction.

## Timing

Mean s/step over the 20-minute window. Palindrome order. Repeats agree within 0.15% except where noted.

| grid / GPUs | job | case | base | inc1 | inc2 | inc2 vs base |
|---|---|---|---:|---:|---:|---:|
| 1 km / 8 A100 | 7709271 | ocean | 0.21865 | 0.20736 | 0.20760 | -11.05 ms, -5.05% |
| 1 km / 8 A100 | 7709271 | coast | 0.22570 | 0.21542 | 0.21504 | -10.65 ms, -4.72% |
| 1 km / 8 A100 | 7712288 | ocean | 0.21824 | zt2d 0.21166 | 0.20734 | -10.90 ms, -4.99% (zt2d alone -6.58 ms) |
| 1 km / 8 A100 | 7712288 | coast | 0.22572 | zt2d 0.21920 | 0.21486 | -10.86 ms, -4.81% (zt2d alone -6.52 ms) |
| 1 km / 4 A100 | 7712201 | ocean | 0.38717 | 0.37369 | 0.37329 | -13.88 ms, -3.58% |
| 1 km / 4 A100 | 7712201 | coast | 0.40029 | 0.38641 | 0.38637 | -13.92 ms, -3.48% |
| 5 km / 4 A100 | 7712202 | ocean | 0.07230 | 0.06794 | 0.06770 | -4.60 ms, -6.37% (inc2 repeat spread 1.05%) |
| 5 km / 4 A100 | 7712202 | coast | 0.07575 | 0.07088 | 0.07065 | -5.10 ms, -6.73% |

**What the gain is made of, 1 km 8 A100.**
- `zero_tend2d` accounts for about 6.5 ms. Writing `mu_tend` and `mu_save` from the host made those managed
  pages migrate.
- The sync reduction itself accounts for about 4.3 ms. This is close to the idle drop measured in the trace
  (5.8–7.8 ms/step traced).
- When T2 and T3 are combined, count the `zero_tend2d` gain once. T3 reported about 6.5 ms of its 8 ms from
  the same edit.
- Against the 1.90x target (ocean 0.2088 s, coast 0.2163 s), inc2 reaches 0.2076 s and 0.2150 s, about 1.91x
  vs 8 CPU nodes. With `zero_tend2d` counted under T3, T2's own share is about -4.3 ms.

inc1 and inc2 are within noise of each other at 1 km. The end-of-step batch adds less than 0.5 ms.

## Identity

| test | jobs | result |
|---|---|---|
| 5 km gate, 3 steps, history every step: ocean and coast vs base, ocean and coast repeats, for inc1 and inc2 | 7708963, 7709269 | all byte identical |
| 1 km 8 A100, KEEP=1 run with an extra frame at 20 min (`ab_hist.pbs`, HIST=20): base vs inc2 and inc2 repeat, ocean and coast | 7712292 | byte identical, 2 frames (`cmp_1km8_hist.txt`) |
| 5 km 7-day of inc2 | 7710033 | 43/43 byte identical to the COMB2 reference; 15120 steps, mean 0.08928 s/step |

The KEEP=1 output of the A/B run 7709271 holds only the t=0 frame (history_interval 60), so it does not test
identity. That is why job 7712292 was run.

## Open issues

- Configurations outside `t2_batch` are protected only by the guard. They are not tested.
- `first_rk_step_part2` (diffusion and physics tendencies, about 90 syncs/step at rk_step 1) is left unbatched.
  It depends more on the configuration and needs its own audit.
- The 5 km ocean inc2 repeats differ by 1.05%, above the 0.7% guideline. Both inc2 repeats are below every base
  run by more than 5%, so the sign of the gain is not in doubt.
