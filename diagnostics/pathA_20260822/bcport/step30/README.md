# 30-timestep periodic-boundary bitwise harness

This directory runs the 200×200×100, periodic-x/periodic-y, 1×1 MPI layout for exactly 30 one-second timesteps. Each arm gets a new output directory, stages the same initial state, lookup tables, namelist, and custom output-field list, and verifies hashes before and after WRF. The only parameterized staged input is `WRF_EXE`.

`compare_wrfout_bitwise.py` disables NetCDF auto-masking and auto-scaling and compares the stored bytes of every element, including `Times`, signed zeros, and NaN payloads. Structural or data differences fail. Global-attribute differences are printed and included in JSON but are informational because build paths can legitimately differ.

The two output directories below must not already exist. Submit the baseline arm and the ported arm from this directory with these exact commands:

```bash
qsub -v WRF_EXE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/baseline/wrf.exe.scored,OUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/step30/baseline,LABEL=baseline run_step30.pbs
qsub -v WRF_EXE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/build_gpu/main/wrf.exe,OUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/step30/ported,LABEL=ported run_step30.pbs
```

Wait for both jobs to finish and require `STEP30_COMPLETE` in both output directories. Then compare the end-of-run files with this exact command:

```bash
./compare_wrfout_bitwise.py /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/step30/baseline/wrfout_d01_0001-01-01_12:00:30 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/step30/ported/wrfout_d01_0001-01-01_12:00:30 --report /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/step30/wrfout_compare.json
```

Success requires exit status 0 and a final line of `WRFOUT_COMPARE: IDENTICAL`. Any other sentinel is a failed campaign comparison. The self-test intentionally retains its uniquely named `selftest_compare_*` directory because this campaign forbids deleting temporary artifacts.
