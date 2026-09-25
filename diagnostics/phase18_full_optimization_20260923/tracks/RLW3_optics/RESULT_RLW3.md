# R-LW step 3 — LW optics over (column x layer): RESULT (2026-09-25)

**Radiation step 1.3192 -> 0.6872 s (−47.9% vs S2; −27.0% vs RLW2), mean step −26.2% (5 km, 4xA100).
BIT IDENTICAL to RLW2 under normal flags AND under `-Mnofma -Kieee -gpu=nofma`.**

## Change (`step3.diff`, edit script `step3_edit.py`; base = RLW2 source)
The one-thread-per-column optics kernel (cldprmc + setcoef + taumol + taut) is three kernels:
* KA (col x lay): `cldprmc` + `setcoef` for one layer (`lay_lo = lay_hi = lay`)
* KB (col): `laytrop` = count of layers with `indfor /= 3` (setcoef's own lower/upper branch marker)
* KC (col x lay): `taumol` for one layer (the 32 `taugb` loops clipped to [lay_lo, lay_hi]) + taut
19 routines gain `lay_lo, lay_hi`; arithmetic unchanged. `cldprmc`'s per-slot scratch
`c_absco{ice,liq,sno}(ig,islot)` became scalars (threads of one column share a slot).
Error path only: `ierr` is the max code over a column's layers, not the first hit. Implicit copies 522 (unchanged).

## Measurements — A/B job 7592555 (palindrome, 10 passes)
| arm | radiation | mean | vs S2 |
| --- | ---: | ---: | --- |
| S2 `d417be8d` | 1.31921 | 0.29576 | — |
| RLW2 `0bad2754` | 0.94092 | 0.24965 | −28.68% / −15.59% |
| **RLW3 `5e80ec39`** | **0.68720** | **0.21824** | **−47.91% / −26.21%** |
| RLW2_strict `bf772f42` | 0.94833 | 0.25027 | −28.11% / −15.38% |
| RLW3_strict | 0.68767 | 0.21873 | −47.87% / −26.04% |
Ordinary step: all inside the noise. Strict flags now cost 0.07% of the radiation step.

Identity (whole wrfout, cmp): RLW2_strict p04 vs RLW3_strict p05 and p06 **IDENTICAL**;
RLW2 p02 vs RLW3 p03 (normal flags) **IDENTICAL**. All same-arm controls identical.

nsys rank 0, 20 min (job 7592530): optics 1.098 s -> 0.089 s (KA 0.016, KB 0.003, KC 0.070);
all rrtmg_lw_rad kernels 1.331 -> 0.320 s; all GPU kernels 6.959 -> 5.964 s.
