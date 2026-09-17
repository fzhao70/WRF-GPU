# P0.5 discrimination campaign

This directory contains diagnostic builds and retained PBS evidence for section
1A of `../IMPLEMENTATION_PLAN.md`. No arena or production source changes are
part of this campaign. The fixed-size build supports **this case only**.

The measured gate verdict is **PROCEED TO P1a**. All 23 accepted timing trials
passed final evidence checks; [../P05_RESULTS.md](../P05_RESULTS.md) contains
the tables and limitations. Job `5947562.casper-pbs` completed the required
third E3 repetition with `JOB END status=0`. No arena was built. The separate
workspace-boundary violation below remains part of the execution record.

Builds, model runs, and retained campaign outputs are below
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/ysu_heap_probe_20260915`.
An external temporary-path mistake is documented below; this campaign cannot
be described as fully compliant with the workspace boundary.
Existing investigation files are retained. Scripts do not invoke WRF make/clean
rules or remove/rename prior artifacts. New run/build directories must be used
for any retry.

## Baseline reconstruction

The frozen executable is `../frozen/wrf.exe`, SHA-256
`954c2877092b30c2893481f7af08ea8043519fb0a47cddfda257c8c4bf1707ea`.
The original case build had since acquired seven BC/SST/dynamics source changes.
Those seven sources were recovered from the recorded commit and verified against
the original source manifest. Changed dependent objects were recompiled with
their original individual flags, including original `-O0` exceptions. The
original executable remains the timing baseline.

`provenance/archive_input_audit.json` accounts for every copied archive member.
`provenance/reconstructed_device_code_comparison.json` confirms that all 665
device instruction sections in the reconstructed linked executable exactly
match the frozen executable. A separate full-model control also checks the
reconstruction against the frozen executable.

`provenance/variant_archive_differences.json` verifies that E1 changes only the
YSU wrapper object, E2 only the column object, and E3 only the two YSU objects.
Compiler commands, intermediates, original logs, source patches, archives,
executables, and hashes are retained.

## Variants and measurements

- E1: `quarter` and `half` restrict only the GPU horizontal `j` loop upper
  bound. Complete rows are used: rank 0 has 3,875 and 7,750 columns, versus
  15,625 in the frozen full tile. These are **timing-only invalid forecasts**;
  their output is never compared numerically.
- E2: `fixed` replaces bounds in 60 column-local arrays and scalar-solver `aul`
  with `1:59` or `1:60`. Dummy interfaces, physics statements, and loop bounds
  remain unchanged. Three column arrays were already unused. This build is a
  diagnostic, not a product for any other vertical configuration.
- E3: `reg192` and `reg128` recompile the original YSU sources with the requested
  register cap, separately from E2 and from the unprofiled step comparisons.

Each WRF trial uses four compute ranks, one quilt rank, four V100s, a 1 GiB
device heap, 40-second timesteps and 24 steps. Steps 1–8 are discarded. E1
baselines bracket each repetition; E2/E3 candidates run in reversed order
between their matched baseline traces. E2 has two unprofiled trials per arm.
Kernel traces cover rank 0 only. Reported centers are medians of trial means,
and spreads are ranges of trial means. Raw step and launch distributions remain
in the per-run JSON and SQLite files.

`rank*.device.json` resolves actual UUIDs through the CUDA driver under each
rank's visibility mask. `gpu_before.csv` and `gpu_after.csv` retain UUIDs,
clocks, temperatures, and memory state. Trial JSON includes executable hashes,
node, job ID, commands, profiling status, and timing scope.

## Linked allocation proof and measurement limits

`scripts/audit.py` extracts the cubin from each final linked executable, resolves
SASS call sites using ELF relocation symbols, and traverses the graph from the
actual YSU kernel. Every fixed-build call resolves to retained SASS, with no
indirect branches or allocation/packing helpers. The baseline's malloc/free
targets are external CUDA runtime symbols; their call sites are explicit in
the linked cubin. Separately emitted but unreachable routines are not counted.

The fixed probe has zero reachable allocation/free sites; baseline has 62 of
each. The fixed probe changes registers, stack, and static local-memory
instructions. Its timing measures their combined effect with allocation
removal, not pure allocator seconds. Linked final binaries have SASS; compiler
PTX/intermediates are supplementary evidence.

The new one-kernel Nsight Compute permission check returned
`ERR_NVGPUCTRPERM`. Dynamic local-memory traffic and achieved resident blocks/
warps therefore remain unmeasured. Nsight Systems reports launched blocks and
warps, which must not be relabeled achieved occupancy. Static `LDL`/`STL` site
counts are retained but are not executed memory transactions. The slowest
rank's individual YSU duration is also unmeasured.

The first build job, `5947156.casper-pbs`, stopped in recipe parsing before
compilation. Its log is retained. Corrected build job `5947157.casper-pbs`
completed with an explicit `JOB END status=0` marker. Timing job
`5947160.casper-pbs` completed all 19 trials with its own successful end marker.
Raw qstat polls are retained. Completion requires an end marker or three
consecutive empty PBS results.

## Workspace-boundary incident and corrected retry

Loading the environment reset the parent `TMPDIR` after the PBS script's
initial private export. Supplemental job `5947414.casper-pbs` wrote
`/glade/derecho/scratch/fzhao/assignment_check.json` outside the allowed folder.
This violated the workspace restriction. The file remains untouched because
the user forbids deletion or movement; a copy is retained in `provenance`.
The job was stopped after six partial model steps, which are excluded from
every timing comparison. Three consecutive empty PBS polls confirmed its end.

Model execution and Nsight collection had explicit private per-trial paths.
Earlier parent-side compiler/profiler utilities may have used the reset global
temporary directory; their exact transient writes were not audited.
`provenance/tmpdir_boundary_incident.json` records the known scope and limits.

The corrected `e3_third_v2.pbs` restores and validates private temporary/cache
paths after loading modules. Its retry is job `5947562.casper-pbs` on the same
physical casper08 GPUs. The current driver passes the private environment to
trace export and output comparisons too. Original PBS scripts are retained
as executed and must not be reused without this environment-order correction.
The original driver and comparison versions are archived in `provenance`;
their hashes match the pre-campaign records.
