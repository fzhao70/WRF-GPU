# Combined HEAD build (radiation LW 1-3 + SW 4a-4d, and N8 YSU) — A/B against S2 (2026-09-25)

Source: HEAD 88b8122d3 = base tree (0e00c2d0a) + phys/module_ra_rrtmg_lw.F, phys/module_ra_rrtmg_sw.F,
phys/module_ysu_gpu_workspace.F, phys/physics_mmm/bl_ysu.F90 (= patches/ysu_pool_slot_first/bl_ysu.F90.after).
No other source file differs. Binary sha 1dc82e79. Build 7600503; 30 extra implicit-copy clauses vs the
radiation-only build, all present in the N8 build.

A/B 7600545 (node deg0069, 5 km, 4xA100, 40 min, palindrome):
| arm | ordinary | radiation | mean | mean vs S2 |
| --- | ---: | ---: | ---: | ---: |
| S2 d417be8d | 0.15264 | 1.31745 | 0.29569 | — |
| N8 only 84e21bf9 | 0.14178 | 1.30214 | 0.28428 | −3.86% |
| radiation only (RLW4d chunk 1024) c617b762 | 0.15326 | 0.42965 | 0.18720 | −36.69% |
| **HEAD** | **0.14219** | **0.41829** | **0.17609** | **−40.45%** |
Gains are additive (−0.0114 + −0.1085 = −0.1199 vs −0.1196 s). Identity: N8 vs S2 BIT IDENTICAL; HEAD vs radiation-only
BIT IDENTICAL (both passes); HEAD differs from S2 only through the radiation change (identical under -Mnofma, not normal flags).

vs CPU (pristine WRF 4.8.0, ifort, 128 ranks, same case and 40-min window, ref480_7day): mean 0.2143, ordinary 0.1541,
radiation step 0.6444 s. HEAD: mean 1.22x faster, ordinary 1.08x faster, radiation extra 0.276 vs 0.490 s (1.78x).
