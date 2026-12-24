# Phase 60 stage 10: speed study of the CFBM (ifire = 1) device path

2026-12-16. Worktree `phase60_wt`, branch phase60_cfbm, commit bd49fae61. A study: no worktree source file was edited,
nothing was committed. Everything is under `stage10_speed/`; paths below are relative to it. The ranked plan is
`SPEED_PLAN.md`. Binaries: committed path = `stage8_final/build_on` (`on`), fire off = same binary with ifire = 0
(`off`); prototypes = private trees `build_p1`, `build_p2` (copies of `stage8_final/build_on/WRF` + `proto/src`).

## 1. Method
- Cases: `hill` (103x103x51, fire grid 412x412, dt 0.5 s) and `hill_big` (403x403x51, fire grid 1612x1612), A100, 1 GPU
  and 4 GPUs (2x2). Strong fire everywhere: stage 7 `strong` for hill; `bigstrong` for hill_big (same fuel and wind
  settings, lines of 8 km and 6 km, `cfg.sh`). fire_output every 100 s, wrfout every 60 s, so the two writes fall in
  different steps. fire_print_msg = 1.
- Tools (`tools/`): `budget.py` (nsys: per-kernel time and launch count, host gaps, syncs, MPI, UM faults, long
  steps), `kdiff.py` (fire on vs off by kernel), `fault_pc.py` (stage 5b), `acctime.py` (NVCOMPILER_ACC_TIME launch
  counts), `timing.py` (stage 8: output-step excess), `pairdiff.py`, `blocktime.sh`, `summ_proto.sh`.
- Three measures of the ordinary-step cost, and what each is good for:
  1. `pairdiff.py`: per-step difference fire on - fire off, steps paired by index. Needed because the WRF step of this
     case has two phases (below): a difference of run medians gave +5.83 ms on hill_big where the paired value is
     +3.84 ms. Noise between identical runs: 0.1-0.4 ms (hill), 0.3 ms (hill_big). Too coarse for sub-0.3 ms effects.
  2. nsys span (first to last CFBM kernel of a step). Gives the split, but nsys adds time to every CUDA and MPI call:
     hill span 1.17 ms against 0.905 ms untraced (+29%); with 4 traced ranks the step is 56 ms against 33 ms.
  3. Block timer (`S10_timer` in the private tree, `CFBM_TIMER=1`): MPI_Wtime around the CFBM block of
     `first_rk_step_part1`, queue 1 drained at the start, end after the wait that follows the feedback; median of
     200-step windows. No profiler. Repeat spread 0.003 ms (hill), 0.01 ms (hill_big window 2). This is the measure
     used for the prototypes. It excludes what the fire costs outside the block (2 `add_a2a` kernels, larger wrfout).
- Traps met: (a) nsys with the MPI trace on rank 0 only aborts a 4-rank run in MPI_Bcast (job 8565852); every rank must
  be traced. (b) nsys triples the fire_output step (1.09 s against 0.33 s): the output split comes from timers, not
  nsys. (c) The WRF step itself changes at the first history write: from then on 166 CPU UM faults per step (libnvc
  copy of a 0.7 MB block between `phy_prep` and `calculate_phy_tend`, 6.3 ms per step on hill_big) with fire on AND
  off (`kdiff_b1.txt` compares the same phase). It is not CFBM; it looks like the known `grid%` derived-type copy
  (memory note acc-grid-derived-type-copy-trap) and is reported here only because it is 1.6x the whole fire step.
- Jobs (`jobs.txt`): 11 ran (4 baseline, 2 builds, 5 prototype/timer), 2 were deleted before start. Run directories
  `runs/<job>/<name>`. `runs/` holds 128 GB, nearly all of it hill_big wrfout files; every run keeps `out.md5`, its rsl
  files and namelists, so the wrfout files can be deleted.

## 2. Budget of the committed device path (ordinary step = no output, no ignition kernel)
| | hill 1 GPU | hill 4 GPU | hill_big 1 GPU | hill_big 4 GPU |
|---|---|---|---|---|
| fire-off step, median (ms) | 31.8 | 32.1 / 31.3 | 190.4 | 70.9 |
| fire on - off, paired (ms) | +1.26, +0.99 | +1.63, +1.68, +1.53, +1.45 | +3.84, +3.43 | +2.52 |
| CFBM block timer (ms) | **0.905** | **1.77** | **3.52** | **2.32** |
| same, steps with the ignition kernel | 1.157 | 2.17 | 3.99 | 2.92 |
| nsys span (ms) | 1.17 | 3.49 (4 ranks traced) | 3.76 | 3.58 (4 ranks traced) |
| CFBM kernel time in span (ms) | 0.54 | 0.47 | 3.19 | 1.09 |
| kernel launches / stream syncs | 41 / 9 | 85 / 26 | 41 / 9 | 85 / 26 |
| reduction scalar copies (DtoH) | 24 | 30 | 24 | 30 |
| MPI calls | 11 Allreduce | 195: 88 Waitall, 46 Isend, 46 Irecv, 11 Allreduce, 4 Wait | 11 | 195 |
| UM faults in the span (CPU / GPU groups) | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
Launch count cross-checks: source count 42 = 35 kernels + 6 reduction kernels + 1 ignition kernel per active line;
`acctime_h1.txt` 35.3 kernels + 6.0 reduction kernels per step (ignition active in 34% of the steps); nsys 41.
At 4 GPUs: + 22 pack + 22 unpack kernels (11 exchanges, 2 neighbours per rank in 2x2).
Files: `budget_h1_strong.txt`, `budget_h4_strong.txt`, `budget_b1_strong.txt`, `budget_b4_strong.txt`.

### Kernels, 1 GPU (nsys, us per step; launches)
| Kernel group | launches | hill | hill_big | per fire cell (hill_big) |
|---|---|---|---|---|
| `calc_tend_ls_d` x3 (+3 reduction kernels) | 6 | 89 | 912 | 0.35 ns |
| RK updates + `lfn_0` copy (`prop_level_set_d_core`) | 4 | 15 | 107 | |
| `advance_ls_reinit_d` x3 | 3 | 31 | 307 | 0.12 ns |
| reinit init + final | 2 | 7 | 58 | |
| `extrapol_var_at_bdys_d` (boundary strips only) | 9 | 89 | 275 | |
| stop_if_close (+red), update_ignition_times, flame_length, copy_lfnout | 5 | 20 | 120 | |
| `calc_fuel_left_d` (REAL64, +red) | 2 | 30 | 346 | 0.13 ns |
| fluxes, emissions | 2 | 11 | 95 | |
| `calc_domain_stats_d` (summary, +red) | 2 | 18 | 143 | |
| atmosphere -> fire: 2-D fields, winds | 2 | 24 | 270 | 0.10 ns |
| feedback sums | 1 | 6 | 31 | |
| `fire_tendency_d` zero fill + column kernel (atmosphere grid) | 2 | 121 | 345 | |
| `calc_smoke_aod_d` (atmosphere grid) | 1 | 81 | 178 | |
| **sum** | 41 | **543** | **3185** | 1.23 ns |
| `ignite_fire_d` (only in the ignition window, 1 per active line) | 0-2 | 90 (nsys, default case, with its GPU fault); +250 (block timer, strong) | +470 (block timer) | 0.18 ns |
- hill is host bound: the GPU is idle for 0.62 ms of the 1.17 ms span; the kernels are at the launch floor (4-15 us).
  hill_big is kernel bound: 3.19 of 3.76 ms.
- Two kernels do not shrink with the grid: `fire_tendency_d` (100 us on a quarter of hill, 115 us on all of it) and
  `calc_smoke_aod_d` (73 / 81 us). One thread per column runs 51 levels in sequence (exp, pow); the kernel cannot end
  before one thread ends. They are 37% of the hill kernel time and the last thing the final wait waits for.
- `extrapol_var_at_bdys_d` costs 30.6 us per launch on hill_big for 4 strips of 1612 points (9.9 us on hill): one
  `parallel` region with five work-shared loops.

### Host side of the span (nsys, hill 1 GPU, us per step)
41 `cuLaunchKernel` 185; 9 stream syncs 383 (includes waiting for kernels); 24 `cuMemcpyDtoH` of reduction scalars 89;
11 MPI_Allreduce 116; remainder (OpenACC runtime, rsl print, date print) about 400.
Largest GPU-idle gaps: tendency kernel -> RK update 223 (per stage: wait, 5 scalar copies, launch; stage 3 also 4
Allreduce); summary -> feedback 160 (wait, 7 Allreduce, rsl write); extrapolation -> tendency 55.
`fire_print_msg = 0` (no summary kernel, 7 fewer Allreduce): 1 GPU no measurable change (+0.13, +0.20 ms, inside
the noise); 4 GPUs -0.22 ms (hill), -0.30 ms (hill_big) per step.

### 4 GPUs: what does not scale
The kernels scale (hill_big 3.19 -> 1.09 ms on rank 0). The cost does not: +2.52 ms against +3.84 ms (hill_big), and
hill costs more on 4 GPUs than on 1 (+1.5 against +1.1 ms). The difference is the host/MPI side: 11 halo exchanges
(7 `Do_halo_exchange_d`, 4 corner exchanges of 2 rounds each = 15 message rounds, each with packs, a wait, Isend/Irecv,
Waitall, unpacks), 11 Allreduce, 26 stream syncs instead of 9. Block timer at 4 GPUs: 1.77 ms (hill) and 2.32 ms
(hill_big) against 0.905 and 3.52 ms on 1 GPU. With the rank-0 kernel times (0.47, 1.09 ms) and the 1-GPU host share
(0.36 ms) taken off, about 0.9 ms per step is exchange and reduction cost in both cases: roughly 0.4 ms for the 11
Allreduce (print off removes 7 of them and 0.22-0.30 ms) and 0.5 ms for the 15 message rounds (35 us each).
Host halos (`WRF_CFBM_HOST_HALO=1`): +14.8 ms per step (hill, 4 GPUs); the device exchange is worth keeping.

### Fuel moisture (hill, 1 GPU, `strong+sfc+tsk+fm_1`: the model runs every step; `budget_h1_fm.txt`)
Per call: span +1.74 ms (2.91 against 1.17 ms): kernels +0.33 ms (`average_moisture_classes_d` 117, `advance_moisture_
classes_d_core` 109, `set_ros_parameters_wrffire_d` 74, two count kernels 21 us), a 0.72 ms GPU-idle gap after the
advance kernel, 430 GPU-faulted pages per call (256 in `average_moisture_classes_d`, which carries a `copyin(fmc_gw)`
clause), 8 more launches, 6 more syncs. With `fmoist_freq = 120` this is 0.015 ms per step. The gap and the faults
were not attributed further.

### Other
- `ignite_fire_d`: one full-grid launch per line while `start_ts <= end_time + radius/ros`. Default case: active for
  1600 s with one GPU fault group (7 pages) per launch, 90 us. Block timer, strong case (one line active in most steps
  of the window): +0.25 ms (hill), +0.47 ms (hill_big) per step.
- `num_tiles = 4`: +65 ms per step (stage 8). The device path launches every kernel once per tile.

## 3. Output steps (untraced)
| | hill 1 GPU | hill 4 GPU | hill_big 1 GPU | hill_big 4 GPU |
|---|---|---|---|---|
| fire_output step excess (`timing.py`) | 0.329 s | 0.326 s | 0.929 s | 0.816 s |
| Save_state replica with timers (P1 mode 1), total (ms) | 350 | 311 | 782 | 810 |
| - first host touch of the 19 fields (UM migration) | 8.5 | 3.4 | 76 | 24 |
| - gather to rank 0 | 0.6 | 4.2 | 14 | 49 |
| - 22 x `nf90_open` (create, 2 dimensions, 19 variables) | 194 | 167 | 187 | 194 |
| - 19 x redef / def_var / attributes / enddef | 26 | 28 | 29 | 30 |
| - 19 x `nf90_put_var` (13 MB / 198 MB) | 15 | 14 | 252 | 252 |
| - 22 x `nf90_close` | 106 | 95 | 224 | 262 |
| wrfout step excess, fire on / fire off | 0.489 / 0.404 s | 0.547 / 0.449 s | 5.84 / 4.82 s | 6.13 / 5.00 s |
- fire_output: `Save_state` writes each variable through `Add_netcdf_var` = open, redef, define, enddef, put, close.
  86% of the hill cost and 53% of the hill_big cost is opening and closing the file 22 times. The data transfer
  (migration + put) is 23 ms on hill and 328 ms on hill_big.
- wrfout with the fire on is 601.6 MB against 490.2 MB (hill_big): RTHFRTEN + RQVFRTEN (66 MB), four time-constant
  fire-grid fields ZSF, DZDXF, DZDYF, NFUEL_CAT (42 MB), six 2-D fields. The extra +1.0 s is this volume at the speed
  of WRF's history write (about 100 MB/s here); nsys: +5.6 MB of UM migration and +48 MPI_Bcast on hill. No CFBM code
  is involved.
- At these intervals the outputs add 6.2 ms (hill) and 39 ms (hill_big) per step to the mean, against 1.1 and 3.8 ms
  for the fire step itself. With fire off the wrfout alone adds 3.8 / 31 ms.

## 4. Prototypes (private tree `proto/src`, generators `proto/gen_p1.py`, `gen_p2.py`, `gen_p3.py`; switches by
environment variable, all off = the committed kernels)
Builds: `build_p1` (job 8566041, wrf.exe 95be3b8e...), `build_p2` = p1 + block timer (8566300, 71c41a95...). Login
compile of the two changed modules without `-w`, with `-Minfo=accel`: 0 warnings, every new loop `gang, vector(128)`.
Identity reference: the committed binary on the same node in the same job.

### P1 fire_output (`CFBM_OUT_MODE`; `Save_state_p` in the private `wrf_mod.F90`)
Mode 2: one create, all definitions, one enddef, 19 put_var, one close. Mode 3: as 2, and every field's patch is packed
on the device into a non-managed buffer and copied with one `update host` (the fields never migrate).
| ms per write | hill 1 GPU | hill 4 GPU | hill_big 1 GPU | hill_big 4 GPU |
|---|---|---|---|---|
| committed sequence (mode 1) | 350 | 311 | 782 | 810 |
| mode 2 | 74 | - | 419 | - |
| mode 3 | 48-57 | 49-77 | 368-385 | 311-402 |
| mode 3 split: fetch / gather / define / put / close | 2.5 / 0.8 / 4.7 / 14.8 / 25-35 | 0.7 / 3.9 / 5.4 / 14.7 / 24-52 | 30 / 12 / 5 / 313-335 / 2-9 | 11 / 38 / 7 / 277 / 27 |
Identity: mode 1 files are byte identical to the committed files. Mode 2 / 3: all 19 variables of every frame bit
identical (`cmp/h1_on_vs_p_o2.txt`, `h1_on_vs_p_o3.txt`, `h4_on_vs_p_o3.txt`, `b4_on_vs_tb_o3.txt`, `b4_on_vs_tb_all3.txt`);
the file bytes differ (HDF5 layout,
12.92 MB against 13.02 MB; `ncdump -h` differs only in the order of the attributes of a variable). wrfout byte identical.
What is left on hill_big is `nf90_put_var` of 198 MB (0.6 GB/s).

### P2 level-set fusion (`CFBM_P2`, bit 1 and bit 2; private `level_set_mod.F90`)
Bit 1: `Calc_tend_ls_f_d` = the tendency kernel with the RK update inside (generated from the text of
`Calc_tend_ls_d`). Stages 1 and 2 have no reduction and no wait; their per-cell CFL term goes to the scratch that used
to hold the tendency; stage 3 reduces max over the three stages (same bound: 1/(x + TOL) does not increase with x).
Per step: -3 update kernels, -2 reduction kernels, -2 waits, -12 scalar copies, no tendency array, `ros` and
`grad_norm_ls` stored in stage 3 only. Bit 2: the boundary extrapolation as one loop over the perimeter points.
### P3 exact early-outs (`CFBM_P3=1`)
`Calc_fuel_left_d`: a cell whose 3x3 nodes are all unburnt gets fire_area = 0, fuel_frac = 1 directly (the statements
give exactly these values). `Calc_smoke_aod_d`: a level with smoke = 0 adds +-0 to the sum; skip its RH and power.
`Fire_tendency_d`: a column with four zero fluxes gets the constant -0.0 the formula produces.

### Block timer, 1 GPU (ms per step, median of 200-step windows after the ignition window; job 8566366)
| arm | hill | change | hill_big | change |
|---|---|---|---|---|
| committed kernels (two runs) | 0.905, 0.903 | | 3.519, 3.527 | |
| P2 bit 1 (fusion) | 0.780 | -0.126 (-14%) | 3.160 | -0.36 (-10%) |
| P2 bit 2 (extrapolation) | 0.849 | -0.057 (-6%) | 3.289 | -0.23 (-7%) |
| P2 both (two runs on hill) | 0.720, 0.717 | -0.187 (-21%) | 2.925 | -0.59 (-17%) |
| P3 | 0.864 | -0.042 (-5%) | 3.212 | -0.31 (-9%) |
| P2 + P3 (two runs on hill) | **0.672, 0.675** | **-0.232 (-26%)** | **2.608** | **-0.91 (-26%)** |
4 GPUs (job 8566367): hill committed 1.771, 1.771; P2 both 1.639 (-0.13); P3 1.725 (-0.05); P2 + P3 1.607,
1.597 (-0.17, -10%). hill_big committed 2.323, 2.313; P2 both 2.100 (-0.22); P3 2.213 (-0.11); P2 + P3 2.000 (-0.32, -14%).
The same kernels are saved, on a quarter of the grid, and the exchange cost is untouched.
Identity (every arm against the committed binary, 600 s hill / 240 s hill_big, jobs 8566161, 8566162, 8566163,
8566367): P2 bit 1, bit 2, both, P3, and all together: **every wrfout and fire_output file byte identical** on hill
1 GPU, hill 4 GPUs, hill_big 1 GPU, hill_big 4 GPUs. The fused kernel did not change one bit (no FMA re-association).
`pairdiff.py` on the same runs agrees in sign but not in resolution (hill_big: P2 -0.48, P3 -0.21, all -0.77 ms
against a base-vs-base spread of 0.31 ms).

## 5. Ideas (gain = ms per ordinary step on 1 GPU, hill / hill_big, unless stated; M = measured here, E = estimate
from the measured numbers of section 2 and 4; class a = bit identical, b = within rounding, c = changes results or
output content, needs a decision)
Unit costs used for estimates: one removed launch with its share of waits and scalar copies 18-25 us (P2 bit 1 on
hill: 5 launches, 2 waits, 12 copies = 126 us); kernel times from the table of section 2.

| # | Idea | Mechanism | Gain hill / hill_big | Class | Size, risk | Gate |
|---|---|---|---|---|---|---|
| O1 | fire_output in one open/define/close | P1 mode 2 | per write 350 -> 74 / 782 -> 419 ms (M) | a for values; file bytes differ | 100 lines in `Save_state` / netcdf_mod (touching state_mod = full rebuild); low | variable compare of every frame; ncdump -h |
| O2 | pack on the device, one `update host` | P1 mode 3; no UM migration either way | 74 -> 55 / 419 -> 385 ms (M) | a | +60 lines, a non-managed buffer of 19 fields; low | as O1 |
| O3 | drop RTHFRTEN, RQVFRTEN, ZSF, DZDXF, DZDYF, NFUEL_CAT from history | runtime `iofields_filename`, or registry flags | per wrfout -0.08 / -1.0 s (E: the 111 MB volume) | c (content) | no code | none |
| O4 | write time-constant fire_output fields once (lats, lons, zsf, nfuel_cat) | 4 of 19 fields | hill_big put -21% = -70 ms per write (E) | c | small | - |
| O5 | fire_output through WRF I/O (quilt servers) or a writer thread | off the compute rank | removes the write from the step; WRF's history write is 6-9x slower per byte than `nf90_put_var` here (100 MB/s against 620-870 MB/s) | c (file format/stream) | large | - |
| F1 | fused RK stage kernels, one CFL wait | P2 bit 1 | -0.126 / -0.36 (M) | a (verified) | 250 generated lines, medium | existing gates + CFL stop test |
| F2 | boundary extrapolation as one loop | P2 bit 2 | -0.057 / -0.23 (M) | a (verified) | 30 lines, low | existing gates |
| F3 | finish the fusion: coupling 2 -> 1; stop/ignition-time/flame-length into the stage-3 kernel; reinit init and final + `lfn` copy into reinit stages 1 and 3; the two end extrapolations in one region; fuel left + fluxes + emissions + summary in one kernel; `lfn_0` copy dropped | pointwise chains share a kernel; 36 -> about 21 launches, 4 -> 2 reduction kernels | -0.25 / -0.25 (E: 15 launches x 18 us; on hill_big about 12 array passes of 10 MB) | a expected (same statements; FMA to be checked as in F1) | 400 lines, medium | existing gates per group |
| F4 | one wait per step, checks at the end | CFL stop, boundary stop, fuel-left stop, summary read after the single final wait; reduction targets live until then | -0.05 / -0.05 (E: 6 waits) | a unless the run stops (then it stops in the same step, later) | medium: reduction variable lifetime | stop-message tests of stage 7 |
| F5 | 2 MPI_Allreduce per step instead of 11 | pack sums in one SUM vector, min/max in one MAX vector | 1 GPU 0; 4 GPUs -0.15 to -0.25 (E: `fire_print_msg=0` removes 7 and gains 0.22-0.30) | a for the model; printed sums unchanged if the per-rank order is kept | 80 lines, low | 1 vs 4 GPU; rsl text |
| K1 | fire tendency level-parallel and without the zero-fill kernel | collapse(3), each level forms its two fluxes; no 51-level serial chain | -0.10 / -0.07 (E: 121 -> about 20 us; hill_big only the zero fill) | a expected (same expression twice), to be checked | 60 lines, low-medium | wrfout bytes (RTHFRTEN is in history) |
| K2 | smoke AOD only in the step before a history or restart write | AOD is read by output only (grep) | -0.08 / -0.18 (E: whole kernel) | a for every written value | 20 lines + alarm test; medium (other streams) | wrfout bytes; restart test |
| K3 | exact early-outs | P3 | -0.042 / -0.31 (M) | a (verified) | 40 lines, low | existing gates |
| K4 | spread-rate factors once per step | with FIRE_ADVECTION = 1 the wind and slope magnitudes, `umid**bbb`, `betafl**(-0.3)` do not depend on the front normal: compute in stage 1, reuse in 2 and 3 | 0 / -0.15 to -0.25 (E: tendency minus reinit kernel = 200 us per stage, of which traffic about 60) | a expected, FMA to be checked | 100 lines, medium | first-order test of stage 7 |
| K5 | 2-D atmosphere fields (t2, q2, psfc, rain) only when the fuel moisture model or an output needs them | they are read by nothing else | -0.01 / -0.10 (E: 4/5 of 124 us) | a | 30 lines, low | fire_output compare |
| K6 | summary kernel only when it prints | `fire_print_msg` cadence | -0.02 / -0.14 (kernel), 4 GPUs -0.2 to -0.3 (M with print off) | c if the print interval changes | none: namelist today | - |
| K7 | spread parameters by fuel category instead of five per-cell arrays | 16 B per cell and stage less traffic | 0 / -0.10 (E) | a only if fuel moisture is uniform | medium, a special case | - |
| K8 | REAL32 fuel fraction; REAL32 interpolation weights | less traffic, no fp64 | 0 / -0.1 to -0.2 (E) | b / c | small | user decision |
| H1 | skip halo exchanges nobody reads | default options: the two corner exchanges before the ignition (the ignition is pointwise and the same fields are exchanged after it), `lfn_s3` after the last reinit stage, `lfn_0` at the start (copy `lfn` with its halo) | 4 GPUs: 15 -> 9 message rounds (7 one-round + 4 two-round exchanges today), -0.2 ms (E: 6 rounds x 35 us) | a | 60 lines; medium: the optional host readers (isolated-lfn check, perimeter, fast sweeping, reinit_iter > 1) must keep theirs | 1 vs 4 GPU, 1x4, 4x1, restart |
| H2 | tign_g and lfn corner exchange in one message | 2 fields per buffer | 4 GPUs: 9 -> 7 rounds | a | 80 lines in mpi_dev_mod | as H1 |
| H3 | exchange only where a neighbour exists | already done (stage 5b) | - | - | - | - |
| M1 | fuel moisture: remove the 0.72 ms gap and the 430 faulted pages per call | not attributed yet (`copyin(fmc_gw)`, host touch) | per call -1.2 of 1.7 ms (E); x 1/fmoist_freq per step | a | small after attribution | stage 7 tests 2b-2d |
| M2 | ignition kernel: bounding box of the line + radius; find the faulting page | window only | -0.15 / -0.3 per step in the window (E) | a if the box is exact | small | stage 7 |
| M3 | device path ignores tiles | one launch per patch | num_tiles = 4: -65 ms | a (stage 7: tiles are bit identical) | small | tiles test |
| N1 | narrow band: advance and reinitialise only where abs(lfn) < W | cost follows the front length, not the area | hill_big kernels 3.2 -> about 0.5 (E) | c | large | user decision; burned area and perimeter tolerance |

### Narrow band: what is exact and what is not
- The scheme already uses the band: WENO5 inside abs(lfn) < `fire_lsm_band_ngp` dx and ENO1 outside (fire_upwinding 9,
  reinit option 4), the viscosity band, the band diagnostics.
- Outside the band nothing can be skipped exactly in the level set: the tendency is -ros grad with ros from the local
  wind, slope and fuel, so lfn changes in every cell every step, and the reinitialisation changes it again. Freezing or
  clipping lfn far from the front changes lfn there and, through the stencils, the front at truncation level.
- What can be skipped exactly is everything behind the level set: fuel left, fluxes, emissions, tendency columns, AOD
  levels (P3), because zero fire gives exact zeros. That is where the exact gain was taken.
- `Update_ignition_times_d` writes tign = time_now in every unburnt cell every step; with a band it would not.

### Wind interpolation
`Interp_wrfwinds_to_cfbm_d` stops its vertical search at the first mass level above the fire wind height (6.1 m here:
level 1), so a cell reads 2 levels of `z_at_w` and 1 of u and v: 0.056 ns per cell. The search cannot be shared
between the fire cells of one atmosphere cell without changing values (each cell interpolates its own heights).
Nothing to gain except K5 and the REAL64 weight tables (K8).

## 6. Floor
- Small grid: the step is launches and waits. After F1-F4, K1, K2 about 21 launches, 1 wait: 0.30 ms (hill, E), a
  third of today. The design cannot go below one sweep per RK stage: 3 propagation + 3 reinit stencil kernels, a halo
  or boundary phase before each, coupling in, feedback out: about 10 launches, 0.15-0.2 ms. Below that needs the six
  stages as one kernel with wider stencils (not with the committed arithmetic).
- Large grid: full-grid sweeps of 2.6 M cells. After P2, P3, K1-K5: about 1.9 ms (0.75 ns per cell). The six stencil
  sweeps with their inputs are about 1.2 ms of that at the measured 0.1-0.2 ns per cell and sweep. Going lower means
  not sweeping the whole grid: a narrow band (N1), class c.
- Output: one write cannot be faster than its `nf90_put_var` (15 ms for 13 MB, 320 ms for 198 MB) plus one close on
  Lustre (25-50 ms) while it stays synchronous on rank 0.

## 7. Not done
- No prototype for F3-F5, K1, K2, K4, K5, H1, H2: their gains are estimates from the measured unit costs.
- The 0.72 ms gap and the faults of the fuel moisture call, and the ignition-kernel fault, were not attributed.
- More than 4 GPUs, more than one node, a refinement ratio above 4, a real-data case: not measured.
- The 166 CPU faults per step of the WRF step (section 1, trap c) were not traced to a statement.
