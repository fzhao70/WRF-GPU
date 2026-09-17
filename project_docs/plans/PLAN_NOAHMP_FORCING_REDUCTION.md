# Plan: stop copying atmospheric levels Noah-MP never reads

**Track:** Noah-MP wrapper, forcing input boundary
**Status:** planned, not started
**Baseline commit:** `83507e160` (branch `phase11-large_scale_cu_pbl`)
**Source:** item #1 of `GPU_OPTIMIZATION_REVIEW_2026-09-10.md`
**Why it is on the list:** cheap, contained, low risk. **Not** because it is the largest
opportunity — it is unpriced. See §7.

---

## 1. The defect

`phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:534-535` opens

```fortran
do J = jts, jte
do I = its, ite
```

and inside that per-column loop, lines 558-562 and 567 copy **entire vertical columns**:

```fortran
558:    NoahmpIO%DZ8W(I,:,J)               = DZ8W(I,:,J)
559:    NoahmpIO%T_PHY(I,:,J)              = T3D(I,:,J)
560:    NoahmpIO%QV_CURR(I,:,J)            = QV3D(I,:,J)
561:    NoahmpIO%U_PHY(I,:,J)              = U_PHY(I,:,J)
562:    NoahmpIO%V_PHY(I,:,J)              = V_PHY(I,:,J)
567:    NoahmpIO%P8W(I,:,J)                = P8W3D(I,:,J)
```

Two separate problems, and the second is worse than the byte count suggests:

1. **Unused levels.** Nothing in `drivers/wrf` reads any level above 2. See the census in §2.
2. **Worst-case access pattern.** With arrays shaped `(XSTART:XEND, KMS:KME, YSTART:YEND)`,
   the section `X(I,:,J)` for fixed `I,J` is **strided** — consecutive `k` are
   `(ime-ims+1)` elements apart (≈212 elements ≈ 848 B at the R7 shape). So each of the six
   statements walks ~100 separate cache lines spanning ~21 pages, and the whole thing repeats
   for every `I` in the tile. Reducing to level 1 turns each statement into a single element
   whose consecutive-`I` neighbours are contiguous — one cache line per 16 columns instead of
   ~100 lines per column.

Under the build's unconditional `-gpu=mem:managed` (`configure.wrf:168,172,176`), the pages
being touched are managed pages the device may currently own, so this host loop also drives
D2H page migration.

---

## 2. Safety argument: the complete reader census

This is the load-bearing evidence. Every reference to the six arrays in `phys/noahmp/`
was enumerated. In **`drivers/wrf`** — the only driver WRF builds — the complete set of
readers is:

| Reader | Levels read |
| --- | --- |
| `ForcingVarInTransferMod.F90:40-43` (host path) | `T_PHY(I,1,J)`, `U_PHY(I,1,J)`, `V_PHY(I,1,J)`, `QV_CURR(I,1,J)` |
| `ForcingVarInTransferMod.F90:44-45` (host path) | `P8W(I,KTS,J)`, `P8W(I,KTS+1,J)`, `P8W(I,1,J)` |
| `GpuForcingVarInTransferMod.F90:46-51` (GPU path) | identical to the two rows above |
| `ConfigVarInTransferMod.F90:102-103` (host path) | `DZ8W(I,1,J)` |
| `GpuConfigVarInTransferMod.F90:108-109` (GPU path) | `DZ8W(I,1,J)` |
| `NoahmpGpuDriverMod.F90:1255,1438,1531,1651,1693,1699` | `loc`/`lbound`/`ubound` only — identity pinning, no element read |
| `NoahmpGpuDriverMod.F90:2215,2276,2307,2347,2361,2363` | `allocated()` guards only |

**No reader in `drivers/wrf` touches any level other than 1, `KTS`, or `KTS+1`.**
This holds for the GPU path *and* the host fallback/replay path
(`NoahmpDriverMainMod.F90:258-260`), so the change does not need a GPU-path specialization —
it is unconditionally safe in both arms.

The `(:, 2, :)` back-fills at `drivers/erf/NoahmpDriverMainMod.F90:52-56` are in the **erf**
driver, which WRF does not build. Do not touch `drivers/erf`, `drivers/lis`, or
`drivers/hrldas`.

Unread elements retain their init value `undefined_real = -9999.0`
(`phys/noahmp/utility/Machine.F90:22`) — a finite sentinel, not a NaN, so a missed reader
would produce visibly wrong physics rather than a trap. §5 gate G-neg exploits this.

---

## 3. Staged implementation

Three stages, each independently revertible. **Do not combine them** — the point of the
staging is attribution.

### Stage A — reduce the host copy (the whole point; ~8 lines)

In `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90`, replace lines 558-562 and 567 with
level-restricted assignments. Copy exactly the levels §2 proves are read, and no more:

```fortran
    NoahmpIO%DZ8W(I,1,J)               = DZ8W(I,1,J)
    NoahmpIO%T_PHY(I,1,J)              = T3D(I,1,J)
    NoahmpIO%QV_CURR(I,1,J)            = QV3D(I,1,J)
    NoahmpIO%U_PHY(I,1,J)              = U_PHY(I,1,J)
    NoahmpIO%V_PHY(I,1,J)              = V_PHY(I,1,J)
    ...
    NoahmpIO%P8W(I,1,J)                = P8W3D(I,1,J)
    NoahmpIO%P8W(I,NoahmpIO%KTS,J)     = P8W3D(I,NoahmpIO%KTS,J)
    NoahmpIO%P8W(I,NoahmpIO%KTS+1,J)   = P8W3D(I,NoahmpIO%KTS+1,J)
```

**Do not assume `KTS == 1`.** The existing code mixes hardcoded `1` (forcing T/U/V/QV,
config DZ8W) with `NoahmpIO%KTS` (P8W), which only works if they are equal. Add a one-time
runtime assertion at the top of the wrapper:

```fortran
    if (NoahmpIO%KTS /= 1) call wrf_error_fatal( &
      'NoahmpWRFmain: forcing reduction assumes KTS==1; got KTS/=1')
```

Keep the assertion permanently. If it ever fires, the reduction is unsafe and Stage A must
be widened to `min(1,KTS) : KTS+1`.

Leave allocations, `update device` directives, and every other driver untouched in this stage.

### Stage B — narrow the device update (only if §6 says it is a real transfer)

`NoahmpGpuDriverMod.F90:2087` currently issues whole-component updates:

```fortran
    !$acc update device(NoahmpIO%t_phy, NoahmpIO%qv_curr, NoahmpIO%u_phy, NoahmpIO%v_phy)
    !$acc update device(NoahmpIO%p8w, NoahmpIO%dz8w, ...)
```

If §6 measures these as real H2D traffic, narrow them to the read levels. **Beware the
noncontiguous-section trap the review flags:** `update device(NoahmpIO%t_phy(:,1,:))` is a
strided section and NVHPC may lower it to a packed temporary, erasing the benefit. Check
`-Minfo=accel` output and the measured byte count, not the source. If the section lowers
badly, the correct answer is Stage C, not a hand-rolled buffer.

If §6 measures these as no-ops, **skip Stage B entirely** and record that finding.

### Stage C — shrink the allocation (only if Stage B is blocked by section lowering)

Change `GpuIOVarInitMod.F90:71-76` and `NoahmpIOVarInitMod.F90:71-76` (the `drivers/wrf`
copies only) to allocate these six components as `(XSTART:XEND, 1:2, YSTART:YEND)`.
This makes any update trivially cheap and reclaims ~100 MB/rank.

**Expect this to buy little on its own.** Phase 10 track N0 changed allocation bounds and
measured 1.0048x. Stage C is here to unblock Stage B, not as an independent lever.
It also changes the `lbound`/`ubound` recorded by the identity pinning at
`NoahmpGpuDriverMod.F90:1651-1653` etc.; confirm those are consistency checks, not values
compared against a frozen manifest, before proceeding.

---

## 4. Rebuild the baseline first

`main/wrf.exe` has SHA-256 `c04206879c12230b8fc14d184eae7711501ca27b6c29a2db7fe9f4f78a71047b`.
The retained R7 reference `diagnostics/rrtmg_residency_merge/arms/binaries/wrf.exe.G` has
`673cd431df64511db92e5065259c5949e00c3f1828f751e5062b6ee1ab0c8b17`. They differ.

Any A/B against the R7 numbers must first rebuild the control arm from the recorded R7
source and confirm it reproduces the recorded R7 G timings. Measuring the candidate against
the current `main/wrf.exe` measures an unknown delta plus this one.

Both arms must be built with identical flags, on the same node type, and timed on the same
node. `casper25` is a degraded node (~25% slower than peers) and will fake a 25% effect —
check the node ID before attributing anything.

---

## 5. Correctness gates

Run in this order; each must pass before the next.

**G0 — assertion.** `KTS == 1` assertion does not fire on the R7 fixture.

**G1 — byte-identity on the ported path.** Stage A must not change any model output.
Run the R7 combo fixture, control vs candidate, and require bit-identical `wrfout` for every
variable and every record. This is a legitimate literal-identity gate — no arithmetic
changes, no new transcendental, no reordered operation. Anything other than exact equality
means a reader was missed.
Harness: `WRF-GPU/phase0/harness/compare_nc.py` at `--tol-rel 0`.

**G2 — host fallback arm.** Force the host fallback/replay path
(`NoahmpDriverMainMod.F90:258-260`) and repeat G1. The census in §2 says the host path reads
the same levels; G2 proves it rather than trusting the grep.

**G-neg — negative control (mandatory).** The gate is worthless if it cannot see a missed
reader. Temporarily add a seventh statement that copies only level 1 of an array that a
consumer *does* read at a deeper level — or, simpler, revert `P8W` to level 1 only (dropping
`KTS+1`) and confirm G1 **FAILS**. The `-9999.0` sentinel makes this loud. Restore
afterwards. Record the failure output.

**G-audit.** Re-derive the §2 reader census independently — a second pass with a different
search (e.g. compile with `NoahmpIO%T_PHY` renamed and let the compiler enumerate every use
site) rather than the same grep. Every prior incident in this project came from a
plausible-but-wrong evidence chain, not from a failing test.

---

## 6. Measurement protocol

The decisive question is asked **first**, because it determines whether Stages B/C exist:

**M0 — is `!$acc update device` on managed data a real transfer?**
`NoahmpIO%T_PHY` is declared `allocatable` (`NoahmpIOVarType.F90:102`), so under
`-gpu=mem:managed` it lives in managed memory. NVHPC generally ignores data and `update`
directives for managed data, which would make `NoahmpGpuDriverMod.F90:2087` nearly free and
the review's "107.87 MB/rank" **not** a transfer that gets deleted.

Measure it, do not reason about it: run the unmodified R7 fixture under
`NVCOMPILER_ACC_NOTIFY=3` (or nsys with H2D byte counting) and read off the bytes attributed
to those six update lines. Record the number. If it is ~0, the entire benefit of this track
is host-side cache/page behaviour, Stage B is deleted, and the expected saving is smaller
than the review implies.

**M1 — host-side cost of the copy block.** Instrument `NoahmpWRFmainMod.F90:534-570` with a
rank-wise timer, control vs candidate. This is the quantity Stage A actually removes.

**M2 — page migration.** Whole-step host and device page-fault counts, control vs candidate.
This project has a hard finding that UM faults are a whole-heap property, so do not expect
the fault reduction to be proportional to the byte reduction, and do not report a local
fault drop as a saving unless M3 moves.

**M3 — the only number that counts.** Cumulative model time over the same 596-step window
used in the R7 reanalysis (steps 4-599), median of run medians *and* median of run means,
≥4 runs per arm. Report both: the median alone hides the nine radiation-containing steps.

Report M3 as a percentage of the window with the run-to-run spread. A change smaller than
the spread is not a result.

---

## 7. What this track is and is not

It is a small, safe, well-evidenced cleanup. It is **not** established as a large win, and
the plan should not be presented as one.

- The review's 98.83% figure is a **logical payload ratio**, not a measured transfer, and not
  a predicted speedup. The review says so itself; keep saying so.
- The bound on all remaining Noah-MP column work is **1.255x**
  (`1/((1-0.65733)*2.3251)`, Phase 10 Amdahl model). The wrapper sits outside that bound but
  Noah-MP total cannot plausibly dominate a 0.516645 s/step G step whose measured accelerator
  interval is 0.082213 s (15.9%).
- Radiation is a **measured** 31.03% of the R7 window. This track is not competing with that
  on expected value; it is being done because it is an afternoon of work with a clean
  literal-identity gate.

**Falsification:** if M0 says the updates are no-ops and M1 says the copy block is under ~1%
of the step, stop after Stage A, record the finding, and do not proceed to Stages B/C.

---

## 8. Rollback

Stage A is a ~8-line diff in one file with no interface change. `git diff` on
`phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90` is the whole change set.

**`phys/noahmp` is a real git submodule.** Edits inside it are invisible to the parent
repo's `git status`/`git diff` and are lost on a submodule re-clone or update. The existing
port is carried at `patches/noahmp_gpu_port/`. Any change from this plan must be added to
that carrier in the same commit, or it will disappear.

---

## 9. Sequencing against the rest of the project

The branch `phase11-large_scale_cu_pbl` is adding the YSU PBL scheme, and KF-Eta after it.
Both change the physics mix and therefore re-base every denominator in
`GPU_OPTIMIZATION_REVIEW_2026-09-10.md`, including M3 above.

Either run this track now and accept that M3 is a snapshot of the current physics
configuration, or hold it until YSU is merged and price once. Do not run it half-way across
the YSU merge — the control and candidate arms must have identical physics.
