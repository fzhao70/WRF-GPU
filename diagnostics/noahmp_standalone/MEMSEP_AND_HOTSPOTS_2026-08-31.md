# Noah-MP standalone: `mem:separate` test and post-SoA hotspot record — 2026-08-31

## Decision

`-gpu=mem:separate` was never tried anywhere in this project before today; it existed only as a
plan (`phase0/PLAN_ELIMINATE_THEN_OVERLAP.md` T2.1, and T2.2 marked "never run"). It has now been
tried four ways. **It does not run**, and independent measurement shows the payoff would have been
a few percent at most. The managed-memory hypothesis is refuted.

The same campaign re-measured where the kernel's time actually goes. **The accepted AoS-era hotspot
ranking is obsolete** and two items still on the optimisation plan target cycles that no longer
exist. A third hypothesis raised by this campaign — that the new top routine is division-bound —
was itself tested and refuted the same day (section 7).

No WRF source was compiled, edited or dispatched. Production dispatch remains disabled.

> **FORWARD POINTER (2026-09-02).** A static SASS instruction-mix measurement of this same accepted
> binary supersedes the *interpretation* of sections 2, 4 and 7 — not their data. The kernel's
> instruction stream is **58.4% integer/address arithmetic and 7.1% fp32 math**, which explains why
> the division test (§7) had to return null and why occupancy (§2, §4.2) cannot be a lever, and
> which resizes §4 item 4 from 20.6% of cycles to **59.3% of static code**. Section 3's routine
> ranking is additionally **not yet trustworthy** (`WaterMain` is 2.20% of static code, not 66%).
> Plan and evidence: `phase0/PLAN_NOAHMP_ACCELERATION.md`,
> `results/sass_mix_2026-09-02/`.

## 1. `mem:separate`: four attempts, three distinct blockers

| attempt | change | result |
|---|---|---|
| 1 | flag flip only, audited `s9_tree` | compiles; `FATAL ERROR: variable in data clause is partially present: column_state(:)` |
| 2 | + four `present(column_state, status, …)` clauses narrowed to `(first_column:last_column)` | past the present table; `CUDA_ERROR_ILLEGAL_ADDRESS` at `noahmp_c6_gpu.F90:241` |
| 3 | + 782 explicit `!$acc enter data create` / `exit data delete` for every SoA component | same fault, same line |
| 4 | + removed the 5 trailing `!$acc update device(<obj>)`; and separately `--stage 5` | same fault; stage 5 moves it to line 232 |

Root causes, in the order they surface:

1. **Present-table violations.** `column_state`/`status` are allocated `0:ncol+1` (guard columns at
   both ends) but only `first_column:last_column` is mapped, while four clauses requested the whole
   array. `mem:managed` never enforces the present table; `mem:separate` does. **Fixed**, and the
   fix is provably neutral — the managed arm re-gated byte-identical to baseline md5
   `d6d92ffb318070873bbe224f5bc9fe5c` in three independent jobs.
2. **SoA components are never device-allocated.** `!$acc declare create(<obj>)` makes the device
   copy at program start with every allocatable component unallocated; `!$acc update device(<obj>)`
   refreshes descriptors but allocates nothing. Under managed the host pointers *are* valid device
   pointers, so this worked. Adding all 782 `enter data create` did not fix it.
3. **The kernel dereferences the `io` parent struct, which is not on the device.** At stage 4
   `use_persistent_io_parent = (stage >= 5)` is false, so `!$acc data copyin(io)` is a no-op and
   only individual `io%` members are mapped — yet `NoahmpC6InitializeColumnConfig(..., io, ...)`
   dereferences the parent. Stage 5 maps the parent and the fault moves to the other branch.

**`mem:separate` is not a flag flip on this harness.** It needs the mapping to be genuinely
correct, which managed memory has been excusing. That is itself worth knowing: the tree carries
latent mapping errors that only strict memory exposes, and any future WRF-side `mem:separate` work
(T2.1) inherits the same class of problem.

### And the payoff is bounded — measured, not assumed

nsys with UM page-fault tracking (job `5777358`, no admin counters needed):

| | 8,192 col | 131,072 col |
|---|---:|---:|
| GPU page faults, whole run | 5,084 | 18,286 |
| CPU page faults | 708 | 5,889 |
| HtoD / DtoH migration | 177 / 63 MB | 1,511 / 690 MB |
| fused kernel median launch | 15.24 ms | 117.21 ms |
| min / max over 33 launches | 12.93 / 56.34 | 102.52 / **292.39** |

The 1,511 MB is one-time first-touch of the working set and it lands in the **first launch**
(292 ms vs 117 ms median); the harness already discards 3 warm-up steps. Memory operations total
268 ms against 3,994 ms of kernel — 6.3%, overlapped. **Managed memory costs a one-time ~175 ms
and <=14% launch jitter, not a factor of anything.**

## 2. The kernel is not latency-bound and not occupancy-bound

Job `5777338`, 12-point column sweep, SoA build, one node, three repeats (within-point spread
0.6-2.3%). casper25 — a degraded node — so read shape and ratios, never absolute throughput.

| columns | blocks/SM | col-steps/s | warp-col-steps /SM/s | 1-warp latency (Mcyc) |
|---:|---:|---:|---:|---:|
| 4,096 | 1.6 | 512,580 | 200.2 | **11.0** |
| 8,192 | 3.2 | 550,151 | 214.9 | 20.5 |
| 16,384 | 6.4 | 578,192 | 225.9 | 39.1 |
| 24,576 | 9.6 | 634,073 | 247.7 | 53.5 |
| 32,768 | 12.8 | 813,719 | 317.9 | 55.6 |
| 40,960 | 16.0 | 824,199 | 322.0 | 64.3 |
| 65,536 | 25.6 | 997,222 | 389.5 | 53.1 |
| 131,072 | 51.2 | 1,109,492 | 433.4 | 47.8 |
| 196,608 | 76.8 | 1,164,238 | 454.8 | 45.5 |
| 262,144 | 102.4 | 1,179,622 | 460.8 | 44.9 |

Three results:

- **The reproducible 32,768-column dip is gone.** C8 recorded 650,393 -> 484,729 -> 704,458 under
  AoS across two independent jobs. The SoA curve is monotonic over all 12 points. That open item is
  closed: it was an AoS access-pattern artifact.
- **Throughput saturates.** The last three points are 1,109,492 / 1,164,238 / 1,179,622 while
  columns double each time. 131,072 is already ~94% of the ceiling. C8's "the curve has not
  saturated at 131,072" is superseded — there is no batch-size headroom left.
- **Concurrency buys 2.30x for 64x more parallelism.** Per-SM warp throughput goes 200.2 -> 460.8
  as blocks/SM goes 1.6 -> 102.4. Two resident warps already deliver 43% of everything the SM ever
  achieves. A single warp alone on an SM needs 11.0 M cycles per column-step; at the 15-warp
  register ceiling each warp needs ~45 M, 4.1x longer.

That is a **per-SM throughput resource saturated by ~2 warps**, not latency more warps could hide.
It kills the `maxregcount`/occupancy re-sweep as a lever: raising occupancy 15 -> 32 warps cannot
move a curve that is already flat at 102 blocks/SM.

## 3. Where the time actually is

### Level 1 - end-to-end at 131,072 columns (non-profiled run)

| | share |
|---|---:|
| fused physics kernel | **89.3%** |
| host forcing update (harness only; does not exist in WRF) | 6.4% |
| device prepare | 0.5% |
| output update | 0.4% |
| input update | 0.1% |

### Level 2 - inside the kernel

Job `5778190`, one binary, 70 routines / 80 call sites, 3 repeats per size, **7/7 zero-tolerance
comparisons PASS**, all exclusive rows summing exactly to the root with 0 negatives.

| routine | excl% @8,192 | excl% @131,072 | cyc/col-step inflation |
|---|---:|---:|---:|
| `WaterMain` | 65.366 | 63.627 | 1.47x |
| **`SoilWaterTranspiration`** | **2.852** | **15.746** | **8.33x** |
| `EnergyVarInitDefault` | 5.532 | 4.141 | 1.13x |
| `WaterVarInitDefault` | 6.421 | 3.556 | 0.84x |
| `BiochemVarInitDefault` | 2.658 | 2.209 | 1.25x |
| `SurfaceEnergyFluxVegetated` | 1.025 | 1.170 | 1.72x |
| `EnergyMain` (excl) | 1.000 | 1.031 | 1.55x |
| `EnergyVarInTransfer` | 4.095 | 0.687 | 0.25x |
| `NoahmpC6DriverColumn` | 2.277 | 0.595 | 0.39x |
| `SoilWaterMain` | 0.270 | 0.351 | 1.96x |
| `ForcingVarInitDefault` | 0.236 | 0.319 | 2.04x |

Kernel-average inflation from 1 warp/SM to saturation is 1.508x (17.39 M -> 26.22 M root cycles per
column-step).

### The AoS ranking is obsolete

| routine | AoS excl (job `5662449`) | SoA excl (8,192, job `5777596`) |
|---|---:|---:|
| `WaterMain` | 46.899% | **66.832%** |
| `SnowpackHydrology` | **29.752%** | **0.113%** |
| `WaterVarInitDefault` | 1.265% | 5.298% |
| `EnergyVarInTransfer` | 1.936% | 4.813% |
| `EnergyVarInitDefault` | 1.484% | 4.489% |
| `SurfaceEnergyFluxVegetated` | 1.974% | 1.061% |
| `SoilMoistureSolver` | 0.084% | 0.089% |

Total root cycles are unchanged (1.361e12 -> 1.375e12, +1.0%) — as expected at the block-starved
control point — so `SnowpackHydrology`'s cycles **moved into `WaterMain`'s exclusive body**, a 263x
collapse for that routine. `WaterMain`'s own statements are now two thirds of the kernel; its
children are 1.4 percentage points (`SnowWaterMain` 0.534% inclusive, `SoilWaterMain` 0.776%).

## 4. Findings that change the plan

1. **Drop the snow items.** `HOTSPOTS_2026-08-20`'s "scalarize fixed three-snow-layer loops"
   (targeting `SnowpackHydrology` at 29.752%) and "bucket columns by snow class" now target
   0.113%. C8 already refuted the bucketing rationale; this refutes the cycle target too.
2. **Drop the occupancy items.** The `maxregcount` re-sweep and register-relief outlining assume
   more warps help. Measured: 64x more parallelism returns 2.30x, and the curve is flat.
3. **`SoilWaterTranspiration` is the new priority.** 15.7% of the kernel at the realistic column
   count, and the most contention-sensitive routine in the closure by 5.5x. It was a 2.9% footnote
   at the test size, which is why nobody looked at it. The fixture sets `io%iopt_btr = 1`
   (`StandaloneFixtureMod.F90:83`), so the taken branch is Noah — short, branch-free, no
   `pow`/`exp`/`log`. The first hypothesis was that its ~12 IEEE single-precision divisions per
   column-step (compiled under `nofma,noflushz`, hence the SFU reciprocal path plus Newton
   refinement) were the saturated SM-wide unit. **That hypothesis was tested and refuted — see
   section 7.** The routine's cost is real and reproducible; its cause is not division.
4. **State init/transfer is 20.58% of the kernel** at 8,192 columns, across 13 routines
   (`WaterVarInitDefault` 5.298, `EnergyVarInTransfer` 4.813, `EnergyVarInitDefault` 4.489,
   `BiochemVarInitDefault` 2.242, `ForcingVarInTransfer` 1.855, plus 8 smaller). Their per-column
   cycle spread is 2.6% — flat, branchless, pure memory traffic, run every timestep for every
   column, largely writing defaults the physics then overwrites. This is the existing "delete
   defaults proven overwritten before first read" item, now measured.
5. **Two routine classes, from the inflation column.** Routines above the 1.508x average compete
   for the saturated per-SM unit (`SoilWaterTranspiration` 8.33x, `ForcingVarInitDefault` 2.04x,
   `SoilWaterMain` 1.96x, `WaterVarOutTransfer` 1.86x, `ResistanceAboveCanopyMOST` 1.74x,
   `SurfaceEnergyFluxVegetated` 1.72x). Routines below 1.0 are memory-latency-bound and get *better*
   with occupancy (`EnergyVarInTransfer` 0.25x, `NoahmpC6DriverColumn` 0.39x, `WaterVarInitDefault`
   0.84x). Two instruments, same conclusion.

## 5. A framing correction on the CPU comparison

`SOA_CONVERSION_RESULTS_2026-08-30` reports the port as 2.467x slower than "its host node". A
Casper node is 36 cores **and 4 V100s**; one GPU's fair share is 9 cores, not 36. From C8 table 3
against the post-SoA end-to-end number:

| comparison @131,072 | col-steps/s | ratio |
|---|---:|---|
| one V100 (post-SoA) | 997,315 | — |
| 9 CPU threads (its fair share) | 816,989 | **GPU 1.22x faster** |
| 36 CPU threads (whole node) | 2,460,337 | GPU 0.41x |
| 4 V100s, linear, **unmeasured** | ~3,989,000 | 1.62x the node |

The four-GPU measurement is still the highest-value unrun item, because it decides the WRF
integration go/no-go and costs no code risk.

## 6. Jobs and artifacts

| job | what | node | result |
|---|---|---|---|
| `5777338` | 12-point column sweep, SoA | casper25 | 36/36 runs |
| `5777358` | nsys + UM page faults, both memory models | casper24 | managed arms complete |
| `5777357` | `mem:separate` A/B attempt 2 + dual gate | casper25 | managed PASS, separate FAIL |
| `5777596` | routine profile @8,192 | casper29 | 4/4 exact PASS |
| `5777824` | `mem:separate` A/B attempt 3 | casper29 | managed PASS, separate FAIL |
| `5778190` | routine profile @8,192 and @131,072 | casper24 | 7/7 exact PASS |
| `5778202` | `mem:separate` A/B attempt 4 | casper24 | managed PASS, separate FAIL |
| `5778228` | `mem:separate` at stage 5 | casper29 | managed PASS, separate FAIL |
| `5784156` | fast-division diagnostic profile @8,192 and @131,072 | casper25 | 6/6 runs, no gate by design |

Managed arm reproduces the accepted SoA numbers on healthy nodes: kernel 1,116,300 and end-to-end
1,007,500 col-steps/s at 131,072 (job `5777824`, casper29) against the accepted 1,113,964 /
997,315 — within 0.2% / 1.0%.

Scripts: `soa_c10/build_s9_sep{,2}.sh`, `build_s9_profile{,_big}.sh`, `gen_s9sep2_tree.py`,
`run_s9_{scaling,nsys,sep,sep2,sep3,sep5,profile,profile_big,fastdiv}.pbs`. The fast-division
variant lives entirely in `soa_c10/fastdiv_work/` (its own project copy + build; nothing outside
that folder was modified). The accepted pre-patch managed binary is preserved at
`soa_c10/.build_s9/noahmp_c6_gpu.accepted`.

NVHPC 25.9, CUDA 12.9, `cc70,nofma,noflushz`, vector length 32, single precision.

## 7. The division hypothesis, tested and refuted

Section 4 item 3 originally proposed that `SoilWaterTranspiration`'s 8.33x contention inflation
came from IEEE single-precision division (`div.rn.f32`), which `nofma,noflushz` forces nvfortran to
emit, on the grounds that division uses the SFU reciprocal path and SFU is an SM-wide throughput
unit — the class of resource section 2 identifies as saturated by ~2 warps. That was labelled
"consistent with the evidence, not proven". It has now been tested directly. **It is wrong.**

### The manipulation

One diagnostic build (`fastdiv_work/`, a private copy of the CMake project) differing from the
reference profiler in exactly one way: `-gpu=fastmath` applied to
`SoilWaterTranspirationMod.F90` alone, via

    set_source_files_properties(
      "${NOAHMP_SPECIALIZED_TREE}/phys/noahmp/src/SoilWaterTranspirationMod.F90"
      PROPERTIES COMPILE_OPTIONS "-gpu=fastmath")

Everything else — every other source file, every other flag, the generated tree, the profiler
modules — is identical. Numerical output is not bit-identical by design, so no exactness gate was
run; the readout is raw per-event cycles, and both builds share one event catalog, so events are
directly comparable.

Verified in PTX (`cuobjdump -all -ptx`; plain `-ptx` returns only a header because NVHPC stores
PTX in the relocatable fatbin):

| routine | build | `div.rn.f32` | `div.full.f32` |
|---|---|---:|---:|
| `soilwatertranspiration` | reference | 29 | 0 |
| `soilwatertranspiration` | fast div | 4 | 25 |
| `watermain` (control) | reference | 55 | 0 |
| `watermain` (control) | fast div | 55 | 0 |

25 of 29 IEEE divisions (86%) converted; the control is exactly unchanged, confirming the flag
reached that file and only that file. `-gpu=fastmath` yields `div.full.f32` (fast, full-range),
not the cheaper `div.approx.f32`, so the measured effect is a lower bound on what removing
division entirely could give.

### The result (job `5784156`, casper25, 3 repeats per size)

| | reference | fast div |
|---|---:|---:|
| `SoilWaterTranspiration` share @8,192 | 2.860% | 2.770% |
| `SoilWaterTranspiration` share @131,072 | 15.305% | 14.897% |
| **its contention inflation** | **8.07x** | **8.28x** |
| `WaterMain` inflation (control) | 1.47x | 1.50x |
| whole-kernel inflation | 1.508x | 1.540x |
| root cycles per column-step @8,192 | 17,387,391 | 17,972,973 |
| root cycles per column-step @131,072 | 26,224,926 | 27,672,235 |

Halving the instruction count of 86% of the routine's divisions moved its share by less than half a
percentage point and left the 8x inflation entirely intact — it ticked *up*, well inside run-to-run
spread. If division were the saturated resource, both numbers would have fallen visibly.

Two controls show the test had power and was clean: the control routine's inflation is unchanged
(1.47x -> 1.50x) and whole-kernel inflation is unchanged (1.508x -> 1.540x), so nothing else
drifted. The reference numbers here (8.07x, 15.305%) also reproduce the section 3 run (8.33x,
15.746%) taken on a different node, so the effect itself is real and stable — it simply is not
division.

### What remains, and the next test

`SoilWaterTranspiration` is still ~15% of the kernel at the realistic column count and still the
most contention-sensitive routine in the closure by ~5x. With division ruled out, the remaining
candidates in this short branch-free routine are its memory accesses. In the loop
`do IndSoil = 1, NumSoilLayerRoot` it touches six SoA arrays at `(soa_icol_, IndSoil)` plus
`DepthSoilLayer(soa_icol_, NumSoilLayerRoot)`. **`NumSoilLayerRoot` is a per-column runtime value**
(`water_soa%param%NumSoilLayerRoot(soa_icol_)`), so two things follow: that last access is a gather
whenever the value varies across a warp, and the loop trip count is itself warp-divergent.

Next test, same shape as this one: a throwaway build pinning the trip count to a compile-time
constant, then re-measure the inflation. A collapse implicates the divergent trip count / gather;
no change moves suspicion to the strided `(icol, layer)` loads themselves.

### Process note

The build was delegated to codex (authorized by the user), confined to `fastdiv_work/` with
`--sandbox workspace-write`. Confinement held: no files deleted, the original
`c0b_project/CMakeLists.txt` untouched, nothing written outside that folder. **Its verification was
wrong, however** — it reported 0 residual `div.rn.f32` when 4 remain, having scanned only one of the
two matching device functions. The independent re-count is what caught it. Do not accept a codex
self-report as verification.
