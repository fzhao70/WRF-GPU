# rad4r: RAD4 (column-first SW solver inputs) retried with the contraction defect fixed, 2026-10-02

## Root cause of the 2026-09-30 7-day failure (B11, 4/43)
SASS of `spcvmc_sw_gpt` (cuobjdump + nvdisasm --print-line-info), B10 vs B11, per source line: the active cloudy
branch (`icpr >= 1`) statement `sg_zomco = ztauc*zomcc + taucmc*omgcmc` compiles to
  B10: fma(ztauc, zomcc, round(taucmc*omgcmc))  -- the dummy-argument product was shared with the next statement
  B11: fma(taucmc, omgcmc, round(ztauc*zomcc))  -- module-array operands, product recomputed, the other one fused
Every other line matched (one harmless `zrk2 = 2*zrk` scheduling difference). The two orders differ in ~23% of random
cloudy-layer cases (exact-rational check). Clouds are absent from the SW solver for the first 40 min (oracle below),
which is why B11 passed every 40-min identity check and diverged only at call 213.

## Fix (R4F, `module_ra_rrtmg_sw.F.R4F`)
RAD4 + `zcmco = taucmc*omgcmc` computed once and used by both statements (B10's dataflow); the unused `icpr == 0`
branch restored to production. SASS of the two statements then matches B10 operand for operand.

## Oracle (`module_ra_rrtmg_sw.F.R4O2`, WRF_RAD4_ORACLE=1): production solver vs RAD4 solver, every call, bitwise
| run | job | values compared | mismatches | cloudy slot-layers |
| --- | --- | ---: | ---: | ---: |
| R4O2 (fixed), 1 km 20 min | 7688573 | 1.64e11 | 0 | 0 |
| R4O2_B11 (unfixed), 1 km 20 min / 5 km 40 min | 7688573 | 1.64e11 / 2.03e10 | 0 / 0 | 0 / 0 |
| R4O2_PERT (deliberate 1-ULP in omcc), 1 km / 5 km | 7688573 | 1.64e11 / 2.03e10 | 5.78e10 / 7.36e9 (every rank-call) | 0 |
The oracle detects a 1-ULP change everywhere; short windows contain no cloudy g-point layers, so they cannot test the
cloudy branch. 7-day 5 km oracle runs (clouds from call 117 on):

| 7-day oracle | job | rank-calls | values compared | rank-calls with clouds | mismatches | wrfout vs COMB2 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| R4O2 (fixed) | 7689004 | 4459 | 2.71e12 | 3118 | **0** | 43/43 |
| R4O2_B11 (unfixed) | 7689005 | 4459 | 2.71e12 | 3116 | 1.60e9 in 3109 rank-calls, first at call 117 (= first cloudy call), max 4 ULP | 4/43 (reproduces B11) |

The unfixed solver differs from production in essentially every cloudy call; the fixed one matches bit for bit over
2.7e12 values.

## Gates and timing (R4F, wrf.exe 04ab344e)
* **5 km 7-day (job 7688355): 43/43 byte identical** to the COMB2 reference (B11 was 4/43). Wall 1462 s.
* A/B vs production 42fe1a2e (7688353/7688354), all outputs byte identical:

| case | mean P -> F | radiation step |
| --- | --- | --- |
| 5 km | 0.07372 -> 0.07332 (-0.54%) | -3 ms (-1.4%) |
| 2.5 km | 0.14941 -> 0.14930 (-0.07%) | -13 ms (-1.6%) |
| 1 km 4 A100 | 0.40967 -> 0.40858 (-0.26%) | -55 ms (-1.8%) |
| 1 km 8 A100 | 0.22911 -> 0.22793 (-0.52%) | -28 ms (-1.7%) |

The solver gain (-27% measured in phase 19) is mostly paid back by the new staging kernel (10 arrays copied per chunk).
