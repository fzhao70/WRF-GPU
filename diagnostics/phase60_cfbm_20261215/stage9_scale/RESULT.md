# Phase 60 stage 9: CFBM scale tests (2026-12-16). All 4 jobs finished; the first sections below were written while jobs ran, the FINAL section at the end supersedes them.

No source edited, nothing committed. Binary: stage8_final/build_on/bin/wrf.exe (sha256 670c59bbd85b...), not rebuilt.

## Files
- `run_scale.pbs`: from stage8_final/run_fin.pbs (same wrf_mpiexec launcher, environment.sh, gpu_bind_pbs.sh, selector
  export, rsl checks). Adds 2/8 ranks, 2 nodes (4 ranks/node, unquilted), cases hill (412^2 fire), big (1612^2),
  big8 (sr=8, 3224^2), nvidia-smi memory sampling every 2 s on every node (`smi.<node>.txt`), `alloc.txt`
  (alloc_space_field), MPICH verbose env (EXTRA V). Defaults: history 120 s, fire_output 90 s (separate output steps).
  `DRYRUN=1` checked the namelists (hill 2x4, big8 sr 8 + 4 tiles, off without namelist.cfbm).
- `cfg.sh`: strong (stage 7/8), strongbig (5 lines on hill_big from `ign_big.py`: x=4980/10050/15030 m along y
  1-19 km, y=5030/15080 m along x, 10-40 s, ros 1, radius 25 m, fuel 0.05, wind height 6.1 m), off, out, hist, dec, tiles, nomsg.
- `make_sr8.py` -> `inputs/wrfinput_d01_hillbig_sr8_lc` (3224^2 subgrid; ZSF/DZDXF/DZDYF bilinear, ranges equal to the
  sr4 file, finite-difference dZ/dx vs DZDXF max diff 1.0e-3). `inputs/SHA256SUMS`.
- `mem.py`, `timing.py`, `opt_cmp.py`, `cmp_gate.py`, `cmp_pair.sh` (paths -> stage9), `fire_where.py`.

## Jobs (`jobs.txt`)
| Job | Queue | Runs |
|---|---|---|
| 8565861 | gpu, 2 nodes, premium | test 2/3/4 at 8 GPUs: h_D8 (MPICH verbose), h_off8, h_D8b, h_D8hh, h_D8_41, h_D8t4, h_D8p0, b_off8, b_D8, b_D8b, b_D8hh (300 s), b_D8p0 |
| 8566489 | develop | test 1 + hill timing: h_off1/2/4, h_D1, h_D1b, h_D1t4, h_D2 (2x1), h_D2y (1x2), h_D2t4, h_D4, h_D4b, h_D4t4, h_V4 |
| 8566490 | develop | test 3/4 big: b_off1, b_D1, b_D1b, b_off4, b_D4, b_D4b, b_D4_41; mixed window b_D1w vs b_M1w (LS+PHYS, 90 s, fire_output 5 s) |
| 8566491 | develop | test 5: k_off4, k_bD4 (big 120 s), k_D4 (big8 on 4 GPUs), k_D1 (big8 on 1 GPU) |
8565864-8565867 (same single-node runs in the gpu queue) were deleted after 1 h without starting.

## Not run
Everything: no job had started when this agent had to hand back. 8 ranks on 4 GPUs is skipped by design:
gpu_bind_pbs.sh accepts only WRF_NGPU or WRF_NGPU+1 local ranks (no 2 ranks per GPU).
Comparisons to do after the jobs end: cmp_pair.sh for h_D1 vs h_D2/h_D2y/h_D4/h_D8/h_D8_41 and *t4, repeats, h_D8 vs h_D8hh;
b_D1 vs b_D4/b_D4_41/b_D8, repeats, b_D8 vs b_D8hh (common frames); opt_cmp.py b_M1w b_D1w; timing.py + mem.py on every run.

## Update: job 8566489 finished (hill 412^2, strong fire, 600 s, node deg0060, all runs OK, no NaN check run yet)
Identity (`cmp/h*_vs_*.txt`, cmp_gate every variable of 6 wrfout + 6 fire_output frames):
| Pair | Result |
|---|---|
| h_D1 vs h_D1b (repeat), h_D4 vs h_D4b | byte identical (12/12 files) |
| h_D1 vs h_D2 (2x1), h_D2y (1x2), h_D4 (2x2) | every variable bit identical (wrfout bytes differ only in rank-count attributes, as stage 8) |
| 4 tiles vs 1 tile at 1, 2, 4 ranks | byte identical |
Fire crosses the 2x2 boundaries (fire_where h_D4): i 204/205 164/164 burning cells, j 204/205 33-46 on each side, 9596 cells at 540 s.
MPICH (h_V4 wrf.log): Cray MPICH 8.1.32.110, MPICH_GPU_SUPPORT_ENABLED = 1.

Timing (`cmp/timing_8566489.txt`; median ordinary step, s):
| GPUs | off | device | fire cost per step | ns per fire cell (169,744 cells) | mean s/step off / device |
|---|---|---|---|---|---|
| 1 | 0.03201 | 0.03303 | 1.02 ms | 6.0 | 0.03421 / 0.03727 |
| 2 (2x1) | 0.03235 | 0.03333 | 0.98 ms | 5.8 | 0.03345 / 0.03661 |
| 4 (2x2) | 0.03164 | 0.03248 | 0.84 ms | 4.9 | 0.03261 / 0.03577 |
Fire-step parallel efficiency at 4 GPUs 1.02/(4x0.84) = 0.30; whole step 0.03303/(4x0.03248) = 0.25 (this grid is too small
for either to scale). One fire_output step 0.30-0.35 s, one wrfout step 0.47-0.54 s with CFBM vs 0.41-0.47 s fire off.
4 tiles: 0.097 / 0.091 / 0.091 s median (1/2/4 GPUs), about 0.06 s/step more than 1 tile.
nvidia-smi peak (2 s samples): 1 GPU 1301 MiB off and on; 2 GPUs 915 off / 1043 on; 4 GPUs 785 both: CFBM on this grid
adds <= 128 MiB per GPU (at the sampling resolution).

## Update: job 8566491 finished (test 5, node deg0060, 120 s, all runs OK)
| Run | fire grid | GPUs | median ordinary (s) | mean (s) | nvidia-smi peak per GPU (MiB) | alloc_space_field rank 0 (MiB) |
|---|---|---|---|---|---|---|
| k_off4 (fire off, big atm) | - | 4 | 0.06967 | 0.07012 | 2369 | 1173 |
| k_bD4 (hill_big strongbig) | 1612^2 | 4 | 0.07236 | 0.07943 | 2881 | 1203 |
| k_D4 (sr 8) | 3224^2 | 4 | 0.07451 | 0.13732 | 3395 | 1236 |
| k_D1 (sr 8) | 3224^2 | 1 | 0.20079 | 0.21665 | 8819 | 4597 |
The 3224^2 fire grid runs on 4 GPUs and on 1 GPU (8.8 GB of 40 GB). Fire cost on 4 GPUs: 2.69 ms per ordinary step at 1612^2
(1.03 ns per fire cell, 4.1 ns per cell per GPU), 4.84 ms at 3224^2 (0.47 / 1.9 ns): cost grows 1.8x for 4x the cells, so at these
sizes a fixed per-step part (kernel launches, waits, halo/reduction latency) dominates. CFBM memory on 4 GPUs: +512 MiB per GPU at
1612^2, +1026 MiB at 3224^2 (vs fire off, same node).
fire_output step: 0.87 s (1612^2, 4 GPUs), 1.52 s (3224^2, 4 GPUs), 1.69 s (3224^2, 1 GPU). The last step of k_D4 (fire_output
and wrfout at 120 s together) took 13.2 s over the median (k_bD4 same event 0.70 s); single event, not repeated or diagnosed.

## Update: job 8566490 first 6 runs (hill_big 1612^2, strongbig, 600 s, node deg0025)
- b_D1 vs b_D4 (2x2): every variable bit identical in 6 wrfout + 6 fire_output frames (`cmp/b1_vs_b4.txt`); repeats b_D1b, b_D4b
  byte identical (md5 sets a88b51e381cd, cd01701ac020). Burning cells 144,299 at 540 s, box i 78-1530 j 78-1523; across i 804/805
  1446/1446 cells, across j 804/805 89/89.
- Timing (`cmp/timing_8566490a.txt`), median ordinary step: 1 GPU off 0.19322, device 0.19742 (fire 4.20 ms = 1.62 ns/cell);
  4 GPUs off 0.07216, device 0.07331 (fire 1.15 ms = 0.44 ns/cell, 1.77 ns/cell/GPU). Fire-step efficiency 4 GPUs 0.91, whole
  step 0.67. Means: 0.2084/0.2205 (1 GPU), 0.0888/0.0986 (4 GPUs). fire_output step 0.78-0.80 s (1 and 4 GPUs); wrfout step
  5.87 s (1 GPU) / 6.14 s (4 GPUs) with CFBM vs 4.82 / 5.03 s fire off (+1.05/+1.12 s: CFBM wrfout fields incl. 1612^2 static subgrid).
  One b_D1b fire_output step took 10.9 s (the other 4: 0.80 s); with the 13.2 s k_D4 event: occasional multi-second fire_output
  outliers, not reproducible in the repeat run (b_D1 max 0.90 s); likely file system, not diagnosed.
- nvidia-smi peak per GPU: 1 GPU 5745 off / 6513 on (+768 MiB); 4 GPUs 2369 / 2881 (+512 MiB).
- Note: the 120 s runs of job 8566491 give a larger fire cost (2.69 ms on 4 GPUs) than the 600 s runs (1.15 ms): the median over
  the first 120 s is dominated by the ignition phase (5 progressive lines, `Ignite_fire_line_d` every step until 40 s).

## FINAL (all jobs done: 8566489 deg0060, 8566490 deg0025, 8566491 deg0060, 8565861 deg0069+deg0071)
All 41 runs: SUCCESS COMPLETE WRF, rc 0. NaN: none in b_D1w (opt_cmp scan); other runs not NaN-scanned beyond bit identity to them.

### Identity (cmp_gate every variable of every common frame; `cmp/*.txt`)
| Pair | Result |
|---|---|
| hill: 1 rank vs 2x1, 1x2, 2x2, **8 ranks 2x4 (2 nodes)**, **4x2 (2 nodes)** | bit identical (6 wrfout + 6 fire_output) |
| hill: repeats at 1, 4, 8 ranks; 4 tiles = 1 tile at 1, 2, 4, 8 ranks; fire_print_msg 0 = 1 at 8 ranks | byte identical |
| hill 8 ranks: WRF_CFBM_HOST_HALO=1 vs device halos | byte identical (12/12) |
| hill_big: 1 GPU vs 2x2, 4x1, **8 ranks 2x4 (2 nodes)** | bit identical (6 + 6 frames) |
| hill_big: repeats at 1, 4, 8; print off = on at 8 | byte identical |
| hill_big 8 ranks: HOST_HALO (300 s) vs device | byte identical (3 + 3 common frames) |
Fire across boundaries at 540 s (hill_big 2x4): 144,299 burning cells, i 804/805 1446/1446, j 404/405 1453/1451, j 804/805 89/89,
j 1208/1209 1453/1451 (all 8 patches burn). Inter-node transport (h_D8 wrf.log, MPICH_OFI_VERBOSE): Cray MPICH 8.1.32,
`MPICH_GPU_SUPPORT_ENABLED = 1`, `MPICH CH4 OFI netmod using cxi provider`, 4 cxi NICs per node (Slingshot), NIC policy BLOCK;
the device halo exchange passes device pointers (host_data) to MPI, so inter-node halos go GPU buffer -> GTL -> cxi; the run would
crash without GPU support (README_Build_Run_Full.md).

### Device vs mixed reference (WRF_CFBM_HOST_LS+PHYS), hill_big 1 GPU, 0-90 s, fire_output every 5 s (`cmp/opt_bM1w_vs_bD1w.txt`)
Fire frames 5 and 10 s (before ignition) bit identical in every variable. From 15 s (550 burning cells): lfn <= 16 ULP at first
(781 points), growing to 1.4e5 ULP at 40 s near lfn ~ 0; burning cells equal in all 18 frames (36,670 at 90 s); burned area rel diff
<= 4.9e-8; total heat rel diff <= 9e-8 to 60 s, single-frame 1.8e-4 at 65 s, 3.3e-5 at 90 s (stage 7 F4 pattern). uf/vf differ
from 15 s only through the atmosphere response to the heat flux (identical before). No NaN, no suspicious rsl line. Mixed
reference cost: 1.207 s/ordinary step vs device 0.193 s (all-host not run: ~17 us x 2.6M cells = ~44 s/step).

### Timing (median ordinary step, s; fire cost = device - off on the same node; hill 600 s, hill_big 600 s)
| Case | GPUs | node(s) | off | device | fire cost (ms) | ns/fire cell | ns/cell/GPU | mean off / device |
|---|---|---|---|---|---|---|---|---|
| hill 412^2 | 1 | deg0060 | 0.03201 | 0.03303 | 1.02 | 6.0 | 6.0 | 0.0342 / 0.0373 |
| hill | 2 | deg0060 | 0.03235 | 0.03333 | 0.98 | 5.8 | 11.6 | 0.0335 / 0.0366 |
| hill | 4 | deg0060 | 0.03164 | 0.03248 | 0.84 | 4.9 | 19.8 | 0.0326 / 0.0358 |
| hill | 8 (2 nodes) | deg0069/71 | 0.02847 | 0.03005 (rep 0.03026) | 1.58 (1.79) | 9.3 | 75 | 0.0292 / 0.0328 |
| hill_big 1612^2 | 1 | deg0025 | 0.19322 | 0.19742 (rep 0.19734) | 4.20 | 1.62 | 1.62 | 0.2084 / 0.2205 |
| hill_big | 4 | deg0025 | 0.07216 | 0.07331 (rep 0.07348) | 1.15 | 0.44 | 1.77 | 0.0888 / 0.0986 |
| hill_big | 8 (2 nodes) | deg0069/71 | 0.05328 | 0.05368 (rep 0.05457) | 0.40 (1.29) | 0.15-0.49 | 1.2-4.0 | 0.0692 / 0.0784 |
| big atm, 3224^2 (120 s) | 4 | deg0060 | 0.06967 | 0.07451 | 4.84 (vs 2.69 at 1612^2, same 120 s window) | 0.47 | 1.9 | 0.0701 / 0.1373 |
Parallel efficiency (vs 1 GPU): fire step hill 0.30 (4), 0.08 (8); hill_big 0.91 (4), ~0.6 (8, mean of the two repeats 0.85 ms);
whole step hill 0.25 (4), 0.14 (8); hill_big 0.67 (4), 0.46 (8).
Output steps (excess over median): fire_output 0.29-0.36 s (hill, any rank count), 0.75-0.82 s (hill_big, 1/4/8 GPUs), 1.5 s (3224^2,
4 GPUs) -- independent of rank count (Save_state gathers to rank 0 and writes on the host). wrfout step with CFBM vs off: hill
0.47-0.59 vs 0.41-0.47 s; hill_big 5.87/6.14/6.04 vs 4.82/5.03/4.95 s (1/4/8 GPUs): +1.0-1.1 s from the CFBM wrfout fields.
Other: host halos at 8 ranks cost 11.8 ms/step on hill (h_D8hh 0.04025 vs 0.03005) and 80 ms on hill_big (b_D8hh 0.134 vs 0.054);
fire_print_msg=0 saves 0.25 ms (hill 8) / ~0.2 ms (hill_big 8, within noise); 4 tiles +0.053 s/step at 8 ranks.

### Memory (nvidia-smi peak per GPU, 2-s samples; head node only for 8 GPUs: the ssh sampler on the second node wrote nothing)
| Case | GPUs | off (MiB) | device (MiB) | CFBM adds |
|---|---|---|---|---|
| hill 412^2 | 1 / 2 / 4 / 8 | 1301 / 915 / 785 / 785 | 1301 / 1043 / 785 / 785 | <= 128 MiB (sampling resolution) |
| hill_big 1612^2 | 1 / 4 / 8 | 5745 / 2369 / 1723 | 6513 / 2881 / 1979 | +768 / +512 / +256 MiB |
| 3224^2 (sr 8) | 4 / 1 | 2369 | 3395 / 8819 | +1026 MiB (4 GPUs); 8.8 GB of 40 GB on 1 GPU |
rsl alloc_space_field (rank 0, WRF grid incl. the CFBM registry fields): hill_big 1 GPU 4360 off / 4472 on MiB.

### Findings
1. No defect: device CFBM is bit identical across 1, 2, 4, 8 ranks, 1 and 2 nodes, 1 and 4 tiles, device and host halos,
   on both grids, with the burning area crossing every rank boundary. First test of the device halo exchange across nodes: PASS.
2. Fire cost does not scale with rank count on the 412^2 grid: 1.02 ms (1 GPU) -> 0.84 (4) -> 1.58-1.79 ms (8, 2 nodes). At 4 GPUs
   each rank has 42k fire cells; the per-step cost is dominated by a fixed part, and going to 2 nodes adds ~0.7-0.9 ms: 11 halo
   exchanges x up to 4 message phases each with a `!$acc wait` + MPI_Waitall at inter-node latency, plus 4 (+7 with
   fire_print_msg=1, 0.25 ms) MPI_Allreduce per step (stage 5b design). Not profiled here.
3. On 1612^2 the fire step scales well to 4 GPUs (0.91) and the cost per cell falls with grid size (1 GPU: 6.0 ns at 412^2,
   1.6 ns at 1612^2; 4 GPUs: 1.9 ns/cell/GPU at 3224^2): also a fixed per-step overhead of roughly 0.8-1 ms per step on top of a
   small per-cell term. At 8 GPUs the fire cost (0.4-1.3 ms) is within the repeat-to-repeat spread (0.9 ms) of the whole step.
4. What does not scale in the mean is output: the fire_output step (0.3 / 0.8 / 1.5 s for 412^2 / 1612^2 / 3224^2) and the
   extra wrfout cost (+1.0-1.1 s on hill_big) are constant with rank count, so at 8 GPUs on hill_big output is 31% of the
   CFBM-on mean step (0.0784 mean vs 0.0537 median). Occasional multi-second fire_output outliers: 10.9 s (b_D1b), 13.2 s
   (k_D4 last step); repeats did not show them; not diagnosed (file system suspected).
5. Memory: CFBM adds ~0.77 GB per 2.6M fire cells on 1 GPU and scales down with ranks; 3224^2 fits on 1 A100 (8.8 GB).

### Not run / limits
- 8 ranks on 4 GPUs: gpu_bind_pbs.sh accepts only WRF_NGPU or WRF_NGPU+1 local ranks (no 2 ranks per GPU).
- All-host reference on hill_big (cost ~44 s/step); the mixed reference was used (stage 7 showed it differs from all-host only
  through <= 2 ULP coupling winds).
- Second-node GPU memory (ssh sampler wrote nothing); 8-GPU hill memory below the 1 GB filter of mem.py (785 MiB from RESULT lines).
- Same-node comparison across GPU counts: 1/2/4 GPUs hill on one node, 1/4 GPUs hill_big on one node, 8 GPUs on another pair
  of nodes, 3224^2 on a third node; fire cost is always device minus off on the same node(s).
- No NaN scan of every output (identity to NaN-free runs covers them only where checked); no profiling (other agent).
- The first 4 single-node jobs (8565864-8565867, gpu queue) were deleted unstarted after 1 h and resubmitted to develop.
