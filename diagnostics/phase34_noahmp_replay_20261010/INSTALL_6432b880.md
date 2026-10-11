# Production install 6432b880 (2026-10-10, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `6432b8801710589e...` (`real_case_multires_derecho_build/bin/SHA256SUMS`), real.exe `eb4fd07f` (build 7788821, clean build, 0 NVFORTRAN-S/F) |
| tree | `real_case_multires_derecho_build/build` = d2f854ed tree + Noah-MP carrier stage 13 (`patches/noahmp_gpu_port/13_host_replay_output_map.patch`, 1 file: `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90`); hashes `real_case_multires_derecho_build/provenance/PHASE34_INSTALL.txt`; all 55 live-source lines of `patches/noahmp_gpu_port/SHA256SUMS.txt` match; sources identical to the tested track `tracks/FIX` (7b3ebae9) |
| repo | branch `phase34_noahmp_replay` (from `phase32_quilt_client64` 0ee55b1d7) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.d2f854ed` |
| staging | 7 ocean arms held (HOLD_BINARY) during build and gates, then `stage_bins.sh`; by hand: 4 coastal, WUS 45 km and 9 km 30-day, EC-Earth3 6 km 30-day (was 6f31f38a); 15 bin dirs on 6432b880 (sha256 checked). `real_case_wus_45km_30d_gpu_pert{1,2,3}` left on 6f31f38a |

## Gates (6432b880 vs d2f854ed) - `install/cmp_identity.txt` (10/10 GATE PASS)

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat (unquilted, 120 s) | 7789511 | 6/6 byte identical |
| 1 km 8 A100, 2 quilt servers, history at 20 min: ocean / coastal vs d2f854ed and repeat | 7789512 | 4/4 byte identical |
| 5 km ocean 7-day vs COMB2 reference | 7789513 | **43/43** byte identical; 0.08634 s/step |
| 5 km coastal 7-day vs run 7690828 | 7789514 | **37/37** byte identical; 0.07425 s/step |

The replay path itself was tested on the track (README.md "Results", job 7788493): with the test hook, d2f854ed code
aborts at `NoahmpWRFmainMod.tmp.f90:802` exactly as the EC-Earth3 run did; the fixed code completes, the forced repeat is
bit identical, replayed columns are within 2.7e-5 relative of the GPU result and every other column is bit identical.

## Timing (1 km 8 A100, mean s/step, job 7789512, A = d2f854ed, N = 6432b880)

| case | A | N r1 / r2 | change |
|---|---:|---:|---:|
| ocean | 0.19946 | 0.19941 / 0.19942 | -0.03% |
| coastal | 0.20663 | 0.20634 / 0.20642 | -0.1% |
