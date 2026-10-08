# TK_C (2026-10-08): Tiedtke port + F1 + F3 + F2 combined

Binary `bin/wrf.exe` 1b7ea5e9 (build 7757827) = base b51ea44d + `TK_C.patch` (4 files: phys/module_cu_tiedtke.F,
phys/module_cumulus_driver.F from TK_F2 v6; dyn_em/module_big_step_utilities_em.F, dyn_em/solve_em.F from TK_F1F3).
Not installed, not committed.

## Gates (job 7757849, 5 km 4 A100, 600 s, history every step, TK_base IOFIELDS; `logs/cmp_C.txt`)
13/13 GATE PASS, all byte identical:
- Tiedtke dry ocean, dry coast, moist ocean, moist coast, wet ocean, wet coast vs TK_port aee0ff53 (7755813-7755816);
  repeats of dry ocean, dry coast, wet coast.
- KF-Eta dry ocean, moist coast; cu_physics=0 ocean, coast vs aee0ff53 (TK_F1F3 reference job 7756920).

## Timing (mean s/step, A = TK_port aee0ff53, B = TK_C, order A B B A)

| case | job | A | B | change |
|---|---|---:|---:|---:|
| Tiedtke 5 km 4 A100 ocean | 7757850 | 0.07621 / 0.07620 | 0.06961 / 0.06968 | -8.6% |
| Tiedtke 5 km 4 A100 coast | 7757850 | 0.07911 / 0.07920 | 0.07180 / 0.07179 | -9.3% |
| Tiedtke 5 km 4 A100 wet coast | 7757852 | 0.07331 / 0.07283 | 0.06637 / 0.06644 | -9.1% |
| Tiedtke 1 km 8 A100 ocean | 7757851 | 0.24351 / 0.24411 | 0.21592 / 0.21590 | -11.4% |
| KF-Eta 5 km ocean | 7757855 | 0.07529 / 0.07525 | 0.06929 / 0.06924 | -8.0% |
| cu_physics=0 5 km ocean | 7757853 | 0.06359 / 0.06343 | 0.06337 / 0.06342 | -0.2% (noise) |
| cu_physics=0 1 km ocean (B only) | 7757854 | | 0.19933 | |

Remaining Tiedtke cost over cu_physics=0 (same binary): 5 km ocean +6.3 ms (+9.9%), 1 km ocean +16.6 ms (+8.3%);
TK_port had +13.0 ms and +46 ms. Versus Tiedtke on the host (b51ea44d, TK_port jobs 7755817/7755819):
5 km ocean 0.2161 -> 0.0696 (-67.8%), 1 km 1.2245 -> 0.2159 (-82.4%).
