# Production install d2f854ed (2026-10-10, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `d2f854edb495ae36798aab4fc1b988d558a066b6feaaa748344318ac38ef7bd7`, real.exe `16ab554e` (build 7779220, clean build, 0 NVFORTRAN-S/F) |
| tree | `real_case_multires_derecho_build/build` = 6f31f38a tree + 4 files from `tracks/Q64C/tree` (tested binary 58902cef): `frame/module_io_quilt_old.F`, `frame/collect_on_comm.c`, `frame/pack_utils.c`, `frame/module_quilt_outbuf_ops.F`; hashes `real_case_multires_derecho_build/provenance/PHASE32_INSTALL.txt` |
| repo | branch `phase32_quilt_client64` (from `phase31_seaice_lake` 181df6933) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.6f31f38a` |
| namelists | `nocolons = .true.` added to `&time_control` of all 30 run namelists (`namelist.input`, `.7day`, `.verify` of the GPU arms; the 4 CPU WUS cases); README_Build_Run.md section 4f |
| staging | 7 ocean arms held during build and gates, then `stage_bins.sh`; 4 coastal and 2 WUS 30-day arms by hand; all 13 run d2f854ed (sha256 checked). The 7-day WUS arms `real_case_wus_{9km,45km}_derecho_*` were found deleted on 2026-10-10 (not by this install); `real_case_ecearth3_2030_6km_30d_derecho_8a100` (new, not part of this install) left on 6f31f38a |

## Gates (d2f854ed vs 6f31f38a unless noted) - `install/cmp_identity.txt` (10/10 GATE PASS)

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat (unquilted, 120 s) | 7779381 | 6/6 byte identical |
| 1 km 8 A100, 2 quilt servers, history at 20 min: ocean / coastal vs 6f31f38a and repeat | 7779382 | 4/4 byte identical |
| 5 km ocean 7-day vs COMB2 reference (namelist now with nocolons) | 7779383 | **43/43** byte identical |
| 5 km coastal 7-day vs run 7690828 (nocolons: the hourly wrfverify files are named with underscores; compared with the reference of the same time) | 7779384 | **37/37** byte identical |
| WUS 9 km and 45 km (30-day arms), quilted, 6 h + restart at 6 h, vs the tested track 58902cef | 7779407-7779410 | 8/8 + 8/8 byte identical (incl. the 12.4 GB and 1.95 GB restarts) |
| WUS 9 km restart continuation 06->07 h vs continuous 7 h (production binary) | 7779436 / 7779437 | 281/281 variables bitwise identical; only START_DATE differs (`install/logs/cmp_continuation.txt`) |

Track tests (README.md "Results"): unit test 2.5 GiB PASS; base 6f31f38a reproduces the restart SIGSEGV; quilted 12.4 GB
restart byte identical to the unquilted one.

## Timing (1 km 8 A100, mean s/step, job 7779382, A = 6f31f38a, C = d2f854ed)

| case | A | C r1 / r2 | change |
|---|---:|---:|---:|
| ocean | 0.19916 | 0.19923 / 0.19949 | +0.1% |
| coastal | 0.20656 | 0.20707 / 0.20694 | +0.2% |

Within the run-to-run spread (track A/B 7778011: ocean -0.06%, coastal +0.01%).
