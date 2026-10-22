# Rain case (fuel-moisture model) test

Case: `case_rain/` (test/em_fire namelist.input_rain, 60 min, fire_print_msg 0, namelist.fire_fmc, input_sounding_rain;
wrfinput_d01 from the pristine CPU ideal.exe via `infra/run_ideal_rain.pbs`).
Script: `infra/test_rain.pbs` — base = phase 44 COMBINED2 (fire on host) vs port = BIN (default tracks/OPT), 1 GPU, port twice.
From a Casper login node submit to Derecho explicitly:
  qsub -q main@desched1 infra/test_rain.pbs                                  # OPT
  qsub -q main@desched1 -v BIN=$PWD/tracks/OPT2/bin/wrf.exe infra/test_rain.pbs   # OPT2 (after round 3 build)
Results: runs/<jobid>/job.log (RESULT lines, repeat + device-vs-host verdicts, per-frame FMC_G/area/GRNHFX table).
(`infra/cmp_rain.py` from an earlier draft is unused.)

## Result, OPT binary (job 7895014, 2026-10-21; ideal 7894973, wrfinput sha 19dea93c)
1 GPU, 60 min, 300 steps. Base = COMBINED2 (fire + fuel moisture on host): 0.22881 s/step; OPT (device): 0.08491 / 0.08530.
OPT repeat: byte identical (61 frames). OPT vs host: not byte identical (GPU-vs-GPU gating):
| min | FMC_G mean host / dev | max abs dFMC_G | max abs dFMC_GC | burned area m2 host = dev | sum GRNHFX host = dev |
|---|---|---|---|---|---|
| 1 | 0.141464 / 0.141464 | 2.98e-8 (~2 ULP) | 1.49e-8 | 289.4 | 23.13 |
| 10 | 0.141464 / 0.141464 | 2.98e-8 | 1.49e-8 | 9.086e4 | 1247 |
| 30 | 0.142431 / 0.142431 | 3.28e-6 | 3.47e-6 | 9.839e5 | 2112 |
| 60 | 0.171996 / 0.171996 | 3.70e-5 (rel 2e-4) | 3.84e-5 | 2.561e6 | 1539 |
First-order moisture differences ~1-2 ULP (device exp/log/tanh); growth after 20 min follows the coupled atmosphere
(rain, T2/Q2 forcing) divergence; burned area and heat flux agree to 4 significant digits at every frame shown.
(The script's per-frame table read only frame 0 of the single 61-frame file; numbers above from a direct read.)
