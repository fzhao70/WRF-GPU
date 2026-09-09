# WSM5/6/7 same-source WRF builder

Status: **frozen-input, static, and exact-flag selected-object preflight PASS;
full builder not submitted**.

This directory prepares a clean private WRF integration build for namelist
microphysics options 4 (WSM5), 6 (WSM6), and 24 (WSM7). It does not modify the
live source and it does not claim full-WRF numerical acceptance. Direct V100
oracles have passed; this builder produces the source-matched WRF binaries
needed for the later calibration and acceptance stages.

## Frozen build boundary

The surrounding WRF tree is pinned to:

- parent HEAD `fa63ecafe0795ef15f0b8c905142809c3ad6dfbb`;
- tracked-status SHA-256 `ea140051f889e27f145bcc0e831774fe4d66565bbdb518581a0a340c457456d5`;
- binary tracked-diff SHA-256 `7536ae3c0f79575b04c0ea2bcbb40794c8db3dc22b6206164a9c9f1df7373fab`;
- the exact seven tracked RRTMG integration-file hashes embedded in the PBS;
- `configure.wrf`, `compile`, and `clean` hashes embedded in the PBS;
- NVHPC 25.9, V100 cc70, CUDA 12.9, WRF_CHEM=0, and WRF_CMAQ unset.

All candidate and control sources already live under `frozen_inputs/`; no arm
depends on `/tmp`. At job start the builder verifies `FROZEN_INPUTS.sha256`,
copies the entire set into the never-reused persistent job result, verifies the
copy, and only then creates the private temporary WRF tree. Every compile reads
from that published result copy.

The durable set includes:

- WSM5 pristine/control `5849cbe0…` and candidate `45828d40…`;
- WSM7 pristine/control `2124461e…` and candidate `812184d6…`;
- WSM6 base wrapper/core/effectRad `5800fb03…` / `1c32aece…` / `abaf69c2…`;
- WSM6 candidate wrapper/core/effectRad `619d2002…` / `31caf5e5…` / `118befbd…`;
- pristine upstream-550b WSM6 core `83012eed…`, the parent `.gitmodules`,
  phase-7 patch, phase-7 plan, and direct resource calibration;
- the complete 16-file upstream-550b hash inventory, hidden sfclayrev inner
  port `1fdbdef2…`, its tracked parent wrapper `f781f1c0…`, and reversible
  hidden-port patch `7717e98e…`;
- scheme-neutral activation and complete-numeric comparison tools, plus the
  pinned history-output request for `RE_CLOUD`, `RE_ICE`, and `RE_SNOW`.

`PHYSICS_MMM_PROVENANCE.md` records the repository boundary: the parent has a
mode-160000 gitlink at `550b5b494758…`, but this worktree has neither an inner
repository nor that commit in the parent object database. An independent exact
upstream clone proves 14/16 files unchanged; the intentional hidden ports are
`mp_wsm6.F90` and `sf_sfclayrev.F90`, and both frozen patches reverse-dry-run
cleanly. The build is an exact source-copy integration proof; it does not repair
submodule provenance or authorize overwriting either hidden port while
vendoring.

## Arm matrix

The job builds 15 WRF executables from one clean private tree. “Host” means the
selected microphysics object(s) alone are compiled without `-acc`/`-gpu`; the
rest of WRF remains the common GPU build. “Strict” adds host `-Mnofma -Kieee`
and device `nofma` for the selected GPU object(s).

| Scheme | Arm | Purpose |
|---|---|---|
| WSM5 | normal control host | pristine-source host reference |
| WSM5 | normal candidate host/GPU | production same-source H/G pair |
| WSM5 | strict candidate host/GPU | noFMA calibration pair |
| WSM6 | normal base GPU | pre-fix same-target attribution control (37 kernels) |
| WSM6 | normal candidate host/GPU | production fixed triplet H/G pair (45 GPU kernels) |
| WSM6 | strict candidate host/GPU | noFMA fixed-triplet calibration pair |
| WSM7 | normal control host | pristine-source host reference |
| WSM7 | normal candidate host/GPU | production same-source H/G pair |
| WSM7 | strict candidate host/GPU | noFMA calibration pair |

There is no WSM6 base-host WRF arm: the direct oracle already proved standard
base-host versus fixed-host physics bit-exact. The full-WRF pre-fix GPU arm is
retained because it is the necessary same-target control for attributing the
candidate change; removing it would conflate pre-existing host/GPU drift with
the fix.

## Build and archive gates

The initial `em_les` build is clean and warning suppression is removed from
Fortran. Each arm restores the clean archive, all five selected base objects,
their preprocessed sources, their source files, and their module files before
installing only that arm's source. WSM6 compiles in dependency order: core,
effectRad, wrapper.

A root relink is deliberately forbidden. Selected compilation refreshes
compiler `.mod` files and would otherwise trigger unrelated WRF recompiles.
The frozen ABI checker first proves exact ordered dummy lists and declarations
for the six routines actually consumed by WRF (`wsm5`, `wsm5init`, `wsm6`,
`mp_wsm6_init`, `wsm7`, `wsm7init`), and the clean objects must import exactly
the six frozen linker symbols. Generated modules are retained as evidence;
canonical clean-base modules are restored before link. Every arm starts from
the clean-base archive, replaces only its selected member(s), passes the full
physical-ordinal audit, then invokes only `main/Makefile`'s `em_wrf` target.
The link command must equal the clean-base link command exactly, contain zero
compile (`-c`) invocations, and leave every pinned main/external/NetCDF input
unchanged. The complete archive audit is repeated after link.

The selected union is exactly:

- `module_mp_wsm5.o`;
- `module_mp_wsm6.o`, `mp_wsm6.o`, `mp_wsm6_effectRad.o`;
- `module_mp_wsm7.o`.

For every arm the job requires:

- exactly one selected compiler invocation per selected object and no `-w`;
- zero severe/fatal diagnostics and no unclassified selected-source warnings;
- zero `Accelerator restriction` or `Scalar last value needed` refusals;
- expected GPU codegen counts: WSM5 36, WSM6 base 37, WSM6 candidate 45,
  WSM7 41, and zero for host-selected objects;
- exactly one cc70 image per GPU-compiled selected object, no image for host;
- selected objects unchanged across the main-only link and exactly equal to their
  archive members;
- archive member occurrence/order equal to the clean base;
- every non-selected archive occurrence bit-identical to the clean base.
- zero object compilation during each main-only link, with its command and
  common link-input hashes exactly equal to the clean base.

The archive check parses the regular `ar` format directly and hashes members
by physical ordinal. This matters because the clean WRF archive contains two
`track_driver.o` occurrences; extracting by basename overwrites one and is not
a complete proof.

The builder also retains `cuobjdump -res-usage` for every selected object. All
device functions must use zero stack and zero local memory. Production
register ceilings are WSM5 128, WSM6 core 168, WSM6 wrapper 96, WSM6
effectRad 64, and WSM7 130. WSM5's strict diagnostic ceiling alone is 168.
Expected device-function counts further bind distribution: WSM5 40; WSM6 base
core/effect/wrapper 37/0/6; WSM6 candidate 37/10/8; WSM7 46. These limits cover
the accepted direct and exact-builder-flag objects while failing closed on a
material code-generation regression. `DIRECT_RESOURCE_CALIBRATION.tsv` pins
the direct object hashes and observed maxima.

`EXACT_FLAG_PREFLIGHT_RESULT.md` records the no-deletion local replay with the
exact WRF preprocessing/compiler context. Its nine compilation arms all pass:
WSM5 production/strict/`-Kieee`-only/noFMA-only use maximum registers
121/168/168/119, WSM6 remains core/wrapper/effectRad 162/86/48 (base effectRad
0), and WSM7 production/strict use 130/128. Every function has zero stack/local
memory. The evidence isolates WSM5's increase to `-Kieee`, so production was
not globally widened. The result pins a 5,905-file checksum inventory with
5,905 independently verified rows.

The base WSM6 effectRad object is deliberately counted as device-bearing even
though it has zero device functions and generates zero kernels: compiling the
base source with `-acc` embeds one cc70 fatbinary image. Thus the base triplet
must report three device-bearing objects, with the effectRad resource row fixed
at 0 functions/0 registers, rather than silently treating that object as host.

## Downstream calibration and acceptance design

Build PASS is necessary but not numerical acceptance. Downstream jobs must pin
the completed build manifest, checksums, terminal job log, binaries, natural
warm/cold inputs, and both validation engines from this result.

For each scheme and regime, acceptance is layered:

1. Install the pinned `wsm_iofields.txt` and configure
   `iofields_filename = "wsm_iofields.txt"` with
   `ignore_iofields_warning = .false.`. Assert `namelist.output` records
   `USE_MP_RE = 1`, and that every wrfout contains finite, active `RE_CLOUD`,
   `RE_ICE`, and `RE_SNOW`. Then run the frozen `check_wsm_wrf.py` with
   `--require-radii`. It independently verifies those history fields, namelist
   and NetCDF MP_PHYSICS identity, complete required species/accumulators,
   natural zero-hydrometeor inputs, final activation, finite numeric state,
   pressure/theta bounds, nonnegative/upper-bounded hydrometeors and
   accumulators, monotonic cumulative precipitation, and expected records.
2. Require exact candidate-GPU repeat, including complete schema, attributes,
   nonnumeric variables, integer fields, every numeric field/record, and file
   checksum where deterministic NetCDF layout permits it.
3. Require control-host versus candidate-host exact for WSM5 and WSM7. The
   already-proven WSM6 direct base-host/fixed-host standard-physics result stays
   a pinned prerequisite rather than being silently inferred from H/G drift.
4. For WSM6 normal base-GPU versus candidate-GPU, require every prognostic,
   precipitation accumulator/increment, SR, radar, and metadata field exact.
   Only the three effective-radius fields may differ, because base effectRad is
   host and candidate effectRad is device. Any other field drift is a source
   blocker, not a tolerance case.
5. Use strict candidate host/GPU as the calibration arm. The frozen
   `compare_microphysics_wrf.py` plus its unchanged `compare_kessler_wrf.py`
   engine compares complete schemas, attributes, nonnumeric fields, integer
   fields, and every numeric field/record with changed-count, abs, rel, and ULP
   metrics. First capture only; independently audit fieldwise behavior, then
   freeze per-field/record ceilings. No global tolerance may replace this step.
6. On a fresh acceptance job, check strict and production candidate H/G against
   those frozen row-complete ceilings. Missing/extra rows, integer drift,
   nonfinite values, schema drift, or any ceiling increase fails closed.
7. Repeat with a forced alternate chunk/tiling layout and require the same
   activation, exact GPU replay, complete comparison, and fieldwise bounds.
8. In at least one focused full-WRF GPU arm, retain
   `NVCOMPILER_ACC_NOTIFY` output and fail unless it proves launches from the
   effective-radius kernels. `USE_MP_RE = 1` and active radius history fields
   are necessary but are not by themselves device-launch evidence.
9. Only after correctness passes, measure production performance with identical
   input, rank/GPU binding, warm-up policy, output policy, and several timed
   calls per arm; report selected-scheme kernel launches and end-to-end WRF
   wall time separately.

The activation checker SHA is `52638714…`; its updated synthetic suite passes
all 12 tests: six scheme/regime positives plus the missing/inactive-radius and
prior fail-closed cases. The pinned iofields SHA is `d863b232…`. The generic
comparator wrapper SHA is `86e49de7…`, and the unchanged engine SHA is
`b06dbaa4…`.

## Deletion inventory and submission status

No command in this preparation or exact-flag preflight has deleted a file, and
this PBS has not been submitted. The first exact-flag calibration failed closed
on the former WSM5 strict ceiling and remains retained; v2 used a new directory
rather than removing or reusing it.

If submitted after explicit GO and deletion notification, the job performs
only these deletions:

- `./clean -a` inside the validated private tree
  `${TMPDIR:-/tmp}/wsm567_wrf_build.<numeric-job-tag>.<mktemp-suffix>/wrf`;
- `rm -f` of selected `.o`/preprocessed files and `main/wrf.exe`/`wrf.exe`
  inside that same private tree before controlled recompiles/main-only links;
- the EXIT trap's guarded `rm -rf -- "$WORK"`, accepted only when `$WORK`
  matches `${TMPDIR:-/tmp}/wsm567_wrf_build.<numeric-job-tag>.*`.

The job never deletes or edits the live WRF tree, `diagnostics/`, `phase0`, the
frozen inputs, direct evidence, or its persistent result. The result path is
`diagnostics/microphysics_1_4_6_24/wsm567_wrf_build_job<job-tag>` and creation
fails if that path already exists.

Requested walltime is three hours. The observed clean Kessler base build took
about 67 minutes (private clean ended 04:06:56; base build ended 05:14:14).
Selected WSM recompiles and main-only links are expected to add roughly 25–45
minutes, so the planning estimate is 1.6–2.0 hours with a three-hour ceiling.
The package is mechanically ready for explicit GO review; it remains
**not submitted**.
