# Production install b86d691f (2026-10-11, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `b86d691f9081eea5...` (`real_case_multires_derecho_build/bin/SHA256SUMS`), real.exe `8b6382cb` (build 7792241, clean build, 0 NVFORTRAN-S/F) |
| tree | `real_case_multires_derecho_build/build` = 6432b880 tree + 5 files from `tracks/SPN/tree` (tested binary f394d995): `dyn_em/module_first_rk_step_part1.F`, `external/RSL_LITE/f_xpose.F90`, `phys/module_fdda_spnudging.F`, `phys/module_fddagd_driver.F`, `dyn_em/module_big_step_utilities_em.F`; before -> after sha256 in `real_case_multires_derecho_build/provenance/PHASE33_INSTALL.txt` (the 6432b880 versions of all 5 were identical to the d2f854ed base of the track; phase 34 changed only `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90`) |
| repo | not committed (working tree unchanged except README.md / README_Current_States.md) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.6432b880` |
| staging | 7 ocean arms held (HOLD_BINARY) during build and gates, then `stage_bins.sh`; by hand: 4 coastal, WUS 45 km and 9 km 30-day, EC-Earth3 6 km; 15 bin dirs on b86d691f (sha256 checked). `real_case_wus_45km_30d_gpu_pert{1,2,3}` left on 6f31f38a. EC-Earth3 job 7792233 (started on 6432b880 before staging) runs its own copy in `runs/7792233` |

## Gates (b86d691f vs 6432b880; job IDs in `install/jobs.txt`, verdicts in `cmp_identity.txt`)

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat (unquilted, 120 s) | 7792242 | 6/6 byte identical |
| 1 km 8 A100, 2 quilt servers, history at 20 min: ocean / coastal vs 6432b880 and repeat | 7792243 | 4/4 byte identical |
| 5 km ocean 7-day vs COMB2 reference | 7792244 | **43/43** byte identical; 0.08596 s/step |
| 5 km coastal 7-day vs run 7690828 | 7792245 | **37/37** byte identical; 0.07381 s/step |
| FDDA on (grid_fdda 2, EC-Earth3 6 km, 8 A100, 3 steps): repeat, and vs tested f394d995 run (7790239) | 7792246 | 2/2 byte identical |

## Timing (1 km 8 A100, mean s/step, job 7792243, A = 6432b880, N = b86d691f)

| case | A | N r1 / r2 |
|---|---:|---:|
| ocean | 0.19931 | 0.19940 / 0.19930 |
| coastal | 0.20695 | 0.20671 / 0.20677 |

FDDA-on correctness and speed (track tests, README.md): tendencies vs host FFT 2e-6 relative; GPU vs CPU PASS (job 7787789);
6 h EC-Earth3 6 km 8 A100: 0.3555 s/step on vs 0.3357 off (+5.9% mean, +7.0% median); host FFT was 7.37 s/step.
Memory: 18 extra 3-D fields + PBL weights = 0.56 GB per GPU (113,000 columns), plus 80 MiB static gather buffers on
every run of this binary (also with FDDA off).
