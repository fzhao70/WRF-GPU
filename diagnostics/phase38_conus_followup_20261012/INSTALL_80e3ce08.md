# Production install 80e3ce08 (2026-10-13, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `80e3ce081ec931fd...` (`real_case_multires_derecho_build/bin/SHA256SUMS`), real.exe `a7fa5a40` (build 7806236, clean build, 0 NVFORTRAN-S/F, `maxregcount:96` on the Thompson compile line) |
| content | C1 = 54f923a7 + T14 (Thompson kernel) + R1 (Thompson radiation residency) + V3 (small CPU-fault fixes, incl. Noah-MP carrier stage 14) + TH2 (Noah-MP TH2 loop on the GPU). Tested track: `combined/tracks/C1` (binary ac4ee4f1), `combined/RESULTS.md` |
| tree | `real_case_multires_derecho_build/build` = 54f923a7 tree + 8 files from repo commit b68ed2541 + `patches/noahmp_gpu_port/14_seaice_prepare_on_device.patch` (`--fuzz=0 -p0`); before -> after sha256 in `real_case_multires_derecho_build/provenance/PHASE38_INSTALL.txt`. All 9155 source files equal the C1 tree manifest (`combined/logs/track_post.sha256`); carrier `SHA256SUMS.txt` 55/55 live lines OK |
| repo | branch `phase38_conus_followup` (from `phase37_conus_scalar_fix` 0ba164c84): source + carrier stage 14 + phase 38 records b68ed2541 |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.54f923a7` |
| staging | the 7 ocean arms were still held (HOLD_BINARY from the phase 37 install, on b86d691f) during build and gates; holds removed, then `stage_bins.sh`; by hand: 4 coastal, WUS 45 km and 9 km 30-day, WUS 45 km FDDA 30-day, EC-Earth3 6 km. 15 bin dirs on 80e3ce08 (sha256 checked); each old bin kept as `bin.b86d691f` (EC-Earth3: `bin.54f923a7`; its `bin.b86d691f` kept). `real_case_wus_45km_30d_gpu_pert{1,2,3}` left on 6f31f38a |

## Gates (80e3ce08 vs tested C1 ac4ee4f1; `install/cmp_identity.txt`, 16/16 GATE PASS)

Same sources as C1, so the gate is whole-file byte identity (TH2 included) against the C1 outputs of the combined gates.

| gate | job | result |
|---|---|---|
| 5 km 4 A100, 3 steps: ocean, coastal, glacier, Thompson mp=8, Noah LSM sf=2 | 7806242 | 5/5 byte identical to C1 (combined gate 7805592); repeats 5/5 identical |
| WUS 45 km (sea-ice tile) and 9 km, 10 steps | 7806243 | 2/2 byte identical to C1 (7805593); repeats 2/2 identical |
| 1 km 8 A100 quilted, 20 min: ocean / coastal | 7806244 | byte identical to C1 (7805594 r1); md5set ocean 10454a000a81, coastal fa3c828dd933 = C1, both repeats |
| comparison | 7807221 | `cmp` per file, `install/infra/cmp_identity.pbs` |

C1 vs 54f923a7 (combined/RESULTS.md): all variables except TH2 bit identical on every gate incl. ocean 7-day 43/43
and coastal 7-day 37/37; TH2 <= 2 ULP (user-accepted).

## Timing (1 km 8 A100, job 7806244, A = 54f923a7, N = 80e3ce08)

| case | A mean s/step | N r1 / r2 | change | ordinary median A -> N |
|---|---:|---:|---:|---:|
| ocean | 0.19920 | 0.19388 / 0.19385 | -2.7% | 0.17556 -> 0.17009 / 0.17011 |
| coastal | 0.20675 | 0.20131 / 0.20139 | -2.6% | 0.18313 -> 0.17759 / 0.17771 |

CONUS 6 km 7-day rerun on 80e3ce08 (job 7807315): main loop 5280.5 s vs 6386.4 s on 54f923a7 (run 7800936, -17.3%); 4.49x the 4-node CPU run, 8.98 per node; all 8 wrfout files vs 7800936: every variable except TH2 bit identical, TH2 <= 2 ULP (job 7807944). Record: `conus7d/README.md`.
