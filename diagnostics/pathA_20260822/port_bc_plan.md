# Plan — port the periodic BCs in `share/module_bc.F` to OpenACC

Written 2026-08-29. Everything below was read off the live file at
`/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/share/module_bc.F`
(4,689 lines, **0** `!$acc` directives today).

---

## 1. Why

`set_physical_bc2d` / `set_physical_bc3d` wrap periodic boundaries in **host** code.
The trigger is one guard (line 750):

```fortran
IF ( ( ids == ips ) .and. ( ide == ipe ) ) THEN   ! both east and west on-processor
```

When a rank owns a whole direction — layouts `1x1` and `2x1` — this host path runs instead of the
GPU-aware `external/RSL_LITE/period.c`. Under `-gpu=mem:managed` every touch migrates device pages
back to the host. There are **146 `CALL set_physical_bc3d` sites** across `dyn_em/`, hit several
times per timestep.

This is the documented "periodic-BC host holdout" (`WRF-GPU/phase0/PERIODIC_BC_HOST_HOLDOUT.md`,
2026-07-26). It is why the Phase C 1- and 2-GPU points are unusable — see `PHASE_C_RESULTS.md`.

Evidence it is this and not something else:
- Repeat spread 14–19 % at layouts `1x1`/`2x1` vs 2.8–5.3 % at `2x2`/`4x2`.
- July's controlled test, GPUs and work fixed, shape varied: 4 GPUs `2x2` = 0.09217 s/step
  vs `1x4` = 0.43499 s/step.
- Phase C internal check: `s400_g2` gives each GPU **twice** the work of `w200x200_g1`
  yet runs faster per step (2.238 vs 2.373 s). Impossible for a well-behaved code.

---

## 2. Exact edit surface — 4 windows, ~114 lines, 8 loop nests

`symmetry_*` and `open_*` are in the **ELSE branch of the same named IF**, so the file structure is:

```fortran
periodicity_x: IF ( config_flags%periodic_x ) THEN
   ...  <-- PORT THIS
ELSE
   symmetry_xs: ... ; open_xs: ...   <-- DO NOT TOUCH
END IF periodicity_x
```

| routine | block | THEN branch (port) | ELSE begins | DO nests | copies |
|---|---|---|---|---|---|
| `set_physical_bc3d` | `periodicity_x` | **748–777** | 778 | 6 | 2 |
| `set_physical_bc3d` | `periodicity_y` | **945–972** | 973 | 6 | 2 |
| `set_physical_bc2d` | `periodicity_x` | **285–308** | 309 | 4 | 2 |
| `set_physical_bc2d` | `periodicity_y` | **449–475** | 476 | 4 | 2 |

Nothing else in the 4,689-line file changes. Re-derive these line numbers before editing — they
will drift if the file is touched.

Every nest is a pure copy, e.g. (line 753):

```fortran
DO j = MAX(jds,jts-1), MIN(jte+1,jde+jstag)
DO k = kts, k_end
DO i = 0,-(bdyzone-1),-1
  dat(ids+i-1,k,j) = dat(ide+i-1,k,j)
ENDDO ; ENDDO ; ENDDO
```

No reductions, no branches, no thresholds, no arithmetic. This is the easiest class of port in
this project — and unlike `mp_wsm6_effectRad`, it should be **bit-identical**, which gives a
much stronger acceptance test.

---

## 3. Steps

**Step 0 — fixture (do not skip).**
Halo/boundary cells are **not** visible in `wrfout`, so a wrong port can pass every existing check.
Before editing, dump `dat` immediately before and after one `set_physical_bc3d` periodic call from a
running 1-GPU case (temporary write, reverted after). Without this there is no way to prove the port.

**Step 1 — port `set_physical_bc3d`** (748–777, 945–972).
`!$acc parallel loop gang vector collapse(3)` on each nest.
- House style: **no `default(present)`** — no other ported file in this codebase uses it, and under
  `mem:managed` the dummy arg `dat` is not in the present table. (This exact mistake was made and
  reverted during the `effectRad` port.)
- **Collapse all three loops.** The `i` extent is only `bdyzone` (~3); collapsing fewer starves the kernel.

**Step 2 — port `set_physical_bc2d`** (285–308, 449–475), `collapse(2)`.

**Step 3 — build.** GPU arm only for the first check; both arms before any timing, so the arms stay
same-source. `diagnostics/pathA_20260822/build_pathA_arm.pbs` is incremental (`qsub -v ARM=gpu`).
Confirm `-Minfo=accel` names `set_physical_bc3d` / `set_physical_bc2d` and emits "Generating NVIDIA
GPU code". A clean compile alone proves nothing.

**Step 4 — verify, in this order.**
1. Fixture from step 0 matches **bit-for-bit**. It is a copy — anything else is a bug.
2. 30-step run vs the current GPU output: expect **bit-identical**. (Contrast: `effectRad` could
   not be, because it does arithmetic.)
3. Full 600-step run still completes with 0 CFL warnings.

**Step 5 — measure.** Re-run **only** `s400_g1`, `s400_g2`, `w200x200_g1`, `w400x200_g2`, 3 repeats
each = 12 jobs, via `render_perf_pathA.py` + the existing template. The 4- and 8-GPU points are
unaffected and must **not** be re-run — they are already scored.

---

## 4. Risks

| risk | mitigation |
|---|---|
| **Editing the ELSE branch.** `symmetry_*`/`open_*` serve every real-data case, which this campaign never tests. A stray edit breaks configurations silently. | Diff must touch only the 4 windows in §2, and only `!$acc` lines. Check with `diff` after stripping `^!\$acc`. |
| **Halo bugs are invisible** in `wrfout`. | Step 0 fixture is mandatory. |
| Line numbers drift. | Re-derive from the `periodicity_x:` / `ELSE` markers, not the literals above. |
| `bdyzone` is tiny (~3). | `collapse(3)`, never collapse(2) on the 3d nests. |

**Not a risk:** `share/module_bc.F` is a normal git-tracked file, **not** part of the
`phys/physics_mmm` submodule — so no patch-file trap (contrast the `effectRad` port, which had to be
carried as `patches/physics_mmm_wsm6_effectRad_openacc.patch` or be lost).

---

## 5. Effort and value

~1 day: half porting, half rebuild (~65 min) + 12 re-runs.

**Buys:** the 1- and 2-GPU points become quotable, so strong- and weak-scaling curves become
publishable.
**Does not change:** the 4/8-GPU results or the 87.6 % inter-node efficiency — those stand as measured.

**This port is optional.** If only the large-production claim is needed, publish the 4- and 8-GPU
scaling and state that 1–2 GPU points are excluded due to a known host holdout. That is honest and
costs nothing.

---

## 6. Related

- `PHASE_C_RESULTS.md` — the performance numbers this unblocks
- `WRF-GPU/phase0/PERIODIC_BC_HOST_HOLDOUT.md` — the original 2026-07-26 diagnosis
- `external/RSL_LITE/period.c` — the GPU-aware path used when the direction IS decomposed
