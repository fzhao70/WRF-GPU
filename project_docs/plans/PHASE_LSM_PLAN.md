# PHASE LSM — porting `sf_surface_physics` 1 (slab) and 2 (unified Noah) to the GPU

Written 2026-08-15.  Scope fixed by the user: **option 1 (thermal-diffusion slab) first,
option 2 (unified Noah LSM) at most.**  Options 3–8 (RUC, Noah-MP, CLM, CTSM, PX, SSiB) are
explicitly out of scope.

---

## STATUS 2026-08-16 — L0 and Phase A are IMPLEMENTED AND VALIDATED

Read `phase0/SLAB_PORT_RESULTS.md` for the evidence; this section is the index.

| item | state |
|---|---|
| L0 fixture | **done**, byte-identity proof passed |
| A1 host reference / A2 direct oracle | **done**, `SLAB_DEVICE_ORACLE: PASS` (5617475), gated in both directions, 3 mutants caught |
| A3 the port | **done** — and wider than planned, see below |
| A4 gate | **done** — `UNIVERSAL_PORT_GATE.md` G1/G2/G3/G4 all PASS; model 5618036 (9/9 exact), decomposition 5618126 (6/6 exact incl. 1×2), audit 176 checks 0 failed, packet published |
| A5 performance | **done**, and it resolved: −7.404001% on the 400³ step (5618127, under the G4 interlock) |
| Phase B (Noah) | **IMPLEMENTED 2026-08-17** -- L0-B done, the port written, G1 oracle passing; G2/G3/G4 in flight.  Read `NOAH_PORT_RESULTS.md`; §4 below is the plan it was built against, with the amendments recorded in §4.8 |

**A3 covers more than the plan scoped.**  Three physics sources, not one:
`phys/module_sf_slab.F` (the scheme), `phys/module_sf_sfcdiags.F`, and the three elementwise
nests in `phys/module_surface_driver.F`'s `SLABSCHEME` branch.  All three ran on the host over
the same 2-D managed fields once per step; porting only the scheme would have left the pages
faulting back anyway.  That is why A5's "expect no meaningful speedup" prior was wrong in the
event — see §3 A5 below.

**A4 is closed** against `phase0/UNIVERSAL_PORT_GATE.md`, which replaced the seven-gate chain
(see §3 A4 for why).  G1 oracle 5617475, G2 build 5617468/5618035, G3 model 5618036 +
decomposition 5618126, G4 audit `slab_port/audit_slab_port.py` — 176 checks, 0 failed.  Packet
`slab_port/slab_port_result_reference.json`, sha256 `7f81962a…146614a1`.

The audit found two errors the experiments had not: a wrong abort reason recorded for the build
job, and a cross-geometry diagnostic that compared nothing (the project comparator refuses at
the `NTASKS_X` global attribute before reaching any field).  Both are fixed and recorded.

**Committed as `02d6e63900d9633c58934a8b15025d99b638a913`** on `phase8-rrtmg-sw-inatm`.  The audit re-runs PASS
against the committed tree.  Only `HEAD_SHA` needs repinning in
`build_private_combined_wrf.pbs` (`0f861a8a…` → `02d6e63900d9633c58934a8b15025d99b638a913`); committing *restored*
`TRACKED_STATUS_SHA` and `TRACKED_DIFF_SHA` to their pinned values, because the working tree
is clean again apart from the pre-existing `CAMtr` typechange.  Repinning also changes
`COMBINED_BUILD_SCRIPT_SHA`, which is supplied at submission.

---

**Gate satisfied 2026-08-16 — this plan was clear to start.**  The five repaired RRTMG gates all
closed PASS (5579822 normal 92-row, 5580381 all-14 strict matrix, 5579824 ranks 1/2/4
decomposition, 5579825 performance, 5579826 1x2 boundary), step 18 is committed as `ae17b88`, and
the admission layer is closed: all five packets published, all 16 ledger rows accepted, both
manifests rendered, audited and frozen into `build_private_combined_wrf.pbs`.

---

## 0. Why this is not the same problem as RRTMG

Two facts from reconnaissance decide the whole shape of the port, and they make this **much**
easier than radiation:

- **The per-column working set is tiny.**  `num_soil_layers` is 5 for slab and 4 for Noah
  (`run/README.namelist:959`).  A Noah column is a few dozen scalars plus a handful of
  4-element arrays — kilobytes, not the ~1 MB that blew the 512 KB/thread stack in RRTMG and
  forced the slot-pool machinery.  **Thread-per-column works here.**  No slot pools, no
  device-heap descriptors, no batching driver.
- **Both schemes are already column-local.**  `SLAB` (`phys/module_sf_slab.F:163`) is a `DO J`
  loop that packs three 1-D arrays and calls `SLAB1D` on a j-slice.  Noah's `lsm`
  (`phys/module_sf_noahdrv.F:38`) is `JLOOP`/`ILOOP` calling `SFLX` once per (i,j) column.
  Neither has a horizontal dependence, a global reduction, or a halo requirement.

So the correct model is **sfclayrev, not RRTMG**: flatten the wrapper's j/i loops into one
`collapse(2)` kernel (slab), or one gang-per-column kernel with an `!$acc routine seq` call
chain (Noah).

## 1. What the reconnaissance actually found

| item | finding | evidence |
|---|---|---|
| slab size | 556 lines, 3 subroutines, no I/O or fatal calls in the compute path | `phys/module_sf_slab.F` |
| slab structure | `SLAB` → `SLAB1D(j-slice)`; internal `DELTSM` soil sub-timestep loop is sequential per column | `module_sf_slab.F:163–190` |
| `slabinit` | **empty body** — it does not initialise `TSLB` | `module_sf_slab.F:518–553` |
| Noah size | driver 5,447 lines; core 4,759 lines, 31 subroutines under `SFLX` | `module_sf_noahdrv.F`, `module_sf_noahlsm.F` |
| Noah entry | `lsm` at line 38 (`JLOOP` 767, `CALL SFLX` 1125).  `lsm_mosaic` (line 2387) is a different option and is out of scope | `module_sf_noahdrv.F` |
| Noah abort sites | **7** `FATAL_ERROR` in the core, 16 `wrf_error_fatal` in the driver | grep 2026-08-16 |
| Noah shared state | `iloc, jloc` are declared `private` + `threadprivate` at `module_sf_noahlsm.F:63–64` but are **not referenced anywhere else** — vestigial, not a race | grep, 2 occurrences total |
| Noah tables | `NROTBL/SNUPTBL/RSTBL/…`, `BB/DRYSMC/F11/…`, `SLOPE_DATA` are module-level arrays filled once from `VEGPARM.TBL`/`SOILPARM.TBL`/`GENPARM.TBL`, then read-only | `module_sf_noahlsm.F:29–59` |
| iteration | `FRH2O` is a Newton solve (1–4 iterations); `ROSR12` is a tridiagonal sweep over 4 layers | `module_sf_noahlsm.F:1447, 2537` |
| driver already touched | `module_surface_driver.F` has 5 existing `!$acc` regions — all zeroing/copy nests added 2026-07-25 for unified-memory traffic, none of them scheme physics | `module_surface_driver.F:1611–1628, 2061–2085` |

## 2. The blocker that had to be solved first: there was no fixture — DONE

**The LES ideal case could not run either scheme.**  In `dyn_em/module_initialize_ideal.F`
the `CASE(les)` surface branch sets **only** `tsk` and `tmn`.  It never called
`process_soil_ideal`, so `tslb`, `smois`, `sh2o`, `ivgtyp` and `isltyp` were never initialised
for an LES run.  `slabinit` does not rescue this — its body is empty.  Running
`sf_surface_physics=1` on the old LES fixture would have integrated an uninitialised soil
column.

`process_soil_ideal` (`share/module_soil_pre.F:871`) handles exactly the two schemes we want:
`SLABSCHEME → init_soil_depth_1 + init_soil_1_ideal`, `LSMSCHEME → init_soil_depth_2 +
init_soil_2_ideal`.

> **CORRECTION 2026-08-16 — two statements in the original version of this section were
> wrong, and one of them offered an escape route that does not exist.**
>
> - `CASE(quarter_ss)` does **not** call `process_soil_ideal`.  There are exactly two call
>   sites in the file and they belong to `CASE(convrad)` and `CASE(seabreeze2d_x)`.  The
>   "validate against `quarter_ss`, it already initialises soil" fall-back was never
>   available; `quarter_ss` initialises no soil either.  L0 was the only route.
> - The `ivgtyp`/`isltyp` values cited as "the `quarter_ss` values at lines 441–452" are in
>   `CASE(convrad)`.
> - Do **not** copy either existing caller's placement: both invoke `process_soil_ideal` from
>   `ideal_landmap`, i.e. *before* their own `tsk`/`tmn` are assigned in `ideal_surfacet`.
>   `init_soil_1_ideal` interpolates `tslb` between `tsk` and `tmn`, so the LES call has to sit
>   at the end of `ideal_surfacet`, and does.

**Task L0 — as implemented.**

1. Two guarded blocks in `CASE(les)`: `xland` in `ideal_landmap`, and the
   `process_soil_ideal` call at the end of `ideal_surfacet`.  Both guarded by
   `model_config_rec%sf_surface_physics(grid%id) /= 0`.
2. The guard is not cosmetic.  Every RRTMG and microphysics gate in this project pins a
   `wrfinput_d01` SHA-256; an unguarded change would invalidate ~40 pinned fixtures at once.
3. **Acceptance was a bit-identity proof, and it passed.**  The pre-L0 and L0 `ideal.exe` arms
   produce `wrfinput_d01` = `7387dbbd…efffee5` on both `sf_surface_physics = 0`
   configurations — byte-identical, by `cmp`.
4. Fixture sanity passed: `ZS = [0.005, 0.02, 0.05, 0.11, 0.23]`,
   `DZS = [0.01, 0.02, 0.04, 0.08, 0.16]` (so `ZS`/`DZS` do reach `wrf.exe` through
   `wrfinput_d01`), `TSLB` monotone in depth with layer 1 exactly `TSK` and layer 5 exactly
   `TMN`.

### 2.1 `ideal_xland` — a constraint nobody knew about, and it binds Phase B too

**A mixed land/water LES mask is impossible through the fixture.**  `mminlu` is blank for the
LES case, so `landuse_init` never runs.  Instead `phy_init` does

```
XLAND(i,j) = float(config_flags%ideal_xland)      ! module_physics_init.F:1259
```

unconditionally for every non-restart, non-moved domain.  Whatever `xland` an ideal case writes
into `wrfinput_d01` is overwritten at model start by **one domain-wide scalar**.  An early
version of L0 wrote a rectangular land patch; every point of it came back as land at runtime.

Consequences:

- L0 now sets `xland` from `model_config_rec%ideal_xland`, so `wrfinput_d01` agrees with what
  the model will actually use — and `init_soil_2_ideal`, which **reads** `xland`, gets the
  right value on the Noah path.
- The ocean mask has to be tested some other way.  Two ways were used: a dedicated
  `ideal_xland = 2` whole-model fixture (every column water — SLAB must leave `TSK` and `TSLB`
  untouched, and the *device* arm must be byte-identical to the host, since over water SLAB
  owns only `CAPG`/`QSFC`/`CHKLOWQ` and none of those involve a transcendental), and the direct
  oracle, which drives all-land, all-water and mixed rows in one call.
- If Phase B ever needs a genuine mixed mask or real `THC`/`EMISS`/`MAVAIL`/`ZNT` variation, the
  only route is to set `mminlu='USGS'` plus per-point `lu_index` under the guard and link
  `LANDUSE.TBL` into the run directory — which is what `CASE(convrad)` and
  `CASE(seabreeze2d_x)` do.  That was judged out of scope for slab.

### 2.2 `isfflx` — the fixture setting that decides whether anything is tested

At this project's usual `isfflx = 2` the surface layer **skips its whole flux block**, so
`FLHC` and `FLQC` stay zero, `HFX = QFX = LH = 0`, and SLAB's surface energy budget is
degenerate: the scheme runs and validates nothing.  Every slab fixture uses `isfflx = 1`.
Measured with it: `HFX ≈ 192 W m⁻²` varying ~4 W m⁻² across the tile, `TSK` moving 0.26 K in
20 s.  This is the "a run that never rains validates microphysics that was never exercised"
lesson from Kessler, in a new costume.

## 3. Phase A — slab, `sf_surface_physics = 1` — DONE

It was the easiest physics port in the project so far, as expected.

- **A1. Host reference.** — done.  The scheme is exercised: `HFX ≈ 192 W m⁻²` with ~4 W m⁻²
  spatial spread, `TSK` moving 0.26 K (0.34 K with radiation) in 20 s, `TSLB` layer 1 moving
  with it, `T2`/`TH2`/`Q2` varying.  Requires `isfflx = 1` — see §2.2.
- **A2. Direct oracle.** — done, `phase0/slab_port/oracle/`, job 5617475,
  `SLAB_DEVICE_ORACLE: PASS`.  Eight configurations (`NSOIL` = 1/2/6/26, `IFSNOW` 0/1 with
  snow on a third of the points and soil straddling 273.16 K, `radiation` true/false,
  all-land/all-water/mixed rows, `FLQC == 0` columns).  Host arms bit-identical under normal
  **and** strict codegen; three mutants each caught.
- **A3. The port.** — done, and it is three files, not one.  `SLAB1D`'s body moved verbatim
  into a `!$acc routine seq` `SLAB_COL`; `SLAB` drives it from one `collapse(2)` kernel;
  `SLAB1D` survives as a thin loop over the same routine, so `-DSLAB_HOST_ONLY` is a real
  isolation build.  `phys/module_sf_sfcdiags.F` and the three elementwise nests in
  `phys/module_surface_driver.F`'s `SLABSCHEME` branch went with it.
  - **Trap respected:** `SLAB` passes `TSLB(ims,1,j)` into a `(ims:ime,1:num_soil_layers)`
    dummy — sequence association across the j dimension.  The kernel indexes `TSLB(i,l,j)`
    directly through a private `TCOL`; the slice trick is not preserved.
  - **A trap the plan did not anticipate:** the pre-port scheme opens with a whole-j-row early
    exit, `XLDCOL = MIN over i of XLAND; IF (XLDCOL > 1.5) GOTO 90`.  A per-column kernel
    cannot have it.  It is redundant — an all-water row has `XLD1 = 0` in every column, and
    `CAPG`/`PSFC`/`THX`/`QX` are computed above the exit and `QSFC`/`CHKLOWQ` at label 90 in
    both paths — but that is an argument, so it is tested rather than asserted (§2.1).
  - **`present()` on the device:** the driver's fused `SFCEVP`/`ACHFX`/`ACLHF` nest had to
    split into three kernels, each guarded by its own host-side `present()` test.  An absent
    optional cannot be referenced inside a kernel even under a false branch.
  - **No run-time-sized automatic in a device routine:** `FLUX` is dimensioned by the module
    parameter `max_slab_soil_layers = 8`, never by the argument `num_soil_layers`, so it never
    lands on the device heap.  Both `SLAB` and `SLAB1D` abort above the bound.
- **A4. Gate.**  ~~Full seven-gate chain, exactly as the microphysics schemes ran it.~~
  **SUPERSEDED 2026-08-16 — use `phase0/UNIVERSAL_PORT_GATE.md`.**

  The seven-gate chain was fitted to the microphysics schemes' risk, not to ports in general.
  Three of its gates — calibration → independent no-margin policy freeze → fresh acceptance —
  exist for exactly one purpose: to stop you choosing a *tolerance* after seeing whether your
  change passes it.  A port whose claim is exactness has no tolerance to calibrate, so those
  three are inapplicable rather than skipped.  Nor was the chain ever a project-wide law: the
  16-row ledger carries three different evidence shapes, and `sfclay_wrapper`/`sfclay_core`
  were admitted as `accepted-existing-port` with **no packet at all**.

  The replacement is **four gates and one packet**: G1 ORACLE (both codegens, mutants must
  fail) → G2 BUILD (one-object arms, byte-identical everything else) → G3 MODEL (whole-model
  exact comparisons, plus a null control, an exercise proof and a masked-off proof) → G4 AUDIT
  (a *different* program re-derives the verdict; every stage pins the previous stage's artifact
  hashes).  Performance is measured under G4's interlock, never gated.

  Slab scores G1/G2/G3 PASS; G4 and the packet are outstanding, and are needed only if slab is
  to enter the combined-build ledger.  Keep the microphysics chain available for the case it
  was built for — when the honest claim is a bound rather than exactness.
- **A5. Performance, honestly scoped.** — done, and it resolved.  Job 5618037, 400³ on
  4 V100s, sole estimand `port` (candidate-host H vs candidate-GPU G), interleaved H G G H
  twice, steps 4–120 scored:

  | arm | run-median | floor–max | repeat span |
  |---|---:|---:|---:|
  | H | 0.24465 s/step | 0.24433–0.24494 | 0.00061 s |
  | G | 0.22658 s/step | 0.22632–0.22689 | 0.00057 s |

  **Δ = −0.01806 s/step, −7.384169%**, effect 29.6× the larger repeat span, arms not
  overlapping (slowest G faster than fastest H), one identical wrfout SHA per arm across both
  blocks.  The node was private — the job's first co-tenancy check said "shared", which was a
  bug in the check: `pbsnodes` lists one `jobs =` entry per allocated CPU slot, so this job's
  own `ncpus=16` showed as 16 entries.  Count distinct job IDs.

  **The plan's prior — "expect no meaningful arithmetic speedup" — was right about the
  mechanism and wrong about the size, because the scope was wrong.**  The holdout deleted is
  not SLAB but the whole slab path: SLAB, SFCDIAGS, and the three elementwise nests in the
  driver's `SLABSCHEME` branch, each of which walked the full tile of 2-D managed fields on the
  host once per step.  The instruction to report "below the repeat floor" if that is what the
  data says remains correct and did not apply here; the floor resolves this 30× over.

## 4. Phase B — unified Noah, `sf_surface_physics = 2`

Only start after A is landed and gated.  Roughly 5× the work of A.

> **STATUS 2026-08-17 — B1–B7 and L0-B are implemented.**  `NOAH_PORT_RESULTS.md` is the
> record; this section is the plan the work was done against.  §4.8 lists where the plan was
> wrong or incomplete, which is the part worth reading if you are continuing it.

### 4.0 TASK L0-B — the fixture blocker Noah hits before any kernel work

**The L0 fixture committed with slab (`02d6e63`) does NOT cover `sf_surface_physics = 2`.**
Verified against the source 2026-08-16, three independent reasons:

1. `init_soil_2_ideal` (`share/module_soil_pre.F:1766`) declares `ivgtyp, isltyp, vegfra,
   canwat, xice, snow` as `INTENT(OUT)` and assigns **only `smois` and `tslb`**.  `CASE(les)`
   does not set them either, so Noah would index its parameter tables with type 0.
2. `mminlu` is blank for the LES case.  `phy_init CASE(LSMSCHEME)` → `LSMINIT`
   (`module_sf_noahdrv.F:1895`) → `SOIL_VEG_GEN_PARM(MMINLU,'STAS')` scans `VEGPARM.TBL` for a
   `LUTYPE` equal to `MMINLU` and reads to end-of-file when none matches.  Blank matches
   nothing.
3. `VEGPARM.TBL`, `SOILPARM.TBL`, `GENPARM.TBL` and `LANDUSE.TBL` are not linked into any slab
   fixture directory.

Fix inside the existing `sf_surface_physics /= 0` guard, mirroring `CASE(convrad)`
(lines ~437–457): set `mminlu='USGS'`, `iswater=16`, `isice=24`, then per point `lu_index`,
`ivgtyp`/`isltyp` (18/8 land, 16/14 water), `vegfra`, `canwat`, `xice`, `snow`.

**Acceptance is the same bit-identity proof as L0** — the `sf_surface_physics = 0`
`wrfinput_d01` must remain `7387dbbd…efffee5`.  L0-B edits the same file slab depends on, so
slab's own gates must be re-run and must still pass.

**Setting `mminlu` lifts the `ideal_xland` constraint of §2.1.**  That constraint holds only
while `mminlu` is blank; `landuse_init` runs later (`module_physics_init.F:1426`) and sets
`XLAND` from `lu_index` (line 2098).  So Noah can have a genuine mixed land/water mask, and
real `THC`/`EMISS`/`MAVAIL`/`ZNT` variation from `LANDUSE.TBL` — which means Noah's ocean and
ice `CYCLE ILOOP` masks get exercised by the whole-model gate directly, not only by the
direct oracle.  Use it.

- **B1. Device call chain.**  `!$acc routine seq` on `SFLX` and its call tree
  (`ALCALC, CANRES, CSNOW, DEVAP, EVAPO, FRH2O, HRT, HSTEP, NOPAC, PENMAN, REDPRM, ROSR12,
  SHFLX, SMFLX, SNFRAC, SNKSRC, SNOPAC, SNOWPACK, SNOWZ0, SNOW_NEW, SRT, SSTEP, TBND, TDFCND,
  TMPAVG, TRANSP, WDFCND` — ~27 routines).  **`seq`, never `vector`.**  This project has
  already lost days to a `routine vector` race on Volta over shared state; that finding is
  binding here.
- **B2. Launch geometry.**  One gang per column, `vector_length(1)`, mirroring the accepted
  RRTMG SW/LW driver geometry.  Revisit only with a measurement.
- **B3. Parameter tables.**  Give the module-level `VEGPARM`/`SOILPARM`/`GENPARM` arrays an
  `!$acc declare create` and one `!$acc update device` immediately after the host reader in
  physics init.  They are read-only during the run, so this is a copy-once, not a residency
  problem.  Verify by mutating a table entry on the host after the update and proving the
  device result does **not** change (a positive control that the device copy is the one being
  read).
- **B4. Error paths.**  Replace the fatal call in the core and any reachable driver fatals with
  an `ierr` code reduced across gangs and raised on the host — the RRTMG pattern (22 abort
  sites became `ierr`).  A `STOP` inside a kernel is not portable and silently changes control
  flow.
- **B5. Masking.**  `CYCLE ILOOP` (ocean, ice, and the `SFLX_GLACIAL` branch) becomes an `IF`
  mask inside the kernel.  For the LES land fixture the glacial/sea-ice path is inert; keep it
  on the host initially and **assert** it is never taken in the gated configuration rather than
  assuming it.
- **B6. Iteration.**  `FRH2O`'s Newton loop and `ROSR12`'s tridiagonal sweep are per-column
  sequential — fine as-is.  Do not "optimise" the convergence test; a changed iteration count
  changes bits.
- **B7. Gate.**  `phase0/UNIVERSAL_PORT_GATE.md` — four gates and one packet, not the seven-gate
  chain (see A4).  **But Noah is the case where the microphysics specialisation may genuinely
  apply**: if Noah's honest claim turns out to be a bound rather than exactness — likely, given
  `FRH2O`'s Newton iteration and `ROSR12`'s tridiagonal sweep — then G3 must be split into
  calibration → independent no-margin freeze → fresh acceptance.  Decide that from the oracle's
  measured residual, not in advance.  Cold/frozen-soil coverage is mandatory: `FRH2O` and
  `SNOPAC` only execute below freezing, so a warm-only fixture leaves the hardest arithmetic
  untested — the WSM5/WSM7 `RE_SNOW` defects were both cold-regime-only and both would have
  passed a warm gate.

  **RESOLVED 2026-08-17: the calibration specialisation is NOT needed, and the reason is that
  every GATED claim is an exactness claim.**  The oracle measured the restructured core
  bit-identical to upstream on the host under both codegens, so the transcription gate needs no
  tolerance; the whole-model gate compares host-vs-host arms (P vs H, sP vs sH) plus an
  all-water fixture where Noah writes nothing and even the device arm must be byte-identical.
  The host-vs-device difference is real but is *reported and attributed*, never gated — so
  there is no tolerance to choose after seeing a result, which is the only thing the
  calibration → freeze → fresh-acceptance chain exists to prevent.

### 4.8 Where this plan was wrong or incomplete

Recorded 2026-08-17, from doing it.

- **B1 undercounted the call tree.**  The plan lists 27 routines; the actual set that needs
  `!$acc routine seq` is `SFLX` plus **28** callees — 29 directives.  `DEVAP_hydro` and
  `SFCDIF_off` are in the file but are never called and are correctly excluded.
- **B1 missed the run-time-sized locals, which are the real device blocker.**  Twelve local
  arrays in the call tree are dimensioned by the `NSOIL` dummy; inside an `acc routine seq`
  each is a per-thread device-heap allocation.  They all had to be bounded by a new
  compile-time `NSOLD`.  This is the same class of trap as slab's `FLUX`, but there is no
  single array — there are twelve, spread over eight routines.
- **B4 undercounted the abort sites and missed a `PRINT`.**  There are 5 reachable
  `FATAL_ERROR` sites in the core (not 7 — two of the seven are the `#define`s), and
  `FRH2O` also emits a `PRINT` from inside its Newton loop.  One of the five wrote a formatted
  message into the module-level `err_message` string first, which is both a cross-column race
  and a device formatted `WRITE`.
- **The plan did not mention `iloc`/`jloc` as a problem.**  §1 of this plan calls them
  "vestigial, not a race", which is right about upstream and wrong about the port: `SFLX`
  *assigns* them, so in a per-column kernel every gang races to write them.  They are removed.
- **`sh2o` is uninitialised in `wrfinput_d01`, but that turns out NOT to matter.**
  `init_soil_2_ideal` does not set it and the LES case never did.  The obvious conclusion --
  that every land column would start completely frozen, since `SMC - SH2O` is soil ice -- is
  WRONG, and was written down here before being checked: `LSMINIT` recomputes `SH2O` for every
  column from `TSLB` and `SMOIS`, and its `IF(.NOT.FNDSOILW)` guard is commented out
  (`module_sf_noahdrv.F:2634`), so the recomputation is unconditional.  L0-B sets `sh2o`
  anyway, for a self-consistent fixture and a meaningful sanity check, but it is not a fix.
- **`process_soil_ideal`'s `INTENT(OUT)` arguments force the placement of L0-B's second half.**
  It declares `xland, xice, vegfra, snow, canwat, ivgtyp, isltyp` as `INTENT(OUT)` and
  `init_soil_2_ideal` assigns none of them, so anything set before the call is formally
  undefined after it.
- **The guard has to be `== 2`, not `/= 0`.**  §4.0 says "inside the existing
  `sf_surface_physics /= 0` guard", which would have moved the slab port's published fixtures.
  Guarding on `== 2` makes both the `= 0` and the `= 1` identity proofs trivial.
- **Arms vary SIX objects, not two, and the reason is a linker symbol nobody had hit before.**
  nvfortran emits a module-consistency symbol `_<module>_<n>_` into every object that `USE`s a
  module.  The port changes `module_sf_noahlsm`'s public interface, so the number changes and
  every consumer compiled against the other interface fails to LINK -- not to compile:
  `undefined reference to '_module_sf_noahlsm_16_' from module_physics_init.o`.  An `nm` scan
  of the clean archive gives five consumers -- but that is the LINKER's requirement, not
  make's, and using it cost a further build: `main/depend.common`'s transitive dependents are
  EIGHT, adding `module_sf_noah_seaice` and `module_sf_noah_seaice_drv`, which `USE` the core
  for parameters that emit no consistency symbol yet still rebuild.  The closure that matters
  is the dependency graph's, not the symbol scan's.  The slab port met the same mechanism as a *cosmetic* difference in
  `ideal_em.o`; here it is a hard build failure, because the interface really changed.  Note
  `module_physics_init.o` is one of phys/Makefile's `-O0` files, so the closure must be driven
  by `make`, not by replaying a recovered compile line.
- **A resumed build must regenerate `phys/*.f90`, not trust it.**  `phys/<stem>.f90` is a build
  artefact.  After an arm loop aborts, it holds whatever the LAST ARM generated -- and the
  without-`-w` recompile check then compiles that, not the live `.F`.  On the resume that found
  this, the check reported four diagnostics against arm P's pre-port preprocessed driver
  (`Argument missing for formal argument noah_ierr`) which had nothing to do with the live
  source.  The same run also had to restore the canonical `main/*.mod` set first, for the same
  reason.  Both are the slab port's "resume job reused its own stale pin" trap in new clothes:
  a resume is only safe if every input it consumes is re-derived or hash-verified.
- **nvfortran objects are not reproducible byte-for-byte, and this project already knew.**
  Each embeds a compilation timestamp, a randomised module-consistency suffix and a temporary
  LLVM IR filename, so identical source with identical flags still yields different objects.
  UNIVERSAL_PORT_GATE section 2 states the rule; the slab port paid for it on `ideal_em.o`; and
  this build still aborted a COMPLETED six-arm loop on an object-hash equality check left over
  beside its own `.text` replacement.  A superseded check sitting next to its replacement is a
  booby trap: it fails on correct input and looks like diligence.
- **A resume that re-pins from the live tree can DESTROY the thing it is pinning.**  An
  aborted arm loop leaves the tree holding that arm's staged (pre-port) sources; re-pinning
  from it overwrote the frozen ported copies, and the ported driver then existed nowhere.  The
  build's own "identical to the reference -- the port did not take" check caught it, and the
  SHA-256 in `source_pins.sha256` -- written by the clean build and never rewritten on resume --
  made an exact reconstruction possible and verifiable.  Fixes: an EXIT trap that always
  restores the live sources, frozen copies treated as authoritative on resume, and a
  reconciliation that distinguishes "an arm staged it" from "someone edited it".
- **B3's positive control needed a second direction.**  Proving the device answer does not move
  when the host tables are corrupted is only half of it: the corruption must also be shown to
  change the HOST answer, or an inert corruption would pass silently.
- **A branch-coverage check on the oracle earned its place immediately.**  Three of the
  branches the case matrix claimed to reach were not reached on the first run (canopy `DRIP`,
  dewfall, negative `ETP`), for real structural reasons.  Without the check, "0 differing"
  would have been reported over code that never executed.

## 5. Validation rules carried over (non-negotiable)

The general set now lives in `phase0/UNIVERSAL_PORT_GATE.md` §4.  These are the LSM-specific
additions and amendments.

0. **AMENDED 2026-08-16 — "strict no-FMA decides bit-identity" is true only on one side of the
   host/device boundary.**  For slab it decides host-vs-host, and did: the restructured code is
   bit-identical to the pre-port code under normal *and* no-FMA codegen.  It does **not** decide
   host-vs-device, and cannot.  A probe over the argument ranges SLAB actually drives measured
   the device libm's `EXP` at up to 2 ULP from the host's on **26% of arguments** and `x**y` at
   1 ULP — *identically with and without* `-Mnofma` and device `nofma` — while integer powers
   and pure `+ - * /` were exact in both.  The residual is library divergence, not contraction,
   and no flag removes it.  Any scheme containing `EXP`, `LOG` or `**` inherits this floor.
   The cross-check that the attribution is right: the outputs with no transcendental in their
   dependency chain (`CAPG`, `CHKLOWQ`, `FLHC`, `FLQC`) were exact on the device in every arm.
   So: gate host-vs-host on exactness; name the mechanism and report an envelope for
   host-vs-device.
1. **Strict no-FMA arms decide bit-identity** *within* a placement.  Normal-build agreement is
   context, not proof — the WSM5 calibration that treated normal host/candidate as a source
   gate had to be redone.
2. **Rebuild without `-w`.**  A clean WRF compile log is not evidence the directives are sound.
   Check that the `.o` and the executable exist; an NVVM device-codegen failure leaves `rc=0`.
3. **Confirm the kernels exist.**  `-Minfo=accel` must show the expected generated-loop count
   with zero refused loops, recorded in the build manifest.
4. **Test decompositions, not just rank counts.**  1×2 specifically — that orientation is where
   the upstream `module_bc` defect lived, and it passed at 1×1, 2×1, 2×2 and rank-4.
5. **`physics_mmm` is a submodule.**  Slab and Noah live in `phys/`, so this port should not
   touch it — but if any edit lands there it is invisible to the parent repo and must be
   carried as a root patch file.
6. **No speed number without a validated field comparison behind it.**

## 6. Ordering and rough effort

| step | estimated | actual |
|---|---|---|
| L0 fixture + bit-identity proof | 0.5 day, 1 short job | **done** — 1 job, but 3 attempts (stale-pin and `ideal_xland`) |
| A1–A3 slab oracle + port | 1 day, 2 jobs | **done** — 2 oracle jobs; the port is 3 files, not 1 |
| A4–A5 slab gate + performance | 1–2 days, ~5 jobs | **G1/G2/G3 + performance done** — 1 clean build (~75 min) + 2 ideal-arm resumes + 1 validation + 1 perf |
| G4 audit + packet | — | **outstanding**, ~1 day, needed only to enter the ledger |
| B1–B6 Noah port | 3–5 days | not started |
| B7 Noah gate | 2 days, ~5 jobs | not started |

What the estimate missed: not the physics, but the harness.  The clean build had to be
recovered first (§4 of `SLAB_PORT_RESULTS.md`), and three separate harness bugs each produced
confident, wrong-looking-correct output before being caught.  Budget for that, not for the
kernel.

Slab was worth doing on its own: it completes the LES surface stack, and its fixture work (L0)
plus the `ideal_xland` finding (§2.1) are prerequisites for Noah anyway.

## 7. Explicitly not claimed and not attempted

Options 3–8; `lsm_mosaic`; urban (`module_sf_bep*`, `module_sf_bem`), lake, and ocean coupling;
sea-ice and glacial branches; `SFLX_GLACIAL`; restart-file behaviour of the new soil state;
nesting; A100; and any real-data (`real.exe`) land surface configuration.  The current LES
configuration runs `sf_surface_physics = 0`, so nothing in this phase changes the validated
default path — it adds a path that no existing gate exercises.

Added 2026-08-16, from what Phase A actually touched:

- **`SFCDIAGS` is shared.**  The port parallelised its single column-local nest, and that nest
  is also called from the driver's `LSMSCHEME` and PX branches.  Those branches are not
  exercised anywhere in this tree and are not gated here.  The change to them is a pure loop
  parallelisation with arithmetic and branch structure untouched, and the validated default
  path (`sf_surface_physics = 0`) has no matching `CASE`, so it never calls `SFCDIAGS` at all.
- **G4 audit and the packet** (`UNIVERSAL_PORT_GATE.md`) are not done for slab.  Until they
  are, slab must not enter `accepted_source_inputs.tsv`.
- **Decomposition beyond 2×2 is untested for slab.**  The whole-model gate ran 4 ranks only.
  Rule 4 of §5 — test 1×2 specifically — has **not** been applied to this port.
- **`num_soil_layers /= 5`** aborts by design in the ported `SLAB`/`SLAB1D`; upstream
  `init_soil_depth_1` already required 5.  Behaviour above the compile-time bound of 8 is
  untested because it is unreachable.
- **Restart** with the new soil state is untested, as it was before.
