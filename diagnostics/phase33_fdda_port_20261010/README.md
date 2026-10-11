# Phase 33: grid FDDA (nudging) on the GPU (2026-10-10)

Status (2026-10-11): INSTALLED as production b86d691f (`INSTALL_b86d691f.md`) = 6432b880 + the 5 files of track SPN (tested binary f394d995). Spectral nudging (grid_fdda 2) on the GPU, deterministic, GPU vs CPU PASS, +6-7% per step.

## Layout

| path | content |
|---|---|
| `tracks/FDDA/tree/WRFV4.8.0/` | `cp -a` of `real_case_multires_derecho_build/build/WRFV4.8.0` (production d2f854ed, `main/wrf.exe` d2f854ed); 9,152 files sha256 identical to the source (`logs/src_tree.sha256` = `logs/track_tree.sha256`), 120 symlinks, none resolving outside the tree |
| `tracks/FDDA/bin/` | track binary (written by `infra/build.pbs`) |
| `infra/build.pbs` | phase 32 build script re-pointed here: `qsub -v TREE=tracks/FDDA -o <log> infra/build.pbs`; writes only under `tracks/FDDA/` |
| `runs/` | test run directories (own namelists, symlinked inputs, copied binary) |

Isolation: edits only in the track tree; never run `real_case_multires_derecho_build/build_a100.pbs` (it stages
production arms); never use a production case's `run_a100.pbs` for a track binary. `build.pbs` sources the production
`environment.sh` read only.

## Starting point (code reading, 2026-10-10)

* `phys/module_fddagd_driver.F`, `module_fdda_spnudging.F` (grid_fdda 2), `module_fdda_psufddagd.F` (grid_fdda 1),
  `module_fddaobs_*.F`: 0 OpenACC directives; run on the host under `mem:managed`.
* Race: `HALO_EM_FDDA_SFC` (z, z_at_w, pblh, regime, znt, odis_ndg_*) runs every step before `fddagd_driver`
  (`dyn_em/module_first_rk_step_part1.F:1955-1961`). Its last (X) unpack kernels are `async(1)` (RSL deferred flush in
  the final `rsl_comm_iter`), and nothing waits before the host call. `module_fdda_spnudging.F:330-334, 969-973` read
  `pblh(i-1,j)`, `z_at_w(i-1,..)`, `regime(i-1,j)`, `znt(i-1,j)` = those X halo cells. Everything earlier is covered by
  `acc_wait(1)` at the top of `RSL_LITE_EXCH_X/Y` (only queue 1 exists; the sync queue is the same stream since phase 18b).
* Minimal fix: `!$acc wait(1)` before `CALL fddagd_driver` under `grid_fdda > 0`.
* All current GPU namelists (39) have `grid_fdda = 0`; the driver returns at `module_fddagd_driver.F:250`.

## Step 1: `!$acc wait(1)` before `fddagd_driver` (track binary 3d027afb, build 7782384)

`dyn_em/module_first_rk_step_part1.F` (only edit): `IF (grid_fdda /= 0 .OR. grid_sfdda /= 0) !$acc wait(1)` before
`CALL fddagd_driver`. Build: 0 NVFORTRAN-W/S/F; recompiled module_first_rk_step_part1.o, solve_em.o (+ module_cumulus_driver.o,
module_madwrf.o, unchanged sources rebuilt by WRF's make).

FDDA off, track vs production d2f854ed (`cmp_identity.txt`, `logs/`):

| gate | job | result |
|---|---|---|
| 5 km 120 s: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat | 7782387 | 6/6 GATE PASS (279 variables bit identical) |
| 1 km 8 A100, 2 quilt servers, history 20 min: ocean, coastal vs d2f854ed and track repeat | 7782388 | 4/4 GATE PASS; mean s/step ocean 0.19946 -> 0.19968 / 0.19960 |
| 5 km ocean 7-day vs COMB2 reference | 7782389 | 43/43 byte identical; 0.08605 s/step (d2f854ed install: 0.08618) |
| 5 km coastal 7-day vs run 7690828 | 7782390 | 37/37 byte identical; 0.07412 s/step (d2f854ed install: 0.07390) |

## FDDA on, step 1 binary (3d027afb): still nondeterministic

grid_fdda 2 (source `&fdda` block, `infra/make_nml.sh`), EC-Earth3 6 km, 8 A100, fixed dt 36 s, 3 steps (jobs 7787788, 7787959).
Same-node repeats differ for production d2f854ed AND for 3d027afb (U: 64 M / 62 M points after 3 steps). At step 1
RUNDGDTEN/RVNDGDTEN are identical, RTHNDGDTEN differs at round-off level, state (U, V, W, T, MU, QVAPOR) differs.

Cause: `trans_z2x`/`trans_x2y` (`external/RSL_LITE/f_xpose.F90`, used by spectral nudging) call `f_pack_int`/`f_unpack_int`,
which in the GPU build are the halo exchange's `async(1)` deviceptr kernels; here the buffers are the routine's automatic host
arrays, and nothing waits before `mpi_alltoallv` or before the caller (host FFT) reads the unpacked field.

## Step 2: host pack/unpack in the transposes (binary ffbd8c08, build 7788187)

`f_xpose.F90`: under WRF_OPENACC the 8 int pack/unpack calls go to `xpose_pack_int_host`/`xpose_unpack_int_host` (upstream host
loops, DATA_ORDER_XZY only = every Registry XPOSE; other orders abort). Original: `tracks/FDDA/f_xpose.F90.orig`. Other users of
these transposes: polar filters (global), stochastic SKEBS/SPPT, real.exe init - none in current cases.

Build trap: `configure.wrf:375` `librsl_lite.a :` has no prerequisites, so an incremental build never rebuilds RSL_LITE
(first step-2 build 51214103 lacked the fix; its jobs 7788123/7788124 were cancelled). Delete `external/RSL_LITE/librsl_lite.a`
and `f_xpose.o` before building; check `nm wrf.exe | grep xpose_pack_int_host`.

| test | job | result |
|---|---|---|
| FDDA on, 3 steps, 3 same-node repeats | 7788306 | r1 = r2 = r3 byte identical (2/2 GATE PASS) |
| FDDA off, 5 km set vs d2f854ed + repeats | 7788307 | 6/6 GATE PASS |
| FDDA off 6 h (d2f854ed) / FDDA on 6 h (ffbd8c08), mean s/step | 7788308 / 7788306 | 0.3357 / ~7.26 (21.6x): host nudging every step (fgdt 0) |

## Step 3: spectral nudging on the GPU (track `tracks/SPN`, copy of the step-2 tree)

Changes (originals `tracks/SPN/*.orig`):
* `phys/module_fdda_spnudging.F`: new `spectral_nudging_acc` (GPU MPI build only; CPU build keeps the FFT routine). All
  loops on the device (async(1)). Filter = exact projection onto DC + cos/sin m = 1..xwavenum (x) then 1..ywavenum (y),
  n = ide-ids+1 / jde-jds+1 with fftpack's padded zero kept; partial sums per rank in double, gathered across
  local_communicator_x/_y, summed in rank order (reproducible). Gather buffers static host arrays with a device copy:
  update self -> host MPI_Allgather -> update device. (Managed buffers: MPI faulted them to the host every call;
  device copy through GPU-aware Cray MPICH (host_data): "Invalid count" in MPIDI_CRAY_Common_lmt_export_mem.)
* `phys/module_fddagd_driver.F`: GPU build calls `spectral_nudging_acc`; the per-step tendency zeroing runs on the device
  (wait(1) after it for host grid_fdda 1).
* `dyn_em/module_big_step_utilities_em.F` (`phy_prep_part2`): the FDDA tendency decoupling loops on the device (were host
  loops: 8,380 CPU page faults per 30 steps on rank 0).

Profile, 30 steps, 8 A100, ms/step rank 0 (`fddaon/<job>/prof_spn_*`, phase 23 `analyze_nsys.py`; FDDA off 372-377):

| binary | change | FDDA on | overhead |
|---|---|---:|---:|
| ce9ee1a6 | projection on GPU | 566 | +192 |
| 07ad1a80 | + driver zeroing on device | 514 | +141 |
| a4006a32 | + phy_prep_part2 decoupling on device | 434 | +62 |
| f394d995 | + host-staged gathers, presum, wzfac once | 391 | +17 |

| test (f394d995) | job | result |
|---|---|---|
| FDDA on, 3 steps, 2 same-node repeats | 7790239 | bit identical |
| tendencies vs host-FFT GPU run (same state), first nudging step | 7790239 / 7788306 | rel RMS 2.0e-6 (U), 1.6e-6 (V), 1.9e-6 (T): single-precision FFT round-off |
| 6 h, mean / median s/step | 7790239 vs 7788308 | 0.3555 / 0.2683 vs FDDA off 0.3357 / 0.2508 (+5.9% / +7.0%); host FFT 7.37 / 7.27 |
| FDDA off, 5 km set vs d2f854ed (bin.d2f854ed) + repeats | 7790337 | 6/6 GATE PASS; also 4/4 vs the d2f854ed outputs of 7789144 |

## GPU vs CPU (stock v4.8.0 ifort, 4 nodes x 128, job 7787789; same namelists via make_nml.sh)

First nudging step (frame 2), rel RMS(GPU-CPU) of RUNDGDTEN / RVNDGDTEN / RTHNDGDTEN: 1.900e-3 / 1.791e-3 / 1.064e-3 for
BOTH the GPU projection (f394d995) and the GPU host FFT (step 2): the GPU-CPU tendency difference comes from the model
state (U differs 1.3e-5 rel after step 1; the tendency is a small analysis-minus-model difference); the projection adds 2e-6.

6 h nudging signal (on - off), GPU (f394d995 on, d2f854ed off) vs CPU (on, off), `infra/fdda_compare.py signal`:

| hour | rms sig U gpu / cpu | corr U / V / T | rms(gpu_on-cpu_on) vs rms(gpu_off-cpu_off), U |
|---|---|---|---|
| 1 | 0.02090 / 0.02088 | 0.994 / 0.994 / 0.996 | 0.00164 vs 0.00164 |
| 3 | 0.1317 / 0.1315 | 0.961 / 0.973 / 0.993 | 0.0287 vs 0.0270 |
| 6 | 0.3716 / 0.3697 | 0.922 / 0.932 / 0.985 | 0.0995 vs 0.1073 |

Signal magnitudes agree within 0.6%; rms(sig_gpu - sig_cpu) = sqrt(on_div^2 + off_div^2) (6 h U: 0.146 vs 0.146), i.e. the
signal difference is the ordinary GPU-CPU divergence of the two runs, and nudging adds no GPU-CPU divergence (on <= off at 6 h).
CPU timing (512 cores): 0.777 s/step on, 0.665 off (+17%); GPU 8 A100: 0.356 on, 0.336 off.

## Gates (planned)

1. FDDA off: track vs d2f854ed byte identity (5 km set, 1 km 8 A100, ocean 7-day 43/43, coastal 7-day 37/37).
2. FDDA on (grid_fdda 2, optionally 1): GPU vs stock CPU on the same inputs; repeat identity on the same nodes.
3. Timing FDDA on vs off.
