# Phase 60 stage 5 gates: integrated CFBM device binary vs the host reference

2026-12-16. Worktree `phase60_wt`, nothing committed. Case = stage 1 `lc` (Lambert-patched hill, `namelist.input` +
`namelist.cfbm` of `stage1_case/`), ifire=1, dt 0.5 s, history and fire_output every 60 s.
Paths are relative to this folder (`stage5_integration/gates/`) unless absolute.

## Run length
Ignition line from 120 s (namelist.cfbm); first burning cells at 250.5 s (stage 1). Chosen: **420 s = 840 steps**:
frames 0-240 s before heat release, 300/360/420 s after (about 170 s of spread). It compares frame by frame with
the first 8 wrfout / 7 fire_output frames of the 600 s references. Timings are means of steps 4-840 for every run
(references recomputed over the same steps).

## Infrastructure
- `run_gates.pbs`: copy of `stage1_case/infra/run_stage1.pbs`. Added BIN `dev` (`../build_dev/bin/wrf.exe`, sha256
  7cb0d669...) and `fix` (`build_fix/bin/wrf.exe`, 58833914...), field 7 = selectors (`HOST`, `LS`, `PHYS`,
  `COUPLING`, '+'-joined), field 8 = extras (`OUT1` fire_output every 1 s, `DEVEL` devel_opt=1/output_level=1 for
  grad_norm_ls/reinit, `NSYS` rank-0 nsys via `rank_nsys.sh`). The variables are exported inside the `bash -c` after
  `environment.sh`; PALS mpiexec propagates them. Each run writes `env_sel.txt` and `selectors.txt` (the
  `CFBM: ... runs on` lines of all `rsl.out.*`, counted): every run shows the expected path on every rank (1/1, 4/4).
- `cmp_gate.py A B`: every common wrfout / fire_output frame, every variable: bit identical or ndiff, max ULP,
  max rel, max abs, NaN counts. `fire_series.py A B`: burning cells, fire area, total heat flux, max fgrnhfx,
  front-advance rate (lower bound of max ROS from lfn; CFBM writes no ROS field) per frame, plus rsl Print_summary per
  step. `lfn_where.py`: location of lfn differences. `cfbm_span.py`: CFBM step attribution from an nsys sqlite.
- `build_fix.pbs`: incremental rebuild (cp -a of `build_dev/WRF` into `build_fix/WRF`, changed file copied, `compile
  -j 1 em_real`, no clean/configure). `build_dev/` only read.

## Run table
| Job | Run dir | Binary | Selectors | Length | Result | mean s/step |
|---|---|---|---|---|---|---|
| 8556840 | runs/8556840/H | dev | WRF_CFBM_HOST | 420 s | OK | 2.96881 |
| 8556841 | runs/8556841/D, D2 | dev | none | 420 s | OK, OK | 0.11860, 0.11953 |
| 8556842 | runs/8556842/hLS, hPHYS, hCOUP | dev | _LS / _PHYS / _COUPLING | 420 s | OK x3 | 0.12826, 0.13607, 2.94715 |
| 8556903 | runs/8556903/dD, dL | dev | none / _LS | 12 s, OUT1+DEVEL | OK | (diagnostic) |
| 8556941 | logs/build_fix.8556941 | build of `fix` | - | - | compile rc 0 (post steps by hand, below) | - |
| 8557038 | runs/8557038/dDf, Df, Df2, hLSf, hPHYSf | fix | none, none, none, _LS, _PHYS | 12 s, 420 s x4 | OK x5 | Df 0.11681, Df2 0.11681, hLSf 0.12854, hPHYSf 0.13332 |
| 8557039 | runs/8557039/Df4, Df4b, hLSf4 | fix | none, none, _LS | 420 s, 4 GPU | OK x3 | 0.06589, 0.06620, 0.06876 |
| 8557140 | runs/8557140/nsysD | fix | none, NSYS (delay 70 s, 15 s window) | 420 s | trace OK; rc 143 = nsys ends the app after the window (expected) | (traced) |
References (stage 1, read only): R1 `stage1_case/runs/8556010/r1` (build_on, host, 1 GPU), fire-off `.../8556010/offlc_on`,
R3 `stage1_case/runs/8556898/r3` (build_on, host, 4 GPU), fire-off 4 GPU `.../8556898/offlc_g4`.
8 jobs in total (7 run, 1 build).

## Gate H: build_dev + WRF_CFBM_HOST=1 vs R1 — PASS
`cmp_R1_vs_H.txt`, `bytes_R1_vs_H.txt`: all 8 wrfout frames and all 7 fire_output files are **byte identical files**
(cmp), every variable bit identical. The host path is unchanged by the stage 2-5 edits.
(The fix below touches only `Extrapol_var_at_bdys_d`, a device routine called only on the device level-set path;
hLSf (fix) gives the same wrfout md5 set 952ae0ecf0e9 as hLS (dev). H was not rerun on the fix binary.)

## Gate D (first pass, build_dev): FAILED beyond expectation -> defect found
`cmp_R1_vs_D.txt`. Atmosphere bit identical 0-240 s; fz0, fire_t2, fire_q2, fire_psfc, fire_rain bit identical in
every frame; uf/vf <= 2 ULP before ignition (as expected). But **lfn differed before ignition by up to 3422 m (33 %)**:
60 s: 4458 points, all within 5 cells of the domain edge (`lfn_where.py`); host lfn = 10300 (constant initial field),
device 6881 at i=1, 9635 at i=2, decaying inward, on all four edges. Not a ULP effect.

### Bisection (per-group selectors, `cmp_R1_vs_hLS.txt`, `cmp_R1_vs_hPHYS.txt`)
- level set on the host (hLS): lfn bit identical at 60 and 120 s, <= 8 ULP at 180/240 s -> the defect is in the
  **level-set group**.
- physics on the host (hPHYS): same edge error as D -> not physics.
Per-step diagnostic (dD vs dL, fire_output every 1 s with grad_norm_ls/grad_norm_reinit): already at t = 1 s the
device grad_norm is about 820 at the edge cells (a jump of ~10300 m over one 12.5 m cell = ghost value 0) in the
runs j = 32-129, 160-257, 288-385 at i = 1 (and 33-128, 161-256, 289-384 on the other three edges); the first 31 and
last 27 cells of each edge were correct. That is lanes 0-31 of each 128-iteration chunk executed, lanes 32-127 not.

### Cause (statement)
`phys/fire_behavior/physics/level_set_mod.F90`, `Extrapol_var_at_bdys_d`: one `!$acc parallel` region with four
strip loops and the corner loop. nvfortran gave the strips `loop gang, vector(128)` and the 4-trip corner loop
`vector(32)` (`../nowarn/level_set_mod.nowarn.log` lines 10-14), and launched the region with 32 threads per gang,
so each vector(128) strip loop ran only lanes 0-31 of every 128 iterations. The other ghost cells kept 0 (never
written), the ENO/viscosity terms at the edge saw a jump of the full lfn value, and the level set and the reinit
eroded lfn from all four boundaries. It is the only multi-loop `!$acc parallel` (non-`parallel loop`) construct in
the CFBM port (grep of phys/fire_behavior and module_first_rk_step_part1.F).
Effect on the gate run: none on the fire or the atmosphere within 420 s (D and Df have the same wrfout md5 set
4040c73d3046: the edge erosion stayed ~2 km from the fire); it would have ignited the domain edges in a longer run
(10300 -> 6878 m in the first 60 s).

### Fix (smallest change)
`!$acc parallel default(present) async(1)` -> `!$acc parallel default(present) async(1) vector_length(128)` (+ 3
comment lines). Rebuilt incrementally into `build_fix/` (job 8556941: rc 0, recompiled level_set_mod and its 7
dependents, 22 accelerator regions, 0 NVFORTRAN-W/S/F, state_mod symbols 557, ldd clean; the script stopped on a
`grep | head` pipefail after the compile, the remaining checks and the copy to `build_fix/bin` were run by hand with
the same commands, `logs/build_fix.8556941/post_by_hand.log`; script fixed). -Minfo now: all five loops
`vector(128)`. Recompiled without `-w` on the login node (`nowarn_fix/level_set_mod.nowarn.log`): rc 0, 22 regions,
0 warnings.
Check: dDf vs dL (1 s output, 12 s, grad norms included): **all 12 fire_output files bit identical** (device level set
= host level set when the inputs are identical).

## Gate D (fix binary): Df vs H — PASS (within expectation)
`cmp_H_vs_Df.txt` (identical to `cmp_R1_vs_Df.txt`).
- wrfout 0, 60, 120, 180, 240 s: all 173 variables bit identical.
- fire_output before heat release: fz0, fire_t2, fire_q2, fire_psfc, fire_rain, zsf, nfuel_cat, fire_area, fgrn*,
  fuel_frac* bit identical. uf/vf: 60 s 275/386 points, 120 s 129/124, 180 s 124/128, 240 s 180/214, max 2 ULP
  (max rel 1.3e-7). lfn: 60/120 s bit identical; 180 s 155 points max 2 ULP; 240 s 273 points max 8 ULP (rel 8.4e-7).
- After heat release (fire grid, ndiff / max ULP / max rel):

| var | 300 s | 360 s | 420 s |
|---|---|---|---|
| lfn | 15108 / 13 / 8.0e-7 | 24178 / 29 / 1.8e-6 | 27907 / 288 / 1.9e-5 |
| fire_area | 42 / 2 / 1.8e-7 | 78 / 1724 / 2.0e-4 | 81 / 31 / 2.1e-6 |
| fuel_frac | 61 / 4 / 4.4e-7 | 80 / 722 / 5.4e-5 | 79 / 19 / 2.1e-6 |
| fgrnhfx | 79 / 206 / 1.3e-5 | 85 / 1876 / 1.8e-4 | 86 / 453 / 3.2e-5 |
| fgrnqfx, fuel_frac_burnt_dt, emis_smoke | ~80 / 140-164 / 1.3e-5 | 85 / 2541-2990 / 1.8e-4 | 86 / 377-443 / 3.2e-5 |
| uf | 169048 / 749 / 5.9e-5 | 169083 / 778 / 6.1e-5 | 169127 / 771 / 5.9e-5 |
| vf | 169740 / sign flips near 0 / max abs 7.6e-5 m/s | 169741 / max abs 6.2e-5 | 169738 / max abs 5.5e-5 |

- wrfout after heat release (300 / 420 s): U max rel 1.7e-4 / 1.8e-4 (max abs 5.1e-4 / 5.5e-4 m/s), THM 5.9e-4 /
  4.2e-3 (max abs 4.2e-5 / 8.9e-5 K), MU 208 / 332 ULP, QVAPOR 27 / 87 ULP, GRNHFX 21-22 points, 179 / 384 ULP (rel
  1.2e-5 / 3.0e-5), RTHFRTEN ~2000 points, 253 / 554 ULP (rel 2.0e-5 / 4.1e-5); V, W, fire_smoke, AOD5502D_SMOKE
  have near-zero values with sign flips (max abs: V 6.4e-4 m/s, W 3.2e-4 m/s, fire_smoke 2.7e-9 / 1.4e-8).
  No NaN anywhere. This is growth after heat release from the expected sources (libm pow/exp/log, FMA placement).
- Fire behaviour (`fire_H_vs_Df.txt`; same as `fire_R1_vs_Df.txt`):

| t (s) | burning cells H / D | fire area H / D (m2) | rel | total heat flux H / D (W) | rel | max fgrnhfx H / D | front advance H / D (m/s) |
|---|---|---|---|---|---|---|---|
| 60-240 | 0 / 0 | 0 / 0 | 0 | 0 / 0 | 0 | 0 / 0 | 0 / 0 |
| 300 | 160 / 160 | 1.67547e4 / 1.67547e4 | 2.8e-9 | 4.11484e8 / 4.11483e8 | 4.5e-7 | 2.322e4 / 2.322e4 | 0.0290 / 0.0290 |
| 360 | 164 / 164 | 2.40869e4 / 2.40869e4 | 4.7e-9 | 3.25878e8 / 3.25877e8 | 3.1e-6 | 2.121e4 / 2.121e4 | 0.0129 / 0.0129 |
| 420 | 164 / 164 | 3.16731e4 / 3.16731e4 | 6.5e-8 | 3.42393e8 / 3.42391e8 | 4.9e-6 | 3.119e4 / 3.119e4 | 0 / 0 |

  Burned area agrees to 7 digits, total heat flux to 5-6 digits (policy: 4). rsl Print_summary (3 printed digits):
  3 of 840 steps differ in the last printed digit (first at 335.5 s).
- Per group (fix binary): physics host vs device (`cmp_hPHYSf_vs_Df.txt`): wrfout bit identical, fire_output bit
  identical except lfn in 11-21 points, <= 8 ULP (ignition statements). Level set host vs device (`cmp_hLSf_vs_Df.txt`):
  bit identical to 120 s, lfn <= 2 ULP at 180/240 s, then the same growth as D. Coupling host vs device (dev
  binaries, `cmp_D_vs_hCOUP.txt`): before ignition only uf/vf differ (and lfn from 240 s); the five 2-D inputs bit
  identical, as the coupling report expected.

## Gate D2: repeat identity — PASS
D vs D2 (dev) and Df vs Df2 (fix): all wrfout and fire_output variables bit identical and all files byte identical
(`cmp_D_vs_D2.txt`, `cmp_Df_vs_Df2.txt`; cmp of every file). Df4 vs Df4b (4 GPU) bit identical as well.

## Gate M: 4 GPUs (2x2) — PASS
- Device 4 GPU vs device 1 GPU (Df4 vs Df): every variable of every wrfout and fire_output frame **bit identical**
  (files differ only in the NTASKS_X/Y/TOTAL attributes).
- Host 4 GPU vs host 1 GPU (R3 vs R1, 600 s): bit identical in all 11 + 10 frames.
- Device 4 GPU vs host 4 GPU (R3 vs Df4): the report is identical line for line to R1 vs Df (`cmp_R3_vs_Df4.txt`).
- Level set host vs device at 4 GPU (hLSf4 vs Df4): same pattern as at 1 GPU (bit identical to 120 s).
CFBM's own halo/decomposition code (host) gives decomposition-independent results on this case for both paths.

## Gate T: timing, 1 A100, mean s/step over steps 4-840
| Configuration | Run | s/step | CFBM cost vs fire off |
|---|---|---|---|
| fire off (ifire=0, build_on) | offlc_on | 0.03537 | - |
| host CFBM (build_dev, WRF_CFBM_HOST=1) | H | 2.96881 | 2.933 |
| host CFBM (build_on reference) | R1 | 2.96517 | 2.930 |
| **device CFBM (fix)** | Df | **0.11681** | 0.0814 (36x less) |
| device, level set on host | hLSf | 0.12854 | 0.0932 |
| device, physics on host | hPHYSf | 0.13332 | 0.0980 |
| device, coupling on host (dev binary) | hCOUP | 2.94715 | 2.912 |
4 GPUs: fire off 0.03453, host CFBM (R3) 0.82965, device CFBM (Df4) 0.06589 s/step.
The host CFBM cost is almost entirely the coupling group (host wind interpolation with a Lambert projection per fire
cell and level); level set and physics on the host add only 12 and 17 ms/step to the device path.

### Where the device-path time goes (nsys, `nsys_cfbm_span.txt`, rank 0, 73 steps around ignition)
Traced step 174 ms (nsys + UM-fault tracing inflate it; untraced 117 ms). CFBM span (first to last CFBM kernel)
137 ms per step, of which **GPU idle 118 ms**, CFBM kernels 19 ms (40 kernels, 19 stream syncs). UM traffic inside the
span: 2739 CPU page faults, 151 GPU fault groups, 11.2 MB host-to-device and 11.2 MB device-to-host per step.
GPU-idle gaps by the host code between two device phases (median per step):
| Gap (kernel before -> after) | Host code | ms |
|---|---|---|
| calc_smoke_emissions_d -> provide_atm_feedback_d | wait + `Print_summary` host reductions over uf, vf, fire_area, fgrnhfx, fgrnqfx (fire_print_msg=1), state clock/output check | 38.6 |
| prop_level_set_d_core -> extrapol (x3) | host halo exchange of lfn_0, lfn_1, lfn_2 | 22.7 |
| advance_ls_reinit_d / reinit_level_set_d -> extrapol (x4) | host halo exchange of lfn_s3, lfn_s1, lfn_s2, lfn_s3 | 22.4 + 7.4 |
| update_ignition_times_d -> calc_flame_length_d | tign halo | 7.4 |
| copy_lfnout_to_lfn_d -> ignite_fire_d | lfn halo | 7.4 |
| ignite_fire_d -> extrapol | tign + lfn halos after ignition | 7.8 |
| calc_tend_ls_d -> core (x3) | MPI_Allreduce x4 per RK stage | 0.3 |
Each host halo exchange packs a column strip of a 412x412 managed array, which pulls the whole array to the host
(page migration) and back to the device for the next kernel; that is also why `Extrapol_var_at_bdys_d`, a tiny
kernel, shows 9.3 ms of kernel time (GPU faults). MPI itself is 0.4 ms per step (Allreduce 0.21, Waitall 0.12).
So of the 81 ms CFBM cost: the 11 host-packed halos ~55 %, Print_summary's host reads ~28 %, kernels (mostly fault
stalls) ~14 %, MPI reductions < 1 %.

## Defects found and fixed
1. `Extrapol_var_at_bdys_d` ghost cells written only by lanes 0-31 of each 128 chunk (mixed vector lengths in one
   `!$acc parallel` region). Evidence: lfn edge erosion before ignition (`cmp_R1_vs_D.txt`, `lfn_where.py`), grad
   norms at t = 1 s (dD vs dL), -Minfo vector(32)/vector(128). Fix: `vector_length(128)`
   (`phys/fire_behavior/physics/level_set_mod.F90`, worktree, not committed). After the fix the device level set is
   bit identical to the host level set with identical inputs (dDf vs dL), and gates D, D2, M pass.
`build_dev/` still holds the defective binary; `build_fix/bin/wrf.exe` (58833914...) is the corrected one.

## Open problems
1. Host path not rerun on the fix binary (only a device routine changed; hLSf = hLS md5 is indirect evidence).
2. Performance: stage 5 proper (device pack/unpack and persistent device buffers in `share/mpi_mod.F90` halo routines)
   is the largest remaining item; `Print_summary` with fire_print_msg=1 costs ~28 % of the CFBM step (port its five
   reductions, or run with fire_print_msg=0 for production timing).
3. Untested options on the device path: fmoist_run, wind_vinterp_opt=1, hinterp_opt=1, fire_upwinding /= 9,
   fire_lsm_zcoupling, tile counts > 1, runs longer than 420 s (the 600 s reference exists for H; D was gated to 420 s).
4. The gate case burns only 164 cells by 420 s and the front-advance proxy is 0 between 360 and 420 s; a larger or
   windier case (hill_big) would test the spread path harder.
