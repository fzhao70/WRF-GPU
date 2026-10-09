# THOMPSON track result (2026-10-07): Thompson mp_physics=8 on the GPU

Binary `bin/wrf.exe` b51ea44d (build 7751670) = base 0db34dbe + `THOMPSON.patch` (`phys/module_mp_thompson.F` only).
Not installed, not committed.

| criterion | result |
|---|---|
| 1. dry gates port vs base (5 km ocean, coast; 600 s, history every step) | **byte identical** (job 7751874 vs 7751647) |
| 1. same-binary repeat | **byte identical** (dry ocean, dry coast) |
| 2. moist / wet inputs: port repeat (GPU vs GPU) | **byte identical** (phase 24 moist ocean+coast, 7751874; wet ocean+coast, 7751890) |
| 2. moist / wet port vs host base (not gated) | moist ocean byte identical; moist coast and wet differ (first step below) |
| 3. performance | **PASS**: -90.5% (5 km dry), -94.4% (5 km wet coast), -94.8% (1 km dry ocean 8 A100) |

## Changes (`THOMPSON.patch`; spec `SPEC.md`; codex implemented, reviewed)

* 107 module variables (lookup tables, constants) `!$acc declare create` + one `update device` on the first GPU call.
* Slot-first persistent pool (193 column arrays, `tw_*`/`te_*`, `(nslot,k)`), grow-on-demand `thom_ws_alloc`.
* `mp_thompson`, `calc_effectRad` and 11 helpers `!$acc routine seq`; arithmetic unchanged (pure renaming
  `x(k) -> tw_x(islot,k)`, checked by `tools/subst_check.py`: PASS). `-Minfo` clean; zero device malloc/free.
* `mp_gt_driver`: GPU path (one kernel over columns, batches of 32768) when not aerosol-aware, not hail-aware and no
  radar-reflectivity step; otherwise the original host loop (pool slot 1). mp=28/38 and do_radar_ref=1 steps stay host.
* Approved exceptions: implicit-SAVE `bfall` -> local set at entry (non-hail path always resets it before use);
  `Eff_aero` CHARACTER selector -> INTEGER; module scalars `rho_s, t1_qg_qc, t2_qg_sd, t2_qg_me` (written per column)
  -> locals; absent OPTIONAL `aer_init_opt/wif_input_opt` -> kernel locals (0 when absent; same branch results).

## Exercise

Production inputs are dry: Thompson returns early (`no_micro`) in every column (all hydrometeors 0 after 600 s), so
the dry gates do not test the microphysics. `wet/tools/make_wet.py` makes supersaturated inputs with seeded
hydrometeors (`wet/{ocean,coast}/run`): after 600 s every species is active (e.g. coast QCLOUD 596k cells, QICE 716k,
QRAIN 1.06M, QSNOW 1.04M, QGRAUP 223k, RAINNC > 0 in 61,009 of 62,001 columns); port and base maxima agree to 3 significant digits.

First frame after step 1, wet, port vs host base (`logs/ulp_wet_frame1.txt`): QVAPOR 141k values differ, 99% at
1 ULP (max 21); hydrometeors 1 to >3 ULP, QCLOUD/QNICE large near zero. Same signature as KF-Eta (device vs host libm
`exp/log/**` and FMA contraction); not gated (user 2026-10-07).

## Timing (mean s/step, A = base 0db34dbe Thompson on host, B = port; order A B B A)

| case | job | A | B | change |
|---|---|---:|---:|---:|
| 5 km 4 A100 ocean, dry | 7752215 | 0.82375 / 0.80325 | 0.07650 / 0.07661 | -90.6% |
| 5 km 4 A100 coast, dry | 7752215 | 0.81185 / 0.80187 | 0.07860 / 0.07846 | -90.3% |
| 5 km 4 A100 coast, wet | 7752216 | 1.35007 / 1.41414 | 0.07681 / 0.07713 | -94.4% |
| 1 km 8 A100 ocean, dry | 7752217 | 5.44070 / 5.36486 | 0.28451 / 0.28379 | -94.8% |

Reference WSM6 (mp=6, same base binary) 5 km ocean: 0.06324 (7752218); production 1 km ocean 0.1995 (phase 25).
Residual Thompson cost vs WSM6: +21% at 5 km, +42% at 1 km (not analysed). Thompson kernel 2.97 ms/call at 5 km
(nsys, `prof/runs/7752187_port_mp8`); first call 253 ms (tables).

The gate jobs write history every step (~3.3 s/step of output); their step times are not performance numbers.

## Files

`SPEC.md`, `THOMPSON.patch`, `RESULTS.md` (codex report), `tools/` (port script, subst_check, compile/malloc checks,
ulp_frame1.py), `logs/` (minfo, malloc check, cmp outputs), `gates/<job>/`, `runs/<job>/`, `wet/`, `prof/`,
`codex/` (runs 1-2). Codex wrote two preprocessing files outside the track on its first compile
(`/glade/derecho/scratch/fzhao/tmp/module_mp_thompson.{G,bb}`), left in place.
