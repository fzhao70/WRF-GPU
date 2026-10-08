# NTK_base result (2026-10-08)

Details: `BASE_GATES.md` (Task A gates), `HARNESS.md` (Task B).

## Task A: base gates (base/bin 1b7ea5e9, RUNSEC=600, HIST=40, 15 steps, `infra/gate_cu.pbs` + IOFIELDS)

* Jobs: 7763481 (ntk_ocean_base, _rep, tk_ocean_base, kf_ocean_base, ocean_base), 7763482 (ntk_coast_base, _rep, coast_base),
  7763483 (ntk_moist_{ocean,coast}_base, _rep), 7763484 (ntk_wet_{ocean,coast}_base, _rep, tk_wet_coast_base).
  Outputs `gates/<job>/<label>/`; all rc=0, 15 steps.
* Repeat identity (`analysis/cmp_base.txt`): all 6 cu=16 cases byte identical to their repeat (GATE PASS x6).
* New Tiedtke vs cu_physics=0 on dry ocean/coast: differs (GATE FAIL, e.g. dry ocean file 1 U 29667924 points);
  RQVCUTEN != 0 in all 62001 columns every frame from the q/(1+q) round trip, no rain, RTHCUTEN = 0. Dry gates therefore exercise
  every column but not the convective paths.
* Firing per frame (`analysis/exercise_base.txt`; RAINCV>0 columns / RTHCUTEN!=0 columns, frame 1 = after step 1):
  dry 0 / 0 every frame; moist ocean 0/0 (f1), 308/4507 (f2), 0-114/1572-2818 (f3-15);
  moist coast 25291/25334 (f1), 20578-32572/25186-35010; wet ocean 28620/32522 (f1), 48329-56812/47888-61009;
  wet coast 46857/47437 (f1), 50407-60962/50510-61009. Max RAINCV 0.7245 mm (wet coast f2).
  Unlike cu=6, New Tiedtke fires at step 1 on moist coast and both wet cases.
* Dump build (309ab639, job 7763781) wrfout byte identical to 7763483/7763484 on all 4 moist/wet cases (`analysis/cmp_dump_vs_base.txt`).

## Host cost of New Tiedtke (`infra/ab.pbs`, base bin 1b7ea5e9, ORDER=A, arm namelist = adaptive dt, 20 min; `runs/<job>/results.txt`)

| case | cu=16 job | mean s/step | ordinary | cu=0 job | mean s/step | ordinary | mean delta (ratio) |
|---|---|---|---|---|---|---|---|
| 5 km ocean, 4 A100 | 7763487 | 0.33528 (27 steps) | 0.31730 | 7763488 | 0.06321 (27) | 0.04569 | +0.27207 s (5.30x) |
| 1 km ocean, 8 A100 (2 nodes) | 7763489 | 2.16745 (147) | 2.14375 | 7763490 | 0.19946 (147) | 0.17604 | +1.96799 s (10.87x) |
| 5 km wet coast (RUNDIR phase 26 wet), 4 A100 | 7763491 | 0.66973 (52) | 0.65824 | 7763492 | 0.05906 (53) | 0.04913 | +0.61067 s (11.34x) |

Single runs (no repeat). For scale: phase 27 base (host old Tiedtke, aee0ff53) 5 km ocean 0.07621 s (TK_C run 7757850) vs cu=0 0.06359 s (7757853), i.e. +13 ms
over cu=0; New Tiedtke on the host costs 21x that at 5 km.

## Task B: row-coupling harness (moist/wet x ocean/coast, steps 1 2 3 5 10 15 = 24 case-steps, 62001 columns each)

* Fidelity: harness row call with the production objects reproduces the WRF-dumped outputs bitwise (0 columns) in all 24 case-steps;
  recompiled (`orig`) and instrumented (`diag`) variants are bit-identical to production.
* Row (lq=im) vs per-column (lq=1): 0 differing columns in all 24 case-steps, all 8 fields (no ULP to report).
* Couplings: llo3 sticky OR, cutypen is-exits + cudlfsn/cuddrafn is-cycles, needreset, jlm/jlx compaction, itopm2: each removed
  alone and all together change 0 columns (row and col), while being exercised in up to 30933 (llo3), 61967 (cutypen exit),
  61501 (needreset), 61936 (cudlfsn/cuddrafn cycle) columns per step. itopm2 from 4(b) is dead (cuflxn sets ktopm2=2).
* Read-before-write: gfortran sNaN/-999999/T vs 0/0/F local fills give identical outputs (0 columns, both modes, 24 case-steps), and
  the sNaN build with -ffpe-trap=invalid (-O0) never traps. A persistent pool that keeps old values in locals is safe.
* For the port: plain one-column-per-thread is exact; no row split/reduction needed.

Disk: dumps (gates/7763781/*/nk{in,out}_*.bin), the dump-run wrfout (byte identical to the base gates) and per-tile harness outputs deleted after recording; `tree/` (instrumented copy) and
`bin_dump/` kept.
