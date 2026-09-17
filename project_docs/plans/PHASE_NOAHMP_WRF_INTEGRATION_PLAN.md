# PHASE NOAHMP / WRF — merging the standalone Noah-MP GPU port into WRF

Written 2026-09-03.  Successor to `PHASE_NOAHMP_PLAN.md` (which planned the standalone port and
stops at the integration boundary), `diagnostics/noahmp_standalone/SOA_CONVERSION_RESULTS_2026-08-30.md`
(the accepted device tree), `A1_A2_RESULTS_2026-09-02.md` (kernel-acceleration track closed) and
`COST_DECOMP_RESULTS_2026-09-03.md` (the host side of this integration priced).

Acceptance procedure is `UNIVERSAL_PORT_GATE.md`, unchanged: four gates and one packet.

---

## 0. Verdict in one paragraph

The standalone port is a **generated tree**, not a patch: 167 Fortran files under
`diagnostics/noahmp_standalone/soa_c10/s9_tree/phys/noahmp/`, of which 140 are modified upstream
files, 8 are new, and 19 are untouched — 12,740 changed lines.  Merging it into WRF is **not** a
physics job and it is not a directive job; the physics tree transplants almost verbatim.  It is
three jobs: (1) re-index the SoA column subscript, which is currently hard-wired to `GridIndexI`
and is only correct because the standalone runs a one-dimensional strip at a fixed `j`; (2)
re-author `drivers/wrf/NoahmpDriverMainMod.F90` to carry the kernel launches, packing, residency
and capability fallback that today live in the standalone **harness**, not in the Noah-MP tree; and
(3) carry all of it as a patch, because `phys/noahmp` is not a git checkout and every edit in it is
invisible to the parent repo.  The measured ceiling is **4.06x on the WRF step** at a 10x column
loop, and 6.14x at infinite speedup.

---

## 1. Facts established today, with evidence

Every claim in this section was produced by diffing files on disk in this session.

### 1.1 The `wrf` and `hrldas` driver flavours are the same code for everything the port touches

`diff` of `.work/noahmp/drivers/hrldas` against `.work/noahmp/drivers/wrf` at the pinned commit
`5da0b241e48ecfd9a2a1bd667ed554765856d589`:

| file family | changed lines, hrldas → wrf | what the change is |
|---|---:|---|
| the 10 `*Var{In,Out}TransferMod.F90` | 2 each (1 file: 4) | `use NoahmpIOVarType` → `use NoahmpIOVarType, only : NoahmpIO_type`; plus one trailing-whitespace line in `ForcingVarInTransferMod` |
| `PedoTransferSR2006Mod.F90` | 2 | same `use` clause |
| `NoahmpIOVarType.F90` | 50 | **comment text only**, plus `public :: NoahmpIOdom` and `type(NoahmpIO_type) :: NoahmpIOdom(5)` |
| `NoahmpDriverMainMod.F90` | 54 | the `ACC_*` reset is a tile loop instead of a whole-array assignment; one whitespace |
| `GroundWaterMmfMod.F90` | 1044 | **not in the capability closure** (`opt_runsub /= 5`) |
| `NoahmpGroundwaterInitMod.F90` | 421 | same, initialization only |

**`NoahmpIOVarType` is field-identical between the two flavours.**  The S4c transfer contract — 348
exact IO fields, 318 column paths, 109 immutable parameters — therefore transplants with no
remapping at all.  This was the largest open risk in `PHASE_NOAHMP_PLAN.md` and it is now closed.

### 1.2 The generator inputs are WRF's own pre-patch sources

`s9_tree/manifest.json` records `NoahmpMainMod.F90 input_sha256 = 1c5892b4907c2b6834685ba36eff1227bb7db350c13279c4408f009427ee9029`.
`diagnostics/noahmp_baseline/carrier/source_manifest.tsv` records the same hash as the file's
`raw_pre_sha256` in WRF's tree.  The standalone was generated from the bytes WRF compiles.

### 1.3 WRF's live `phys/noahmp` is upstream + the profiler carrier, in four files

| file | changed lines vs upstream |
|---|---:|
| `src/NoahmpMainMod.F90` | 89 |
| `drivers/wrf/NoahmpDriverMainMod.F90` | 551 |
| `drivers/wrf/NoahmpIOVarType.F90` | 57 |
| `drivers/wrf/NoahmpWRFmainMod.F90` | 35 |

All four are named by `carrier/noahmp_profile.patch` (333 lines) and by `source_manifest.tsv`.  No
other file under `phys/noahmp` differs from upstream.  **`src/NoahmpMainMod.F90` and
`drivers/wrf/NoahmpDriverMainMod.F90` are modified by both the profiler and the port — they are the
only two conflict files.**

### 1.4 The port's change footprint

`s9_tree/phys/noahmp`, 167 `.F90`:

| class | count | disposition |
|---|---:|---|
| `src/` + `utility/` modified | 128 | **verbatim transplant** (flavour-independent) |
| `src/` new | 8 | `ForcingSoaVarType`, `ConfigSoaVarType`, `BiochemSoaVarType`, `WaterSoaVarType`, `EnergySoaVarType` (952 lines), `SoaAllocMod` (2,192), `WaterSoaAllocMod` (1,030), `NoahmpStatusMod` (92) |
| `drivers/hrldas/` transfer + pedotransfer modified | 11 | transplant with a **one-line `use` rebase** |
| `drivers/hrldas/NoahmpDriverMainMod.F90` modified | 1 | **re-author for WRF** (task W3) |
| unchanged | 19 | leave alone; includes `NoahmpVarType.F90` and `NoahmpIOVarType.F90` |

OpenACC directive inventory in the tree: **86 lines — 75 `routine`, 6 `declare`, 5 `update`.**  All
launch/data-region logic is outside the tree (§1.6).

### 1.5 The SoA column index is `GridIndexI` — the load-bearing constraint

128 files contain `soa_icol_ = noahmp%config%domain%GridIndexI` (or `= GridIndexI` in the transfer
modules), and many `associate` targets subscript with `noahmp%config%domain%GridIndexI` inline
rather than through `soa_icol_`.

The standalone kernel is
`do i = first_column, last_column ; call NoahmpC6DriverColumn(column_state(i), io, i, io%jts, …)`
— **a one-dimensional strip at a fixed `j`**, so the grid `i` index and the SoA column index are the
same integer by construction.  WRF's tile is two-dimensional and land-masked.  `GridIndexI` cannot
simply be repurposed: inside the transfer modules it is `associate`d as `I` and used to subscript
`NoahmpIO%X(I,J)`, so conflating it with a packed column index would silently read the wrong grid
cell.  §2 decides this.

### 1.6 The kernel, residency and packing logic is harness code, not tree code

Lives in `soa_c10/c0b_project/src/`:

- `noahmp_c6_gpu.F90` — three nested `!$acc data` regions, the `parallel loop gang vector
  vector_length(32)` launches, `update_changed_inputs` (19 whole IO arrays), `update_required_outputs`
  (17 arrays), `update_parent_scalars` (`io%julian`, `io%calculate_soil`).
- `StandaloneC6DriverMod.F90` — `NoahmpC6InitializeColumnConfig` (one-time hoisted config) and
  `NoahmpC6DriverColumn` (`NoahmpC6RefreshDynamicConfig` + the dynamic In/Out transfers + `NoahmpMain`).
- `StandaloneC5PrepareMod` / `StandaloneC7PrepareMod` — host preparation.
- `StandaloneCapabilityMod` (`assert_s4_io`), `NoahmpC4ParameterTypeMod`, `StandaloneC4ParameterPackMod`.

WRF must supply its own equivalents.  Three of these modules are named `Standalone*` and must be
renamed and rehomed under `drivers/wrf/`.

### 1.7 The budget this port is spending against

From `diagnostics/noahmp_baseline/RESULTS_2026-08-19.md`, job 5649134, 400x400x100, 4 ranks, 4 V100s:

| stage | max-rank median |
|---|---:|
| WRF step | 2.934040 s |
| Noah-MP total | 2.664268 s (90.85%) |
| wrapper **input** mapping (`NoahmpWRFmainMod`, host) | 0.170641 s |
| wrapper driver | 2.456863 s |
| **driver column loop** | **2.456105 s (83.71%)** |
| wrapper **output** mapping (host) | 0.037172 s |

39,800 land columns per rank, zero water, zero sea ice.  61.71 us per column-step.

Amdahl on the column loop alone: 5x → 3.03x, 10x → 4.06x, 20x → 4.88x, infinite → 6.14x.

**Consequence that must be stated before any measurement:** at a 10x column loop the new step is
0.723 s, of which the host-side wrapper **input mapping is 0.171 s = 23.6%** — the largest single
Noah-MP residue and the obvious next target.  It is out of scope here.

---

## 2. Decision: how the SoA arrays are indexed in WRF

Three candidates.  The choice is forced by two measurements already in hand.

| option | mechanism | verdict |
|---|---|---|
| **A. keep `soa_icol_ = GridIndexI`, launch one kernel per J row** | zero source change to the 128 files; SoA arrays sized `nx` | **Rejected.** The tile is ~200x200, so this is ~200 launches of ~200 columns each. `SOA_CONVERSION_RESULTS` §"the 8,192 result is the control": at 8,192 columns (256 blocks over 80 SMs) the SoA win is 1.004x and only appears at 10^4–10^5. 200 columns is 7 blocks — deep in the starved regime. |
| **B. dedicated 1-D packed `ColumnIndex`; `GridIndexI/J` keep their meaning** | host builds `ColumnList(1:ncol) → (i,j)` once; SoA subscript becomes the packed index | **Recommended.** Preserves IO addressing exactly; puts 39,800 columns in one launch — the regime where the 1.341x kernel win was measured; keeps SoA descriptors 1-D. |
| **C. 2-D SoA arrays subscripted `(GridIndexI, GridIndexJ)`** | generator emits two subscripts; `collapse(2)` over the tile | **Rejected.** `PLAN_NOAHMP_ACCELERATION.md` §0: 58.43% of the static instruction stream is already integer/address arithmetic, at 7 instructions and 16 bytes of descriptor per 4-byte access. A second subscript adds a descriptor word and a multiply to every one of ~5,750 access sites. It also wastes storage on water columns. |

**Decision: Option B.**

Column-list rules, which must reproduce upstream `ILOOP` exactly:

- sea ice (`XICE(I,J) >= XICE_THRESHOLD`) is **excluded from the list** and its upstream host-side
  writes (`ICE = 1`, `SH2O(I,1:NSOIL,J) = 1.0`, `LAI(I,J) = 0.01`) are performed on the host;
- open water (`XLAND(I,J) - 1.5 >= 0`) is excluded;
- the `ITIMESTEP == 1` ocean / sea-ice initialization block stays on the host, verbatim;
- the list is rebuilt whenever the mask changes; for the frozen LES capability it is built once.

Memory: 9,208 B per column of live state, 39,800 columns ≈ 366 MB per rank, plus the same again for
the **dead AoS components** that `SOA_CONVERSION_RESULTS` §"Known limitations" left declared in
`noahmp_type`.  ~732 MB per rank on a 32 GB V100 is affordable but wasteful; deleting the dead
components (standalone task C10, already scoped and gated by byte identity) should be done **before**
W3, not after, so the WRF arm never carries it.

---

## 3. Tasks

Every task states what it edits, what proves it, and what blocks it.  Tasks are ordered by
dependency.  `W2` and `W0/W1` are independent and can run concurrently.

### W0 — Carrier and baseline reconstruction  *(blocks everything; edits only `patches/`)*

`phys/noahmp` has no `.git`.  Recorded in memory as the `physics_mmm` trap in a worse form: the work
is silently lost on the first submodule re-sync.

1. Extend `diagnostics/noahmp_baseline/carrier/` into a full port carrier:
   `patches/noahmp_gpu_port.patch` + a `source_manifest.tsv` pinning `raw_pre_sha256` /
   `post_sha256` for **all 148 changed and 8 new files**, in the shape the profiler carrier already
   uses.
2. Write `prepare_noahmp_gpu_sources.sh`: restore upstream from the pinned commit, apply the
   profiler carrier, apply the port carrier, verify every hash, **refuse and exit nonzero** on any
   mismatch.  Model it on `prepare_noahmp_profile_sources.sh` and
   `verify_macro_off_equivalence.sh`.
3. Decide the profiler/port conflict on the two shared files (`src/NoahmpMainMod.F90`,
   `drivers/wrf/NoahmpDriverMainMod.F90`).  Recommendation: **regenerate the profiler patch on top
   of the ported tree** rather than dropping it — the profiler is what produced §1.7 and it is the
   only instrument that can attribute the post-port step.  Its measured cost is +0.398% codegen and
   -0.0867% runtime, both below the repeat floor.

**Proof:** the script reconstructs today's live tree byte-for-byte from the pinned commit + the
profiler patch alone, before the port patch exists.

### W1 — Transplant audit  *(no code motion)*

A program, not a human, emits `noahmp_transplant_ledger.tsv` with one row per file in `s9_tree`:
`path, class ∈ {verbatim, use_rebase, reauthor, new, unchanged}, input_sha256,
wrf_pre_sha256, match ∈ {yes,no}, reason`.

**It must fail** if any `verbatim` row's `input_sha256` differs from the WRF-side upstream hash
(§1.2 says they agree for at least `NoahmpMainMod`; this proves it for all 148).  Expected counts:
128 verbatim, 8 new, 11 use_rebase, 1 reauthor, 19 unchanged.

### W2 — Re-index the SoA subscript  *(standalone only; no WRF source touched)*

The 128 capture sites plus the inline `associate` subscripts move from `GridIndexI` to a new
`config%domain%ColumnIndex`.

1. Add `ColumnIndex` to `ConfigVarType.F90`'s domain type and to `ConfigSoaVarType`.
2. Change the subscript expression in `soa_c10/generate_s{1..9}_*.py` and regenerate the whole
   chain into `s9wrf_tree`.  The capture is one line per routine, so this is a generator-parameter
   change, not a hand edit.
3. `NoahmpC6InitializeColumnConfig` sets `ColumnIndex` (not `GridIndexI`) before any converted
   routine runs — the same hazard, and the same fix, as defect 2 in
   `SOA_CONVERSION_RESULTS_2026-08-30.md`.  `ConfigVarInTransfer` gains `ColumnIndex` as an explicit
   dummy argument beside `GridIndexI, GridIndexJ`.

**Gate (mandatory, before any WRF work):** rerun the frozen standalone byte-identity test —
4,096 columns x 30 steps, mixed fixture, stage 4, strict flags — and reproduce
md5 `d6d92ffb318070873bbe224f5bc9fe5c` (74,641,117 bytes).  Rerun the independent parser audit:
0 residual convertible AoS refs, 0 section `associate` targets, `soa_icol_` declarations == captures.
Rerun one negative control (revert exactly one rewrite; the audit must exit nonzero and name the
file).

**Also in W2:** delete the five dead AoS components from `noahmp_type` (standalone task C10), gated
by the same byte-identity test.  Reclaims ~366 MB per WRF rank.

### W3 — Author the WRF device driver

New file `phys/noahmp/drivers/wrf/NoahmpGpuDriverMod.F90` plus a rewritten
`drivers/wrf/NoahmpDriverMainMod.F90`.  Contents, in order:

1. `NoahmpGpuCapable(NoahmpIO)` — the WRF-side port of `assert_s4_io`, evaluating
   `s4_supported_config.json` against the live `NoahmpIO`.  **Returns a logical; it does not stop.**
2. `NoahmpDriverMain` dispatches: capable → the device path; otherwise → the **unmodified upstream
   host loop**, retained verbatim in the same file.  This is the non-negotiable safety property.
   Glacier, urban, crop, irrigation, SNICAR, MMF/VIC/Xinanjiang runoff, wetland, tile drainage,
   sea-ice columns, non-USGS land use, `NSOIL /= 4`, `sf_urban_physics > 0` and WRF-Hydro all take
   the host path.
3. `NoahmpDriverPrepare` — the WRF flavour: the **tile-loop** `ACC_*` reset (§1.1), `YEARLEN`,
   `ZSOIL`, `CALCULATE_SOIL`, `SOIL_UPDATE_STEPS`, and the `ITIMESTEP == 1` ocean/sea-ice block.
4. `NoahmpBuildColumnList` — §2 packing, host, rebuilt on mask change.
5. `NoahmpC4PackParameters` — the 109 immutable fields into the 9,184-byte payload (rehomed from
   `StandaloneC4ParameterPackMod`).
6. one-time `NoahmpGpuInitializeColumnConfig` kernel over the packed list.
7. per-step `NoahmpGpuDriverColumn` kernel: `!$acc parallel loop gang vector vector_length(32)`.
8. status: `NoahmpStatusMod`, `!$acc update self(status)`, host report, host fallback for the
   column on failure.

Module renames: `StandaloneCapabilityMod` → `NoahmpGpuCapabilityMod`,
`StandaloneC4ParameterPackMod` → `NoahmpParameterPackMod`, `StandaloneC6DriverMod` folded into
`NoahmpGpuDriverMod`.  No module named `Standalone*` enters WRF.

### W4 — Residency and the transfer contract

Port `c6_transfer_contract.tsv` (47 rows) and `c7_persistent_mapping_contract.tsv` (26 rows) to a
WRF-side ledger, and write an auditor that fails if any `host_to_device` row is not actually updated
before the kernel or any `device_to_host` row is not updated after it.

Two decisions belong here:

- **Managed memory.** WRF compiles everything with `-gpu=cuda12.9,cc70,lineinfo,mem:managed`
  (`configure.wrf:172,187`).  `COST_DECOMP_RESULTS_2026-09-03.md`: that costs **1.46–1.48x on the
  unmodified Noah-MP tree and 1.03x on the fixed-shape tree**, because the C1/C5 conversion removed
  all 160 runtime allocations so the state never lands on a `cudaMallocManaged` heap.  The port
  therefore buys ~1.5x **on the host** independently of the GPU.  Keep `mem:managed` for this phase;
  it is a whole-build setting and changing it is a separate experiment.
- **`NoahmpIO` residency.** The standalone keeps the parent descriptor present and refreshes 19
  input arrays and 2 scalars per step.  In WRF those arrays are filled by `NoahmpWRFmainMod`'s host
  input mapping (0.171 s).  Start with the standalone's contract unchanged; do not attempt to fuse
  the mapping into the kernel in this phase.

**This is also where the 2.84x unexplained factor becomes measurable.**  `COST_DECOMP` closed the
build and tree factors (2.66x of 7.55x) and named two remaining candidates: strided `(I,J)` reads
out of full-domain 3-D WRF arrays in the transfer layer, and real heterogeneous LES forcing changing
solver iteration counts.  Both are WRF-side and both are inside the 2.456105 s column loop.  Record
the post-port per-column-step cost and compare it to the standalone's 1.003 us; the residual is the
answer.

### W5 — Build integration

- `phys/Makefile:262` `NOAHMP_MODULES`: add the 8 new `src/` modules and the new `drivers/wrf/`
  modules in dependency order (`*SoaVarType` before `SoaAllocMod`/`WaterSoaAllocMod` before every
  consumer; `NoahmpStatusMod` early).
- Recompile every changed OpenACC source **by hand without `-w`** and require zero `NVFORTRAN-W`
  (gate rule 4; `NVFORTRAN-W-1054` — module variable in an `acc routine` without `declare create` —
  is exactly the class of defect the six `!$acc declare` lines guard against, and `-w` hides it).
- Record the `-Minfo=accel` generated-loop count and pin it.
- Re-verify the registry trap: editing `Registry.EM_COMMON` does not retrigger the registry, and a
  failed intermediate step lets `ar` silently drop all of `share/`.  `rc=0` is not a build check.

### W6 — G1 oracle

A standalone driver outside WRF running pre-port and ported code over identical pinned inputs.

- Host arm: ported tree compiled **without** `-acc` vs upstream tree — bit-identical, under normal
  **and** `-Mnofma` codegen.
- Device arm: ported tree on the V100.
- Coverage must reach branches the LES fixture cannot: the `mixed` and `snowy` fixtures already
  exist in the standalone and carry snow and frozen-soil columns.
- **At least three mutants** (a constant, a branch, a mask), each of which must be caught.

**Stated in advance:** host/device bit identity is *not* expected to be reachable everywhere.  The
slab LSM port measured a device-libm `EXP` floor that makes it structurally unreachable
(`slab-lsm-gpu-port`).  Name the mechanism, report the envelope, do not invent a tolerance.

### W7 — G2 build gate and G3 model gate

- **G2:** one clean full build supplies the immutable archive and the exact base link command; each
  arm restores it, replaces only its own member, and runs the link target alone.  Check zero
  compiles during link, exactly one `ranlib`, zero `ar`, byte-identical link command, unchanged
  archive membership and order.  Compare `.text`, not the object (nvfortran embeds a module hash).
- **G3:** whole-model runs of every arm on every fixture, compared over **every** output variable
  and record.  Required:
  - *null control*: `sf_surface_physics = 2` — Noah-MP cannot execute; arms must be byte-identical.
  - *exercise proof*: 159,201 land columns, spatially varying `HFX`/`LH`/`TSK`; state the numbers.
  - *fallback proof*: a configuration inside the capability envelope except for one field (e.g.
    `opt_alb = 3`) must take the host path and reproduce the pre-port binary bit-for-bit.
  - decompositions, not just rank counts: include **1x2** as well as the 2x2 production shape.
  - use `gpu_bind_pbs.sh`, never `gpu_bind.sh` — the latter silently makes two 4-GPU jobs share one
    node's GPUs (`gpu-bind-uuid-collision`).

### W8 — Performance measurement (measured, not gated)

Protocol: 400x400x100, 120 steps, 3 warmup, interleaved `H G G H` twice, one node, co-tenancy
checked by counting **distinct PBS job IDs**, and the timing job refuses to run unless the binaries
hash to the ones G3 passed.  Report per-run median, per-arm median of run medians, floor–max range
and repeat span; anything inside the span is "below the repeat floor".

Check the node identity before believing a result — `casper25` is ~25% slower than its peers and
fakes a 25% repeat spread (`casper25-degraded-node`).

Predictions recorded in advance, so they can be wrong in public:

| quantity | prediction | basis |
|---|---|---|
| WRF step speedup at a 10x column loop | 4.06x | 83.71% share, §1.7 |
| ceiling at infinite column speedup | 6.14x | same |
| standalone GPU rate | 1.003 us/column-step (997,315 col-steps/s end-to-end, 131,072 cols, 1 V100) | `SOA_CONVERSION_RESULTS` |
| **honest WRF prediction** | **not derivable from the standalone rate** | the 2.84x in-WRF factor is unexplained (`COST_DECOMP` §"The unexplained 2.84x"); quoting 61.71/1.003 = 61x would be a fabrication |
| host-only side effect | ~1.5x on the host Noah-MP path | managed-memory immunity, `COST_DECOMP` |
| 4-GPU scaling | 98.5% of linear | A2, job 5809355 |

### W9 — Packet and audit (G4)

One `port-result-reference-v1` JSON: every changed file's live-tree sha256, the pre-port references,
every arm binary, and `oracle` / `build` / `model` / `performance` records with job ids, log hashes
and verbatim terminal literals.  The audit record must be produced by a **different program** from
the one that ran the experiments, and each stage pins the previous stage's artifact hashes — this is
the gate that has repeatedly caught this project (2026-08-16: nine correct exact comparisons, all
blind to a stale `ideal.exe`).

Then freeze the carrier: `patches/noahmp_gpu_port.patch` re-derived from the accepted tree, hashes
re-pinned, and `git add` of the patch plus every tracked file outside `phys/noahmp`.

---

## 4. Risks, ranked by expected cost

1. **The re-index (W2) breaks byte identity.**  Highest-probability failure, and it fails loudly:
   the frozen md5 is a hard gate.  Mitigation: it is a generator-parameter change, and the
   generators have a 9-step audited history with negative controls.
2. **The column list changes results at the boundary.**  Upstream writes to sea-ice and open-water
   cells inside `ILOOP` and in the `ITIMESTEP == 1` block.  Any of those omitted or reordered is a
   silent field difference.  Mitigation: G3 compares *every* output variable, and the LES fixture
   has zero water and zero sea-ice columns — which means **the LES fixture cannot test this**.  A
   dedicated mixed-mask fixture is required, and it does not exist yet.  *Treat this as the one new
   artifact the plan needs.*
3. **`phys/noahmp` edits are lost.**  W0 exists solely for this.  It has already happened once in
   this project, in `physics_mmm`.
4. **The capability predicate passes when it should not.**  A false positive routes an unsupported
   configuration onto the device.  Mitigation: `s4_supported_config.json` carries 27 named positive
   fallback controls; every one must be exercised as a WRF namelist and must take the host path.
5. **The 2.84x does not shrink.**  If the in-WRF per-column cost stays at ~61 us on the host side of
   the transfer layer, the column-loop speedup lands well below 10x and the step speedup below 4x.
   This is a measurement risk, not a correctness risk, and W4 is designed to measure it rather than
   assume it away.
6. **Device memory.**  ~732 MB per rank before the dead-AoS deletion, ~366 MB after.  Four ranks per
   node share four 32 GB V100s, so this is comfortable; it is listed because it was never measured
   in WRF.

---

## 5. Out of scope

- Glacier, urban, crop, irrigation, SNICAR, wetland, tile-drainage and MMF/VIC/Xinanjiang columns —
  all route to the retained host loop.
- Multi-node (`PHASE_MULTINODE_PLAN.md` is a separate track).
- Fusing `NoahmpWRFmainMod`'s host input mapping into the kernel — the next target after this phase
  (23.6% of the post-port step), not part of it.
- Kernel acceleration.  `A1_A2_RESULTS_2026-09-02.md` closed that track: instruction issue is not
  the binding constraint (removing 37.05% of the static stream bought 1.7%; adding it back cost
  0.00%).
- Noah (`sf_surface_physics = 2`), still blocked on task L0-B.

---

## 6. Decide before starting

1. Profiler on the ported arm: regenerate on top of the port (recommended) or drop it?
2. Dead-AoS deletion in W2 (recommended) or defer to a follow-on?
3. Who builds the mixed-mask fixture for risk 2, and does it live in `diagnostics/noahmp_port/`?

---

## 7. Execution status — W0 through W9 complete (2026-09-06)

All ten tasks ran.  The GPU Noah-MP is installed in WRF, builds clean, passes every exact gate, and
is measured.  Evidence lives under `diagnostics/noahmp_port/{w3_driver,w4_residency,w5_build,
w6_oracle,w7_gates,w8_performance,w9_packet,w9_audit,fixtures}`.

| task | outcome |
|---|---|
| W0 carrier | PASS — live `phys/noahmp` proved = pinned upstream + profiler over all 248 entries |
| W1 transplant audit | PASS — 128/8/11/1/19 as predicted; provenance 148/148, `chain_unproven=0` |
| W2 re-index + dead-AoS | PASS — jobs 5824340, 5824449, md5 `d6d92ffb…` |
| W3-0/1/2 (added) | PASS — architecture, `drivers/wrf` rebase (5824630), `NoahmpGpu*` namespace (5824997) |
| W3 driver | PASS — `NoahmpGpuDriverMod.F90` + dispatcher; audit clean |
| W4 residency | PASS after two corrections — H2D 201 → 110; `W4_AUDIT_STATUS=PASS`, 0 findings |
| W5 build | PASS — 162 files installed, `compile_rc=0`, 160 `Gpu*.o`, **zero Noah-MP warnings without `-w`** |
| W6 G1 oracle | characterised — host contraction-clean; device inside a matched 1-ULP control |
| W7 G2/G3 | G2 PASS; G3 exact controls PASS at 1×2 and 2×2 |
| W8 performance | measured — **2.3251× on the WRF step**, 138× the repeat floor |
| W9 packet + G4 | PASS — 385/385 file hashes match independent evidence |

**Headline numbers.**  Step 1.201240 s → 0.516645 s (−56.99%), all eight runs on `casper30`,
job 5832676, no run on `casper25`.  In-WRF per-column cost **61.71 → 2.0657 µs** (7.55× → 2.06×
the standalone 1.003 µs reference).

**The packet records overall `FAILED`**, deliberately: G1 fails strict host-*normal* bit-identity
(231 values, proven contraction-only), G2 fails its raw `.text` check (proven build-path-length
artifact), and G3 fails on the 13 fields below.  None is a functional failure; the gate's
no-tolerance rule forbids rounding a characterised residual up to PASS.

---

## 8. The three open items

### 8.1 Thirteen fields exceed G1's envelope, without a matched control

`chleafxy chucxy edirxy evgxy forcplsm forcqlsm forctlsm forcwlsm forczlsm lai qsnfroxy xsaixy znt`.

Already excluded: the stale-memory hypothesis (returned-but-unwritten device memory clobbering host
values) was **tested and refuted** — all 13 are written for packed land columns and returned, and a
trace found **zero clobbers across 33,660 excluded-water column-steps per field**.  Mechanisms
identified for 8/13: the five `forc*` are diagnostics echoing changed incoming WRF forcing;
`lai`/`xsaixy` are opposite FMA choices; `znt` **already differs on entry over water**, i.e.
pre-existing.

**What is missing is a matched control.**  Comparing whole-model WRF differences against an envelope
measured on the standalone oracle is the same category error W6c made and W6d fixed: perturb *one*
value and you measure a local maximum; the device differs *everywhere*.

**Next:** run a whole-field roundoff perturbation control **inside WRF** — every input element
stepped one binary32 ULP with random sign, ≥3 seeds, the same fixtures and horizons as G3 — and
compare the 13 against that spread on a matched domain-wide basis.  Decide the reading in advance:
inside the seed spread ⇒ amplification, not defect; materially outside ⇒ name the fields and the
mechanism.  Do **not** convert either outcome into a tolerance.

### 8.2 Device sea-ice exclusion is untested

`fix4_mix` at **1×2** has `NoahmpGpuCapable` false and runs entirely on the host — its `0/74`
differing variables is *not* agreement, it is absence of the device path.  At **2×2** the device
packs 1,650 + 1,617 = **3,267 land columns/step** and **open-water exclusion is genuinely
exercised**, but tiles containing sea ice fall back wholesale, so the packed-list sea-ice branch
never executes on the device.

Consequence: plan §2's sea-ice rule is enforced by the **capability predicate**, not by the column
list, and the column-list sea-ice code may be unreachable in production.

**Next, choose one:**
- (a) accept predicate-level enforcement, state it in the packet, and either delete the unreachable
  column-list branch or mark it explicitly dead; or
- (b) build a fixture in which a **capable** tile contains sea ice, so the branch runs and G3 can
  compare it.  This requires a mask where sea ice and land share a tile under the 2×2 decomposition.

Until one is done, no gate covers the device sea-ice skip.

### 8.3 The ~1.5× host-only managed-memory effect is unmeasured

`COST_DECOMP_RESULTS_2026-09-03.md` measured `mem:managed` at 1.46–1.48× on the unmodified tree and
1.03× on the fixed-shape tree, because the C1/C5 conversion removed all 160 runtime allocations — so
the port should be worth ~1.5× **on the host, with no GPU**.  W8's H arm is the pre-port build, so
it cannot show this.

**Next:** build a **third arm** — the converted tree compiled without `-acc` — and time it against
the pre-port host arm under the W8 protocol.  This is the cheapest remaining result and it benefits
every CPU-only user.

---

## 9. Also open, beyond the three

- **The 4.06× comparison is not apples-to-apples.**  §1.7's Amdahl assumed a 2.934040 s step with
  83.71% in the column loop; the measured H baseline is **1.201240 s**.  Working from the measured
  arms the column loop gained roughly 3.1×, near the "5× → 3.03×" row, not the 10× row.  Reconcile
  the two baselines before quoting 2.325× as a shortfall against 4.06×.
- **Attribution of the historical 2.84×** still needs the profiler carrier; W8's 2.0657 µs/column-step
  covers status upload through final output download and excludes some host driver work.
- **`W5_RESULTS.md` is stale** — it says the install was not performed; it was written before
  `install_gpu_noahmp.sh --apply` ran.  The live tree is installed (385 `.F90`, `phys/Makefile`
  `54fe8a2e…`).
- **Unverifiable and recorded as such** in the packet: the immutable G2 build archive and the "P"
  binary (no retained file), SASS/PTX-level mechanism claims, and the W3→W4→W4b intermediate
  driver-hash provenance (only the final W4c hash was disk-verified).
- **Accepted deviation:** the GPU-internal payload type installs as
  `drivers/wrf/GpuC4ParameterTypeMod.F90` but keeps the unprefixed module name
  `NoahmpC4ParameterTypeMod`.  No upstream module of that name exists, so it cannot collide today,
  but it sits outside the `NoahmpGpu*` convention; renaming would touch four generated transfer
  modules and require re-running the md5 gate.
- **Corrections to this plan found during execution**, all recorded in the task reports: §1.2's
  manifest assumption (the real per-stage manifests are `sN_manifest.json`); §1.1's flavour table is
  incomplete (19 differing files, not 6); §1.4's "one-line `use` rebase" is false for
  `ForcingVarInTransferMod` (4 lines, though no executable-token change); §2's "five dead AoS
  components" is four (`config` is alive with 685 references); §3/W6's "bit-identical under normal
  AND `-Mnofma`" is unachievable for a port that reorders arithmetic; §3/W3's in-binary host
  fallback required a 157-module namespace separation the plan did not anticipate; and the struct
  size "9,208 B" is a bits÷4 units error — it is 4,604 B.

---

## 10. Recommended order for the next session

1. **§8.3 third arm** — cheapest, self-contained, and the only one that produces a new headline
   number (~1.5× for CPU-only users).
2. **§8.1 matched WRF control** — closes the last numerical question and would let G3's verdict be
   restated honestly rather than left open.
3. **§8.2 sea-ice decision** — a design call first, a fixture only if (b) is chosen.
4. **§9 baseline reconciliation** — needed before any external claim about speedup.

Out of scope here and tracked separately: RRTMG residency (S0/A0 complete in an isolated tree at
`WRF-GPU/rrtmg_residency/`, including a **latent `intent(out)` bug that bites at chunk widths > 1024**;
stages B/C parked), Noah `sf_surface_physics=2` (blocked on L0-B), and multi-node.
