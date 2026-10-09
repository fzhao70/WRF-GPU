# TK_base: host harness for the Tiedtke row coupling (2026-10-07)

## Verdict

* Row-wise (`tiecnv(lq=ite-its+1)`) and per-column (`lq=1`) calls differ, but only through the **line-959 coupling**
  (`cumastr_new: if(icum.eq.0) return`). Every differing column is a column whose own first ascent did not convect, in a
  row where another column did; the row call then runs the second `cuasc_new` for it and **mid-level convection (ktype=3)
  starts there**. A per-column call returns at 959 and gives no convection.
* The **cuflx row-min `itop=min(kctop)` has no effect**: removing it (each column limited to its own `kctop-2`) changed
  0 columns in all 24 case-steps.
* The `is`/`isum` early exits (cubase 1398, cuasc 1693/1885, cudlfs 2005, cuddraf 2119, cuadjtq 2750/2783/2812) have **no effect**.
  Removing all of them changed 0 columns in both modes, in all 24 case-steps.
* For the port: the kernel needs one split, K1 (through the first `cuasc_new`) / row `any(ldcum)` / K2 (rest). The second split
  for `min(kctop)` is not needed. A per-column port without the 959 split would differ on wet inputs from step 2 on, by convection
  on/off in up to 762 columns per step (wet_coast steps 2 and 15; wet_ocean steps 2-15). It would not differ at step 1, on the moist inputs, or on the dry gates (base dry RTHCUTEN = 0 in every frame; harness not run on dry).

## Method

1. Instrumented WRF: `tree/` = copy of `base/tree`. In it, only `phys/module_cu_tiedtke.F` changes: `cu_tiedtke` writes all of its
   inputs at entry and its outputs at exit, per tile, on the steps in env `TK_DUMP_STEPS` (`tkin_s<step>_i<its>_j<jts>.bin`, `tkout_*`).
   Built with `infra/build.pbs` as job 7755538 into `bin_dump/wrf.exe` (sha 3b5ea787).
2. Dump run: job 7755683 (`gate_tk.pbs`, `arms/dump.txt`, steps 1 2 3 5 10 15) on wet coast, wet ocean, moist coast and moist ocean.
   Its wrfout is byte identical to the base gates 7755437 for all four cases (`analysis/cmp_dump_vs_base.txt`), so the dumps are the
   base model's own state. Dumps: `gates/7755683/tk_<case>_dump/tk{in,out}_s*.bin` (4 tiles x 6 steps per case).
3. Harness (`harness/`): `src/tkh.f90` replays one dumped tile through `cu_tiedtke`, either in `row` mode (one call over the tile =
   the model) or in `col` mode (one call per column, `its=ite=i, jts=jte=j`). It is linked against one of these:
   * `prod`: the production object `base/tree/.../phys/module_cu_tiedtke.o`, linked as is;
   * `orig`: the production preprocessed `module_cu_tiedtke.f90`, recompiled with the WRF flags;
   * `diag`: `orig` plus per-column records (module `tkdiag`): ldcum after 3(c) and after the first ascent, icum, 959 return,
     itop/kctop at cuflx, final ldcum/ktype;
   * `d959`: `diag`, but columns with ldcum=F after the first ascent get back their outputs as they were at line 959. This is the
     per-column semantics inside a row call;
   * `dflx`: `diag`, but the cuflx/cudtdq/cududv `jk=ktopm2,klev` loops skip `jk < kctop(jl)-2` for each column (no row min);
   * `d959flx`: both changes;
   * `noexit`: `orig` with every `is`/`isum` early exit removed.

   Files: `mkvariants.py` (generates the variants and checks that `orig` is identical to the production source), `build.sh`
   (login node, one process), `run.pbs` (jobs 7755698 wet_coast, 7755699 wet_ocean, 7755700 moist_coast, 7755701 moist_ocean),
   `cmp.py` (per step: columns that differ in any of RAINCV, PRATEC, RTH/RQV/RU/RV/RQC/RQICUTEN, plus ULP), `summary.py`.
   Results: `harness/out/<case>/cmp_s<step>.txt`, `harness/summary.txt`.

## Fidelity (all 24 case-steps, 62001 columns each)

* Harness `prod` row vs the WRF dump output: 0 columns differ. The harness reproduces the model's call exactly.
* `orig` and `diag` vs `prod`: 0 columns differ in both modes. The recompiled and instrumented variants are bit-identical to production.
* First-ascent records (ldcum after 3(c) and after the first `cuasc_new`) are the same in row and col mode on every tile. The
  first ascent has no row coupling.

## Results (`harness/summary.txt`)

r/c = columns that differ between the prod row and prod col calls. c959 fired = columns where the row call continued past 959,
the column's own first ascent did not convect, and the column convects at the end of the row call. The last three columns
(d959, dflx, both) are each variant's row call vs the per-column call.

| case | step | own 1st ascent convecting | c959 fired | r/c | d959 | dflx | both |
|---|---|---|---|---|---|---|---|
| wet_coast | 1 | 12486 | 0 | 0 | 0 | 0 | 0 |
| wet_coast | 2 | 60930 | 79 | **79** | 0 | 79 | 0 |
| wet_coast | 3 | 60170 | 0 | 0 | 0 | 0 | 0 |
| wet_coast | 5 | 55701 | 0 | 0 | 0 | 0 | 0 |
| wet_coast | 10 | 52886 | 0 | 0 | 0 | 0 | 0 |
| wet_coast | 15 | 50849 | 10 | **10** | 0 | 10 | 0 |
| wet_ocean | 1 | 584 | 0 | 0 | 0 | 0 | 0 |
| wet_ocean | 2 | 60534 | 243 | **210** | 0 | 210 | 0 |
| wet_ocean | 3 | 56490 | 796 | **762** | 0 | 762 | 0 |
| wet_ocean | 5 | 53165 | 126 | **61** | 0 | 61 | 0 |
| wet_ocean | 10 | 50561 | 79 | **77** | 0 | 77 | 0 |
| wet_ocean | 15 | 49571 | 120 | **115** | 0 | 115 | 0 |
| moist_coast | 1, 2, 3, 5, 10, 15 | 0, 7148, 7465, 6382, 7005, 8610 | 0 | 0 | 0 | 0 | 0 |
| moist_ocean | 1, 2, 3, 5, 10, 15 | 0, 11151, 10797, 10290, 7675, 6338 | 0 | 0 | 0 | 0 | 0 |

* Attribution: in every case-step, all r/c columns are c959-fired columns, and their final ktype is 3 (mid-level). 0 differing
  columns are unattributed. Some c959-fired columns do not differ in output (e.g. wet_ocean step 3: 796 fired, 762 differ).
* Size of the differences: in the differing columns, one call convects and the other does not, so the per-field ULP is
  0.5e9 to 1.7e9 (a non-zero value against 0). Examples: wet_coast step 2, 79 columns: RAINCV 62 pts, max 1029550900 ULP;
  RQVCUTEN 1296 pts, max 1668553114 ULP. wet_ocean step 3, 762 columns: RAINCV 105 pts, RQCCUTEN 1969 pts.
* Exercise of the couplings: line 959 continued for columns without own convection in up to 54355 columns per step
  (moist_coast step 2). The 959 return itself was taken by whole rows (wet_coast step 1: 31125 columns; step 2: 498).
  The cuflx row min extended the loop range of up to 58636 convecting columns per step (wet_coast step 2), without changing any output.
* Step 1 (q1b = q1bl = 0, mid-level only): 0 differences in all 4 cases. 959 is exercised (wet_coast 18390 columns), but the
  second ascent of a non-convecting column repeats the first and fails again. Differences appear only from step 2 on, on the wet inputs.
