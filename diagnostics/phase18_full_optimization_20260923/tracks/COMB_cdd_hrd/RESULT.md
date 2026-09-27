# CDD + HRD on N16 (2026-09-26/27)

Mean step, s (palindrome A/B, same node, 4xA100; wrfout cmp-identical to N16 in every job):

| | 5 km (7614512) | 2.5 km (7614513) | 1 km (7614514) |
| --- | ---: | ---: | ---: |
| N16 | 0.16270 | 0.32841 | 1.0651 |
| HRD v2 | 0.13769 (-15.4%) | 0.26735 (-18.6%) | - |
| COMB = CDD + HRD v2 | **0.13111 (-19.4%)** | **0.26023 (-20.8%)** | **0.8313 (-21.9%)** |

Single-track A/Bs vs N16: CDD -3.5% / -1.7% (7613421/7613422); HRD v1 -15.3% / -19.6% (7613593/7613594,
TH2 1 ULP at 85 points -> v2); HRD v2 -15.3% / -19.1% (7614398/7614399, identical).
5 km: 128-core CPU node (ifort 4.8.0) 0.2143 s -> GPU 1.63x.
Binaries: CDD dde06c21, HRD v2 22fb141a, COMB (tracks/COMB_cdd_hrd/bin/SHA256SUMS).
Not yet done: 7-day verification of COMB (expected byte-identical to N16's 7-day), production staging,
carrier patches for the Noah-MP submodule files (patches/noahmp_gpu_port stage 05).

## 7-day 5 km (job 7614661, 2026-09-27)
SUCCESS, 43 wrfout, all 43 byte-identical to gpu7day_5km_n16 (N16) -> same verify_ref480 PASS as N16/HEAD.
Wall 2194 s (N16 2652 s, HEAD 2869 s, 128-core CPU node 3482 s -> GPU 1.59x over 7 days). Different jobs/nodes: indicative only.
