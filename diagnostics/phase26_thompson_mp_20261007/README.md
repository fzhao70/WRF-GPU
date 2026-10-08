# Phase 26: GPU port of Thompson microphysics (mp_physics=8) (2026-10-07)

Today Thompson runs on the host inside the GPU build (0 `!$acc` lines in `phys/module_mp_thompson.F`).
Scope (user 2026-10-07): mp_physics=8 column scheme + `calc_effectRad` (RRTMG uses the Thompson radii);
`calc_refl10cm` (do_radar_ref=1 history steps), aerosol-aware (mp=28) and hail-aware (mp=38) stay on a host path.

## Base (do not modify)

| what | path |
|---|---|
| source tree = production 0db34dbe build tree (copy of `real_case_multires_derecho_build/build`) | `base/tree/WRFV4.8.0` |
| reference binary 0db34dbe (Thompson on the host) | `base/bin/wrf.exe` |
| Thompson lookup tables (`qr_acr_qg_V4.dat`, `qr_acr_qsV2.dat`, `freezeH2O.dat`) written by a base run | `tables/` (linked into every run by infra) |

## Tests

* Gate (5 km, 4 A100, fixed dt 40 s, 600 s, history every step): `qsub -v ARMS_FILE=<abs arms>,OUTDIR=<dir>,RUNSEC=600,HIST=40 infra/gate.pbs`;
  labels `thom_*` set mp_physics=8. Compare `infra/cmp_wrfout.py DIR_A DIR_B`.
  Cases: dry ocean `real_case_5km_derecho_4a100/run`, dry coast `real_case_coast_5km_derecho_4a100/run`;
  moist (synthetic, phase 24): `../phase24_convection_scheme_20261006/tracks/KFETA/moist/{ocean,coast}/run`.
* Timing: `qsub -v MP=8,GRID=<5km|1km>,NG=<4|8>,SPEC=<abs spec>,ORDER="A B B A",CASES=<ocean|coast>[,RUNDIR=<moist run>],OUTDIR=<dir> ... infra/ab.pbs`.
* Build: `qsub -v TREE=tracks/<name>,TOUCH="phys/module_mp_thompson.F" -o tracks/<name>/logs/build.log infra/build.pbs`.

## Acceptance (user 2026-10-07: bit identity and performance only)

1. Port vs base wrfout byte identical on the dry gates (5 km ocean and coast, mp=8), and same-binary repeat byte identical.
2. Moist synthetic inputs: port repeat byte identical (GPU vs GPU). Port vs host base reported in ULP, not gated
   (device vs host libm `exp/log/**` cannot match).
3. Performance: A/B (A = base, B = port) mp=8 shows lower mean s/step (5 km 4 A100; 1 km 8 A100).

## Tracks

| track | goal | status |
|---|---|---|
| `tracks/THOMPSON` | port per `tracks/THOMPSON/SPEC.md` (codex implements, reviewed) | DONE: bin b51ea44d; dry gates + repeats byte identical; wet repeat identical; 5 km -90.5%, 1 km -94.8% (`tracks/THOMPSON/RESULT.md`) |

## Rules

Work only inside your track. Never edit `base/`, `infra/`, the repo checkout, production arms (`real_case_*`),
`real_case_multires_derecho_build`, or other phase folders. No install, no commit, no push, never delete outside the
track. Every PBS job `-l job_priority=premium`, account WYOM0247.
