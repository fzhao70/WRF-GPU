# Production install 08fc4a2a (2026-10-14): periodic_y edge rows of `compute_diff_metrics` on the GPU

| item | value |
|---|---|
| binary | wrf.exe `08fc4a2a1bc68d1e...`, real.exe `aaf27c2b` (`real_case_multires_derecho_build/bin/SHA256SUMS`; build 7824969, clean build, 0 NVFORTRAN-S/F, 1225 accelerator regions vs 1221 for c42f4a4e) |
| content | c42f4a4e + phase 41 (repo commit cb7ccbb20): `!$acc parallel loop gang vector collapse(2) async(1)` before the 4 `periodic_y` edge-row loops (`zy` at `jde` and `jds`) in `compute_diff_metrics`, `dyn_em/module_diffusion_em.F` (`P1.patch`) |
| provenance | The production file equals `cb7ccbb20^` (sha256 `125cd3bc`), so the repo-root version (= cb7ccbb20, `b032bc51`, equal to the P1 track file) was copied unchanged (`install/logs/provenance_check.txt`, `install/logs/P1.diff`: +4) |
| tested track | `tracks/P1/tree` = copy of the production build tree (manifest `infra/src_tree.sha256` = `install/logs/src_prod.sha256`) + the 1 file. Build 7821431 (`infra/build.pbs`): rc 0, P1 wrf.exe `6504eaab`. em_les periodic_x/periodic_y (129 x 129 x 40, 30 min), job 7821571: P1 byte identical to c42f4a4e on 1 A100 (md5set 45d3630d71ee) and 4 A100 2x2 (8dc5bc507872), repeats identical |
| tree | `real_case_multires_derecho_build/build` = c42f4a4e tree + the 1 file (before -> after sha256 in `real_case_multires_derecho_build/provenance/PHASE41_INSTALL.txt`); `install/logs/tree_post.sha256` differs from `install/logs/src_prod.sha256` in that file only (9157 files, 120 symlinks) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.c42f4a4e` (build.c42f4a4e verified against `install/logs/src_prod.sha256` and `install/logs/prod_links.txt`) |
| staging | 7 ocean arms held (HOLD_BINARY) during build 7824969; holds removed after the gates, then `stage_bins.sh`; by hand: 4 coastal, WUS 45 km and 9 km 30-day, WUS 45 km FDDA 30-day, EC-Earth3 6 km. 15 bin dirs on 08fc4a2a (sha256 checked, `install/logs/staged_15.txt`); each old bin kept as `bin.c42f4a4e` |

## Gates, installed 08fc4a2a: whole-file byte identity (`install/cmp_install_identity.txt`, job 7825643, 27/27 PASS)

| gate | job | result |
|---|---|---|
| 5 km 4 A100, 3 steps: ocean, coastal, glacier, Thompson mp=8, Noah LSM sf=2 | 7825376 | 5/5 byte identical to the c42f4a4e outputs of phase 39 install gate 7811453; repeats 5/5 identical |
| WUS 45 km (sea-ice tile) and 9 km, 10 steps | 7825377 | 2/2 byte identical to c42f4a4e (7811454); repeats 2/2 identical |
| 1 km 8 A100 quilted, 20 min: ocean / coastal | 7825378 | byte identical to c42f4a4e (7811455 r1); md5set ocean 10454a000a81, coastal fa3c828dd933 = c42f4a4e, both repeats |
| CONUS 6 km 8 A100, `grid_fdda = 1` 3 steps (history every step) and 6 h, `grid_fdda = 2` 6 h | 7825379 | 3/3 byte identical to c42f4a4e (7811456) |
| em_les periodic, 1 A100 and 4 A100 (2x2), order N P1 P1 N (`install/infra/les_ab.pbs`) | 7825380 | byte identical to P1 in the same job and to P1 of 7821571; repeats identical (md5set 45d3630d71ee / 8dc5bc507872, as in 7821571) |

## 7-day gates (`install/infra/ocean_7day.pbs`, `install/infra/coast_7day.pbs`)

| run | job | result |
|---|---|---|
| ocean 7-day | 7825381 | 0.08365 s/step (A1 0.08368); vs the c42f4a4e-source A1 7-day outputs (`phase39.../runs/ocean7d_A1.7809571.desched1`): **43/43 byte identical** (7825678) |
| coastal 7-day | 7825382 | 0.07232 s/step (A1 0.07183); vs A1 (`coast7d_A1.7809572.desched1`): **37/37 byte identical** (7825678) |

A1 (1ceab20e) has the same sources as c42f4a4e and its gate outputs are byte identical to c42f4a4e
(`phase39.../cmp_install_identity.txt`).

## Timing

| case | c42f4a4e | 08fc4a2a |
|---|---:|---:|
| em_les periodic 30 min, 1 A100, wall s (7821571 B / 7825380 N) | 52.9 / 52.2 | 48.0 / 46.5 |
| em_les periodic 30 min, 4 A100, wall s | 55.6 / 55.0 | 51.5 / 51.1 |
| 1 km 8 A100 ocean, mean s/step (7811455 / 7825378) | 0.19398 / 0.19405 | 0.19406 / 0.19390 |
| 1 km 8 A100 coastal, mean s/step | 0.20122 / 0.20136 | 0.20133 / 0.20140 |
| CONUS 6 km 6 h `grid_fdda = 1` / `= 2`, mean s/step (7811456 / 7825379) | 0.2460 / 0.2629 | 0.2454 / 0.2626 |

Real cases (no periodic boundaries) are unchanged.

## Files

- `install/infra/` (gate, gate_wus, ab, fdda_gpu + make_nml.sh, ocean_7day, coast_7day, cmp_identity: copies of the phase 39 scripts with paths repointed, noted in each header; les_ab = copy of `infra/run_ab.pbs`)
- `install/specs/`, `install/logs/` (provenance, manifests, pbs logs, `jobs.txt`, staging), `install/gates/`, `install/runs/`, `install/fddaon/`
