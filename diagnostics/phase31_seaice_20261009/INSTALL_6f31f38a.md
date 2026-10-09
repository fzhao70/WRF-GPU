# Production install 6f31f38a (2026-10-09, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `6f31f38aca1741ad653a892594a2d377418a2ecf2c04217a638d26e6cf2a927a`, real.exe `cc5dfced` (build 7775699, clean `./clean -a` build, 0 NVFORTRAN-S/F, sm_80 only, Cray MPICH + GTL, PnetCDF) |
| tree | `real_case_multires_derecho_build/build` = 0493240f tree + 3 files: `phys/module_sf_lake.F` (phase 30 LK_port, sha f45af656, tested binary 0b25608b), `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90` and `NoahmpDriverMainMod.F90` (phase 31 SI_gate = Noah-MP carrier stage 12, tested binary f8e0a94b); hashes `real_case_multires_derecho_build/provenance/PHASE31_INSTALL.txt`; a diff of the source tree against the backup shows exactly these 3 files |
| repo | branch `phase31_seaice_lake`: 4cd6e6858 (sources + records), 300b822b5 (README, patch chain) |
| patch chain | pinned submodules + `patches/` reproduce the build sources byte for byte (`install/PATCH_CHAIN.md`) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.0493240f` |
| staging | 7 ocean arms held during build and gates, then `stage_bins.sh`; 4 coastal and 4 WUS arms by hand; all 15 arms run 6f31f38a (sha256 checked) |

## Gates (6f31f38a vs 0493240f unless noted) - `install/cmp_identity.txt` (22/22 GATE PASS)

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat (120 s, history every step) | 7776317 | all byte identical |
| Thompson ocean and wet coast; Tiedtke moist coast and wet ocean; New Tiedtke moist ocean and wet coast; KF-Eta moist coast (600 s, history every step, cumulus IOFIELDS) | 7776318 | 7/7 byte identical |
| lake on (coast 5 km, phase 30 lake inputs): repeat; vs the tested LK_port 0b25608b; lake off on the lake inputs vs 0493240f | 7776319 | 3/3 byte identical |
| WUS 45 km and 9 km (sea ice), 10 steps, vs the tested SI_gate f8e0a94b | 7776320 | 2/2 byte identical |
| 1 km 8 A100, history at 20 min: ocean / coastal vs 0493240f and repeat | 7776321 | 4/4 byte identical |
| 5 km ocean 7-day vs COMB2 reference | 7776322 | **43/43** byte identical |
| 5 km coastal 7-day vs run 7690828 | 7776323 | **37/37** byte identical |
| 5 km coastal 7-day with the lake on: 6f31f38a (GPU lake) vs 0493240f (host lake, 7775704) | 7776324 | both SUCCESS, 292 lake points, 0 lake warnings, no NaN, lake ice 0; not identical (t=0 file only; day 7 T2 RMS 0.092 K, max 1.93 K; T_LAKE3D max 0.34 K) - reported, not gated (`install/logs/lake7d_old_vs_new.txt`) |

## Timing (mean s/step)

| case | job | 0493240f | 6f31f38a | change |
|---|---|---:|---:|---:|
| production 1 km 8 A100 ocean (A C C) | 7776321 | 0.19938 | 0.19943 / 0.19944 | +0.03% |
| production 1 km 8 A100 coastal | 7776321 | 0.20691 | 0.20716 / 0.20715 | +0.12% |
| coastal 5 km 4 A100 7-day, lake on | 7775704 / 7776324 | 0.09563 | 0.07473 | -21.9% |
| WUS 45 km 2 A100, 7-day production run (wall) | 7772968 / 7777045 | 1182 s | 656 s | -44.5% (CPU 1 node: 982 s) |
| WUS 9 km 4 A100, 7-day production run | 7772967 (stopped) / 7777046 | 2.31 s/step (first 2.3 days) | 0.477 s/step (4209 s) | -79% |

## Long runs started with this binary

* WUS 45 km 30-day GPU (7777047): SUCCESS, 10453 steps, 0.305 s/step, 3215 s, 31 wrfout files, 3 restart files (1.95 GB each).
* WUS 9 km 30-day GPU (7777048): crashed at 2013-08-11_00 writing the first restart (rank 2 SIGSEGV). Cause: the
  phase 21 64-bit quilt change covered the I/O server only; the compute-rank output buffer is still 32-bit
  (`frame/module_io_quilt_old.F` `int_local_output_cursor`, the `int_local_output_buffer` allocation size,
  `frame/pack_utils.c` `INT_PACK_DATA int *cursor`). A 9 km restart is ~12.4 GB from 4 compute ranks (~3.1 GB per rank
  > 2^31 bytes); history frames and the 1 km case stay below 2 GB per rank. Resubmitted without restarts (7777682).
* CPU 30-day 45 km (7776018, 1 node) and 9 km (7776019, 4 nodes): queued.

Scripts and specs: `install/{gate_cu.pbs,gate_wus.pbs,ab_hist.pbs,long_5km_7day.pbs,coast_7day.pbs,coast_lake_7day.pbs,cmp_pairs.sh}`,
`install/specs/`; job list `install/jobs.txt`.
