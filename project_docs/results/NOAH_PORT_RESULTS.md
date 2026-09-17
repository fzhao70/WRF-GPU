# PHASE LSM / B — the unified Noah LSM (`sf_surface_physics = 2`) on the GPU

Written 2026-08-17.  Companion to `PHASE_LSM_PLAN.md` §4, which fixed the scope, to
`SLAB_PORT_RESULTS.md`, which is the pattern this follows, and to `UNIVERSAL_PORT_GATE.md`,
which is the acceptance procedure.

Working area: `phase0/noah_port/`.  Direct oracle: `phase0/noah_port/oracle/`.

> **STATUS — READ THIS FIRST.  Updated 2026-08-17, all four gates closed.**  **G1** (oracle,
> job 5621843), **G2** (controlled build, job 5629370), **G3** (whole model, job 5630684) and
> **G4** (independent audit, `NOAH_PORT_AUDIT: PASS`, 385 checks, 0 failed) are all **PASS**,
> and the packet is written.  Performance: **−27.866 %** on the 400³ all-land LES step
> (job 5630685), resolved at 39.4× the repeat span.
>
> Getting there took three failed gate runs, all of them worth reading: G3 job 5626319 (21
> failures — the capability test disabled the kernel in **every** run, so that job's `EXACT`
> comparisons are **vacuous**, §6.4), G3 job 5629393 (1 failure — a Stage-5 assertion upstream
> itself cannot satisfy, §6.5), and the first G4 round (a stale tracked snapshot plus the
> auditor's own copy of that same false expectation, §6.6).
>
> **Still outstanding for the ledger: the four modified sources are UNCOMMITTED.**  Until they
> are committed, `build_private_combined_wrf.pbs`'s `TRACKED_STATUS_SHA` and `TRACKED_DIFF_SHA`
> pins stay broken.

---

## 0. What changed in the tree

Four tracked files:

| file | change |
|---|---|
| `phys/module_sf_noahlsm.F` | the core: `!$acc routine seq` on `SFLX` and its 28-routine call tree; every run-time-sized local array bounded by the new compile-time `NSOLD`; five `FATAL_ERROR` sites and one `PRINT` replaced by a `NOAH_IERR` bitmask; the module-level `iloc`/`jloc` race removed; the parameter tables given a device image |
| `phys/module_sf_noahdrv.F` | the driver: a new `NOAH_COL` (`!$acc routine seq`) holding one column of `lsm`'s `ILOOP`, driven from one `collapse(2)` kernel; a host-side capability test; the upstream loop retained as the fall-back; `NOAH_RAISE_IERR`; the table upload wired into `SOIL_VEG_GEN_PARM` |
| `phys/module_surface_driver.F` | the elementwise nest in the `LSMSCHEME` branch becomes four `collapse(2)` kernels |
| `dyn_em/module_initialize_ideal.F` | **task L0-B**: the LES ideal case gains the land-use and soil state Noah needs — guarded by `sf_surface_physics == 2` |

`phys/physics_mmm` is untouched, so there is no submodule patch to carry.

Pre-port reference: commit **`afe3c7cc4f76c54fdbeff8ba371a1a00243155d1`**, recovered by
`git show`, never from `HEAD` — the moment the port is committed, `HEAD` *is* the ported
source and every "did anything change?" check starts comparing the change against itself.

---

## 1. The port

### 1.1 Shape

`sfclayrev`/slab, not RRTMG.  A Noah column is a few dozen scalars plus a handful of
4-element soil arrays, so one thread per column works with no slot pool, no device-heap
descriptor and no batching driver.  `lsm`'s `JLOOP`/`ILOOP` becomes one
`parallel loop gang vector collapse(2)` over the tile, calling `NOAH_COL` once per column.

The soil columns are gathered into contiguous per-thread arrays before the call and
scattered after.  That is not an optimisation: `SMOIS` is `(ims:ime, 1:nsoil, jms:jme)`, so
sequence-associating `SMOIS(I,1,J)` to a `(1:NSOIL)` dummy would stride by `ime-ims+1`
instead of 1 — the same trap the slab port recorded for `TSLB`.

### 1.2 The compile-time soil bound, and why it is not optional

Twelve local arrays in the call tree were dimensioned `(1:NSOIL)`, i.e. by a dummy argument.
Inside an `acc routine seq` those are **device-heap allocations, one malloc per column per
call**.  All twelve are now `(1:NSOLD)` with `NSOLD = 20` a module parameter; the dummy
arguments keep their `(1:NSOIL)` shape, which costs nothing.  `SFLX` returns `NOAH_IERR`
bit 1 rather than overrunning if a caller ever exceeds the bound, and mutant M4 (§3.2) is
the negative control that proves that path fires.

Noah itself requires `NSOIL = 4` (`init_soil_depth_2` aborts otherwise), so 20 is a wide
margin.

### 1.3 Aborts became an error code

`SFLX` and `REDPRM` reached five `FATAL_ERROR` sites from the compute path, and `FRH2O`
emitted a `PRINT` from inside its Newton loop.  A host abort is not reachable from a device
kernel and a `STOP` inside one silently changes control flow, so each site now sets a bit in
`NOAH_IERR`, which is `IOR`-reduced across the tile and decoded on the host by
`NOAH_RAISE_IERR`:

| bit | meaning | was |
|---:|---|---|
| 1 | `NSOIL` exceeds `NSOLD` | new to the port |
| 2 | `SNDENS > 1`: snow depth less than the water equivalent | `FATAL_ERROR` |
| 4 | `SOILTYP > SLCATS` | `FATAL_ERROR` |
| 8 | `VEGTYP > LUCATS` | `FATAL_ERROR` |
| 16 | `SLOPETYP > SLPCATS` | `FATAL_ERROR` |
| 32 | `NROOT > NSOIL` | `FATAL_ERROR` |
| 64 | `FRH2O` fell back to the explicit Flerchinger solution | `PRINT`, then continue |
| 128 | a land-ice column reached the GPU path | new to the port |

**Bit 64 is deliberately not fatal.**  Upstream printed it and carried on, so raising it
would be a behaviour change in the harsher direction.  Every other bit replaced an abort and
stays fatal.  The three table-bound bits `RETURN` immediately rather than continuing, because
indexing `BB`/`NROTBL`/`SLOPE_DATA` out of range would be a device memory fault rather than a
wrong number.

`REDPRM`'s `NROOT > NSOIL` site also wrote a formatted message into the module-level
`err_message` string — a shared variable written from every column, i.e. a race, and a device
formatted `WRITE` besides.  Both are gone.

### 1.4 The parameter tables

`VEGPARM`/`SOILPARM`/`GENPARM` are module (static) data, and `mem:managed` does **not**
migrate statics — only heap allocations.  The tables get `!$acc declare create` and one
`!$acc update device` (`NOAHLSM_TABLES_TO_DEVICE`), called from the end of
`SOIL_VEG_GEN_PARM`, which is the last host write to any of them for the whole run.

A grep over the core confirms the tables are referenced only by `REDPRM`; `SHDTBL`,
`NATURAL` and `LCZ_1..11` are referenced only by the driver's per-column kernel.  Both sets
are covered.

**This is verified by a positive control, not asserted** — see §3.3.

### 1.5 The capability test is the safety argument

`NOAH_COL` implements the non-urban, non-FASDAS, non-hydro, non-glacial configuration and
nothing else.  Everything else falls through to the **original loop**, which is upstream code
with one change (the `NOAH_IERR` raise moved to the call site).  So no capability is lost and
no configuration silently gets a partial scheme.  The test is:

```
SF_URBAN_PHYSICS /= 0        -> host      fasdas /= 0            -> host
any non-zero IRR_CHAN entry  -> host      WRF_HYDRO defined      -> host
NSOIL > NSOLD                -> host      any land-ice column    -> host
```

The `IRR_CHAN` row read `PRESENT(IRR_CHAN)` until 2026-08-17, and that clause is
unconditionally true — it disabled the kernel in every run ever made.  See **§6.4**.  Both it
and the land-ice row are now scans of the tile, not properties of the argument list.

The glacial exclusion is a **scan of the tile** for a column with `VEGTYP == ISICE`, not an
assumption — `PHASE_LSM_PLAN.md` B5 asked for exactly that.

`-DNOAH_HOST_ONLY` sets `NOAH_ON_HOST`, which turns the `if()` clause on both kernels false.
OpenACC then executes the *same* loops, with the *same* private and reduction semantics, on
the host.  That is the isolation build: one source, one call site, and it separates a
transcription error in `NOAH_COL` from a device-vs-host arithmetic difference.

### 1.6 The two structural changes, and the argument for each

1. **`CYCLE ILOOP` becomes a mask.**  Upstream's sea-ice branch sets `SH2O = 1` and
   `LAI = 0.01` and then `CYCLE`s, skipping the whole tail.  A per-column routine has no loop
   to cycle, so the tail is guarded by `DID_SFLX`.  The set of statements executed is
   identical.
2. **The `*_RURAL` tile copies are not made.**  `TSK_RURAL`, `HFX_RURAL`, `QFX_RURAL`,
   `LH_RURAL`, `EMISS_RURAL`, `GRDFLX_RURAL` and `ALB_RURAL` are `lsm`-local arrays read
   **only** by the `SF_URBAN_PHYSICS` 2/3 blocks, and those configurations take the host
   fall-back.  Nothing reaching a model output field depends on them.

Everything else is a loop interchange.  A mechanical comparison of the assignment targets in
upstream's `ILOOP` against `NOAH_COL` accounts for every one: the differences are the
`X` → `X_C` renaming, the urban/FASDAS/hydro variables listed above, the glacial branch, and
the soil scatter that moved to the caller.

### 1.7 Traps respected

- **`routine seq`, never `vector`** — binding, from the Volta routine-vector race.
- **`present()` cannot be evaluated on the device.**  `rc2`/`xlai2` are OPTIONAL, so the
  `PRESENT()` test stays on the host and the write is its own small kernel; the tile scratch
  it needs is `ALLOCATABLE`, not automatic, because an automatic array may live on the stack
  and stack memory is not managed.
- **`iloc`/`jloc`**: module-level scalars that `SFLX` assigned and nothing ever read — four
  occurrences in the whole file, two of them the declaration.  In a per-column kernel every
  gang would race to write them.  Removed, with the OpenMP `threadprivate` that went with
  them.
- **FASDAS scalars are loop-carried upstream.**  `SFLX` writes `QFX_PHY` and `HCPCT_FASDAS`
  *unconditionally*, so upstream really does carry a value across `ILOOP`.  Making them
  per-column locals is safe **only** because the GPU path requires `fasdas == 0`, under which
  nothing ever reads them.

---

## 2. Task L0-B — the fixture Noah needs and slab's did not provide

The L0 fixture committed with the slab port (`02d6e63`) does **not** cover
`sf_surface_physics = 2`, for three independent reasons, each verified against the source:

1. `init_soil_2_ideal` (`share/module_soil_pre.F:1766`) declares `ivgtyp, isltyp, vegfra,
   canwat, xice, snow` as `INTENT(OUT)` and assigns **only** `smois` and `tslb`.  `CASE(les)`
   does not set them either, so Noah would index its parameter tables with type 0.
2. `mminlu` is blank for the LES case, and `LSMINIT` → `SOIL_VEG_GEN_PARM(MMINLU,'STAS')`
   scans `VEGPARM.TBL` for a `LUTYPE` equal to `MMINLU`, reading to end-of-file when none
   matches.  Blank matches nothing.
3. `VEGPARM.TBL`, `SOILPARM.TBL`, `GENPARM.TBL` and `LANDUSE.TBL` are not in any slab fixture
   directory.

### 2.1 The guard is on `== 2`, not on `/= 0`, and that is load-bearing twice

`sf_surface_physics = 0` must stay bit-identical because ~40 gates in this project pin a
`wrfinput_d01` SHA-256.  **And `sf_surface_physics = 1` must stay bit-identical too**, because
the slab port's fixtures and its published gate results were audited and committed on
2026-08-16 and must not silently move.  Guarding L0-B on `== 2` makes both proofs trivial,
and both are checked (§4.1).

### 2.2 Placement is forced, not stylistic

`process_soil_ideal` declares `xland, xice, vegfra, snow, canwat, ivgtyp, isltyp` as
**`INTENT(OUT)`** and `init_soil_2_ideal` assigns none of them — so every one is formally
undefined on return even though the call never writes them.  Anything set *before* the call is
therefore unsafe to rely on afterwards.  Only `xland` has to be set earlier (`init_soil_2_ideal`
reads it), and it is re-asserted after.  Everything else — the vegetation and soil types, the
snow state, `shdmin`/`shdmax`, and `tmn` — is set **after** the call.

### 2.3 `sh2o` — set for consistency, but NOT load-bearing

Noah integrates `SMC - SH2O` as soil ice, and `init_soil_2_ideal` sets `smois` and `tslb` and
never touches `sh2o`, so `wrfinput_d01` would carry the registry's zero.  L0-B sets
`sh2o = smois` above freezing and `sh2o < smois` in the cold fixture.

**But this is belt-and-braces, not a fix for a real defect, and the first version of this
document said otherwise.**  `LSMINIT` recomputes `SH2O` for every column from `TSLB` and
`SMOIS` — `FRH2O`'s Newton solve below 273.149 K, `SH2O = SMOIS` above it — and its
`IF(.NOT.FNDSOILW)` guard is **commented out** (`module_sf_noahdrv.F:2634` and its `ENDIF` at
2688), so the recomputation is unconditional.  A zero `SH2O` in `wrfinput_d01` would therefore
have been repaired before the first timestep.  What L0-B's assignment actually buys is a
self-consistent `wrfinput_d01` and a fixture-sanity check that means something; it does not
prevent an all-frozen soil column, because nothing would have.

### 2.4 Setting `mminlu` lifts the `ideal_xland` constraint

`SLAB_PORT_RESULTS.md` §2 records that a mixed land/water LES mask is impossible, because
`phy_init` overwrites `XLAND` from the `ideal_xland` scalar.  That holds **only while `mminlu`
is blank**.  With `mminlu = 'USGS'`, `landuse_init` runs later
(`module_physics_init.F:1426`) and sets `XLAND = 1` where `lu_index /= iswater` and 2 where it
is (line 2098).  So Noah gets a genuine mixed mask, and real `THC`/`EMISS`/`MAVAIL`/`ZNT`
from `LANDUSE.TBL` (`ivgtyp = 18`, 'Wooded Wetland': `THERIN = 5`, `SFZ0 = 40` cm,
`SFEM = 0.95`, `SLMO = 0.35`) instead of one domain-wide constant.

`MMINLU`, `ISWATER` and `ISICE` reach `wrf.exe` as global attributes: `output_wrf.F` writes
them and `input_wrf.F` reads them back through `nl_set_*`.  Verified in the source before the
fixture was built, because a silent break there would have made every mixed-mask result a lie.

`ideal_xland` carries the mask selector.  It is a plain integer with no range check anywhere
in the tree, so this needs no Registry change:

| `ideal_xland` | mask |
|---:|---|
| 1 | all land |
| 2 | all water |
| 3 | mixed — west half land, east half water |
| 4 | all land, snow-covered and below freezing |
| 5 | mixed, snow-covered |

4 and 5 exist because `SNOPAC`, `SNOWPACK`, `SNFRAC`, `SNOWZ0` and `FRH2O`'s Newton solve are
unreachable above freezing, and both cold-regime microphysics defects this project has found
would have passed a warm-only gate.

### 2.5 Fixtures

All 100³ LES, 20 steps at `dt = 1 s`, `mp_physics = 0`, `isfflx = 1`.

| fixture | `sf_surface_physics` | `ideal_xland` | radiation | purpose |
|---|---|---|---|---|
| `fix0_ctl` | 0 | 1 | off | the project's existing configuration; L0-B identity proof |
| `fix0_flux` | 0 | 1 | off | null control: `lsm` is never called, so all arms must agree |
| `fix1_flux` | 1 | 1 | off | **slab identity proof** and a second null control |
| `fix2_land` | 2 | 1 | off | all land — the main gate |
| `fix2_rad` | 2 | 1 | RRTMG lw+sw | real `GSW`/`GLW` into `CANRES`'s solar term |
| `fix2_mix` | 2 | 3 | off | genuine mixed mask — the open-water branch at whole-model scale |
| `fix2_water` | 2 | 2 | off | masked-off proof: Noah writes nothing, so even the **device** arm must be byte-identical |
| `fix2_snow` | 2 | 4 | off | cold and snow-covered |

`fix0_ctl`, `fix0_flux` and `fix1_flux` are **byte-identical to the slab port's published
namelists**, so the identity proofs compare like with like.

`isfflx = 1` is deliberate.  At this project's usual `isfflx = 2` the surface layer skips its
whole flux block, `FLHC`/`FLQC` stay zero and the surface energy budget is degenerate — the
scheme would run and validate nothing.

---

## 3. G1 — the direct oracle

`phase0/noah_port/oracle/` drives the pre-port `SFLX` (module renamed, otherwise identical to
the pinned commit) and the ported `SFLX` over identical pinned inputs in one process, and
compares **46 output fields over 24 cases** bit-for-bit.

The two module copies differ from their tracked sources in exactly two places, and the audit
re-derives that: the `module_model_constants`/`module_wrf_error` `USE` block becomes seven
`PARAMETER`s with the identical values plus a fatal stub, and the module is renamed.  Both
copies get the **same** parameter tables, generated by `make_oracle_tables.py`, which parses
the real `VEGPARM.TBL`/`SOILPARM.TBL`/`GENPARM.TBL` in `SOIL_VEG_GEN_PARM`'s own read order
and records their SHA-256 in the generated file.

### 3.1 The transcription is exact

| arm | codegen | result |
|---|---|---|
| `host_normal` | `-O2 -tp=skylake -acc=gpu -gpu=…mem:managed` + `-DNOAH_ORACLE_HOST` | **0 differing values, all 24 cases** |
| `host_strict` | the same plus `-Mnofma` and device `nofma` | **0 differing values, all 24 cases** |

So the restructured core — 29 routines given `acc routine seq`, twelve locals re-bounded,
five aborts and a `PRINT` turned into an error code, a module-level pair of scalars deleted —
is **the same code**, bit for bit, under both codegens.

### 3.2 The case matrix reaches the branches it claims — checked, not asserted

A comparison that reports "0 differing" proves nothing unless the code ran.  The oracle
counts, from the **reference side's outputs**, how many cases reached each hard branch, and
fails if any mandatory one is zero.  The first run of this check **failed**, which is the
point of having it: `canopy_DRIP`, `dewfall` and `negative_ETP` were never reached.  The
causes were real and were fixed in the case matrix, not in the check —

- at `dt = 1 s` the canopy intercepts ~2.5e-6 m against a `CMCMAX` of 2.5e-4 m, so `DRIP` was
  structurally unreachable; two cases now use `dt = 1800 s`, inside Noah's documented
  `dt <= 3600 s` limit;
- `ETP < 0` needs the air wetter than saturation **at the surface**, which the original dew
  case did not provide.

Coverage as it now stands (cases out of 24):

| branch | cases | branch | cases |
|---|---:|---|---:|
| snowpack present | 5 | surface runoff | 8 |
| snowmelt | 5 | baseflow runoff | 24 |
| sublimation `ESNOW` | 5 | canopy `DRIP` | 2 |
| precip-snow flux `FLX1` | 4 | dewfall | 1 |
| freezing rain `FLX2` | 1 | negative `ETP` | 1 |
| soil ice present | 6 | transpiration | 17 |
| | | direct evaporation | 20 |

`FRH2O`'s Flerchinger fall-back is **reported and not required**: it counts the Newton solve
failing to converge in 10 iterations, and forcing it would mean choosing inputs for which
*upstream* does not converge either.  It was not reached, and that is stated rather than
papered over.

### 3.3 Negative controls — four mutants, each caught

| mutant | what kind of thing it changes | change | caught (differing values) |
|---|---|---|---:|
| M1 | a **constant** | `T2V = SFCTMP*(1+0.61*Q2)` → `0.62` | 298 |
| M2 | a **branch** | `SHDFAC >= SHDMAX` → `>` | 69 |
| M3 | a **loop bound** | `SSTEP`'s soil-water update starts at layer 2 | 195 |
| M4 | the **port's own machinery** | `NSOLD` 20 → 3, so the `NOAH_IERR` overflow path must fire | 753, and `ierr = 1` on every case |

M4 is a control on the *new* code specifically: nothing upstream has an equivalent.

### 3.4 The device residual, and what it is

The device arms are not bit-identical to the host, and `-Mnofma` plus device `nofma` does not
remove it:

| arm | differing values (of ~1500 compared) |
|---|---:|
| `gpu_normal` | 55 |
| `gpu_strict` | 37 |

The 55 → 37 drop is contraction; the 37 that survive `-Mnofma` are the floor.  Worst effects
on `gpu_strict`:

| field | differing | max ULP | max abs | max rel |
|---|---:|---:|---|---|
| `FLX3` | 1 | 80 | 1.22e-03 W m⁻² | 6.9e-06 |
| `SHEAT` | 3 | 46 | 7.32e-04 W m⁻² | 5.1e-06 |
| `ETP` | 1 | 224 | 4.27e-04 W m⁻² | 1.5e-05 |
| `SSOIL` | 14 | 60 | 2.59e-04 W m⁻² | 4.8e-06 |
| `ETA` | 1 | 149 | 7.10e-05 W m⁻² | 1.5e-05 |
| `T1` | 3 | 1 | 3.05e-05 K | 1.0e-07 |

The largest relative difference anywhere is 1.5e-05.  **`STC`, `SMC`, `SH2O` and `SMAV` — the
prognostic soil state — never differ at all**, nor do `SNCOVR`, `ALBEDO`, `ALB`, `EMISSI`,
`EMBRD`, `Z0BRD`, `XLAI`, `SHDFAC`, `SNOTIME1`, `RIBB`, `FDOWN`, `EC`, `ESNOW`, `DRIP`, `DEW`,
`FLX1`, `FLX2`, `RUNOFF3`, `RC`, `PC`, `RCSOIL`, `SOILW` or `SOILM`.

**Attribution is measured, not inferred.**  `noah_trans_probe` evaluates every operation the
core performs on the host and on the V100 over the argument ranges Noah drives, 20 000 points
each:

| operation | fraction differing | max ULP | max rel |
|---|---:|---:|---:|
| `EXP(x)`, x ∈ [-20, 3] | **31.1 %** | 2 | 1.71e-07 |
| `ALOG10(x)`, x ∈ [1e-4, 10] | **38.9 %** | 3 | 2.64e-07 |
| `LOG(x)`, x ∈ [1e-4, 10] | 1.1 % | 1 | 1.19e-07 |
| `x**y`, x ∈ [0.02,1], y ∈ [2.79,11.55] | 6.1 % | 1 | 1.17e-07 |
| `x**(-1/BX)`, x ∈ [1e-3, 2] | 3.2 % | 1 | 1.18e-07 |
| `x**2.25`, x ∈ [0.02, 1] | 6.3 % | 1 | 1.18e-07 |
| `SQRT(x)` | 0 | 0 | 0 |
| `x**1.5` | 0 | 0 | 0 |
| **CONTROL** `x**4` (integer power) | **0** | 0 | 0 |
| **CONTROL** pure `+ - * /` | **0** | 0 | 0 |

**Every one of those numbers is identical under normal and `-Mnofma` codegen.**  So the
mechanism is the device libm, not contraction: an operation that contraction could touch
(the pure-arithmetic control) is exact in both, and the operations that do differ do not care
about the flag.  The 55 → 37 drop between the normal and strict *field* envelopes is the
contraction contribution on top of that floor.

Demanding host/device bit-identity for Noah would therefore be a false gate, and no ULP bound
is written down for it, because a bound chosen after seeing the result is exactly what
`UNIVERSAL_PORT_GATE.md` §4 rule 1 forbids.  **The device-side exactness claim this port does
gate on is the all-water fixture** (§4.3), where Noah writes nothing and the device arm is
required to be byte-identical.

### 3.5 Positive control on the device table copy

`declare create` + `update device` is only real if the kernel reads the device image.  The
control corrupts four tables in the **host** copy after the update and requires **both**
directions:

- the host arm's answer **must** change (otherwise the corruption is inert and the control
  proves nothing);
- the device arm's answer **must not move by a single bit**.

**Result:** `host_corrupt` moves **618** values — the corruption is real — while `gpu_corrupt`
reproduces `gpu_normal`'s envelope **line for line, all 46 fields, total_differing 55 both
times**.  `TABLE_DEVICE_COPY: PASS`.  The kernel reads its own device image of the tables.

The first attempt at this control failed for an instructive reason: the corruption tripped the
oracle's own `check_tables_agree` guard, which exists to prove the reference and ported modules
start from identical tables.  The corruption now runs *after* that check.

---

## 4. G3 — whole-model validation

*(status: see §7)*

Six `wrf.exe` arms × the Noah fixtures, 4 ranks on 4 V100s, plus the two `ideal.exe` arms.

### 4.1 The two identity proofs

- `sf_surface_physics = 0`: `wrfinput_d01` must be `7387dbbd…efffee5` for `fix0_ctl` and
  `fix0_flux` under **both** initializer arms — the value the slab port published and ~40
  gates pin.
- `sf_surface_physics = 1`: the `fix1_flux` `wrfinput_d01` must be byte-identical across the
  initializer change.  This is what L0-B's `== 2` guard exists for.

### 4.2 Which path actually ran

`lsm` reports `NOAH_PATH=DEVICE`, `NOAH_PATH=HOST_KERNEL` or `NOAH_PATH=UPSTREAM_FALLBACK`
on the first timestep, and the gate requires the right one per arm.  **Without this a
capability test that wrongly returned `.FALSE.` would route arm G through the upstream host
loop and every comparison below would pass vacuously, with both sides running the same
code.**  The pre-port arm cannot print the line at all, which is checked too.

### 4.3 Gated comparisons — all required EXACT

| comparison | what it proves |
|---|---|
| `fix0_flux` P vs G | null control: `lsm` is never called; tests the experiment, not the change |
| `fix1_flux` P vs G | second null control: the Noah port did not disturb the accepted slab path |
| all five `fix2_*`, P vs H | the transcription, on the host, normal codegen |
| all five `fix2_*`, sP vs sH | the transcription with contraction removed |
| `fix2_water` sH vs sG, H vs G | the masked-off proof — Noah writes nothing over water, so the **device** arm must be byte-identical |

### 4.4 Reported, not gated

`fix2_land`, `fix2_rad`, `fix2_mix`, `fix2_snow` × (sH vs sG, H vs G, sP vs sG) — Noah on the
device on one side.  A non-finite value is still a defect in any mode and is checked.

---

## 5. Performance

*(status: see §7)*

One estimand: `port` = candidate-host (arm H) vs candidate-GPU (arm G), 400³ LES on 4 V100s,
interleaved H G G H twice, steps 4–120 scored.  Both binaries contain the restructured code
and differ in exactly three archive members, so the restructuring is held constant and the
difference is the whole effect of moving the scheme to the device.  Each run must also report
the expected `NOAH_PATH`, and the timed binaries must hash to the ones the model gate passed.

---

## 6. Build and validation harness

| script | what it does |
|---|---|
| `phase0/noah_port/build_noah_arms.pbs` | one clean full build, then six `wrf.exe` arms and two `ideal.exe` arms |
| `phase0/noah_port/validate_noah.pbs` | the two identity proofs, fixture sanity, whole-model runs, the path proof, exact comparisons over every variable and record, and the exercise/masked-off proofs |
| `phase0/noah_port/perf_noah.pbs` | separated performance under the G4 interlock |
| `phase0/noah_port/oracle/noah_oracle_v100.pbs` | the direct oracle, four mutants, the table positive control and the attribution probe |
| `phase0/noah_port/audit_noah_port.py` | G4 — a different program re-deriving every claim |

Arms:

| arm | core + driver source | codegen | Noah runs on |
|---|---|---|---|
| `P` | pre-port (pinned commit) | normal | host |
| `H` | ported, `-DNOAH_HOST_ONLY` | normal | host |
| `G` | ported | normal | device |
| `sP`/`sH`/`sG` | the same three | `-Mnofma` + device `nofma` | — |

### 6.1 Arms vary SIX objects, and only two of them are a choice

nvfortran emits a **module-consistency symbol**, `_<module>_<n>_`, into every object that
`USE`s a module, and the object defining the module must define that exact symbol.  This port
changes `module_sf_noahlsm`'s public interface — `SFLX` gains an argument, `NSOLD` and
`NOAHLSM_TABLES_TO_DEVICE` appear — so its symbol number changes.  The first attempt at the
arm build therefore died at the **link**, not the compile:

```
undefined reference to `_module_sf_noahlsm_16_'   from module_physics_init.o
```

The clean build's consumers had been compiled against the ported interface; arm P supplied the
pre-port one.  An `nm` scan of the clean archive gives the exact consumer set —

```
module_physics_init.o   module_sf_clm.o   module_sf_noahdrv.o
module_sf_noahlsm_glacial_only.o          module_surface_driver.o
```

**But the symbol scan is not the right definition, and using it cost another build.**  `make`
works off `main/depend.common`, and the transitive dependents of `module_sf_noahlsm.o` there are
**eight**, not five: `module_sf_noah_seaice.o` and `module_sf_noah_seaice_drv.o` are also
prerequisites of `module_surface_driver.o` and `USE` the core for parameters that emit no
consistency symbol.  They rebuild whether the linker needs them to or not, so they differ
between arms exactly like the rest.  The closure is therefore defined by the **dependency
graph**, computed from `depend.common` and confirmed against what an arm actually compiled:

```
module_sf_noahlsm  module_sf_noahlsm_glacial_only  module_sf_clm
module_sf_noah_seaice  module_sf_noah_seaice_drv  module_sf_noahdrv
module_surface_driver  module_physics_init
```

Six of the eight have sources this port never stages.  Rather than assert that they are
therefore harmless, the build **checks** it, twice: their preprocessed source must be
byte-identical to arm P's, and their `.text` must be byte-identical across arms of the same
codegen — so the only difference is the consistency symbol and the relocations naming it.
That is the same argument, and the same check, the slab port used for `ideal_em.o`; the audit
re-derives both with `objcopy` rather than trusting the build job's word.

One detail decided the implementation: `module_physics_init.o` is built by `phys/Makefile`'s
`FCNOOPT` (`-O0`) rule and never sees `FCOPTIM`.  Replaying a recovered compile line would have
silently rebuilt it at the wrong optimisation level, so the closure is driven by `make` — the
core object becomes the newest file and `make` computes the closure itself.  The build then
requires exactly as many compiles as there are names in the closure, and every one of them to
be one of those names, so a stale object cannot quietly reduce what an arm rebuilds.  For the
same reason the strict arms' `-Mnofma` count is **derived from the log** (one per `-O2` compile)
rather than written down: hard-coding it would have to be edited every time the closure moves,
and a hard-coded number that is merely *consistent* with a wrong closure proves nothing.

This also means `module_surface_driver.o` is **no longer common to all arms**, which is
strictly better than the design it replaces: it is now rebuilt per arm from one source, and
under the strict arms it is compiled with `-Mnofma` like everything else.

### 6.2 The clean build is resumable, but only because the resume is verified

The clean build takes ~75 minutes and is the single provenance every arm derives from, so when
the arm loop aborted twice the question was whether to redo it.  `NOAH_RESUME_CLEAN_BUILD=1`
keeps it — and is safe only because it is *checked*, which is the trap the slab port paid for
(its resume job restored the initializer from the pin the ORIGINAL build had taken, so an edit
made in between was silently overwritten and the next binary came from the pre-edit source).
On resume this build:

- requires every clean-build artefact it needs to be present;
- **re-pins the candidate sources from the live tree and requires them to equal the pins the
  clean build recorded** — if a source moved since, the clean archive no longer matches it and
  the run aborts rather than mixing provenances;
- restores the canonical `main/*.mod` set and the frozen `libwrflib.clean.a` before doing
  anything, and again before every arm;
- **regenerates `phys/<stem>.f90` from the live `.F` with the build's own rule** before the
  without-`-w` check;
- and still requires each arm to compile exactly the six closure objects by name.

The last two are not hypothetical.  `phys/*.f90` is a build artefact: after the arm loop
aborted it held **arm P's pre-port** preprocessed driver, and the without-`-w` check duly
compiled that against the canonical (ported) core interface and reported four diagnostics —
`Argument missing for formal argument noah_ierr` — that had nothing whatever to do with the
live source.  A check reporting a real-looking failure about the wrong file is worse than no
check, and it is only visible if you go and look at what it compiled.

### 6.2b nvfortran objects are not reproducible, and I asserted that they were

The arm loop completed all six arms and then aborted on a check of mine that **can never
pass**: `glacial_only.o identical between H and G`.  H and G share that file's source and its
flags, so the objects "should" be identical — but nvfortran embeds three non-deterministic
things in every object:

| what | H | G |
|---|---|---|
| compilation timestamp | `08/17/2026  11:11:31` | `08/17/2026  11:14:30` |
| randomised module-consistency suffix | `_…_f90_54dd` | `_…_f90_3a2d` |
| temporary LLVM IR filename | `nvfortran_7_j6cgNUL4O.ll` | `nvfortranJoRkPrHs7X8f.ll` |

`.text` was **byte-identical**, and those three strings were the *only* differences.

`UNIVERSAL_PORT_GATE.md` §2 already records the rule — *"Objects compiled from identical
source are not always byte-identical… Compare `.text`, not the object."* — and the slab port
had already paid for it once on `ideal_em.o`.  I wrote the correct `.text` comparison for the
closure members **and then left an object-hash check from an earlier draft sitting right after
it**.  The object-hash checks are gone; `.text` is the invariant, and the "did the port take?"
question is now also answered from `.text` (the core's and the driver's must *differ* between
P and G) rather than from an object hash that would differ no matter what.

The general shape is worth naming: **a superseded check left in place beside its replacement
is a booby trap.**  It fails on correct input, and because it looks like diligence it gets
believed.

### 6.3 A harness bug destroyed a ported source, and the pins are why it came back

Worth recording in full, because it is the most expensive kind of harness failure and the
recovery depended entirely on discipline that had been put in place for other reasons.

**What happened.**  An arm loop aborts with the live tree holding that arm's staged sources —
for arm P, the *pre-port* core and driver.  The resume path then re-pinned the candidate
sources **from the live tree**, so `build/work/module_sf_noahlsm.ported.F` and
`…noahdrv.ported.F` were overwritten with the pre-port files.  The port's ported driver then
existed nowhere: not in git (uncommitted), not in the tree (staged over), not in the frozen
work copies (overwritten), and not in any preprocessed `.f90` (all regenerated since).

**What caught it.**  The build's own check —
`module_sf_noahlsm.ported.F is identical to the reference -- the port did not take` — which
exists precisely because a candidate that equals its own reference makes every arm comparison
vacuous.  It fired on the first run after the overwrite.

**What made recovery possible, and exact.**  `build/source_pins.sha256`, written by the
original clean build and never rewritten on a resume, still held the SHA-256 of both ported
files.  With those as targets:

- the **core** was recovered by inverting `make_oracle_sources.py`'s two documented edits on
  `oracle/noah_new.F90` — the oracle's derived copy turned out to be a complete, faithful
  record of the ported source;
- the **driver** was rebuilt from `module_sf_noahdrv.pre.F` by replaying the port's edits, with
  `ref/noah_col.body.F.snapshot` supplying `NOAH_COL` verbatim.

Both reconstructions hash **byte-for-byte** to the pinned values — `60d82439…` and
`5ac3a0c0…` — so the clean build's provenance is intact and nothing had to be rebuilt.

**What changed so it cannot recur.**

1. An `EXIT` trap restores the live sources whatever happens to the arm loop — abort, signal or
   walltime kill.  A run can no longer leave the tree staged.
2. On resume the frozen copies are **authoritative and are never re-taken from the live tree**.
3. On resume the live tree is *reconciled* against them, with exactly three outcomes per file:
   equals the frozen ported copy (fine); equals the frozen reference (an aborted arm staged it —
   restore and say so); equals neither (it was **edited** since the clean build — abort, because
   the frozen archive was not built from it).

The general lesson is the one this project keeps relearning in new costumes: **a pinned hash is
not bureaucracy, it is the only thing that can tell you what a lost artefact was.**  Had the
pins been re-taken on resume "to keep them current", the ported driver would simply be gone.

### 6.4 The capability test disabled the kernel in every run — G3 job 5626319

**This is the most important defect this port has produced, and the harness caught it exactly
as designed.**

`validate_noah.pbs` Stage 3 greps each run's log for the `NOAH_PATH=` line and requires
`DEVICE` in the device arm and `HOST_KERNEL` in the isolation arm.  Job 5626319 got
`UPSTREAM_FALLBACK` from **every arm on every Noah fixture** — 20 failures.  The cause is one
line of the host capability test, `phys/module_sf_noahdrv.F`:

```fortran
IF ( PRESENT(IRR_CHAN) )       NOAH_USE_GPU = .FALSE.
```

`IRR_CHAN` is `OPTIONAL` in `lsm`'s interface, but the actual argument
`module_surface_driver.F:3053` supplies is `IRRIGATION_CHANNEL`, a **plain local array**
declared at `module_surface_driver.F:1525` — not an optional dummy, so it is always present.
`PRESENT(IRR_CHAN)` is therefore **unconditionally `.TRUE.`** and the kernel was disabled in
every run the port has ever made.

What makes this worth writing down is what Stage 4 said while Stage 3 was failing: **all 26
field comparisons reported `EXACT`, 0 of 318/320/384 field-records changed.**  Of course they
did — both sides were running the same upstream host loop.  A gate consisting only of field
comparisons would have returned a clean, confident, entirely vacuous PASS, and the port would
have entered the ledger with its kernel never once executed.  The `NOAH_PATH` line exists
precisely because that failure mode is invisible from the outputs; the comment above it in the
source says so, and it was right.

The fix tests the channel's **activity**, not its presence.  Upstream reads `IRR_CHAN(i,j)` in
the `ILOOP` forcing head (`:1040`), *before* the land/water split, so it reads every column of
`its:ite × jts:jte`; and when the entry is zero its `ELSE` branch leaves `IRRIGATION_CHANNEL`
at the `0.0` assigned at `:756`, which is exactly what `NOAH_COL` assumes.  So an all-zero
channel over the tile is bit-for-bit the configuration `NOAH_COL` implements.  The test is now
a scan over the same elements upstream reads — the same shape as the land-ice exclusion, which
is a scan for the same reason.

Second failure, harness only: Stage 5 raised `KeyError: 'SFCRUNOFF'` on all five fixtures.
That variable is not in the em_les output set — the wrfout carries `SFROFF` and `UDROFF`.  It
was fetched and never used, so a dead statement aborted the whole stage.  Now fetched under the
right names and **reported, not gated**: a fixture with no rainfall can legitimately hold
`SFROFF` at zero, and gating that would be a false gate.

Both fixes require a full arm rebuild — the resume path correctly refuses, because a candidate
source moved and the clean archive was not built from it.  Rebuild is job **5629370**.

### 6.5 The re-run, and a Stage-5 assertion that upstream cannot satisfy

Job **5629370** (rebuild) returned `NOAH_ARM_BUILD: PASS`, eight distinct arms.  Job
**5629393** (G3 re-run) then produced the first non-vacuous whole-model evidence this port has
ever had:

- **All 20 `NOAH_PATH` checks now pass** — `DEVICE` in the six device arms, `HOST_KERNEL` in
  the six isolation arms, on all five Noah fixtures.  The kernel is executing.
- **Transcription is exact.**  `P_vs_H` is `EXACT` on every fixture under both codegens —
  0 of 318/320/384 field-records changed, `fix2_land`, `fix2_rad`, `fix2_mix`, `fix2_water`,
  `fix2_snow`, plus the two `= 0`/`= 1` identity fixtures.  `NOAH_COL` run on the host is
  bit-identical to the upstream loop in a whole-model run, not just in the oracle.
- **The device-side exactness gate holds**: `fix2_water_H_vs_G` and `fix2_water_sH_vs_sG` are
  `EXACT` — the all-water fixture, where Noah writes nothing.
- **`H_vs_G` differs within the expected envelope, and is reported, not gated.**  Noah's own
  fields sit at ~1e-6 relative (worst seen: `LH` 5.2e-06 rel / 9.3e-06 W m⁻², `ACHFX`
  6.1e-06 rel).  The eye-catching rows in the log — `max_rel≈2`, `max_ulp≈1.9e9` — are `U`,
  `V` and `W` with `max_abs` ≤ 8.2e-05 m s⁻¹: near-zero denominators in a chaotic LES field,
  not a 200 % error.  **Do not quote those two numbers without the `max_abs` beside them.**

The single gated failure was Stage 5, on `fix2_rad` (`SMOIS never moved`) and `fix2_snow`
(`soil layer 1 never moved on land`, `SMOIS never moved`).  **Checked directly against arm P,
which is upstream code: it produces exactly the same zeros** —

| fixture | arm | `SMOIS(1)` Δmax | `TSLB(1)` Δmax |
|---|---|---|---|
| fix2_land | P / H / G | 7.152557e-07 | 3.356934e-04 |
| fix2_rad  | P / H / G | 0.000000e+00 | 8.850098e-04 |
| fix2_snow | P / H / G | 0.000000e+00 | 0.000000e+00 |

So the assertions were false about the **model**, not about the port.  `SMOIS` starts at 0.300
everywhere and `ulp(0.3)` in float32 is 3.0e-08; with no precipitation the tendency over these
fixtures' run length is below the output's resolution.  Under a 10 cm snowpack the same is true
of layer-1 soil temperature — `ulp(283 K)` is 3.1e-05 K.

Amended: the soil-temperature assertion is skipped where the fixture starts snow-covered, and
the soil-water assertion now requires the **pathway's signature** — `SMOIS` moved *or* `SFROFF`
*or* `UDROFF` non-zero, all three of which a Noah that never ran would leave at zero.  And,
structurally, **Stage 5 now runs on arm P as well as arm G and requires both to pass**: an
assertion upstream cannot satisfy is a broken assertion, and this makes that impossible to
mistake for a port defect again.  Verified against the retained outputs of 5629393 before
resubmission: 10 of 10 PASS.  Re-run is job **5630684**, with performance chained behind it as
**5630685** (`afterok`, arm hashes pinned at submission).

### 6.6 The audit's first round: a stale snapshot, and the same false expectation again

`NOAH_PORT_AUDIT: FAIL (377 checks, 3 failed)` on the first run, in two groups.

**Group 1 — the tracked harness snapshot was stale**, in three files: `validate_noah.pbs`
(§6.5's amendment), and `build_noah_arms.pbs` and `audit_noah_port.py`, which had drifted
during the previous session's incident recovery.  `snapshot_harness.sh` refreshes it; the
check exists so the tracked `diagnostics/noah_port/` really is the harness that ran, and it
was doing its job.

**Group 2 — the auditor carried its own copy of the exercise expectation**, and it failed on
`fix2_rad` and `fix2_snow` for exactly the reason §6.5 records: it required
`tslb1_delta_land > 0` **and** `smois1_delta_land > 0`, which upstream arm P does not satisfy
either.  **This is the independent auditor working as intended** — it reached the same
conclusion from its own code rather than inheriting the validator's, and it refused to accept
a claim on the validator's say-so.

The amendment is a strengthening, not a relaxation, and the distinction matters because a
porter loosening the gate that judges the port is the exact failure this project guards
against.  The new criterion keeps a positive requirement — TSK moved, `GRDFLX` and `LH`
non-zero, and the soil-water pathway showing *something* (`SMOIS` moved, or `SFROFF`, or
`UDROFF`), all of which a Noah that never ran leaves at zero — and **adds a check the old one
did not have**: the auditor now computes the same signature for arm **P** and requires arm G's
zero/non-zero pattern to match it field by field.  So the port cannot silently lose a pathway
upstream exercises, and no expectation this auditor holds can be contradicted by upstream
without being caught here instead of blamed on the port.

Second round: `NOAH_PORT_AUDIT: PASS (385 checks, 0 failed)`.

### 6.7 Coverage extensions, 2026-08-17 — what the four passing gates did not reach

With all four gates closed, the honest reading of the envelope was: 20 timesteps, one
decomposition, and a capability test whose exclusions were verified **only by grepping the
source for the right strings**.  That last one is the same check that passed while the
`IRR_CHAN` clause was inverted (§6.4), so it is not a hypothetical gap.  Five additions:

**To G2/G4, over artefacts the build already retained — no rebuild.**

- **Refused-loop scan.**  `PHASE_LSM_PLAN.md` §5 rule 3 asks for the generated-loop count *and*
  zero refused loops; only the first half had ever been implemented.  A refused loop compiles,
  links, runs and gives the right answer — serially and silently.  The per-arm compile logs are
  now held to **zero** `Accelerator restriction` / `not parallelizable` / `Loop not
  parallelized`, and all six arms pass.  The whole-tree clean build is **not** held to zero and
  its refusals are pinned instead: `{'cldprmc': 10, 'rtrnmc': 1}` — RRTMG, predating this port
  and out of its scope — so a *new* refusal anywhere becomes visible instead of vanishing into
  the noise.
- **Device code is in the arm that claims it.**  `NOAH_PATH` proves at run time which path
  executed; nothing proved at build time that the path is even present.  Measured from the
  objects, `__pgi_uacc_*` being the OpenACC launch/data entry points and `sm_70.cubin` the
  device image:

  | arm | driver `__pgi_uacc` | driver device image | core `__pgi_uacc` |
  |---|---|---|---|
  | P / sP | 0 | **none** | 0 |
  | H / sH | **0** | yes | 4 |
  | G / sG | **11** | yes | 4 |

  The driver's 0-vs-11 is the isolation build's whole claim, now verified in the object:
  `-DNOAH_HOST_ONLY` removes the **launches**, it does not merely steer past them at run time.
  The core keeps its 4 in both because the parameter tables' `declare create` / `update device`
  is not conditioned on `NOAH_ON_HOST`.

**To G3, as a new Stage 6 — harness only, no source change.**

- **6a, the fall-back positive control.**  An all-land-ice domain must route to the upstream
  loop, and the ported binary must then reproduce upstream **exactly**, because on that path it
  runs upstream's own code.  Land-ice is the trigger because it is the **only** exclusion
  reachable without a source change, and establishing that took ruling the others out:
  `SF_URBAN_PHYSICS` needs `URBPARM.TBL` and urban input; **`fasdas` is a *derived* rconfig**
  (`grid_sfdda == 2`, i.e. surface-FDDA input files) and cannot be set directly; `NSOIL > NSOLD`
  is impossible because `init_soil_depth_2` requires `NSOIL = 4`; and **a non-zero `IRR_CHAN` is
  unreachable from the namelist alone** — `channel_irrigation` returns 0 unless
  `IRRIGATION(i,j) >= 0.001` and that field is zero in an ideal run.  Worth recording plainly:
  *the clause whose inversion caused §6.4 cannot be made to fire in this fixture family at all.*
  The fixture perturbs `wrfinput_d01` (`IVGTYP` = `LU_INDEX` = 24 on every land column), which
  is a fixture change, not a source change, so it needs no rebuild and cannot disturb the arms.
- **6b, the `ICE == 1` branch**, which §8 recorded as "exercised only by inspection".  The
  all-water fixture's `SEAICE` is set to 1.0 everywhere.  The input field is **`SEAICE`, not
  `XICE`** — a dry run of the perturbation against a real fixture raised `KeyError: 'XICE'`,
  which is why it was dry-run before a five-hour job consumed it.
- **6c, a 1×2 decomposition** — rule 4, the orientation where the upstream `module_bc` defect
  lived and which passed at 1×1, 2×1, 2×2 and rank-4.  Every earlier run used 4 ranks with no
  `nproc_x`/`nproc_y`, i.e. WRF's own 2×2.  The fixture reuses `fix2_land`'s `wrfinput`
  verbatim: `ideal.exe` runs on one rank, so a namelist carrying `nproc_y = 2` would abort it —
  only the `wrf.exe` run is decomposed.
- **6d, 600 steps instead of 20**, to put the soil-water pathway above float32 output
  resolution rather than relying on the §6.5 pathway-signature workaround.

Each of 6a–6d gates a `P_vs_H` (or, for 6a, `P_vs_G`) **EXACT** comparison, and all four are
added to the auditor's `GATED_MODEL`, so G4 re-derives them independently rather than trusting
the job.  Stage 6 uses a soft runner: one extension failing records a failure instead of
aborting the job and losing the other three.

---

## 7. Gate status

| gate | status |
|---|---|
| **G1 ORACLE** | **PASS** — job 5621843, `NOAH_DEVICE_ORACLE: PASS`.  Both host arms exact over 24 cases × 46 fields; all four mutants caught; branch coverage complete; the device table copy proved in both directions; the residual attributed to the device libm and shown codegen-invariant.  **Unaffected by the 2026-08-17 capability-test fix** — the oracle exercises the core (`module_sf_noahlsm.F`), which did not change |
| **G2 BUILD** | **PASS** — job **5629370**, the rebuild after the §6.4 fix.  `NOAH_ARM_BUILD: PASS`, eight distinct arms.  (Job 5622740's earlier PASS describes the pre-fix source and no longer describes the tree.)  Arm hashes in `build/arm_hashes.tsv`: H `428a7299…`, G `e48fd4ac…` |
| **G3 MODEL** | **PASS** — job **5630684**, `NOAH_VALIDATION: PASS`.  34 whole-model runs over 8 fixtures; all 20 `NOAH_PATH` checks (`DEVICE` / `HOST_KERNEL`); `P_vs_H` **EXACT** on every fixture under both codegens; `fix2_water_H_vs_G` **EXACT**; Stage 5 10/10 including arm P.  (Two earlier failures on the way: 5626319, 21 failures, the capability test never admitted a column — §6.4, and its `EXACT` rows are **vacuous**; 5629393, 1 failure, a Stage-5 assertion upstream itself cannot satisfy — §6.5) |
| **G4 AUDIT** | **PASS** — `NOAH_PORT_AUDIT: PASS (385 checks, 0 failed)`, packet `phase0/noah_port/NOAH_PORT_PACKET.md`, transcript `NOAH_PORT_AUDIT.txt`.  Two rounds: the first found the tracked harness snapshot stale (3 files) and its own copy of the false exercise expectation (§6.6) |
| performance | **MEASURED** — job **5630685**, `NOAH_PERFORMANCE: DONE`.  400³ LES, all-land, 120 steps, interleaved H G G H × 2 on a node proved private.  H 0.27708 s/step, G 0.19987 s/step, **delta −0.07721 s/step = −27.866 %**, effect 39.4× the larger repeat span.  Estimand is candidate-host → candidate-GPU, not upstream → GPU |
| packet | **WRITTEN** — `NOAH_PORT_PACKET.md`, 17 KB, regenerated by the passing audit |

---

## 8. Not claimed, not attempted

- `lsm_mosaic`, urban (`SF_URBAN_PHYSICS` 1/2/3), FASDAS, WRF_HYDRO, the irrigation channel,
  and `SFLX_GLACIAL` — all excluded by the host capability test and served by the unchanged
  upstream loop.  None is gated here.
- Sea-ice columns (`ICE == 1`) are handled in the kernel, but no fixture produces one, so that
  branch is exercised only by inspection.
- The `module_surface_driver.F` nest is built once and is byte-identical in every arm, so it
  is **not** gated by the arm comparison.  This is the same gap the accepted slab port carries.
  The change is a pure loop parallelisation with the arithmetic and branch structure untouched.
- Decomposition testing (rule 4: 1×2 specifically) — see §7.
- Restart behaviour with the new soil state.
- `real.exe` land-surface configurations, nesting, A100.
