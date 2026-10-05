# Production install 806196dd (2026-10-04, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `806196dd0258578cee47fb48afce4ba807c007d67f7060d41769c444b8cecab6`, real.exe `4d712413dd36df16...` (build 7711651, clean) |
| tree | `real_case_multires_derecho_build/build` = b526870f tree + 35 files from `06_combined/track/tree` (33 Noah-MP, `phys/Makefile`, `phys/module_sf_noahlsm.F`); per-file hashes `real_case_multires_derecho_build/provenance/PHASE22_INSTALL.txt` |
| carrier | `patches/noahmp_gpu_port/10_urban_glacier_on_gpu.patch`, `11_land_driver_and_no_device_malloc.patch`; stage-09 sources + 10 + 11 reproduce the tested tree byte for byte; `SHA256SUMS.txt` live sources (55 files) pass in the production tree |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.b526870f`; coastal arms keep `bin/prev_cdec3cf4/` |

Gates:

| gate | job | result |
|---|---|---|
| 806196dd vs tested 43503389, 5 km ocean / coastal / glacier / Noah LSM | 7711657 | all byte identical (`06_combined/gates/7711657/cmp.txt`) |
| 5 km ocean 7-day vs COMB2 reference | 7711658 | **43/43** byte identical, mean 0.09378 s/step |
| 5 km coastal 7-day vs cdec3cf4 run 7690828 | 7711659 | **37/37** (29 wrfout + 8 wrfverify) byte identical, mean 0.08227 s/step |

Staging: `build_a100.pbs` auto-staged the 7 ocean arms (5 km 1/2/4, 2.5 km 2/4, 1 km 4/8) when the build finished, before
the gates (known build-script behaviour); the 4 coastal arms were staged by hand after the gates. All 11 arms: 806196dd.
