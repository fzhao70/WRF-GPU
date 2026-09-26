# R-LW step 2 — `rtrnmc` over (column x g-point): RESULT (2026-09-24)

**Radiation step −28.8%, mean step −15.8% (5 km, 4xA100). Gate PASSES: literal-file identity under
`-Mnofma -Kieee -gpu=nofma` against the step-1 split. Not identical under normal flags (FMA contraction
across the new kernel boundaries).**

## Change
`src/phys/module_ra_rrtmg_lw.F` vs `orig/` (= RLW1 split source): `step2.diff`, +354 lines.
New module procedure `rtrnmc_gpt` in `rrtmg_lw_rad` replaces the one-thread-per-column `rtrnmc` launch
(non-WRF_CHEM path; the chem path keeps the column kernel):

| kernel | parallel over | sequential inside |
| --- | --- | --- |
| K1 secdiff | (col, band) | — |
| K2 icldlyr (+ clean-sky zero fill) | (col, lay) | g-point |
| K3 transport | (col, gpt), g fastest | layer (down, then up) |
| K4 broadband sum | (col, lev) | band -> g-point, rtrnmc's order |
| K5 heating rate | (col, lay) | — |

Work arrays `g_*(ngptlw, 0:nlay+1, ncol)` (8 arrays) in `rrtmg_lw_rtrnmc`, allocated once (`rtrnmc_gpt_alloc`).
No atomics / reduction clauses / trees. Implicit copy clauses unchanged (522).

## Measurements
A/B job 7589793 (normal flags; palindrome; node deg0022):

| arm | radiation | mean | vs S2 | identity vs S2 |
| --- | ---: | ---: | --- | --- |
| S2 `d417be8d` | 1.31547 | 0.29565 | — | — |
| RLW1 `14175e9c` | 1.33685 | 0.29826 | +1.63% / +0.88% | BIT IDENTICAL |
| RLW2 `0bad2754` | **0.93666** | **0.24891** | **−28.80% / −15.81%** | DIFFER (57/279 vars after 40 min) |

Strict job 7591338 (only `module_ra_rrtmg_lw` rebuilt `-Mnofma -Kieee -gpu=...,nofma`, `infra/strict_lw_build.pbs`):
RLW1_strict `7329b7a5` vs RLW2_strict `bf772f42`: **whole wrfout byte-identical** (p02 vs p03, p02 vs p04).
Strict timings: rlw1s radiation 1.35494 (+3.41% vs S2), rlw2s 0.94802 (−27.65%); mean −15.08%.
So `-Mnofma` on this module costs ~1.2% of the RLW2 radiation step.

nsys, rank 0, 20 min, 64 LW launches (`../RLW1_split/nsys1b/`, jobs 7589628 / 7589795):

| stage | RLW1 | RLW2 |
| --- | ---: | ---: |
| optics kernel (cldprmc+setcoef+taumol+taut) | 1.091 s | 1.098 s |
| rtrnmc | 1.660 s | 0.098 s (K3 0.072, K4 0.018, K2 0.006) |

Next target: the optics kernel (step 3, `taumol`/`setcoef` over (col, lay)).
