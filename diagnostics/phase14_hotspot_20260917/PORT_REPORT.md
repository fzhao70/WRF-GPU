**Phase 14 OpenACC port report — 2026-09-17**

Branch: `phase14_port_host_only_bc`. Read the profiling [RESULTS.md](RESULTS.md), the existing `zero_grad_bdy` implementation, and `phys/module_ysu_gpu_workspace.F` before editing.

- Added 51 synchronous OpenACC kernel sites across four source files: all requested hotspot loop work, plus six `advance_ppt` nests for whole-file coverage. All 30 `calculate_phy_tend` nests and all six `add_*` helpers are covered; those helpers cover all seven `phy_*_ten` dispatchers.
- Used option (a): `data create(rfield)` in `relax_bdy_dry` and `data create(rscalar)` in `relax_bdy_scalar`. This checkout uses the name `rscalar` for the scalar routine's automatic scratch. Each mapping spans its producer and consumers without copy clauses.
- Every non-directive source byte is unchanged. No `async`, reductions, arithmetic edits, branches, commits, configure, or build commands were introduced or run.
- No requested computational loop nest was omitted for a dependence. Boundary strip dispatch stays on the host; four conditional vertical loops in `advance_ppt` execute sequentially on the device. Repeated tendency additions retain their original order.
- Static coverage, private-list, collapse, source-preservation, scratch-lifetime, and boundary index checks passed. NVHPC compilation, GPU numerical agreement, transfer behavior, and performance remain unverified pending the separate PBS job.

**1. Directive inventory**

Line numbers refer to the edited `.F` files and point to the added directive. The directive column plus the collapse and private columns gives the complete directive. For parallel rows, append `collapse(N) private(list)`. All 51 parallel directives have `gang vector`; none has `async`. There are 59 added directive lines in total: 51 parallel, four `loop seq`, and two `data create`/`end data` pairs. One parallel site and one sequential loop are inside the existing `WRFPLUS == 1` guard.

Collapsed induction variables are private by OpenACC loop semantics. Boundary routines follow `zero_grad_bdy` by listing their assigned scalar temporaries explicitly; the other parallel directives also list their induction variables explicitly. No declarations were moved.

| ID | File | Routine / nest | Line | Directive added | Collapse | Explicit private list |
| --- | --- | --- | ---: | --- | --- | --- |
| R1 | `share/module_bc.F` | `relax_bdytend_core` — Y-start | [1357](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:1357) | `!$acc parallel loop gang vector` | 2 (k,i) | `im1,ip1,fls0,fls1,fls2,fls3,fls4` |
| R2 | `share/module_bc.F` | `relax_bdytend_core` — Y-end | [1395](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:1395) | `!$acc parallel loop gang vector` | 2 (k,i) | `im1,ip1,fls0,fls1,fls2,fls3,fls4` |
| R3 | `share/module_bc.F` | `relax_bdytend_core` — X-start | [1429](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:1429) | `!$acc parallel loop gang vector` | 2 (k,j) | `fls0,fls1,fls2,fls3,fls4` |
| R4 | `share/module_bc.F` | `relax_bdytend_core` — X-end | [1460](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:1460) | `!$acc parallel loop gang vector` | 2 (k,j) | `fls0,fls1,fls2,fls3,fls4` |
| F1 | `share/module_bc.F` | `flow_dep_bdy` — Y-start | [2474](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:2474) | `!$acc parallel loop gang vector` | 2 (k,i) | `i_inner` |
| F2 | `share/module_bc.F` | `flow_dep_bdy` — Y-end | [2495](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:2495) | `!$acc parallel loop gang vector` | 2 (k,i) | `i_inner` |
| F3 | `share/module_bc.F` | `flow_dep_bdy` — X-start | [2516](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:2516) | `!$acc parallel loop gang vector` | 2 (k,j) | `j_inner` |
| F4 | `share/module_bc.F` | `flow_dep_bdy` — X-end | [2535](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:2535) | `!$acc parallel loop gang vector` | 2 (k,j) | `j_inner` |
| D1 | `dyn_em/module_bc_em.F` | `relax_bdy_dry` | [283](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_bc_em.F:283) | `!$acc data create(rfield)` | — | — |
| D2 | `dyn_em/module_bc_em.F` | `relax_bdy_dry` | [356](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_bc_em.F:356) | `!$acc end data` | — | — |
| D3 | `dyn_em/module_bc_em.F` | `relax_bdy_scalar` | [404](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_bc_em.F:404) | `!$acc data create(rscalar)` | — | — |
| D4 | `dyn_em/module_bc_em.F` | `relax_bdy_scalar` | [422](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_bc_em.F:422) | `!$acc end data` | — | — |
| M1 | `dyn_em/module_bc_em.F` | `mass_weight` | [1756](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_bc_em.F:1756) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C01 | `dyn_em/module_em.F` | `calculate_phy_tend` — radiation | [2288](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2288) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C02 | `dyn_em/module_em.F` | `calculate_phy_tend` — cumulus U/V/theta/vapour | [2303](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2303) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C03 | `dyn_em/module_em.F` | `calculate_phy_tend` — cumulus cloud water | [2316](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2316) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C04 | `dyn_em/module_em.F` | `calculate_phy_tend` — cumulus rain | [2327](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2327) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C05 | `dyn_em/module_em.F` | `calculate_phy_tend` — cumulus ice | [2338](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2338) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C06 | `dyn_em/module_em.F` | `calculate_phy_tend` — cumulus snow | [2349](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2349) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C07 | `dyn_em/module_em.F` | `calculate_phy_tend` — shallow U/V/theta/vapour | [2365](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2365) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C08 | `dyn_em/module_em.F` | `calculate_phy_tend` — shallow cloud water | [2378](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2378) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C09 | `dyn_em/module_em.F` | `calculate_phy_tend` — shallow rain | [2389](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2389) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C10 | `dyn_em/module_em.F` | `calculate_phy_tend` — shallow ice | [2400](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2400) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C11 | `dyn_em/module_em.F` | `calculate_phy_tend` — shallow snow | [2411](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2411) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C12 | `dyn_em/module_em.F` | `calculate_phy_tend` — shallow graupel | [2422](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2422) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C13 | `dyn_em/module_em.F` | `calculate_phy_tend` — PBL U/V/theta | [2438](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2438) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C14 | `dyn_em/module_em.F` | `calculate_phy_tend` — PBL vapour | [2450](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2450) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C15 | `dyn_em/module_em.F` | `calculate_phy_tend` — PBL cloud water | [2461](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2461) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C16 | `dyn_em/module_em.F` | `calculate_phy_tend` — PBL ice | [2472](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2472) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C17 | `dyn_em/module_em.F` | `calculate_phy_tend` — FDDA U | [2490](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2490) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C18 | `dyn_em/module_em.F` | `calculate_phy_tend` — FDDA V | [2506](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2506) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C19 | `dyn_em/module_em.F` | `calculate_phy_tend` — FDDA theta | [2514](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2514) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C20 | `dyn_em/module_em.F` | `calculate_phy_tend` — FDDA vapour | [2529](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2529) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C21 | `dyn_em/module_em.F` | `calculate_phy_tend` — all scalar species | [2543](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2543) | `!$acc parallel loop gang vector` | 4 (im,j,k,i) | `i,j,k,im` |
| C22 | `dyn_em/module_em.F` | `calculate_phy_tend` — all tracer species | [2554](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2554) | `!$acc parallel loop gang vector` | 4 (im,j,k,i) | `i,j,k,im` |
| C23 | `dyn_em/module_em.F` | `calculate_phy_tend` — IAU U/V/theta/vapour | [2571](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2571) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C24 | `dyn_em/module_em.F` | `calculate_phy_tend` — IAU geopotential | [2583](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2583) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C25 | `dyn_em/module_em.F` | `calculate_phy_tend` — IAU column mass | [2592](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2592) | `!$acc parallel loop gang vector` | 2 (j,i) | `i,j` |
| C26 | `dyn_em/module_em.F` | `calculate_phy_tend` — IAU cloud water | [2600](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2600) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C27 | `dyn_em/module_em.F` | `calculate_phy_tend` — IAU rain | [2611](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2611) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C28 | `dyn_em/module_em.F` | `calculate_phy_tend` — IAU ice | [2622](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2622) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C29 | `dyn_em/module_em.F` | `calculate_phy_tend` — IAU snow | [2633](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2633) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| C30 | `dyn_em/module_em.F` | `calculate_phy_tend` — IAU graupel | [2644](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_em.F:2644) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| A1 | `phys/module_physics_addtendc.F` | `advance_ppt` — precipitation totals | [2304](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2304) | `!$acc parallel loop gang vector` | 2 (j,i) | `i,j` |
| A2 | `phys/module_physics_addtendc.F` | `advance_ppt` — KFSCHEME | [2317](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2317) | `!$acc parallel loop gang vector` | 2 (j,i) | `i,j,k` |
| S1 | `phys/module_physics_addtendc.F` | `advance_ppt` | [2328](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2328) | `!$acc loop seq` | — | `k` in enclosing parallel region |
| A3 | `phys/module_physics_addtendc.F` | `advance_ppt` — BMJSCHEME / CAMZMSCHEME | [2348](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2348) | `!$acc parallel loop gang vector` | 2 (j,i) | `i,j,NCUTOP,NCUBOT` |
| A4 | `phys/module_physics_addtendc.F` | `advance_ppt` — KFETASCHEME / MSKFSCHEME / KFCUPSCHEME | [2367](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2367) | `!$acc parallel loop gang vector` | 2 (j,i) | `i,j,k,NCUTOP,NCUBOT` |
| S2 | `phys/module_physics_addtendc.F` | `advance_ppt` | [2388](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2388) | `!$acc loop seq` | — | `k` in enclosing parallel region |
| A5 | `phys/module_physics_addtendc.F` | `advance_ppt` — KFCUPSCHEME cloud reset | [2408](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2408) | `!$acc parallel loop gang vector` | 2 (j,i) | `i,j,k` |
| S3 | `phys/module_physics_addtendc.F` | `advance_ppt` | [2413](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2413) | `!$acc loop seq` | — | `k` in enclosing parallel region |
| A6 | `phys/module_physics_addtendc.F` | `advance_ppt` — WRFPLUS DUCUSCHEME | [2428](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2428) | `!$acc parallel loop gang vector` | 2 (j,i) | `i,j,k` |
| S4 | `phys/module_physics_addtendc.F` | `advance_ppt` | [2439](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2439) | `!$acc loop seq` | — | `k` in enclosing parallel region |
| H1 | `phys/module_physics_addtendc.F` | `add_a2a` | [2498](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2498) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| H2 | `phys/module_physics_addtendc.F` | `add_a2a_ph` | [2546](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2546) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| H3 | `phys/module_physics_addtendc.F` | `add_a2c_u` | [2600](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2600) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| H4 | `phys/module_physics_addtendc.F` | `add_a2c_v` | [2655](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2655) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| H5 | `phys/module_physics_addtendc.F` | `add_c2c_u` | [2711](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2711) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |
| H6 | `phys/module_physics_addtendc.F` | `add_c2c_v` | [2764](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2764) | `!$acc parallel loop gang vector` | 3 (j,k,i) | `i,j,k` |

Dispatcher coverage is intentional: no device routine annotations or enclosing kernels were added around calls to helpers that now launch their own kernels. All seven `phy_*_ten` routines have zero loops and zero array assignments in this checkout. All 235 active-source helper call sites, including preprocessor-guarded alternatives, reach one of the six ported helpers. No call site was edited.

| File | Dispatcher | Routine line | Device work reached |
| --- | --- | ---: | --- |
| `share/module_bc.F` | `relax_bdytend` | [1180](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:1180) | `relax_bdytend_core` (R1–R4) |
| `share/module_bc.F` | `relax_bdytend_tile` | [1231](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F:1231) | `relax_bdytend_core` (R1–R4) |
| `dyn_em/module_bc_em.F` | `relax_bdy_dry` | [170](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_bc_em.F:170) | `mass_weight` (M1) and both relaxation wrappers (R1–R4); D1–D2 cover scratch |
| `dyn_em/module_bc_em.F` | `relax_bdy_scalar` | [359](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_bc_em.F:359) | `mass_weight` (M1) and `relax_bdytend` (R1–R4); D3–D4 cover scratch |
| `phys/module_physics_addtendc.F` | `update_phy_ten` | [28](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:28) | all seven `phy_*_ten` routines below |
| `phys/module_physics_addtendc.F` | `phy_ra_ten` | [206](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:206) | `add_a2a` |
| `phys/module_physics_addtendc.F` | `phy_bl_ten` | [237](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:237) | `add_a2a`, `add_a2c_u`, `add_a2c_v` |
| `phys/module_physics_addtendc.F` | `phy_cu_ten` | [1073](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:1073) | `add_a2a`, `add_a2c_u`, `add_a2c_v` |
| `phys/module_physics_addtendc.F` | `phy_shcu_ten` | [1680](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:1680) | `add_a2a`, `add_a2c_u`, `add_a2c_v` |
| `phys/module_physics_addtendc.F` | `phy_fg_ten` | [1910](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:1910) | `add_a2a`, `add_a2a_ph`, `add_c2c_u`, `add_c2c_v` |
| `phys/module_physics_addtendc.F` | `phy_iau_ten` | [2023](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2023) | `add_a2a`, `add_a2a_ph`, `add_c2c_u`, `add_c2c_v` |
| `phys/module_physics_addtendc.F` | `phy_fr_ten` | [2146](/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/phys/module_physics_addtendc.F:2146) | `add_a2a` |

**2. Read/write overlap analysis, one row per ported nest**

These checks use the existing valid WRF bounds and distinct input/output actual arguments. Live boundary call sites pass different state and tendency arrays; `flow_dep_bdy` receives moisture, TKE, tracer, or scalar storage separately from its velocity inputs. The physics helpers receive writable accumulated tendencies and separate read-only physics tendencies. The argument lists and sequence association of species slices are unchanged.

For a parallel nest, each distinct tuple of collapsed indices must have disjoint writes, and must not read another tuple's writes. Shared reads of unchanged inputs are safe. Every row below was checked against that rule. Existing expressions, their association, guards, and statement order are preserved.

| ID | Read/write overlap assessment |
| --- | --- |
| R1 | Fixed outer `j`; unique `field_tend(i,k,j)` writes for each `(k,i)`. The only tendency read is that same cell. The five-point reads are from separate, unchanged `field` and Y-start boundary arrays (`im1`, `ip1`, `j-1`, `j+1`); they can be shared safely. |
| R2 | Fixed outer `j`; unique `field_tend(i,k,j)` writes for each `(k,i)`, with only a same-cell tendency read. Reversed Y-end boundary distances and `j+1`/`j-1` read separate, unchanged inputs; no neighbor tendency is read. |
| R3 | Fixed outer `i`; unique `field_tend(i,k,j)` writes for each `(k,j)`. The same-cell tendency update reads the separate input stencil at `(i,k,j)`, `(i,k,j±1)`, `(i±1,k,j)` and unchanged X-start boundary arrays. |
| R4 | Fixed outer `i`; unique `field_tend(i,k,j)` writes for each `(k,j)`. X-end reverses the two normal-direction stencil reads, but all neighbor reads still come from unchanged `field`, never another tendency output. |
| F1 | Y-start writes `field(i,k,j)` with `j <= jbs+spec_zone-1`, and reads `field(i_inner,k,jbs+spec_zone)` only on outflow. Source and destination are disjoint in `j`, including with `periodic_x`; `(k,i)` destinations are unique. `v(i,k,j)` is read-only. |
| F2 | Y-end writes with `j >= jbe-spec_zone+1`, and reads `field(i_inner,k,jbe-spec_zone)` only on outflow: disjoint in `j`. `(k,i)` destinations are unique; `v(i,k,j+1)` is read-only. |
| F3 | X-start writes with `i <= ibs+spec_zone-1`, and reads `field(ibs+spec_zone,k,j_inner)` only on outflow: disjoint in `i`. `(k,j)` destinations are unique; `u(i,k,j)` is read-only. |
| F4 | X-end writes with `i >= ibe-spec_zone+1`, and reads `field(ibe-spec_zone,k,j_inner)` only on outflow: disjoint in `i`. `(k,j)` destinations are unique; `u(i+1,k,j)` is read-only. |
| M1 | Each `(j,k,i)` writes exactly one `rfield(i,k,j)`. `field(i,k,j)`, `mut(i,j)`, `c1(k)`, and `c2(k)` are separate read-only inputs; there is no read of scratch, reduction, or cross-iteration output. |
| C01 | radiation: unique same-cell read/modify/write of `RTHRATEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C02 | cumulus U/V/theta/vapour: unique same-cell read/modify/write of `RUCUTEN`, `RVCUTEN`, `RTHCUTEN`, `RQVCUTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C03 | cumulus cloud water: unique same-cell read/modify/write of `RQCCUTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C04 | cumulus rain: unique same-cell read/modify/write of `RQRCUTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C05 | cumulus ice: unique same-cell read/modify/write of `RQICUTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C06 | cumulus snow: unique same-cell read/modify/write of `RQSCUTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C07 | shallow U/V/theta/vapour: unique same-cell read/modify/write of `RUSHTEN`, `RVSHTEN`, `RTHSHTEN`, `RQVSHTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C08 | shallow cloud water: unique same-cell read/modify/write of `RQCSHTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C09 | shallow rain: unique same-cell read/modify/write of `RQRSHTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C10 | shallow ice: unique same-cell read/modify/write of `RQISHTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C11 | shallow snow: unique same-cell read/modify/write of `RQSSHTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C12 | shallow graupel: unique same-cell read/modify/write of `RQGSHTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C13 | PBL U/V/theta: unique same-cell read/modify/write of `RUBLTEN`, `RVBLTEN`, `RTHBLTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C14 | PBL vapour: unique same-cell read/modify/write of `RQVBLTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C15 | PBL cloud water: unique same-cell read/modify/write of `RQCBLTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C16 | PBL ice: unique same-cell read/modify/write of `RQIBLTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C17 | FDDA U: unique same-cell read/modify/write of `RUNDGDTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `muu(i,j)` are shared. No neighboring output is read. |
| C18 | FDDA V: unique same-cell read/modify/write of `RVNDGDTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `muv(i,j)` are shared. No neighboring output is read. |
| C19 | FDDA theta: unique same-cell read/modify/write of `RTHNDGDTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C20 | FDDA vapour: unique same-cell read/modify/write of `RQVNDGDTEN` at `(i,k,j)` per `(j,k,i)`; only unchanged `c1(k)`, `c2(k)`, and `mut(i,j)` are shared. No neighboring output is read. |
| C21 | Unique same-cell read/modify/write of `scalar_tend` at `(i,k,j,im)` per `(im,j,k,i)`; species have disjoint storage. Shared mass/coefficient inputs are read-only; collapsing `im` introduces no accumulation or dependence. |
| C22 | Unique same-cell read/modify/write of `tracer_tend` at `(i,k,j,im)` per `(im,j,k,i)`; species have disjoint storage. Shared mass/coefficient inputs are read-only; collapsing `im` introduces no accumulation or dependence. |
| C23 | Unique writes of `RUIAUTEN`, `RVIAUTEN`, `RTHIAUTEN`, `RQVIAUTEN` at `(i,k,j)`; reads only same-index `U_IAU`, `V_IAU`, `T_IAU`, `QV_IAU` and unchanged mass/coefficient/weight inputs. The host computes `wgt_iau` before the region. |
| C24 | Unique `RPHIAUTEN(i,k,j)` write from same-index `PH_IAU` and invariant `wgt_iau`; the original `ktf+1` endpoint is included, with no vertical neighbor access. |
| C25 | Unique `RMUIAUTEN(i,j)` write from same-index `MU_IAU` and invariant `wgt_iau`; collapse is only `(j,i)`, so the two-dimensional output is never duplicated across `k`. |
| C26 | IAU cloud water: unique `RQCIAUTEN` write at `(i,k,j)`; only same-index `QC_IAU` and unchanged mass/coefficient/weight inputs are read. No output or neighboring cell is read. |
| C27 | IAU rain: unique `RQRIAUTEN` write at `(i,k,j)`; only same-index `QR_IAU` and unchanged mass/coefficient/weight inputs are read. No output or neighboring cell is read. |
| C28 | IAU ice: unique `RQIIAUTEN` write at `(i,k,j)`; only same-index `QI_IAU` and unchanged mass/coefficient/weight inputs are read. No output or neighboring cell is read. |
| C29 | IAU snow: unique `RQSIAUTEN` write at `(i,k,j)`; only same-index `QS_IAU` and unchanged mass/coefficient/weight inputs are read. No output or neighboring cell is read. |
| C30 | IAU graupel: unique `RQGIAUTEN` write at `(i,k,j)`; only same-index `QG_IAU` and unchanged mass/coefficient/weight inputs are read. No output or neighboring cell is read. |
| A1 | Each `(j,i)` updates only its own `RAINC`, `RAINSH`, and `CUPPT` cells using read-only precipitation rates. These are same-cell temporal accumulations, with no sum across loop iterations. |
| A2 | Each `(j,i)` reads and decrements its own `NCA` once, and conditionally zeros its own column of `RTHCUTEN`, `RQVCUTEN`, `RQCCUTEN`, `RQRCUTEN`, `RQICUTEN`, and `RQSCUTEN`. S1 keeps the `k` loop sequential in that thread; no other column is read or written. |
| A3 | Each `(j,i)` reads its own `CUTOP`/`CUBOT` and conditionally updates only its own `HTOP`/`HBOT`. `NCUTOP` and `NCUBOT` are explicitly private; no cross-column min/max or reduction occurs. |
| A4 | Each `(j,i)` owns its `HTOP`, `HBOT`, `NCA`, and six cumulus tendency columns. `NCUTOP`/`NCUBOT` are private, S2 keeps vertical resets sequential, and the column's original reset-before-NCA-decrement order is unchanged. |
| A5 | Each `(j,i)` reads its own `NCA` and zeros only its own `CLDFRA_CUP` column through S3. This kernel follows the completed A4 kernel, so its guard sees the same already-decremented `NCA` as the original source. |
| A6 | Under `WRFPLUS == 1`, each `(j,i)` owns its `NCA` and the `RTHCUTEN`/`RQVCUTEN` column. S4 preserves the sequential vertical reset, followed by the same-cell NCA decrement. |
| H1 | Unique `lvar(i,k,j)` read/modify/write per `(j,k,i)`; `rvar(i,k,j)` is a separate read-only array. Successive calls adding to the same scalar species remain synchronous and in source order. Existing zero-trip bounds, including the column-mass call's original bounds, are retained. |
| H2 | Unique `lvar(i,k,j)` read/modify/write per `(j,k,i)`, with separate same-index `rvar`. The original `kts:kte` extent, including the full-level endpoint, is unchanged. |
| H3 | Unique `lvar(i,k,j)` read/modify/write per `(j,k,i)`. Adjacent threads share reads of `rvar(i,k,j)` and `rvar(i-1,k,j)`, but neither writes `rvar`; no output stencil or cross-thread dependency exists. |
| H4 | Unique `lvar(i,k,j)` read/modify/write per `(j,k,i)`. The stencil reads `rvar(i,k,j)` and `rvar(i,k,j-1)` from a separate read-only array. The original `kts:kte` bound is retained even though this routine also computes `ktf`. |
| H5 | Unique `lvar(i,k,j)` read/modify/write per `(j,k,i)`; separate same-index `rvar` is read-only. Staggered bounds and `kts:ktf` are unchanged. |
| H6 | Unique `lvar(i,k,j)` read/modify/write per `(j,k,i)`; separate same-index `rvar` is read-only. The original staggered bounds and `kts:kte` are unchanged. |
| S1 | Inside A2, `k_start:k_end` visits separate vertical tendency cells in one owned column; it runs sequentially on the device and finishes before that column's `NCA` decrement. |
| S2 | Inside A4, the same six tendency arrays are reset at distinct `k` values in the owned column; sequential device execution preserves all surrounding column work. |
| S3 | Inside A5, each `k` writes one `CLDFRA_CUP` value in the owned column; the loop is sequential on the device. |
| S4 | Inside A6, each `k` writes one `RTHCUTEN` and one `RQVCUTEN` value in the owned column; the loop is sequential on the device. |

In both boundary routines, the four outer strip loops retain their original source order on the host. `b_dist`, `b_limit`, and the fixed outer `i` or `j` are computed outside each kernel and are invariant for its collapsed levels. Read-only host scalars enter with the usual firstprivate semantics. Thus they must not be made uninitialized private temporaries. Each synchronous kernel finishes before the next strip or helper call; any ordering between blocks or repeated updates to a tendency is preserved.

**3. Automatic scratch: option (a)**

`relax_bdy_dry` retains its original automatic `rfield(its-1:ite+1,kts:kte,jts-1:jte+1)`. D1 starts a single `!$acc data create(rfield)` immediately before the `ph` mass weighting. D2 ends it after the optional nested `w` relaxation. The same mapping covers the `ph`, `t`, and optional `w` producer/consumer pairs; the intervening `mu` call does not access scratch. Nothing in this region reads or writes `rfield` on the host.

This checkout's `relax_bdy_scalar` actually declares automatic `rscalar(ims:ime,kms:kme,jms:jme)` and calls `relax_bdytend`, not the tile wrapper described in the task. D3–D4 apply `!$acc data create(rscalar)` around its `mass_weight` and `relax_bdytend` calls. The latter still reaches the same ported core. Its existing name, shape, and calls are unchanged.

`create` supplies device storage without initial host-to-device copying or final device-to-host copying. The mapping persists through all intervening procedure calls, so each nested kernel can reuse the already-present allocation even when the dummy argument is named `rfield` or `field`. There is no added data clause on grid-backed dummy arrays, and no host access to either scratch array between kernels. Runtime confirmation that NVHPC reuses these mappings is still pending; no transfer measurements were available here.

Initialization is limited to the needed footprint, as before: `mass_weight` fills the tile plus one horizontal cell, clipped to the mass-point domain. Relaxation reads only that five-point horizontal stencil. For `ph`/`w`, both producer and consumer cover `kts:kte`; for `t`/scalar, the producer ends at `kte-1` and the core ends at `kde-1`, preserving the existing full-column calling requirement. There are no vertical stencil neighbors. Unused scratch halos and the unused top mass level need no initialization or copying. A separate index-set audit checked this coverage for the cases listed below.

A module pool was unnecessary: the scratch lifetime is already bounded by these host calls, and a structured data region spans every device use without changing executable code or introducing allocation routines. The YSU workspace reference motivated explicit scratch ownership; its longer-lived module-pool machinery is not needed for this lifetime.

**4. Not ported, and why**

No requested computational loop nest was left on the host because of a loop-carried dependence.

- The eight outer boundary-strip loops remain host dispatch loops to match `zero_grad_bdy`. They calculate strip-dependent bounds between loop levels; collapsing them would require restructuring forbidden by this task. Their inner two-dimensional work is on the device. This is a directive-placement constraint, not an omitted data dependence.
- Configuration guards, `SELECT CASE` dispatch, helper calls, and scalar setup (including `iau_coef`) stay on the host. All associated array loop work is covered; these dispatchers contain no additional loops to annotate.
- S1–S4 are not parallelized across `k`; they execute sequentially inside the device kernel for each independent column. This preserves conditional column work and a single `NCA` update without restructuring.
- Repeated helper calls that add different physics tendencies to the same output have an ordered read/modify/write dependence across calls. They remain separate, synchronous launches in the original order. No reduction or reassociation was introduced.

**5. Validation, uncertainties, and remaining PBS work**

Completed without compiling:

- `git diff --check`: passed.
- Compared each modified source to `HEAD` after removing OpenACC directive lines: all remaining bytes are identical. Existing directive lines are preserved; the diff consists of exactly 59 added directive lines across four `.F` files.
- Verified every new collapse covers the specified number of perfectly nested loops and that its bounds do not depend on a collapsed loop variable. All new directive lines are at most 132 characters.
- Checked every assigned scalar temporary against the explicit private list, and every output subscript against the collapsed coordinates. No added `async`, reduction, copy, update, or enter/exit-data clause exists.
- Inventoried every loop in `calculate_phy_tend` and the entire physics file: every loop is inside a new parallel kernel, including inactive configurations and the WRFPLUS branch. Checked all seven `phy_*_ten` dispatchers and their 235 helper calls.
- Verified the four `flow_dep_bdy` directives are exactly the same, in the same positions relative to the inner loops, as the four directives in `zero_grad_bdy`.
- Checked that both scratch regions enclose every producer and consumer, with no early exit before `end data`.
- Boundary index-set audit: 288 combinations of domain origins/sizes, full/edge/interior tiles, `periodic_x`, and specified widths 1–3; 864 nonempty flow strips had unique writes and disjoint field reads/writes, and 2,637 nonempty `h`/`t`/`q` relaxation strips read only initialized scratch. This was an index audit using full-column bounds, not a Fortran or GPU run.

Unverified: NVHPC acceptance and generated kernels, CPU/GPU numerical agreement, absence of runtime scratch transfers, device allocation overhead, and timing improvement. The separate PBS build/run must establish these; no build or performance claim is made. Configuration branches beyond the radiation-off profile are source-reviewed but have not been executed.

The existing full-column scratch contract and the original `ktf` versus `kte` bounds in the helpers were preserved, including empty iteration ranges. This edit does not repair or broaden those pre-existing contracts. Per-call `create` can incur allocation/mapping overhead, and the boundary implementation retains per-strip launches; their actual cost is unknown until measured.

No branch was created, no commit was made, and neither `./configure` nor `./compile` nor any other compiler/build command was run.

