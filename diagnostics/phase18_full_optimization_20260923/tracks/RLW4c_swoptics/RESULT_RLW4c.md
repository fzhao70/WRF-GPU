# R-SW step 4c — SW optics over (column x layer): RESULT (2026-09-25)

**Radiation step 0.57153 -> 0.45726 s (−20.0% vs RLW4b; −65.2% vs S2), mean step −35.7% vs S2 (5 km, 4xA100).
BIT IDENTICAL to RLW4b under normal flags AND with the SW module `-Mnofma -Kieee -gpu=nofma`.**

## Change (`step4c.diff`, 388 changed lines, SW module only; generator `step4c_edit.py`; base = RLW4b)
* `cldprmc_sw`, `setcoef_sw`, `taumol_sw` and `taumol16..29` take `lay_lo, lay_hi`; every layer loop is
  clipped to the range; arithmetic unchanged. `spcvmc_sw`'s own (chem-path) taumol call passes `1, klev`.
* `laysolfr` (solar-source layer, a running scan in each band): the scan statement now runs first over
  the band's full original loop range and only the thread at the final laysolfr writes `sfluxzen`.
  Exact: in the sequential code every earlier write is overwritten by the one at the final value.
  Patterns: upper scan (16, 17, 27-29), lower scan with `min(lay+1,laytrop)` (18-25), fixed (26).
* `sfluxzen(:) = 0.0` inside taumol_sw only for a whole-column call; the per-layer path zeroes it in KB.
* Driver: KA (col x lay) cldprmc_sw + setcoef_sw + per-layer cloud/aerosol staging; KB (col) laytrop
  (count of `indfor /= 3`), laylow (lower-branch count with log(pavel) >= 6.62; unused), albedo,
  icld=0 / iaer=0 whole-array fills, flux zeroing, sfluxzen zeroing; KC (col x lay) taumol_sw.
  Error path only: ierr is the max over a column's layers.

## Measurements — A/B 7599068 (node deg0080, palindrome, 10 passes)
| arm | sha | radiation | mean | vs S2 |
| --- | --- | ---: | ---: | --- |
| S2 | d417be8d | 1.31305 | 0.29504 | — |
| RLW4b | 932a7eeb | 0.57153 | 0.20399 | −56.47% / −30.86% |
| **RLW4c** | 1200584b | **0.45726** | **0.18985** | **−65.18% / −35.65%** |
| RLW4b_strict | 614d58fd | 0.57071 | 0.20381 | −56.54% / −30.92% |
| RLW4c_strict | (bin/SHA256SUMS) | 0.45688 | 0.19017 | −65.20% / −35.54% |
Identity: RLW4b p02 vs RLW4c p03/p08 IDENTICAL; RLW4b_strict p04 vs RLW4c_strict p05/p06 IDENTICAL.

Steady state per radiation call, rank 0 (nsys 7599044 vs 7598711, calls 2..4): SW optics 0.132 -> 0.018 s
(KA 0.0126, KB 0.0011, KC 0.0041); all SW 0.269 -> 0.154 s; all LW 0.088 s.
Largest left: SW K_g 0.079, SW K_r 0.035, LW McICA generator 0.022, LW KC 0.015, LW transport 0.012 s/call.
