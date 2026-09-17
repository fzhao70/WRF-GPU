# YSU GPU workspace implementation plan

Date: 2026-09-15. Status: **plan only; no model source edits, builds, or jobs
are part of preparing this document.**

**Amended 2026-09-15 after review: a mandatory discrimination gate (P0.5) was
inserted as section 1A. The original plan committed to the arena implementation
before any measurement established that allocation dominates the 17.64 s. P0.5
tests that cheaply and can cancel the arena work outright.**

Scope confirmed by the user: recommendations **1–4** in
[PORT_REVIEW.md](PORT_REVIEW.md), with recommendation **5 conditional**.

The recommended first change is bounded, reusable storage outside the GPU
kernel. Keep one GPU thread per horizontal column, the physics expressions,
and the sequential vertical solves for the initial comparison. Increasing the
device heap is not the recommended performance fix: the completed 1, 2, and
4 GiB trials did not show a useful speedup.

Removing per-column `malloc/free` means changing **where and how often storage
is allocated and released**. It does not mean retaining a new allocation on
every call, deleting every free, or putting all temporary arrays in registers
or shared memory.

## 1. Evidence, baseline, and boundaries

The [completed investigation](RESULTS.md) establishes:

| Observation | Consequence for this plan |
|---|---|
| Unprofiled 1 GiB baseline: 19.75549 s/step; 2 and 4 GiB did not improve it | Keep the 1 GiB heap setting fixed for the initial implementation comparison. No further heap sweep is needed. |
| Separate trace: YSU averages 17.64314 s after warmup | YSU is the first optimization target. This is a profiled kernel measurement, separate from the unprofiled step measurement. |
| 57 entry allocation sites; 62 static allocation/free sites in the compiled column function; another pair in the separately emitted scalar solver | Remove automatic scratch throughout the reachable YSU device call graph, including solver scratch. Static site counts are not measured allocator seconds. |
| 255 registers/thread; 1,808-byte stack; 123 blocks of 128 threads | Record these resources for every variant. Do not assume removing allocations also fixes register pressure. |
| `ncu` 2025.2.0 is installed, but its actual attempt returned `ERR_NVGPUCTRPERM` | Counter collection is conditional on access becoming available. Static inspection, numerical tests, and timing can proceed independently. |

The frozen executable is `phase13_real_case_1/bin/wrf.exe`, also preserved under
this investigation's `frozen/` directory. SHA-256:

```text
954c2877092b30c2893481f7af08ea8043519fb0a47cddfda257c8c4bf1707ea
```

Build the first source variant in an isolated copy of the frozen case build,
`phase13_real_case_1/build/WRFV4.8.0`, after verifying its source/configuration
manifest. Do not build the causal comparison from the current working tree:
it has other changes, including BC/SST work. Apply only the reviewed YSU,
workspace-lifecycle, build-dependency, and validation changes to that copy.
Retain the original executable, original source files, inputs, run settings,
and all existing evidence. Integrate the winning change into the working tree
as a separate step during implementation.

The current and frozen copies of these two YSU source files match:

| File | SHA-256 |
|---|---|
| `phys/module_bl_ysu.F` | `c760fa31d9d2d8b6217b99304b52ee85d817060b55d08b712be980a08076fb31` |
| `phys/physics_mmm/bl_ysu.F90` | `a392089879a92c22c87684709c045f4c9f0b8659d56ad7b48a9b71f5e6c9d139` |

The first performance target is the measured V100 case: four compute MPI
ranks on four 32 GB V100s, plus one quilting rank. The public WRF YSU wrapper
currently fixes `nmix=0`; its standalone column routine and test-only tracer
wrappers cover additional tracer configurations. BEP uses the existing host
fallback. This plan preserves those distinctions.

## 1A. Gate P0.5: discriminate allocation cost from launch-size limits

**Added by review, 2026-09-15. This gate is mandatory before P1a.**

**Executed 2026-09-16: PROCEED TO P1a.** E2 shows a substantial kernel-time
reduction with zero reachable scratch-allocation calls in the final linked
executable. E1 is near-linear under the predeclared criterion (mildly
superlinear), and the register-cap sweep finds no large reduction. See
[P05_RESULTS.md](P05_RESULTS.md) for all three tables, trial provenance,
counter and numerical limitations, and the disclosed workspace-boundary
violation. The diagnostic hardcoding is not a product; P1a has not been built.
The decision rules below are unchanged. The rationale below records the
evidence available before this execution.

### Why this gate exists

Sections 2-8 commit to building a bounded arena, two new files, new worker
interfaces through a 1,228-line column routine, and initialization/finalization
hooks in `main/module_wrf_top.F`. That is justified only if per-column
allocation is actually a large share of the 17.64 s.

**This plan does not yet contain a measurement that establishes it.** By the
plan's own evidence:

- the 57-entry / 62-static allocation count is a STATIC PTX count, explicitly
  "not a measured runtime count" and "not a time attribution";
- the 1/2/4 GiB heap sweep was null, and the plan correctly states a null
  result "would not show that allocation is cheap";
- `ncu` returned `ERR_NVGPUCTRPERM`, so there is no counter evidence dividing
  the 17.64 s among allocation, memory stalls, registers, and arithmetic.

The same document records a COMPETING explanation of comparable strength: the
launch is 123 blocks x 128 threads = 492 warps against a 5,120-warp hardware
capacity, i.e. about 9.6% of the GPU's warp slots, at 255 registers/thread.
If the kernel is limited by having almost no resident parallelism rather than
by allocator contention, the arena is the wrong target and recommendation 5
(decomposition) becomes the priority instead.

Building P1a/P1b first would spend the largest irreversible effort in the plan
before the hypothesis is tested. P0.5 tests it cheaply and reversibly.

### P0.5 experiments (no arena, no interface changes, hours not days)

Run all three against the frozen baseline executable and source, same node,
same 1 GiB heap, using the timing protocol of section 5.4 (24 steps, discard
1-8, measure 9-24) unless noted.

1. **Column-count scaling.** Execute the YSU kernel over 1/4, 1/2 and the full
   tile by restricting only the horizontal loop bounds. Do not change physics,
   layout, or the column routine. Measure YSU kernel time per launch.
   - Per-column allocation cost is proportional to the number of columns, so an
     allocation-bound kernel scales close to LINEARLY with column count.
   - A launch-size/latency-bound kernel at 9.6% warp occupancy scales
     SUBLINEARLY, because the GPU is already underfilled at the full tile.
   - Report time vs columns and the fitted slope. This alone largely separates
     the two hypotheses. Note the output of a partial-tile run is not a valid
     forecast; this variant is for timing attribution only and must be labelled
     as such and never compared numerically against the baseline.

2. **Fixed-size locals probe.** The 171 local array declarations in
   `bl_ysu_col` are automatic BECAUSE their bounds `kts:kte`/`kms:kme` are
   dummy arguments. Build one variant in which the vertical extent is a
   compile-time constant (matching this case's `N=59`, `Nm=60`), so those
   arrays become fixed-size locals and the compiler emits no device
   `malloc`/`free` for them. No arena, no new files, no interface change.
   - Verify with the section 4 method that reachable device allocation calls
     for YSU scratch are actually gone in this probe.
   - If kernel time drops substantially, allocation is confirmed as a dominant
     cost and P1a/P1b are justified as written.
   - If kernel time barely moves, the arena would not have paid, and the plan
     should jump to section 7 (decomposition/occupancy) instead.
   - This probe is a DIAGNOSTIC ONLY and must never be proposed as the product:
     hardcoding the vertical extent breaks every other configuration. It is
     also expected to move register and local-memory usage; record both, and do
     not read its timing as a pure allocator measurement.

3. **Register-pressure sweep.** Rebuild the frozen source with
   `-gpu=maxregcount:N` for two or three values below 255 and measure YSU
   kernel time and achieved block count. Section 4 correctly forbids mixing
   `maxregcount` into the ALLOCATION-AUDIT build; it is nevertheless valid
   here as a pure discrimination diagnostic, provided it is never mixed into
   an audit or headline-timing build and is reported separately.

### P0.5 gate

Record all three results with the same provenance discipline as section 5.4
(node, device identity, executable hash, interleaved ordering, trial spread).
Then:

- **Proceed to P1a as written** if experiment 2 shows a substantial kernel-time
  reduction, or experiment 1 shows near-linear scaling with column count.
- **Do not build the arena** if experiment 2 is close to neutral AND experiment
  1 is clearly sublinear. Record the negative result, keep the frozen baseline,
  and re-scope toward section 7. A negative P0.5 is a successful experiment: it
  saves the entire P1a-P3c effort.
- **If the two experiments disagree**, state the disagreement plainly and do
  not proceed on the more convenient reading. Prefer experiment 2, which
  directly removes the allocations, over experiment 1, which infers from a
  scaling shape that batching effects could also produce.

No speedup magnitude is promised by any of this. P0.5 chooses which of two
expensive programmes to fund; it does not itself optimize anything.

## 2. Memory budget: prevent growth by construction

### 2.1 Inventory and exact payload formula

Before changing declarations, generate a workspace manifest from the source
and check it against the generated-code inventory. Each record must name the
array, kind, actual lower/upper bounds, extent, offset, alignment, initialization
rule, first definition, last use, and any call that aliases or modifies it.
Do not size the pool by multiplying the number of PTX malloc sites by a guessed
array length: inlining and repeated solver calls change that count.

The current source inventory is:

| Component | Required storage per simultaneously executing column |
|---|---|
| Live column locals | 55 vectors of `N` reals, `zq` of `Nm` reals, and `zq_1d` of `N+1` reals |
| Scalar tridiagonal solver | One `aul` vector of `N` reals, reused across sequential calls |
| Wrapper staging | 19 vectors of `N` reals; `p3di_col` of `Nm` reals; two tracer buffers of `N * max(1,nmix)` reals |

Here `N = kte-kts+1`, `Nm = kme-kms+1`, and `r` is the actual bytes per
`real(kind_phys)`. The existing column implementation fixes `kts=kms=1`;
preserve and validate that contract. Do not silently claim support for new
vertical lower bounds. `Nm` must cover the interface at `kte+1`.

The column declares 60 local arrays, but `adm`, `r3`, and `f3` have no uses
beyond their declarations. The remaining 57 account for the live source
inventory. Do not allocate GPU workspace for the three unused declarations.
Preserve the independent CPU reference while making that mechanical change.

The 55 level vectors are:

```text
thx thvx thlix del dza dzq xkzom xkzoh za
xkzh xkzm xkzq f1 f2 r1 r2 ad au cu al zfac rhox2 hgamt2 ad1 adv
wscalek wscalek2 xkzml xkzhl zfacent entfac qcxl qixl
fric tke_ysu el_ysu shear_ysu buoy_ysu
a_u2d a_v2d a_t2d a_q2d a_e2d b_u2d b_v2d b_t2d b_q2d b_e2d
sfk2d vlk2d dlu2d dlg2d
thvx_1d tke_1d dzq_1d
```

Before alignment, the complete controlled payload per column is:

```text
m = max(1, nmix)
B_column_locals = r * (55*N + Nm + N + 1)
B_solver        = r * N
B_wrapper       = r * (19*N + Nm + 2*N*m)
B_per_column    = r * ((76 + 2*m)*N + 2*Nm + 1)
```

For the logged rank-0 tile, `125*125 = 15,625` columns, `N=59`, `Nm=60`,
`nmix=0`, and `r=4`:

| Component | Bytes/column | MiB for 15,625 slots |
|---|---:|---:|
| Column locals | 13,460 | 200.570 |
| Solver `aul` | 236 | 3.517 |
| Wrapper staging, including zero-tracer backing | 5,196 | 77.426 |
| **Total raw payload** | **18,892** | **281.513** |

These are source-derived capacity estimates, not measurements of total VRAM
or a claim about precisely how much memory the old compiler reserves. Use
actual local tile sizes on each rank; do not assume every decomposition is
125 by 125.

For an illustrative aligned column layout, round the size of each vector
block to a multiple of 128 bytes. The case's 80 vector-equivalent blocks each
occupy 256 bytes, giving **20,480 bytes/slot**, or **305.176 MiB** for all
15,625 slots. The final manifest must calculate each block rather than hardcode
80, 59, 60, or a four-byte kind.

Tracer buffers are an important exception to naive padding: while passing
an explicit-shape dummy `(N,nmix)`, the stride between tracers must remain
`N`, not a padded level extent. Align the start and end of the entire tracer
block. A different internal stride requires a corresponding explicit interface
change. Keep valid backing storage for `nmix=0` as the current wrapper does.

### 2.2 Cap, ownership, and batching

Proposed initial policy, to be implemented and logged explicitly:

1. A **512 MiB YSU scratch budget per physical GPU** is a starting configuration,
   not an existing setting or a measured optimum. Allocate only the required
   bytes. For this case, a full-tile arena is approximately 305 MiB with the
   illustrative alignment; allocating all 512 MiB is unnecessary.
2. Divide that budget among compute ranks sharing the GPU. With `R` owners,
   each rank's quota is at most `floor(512 MiB/R)`. Quilting ranks do not own a
   YSU arena. Determine ownership using the established rank/device binding
   and physical device identity, not just a process-local device ordinal.
3. Retain **one arena and one active lease per compute rank** initially. Reuse
   it across timesteps, sequential tiles, and sequential domains. Do not create
   a separate full-size pool per tile, OpenMP thread, domain, or timestep.
4. All persistent YSU scratch blocks, alignment, explicit GPU metadata, and
   debug guards must fit within the quota. Register spills, compiler runtime
   buffers, and other model allocations are additional measured costs; the
   source-level arena cap alone does not bound the entire CUDA context.
5. If a tile needs more slots than fit, process disjoint column batches. For
   the first layout, with `B_fixed` explicitly accounted for:

   ```text
   S = min(Ncolumns, floor((rank_quota - B_fixed) / B_aligned_per_column))
   arena_bytes(S) <= rank_quota
   batches = ceil(Ncolumns / S)
   ```

   Any capacity rounding must be included in `arena_bytes(S)` before allocation.
   Reject unsupported dimensions or a quota that cannot hold even one valid
   column before launching or modifying outputs.
6. Use checked 64-bit arithmetic for products, offsets, and bytes. Validate
   nonnegative tracer counts and legal extents. An empty tile needs neither
   a launch nor an allocation. Enforce limits required by compiler descriptor
   and index representations before narrowing integer kinds.

For the measured tile, these are capacity choices, not measured performance:

| Slots | Raw payload, MiB | Illustrative aligned payload, MiB | Batches |
|---:|---:|---:|---:|
| 15,625 | 281.513 | 305.176 | 1 |
| 8,192 | 147.594 | 160.000 | 2 |
| 4,096 | 73.797 | 80.000 | 4 |
| 2,048 | 36.898 | 40.000 | 8 |
| 1,024 | 18.449 | 20.000 | 16 |

Use the full tile for the first performance comparison so the launch remains
comparable. Use 4,096 slots to exercise the bounded-memory path. Smaller pools
can reduce concurrency and add launches; select them for memory constraints
or demonstrated performance, not because smaller is automatically faster.
Across four GPUs, four roughly 305 MiB arenas are distributed allocations,
not a 1.2 GiB allocation on each GPU.

### 2.3 Allocation backend and total memory accounting

There are three different things to keep separate:

- The existing **CUDA device heap**, from which in-kernel malloc allocates.
- The proposed **YSU arena**, allocated once from the host and reused on the GPU.
- The **compiler/runtime managed-memory allocator**, which can retain larger
  backing blocks than the application currently requests.

The frozen build uses NVHPC 25.9 with `-gpu=...mem:managed`. Its managed
allocation machinery includes a default caching pool. Therefore, a plain
Fortran `allocate` size is not by itself a complete physical-memory budget.
See the [NVHPC memory-pool documentation](https://docs.nvidia.com/hpc-sdk/archive/25.9/compilers/hpc-compilers-user-guide/index.html#memory-pool-allocator).

**Preferred backend:** a small GPU-only host binding that calls
`cudaMallocManaged` explicitly for one flat arena and the matching `cudaFree`
at release. This avoids routing the YSU arena through the compiler's Fortran
allocation pool. Use a thin C binding and `ISO_C_BINDING` pointer view, guarded
by the existing GPU build configuration. Keep its API and error reporting
local to the workspace manager. Do not mix a CUDA allocation with Fortran
`deallocate` or device-side `free`.

Validate this binding in a small compiler/runtime probe before refactoring the
physics: one allocation, explicit pointer/shape passage into an OpenACC kernel,
no duplicate device allocation, correct bounds, and successful synchronized
release. Prove that the selected OpenACC pointer treatment passes the arena
address rather than copying or packing it. Device workers should receive plain
array/base-address arguments and integer layout values; they should not chase
a host module descriptor or an allocatable component of a host derived type.
If a compiler interoperability issue prevents this, resolve the binding before
continuing; do not silently replace it with an unbounded cached allocator.

CUDA documents both the matching release API and the possibility of managed
memory migration/oversubscription. Allocation success is therefore not proof
that the working set fits in VRAM. See the
[CUDA managed-allocation API](https://docs.nvidia.com/cuda/archive/12.9.0/cuda-runtime-api/group__CUDART__MEMORY.html).

Additional admission and verification rules:

- Preserve the existing rank/device mapping and establish the correct device
  on every host thread that launches YSU. Determine compute-rank ownership
  outside the OpenMP tile region; do not introduce an MPI collective inside
  a tile call. Device discovery must not allocate a YSU arena on quilt tasks.
- Account for model arrays, radiation pools, halo buffers, CUDA runtime/stack
  storage, and the retained heap. Start with a proposed **2 GiB free-memory
  reserve per GPU**, checked against full-model high-water measurements; this
  is an initial margin to validate, not a universal guarantee.
- Aggregate the arena quotas and any per-rank CUDA-context/heap costs for ranks
  sharing a GPU. Coordinate the initial free-memory/admission decision across
  those ranks at a safe initialization point. Do not let each rank independently
  spend all memory visible in the same free-memory snapshot.
- Check available memory before growing, but do not treat `cudaMemGetInfo` as
  a reservation or a complete account of future managed-memory residency.
  Validate the complete model through radiation, output, and nest activity.
- Keep large workspace initialization on the GPU. Do not zero or copy the
  entire arena on the CPU each step. Preserve only the per-call initialization
  required by the existing algorithm. Measure first-use migration separately
  from steady-state performance; any later prefetch tuning is a separate change.
- Report requested arena bytes, allocator calls, GPU memory high-water, host
  resident/pinned memory where available, and migration evidence separately.
  No automatic memory oversubscription is an acceptable substitute for batching.

Keep the **1 GiB device-heap setting** for the first comparison because other
device routines may still allocate. Removing YSU's device allocations does
not automatically release that reserved heap. Thus the new arena can initially
increase total reserved memory even while reducing allocation work. A later
whole-application heap audit may justify a smaller heap in a fresh process;
do not conflate that with the YSU change. CUDA describes the heap reservation
as additional to host-side allocations in its
[device-heap documentation](https://docs.nvidia.com/cuda/archive/12.9.0/cuda-c-programming-guide/index.html#heap-memory-allocation).

### 2.4 Lifetime, resizing, and concurrency

The manager's lifecycle is:

```text
unallocated -> acquire -> allocate if needed -> leased
leased -> gather/compute/scatter all batches -> GPU completion -> idle
idle -> reinterpret existing capacity for next shape -> leased
idle -> wait, free old arena, allocate bounded replacement -> leased
idle -> finalize -> free and reset -> unallocated
```

An acquire operation receives actual dimensions, device identity, kind size,
layout version, and quota. It returns capacity, base pointer, and a layout
manifest. Pool contents have no meaning between column calls. Reuse storage,
not old physical values.

Use a single byte-capacity high-water mark, not a cache keyed by every domain
shape. A wide shallow tile followed by a narrow deep tile must not allocate
`maximum-ever-columns * maximum-ever-levels` when no call requires that shape.
Recompute offsets and slot capacity for each shape within the existing arena;
grow only to the largest actual capped byte request encountered. Keep memory
after a smaller request for reuse, within the cap. Shrink when the explicit
budget is reduced or on release, not on every small domain transition.

Before replacing an arena, wait for all its users. Because scratch need not
survive, **free the old arena before allocating the replacement**; avoid a
temporary old-plus-new peak. Clear every associated view and state value so
there is no stale pointer. On allocation failure, reduce capacity and retry
with a bounded sequence before any column outputs have been modified. If no
valid batch fits, return a clear WRF error with requested/quota/free bytes.
Do not silently change physics execution or retry a partially completed tile.

`module_pbl_driver.F` calls YSU inside an OpenMP loop over tiles (currently
around lines 1173–1240). An unprotected module `SAVE` workspace would race.
For the first version, protect acquire, every batch launch, and GPU completion
with one named OpenMP critical region for this rank's YSU workspace. Hold the
lease through completion, not just through allocation or launch. Keep launches
synchronous initially. Other schemes and ranks retain their existing behavior.

This deliberately serializes simultaneous YSU tile submissions sharing one
arena. The measured case uses one tile per rank; test multi-tile correctness
and report any multi-tile performance cost. If later overlap is valuable,
partition the same fixed budget into separately leased ranges and track queue
completion. Do not multiply full pools by the number of queues or threads.

Add an idempotent release hook on WRF finalization after the last physics use
and before runtime/communication teardown. `main/module_wrf_top.F::wrf_finalize`
(around line 2094) provides a concrete integration point, including its
`no_shutdown` path used by embedded execution. Check actual call ordering and
build dependencies before insertion. Release must also support repeated
initialize/run/finalize cycles and a change of device. Do not rely on
`bl_ysu_finalize`: it currently only sets status text and is not established as
a WRF cleanup hook. Inactive/CPU/quilt owners perform a no-op release.

## 3. Recommendation 1: explicit reusable workspace

### 3.0A AMENDMENT (2026-09-16): use the RRTMG scratch-pool mechanism, not a C arena

**This supersedes the `ysu_gpu_memory.c` row of the table below and the explicit-CUDA
parts of section 2.3.**

This project has already solved this exact problem once, in
`phys/module_ra_rrtmg_lw.F` (`rrtmg_lw_alloc_scratch`, and the SW equivalent). That is a
per-slot device scratch pool with grow-on-demand sizing, implemented as MODULE ALLOCATABLES
marked `!$acc declare create`, in pure Fortran. The OpenACC runtime mirrors the device copy
automatically on host allocate/deallocate. There is no C file, no `cudaMalloc`, no device
identity binding and no Makefile C rule.

The RRTMG source carries a warning that directly contradicts the original design here:

> the explicit `!$acc enter data create` that used to follow the allocates was redundant, and
> on the grow-on-demand path -- which batching triggers on the very first radiation call,
> nslot 1 -> nbatch -- it left the device mapping inconsistent. The kernel then died with
> CUDA_ERROR_LAUNCH_FAILED (often invalid pointer dereference).
> **Let declare-create do the mirroring; do not hand-manage it.**

A `ysu_gpu_memory.c` performing explicit host CUDA allocation IS hand-managed device memory,
i.e. the failure mode that cost RRTMG a debugging cycle. `configure.wrf:447` does provide a
`.c.o` rule, so such a file COULD be built; it should not be.

Revised scope for P1a:

| original plan row | revised |
|---|---|
| `phys/ysu_gpu_memory.c` (new C, CUDA binding) | **REMOVED** -- use `!$acc declare create` module allocatables |
| explicit device identity / memory-query binding | **REMOVED** -- the runtime mirrors per device |
| `main/module_wrf_top.F` init/finalize hooks | **LIKELY REMOVED** -- RRTMG sizes from its own `rrtmg_lwinit`; YSU sizes from `ysuinit`. Confirm against the actual call order before relying on it. |
| `phys/module_ysu_gpu_workspace.F` layout/quota/lifecycle | **KEPT**, modelled on `rrtmg_lw_alloc_scratch` |
| 512 MiB quota, rank/GPU division (section 2.2) | **sizing arithmetic KEPT; ownership machinery REMOVED** -- module allocatables are already per-process, so each rank has its own pool by construction |

Two behaviours must be carried across from RRTMG rather than reinvented:

1. The grow-on-demand guard: if already allocated AND the vertical size matches AND the
   existing slot count is sufficient, return without reallocating.
2. Its bug: when growing, EVERY per-slot array must be deallocated together. Omitting the
   per-column scalars broke the grow path. Deallocate and reallocate the whole set.

Sections 2.1 (payload formula), 2.2 (batching arithmetic), 2.4 (lifetime/resize), 3.2-3.5
(physics preservation) and 4-8 are unaffected.

### 3.1 Planned file responsibilities

Names of new files and routines below are proposals, not existing interfaces.

| File | Planned responsibility |
|---|---|
| `phys/module_ysu_gpu_workspace.F` (new) | Checked layout calculation, quota, one arena owner, acquire/release/resize, bounded slot count, memory accounting; GPU build guards and CPU-safe interface as needed |
| `phys/ysu_gpu_memory.c` (new, small) | Explicit host CUDA allocation/release, device identity and memory-query binding, checked API error propagation |
| `phys/physics_mmm/bl_ysu.F90` | Common workspace-taking column/solver workers; preserve CPU adapters and original reference solvers; no device automatic scratch on the new call path |
| `phys/module_bl_ysu.F` | Acquire workspace, batch columns, use arena-backed gather/scatter buffers, invoke the new worker, complete and release the lease |
| `main/module_wrf_top.F` | Quota initialization at a safe point after existing device binding and explicit workspace cleanup in finalization |
| `phys/Makefile`, relevant dependency rules | Correct compilation order, GPU C binding and link dependencies, CPU build guards; no global optimizer/precision changes |
| `phys/ysu_gpu_oracle/` | Preserve references; update structural audits deliberately; add actual GPU workspace, batching, and lifecycle coverage |
| A new diagnostics experiment directory | Isolated variants, manifests, disassembly, timings, numerical comparisons, memory records, and final report |

Before implementation, resolve the exact initialization hook against the
frozen build's device-selection code and compute communicator. Avoid a new
dependency cycle between physics, frame, and main modules. Do not move GPU
initialization into a per-column routine.

### 3.2 Preserve one implementation of the physics

1. Extract the body of `bl_ysu_col` into a workspace-taking worker, for example
   `bl_ysu_col_ws`. Replace its 57 live local arrays with explicit scratch
   dummies. Keep scalar locals, arithmetic expressions, branching, and loop
   order. The first worker uses contiguous vertical vectors.
2. Keep the public CPU entry as a thin adapter that supplies host scratch to
   the common worker. `bl_ysu_run` and the BEP path retain their interfaces and
   numerical behavior. Avoid two independently maintained copies of YSU's
   equations. Audit call sites before changing public exports.
3. Introduce `tridin_ysu_col_ws(...,aul,...)`. The GPU worker calls it directly;
   the CPU adapter may retain its ordinary host automatic vector. Reuse one
   `aul` per column for heat, vapor, cloud liquid, cloud ice, and each tracer
   solve because these calls are sequential. Retain its existing initialization
   on every call.
4. Preserve `tridi2n_col`'s coupled recurrence. It has no corresponding local
   array allocation to replace, but audit its arguments and generated code.
   `get_pblh` also has no local automatic array; its four caller-side staging
   arrays belong in the initial inventory.
5. Ensure no GPU call goes through a CPU adapter that recreates automatic
   arrays. The no-allocation claim applies to the new GPU call graph, not to
   every host wrapper or unrelated WRF routine.

The new explicit scratch arguments may themselves change argument handling,
register usage, or inlining. Measure this rather than assuming improvement.
Keep layout metadata and pointer descriptors small and avoid constructing a
separate device-side descriptor for every array in every column unless the
compiler probe proves the cost and behavior acceptable.

### 3.3 First layout and interfaces

Use one flat arena with a layout equivalent to `work(elements_per_slot,S)`:
each slot contains nonoverlapping, vertically contiguous blocks. For slot `s`,
field `f`, and level offset `q`:

```text
address = arena_base + (s-1)*slot_stride + field_offset(f) + q
```

Pass contiguous block starts to explicit-shape worker dummies using validated
Fortran argument/sequence association. Validate kind, extent, and lower bounds
with the actual compiler. Do not create array-expression actual arguments,
implicit reshapes, or strided sections that require packing. Keep the arena
shared and the slot/index/scalar values private in the OpenACC loop.

Move the 19 wrapper vectors, interface-pressure buffer, and two tracer buffers
into the arena too. Once converted, remove their old GPU private arrays so the
compiler does not reserve a second copy. Audit host automatic `_hv` row buffers
declared in the public wrapper: if the compiler allocates them on entry even
when the GPU branch immediately returns, isolate those declarations in a host
fallback helper. Preserve the CPU/BEP logic and test it. CPU-only builds must
not acquire a CUDA dependency or allocate a GPU arena.

Initially keep the currently generated 128-thread block size and verify it in
the trace. For a full-size arena, the 15,625 columns should retain 123 blocks.
Changing horizontal loop syntax is permissible only with the same column
mapping and verified output; do not change the vertical decomposition here.

### 3.4 Batch execution

Flatten the horizontal tile with `i` varying fastest. With zero-based global
column index `c` and one-based batch slot `s`:

```text
Nx = ite-its+1
for base = 0, S, 2*S, ... < Ncolumns:
    active = min(S, Ncolumns-base)
    GPU parallel loop s = 1..active:
        c = base+s-1
        i = its + mod(c,Nx)
        j = jts + c/Nx       # integer division
        gather this column into slot s
        initialize the same per-call scratch as before
        call the workspace-taking YSU worker
        scatter this column's outputs
    establish completion before slot reuse
```

Every concurrent column has a unique slot. Do not map an unrestricted GPU
launch onto `thread_id modulo S`; that would let live columns overwrite each
other. The last partial batch must not access inactive slots or write halo
columns. Keep gather, compute, and scatter in one kernel for the first variant;
host batching is a capacity mechanism, not recommendation 5's physics splitting.

### 3.5 Numerical contracts that must remain explicit

- Preserve the `kte+1` pressure interface during gather and the `Nm` allocation.
- Preserve `cl(kts+1:kte+1)` in the scalar solver: passing the caller's
  `al(kts:kte)` means callee `cl(k+1)` corresponds to caller `al(k)`.
- Preserve forward elimination and backward substitution order and the
  initialization at the terminal level.
- Initialize disabled cloud-tendency buffers to **positive zero on every
  column call**, as the current wrapper does. A reused buffer is not initially
  zero and may hold values from another tile or cloud-flag combination.
- Preserve zero BEP placeholders, optional-presence flags, topographic defaults,
  flux initialization, and tracer backing/extent semantics. Do not infer that
  the fourteen BEP-related local vectors are dead merely because this GPU
  path uses `flag_bep=.false.`; their fallback values still enter the equations.
- Preserve the current `NEED_B4B_DURING_CCPP_TESTING` path and its paired
  multiplication/division involving `pi3d`; do not algebraically cancel them.
- Preserve halos, exact output extents, statuses, and the unchanged host BEP
  path. Valid lower-bound offsets in horizontal memory must work.
- Keep `au/cu` and `f1/r1` separate. The source explicitly copies these before
  solver calls to avoid duplicate input arguments; sharing them is not a safe
  storage shortcut.

**Recommendation 1 completion:** the new device call path uses the bounded
arena, every column has exclusive storage, CPU/BEP paths still work, fixed-size
calls reuse the allocation, and resize/finalize behavior is tested.

## 4. Recommendation 2: prove allocation removal in generated code

This is a required gate before interpreting speedups. Source declarations and
OpenACC compilation success alone are insufficient.

1. Use NVHPC 25.9, CUDA 12.9, `cc70`, the frozen optimization/kind settings,
   and line information for the V100 comparison. Save full compiler commands
   and diagnostics. Do not mix in fast-math, precision, maximum-register, or
   heap-setting changes.
2. Preserve compiler intermediates and extract PTX/SASS/resource information
   from the **final linked executable**, as well as the relevant objects.
   Inlining, device linking, and renamed kernel line numbers can change the
   result. Record executable and source hashes.
3. Start at the actual YSU kernel and traverse all reachable device routines:
   the new column worker, both solvers, `get_pblh`, and compiler-generated
   helpers. Search direct and indirect allocator symbols/calls, allocation
   failure paths, and compiler packing/allocation helpers. Inspect the call
   graph instead of demanding no `malloc` anywhere in WRF.
4. Required result: **zero reachable device dynamic-allocation/free calls for
   YSU scratch**. Identify every remaining scratch allocation, if any, rather
   than assuming a renamed helper is harmless. Host initialization allocation
   and the final host release are expected.
5. Audit the call boundaries for array packing, copy-in/copy-out, descriptor
   construction, and implicit full-workspace transfers. Search diagnostics,
   PTX/SASS, and runtime allocation/API traces where applicable. Device malloc
   need not appear as a host CUDA API call in Nsight Systems; absence from that
   timeline alone is not proof.
6. Compare kernel registers, stack frame, shared memory, local-memory loads
   and stores, spills, parameter handling, and block dimensions. A nonzero
   stack or spills can remain even after all heap allocations disappear.
   Do not interpret a single `LOCAL:0` field as zero temporary-memory traffic.
7. Check a small workspace-pointer/interface probe and the real optimized
   build. Include single precision, the supported alternate kind in the
   harness, zero tracers, and nonzero test tracers. Different extents or kinds
   can change temporary generation.
8. Repeat this gate after every layout, interface, and lifetime-reuse change.
   Keep an automated report keyed to reachable routines and the workspace
   manifest, not fragile source-line-number-only matches.

**Recommendation 2 completion:** retained disassembly/call-graph evidence proves
the intended path is allocation-free, and all unexpected temporaries or
copies are resolved before measuring a candidate as the intended experiment.

## 5. Recommendation 3: correctness, memory, and performance comparison

### 5.1 Existing tests and how to extend them

Reuse the existing [column oracle](../../phys/ysu_gpu_oracle/README.md) and
[wrapper oracle](../../phys/ysu_gpu_oracle/WRAPPER_README.md), their frozen
references, and their negative controls. Current scripts include
`run_oracle.sh`, `run_mutants.sh`, `run_wrapper_oracle.sh`,
`run_wrapper_mutants.sh`, and `run_stage2.sh`.

The current numerical oracles run on the CPU. `run_stage2.sh` compiles device
code but explicitly runs only host executables. Therefore these tests do not
establish that the new GPU arena, pointer passage, or batching is correct.
Add actual GPU execution with the production memory mode and optimized build
to the existing numerical comparison design.

The current structural audits intentionally hash the old extraction, count
four `routine seq` directives, and inspect the private-array/collapsed-loop
form. Those assertions will need deliberate replacement for the new
architecture. Preserve immutable reference hashes, independent expected output,
arithmetic/order checks, and mutation sensitivity. Do not merely update a hash
or delete assertions to make a changed implementation pass.

The test matrix should include:

| Test | Required observation |
|---|---|
| Existing CPU column/wrapper comparisons and mutants | Same scientific outputs and continued detection of numerical/mapping mistakes; no regression in CPU/BEP behavior |
| New GPU vs frozen GPU column/wrapper output | Exact comparison for the storage-only change on the same GPU/compiler; finite outputs, correct statuses and halos |
| Stable/convective, land/water, clouds on/off independently, topdown on/off, optional inputs present/absent | Exercise initialization and branch-dependent use, not only the real case's dominant branch |
| Zero tracers plus the existing test-only three-tracer wrapper | Correct backing and indexing; production WRF API still has `nmix=0` |
| Full tile, one-slot/short batches, 4,096 slots, and nondivisible final batch | Identical defined outputs; no missing, duplicate, or cross-column writes |
| Nonzero/negative horizontal memory lower bounds and halos | Correct gather/scatter and unchanged untouched storage |
| Several valid vertical extents, including different `Nm`, and supported real kinds | Correct capacity, pressure interface, solver indexing, and alignment; explicitly reject unsupported bounds |
| Two or more OpenMP tiles sharing a rank/device | No races or stale slot reuse, correct thread/device selection, same result as serial tile submission |
| Alternating domain shapes and grow/reuse/release/reinitialize cycles | No stale pointers; capacity follows actual bytes, not independent maxima or number of domains |
| Debug guard regions and deliberately poisoned scratch before calls | No out-of-range writes or reads of unwritten values that affect defined outputs |
| Constrained budget and forced allocation failure in the manager harness | Batching or clean pre-launch failure; no partial tile retry and no quota violation |

Compare every defined YSU output, not just `PBLH`: winds and temperature/moisture
tendencies, exchange coefficients, near-surface outputs, tracer outputs when
enabled in the harness, and branch-specific fields. Keep the wrapper's defined
positive-zero behavior for disabled cloud outputs distinct from undefined
outputs in the old reference. Existing missing-topography smoke coverage must
not be relabeled an exact-reference comparison.

If the frozen CPU and GPU builds legitimately differ, compare new GPU to frozen
GPU and retain the established CPU/GPU characterization separately. For this
storage change, bitwise agreement is the starting acceptance target. If it
fails, locate the first differing operation/column/time and determine whether
the cause is a bug or changed code generation before proposing a numerical
tolerance. Do not widen tolerances automatically.

### 5.2 Memory and lifecycle acceptance

Instrument the manager with constant-size counters and one record per capacity
change: device/rank, dimensions, layout, slot capacity, requested bytes, quota,
allocation/free counts, and high-water bytes. Avoid a growing in-memory log.

Run at least 1,000 small GPU-harness invocations, plus alternating valid shapes
that exercise both reuse and growth. A fixed-shape sequence must have no new
arena allocation after initialization. After reaching the largest tested
byte requirement, shape changes fitting that storage must not grow it.
No timestep, nesting, queue, or tile count may multiply the allocation.

At synchronized release, live YSU arena bytes and owned pointer count must
return to zero. Total `nvidia-smi` memory need not return to zero because the
CUDA context and other WRF/runtime allocations remain; record those separately.
Measure actual memory through a complete model run, including radiation/output
peaks, and reconcile excess above the predicted arena bytes. Investigate
duplicate staging, compiler allocation caches, runtime private arrays, or
migration instead of declaring success from the source-level counter alone.

Use available CUDA memory-checking tools on the small harness where supported;
their availability is not a reason to postpone bounds, canary, ownership, and
output checks. Do not rely on a shared-memory race checker alone to establish
correctness of global scratch ownership.

### 5.3 Full-model numerical checks

Use identical input/restart files and namelist settings from the frozen case.
Compare all common numeric history variables and `Times`, including initial
and final records, at their stored precision. Report field names, dimensions,
finite-value checks, maximum absolute/relative error, RMS error, exact mismatch
counts, and the first differing location/time. Exclude only documented
nonphysical metadata such as provenance text; preserve a list of exclusions.
If a YSU tendency is absent from standard history, validate it in the GPU
wrapper harness or a separate diagnostic build rather than claiming it was
checked from the history files.

First run the short matched case used for timing. Then run the existing longer
YSU validation case for the final candidate, including its available 120-step
comparison, and a restart/continuous-run check if relevant to integration.
The prior longer case had limited convective coverage; the branch-rich column
suite remains necessary. Do not copy a tolerance or claim comprehensive
atmospheric coverage from that earlier result.

### 5.4 Timing protocol and attribution

1. Use matched V100 hardware, four compute ranks/four GPUs plus one quilt rank,
   the frozen toolchain/options, same input, 40-second timestep, MPI binding,
   CPU threads, device mapping, and **1 GiB heap**. Record GPU clocks/device
   identity and node allocation. Keep profiling separate from headline timing.
2. Re-run the frozen baseline in the same allocation as the new candidate.
   Start with **two matched unprofiled runs of each**, interleaving their order
   to reduce drift. Each run advances 24 steps, discards steps 1–8, and measures
   steps 9–24, covering two full radiation cycles. Record startup separately.
3. Report each trial mean, median of trial means, spread, and radiation versus
   nonradiation step timing. If the difference is comparable to run variability,
   add a third matched pair for that unresolved comparison. Do not repeat the
   completed 4 GiB sweep or add another 4 GiB trial.
4. Obtain a short separate Nsight Systems trace for baseline and candidate.
   Report kernel time, host launch/wait costs, whole-step time, memory operations,
   and the maximum rank duration relevant to MPI progress. Rank-0-only traces
   must be labeled as such; they do not establish the slowest rank's behavior.
5. Update the analysis for batching: **sum all YSU batches for each model step,
   tile, and domain**. Do not compare a single new batch with the old full-tile
   kernel. Check launch count against the layout/capacity manifest. Kernel
   names/line suffixes can change after refactoring; discover them explicitly.
6. Report both first-use and steady-state costs. Confirm no arena allocation or
   full arena host/device copy occurs per step. A smaller kernel number is not
   a successful optimization if batching, transfers, or synchronization make
   the whole timestep slower.
7. If counters become accessible, profile a representative warmed-up YSU
   invocation with `ncu`, using only useful sections/metrics supported by the
   installed tool and V100. Collect launch/resource information, achieved
   occupancy/eligible-warps evidence, global/local memory behavior and cache
   efficiency, source/SASS samples where supported, and instruction/pipeline
   behavior. Inspect the baseline allocator code when source/SASS mapping
   permits. Replay and sampling overhead are not production timing.
8. Use step/range selection for a batched kernel. `--launch-skip 8` means eight
   kernel launches, not eight model steps, and becomes wrong when batching or
   nesting changes launch counts. If `ERR_NVGPUCTRPERM` persists, retain the
   existing evidence and omit unsupported counter claims rather than running
   another long empty collection. NVIDIA documents this restriction in its
   [counter-permission guidance](https://developer.nvidia.com/nvidia-development-tools-solutions-err_nvgpuctrperm-permission-issue-performance-counters).

Interpretation: `T_baseline - T_workspace` measures the **net effect of the
workspace refactor**. It includes eliminated allocation work and any changes
to locality, parameter handling, register allocation, or code generation.
The subsequent controlled variants below help identify which additional
changes matter. Neither timing deltas nor overlapping stall percentages are
four independent allocator/memory/register/arithmetic seconds summing to 17.64.
No speedup magnitude is promised before these comparisons.

**Recommendation 3 completion:** correctness and lifecycle gates pass, the
frozen/candidate comparison is reproducible, and a report gives both whole-step
and total YSU time with limits on causal interpretation. A neutral or negative
result remains a valid experiment and does not justify replacing the baseline.

## 6. Recommendation 4: layout and lifetime tuning, one change at a time

Only start tuning from a numerically validated, allocation-free workspace
variant. Keep each variant recoverable with its own source/executable hash.
Use the same memory budget and workload when comparing layouts; if capacity
changes, report it as an additional independent variable.

### 6.1 Make scratch accesses contiguous across neighboring columns

The first layout makes a column contiguous vertically. Neighboring GPU threads
accessing the same level then address different column blocks. Test a
field-major layout in which a field is logically `A(slot,level)` in Fortran,
so adjacent slots have adjacent addresses at a fixed level:

```text
address = field_base + (slot-1) + leading_slots*(level-lower_level)
```

Implementation sequence:

1. Introduce explicit slot-aware worker and solver interfaces, for example
   scratch dummies `(leading_slots,kts:kte)` plus `slot`. Replace `A(k)` by
   `A(slot,k)` mechanically while leaving expressions and vertical loop order
   intact. Handle `zq`, `zq_1d`, shifted solver bounds, and tracer dimensions
   individually from the manifest.
2. First exercise those interfaces with `leading_slots=1`, `slot=1`, and the
   original contiguous per-column blocks. This bridge variant distinguishes
   interface/code-generation effects from the actual memory-layout change.
3. Switch the core scratch fields to field-major storage. Keep full allocated
   leading dimensions for a partial final batch. Passing a cropped
   `pool(1:active,:)` changes contiguity and can require packing.
4. Pass the base of the full field and its leading dimension to the worker;
   do **not** pass `pool(slot,:)` to an old contiguous one-dimensional dummy.
   Propagate stride-aware interfaces through both solvers and `get_pblh` where
   needed. Retain host adapters to the same physics body.
5. The first coalesced variant may leave wrapper gather/scatter buffers
   contiguous per column, with their own documented offsets. Convert those
   buffers separately if profiling indicates it helps. Tracer staging then
   needs an explicit `(leading_slots,N,nmix)` or equivalent stride-aware
   contract; do not reinterpret its old layout silently.
6. Check manifest bytes including slot alignment. For example, rounding 15,625
   slots to a multiple of 32 gives a leading dimension of 15,648; account for
   the extra inactive slots. Recompute capacity to stay within the quota.
7. Repeat generated-code, numerical, memory, and matched-timing checks.
   Compare transaction/cache evidence when counters are available. A visually
   coalesced array declaration is a hypothesis until the compiled accesses
   and performance support it.

### 6.2 Reduce storage and live values only with a proved lifetime map

Build a def/use and live-interval map across every supported branch and callee.
Name each candidate reuse and record why its producer/consumer intervals do
not overlap. Keep this separate from the initial allocation removal.

Concrete starting points:

- The single `aul` buffer reused across sequential solves is already part of
  recommendation 1. Do not allocate one copy per species, tracer, or static
  call site.
- After introducing a stride-aware `get_pblh`, investigate eliminating
  `thvx_1d`, `tke_1d`, `dzq_1d`, and `zq_1d` staging copies by passing the
  existing read-only fields directly. Validate bounds and initialization of
  the final interface. For the current case, removing all four saves
  `r*(4*N+1)` bytes/column, about 14.126 MiB raw across the tile, before any
  alignment change. This is a conditional candidate, not a pre-proved edit.
- Keep coefficient/RHS workspaces whose values overlap during a solver call.
  In particular, retain `au/cu` and `f1/r1` unless a separate, rigorously
  validated interface redesign proves a legal alternative.
- Do not remove BEP-related fallback vectors solely from their names or from
  one run's flags. Specialization would need a separate mathematical and
  branch-coverage justification.
- Shorten scalar/address lifetimes through local scopes or sequential helper
  routines where useful. Keep these in the same kernel and preserve arithmetic
  order. Measure the resulting register/spill changes; source scope alone does
  not guarantee a lower register count.

Do not implement storage reuse by passing overlapping writable actuals to
distinct Fortran dummy arguments and assuming source-level nonoverlap in time
makes aliasing legal. Use a representation and appropriately scoped calls that
satisfy Fortran alias rules, with one well-defined access path to reused storage.
Retest with poisoned scratch and all branch combinations after each reuse.

### 6.3 Tune capacity and launch geometry last within this scope

After choosing a layout, compare the full-tile capacity and one constrained
capacity such as 4,096. Add intermediate capacities only if the tradeoff remains
unresolved. A small pool may improve locality but also starve an already small
launch; report kernel sum, whole-step time, and peak bytes together.

If the compiled resource data suggests launch geometry matters, test a small
justified set of vector lengths, such as 64/128/256, as separate variants.
Do not force a register cap simply to raise an occupancy number: it may cause
spills, and the original launch already has too few total warps to fill the
V100. Retain only changes that improve the measured objective while passing
the numerical and memory gates.

**Recommendation 4 completion:** the selected layout/capacity and any proven
lifetime reductions have a recorded comparison against the simple workspace
version. Reject neutral/regressing complexity. Publish the final manifest,
allocation audit, memory high-water, outputs, and timings.

## 7. Conditional recommendation 5: kernel splitting or new decomposition

Recommendation 5 is not part of the initial implementation. Revisit it only
after recommendations 1–4 have passed their gates and the best variant still
has substantial YSU cost, with evidence pointing to long dependency chains,
spills/register pressure, or underexposed independent work. A register count
alone is insufficient.

If justified, prepare a separate experiment that identifies phase inputs,
outputs, live intermediates, memory/launch overhead, and a performance target.
Possible boundaries include thermodynamic/stability setup, coefficient
construction, sequential solves, and final tendencies/diagnostics, but the
actual dependency graph must determine the boundaries. Keep the same bounded
memory policy and count any inter-kernel arrays and concurrent leases.

Expose independent level calculations only where they are independent.
Warp-per-column execution or a parallel tridiagonal solver is a further
algorithmic experiment with additional floating-point and branch validation.
Do not parallelize recurrence loops by adding a directive.

## 8. Reviewable implementation sequence and stop conditions

| Stage / variant | Deliverable | Gate before continuing |
|---|---|---|
| P0: frozen baseline and inventory | Reproducible build/run manifest, array/lifetime inventory, checked budget calculator | Frozen inputs/settings verified; no unrelated changes included |
| **P0.5: discrimination (section 1A)** | **Column-count scaling, fixed-size-locals probe, register sweep, each with provenance** | **MANDATORY. Proceed to P1a only if the fixed-size-locals probe shows a substantial kernel-time drop, or scaling is near-linear in column count. If both are neutral/sublinear, stop and re-scope to section 7 instead of building the arena.** |
| P1a: workspace infrastructure | Explicit bounded allocation binding, layout manager, ownership/batching/lifecycle harness | Pointer probe, bounds/overflow, rank quota, release/reinitialize and concurrency tests pass |
| P1b: simple workspace physics | Common workers, one `aul`, arena-backed wrapper, CPU/BEP preservation | Numerical oracle/GPU tests and actual device call-graph allocation audit pass |
| P2: integration and measurement | WRF initialization/finalization hooks, full-model comparison, two matched timing pairs and traces | Memory bound holds; whole-step result and numerical report reviewed |
| P3a: interface bridge | Slot-aware interfaces with old contiguous layout | Same outputs and no replacement allocations; resource changes explained |
| P3b: coalesced layout | Field-major core scratch; optional separately tested wrapper conversion | Correct outputs, capped bytes, and measured net benefit |
| P3c: lifetime/capacity tuning | Only proven reuse and justified capacity/vector-length choices | Final correctness, disassembly, lifecycle, longer run and performance checks pass |
| P4: optional split proposal | Dependency/memory plan and evidence for recommendation 5 | Only pursued if residual measurements justify it |

Do not begin P1a until the P0.5 gate in section 1A has been run and recorded.

Stop and fix a candidate before further performance claims if it reintroduces
device allocation, creates hidden packing, violates the memory cap, races
across tiles, changes a defined numerical result without explanation, or fails
CPU/BEP behavior. Preserve the last validated variant. Do not replace the
production baseline with a slower or unvalidated candidate.

The final implementation report should state exactly which variant is proposed,
which arrays were removed/reused, its arena and total measured memory, device
allocation evidence, numerical coverage and any unresolved differences,
unprofiled timestep improvement, total YSU kernel improvement, and whether
recommendation 5 is warranted. Keep all current measured facts separate from
the estimates and proposed defaults in this plan.
