# TK_port result (2026-10-07): Tiedtke cu_physics=6 on the GPU

Binary `bin/wrf.exe` **aee0ff53** (build job 7755707) = base b51ea44d + `TK_port.patch` (`phys/module_cu_tiedtke.F` only;
`module_cumulus_driver.F` unchanged). Not installed, not committed.

| criterion | result |
|---|---|
| 1. dry gates, port vs base (5 km ocean, coast; 600 s, history every step) | **byte identical**, GATE PASS (7755813 vs 7755435; 7755814 vs 7755436) |
| 1. dry same-binary repeat | **byte identical** (ocean 7755813, coast 7755814) |
| 2. moist / wet port repeat (GPU vs GPU) | **byte identical**: moist ocean, moist coast (7755815), wet ocean, wet coast (7755816) |
| 2. moist / wet port vs base, first frame after step 1 (not gated) | moist ocean, moist coast: 0 variables differ (no firing at step 1); wet ocean: 2 variables (QCLOUD 22 pts, RQCCUTEN 446 pts); wet coast: 24 variables (table below) |
| 2. firing (Tiedtke exercised) | port fires like base every frame (`logs/firing_cmp.txt`): e.g. wet coast RAINCV>0 columns frame 1 2416 / 2383, frame 2 37734 / 37735; moist ocean RTHCUTEN columns frame 2 11018 / 11018 (base / port) |
| 3. performance (A = base, B = port, CU=6) | **PASS**: -64.5% (5 km ocean), -63.8% (5 km coast), -75.8% (5 km wet coast), -80.0% (1 km ocean 8 A100) |
| compile checks | standalone + build: 0 NVFORTRAN-S/F; 5 kernels + 20 `acc routine seq`; no implicit data clause on any pool array (`logs/minfo_tiedtke.txt`); **0 `(malloc)`/`(free)`** in 29 device functions (`logs/malloc_check_build.txt`, object of build 7755707) |
| source check | `tools/subst_check.py` PASS: after undoing the pool renaming, every statement equals the original except the spec'd edits (`logs/subst_check.txt`); my own normalized diff (`sed` prefix strip + `diff -w`) shows the same |

## Changes (`TK_port.patch`; spec `SPEC.md`; Codex implemented via `tools/port_tiedtke.py`, 1 iteration, session 01a11989; reviewed)

* One column per GPU thread. 20 routines `!$acc routine seq` (tiecnv x3, cumastr_new x3, cuini, cubase, cuasc_new,
  cudlfs, cuddraf, cuflx, cudtdq, cududv, cubasmc, cuadjtq, cuentr_new, tlucua/b/c), new last dummy = column slot,
  horizontal `do jl=1,klon` / `do j=1,lq` loops removed, bodies unchanged (explicit-shape `(klon,klev)` dummies kept,
  klon = allocated slot count, so `x(jl,jk)` coalesces).
* Persistent slot-first pool: 123 module allocatables (`tk?_<name>`, 104 REAL, 10 INTEGER, 9 LOGICAL), `declare create`,
  grow-on-demand `tk_ws_alloc`; 15,100 B per column (kx=59). Batches of whole rows, at most 32,768 columns.
* Row couplings reproduced exactly with a kernel split per batch: K1 (driver + tiecnv + cumastr part a through the first
  cuasc_new) -> R1 row any(ldcum) -> K2 (cumastr part b, rows with R1) -> R2 row min(kctop) -> K3 (cuflx/cudtdq/cududv
  for rows with R1, tiecnv tail, driver tail). R2 is a tiny 1-thread-per-row kernel; TK_base's harness shows it never
  changes a result, I kept it because it reproduces the host loop ranges (incl. the latent out-of-bounds case) exactly.
* Deleted: never-output row diagnostics psheat/psrain/psevap/psmelt/psdiss (+ zsheat, zmelt, zdiss, `ssum`), unused
  locals (driver rcs, del, phil, q11, q12, kbot, ktop; tiecnv sig; cudtdq pgeo). `sig1` computed on the host once per
  call + `update device`. The `is`/`isum` early exits stay per column (TK_base harness: no effect; my analysis agrees).
* Latent host bug kept as is: if a cloud top reaches level 2-3 (index 1 = model top), ktopm2 <= 1 and cuflx indexes
  level 0/-1.
* Cosmetic: Codex also added the slot argument to tlucua/b/c (as the spec literally said); unused there, no effect.

## Why port vs base differs on wet/moist: arithmetic only (harness job 7755999, `harness/`, `logs/harness_7755999.txt`)

Replay of the TK_base dumps (base model cu_tiedtke inputs/outputs, 4 cases x steps 1 2 3 5 10 15 x 4 tiles) through
variants of my port; `prod` = production base object (= model, verified bitwise by TK_base).

| comparison (24 case-steps, 62,001 columns each) | columns differing |
|---|---|
| base source vs port source, both host, `-Mnofma -Mnovect` (onv vs pnv): **logic check** | **0 in all 24** |
| prod (base host) vs port source on host, production flags (phost) | 0 in 19; 15-66 in 5 (host SIMD/FMA layout) |
| port host nofma vs port device nofma (pnv vs pdnf): device libm only | 0 in the 2 moist step-1 cases; 354-47,859 in the other 22 |
| prod vs port device (pdev) = model difference | 0 in the 2 moist step-1 cases; 340-48,083 in the other 22 |

The port reproduces the host algorithm bit for bit when the arithmetic is the same; the moist/wet differences come from
device vs host libm (exp in tlucua/tiecnv, log in cuasc_new, tan in cuentr_new) and FMA contraction, which the scheme's
thresholds (buoyancy, ldcum) amplify. Same signature as the phase 24 KF-Eta port.

First frame after step 1, wet coast, port vs base (`logs/ulp_frame1.txt`): RAINCV 2,221 values differ (1/2/3/>3 ULP:
2/4/1/2,214); RQCCUTEN 41,005; RQICUTEN 21,619; RTHCUTEN 28 (max 2 ULP); RUCUTEN 45 (max 2); RVCUTEN 50 (max 2);
QVAPOR 2,009 (1 ULP: 1,307); U/V/W 30-43k through the dynamics. Wet ocean: QCLOUD 22, RQCCUTEN 446. Moist: 0.

## Timing (infra/ab.pbs, CU=6, ORDER="A B B A", mean s/step, first 3 steps dropped; A = base b51ea44d, B = port aee0ff53)

| case | job | A r1 / r2 | B r1 / r2 | A mean | B mean | B vs A | CU=0 ref (base bin) | B - CU=0 |
|---|---|---|---|---:|---:|---:|---|---:|
| 5 km 4 A100 ocean, dry | 7755817 | 0.21571 / 0.21650 | 0.07639 / 0.07693 | 0.21610 | 0.07666 | **-64.5%** | 0.06365 (7755820) | +0.0130 (+20.4%) |
| 5 km 4 A100 coast, dry | 7755817 | 0.21850 / 0.21782 | 0.07889 / 0.07910 | 0.21816 | 0.07900 | **-63.8%** | 0.06589 (7755820) | +0.0131 (+19.9%) |
| 5 km 4 A100 coast, wet (RUNDIR wet/coast) | 7755818 | 0.30250 / 0.30175 | 0.07312 / 0.07283 | 0.30212 | 0.07298 | **-75.8%** | - | - |
| 1 km 8 A100 ocean, dry | 7755819 | 1.22580 / 1.22320 | 0.24542 / 0.24401 | 1.22450 | 0.24472 | **-80.0%** | 0.19898 (7755821) | +0.0457 (+23.0%) |

Residual Tiedtke cost on the GPU: ~13 ms/step at 5 km, ~46 ms/step at 1 km (not profiled). Gate step times include
history every step and are not performance numbers.

## Files

`SPEC.md`, `TK_port.patch`, `RESULT.md`; `tools/` (port_tiedtke.py, subst_check.py, compile_tiedtke.sh,
check_malloc.sh, check_sass.py, check_minfo.py, module_cu_tiedtke.F.orig, gate_tk.pbs = copy of TK_base's gate script
used for the gates, ulp_frame1.py, firing_cmp.py); `logs/` (build.7755707, minfo, malloc checks, subst_check, cmp_dry,
cmp_moistwet_rep, ulp_frame1, exercise_port, firing_cmp, harness_7755999); `arms/`; `gates/<job>/`; `runs/<job>/`;
`harness/` (build.sh, run.pbs, cmp_port.py, summary.txt); `codex/` (prompt, run log, last message).
Gate jobs ran `tracks/TK_base/gate_tk.pbs` directly (IOFIELDS=RAINCV/PRATEC/RTHCUTEN/RQVCUTEN/RQCCUTEN/RQICUTEN/RUCUTEN/RVCUTEN);
`tools/gate_tk.pbs` is a byte-identical copy kept for the record.
