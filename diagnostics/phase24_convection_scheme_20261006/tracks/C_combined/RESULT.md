# C_combined: BMJ + KF-Eta ports + cumulus host loops ported (2026-10-06)

Tree = base 46b9c755 + `phys/module_cu_kfeta.F` (track KFETA, 9bed30d3) + `phys/module_cu_bmj.F` (track BMJ, 5c40e1a1)
+ `loops.patch` (`dyn_em/module_big_step_utilities_em.F`, 10 directive lines):
* `phy_prep_part2` cumulus block: the 6 decoupling loops (R*CUTEN / (c1*MUT+c2)) run on the device on queue 1; the
  host `!$acc wait(1)` before the block is replaced by one `!$acc wait(1)` at its end.
* `set_tend` (RQVFTEN for KF, every RK substep; RTHFTEN for GD/G3/GF/NTiedtke): device loop on queue 1 + `!$acc wait(1)`
  (the KF kernel runs on the synchronous queue).

Build 7736099: wrf.exe `661d5e399e719aa925089b4856681b43b55e55772e9345984368491f4c66a6f2`.

## Gate 7736100 (5 km, 4 A100, 600 s, history every 40 s) — `cmp_identity.txt`

| comparison | result |
|---|---|
| dry ocean KF: base 46b9c755 vs comb; comb repeat | byte identical; byte identical |
| dry ocean BMJ: base vs comb; comb repeat | byte identical; byte identical |
| moist ocean KF (64 RAINC>0 points): KFETA track 7735049 vs comb | 279 common variables, all frames, bit identical (track run also wrote 13 extra cumulus fields, so file-level cmp says FAIL) |
| moist coast KF (26,991 RAINC>0 points): KFETA track vs comb; comb repeat | bit identical (common vars); byte identical |
| moist coast BMJ (57,393 RAINC>0 points): BMJ track bin vs comb; comb repeat | byte identical; byte identical |

## Timing (5 km ocean, 4 A100, mean s/step, ORDER A B C C B A)

| job | CU | A base (host scheme) | B single-scheme track | C combined |
|---|---|---|---|---|
| 7736101 | 1 KF | 0.47223 / 0.46495 | 0.11365 / 0.11317 | **0.07553 / 0.07614** |
| 7736102 | 2 BMJ | 0.43825 / 0.43853 | 0.09676 / 0.09678 | **0.07006 / 0.07028** |

cu_physics=0 reference: 0.0646 (job 7735162). Remaining cumulus cost: KF ~11 ms/step, BMJ ~6 ms/step.
Verdict: the loop port is exact (bit identical to both single-scheme tracks with the schemes firing) and gains
-33% (KF) / -27% (BMJ) over the single-scheme ports; -84% / -84% vs the host scheme.
