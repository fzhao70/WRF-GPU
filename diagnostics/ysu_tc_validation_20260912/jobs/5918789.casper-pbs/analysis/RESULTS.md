Part A: **PASS**. 0 of 205 numeric variables are outside the measured final control envelope.

120 steps, dt=60 s, final time 2007-09-01 14:00:00. Both arms and the control ran in one allocation. Differences are spatial maxima of absolute differences, in the variable units. No bit-identity gate or tolerance multiplier.

| YSU output | Units | Control envelope | G-ysu minus G-host | Ratio | Inside |
|---|---|---:|---:|---:|---|
| RUBLTEN | m s-2 | 1.59125193e-08 | 0 | 0 | True |
| RVBLTEN | m s-2 | 1.59125193e-08 | 0 | 0 | True |
| RTHBLTEN | K s-1 | 2.54313818e-07 | 0 | 0 | True |
| RQVBLTEN | kg kg-1 s-1 | 1.55324642e-11 | 0 | 0 | True |
| PBLH | m | 0.00280761719 | 0 | 0 | True |
| EXCH_H | m2 s-1 | 1.67638063e-08 | 0 | 0 | True |
| KPBL |  | 0 | 0 | 0 | True |

Every numeric field is in `all_fields.tsv`; maximum locations and values are in `verdict.json`; all seven output horizons are in `horizons.json`. The unchanged requested comparator logs are `control.compare_nc.txt` and `device.compare_nc.txt`; their fixed-tolerance PASS/FAIL is not this verdict.

Correctness passed; timing work is now authorized by the task.
