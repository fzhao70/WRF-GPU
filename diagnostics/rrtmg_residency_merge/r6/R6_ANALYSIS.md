# R6 — stage C lifecycle, static reachability, and reviewed memory measurement

Written and updated 2026-09-07. The original source audit and offline harness
preparation submitted no PBS job and ran no compiler, MPI launch, ideal.exe or
wrf.exe. **Requirement 2 is now MEASURED AND REVIEWED** for completed PBS job
`5848760.casper-pbs`; [R6_RESULTS.md](R6_RESULTS.md) records the independent
re-derivation from `r6/results.5848760.casper-pbs.szv6Sy/summary.json` and the raw
series. Both arms are complete and usable; sampled busiest-card peaks are
H 10731 MiB and G 4971 MiB. This review launched no new job or model. The owner
decision below is recorded from the project owner's task instruction dated
2026-09-07. R7 and R8 were read for dependencies and were not performed.

Source locations below are relative to
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0` (WRFROOT).
Packet locations are relative to `WRFROOT/diagnostics/rrtmg_residency_merge`.
Read-only git queries returned branch `phase9-rrtmg-residency` and HEAD
`4f4b4b1ea53f0d27f3d38c98cf4d56343f40ba7c`. Re-read sources and extracted build
commands are pinned in [source_evidence.json](source_evidence.json).

## 1. Requirements, quoted from the plan

The following is verbatim from
`PHASE_RRTMG_RESIDENCY_MERGE_PLAN.md:285-293`, under `### R6`:

> 1. Is process-wide lifetime acceptable for the merged branch's supported scope (single domain,
>    `id == 1`, which the guard already enforces)?  If yes, say so explicitly and note that nesting
>    and any second domain are out of scope.
> 2. Measure the *actual* device memory high-water mark of the combined binary.  C's 161 MiB plus
>    Noah-MP's ~366 MB per rank (or ~732 MB before the dead-AoS deletion) on a 32 GB V100 should be
>    comfortable, but **this has never been measured with both resident**.  Measure it; do not
>    reason about it.
> 3. The fatal-on-vertical-change behaviour must be reachable only through a configuration the guard
>    already excludes, or it is a crash waiting for a user.  Verify which.

R7 at plan line 295 requires its own performance protocol. This memory harness
runs H then G once each and produces no R7 timing inference. R8 at line 312 needs
the lifecycle decision, measured high-water, binary/log hashes, job identity and
terminal literal; this document supplies the static decision and
[R6_RESULTS.md](R6_RESULTS.md) supplies the reviewed memory observation and pins.
Neither is an R8 packet; requirement 3 remains the accepted exposure below.

## 2. Requirement 1 — explicit lifecycle decision

**Process-wide lifetime is accepted for the merged branch's supported scope:
one domain, id == 1, one tile per MPI rank, fixed vertical grid, no concurrent
calls or OpenMP concurrency. Nesting and any second domain are out of scope.**
Separate MPI processes own separate Fortran SAVE state. Restarting the executable
starts a new process lifetime; replacing/reinitializing a domain inside the same
process is not an admitted ownership path.

This agrees with the provisional decision in `r0/target_pin.json:36`, JSON path
`decisions.R6`, re-read here:

> process-wide staging lifetime accepted; scope bounded to single domain id==1; measure high-water mark

`r2/R2_DECISION.md` records earlier R5 evidence licensing R2(a), with the driver
guard unchanged and the same single-domain scope. `r5/R5_RESULTS.md` records
completion and exactness for the three small fixtures in job 5847896; that is
**earlier evidence, not a run repeated here**. `R1_VERIFICATION.md` distinguishes
static predicate predictions from runtime observation; this decision does not
turn a namelist check into a new observation of either capability predicate.

The lifecycle mechanism fits this bounded scope: one saved workspace is reused
by successive calls, matching geometry avoids allocation, and a horizontal
capacity change first waits for device work and then reallocates. There is no
per-domain key, domain-finalizer release, or admitted concurrent owner. The
source itself specifies one domain, one tile and no OpenMP concurrency at
`phys/module_ra_rrtmg_sw.F:12025-12034`. This acceptance is about ownership and
lifetime only. It says nothing about whether device capacity is sufficient.

**CORRECTION to a possible reading of the plan:** `id == 1` is a test of the
current driver call, not `max_dom == 1`, and it does not guard C. A single-domain
scope restriction must remain explicit. The predicate alone does not enforce
that restriction for all ABC23 code. Requirement 3 below does not assume it does.

## 3. Requirement 3 — source paths and reachability verdict

**Verdict: ACCEPTED AND DOCUMENTED by the project owner on 2026-09-07.**

Within the merged branch's declared supported scope (single domain, `id == 1`,
one fixed vertical geometry per process): **NOT REACHABLE**. The fixed extent
keeps saved and current `kts,kte` equal after first allocation; for combo they
remain `(1,99)`, so the fatal inequality is false. Horizontal capacity changes
only alter `nslot` (see the unchanged source-path analysis below and
`phys/module_ra_rrtmg_sw.F:12368-12379,12499-12501`).

Outside that scope: **REACHABLE AND UNGUARDED**. Vertical nesting with a parent
and a nest of different `e_vert`, both using RRTMG SW in the same process, reaches
the vertical-change abort. WRF initializes this configuration at
`share/mediation_integrate.F:678-680`; stage C raises the fatal at
`phys/module_ra_rrtmg_sw.F:12375`. The current-call `id == 1` driver guard does
not protect C (`phys/module_radiation_driver.F:1197,2639,2693`).

The owner accepts this exposure because adding a code guard inside stage C
would break the R4 G1 carry for `phys/module_ra_rrtmg_sw.F`
(`r4/R4_G1_CARRY.md:106-109`) and void the R3/G2 controlled relink and R5/G3
result as evidence for the changed sources (`g2/G2_RESULTS.md:60-69`;
`r5/R5_RESULTS.md:3-8`). This is an accepted exposure that ships in arm G, not a
resolved defect. For the out-of-scope configuration, the only thing standing
between a user and this abort is documentation. Decision source: project
owner's task instruction dated 2026-09-07.

| Operation | Exact source location and condition |
| --- | --- |
| Saved ownership | `phys/module_ra_rrtmg_sw.F:12025` saves `ib2i,ib2j`; `:12032-12034` initialize the saved geometry keys to -1. The saved REAL declarations are at `:12074-12077`, `:12099-12173`, and `:12220-12229` and `:12240`. |
| Capacity derivation | `phys/module_ra_rrtmg_sw.F:12068` sets `RRTMG_SW_COLMAX=512`; `:12368-12370` compute `niw=ite-its+1`, `nrowmax=max(1,512/niw)`, `nslot=niw*nrowmax`. |
| Vertical check/fatal | `phys/module_ra_rrtmg_sw.F:12373-12377`: once `sw_stage_kts /= -1`, either saved `kts` or saved `kte` differing from the current bound calls `wrf_error_fatal` at `:12375`, before any horizontal release. |
| Horizontal reallocation | `phys/module_ra_rrtmg_sw.F:12379` tests allocated `ib2i` and unequal `sw_stage_nslot`; `:12380` is `!$acc wait`; `:12381-12389` deallocate all 91 arrays, then `:12390` resets the horizontal key. |
| First allocation / allocation after release | `phys/module_ra_rrtmg_sw.F:12393` tests `.not. allocated(ib2i)`; `:12394-12498` contain the 91 allocations; `:12499-12501` save `nslot,kts,kte`. |
| Geometry-match reuse | Matching vertical keys pass `:12373-12377`; matching nslot skips `:12379-12391`; allocated ib2i skips `:12393-12502`. No allocation, release or key mutation occurs on that path. |
| End of call | `phys/module_ra_rrtmg_sw.F:13737-13745` exits the chunk loop and subroutine without releasing the saved staging workspace. |

### What the guard actually establishes

Re-read `phys/module_radiation_driver.F:1191-1210`: the predicate begins false;
inside `#if (EM_CORE == 1) && (WRF_CHEM == 0) && (WRF_CMAQ == 0)` it requires:

```text
lw_physics == RRTMG_LWSCHEME, sw_physics == RRTMG_SWSCHEME, mp_physics == 6,
icloud == 1, swint_opt == 0, solar_opt_local == 0, sw_eclipse == 0,
icloud_cu == 0, aercu_opt == 0, aer_opt == 0,
id == 1, num_tiles == 1, kts == 1,
F_QV/F_QC/F_QI/F_QS all present and all true, QI_BL present;
slope_rad and topo_shading must equal zero IF PRESENT.
```

The final qualifier matters for the literal “ALL of” shorthand in the supplied
facts: absent optional `slope_rad` or `topo_shading` does not reject capability
(`:1198-1203`). The combo fixture explicitly sets both to zero. No `kte` history,
`max_dom`, workspace ownership identity or previous-call predicate is tested.

`kts == 1` excludes a *current* call starting above level 1. It does not prove
that the saved `sw_stage_kts` was 1. `id == 1` excludes a *current* child call
from driver residency; it does not prove that C has never seen a child.
`num_tiles == 1` excludes multiple driver tiles for the current call; it is not
a process-wide lock and does not check C's previous caller.

C is **outside the driver guard**, independently verified: `CASE (RRTMG_SWSCHEME)`
is at `phys/module_radiation_driver.F:2598`, its unconditional scheme call is
`:2639`, and it passes the bounds at `:2693`. No `residency_supported` argument
is passed. A search of `phys/module_ra_rrtmg_sw.F` finds no reference to that
predicate. The allocation/fatal block at `:12368-12502` has no such condition;
its preceding WRF_CHEM preprocessor block ends at `:12300`. The earlier scheme
scheduling and optional-field requirements still apply. This is not an assertion
that every conceivable call executes C regardless of all other controls.

### Vertical extent and the bounded fixture

`dyn_em/solve_em.F:293-307` obtains bounds from the grid and sets
`k_start=kps`, `k_end=kpe`. The radiation call at
`dyn_em/module_first_rk_step_part1.F:373` passes
`kts=k_start`, `kte=min(k_end,kde-1)`. The grid id comes from `grid%id` at `:328`.
`frame/module_dm.F:1165-1166` sets `kps=1`, `kpe=kde-kds+1`;
`frame/module_domain.F:609-610` (and the corresponding memory-order branches)
obtains the domain's vertical bounds from `s_vert,e_vert`.

For the one unchanged combo domain, `s_vert=1,e_vert=100`, hence `kts=1,kte=99`
on every rank and call. The grid's fixed vertical extent, together with the
explicit one-domain/process-lifetime scope, makes the fatal inequality false
after the first allocation. Changing i/j capacity only changes nslot and enters
the safe horizontal path. `nslot` is not a vertical dimension and cannot by
itself trigger the fatal error. This statically establishes safety for the
specified fixed-domain trajectory; it is not a proof over every configuration
for which some driver call has a true predicate.

### Why a global NOT REACHABLE claim is not licensed

WRF has a real path for different vertical sizes in different domains:
`share/mediation_integrate.F:678-680` explicitly tests unequal parent/nest
`e_vert` and initializes vertical nesting. `frame/module_integrate.F:393` solves
the parent, then `:430` recursively integrates nests. For example, a parent
with `e_vert=100` and a child with `e_vert=199,vert_refine_method=1`,
`feedback=0,rebalance=1`, both using RRTMG SW and one tile, gives successive C bounds `(1,99)` and `(1,198)` on
processes participating in both. The first differing child call reaches C's
fatal check. Its `id=2` makes **that call's** driver predicate false. A parent
configured like combo can nevertheless have true driver residency in that same
multi-domain job. Thus “guard false” provides no safe C fallback to that user.
The vertical-ratio check accepts `(199-1) mod (100-1)=0` at
`share/module_check_a_mundo.F:2692-2694`; the scheme check permits RRTMG at
`:2720-2727`. This is a source-derived excluded-scope crash path, not a new model run.

It would be inaccurate to use that child call as an example of a fatal call
whose *own* predicate is true. Conversely, it would be inaccurate to cite
`id == 1` as a global exclusion that stops the child entering C. A universal
point-of-failure claim additionally needs a proof that **all earlier C calls
in the same process** used the current root domain's vertical geometry. The
local predicate does not supply that invariant. This inspection establishes
the ordinary fixed-domain call chain and the nested counterexample to global
guard protection; it does not establish that invariant across all guard-admitted
initialization/reinitialization and coupling entry paths. No supported concrete
point-of-failure true-predicate counterexample was established either.

**Prior universal-guard analysis, retained beneath the scope-specific decision:**
the guard lacks a process-wide single-domain/previous-C-call geometry invariant;
C is outside `id == 1` protection. The earlier UNDETERMINED verdict addressed
the requested universal question “can the fatal path be reached where the
current residency_supported is true?”. Requirement 3 is not rounded up to a
pass. The excluded-scope nested crash is established statically; the approved
single fixed-domain trajectory is safe statically. To close the broader claim
requires a complete ownership/call-history proof, or an actual global scope
restriction covering C and its lower pools. No guard/source edit is authorized
or made here, and no new runtime test is substituted for that proof.

### Requirement 3 — what R8 must carry

- Exposure: stage C's saved vertical geometry can abort a later RRTMG SW call; the driver guard does not protect C (`phys/module_ra_rrtmg_sw.F:12373-12377`; `phys/module_radiation_driver.F:2639,2693`). This exposure ships in arm G; it is not a resolved defect.
- Within declared scope: NOT REACHABLE — single domain, `id == 1`, fixed vertical geometry per process keeps saved/current bounds equal (`phys/module_ra_rrtmg_sw.F:12373-12377,12499-12501`; section 3's fixed-domain derivation).
- Outside declared scope: REACHABLE AND UNGUARDED — vertical nesting, parent/nest with different `e_vert`, both using RRTMG SW in one process (`share/mediation_integrate.F:678-680`). Only documentation stands between that user and the abort.
- Decision: ACCEPTED AND DOCUMENTED by the project owner, 2026-09-07 (source: owner's task instruction of that date).
- Reason: a stage C code guard would break the R4 G1 carry for this file and void the R3/G2 relink and R5/G3 result for changed sources (`r4/R4_G1_CARRY.md:106-109`; `g2/G2_RESULTS.md:60-69`; `r5/R5_RESULTS.md:3-8`).
- Exact fatal: `RRTMG SW persistent staging: vertical geometry changed` — `phys/module_ra_rrtmg_sw.F:12375`.
- Proper future closure: add a guard inside stage C that enforces the process-wide supported scope, at the cost of a G1 re-run for that file (`r4/R4_G1_CARRY.md:106-109`) and renewed R3/G2 and R5/G3 evidence.

## 4. Source allocation ledger — arithmetic, not device measurement

The source has 91 distinct allocation statements at
`phys/module_ra_rrtmg_sw.F:12394-12498`: 2 default INTEGER arrays and 89 default
REAL arrays. All are four bytes per element: `configure.wrf:140-141` uses
`RWORDSIZE=4` and `-r$(RWORDSIZE) -i4`, also observed in the actual compile commands
retained in `source_evidence.json`. This excludes Fortran descriptors, allocator
rounding/pools, CUDA contexts, lower solver/McICA pools, other physics and WRF
state, and separate non-staging automatic arrays.

Constants read from `phys/module_ra_rrtmg_sw.F:31-37` are `nbndsw=14`, `naerec=6`,
`ngptsw=112`. Define `S=nslot`, `L=kte-kts+1`. Grouping the actual allocations:

| Shape, with inclusive bounds | Arrays | Elements per array | Allocation source lines |
| --- | ---: | ---: | --- |
| `nslot` | 14 (2 INTEGER + 12 REAL) | S | 12394-12396, 12408-12411, 12465-12467, 12477-12480 |
| `nslot,kts:kte+2` | 15 | S(L+2) | 12397-12398, 12450-12462 |
| `nslot,kts:kte+1` | 24 | S(L+1) | 12399-12407, 12412-12421, 12463-12464, 12483-12484, 12498 |
| `nbndsw,nslot,kts:kte+1` | 4 | 14S(L+1) | 12422-12425 |
| `ngptsw,kts:kte+1,nslot` | 8 | 112S(L+1) | 12438-12445 |
| `nslot,kts:kte+1,nbndsw` | 3 | 14S(L+1) | 12446-12448 |
| `nslot,kts:kte+1,naerec` | 1 | 6S(L+1) | 12449 |
| `nslot,1:kte-kts+1` | 9 | SL | 12468-12476 |
| `nslot,kts:kte` | 13 | SL | 12485-12497 |

```text
array count = 14+15+24+4+8+3+1+9+13 = 91
bytes = 4 S [14 + 15(L+2) + 24(L+1) + 7*14(L+1)
             + 8*112(L+1) + 6(L+1) + 22L]
      = 4 S (1061L + 1068)
L = 99 -> 106107 elements/slot -> 424428 bytes/slot
S = 398 -> 398*424428 = 168922344 bytes = 161.0969009399414 MiB
```

**The derivation agrees exactly with 168,922,344 bytes.** The stated 161.097 MiB
is its rounded binary-unit value. [derive_ledger.py](derive_ledger.py) independently
parses the allocation statements and evaluates their integer dimensions using
only the Python standard library. Its output is [source_ledger.json](source_ledger.json),
including every array name and line, grouped subtotals, and the source hash.

### Geometry actually used by combo_2x2

Re-read `fixtures/combo_2x2/namelist.input:34-61`: `100x100x100`, `s_vert=1`,
2x2 MPI, one domain and one tile per rank. The earlier R5 G run's existing
`rsl.out.0000` through `.0003` were re-read at the path below; their patch bounds
at line 11 and tile bounds at lines 25/23/23/23 identify the rank numbering:

```text
r5/results.5847896.casper-pbs.jE4ROt/rrtmg-r5.5847896.casper-pbs.combo_2x2.jinol9h7/G/wrf/
```

Those are **earlier runtime logs inspected here**, not new measurements. Ranks
0/2 have i=1..50 and ranks 1/3 have i=51..100. Radiation clips `i_end` to `ide-1`
at `dyn_em/module_first_rk_step_part1.F:371`, so the latter become i=51..99.
The driver takes those per-tile bounds at
`phys/module_radiation_driver.F:1754-1758`; the SW formula above then gives:

| MPI ranks | Radiation i-range | niw | floor(512/niw) = nrowmax | nslot | kts,kte | Staging bytes per rank | MiB per rank |
| --- | --- | ---: | ---: | ---: | --- | ---: | ---: |
| 0,2 | 1..50 | 50 | 10 | 500 | 1,99 | 212,214,000 | 202.38304138183594 |
| 1,3 | 51..99 | 49 | 10 | 490 | 1,99 | 207,969,720 | 198.33538055419922 |

Arithmetic: `500*424428=212214000`; `490*424428=207969720`.
Across four ranks the source ledger is `2*(212214000+207969720)=840367440` bytes.
The 398-slot reference ledger is not the combo ledger. A smaller global grid can
have a larger capped SW staging batch because complete i-rows pack differently
under integer division. None of these numbers is a device-memory high-water.

## 5. Managed build and requirement 2 — MEASURED AND REVIEWED

**Managed memory is enabled.** Directly re-read evidence:

- `configure.wrf:164,172,187`: default V100 target, `-gpu=cuda12.9,cc70,lineinfo,mem:managed`, and its use by FCOPTIM.
- `arms/build_arm.pbs:27-30` selects NVHPC 25.9 and V100; `:69-91` removes warning suppression and substitutes the recorder without changing the GPU memory option. `arms/README.md` describes that build procedure; it is an earlier procedure record, not proof by itself.
- H full-build `.../rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/logs/compile.log:6794` compiles SW with that option; `:11486` compiles NoahmpGpuDriverMod with it.
- G full-build `.../rrtmg-arm-build.G.5846346.casper-pbs.8UAP0z/logs/compile.log:6805` compiles SW with the same option. Full paths, command excerpts and log hashes are preserved in `source_evidence.json`.
- Controlled-relink `.../rrtmg-g2-relink.oyk954qv/logs/G.execve.log:1` records the link to the R5 G binary with that option. This is a log read, not a link re-executed here.

The build applies managed mode broadly to compiled dynamic Fortran allocations;
it does not imply every byte of the binary is managed (explicit device buffers,
static storage and runtime contexts also exist). NVHPC 25.9 documents dynamic
allocation substitution in [Managed Memory Mode](https://docs.nvidia.com/hpc-sdk/archive/25.9/compilers/hpc-compilers-user-guide/index.html#managed-memory-mode).
C's own source comments at `phys/module_ra_rrtmg_sw.F:12327` and `:12061-12063`
explicitly describe managed heap staging and resident-page interpretation.

The reviewed measurement is **the maximum sampled `nvidia-smi`
`memory.used` (MiB) on each rank's observed GPU UUID, from launch through the
post-exit boundary sample**, with a target 0.5-second cadence. This is operational
framebuffer occupancy, including resident managed pages, explicit device memory,
contexts and other framebuffer consumers. It is not the sum of managed virtual
allocations, not a cudaMalloc ledger, and not an exact continuous-time maximum.
Managed pages may be on the host at a given sample and migrate later. NVIDIA
identifies these counters as framebuffer memory in its
[nvidia-smi documentation](https://docs.nvidia.com/deploy/nvidia-smi/index.html#fb-memory-usage).

A separate PID-matched `used_gpu_memory` peak is reported per rank as **process
accounting**, alongside the total of the assigned GPU. These are deliberately
separate fields: process accounting can omit or differently attribute managed
pages and need not add up to board memory. No unavailable value is converted to
zero. A true per-rank managed-allocation peak is not claimed.

H and G use the preserved hash-gated R5 pair and identical shared ideal output.
H is the baseline with Noah-MP already present. The measured signed difference is
`G-H` for each matched GPU/rank and for the largest assigned-GPU peak. It estimates
ABC23-associated observed occupancy on this fixture. It cannot uniquely measure
stage C: A/B/C all differ between arms, H also transiently allocates the staging
arrays, peak times can differ, and managed migration/allocator caching changes
what is resident. No subtraction of the source ledger or earlier Noah-MP ~366 MB
is substituted for measurement. The retained H build source was independently
parsed here: its 91 allocation names/shapes equal G's, with allocation at
`.../rrtmg-arm-build.H.5846345.casper-pbs.sxtXTl/tree/phys/module_ra_rrtmg_sw.F:12362`
and end-of-call release at `:13702`; its full path/hash is in source_evidence.json.
The results review further distinguishes 75 explicitly deallocated arrays there
from 16 local non-SAVE allocatables (`:12065-12068`) implicitly released at
subroutine return (`:13713`): all 91 have per-call lifetimes.
That ~366 MB value is only the plan's earlier
expectation, not a number remeasured or independently re-derived here.

**Requirement 2 is closed for the measured combo fixture**, with the reviewed
results, environment/binary pins and raw-series derivation in
[R6_RESULTS.md](R6_RESULTS.md). Job `5848760.casper-pbs` completed both arms on
`casper28` with rc=0, success_complete_wrf=true, partial=false,
contaminated=false and measurement_usable=true; retained scheduler samples show
one distinct job and the process queries show no foreign PID on assigned GPUs.
H's busiest-card peak is 10731 MiB (32.75% of 32768 MiB); G's is 4971 MiB
(15.17%). These also hold on rank 0's same assigned GPU, giving G-H=-5760 MiB;
the other rank deltas are -5632, -5632 and -5634 MiB. Shipped arm G is the
relevant persistent configuration, with lower observed occupancy on every card.

This is the opposite direction from the plan's +161.097 MiB additive expectation,
not merely a smaller increase. H's per-call allocation/free churn accompanies a
nondecreasing series until teardown; G retains the arrays and plateaus. The
fixture's `radt=0,time_step=1` gives STEPRA=1 (`r0/target_pin.json:68-72`;
`phys/module_physics_init.F:2276-2277`), so radiation and H's churn recur every
timestep. Allocator/managed residency is the source-supported interpretation;
this H/G experiment cannot uniquely assign the measured difference to C.

The three limits must travel with the result: every process counter peaks at
608 MiB, so its reported `process_accounted_peak_delta_mib=0.0` is blind to the
whole-card difference and must not be read as equal memory use; n=1 per arm
provides no repeat span or uncertainty estimate on 5760 MiB; framebuffer
occupancy is not an allocation ledger, and 0.5 s sampling can miss transients.
Observed capacity is comfortable for this fixture in both arms; no larger-grid,
longer-run or all-managed-pages-simultaneously-resident claim follows.
Requirement 3 remains the accepted exposure in section 3; the universal guard
claim remains unproven. The memory measurement does not repair that guard.

## 6. Rechecked inputs and discrepancies

The three preserved binary hashes were recomputed by the successful dry run and
match the supplied values and `arms/binaries/SHA256SUMS` exactly. The 91-array
count, 398-slot byte count, branch/HEAD, combo geometry and use of managed memory
were rechecked as described above. No numerical/binary discrepancy was found.
The guard's optional slope/topographic clauses need the qualification stated in
section 3; the current-id check must not be described as a global C-domain guard.

The unsafe binder is `WRFROOT/../phase0/gpu_bind.sh:2`: it overwrites visibility
with the local rank. No file named gpu_bind.sh was found under WRFROOT itself;
the sibling phase0 copy is the one referenced by `README.GPU.md:118-124` and was
read directly. The correct binder is
`diagnostics/noahmp_port/gpu_bind_pbs.sh:7-25`: it respects existing visibility,
and preserves the scheduler view unchanged when that variable is absent.
The accidental sharing mechanism is apparent from these scripts; this task did
not repeat a two-job sharing experiment.

`r5/run_r5.pbs` itself invokes Python, not a binder. Its runner defines the correct
binder at `r5/run_r5.py:18` and launches `mpiexec -n <ranks> <binder> <exe>` at
`:183-185`. R6 retains that binding position and adds a Python wrapper after the
binder to record the rank PID, then execs the binary without changing the PID.
It does not invent a GPU list when CUDA_VISIBLE_DEVICES is absent; it requires
four distinct observed rank/UUID mappings to accept the measurement.

**STALE EARLIER DOCUMENT:** `r5/README.md` says NVCOMPILER_ACC_NOTIFY=0; the actual
`r5/run_r5.pbs:22` sets 1 for launch-count evidence, consistent with R5_RESULTS.md.
R6 explicitly sets 0 to avoid a per-launch trace. Existing R5 files were not edited.
