# Isolated RRTMG A100 change experiment

The build companion must provide `bin/A0` through `bin/A4`, each containing `wrf.exe`,
`real.exe`, `SHA256SUMS`, and `manifest.json`. A0 is the existing phase16 stage2c
binary (`7f98b793` prefix); A1 adds SW `COLMAX=8192`; A2 adds column lane mapping;
A3 adds the L39 transpose across the accepted SW path; A4 adds the L-W routine sequence.
All five retain the stage2c dycore. The harness never builds or modifies those binaries.

`profile.pbs` records hashes, GPU UUIDs, module versions, node metadata, exit stamps and
per-run directories under this directory. Timing mode performs forward, reverse, and rotated
60-step history-off repetitions of all five arms. Correctness mode performs one 60-step,
40-minute radiation-on run per arm plus A0/A4 repeats; `namelist.g4_rad` writes at start and
40-minute end.
Inputs are read-only symlinks; runtime namelists, executables, logs, and output files are fresh
per-run files. Nsight mode adds clean A0/A4 controls before and after the profiler sequence.

Nsight mode profiles all five arms for 40 steps, exports rank databases, and invokes
`inventory_sqlite.py` to identify solver launches. NCU consumes those inventories and collects
one warmed SW launch for every arm plus LW launches for A3/A4 with focused A100 sections.
Profiler runs are diagnostic and are excluded from benchmark aggregates.
