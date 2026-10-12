# CONUS fix tracks F1 / F1F2 (2026-10-12)

Verdict: **F1 and F1+F2 PASS all gates** (wrfout byte identical to unpatched 6432b880 in 3 cases; repeats
identical). Untraced, same 2-node allocation: CONUS ordinary-step median **-16.1 % (F1) / -17.7 % (F1+F2)**,
mean step -14.0 % / -14.7 %; ocean Thompson dry median -20.1 % / -21.0 %; ocean WSM6 unchanged. Not installed,
not committed. Origin: `../RESULTS.md` finding 2 (UVM first-touch faults) and finding 3 (lost RK-stage batching).

## Changes (source: copies of `real_case_multires_derecho_build/build.6432b880/WRFV4.8.0`)

| track | file | patch | edit (Codex, diff checked by hand) | binary | build job |
|---|---|---|---|---|---|
| F1 | dyn_em/solve_em.F | `F1.patch` (+62 lines) | `#define I1_PERSIST_scalar/_tracer/_chem` before `i1_decl.inc`; scalar/tracer/chem `_tend`/`_old` as `REAL, ALLOCATABLE, DIMENSION(:,:,:,:), SAVE`; allocate once, re-allocate on a bounds change: the same code and guards (`NO_I1_OLD`) as moist_tend/moist_old in commit 0a21299ed (phase 20 B11). No `!$acc` added (moist has none; managed memory). dfi_* left automatic. | `F1/bin/wrf.exe` 67cd0dd2 | 7795457 |
| F1F2 | dyn_em/solve_em.F | F1 + `F2.patch` (+4 lines) | `t2_batch` term `num_3d_s < PARAM_FIRST_SCALAR` becomes `( num_3d_s < PARAM_FIRST_SCALAR .OR. ( mp_physics == THOMPSON .AND. .NOT. have_bcs_scalar .AND. .NOT. nested ) )`; chem/tracer exclusions unchanged | `F1F2/bin/wrf.exe` b4759b1e | 7795546 |

Builds: `infra/build.pbs` (copy of the phase-23 track recipe, `-j 1`, develop queue, premium; writes only
`tracks/<T>/bin`). Recompiled objects: solve_em.o plus its make dependents module_first_rk_step_part1.o,
module_cumulus_driver.o, module_madwrf.o (sources unchanged).

## F2 audit

`F2_audit.md` (Codex, read-only static audit of the batched regions of solve_em.F and every routine on the
scalar path; verdict **CLEAN** for Thompson qni/qnr with specified boundaries). Points I checked in the source:
`flow_dep_bdy` scalar boundary loops are `!$acc parallel loop ... async(1)` (share/module_bc.F:2518 etc.);
`rk_scalar_tend` with `moist_step = .false.` takes the same advection/diffusion branches as the moist call (the only
`moist_step` branches are the cumulus RQVFTEN set_tend and `vertical_diffusion_mp` with bl_pbl_physics = 0, both
inactive); `relax_bdy_scalar`/`spec_bdy_scalar` and `bound_qna`/`flow_dep_bdy_qnn` are not reached for qni/qnr
(have_bcs_scalar false). The gate is restricted to that audited case (Thompson, no have_bcs_scalar, not nested).

## Gates (job 7795554, nodes deg0007+deg0019, untraced, quilted 1 I/O server per node as production)

Byte identity = equal md5 of every wrfout file (`runs/7795554/<case>_<arm>_r<n>/wrfout.md5`); all 17 passes rc=0
with SUCCESS COMPLETE.

| case | run | history | md5 (all arms, all repeats) | runs | result |
|---|---|---|---|---|---|
| ocean 1 km WSM6 | 20 min | 0, 20 min | 1 distinct (2f854bc9...) | base, F1 x2, F1F2 x2 | PASS (a), (b) |
| ocean 1 km mp_physics = 8 (dry) | 20 min | 0, 20 min | 1 distinct (afd5d31f...) | base x2, F1 x2, F1F2 x2 | PASS (a), (b) |
| CONUS 6 km | 2 h | 0, 1, 2 h | 1 distinct (f2b053fe...) | base x2, F1 x2, F1F2 x2 | PASS (a), (b) |

## Timing A/B (same allocation, palindrome base F1 F1F2 F1F2 F1 base; mean of the 2 repeats)

From rsl.error.0000 `Timing for main`, first 3 steps dropped, ordinary = steps < 3 x median (`runs/7795554/results.txt`).

| case | arm | ordinary median (s) | change | mean step (s) | change | radiation step (s) |
|---|---|---:|---:|---:|---:|---:|
| ocean Thompson dry | base | 0.24712 | | 0.28384 | | 1.762 |
| | F1 | 0.19754 | -20.1 % | 0.22878 | -19.4 % | 1.714 |
| | F1F2 | 0.19524 | -21.0 % | 0.22650 | -20.2 % | 1.713 |
| CONUS 6 km (h 0-2, dt 48 s) | base | 0.25211 | | 0.37546 | | 1.565 |
| | F1 | 0.21143 | -16.1 % | 0.32285 | -14.0 % | 1.517 |
| | F1F2 | 0.20754 | -17.7 % | 0.32008 | -14.7 % | 1.514 |
| ocean WSM6 (control) | base / F1 / F1F2 | 0.17567 / 0.17565 / 0.17557 | 0.0 % | 0.19925 / 0.19929 / 0.19916 | 0.0 % | 1.32 |

Repeat spread is <= 0.5 % of each value (e.g. CONUS F1 median 0.21092 / 0.21193).

## Mechanism check (traced, job 7795555, ocean Thompson dry, 8 ranks, fig15 recipe; `runs/7795555/*/attrib/`)

| arm | wall ms/step | init_zero_tendency_2125 ms | rk_update_scalar_1740 ms | cuStreamSynchronize/step | host idle ms |
|---|---:|---:|---:|---:|---:|
| base (job 7795009) | 275.5 | 29.65 | 16.49 | 586 | 27.3 |
| F1 | 212.8 | 0.24 | 0.95 | 586 | 25.6 |
| F1F2 | 209.9 | 0.24 | 0.95 | 306 | 21.6 |

F1 removes the two faulting kernels' cost; F2 halves the stream syncs (586 -> 306, ocean WSM6 has 298).

## Not done

7-day gates (ocean 43/43, coastal 37/37) and the CONUS steady regime (dt ~28 s, 7 small steps) timing were not
run; the 2-h CONUS window is the dt 48 s regime. Production install needs the usual build_a100.pbs path.
