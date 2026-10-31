# Production install 65c142a3 (2026-10-31): phase 52, WSM5 and WSM7 on the GPU (branch `phase52_wsm5_wsm7`)

User decisions 2026-10-30: GPU-vs-GPU gating accepted for WSM5/WSM7 (binary B is the GPU reference); the oracle is
removed from the source (kept as patches); install and commit; no 7-day/restart runs with mp 4/24.

| item | value |
|---|---|
| binary | wrf.exe `65c142a347e8a11a2b47cfaa454140380ae04886a0a55196582de372aceddceb`, real.exe `b4bbdf4b938edc2473a5037b089b8222020266d13b58ffe88a2f5e6e3abce0a0` (`real_case_multires_derecho_build/bin/SHA256SUMS`); clean build `build_a100.pbs` job 8024002 (frozen `provenance/configure.wrf.a100_derecho_craympich`, 0 error lines other than the excused `submodules] Error 128 (ignored)`, 1606 accelerator regions, sm_80 only, PnetCDF 1959 symbols, Cray MPICH + GTL); `stage_only.sh` not needed |
| content | f01e2f83 + `phys/module_mp_wsm5.F` (a7d47a44...), `phys/module_mp_wsm7.F` (b0fa0f94...), `phys/module_radiation_driver.F` (2b1ea6fc...; mp_physics 4 and 24 in `residency_supported`). Before/after hashes: `real_case_multires_derecho_build/provenance/PHASE52_INSTALL.txt`; `diff -rq` vs the previous tree: only these 3 files |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.f01e2f83` (`sha256sum -c` OK, `diff -rq` identical to the pre-install tree) |
| WRF-Hydro | `bin_hydro/wrf_hydro.exe` db84adae unchanged (not rebuilt) |
| staging | 7 ocean arms held (HOLD_BINARY) during the build, holds removed after the gates, `stage_bins.sh` (7 arms); by hand: coastal 1 km 4/8 A100, 2.5 km, 5 km; EC-Earth3 6 km; WUS 45 km, WUS 45 km FDDA, WUS 9 km. 15 arm bin dirs on 65c142a3 (logs `install/logs/`). Not touched: `real_case_som_4.7.0/bin` (f01e2f83; a chained run, job wus9_som_thom, copies that bin every segment; not in the phase 50 staging set) |

## Sources (oracle removed = build C)

C = B with every `WSM_ORACLE_BEGIN..END` block (pristine `*_orc` copies, capture/compare/report code, env switch) and
the RECURSIVE attribute removed; verified independently: B minus its oracle lines (check_port.py mask) == C byte for
byte (2348 / 3358 lines kept, 1915 / 3011 removed). `tracks/PORT/patches/oracle_wsm5.patch`, `oracle_wsm7.patch`
(`patch -p1` on C) restore B byte for byte. check_port.py on C: C1-C7, C10-C12 PASS (C8/C9 are the oracle checks).

## Gates

| gate | job | result |
|---|---|---|
| build C (`tracks/PORT/bin_C`, sha256 `cf1aae94753617c439bc063b2e88dbbefaa30147137a8e99984f290d9ae7b6ec`) | 8023753 | OK |
| C vs B, CONUS 6 km 8 A100 1 h | 8023788 | mp 4 `10ac68703976`, mp 24 `f8fb06122f6c` = B; Thompson `650588bce9c7` = f01e2f83 |
| C, 5 km production-physics arms (ocean, coastal, glacier, Thompson, Noah, MYJ ocean/coast, MYNN ocean/coast, MYNN+MYJ coast) | 8023789 | 10/10 wrfout byte identical to f01e2f83 (gate 8017002) |
| C, 7-day ocean / coastal | 8023790 / 8023791 | 43/43 and 37/37 byte identical to the phase 50 f01e2f83 runs 7900270 / 7900271 |
| installed 65c142a3, CONUS 1 h | 8024361 | mp 4 `10ac68703976`, mp 24 `f8fb06122f6c`, Thompson `650588bce9c7`: identical to C (and B) |
| installed 65c142a3, 5 km 10 arms | 8024362 | 10/10 byte identical to C (8023789) and to f01e2f83 (8017002) |

Performance (installed, CONUS 1 h mean s/step): WSM5 0.2257 (f01e2f83 host WSM5 1.2583), WSM7 0.2458 (2.5143),
Thompson 0.2485 (0.2484). Phase record: `RESULT.md`.
