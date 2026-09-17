# Phase 13 plan: sst_skin + the specified-BC host holdout

Branch `phase_13_test_real_case_1_pure_ocean`. Written 2026-09-15.
Case: `WRFV4.8.0/phase13_real_case_1` (250x250x60, 5 km Mercator, all water,
`specified=.true.`, `spec_bdy_width=15`, `sst_update=1`, `sst_skin=1`, 4xV100, 2x2).

## 0. The number that frames everything

Job 5938244 (live, rsl.error.0000, 666 steps done) runs at **~19.0 s/step** for
3.75 M cells. The 400^3 ideal LES runs 64 M cells at 0.2266 s/step. Per cell the
real case is ~1400x slower. That is not a physics-scheme difference; it is a host
holdout that scales with call count, not with cell count.

Therefore: **attribution before porting.** Codex's three-group ordering is a
plausibility ranking. This project's own record says plausibility rankings on GPU
work are wrong often enough to be worthless as a gate: Noah-MP A2 (85 copies moved
to the device) measured **+1.570 %**, a regression; stream benchmarks mispredicted
the *sign* of the GDR halo result; `noahmp-issue-not-the-constraint` removed 37 %
of an instruction stream for 1.7 %. See `wrapper-copy-payoff-depends-on-last-writer`.

## 1. What is actually on the host in this case

### 1a. sst_skin (the requested item)

`phys/module_sf_sstskin.F` (141 lines, one subroutine). Pure point-local:
one `do i / do j` nest, one `if (xland(i,j) >= 1.5)` branch, ~25 local scalars.

- Reads: `glw gsw hfx qfx tsk ust emiss xland`
- Read-modify-writes at the same `(i,j)`: `dtw1 sstsk`
- No cross-point dependence, no halo, no k dimension.
- `skinmax` / `skinmin` are accumulated but the only consumer is a commented-out
  `print`. They are dead. Deleting them from the loop body changes no output and
  removes the only sequential dependence in the nest.
- Loop order is `i` outer / `j` inner (cache-hostile on host, irrelevant here).
  The kernel will be `j` outer / `i` inner to match project convention.

Driver side, `phys/module_surface_driver.F:1876-1903`: the `SST_SKIN` block is a
`DO ij = 1, num_tiles` loop with two elementwise nests bracketing the call
(`TSK=SST`, `TSLB(:,1,:)=SST` before; `TSK=SSTSK` after). Left on the host these
fault back everything the kernel just wrote. This is exactly the SLABSCHEME
situation already solved at `module_surface_driver.F:2681-2726`; mirror it.

At `sst_skin=1` and 100 % water the branch is taken at **every** point, so this
case is its own exercise proof.

### 1b. The specified-BC holdout (Codex's list)

`specified=.true.` means every `open_xs/open_xe/open_ys/open_ye` branch of
`set_physical_bc2d/3d` is live (the `IF( open_xs .or. specified .or. nested )`
guards, `share/module_bc.F` ~line 877 onward). **Only the periodic branches of
those two routines are ported** - the 12 `!$acc` directives in `share/module_bc.F`
(lines 289/300/456/468/618/627/636/645/761/775/959/972) are all inside
`periodicity_x` / `periodicity_y`. For a periodic LES the specified branch is dead;
for this case it is the whole path. That is why the periodic-BC port bought nothing
here.

Call counts, `dyn_em/solve_em.F`:

| Routine | file:line | calls in solve_em | inside `small_steps`? |
| --- | --- | --- | --- |
| `set_physical_bc3d` | share/module_bc.F:659 | 34 | 3 (1681,1689,1697) |
| `set_physical_bc2d` | share/module_bc.F:202 | 8 | 3 (1705,1712,1719) |
| `spec_bdyupdate` | share/module_bc.F:1967 | 6 | 6 (1356,1366,1472,1482,1492,1619) |
| `spec_bdyupdate_ph` | dyn_em/module_bc_em.F:17 | 1 | 1 (1597) |
| `zero_grad_bdy` | share/module_bc.F:2231 | 1 | 1 (1609) |
| `spec_bdy_final` | share/module_bc.F:2078 | 11 | no |
| `flow_dep_bdy` | share/module_bc.F:2347 | 12 | no |
| `relax_bdytend_core` | share/module_bc.F:1233 | 0 (called from module_em) | no |
| `spec_bdytend` | share/module_bc.F:1442 | 0 (called from module_em) | no |
| `mass_weight` | dyn_em/module_bc_em.F:1722 | 0 (4 sites elsewhere) | no |

`small_steps` is `DO iteration = 1, number_of_small_timesteps` inside
`Runge_Kutta_loop: DO rk_step = 1, rk_order`. With rk_order=3 and ~4 acoustic
substeps that is ~12 executions/step, so the small-step group alone is
**~72 `spec_bdyupdate` + 36 `set_physical_bc3d` + 36 `set_physical_bc2d`
host invocations per timestep**, each one touching boundary rows of 3-D managed
arrays that the (fully ported) small-step dycore just wrote on the device.

**This is the one case where the measured project rule predicts a win rather than a
regression.** `wrapper-copy-payoff-depends-on-last-writer`: move a copy to the GPU
when a device kernel was the last writer. `module_small_step_em.F` is ported, so
`u_2 v_2 t_2 mu_2 muts ph_2 w_2` are device-written; the host BC routines then read
and write them; the next substep's kernel faults them forward again. Fault traffic
both ways, 12 times per step, ~150 invocations.

Note `OMP` is **commented out in `configure.wrf`** (lines 129-131) and `numtiles`
is unset, so `DO ij = 1, grid%num_tiles` is a single iteration. No OpenMP/OpenACC
nesting hazard in any of these call sites.

## 2. Numerics: what can and cannot be claimed

`module_sf_sstskin.F` contains live `exp` (line 95), four `sqrt`, and
`**0.75` / `**0.333` (pow). Per `slab-lsm-gpu-port`, a dedicated probe measured the
device libm's `EXP` differing from the host's by up to 2 ULP on 26 % of the
arguments that scheme drives, and `x**y` by 1 ULP, *identically* under normal and
`nofma` codegen. **Host/device bit identity is unreachable for sst_skin and
`-Mnofma` cannot fix it.** The honest claim is two-part:

1. the restructuring is bit-identical **on the host**, under both codegens; and
2. the device result sits inside a **matched 1-ULP perturbation control envelope**
   (the `noahmp-g1-oracle-device-envelope` pattern).

Demanding an exact host-vs-device gate here would be a false gate.

The BC routines are the opposite case: they are pure `+ - * /` and copies
(`spec_bdyupdate` is `field = field + dt*tend`, `zero_grad_bdy` is a copy,
`mass_weight` is a multiply). **Those must be bit-identical host-vs-device**, with
`-Mnofma` + device `nofma` if contraction shows up. Any residual there is a bug,
not a library floor. This asymmetry is the strongest available correctness signal
and the plan leans on it.

## 3. Work plan

### 13A - sst_skin (do now; 2 files)

- **A1** `phys/module_sf_sstskin.F`: delete the dead `skinmax`/`skinmin`
  accumulation; wrap the nest as `!$acc parallel loop gang vector collapse(2)` with
  an explicit `private(...)` list for all ~25 locals. Follow whichever of the two
  project patterns `phys/module_sf_slab.F` uses (inline kernel vs `!$acc routine
  seq` per-column helper) - read it first and match, do not invent a third.
- **A2** `phys/module_surface_driver.F:1876-1903`: the two bracketing nests become
  two `collapse(2)` kernels, mirroring the SLABSCHEME branch. Optional-argument
  status **confirmed** in the declarations: `SSTSK` (:706), `DTW` (:708) and
  `EMISS` (:1162) are `OPTIONAL`; `SST` (:705), `TSLB` (:699), `TSK` and `XLAND`
  are not. So the *pre* nest (`TSK=SST`, `TSLB(:,1,:)=SST`) touches only
  non-optional fields and needs no extra guard, while the *post* nest
  (`TSK=SSTSK`) must sit inside `IF(PRESENT(SSTSK))`. The driver's own SLAB
  comment records why: an absent optional cannot be referenced inside a kernel
  even under a false branch, because the compiler still builds a data clause for
  it. (`EMISS` is already passed unguarded into `sst_skin_update` by the existing
  code - a pre-existing latent issue, not one this port introduces or fixes.)
- **A3** Recompile the two objects **without `-w`** and read `-Minfo=accel` for
  every loop. `wrf-build-w-flag-hides-acc-warnings`: a clean WRF log is not
  evidence the directives are sound. Watch specifically for an implicit whole-array
  `copyin` (`acc-implicit-copyin-whole-array-trap`).

### 13B - attribution (do before writing any BC code)

- **B1** Two 200-step arms on the *same* node, `sst_skin=1` vs `sst_skin=0`, all
  else identical. Prices 13A's ceiling. If it is <1 % the port is still correct and
  still worth committing (it unblocks `sst_skin=1` on the GPU, which is the ask),
  but it is not a performance item and will not be sold as one.
- **B2** Two arms `specified` path instrumented: a run with the boundary routines
  timed by an explicit wall-clock accumulator around each of the ten routines, plus
  a unified-memory fault-attribution run charging GPU/host UM page faults to the
  faulting symbol (the method used for `sfclayrev`: 2355 faults/step, 35.8 % of the
  step, is how that port was justified before it was written).
  **Tooling already exists** - `phase0/fault_attrib.py`, `phase0/fault_rank.py`,
  `phase0/instrument_attrib.py` and `instrument_attrib3.py`. Reuse them; do not
  write a new harness.
- **B3** Output: a table of s/step and faults/step per routine. **The port order is
  then set by that table, not by the priority list.** If Codex's group 1 tops the
  table, Codex's order stands and is now evidence-backed.

**Timing trap that must be fixed before any arm is run:** the case sets
`use_adaptive_time_step=.true.`. `s/step` is then not comparable between arms
because `dt` differs. All timing arms must pin `use_adaptive_time_step=.false.`
with a fixed `time_step`, or compare s/simulated-hour instead.

**Node trap:** `casper25-degraded-node` - it is ~25 % slower than its peers and
fakes a 25 % repeat spread. Record and check the node for every arm. Use
`gpu_bind_pbs.sh`, never `gpu_bind.sh` (`gpu-bind-uuid-collision`).

### 13C - the BC port, in whatever order 13B dictates

Presumed order (Codex's, pending 13B):

- **C1** `spec_bdyupdate`, `spec_bdyupdate_ph`, `zero_grad_bdy`, and the
  `open_*`/`specified` branches of `set_physical_bc2d/3d`. Port as one group: they
  touch the same arrays in the same substep, and splitting the group leaves a host
  reader in the middle that faults everything back, so a partial port can measure
  as a regression for a reason that has nothing to do with the code.
- **C2** `mass_weight` + `relax_bdytend_core` together (same reason: keep the
  intermediate array device-side).
- **C3** `spec_bdytend`, `spec_bdy_final`, `flow_dep_bdy`.

Per-group risks:

- `set_physical_bc2d/3d` are **generic utilities with 182 call sites**. Editing
  their specified branch is a global change. It is also, conveniently, provably
  inert for the periodic LES (that run takes the periodic branch), which gives a
  free null control: the 400^3 case must be **byte-identical** across the change.
- `flow_dep_bdy` branches on the sign of the normal velocity - data-dependent but
  still point-local, so it collapses cleanly.
- `spec_bdy_final` and `spec_bdytend` divide by `mu`; check for a
  guard-against-zero that reorders under vectorisation.
- `share/module_bc.F` is shared code, **not** `phys/physics_mmm`, so edits are
  visible to git (`physics-mmm-is-a-submodule` does not apply here).

## 4. Gates

Per `universal-port-gate`: four gates + one packet, shape fitted to risk.
13A is the lowest-risk port in the project; 13C is not.

- **G1 ORACLE** (isolated, both codegens, mutants must fail).
  - 13A: host pre vs host post bit-identical; device inside a matched 1-ULP control.
    Mutants that must FAIL: drop the `xland` mask; drop the `dtw1` write-back;
    swap the `min(dtc,0.)` / `max(0.,dtw)` clamps; drop `MAX(ust,0.01)`.
  - 13C: **host vs device bit-identical** (see §2). Mutants: shift a boundary index
    by one; drop one of the four sides; drop the `istag` adjustment.
- **G2 BUILD**: one-object arms. Only the edited `.o` files differ; everything else
  byte-identical; link checks.
- **G3 MODEL**: whole-model comparison on `phase13_real_case_1`
  + **null control** (13A: an `sst_skin=0` arm must be byte-identical pre vs post,
    proving the port is inert when off; 13C: the 400^3 periodic LES must be
    byte-identical, proving the specified branch edit cannot reach it)
  + **exercise proof** (all-water, `sst_skin=1` -> branch taken at every point;
    for 13C, a counter proving each ported branch actually executed)
  + **masked-off proof** (a land arm for 13A).
- **G4 AUDIT**: a *different* program re-derives the verdict from pinned artifact
  hashes. Recover the pre-port reference from a **pinned commit, never HEAD**
  (`--reference-commit`), or every "did anything change?" check passes vacuously.
  G4 is the load-bearing gate: on 2026-08-16 nine "exact" whole-model comparisons
  all passed while running on a stale `ideal.exe` fixture, because every arm shared
  the same wrong input. Ordering is not identity; a PBS `afterok` proves B ran after
  A, not that B used A's artifacts.
- **Performance** measured under the G4 interlock, node privacy verified. Never
  gated on.

## 5. Division of labour

Per the user's standing instruction, delegate to Codex where the work is mechanical
and verify every result against the artifacts:

- Codex: inserting the directives and `private` lists; the per-routine wall-clock
  instrumentation harness for 13B; the PBS arm scripts.
- Claude: the plan, the `PRESENT()`/optional-argument analysis, reading
  `-Minfo=accel` for implicit copies, the G1 mutant design, the G4 audit program,
  and every number that ends up in a result doc.

`codex-integrated-campaign-defects` records seven defects from the last integrated
Codex campaign (including a `time_step_sound=4` blowup and a false-positive
`libnvomp` check). Nothing Codex reports is accepted without checking the artifact.

## 6. Immediate next actions

1. 13A-A1/A2/A3 - the sst_skin port and a clean `-Minfo=accel` read. (~2 files)
2. Fix the timing namelist (`use_adaptive_time_step=.false.`).
3. 13B-B1/B2 attribution arms.
4. Only then write 13C, in the order the 13B table dictates.
