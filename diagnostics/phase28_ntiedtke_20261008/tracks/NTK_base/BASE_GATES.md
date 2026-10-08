# NTK_base: base gates (base/bin 1b7ea5e9, New Tiedtke on the host), 2026-10-08

STATUS: DONE (all 17 arms rc=0, 15 steps, bin=1b7ea5e9e415ab48; all 6 same-binary repeats byte identical).

## How they were run (the port must use the same script and IOFIELDS)

```
P=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase28_ntiedtke_20261008; T=$P/tracks/NTK_base
IOF=RAINCV/PRATEC/RTHCUTEN/RQVCUTEN/RQCCUTEN/RQICUTEN/RUCUTEN/RVCUTEN      # $T/arms/iofields.txt
qsub -A WYOM0247 -l job_priority=premium -v ARMS_FILE=<abs arms>,OUTDIR=<your track>,RUNSEC=600,HIST=40,IOFIELDS=$IOF -o <log> $P/infra/gate_cu.pbs
```
Arms files: `$T/arms/{dry_ocean,dry_coast,moist,wet}.txt` (swap the bin dir `$P/base/bin` for the port's).
Output files per arm: `wrfout_d01_2020-07-15_00:00:00` (10 frames) + `wrfout_d01_2020-07-15_00:06:40` (6 frames).

## Outputs: `$T/gates/<job>/<label>/`

| job | label | case / cu_physics |
|---|---|---|
| 7763481 | ntk_ocean_base, ntk_ocean_base_rep | dry ocean, 16 |
| 7763481 | tk_ocean_base | dry ocean, 6 |
| 7763481 | kf_ocean_base | dry ocean, 1 |
| 7763481 | ocean_base | dry ocean, 0 |
| 7763482 | ntk_coast_base, ntk_coast_base_rep | dry coast, 16 |
| 7763482 | coast_base | dry coast, 0 |
| 7763483 | ntk_moist_ocean_base, ntk_moist_ocean_base_rep | moist ocean (phase 24 input), 16 |
| 7763483 | ntk_moist_coast_base, ntk_moist_coast_base_rep | moist coast (phase 24 input), 16 |
| 7763484 | ntk_wet_ocean_base, ntk_wet_ocean_base_rep | wet ocean (phase 26 input), 16 |
| 7763484 | ntk_wet_coast_base, ntk_wet_coast_base_rep | wet coast (phase 26 input), 16 |
| 7763484 | tk_wet_coast_base | wet coast, 6 |

## New Tiedtke firing per frame (`analysis/exercise_base.txt`, tool `tools/exercise.py`; columns of 62001; frame k = after step k)

| case | RAINCV>0 columns, f1 / f2 / f3-15 | max RAINCV (mm) | RTHCUTEN!=0 columns, f1 / f2 / f3-15 |
|---|---|---|---|
| dry ocean | 0 every frame | 0 | 0 every frame |
| dry coast | 0 every frame | 0 | 0 every frame |
| moist ocean | 0 / 308 / 0-114 | 0.0073 (f2) | 0 / 4507 / 1572-2818 |
| moist coast | 25291 / 32572 / 20578-24881 | 0.1059 (f6) | 25334 / 35010 / 25186-29124 |
| wet ocean | 28620 / 56812 / 48329-52712 | 0.5506 (f2) | 32522 / 57277 / 47888-61009 |
| wet coast | 46857 / 60962 / 50407-59105 | 0.7245 (f2) | 47437 / 61009 / 50510-61000 |

* Dry: RQVCUTEN != 0 in all 62001 columns every frame (q/(1+q) round trip in cu_ntiedtke_run), no other tendency, no rain.
  So the dry gates exercise every column (round trip) but not the convective code paths.
* Unlike old Tiedtke (cu=6), New Tiedtke fires at step 1 on moist coast and both wet cases.

## Repeat identity (`analysis/cmp_base.txt`, tool `infra/cmp_wrfout.py`)

All six cu=16 cases: base vs `_rep` both files `bytes_identical=True`, 287 variables bit-identical, GATE PASS
(dry ocean, dry coast, moist ocean, moist coast, wet ocean, wet coast). Same job and node per pair.
