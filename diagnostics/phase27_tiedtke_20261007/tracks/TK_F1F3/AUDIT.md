# TK_F1F3 audit: host statements on device data, cu_physics=6 (Tiedtke) and cu_physics=1 (KF-Eta)

Line numbers refer to this track's tree (`tree/WRFV4.8.0`, = TK_port tree + `F1F3.patch`).
Question asked (phase 23 rule): inside the t2_batch regions, does any host statement read or write managed data
that a queue-1 kernel launched earlier in the batch may still be using? Phase 23 audited the cu_physics=0
configuration; this audit covers only what cu_physics=6 or 1 changes on the batched path, plus the F1 loop.

## 1. Batch structure (dyn_em/solve_em.F)

| file:line | statement | verdict |
|---|---|---|
| solve_em.F:621-636 | `t2_batch = ...` guard; phase 23 excluded GD/G3/GF/KF/MSKF/Tiedtke/NTiedtke ("cumulus schemes that set RQVFTEN"); at phase 23 (d87a3cd0) `set_tend` was a host loop (ported to the device in phase 24, C_combined `loops.patch`) | F3 edit: KFETASCHEME and TIEDTKESCHEME removed from the exclusion; GD/G3/GF/MSKF/NTiedtke stay excluded |
| solve_em.F:710 | RK-stage batch start (`ser_skip_exit_drain = .TRUE.`) | unchanged |
| solve_em.F:846-856 | rk_step 1: `!$acc wait(1)` + `ser_skip_exit_drain = .FALSE.` before the physics | the cumulus driver (Tiedtke, KF) runs unbatched, after a drain |
| solve_em.F:877 / 915 | `first_rk_step_part1` (cumulus driver, Tiedtke K1-K3 / KF kernels: synchronous `parallel loop`, no async) / `first_rk_step_part2` | outside the batch (see section 3) |
| solve_em.F:943 | batch resumes after part2 | unchanged |
| solve_em.F:3690-3693 | RK-stage batch end: one `!$acc wait(1)` | everything after the RK loop (advance_ppt, phy_prep_part2) runs after this drain |
| solve_em.F:4424 / 4997 | end-of-step batch (calc_p_rho_phi .. set_w_surface) start / end | no cumulus statement in 4424-4997 (grep for cu_physics, *CUTEN, *FTEN, NCA, RAINCV, PRATEC, CUTOP/CUBOT, HTOP/HBOT: 0 hits) |

## 2. Statements inside the batches that depend on cu_physics or touch cumulus arrays

Search: `grep -n -i cu_physics` over dyn_em/, share/, frame/ (all hits listed in section 4) and, inside solve_em.F
710-3693 and 4424-4997, every reference to a cumulus array (`*CUTEN`, `RTHFTEN`, `RQVFTEN`, `NCA`, `RAINCV`, `PRATEC`,
`cu_act_flag`, `W0AVG`, `CUTOP/CUBOT`, `HTOP/HBOT`, `KPBL`). Batched callees (solve_em.F 710-3693): advance_mu_t advance_uv
advance_w bound_qna bound_tke calc_coef_w calc_mu_uv_1 calc_p_rho calc_p_rho_phi couple/uncouple_scalars_for_filter
diagnose_w flow_dep_bdy* pole_point_bc pxft q_diabatic_add/subtr relax_bdy_dry/scalar rk_addtend_dry rk_phys_bc_dry_1/2
rk_scalar_tend rk_step_prep rk_tendency rk_update_scalar(_pd) set_physical_bc2d/3d small_step_finish/prep spec_bdy*
sumflux zero_grad_bdy (+ first_rk_step_part1/2, unbatched).

| file:line | statement | cu=6 | cu=1 | verdict |
|---|---|---|---|---|
| solve_em.F:953-957 | `rk_tendency(..., grid%rthften, ...)` argument | passed | passed | argument only; used solely at module_em.F:640 |
| module_em.F:633-645 | `IF (cu_physics == GD/GF/G3/NTIEDTKE) CALL set_tend(RTHFTEN, t_tend, msfty)` | not taken | not taken | no effect for 6/1 |
| solve_em.F:2340-2350 | `rk_scalar_tend(im, im, ..., grid%rqvften, ...)` (moist species loop) | passed | passed | see next row |
| module_em.F:1361-1371 | `IF ((cu_physics == ... KFETA ... TIEDTKE ...) .and. moist_step .and. im == P_QV) CALL set_tend(RQVFTEN, advect_tend, msfty)` | taken, once per RK stage | taken, once per RK stage | the only cumulus-specific statement in the batches |
| module_big_step_utilities_em.F:6196-6238 | `set_tend`: `!$acc parallel loop collapse(3) async(1)` writing `field = field_adv_tend*msf`, then unconditional `!$acc wait(1)` | device | device | **clean**: device kernel on queue 1 (same queue as the advection kernels that produce `advect_tend`); no host statement; its exit wait drains inside the batch (1 sync per RK stage, harmless). Next reader of RQVFTEN: phy_prep_part2 (after the stage-end wait, now a device loop: F1) and the cumulus driver (part1, unbatched) |
| solve_em.F:2615 / 2708 / 2870 / 3012 | rk_scalar_tend for TKE / chem / tracer / scalar (also pass grid%rqvften) | not reached or moist_step=.false. | same | t2_batch requires num_3d_c, num_tracer, num_3d_s < PARAM_FIRST_SCALAR and km_opt /= 2,5; set_tend there needs moist_step and im == P_QV: never taken |
| inc/HALO_*.inc, PERIOD_*.inc | halo/period lists containing cumulus fields: only HALO_EM_PHYS_CU, HALO_CUP_G3_IN, PERIOD_BDY_EM_PHY_BC | - | - | none of the three is included in the batched regions (HALO_EM_PHYS_CU and PERIOD_BDY_EM_PHY_BC: first_rk_step_part2.F:753, 650; HALO_CUP_G3_IN: module_cumulus_driver.F, G3 only); the RSL exchange waits on queue 1 before MPI anyway |

Verdict: for cu_physics=6 and cu_physics=1 the batched call tree is the phase-23-audited cu_physics=0 tree plus one
device kernel (`set_tend` of RQVFTEN). **Clean; t2_batch enabled for TIEDTKESCHEME and KFETASCHEME (F3).**

## 3. Cumulus code outside the batches (checked because the task named it; all run after a drain or unbatched)

| file:line | statement | where | device/host | verdict |
|---|---|---|---|---|
| module_first_rk_step_part2.F:392 -> module_em.F:2354-2410 | `calculate_phy_tend` cumulus block: R*CUTEN = (c1*mut+c2)*R*CUTEN | part2 (unbatched) | device, `async(1)` | clean |
| module_first_rk_step_part2.F:745-754 | `HALO_EM_PHYS_CU` for SAS/Tiedtke/NTiedtke/MSKF/... (not KF-Eta) | part2 (unbatched) | RSL exchange waits on queue 1 before MPI | clean |
| module_first_rk_step_part2.F:650, 664 | `PERIOD_BDY_EM_PHY_BC` (periodic only), `phy_bc` (`IF cu_physics > 0`, module_diffusion_em.F:6684-6698: `set_physical_bc3d` on RUCUTEN/RVCUTEN) | part2 (unbatched) | set_physical_bc3d (ported dynamics BC routine) | out of the batch; unchanged |
| module_first_rk_step_part2.F:801 -> module_physics_addtendc.F:28-203 | `update_phy_ten` -> `add_a2a`/`add_a2c_u`/`add_a2c_v` for R*CUTEN (module_physics_addtendc.F:2450-2655) | part2 (unbatched) | device, synchronous `parallel loop` | clean |
| module_cumulus_driver.F:867-886 | host loop `RTHFTEN=(RTHFTEN+RTHRATEN+RTHBLTEN)*pi; RQVFTEN=RQVFTEN+RQVBLTEN` | part1 (unbatched) | host | G3/NTiedtke only: not taken for 6/1 (file owned by TK_F2) |
| solve_em.F:3800 -> module_physics_addtendc.F:2224-2448 | `advance_ppt`: RAINC/RAINSH/CUPPT += PRATEC*dt (all cu>0); KF-Eta/MSKF: HTOP/HBOT, NCA countdown, zeroes R*CUTEN columns when NCA expires | after the RK-stage drain | **host** | correct (after `wait(1)`); 2-D fields except the KF NCA columns; not a fault site in TK_prof (1 km cu=6 CPU fault list, `../TK_prof/analysis/prof_1km_cu6.txt`); left as is (candidate follow-up) |
| solve_em.F:3820 -> module_big_step_utilities_em.F:5462-5531 | phy_prep_part2 cumulus block R*CUTEN /(c1*MUT+c2) | after the RK-stage drain | device `async(1)` + `wait(1)` (phase 24) | clean |
| module_big_step_utilities_em.F:5659-5677 | **RQVFTEN = RQVFTEN/(c1*MUT+c2)** (GD/GF/G3/KF/MSKF/Tiedtke/NTiedtke) | after the RK-stage drain | **host -> device (F1)**: `!$acc parallel loop collapse(3) async(1)` + `!$acc wait(1)`, same form as 5462-5531 | was the top CPU fault site (TK_prof: 99 faults/step at 1 km); now a kernel (`-Minfo`: line 5489 of the .f90, implicit copy(rqvften) [if not already present] = managed, no data clause), `logs/minfo/phy_prep_part2_F1.txt` |
| module_big_step_utilities_em.F:5679-5706 | RTHFTEN decoupling + use_theta_m rthften/th_phy loop | after the drain | host | GD/GF/G3/NTiedtke only: not taken for 6/1; out of scope. Reads rqvften on the host after the F1 `wait(1)`, so still correct for NTiedtke |
| module_big_step_utilities_em.F:5608-5654 | PBL block: its `!$acc wait(1)` sits inside `IF (P_QI ...)` | after the drain | device | pre-existing quirk (no wait if no QI species); harmless here: the F1 kernel is queued behind it on queue 1 and ends with its own wait |

## 4. Every `cu_physics` reference in dyn_em/, share/, frame/ (excluding initialisation in start_em/module_initialize)

| file:line | routine | batched? |
|---|---|---|
| solve_em.F:426, 431 | CAMZM before the RK loop | no |
| solve_em.F:632-635 | t2_batch guard | - |
| module_em.F:633 | rk_tendency RTHFTEN (GD/GF/G3/NTiedtke) | yes, not taken for 6/1 |
| module_em.F:1361 | rk_scalar_tend RQVFTEN set_tend | yes, device (section 2) |
| module_em.F:2354, 2416 | calculate_phy_tend | no (part2) |
| module_big_step_utilities_em.F:5462, 5534, 5659, 5679 | phy_prep_part2 | no (after the drain) |
| module_diffusion_em.F:6684, 6700 | phy_bc | no (part2) |
| module_first_rk_step_part2.F:742-752, 780 | halos, DFI radar | no (part2) |
| module_convtrans_prep.F:111-116 | comments | - |
| share/mediation_nest_move.F, dfi.F, module_check_a_mundo.F | setup / nesting / DFI | no |
