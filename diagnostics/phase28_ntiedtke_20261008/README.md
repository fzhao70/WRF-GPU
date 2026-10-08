# Phase 28: GPU port of New Tiedtke cumulus (cu_physics=16) (2026-10-08)

Today New Tiedtke runs on the host (0 `!$acc` in `phys/module_cu_ntiedtke.F` and `phys/physics_mmm/cu_ntiedtke.F90`).
`phys/physics_mmm` is a git SUBMODULE (gitlink 160000, no .git in the checkout): edits to `cu_ntiedtke.F90` are invisible
to the superproject and are carried as a root patch file (precedent: `patches/phase23_sync_reduction/*_physics_mmm.patch`).

Read-only assessment (2026-10-08, summary): same IFS layout as cu=6 (`(klon,klev)`, per-row call `lq=im`); 105 `do jl`
loops + 4 `jll` gather loops in cuascn + 7 `do j=1,lq` in cu_ntiedtke_run; 167 automatic arrays (~21.8 KB/column incl.
cu_ntiedtke_run arguments; 11 unused); 18 run-time module constants in `cu_ntiedtke_common` written by
`cu_ntiedtke_init` on every driver call; CCPP `errmsg` CHARACTER and assumed-shape dummies in `cu_ntiedtke_run`;
no I/O, GOTO, tables. Row couplings read as result-neutral (cutypen `is`/`needreset`, cuascn `llo3` sticky row OR,
`jlm/jlx` compaction, cudlfsn/cuddrafn `is` cycles, ktopm2 constant 2) -> harness must confirm. Extra coupling vs cu=6:
host loops `module_cumulus_driver.F:878-897` (G3/NTiedtke RTHFTEN/RQVFTEN) and
`dyn_em/module_big_step_utilities_em.F:5679-5706` (RTHFTEN decoupling + use_theta_m), tmppratec device copies only for
cu=6, t2_batch still excludes NTIEDTKESCHEME (`dyn_em/solve_em.F:632-635`; extra batched statement set_tend(RTHFTEN)).
Performance risk: cutypen `levels` loop re-zeroes 11 level arrays 28x per column.

## Base (do not modify)

| what | path |
|---|---|
| source tree = phase 27 TK_C (= commit 3138d7a24, production 87a91a8f + Tiedtke port; the sources being installed) | `base/tree/WRFV4.8.0` |
| reference binary 1b7ea5e9 (New Tiedtke on the host) | `base/bin/wrf.exe` |

## Tests

* Gate: `qsub -v ARMS_FILE=<abs arms>,OUTDIR=<dir>,RUNSEC=600,HIST=40,IOFIELDS=RAINCV/PRATEC/RTHCUTEN/RQVCUTEN/RQCCUTEN/RQICUTEN/RUCUTEN/RVCUTEN infra/gate_cu.pbs`
  (5 km, 4 A100, fixed dt 40 s, history every step + cumulus fields); labels `ntk_*` -> cu_physics=16 on domain 1
  (cudt=0), `tk_*` -> 6, `kf_*` -> 1. Compare `infra/cmp_wrfout.py DIR_A DIR_B` (ULP).
  Cases: dry ocean `real_case_5km_derecho_4a100/run`, dry coast `real_case_coast_5km_derecho_4a100/run`;
  moist (phase 24) `../phase24_convection_scheme_20261006/tracks/KFETA/moist/{ocean,coast}/run`;
  wet (phase 26) `../phase26_thompson_mp_20261007/tracks/THOMPSON/wet/{ocean,coast}/run`.
* Timing: `qsub -v CU=16,GRID=<5km|1km>,NG=<4|8>,SPEC=<abs spec>,ORDER="A B B A",CASES=<ocean|coast>[,RUNDIR=<run dir>],OUTDIR=<dir> ... infra/ab.pbs`
  (gate step times include history every step; not performance numbers).
* Build: `qsub -v TREE=tracks/<name>,TOUCH="<files>"[,OUT=<abs bin dir>] -o tracks/<name>/logs/build.log infra/build.pbs`
  (check that the build recompiles `phys/physics_mmm/cu_ntiedtke.F90` when touched).

## Acceptance (same policy as phases 26-27)

1. Port vs base wrfout byte identical on the dry gates (5 km ocean, coast) + same-binary repeat byte identical.
2. Moist and wet inputs (New Tiedtke must fire: RAINCV > 0 / RTHCUTEN != 0): port repeat byte identical (GPU vs GPU);
   port vs base reported in ULP (first frame after step 1) and firing counts compared, not gated.
3. cu_physics=0, 1 and 6 runs byte identical to base (shared driver/dynamics code).
4. Performance: A/B (A = base, B = port) cu_physics=16 lower mean s/step (5 km 4 A100; 1 km 8 A100).

## Tracks

| track | goal | status |
|---|---|---|
| `tracks/NTK_base` | base gates (dry/moist/wet, firing counts, repeats), host cost A/B (CU=16 vs CU=0), host harness: row vs per-column calls | DONE: no result-changing row coupling (0 columns, 24 case-steps); pool reuse safe; host cost 5 km +0.272 s, 1 km +1.968 s (`tracks/NTK_base/RESULT.md`) |
| `tracks/NTK_port` | the port (SPEC + codex, submodule patch), coupling fixes, t2_batch audit, gates, baseline A/B (no tuning) | DONE: v2 08a12f8c (foe* VALUE dummies: NVHPC lost-store bug in v1); 13/13 gates; 5 km -79%, wet -89%, 1 km -89% (`tracks/NTK_port/RESULT.md`) |
| `tracks/NTK_opt` | optimization: static analysis now; then profile the port binary (STATUS.md) and implement byte-identical speedups | DONE: w8 85a4a364, 11/11 gates byte identical to v2; vs v2 5 km -5.3%, wet -3.0%, 1 km -8.1%; over cu=0 1 km +13.3 ms (`tracks/NTK_opt/RESULT.md`) |

## Rules

Work only inside your own track. Never edit `base/`, `infra/`, the repo checkout (git: no add/commit/branch), production
arms (`real_case_*`), `real_case_multires_derecho_build` (a phase 27 install is in progress there), or other phase
folders. No install, no commit, no push, never delete outside your track. Codex may implement to a written spec,
confined to the track folder; review its diff and verify on the built binary. Every PBS job `-l job_priority=premium`,
account WYOM0247. Lessons: `../phase24_convection_scheme_20261006/README.md` (rules 1-9),
`../phase27_tiedtke_20261007/tracks/{TK_port,TK_base,TK_prof,TK_F1F3,TK_F2}/RESULT.md`, `TK_F1F3/AUDIT.md`.
`qstat` sometimes reports "Unknown Job Id" for running jobs: also check job end markers in logs.
