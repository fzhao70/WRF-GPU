# Production install c42f4a4e (2026-10-13): analysis nudging `grid_fdda = 1` on the GPU

| item | value |
|---|---|
| binary | wrf.exe `c42f4a4ee28d420c...`, real.exe `6752d1b3` (`real_case_multires_derecho_build/bin/SHA256SUMS`; build 7810565, clean build, 0 NVFORTRAN-S/F) |
| content | 80e3ce08 + phase 36 (repo commit 826fa4419): `fddagd_acc` in `phys/module_fdda_psufddagd.F` (runs when `grid_fdda = 1` and `grid_sfdda = 0`), and in `phys/module_fddagd_driver.F` the wait only when the host `fddagd` runs. Surface nudging (`grid_sfdda >= 1`) and observation nudging stay on the host |
| provenance | Both production files equal `826fa4419^` (sha256 `1d8aaf15`, `dddc00d5`), so the repo-root versions (= 826fa4419, `c3b48dc2`, `fdf6b398`; equal to the phase 36 ANA track files) were copied unchanged (`logs/provenance_check.txt`, `logs/A1.diff`: +339/-6) |
| tested track | `tracks/A1/tree` = `cp -a` of the production build tree (9156 files + 120 symlinks, sha256 identical: `logs/src_prod.sha256` = `logs/track_pre.sha256`); only the 2 files changed (`logs/changed_files.txt`). Build 7809521 (`infra/build.pbs`): rc 0, 0 NVFORTRAN-S/F, A1 wrf.exe `1ceab20e` |
| tree | `real_case_multires_derecho_build/build` = 80e3ce08 tree + the 2 files (before -> after sha256 in `real_case_multires_derecho_build/provenance/PHASE39_INSTALL.txt`); tree = A1 manifest (`logs/track_post.sha256`, 9156/9156 OK) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.80e3ce08` (build.80e3ce08 = `logs/src_prod.sha256`, all OK) |
| staging | 7 ocean arms held (HOLD_BINARY) during build 7810565; holds removed after the installed-binary gates, then `stage_bins.sh`; by hand: 4 coastal, WUS 45 km and 9 km 30-day, WUS 45 km FDDA 30-day, EC-Earth3 6 km. 15 bin dirs on c42f4a4e (sha256 checked, `logs/staged_15.txt`); each old bin kept as `bin.80e3ce08`. The build waited until the fig17 profiling job (7809435, which read `bin/wrf.exe`) had finished |

## Gates, A1 (1ceab20e) vs 80e3ce08: whole-file byte identity (`cmp_identity.txt`, job 7809949, 20/20 PASS)

| gate | job | result |
|---|---|---|
| 5 km 4 A100, 3 steps: ocean, coastal, glacier, Thompson mp=8, Noah LSM sf=2 | 7809567 | 5/5 byte identical to the 80e3ce08 outputs of install gate 7806242; repeats 5/5 identical |
| WUS 45 km (sea-ice tile) and 9 km, 10 steps | 7809568 | 2/2 byte identical to 80e3ce08 (7806243); repeats 2/2 identical |
| 1 km 8 A100 quilted, 20 min: ocean / coastal | 7809569 | byte identical to 80e3ce08 (7806244 r1); md5set ocean 10454a000a81, coastal fa3c828dd933 = 80e3ce08, both repeats |
| CONUS 6 km (EC-Earth3 2030, 1130 x 800 x 51), 8 A100, `grid_fdda = 1` (phase 36 `make_nml.sh FDDA=1`), 3 steps with history every step (nudging tendencies in history) | 7809570 | byte identical to 80e3ce08 (host `fddagd`) |
| same, 6 h | 7809570 | byte identical to 80e3ce08; A1 repeat byte identical |
| same, `grid_fdda = 2` (spectral), 6 h | 7809570 | byte identical to 80e3ce08 |

## 7-day gates (`infra/ocean_7day.pbs`, `infra/coast_7day.pbs`; references COMB2 and 7690828)

| run | job | result |
|---|---|---|
| A1 ocean 7-day | 7809571 | 0.08368 s/step; vs C1 7-day outputs (`phase38.../combined/runs/ocean7d_C1.7805595`, same sources as 80e3ce08): **43/43 byte identical** (7809953); vs COMB2 (`infra/cmp_th2.py`): GATE PASS 43/43, others bit identical, TH2 max 1 ULP, 15266 point-frames (7809954), the same counts as C1 |
| A1 coastal 7-day | 7809572 | 0.07183 s/step; vs C1 (`coast7d_C1.7805596`): **37/37 byte identical** (7809953); vs 7690828: GATE PASS 37/37, TH2 max 2 ULP, 11793 point-frames (7809954), as C1 |

No 7-day run of the 80e3ce08 binary itself exists; C1 (ac4ee4f1) has the same sources and its gate outputs are byte
identical to 80e3ce08 (`phase38.../install/cmp_identity.txt`).

## Installed binary c42f4a4e vs A1 (`cmp_install_identity.txt`, job 7811643, 19/19 PASS)

| gate | job | result |
|---|---|---|
| 5 km set (5 cases) with repeats | 7811453 | 5/5 byte identical to A1; repeats identical |
| WUS 45 km and 9 km with repeats | 7811454 | 2/2 byte identical to A1; repeats identical |
| 1 km 8 A100 ocean / coastal | 7811455 | byte identical to A1; md5set 10454a000a81 / fa3c828dd933 in both repeats |
| CONUS 6 km `grid_fdda = 1` 3 steps and 6 h, `grid_fdda = 2` 6 h | 7811456 | 3/3 byte identical to A1 |

## Timing

CONUS 6 km, 8 A100, 6 h (600 steps, fixed dt 36 s; job 7809570, same 2 nodes; mean / median s per step, first 3 steps
excluded; `logs/fdda_timing.txt`):

| run | mean | median |
|---|---:|---:|
| `grid_fdda = 1`, 80e3ce08 (host `fddagd`) | 0.5472 | 0.4706 |
| `grid_fdda = 1`, A1 / repeat | 0.2458 / 0.2528 | 0.1726 / 0.1723 |
| `grid_fdda = 1`, installed c42f4a4e (7811456) | 0.2460 | |
| `grid_fdda = 2`, 80e3ce08 / A1 | 0.2630 / 0.2630 | 0.1950 / 0.1951 |

Analysis nudging: mean step -55% (0.547 -> 0.246 s). FDDA off (1 km 8 A100, 20 min) is unchanged: ocean mean
0.19419 / 0.19419 s (A1, 7809569) and 0.19398 / 0.19405 s (c42f4a4e, 7811455) vs 0.19388 / 0.19385 s (80e3ce08, 7806244);
coastal 0.20134 / 0.20156 and 0.20122 / 0.20136 vs 0.20131 / 0.20139 s. GPU vs CPU for analysis nudging: phase 36
(job 7793074, `diagnostics/phase36_fdda_analysis_20261011/README.md`).

## Files

- `infra/` (build, gate, gate_wus, ab, fdda_gpu + make_nml.sh, ocean_7day, coast_7day, cmp, cmp_identity, cmp_th2.py; each is a copy of the phase 38 / phase 36 script with paths repointed, noted in its header)
- `specs/`, `logs/` (provenance, manifests, pbs logs, `jobs.txt`, `cmp/`), `gates/`, `runs/`, `fddaon/`, `tracks/A1/{tree,bin,logs}`, `bin_base/` (80e3ce08 copy)
