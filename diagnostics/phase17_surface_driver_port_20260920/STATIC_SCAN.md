# Phase 17 — static scan: what is still on the host in THIS configuration

Method and artifacts in `static_scan/`. `hostscan.py` + `hostscan2.py` parse each source file
into logical lines (continuations joined, comments dropped, `!$acc` kept), find every **tile-loop
nest head** — a `DO v = <bounds>` whose bounds mention a tile/memory/patch index and whose
preceding logical line is not itself such a `DO` — and mark it *device* if the nearest preceding
directive, skipping intervening `DO`s, is an `!$acc parallel/kernels/loop/serial`. `scan3.json`
is the raw output over the 27 files on the live call path.

**Independent check:** the scan finds 18 device / 63 host nests in `phys/module_surface_driver.F`.
`PLAN.md`, counted by hand and by a different rule, says 17 device / 62 host. Same answer.

**Two known limits.** (1) `#ifdef` blocks are not evaluated, so code inside `CORDEXDIAG`,
`WRF_CHEM` etc. is scanned as if compiled — every such nest below is marked dead by hand.
(2) A host `DO` whose *body* is an `!$acc` region (the boundary band loops) is reported as host
and is not host arithmetic; it is a launch driver. Both are called out where they matter.

## Configuration this is filtered against

`real_case_*/namelist.input`: `mp_physics=6`, `cu_physics=0`, `ra_lw/sw_physics=4`,
`bl_pbl_physics=1`, `sf_sfclay_physics=1`, `sf_surface_physics=4`, `sf_urban_physics=0`,
`sf_lake_physics=0`, `shcu=0`, `grid_fdda=0`, `icloud=1`, `sst_update=1`, `sst_skin=1`,
`diff_opt=2`, `km_opt=4`, `damp_opt=3`, `diff_6th_opt=0`, `moist_adv_opt=1`, `scalar_adv_opt=1`,
`gwd_opt=0`, specified (not periodic, not open) lateral boundaries; defaults `use_theta_m=1`,
`hypsometric_opt=2`, `h/v_sca_adv_order=5/3`, `aer_opt=0`, `aercu_opt=0`, `swint_opt=0`,
`sfs_opt=0`, `multi_perturb=0`.

## Raw totals

**2,260 tile-loop nests on the live call path: 761 on the device, 1,499 on the host.**

The 1,499 is not the porting backlog. Most of it is unreachable here. Dead blocks confirmed by
reading the guard:

| block | host nests | why it cannot run here |
| --- | ---: | --- |
| `advect_weno_*`, `advect_scalar_mono/_weno/_wenopd` | 180 | `moist_adv_opt=1`, `scalar_adv_opt=1`, orders 5/3 |
| `bdy_fields_pack`, `stuff_bdy*`, `couple_bdy`, `uncouple_bdy`, `spec_bdyfield`, perturb | 292 | boundary-file I/O, not the timestep |
| `vertical_diffusion_implicit` | 57 | needs `bl_pbl_physics==0 .AND. km_opt==5` (`module_first_rk_step_part2.F:1023-1028`) |
| `cal_helicity`, `nonlocal_flux`, `meso_length_scale`, `free_atmos_length`, `smag_km`, `isotropic_km`, `cal_dampkm` | 77 | `km_opt=4` selects `smag2d_km` |
| `rk_rayleigh_damp` | 11 | called only under `damp_opt .eq. 2` (`module_em.F:934`); `damp_opt=3` |
| `couple`, `decouple`, `calc_mu_staggered` | 26 | no call site in the step — only `couple_momentum` and the polar-filter coupler are called |
| `flow_dep_bdy*` | 20 | open boundaries; this is a specified-BC run |
| `phy_prep_part2` residual | 21 | cumulus/shallow-cumulus/FDDA tendency decoupling, all selectors 0 |
| `microphysics_driver` | 4 | SPRINKLER / TEMPO / NUWRF4ICE arms |
| `advance_ppt` | 9 | KF / BMJ / CAMZM / DUCU arms |
| `pbl_driver` MYNN + MAVS arms, `invert`, `diff*` | 9 | `bl_pbl_physics=1` |
| `surface_driver` MYJ/QNSE/MYNN/GFS/PX wrappers, RUC/PX/CLM/CTSM/SSiB, Noah LSM, urban | 42 | `PLAN.md`'s own table |
| `radiation_driver` Goddard/CAM/CMAQ/KFCUP/BMJ/eclipse/FARMS/`swint_opt`/`aer_opt`/`qnwfa` arms | ~28 | selectors 0 |
| `solve_em.F` | 8 | 7 inside `#ifdef CORDEXDIAG`, 1 under `h_sca_adv_order <= 4` |
| `first_rk_step_part2.F` | 2 | `cu_physics .gt. 0` |
| `module_ieva_em`, `held_suarez_damp`, `theta_and_thetam_lbc_only`, `trajectory` (45) + multi_perturb (18) | 63 | selectors 0 |

## What is actually LIVE and still on the host

Weighted by the measured section table (`../phase16_async_overlap_20260919/results/s2c_s2c_norad_uvm.sections.csv`,
stage-2c binary, radiation off, mean over 4 ranks; `host = wall - kernel_union`).

| rank | site | live host nests | measured host s/step | note |
| ---: | --- | ---: | ---: | --- |
| 1 | `surface_driver` | 21 | **0.04047** | 79.5% of the section, 13 launches/step. `PLAN.md`'s target |
| 2 | **untimed inside the physics block** | **0** | **0.01302** | in `first_rk_step_part2`, not part1 — see below |
| 3 | `cumulus_driver` with `cu_physics=0` | 0 | **0.00560** | see below |
| 4 | `radiation_driver` | ~13 | not in this pass | radiation is OFF here; see below |
| 5 | `NoahmpWRFmain` output map (`:783`) + input map (`:678`) | 2 | inside surf_driver | the 162-field output map; memory's candidate A3 |
| 6 | `pbl_driver` lines 1051,1060,1069,1075,1084,1110,1128 | 7 | 0.00055 | adjacent to the one nest phase 15 ported at `:1040` |
| 7 | `ysu` lines 386,449,476,481,488,494 (`.not. flag_bep`) | 6 | inside pbl_driver | |
| 8 | `NoahmpBuildColumnList` + `NoahmpGpuDriverMod:46` | 4 | inside surf_driver | rebuilt every step |
| 9 | `cal_deform_and_div` + `compute_diff_metrics` edge strips | 19 | 0.00230 + 0.00023 | only on ranks owning a domain edge |
| 10 | `calc_p_rho_phi` `use_theta_m==1` block | 5 | 0.00020 | |
| 11 | `sfclayrev` `present(ustm)`/`has_ckcd` | 6 | inside surf_driver | 1-D `its:ite` loops |
| 12 | `set_physical_bc3d/2d` non-`istag` arms | 18 | 0.00122 + 0.00082 | |
| 13 | `relax_bdytend_core`, `spec_bdytend`, `spec_bdyupdate`, `spec_bdy_final`, `zero_grad_bdy` | 20 | 0.00161 + 0.00066 | **band loops whose bodies are already `!$acc` — these are launch drivers, not host arithmetic** |
| 14 | `advance_ppt:2304` | 1 | 0.00000 | |
| 15 | `wsm6:131` chunk loop | 1 | inside micro_driver | host by design |

### Rank 2 — the largest untargeted block is not a loop

`physics_block_tim` wraps **both** `first_rk_step_part1` and `first_rk_step_part2`
(`solve_em.F:800-886` in the phase-15 instrumented build) and measures **0.10605 s/step**.
Part1's ten timers sum to 0.07668 s and part2's to 0.01634 s, leaving **0.01302 s/step, 8.0% of
the 0.16269 s ordinary step, inside no named timer.**

The scan finds **zero** tile-loop nest heads in `module_first_rk_step_part1.F`, and every gap
between its timers was read and is dead here (`ifire=0`, `cu_diag=0`, `opt_runsub/=5`, SCM off).
So none of the residual is in part1 and no OpenACC directive belongs there. The live untimed
candidates are all in part2 — `calculate_phy_tend`, `conv_t_tendf_to_moist` (`use_theta_m=1`),
`sfs_driver`, `damptop` — and sizing them needs sub-timers, which is the plan's step 2.

### Rank 3 — `cumulus_driver` costs 5.6 ms/step to do nothing

`cu_driver_tim` = **0.00560 s/step, 100% host, 0 kernels, 0 launches**, with `cu_physics=0`.
`module_cumulus_driver.F:799` is `IF (cu_physics .eq. 0) return`, but before it the routine
declares automatic arrays including two full 3-D fields, `pattern_spp_conv` and `field_conv`
(`ims:ime, kms:kme, jms:jme`), plus `tmppratec(ims:ime, jms:jme)` which is copied from `pratec`
at `:780` — all allocated and freed on **every timestep** for a routine that returns immediately.
Under `-gpu=mem:managed` those are managed allocations.

**3.4% of the ordinary step, and the fix is a caller-side guard at
`dyn_em/module_first_rk_step_part1.F:1562`, not a directive.** This is the same class of finding
as phase 17's lake-model change and is cheaper than candidate 01.

### Rank 4 — radiation is half the production step and is not in `PLAN.md`

Every section number above is from a **radiation-off** pass. Phase 17 runs `ra_lw/sw_physics=4`,
`radt=5`. The measured anchor (`../phase17_multires_20260920/RUNTIME_7DAY.md`, job 7545578) is
**1.2864 s of incremental cost per radiation call** against a **0.1563 s** ordinary step:

| arm | dt | steps per radiation call | radiation share of mean step |
| --- | ---: | ---: | ---: |
| 5 km | 40 s | 7.5 | **50.7%** |
| 2.5 km | 20 s | 15 | ~35% |
| 1 km | 8 s | 37.5 | ~18% |

`surface_driver` is 23.95% of the *ordinary* step, which at 5 km is **11.8% of production wall
clock**; candidate 01's four elementwise loops are a small fraction of that. `radiation_driver`
carries ~13 live host `DO j=jts,jte` nests (lines 1282, 1490, 1521, 2318, 2934, 2942, 2961, 2985,
3184, 3193, 3227, 3339 and the `tlwdn`/`tswdn` pair if those optionals are present), none of them
profiled since the A100 move. RRTMG_LWRAD (31 device / 1 host) and RRTMG_SWRAD (27 / 2) are well
covered; the driver around them is not.

This does not make `PLAN.md` wrong — it targets the right thing for the radiation-off step — but
the plan states no radiation share, so the reader cannot see that its target is ~12% rather than
~24% of what the 5 km arms will actually spend.

## Consequences for PLAN.md

1. **Step 2 (re-profile) must include a radiation-on pass**, and must add sub-timers inside
   `first_rk_step_part1`. Two of the three largest live host blocks are invisible in the current
   section table.
2. **Candidate 01 is correctly scoped and correctly small.** Nothing in this scan contradicts its
   four loops or its "not" list.
3. **Two cheaper candidates than 01 exist and are not in the plan**: the `cumulus_driver` guard
   (0.0056 s/step, one `IF`) and the seven `pbl_driver` nests at 1051-1128, which sit directly
   beside the nest phase 15 already ported and are the same directives-only shape.
4. **Candidate 02's premise is void.** Five of its seven loops (3524, 3547, 3739, 3749, 3772)
   are inside `IF ( FRACTIONAL_SEAICE == 1 )`; `fractional_seaice` defaults to 0
   (`Registry/Registry.EM_COMMON:2665`) and is not in any arm's namelist, so they do not execute
   at all rather than scanning the tile for a false branch. The other two, 3782 and 3799, are
   ordinary post-call diagnostics with no sea-ice content. See `PORT_TARGETS.md` A.3.
5. **`NoahmpWRFmain:783`, the 162-field output map, is the larger Noah-MP host object** and is in
   no candidate list.
