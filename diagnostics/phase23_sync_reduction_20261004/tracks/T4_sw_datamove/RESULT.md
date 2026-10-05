# T4: RRTMG SW data-movement round trips removed (phase 23, 2026-10-04)

**Verdict:** byte identical to d87a3cd0. The 5 km gate, the 1 km 8 A100 runs, repeat runs and the 5 km 7-day (43/43) all
match, and the 7-day oracle found 0 mismatches. At 1 km 8 A100 the radiation step is 146 ms faster: ocean −2.98 ms/step
(−1.37%), coast −2.78 ms/step (−1.23%). Final candidate: **variant D, wrf.exe `4cb774b7`** (`varD/bin`), patch
`T4_sw_datamove.patch`. Not installed, not committed.

## What changed (only `phys/module_ra_rrtmg_sw.F`)

Re-mapped on d87a3cd0 (it includes R4F, i.e. `RAD4` column-first solver inputs plus a per-chunk staging kernel). The
kernel numbers are .f90 line numbers in d87a3cd0.

| base kernel | what it did | now |
|---|---|---|
| 11382 Z1 | zero/one fill of 8 McICA-sized pool arrays (ngptsw × nlay+1 × ncol) | runs only when `icld = 0`. With clouds on, McICA writes every (ig, 1..nlay, col) element. Layer nlay+1 has no reader. |
| 11458 C | copy of McICA outputs (cldfmcl … cswpmcl) into the pool sr_* | **removed**. `rrtmg_swrad` passes the pool arrays `sr_cldfmc … sr_cswpmc` to `mcica_subcol_sw` as its outputs. McICA's own 8 arrays are no longer allocated (saves GPU memory). `sr_cswpmc` is zeroed when `iceflgsw /= 5` (old semantics). |
| 11398 Z2 | radii, wkl, aerosol fill in one collapse(2) kernel | split into one coalesced kernel per array family. The aerosol fill is skipped when `iaer >= 1`, because inatm_sw then overwrites layers 1..nlay. |
| 11534 T | transpose of cldprmc outputs to sr_z*(lay,gpt,col) | WRF-Chem builds only (`spcvmc_sw` reads sr_z*). Non-Chem builds stage straight from the cldprmc outputs. |
| 11682 S (R4F staging) | per 1024-column chunk, 10 arrays → sg_cf_*(slot,lay), element-wise, strided reads | two **tiled transposes** (32×32 tiles in shared memory via `!$acc cache`, barriers checked in SASS): layer-fastest sources (taur, taug, taua, asya, omga) and the five cloud arrays read from the gpt-fastest cldprmc outputs. The old element-wise form is kept for `icld = 0`. |

Interfaces: `rrtmg_sw` and `inatm_sw` lose the 8 McICA subcolumn dummies. inatm_sw never referenced them. Its
arithmetic runs in every SW call, so the short gates test it.

Unchanged and **SASS-identical to base** (per-function `nvdisasm` diff with line-number labels normalized, `sass/`):
the solver kernel, `rsw_kg_col`, `spcvmc_sw_gpt`, `reftra_sw_lay`, `vrtqdr_sw_f`, the cldprmc kernel and `cldprmc_sw`,
setcoef, taumol, K_r, the output kernel, all McICA kernels and all 28 `rrtmg_swrad` kernels. KB and inatm differ only in
integer/address scheduling: the FP instruction sequence is identical (`sass/fpops.py`). The solver's arithmetic and data
layout are untouched.

## Kernel time per steady SW call, 1 km 8 A100 ocean (nsys, mean of 8 ranks × calls 2–3)

| | base d87a3cd0 (7708800) | variant A (7708908) | variant D (7710755) |
|---|---:|---:|---:|
| Z1 + Z2 + C (+ radii) | 17.8 + 12.2 + 45.4 = 75.4 | 2.3 + 8.2 (cswpmc copy) = 10.5 | 2.3 |
| T transpose | 42.3 | 0 | 0 |
| S staging (R4F) | 101.7 | 50.6 + 50.6 | 35.9 + 35.0 |
| data movement total | **219.4** | 162.3 | **73.2** |
| all SW kernels | 727.8 | 620.5 | **581.3** (−146.5) |
| radiation span | 1330.4 | 1220.1 | 1182.2 |

The base had 219 ms/call of pure data movement, not 118 ms. The 118 ms figure (from 42fe1a2e) left out the R4F staging
kernel. D removes 146 ms/call, which is 3.0 ms/step at 3 calls / 147 steps. The 1 km case runs with `iceflgsw = 5`
(the cswpmc copy was live). Variant B (tiles as gang-private arrays in global memory, no `cache`) was slower:
S = 79.7 + 144.4 ms. Discarded.

## A/B (mean s/step of the 20-min window, palindrome; ms/step and % vs base)

| grid | job | case | base A | D | Δ | radiation step Δ |
|---|---|---|---:|---:|---:|---:|
| 1 km 8 A100 | 7709835 (C arm = D, `4cb774b7`) | ocean | 0.21814 | 0.21516 | **−2.98 ms (−1.37%)** | −146.5 ms |
| | | coast | 0.22581 | 0.22303 | **−2.78 ms (−1.23%)** | −139.2 ms |
| 1 km 4 A100 | 7710897 | ocean | 0.38795 | 0.38176 | −6.20 ms (−1.60%) | −274.6 ms |
| | | coast | 0.40136 | 0.39655 | −4.81 ms (−1.20%) | −270.2 ms |
| 2.5 km 4 A100 | 7710896 | ocean | 0.14182 | 0.14214 | +0.32 ms (+0.22%) | −4.4 ms |
| | | coast | 0.14640 | 0.14682 | +0.42 ms (+0.29%) | −5.1 ms |
| 5 km 4 A100 | 7710895 | ocean | 0.07227 | 0.06962 | −2.65 ms (−3.67%) | −18.7 ms |
| | | coast | 0.07576 | 0.07313 | −2.63 ms (−3.47%) | −20.0 ms |

Repeats agree within 0.4% (coast 2.5 km D: 0.5%). Variant A (B arm of 7709835): ocean −1.93 ms, coast −2.42 ms. Earlier
A-only job 7708952: −2.00 / −2.05 ms.

**2.5 km is flat** (rerun 7711452, order D A A D: ocean +0.10 ms (+0.07%), coast +0.17 ms (+0.12%)). The radiation
step gains only 5–7 ms, and the ordinary steps after the first in-window radiation call run about 1 ms slower in D in
every run (they are about 1.3 ms faster before it). Profile 7711394 (2.5 km, base vs D, nsys) shows SW kernels −73 ms per
radiation call and the traced span −47 ms per call. In the ordinary steps the kernel time is unchanged, so the
slowdown is not GPU kernel time. Untraced, the radiation-step gain does not appear. Cause not found (host-side or
memory-placement effect suspected: D no longer allocates the 8 McICA arrays). 5 km and 1 km show no ordinary-step
slowdown (5 km D ordinary is faster).

## Identity

| check | job | result |
|---|---|---|
| 5 km gate (ocean, coast vs base; coast repeat), variant A | 7708907 | PASS ×3 |
| 5 km gate, variant B / D | 7709599 / 7710753 | PASS ×3 / PASS ×3 |
| 1 km 8 A100 KEEP=1 cmp vs base and repeat, A / D | 7708952 / 7709835 | PASS (all pairs) |
| 5 km 7-day vs COMB2, variant A / D | 7708953 / 7710754 | **43/43 / 43/43** |
| 7-day oracle, variant A (`WRF_T4_ORACLE=1`, binary a118c1d9) | 7709265 | McICA: 0 mismatches in 3.11e12. Staged cloud inputs: 0 in 2.22e12. 3118 cloudy rank-calls, first cloudy call 117. 43/43. |
| 7-day oracle, variant D (binary 3417b132) | 7710892 | McICA (8 arrays): 0 mismatches in 3.56e12. All 10 staged solver inputs: 0 in 4.44e12. 3118 cloudy rank-calls (2.3e8 cloudy slot-layers). 43/43. |

What the oracle does: it runs McICA a second time into separate arrays (the removed old path) and compares them bitwise
with the pool arrays McICA now writes. Per chunk it compares every staged sg_cf_* value bitwise with the old sources:
the sr_z* transposes, rebuilt in oracle mode, and the sp_/sr_ layer-fastest arrays. Oracle code lives only in
`oracle/tree` (sources `oracle/module_ra_rrtmg_sw.F.oracleA`, current file = D-oracle). Scripts: `oracle/orc7d.pbs`.

Weak point: the 1 km KEEP=1 runs have only the t=0 history frame (history_interval 60 > 20 min), so the 1 km cmp has
little power. The identity case rests on the 5 km gate (history every step), the 7-day runs and the oracle.

## Files
- `T4_sw_datamove.patch`: final patch (variant D) vs base. `T4_sw_datamove_A.patch`: variant A (no tiling; cswpmc copy kept).
- Trees: `tree/` + `bin/` = variant A (c86f0707, build 7708859). `varB/tree` = variant D source (D built with OUT=varD/bin,
  build 7710672). Saved sources: `varB/…varB`, `varC/…varC`, `varD/module_ra_rrtmg_sw.F.varD`.
- Profiles (1 km: 7708800 base, 7708908 A, 7709600 B, 7709650 C, 7710755 D; 2.5 km: 7711394): `prof/prof.pbs`, `prof/prof_case.pbs`, `prof/analyze_rad.py` (phase 21), `prof/cmp_prof.py`. Runs in `prof/runs/<job>`.
- SASS: `sass/sass_cmp.py`, `sass/fpops.py`, `sass/cmp1.txt` (A vs base), `sass/cmpD.txt` (D vs base).

## Open issues
- 2.5 km 4 A100 shows no gain: about +0.1 ms/step (+0.1%) across 2 jobs, with the cause unexplained (see above).
- At 1 km the remaining SW data movement is 73 ms/call (the two tiled staging kernels). Removing it needs the producers
  (cldprmc, taumol) to write the slot layout. That changes compute kernels, so it would need a fresh bitwise proof.
- Phase 23 target: −9 to −10 ms/step at 1 km 8 A100. T4 gives −3.0 ms (ocean) and −2.8 ms (coast).
