# Static scan of the ported GPU code, 2026-09-16

Two independent static investigations of the post-YSU production binary, plus the verification
Claude ran on top of them. **Nothing here is a timing measurement.** Every cost figure is an
estimate from static evidence, and the documents below are careful to say which is which.

| | scope | detail |
|---|---|---|
| Scan A | device-heap allocation (automatic arrays) | [devalloc_scan_20260916/scan_GQ8zQgdK/REPORT.md](devalloc_scan_20260916/scan_GQ8zQgdK/REPORT.md) |
| Scan B | seven other trap classes | [perftrap_scan_20260916/REPORT.md](perftrap_scan_20260916/REPORT.md) |

Binary under analysis: `phase13_real_case_1/bin_ported/wrf.exe`, sha256
`9d65e0b40d9028e5a3525c11f9d2803ac983d66b0d8d6b15e6f6cb9254cdb250` — all phase-13 ports
including the pooled YSU. Case: 250x250x60 ocean real case, 4xV100, dt=40 s, radt=5 min.

Anchors these scans were weighted against, from the post-YSU measurement (job 5950438):
ordinary step ~0.577 s, radiation step ~5.78 s, three radiation steps = **55.6%** of a 27-step
window.

---

## 1. Headline

**The port is nearly clean of the trap that cost 16x in YSU, and no second trap of that
magnitude was established.**

Across 906 device functions, 5,807 resolved device calls, 1,618 source files and all 184
`routine seq` routines, the whole binary contains **8 device malloc sites**. One of them is
live and material in this configuration; the rest are in schemes this case does not execute.

Scan B checked seven further trap classes and found **no new order-of-magnitude slowdown**, and
explicitly **no previously undocumented trap class** (its T9). That is a negative result, and it
is worth as much as a positive one: it says the remaining work is incremental, not another
16x sitting in plain sight.

---

## 2. Scan A — device-heap allocation

### Positive control: PASSED

`bl_ysu_col` and its launch kernel have **0 direct and 0 reachable** malloc/free sites in the
production binary.

This matters beyond the control itself. The 62/62 -> 0/0 proof for the YSU pool previously came
only from codex's standalone linked harness; it had never been demonstrated in the shipped
`wrf.exe`. **That caveat is now closed.**

### Device routines carrying allocations

| device routine | alloc sites direct/reachable | registers | frame B |
|---|---:|---:|---:|
| `rrtmg_sw_rad_rrtmg_sw_10721_gpu` | 2 / 2 | 255 | 848 |
| `module_sf_noahlsm_sflx_` | 2 / 2 | 201 | 1528 |
| `module_sf_noahdrv_lsm_859_gpu` | 0 / 2 | 201 | 1648 |
| `noahmpgpusoilwatertranspirationmod_soilwatertranspiration_` | 1 / 1 | 172 | 80 |
| `noahmpgpuenergymainmod_energymain_` | 0 / 1 | 255 | 744 |
| `noahmpgpuwatermainmod_watermain_` | 3 / 3 | 255 | 672 |
| `noahmpgpumainmod_noahmpmain_` | 0 / 4 | 28 | 40 |
| `noahmpgpudrivermod_noahmpgpurun_1888_gpu` | 0 / 4 | 255 | 0 |
| **`bl_ysu_bl_ysu_col_`** | **0 / 0** | 254 | 144 |

Counts are distinct static sites without loop multiplicity; caller and callee rows must not be
summed. Reachable free counts equal reachable alloc counts in every row.

**Zero reachable allocations** in RRTMG longwave, WSM6, revised surface layer, slab, and all
445 device bodies attributed to `dyn_em`.

### The one live offender

`vrtqdr_sw`'s `ztdn(klev+1)` at `phys/module_ra_rrtmg_sw.F:9300`. `klev` is a dummy argument, so
this is an automatic array; it is emitted twice through inlining.

Estimated **2 allocations x 112 spectral points per daylit column ~ 3.5 million allocations per
GPU per radiation call** at 15,625 nominal daylit columns. For scale, YSU was ~0.89 million per
launch and cost 17.6 s.

**This is already being worked** in `diagnostics/rrtmg_ztdn_20260916/` (an independent,
profile-driven investigation that arrived at the same routine from the opposite direction).

### Zero-payoff findings, correctly weighted to zero

- classic Noah `TRANSP`/`GX(NROOT)` (`phys/module_sf_noahlsm.F:4544`) — `sf_surface_physics=4`
  selects Noah-MP, so classic Noah never runs.
- Noah-MP `WaterMain` (`GpuWaterMainMod.F90:115,180,193`) and `SoilWaterTranspiration`
  (`GpuSoilWaterTranspirationMod.F90:90`) — array-expression temporaries, not declared
  automatics, and the input is **62,001 water columns with no land columns**.

Scan A flagged that this zero weighting assumes the staged namelist, which the binary alone
cannot establish. On a land case these become real.

---

## 3. Scan B — seven other trap classes

| class | verdict | where | evidence |
|---|---|---|---|
| T1 hidden call temporaries | **NOT FOUND** | LW assumed-shape dummies | recompiled without `-w`, `-Minfo=all`, 51 array-section call sites reviewed |
| T2 recurring explicit allocations | FOUND | `module_mp_wsm6.F:131-141,252,281-285` | 20 alloc/free pairs per rank per step, ~48.4 MB |
| T3 whole-array implicit over-copies | **CANNOT DETERMINE** | `module_sf_sfclayrev.f90:187` | 427 whole-array refs, 155 tied to OPTIONAL dummies; SFCLAY requests six non-OPTIONAL 3-D fields whole for single-level access |
| T4 launch count | FOUND | LW `:14152,15087`, SW `:12669` | 16 LW + up to 32 SW solver launches per radiation call |
| T5 serialisation / no async | FOUND | `module_big_step_utilities_em.F:400,412,424` | physics/dynamics regions have no `async`; only MPI packing uses `async(1)` |
| T6 register spills | FOUND | `rrtmg_lw_..._12690_gpu`, `rrtmg_sw_..._10721_gpu` | both **255 registers**; stacks 2000 B LW / 864 B SW; ptxas confirms spills |
| T7 host sweeps over managed fields | FOUND | `module_physics_addtendc.F:2488,2588,2642`; `module_pbl_driver.F:1042`; `module_em.F:2288,2426` | host volume sweeps on current call paths |
| T8 reductions / atomics | FOUND | `module_big_step_utilities_em.F:2803`; `mp_wsm6_effectRad.F90:133` | CFL reductions ~906k points x3/step; no inner-loop atomic bottleneck |
| **T9 new class** | **NONE ESTABLISHED** | | |

Scan B defines FOUND as *the construct is evidenced; its penalty may be unmeasured*. Its ranked
order, with every entry labelled estimated:

1. radiation register spills — stack x launches proxy: LW 4,000 vs SW 3,456 byte-launches/step
2. surviving host field sweeps — ~921,875 cells/rank, 3.69 MB per field before halos
3. launch/sync overhead — ~6.89 us/kernel historical submission => ~16.5 ms/ordinary step
4. WSM6 allocation churn — **deflated on inspection**: the old trace recorded only nine
   `cuMemAllocManaged` calls total, because NVHPC's pool allocator absorbs them
5. reductions
6. other stack cases — SFCLAY 656 B/launch once per step

---

## 4. Claude's verification

- **Reproduced independently:** `real(kind=rb) :: ztdn(klev+1)` at
  `phys/module_ra_rrtmg_sw.F:9300`, `klev` a dummy argument.
- **Confirmed** `malloc`/`free` appear as device ELF externs in only a handful of cubins, and
  `bl_ysu_col` references none.
- **A method error of my own, recorded because it would mislead anyone repeating this:** my
  first check grepped `cuobjdump -sass` output for the string `malloc` and found zero, which
  looked like it contradicted Scan A. It does not. Device `malloc` is a **call relocation**, not
  literal text in the instruction stream; it is visible via `cuobjdump -elf` externs, which is
  the method Scan A used. Grepping SASS text for allocator names gives a false negative.
- Both scans: deletion check clean, live tree untouched, no GPU jobs submitted.

---

## 5. What Claude would weight differently

**T3 deserves more than "cannot determine."** SFCLAY requesting six full 3-D fields when it
touches a single level is exactly the shape of the whole-array implicit-copy trap this project
has already been bitten by. 427 whole-array references with 155 explained by OPTIONAL-dummy
fallbacks leaves ~270 unexplained. This is directly testable rather than ambiguous: compile the
kernel, read the implicit clauses, and bound the transfer.

**The convergent signal is radiation.** Scan A (bottom-up, from the binary) found `ztdn` at
~3.5M allocations per radiation call. Scan B (top-down, by trap class) independently found LW
and SW pinned at 255 registers with confirmed spills. Two methods, opposite directions, same
55.6% of the step.

---

## 6. What is still unmeasured

Everything above is static. None of it is a time budget. Specifically open:

- current spill cost, migration volume, and physical T3 over-copy volume
- allocator overhead and exact current launch totals
- achievable overlap savings from T5
- the `ztdn` fix's actual payoff — `diagnostics/rrtmg_ztdn_20260916/` will measure it

**The supplied nsys trace predates pooled YSU and cannot answer these**; its kernel split was
92.7% YSU and is obsolete. A fresh profile of `9d65e0b4` is the prerequisite for turning any of
these leads into a decision.

One further open question outranks all of them: **whether 4 V100s are starved on this grid at
all.** The CPU comparison puts 4xV100 at roughly 11 Casper Genoa cores, and the pending 2-GPU
scaling run will show whether halving the device count halves throughput (scaling, so the grid
is simply too small) or barely changes it (starved, so kernel optimisation is the lever).
