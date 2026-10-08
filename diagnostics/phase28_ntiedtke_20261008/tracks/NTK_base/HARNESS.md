# NTK_base: host harness for the New Tiedtke row couplings (2026-10-08)

## Verdict

* **Row call (`cu_ntiedtke_run(lq=im)`) and per-column call (`lq=1`) give bit-identical outputs**: 0 differing columns of 62001
  in all 24 case-steps (moist/wet x ocean/coast x steps 1, 2, 3, 5, 10, 15), all 8 output fields. No ULP to report.
* **Every candidate coupling is result-neutral.** Each one removed alone (and all five together, `percol`) changes 0 columns
  in both modes, in all 24 case-steps, although each is exercised heavily (table below):
  cuascn `llo3` sticky row OR, cutypen `is` exits (2) + cudlfsn/cuddrafn `is` cycles (2), cutypen `needreset` row OR,
  cuascn `jlm/jlx` compaction (+ `jlm>0` guard on cuadjtqn), cumastrn `itopm2` (dead: cuflxn sets `ktopm2=2` before any read).
* **No read-before-write of locals reaches the outputs**: gfortran builds of the production sources with locals filled with
  sNaN/-999999/.true. vs 0/0/.false. give identical outputs (0 columns, row and col, 24 case-steps), and the sNaN build with
  `-ffpe-trap=invalid` at -O0 completes every call without a trap (no uninitialised real is ever used in arithmetic or compares).
  So a persistent device pool that keeps previous values in the locals is safe for this code.
* For the port: one column per thread, no row split and no row reduction are needed (unlike cu=6, which needs the line-959 split).

## Method

1. Instrumented WRF: `tree/` = copy of `base/tree` (cp -a). Only `phys/module_cu_ntiedtke.F` changes: `cu_ntiedtke_driver`
   writes all inputs at entry and all outputs at exit, per tile, on the steps in env `NTK_DUMP_STEPS`
   (`nkin_s<step>_i<its>_j<jts>.bin`, `nkout_*`). Base copy of the file: `logs/module_cu_ntiedtke.F.base`.
   Built with `infra/build.pbs` as job 7763527 into `bin_dump/wrf.exe` (sha 309ab639; only module_cu_ntiedtke recompiled).
2. Dump run: job 7763781 (`arms/dump.txt`, steps 1 2 3 5 10 15) on wet coast, wet ocean, moist coast, moist ocean.
   Its wrfout is byte identical to the base gates 7763483/7763484 on all 4 cases (`analysis/cmp_dump_vs_base.txt`, GATE PASS x4),
   so the dumps are the base model's own state.
3. Harness (`harness/`): `src/ntkh.f90` replays one dumped tile through `cu_ntiedtke_driver`, in `row` mode (one driver call over the
   tile = the model) or `col` mode (one driver call per column, `its=ite=i, jts=jte=j` -> `lq=1`). Variants (`mkvariants.py`,
   which also checks that `orig` equals the production preprocessed sources byte for byte):
   * `prod`: production objects `base/tree/.../phys/module_cu_ntiedtke.o` + `phys/physics_mmm/cu_ntiedtke.o`, linked as is;
   * `orig`: production preprocessed `cu_ntiedtke.tmp.f90` + `module_cu_ntiedtke.f90`, recompiled with the WRF flags;
   * `diag`: `orig` + per-column records (module `ntkdiag`): ldcum/ktype after cutypen, after cuascn, final; exercise counters;
   * `llo3`: `diag` with `llo3 = .true.` from the start (llo3 block and cuentrn run for the whole row at every level);
   * `noexit`: `diag` without the cutypen `if(is.eq.0) exit` (2) and cudlfsn/cuddrafn `if(is.eq.0) cycle` (2);
   * `reset`: `diag` with `if(needreset)` -> always (resetflag still selects columns);
   * `nojlx`: `diag` with the 4 `jll` gather loops -> `do jl=1,klon; if(.not.loflag(jl)) cycle` and no `jlm>0` guard;
   * `itopm2`: `diag` with `itopm2 = -999999` just before `call cuflxn`;
   * `percol`: all five changes;
   * `gf_snan`, `gf_zero`, `gf_trap0`: gfortran 12.5 builds of `orig` with `-finit-real/-integer/-logical` = snan/-999999/T, 0/0/F,
     and snan + `-ffpe-trap=invalid -O0` (at -O2 gfortran folds init+use and an sNaN read does not trap; checked on a 10-line test).
   Files: `build.sh` (login node, one compiler process), `run.pbs` (jobs 7764061 wet_coast, 7764062 wet_ocean, 7764063 moist_coast,
   7764064 moist_ocean; gf_trap0 rerun 7764246-7764249), `cmp.py` (per step: columns differing in any of RAINCV, PRATEC,
   RTH/RQV/RU/RV/RQC/RQICUTEN, ULP per field), `summary.py`. Results: `harness/out/<case>/cmp_s<step>.txt`, `harness/summary.txt`.
   The dumps and the per-tile `.out` files were deleted after the results were recorded.

## Fidelity (all 24 case-steps, 62001 columns each)

* Harness `prod` row vs the WRF dump output: 0 columns differ. The harness reproduces the model's call exactly.
* `orig` and `diag` vs `prod`: 0 columns differ in both modes (recompiled and instrumented variants are bit-identical to production).
* ldcum/ktype records after cutypen, after cuascn and at the end are identical in row and col mode on every tile.
* For information: gfortran vs nvfortran production differs (moist_ocean step 2: 4704 columns, e.g. RTHCUTEN 272 pts); not a gate.

## Results (`harness/summary.txt`; differing columns of 62001)

| check | all 24 case-steps |
|---|---|
| prod row vs prod col | 0 |
| llo3 / noexit / reset / nojlx / itopm2 vs prod (row and col) | 0 each |
| percol row vs prod col | 0 |
| gf_snan vs gf_zero (row, col) | 0, 0 |
| gf_snan vs gf_trap0 (row, col), no trap | 0, 0 |

Exercise in the row call (`diag` row; columns of 62001 where the coupling acted on a column whose own per-column call would not have
done it; the same counters are 0 in col mode in every case-step):

| case | step | convecting (ldcum final) | llo3x | cutx | rstx | ddx |
|---|---|---|---|---|---|---|
| moist_ocean | 1 / 2 / 3 / 5 / 10 / 15 | 0 / 4796 / 1684 / 2257 / 2784 / 3103 | 0 / 28282 / 18376 / 19372 / 27232 / 27562 | 56526-59671 | 0 / 944 / 0 / 0 / 0 / 0 | 0 / 2989 / 0 / 0 / 13742 / 14219 |
| moist_coast | 1 / 2 / 3 / 5 / 10 / 15 | 25334 / 35076 / 26376 / 29220 / 28720 / 28155 | 24451-30933 | 61267-61921 | 30554-46131 | 49462-58926 |
| wet_ocean | 1 / 2 / 3 / 5 / 10 / 15 | 62001 / 61009 / 61009 / 60771 / 52376 / 50934 | 6962-21692 | 60605-61955 | 33756-58178 | 12458-32724 |
| wet_coast | 1 / 2 / 3 / 5 / 10 / 15 | 62001 / 61009 / 61009 / 60828 / 53056 / 51281 | 536-16663 | 60581-61967 | 49369-61501 | 56394-61936 |

llo3x = cuascn levels where the llo3 block ran while the column's own klab sum was still 0; cutx = cutypen levels iterated while the
column's loflag was false; rstx = cutypen `levels` passes with needreset true and the column's resetflag false; ddx = cudlfsn/cuddrafn
levels processed with the column's llo2 false.

Why they are neutral (consistent with the code): in the llo3 block every column update is inside the `jlx` loops (loflag) except the
"reset below departure level" loop, which only acts on `jk > kdpl`; non-convecting columns have `kdpl >= klev-1 >= jk`, and convecting
columns have llo3 true from the first level anyway; cuentrn output is only read inside the block. The `is` exits/cycles only skip
levels where no column is active, and inactive columns do nothing in those loop bodies. `needreset` only gates a loop that is
masked per column by `resetflag`.
