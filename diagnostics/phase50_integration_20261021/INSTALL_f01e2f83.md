# Production install f01e2f83 (2026-10-21): phases 44 + 46-49 (branch `phase50_integration`)

| item | value |
|---|---|
| binary | wrf.exe `f01e2f83956b62e1...`, real.exe `a034f8d5` (`real_case_multires_derecho_build/bin/SHA256SUMS`; build job 7899456, clean build with `build_a100.pbs`, staged by `stage_only.sh` job 7900267: 0 NVFORTRAN-S/F, sm_80 only, PnetCDF resolved) |
| hydro | `real_case_multires_derecho_build/bin_hydro/wrf_hydro.exe` `db84adae` (job 7899459; separate `WRF_HYDRO=1` build of the same source; `rt_option = 2` keeps the host code) |
| content | 53327d25 + phase 44 (MYJ PBL + sfclay, MYNN PBL, HAILCAST) + phase 46 WRF-Solar + phase 47 WRF-Fire (+ open-BC advection) + phase 48 LES NBA / 3-D Smagorinsky + phase 49 WRF-Hydro, and the gpu-porting ACCQ/IDLE/T2 changes that were in the repository but not in 53327d25. Source = branch `phase50_integration` `e47cf2c61` (pushed) + Noah-MP carrier stage 15 |
| tree | `build/WRFV4.8.0` <- every tracked file of e47cf2c61 that differed (2316 files, 56 in dyn_em/phys/share/hydro/main/RSL; before/after hashes in `provenance/PHASE50_INSTALL.txt`), `patches/noahmp_gpu_port/15_wrf_hydro_exchange_on_gpu.patch` applied, `sha256sum -c patches/noahmp_gpu_port/SHA256SUMS.txt` 70/70 OK, `configure.wrf` kept frozen. Model sources equal the tested combined tree `tracks/ALL/tree` except `hydro/Routing/Noah_distr_routing.F90` (rt_option 2 selector; not in wrf.exe) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.53327d25` (`sha256sum -c` OK, `diff -rq` identical to the pre-install tree) |
| staging | 7 ocean arms held (HOLD_BINARY) during the build; holds removed after the gates, `stage_bins.sh` (7 arms), by hand: 4 coastal, EC-Earth3 6 km, WUS 45 km, WUS 45 km FDDA, WUS 9 km: 15 arm bin dirs on f01e2f83, 0 left on 53327d25 |
| build note | the repository Makefile's `submodules` target runs git in the build tree and logs `make[2]: [Makefile:643: submodules] Error 128 (ignored)`; `build_a100.pbs`'s error grep counts it as a failure (false). `stage_only.sh` (which ignores it) re-ran every check and staged |

## Gates on the installed binary (all against the tested phase 50 combined build, `RESULT.md`)

| gate | job | result |
|---|---|---|
| 5 km production-physics arms (ocean, coastal, glacier, Thompson, Noah, MYJ ocean/coast, MYNN ocean/coast, MYNN+MYJ coast) | 7900268 | 10/10 whole-file byte identical to the combined build (7898139), which is identical to COMBINED2 |
| CONUS 6 km 8 A100, 1 h: production, WRF-Solar REF/refmp/swint1/aer2/icloud3/mp28/mp28+aer3, MYJ/MYNN/HAILCAST, repeat | 7900269 | 12/12 checksums equal (`runs/conus_inst_md5.txt`) |
| 7-day ocean / coastal | 7900270 / 7900271 | 43/43 and 29/29 files byte identical to the COMBINED2 7-day runs; 0.08189 / 0.06959 s/step (53327d25 install: 0.08396 / 0.07187) |
| restart (continuous vs restart at 06 h, 6 arms ysu/myj/mynn x ocean/coast) | 7900272 | 12 h output bit identical in all 6 arms; the 06 h restart-frame diagnostics (LAI, U10E/V10E, MAXMF, MAXWIDTH) differ exactly as in the phase 44 restart gate (same fields and counts) |
| LES em_les 129^2, sfs 0/1/2, sfs1+km3, 1 and 4 GPU | 7900273 | 16/16 pass (byte identical to phase 48 OPT; repeats identical) |
| WRF-Fire hill_simple (default 1/4 GPU, fire off, upwinding 0/4, split 1, Truncated Gaussian, repeat) | 7900274 | 9/9 checksums equal to phase 47 OPT2 |

Hydro (wrf_hydro.exe), spotting and rain were gated on the combined build (`RESULT.md`): hydro 25 arms equal to phase 49
OPT2, spotting 1/4 GPU device = host, rain equal to phase 47 OPT. The 7-day scripts' built-in references (phase 19 COMB2,
coastal run 7690828) predate the phase 38 device TH2 loop and differ from every build (COMBINED2 included) in TH2 only.
