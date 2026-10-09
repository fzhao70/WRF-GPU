# Phase 29: audit of the NVHPC by-reference stale-value bug in ported schemes (2026-10-08)

Phase 28 (`../phase28_ntiedtke_20261008/tracks/NTK_port/`, `STATUS.md`, reproducer `harness/adj/t3.f90`, logs
`run3.log`/`run4.log`) found an NVHPC 25.9 device-code bug: in `!$acc routine seq` code,
`zqsat = foeewm(pt(jl,kk))`; then `pt(jl,kk)` is updated; then `foeewm(pt(jl,kk))` again returns the FIRST call's value
(all 1000 test columns; host correct; not FMA, not FTZ). Fix used there: the scalar functions take their argument by
VALUE. Dry gates never reach such code (no saturation); only exercised (moist/wet) runs show it.

Question: do the schemes already in production 78e0a820 have the same defect on the GPU path? Candidates: Thompson
(mp=8; `phys/module_mp_thompson.F`, rslf/rsif/iceDeMott/iceKoop/activ_ncloud/Eff_aero, calc_effectRad), old Tiedtke
(cu=6; `phys/module_cu_tiedtke.F`, tlucua/tlucub/tlucuc in cuadjtq), KF-Eta (cu=1; `phys/module_cu_kfeta.F`,
TPMIX2/DTFRZNEW/... ) and BMJ (cu=2; `phys/module_cu_bmj.F`), plus any other routine-seq code in the tree
(WSM6, YSU, sfclayrev, RRTMG, Noah LSM, Noah-MP).

## Base (do not modify)

| what | path |
|---|---|
| production 78e0a820 build tree (copy of `real_case_multires_derecho_build/build`) | `base/tree/WRFV4.8.0` |
| production binary 78e0a820 | `base/bin/wrf.exe` |

## Tests

* Gate: `qsub -v ARMS_FILE=<abs arms>,OUTDIR=<dir>,RUNSEC=600,HIST=40,IOFIELDS=RAINCV/PRATEC/RTHCUTEN/RQVCUTEN/RQCCUTEN/RQICUTEN/RUCUTEN/RVCUTEN infra/gate_cu.pbs`
  (5 km, 4 A100, fixed dt 40 s, history every step); labels: `thom_*` mp=8, `tk_*` cu=6, `kf_*` cu=1, `bmj_*` cu=2,
  `ntk_*` cu=16. Compare `infra/cmp_wrfout.py A B` (ULP). Inputs: moist (phase 24)
  `../phase24_convection_scheme_20261006/tracks/KFETA/moist/{ocean,coast}/run`, wet (phase 26)
  `../phase26_thompson_mp_20261007/tracks/THOMPSON/wet/{ocean,coast}/run`, dry production run dirs.
* Build: `qsub -v TREE=tracks/<name>,TOUCH="<files>"[,OUT=<abs bin>] -o tracks/<name>/logs/build.log infra/build.pbs`.
* Host-replay method (phase 27 TK_base/TK_port harness; phase 28 NTK_base/NTK_port harness): dump scheme inputs/outputs
  from an instrumented copy, replay the ported source on the host (FMA off) vs the GPU (FMA off); the bug shows as
  GPU-only differences far above libm level (threshold flips, convecting where host does not).

## Acceptance per scheme

Verdict AFFECTED / NOT AFFECTED with evidence. If affected: a VALUE-dummy (or local-copy) fix with arithmetic unchanged,
dry gates byte identical to 78e0a820, moist/wet GPU repeat identical, and evidence that the fixed GPU path now agrees
with the host replay at libm level; A/B timing (no slowdown).

## Tracks

| track | goal | status |
|---|---|---|
| `tracks/SCAN` | characterise the bug (minimal conditions), then scan ALL device code in the tree for the pattern | DONE: store-call-store in one basic block loses S1 (-O2; -O1 avoids); 0 triggering sites in production (`BUG.md`, `SCAN.md`) |
| `tracks/THOM` | Thompson mp=8 | DONE: NOT AFFECTED (VALUE variant byte identical; host replay at libm level) |
| `tracks/CU` | old Tiedtke cu=6, KF-Eta cu=1, BMJ cu=2 | DONE: NOT AFFECTED (VALUE byte identical); host=GPU bitwise with shared math for Tiedtke/KF; BMJ residual = -O2 vectorizer reordering column sums (gone with -Mnovect/-O1) |

## Rules

Work only inside your own track (`cp -a base/tree tracks/<name>/tree` if you build). Never edit base/, infra/, the repo
checkout (no git), production arms (`real_case_*`), `real_case_multires_derecho_build`, or other phase folders (phase 28
agents are still working there — read only). No install, no commit. Every PBS job `-A WYOM0247 -l job_priority=premium`.
`qstat` sometimes reports "Unknown Job Id" for running jobs: also check end markers. Report ULP, never maxabs. Delete
your own bulky dumps once results are recorded (inside your track only).
