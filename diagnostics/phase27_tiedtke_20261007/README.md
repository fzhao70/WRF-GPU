# Phase 27: GPU port of Tiedtke cumulus (cu_physics=6) (2026-10-07)

Today Tiedtke runs on the host (0 `!$acc` in `phys/module_cu_tiedtke.F` and `phys/module_cumulus_driver.F`).
Assessment (read-only, 2026-10-07): IFS layout `(klon,klev)` vectorised over one j-row (`tiecnv(lq=ite-its+1)` per j);
77 `do jl` + 6 `do j=1,lq` horizontal loops; no I/O, tables or run-time module state; ~15 KB scratch per column.
Row coupling: `cumastr_new:959 if(icum.eq.0) return` (second ascent runs for all columns of a row if any column
convects) and `cuflx:2249-2264` row-min `ktopm2` -> a per-column kernel needs a kernel split (K1 / row any(ldcum) /
K2 / row min(kctop) / K3) to reproduce the host exactly. Scratch notes of the assessment:
`/glade/derecho/scratch/fzhao/tmp/claude-35686/-glade-derecho-scratch-fzhao-WRF-GPU-WRFV4-8-0/6419d98f-7231-412e-a359-db6e86b1b015/scratchpad/tiedtke/`.

## Base (do not modify)

| what | path |
|---|---|
| source tree = production 0db34dbe + phase 26 Thompson port (commit 5015d15c5; = the phase 26 install sources) | `base/tree/WRFV4.8.0` |
| reference binary b51ea44d (Tiedtke on the host) | `base/bin/wrf.exe` |

## Tests

* Gate (5 km, 4 A100, fixed dt 40 s, history every step): `qsub -v ARMS_FILE=<abs arms>,OUTDIR=<dir>,RUNSEC=600,HIST=40 infra/gate.pbs`;
  labels `tk_*` set cu_physics=6 on domain 1 (cudt=0: every step). Compare `infra/cmp_wrfout.py DIR_A DIR_B`.
  Cases: dry ocean `real_case_5km_derecho_4a100/run`, dry coast `real_case_coast_5km_derecho_4a100/run`;
  moist (phase 24) `../phase24_convection_scheme_20261006/tracks/KFETA/moist/{ocean,coast}/run`;
  wet (phase 26) `../phase26_thompson_mp_20261007/tracks/THOMPSON/wet/{ocean,coast}/run`.
* Timing: `qsub -v CU=6,GRID=<5km|1km>,NG=<4|8>,SPEC=<abs spec>,ORDER="A B B A",CASES=<ocean|coast>[,RUNDIR=<moist/wet run>],OUTDIR=<dir> ... infra/ab.pbs`
  (gate step times include history every step and are not performance numbers).
* Build: `qsub -v TREE=tracks/<name>,TOUCH="phys/module_cu_tiedtke.F" -o tracks/<name>/logs/build.log infra/build.pbs`.

## Acceptance (same policy as phase 26)

1. Port vs base wrfout byte identical on the dry gates (5 km ocean, coast) + same-binary repeat byte identical.
2. Moist and wet inputs (Tiedtke must fire: RAINCV > 0): port repeat byte identical (GPU vs GPU); port vs base
   reported in ULP (first frame after step 1), not gated.
3. Performance: A/B (A = base, B = port) cu_physics=6 lower mean s/step (5 km 4 A100; 1 km 8 A100).

## Tracks

| track | goal | status |
|---|---|---|
| `tracks/TK_base` | base gates (dry/moist/wet, firing counts) + host harness | DONE: only cumastr_new:959 couples rows (`tracks/TK_base/RESULT.md`) |
| `tracks/TK_port` | the port | DONE: bin aee0ff53; dry gates + all repeats byte identical; 5 km -64%, wet -76%, 1 km -80% (`tracks/TK_port/RESULT.md`) |
| `tracks/TK_prof` | profile of the residual Tiedtke cost (+13 ms 5 km, +46 ms 1 km) | DONE (`tracks/TK_prof/RESULT.md`): RQVFTEN host loop, t2_batch off, kernel batching/syncs |
| `tracks/TK_F1F3` | F1 RQVFTEN loop to the device; then F3 t2_batch audit + enable for cu=6 (and KF/BMJ if clean) | DONE: 4b1e2bd8 byte identical; Tiedtke -8.1..-8.8%, KF -7.3% (`tracks/TK_F1F3/RESULT.md`, `AUDIT.md`) |
| `tracks/TK_F2` | F2 Tiedtke: one batch per tile, async launches + one wait, akpbl loop to the device | DONE: 7981cb88 byte identical; 1 km -2.9% (`tracks/TK_F2/RESULT.md`) |
| `tracks/TK_C` | port + F1 + F3 + F2 combined | DONE: 1b7ea5e9, 13/13 gates byte identical; vs TK_port 5 km -8.6/-9.3%, 1 km -11.4%; Tiedtke over cu=0 +6.3 ms (5 km), +16.6 ms (1 km) (`tracks/TK_C/RESULT.md`) |

## Rules

Work only inside your own track. Never edit `base/`, `infra/`, the repo checkout (git: no add/commit/branch), production
arms (`real_case_*`), `real_case_multires_derecho_build` , or other phase folders. No
install, no commit, no push, never delete outside your track. Codex may implement to a written spec, confined to the
track folder; review its diff and verify on the built binary. Every PBS job `-l job_priority=premium`, account
WYOM0247. Lessons: `../phase24_convection_scheme_20261006/README.md` (rules 1-9) and
`../phase26_thompson_mp_20261007/tracks/THOMPSON/{SPEC,RESULT}.md`.
