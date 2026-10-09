# TK_F1F3 result (2026-10-08): RQVFTEN decoupling on the device (F1) + t2_batch for Tiedtke and KF-Eta (F3)

Tree = TK_port tree (aee0ff53 sources) + `F1F3.patch`. Not installed, not committed.

| binary | build job | sha256 (wrf.exe) | contents |
|---|---|---|---|
| `bin_F1` | 7756916 | 83b35a68dfa0509a... | `F1.patch` (dyn_em/module_big_step_utilities_em.F, +2 directive lines) |
| `bin_F13` | 7756941 | 4b1e2bd83d1dc025... | `F1F3.patch` = F1 + dyn_em/solve_em.F (t2_batch exclusion list, 2 lines + comment) |

## Changes

* **F1** `phy_prep_part2` (module_big_step_utilities_em.F:5667-5677): the host loop `RQVFTEN = RQVFTEN/(c1(k)*MUT+c2(k))`
  (GD/GF/G3/KF/MSKF/Tiedtke/NTiedtke) gets `!$acc parallel loop collapse(3) async(1)` + `!$acc wait(1)`, the same form as
  the cumulus loops above it (lines 5462-5531). No data clauses (managed); `-Minfo`: kernel at .f90 line 5489, implicit
  `copy(rqvften) [if not already present]` (`logs/minfo/phy_prep_part2_F1.txt`). Same division, so the result is unchanged.
  Other host statements in these branches: RTHFTEN / use_theta_m loops are GD/GF/G3/NTiedtke only, so not taken for 6 or 1.
  `advance_ppt` (2-D RAINC accumulation; KF NCA countdown) is still on the host. It runs after the stage drain and was not a
  fault site in TK_prof, so it was left as is (AUDIT.md section 3).
* **F3** `solve_em.F:632-635`: KFETASCHEME and TIEDTKESCHEME removed from the t2_batch exclusion (GD/G3/GF/MSKF/NTiedtke
  stay excluded). Audit (`AUDIT.md`): for cu=6 and cu=1, the batched call tree is the phase-23-audited cu=0 tree plus
  one statement, `set_tend(RQVFTEN, ...)` (module_em.F:1367). That is a device kernel on queue 1 with its own wait,
  ported in phase 24 after the phase 23 audit; this explains why phase 23 excluded these schemes. Everything else
  specific to cumulus runs either in first_rk_step_part1/2 (unbatched, after a drain) or after the stage-end drain.

## Gates (5 km, 4 A100, 600 s, dt 40 s, history every step, IOFIELDS = RAINCV/PRATEC/R*CUTEN as TK_base; `tools/gate_tk.pbs` = byte copy of TK_base/gate_tk.pbs)

References: Tiedtke = TK_port gates 7755813-7755816 (aee0ff53); KF and cu=0 = aee0ff53 run here (job 7756920).
Comparison with `infra/cmp_wrfout.py` (`tools/cmp_all.sh`, `logs/cmp_F1.txt`, `logs/cmp_F13.txt`). Each arm writes 2 files,
16 frames and 287 variables. Max ULP = 0 everywhere.

| criterion | F1 (gate 7756936) | F1+F3 (gate 7756956) |
|---|---|---|
| tk dry ocean vs TK_port 7755813; + repeat | byte identical; repeat byte identical | byte identical; repeat byte identical |
| tk dry coast vs TK_port 7755814; + repeat | byte identical; repeat byte identical | byte identical; repeat byte identical |
| tk moist ocean, moist coast vs TK_port 7755815 | byte identical (both) | byte identical (both) |
| tk wet ocean, wet coast vs TK_port 7755816; + wet coast repeat | byte identical (both); repeat byte identical | byte identical (both); repeat byte identical |
| kf dry ocean, kf moist coast (cu=1) vs aee0ff53 (7756920) | byte identical (both) | byte identical (both) |
| cu=0 ocean, coast vs aee0ff53 (7756920) | byte identical (both) | byte identical (both) |
| total | 26/26 files bytes_identical=True, 13/13 GATE PASS | 26/26 files bytes_identical=True, 13/13 GATE PASS |

Tiedtke fires in the moist/wet arms: they are byte identical to the TK_port outputs, whose firing counts are in
TK_port RESULT (e.g. wet coast RAINCV>0 in 37,734 columns at frame 2).

## Timing (infra/ab.pbs, ORDER="A B B A", mean s/step, first 3 steps dropped; A = TK_port aee0ff53)

| case | F1 job | A mean | F1 mean | F1 vs A | F1+F3 job | A mean | F1+F3 mean | F1+F3 vs A |
|---|---|---:|---:|---:|---|---:|---:|---:|
| CU=6 5 km 4 A100 ocean | 7756937 | 0.07664 | 0.07288 | -3.76 ms (-4.91%) | 7756957 | 0.07655 | 0.06984 | **-6.70 ms (-8.75%)** |
| CU=6 5 km 4 A100 coast | 7756937 | 0.07875 | 0.07484 | -3.91 ms (-4.96%) | 7756957 | 0.07875 | 0.07240 | **-6.35 ms (-8.07%)** |
| CU=6 1 km 8 A100 ocean | 7756938 | 0.24401 | 0.22542 | -18.59 ms (-7.62%) | 7756958 | 0.24419 | 0.22315 | **-21.04 ms (-8.61%)** |
| CU=1 5 km 4 A100 ocean | 7756939 | 0.07566 | 0.07165 | -4.01 ms (-5.29%) | 7756959 | 0.07516 | 0.06970 | **-5.46 ms (-7.26%)** |
| CU=0 5 km 4 A100 ocean | 7756940 | 0.06352 | 0.06354 | +0.02 ms (+0.02%) | 7756960 | 0.06351 | 0.06348 | -0.02 ms (-0.03%) |

Repeat spread within each pair is at most 0.56%, except the F1 5 km ocean B pair (1.13%, 7756937).
Per-run values are in `runs/<job>/job.log`.
F3's share (F1+F3 minus F1, each against its own A): 5 km ocean -3.0 ms, coast -2.4 ms, 1 km -2.4 ms, KF -1.5 ms.
Remaining Tiedtke cost against cu=0: 5 km ocean 0.06984 vs 0.06348 (7756960), +6.4 ms. Before this track it was
+13.0 ms (TK_port). 1 km: 0.22315 vs 0.19898 (TK_port cu=0 reference 7755821, other job), about +24 ms (was +46 ms).

## Files

`F1.patch`, `F1F3.patch` (vs tracks/TK_port/tree), `AUDIT.md`, `RESULT.md`; `bin_F1/`, `bin_F13/`; `arms/` (gate arms,
A/B specs); `tools/` (gate_tk.pbs copy, mkarms.sh, cmp_all.sh, cmp.pbs); `gates/<job>/`, `runs/<job>/`; `logs/`
(build.<job>/, gate_*.log, ab_*.log, cmp_*.txt, minfo/). The gate outputs take 172 GB (history every step) and can be
deleted once the results are accepted.
