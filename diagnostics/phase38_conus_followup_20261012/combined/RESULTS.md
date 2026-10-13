# Phase 38 combined track C1 = 54f923a7 + T14 + R1 + V3 + TH2 (2026-10-12)

Track only. NOT installed. Base = production 54f923a7 (`bin_base/wrf.exe`, a sha-checked copy of
`real_case_multires_derecho_build/bin/wrf.exe`).

## Verdict

**PASS.** Every variable except TH2 is bit identical to 54f923a7 in every frame of every gate: 5 km x5, WUS 45/9 km,
1 km ocean/ocean-Thompson/coastal, CONUS 2 h and 7 h, 7-day ocean 43/43 and coastal 37/37. TH2 differs by at most
2 ULP (the user-accepted exception). Same-binary repeats are byte identical (whole file).

CONUS 6 km 7 h: ordinary step -14.9 %, mean step -17.2 %, radiation step -23.9 %.

## Tree provenance (`logs/`)

- The tree is a `cp -a` of `real_case_multires_derecho_build/build/WRFV4.8.0` (main/wrf.exe 54f923a7). The sha256 of
  all 9155 files are identical (`src_prod.sha256` = `track_pre.sha256`), and so are the 120 symlinks (`prod_links.txt`).
- Fixes applied with `patch`: T14 (`thompson/patches/T14.patch`), R1 (`radthom/tracks/R1/R1.patch`), V3 (`logs/V3.diff`)
  and TH2 (`th2/logs/T1.diff`).
- V3 was generated with `diff -uN` (production vs `small/tracks/V3/tree`) on 5 files. It has 37 hunks. The
  module_diffusion_em.F part is the zy hunk only (lines 7877-7892). The cft1/cft2 change is absent. The line ranges
  match small/RESULTS.md.
- The four fixes touch disjoint files. After patching, the tree differs from production in exactly 9 files
  (`changed_files.txt`): phys/{module_mp_thompson.F, Makefile, module_radiation_driver.F, module_surface_driver.F,
  noahmp/drivers/wrf/NoahmpDriverMainMod.F90} and dyn_em/{module_big_step_utilities_em, module_advect_em, module_bc_em,
  module_diffusion_em}.F. All 9 have the same sha256 as the matching single-fix track file (`file_match.txt`, 9/9 MATCH).

## Build

- Job **7805536** (`infra/build.pbs` = small/infra/build.pbs with P repointed; develop, premium): rc 0, 639 s, 0
  NVFORTRAN-S/F.
- The .o files of all 8 modified sources were rebuilt, and `maxregcount:96` is on the Thompson compile line.
- **C1 wrf.exe sha256 `ac4ee4f120e30d56...`** (`tracks/C1/bin/SHA256SUMS`).

## Comparator

`infra/cmp_th2.py`, run in batch through `infra/cmp.pbs`. PASS requires every variable except TH2 to be bit identical in
every frame, global attributes to be equal, and TH2 to be at most 2 ULP.

Validation:
- On the th2 track outputs it reproduces th2/RESULTS.md: coast 831 points, max 2 ULP; CONUS 2825 + 2657 = 5482, max 2.
- It FAILs small S1 (U/V/W/... differ) (`logs/cmp/verdicts_7805543.txt`, `verdicts_7805550.txt`).

## Gates (C1 vs base 54f923a7; `logs/cmp/<label>.txt`, verdicts in `logs/cmp/verdicts_<job>.txt`)

| gate | job | base md5 = earlier phase38 base | others | TH2 differing points per frame, max ULP | C1 repeat |
|---|---|---|---|---|---|
| 5 km ocean (4 frames) | 7805592 / cmp 7805651 | b8d7e08daa8d yes | bit identical | 92/102/89, **1** | identical |
| 5 km coastal | same | 1766998b9574 yes | bit identical | 53/55/58, **2** | identical |
| 5 km glacier | same | b32eaba4f87f yes | bit identical | 53/55/58, **2** | identical |
| 5 km Thompson mp=8 | same | e043948fe0fd yes | bit identical | 92/102/89, **1** | identical |
| 5 km Noah LSM sf=2 | same | 6b7ad8158297 yes | **whole file byte identical** (TH2 comes from SFCDIAGS, already on the device) | 0 | identical |
| WUS 45 km sea ice (11 frames) | 7805593 / cmp 7805780 | 5ce11479b4fc yes | bit identical | 126-161, **2** | identical |
| WUS 9 km (11 frames) | same | a3251c3a352a yes | bit identical | 1327-1438, **2** | identical |
| 1 km ocean 20 min, 8 A100 quilted | 7805594 / cmp 7805891 | 2f854bc93700 | bit identical | 1664, **1** | md5set 10454a000a81 x2 |
| 1 km ocean Thompson | same | afd5d31ff86f | bit identical | 1681, **1** | (1 pass) |
| 1 km coastal 20 min | same | f68b1ba9ee3e | bit identical | 831, **2** | fa3c828dd933 x2 |
| CONUS 6 km 2 h | same | f2b053fee22b | bit identical | 2825/2657, **2** | 7a3035bb6335 x2 |
| CONUS 6 km 7 h | same | d3bb58e4f7a4 | bit identical | 2824, **2** | ec500b04bf25 x2 |

For 1 km ocean, 1 km coast and CONUS 2 h, the C1 md5set equals the TH2-only track T1 md5set exactly (th2/RESULTS.md:
10454a000a81, fa3c828dd933, 7a3035bb6335). There, T14 + R1 + V3 add zero bit changes on top of TH2. TH2 is identical in
frame 0 everywhere.

## 7-day gates (install 6432b880 recipe: `infra/ocean_7day.pbs`, `infra/coast_7day.pbs`)

| run | job | result |
|---|---|---|
| base 54f923a7 ocean 7-day vs COMB2 | 7805545 | 43/43 byte identical, 0.08602 s/step |
| base 54f923a7 coastal 7-day vs 7690828 | 7805546 | 37/37 byte identical, 0.07386 s/step |
| **C1 ocean 7-day vs COMB2** | 7805595, cmp 7805781 | **GATE PASS 43/43** (169 frames). Others bit identical, TH2 max **1 ULP** (15266 point-frames). 0.08361 s/step (-2.8 %) |
| **C1 coastal 7-day vs 7690828** | 7805596, cmp 7805782 | **GATE PASS 37/37** (29 wrfout + 8 wrfverify). Others bit identical, TH2 max **2 ULP** (11793 point-frames). 0.07203 s/step (-2.5 %) |

Production 54f923a7 still reproduces both references byte for byte. C1 vs reference is therefore the same as C1 vs
54f923a7, and no separate base-output comparison was needed.

## Timing (job 7805594, 2 nodes 8 A100 4x2 quilted, untraced, palindrome base C1 C1 base; `runs/7805594/summary.txt`)

| case | metric | base (n=2) | C1 (n=2) | change | spread base / C1 |
|---|---|---:|---:|---:|---|
| CONUS 7 h (649 steps) | ordinary median s | 0.21229 | 0.18076 | **-14.9 %** | 0.00038 / 0.00018 |
| | mean step s | 0.28505 | 0.23611 | **-17.2 %** | 0.00080 / 0.00005 |
| | radiation step s (45) | 1.2453 | 0.9471 | **-23.9 %** | 0.0082 / 0.0009 |
| CONUS 2 h | ordinary median / mean / radiation | 0.20746 / 0.32034 / 1.5168 | 0.17977 / 0.27082 / 1.2298 | -13.3 % / -15.5 % / -18.9 % | ord 0.00061 / 0.00019 |
| 1 km ocean 20 min | ordinary median / mean | 0.17573 / 0.19943 | 0.17036 / 0.19406 | -3.1 % / -2.7 % | 0.00004 / 0.00004 |
| 1 km coastal 20 min | ordinary median / mean | 0.18284 / 0.20646 | 0.17764 / 0.20133 | -2.8 % / -2.5 % | 0.00019 / 0.00009 |
| 1 km ocean Thompson (n=1) | ordinary median / mean | 0.19532 / 0.22653 | 0.17301 / 0.19709 | -11.4 % / -13.0 % | - |

The base and C1 ranges do not overlap in any case.

GPU memory peak (node 0): CONUS rose from 19309 to 21485 MiB (T14 workspace). Ocean and coast are unchanged.

## Files

- `tracks/C1/{tree,bin,logs}`, `bin_base/`
- `infra/{build,gate,gate_wus,ab,ocean_7day,coast_7day,cmp}.pbs`, `infra/{cmp_th2.py,summarize_ab.py}`
- `specs/`, `logs/` (provenance, cmp/, pbs logs), `gates/{7805592,7805593}`, `runs/{7805594, ocean7d_*, coast7d_*}`
- Kept C1 outputs: 7-day ocean 50 GB and coastal 13 GB, ab 99 GB, gates 108 GB. They can be deleted once reviewed.
