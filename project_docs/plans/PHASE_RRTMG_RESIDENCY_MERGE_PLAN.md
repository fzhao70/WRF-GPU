# PHASE RRTMG-MERGE — folding ABC23 residency into the Noah-MP branch

Written 2026-09-07.  Successor to
`WRF-GPU/rrtmg_residency/ABC23_CHANGES_AND_MERGE_READINESS.md` (the candidate's own readiness
review, which this plan does not contradict) and to `RRTMG_RESIDENCY_RESULTS.md` (the measured
stage evidence).

Acceptance procedure is `UNIVERSAL_PORT_GATE.md`, unchanged: four gates and one packet.

**Goal:** one branch whose single binary carries slab LSM + unified Noah + Noah-MP + WSM6 +
RRTMG LW/SW + the periodic-BC port **and** ABC23 residency, gated and measured together.

---

## 0. Verdict in one paragraph

The ABC23 patch applies cleanly to today's HEAD and the merge is a small source operation — three
files, no conflicts.  The work is **not** the merge; it is that **ABC23 and Noah-MP have never
coexisted in a binary, and no fixture in the project can currently test them together.**  The
residency guard does not test the land-surface scheme, so a Noah-MP run will silently engage the
residency path in a configuration nobody has measured.  The single new artifact this phase needs
is a fixture that turns RRTMG *and* Noah-MP on at the same time; everything else is the standard
four-gate chain re-run on a combined base.  G1 can be carried by hash rather than re-run.

---

## 1. Facts established today, with evidence

Every claim here was produced by reading files on disk in this session.

### 1.1 The patch still applies, and the base has not drifted

`ABC23_CHANGES_AND_MERGE_READINESS.md` was reviewed against `86b3def`.  HEAD is now **`74f3829`**
(two commits later: the Noah-MP carrier, then Phase LSM/B).  Re-checked against HEAD:

| source | live hash | matches the doc's "P / inspected main"? |
|---|---|---|
| `phys/module_ra_rrtmg_lw.F` | `3be41414e85f6dc560a1355170d0985852c3a603f708e2179da4de763b050f24` | yes |
| `phys/module_ra_rrtmg_sw.F` | `dbd73e7adeed5fd392fe3cc0ae4c75ad0f17a3a95cfedac8b81fa3f2ce49a7e1` | yes |
| `phys/module_radiation_driver.F` | `d60003d0213f0eb69647284f85edf24bdad396acc7c74269affbd3203aefd518` | yes |

`git apply --check` on
`WRF-GPU/rrtmg_residency/work/abc23_merge_review_20260907/ABC23.patch` passes against HEAD plus
the current working tree.  Neither `86b3def` nor `74f3829` touched any of the three radiation
sources, which is why the doc's compatibility record survives intact.

**Consequence for G1:** the ABC23 sources are byte-for-byte the ones its oracle already validated.
G1 evidence therefore **carries by hash pin**; it does not need re-running (task R4).

### 1.2 The residency guard does not test the land-surface scheme

`WRF-GPU/rrtmg_residency/trees/ABC23/phys/module_radiation_driver.F:1191`:

```fortran
   residency_supported = lw_physics == RRTMG_LWSCHEME .and. &
                         sw_physics == RRTMG_SWSCHEME .and. mp_physics == 6 .and. &
                         icloud == 1 .and. swint_opt == 0 .and. solar_opt_local == 0 .and. &
                         sw_eclipse == 0 .and. icloud_cu == 0 .and. aercu_opt == 0 .and. &
                         aer_opt == 0 .and. id == 1 .and. num_tiles == 1 .and. kts == 1
```

plus `slope_rad`, `topo_shading`, the four `F_Q*` flags and `QI_BL`.  **`sf_surface_physics`
appears nowhere.**  The guard admits Noah-MP exactly as readily as Noah.

Independently, Noah-MP's own predicate (`phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90:95`)
*requires* `sf_surface_physics == 4`, and neither predicate excludes the other.  A namelist with
`mp_physics=6`, `ra_lw_physics=4`, `ra_sw_physics=4`, `icloud=1`, `sf_surface_physics=4` engages
**both** device paths simultaneously.  That configuration has never been built or run.

### 1.3 No existing fixture can test the combination — this is the blocker

| fixture family | `mp_physics` | `ra_lw/sw_physics` | `sf_surface_physics` |
|---|---:|---:|---:|
| RRTMG residency (`rrtmg_residency/perf/.../run_01_P`) | 6 | 4 / 4 | **2** |
| Noah-MP W7 gate fixtures, all 16 (`diagnostics/noahmp_port/w7_gates/model_fixtures/`) | **0** | **0 / 0** | 4 |

The residency campaign ran Noah, not Noah-MP.  Every Noah-MP gate fixture runs with **radiation
and microphysics switched off entirely**, so it cannot reach the residency path at all — and
conversely it means the accepted Noah-MP G3 evidence says nothing about RRTMG interaction.

**Treat the combined fixture as the one new artifact this phase requires.**  It is the same shape
as the mixed-mask fixture gap in `PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md` risk 2, and it must exist
before R5 can mean anything.

### 1.4 What ABC23 actually changes

From the readiness review, unchanged by this plan:

| stage | file | behaviour |
|---|---|---|
| A | `module_ra_rrtmg_lw.F` | eight partial-batch outputs `INTENT(OUT)` -> `INTENT(INOUT)` so later chunks preserve earlier results; the eight output copies move to two GPU kernels |
| B1 | `module_radiation_driver.F` | SW tendency addition, LW/SW accumulated-flux loops, CLDT overlap diagnosis on the GPU under the residency guard |
| B2 + accepted B3 | `module_radiation_driver.F` | condensate backup/restore, work-array init, boundary-layer cloud updates, disabled-eclipse init, ozone time/pressure interpolation to scoped GPU paths |
| C | `module_ra_rrtmg_sw.F` | 91 staging arrays retained between calls; reuses matching geometry; reallocates on horizontal capacity change; **fatal error on vertical-geometry change** |

Cloud-fraction calculation and solar geometry stay on the CPU — their GPU variants failed bitwise
checks under both codegens and were rejected.  No tolerance was widened.  **D is excluded** (no
resolved incremental benefit: +0.025% against a 2.929220 s repeat span).

### 1.5 Stage A is a latent correctness fix, not an active one

`phys/module_ra_rrtmg_lw.F:13694` sets `RRTMG_LW_CHUNK_MAX = 1024` and the chunk is
`min(nbatch, RRTMG_LW_CHUNK_MAX)`; the driver already pre-chunks at `RRTMG_LW_COLMAX = 1024`
(`:13712`).  So `nbatch <= 1024`, there is exactly one chunk per call, and the `INTENT(OUT)`
declarations discard nothing in any configuration shipping today.

**A is insurance against a future `COLMAX` change, not a repair of wrong output you have now.**
Do not merge it on urgency grounds and do not describe it as fixing a live defect.  Its oracle
does exercise three chunks with mutants rejected, so the fix itself is validated.

### 1.6 The measured gain, and what it is attached to

400x400x100, four V100s, one rank per GPU, 2x2, retained WSM6/**Noah**/RRTMG fixture, sequence
`P ABC23 ABC23 P P ABC23 ABC23 P` in one exclusive allocation:

| metric | P | ABC23 | change |
|---|---:|---:|---:|
| median scored time, steps 4-599 | 611.491200 s | 602.196220 s | **-9.294980 s (-1.520%)** |
| median application wall time | 687.961 s | 677.583 s | -1.508% |

Largest within-arm repeat span 7.753870 s, smaller than the 9.294980 s decrease.  **This number is
attached to a tree with no Noah-MP GPU port.**  It must be re-measured on the combined base (R7)
before it is quoted for the merged branch.

---

## 2. Decision: what "merged" means, and the branch topology

Three candidates.

| option | mechanism | verdict |
|---|---|---|
| **A. cherry-pick the three files onto `phase8-rrtmg-sw-inatm` directly** | one commit on the working branch | **Rejected.** Leaves no two-arm base for G2/G3: the arms must differ in exactly the three objects, which requires the pre-merge commit to stay reachable and untouched while the gate runs. |
| **B. integration branch off HEAD, gate there, fast-forward `phase8` when the packet passes** | `git switch -c phase9-rrtmg-residency 74f3829`; ABC23 as one commit; gates run H = `74f3829`, G = the new commit | **Recommended.** Both arms are named commits, G2's "differ in exactly three members" is checkable by construction, and a failed gate costs a branch delete rather than a revert on the mainline. |
| **C. rebase the ABC23 work from its isolated tree** | replay `rrtmg_residency/trees/ABC23` history | **Rejected.** That tree is not a checkout of this repo and its history includes rejected stages (D, the cloud-fraction and solar-geometry variants). The three-file patch is the reviewed artifact; the tree is not. |

**Decision: Option B.**  Branch name `phase9-rrtmg-residency`.  It merges back only when the R8
packet is published.

`main` is not involved.  It sits 68 commits behind at `ee44386` (Phase 3b), and `origin` is
upstream `wrf-model/WRF`, not a fork.  "The most current branch" in this project means
`phase8-rrtmg-sw-inatm`; this phase's output is a fast-forward of it.

---

## 3. Tasks

Ordered by dependency.  Each states what it edits, what proves it, and what blocks it.
R2 and R3 are independent of R1's fixture work and can run concurrently.

### R0 — Freeze the target  *(blocks everything; edits nothing)*

The combined base must be a single named commit, because "HEAD plus some uncommitted files" is not
reproducible and the readiness review's step 1 warns that a bare checkout would have omitted the
then-uncommitted Noah changes.  **That warning is now satisfied** — Phase LSM/B was committed as
`74f3829` — but re-verify rather than assume.

1. Pin `74f3829ece6c97d015453ff36e65d24466b73b28`.  Record `git status --porcelain` and the diff
   hash.
2. Decide, explicitly and in writing, whether any still-uncommitted tracked file belongs in the
   target.  As of this writing the remainder is `README.GPU.md`, `arch/configure.defaults`,
   `phys/module_mp_wsm6.F`, `share/module_bc.F`, `share/output_wrf.F`,
   `run/CAMtr_volume_mixing_ratio`.  The readiness review flags `share/output_wrf.F` and
   `phys/Makefile` as differing from P; `phys/Makefile` is now committed, `output_wrf.F` is not.
   **If `share/output_wrf.F` is meant to be in the merged branch, commit it before R1** — a
   dirty file in the target voids G2's controlled-build premise.
3. Verify the three ABC23 source hashes in §1.1 still match; abort if any moved.

**Proof:** a `target_pin.json` giving HEAD, the tracked-status hash, the tracked-diff hash and the
three source hashes, and a re-run of `git apply --check` recorded in the same file.

### R1 — The combined fixture  *(the new artifact; blocks R5)*

Build `diagnostics/rrtmg_residency_merge/fixtures/combo_2x2` and `combo_1x2`: a configuration that
satisfies **both** predicates at once.

Required namelist, from §1.2:
- `mp_physics = 6`, `ra_lw_physics = 4`, `ra_sw_physics = 4`, `icloud = 1`
- `swint_opt = 0`, `solar_opt = 0`, `sw_eclipse = 0`, `icloud_cu = 0`, `aercu_opt = 0`,
  `aer_opt = 0`, `slope_rad = 0`, `topo_shading = 0`, single domain, `num_tiles = 1`
- `sf_surface_physics = 4`, `num_soil_layers = 4`, snow layers such that `NSOIL + NSNOW == 7`
- the Noah-MP option envelope Noah-MP's predicate enforces — `IOPT_CRS=1`, `IOPT_BTR=1`,
  `IOPT_RUNSRF=3`, `IOPT_RUNSUB=3`, `IOPT_COMPACT=2`, and the rest at
  `NoahmpGpuDriverMod.F90:95`-onward.  Read the predicate; do not copy option values from memory.

Derive it by starting from the residency fixture (`rrtmg_residency/perf/.../run_01_P`, which
already has the radiation half right) and porting in the land-surface half from
`diagnostics/noahmp_port/w7_gates/model_fixtures/fix4_land_2x2`.  The land state that task L0-B
added to `dyn_em/module_initialize_ideal.F` is guarded by `sf_surface_physics == 2` — **check
whether it also fires for `== 4`, and if not, that guard is an R1 edit to a tracked file.**

**Also required in R1**, three more fixtures:
- `null_rad`: `ra_lw_physics = 0`, `ra_sw_physics = 0`, everything else as `combo`.  ABC23's code
  cannot execute; arms must be byte-identical.  This is G3's null control.
- `night`: a configuration in which SW is inactive for the whole run (the readiness review names
  night/inactive-SW coverage as not closed).
- `combo_1x2`: the same physics under a 1x2 decomposition (project rule 4; the review names 1x2
  specifically as an open item).

**Proof:** for each fixture, a recorded run on the H arm showing both `residency_supported` **and**
Noah-MP's `NoahmpGpuCapable` evaluate as intended.  Print both, do not infer them.  A fixture that
silently takes the host path on either side proves nothing — this is exactly how Noah G3 job
5626319 produced 21 failures and a set of **vacuous** `EXACT` rows.

### R2 — Decide the capability interaction  *(design call; blocks R5's interpretation)*

`residency_supported` does not test `sf_surface_physics`.  Choose one, and write the choice down:

- **(a) Validate the combination.**  Leave the guard as it is, and let R5 prove Noah-MP + residency
  agree.  Cheapest if R5 passes; if it fails you are debugging two device paths at once.
- **(b) Narrow the guard.**  Add `sf_surface_physics == 2` to `residency_supported`, shipping ABC23
  only for the configuration it was measured in, and defer Noah-MP coexistence to a later phase.
  Safe, but it means the merged branch cannot use residency and Noah-MP together — which is most
  of the point of merging them.
- **(c) Explicit opt-in.**  A namelist switch that enables all of A/B/C and asserts the full
  supported scope, per the review's step 3.  Note the constraint the review states: **A and C sit
  outside the driver guard**, so a switch must be threaded into `module_ra_rrtmg_lw.F` and
  `module_ra_rrtmg_sw.F` as well — this is not a one-line change.

**Recommendation: (a), with (b) as the documented fallback if R5 fails.**  Do not ship (a) silently
if R5 is skipped; an unguarded untested combination is worse than a narrow guard.

### R3 — G2 controlled build

Per `UNIVERSAL_PORT_GATE.md` §1: one clean full build supplies the immutable archive and the exact
base link command; each arm restores it, replaces **only** its own members, and runs the link
target alone.

- Arms: **H** = `74f3829`, **G** = H + ABC23.
- The arms must differ in exactly **three** archive members:
  `module_ra_rrtmg_lw.o`, `module_ra_rrtmg_sw.o`, `module_radiation_driver.o`.
- Check, do not assume: zero compiles during link, exactly one `ranlib`, zero `ar`, byte-identical
  link command, unchanged archive membership and order.
- **Compare `.text`, not the object** — nvfortran embeds a module-consistency hash derived from
  every `USE`d module's interface, and Noah-MP's 161 new modules are in that graph now.
- Recompile the three changed sources **without `-w`** and require zero `NVFORTRAN-W`.
- The review notes its recorded dependency closures rebuilt multiple objects and that the
  single-member procedure was **not** met.  This task is where that is corrected; if the three
  objects genuinely cannot be swapped alone, record why and treat G2 as FAILED rather than
  redefining it.

### R4 — G1: carry by hash, do not re-run

The three ABC23 sources are byte-identical to the ones the original oracle validated (§1.1).  G1
therefore carries **by pin**, not by repetition:

- Record the three ABC23 post-hashes from the readiness review's §"Source identities" table and
  assert they equal the patched tree's.
- Cite the existing evidence: A's copy oracle and the ozone helpers passed normal/no-FMA direct
  comparisons and rejected their deliberate mutants.
- **State plainly in the packet that G1 was carried, not re-executed, and name the hash equality
  that licenses it.**  A carried gate that does not say so is an audit failure.

If any hash differs — including from an R2(b)/(c) guard edit to `module_radiation_driver.F` — then
G1 does **not** carry for that file and must be re-run for it.  R2 choice (b) or (c) therefore
costs a G1 re-run; choice (a) does not.

### R5 — G3 model, on the combined base

Whole-model runs of both arms on every R1 fixture, compared over **every** output variable and
record.

Required, per the gate and the review's open items:
- *null control*: `null_rad` — arms byte-identical.
- *exercise proof*: `combo_2x2` with both device paths confirmed active, and stated numbers showing
  spatially varying radiative work — not just non-zero.
- *the new interaction*: `combo_2x2` and `combo_1x2` are the first runs in which Noah-MP and ABC23
  residency coexist.  This is the point of the phase.
- *decomposition*: 1x2 as well as 2x2.
- *inactive SW*: the `night` fixture.
- Keep ABC23's incremental exactness criterion.  **No tolerance is widened.**
- `gpu_bind_pbs.sh`, never `gpu_bind.sh`.

Also re-run the retained WSM6/Noah residency fixture (`sf_surface_physics = 2`) on the combined
base, so the configuration the -1.520% was measured in is shown to still hold after Noah-MP
entered the binary.

### R6 — The C workspace lifecycle decision

C retains 91 staging arrays until process exit; its source allocation ledger is 168,922,344 bytes
(161.097 MiB) at `nslot=398, kts=1, kte=99`.  There is no admitted per-domain or concurrent-call
ownership path, and a changed vertical geometry raises a fatal error.

Decide and record:
1. Is process-wide lifetime acceptable for the merged branch's supported scope (single domain,
   `id == 1`, which the guard already enforces)?  If yes, say so explicitly and note that nesting
   and any second domain are out of scope.
2. Measure the *actual* device memory high-water mark of the combined binary.  C's 161 MiB plus
   Noah-MP's ~366 MB per rank (or ~732 MB before the dead-AoS deletion) on a 32 GB V100 should be
   comfortable, but **this has never been measured with both resident**.  Measure it; do not
   reason about it.
3. The fatal-on-vertical-change behaviour must be reachable only through a configuration the guard
   already excludes, or it is a crash waiting for a user.  Verify which.

### R7 — Performance, measured not gated

Protocol as `UNIVERSAL_PORT_GATE.md` §2 and the W8 protocol: interleaved arms in one exclusive
allocation, 3 warmup steps discarded, per-run median, per-arm median of run medians, floor-max
range and repeat span; anything inside the span is "below the repeat floor".

- Two estimands, reported separately:
  1. `combo` (Noah-MP + residency) H vs G — **new, no prior expectation**.
  2. the retained WSM6/Noah fixture H vs G — does **-1.520%** transfer to the combined base?
- Do **not** add the ABC23 and Noah-MP percentages, and do not compare absolute medians across
  jobs.  The review is explicit about this and it has already caused one wrong reading in the
  ABC23/D comparison.
- Record `exec_vnode` per run.  **`casper25` is ~25% slower than its peers and fakes a 25% repeat
  spread.**  Refuse a result from it, and refuse one that mixes nodes.
- Count distinct PBS job IDs on the node for co-tenancy.
- The timing job must refuse to run unless the binaries hash to the ones R5 passed.

### R8 — G4 audit and packet

One `port-result-reference-v1` JSON produced by a **different program** from the one that ran the
experiments, each stage pinning the previous stage's artifact hashes.

Must record honestly:
- that G1 was **carried by hash**, not re-executed, and the hash equality licensing it;
- the R2 decision and its consequences;
- the R6 lifecycle decision and the measured memory high-water mark;
- every arm binary hash, job id, log hash and verbatim terminal literal.

**Do not round a characterised residual up to PASS.**  The Noah-MP packet records overall FAILED
for three characterised residuals and is the better model to follow than a packet that reports a
clean sweep.

### R9 — Merge and carrier hygiene

1. Fast-forward `phase8-rrtmg-sw-inatm` to `phase9-rrtmg-residency`.
2. `phys/noahmp` is a **real submodule** — nothing under it is tracked.  ABC23 does not touch it,
   so `patches/noahmp_gpu_port/` needs no regeneration; **assert that** rather than assuming, by
   re-running `prepare_noahmp_gpu_sources.sh` on the merged tree and confirming the idempotent
   verification line.
3. Re-derive `build_private_combined_wrf.pbs`'s `TRACKED_STATUS_SHA` and `TRACKED_DIFF_SHA`
   against the merged HEAD.  They were broken while Phase LSM/B was uncommitted, were unblocked by
   `74f3829`, and this merge moves them again.
4. Update `README.GPU.md` and the project hub doc to name the merged branch as current.

---

## 4. Risks, ranked by expected cost

1. **Noah-MP and residency interact numerically.**  Both keep device state across calls; both run
   under `mem:managed`.  Nothing in either predicate excludes the other and nothing has tested
   them together.  Mitigation: R5 is designed to find this; R2(b) is the fallback that ships
   something safe if it does.
2. **The combined fixture cannot be built.**  If `module_initialize_ideal.F`'s L0-B land state is
   guarded to `sf_surface_physics == 2` only, R1 needs a tracked-file edit before any gate can
   run, and that edit itself changes the H arm.  Check this first — it reorders the whole plan.
3. **G2's single-member swap fails.**  The review already records dependency closures rebuilding
   multiple objects.  With Noah-MP's 161 new modules in the `USE` graph, `module_radiation_driver`
   may pull more members than expected.  Mitigation: compare `.text`, and if the swap genuinely
   cannot be isolated, report G2 FAILED rather than relaxing it.
4. **-1.520% does not transfer.**  A measurement risk, not a correctness one.  R7 measures it
   rather than assuming it.
5. **Device memory.**  ~161 MiB (C) + ~366-732 MB (Noah-MP) per rank, four ranks per node, 32 GB
   V100s.  Should be comfortable; never measured together.  R6 measures it.
6. **C's fatal-on-vertical-geometry-change reaches a user.**  Only if a configuration outside the
   guard can get there.  R6 verifies which.

---

## 5. Out of scope

- **Stage D.**  +0.149080 s (+0.025%) against a 2.929220 s repeat span — no resolved benefit.  Keep
  it out of ABC23 and out of this phase.
- The rejected GPU cloud-fraction calculation and solar geometry.  They failed bitwise checks under
  both codegens; they are not "pending", they are refused.
- Per-domain / concurrent-call workspace ownership for C, beyond the R6 decision to bound the
  supported scope.
- Nesting, `real.exe` land-surface configurations, A100, restart behaviour.
- Multi-node (`PHASE_MULTINODE_PLAN.md` is a separate track).
- The three open Noah-MP items in `PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md` §8.  They are independent
  of this merge and neither blocks it nor is unblocked by it.

---

## 6. Decide before starting

1. **R2**: validate the Noah-MP + residency combination (a), narrow the guard to
   `sf_surface_physics == 2` (b), or build an explicit opt-in (c)?  Recommendation (a), fallback
   (b).  Note that (b) and (c) cost a G1 re-run for `module_radiation_driver.F`.
2. **R0 step 2**: does `share/output_wrf.F` — and anything else still uncommitted — belong in the
   frozen target?  If yes it must be committed first.
3. **R6**: is process-wide staging lifetime acceptable for the merged branch's supported scope, or
   is a lifecycle implementation a precondition for merging?
4. Who builds the combined fixture (R1), and does it live in
   `diagnostics/rrtmg_residency_merge/`?

---

## 7. The shortest honest path

If the goal is one current branch as fast as defensibly possible:

**R0 -> R1(combo_2x2, null_rad only) -> R3 -> R5(those two fixtures + the retained Noah fixture)
-> R7 -> R8 -> R9**, taking R2(a), carrying G1 by hash, and deferring `combo_1x2`, `night` and the
R6 lifecycle work to a follow-on recorded as open in the packet.

That is a real, defensible merge with two named gaps, and it is honest as long as the packet says
so.  It is **not** the full gate, and the packet must not claim it is.  What it must not skip:
the null control, the both-paths-active proof, `.text` comparison in G2, and the node checks in R7
— those four are what separate a measurement from a story.
