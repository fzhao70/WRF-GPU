# CONUS 6 km vs ocean 1 km: ordinary-step GPU time attribution (2026-10-11)

Question: why the CONUS 6 km ordinary (non-radiation) step costs ~1.9x more per column-level than the controlled
ocean 1 km case (`case_comparision/PERFORMANCE_APPLICATION_CASES.md`). Method: Nsight Systems traces on 8 A100
(2 nodes, 4x2), one binary for all arms, per-kernel GPU time per ordinary step, grouped by scheme.

## Setup

| item | value | source |
|---|---|---|
| binary | production 6432b880 (the binary of CONUS run 7792233 and of arm A of ocean timing run 7792243) | `bin/SHA256SUMS`, `runs/*/job.log` "binary 6432b880..." |
| arms | ocean 1 km WSM6 (12 min); ocean 1 km with only `mp_physics = 8` (dry inputs, Thompson tables linked, 12 min); CONUS 6 km (7 h, trace starts 170 s after launch) | `infra/prof.pbs`, `infra/prof_thompson.pbs` |
| traces | job 7795008 (ocean + CONUS), job 7795009 (ocean Thompson dry); fault traces job 7795316 | `runs/<job>/<arm>/traces/rank*.sqlite` |
| nsys | fig15 recipe: `--trace=cuda,mpi --mpi-impl=mpich`, every compute rank | `infra/rank_nsys.sh` |
| run setup | case namelist, env (`environment.sh`: Cray MPICH, POOL_THRESHOLD=100), `gpu_bind_pbs.sh`, PALS mpiexec; history only at t=0, restart off | `infra/prof.pbs` |
| deviation | unquilted (`nio_tasks_per_group = 0`, as fig15). Quilted + nsys hung in quilt init (job 7794967, all ranks stopped after `module_io_quilt_old.F 2961`) | `runs/7794967.hung_quilt_nsys/` |
| CONUS window | 256 ordinary steps with 7 acoustic small steps (ns = 4, dt ~28 s, the regime of hours 5+ of the 7-day run); 52 steps with 10 small steps (dt ~40 s) excluded | `runs/7795008/conus/attrib_ss7_stdout.txt` |
| CONUS rank 4 | its sqlite has no kernel table (nsys lost the records); CONUS = ranks 0-3, 5-7 | `runs/7795008/conus/attrib_stdout.txt` |
| normalization | columns per GPU x levels: ocean 124750 x 60, CONUS 113000 x 51 (ns per column-level = ns/cl) | task statement |

Tracing overhead (ordinary step, rsl `Timing for main`, steps < 0.6 s): ocean traced 0.1894 s vs untraced 0.1759 s
(7792243 ocean_A_r1, +7.7 %); CONUS traced 0.265 s (h5-6) vs untraced 0.2511 s (7792233 h5-6, +5.5 %). Traced
ratio CONUS/ocean 1.81, untraced 1.85.

## Result: side-by-side, critical-path rank

The step wall is set by the slowest rank (others wait in MPI). The table uses, per arm, the rank with the largest
ordinary-step kernel time (ocean: rank 4, ocean Thompson: rank 4, CONUS: rank 1). For every column the rows sum
exactly to the wall (identity check in `compare_busiest_stdout.txt`). "Thompson config" = ocean Thompson dry minus
ocean WSM6; "moist + case" = CONUS minus ocean Thompson dry. Source: `compare_table_busiest.md` (`infra/compare.py --busiest`).

| category | ocean WSM6 ms | ocean Thompson dry ms | CONUS ms | ocean WSM6 ns/cl | ocean Thom. dry ns/cl | CONUS ns/cl | CONUS/ocean | share of excess | Thompson config ns/cl | moist+case ns/cl |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| dynamics: acoustic small steps | 43.4 | 44.6 | 27.5 | 5.79 | 5.95 | 4.77 | 0.82 | -5% | +0.16 | -1.19 |
| dynamics: advection (excl. 1740) | 35.6 | 45.7 | 33.3 | 4.75 | 6.11 | 5.78 | 1.22 | 5% | +1.35 | -0.32 |
|   rk_update_scalar_1740 (writes scalar_old) | 0.7 | 17.1 | 12.5 | 0.10 | 2.28 | 2.18 | 22.84 | 10% | +2.19 | -0.10 |
| dynamics: diffusion | 16.0 | 18.5 | 14.8 | 2.14 | 2.47 | 2.56 | 1.20 | 2% | +0.33 | +0.10 |
| dynamics: other RK (excl. 2125) | 23.5 | 31.1 | 19.3 | 3.14 | 4.15 | 3.35 | 1.07 | 1% | +1.01 | -0.80 |
|   init_zero_tendency_2125 (scalar_tendf=0) | 0.1 | 31.5 | 21.7 | 0.01 | 4.21 | 3.77 | 343.89 | 18% | +4.20 | -0.44 |
| dynamics: lateral boundary | 3.9 | 4.1 | 1.9 | 0.52 | 0.54 | 0.32 | 0.62 | -1% | +0.02 | -0.22 |
| halo pack/unpack kernels | 3.4 | 3.9 | 3.6 | 0.46 | 0.53 | 0.62 | 1.35 | 1% | +0.07 | +0.09 |
| microphysics | 18.2 | 19.2 | 68.3 | 2.43 | 2.56 | 11.85 | 4.88 | 46% | +0.14 | +9.28 |
| PBL (YSU) | 7.4 | 7.6 | 5.8 | 0.99 | 1.01 | 1.00 | 1.01 | 0% | +0.02 | -0.01 |
| surface layer | 1.0 | 1.1 | 0.6 | 0.14 | 0.15 | 0.11 | 0.80 | -0% | +0.01 | -0.04 |
| LSM (Noah-MP) | 0.6 | 0.6 | 6.3 | 0.08 | 0.08 | 1.10 | 13.37 | 5% | +0.00 | +1.02 |
| surface driver + physics glue | 6.2 | 6.1 | 4.9 | 0.83 | 0.81 | 0.86 | 1.03 | 0% | -0.02 | +0.05 |
| memcpy/memset (GPU busy, no kernel) | 2.2 | 2.3 | 2.9 | 0.29 | 0.30 | 0.49 | 1.71 | 1% | +0.02 | +0.19 |
| GPU idle in MPI (halo wait + imbalance) | 10.7 | 14.3 | 18.4 | 1.43 | 1.92 | 3.20 | 2.23 | 9% | +0.48 | +1.28 |
| GPU idle, host work/launch/sync | 16.8 | 28.0 | 22.8 | 2.24 | 3.74 | 3.95 | 1.77 | 8% | +1.50 | +0.21 |
| TOTAL ordinary step | 189.6 | 275.5 | 264.6 | 25.33 | 36.81 | 45.91 | 1.81 | 100% | +11.47 | +9.10 |

Excess CONUS - ocean = 20.58 ns/cl: Thompson configuration +11.47 (56 %), moist state + case +9.10 (44 %).

Mean over ranks (same rows; `compare_table.md`): wall identical; microphysics 18.1 / 19.1 / 50.9 ms (CONUS range
39.1-68.3 over ranks); the two fault kernels 0.8 / 46.1 / 13.9 ms (they fault on some ranks only, see below); MPI
wait 12.6 / 18.6 / 57.8 ms. In the mean view the CONUS rank imbalance appears as MPI wait (41 % of the excess).

## Counts per ordinary step (critical-path rank; mean over ranks in `compare_counts.csv`)

| quantity | ocean WSM6 | ocean Thompson dry | CONUS |
|---|---:|---:|---:|
| kernel launches | 2138 | 2087 | 1575 |
| cuStreamSynchronize calls | 298 | 587 | 598 |
| acoustic small steps (1 + ns/2 + ns) | 10 | 10 | 7 |
| advect_scalar_pd / advect_scalar / rk_update_scalar launches | 84 / 45 / 90 | 112 / 57 / 120 | 104 / 57 / 120 |
| GPU idle fraction (mean over ranks) | 14.9 % | 16.6 % | 30.6 % |
| GPU idle fraction (critical-path rank) | 14.5 % | 15.4 % | 15.6 % |
| UVM migration memcpy HtoD / DtoH (MB) | 7.3 / 7.3 | 6.3 / 6.3 | 6.8 / 6.8 |
| peer-to-peer halo memcpy (MB) | 61.8 | 67.4 | 89.3 |

Idle fractions = `idle_ms / wall_ms` from `compare_counts*.csv` and the wall row.

## Findings

1. **Microphysics on a moist state: 46 % of the excess.** Thompson on CONUS costs 68.3 ms on the critical rank
   (11.85 ns/cl) against 19.2 ms dry (2.56 ns/cl) and WSM6 dry 18.2 ms. One kernel,
   `module_mp_thompson_mp_gt_driver_1866_gpu`, 4 launches per step; median per launch 8.2-17.9 ms across CONUS
   ranks vs 5.3 ms dry ocean (`runs/7795008/conus/traces`, per-rank query in this session). The spread across
   ranks (39-68 ms) is the main source of the CONUS MPI wait.
2. **UVM first-touch page faults on solve_em automatic arrays: 28 % of the excess (Thompson configuration).**
   `scalar_tend` and `scalar_old` are automatic arrays of `solve_em` (`dyn_em/solve_em.f90:284-285` in
   `real_case_multires_derecho_build/build.6432b880`), so they are re-allocated every step; `moist_tend`/`moist_old`
   were converted to `ALLOCATABLE, SAVE` (line 293) and do not fault. With `mp_physics = 8`, `num_scalar` > 1 (qni, qnr)
   and the first GPU touches fault: `init_zero_tendency_2125` (zeroes `scalar_tendf`, module_em.f90:2125) and
   `rk_update_scalar_1740` (writes `scalar_1 = scalar_old`, module_em.f90:1740). Kernel time: WSM6 0.1 + 0.7 ms;
   Thompson dry 31.5 + 17.1 ms; CONUS rank 1 21.7 + 12.5 ms. Fault trace (job 7795316, `runs/7795316/uvm_faults.txt`):
   ocean Thompson rank 0 2298 + 1963 GPU faults/step in these two kernels, CONUS rank 1 1853 + 1522, ocean WSM6
   none in them (2356 faults/step total, spread over other kernels at 6 ms/step). Faulting is rank-dependent in
   CONUS (2125: 21-22 ms on ranks 1 and 3, 0.19 ms elsewhere).
3. **Extra scalars + lost RK-stage batching: ~16 % of the excess (Thompson configuration).** With qni, qnr,
   `num_3d_s >= PARAM_FIRST_SCALAR` sets `t2_batch = .false.` (`dyn_em/solve_em.F:622-634`): cuStreamSynchronize
   298 -> 587 per step and host idle 16.8 -> 28.0 ms (ocean). Scalar advection launches +33 %, advection excl. 1740
   +10.1 ms, other RK +7.6 ms, diffusion +2.5 ms on the ocean grid; in CONUS (critical rank) these rows sum to
   +3.37 ns/cl over ocean WSM6.
4. Smaller terms: LSM 0.6 -> 6.3 ms (Noah-MP on land, 5 %); MPI wait on the critical rank +1.77 ns/cl (9 %);
   acoustic steps are cheaper in CONUS (7 vs 10 small steps, -5 %). No extra memcpy or UVM migration traffic in
   CONUS (memcpy rows 2.2-2.9 ms). Not measured here: radiation steps (traced: ocean WSM6 1.38 s, ocean Thompson
   dry 1.85 s, CONUS 1.05 s; `residency_supported` requires `mp_physics == 6`, phys/module_radiation_driver.F:1351).

## Files

- Tables: `compare_table_busiest.md|csv`, `compare_table.md|csv`, `compare_counts_busiest.csv`, `compare_counts.csv`
- Per-arm attribution: `runs/7795008/ocean/attrib/`, `runs/7795009/ocean_thompson/attrib/`,
  `runs/7795008/conus/attrib_ss7/` (categories.csv, kernels_top.csv, gaps_top.csv, steps_rank*.csv, summary.json)
- Scripts: `infra/attrib_nsys.py` (Codex-written; checked against the fig15 numbers of trace 7708773: wall 211.99,
  kernel 162.10, MPI 16.79, host 30.26 ms for steps 6..25; radiation-step rule changed by hand to
  rrtmg_/mcica_/module_ra_ only, original in `infra/attrib_nsys.codex_v1.py`), `infra/compare.py`, `infra/uvm_faults.py`
- Failed attempts kept: `runs/7794960.failed_no_WRF_PPN`, `runs/7794967.hung_quilt_nsys`,
  `runs/7795259.failed_partial_mpi_trace` (nsys MPI tracing on a subset of ranks aborts MPI collectives),
  `runs/7795290.failed_wrapper_not_executable`
