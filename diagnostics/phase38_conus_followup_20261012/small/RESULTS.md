# Phase 38 small: per-step CPU page faults on small managed arrays (2026-10-12)

Goal: remove the ordinary-step CPU page faults listed in `../uvm/RESULTS.md` (trace 7803208, production 54f923a7)
without changing results (wrfout byte identity vs production on every gate arm + repeat identity).

## Verdict

**Candidate = track V3** (`tracks/V3`, wrf.exe sha256 `66bc1cc7258149ed...`) = S1 minus the cal_deform_and_div
cft1/cft2 change. Byte identical to production 54f923a7 on all 7 gate cases and on the 3 A/B cases, repeat identical.
Ordinary-step CPU faults -39 % (ocean 63.4 -> 38.9/step) / -45 % (CONUS 62.2 -> 34.5/step); ordinary step median
-1.4 % (ocean 1 km, CONUS 6 km), -1.7 % (coast 1 km). Not installed.

S1 (all changes, sha `ea81f95c...`) is **not** byte identical (all gate arms differ from step 1); the cause is the
in-kernel cft1/cft2 computation in `cal_deform_and_div`, which is DROPPED.

## Changes (source = production `real_case_multires_derecho_build/build/WRFV4.8.0`, diffs verified)

| # | change | file | status |
|---|---|---|---|
| 1 | `NoahmpDriverPrepareOcean`: from step 2, when NoahmpIO is device resident, XICE test + sea-ice SH2O/LAI stores in one device loop (`reduction(+:nice)` sets ICE) | `phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90:141-169` | kept |
| 2 | `w_damp`: CFL max-reduction into local scalars, copied to the dummies on the host after `wait(1)` | `dyn_em/module_big_step_utilities_em.F:2734, 2841-2881` | kept |
| 3a | `phy_prep`/`phy_prep_part2`: kernels read `c1h/c2h` directly (local `c1/c2` copies removed) | `module_big_step_utilities_em.F:5150-5772` | kept |
| 3b | `cal_deform_and_div`: `cft2 = -0.5*dnw(ktes1)/dn(ktes1)`, `cft1 = 1-cft2` computed inside the 4 kernels | `dyn_em/module_diffusion_em.F:171-645` | **DROPPED** (changes results) |
| 3c | `lbc_fcx_gcx`: values computed on the host into stack buffers (same expressions), stored to fcx/gcx by a device kernel | `dyn_em/module_bc_em.F:1364-1396` | kept |
| 3d | `advect_u`/`advect_scalar`: vflux edge zeroing skipped when `vert_order == 3` | `dyn_em/module_advect_em.F:1467-1474, 4527-4534` | kept |
| 4 | `compute_diff_metrics`: north/south `zy` row zeroing as `async(1)` kernels (replaces `wait(1)` + host loops) | `module_diffusion_em.F:7880-7905` | kept |

## Builds (`infra/build.pbs`, logs `tracks/<T>/logs/build.<job>/`)

| track | job | sha256 (16) | content |
|---|---|---|---|
| S1 | 7803949 | - | failed: `NVFORTRAN-S-0155 DO loop expected after loop collapse()` (module_diffusion_em, 3b first version) |
| S1 | 7804105 | ea81f95c3c1dda74 | all changes (compile rc=0, 229 s; the job had not ended, it was still running) |
| V1 | 7804333 | 7e17c7cc92e72807 | S1 minus 3d (production module_advect_em.F) |
| V2 | 7804334 | 9b7b136c8284bab3 | S1 minus 3c (production module_bc_em.F) |
| V3 | 7804335 | 66bc1cc7258149ed | S1 minus 3b (diff vs production in module_diffusion_em.F = zy hunk only) |
| V4 | 7804336 | 13c2e403e76235d9 | S1 minus 3a (diff vs production in module_big_step_utilities_em.F = w_damp hunks only) |

Base = `bin_base/wrf.exe` = production 54f923a7 copy.

## Gates (wrfout byte identity, `cmp` per file; md5 = md5 of the wrfout file)

Gate5: 5 km, 4 A100, 3 steps, history every step (`infra/gate.pbs`). WUS: 10 steps, history every step
(`infra/gate_wus.pbs`; wus45 2 GPUs with the sea-ice tile, wus9 4 GPUs).

| arm | base md5 | S1 (7804213 / 7804214) | V3 (7804442 / 7804443) |
|---|---|---|---|
| ocean (5 km) | b8d7e08daa8d | 0ddb14e8ca18 DIFF | b8d7e08daa8d identical; rep identical |
| coast (5 km) | 1766998b9574 | 9de9d22718bd DIFF; rep identical | 1766998b9574 identical; rep identical |
| glac | b32eaba4f87f | 660fd93a4e3a DIFF | identical |
| thom (mp=8) | e043948fe0fd | 9da238a7a881 DIFF | identical |
| noah (sf=2) | 6b7ad8158297 | b709a8090c5d DIFF | identical |
| wus45 (sea ice) | 5ce11479b4fc | dc8a786e956c DIFF; rep identical | 5ce11479b4fc identical; rep identical |
| wus9 | a3251c3a352a | d17e83a596da DIFF | a3251c3a352a identical; rep identical |

Base md5s are equal in both gate jobs of each kind (base repeat identity across jobs). S1 ocean diff: 24 variables,
U/V/W/PH/T/MU/P/QVAPOR from frame 1 (first step), max |dP| 3.2 Pa (netCDF4 field compare, 5 km gate 7804213).

Bisect (gate 7804394, ocean 5 km, one job): S1 0ddb14e8ca18, V1 0ddb14e8ca18, V2 0ddb14e8ca18, V4 0ddb14e8ca18
(all DIFF), **V3 b8d7e08daa8d = base**. Only reverting 3b restores identity; 3b alone is responsible.

## Timing + md5, 8 A100 (2 nodes, 4x2, quilted), untraced (`infra/ab.pbs`, `runs/<job>/results.txt`)

Ordinary-step median (s), 147 steps per pass after 3 dropped; wrfout md5 set per pass.

| case | base (passes) | V3 (passes) | change | base spread | md5 base / V3 |
|---|---|---|---|---|---|
| ocean 1 km 20 min | 0.17567, 0.17606 | 0.17339, 0.17332 | **-1.43 %** | 0.22 % | 2f854bc93700 / 2f854bc93700 |
| coast 1 km 20 min | 0.18358 | 0.18057, 0.18052 | **-1.65 %** | (1 pass) | f68b1ba9ee3e / f68b1ba9ee3e |
| CONUS 6 km 2 h | 0.20774, 0.20842 | 0.20513, 0.20532 | **-1.37 %** | 0.33 % | f2b053fee22b / f2b053fee22b |

Mean step: ocean 0.19954 -> 0.19709 (-1.23 %), coast -1.40 %, CONUS 0.32005 -> 0.31856 (-0.46 %; radiation steps
unchanged, 1.514 s). Job 7804448. S1 for reference (job 7804215, md5 differ from base): ocean 0.17546 -> 0.17264,
CONUS 0.20732 -> 0.20534.

## CPU page faults (nsys `--cuda-um-cpu-page-faults`, `infra/prof_uvm.pbs` + `infra/analyze.pbs`)

Baseline = `../uvm/runs/7803208` (production). V3 trace **7804445** (analysis 7804567); S1 trace 7804216
(analysis 7804338). Ordinary steps, faults/step, mean over 8 ranks (`uvm_runs/<job>/<case>/uvm/faults_by_line.csv`,
`summary_by_type.csv`).

| quantity | ocean base | ocean V3 | CONUS base | CONUS V3 |
|---|---:|---:|---:|---:|
| all CPU faults / ordinary step | 63.4 | **38.9** | 62.2 | **34.5** |
| fault-containing kernel-idle (no MPI), ms / step | 5.92 | 3.55 | 7.90 | 3.31 |
| UVM DtoH copies / step | 138 | 93 | 120 | 83 |
| radiation step faults | 152 | 134 | 886 | 861 |

Targeted lines (base -> V3, ocean / CONUS):

| line | ocean | CONUS |
|---|---|---|
| NoahmpDriverPrepareOcean :176 (1) | 5.38 -> 0 | 5.00 -> 0 |
| libc memcpy before NoahmpGpuRun (1, side effect) | 0 -> 0 | 1.84 -> 0.25 |
| solve_em :1172 CFL (2) | 3.00 -> 0 | 5.02 -> 0 |
| w_damp :2771-2773 (2) | 0.02 -> 0.02 | 2.24 -> 2.26 (now at the host zeroing `max_vert_cfl = 0.`, .f90:2772) |
| phy_prep :4978 + phy_prep_part2 :5265 (3a) | 3.91 -> 0 | 4.04 -> 0 |
| cal_deform_and_div :171 (3b, dropped) | 1.00 -> 1.00 | 1.00 -> 1.00 |
| lbc_fcx_gcx :1373 (3c) | 1.00 -> 0.13 (pgf90_trima before the new kernel) | 1.00 -> 0.63 (MPI memcpy before the new kernel) |
| advect_u :1358-9 + advect_scalar :4417-8 (3d) | 5.06 -> 0 | 2.69 -> 0 |
| advect_v :2949-50 (not changed; fault moved here) | 0 -> 2.04 | 0 -> 2.00 |
| compute_diff_metrics mset4/mset16 (4) | 6.60 -> 0 | 9.02 -> 0 |

## Open items (not done)

- advect_v (and advect_w if it has the same edge loop): the vflux edge zeroing now takes the fault that advect_u
  used to take (2/step); the same `vert_order == 3` skip there would remove it (needs rebuild + gates).
- w_damp: the host `max_vert_cfl = 0.` / `max_horiz_cfl = 0.` before the kernel still faults in CONUS (~1.9/step);
  the dummies share a managed page with device data.
- 3b: a host-side cft1/cft2 that avoids the managed dnw/dn read (e.g. a host copy of dnw/dn) was not tried.
- Install: not done (V3 is a track only).

## Files

- Tracks: `tracks/{S1,V1,V2,V3,V4}/tree/WRFV4.8.0`, binaries `tracks/*/bin/{wrf.exe,SHA256SUMS,build.ok}`
- Specs: `specs/gate5.txt`, `specs/gatewus.txt` (S1), `specs/bisect1.txt`, `specs/gate5_v3.txt`, `specs/gatewus_v3.txt`
- Gates: `gates/{7804213,7804214,7804394,7804442,7804443}/`; A/B `runs/{7804215,7804448}/results.txt`;
  fault traces `uvm_runs/{7804216,7804445}/`
- `infra/ab.pbs`: label V3 added to the BIN map (otherwise unchanged)
