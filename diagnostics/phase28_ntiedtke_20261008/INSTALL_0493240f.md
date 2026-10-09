# Production install 0493240f (2026-10-08, user-approved)

| item | value |
|---|---|
| binary | wrf.exe `0493240fff06bd0f59172db4c6f9d69948c459a2db75731c9a54542a2a63c53d`, real.exe `c7b549ebde8e5718` (build 7768363, clean; `phys/physics_mmm/cu_ntiedtke.F90`, `phys/module_cu_ntiedtke.F`, `phys/module_cumulus_driver.F`, `dyn_em/module_big_step_utilities_em.F`, `dyn_em/solve_em.F` recompiled, 0 NVFORTRAN-S/F) |
| tree | `real_case_multires_derecho_build/build` = 78e0a820 tree + 5 files from `tracks/NTK_opt/tree` (tested binary w8 85a4a364): the 4 files above + `phys/physics_mmm/cu_ntiedtke.F90` (submodule; in git `patches/phase28_ntiedtke/cu_ntiedtke_physics_mmm.patch`, which reproduces the file from the 78e0a820 one); hashes `real_case_multires_derecho_build/provenance/PHASE28_INSTALL.txt` |
| repo | branch `phase28_ntiedtke`, commit 4de417daa (sources) |
| kept | previous production in `real_case_multires_derecho_build/{bin,build}.78e0a820` |
| staging | 7 ocean arms held during build and gates (`install/held_arms.txt`), then `stage_bins.sh` (`install/stage_ocean.txt`); 4 coastal arms by hand (`install/stage_coast.txt`); all 11 arms run 0493240f (sha256 checked) |

## Gates (0493240f vs 78e0a820) — `install/cmp_identity.txt`

All gate runs: `install/gate_cu.pbs` (copy of `infra/gate_cu.pbs`), 5 km 4 A100, fixed dt 40 s; compare `infra/cmp_wrfout.py`
via `install/cmp_pairs.sh` (full output `install/logs/cmp_*.txt`).

| gate | job | result |
|---|---|---|
| 5 km: ocean, coastal, coastal repeat, glacier, Noah LSM, Noah LSM repeat (120 s, history every step) | 7768370 | all byte identical |
| 1 km 8 A100, history at 20 min: ocean / coastal vs 78e0a820 and repeat | 7768375 | byte identical |
| 5 km ocean 7-day vs COMB2 reference | 7768376 | **43/43** byte identical |
| 5 km coastal 7-day vs run 7690828 | 7768377 | **37/37** byte identical |
| Thompson (mp=8) 5 km ocean, coast; wet ocean, wet coast (600 s, history every step) vs tested b51ea44d (7751874, 7751890) | 7768371 | all byte identical |
| Tiedtke (cu=6) dry ocean/coast + repeats, moist ocean/coast, wet ocean/coast + wet coast repeat; KF-Eta (cu=1) dry ocean, moist coast; cu=0 ocean, coast (600 s, history every step, IOFIELDS RAINCV/PRATEC/R*CUTEN) vs phase 27 TK_C 7757849 | 7768372 | **13/13** byte identical |
| New Tiedtke (cu=16) dry ocean + repeat, dry coast; cu=6, cu=1, cu=0 dry ocean (same settings) vs tested w8 85a4a364 (NTK_opt 7766553) | 7768373 | **6/6** byte identical; same-binary repeat identical |
| New Tiedtke moist ocean, moist coast, wet ocean, wet coast + repeat (same settings) vs tested w8 (NTK_opt 7766554) | 7768374 | **5/5** byte identical; same-binary repeat identical |

## Timing (mean s/step, first 3 steps dropped; A = 78e0a820, C = 0493240f)

| case | job | A | C | change |
|---|---|---:|---:|---:|
| production (cu=0) 1 km 8 A100 ocean (A C C) | 7768375 | 0.19926 | 0.19929 / 0.19952 | +0.1% |
| production (cu=0) 1 km 8 A100 coastal | 7768375 | 0.20682 | 0.20688 / 0.20686 | +0.0% |
| New Tiedtke (cu=16) 5 km 4 A100 ocean (A C C A) | 7768378 | 0.33520 / 0.33346 | 0.06655 / 0.06613 | -80.2% |
| Tiedtke (cu=6) 5 km 4 A100 ocean (A C C A) | 7768379 | 0.06958 / 0.06927 | 0.06934 / 0.06921 | -0.2% |
| KF-Eta (cu=1) 5 km 4 A100 ocean (A C C A) | 7768380 | 0.06920 / 0.06915 | 0.06803 / 0.06833 | -1.4% |

cu=6 and cu=1 gain from the removed host zeroing of the dead `pattern_spp_conv`/`field_conv` arrays in the cumulus driver
(NTK_opt C7); the cu=6 change is within the 5 km run-to-run spread.

Scripts and specs: `install/{gate_cu.pbs,ab_hist.pbs,long_5km_7day.pbs,coast_7day.pbs,cmp_pairs.sh}`, `install/specs/`
(`gate.txt`, `gate_thompson.txt`, `gate_tk.txt`, `gate_ntk_dry.txt`, `gate_ntk_mw.txt`, `ab.txt`); A/B runs with
`infra/ab.pbs` (`CU=16`, `6`, `1`); job list `install/jobs.txt`.
