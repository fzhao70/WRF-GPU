# 5 km cloud bias: it is the WRF version, not the port (2026-09-23)

Script `compare_arms_p18.py` (Codex-written, checked), output `results_p18.txt`. Period means over
the common cloudy frames (>= 2020-07-16_00, 60 h runs, 128 CPU ranks each).

| pair | what it isolates | QCLOUD | QRAIN | QVAPOR | CLDFRA colmax |
|---|---|---:|---:|---:|---:|
| C1b - R | WRF 4.7.0som -> pristine 4.8.0 (same ifort, same reference namelist) | **+55.14%** | **+362.05%** | +0.090% | **+24.49%** |
| C1 - C1b | our control namelist vs the reference's (only sf_lake_physics, use_lakedepth differ) | 0.00% | 0.00% | 0.000% | 0.00% |
| C2 - C1 | our port source + nvfortran (same namelist, CPU) | +1.40% | +6.15% | -0.008% | +0.92% |

Independent spot check (Claude, 2020-07-17_12, raw wrfout): QCLOUD domain mean R 1.969461e-07,
C1b 2.919212e-07, C1 2.919212e-07 (identical to C1b), C2 2.972985e-07.

Conclusion: the GPU arm's cloud excess against the reference is the 4.7.0som -> 4.8.0 version
change. Our port plus the compiler adds ~1.4% QCLOUD on the CPU. This SUPERSEDES the statement
"The WRF version is not the cause" in real_case_5km_derecho_4a100/VERIFICATION.md and
real_case_2.5km_derecho_4a100/VERIFICATION.md, which rested on WSM6 source identity, not a run.

Not measured: C2 -> G (GPU execution of the same source). The 5 km GPU 7-day wrfout files are no
longer in real_case_5km_derecho_4a100/runs/7day. Consequence for phase 18: any physics-changing
option (R-LAG) must be verified against a WRF 4.8.0 CPU reference, not against R.

## Addendum: C3 (pristine 4.8.0, nvfortran, CPU) — run 7582427, `compare_arms_c3.py`, `results_c3.txt`

| pair | what it isolates | QCLOUD | QRAIN | QVAPOR | CLDFRA colmax |
|---|---|---:|---:|---:|---:|
| C3 - C1 | compiler alone (ifort -> nvfortran, pristine source) | +0.79% | +1.36% | +0.002% | +0.69% |
| C2 - C3 | our port alone (nvfortran, CPU) | +0.61% | +4.73% | -0.010% | +0.23% |

C3's binary is the 2026-09-21 build (sha256 ba9ce5a4…); its only non-pristine file,
physics_mmm/mp_wsm6_effectRad.F90, differs by `!$acc` lines only, inert without -acc.
