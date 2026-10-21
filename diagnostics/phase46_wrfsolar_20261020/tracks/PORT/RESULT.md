# Phase 46 PORT: first build + run test (2026-10-20)

Tree = phase 44 COMBINED2 + RADFARMS (radiation driver residency, FARMS, Tegen) + DENG + SOLDIAG (solar_diag, MYNN
selector edmf 0/1 + tkeadvect) + DIFF1 (diff_opt=1 horizontal diffusion); notes/*.md. Build 7889872:
`bin/wrf.exe` sha256 42cd3e72... Base = COMBINED2 75c6695f (WRF-Solar pieces on the host).
Test job 7889916 (`infra/conus.pbs`, `infra/arms_test1.txt`, runs/7889916): CONUS 6 km, 8 A100, 2 h cold start
(00-02 UTC, night). REF = MYNN (edmf 0, tkeadvect, icloud_bl 0) + Deng shcu 5 + Noah LSM + radt 5 + aer_opt 1 +
swint_opt 2 + solar_diagnostics 1. Attribution job 7890280 (`infra/arms_attr.txt`, 1 h, port only).

| arm | base s/step | port s/step | port vs base wrfout |
|---|---:|---:|---|
| production config | 0.27205 | 0.27182 (r2 0.27185) | **byte identical** |
| aer_opt=1 | 0.31989 | 0.27208 | **byte identical** |
| solar_diagnostics=1 | 0.76657 | 0.27683 | prognostics identical; WVP/LWP/IWP/RE_*/TAU_* <=14 ULP, SZA <=2 ULP |
| swint_opt=2 (FARMS) | 0.98186 | 0.27596 | prognostics identical; SW*2 rel ~3e-5, SWDDNI2 max 0.04 W/m2; 11 terminator points zero/non-zero flip, 1 point 2.6 W/m2 |
| REF | 11.89306 | 0.66221 (r2 0.66374, byte identical) | not compared (MYNN/Deng/Noah device libm) |
| REF + diff_opt=1 | 12.43525 | 0.65634 | not compared |

REF: 18.0x faster than the host fallback; REF + diff_opt 1: 18.9x.

Attribution (port, ordinary-step median, 1 h): base 0.1698; +MYNN default 0.2166; +MYNN edmf0/tkeadvect 0.1972
(+27 ms); +Deng 0.3988 (+201 ms); Noah LSM alone 0.3004 (+130 ms: rank 4 runs the upstream host Noah for its whole
tile because of 53 land-ice columns, `phys/module_sf_noahdrv.F:845-864`, pre-existing production gate); radt 5: no
ordinary-step change; solar (aer+FARMS+diag) 0.1760 (+6 ms).

Open: Deng kernel optimisation and Noah land-ice per-column fallback (profile/PROFILE.md), daylit 12 UTC restart
window (FARMS daylit, Deng clouds), per-call oracles (FARMS, Deng, MYNN edmf0, solar_diag), 7-day G-off,
user decision on GPU-vs-GPU gating.
