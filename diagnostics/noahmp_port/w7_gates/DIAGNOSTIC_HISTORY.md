The original 16 fixtures and completed runs are preserved. The separate diagnostic-history matrix changes only WRF runtime history selection: 66 additional DataName fields are added to history stream 0, and unknown field requests are fatal. Physics configuration, dt, run duration, decompositions, binaries, sounding, masks and parameter tables are unchanged. Null sf=2 retains its original namelist and available fields.

The mapping is derived through the actual preprocessed 294-argument NoahmpWRFmain call, direct NoahmpIO output assignments, and the Registry DataName. G1_WRF_field_map.json records all source paths, lines and hashes. 162 G1 fields are exposed by the WRF wrapper. Seven are not: acc_glaflwxy, albsfcdifxy, albsfcdirxy, albsnowdifxy, albsnowdirxy, radswdirfrac and radswvisfrac. They are explicitly unverified by history comparison.

The expanded history includes PAH/PAHB/PAHG/PAHV and CANHS and contains 308 variables in the Noah-MP cases. It maps PAH to G1 pahxy, PAHB to pahbxy, PAHG to pahgxy and PAHV to pahvxy; it does not confuse a missing G1-name match with a missing WRF variable.

GPU job 5832117.casper-pbs on casper28 completed 16/16. Independent history-observation job 5832121.casper-pbs on crhtc66 found every original input byte and original output variable/record identical, with all 162 requested mapped fields present in the sf=4 cases. Exact row counts and all comparisons are in history_observation/G/. The pre-port observation checks are queued with the corresponding model jobs.

This adds diagnostic coverage to reveal differences, not to change a comparison result. No tolerance was created. The original EXPERIMENT_DEFINITIONS.md and experiment_pins.sha256 remain intact.
