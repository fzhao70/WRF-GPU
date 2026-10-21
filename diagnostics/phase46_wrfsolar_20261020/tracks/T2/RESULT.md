# Phase 46 T2: WRF-Solar second-tier options (S1THOM mp=28, S2RAD swint 1 / aer 2,3 / icloud 3) (2026-10-21)

T2 = OPT + notes/S1THOM.md + notes/S2RAD.md. Build 7895153; tests 7895154 (`infra/arms_t2a.txt`) and 7895155
(`infra/arms_t2b.txt`), CONUS 6 km, 8 A100, 1 h cold start (night), `infra/conus.pbs`. OPT = host path of each option.

| arm | OPT mean / ord median (s) | T2 mean / ord median (s) | T2 vs reference | T2 repeat |
|---|---:|---:|---|---|
| production config | 0.25136 / 0.17011 (OPT, 7892923) | 0.25171 / 0.17044 | byte identical (650588bce9c7) | - |
| refmp (phase 46 reference on Noah-MP) | 0.39928 / 0.26706 | 0.40011 / 0.26802 | byte identical (62a916487361) | - |
| swint_opt=1 | 0.28713 / 0.18134 | 0.25498 / 0.17361 | differs (GPU-vs-GPU gated) | identical |
| aer_opt=2 | 0.35139 / 0.17570 | 0.25216 / 0.17055 | differs (gated) | identical |
| icloud=3 | 0.31532 / 0.17485 | 0.25304 / 0.17033 | differs (gated) | identical |
| mp_physics=28 | 3.44883 / 3.45439 | 0.27902 / 0.19709 | differs (gated) | identical |
| mp_physics=28 + aer_opt=3 | 3.94675 / 3.42320 | 0.27930 / 0.19667 | differs (gated) | identical |

mp=28 on the GPU: 12.4x (mp=28) and 14.1x (+aer_opt=3) faster per step than the host path; it costs +27 ms per
ordinary step over mp=8 production (0.170). Open: per-field magnitude of the gated differences, daylit window.
