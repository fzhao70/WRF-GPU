# Phase 47 round 3: firebrand spotting GPU port (agent F2SPOT, 2026-10-21)

Tree: `tracks/OPT2/tree/WRFV4.8.0`. Changed: `phys/module_firebrand_spotting.F` (GPU port + fixes) and
`phys/module_firebrand_spotting_mpi.F` (MPI tag fix 6, added after the lead's 4-GPU hang, job 7895510).
Unchanged: `dyn_em/solve_em.F`, `dyn_em/start_em.F`
(no call-site change needed). Patch vs the OPT copy: `notes/F2SPOT.patch`. Nothing built or run on GPU.
Test package for the lead: `notes/F2SPOT_test/` (namelist, PBS, comparison script), see the last section.

## Survey (upstream code, what runs per step)
Active only with ifire=2, `fs_firebrand_gen_lim>0`, innermost domain; called every step at the end of solve_em after
`HALO_FIREBRAND_SPOTTING_5` (muts, al). Spotting is purely diagnostic: it writes only the fs_* fields, never LFN,
fire_area, heat fluxes or atmosphere state. There is no "ignition of spot fires into the level set" in this code
(the brief's item does not exist upstream); landed brands only feed FS_COUNT_LANDED_*, FS_LANDING_MASK,
FS_FRAC_LANDED, FS_SPOTTING_LKHD.

| part | frequency | size | host cost in the managed build |
|---|---|---|---|
| fs_fire_ROSdt = burnt_area_dt; fmcg_2df = fmc_g | every step | fire grid (sr_x*sr_y x atm 2-D) | 2 fire-grid arrays pulled to host each step |
| release potential, COUNTs, PACK + order_val (O(N^2), N = burning cells with RelPot > LimPot), n_rel UNPACK, releaseijk2atm PACK | every fs_firebrand_gen_dt steps (default 5) | fire grid | nfuel_cat, fgip, ROSdt to host; order_val quadratic on host |
| met fields (u, v, w, z_at_w, p_hyd, th8w, rho, msft; from u_2, v_2, w_2, ph_2, phb, p, pb, t_2, all moist species, al, alb, muts) | every step with >= 1 active brand | full memory patch x all levels (15 local 3-D automatics) | ~14 grid 3-D arrays pulled to host every step = the dominant cost |
| advect_xyz_m (2-pass trajectory, hgt2k, burnout, termvel) | every step | active brands | serial host loop |
| remove_br, deposit_br, NaN reset, MPI send/recv, PACK x11 of particle arrays, generate_firebrands | every step | fs_array_maxsize (default 100000) | host, small |
| likelihood (fire2tile of fire_area, fuel risk, landing mask, master gather) | history steps | fire grid -> atm 2-D | fire_area, fgip, nfuel_cat, fmc_g to host |
| random_number | generation steps with fs_firebrand_gen_levrand=.true. only | releases | host |

## Design
- Selector `fs_dev` (module SAVE), set in `firebrand_spotting_em_init` from the environment: device path by default,
  `WRF_FS_HOST=1` (any non-empty value) = the original host path. Init prints which one (`SPFire_init: firebrand
  spotting runs on the device|host`). Production (spotting off) never reaches any changed statement.
- Every new compute construct: `parallel loop gang vector [collapse] default(present) async(1)`; reductions/compactions
  `!$acc wait(1)` before the host reads; kernels see only dummy arrays (grid% arrays passed from host code, persistent
  scratch) and scalars (module scalars is/ie/ifps/... and firebrand_dens are passed as arguments). No grid% in kernels.
- Persistent scratch `fsd_*` (module allocatables, `enter data create`, reallocated only when bounds change, 1-D grow
  only). Host<->device hand-offs of scratch use explicit `update host/device` of the used section (as the fire port's
  nan_flag), so the code is correct whether or not the runtime treats managed scratch as present.
- Host path: `!$acc wait(1)` at driver entry (it reads grid fields written by async(1) kernels and the async halo
  unpack). The device path queues behind them on queue 1 and does not block at entry.

## Per part: device / host
| part | device path | statement mapping |
|---|---|---|
| ROSdt copy, ROSdt=0 at itimestep 1 and after generation | `fs_copy_fire_d`, `fs_fill_r2_d` | copies |
| fmcg_2df = fmc_g | not materialised; kernels read grid%fmc_g | plain copy, same values |
| firepts, Ngrdpts (3-step LimPot cascade), relpts | `fs_count_gt_d`, `fs_count_pos_i_d` (integer reductions) | COUNT |
| fcat_fr / fcat_factor / RelPot | `fs_relpot_d` (one kernel); fuel category from table `fsd_ksb(1:204)` built on the host by calling the original `get_fuel_cat` for icat=1..204; `fs_gen_factor_d` = copy of firebrand_gen_factor | factor * fire_rate * fuel_fgi, same order |
| tmp1 = PACK(RelPot, RelPot>LimPot) | `fs_pack_gt_d`: per-column count kernel, host prefix over columns, per-column ordered pack kernel = column-major PACK order | exact |
| order_val | `fs_order_val_d`: iord(i)=COUNT(arr>arr(i)) for all i on the device (integer, exact), then the host scan with the original early EXIT over the same i | exact |
| n_rel_fr2d | `fs_nrel_d`: per-column mask count, host prefix, per-column ordered fill (1 at the first Ngrdpts masked cells) | zero-padded UNPACK (upstream fix 1), host path `fs_unpack_ones` |
| releaseijk2atm PACK of (i, j, n) | `releaseijk2atm_d` + `fs_pack_nrel_d` (same ordered compaction); fire2atm_ij etc. on host (release-sized) | exact |
| met fields | `fs_met_prep` -> `fs_met_k`: kernel 1 collapse(3): z_at_w=(phb+ph_2)/grav, u, v, w; kernel 2 per column: zero, p_hyd recurrence with qtot = sequential sum over species, rho, th8w (th_phy recomputed per level from t_2/qv, same expression), w1 with NINT test, th8w(1), the upstream z_at_w "AGL" loop, mf=rdx*msftx | statement copies; dead p_phy, p8w, dz8w not computed |
| advect_xyz_m | `fs_advect_dev` (host: prop -> SoA scratch, launch, wait, msg) + `fs_advect_k` (one thread per particle, body copied statement by statement, CYCLE kept) + routine seq `fs_hgt2k_d`, `fs_uvw_3d_interp_d`, `fs_u_3d_interp_d`, `fs_u_2d_interp_d`, `fs_get_local_met_d`, `fs_firebrand_physics_d` (burnout then termvel inlined, local copies of INOUT values, VALUE scalars) | MINLOC(mask) -> explicit first-minimum loop; the msg WRITE of the "> 2 grid points" exits is rebuilt on the host from per-particle codes/values (last particle wins, as in the serial loop) |
| fire2tile(fire_area), fuel risk + fire2tile | `fs_fire2tile_d` (per atm cell, dsy x dsx sum in column-major order), `fs_risk_d` (+ `fs_threat_factor_d`) | sum order = SUM of the section |

Stays on the host (both paths): everything particle-sized (generate_firebrands, prep_release_hgt incl. random_seed /
random_number in the original order, remove_br, deposit_br, NaN reset, MPI send/receive of particles, the 11 PACKs,
COUNT(fs_p_id>0), trackember prints), master/rank release statistics (scalars + MPI), and the atm-grid 2-D
accumulations fs_count_landed_all/hist, fs_landing_mask, fs_gen_inst, fs_frac_landed, fs_spotting_lkhd: they are touched
only by spotting host code and the history output, so they stay host-resident (no migration either way); porting them
would add a device->host migration at every output. The particle arrays (registry, managed) migrate only the
active_br-sized pages touched by the advection kernel.

## Upstream fixes (applied in BOTH paths; spotting-on only)
1. `n_rel_fr2d += UNPACK(SPREAD(1,NCOPIES=Ngrdpts), mask, 0)` reads past the SPREAD vector whenever COUNT(mask) >
   Ngrdpts. This is the normal case: after order_val keeps ~fs_firebrand_gen_lim points, PotThr=0 and the mask is
   every burning cell (pristine CPU reference below: 68 of 71 cycles take the order_val path). Upstream then
   read heap garbage, mostly 0 (relpts <= Ngrdpts in 70 of 71 cycles). Fix = UNPACK with the vector padded by zeros:
   1 at the first Ngrdpts masked cells in array-element order, 0 at the rest (`fs_unpack_ones` host, `fs_nrel_d`
   device). It keeps the release count bounded by Ngrdpts (the purpose of fs_firebrand_gen_lim) and equals
   upstream wherever upstream was legal. (`MERGE(1,0,mask)` was rejected: it releases from every burning cell.)
2. `hgt2k`: MINLOC over an empty mask (hgt below the lowest level, e.g. zp_m1 = w*dt + zp_m0 < 0 for a sinking brand
   near the ground) returned k=0 and read z_at_w(i,0,j) out of bounds. Now k=1 (lowest level, extrapolated).
3. `get_local_met`: k=FLOOR(zp) with zp<1 read p/t(i,0,j) out of bounds; now MAX(1,FLOOR(zp)) (u_3d_interp already
   uses MAX(1,FLOOR(z)) for its weights).
4. `th_phy(:,ks:ke,:) = t_2(:,ks:k_end,:)+t0` and the theta_m division were non-conformable (ke vs k_end levels); now
   both assign levels ks:k_end only. th_phy(ke) is never read, so no result changes.
5. `order_val` on a zero-size array read arr(1); now returns 0 (only if fs_firebrand_gen_lim is tiny).
6. MPI tag collision (hang on 4 GPU 2x2, lead job 7895510, both paths, at the 00:07:00 history step). The likelihood
   gather/scatter with the master on history steps (`fs_mpi_sendbuffsize/_int/_real`, `nothing2send`,
   `recvbuffsize`, `recvfrompatch_*`) used the same tags (1000/2000/3000 + rank) as the particle exchange of the
   same step. Every rank sends its particle count to each neighbour (incl. the master) before the likelihood part,
   and the matching receives happen only at the end of the step, so MPI's non-overtaking order paired the master's
   likelihood receive with the particle message. In 7895510, rank 2 had ndep > 0 and sent 0 particles. The master read
   that 0 as rank 2's landing count, skipped it, and rank 2 waited forever for its frac/lkhd reply (rank 2's rsl
   stops after "pack AFTER"; ranks 0, 1, 3 reach open_hist_w). Fix: optional `tagoff` argument on those 7 routines;
   all likelihood calls pass `fs_tag_lkhd = 10000`. The particle and generation (4000/5000) messages are unchanged.
   1 rank never sends either kind, so 1-GPU results cannot change.
Not fixed (well defined, kept bug-for-bug): the "AGL" loop `z_at_w(:,kk,:) - z_at_w(:,1,:)` zeroes level 1 first, so
levels >= 2 stay ASL (on the hill the brands' k search sees ASL heights). Not fixed, not reached in the test: ksb(INT(nfuel_cat))
outside 1..204, hgt above the model top (k+1 > ke), fuel risk 0/0 when fgip = fmc_g = 0, UNPACK in fs_landing_mask (count = ndep, legal).

## Arithmetic differences device vs host path (GPU-vs-GPU gating)
- Device libm / instruction differences: `**` with real exponents (temp**1.5_dp, p_temp**1.5_dp, reyn**0.5, pdia_new4**0.25,
  pr**r1o3 and shmt**r1o3 are constants), SQRT, and the double-precision subexpressions the host statements already
  have (1000.0_dp*pres, 2.0_dp, ...: kept, so both paths evaluate the same mixed precision). FMA contraction in
  u*DT + x_m0, the interpolation sums, p_hyd and th8w (compiler's business).
- MIN/MAX with a NaN operand (termvel `MAX(MIN(HUGE, parta/partb), TINY)`, fuel risk `MIN(1, 0/0)`): x86 minss/maxss and
  the GPU min/max return different operands. Only reached for burnt-out brands (NaN diameter); both paths then zero or
  land the brand at the same cell.
- termvel `MAX(0.0_dp, hgt-drop)` (double literal, the base file's only W-0093) written as `MAX(ZERO_dp, h-drop)` in the
  device copy: same value (exact conversion), avoids a new warning.
- Exact by construction: all counts/compactions (integers, ordered), order_val ranks, fuel category table, the RNG
  sequence (host), the particle bookkeeping. fire2tile sums are sequential per cell in SUM order.

## Uninitialised locals
None read before written in the device code (all kernel privates assigned first; loc_p/loc_t/loc_d zeroed as upstream;
msgc zeroed per particle). Upstream `fmcg_2df` is not used by the device path.

## Compile check (cc1.sh, `tracks/OPT2/cc_F2SPOT/`, base copy in `cc_F2SPOT/base/`)
- module_firebrand_spotting_mpi.F: rc=0, warnings 0 (base 0), severe 0, implicit copy 0.
- module_firebrand_spotting.F: rc=0, warnings 1 (base 1: the same W-0093 in host termvel), severe 0,
  implicit copy 2 = the reduction scalars `cnt` of fs_count_gt_d / fs_count_pos_i_d only; every array is
  `default present`.
- Device code: 17 compute regions + 8 routine seq; SASS (cuobjdump + nvdisasm of the .o): 0 `(malloc)`/`(free)`.
- Lost-store scanner (phase 29, `--loose`, both files): 0 candidates (INOUT values go through local scalars).

## Risks / what the run must check
1. Spotting must not feed back: with spotting on (either path) every non-FS_* wrfout variable (LFN, FIRE_AREA,
   GRNHFX, U, V, W, T, QVAPOR, ...) must be bit-identical to the same binary with fs_firebrand_gen_lim=0.
2. Device repeat identity (all fields + per-step counts): the device path has no atomics and no float reductions.
3. Host vs device: per-step counts (Ngrdpts, relpts, active, removed, deposited, sent) identical until the first
   libm/FMA-driven landing-cell change; FS_* fields close (counts are integers stored as REAL).
4. `default(present)` on the managed registry arrays (fs_fire_ROSdt, fs_fire_area, fs_fuel_spotting_risk, fs_p_*) relies
   on managed memory being treated as present (as the whole port); a failure shows as "not present" at the first
   spotting kernel.
5. 4 GPU: particles crossing patches go through the host MPI path after the device advection; check rank-by-rank counts.
6. Optional: fs_firebrand_gen_levrand=.true. exercises random_seed/random_number (host, unchanged); upstream passes a
   seed array whose size is set by the release count, not by random_seed(size=), which may abort on any path.

## Namelist check on the pristine CPU build (login node, 1 process, `ideal_cpu/WRFV4.8.0/main/wrf.exe`, 7 min)
`namelist.input.spot` with run_minutes=7 (run dir in the session scratchpad): SUCCESS; the fire ignites at ~4.5 min (as in
the earlier phase 47 runs); 71 generation cycles, Ngrdpts > gen_lim in 68 (PACK + order_val path), 10592 release
points, 351 transport steps, 50666 brands deposited (FS_COUNT_LANDED_ALL), up to 20 spot-fire cells outside the
fire area (FS_LANDING_MASK), no MPI (1 rank). 0.64 s/step on one CPU core. So the 10 min GPU test generates and lands
firebrands from ~4.5 min on. The counts are not a reference for the port (upstream UNPACK overrun, no fixes).

## Test for the lead (`notes/F2SPOT_test/`)
- `namelist.input.spot`: case_hill namelist with run 10 min, history 60 s, `debug_level = 10` (spotting counts per step
  in rsl.error.*), and in &fire: `fs_array_maxsize=100000, fs_firebrand_gen_lim=50, fs_firebrand_gen_dt=5,
  fs_firebrand_gen_levels=5, fs_firebrand_gen_maxhgt=50, fs_firebrand_gen_levrand=.false., fs_firebrand_gen_mom3d_dt=4,
  fs_firebrand_max_life_dt=200, fs_firebrand_land_hgt=0.15, trackember=.false.` (wrfinput, namelist.fire,
  input_sounding from case_hill/).
- `test_spot.pbs` (qsub; BIN defaults to tracks/OPT2/bin/wrf.exe): 1 GPU nospot, dev x2, host x2 (WRF_FS_HOST=1);
  4 GPU nospot, dev x2, host. Prints RESULT lines (path, mean s/step) and the comparisons:
  (1) device/host repeat identity (cmp_wrfout.py), (2) non-FS variables of dev and host vs nospot (must be identical),
  (3) host vs dev FS_* fields + per-step counts, (4) device repeat counts.
- `cmp_spot.py DIR_A DIR_B`: per-variable diff split FS_* / other, per-rank per-step count comparison, and a sanity
  line per run (landed_all, max spot cells outside the fire area, generated releases, fire cells).

## Results (2026-10-21)
- Lead job 7895510 (OPT2/bin, before fix 6): 1 GPU dev = host byte identical (md5set 1216003a168b), repeats identical,
  0.0827 (host) -> 0.0588 (dev) s/step; 4 GPU dev and host hung at the 00:07:00 history step.
- 7897036: ORIGINAL code (phase 44 COMBINED2 binary 75c6695f), 4 GPU, same namelist: identical hang (rc=124, rank 2 stuck
  after "pack AFTER", ranks 0/1/3 at open_hist_w 00:07:00) -> upstream bug, fix 6.
- 7897045: private OPT2 rebuild with fix 6 -> `tracks/OPT2/bin_f2spot/wrf.exe` (sha256 0732f1b8...); lead's OPT2/bin untouched.
- 7897438 (`runs/spot_7897438`, test_spot.pbs with bin_f2spot): all 9 arms SUCCESS, 11 frames.
  1 GPU: dev = host = 1216003a168b (unchanged), repeats GATE PASS, nospot 0.0389 / dev 0.0587 / host 0.0809 s/step.
  4 GPU: dev r1 = r2 = host = a19a158439ac, nospot 0.0404 / dev 0.0608 / host 0.0712 s/step.
  Non-FS fields identical to nospot on 1 and 4 GPU (dev and host); host vs dev FS_* identical and per-step counts
  identical on every rank (1 GPU: 7264 release points, 35621 deposited, 7 spot cells; 4 GPU: 27795 deposited, 20 spot cells).
  Not exercised: no particle crossed a patch boundary in 10 min (mpi send away = 0 on all ranks), so non-empty particle
  messages are untested; the likelihood gather (fixed) is exercised.
