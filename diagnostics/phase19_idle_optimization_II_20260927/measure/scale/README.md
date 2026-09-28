# GPU-count scaling

`scale_job.pbs` measures one resolution and the verified production binary on one
Derecho A100 node. GPU counts run in palindrome order: `4 2 1 1 2 4` by default.
Each count has two passes for timing repeat spans and byte-identical wrfout controls.

From this directory, stage and check both resolutions without loading the case
environment or running GPU tools/MPI:

```bash
bash -n scale_job.pbs
DRYRUN=1 PBS_JOBID=dry_5km RES=5km bash scale_job.pbs
DRYRUN=1 PBS_JOBID=dry_25km RES=2.5km bash scale_job.pbs
```

After these dry runs, `python3 verification/check_scale.py` verifies their staged
files and executes the PBS file's exact analysis block on fresh synthetic fixtures.
It also checks the missing-g1 reference, failed controls, unequal step counts, and
absent radiation steps. Verification artifacts are retained on every invocation.

For a real run, submit `qsub -v RES=5km scale_job.pbs` (or `RES=2.5km`). Optional
environment inputs are `MINUTES=40`, `GPU_COUNTS="4 2 1"` (distinct counts from 1, 2, 4),
`DRYRUN=0`, `BIN_DIR`, and `EXPECT_SHA`. To pass a custom list through PBS, export
it first, e.g. `export GPU_COUNTS="4 2"`, then `qsub -v RES=5km,GPU_COUNTS scale_job.pbs`.
`BIN_DIR` defaults to `real_case_5km_derecho_4a100/bin` under the WRF root; the
default SHA-256 is `d548df2119fdc1a14dea6823fe591a8bb3c11428efe4402814e796c7c74d412d`.
The build marker and manifest must verify too. Create `logs/` before submission
if it does not exist. Always use a fresh job ID; existing job paths are preserved.

Outputs stay here:

- `runs/$PBS_JOBID/pNN_gN/`: resolved input links, private namelists and binary,
  launch output, `steps.txt`, `gpumem.txt`, and `gpumem_max.txt` after analysis.
  `namelist.output` is copied privately as in the reference harness.
- `logs/scale.$PBS_JOBID/`: `job.log`, `passes.txt`, GPU inventory, temporary/cache
  directory, and `summary.txt`. PBS stdout/stderr uses `logs/scale.pbs.log`.
- `results/scale_${RES}_${PBS_JOBID}.md`: the same analysis report as `summary.txt`.
- `verification/`: synthetic analysis fixtures and verification records.

Analysis uses Python's standard library and `cmp`. It discards three warm-up
steps, labels retained times above twice their pass median as radiation, and
reports ordinary/radiation/whole means, repeat spans, and separate noise floors.
All passes must have the same recorded step count. Speedup uses g1, or the
smallest included count when g1 is absent; efficiency is always `S(n)/n`.
Reports include `S(4)/S(2)` and sampled peak memory for every GPU index, including
idle GPUs. Missing radiation metrics are `n/a`. Same-arm wrfout mismatches or
missing outputs fail the job; cross-arm comparisons are informational because
the decomposition changes. Dry runs stage everything and print each MPI command,
then skip sampling, execution, and analysis.
