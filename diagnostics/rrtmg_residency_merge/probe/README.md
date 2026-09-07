# Throwaway predicate probe

This probe adds the two requested logging blocks to an isolated copy of arm G.
The blocks report `residency_supported` and `NoahmpGpuCapable(NoahmpIO)` when
`itimestep <= 2` and `NoahmpIO%ITIMESTEP <= 2`, respectively. `ITIMESTEP` is the
integer component declared in `phys/noahmp/drivers/wrf/NoahmpIOVarType.F90`.
The messages observe the predicates; a capable predicate alone does not prove
that a later GPU execution completed.

The probe must never be used as either gated arm. [R1_VERIFICATION.md, section
3](../R1_VERIFICATION.md#3-what-this-does-not-prove--read-before-quoting-r1-as-done)
gives the reason:

> Arm G's three sources hash to the readiness assessment's ABC23 identities. That
> equality is the entire license for **R4 carrying G1 by hash instead of re-running it**.
> A print added to `module_radiation_driver.F` changes that hash and G1 stops carrying.

It also identifies the submodule hazard:

> The Noah-MP half of the print lands in `phys/noahmp/...`, which is a **real git
> submodule** — nothing under it is tracked, and the port is carried in
> `patches/noahmp_gpu_port/`. A probe edit made in the live submodule tree can be
> re-staged into a later build by `prepare_noahmp_gpu_sources.sh` and leak into a gated
> arm without appearing in `git status`.

That document originally says “arm H plus” the prints. This task explicitly uses
arm G: H has no residency guard to instrument. `make_probe_tree.py` requires the
three `arms.G.abc23_sources` hashes from `r0/target_pin.json`; it never updates the
pin or writes to the original WRF sources.

## Submit in this order

1. From the packet directory, submit the build job:

   ```bash
   cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/rrtmg_residency_merge
   qsub probe/build_probe.pbs
   ```

   Wait for a successful build. Its PBS output prints `PROBE_BUILD_EVIDENCE`,
   followed at the end by four separate lines: `PROBE_WRF_EXE`,
   `PROBE_IDEAL_EXE`, `PROBE_WRF_SHA256`, and `PROBE_IDEAL_SHA256`.
   Retain that output. The tree and logs remain in the printed scratch directory.

2. Set the two paths to the exact values printed by that completed build, then
   submit the run job with those exported variables:

   ```bash
   export PROBE_WRF_EXE=/absolute/path/from/PROBE_WRF_EXE
   export PROBE_IDEAL_EXE=/absolute/path/from/PROBE_IDEAL_EXE
   sha256sum "$PROBE_WRF_EXE" "$PROBE_IDEAL_EXE"
   # Check these against the two hashes printed by the build job.
   qsub -v PROBE_WRF_EXE,PROBE_IDEAL_EXE probe/run_probe.pbs
   ```

   The run job aborts if either variable is unset or invalid. Its PBS output
   prints the absolute `PROBE_SUMMARY` path under `probe/results.<job>.*`.
   Each case has its own retained scratch directory under
   `/glade/derecho/scratch/fzhao/tmp`, with separate `ideal/` and `wrf/` logs.

Neither PBS job has been submitted as part of writing these scripts.

## What the jobs do

The build uses the modules, exports, compiler recorder, stack limit and
`./compile -j 1 em_les` invocation from `w7_gates/build_baseline.pbs`.
`make_probe_tree.py` uses `rsync -a` of the working tree, excluding `.git`
at every depth and `*.o`, `*.mod`, `*.a`, `*.exe`. It requires exactly 160
`Gpu*.F90` paths in the copied Noah-MP submodule, checks all three radiation
hashes, and inserts only the two logging blocks. It preserves CRLF in the
Noah-MP driver and checks both insertion sites are in the intended subroutine.
It refuses an existing destination or manifest. No pre-port backup is restored.

`probe_tree_manifest.json` is next to the copied tree. It records the count,
arm-G pin, three pre/post radiation hashes, both edit-target hashes and every
inserted line number (one based, inclusive). The build job then prepares only
the copy's build configuration and generated `Registry/Registry`, following
the baseline build's compiler-recorder and Registry setup. It checks that the
instrumented source hashes survived compilation before advertising binaries.
These build checks are probe diagnostics, not acceptance gates for H or G.

The run harness reads `nproc_x` and `nproc_y` from each fixture's namelist and
uses their product for both MPI launches. It stages all regular support files
from the original `WRFROOT/run`, following symlinks, and supplies the fixture's
own namelist and sounding. It excludes executables, control-input backups and
model outputs from support staging. Both launches use `gpu_bind_pbs.sh`.
An ideal failure or missing `wrfinput_d*` prevents the WRF launch for that case.

## Read the observations

Each case prints exactly one result line in this form:

```text
PROBE_RESULT case=combo_2x2 residency=SUPPORTED noahmp=CAPABLE wrf=COMPLETE
PROBE_RESULT case=null_rad_2x2 residency=UNSUPPORTED noahmp=CAPABLE wrf=COMPLETE
```

These are the intended observations, not results already obtained. `UNSUPPORTED`
and `NOT_CAPABLE` mean that the predicate was reached and evaluated false.
`ABSENT` means that no message for that predicate appeared in any WRF `rsl.out.*`
or `rsl.error.*`; there is no runtime observation of that path. In particular,
the null-radiation case is not allowed to turn a missing message into
`UNSUPPORTED`. If dispatch bypasses the guarded routine entirely, it will say
`ABSENT` and still needs investigation.

`wrf=COMPLETE` requires both exit code zero and `SUCCESS COMPLETE WRF` in
`wrf/rsl.error.0000`. Completion is independent of predicate reporting.
The JSON contains distinct probe lines, counts per rank (including zero-hit
ranks), per-rank and per-file message counts, launch commands/return codes,
the completion-marker boolean, binary and fixture hashes, and all WRF output
hashes. Counts include every occurrence in both RSL streams; mirrored messages
are counted twice. Leading rank decorations are stripped at `PROBE: `.

If both values of a predicate appear, JSON retains both and records a conflict;
the one-line result uses the false value. The harness exits nonzero for any
failed WRF run, absent predicate, conflicting/unknown probe state, or changed
binary/binder. An observed false predicate is recorded without treating it as
absent; interpreting it depends on the case.

## Lightweight checks

```bash
python3 probe/make_probe_tree.py --selftest
bash -n probe/build_probe.pbs
bash -n probe/run_probe.pbs
```

`--selftest` copies only the two edit targets into a new `probe/selftest.*`
directory, applies both inserts, checks preservation of all original bytes and
prints the unified diff. It reads the original type declaration to verify
`ITIMESTEP`. The test directory is retained; the script deletes nothing.

For a no-rsync rehearsal, choose a fresh evidence directory:

```bash
python3 probe/make_probe_tree.py \
  --repo /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0 \
  --tree "$PWD/probe/dry-run-1/tree" --dry-run
```

Dry run verifies the working-tree count, hashes, type declaration, guard and
both patch operations in memory, then writes a manifest explicitly marked
`dry_run: true` with predicted post-patch hashes. It does not copy or modify
sources. The manifest identifies the input tree it inspected; it cannot attest
to an rsync copy that was not made. Choose a new directory for each repetition.
