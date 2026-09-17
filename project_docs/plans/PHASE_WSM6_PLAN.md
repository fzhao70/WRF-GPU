# WSM6 GPU Port — Preparation & Plan

Prepared 2026-07-19, after the Kessler port. Target: OpenACC GPU port of WSM6
(`mp_physics=6`) for moist LES, reusing the thread-per-column paradigm proven on Kessler.

## Where the code lives
- **Core (port target):** `phys/physics_mmm/mp_wsm6.F90` — **2449 lines**, module `mp_wsm6`.
- **Wrapper (leave as-is):** `phys/module_mp_wsm6.F` (`subroutine wsm6`, ~line 17) loops
  `do j=jts,jte`, packs each j-slab into `(i,k)` work arrays, calls `mp_wsm6_run` per j.
- Driver dispatch: `phys/module_microphysics_driver.F` `CASE (WSM6SCHEME)` line ~2530.

## Structure (good news: same paradigm as Kessler)
- `mp_wsm6_run` (lines 213–1468, ~1255 ln) operates on a **2-D (i,k) slab** (one j already
  sliced by the wrapper). All loops are `do k`/`do i`; **no j index inside**.
- **Fully column-local** — verified no `i±1`/`j` neighbor access anywhere. Thread-per-column
  (gang/vector over `i`, sequential/sweep over `k`) applies directly, exactly like Kessler.
- Sub-step loop `do loop = 1,loops` (line 487) wraps the physics — sequential, fine.
- No `WHERE`, no `allocate` (all scratch is automatic/stack), no I/O or `stop` on the compute
  path, no runtime gamma, **no lookup tables on the prognostic path**.

## Components and porting treatment
| Routine | Lines | Treatment |
|---|---|---|
| `mp_wsm6_init` | 73–189 | host; sets SAVE constants (gamma via `rgmma`). Add device copy of constants after. |
| `mp_wsm6_run` | 213–1468 | main; wrap the `do k`/`do i` blocks as thread-per-column kernels. |
| fused P-term loop | 917–1201 (~285 ln) | **port first** — pure pointwise thread-per-column, ~35 P-arrays. High register pressure but structurally trivial. |
| `slope_wsm6` | 1525–1602 | `do k`/`do i`, column-local → kernelize or `acc routine`. |
| `slope_rain/snow/graup` | 1605–1748 | single-column; called inside nislfv → mark **`!$acc routine seq`**. |
| `nislfv_rain_plm` | 1751–1994 (~243 ln) | **hard** — sedimentation (1 species). See below. |
| `nislfv_rain_plm6` | 1997–2272 (~275 ln) | **hard** — sedimentation (snow+graupel). Same algorithm, 2 species. |
| `refl10cm_wsm6` + `mp_radar` tables | 2275–2444 | **DEFER** — diagnostic radar reflectivity, table-based, off the prognostic path. |

## The hard part: sedimentation (`nislfv_rain_plm*`)
NOT a simple Kessler flux-upstream recurrence — a **box-Lagrangian / PLM semi-Lagrangian remap**
with, per column (inside `i_loop` at 1800):
- a downward diffusivity-limiting **k-recurrence** `do k=km,1,-1` (1851–1856),
- a `go to 100` **terminal-velocity iteration** (bounded, iter=1 as called) (1877–1890),
- monotone PLM reconstruction (1893–1911),
- **variable-trip-count search loops** `find_kb`/`find_kt` (1917–1976) — data-dependent bounds,
- ~20+ private 1-D `(km)`/`(km+1)` scratch arrays per column (dz, ww, qq, wi, zi, za, dza, qa, …),
- array-syntax lines inside the column loop (`precip(:)=0.`, `rql(i,:)=qn(:)`).
Port by making `i_loop` the gang/vector loop; privatize ALL `km`/`km+1` scratch; keep the search
and iteration loops sequential per thread (serial in k, independent across columns). This is the
main effort and validation risk — three sedimentation calls per sub-step (rain+snow+graupel via
plm/plm6 at 635/637, ice via plm at 726).

## Device-residency of module constants (bigger than Kessler)
Lines 45–63: large `save` block set once in `mp_wsm6_init` and read in every kernel
(qc0, qck1, bvtr1-6, g1pbr…g6pbr, pvtr/pvts/pvtg, precr/s/g, pidn0r/s/g, lamdagmax, rslope*max,
pi, xlv1, …). Needs `!$acc declare copyin(...)` on the module, or an `!$acc update device` right
after `mp_wsm6_init`. Analogous to Kessler's handful of PARAMETERs but much larger.

## Other porting notes
- Inline `vrec`/`vsqrt` (from `module_libmassv`, called 506/510 for `denfac`) → `sqrt(den0/den)`
  (the scalar form is already present commented at 497–501).
- Optional args with `present()` (snow/graupel/rainprod2d/… 301–311, tested 472–649) — pass a
  presence flag or ensure allocation; OpenACC device regions need care with optional dummies.
- Intrinsic counts (all fast device intrinsics, no tables): exp ×38, log ×14, sqrt ×32, ** ×58.

## Recommended sequence
1. `mp_wsm6_init` device-constant residency (`declare copyin` of the SAVE block); inline vrec/vsqrt.
2. Fused P-term kernel (917–1201) as thread-per-column — validate rates in isolation.
3. `slope_wsm6` + `slope_rain/snow/graup` (`acc routine seq`).
4. `nislfv_rain_plm` then `nislfv_rain_plm6` — the sedimentation, one at a time, privatizing all
   column scratch; validate each against host (moist-convective case that actually rains).
5. Defer `refl10cm_wsm6` until the prognostic path is validated.

## Effort vs Kessler
Same paradigm, **~10× the volume** (1255-line driver + two 240–275-line sedimentation routines vs
one ~130-line Kessler routine; ~65 slab scratch arrays vs a handful). No new blockers. The
sedimentation remaps dominate effort and risk; everything else is mechanical thread-per-column.
Validation must use a **moist-convective case that actually forms cloud and rain** (a dry/short
run leaves the interesting paths — condensation, autoconversion, fallout — unexercised).
