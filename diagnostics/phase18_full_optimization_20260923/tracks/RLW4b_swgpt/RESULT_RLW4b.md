# R-SW step 4b — SW solver over (column x g-point): RESULT (2026-09-25)

**Radiation step 0.68842 -> 0.57169 s (−17.0% vs RLW4a; −56.7% vs S2), mean step −30.9% vs S2 (5 km, 4xA100).
Gate PASSES: RLW4a_strict vs RLW4b_strict (SW module `-Mnofma -Kieee -gpu=nofma`) whole-wrfout byte-identical.
Normal flags: differs from RLW4a (FMA contraction across the new boundaries, as LW step 2).**

## Change (`step4b.diff`, +479 lines, SW module only; generator `step4b_edit.py`; base = RLW4a)
* `spcvmc_sw_gpt` (routine seq): `spcvmc_sw`'s per-g-point body copied verbatim; its 39 slot-first scratch
  arrays `sp_*(islot,.)` -> new pool `sg_*(slot,.)`, slot = g + ngptsw*(col-in-chunk - 1); slot-last
  `sp_ztaug/ztaur/zsflxzen/zincflx` indexed by column. `reftra_sw`/`vrtqdr_sw` unchanged (explicit-shape
  `(ldsp, klev)` dummies; ldsp = the pool's real leading dimension `sg_nslot`).
* Driver, non-chem path: per 2048-column chunk, K_g (col x gpt, collapse 2) then K_r (col x lev): the 14
  flux sums in iw = 1..112 order with spcvmc_sw's `flux + zincflx*f` expressions. No atomics/reductions.
  Old S2 keeps only the output transfer; the chem path keeps `spcvmc_sw`.
* Pool: 39 x 229,376 slots x 61 x 4 B ~ 2.2 GB, fixed (independent of resolution; COLMAX-capped).

## Measurements — A/B 7598735 (node deg0053, palindrome, 10 passes)
| arm | sha | radiation | mean | vs S2 |
| --- | --- | ---: | ---: | --- |
| S2 | d417be8d | 1.31899 | 0.29573 | — |
| RLW4a | ee30fb9d | 0.68842 | 0.21839 | −47.81% / −26.15% |
| **RLW4b** | 932a7eeb | **0.57169** | **0.20421** | **−56.66% / −30.95%** |
| RLW4a_strict (SW) | e180f88f | 0.68881 | 0.21843 | −47.78% / −26.14% |
| RLW4b_strict (SW) | 614d58fd | 0.57145 | 0.20416 | −56.68% / −30.96% |
Ordinary step: inside the noise for all. Strict SW costs nothing measurable.

Steady state per radiation call, rank 0 (nsys 7598711 vs 7598020, calls 2..4):
solver 0.230 -> 0.115 s (K_g 0.079 + K_r 0.035); SW optics 0.132 s (now the largest SW stage); all SW
0.384 -> 0.269 s; all LW 0.089 s.
