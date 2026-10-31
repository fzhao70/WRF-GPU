# Production install aa14e7e7 (2026-10-31): phase 54, glacier-melted warning keeps the GPU result (branch `phase54_glacier_warning`)

User decisions 2026-10-31: install, switch the `real_case_som_4.7.0` chain to the new binary, commit (no push).

| item | value |
|---|---|
| binary | wrf.exe `aa14e7e7bf9d1e458479bffd38631ce9f68776b72df537fdbc5e5b4000c93a09`, real.exe `7034d8a0b1623e20e68159a69b7e2334c1fada63b59e4813ae0e09588a1c6d10` (`real_case_multires_derecho_build/bin/SHA256SUMS`); clean build `build_a100.pbs` job 8030535 (frozen `provenance/configure.wrf.a100_derecho_craympich`, 0 error lines other than the excused `submodules] Error 128 (ignored)`, 1607 accelerator regions (65c142a3: 1606; +1 = `NoahmpGpuStatusReplay`), sm_80 only, PnetCDF 1959 symbols, Cray MPICH + GTL) |
| content | 65c142a3 + `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90` (82d42ca7 -> 02519645; `provenance/PHASE54_INSTALL.txt`; `diff -rq` vs `build.65c142a3`: only this file). Same file as `patches/noahmp/noahmp.patch` on the branch produces (cmp) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.65c142a3` (`sha256sum -c` OK, `diff -rq` identical to the pre-install tree) |
| WRF-Hydro | `bin_hydro/wrf_hydro.exe` db84adae unchanged (not rebuilt) |
| staging | 7 ocean arms held (HOLD_BINARY, `install/holds_created.txt`) during the build, holds removed after the gates, `stage_bins.sh` (7 arms); by hand: coastal 1 km 4/8 A100, 2.5 km, 5 km; EC-Earth3 6 km; WUS 45 km, WUS 45 km FDDA, WUS 9 km (logs `install/logs/`). 15 arm bin dirs on aa14e7e7 |
| som chain | `real_case_som_4.7.0/bin` switched f01e2f83 -> aa14e7e7 during segment 2014-02-17_00 (job 8030921, which keeps f01e2f83); segments from 2014-02-27_00 on run aa14e7e7; f01e2f83 kept in `bin/prev_f01e2f83/` |

## Gates

| gate | job | result |
|---|---|---|
| track FIX (`tracks/FIX/bin`, c895b39c), see `README.md` | 8029667-70 | Sep 20 9 km 0.547 -> 0.232 s, 0 replays; Aug 21 identical; 5 km 10/10; 7-day 43/43 + 37/37 |
| installed aa14e7e7, 5 km 10 arms | 8031347 | 10/10 wrfout byte identical to FIX (8029668) and to 65c142a3 (phase52 8024362) |
| installed aa14e7e7, WUS 9 km 1 h restarts 2013-09-20 / 2013-08-21 | 8031348 | wrfout byte identical to FIX (00 and 01 UTC, both dates); Sep 20 0.2322 s/step, 0 replays, 23 message lines |
