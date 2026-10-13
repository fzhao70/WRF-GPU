CLEAN

Blocking file:line list: **none on the active QNI/QNR scalar path in the specified batches**. This is a static audit of the prospective scalar-enabled T2 path, not a claim that the current gate enables it: `dyn_em/solve_em.F:698` still excludes these scalars. Chem and tracer exclusions remain required. No source was modified and no build or model run was performed.

All source references below are relative to `F1/tree/WRFV4.8.0`. Line numbers refer to the `.F` sources, except explicitly identified Registry, build, C, RSL `.F90`, and generated communication includes. The source examined for `dyn_em/solve_em.F` has SHA-256 `4c5c309a9b03560a31c1b834c2974c8231e508ec77c6189657c72bc77771f973`.

The conclusion covers Thompson (`mp_physics=8`), QV/QC/QR/QI/QS/QG and QNI/QNR, positive-definite moist/scalar advection, `diff_opt=2`, `km_opt=4`, `damp_opt=3`, `w_damping=1`, specified real-case boundaries with `spec_bdy_width=20`, nonhydrostatic dynamics, `zadvect_implicit=0`, `cu_physics=0`, and no chem/tracers. For settings not supplied in the task, the audit uses the Registry defaults relevant to scalar dynamics: horizontal scalar order 5, vertical scalar order 3, RK order 3, and false open/symmetric/periodic/polar/nested flags. It retains the other existing T2 eligibility restrictions, including `diff_6th_opt=0`. It does not certify arbitrary scalar packages, nesting, polar/symmetric boundaries, or other namelist changes.

The package, scalar count, boundary defaults, and advection defaults are explicit:

`Registry/Registry.EM_COMMON:3080`:

```text
3080: package   thompson        mp_physics==8                -             moist:qv,qc,qr,qi,qs,qg;scalar:qni,qnr;state:re_cloud,re_ice,re_snow
```

`dyn_em/solve_em.F:398-400`:

```text
398:    num_3d_m        = num_moist
399:    num_3d_c        = num_chem
400:    num_3d_s        = num_scalar
```

`Registry/Registry.EM_COMMON:2998-2999`:

```text
2998: rconfig   logical have_bcs_moist          namelist,bdy_control  max_domains    .false. rh    "have_bcs_moist"           ""      ""
2999: rconfig   logical have_bcs_scalar         namelist,bdy_control  max_domains    .false. rh    "have_bcs_scalar"          ""      ""
```

`Registry/Registry.EM_COMMON:2925-2926`:

```text
2925: rconfig   integer     h_sca_adv_order     namelist,dynamics	max_domains    5       rh       "h_sca_adv_order"               ""      ""
2926: rconfig   integer     v_sca_adv_order     namelist,dynamics	max_domains    3       rh       "v_sca_adv_order"               ""      ""
```

`Registry/Registry.EM_COMMON:2887`:

```text
2887: rconfig   integer rk_ord                  namelist,dynamics	1             3       irh   "rk_order"               ""      ""
```


`Registry/Registry.EM_COMMON:2984-2995` defines the other boundary flags as false; for example:

`Registry/Registry.EM_COMMON:2993-2995`:

```text
2993: rconfig   logical open_ye                 namelist,bdy_control	max_domains    .false. rh    "open_ye"               ""      ""
2994: rconfig   logical polar                   namelist,bdy_control	max_domains    .false. rh    "polar"                 ""      ""
2995: rconfig   logical nested                  namelist,bdy_control	max_domains    .false. rh    "nested"                ""      ""
```


The checked build configuration uses NVHPC, four-byte real fields, OpenACC, and MPI without OpenMP threading (`configure.wrf:125-141,148,222`). This matters for the RSL pack implementation and serial reuse of module scratch; it is not a claim about an uninspected executable.

`configure.wrf:129-131`:

```text
129: OMPCPP          =       # -D_OPENMP
130: OMP             =       # -mp -Minfo=mp -Mrecursive
131: OMPCC           =       # -mp
```

`configure.wrf:140-141`:

```text
140: RWORDSIZE       =       4
141: PROMOTION       =       -r$(RWORDSIZE) -i4
```

`configure.wrf:148`:

```text
148: ARCH_LOCAL      =       -DNONSTANDARD_SYSTEM_SUBR  -DWRF_USE_CLM -DWRF_OPENACC $(NOAHMP_PROFILE_CPP)
```


**Batch contract and interpretation.** The existing comments describe the intended batching at `solve_em.F:678-686`; the executable gate retains separate chem, tracer, and scalar count tests:

`dyn_em/solve_em.F:697-699`:

```text
697:         .AND. num_3d_c < PARAM_FIRST_SCALAR .AND. num_tracer < PARAM_FIRST_SCALAR                      &
698:         .AND. num_3d_s < PARAM_FIRST_SCALAR                                                           &
699:         .AND. .NOT. ( config_flags%cu_physics == GDSCHEME    .OR. config_flags%cu_physics == G3SCHEME     .OR. &
```


The audited ranges are 775-916 and 1008-3758 in each RK iteration, and 4489-5065 at step end. The first-stage physics hole has an explicit drain before its calls, and the stage and step-end boundaries drain queue 1:

`dyn_em/solve_em.F:775`:

```text
775:      IF ( t2_batch ) ser_skip_exit_drain = .TRUE.   ! T2 batch start (RK stage)
```

`dyn_em/solve_em.F:917-919`:

```text
917:      IF ( t2_batch ) THEN   ! T2: first_rk_step_part1/part2 (physics) run unbatched
918:        !$acc wait(1)
919:        ser_skip_exit_drain = .FALSE.
```

`dyn_em/solve_em.F:1008`:

```text
1008:      IF ( t2_batch ) ser_skip_exit_drain = .TRUE.   ! T2: batch resumes after the physics
```

`dyn_em/solve_em.F:3755-3757`:

```text
3755:      IF ( t2_batch ) THEN   ! T2 batch end (RK stage): one drain
3756:        !$acc wait(1)
3757:        ser_skip_exit_drain = .FALSE.
```

`dyn_em/solve_em.F:4489`:

```text
4489:    IF ( t2_batch ) ser_skip_exit_drain = .TRUE.   ! T2 batch start
```

`dyn_em/solve_em.F:5062-5064`:

```text
5062:    IF ( t2_batch ) THEN   ! T2 batch end (end-of-step boundary section): one drain
5063:      !$acc wait(1)
5064:      ser_skip_exit_drain = .FALSE.
```


The stage-end boundary/halo section is only for nonfinal RK stages (`solve_em.F:3282`, `rk_step_1_check: IF ( rk_step < rk_order ) THEN`). The positive-definite pre-update/old-field halo is only on the final stage (`solve_em.F:2058-2059`). No scalar-array operation is added in 775-916: the preparation call passes `moist`, not the separate `scalar` collection (`solve_em.F:782-791`, including `grid%c1h, grid%c2h, grid%c1f, grid%c2f, moist,` at 784).

**1. Complete solve_em.F scalar call-site inventory.** The table includes active scalar payload operations, their loop/control statements, and dormant scalar alternatives so that a disabled boundary/halo/filter branch is not mistaken for an omission. “None” means no host element access to scalar/device data on the evaluated path, not that the routine contains no host control code. Harmless host scratch and synchronized allocation changes are identified explicitly. Paired `END DO`/`END IF` statements close the listed constructs and perform no additional array operation.

Some wrappers/control statements run even when the species loop is empty: in particular 2058-2102 and the mixed D2/D3 halo calls. Only their scalar payload work is added by scalar presence. They are included here for completeness. “Same” compares scalar and moist calls after substituting species indices, counts, and the corresponding field arrays. Generated scalar and moist wrapper names are different, even when their RSL payload patterns match.

| solve_em.F line(s) | Statement/call and execution in this configuration | Analogous MOIST line(s) | Same routine and argument pattern? | Host statements found (file:line), or none |
|---|---|---|---|---|
| 2058-2059, 2063-2065; closes 2078-2079, 2122 | Final-stage `IF`; tile loop; `CALL wrf_debug`; `DO im = PARAM_FIRST_SCALAR, num_3d_s` | 1995-2002, 2015-2016, 2054 | Yes, control pattern; scalar option/count substituted. Debug call at 2064 is outside the species loop. | None; loop indices, configuration, and a literal debug message only. |
| 2066-2077 | `CALL rk_update_scalar_pd( im, im,` on `scalar_old`, `scalar_tend` | 2003-2014 | Yes; same mass arrays, time step, configuration and extents (`mu_1` supplied twice in both). | No host element access; guarded scratch resize at `dyn_em/module_em.F:1947-1957`, with wait at 1950. |
| 2084-2087 | `#include "HALO_EM_SCALAR_OLD_E_5.inc"` — inactive for default order 5; alternative for horizontal order <=4 | 2021-2023 | No, distinct generated wrapper; same RSL pattern, field/count substitution. | None reached in this order branch. |
| 2088-2089 | `#include "HALO_EM_SCALAR_OLD_E_7.inc"` — active on final stage | 2024-2025 | No, distinct wrapper; same RSL routines, four-point halo width and payload pattern. | Host MPI payload calls in `external/RSL_LITE/c_code.c:1201-1216,1256-1271`, after waits at 1184/1239; no host scalar-element pack loop. |
| 2091-2096 | Invalid-order `WRITE`/`wrf_error_fatal`; legacy `#else RSL` fatal branch — inactive | 2027-2028; no moist legacy-RSL fatal here | No: scalar has an additional legacy-RSL rejection. Target uses RSL_LITE. | None on active path; error text/control values only in dormant branches. |
| 2102 | `#include "PERIOD_BDY_EM_SCALAR_OLD.inc"` — wrapper reached; periodic payload inactive | 2034 | No, distinct wrapper; same periodic RSL pattern with scalar count/field. | None; periodic-x/y conditions are false (include evidence below). |
| 2107-2109; closes 2117-2119 | Tile loop, `IF (num_3d_s >= PARAM_FIRST_SCALAR)`, scalar-old species loop | 2039-2041, 2049-2051 | Yes, scalar count substituted. | None; control only. |
| 2110-2116 | `CALL set_physical_bc3d( scalar_old(...), 'p', config_flags,` | 2042-2048 | Yes; same `'p'`, flags, patch/tile extents, and `k_start,k_end`. | None on specified-boundary path; device copies in `share/module_bc.F:935-945,961-971,1136-1141,1157-1162`. |
| 3068, 3070, 3073; closes 3143, 3249, 3251 | `other_scalar_advance` count guard; QNI/QNR species loop; first tile loop | 2380, 2382, 2391; closes 2488, 2658, 2660 | Yes for loop pattern; moist also has `adv_moist_cond .or. im==p_qv` at 2387. | None; control only. |
| 3075-3076 | `CALL wrf_debug ...`; `tenddec = .false.` | 2393, 2394-2402 | No data-call difference; scalar always disables tendency diagnostics, moist setting is conditional on diagnostic CPP. | None touching array data. |
| 3077-3102 | `CALL rk_scalar_tend ( is, is, config_flags, tenddec,` | 2405-2430 | **No, same routine with differences:** `moist_step=.false.` at 3088 versus `.true.` at 2416; scalar advection/mixing options at 3094/3096-3097 replace moist options at 2422/2424-2425. Both advection options are POSITIVEDEF; `diff_opt=2` bypasses the differing diffusion branch. | Direct body: none. Nested ordinary advection writes local, unused-on-this-path `vflux` at `dyn_em/module_advect_em.F:4524-4525` without a wait; safe, as explained below. Scratch lifetime operations are guarded by waits. |
| 3104-3107 | `IF( rk_step == 1 )`; nested/have-bcs/aerosol boundary condition | 2451-2453 | No: moist includes the special `im .EQ. P_QV` case. For QNI/QNR the scalar condition is false. | None; flags/species indices only. |
| 3109-3124 | `CALL relax_bdy_scalar ( scalar_tend(...),` — **inactive** | 2454-2469 (active for QV) | Yes, call payload pattern; different enclosing condition. | None executed for scalars. No scalar boundary-array access here. |
| 3126-3138 | `CALL spec_bdy_scalar ( scalar_tend(...),` — **inactive** | 2471-2483 (active for QV) | Yes, call payload pattern; different enclosing condition. | None executed for scalars. |
| 3148, 3150-3151; closes 3246 | Second scalar tile loop; debug; `tenddec = .false.` | 2493, 2495-2504, 2653 | Same loop/debug pattern; scalar unconditionally disables diagnostics. | None touching array data. |
| 3152-3169 | `CALL rk_update_scalar( scs=is, sce=is,` | 2507-2530 | Yes for active prognostic arguments. Scalar omits optional `advh_t/advz_t`; moist can supply these under CORDEXDIAG/CDXWRF>=4 at 2511-2518. Scalar `tenddec=.false.`. | No host element access; `dyn_em/module_em.F:1696-1706,1764-1774` resize scratch only after waits at 1699/1767. |
| 3174-3176 | Aerosol condition and `CALL bound_qna` — inactive (QNI/QNR are not QNWFA/QNIFA/QNBCA) | None | No moist counterpart. | None reached; body not part of this configuration. |
| 3184-3186 | `IF ( config_flags%specified )`; NTU-species condition and `CALL flow_dep_bdy_fixed_inflow` — call inactive | 2638-2640 is the general moist condensate boundary branch | No: different routine, restricted to QDCN/QTCN/QNIN. | None reached. |
| 3194-3195 | QNN `ELSEIF` and `CALL flow_dep_bdy_qnn` — inactive | 2638-2640 | No: different routine and QNN-specific `ccn_conc` argument at 3198. | None reached. |
| 3205-3209 | Aerosol/non-aerosol `ELSE IF`, including `.NOT. config_flags%have_bcs_scalar` — true for QNI/QNR | 2638-2639 | No: different selection predicate; selects the same routine for scalar species and moist condensates. | None; species indices and flags only. |
| 3233-3241 | `CALL flow_dep_bdy ( scalar(...),` — active, each species and RK stage | 2640-2648 | **Yes**, same `ru_m,rv_m,config_flags,grid%spec_zone`, dimensions and `k_start,k_end`. | None: velocity tests and field reads/writes are in device loops at `share/module_bc.F:2518-2591`. |
| 3426-3430; closes 3469-3470 | Count test, debug, species/coupling tests, `CALL couple_scalars_for_filter` — inactive under polar guard 3288 | 3289-3293 | Yes for coupling call payload; different field/count. | None reached. |
| 3437-3460 | `CALL pxft` — inactive under polar guard 3288 | 3300-3323 | No: `flag_scalar=im` at 3449 versus `flag_moist=im` at 3309 and `flag_scalar=0` at 3311. | None reached. |
| 3461-3462 | Coupling test and `CALL uncouple_scalars_for_filter` — inactive | 3324-3325 | Yes, field substitution. | None reached. |
| 3519 / 3521 | Scalar part of `HALO_EM_D2_3.inc` / `HALO_EM_D2_5.inc`; nonfinal stages; `_5` active at default orders | **Same solve call**, moist payload in same include | Yes, common mixed wrapper and RSL calls; added scalar species iterations. Scalar pack starts at `inc/HALO_EM_D2_5_inline.inc:123`, moist at 84. | Synchronized RSL MPI as above; no host payload-element accesses. |
| 3531 | `#include "PERIOD_BDY_EM_SCALAR2.inc"` — wrapper reached on nonfinal stages, periodic payload inactive | 3528 | No, separate generated wrapper; same periodic payload pattern. | None. |
| 3612, 3614; closes 3624, 3626 | Scalar count guard and `scalar_species_bdy_loop_1` | 3565, 3567, 3576, 3578 | Yes, count substituted. | None; control only. |
| 3616-3622 | `CALL set_physical_bc3d( scalar(...), 'p', config_flags,` — nonfinal stages | 3569-3575 | **No, same routine:** scalar passes `k_end-1` at 3622, moist `k_end` at 3575. Same specified-boundary device branch. | None; the changed vertical bound does not select host code (`share/module_bc.F:770,935,961,1136,1157`). |
| 3726-3728, 3733-3734 | `IF ( num_scalar >= PARAM_FIRST_SCALAR )`; order/final-preparatory-stage tests | 3672-3674, 3679-3680 | Yes; scalar option/count substituted. Here the count is `num_scalar`, not `num_3d_s` (equal in the forward case at 400). | None; control only. |
| 3729 | `#include "HALO_EM_SCALAR_E_5.inc"` — inactive order<=4 alternative before final RK stage | 3675 | No, separate wrapper; same RSL payload pattern. | None reached in this order branch. |
| 3731 | `#include "HALO_EM_SCALAR_E_3.inc"` — inactive order<=4 alternative | 3677 | No, separate wrapper; same RSL payload pattern. | None reached in this order branch. |
| 3735 | `#include "HALO_EM_SCALAR_E_7.inc"` — active at `rk_step==rk_order-1` | 3681 | No, separate wrapper; same RSL payload pattern and width. | Synchronized RSL MPI as above. |
| 3737 | `#include "HALO_EM_SCALAR_E_5.inc"` — active at other nonfinal stages | 3683 | No, separate wrapper; same RSL payload pattern and width. | Synchronized RSL MPI as above. |
| 3740-3741 | Invalid-order `WRITE` and `wrf_error_fatal` — inactive | 3686-3687 | Yes, same control/error pattern. | None on active path. |
| 4643-4646; closes 4687-4688 | Step-end count/species/coupling tests and `CALL couple_scalars_for_filter` — inactive under polar guard 4548 | 4433-4437 (preceding moist filter, outside step-end batch) | Yes for call payload; field/count substitution. | None reached. |
| 4654-4677 | Step-end `CALL pxft` — inactive | 4445-4468 (outside step-end batch) | No: scalar selector at 4666 replaces moist selector at 4454. | None reached. |
| 4679-4680 | Coupling test and `CALL uncouple_scalars_for_filter` — inactive | 4470-4471 (outside step-end batch) | Yes, field substitution. | None reached. |
| 4746 / 4748 | Scalar part of `HALO_EM_D3_3.inc` / `HALO_EM_D3_5.inc`; `_5` active at default orders | **Same solve call**, moist payload in same include | Yes, common mixed wrapper and RSL calls. Scalar pack starts at `inc/HALO_EM_D3_5_inline.inc:200`, moist at 161. | Synchronized RSL MPI as above; no host scalar-element access. |
| 4758 | `#include "PERIOD_BDY_EM_SCALAR.inc"` — wrapper reached, periodic payload inactive | 4755 | No, separate wrapper; same periodic payload pattern. | None. |
| 4833; closes 4843 | `scalar_species_bdy_loop_2 : DO is = PARAM_FIRST_SCALAR , num_3d_s` | 4796, 4807 | Yes, count substituted. | None; control only. |
| 4835-4841 | `CALL set_physical_bc3d( scalar(...), 'p', config_flags,` — active | 4798-4805 | Yes, including `k_start,k_end`. | None on specified-boundary device branch. |
| 5009, 5011; closes 5027, 5029 | `scalar_species_bdy_loop_3`; `IF( ( config_flags%nested ) ) THEN` — loop executes, IF false | 4938, 4940-4941, 4957, 4959 | No: moist condition additionally admits QV and specified/have-bcs-moist. | None; scalar count/species/flag control only. |
| 5012-5026 | `CALL spec_bdy_final ( scalar(...), grid%muts,` — **inactive**, nested only | 4942-4956 | Yes for payload, including variable `'t'`; different condition prevents scalar call here. | None executed; scalar boundary arrays at 5014-5017 are not accessed. |

The row excerpts are shortened call prefixes; the cited ranges identify their complete argument lists. Key scalar-specific control/call evidence:

`dyn_em/solve_em.F:2065-2067`:

```text
2065:          DO im = PARAM_FIRST_SCALAR, num_3d_s
2066:            CALL rk_update_scalar_pd( im, im,                                  &
2067:                                      scalar_old(ims,kms,jms,im),              &
```

`dyn_em/solve_em.F:3075-3077`:

```text
3075:            CALL wrf_debug ( 200 , ' call rk_scalar_tend' )
3076:            tenddec = .false.
3077:            CALL rk_scalar_tend ( is, is, config_flags, tenddec,                   &
```

`dyn_em/solve_em.F:3086-3088`:

```text
3086:                                  scalar_tend(ims,kms,jms,is),                     &
3087:                                  advect_tend,h_tendency,z_tendency,grid%rqvften,  &
3088:                                  grid%qv_base, .false., grid%fnm, grid%fnp,       &
```

`dyn_em/solve_em.F:3152-3154`:

```text
3152:            CALL rk_update_scalar( scs=is, sce=is,                                         &
3153:                                   scalar_1=scalar_old(ims,kms,jms,is),                    &
3154:                                   scalar_2=scalar(ims,kms,jms,is),                        &
```

`dyn_em/solve_em.F:3616`:

```text
3616:              CALL set_physical_bc3d( scalar(ims,kms,jms,is), 'p', config_flags,   &
```

`dyn_em/solve_em.F:3620-3622`:

```text
3620:                                      grid%i_start(ij), grid%i_end(ij),                  &
3621:                                      grid%j_start(ij), grid%j_end(ij),                  &
3622:                                      k_start    , k_end-1                    )
```

`dyn_em/solve_em.F:4833-4835`:

```text
4833:      scalar_species_bdy_loop_2 : DO is = PARAM_FIRST_SCALAR , num_3d_s
4834: 
4835:        CALL set_physical_bc3d( scalar(ims,kms,jms,is) , 'p', config_flags,  &
```

`dyn_em/solve_em.F:5009-5011`:

```text
5009:      scalar_species_bdy_loop_3 : DO is = PARAM_FIRST_SCALAR , num_3d_s
5010: 
5011:      IF( ( config_flags%nested ) ) THEN
```

`dyn_em/solve_em.F:5012`:

```text
5012:         CALL spec_bdy_final   ( scalar(ims,kms,jms,is), grid%muts,                 &
```


Other appearances of `scalar=scalar` in polar `pxft` argument lists do not represent scalar-enabled operations: the enclosing polar tests are false, and the dry/moist/chem/tracer filter calls pass `flag_scalar=0`. Examples are `solve_em.F:1444-1463` and `1956-1974`; the same scalar-zero selectors occur at 1572, 1683, 3311, 3358, 3403, 4573 and 4619. The scalar-selecting `pxft` calls themselves are included in the table.

`dyn_em/solve_em.F:1444-1446`:

```text
1444:        IF (config_flags%polar) THEN
1445:        !$acc wait(1)   ! SER: host polar code below; nothing may be in flight
1446: 
```

`dyn_em/solve_em.F:1459-1461`:

```text
1459:                ,flag_scalar        = 0                                      &
1460:                ,actual_distance_average  = .FALSE.                          &
1461:                ,pos_def            = .FALSE.                                &
```


**2. Boundary selection and routine bodies with scalar/moist differences.**

`have_bcs_scalar=.false.` has a concrete effect even with a 20-cell specified boundary allocation. The scalar RK1 relaxation/specification condition is nested OR specified-and-have-bcs OR an aerosol-field condition. Thompson's QNI/QNR satisfy none of these:

`dyn_em/solve_em.F:3105-3107`:

```text
3105:              IF ( config_flags%nested .OR. &
3106:                 ( config_flags%specified .AND. config_flags%have_bcs_scalar ) .OR. &
3107:                 ( ( is .EQ. P_QNWFA .OR. is .EQ. P_QNIFA .OR. is .EQ. P_QNBCA) .AND. config_flags%aer_init_opt .GT. 0) ) THEN
```


Thus neither `relax_bdy_scalar` nor `spec_bdy_scalar` executes on QNI/QNR. Their apparent boundary-array arguments at 3112-3115 and 3127-3130 are not evaluated as a reached call. Moist QV does execute the analogous routines because of the additional QV condition at 2452. At step end scalar `spec_bdy_final` is guarded only by `nested`, not by `specified` or `have_bcs_scalar`:

`dyn_em/solve_em.F:2451-2453`:

```text
2451:                IF( ( config_flags%specified .or. config_flags%nested ) .and. rk_step == 1 ) THEN
2452:                  IF ( im .EQ. P_QV .OR. config_flags%nested .OR. &
2453:                     ( config_flags%specified .AND. config_flags%have_bcs_moist ) ) THEN
```

`dyn_em/solve_em.F:5011-5013`:

```text
5011:      IF( ( config_flags%nested ) ) THEN
5012:         CALL spec_bdy_final   ( scalar(ims,kms,jms,is), grid%muts,                 &
5013:                                 grid%c1h, grid%c2h, grid%msfty,                    &
```


QNI/QNR enter the general non-aerosol, no-scalar-BC condition and call the same flow-dependent routine as the moist condensates. `have_bcs_moist` also defaults false (`Registry.EM_COMMON:2998`), so the moist analog is present in this configuration:

`dyn_em/solve_em.F:3207-3209`:

```text
3207:                          .OR. &
3208:                        ( ( .NOT. ( ( is .EQ. P_QNWFA ) .OR. ( is .EQ. P_QNIFA ) .OR. ( is .EQ. P_QNBCA ) ) ) .AND. &
3209:                          ( .NOT. config_flags%have_bcs_scalar ) ) ) THEN
```

`dyn_em/solve_em.F:3233-3235`:

```text
3233:                CALL flow_dep_bdy  ( scalar(ims,kms,jms,is),     &
3234:                                   grid%ru_m, grid%rv_m, config_flags,   &
3235:                                   grid%spec_zone,                  &
```

`dyn_em/solve_em.F:2638-2640`:

```text
2638:                IF( config_flags%specified .AND. ( .NOT. config_flags%have_bcs_moist ) ) THEN
2639:                  IF(im .ne. P_QV)THEN
2640:                    CALL flow_dep_bdy  (  moist(ims,kms,jms,im),                 &
```


The scalar call uses `grid%spec_zone`, not `spec_bdy_width`, for this operation (`solve_em.F:3235`). The Registry default of `spec_zone` is 1 (`Registry/Registry.EM_COMMON:2980`: `rconfig integer spec_zone ... 1`); a supplied `spec_bdy_width=20` does not by itself select scalar relaxation or imply a 20-cell flow-dependent strip. No `zero_grad_bdy` call on scalar arrays appears in these regions: the explicit call at `solve_em.F:1739` is `CALL zero_grad_bdy ( grid%w_2,`. The scalar zero-gradient paths are the outflow branch inside `flow_dep_bdy` and the exterior ghost copies inside `set_physical_bc3d`.

**`rk_scalar_tend`: different `moist_step` and option arguments.** The complete active body has no host array-element statement. Host calculations of `khdq`, `kvdq`, `rk_order`, and `dt` at `module_em.F:1203-1207` use scalar arguments/flags. `CHK_IEVA` at 1211 reads flags; `WW_SPLIT` at 1215 is also called by the moist path. With `zadvect_implicit=0`, `CHK_IEVA` stays false, so the local `mut_old` array is neither calculated at 1231 nor read by the implicit-advection call at 1343. The end wait protecting that local array is conditional on IEVA at 1437-1439, and is not needed for this inactive array.

`dyn_em/module_ieva_em.F:23-25`:

```text
23:    rk_order         = config_flags%rk_ord
24:    zadvect_implicit = config_flags%zadvect_implicit
25: 
```

`dyn_em/module_ieva_em.F:26`:

```text
26:    CHK_IEVA = .FALSE.
```

`dyn_em/module_ieva_em.F:38-40`:

```text
38:    IF( zadvect_implicit .gt. 0 .and. rk_step .eq. rk_order ) THEN  ! DO IEVA on last sub-step of RK integrator
39:        CHK_IEVA = .TRUE.
40:    ENDIF
```

`dyn_em/module_em.F:1227-1229`:

```text
1227:    IF( ieva ) THEN
1228: 
1229: ! Need an estimate of the mut at the original ('n') time level...
```

`dyn_em/module_em.F:1437-1439`:

```text
1437:    IF ( ieva ) THEN   ! T2: deferred IEVA kernels read the local mut_old array
1438:    !$acc wait(1)
1439:    END IF
```


The non-IEVA `WW_SPLIT` branch copies `ww` into `wwE` and zeros `wwI` on queue 1. These are caller-provided arrays (`module_em.F:1215-1224`), not asynchronously used local storage that dies on return. Its effective exit drain is conditional at `module_ieva_em.F:330-332`; the extra `wait` at 334 is after `RETURN` at 333 and is not a synchronization guarantee.

`dyn_em/module_ieva_em.F:300-302`:

```text
300:    ELSE  ! NOT doing IEVA, pure explicit advection
301: 
302:      !$acc parallel loop gang async(1)
```

`dyn_em/module_ieva_em.F:306-308`:

```text
306:          DO i = i_start,i_end
307:            wwE(i,k,j) = ww(i,k,j)
308:            wwI(i,k,j) = 0.0
```

`dyn_em/module_ieva_em.F:330-332`:

```text
330: IF ( .NOT. ser_skip_exit_drain ) THEN   ! T2/SER: skipped only inside an explicit batch
331: !$acc wait(1)
332: END IF
```


The tendency scratch initialization is a device loop, and its optional drain preserves the enclosing batch state:

`dyn_em/module_em.F:1241-1243`:

```text
1241:      ser_outer = ser_skip_exit_drain   ! T2: nest inside an enclosing SER batch
1242:      ser_skip_exit_drain = .TRUE.    ! SER batch: zero_tend exit drains skipped until the wait below
1243:      !$acc parallel loop collapse(3) async(1)
```

`dyn_em/module_em.F:1247-1249`:

```text
1247:         advect_tend(i,k,j) = 0.
1248:         h_tendency(i,k,j) = 0.
1249:         z_tendency(i,k,j) = 0.
```

`dyn_em/module_em.F:1253-1255`:

```text
1253:      IF ( .NOT. ser_outer ) THEN   ! T2: an enclosing batch drains instead
1254:      !$acc wait(1)
1255:      END IF
```


The scalar/moist difference does not enable any host-only subroutine: final-stage POSITIVEDEF calls `advect_scalar_pd` at 1260-1262; earlier stages call `advect_scalar` at 1324-1327. `moist_step` is tested only in the cumulus/QV tendency branch at 1361-1365 and the diff_opt=1 vertical-diffusion choice at 1390. With cu_physics=0 and diff_opt=2 both are inactive. Sixth-order diffusion is disabled by the retained T2 gate at `solve_em.F:692`.

`dyn_em/module_em.F:1260-1262`:

```text
1260:       IF( (rk_step == rk_order) .and. (adv_opt == POSITIVEDEF) ) THEN
1261: 
1262:         CALL advect_scalar_pd       ( scalar(ims,kms,jms,im),             &
```

`dyn_em/module_em.F:1324-1326`:

```text
1324:       ELSE
1325: 
1326:         CALL advect_scalar     ( scalar(ims,kms,jms,im),        &
```

`dyn_em/module_em.F:1363-1365`:

```text
1363:          config_flags%cu_physics == KFETASCHEME .OR. config_flags%cu_physics == MSKFSCHEME .OR. &
1364:          config_flags%cu_physics == TIEDTKESCHEME .OR. config_flags%cu_physics == NTIEDTKESCHEME  ) &      ! Tiedtke
1365:                      .and. moist_step .and. ( im == P_QV) ) THEN
```

`dyn_em/module_em.F:1373-1375`:

```text
1373:      rk_step_1: IF( rk_step == 1 ) THEN
1374: 
1375:        diff_opt1 : IF (config_flags%diff_opt .eq. 1) THEN
```

`dyn_em/module_em.F:1416-1418`:

```text
1416:        IF ( (diff_6th_opt .NE. 0) .and. (.not. mix6_off) ) THEN
1417: 
1418:          CALL sixth_order_diffusion( 'm', scalar(ims,kms,jms,im),        &
```


In particular, diff_opt=2 scalar diffusion runs in the excluded first-RK physics call, not through a newly enabled in-batch diffusion branch; its call sites and waits are recorded in part 4.

**`set_physical_bc3d`: changed vertical bound at solve line 3622.** The scalar call uses the same variable `'p'` and boundary flags as moist. The routine sets the loop bound with scalar integer arithmetic and admits `'p'` to the copy branch:

`share/module_bc.F:763-764`:

```text
763:           (variable == 'f') .or. (variable == 'r') .or. &
764:           (variable == 'p')                        ) open_bc_copy = .true.
```

`share/module_bc.F:768-770`:

```text
768:       istag = -1
769:       jstag = -1
770:       k_end = max(1,min(kde-1,kte))
```


Passing `k_end-1` changes the `kte` bound supplied to `max(1,min(kde-1,kte))`; it does not change the selection of a host versus device loop. Each reached specified-boundary copy is a queue-1 device operation. The following table lists every reached `dat` assignment in this branch; no entry wait is needed for a device operation ordered on queue 1.

| Boundary | Compute directive | All reached array assignments (share/module_bc.F) | Host element access / wait |
|---|---|---|---|
| X start | 935: `!$acc parallel loop gang vector collapse(2) async(1)` | 943: `dat(ids-1,k,j) = dat(ids,k,j)`; 944: `dat(ids-2,k,j) = dat(ids,k,j)`; 945: `dat(ids-3,k,j) = dat(ids,k,j)` | None; all device. |
| X end, `'p'` | 961: same directive | 969: `dat(ide,k,j) = dat(ide-1,k,j)`; 970: `dat(ide+1,k,j) = dat(ide-1,k,j)`; 971: `dat(ide+2,k,j) = dat(ide-1,k,j)` | None; all device. |
| Y start | 1136: same directive | 1139: `dat(i,k,jds-1) = dat(i,k,jds)`; 1140: `dat(i,k,jds-2) = dat(i,k,jds)`; 1141: `dat(i,k,jds-3) = dat(i,k,jds)` | None; all device. |
| Y end, `'p'` | 1157: same directive | 1160: `dat(i,k,jde) = dat(i,k,jde-1)`; 1161: `dat(i,k,jde+1) = dat(i,k,jde-1)`; 1162: `dat(i,k,jde+2) = dat(i,k,jde-1)` | None; all device. |

These loops are enabled by `specified`, independently of the `open_*` flags:

`share/module_bc.F:930-932`:

```text
930:         open_xs: IF( ( config_flags%open_xs   .or. &
931:                        config_flags%specified .or. &
932:                        config_flags%nested            ) .and.  &
```

`share/module_bc.F:935`:

```text
935:             !$acc parallel loop gang vector collapse(2) async(1)
```

`share/module_bc.F:943-945`:

```text
943:               dat(ids-1,k,j) = dat(ids,k,j) !  here, dat(0) = dat(1), etc
944:               dat(ids-2,k,j) = dat(ids,k,j)
945:               dat(ids-3,k,j) = dat(ids,k,j)
```


Plain host `dat` loops do exist elsewhere in this routine, under `symmetry_xs` at 842, `symmetry_xe` at 887, `symmetry_ys` at 1043 and `symmetry_ye` at 1087. Those flags are false in this specified-boundary case (`Registry.EM_COMMON:2985-2986,2990-2991`), so those host statements are not reached. This is a branch-specific finding, not a blanket claim that every boundary mode is safe to batch. For example:

`share/module_bc.F:887-888`:

```text
887:         symmetry_xe: IF( ( config_flags%symmetric_xe ) .and.  &
888:                          ( ite == ide )                  )  THEN
```

`share/module_bc.F:1043-1044`:

```text
1043:         symmetry_ys: IF( ( config_flags%symmetric_ys ) .and.  &
1044:                          ( jts == jds)                   )  THEN
```


The reached branch ends with the expected deferrable exit wait:

`share/module_bc.F:1185-1187`:

```text
1185:    IF ( .NOT. ser_skip_exit_drain ) THEN   ! SER: skipped only inside an explicit batch
1186:    !$acc wait(1)
1187:    END IF
```


**`flow_dep_bdy`: same routine as the moist condensate analog, explicitly checked.** All scalar/velocity array statements, including the velocity-dependent conditions, are inside the following device loops. Host outer strip loops at 2514, 2535, 2558 and 2577 only calculate `b_dist`, `b_limit`, and launch bounds (`2515-2517,2536-2538,2559,2578`). They do not read the field or the velocities.

| Strip | Compute directive (share/module_bc.F) | Device velocity test | Device outflow copy / inflow zero | Host data statement / preceding wait |
|---|---|---|---|---|
| Y start | 2518: `!$acc parallel loop gang vector collapse(2) private(i_inner) async(1)` | 2524: `IF(v(i,k,j) .lt. 0.)THEN` | 2525: `field(i,k,j) = field(i_inner,k,jbs+spec_zone)`; 2527: `field(i,k,j) = 0.` | None. |
| Y end | 2539: same directive | 2545: `IF(v(i,k,j+1) .gt. 0.)THEN` | 2546: `field(i,k,j) = field(i_inner,k,jbe-spec_zone)`; 2548: `field(i,k,j) = 0.` | None. |
| X start | 2560: `!$acc parallel loop gang vector collapse(2) private(j_inner) async(1)` | 2565: `IF(u(i,k,j) .lt. 0.)THEN` | 2566: `field(i,k,j) = field(ibs+spec_zone,k,j_inner)`; 2568: `field(i,k,j) = 0.` | None. |
| X end | 2579: same directive | 2584: `IF(u(i+1,k,j) .gt. 0.)THEN` | 2585: `field(i,k,j) = field(ibe-spec_zone,k,j_inner)`; 2587: `field(i,k,j) = 0.` | None. |

The exit drain is skipped in T2, but no host array work depends on it:

`share/module_bc.F:2595-2597`:

```text
2595:    IF ( .NOT. ser_skip_exit_drain ) THEN   ! T2/SER: skipped only inside an explicit batch
2596:    !$acc wait(1)
2597:    END IF
```


**Generated scalar halo wrappers: different routine names, matching payload execution.** The `.inc` call wrappers invoke explicit-shape array dummies, then their generated subroutine bodies push communicators, include the inline exchange, and pop communicators. Passing a base element such as `scalar(ims,kms,jms,is)` to the explicit-shape dummy passes array storage; it is not a host numerical read of that element. The scalar/old-scalar dummies are shown at `inc/REGISTRY_COMM_DM_2_subs.inc:61,689`; the physics routines likewise declare their field arguments as arrays (`module_em.F:1127-1134,1615-1626,1877-1883`; `share/module_bc.F:740,2493-2495`).

`inc/HALO_EM_SCALAR_OLD_E_7.inc:7-9`:

```text
7: CALL HALO_EM_SCALAR_OLD_E_7_sub ( grid, &
8:   num_scalar, &
9:   scalar_old, &
```

`inc/REGISTRY_COMM_DM_2_subs.inc:59-61`:

```text
59:   TYPE(domain) ,               INTENT(IN) :: grid
60:   INTEGER, INTENT(IN) :: num_scalar
61:   real, INTENT(INOUT) :: scalar ( grid%sm31:grid%em31,grid%sm32:grid%em32,grid%sm33:grid%em33 ,num_scalar)
```

`inc/REGISTRY_COMM_DM_2_subs.inc:73-75`:

```text
73: CALL push_communicators_for_domain( grid%id )
74: #ifdef DM_PARALLEL
75: #include "HALO_EM_SCALAR_E_5_inline.inc"
```

`inc/REGISTRY_COMM_DM_2_subs.inc:77-79`:

```text
77: CALL pop_communicators_for_domain
78: 
79:   END SUBROUTINE HALO_EM_SCALAR_E_5_sub
```


Scalar E_3/E_5/E_7 and OLD_E_5/OLD_E_7 inline bodies were compared with their moist counterparts: each is identical after replacing the wrapper name, field name, and species-count name. Relevant scalar wrapper body locations are `inc/REGISTRY_COMM_DM_2_subs.inc:7-39,47-79,87-119,635-667,675-707`. The `.F` owner includes these generated bodies:

`frame/module_comm_dm_2.F:28-30`:

```text
28: ! Registry-generated communication subroutines.
29: #ifdef DM_PARALLEL
30: #include "REGISTRY_COMM_DM_2_subs.inc"
```


The inline host code consists of communication setup, species-loop controls, shape inquiries and RSL calls; it has no scalar element assignment or host computation using scalar values. Representative scalar payload:

`inc/HALO_EM_SCALAR_E_5_inline.inc:26-28`:

```text
26: DO itrace = PARAM_FIRST_SCALAR, num_scalar
27:  IF ( SIZE(scalar,1)*SIZE(scalar,3) .GT. 1 ) THEN
28:   CALL RSL_LITE_PACK ( local_communicator,&
```

`inc/HALO_EM_SCALAR_E_5_inline.inc:29-31`:

```text
29: scalar ( grid%sm31,grid%sm32,grid%sm33,itrace),3,&
30: rsl_sendbeg_m, rsl_sendw_m, rsl_sendbeg_p, rsl_sendw_p, &
31: rsl_recvbeg_m, rsl_recvw_m, rsl_recvbeg_p     , rsl_recvw_p, &
```

`inc/HALO_EM_SCALAR_E_5_inline.inc:39-41`:

```text
39:    CALL RSL_LITE_EXCH_Y ( local_communicator , mytask, ntasks, ntasks_x, ntasks_y, &
40:                           rsl_sendw_m,  rsl_sendw_p, rsl_recvw_m,  rsl_recvw_p    )
41: DO itrace = PARAM_FIRST_SCALAR, num_scalar
```


The mixed halos must also be counted. D2 scalar Y-pack/Y-unpack/X-pack/X-unpack base arguments are at `inc/HALO_EM_D2_5_inline.inc:126,268,430,572`; corresponding moist positions are 87,229,391,533. D3 scalar positions are `inc/HALO_EM_D3_5_inline.inc:203,411,639,847`; moist positions are 164,372,600,808. Each uses `RSL_LITE_PACK` with the same data order/word size and loop structure. The `_3` variants have the same field positions with width 2 instead of 3. Representative species-loop evidence:

`inc/HALO_EM_D2_5_inline.inc:123-125`:

```text
123: DO itrace = PARAM_FIRST_SCALAR, num_scalar
124:  IF ( SIZE(scalar,1)*SIZE(scalar,3) .GT. 1 ) THEN
125:   CALL RSL_LITE_PACK ( local_communicator,&
```

`inc/HALO_EM_D2_5_inline.inc:84-86`:

```text
84: DO itrace = PARAM_FIRST_SCALAR, num_moist
85:  IF ( SIZE(moist,1)*SIZE(moist,3) .GT. 1 ) THEN
86:   CALL RSL_LITE_PACK ( local_communicator,&
```

`inc/HALO_EM_D3_5_inline.inc:200-202`:

```text
200: DO itrace = PARAM_FIRST_SCALAR, num_scalar
201:  IF ( SIZE(scalar,1)*SIZE(scalar,3) .GT. 1 ) THEN
202:   CALL RSL_LITE_PACK ( local_communicator,&
```

`inc/HALO_EM_D3_5_inline.inc:161-163`:

```text
161: DO itrace = PARAM_FIRST_SCALAR, num_moist
162:  IF ( SIZE(moist,1)*SIZE(moist,3) .GT. 1 ) THEN
163:   CALL RSL_LITE_PACK ( local_communicator,&
```


The periodic scalar includes are reached as wrappers but perform no payload operation: all their packs/exchanges are guarded by `periodic_x` or `periodic_y`. These guards are at lines 8 and 40 of each of `inc/PERIOD_BDY_EM_SCALAR_OLD_inline.inc`, `inc/PERIOD_BDY_EM_SCALAR2_inline.inc`, and `inc/PERIOD_BDY_EM_SCALAR_inline.inc`.

`inc/PERIOD_BDY_EM_SCALAR_inline.inc:8-9`:

```text
8: IF ( config_flags%periodic_x ) THEN
9: CALL RSL_LITE_INIT_PERIOD ( local_communicator_periodic, 4 , &
```

`inc/PERIOD_BDY_EM_SCALAR_inline.inc:40-41`:

```text
40: IF ( config_flags%periodic_y ) THEN
41: CALL RSL_LITE_INIT_PERIOD ( local_communicator_periodic, 4 , &
```


**RSL queue-1/MPI claim: confirmed for payload exchange.** In the four-byte, DATA_ORDER_XZY route actually requested by the generated includes, `RSL_LITE_PACK` dispatches to `F_PACK_INT` (or its deferred fused alternative), not to a CPU scalar copy. Representative pack/unpack dispatch sites are `external/RSL_LITE/c_code.c:613-622,640-649`. `f_pack_int` selects `f_pack_int_ikj` at `external/RSL_LITE/f_pack.F90:84-86`. Both numerical pack and unpack loops are async(1):

`external/RSL_LITE/f_pack.F90:84-86`:

```text
84:           CASE ( DATA_ORDER_XZY )
85:             CALL f_pack_int_ikj( inbuf, outbuf, js, je, ks, ke, is, ie,           &
86:      &                           jms, jme, kms, kme, ims, ime, curs )
```

`external/RSL_LITE/f_pack.F90:210`:

```text
210: !$acc parallel loop collapse(3) deviceptr(inbuf,outbuf) async(1)
```

`external/RSL_LITE/f_pack.F90:213-214`:

```text
213:             DO i = is, ie
214:               outbuf( (j-js)*(ke-ks+1)*(ie-is+1) + (k-ks)*(ie-is+1) + (i-is) + 1 ) = inbuf(i,k,j)
```

`external/RSL_LITE/f_pack.F90:284`:

```text
284: !$acc parallel loop collapse(3) deviceptr(inbuf,outbuf) async(1)
```

`external/RSL_LITE/f_pack.F90:287-288`:

```text
287:             DO i = is, ie
288:               outbuf(i,k,j) = inbuf( (j-js)*(ke-ks+1)*(ie-is+1) + (k-ks)*(ie-is+1) + (i-is) + 1 )
```


For deferred packing, `rsl_defer_int` records pointer/extent metadata on the host (`c_code.c:405-410`), without dereferencing scalar field values; `RSL_LITE_FLUSH_DEFERRED` stages descriptors to device queue 1 (`380-384`). `f_pack_fused_int` performs the actual field transfer on queue 1 (`f_pack.F90:28-29,58-61`). Host descriptor arrays are separate from the device descriptor allocation (`c_code.c:337-345,373`), not host copies of scalar field data.

`external/RSL_LITE/c_code.c:405-407`:

```text
405:   rsl_defer_src[rsl_defer_n] = (uintptr_t)src ;
406:   rsl_defer_dst[rsl_defer_n] = (uintptr_t)dst ;
407:   d = &rsl_defer_tab[rsl_defer_n++] ;
```

`external/RSL_LITE/c_code.c:380-382`:

```text
380:   acc_memcpy_to_device_async( rsl_defer_dev, rsl_defer_tab,
381:                              rsl_defer_n*sizeof(rsl_defer_tab[0]), 1 ) ;
382:   nchunk = (int)((maxcnt + RSL_FUSED_CHUNK - 1) / RSL_FUSED_CHUNK) ;
```

`external/RSL_LITE/f_pack.F90:28-29`:

```text
28: !$acc parallel loop gang collapse(2) deviceptr(mem,tab) async(1) &
29: !$acc& private(e0,e1,ni,nk,nj,cnt,mi,mk,mj,src_off,dst_off,order,pu)
```

`external/RSL_LITE/f_pack.F90:58-60`:

```text
58:             IF ( pu == 0_8 ) THEN
59:               mem(dst_off+e+1_8) = mem(src_off+field_index+1_8)
60:             ELSE
```


Both exchange functions flush deferred packs and then unconditionally wait on queue 1 under WRF_OPENACC: Y at `c_code.c:1180,1184`, X at `1235,1239`. The waits do not depend on `ser_skip_exit_drain`.

`external/RSL_LITE/c_code.c:1184-1185`:

```text
1184:   acc_wait(1) ;
1185: #endif
```

`external/RSL_LITE/c_code.c:1239-1240`:

```text
1239:   acc_wait(1) ;
1240: #endif
```

`external/RSL_LITE/c_code.c:1206-1208`:

```text
1206:     if ( yp != MPI_PROC_NULL && *sendw_p > 0 ) {
1207:       ierr=MPI_Isend ( buffer_for_proc( yp, 0,       RSL_SENDBUF ), yp_curs, MPI_CHAR, yp, yp, comm, &yp_send ) ;
1208:     }
```

`external/RSL_LITE/c_code.c:1261-1263`:

```text
1261:     if ( xp != MPI_PROC_NULL && *sendw_p > 0 ) {
1262:       MPI_Isend ( buffer_for_proc( xp, 0,       RSL_SENDBUF ), xp_curs, MPI_CHAR, xp, xp, comm, &xp_send ) ;
1263:     }
```


MPI payload receives are at 1201/1204 and 1256/1259, sends at 1207/1210 and 1262/1265. Their MPI completion waits are at 1213-1216 and 1268-1271 before return to the generated unpack calls. Thus earlier dynamics and pack kernels finish before MPI reads send buffers or reuses receive buffers. Unpack may remain queued on return from a halo wrapper; subsequent scalar kernels are ordered on the same queue, and the T2 end waits drain the remainder. The claim is about **MPI payload access**, not every MPI function: topology queries such as `MPI_Cart_shift` at `c_code.c:591` occur during setup and do not consume scalar payloads.

**3. Scalar and scratch-array access audit.**

| Array/storage | In-batch accesses and evidence | Host access / synchronization finding |
|---|---|---|
| `scalar` (QNI/QNR) | Advection field at `solve_em.F:3085`; update destination at 3154; flow boundary at 3233; mixed/species halos and physical BCs listed above. `module_em.F:1748-1750,1816-1817` implement the updates on device. | No active host element access. |
| `scalar_old` | PD pre-update at `solve_em.F:2067`; PD old halo at 2089; physical BC at 2110; advection source at 3084; `scalar_1` at 3153. First RK update copies current to old (`module_em.F:1748`); final-stage PD adjusts old (`1990-1991`). | No active host element access; persistent allocation is outside these batches (`solve_em.F:181-183,315-327`). |
| `scalar_tend` | Device zeroing occurs in the excluded physics hole (`module_em.F:2125-2130`). PD reads and clears it (`1976-1977`); ordinary update adds it into scratch (`1735,1803`). Scalar relaxation/specification calls are inactive. | No active host element access in batches. |
| `scalar_bxs/bxe/bys/bye`, `scalar_btxs/btxe/btys/btye` | Only potential in-batch scalar uses are the disabled calls at `solve_em.F:3109-3138,5012-5026`. | No reached scalar-array argument/data access in the batches. Pre-batch `zero_bdytend` references at 596-597 are outside scope and guarded by `IF( config_flags%specified .AND. config_flags%constant_bc ) THEN` at 586; `constant_bc` defaults false (`Registry/Registry.EM_COMMON:2983`). |
| `advect_tend` | Declared by `inc/i1_decl.inc:27`; zeroed at `module_em.F:1247`, filled by advection (`module_advect_em.F:3975,4673,8625-8627,8659-8661,8697-8699`), consumed at `module_em.F:1726,1794`. | Device access throughout scalar processing. Subsequent species reuse is ordered on queue 1. |
| `h_tendency`, `z_tendency` | Solve-local arrays (`solve_em.F:150-151`); zeroed at `module_em.F:1248-1249`; passed at `solve_em.F:3087,3159`. Optional advection diagnostic writes require `tenddec` (`module_advect_em.F:8633,8667,8705`), false here. Update diagnostics also require both optional outputs and `tenddec` (`module_em.F:1824-1826`). | No host element access on the scalar path. Scratch remains in scope through the solve-level waits. |
| `wwE`, `wwI` | Non-IEVA `WW_SPLIT` device copy/zero at `module_ieva_em.F:302-311`; `wwE` passed to advection at `module_em.F:1267,1329`. | No host element access. |
| Local `mut_old` | `module_em.F:1192`; use guarded by `ieva` at 1227 and 1341. | Unused here; no allocation-lifetime hazard from a queued scalar call in this branch. |
| Module `rus_tendency`, `rusp_tendency` | Persistent module declarations at `module_em.F:34-35`; device zero/add/update loops at 1712-1754,1780-1821 and 1963-1994. | No host element arithmetic. Every resize/delete has a wait first; details below. |
| Module `as_fqy` | Declared at `module_advect_em.F:124`, managed at 3383-3393. Active nonpolar horizontal-order-5 computation uses register `fq_hi/fq_lo` instead (`3818-3874,3904-3978`). | Descriptor/allocation handling only on active path; a resize waits at 3386. |
| Module `asp_fqx/fqy/fqz/fqxl/fqyl/fqzl/flux_out/ph_low` | Declarations `module_advect_em.F:122-123`; PD flux/degraded-boundary/limiter/tendency kernels detailed below. | No active host element arithmetic. Resizes wait; polar host zero fill is disabled and itself guarded by wait 6936. |
| Automatic `vflux` / `fqx` in ordinary advection | Local declarations `module_advect_em.F:3325,3328`. `vflux` host endpoint zeroing at 4524-4525; active horizontal/vertical kernels use register face fluxes instead. | Two host writes to **host-only, unused-in-active-kernels** `vflux`; no prior wait needed for that array. `fqx` has no active host/device access on the selected order-5 path. |
| Boundary scratch `rbs_rscalar` | Only scalar use would be through inactive `relax_bdy_scalar`; existing moist QV use calls `mass_weight` then `relax_bdytend` (`module_bc_em.F:435,441`). | No additional scalar access. Its resize is protected by wait 424 before delete/deallocate 425-426. |

The RK update array assignments are all inside async(1) compute constructs. The first-stage state-copy/update loop begins at 1740; later-stage loop at 1808; PD update loop at 1982. No extra scalar-only host branch exists in either update routine:

`dyn_em/module_em.F:1740`:

```text
1740:       !$acc parallel loop collapse(3) private(muold_i,munew_i) async(1)
```

`dyn_em/module_em.F:1748-1750`:

```text
1748:         scalar_1(i,k,j,im) = scalar_2(i,k,j,im)
1749:         scalar_2(i,k,j,im) = ((c1(k)*muold_i+c2(k))*scalar_1(i,k,j,im)   &
1750:                              + dt*rus_tendency(i,k,j))/(c1(k)*munew_i+c2(k))
```

`dyn_em/module_em.F:1808`:

```text
1808:       !$acc parallel loop collapse(3) private(muold_i,munew_i) async(1)
```

`dyn_em/module_em.F:1816-1817`:

```text
1816:         scalar_2(i,k,j,im) = ((c1(k)*muold_i+c2(k))*scalar_1(i,k,j,im)   &
1817:                              + dt*rus_tendency(i,k,j))/(c1(k)*munew_i+c2(k))
```

`dyn_em/module_em.F:1972`:

```text
1972:        !$acc parallel loop collapse(3) async(1)
```

`dyn_em/module_em.F:1976-1977`:

```text
1976:            rusp_tendency(i,k,j) = rusp_tendency(i,k,j) + sc_tend(i,k,j,im)
1977:            sc_tend(i,k,j,im) = 0.
```

`dyn_em/module_em.F:1982`:

```text
1982:       !$acc parallel loop collapse(3) private(muold_i,munew_i) async(1)
```

`dyn_em/module_em.F:1990-1991`:

```text
1990:         scalar(i,k,j,im) = ((c1(k)*muold_i+c2(k))*scalar(i,k,j,im)   &
1991:                              + dt*rusp_tendency(i,k,j))/(c1(k)*munew_i+c2(k))
```


The optional diagnostic branch cannot run for the scalar call, even if moist diagnostics exist in another build:

`dyn_em/module_em.F:1824-1826`:

```text
1824:       IF ( PRESENT(advh_t) .AND. PRESENT(advz_t) ) THEN
1825:         IF(tenddec.and.rk_step.eq.config_flags%rk_ord) THEN
1826:           !$acc parallel loop collapse(3) private(munew_i) async(1)
```


Host storage-management statements do occur. Shape inquiries (`ALLOCATED`, `LBOUND`, `UBOUND`, `ANY` over bounds) inspect descriptors/integers, not device-written payloads. New allocations have no prior users. Every deallocation/recreation of a potentially in-use module scratch array is preceded by an unconditional queue-1 wait on that resize branch:

| Source | Host storage affected | Wait line | Host delete/deallocate / new allocation lines |
|---|---|---|---|
| `dyn_em/module_em.F` | `rus_tendency`, RK1 | 1699 | 1700-1701 / 1705 |
| `dyn_em/module_em.F` | `rus_tendency`, later RK | 1767 | 1768-1769 / 1773 |
| `dyn_em/module_em.F` | `rusp_tendency` | 1950 | 1951-1952 / 1956 |
| `dyn_em/module_advect_em.F` | `as_fqy` | 3386 | 3387-3388 / 3392 |
| `dyn_em/module_advect_em.F` | `asp_fqx` | 6830 | 6831-6832 / 6836 |
| `dyn_em/module_advect_em.F` | `asp_fqy` | 6843 | 6844-6845 / 6849 |
| `dyn_em/module_advect_em.F` | `asp_fqz` | 6856 | 6857-6858 / 6862 |
| `dyn_em/module_advect_em.F` | `asp_fqxl` | 6869 | 6870-6871 / 6875 |
| `dyn_em/module_advect_em.F` | `asp_fqyl` | 6882 | 6883-6884 / 6888 |
| `dyn_em/module_advect_em.F` | `asp_fqzl` | 6895 | 6896-6897 / 6901 |
| `dyn_em/module_advect_em.F` | `asp_flux_out` | 6908 | 6909-6910 / 6914 |
| `dyn_em/module_advect_em.F` | `asp_ph_low` | 6921 | 6922-6923 / 6927 |

Representative exact storage-lifetime guards:

`dyn_em/module_em.F:1699-1701`:

```text
1699:             !$acc wait(1)   ! T2: earlier deferred calls may still use the old array
1700:             !$acc exit data delete(rus_tendency)
1701:             DEALLOCATE(rus_tendency)
```

`dyn_em/module_em.F:1950-1952`:

```text
1950:             !$acc wait(1)   ! T2: earlier deferred calls may still use the old array
1951:             !$acc exit data delete(rusp_tendency)
1952:             DEALLOCATE(rusp_tendency)
```

`dyn_em/module_advect_em.F:3386-3388`:

```text
3386:         !$acc wait(1)   ! T2: earlier deferred calls may still use the old array
3387:         !$acc exit data delete(as_fqy)
3388:         DEALLOCATE(as_fqy)
```

`dyn_em/module_advect_em.F:6921-6923`:

```text
6921:          !$acc wait(1)   ! T2: earlier deferred calls may still use the old array
6922:          !$acc exit data delete(asp_ph_low)
6923:          DEALLOCATE(asp_ph_low)
```


The allocation tables concern source statements observed during this audit, not modifications made by the audit.

**Ordinary advection host statements.** At the default orders and specified boundaries, the `adv_gpu` predicate is true (the `open_*` flags are separate from `specified`). Its non-GPU entry wait is therefore skipped:

`dyn_em/module_advect_em.F:3373-3375`:

```text
3373:   adv_gpu = ( horz_order == 5 ) .AND. ( vert_order == 3 ) .AND. .NOT. ( config_flags%polar .OR. &
3374:             config_flags%open_xs .OR. config_flags%open_xe .OR. config_flags%open_ys .OR. config_flags%open_ye )
3375:   IF ( .NOT. adv_gpu ) THEN   ! T2: host-code path; drain queue 1 before host statements
```


Horizontal array work runs in the nonpolar Y and X device loops at 3818 and 3904, including the degraded stencils near physical boundaries. Vertical order 3 uses the device loop at 4649, with scalar register face fluxes `fz_hi/fz_lo`. The only active plain array assignments are these two local initializations:

`dyn_em/module_advect_em.F:3325`:

```text
3325:    REAL , DIMENSION(its:ite, kts:kte) :: vflux
```

`dyn_em/module_advect_em.F:4523-4525`:

```text
4523:       DO i = i_start, i_end
4524:          vflux(i,kts)=0.
4525:          vflux(i,kte)=0.
```

`dyn_em/module_advect_em.F:4649`:

```text
4649:       !$acc parallel loop gang vector collapse(3) private(vel, fz_hi, fz_lo) async(1)
```

`dyn_em/module_advect_em.F:4653-4655`:

```text
4653:         fz_hi = 0.                                   ! face k+1
4654:         IF (k+1 >= kts+2 .AND. k+1 <= ktf-1) THEN
4655:           vel=rom(i,k+1,j)
```

`dyn_em/module_advect_em.F:4663-4665`:

```text
4663:         fz_lo = 0.                                   ! face k
4664:         IF (k >= kts+2 .AND. k <= ktf-1) THEN
4665:           vel=rom(i,k,j)
```

`dyn_em/module_advect_em.F:4673`:

```text
4673:         tendency(i,k,j)=tendency(i,k,j)-rdzw(k)*(fz_hi-fz_lo)
```


There is no preceding queue drain for those two `vflux` writes on the active path. They do not touch scalar data or scratch read/written by the active kernels; `vflux` is not used anywhere in the selected vertical-order-3 branch (`4643-4676`). Consequently they are not blocking host/device conflicts. The entry/midroutine/exit waits for other order/open/polar paths at 3376,4434,4529,4703 are not being used to justify the active-path verdict.

**Positive-definite advection and physical-edge stencils.** Its body has no active plain host array arithmetic. In particular, comments describing the degraded boundary sections as “Host code” at `module_advect_em.F:7299,7454-7455` are stale relative to the actual compute directives. All four degraded Y row cases and the degraded X block run on queue 1:

| PD work | `dyn_em/module_advect_em.F` compute directive(s) | Short data-statement evidence |
|---|---|---|
| Degraded Y rows near both physical boundaries | 7309,7329,7348,7367: `!$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)` | 7317 / 7337 / 7356 / 7375: `asp_fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(...)`; high-order flux writes at 7319,7339,7358,7377 and subtraction at 7322,7341,7360,7380 are in the respective device loops. |
| Degraded X columns near both physical boundaries | 7459: `!$acc parallel loop gang vector private(cr,dx,mu,vel) async(1)` | 7472: `asp_fqxl(i,k,j) = ...`; 7485,7507,7521 are the other low-order writes; 7473,7486,7508,7522 and 7475,7489,7510,7525 write high-order flux/subtraction in the same region. |
| Full-stencil Y/X fluxes | 7397 / 7541: `!$acc parallel loop collapse(3) ... async(1)` | 7406: `asp_fqyl(i,k,j) = ...`; 7550: `asp_fqxl(i,k,j) = ...` |
| Vertical endpoint zeroing, interior fluxes, top/bottom fluxes | 8405 / 8415 / 8434 | 8408-8411: zeroes `asp_fqz/asp_fqzl`; 8424-8429,8443-8445,8452-8454: vertical fluxes. |
| Low-order state / outgoing flux / limiter | 8543 / 8563 / 8588 | 8553: `asp_ph_low(i,k,j) = ...`; 8569: `asp_flux_out(i,k,j) = ...`; 8593: `IF( asp_flux_out(i,k,j) .gt. asp_ph_low(i,k,j) ) THEN` is inside the kernel, not a host read. |
| Z/X/Y tendency accumulation | 8619 / 8652 / 8689 | 8625 / 8659 / 8697: `tendency (i,k,j) = tendency(i,k,j) ...` |

Representative boundary directives and assignments, quoted without relying on those comments:

`dyn_em/module_advect_em.F:7309-7311`:

```text
7309:             !$acc parallel loop gang vector collapse(2) private(cr,dy,mu,vel) async(1)
7310:             DO k=kts,ktf
7311:             DO i = i_start, i_end
```

`dyn_em/module_advect_em.F:7317-7319`:

```text
7317:               asp_fqyl(i,k,j) = mu*(dy/dt)*flux_upwind(field_old(i,k,j-1), field_old(i,k,j  ), cr)
7318: 
7319:               asp_fqy(i,k, j) = 0.5*rv(i,k,j)*          &
```

`dyn_em/module_advect_em.F:7457-7459`:

```text
7457:       IF ( degrade_xs .or. degrade_xe ) THEN
7458: 
7459:       !$acc parallel loop gang vector private(cr,dx,mu,vel) async(1)
```

`dyn_em/module_advect_em.F:7472-7474`:

```text
7472:                 asp_fqxl(i,k,j) = mu*(dx/dt)*flux_upwind(field_old(i-1,k,j), field_old(i,k,j  ), cr)
7473:                 asp_fqx(i,k,j) = 0.5*(ru(i,k,j)) &
7474:                        *(field(i,k,j)+field(i-1,k,j))
```


The surviving synchronous OpenACC data operations at 7389 and 7535 are not plain Fortran host array loops. Their stream ordering is established by the source's queue-1/synchronous-stream mapping, which was checked rather than inferred from the solve comment:

`dyn_em/module_advect_em.F:7389`:

```text
7389:       !$acc update device(asp_fqy,asp_fqyl)
```

`dyn_em/module_advect_em.F:7535`:

```text
7535:       !$acc update device(asp_fqx,asp_fqxl)
```

`main/module_wrf_top.F:242-243`:

```text
242: !$acc wait
243:    CALL acc_set_cuda_stream( 1, acc_get_cuda_stream( acc_async_sync ) )
```


The polar-only plain zero fills `asp_fqx/fqy/fqz/fqxl/fqyl/fqzl(:,:,:)=0.` at 6937-6942 are inactive, and also have an unconditional wait at 6936 before them if that branch is entered. None is an unsynchronized active scalar statement:

`dyn_em/module_advect_em.F:6935-6937`:

```text
6935:     IF (config_flags%polar) THEN
6936:      !$acc wait(1)   ! T2: host zero-fill below; earlier deferred calls may still use asp_*
6937:        asp_fqx(:,:,:)  = 0.
```


Finally, skipped exit waits are real; the result is not based on assuming calls return with completed device work. `rk_update_scalar`, `rk_update_scalar_pd` and `advect_scalar_pd` guard their exits at `module_em.F:1847-1849,2000-2002` and `module_advect_em.F:8720-8722` respectively:

`dyn_em/module_em.F:1847-1849`:

```text
1847: IF ( .NOT. ser_skip_exit_drain ) THEN   ! T2/SER: skipped only inside an explicit batch
1848: !$acc wait(1)
1849: END IF
```

`dyn_em/module_advect_em.F:8720-8722`:

```text
8720:    IF ( .NOT. ser_skip_exit_drain ) THEN   ! T2/SER: skipped only inside an explicit batch
8721:    !$acc wait(1)
8722:    END IF
```


**4. Scalar accesses outside the batches, between them (informational).**

| solve_em.F location | Scalar operation | Does a wait precede it? |
|---|---|---|
| 942-972, scalar actuals at 946 | `first_rk_step_part1(grid,config_flags,...)` reads scalar fields and initializes/accumulates scalar tendencies through physics. | **Yes, T2 drain at 918**, followed by `ser_skip_exit_drain=.FALSE.` at 919. It is outside the requested batch. Scalar tendency zeroing itself drains before return (evidence below). |
| 975-977 | MYNN-conditioned `HALO_EM_SCALAR_E_5.inc` at 976 in the physics hole | **Yes, earlier drain at 918**; if selected, RSL additionally waits before MPI payload exchange. PBL choice was not specified, so this remains explicitly conditional. |
| 980-1006, scalar actuals at 984 | `first_rk_step_part2`; physics tendencies and diff_opt=2 scalar diffusion | **Yes, physics interval began with 918**; deferred exits are disabled. Horizontal/vertical scalar diffusion have unconditional exit waits below. There is no extra solve-level wait immediately before resume at 1008. |
| 3759 to next RK iteration at 775 | Transition between RK-stage batches | **Yes, 3756** before `END DO Runge_Kutta_loop` at 3759. No scalar array statement is added between the completed stage and the next batch start. |
| 4025, QNI/QNR actuals 4143/4145, complete scalar array 4237 | `microphysics_driver`; Thompson consumes/updates QNI/QNR | **Yes, stage-end drain at 3756**. Also `moist_physics_prep_em` called at 3966 has an unconditional exit wait at `module_big_step_utilities_em.F:5985`. No separate `!$acc wait(1)` is written immediately at solve line 4025. The Thompson GPU compute construct inspected is synchronous (no `async`) at `phys/module_mp_thompson.F:1910-1912`. |
| 4333-4338, 4374-4379 | `microphysics_zero_outb/a` on the scalar collection | Both are **inactive at Registry defaults** (`mp_zero_out=0`, `mp_zero_out_all=0`, Registry 2585-2586). If selected, they are plain host clamps in this unbatched interval; no extra wait is present at these solve call sites. The previous RK batch was drained at 3756 and the inspected Thompson GPU loop is synchronous. |
| 4433-4480 | Polar moist filter passes `scalar=scalar` at 4461, but `flag_scalar=0` at 4457 | Inactive (polar false); not a QNI/QNR operation. The scalar-selecting end-of-step filter is later, in the second batch, and is separately listed as inactive. |

Evidence for scalar initialization in the physics hole, and its unconditional drain:

`dyn_em/module_first_rk_step_part1.F:191-193`:

```text
191:          CALL init_zero_tendency ( ru_tendf, rv_tendf, rw_tendf,     &
192:                                    ph_tendf, t_tendf, tke_tend,      &
193:                                    mu_tendf,                         &
```

`dyn_em/module_first_rk_step_part1.F:194`:

```text
194:                                    moist_tend,chem_tend,scalar_tend, &
```

`dyn_em/module_em.F:2125-2127`:

```text
2125:       !$acc parallel loop collapse(4) async(1)
2126:       DO ic=1,n_scalar                       ! make sure first one is zero too
2127:       DO j = jts, jte
```

`dyn_em/module_em.F:2130`:

```text
2130:          scalar_tendf(i,k,j,ic) = 0.
```

`dyn_em/module_em.F:2136-2137`:

```text
2136:    !$acc wait(1)
2137:    ser_skip_exit_drain = .FALSE.   ! SER batch end
```


`first_rk_step_part2` passes scalar/scalar_tend to `calculate_phy_tend` (`392,413`) and scalar_tend to `update_phy_ten` (`801-802`). Its diff_opt=2 guard is at 1023. Vertical diffusion is additionally conditional on `bl_pbl_physics==0` at 1025; with km_opt=4 it uses the explicit `vertical_diffusion_2` at 1064, not the km_opt=5 implicit branch. Horizontal diffusion is called at 1098, with scalar arguments at 1102 and 1110. The scalar leaf calls and unconditional drains are:

`dyn_em/module_first_rk_step_part2.F:801-802`:

```text
801:          CALL update_phy_ten(ph_tendf,t_tendf, ru_tendf, rv_tendf,moist_tend ,&
802:                            scalar_tend, mu_tendf,                           &
```

`dyn_em/module_first_rk_step_part2.F:1023-1025`:

```text
1023:        IF(config_flags%diff_opt .eq. 2) THEN
1024: 
1025:          IF (config_flags%bl_pbl_physics .eq. 0) THEN
```

`dyn_em/module_diffusion_em.F:3328-3330`:

```text
3328:         CALL horizontal_diffusion_s( scalar_tendf(ims,kms,jms,is),     &
3329:                                      config_flags,                     &
3330:                                      scalar(ims,kms,jms,is),           &
```

`dyn_em/module_diffusion_em.F:4549-4551`:

```text
4549: !$acc wait(1)
4550: ! T2: "!$acc end data" removed with its data present
4551: ! T2: duplicate exit drain removed (nothing is queued after the drain above)
```

`dyn_em/module_diffusion_em.F:5022-5024`:

```text
5022:           CALL vertical_diffusion_s( scalar_tendf(ims,kms,jms,im),         &
5023:                                      config_flags, scalar(ims,kms,jms,im), &
5024:                                      xkhv,                                 &
```

`dyn_em/module_diffusion_em.F:5524-5526`:

```text
5524: !$acc wait(1)
5525: !$acc end data
5526: !$acc wait(1)
```


This locates the diff_opt=2 scalar work without moving it into the batch under audit. The differing full-field/base-state treatment of QV in vertical diffusion is likewise in this excluded interval (`module_diffusion_em.F:4916`), not a new in-batch scalar branch.

Microphysics handoff evidence:

`dyn_em/solve_em.F:4143-4145`:

```text
4143:       &        , QNI_CURR=scalar(ims,kms,jms,P_QNI), F_QNI=F_QNI          &
4144:       &        , QNC_CURR=scalar(ims,kms,jms,P_QNC), F_QNC=F_QNC          &
4145:       &        , QNR_CURR=scalar(ims,kms,jms,P_QNR), F_QNR=F_QNR          &
```

`dyn_em/module_big_step_utilities_em.F:5985-5986`:

```text
5985:    !$acc wait(1)
5986:    END SUBROUTINE moist_physics_prep_em
```

`phys/module_microphysics_driver.F:1360-1362`:

```text
1360:                      QG=qg_curr,                         &
1361:                      NI=qni_curr,                        &
1362:                      NR=qnr_curr,                        &
```

`phys/module_mp_thompson.F:1910-1912`:

```text
1910: !$acc parallel loop gang vector &
1911: !$acc& private(i, j, k, islot, lin, pptrain, pptsnow, pptgraul, pptice, &
1912: !$acc&         ygra1, zans1, N0_exp, lam_exp, lamg)
```

`phys/module_mp_thompson.F:1986-1988`:

```text
1986:             ni(i,k,j) = tw_ni1d(islot,k)
1987:             nr(i,k,j) = tw_nr1d(islot,k)
1988:             th(i,k,j) = tw_t1d(islot,k)/pii(i,k,j)
```


The optional zero-out routines really contain host array clamps and no entry wait; representative statements are `phys/module_microphysics_zero_out.F:46,61,69` (zero_outa) and `114,123,132,141` (zero_outb). They are not counted as in-batch blockers:

`Registry/Registry.EM_COMMON:2585-2586`:

```text
2585: rconfig   integer mp_zero_out             namelist,physics	1             0       -      "mp_zero_out"  "microphysics fields set to zero  0=no action taken, 1=all fields but Qv, 2=all fields including Qv"      "flag"
2586: rconfig   integer mp_zero_out_all         namelist,physics	1             0       -      "mp_zero_out_all"  "1= if mp_zero_out>0, then reproduce old behavior of also applying to scalar/chem/tracer"      "flag"
```

`phys/module_microphysics_zero_out.F:46`:

```text
46:                IF ( moist_new(i,k,j,n) .LT. config_flags%mp_zero_out_thresh )  moist_new(i,k,j,n) =0.
```

`phys/module_microphysics_zero_out.F:114`:

```text
114:                moist_new(i,k,j,n) = MAX ( moist_new(i,k,j,n) , 0. )
```


Immediately before the second batch, `moist_physics_finish_em` at solve line 4397 drains unconditionally at `module_big_step_utilities_em.F:6191`; it does not take scalar as an argument. The next scalar payload accesses are the mixed halo at solve line 4748 and physical BC call at 4835 already audited above. Nothing in this report removes the physics-hole or either batch-end wait.

`dyn_em/module_big_step_utilities_em.F:6191-6192`:

```text
6191:    !$acc wait(1)
6192:    END SUBROUTINE moist_physics_finish_em
```

