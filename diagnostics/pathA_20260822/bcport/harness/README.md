# Periodic boundary-condition fixture

This harness runs a five-second, doubly periodic WRF ideal case with one MPI rank on one V100 GPU. It gives the reference and ported builds identical staged inputs and preserves each run's `bcdump.bin`, RSL logs, executable provenance, and staged-input manifest for a byte-for-byte comparison.

Submit both commands below from any directory. Each `OUT` path must not already exist; choose new output names for a later invocation.

```bash
qsub -v TREE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/build_gpu_ref,OUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/harness/result_ref,BCDUMP_MAX=120 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/harness/run_bcfixture.pbs
qsub -v TREE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/build_gpu,OUT=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/harness/result_ported,BCDUMP_MAX=120 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/pathA_20260822/bcport/harness/run_bcfixture.pbs
```

After both jobs print `BCFIXTURE: PASS`, compare `result_ref/run/bcdump.bin` and `result_ported/run/bcdump.bin` with `cmp` or `sha256sum`.

Run `bash validate_harness.sh` to check the harness, including four executions of the job's stale-product guard against temporary fake build trees. For validation only, `BCFIXTURE_GUARD_TEST=1` makes `run_bcfixture.pbs` print `BCFIXTURE_GUARD_TEST: PASS (exit 42)` and exit with status 42 immediately after the real stale-product guard, before output staging or any module/GPU commands. Because the hook is evaluated after the guard, it cannot bypass that guard.
