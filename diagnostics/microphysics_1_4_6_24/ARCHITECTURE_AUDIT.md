# Architecture and correctness audit: `mp_physics=1,4,6,24`

Date: 2026-08-13  
Audited parent revision: `fa63eca` (`phase8-rrtmg-sw-inatm`)  
Scope: Kessler (`1`), WSM5 (`4`), WSM6 (`6`), and WSM7 (`24`) in the current
WRF GPU tree. This was a source/build/artifact audit; it did not change production
source or submit a job.

The worktree was already dirty in unrelated Registry, dynamics, radiation, and I/O
files. Therefore, all line numbers below identify the 2026-08-13 working-tree files,
not a clean upstream checkout.

## Executive verdict

| Option | Scheme | Current execution | Verdict |
|---:|---|---|---|
| 1 | Kessler | OpenACC, 2 device kernels | The numerical port exists, but a pre-existing `RAINNCV` timestep-accounting bug is now directly reproduced. Fix and revalidate before calling the scheme correct. |
| 4 | WSM5 | Host only | Port the maintained `module_mp_wsm5.F`; flatten/chunk its wrapper and use the WSM6 column/sedimentation design. The legacy accelerator fork is not a viable production base. |
| 6 | WSM6 | OpenACC wrapper and core; host effective-radius and optional radar paths | No definite prognostic wrong answer was found on the normal WRF option-6 call path. The core port has useful historical validation, but it is not fully GPU-resident, lacks a current strict oracle, has latent optional-argument defects, and is not reproducibly versioned. |
| 24 | WSM7 | Host only | Use the same flattened-column architecture after WSM5, but with a smaller or measured chunk budget. WSM7 is materially larger and includes a fourth precipitating category and a hail activation problem. |

The recommended order is: make the hidden WSM6 source reproducible; fix and prove
Kessler; build a strict direct WSM6 oracle and finish effective radii; port WSM5;
then port WSM7. Do not define `_ACCEL` globally.

## Configuration and call graph

The Registry maps and allocates the four options as follows:

- `Registry/Registry.EM_COMMON:3071`: Kessler, `qv,qc,qr`.
- `Registry/Registry.EM_COMMON:3074`: WSM5, adds `qi,qs` and
  `re_cloud,re_ice,re_snow`.
- `Registry/Registry.EM_COMMON:3077`: WSM6, adds `qi,qs,qg` and the three radii.
- `Registry/Registry.EM_COMMON:3090`: WSM7, adds `qi,qs,qg,qh` and the three radii.
- `Registry/Registry.EM_COMMON:1603` defines `RAINNCV` as **time-step**
  nonconvective precipitation in mm.
- `use_mp_re` defaults to 1 (`Registry/Registry.EM_COMMON:2694`), radar diagnostics
  default off (`do_radar_ref=0`, line 2467), and WSM6 `hail_opt` defaults to
  graupel (`0`, line 2699).

The runtime path is:

```text
dyn_em/solve_em.F:3887
  -> phys/module_microphysics_driver.F:1008 SELECT CASE
       1  -> kessler                     (:1010-1029)
       4  -> wsm5 -> wsm52D             (:2487-2524)
       6  -> wsm6 -> mp_wsm6_run        (:2530-2576)
                     -> effectRad        (wrapper :247-280)
                     -> refl10cm_wsm6    (wrapper :290-309, optional)
       24 -> wsm7 -> wsm72D             (:2603 onward)
```

The microphysics driver is inside an OpenMP tile loop
(`phys/module_microphysics_driver.F:900-913`). Scheme initialization occurs in
`phys/module_physics_init.F:4672-4687`: Kessler only sets `warm_rain`; WSM5 calls
`wsm5init`; WSM6 calls `mp_wsm6_init(...,hail_opt,...)`; WSM7 calls `wsm7init`.

Effective radii become active only when `use_mp_re=1`, both radiation choices are
supported, and the microphysics option is eligible. WSM5/6/7 are explicitly eligible
at `phys/module_physics_init.F:1075-1113`. Thus the WSM6 host effective-radius path is
not an exotic diagnostic holdout in the RRTMG LW+SW configuration; it is in the
default coupled path.

## Build and macro behavior

The active configuration has:

- `configure.wrf:142`: `-DWRF_OPENACC`.
- `configure.wrf:181`: `-O2 ... -acc=gpu ... -Minfo=accel`.
- `phys/Makefile:94-95,252-257`: all four scheme objects and the MMM physics
  objects are built normally with those flags.

`WRF_OPENACC` is the current project marker. It is **not** the old `_ACCEL` mode.
The latter appears in an obsolete PGI configuration at
`arch/configure.defaults:242-248` and selects wholesale alternate sources/APIs:

- `phys/module_mp_wsm5.F:1-3` includes `module_mp_wsm5_accel.F`.
- `phys/module_microphysics_driver.F:2510-2520` omits current radar/radius arguments.
- WSM3, `main/module_wrf_top.F:144-271`, and the large old RRTMG fast sources also
  change behavior.

Defining `_ACCEL` to obtain WSM5 would therefore change unrelated model code and
replace the modern WSM5 interface. It must not be used for this port.

Static inspection of the existing 2026-08-05 objects with `cuobjdump` found:

| Object | Device entry kernels |
|---|---:|
| `phys/module_mp_kessler.o` | 2 |
| `phys/module_mp_wsm5.o` | 0 |
| `phys/module_mp_wsm6.o` | 4 pack/unpack kernels |
| `phys/physics_mmm/mp_wsm6.o` | 33 core kernels |
| `phys/physics_mmm/mp_wsm6_effectRad.o` | 0 |
| `phys/module_mp_wsm7.o` | 0 |
| standard and MMM radar objects | 0 |

WSM5 and WSM7 contain a cubin container because they were compiled with `-acc`, but
have no global device entry. The objects predate the current radiation HEAD and are
static architecture evidence, not a current binary manifest.

## Severity-ranked correctness findings

### High: Kessler loses all but the final sedimentation split in `RAINNCV`

`phys/module_mp_kessler.F:130-183` dynamically time-splits sedimentation. At every
split, line 146 assigns

```fortran
RAINNCV(i,j)=ppt*1000.
```

while line 147 accumulates the same split into `RAINNC`. When `nfall>1`, `RAINNCV`
therefore contains only the last split, violating the Registry and driver definition
of precipitation over the complete WRF timestep. This affects downstream consumers,
including `RAINBL` at `phys/module_surface_driver.F:1633-1643` and accumulated
diagnostics at `phys/module_diag_misc.F:441-450`. Prognostic cloud/rain fields are not
the direct victim; timestep precipitation forcing and diagnostics are.

The standalone negative reproduction in
`diagnostics/microphysics_1_4_6_24/kessler_rainncv_probe` forces multiple splits. Its
host result is:

```text
MAX_DELTA_RAINNC       8.96771973E+03
MAX_RAINNCV_RESIDUAL  8.91220410E+03
RAINNCV_CONTRACT FAIL
```

The invariant is exact and scheme-local:

```text
RAINNCV == RAINNC_after - RAINNC_before
```

The pre-GPU backup has the same assignment, so this is a pre-existing scheme bug,
not an OpenACC regression. The minimal fix is to set `RAINNCV(i,j)=0` once before the
split loop and add each `ppt*1000` contribution. Keep the change separate from all
port refactors and require the invariant on host and GPU with `nfall>1`.

### Medium/latent: Kessler violates its declared vertical lower bound

Kessler declares private vertical arrays as `kts:kte` (`module_mp_kessler.F:64-65`)
but uses literal level 1 at lines 116-128 and 137-146. A bounds-checked direct call
with legal `kts=3` fails immediately at line 117:

```text
Subscript out of range for array prodk: subscript=1, lower bound=3
```

The EM core normally calls with `kts=1`, so this is not evidence of a current normal
WRF failure. It is nevertheless an API defect. Either replace every surface/lower
loop literal consistently with `kts` and test `kts!=1`, or explicitly enforce
`kts==1` and at least two vertical levels. Do not partially replace the literals.

### Medium/latent: WSM6 wrapper destroys optional-pair semantics

The wrapper resolves `l_snow/l_graupel` at
`phys/module_mp_wsm6.F:120-121`, but unconditionally allocates all four optional
arrays at lines 136-138 and unconditionally passes them at lines 177-183. Therefore,
inside `mp_wsm6_run`, `PRESENT()` is always true (`mp_wsm6.F90:469-473`), even if the
public wrapper caller omitted a pair. The cumulative arrays are packed only when the
original pair was present (`module_mp_wsm6.F:166-173`), leaving omitted cumulative
outputs undefined inside the core.

The current WRF driver always passes complete snow and graupel pairs
(`module_microphysics_driver.F:2551-2557`), so this is not a demonstrated standard
option-6 failure. Fix the wrapper contract before treating `wsm6` as a reusable
public routine: either call distinct core forms for present pairs or make the core
interface nonoptional and have the wrapper own well-defined dummy accumulators and
explicit booleans.

### Medium/latent: WSM6 core's snow branch dereferences graupel state

At `phys/physics_mmm/mp_wsm6.F90:818-821`, the core tests only `l_snow` before forming
`snowncv + graupelncv`. A direct snow-only core caller can dereference an absent
graupel argument. Again, the current driver passes both pairs. The condition should
represent both categories or use the already-maintained `tstepsnow/tstepgraup`
locals independently of optional output arguments.

### Medium/latent: optional radar flags and result are dereferenced unguarded

`diagflag`, `do_radar_ref`, and `refl_10cm` are optional in
`module_mp_wsm6.F:37,44,83-84`, but line 292 directly evaluates the first two and
lines 303-305 write the third. Current WRF passes all three. A public wrapper call
that omits any of them is invalid despite the declarations. Resolve host booleans
with `PRESENT()` and require `PRESENT(refl_10cm)` before entering the radar path.

WSM5 and WSM7 have similar legacy optional-interface assumptions. Their production
driver passes complete argument sets, but their ports should convert `PRESENT()`
tests to host booleans before device regions.

### Medium/latent: WSM6 and WSM5/7 hard-code surface level 1

WSM6 writes `fall(i,1,*)` and `fallc(i,1)` at
`phys/physics_mmm/mp_wsm6.F90:693-697,783-785` although the interface accepts `kts`.
WSM5 does so at `module_mp_wsm5.F:681-682,753,760-764`; WSM7 at
`module_mp_wsm7.F:768-772,874-875`. These agree with the normal EM `kts=1` geometry,
but not with the declared general bounds. The PLM routines additionally assume at
least two levels (`wi(2)` and `ww(km-1)`). Treat this as a separate API cleanup, not
as an incidental GPU-port rewrite.

### Low/latent: WSM6 status and chemistry contracts are incomplete

- Each chunk writes the same `errmsg/errflg` outputs
  (`module_mp_wsm6.F:177-187`); the optional effective-radius call overwrites them
  again at lines 265-267. A future nonzero core error can be lost on a later call.
- `mp_wsm6_effectRad_run` returns at line 115 when disabled without initializing
  `errmsg/errflg`. The current wrapper avoids the call when false.
- With `WRF_CHEM=1`, the wrapper allocates and passes production arrays whether or
  not wet scavenging is enabled (`module_mp_wsm6.F:142-143,177-186`). The core then
  sees them as present and computes them; lines 224-244 unpack or zero them on the
  host. This is unnecessary work and a host holdout, though `WRF_CHEM=0` is the
  current build.

### Diagnostic limitation: WSM7 reflectivity ignores hail

`refl10cm_wsm7` accepts only rain, snow, and graupel
(`module_mp_wsm7.F:2788-2797`) and forms only those three reflectivity components.
The scheme has a prognostic hail category. This is an existing diagnostic
limitation, not a reason to alter the physical core during the port. Record it and
test radar behavior separately. Similarly, effective radii intentionally cover
cloud water, ice, and snow—the categories consumed by the present radiation
interface—so adding graupel/hail radii is out of scope.

No definite standard-path prognostic wrong answer was found in the existing WSM6
port. That statement is deliberately narrower than “WSM6 is fully validated.”

## Existing implementations

### Kessler

`phys/module_mp_kessler.F:97-230` uses two kernels:

1. one device thread per `(i,j)` column for terminal velocity and split
   sedimentation, with serial `k` recurrence;
2. a collapsed `(i,k,j)` kernel for local production, condensation, and evaporation.

The design is appropriate. Historical moist validation produced nonzero rain and
close host/device fields, but it did not force and inspect `nfall>1` with the
`RAINNCV` invariant, and it predates the project's strict no-FMA lesson.

### WSM6

The maintained wrapper (`phys/module_mp_wsm6.F:102-288`) flattens the `(i,j)` plane
to `ncol`, chunks by a target of 2,000,000 column-level points, packs on device,
calls `mp_wsm6_run`, and unpacks on device. The core has roughly 75 real slab
temporaries. Pointwise and slope work is parallel over `(column,k)`; the two PLM
sedimentation routines use one device thread per column with serial vertical
recurrences (`mp_wsm6.F90:1868-2092,2145 onward`). Legacy `GOTO 100` iteration was
converted to a bounded loop, and called slope work was inlined.

This is the correct structural template for WSM5 and WSM7. Static resource data for
the current old object show 123 registers for PLM and 162 for PLM6, with zero static
stack/local bytes. That does not eliminate register-pressure or occupancy risk; it
must be measured on the actual target and vertical geometry.

The main remaining default-path host holdout is
`phys/physics_mmm/mp_wsm6_effectRad.F90:115-191`, invoked after the device core at
`module_mp_wsm6.F:247-280`. Optional table-based radar is host-only at wrapper lines
290-309. Thus “WSM6 core ported” is true; “full WSM6 path ported” is not yet true.

At a 2,000,000-point chunk, approximately 76 single-precision core slabs alone are
about 608 MB per call/rank, before wrapper staging and private column scratch. The
compile reports implicit data handling for many automatic arrays; profiling must
distinguish managed-memory residency from repeated migration/copy behavior.

### WSM5

The maintained wrapper at `phys/module_mp_wsm5.F:58-276` currently iterates over
`j`, packs `t`, `qci(qc,qi)`, and `qrs(qr,qs)`, calls `wsm52D`, unpacks, then runs
optional radar and effective-radius work. The core starts at line 281 and has about
49 real two-dimensional slab equivalents. It calls `slope_wsm5` and separate rain,
snow, and ice `nislfv_rain_plm` paths.

At two million single-precision points, core real slabs alone are roughly 392 MB.
This is feasible with the WSM6 pattern, subject to measured wrapper/scratch cost.

`phys/module_mp_wsm5_accel.F` is a 3,093-line obsolete full fork, not a patchable
modern accelerator layer:

- selected only by global `_ACCEL`;
- uses legacy `!$acc region`, `!$acc do`, and `kernel vector` syntax
  (`:444-460,1223-1250`);
- contains `_ACCEL`, `RUN_ON_GPU`, duplicate host/GPU forms, `wsm5_host`, and a
  fixed compiled-level check (`:158-244`);
- lacks the maintained module's current radar and radiation-effective-radius API.

It is useful only as historical evidence that column-level parallelism is viable.
Do not enable it, copy it wholesale, or make it the production source.

The maintained core calls `VREC/VSQRT` at lines 536-542. Those routines are simple
elementwise reciprocal and square root loops (`frame/libmassv.F:53-67,103-117`).
For device legality, inline the same three ordered operations—reciprocal, multiply
by `den0`, square root—or make an exact device routine. Do not silently replace or
reassociate arithmetic without the strict oracle.

`WSM_NO_CONDITIONAL_IN_VECTOR` is defined inside the core at line 430 and controls
non-obvious loop closures/conditional structure. Port from preprocessed source and
retain its semantics exactly.

### WSM7

The maintained wrapper at `phys/module_mp_wsm7.F:75-273` packs two cloud categories
and four precipitating categories, calls `wsm72D`, then runs radar/effective radii.
The core begins at line 276 and has about 104 real slab equivalents. Sedimentation
uses rain PLM, a shared snow/graupel PLM6, hail PLM, and ice PLM
(`:723-875`). It carries snow, graupel, and hail timestep and cumulative outputs.

At two million points, the core real slabs alone are roughly 832 MB; the main input
staging is roughly another 88 MB before private sedimentation scratch. Therefore,
copy WSM6's architecture but **not blindly its 2,000,000-point chunk constant**.
Start with a smaller measured budget or derive it from an explicit per-point memory
model and available device memory.

WSM7 also calls `VREC/VSQRT` (`:596-602`) and has both PLM and PLM6 GOTO-based
iterations. It is the higher-risk second port because of scratch size, four falling
species, PLM6 register pressure, and the need to prove actual hail processing.

The repeated `paacw + paacw` terms in WSM7 (for example `:1518` and `:1641`) are
shared algorithm structure: an averaged accretion rate is applied to two frozen
categories and removes twice that amount from cloud water. They must not be
“cleaned up” as an apparent duplicate during the port.

## Recommended WSM5/WSM7 port architecture

For each maintained source, use the following design:

1. Resolve all optional arguments and feature booleans on the host.
2. Flatten `(i,j)` to a deterministic `ncol` in the wrapper and process chunks.
   Give the core `(ncol,k)` slabs and one-dimensional surface accumulators; remove
   the per-`j` core call and `lat` dependence from the new internal interface.
3. Pack and unpack large prognostic/input arrays with collapsed device kernels.
4. Put all point-local thermodynamics, phase changes, and slope work in
   `collapse(2)` `(column,k)` kernels while preserving loop and expression order.
5. Implement each PLM/PLM6 sedimentation call as one device thread per column.
   Keep `k`, interface reconstruction, monotonicity, and search recurrences serial
   inside that thread. Rewrite GOTO iteration to the same bounded-loop sequence as
   WSM6 and inline per-column slope work to avoid device array-section descriptors.
6. Add `!$acc declare create` for initialized `SAVE` constants and update them at
   the end of `wsm5init`/`wsm7init`.
7. Port effective radii as part of the scheme completion because they are active in
   the default RRTMG coupling. Radar may remain a separately declared optional host
   diagnostic for the first prognostic milestone, but its active validation cannot
   be skipped.
8. Use explicit data regions or demonstrated managed residency so core scratch is
   not copied for each kernel. Treat compiler “implicit copy” diagnostics as a
   performance finding to measure, not as proof of actual transfer.

WSM5 should precede WSM7: it proves the maintained-wrapper transformation and
single-species PLM pattern at materially lower memory and physics complexity.

Do not change physical formulas, thresholds, category mappings, or diagnostic
definitions in the port commits. Upstream/API defects such as literal `k=1` should
be isolated into separately validated changes so the host source remains a clean
oracle for the port.

## WSM6 source provenance: current blocker and first-class repair

`phys/physics_mmm` is a parent-repository gitlink:

```text
160000 550b5b494758ad2756394e93cb08b5709b8feb83 phys/physics_mmm
```

but the working directory has no inner `.git`, `git submodule status` prints a
leading `-`, and the parent object database does not contain that commit. Consequently,
the live WSM6 core modifications are invisible to parent `git status` and `git diff`.
A fresh checkout/submodule update obtains pristine upstream code, not the GPU core.

Recovery is feasible and exactly reproducible:

- `git ls-remote https://github.com/NCAR/MMM-physics.git` reports
  `550b5b494758...` as the current upstream `main`/`HEAD`.
- Upstream `mp_wsm6.F90` at that commit has SHA-256
  `83012eedbe67a94e6cc0883b29c5658432d97fc99cad9eb326a1a5fd0f8146de`,
  identical to `phys/physics_mmm/mp_wsm6.F90.pre-gpu`.
- Current ported `mp_wsm6.F90` has SHA-256
  `1c32aece2a88a46af4e302df0b35800b1a6fd56ef16dd69a55dc1fe98ae37940`.
- `phase7_wsm6_physics_mmm.patch` reverse-applies cleanly to the live file, and
  `phase0/ported_srcs_snapshot/mp_wsm6.F90` matches it byte-for-byte.
- Pristine `mp_wsm6_effectRad.F90`, `module_libmassv.F90`, and `mp_radar.F90`
  match upstream with hashes `abaf69c2...`, `262630e1...`, and `f349afc8...`.

Preferred repair:

1. Create a durable project-owned fork of `NCAR/MMM-physics` at exactly
   `550b5b494758...`.
2. Apply `phase7_wsm6_physics_mmm.patch`; verify the resulting core hash is
   `1c32aece...` and compare it to the snapshot.
3. Commit that core in the fork. Add the later effective-radius work in follow-up
   fork commits.
4. Update `.gitmodules` to the durable fork URL and update the parent gitlink to the
   reachable fork commit.
5. In a clean clone, run recursive submodule initialization, build, and verify the
   source/object/binary manifest before retiring the patch as the live mechanism.

This preserves normal submodule history and is the first-class strategy.

If no durable fork can be hosted, vendoring is also feasible: replace the gitlink
with the **entire exact tree** at `550b5b494758...`, record the upstream URL/commit
and pristine manifest, apply the current port, and commit all files in the parent.
Do not vendor only `mp_wsm6.F90`; partial vendoring creates ambiguous include/module
provenance. Conversion of a gitlink is a coordinated repository operation and
should occur in a clean worktree.

Files that must be carried across the transition are:

- hidden current change: `phys/physics_mmm/mp_wsm6.F90`;
- parent-tracked wrapper: `phys/module_mp_wsm6.F`;
- next completion source: `phys/physics_mmm/mp_wsm6_effectRad.F90`;
- `phys/physics_mmm/mp_radar.F90` only if optional radar is device-ported;
- `module_libmassv.F90` only if device routines are chosen instead of exact inline
  operations.

## Existing evidence and oracles

### Kessler

- Commit history identifies `81f9ce2` as the original port.
- `phase0/wrf.exe.kessler` SHA-256 `fa431715...`; `ideal.exe.kessler`
  `899b2ecc...`.
- `phase0/harness/ref_kessler.nc` SHA-256 `e84c2a74...` and
  `ref_kesshort.nc` `2f7ab3cf...`.
- `phys/module_mp_kessler.F.pre-gpu` is the source control.
- The new direct negative probes prove the `RAINNCV` and nonunit-`kts` defects.

Historical warm precipitation reached nonzero `RAINNC` and close host/device fields,
but final `RAINNC` equality alone cannot expose the `RAINNCV` overwrite.

### WSM6

- Commit history identifies `74f6537` as the wrapper/patch port.
- Device and host-control binaries are `phase0/wrf.exe.v100` (SHA-256
  `c36cc45d...`) and `wrf.exe.v100-hostmp` (`13bc1c56...`).
- Warm/cold full outputs and 5/20/60-step diagnostics exist under `phase0`.
- At five cold steps, all frozen categories were active; representative absolute
  differences were `QICE=6.23e-11`, `QSNOW=5.27e-10`,
  `QGRAUP=3.24e-11`, and `RAINNC=3.49e-10`. Longer nonlinear runs diverged more,
  so this is evidence of an FMA-scale seed, not a strict current acceptance.
- `phase0/run_wsm6rad` exercised WSM6 with RRTMG after the radiation fix.

The defensible historical same-node V100 performance result is from jobs 5320150/1:

```text
dry baseline  0.20514 s/step
WSM6 device   0.32882 s/step
WSM6 host     0.40971 s/step
```

That is 1.246x whole-step and 1.654x attributable-component speedup. The earlier
0.81794 host number from job 5320127 must not be used to claim 2.51x/5.07x; the
metrics log supersedes it after environment contamination/node-control analysis.
All old performance must be rerun on the current tree.

### WSM5 and WSM7

- Maintained source hashes are WSM5 `5849cbe0...` and WSM7 `2124461e...`; neither
  scheme has a current GPU port or `.pre-gpu` backup.
- `phase0/run_wsm5rad/smoke_wsm5.nc` completed through the fixed RRTMG path, but
  `QICE` and `QSNOW` stayed zero. It is not a frozen-category/effective-radius
  oracle.
- No prior WSM7 result was found. The activation pilot and acceptance design are in
  this diagnostics directory; hail must be naturally active or activated by a
  separately labelled conservative stress fixture.

The `cpu_tree_*` directory names are not trustworthy pristine labels: their WSM6
core matches the ported hash. `advuv_tree/phys/physics_mmm/mp_wsm6.F90` does match
the pristine `83012eed...` source. Always verify hashes rather than infer provenance
from directory names.

## Required validation and performance gates

### Direct scheme oracle

Before integration runs, build host and device variants from the same source and
exercise the scheme routine directly. For strict attribution, disable contraction
on both sides: host `-Mnofma` and device `-gpu=...,nofma`. `-Kieee` alone does not
disable host FMA in nvfortran.

The direct harness must compare every inout/output array bitwise, including
temperature, all water species, cumulative and timestep precipitation categories,
`sr`, effective radii when enabled, and error outputs where applicable. It must
cover dry, warm cloud/rain, cold mixed phase, active fallout, and multiple minor
steps. Kessler must force `nfall>1`. WSM6 must exercise both `hail_opt=0` and `1`,
complete/omitted optional pairs, radii on/off, and radar on/off.

### WRF integration matrix

For each scheme, use a fixed hashed `wrfinput_d01` for host and GPU arms. Require:

- finite and physically bounded fields;
- nonnegative water species and surface accumulators;
- explicit activation of every claimed category;
- `RAINNC_after-RAINNC_before == RAINNCV` for Kessler;
- non-background/changing effective radii when the relevant category is active;
- finite radar values when enabled;
- 1/5/20/60-step comparisons before long chaotic runs;
- exact repeated-run determinism;
- 1-, 2-, and 4-rank same-rank-count host/GPU comparison, plus tile/chunk-boundary
  tests. Cross-rank identity is required only when the host control itself is
  decomposition invariant.

For WSM7, nonzero seeded `QHAIL` is not sufficient. A hail fixture passes only when
the category changes through the scheme and produces nonzero `HAILNC`/`HAILNCV` as
appropriate.

Build acceptance includes a clean source/configuration/object/binary manifest,
expected device kernel inventory, full `-Minfo=accel` review, and zero refused
intended loops. Negative tests must prove the checker fails on a wrong scheme,
missing category, NaN, zeroed required accumulator, and a deliberately changed
value.

### Performance

Use one active representative per scheme, one allocated GPU node, and
`phase0/gpu_bind_pbs.sh` (not `gpu_bind.sh`). Never activate conda in the WRF launch
shell. Interleave same-node host/device controls, for example `H/G/G/H` twice,
discard warm-up calls, and report median and spread over several calls.

Report whole-step time, isolated/attributable microphysics time, launch count,
kernel time, synchronization, occupancy/register data, and managed-memory migration
or explicit copy evidence. Use the current fixed RRTMG tree for coupled runs and a
no-microphysics/dry baseline only as a decomposition aid; the actual port speedup is
the same-node same-source host-versus-device comparison.

## Phased implementation plan and exact edit scope

### Phase 0: freeze provenance and controls

- Repair the MMM submodule with the fork/gitlink strategy, or vendor the entire
  exact upstream tree.
- Freeze current source hashes, processed sources, compiler configuration,
  `wrfinput`, object and executable hashes.
- Build strict direct-oracle infrastructure before changing physical source.

### Phase 1: Kessler correctness

- Edit only `phys/module_mp_kessler.F` for the `RAINNCV` fix.
- Prove the host negative becomes a host/GPU positive with exact residual zero.
- Address nonunit `kts` in a separate commit/test or explicitly assert the supported
  geometry.
- Rerun current integration and same-node performance before/after the bug fix.

### Phase 2: WSM6 completion and contract cleanup

- `phys/module_mp_wsm6.F`: optional-pair/diagnostic contract, error propagation,
  device-resident radius packing, and chemistry guards.
- `phys/physics_mmm/mp_wsm6.F90`: paired category logic and any separately approved
  lower-bound cleanup.
- `phys/physics_mmm/mp_wsm6_effectRad.F90`: OpenACC port and initialized return
  contract.
- `phys/physics_mmm/mp_radar.F90` only if radar device residency is included in the
  milestone.
- Require the strict direct oracle and active radii/radar/hail integration cases.

### Phase 3: WSM5

- Edit production code only in `phys/module_mp_wsm5.F`: flattened/chunked wrapper,
  maintained `wsm52D` core directives/restructure, PLM column kernel, initialized
  constants, and effective radii.
- Do not enable or merge `phys/module_mp_wsm5_accel.F`.
- Validate warm, cold, fallout, radii, and radar before performance claims.

### Phase 4: WSM7

- Edit production code in `phys/module_mp_wsm7.F`: flattened/chunked wrapper,
  `wsm72D`, slope work, PLM/PLM6 column kernels, initialized constants, and radii.
- Select chunk size from memory/resource measurement rather than inheriting WSM6's
  value.
- Validate warm, cold, snow, graupel, and genuinely processed hail; document the
  radar-hail limitation.

### Phase 5: integration and performance closure

- Run the full normal regression gate plus the per-scheme active matrix.
- Run same-node interleaved performance and profiling on the current tree.
- Record accepted correctness criteria and before/after measurements in handoff and
  commit messages.

No Registry or microphysics-driver functional change is expected: options, fields,
dispatch, and current interfaces already exist. `phys/Makefile` should need no
production change unless a narrowly scoped per-object host-oracle target is added.
New harnesses, manifests, and reports belong under diagnostics. Any physical/API
cleanup beyond the listed defects should be proposed and validated independently
from the WSM5/WSM7 ports.
