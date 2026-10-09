# TK_base: base gates (b51ea44d, Tiedtke on the host), 2026-10-07

## How they were run (the port must use the same script and IOFIELDS)

R*CUTEN and RAINCV are not in the default history (Registry io = `r`), so the gates use
`tracks/TK_base/gate_tk.pbs` = `infra/gate.pbs` + the phase 24 `IOFIELDS` option (runtime iofields, `+:h:0:` list;
diff: 3 lines + job name). Same namelist edits as infra/gate.pbs otherwise (5 km, 4 A100, dt 40 s, history every step).

```
T=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase27_tiedtke_20261007/tracks/TK_base
IOF=RAINCV/PRATEC/RTHCUTEN/RQVCUTEN/RQCCUTEN/RQICUTEN/RUCUTEN/RVCUTEN      # also in $T/arms/iofields.txt
qsub -v ARMS_FILE=<abs arms>,OUTDIR=<your track>,RUNSEC=600,HIST=40,IOFIELDS=$IOF -o <log> $T/gate_tk.pbs
```
Arms files: `$T/arms/{dry_ocean,dry_coast,moistwet}.txt` (swap the bin dir for the port).
Output files per arm: `wrfout_d01_2020-07-15_00:00:00` (10 frames) + `wrfout_d01_2020-07-15_00:06:40` (6 frames), 287 variables.

## Outputs (all rc=0, 15 steps, bin=b51ea44d4e069201)

| label | job | output dir |
|---|---|---|
| tk_ocean_base | 7755435 | `$T/gates/7755435/tk_ocean_base` |
| tk_ocean_base_rep | 7755435 | `$T/gates/7755435/tk_ocean_base_rep` |
| nocu_ocean_base (cu_physics=0) | 7755435 | `$T/gates/7755435/nocu_ocean_base` |
| tk_coast_base | 7755436 | `$T/gates/7755436/tk_coast_base` |
| tk_coast_base_rep | 7755436 | `$T/gates/7755436/tk_coast_base_rep` |
| tk_moist_ocean_base | 7755437 | `$T/gates/7755437/tk_moist_ocean_base` |
| tk_moist_coast_base | 7755437 | `$T/gates/7755437/tk_moist_coast_base` |
| tk_wet_ocean_base | 7755437 | `$T/gates/7755437/tk_wet_ocean_base` |
| tk_wet_coast_base | 7755437 | `$T/gates/7755437/tk_wet_coast_base` |

## Results (`analysis/cmp_base.txt`, `analysis/exercise_base.txt`; tool `tools/exercise.py`)

* Base repeat identity: tk_ocean_base vs _rep and tk_coast_base vs _rep: both files bytes_identical=True, GATE PASS.
* Tiedtke vs cu_physics=0 (dry ocean): GATE FAIL, Tiedtke changes the dry output (e.g. QVAPOR 29.8 M points differ in file 1).
  Cause: every column gets RQVCUTEN != 0 (62001/62001 columns every frame) although RAINCV = 0 and RTHCUTEN/RUCUTEN/RVCUTEN = 0:
  the q -> q/(1+q) -> q/(1-q) round trip in `tiecnv` is not exact. So the dry gates do test the port (all columns, every step).
* Exercise per frame (columns of 62001; R*CUTEN as non-zero points/columns):

| case | RAINCV>0 columns (frames 1..15) | max RAINCV (mm) | RTHCUTEN non-zero columns | RQICUTEN non-zero columns |
|---|---|---|---|---|
| dry ocean | 0 every frame | 0 | 0 | 0 |
| dry coast | 0 every frame | 0 | 0 | 0 |
| moist ocean | 0 every frame | 0 | 0 (f1), 6187-11018 (f2-15) | 0 |
| moist coast | 0 (f1), 61-906 (f2-15) | 0.2478 (f3) | 0 (f1), 4349-6062 | 0-2 |
| wet ocean | 0 (f1), 2807-21003 | 0.3571 (f2) | 0 (f1), 5718-53713 | 0 (f1), 11-21003 |
| wet coast | 2416 (f1), 26051-42889 | 1.714 (f2) | 4342 (f1), 10993-56670 | 4563 (f1), 7500-39452 |

  Frame 1 = after step 1 (q1b = q1bl = 0, only mid-level convection): fires only on wet coast (2416 columns) and
  wet ocean (RQCCUTEN 584 columns, no rain). Moist ocean has convective tendencies (RTHCUTEN) but never rain.
* The moist and wet arms have no same-binary base repeat. Cross-check: the instrumented dump build (bin_dump 3b5ea787, job 7755683,
  only file I/O added in cu_tiedtke) gives wrfout byte identical to 7755437 on all 4 moist/wet cases (`analysis/cmp_dump_vs_base.txt`).
  Its outputs: `$T/gates/7755683/tk_<case>_dump`.
