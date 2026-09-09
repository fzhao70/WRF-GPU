# WSM full-WRF validation capacity bound

This estimate is a submission gate, not a performance result.  Its purpose is
to keep the complete WSM7 matrix from being lost to an undersized PBS request.

## Measured anchor

Retained host pilot job `5565413.casper-pbs` ran standard WSM7 (`mp_physics=24`)
on the same 100 by 100 by 99 ideal-case domain and four V100-bound MPI ranks.
The selected WSM7 module was host code while the rest of WRF retained the
accelerated build, which is the conservative arm for the new candidate-host
matrix.

- warm, 360 steps: sum of `Timing for main` = 94.199900 s; observed run-file
  interval was no more than 107 s;
- cold, 720 steps: sum = 269.612310 s; observed interval was no more than
  283 s;
- both runs had exactly the requested number of timing rows.

Evidence SHA-256:

```
d01d945a5528ce94a89bb63f464431c590bdc03fe67c4d498ed5b7832f765b53  wsm7_warm/rsl.out.0000
5035800b0ab058f295cfab10c63a458cb2ff9858b418e4c963cac2bdbc5b74a4  wsm7_cold/rsl.out.0000
777e0d2de94fc35e11b7303f300ffb99d10cb77961b377b3e038c9ba23bbf78e  host_activation_pilot.pbs
```

The corrected radius fixture also runs standard RRTMG LW/SW once at model
initialization (`ra_lw_physics=4`, `ra_sw_physics=4`, `radt=1000`).  A retained
same-domain strict RRTMG decomposition run bounds the largest observed
one-rank host `Timing for main` row at 30.664030 s.  That evidence used the
more expensive `radt=1` repeating-radiation fixture; its hashes are:

```
901f2f49b1ce941459944e2e6fbdccefdd8045cb4483c5d239a109a1e9ab5238  c5_r0_d1/r1/H/rsl.out.0000
db2d5870426d85176795f95ea921c9c4af733d05db29230dc687baee3f4d28a7  run_strict_decomposition_submitted_5565586.pbs
```

## Fail-closed walltime bound

For capacity only, charge every one-rank execution at four times the measured
four-rank host walltime, every two-rank execution at twice it, and every GPU
execution at the same conservative host-scaled cost.  This deliberately gives
no credit for GPU acceleration.

Per regime the matrix is one four-rank control, plus normal and strict H/G
arms at rank weights `4+2+1+1` (r1, r2, r4, r4 repeat).  That is 33 measured
four-rank equivalents.  The six forced warm-layout executions add six more.
The baseline execution bound is:

```
33 * (107 + 283) + 6 * 107 = 13,512 s = 3.754 h
```

For the one initialization radiation call in each of the 40 executions, charge
twice the retained worst one-rank host row without subtracting the already
included ordinary timestep cost.  This intentionally double-counts that
timestep:

```
13,512 + 40 * 2 * 30.664030 = 15,965.1224 s = 4.435 h
```

The calibration and acceptance requests reserve eight hours, leaving 3.565
hours for two ideal initializations, complete comparisons, launch audits,
hashing, filesystem traffic, and startup variance.  If a future matrix exceeds
this bound, it must be split into independently inventoried strata; coverage
may not be reduced.

WSM5 now adds a same-build strict pristine/candidate-host pair in each regime,
for 44 executions total.  Charging those four runs at the conservative WSM7
durations and charging all 44 initialization radiation calls gives:

```
13,512 + 2 * 107 + 2 * 283 + 44 * 2 * 30.664030
  = 16,990.43464 s = 4.720 h
```

This is the largest scheme-specific bound and still leaves 3.280 hours in the
eight-hour request. WSM6 and WSM7 retain exactly 40 runs.

## Storage bound

The retained two-record WSM7 warm output is 148,415,072 bytes (SHA-256
`6abf13ea0ebaeeba901466f5e1e519c00b43f11748216bc2c9983fdd2392ba37`).
The validation adds four three-dimensional float32 histories (three radii and
radar) and four two-dimensional increment histories.  Bounding each dimension
at 100 and adding 20 percent overhead gives 216,882,086 bytes per output, or
8.08 GiB for all 40 outputs; the WSM5 44-output upper bound is 8.89 GiB.  The twelve pinned RRTMG inputs total 34,945,883
bytes and are copied only into the two templates (69,891,766 bytes per job);
each run uses verified template symlinks.  Logs, metrics, and frozen inputs are
small beside that bound.  The scratch filesystem had 16 TiB free when checked on
2026-08-13, so no capacity-driven cleanup is required.

WSM6 retains the 40-run structure. WSM5 has 44 runs but only a 120-second cold
case and fewer prognostic species; the conservative 4.720-hour bound above
covers it without reducing coverage.

The WSM7 performance phase has eight uninstrumented timed executions and two
separate profile executions, all at four ranks.  Retained phase-0 profiling
evidence warns that `NV_ACC_TIME=1` inflated a WRF step by 6.5 times
(`run_metrics.sh` SHA-256
`b7c85420dd626ee35811eca660b97f7c3e8b20412c70eea9b1a5b45f3adc46c3`).
Charging that full factor gives `8*283 + 2*6.5*283 = 5,943 s = 1.651 h` for
the ten executions.  The 3.5-hour request therefore retains more than 1.8
hours for validation, comparisons, hashing, and startup variance.  WSM6 has
19 executions but its cold fixture is only 120 steps; WSM5 has the same ten
executions and 120 steps.  The WSM7 bound is again conservative.
