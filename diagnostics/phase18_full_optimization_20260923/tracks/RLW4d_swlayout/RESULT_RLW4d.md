# R-SW step 4d — SW solver scratch column-fastest: RESULT (2026-09-25)

**Radiation step 0.45694 -> 0.42792 s (−6.35% vs RLW4c; −67.5% vs S2), mean step −37.0% vs S2 (5 km, 4xA100).
BIT IDENTICAL to RLW4c under normal flags AND with the SW module `-Mnofma -Kieee -gpu=nofma`.**

Change (`step4d.diff`, 8 lines; generator `step4d_edit.py`; base = RLW4c): sg_ slot = column-in-chunk +
nc_g*(g-point - 1) (was g-point + ngptsw*(column - 1)); K_g and K_r loop with the column fastest.
Layout and thread order only.

A/B 7599502 (node deg0072): S2 1.31863 / 0.29580; RLW4c 0.45694 / 0.18999; **RLW4d 0.42792 / 0.18637**;
RLW4c_strict 0.45607; RLW4d_strict 0.42798. Identity: RLW4c p02 vs RLW4d p03/p08 IDENTICAL;
RLW4c_strict p04 vs RLW4d_strict p05/p06 IDENTICAL.

Steady state per radiation call, rank 0 (nsys 7599483 vs 7599044, calls 2..4): K_r 0.0345 -> 0.0027 s;
K_g 0.0793 -> 0.0788 s (branch uniformity did not help); all SW 0.154 -> 0.122 s; all LW 0.088 s.

## Chunk sweep — A/B 7600204 (node deg0072)
| sw_gpt_chunk | sg_ pool | radiation | mean |
| ---: | ---: | ---: | ---: |
| 1024 | ~1.1 GB | 0.42807 | 0.18655 |
| 2048 | ~2.2 GB | 0.42688 | 0.18654 |
| 4096 | ~4.4 GB | 0.42427 | 0.18552 |
Noise floor 0.00255 s (radiation). 1024 vs 2048: inside the noise. 4096 vs 2048: −0.61%, 1.0x the floor
(marginal) for 2.2 GB more per GPU. All three whole-wrfout byte-identical (chunking only regroups columns).
