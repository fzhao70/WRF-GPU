# RADTHOM: device-resident radiation path for Thompson (mp_physics = 8) (2026-10-12)

Track only, NOT installed. Base = production 54f923a7. Track R1 = 54f923a7 + one gate change.

## What Thompson needed

`residency_supported` (`phys/module_radiation_driver.F:1349-1367` in 54f923a7) was the only `mp_physics == 6` test on the
radiation path (grep of dyn_em/, phys/module_radiation_driver.F, module_ra_rrtmg_{lw,sw}.F, share/, frame/). With
Thompson it was `.false.`, so the 21 `!$acc ... if(residency_supported)` loops, `ozn_time_int` (host), `ozn_p_int` (host
instead of `ozn_p_int_resident`) and `solar_eclipse` (host instead of the zero fill) ran on the host.

Thompson vs WSM6 on this path, checked in the source:

| item | WSM6 (6) | Thompson (8) | consequence |
|---|---|---|---|
| has_reqc/i/s | 1 (`module_physics_init.F:1072-1112`, use_mp_re default 1, RRTMG) | 1 (same list) | identical RRTMG branch (inflglw/inflgsw = 3) |
| re_cloud/re_ice/re_snow writer | WSM6 device kernel | Thompson device kernel `mp_gt_driver` (`module_mp_thompson.F:1997-2007`, thom_gpu path; host path only if `diagflag .and. do_radar_ref == 1`, do_radar_ref = 0 in all gate namelists) | grid state arrays (managed allocatables, no separate device copy) |
| re_* reader | RRTMG device loops `module_ra_rrtmg_lw.F:~14847`, `module_ra_rrtmg_sw.F:~13926` (independent of residency_supported) | same | unchanged by R1: already read on the device in 54f923a7 |
| F_QC/F_QI/F_QS | all true | all true | same loops (qc/qi save/restore, rad_qc_temp) |
| cldfra (icloud = 1) | `cal_cldfra1` device kernel (unconditional) | same; MP 8 takes the `F_QI .and. F_QC .and. F_QS` branch like MP 6 | no change |
| icloud = 3 (cal_cldfra3), FER/P3/ISHMAEL/GSFC branches, aercu/icloud_cu/KF cldfra | not used | not used (gate still requires icloud = 1, icloud_cu = 0, aercu_opt = 0) | stays host-only, excluded |

No Thompson-specific array is read by the resident loops; nothing new needed porting.

## Change (track `tracks/R1/tree/WRFV4.8.0`, patch `tracks/R1/R1.patch`)

`phys/module_radiation_driver.F:1355`: `mp_physics == 6` -> `(mp_physics == 6 .or. mp_physics == 8)`, + 3 comment lines
(1349-1351). All other gate conditions unchanged (RRTMG LW/SW, icloud = 1, swint_opt = 0, solar_opt = 0, sw_eclipse = 0,
icloud_cu = 0, aercu_opt = 0, aer_opt = 0, id = 1, num_tiles = 1, kts = 1, no slope_rad/topo_shading, F_QV/QC/QI/QS, QI_BL present).

Provenance: track tree = `cp -a` of `real_case_multires_derecho_build/build/WRFV4.8.0` (main/wrf.exe sha 54f923a7);
sha256 of all 9155 files identical before editing (`logs/src_sha.txt` = `logs/track_sha_pre.txt`); after the edit
only `phys/module_radiation_driver.F` differs (`logs/track_src_sha_post.txt`).

Build: job **7803737** (`infra/build.pbs`), rc 0, module_radiation_driver recompiled; R1 wrf.exe sha256 **d1d06c2e**
(`tracks/R1/bin/SHA256SUMS`).

## Gates: job 7803944 (`infra/ab.pbs`, deg0077+deg0079, 8 A100 4x2, quilted, untraced)

18 passes rc = 0, all SUCCESS COMPLETE. md5 of every wrfout file (`runs/7803944/<case>_<arm>_r<n>/wrfout.md5`):

| case | base 54f923a7 | R1 | verdict |
|---|---|---|---|
| ocean 1 km WSM6 20 min | 2f854bc93700 (r1) | 2f854bc93700 (r1, r2) | byte identical, repeat identical |
| ocean 1 km mp_physics = 8 20 min | afd5d31ff86f (r1, r2) | afd5d31ff86f (r1, r2) | byte identical, repeat identical |
| coastal 1 km 20 min | f68b1ba9ee3e (r1) | f68b1ba9ee3e (r1, r2) | byte identical, repeat identical |
| CONUS 6 km Thompson 2 h (hist 0/1/2 h, 13 radiation calls timed + step 1) | f2b053fee22b (r1-r4) | f2b053fee22b (r1-r4) | byte identical, repeat identical |

Field check `infra/cmp_wrfout.py` on the r1 outputs (`runs/7803944/cmp_wrfout.txt`): all 4 cases bytes_identical, all
variables bit identical (CONUS 3 frames x 281 vars, incl. CLDFRA, SWDOWN, GLW, OLR). CONUS is cloudy by 1 h
(QCLOUD max 3.06e-3, QICE 1.63e-3, QSNOW 3.50e-3; 1.85 M of 45.1 M CLDFRA > 0 at 2 h), so the cloud/effective-radius
path is exercised. ULP measurement not needed (0 ULP). The CONUS md5 set also equals job 7795554 (6432b880).

## Timing (same job, 147 timed steps per pass after dropping 3; ordinary = steps < 3 x median; `runs/7803944/summary.txt`)

| case | metric | base mean [min-max] (n) | R1 mean [min-max] (n) | delta |
|---|---|---|---|---|
| CONUS | radiation step (13) s | 1.5168 [1.5143-1.5214] (4) | 1.2499 [1.2486-1.2518] (4) | **-17.6%** (-267 ms) |
| CONUS | ordinary median s | 0.20764 [0.20735-0.20787] (4) | 0.20225 [0.20190-0.20258] (4) | -2.6% |
| CONUS | mean step s | 0.32053 [0.32018-0.32085] (4) | 0.29249 [0.29234-0.29267] (4) | **-8.75%** |
| ocean Thompson | radiation / ordinary median / mean | 1.7115 / 0.19565 / 0.22689 (2) | 1.3462 / 0.19010 / 0.21412 (2) | -21.4% / -2.8% / -5.6% |
| ocean WSM6 | mean | 0.19941 (1) | 0.19955 [0.19930-0.19981] (2) | +0.07% (noise) |
| coastal | mean | 0.20685 (1) | 0.20699 [0.20690-0.20709] (2) | +0.07% (noise) |

CONUS order base R1 R1 base R1 base base R1: ranges do not overlap. The ordinary-step gain (no host code changed for
ordinary steps) is measured, cause not isolated (likely the end of the host migration of qc/qi/RTHRATEN/cldfra
pages each radiation cycle).

## Fault trace (optional): job 7803946 (`infra/prof_uvm.pbs`, CONUS only, = 7803208 recipe), analysis 7804511

`uvm/runs/7803946/conus/uvm/summary_by_type.csv` vs `../uvm/runs/7803208/conus/uvm/summary_by_type.csv` (54f923a7):

| per radiation step (mean 8 ranks) | 54f923a7 | R1 |
|---|---:|---:|
| CPU faults | 886 | **145** (ocean WSM6 reference: 152) |
| UVM DtoH copies / MB | 1934 / 273 | 314 / 19.6 |
| kernel-idle gaps with faults, no MPI, ms | 219 | **16.4** |
| traced step wall ms | 1039 | 729 |

Ordinary steps: 62.2 -> 61.2 faults/step. All radiation-driver entries of the old list (qc/qi save/restore copies,
RTHRATENLW copy, ozn_p_int, cldt product, RTHRATEN/rad_cemiss/GSW zeroing) are gone; only `calc_coszen` remains
(10 faults/step, host by design: device sin/cos breaks identity). Caveat: R1 runs faster, so its trace window
(after 215 s) holds 3 radiation + 57 ordinary steps per rank and no history write (base: 5 + 103 + 1).

## Verdict

PASS: Thompson can use the resident radiation path with a one-line gate change; all four gates byte identical and
repeat identical; CONUS radiation step -17.6%, mean step -8.75%. Not installed.

## Files

`tracks/R1/R1.patch`, `tracks/R1/module_radiation_driver.F.orig`, `infra/{build.pbs,ab.pbs,cmp_wrfout.py,prof_uvm.pbs,
rank_nsys_uvm.sh,uvm_cpuf.py,analyze.pbs}`, `runs/7803944/`, `uvm/runs/7803946/`, `logs/`, `base/` (54f923a7 copy).
