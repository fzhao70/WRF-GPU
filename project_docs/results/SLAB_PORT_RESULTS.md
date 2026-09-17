# PHASE LSM / A — the thermal-diffusion slab (`sf_surface_physics = 1`) on the GPU

Written 2026-08-16.  Companion to `PHASE_LSM_PLAN.md`, which fixed the scope, and to
`SESSION_2026-08-16_HANDOFF.md` §8.4, which listed this as one of two independent next
tracks.

Working area: `phase0/slab_port/`.  Direct oracle: `phase0/slab_port/oracle/`.

---

## 0. What changed in the tree

Four tracked files:

| file | change |
|---|---|
| `phys/module_sf_slab.F` | the port: new `SLAB_COL` (`!$acc routine seq`), `SLAB1D` becomes a thin loop over it, `SLAB` drives it from one `collapse(2)` kernel |
| `phys/module_sf_sfcdiags.F` | one `collapse(2)` directive on the existing 2-m diagnostic nest |
| `phys/module_surface_driver.F` | the three elementwise nests in the `SLABSCHEME` branch become four kernels (the fused `ACHFX`/`ACLHF` nest splits, because `present()` cannot be evaluated on the device) |
| `dyn_em/module_initialize_ideal.F` | task L0: the LES ideal case now initialises `xland` and the soil state — **guarded by `sf_surface_physics /= 0`** |

`phys/physics_mmm` is untouched, so there is no submodule patch to carry.

Live source SHA-256 as validated:

```
e81f10a65f90aac0450b7f0b99012c76fe0af3eddb5f999ae696bba06deb129a  phys/module_sf_slab.F
2fd4dbe2a3a56ea12a9a690d49528a9deee04c8a64b184caa40fd0d072743afb  phys/module_sf_sfcdiags.F
846f9309ab31a1fc1f5039b806e4edb9483eced33583d2f033ddf2e4f6e27d2c  phys/module_surface_driver.F
fb6bb301f621dc0dae9ecca856ffa6f0a8d2e1cd6341f52ab94f577776ced2a0  dyn_em/module_initialize_ideal.F
```

References the arms were built against:

```
c44f26777b163234da249373b09a02fa92cb953209bd35a6fe3c30c2158200cb  module_sf_slab.F        @ git HEAD
bf626347bfe3bc66921bafb71fb29bf46b057a22b74abd55abcc47c3c1385f5e  module_initialize_ideal.F @ git HEAD
```

The live tree now carries arm `G` as `main/wrf.exe` and arm `iL` as `main/ideal.exe`.

**COMMITTED as `02d6e63900d9633c58934a8b15025d99b638a913`** on `phase8-rrtmg-sw-inatm`, parent `0f861a8a72f9cba2bee49981b0e97981adce5ea0`.
All four blobs in that commit are byte-identical to the audited sources above, and the audit
re-runs PASS against the committed tree (177 checks, 0 failed).

**Version-control interlock — only ONE value needs repinning.**
`build_private_combined_wrf.pbs` pins three values and aborts if they move.  Committing
*restored* two of them: while the four files sat modified in the working tree they broke
`TRACKED_STATUS_SHA` and `TRACKED_DIFF_SHA`, and absorbing them into HEAD returns the tree to
exactly the state those pins were taken in (the sole remaining tracked change is the
pre-existing ` T run/CAMtr_volume_mixing_ratio` typechange, untouched by this work).

| pin | pinned value | now | action |
|---|---|---|---|
| `HEAD_SHA` | `0f861a8a…` | `02d6e63900d9633c58934a8b15025d99b638a913` | **must be repinned** |
| `TRACKED_STATUS_SHA` | `bd6b8efd…` | `bd6b8efd…` | unchanged |
| `TRACKED_DIFF_SHA` | `8eeb64f6…` | `8eeb64f6…` | unchanged |

Editing the script to repin `HEAD_SHA` also changes `COMBINED_BUILD_SCRIPT_SHA`
(`2ced8d71…`), which is supplied at submission — so the submitter must use the new script
hash.  That script is a frozen, audited admission-layer artefact and has deliberately **not**
been edited here.

**The pre-port reference is now a pinned commit, not `HEAD`.**  Both `audit_slab_port.py`
(`--reference-commit`) and `build_slab_arms.pbs` (`SLAB_REF_COMMIT`) default to `0f861a8a72f9cba2bee49981b0e97981adce5ea0`.
This had to change before the commit: once the port is in `HEAD`, a `HEAD`-relative recovery
silently starts comparing the change against itself, and every "did anything change?" check
would pass vacuously.

---

## 1. The port

### 1.1 Shape

`sfclayrev`, not RRTMG.  The per-column working set is a handful of scalars plus a
5-element `FLUX` array, so thread-per-column works with no slot pool, no device-heap
descriptor and no batching driver.

`SLAB1D`'s body — about ten successive `DO n I=its,ite` loops carrying fifteen rank-1
`(its:ite)` automatics between them, plus a `DO ITSOIL / DO I / DO L` soil sub-timestep
nest — moved verbatim into `SLAB_COL`, which handles one column.  Every automatic became a
thread-local scalar; `FLUX(its:ite,L)` became `FLUX(L)`; each `IF(XLD1(I).LT.0.5) GOTO n`
(a CYCLE, `n` being the loop-terminating label) became an `IF` mask.  No cross-`i`
dependence existed anywhere, so the whole thing is a loop interchange plus fusion.

`SLAB1D` keeps its original signature and is now a thin `DO I` loop over the same
`SLAB_COL`.  That makes it both the host fall-back and the **isolation-build oracle**:
compiling with `-DSLAB_HOST_ONLY` runs the restructured code on the CPU, which separates a
transcription error from a device-vs-host arithmetic difference.

### 1.2 The one structural argument that had to be made

The pre-port scheme opens with a whole-`j`-row early exit:

```
XLDCOL = MIN over i of XLAND(i)
IF (XLDCOL .GT. 1.5) GOTO 90        ! every point in this row is water
```

A per-column kernel cannot have that.  It does not need it: if a row is entirely water then
every column in it has `XLAND >= 1.5`, so `XLD1 = 0` and every guarded block is skipped
point by point anyway.  `CAPG`, `PSFC`, `THX` and `QX` are computed *above* the early exit
in both paths, and `QSFC`/`CHKLOWQ` are computed at label 90 in both paths.  The row test
therefore carries no information the column mask does not.

This is not left as an argument.  The direct oracle drives a row that is entirely water, a
row that is entirely land, and mixed rows, in every case.

### 1.3 Traps respected

- **`TSLB` sequence association.**  The pre-port `SLAB` passes `TSLB(ims,1,j)` into a
  `(ims:ime,1:num_soil_layers)` dummy — sequence association across the `j` dimension.  The
  kernel does **not** preserve that trick; it indexes `TSLB(i,l,j)` directly, through a
  private `TCOL(1:num_soil_layers)`.
- **No run-time-sized automatic in a device routine.**  `FLUX` is dimensioned by the
  module parameter `max_slab_soil_layers = 8`, not by the argument `num_soil_layers`, so it
  never lands on the device heap.  Both `SLAB` and `SLAB1D` abort if a caller exceeds the
  bound; there is no silent overrun and no silent larger-than-8 fall-back.
- **`routine seq`, never `vector`.**  Binding, from the Volta routine-vector race.
- **`present()` on the device.**  The driver's fused `SFCEVP`/`ACHFX`/`ACLHF` nest was
  split into three kernels, each guarded by its own host-side `present()` test, because an
  absent optional cannot be referenced inside a kernel even under a false branch.

---

## 2. Task L0 — the fixture that did not exist

The LES ideal case sets only `tsk` and `tmn`; it never called `process_soil_ideal`, and
`slabinit` has an empty body, so `sf_surface_physics = 1` on this case would have
integrated an uninitialised soil column.

Two guarded blocks in `dyn_em/module_initialize_ideal.F` fix it:

1. In `ideal_landmap: CASE (les)` — set `xland`.
2. After `ideal_surfacet: CASE(les)` — call `process_soil_ideal`.  It has to be **there**
   and not in `ideal_landmap`, because `init_soil_1_ideal` interpolates `tslb` between
   `tsk` and `tmn`, which are only assigned in the later SELECT.

**Two statements in `PHASE_LSM_PLAN.md` §2 are wrong and were not followed.**  The plan
says `CASE(quarter_ss)` calls `process_soil_ideal` at lines 463 and 559 and offers
`quarter_ss` as a fall-back fixture "which already initialises soil".  It does not: there
are exactly two `process_soil_ideal` call sites in the file and they belong to
`CASE(convrad)` and `CASE(seabreeze2d_x)`.  `quarter_ss` initialises no soil either, so it
was never available as a fall-back.  (Also worth knowing: both existing callers invoke
`process_soil_ideal` *before* their own `tsk`/`tmn` are assigned, which is an upstream
ordering bug — do not copy that placement.)

**The guard is load-bearing.**  Roughly 40 gates in this project pin a `wrfinput_d01`
SHA-256.  Its acceptance is a bit-identity proof, not a code review: the pre-L0 and L0
`ideal.exe` arms must produce a byte-identical `wrfinput_d01` on the
`sf_surface_physics = 0` configuration.

**A mixed land/water LES mask is impossible, and finding that out changed the fixture design.**
An early version of L0 wrote a rectangular land patch; every point of it came back as land at
runtime.  `mminlu` is blank for the LES case, so `landuse_init` never runs, and `phy_init`
instead does

```
XLAND(i,j) = float(config_flags%ideal_xland)      ! module_physics_init.F:1259
```

unconditionally for every non-restart, non-moved domain.  Whatever `xland` an ideal case
writes into `wrfinput_d01` is overwritten at model start by **one domain-wide scalar**.

So L0 now sets `xland` from `model_config_rec%ideal_xland`, which keeps `wrfinput_d01`
consistent with what the model will use and gives `init_soil_2_ideal` — which *reads* `xland`
— the right value on the Noah path.  The ocean mask, which is exactly the branch the `XLDCOL`
argument above rests on, is covered two other ways: a dedicated `ideal_xland = 2` whole-model
fixture, and the direct oracle, which drives all-land, all-water and mixed rows in one call.

Fixtures (all 100³ LES, 20 steps at `dt = 1 s`, `mp_physics = 0`):

| fixture | `sf_surface_physics` | `isfflx` | `ideal_xland` | radiation | purpose |
|---|---|---|---|---|---|
| `fix0_ctl` | 0 | 2 | 1 | off | the project's existing configuration; L0 identity proof |
| `fix0_flux` | 0 | 1 | 1 | off | null control: slab is never called, so all arms must agree |
| `fix1_flux` | 1 | 1 | 1 | off | slab with real `FLHC`/`FLQC`; `radiation=.false.` branch |
| `fix1_rad` | 1 | 1 | 1 | RRTMG lw+sw | slab with `RADSWTCH=1`, non-zero `GSW`/`GLW` |
| `fix1_water` | 1 | 1 | **2** | off | masked-off proof: every column water, so SLAB must leave `TSK`/`TSLB` untouched — and the **device** arm must be byte-identical, since over water SLAB owns only `CAPG`/`QSFC`/`CHKLOWQ`, none of which involve a transcendental |

`isfflx = 1` is deliberate.  At the project's usual `isfflx = 2` the surface layer skips its
flux block entirely, so `FLHC` and `FLQC` stay zero, `HFX = QFX = LH = 0` and the surface
energy budget is degenerate — the scheme would run and validate nothing.

---

## 3. Results

### 3.1 Direct oracle — the transcription is exact

`phase0/slab_port/oracle/` drives the pre-port `SLAB` (renamed `SLAB_REF`, otherwise
byte-identical to git HEAD) and the ported `SLAB` over identical pinned inputs in one
process, and compares every INOUT field bit-for-bit.  Eight configurations: `DELTSM` giving
`NSOIL` = 1, 2, 6 and 26 (the `NSOIL > 1` cases are the only way to reach the `ITSOIL > 1`
branch where `HFX`/`QFX` accumulate across soil sub-timesteps), `IFSNOW` 0 and 1 with snow
cover on a third of the points and soil straddling 273.16 K, `radiation` true and false,
all-water / all-land / mixed rows, and `FLQC == 0` columns to reach the `QSFC` else branch.

**Host arms (job 5617455, V100 node, WRF's own flags):**

| arm | codegen | result |
|---|---|---|
| `host_normal` | `-O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,mem:managed` + `-DSLAB_HOST_ONLY` | **every output bit-identical, all 8 cases** |
| `host_strict` | the same plus `-Mnofma` and device `nofma` | **every output bit-identical, all 8 cases** |

The same identity also holds on a login node at `-O0`, `-O2`, `-O3 -tp=skylake`,
`-O2 -Mnofma` and `-O2 -tp=skylake -Mnofma`, for both the `SLAB1D` path and the flattened
kernel path executed serially.

**Negative controls.**  Three mutants of the ported source were each caught, on the device
and on the host, and each in the field it should move:

| mutant | change | caught | signature |
|---|---|---|---|
| M1 | `CAPG = 5.9114E7*THC` → `5.9115E7` | 2 439 values | `CAPG` itself moves (816 values, max_abs 80 J K⁻¹ m⁻³) — the only case where `CAPG` is not exact |
| M2 | the `IFSNOW` clamp on `TSLB(1)` disabled | 956 values | `TSLB` max_rel 7.2e-02, `HFX` max_rel 0.94 |
| M3 | the land mask on the final `TSK` block widened to include water | 962 values | `TSK` max_rel 1.09e+03, i.e. ocean skin temperature now moves |

The oracle job gates in both directions: host arms must be exact, device arms must
**not** be exact *and* must stay inside the envelope (`CAPG`/`CHKLOWQ`/`FLHC`/`FLQC`
exact — those have no transcendental upstream, so drift there would not be libm
divergence; `TSK`/`TSLB` within 4 ULP; every field within max_rel 1e-4), and all three
mutants must be caught.  `SLAB_DEVICE_ORACLE: PASS`.

### 3.2 Direct oracle — the device residual, and what it is

The device arms are **not** bit-identical to the host, and `-Mnofma` plus device `nofma`
does not remove it.  Complete per-field envelope over all eight cases (job 5617475):

| field | normal: values / max ULP / max rel | strict: values / max ULP / max rel |
|---|---|---|
| `CAPG` | 0 / 0 / 0 | 0 / 0 / 0 |
| `CHKLOWQ` | 0 / 0 / 0 | 0 / 0 / 0 |
| `FLHC` | 0 / 0 / 0 | 0 / 0 / 0 |
| `FLQC` | 0 / 0 / 0 | 0 / 0 / 0 |
| `TSLB` | 2 / 1 / 1.09e-07 | 1 / 1 / 1.08e-07 |
| `TSK` | 8 / 2 / 2.18e-07 | 2 / 1 / 1.13e-07 |
| `HFX` | 391 / 269 / 2.70e-05 | **3 / 22 / 1.96e-06** |
| `QSFC` | 68 / 16 / 1.15e-06 | 65 / 16 / 1.13e-06 |
| `LH` | 89 / 55 / 5.52e-06 | 89 / 55 / 5.52e-06 |
| `QFX` | 92 / 92 / 5.50e-06 | 93 / 92 / 5.50e-06 |
| **total** | 650 | 253 |

Two distinct mechanisms are visible in that table.  **`HFX` collapses from 391 differing
values to 3 when contraction is removed** — most of its normal-build spread is FMA, and
`-Mnofma` does remove that.  `QFX`, `LH` and `QSFC` barely move, and `CAPG`, `CHKLOWQ`,
`FLHC` and `FLQC` never differ at all.  Worst absolute effects: `TSK` and `TSLB`
3.05e-05 K; `HFX` 8.5e-04 W m⁻²; `QFX` 8.0e-11 kg m⁻² s⁻¹.

**Attribution is direct, not inferred.**  `SLAB_COL` contains exactly four transcendental
evaluations.  A probe (`oracle/trans_probe.F90`) evaluates each on the host and on the
device over the argument ranges the scheme actually drives, 20 000 points each:

| operation | fraction differing | max ULP | max rel |
|---|---:|---:|---:|
| `EXP(SVP2*(TG0-SVPT0)/(TG0-SVP3))` | **26 %** | 2 | 2.23e-07 |
| `(P1000mb*0.001/PL)**ROVCP` | 0.4 % | 1 | 1.17e-07 |
| `(100./PSFC)**ROVCP` | 0.2 % | 1 | 1.19e-07 |
| `STBOLT*TG0**4` (integer power) | 0 | 0 | 0 |
| pure `+ - * /` control | 0 | 0 | 0 |

**Identical under normal and strict codegen.**  So the residual is not contraction — it is
the device libm's `expf` and `powf` differing from the host's by 1–2 ULP.  It cannot be
removed by a compiler flag, and demanding host/device bit-identity here would be a false
gate.  `QFX`'s 92 ULP comes from `QFX = FLQC*(QSG-QX)`: a difference of two nearly equal
numbers amplifies the relative error of a 2-ULP `EXP`.  Its absolute size is 5.8e-11
kg m⁻² s⁻¹, against typical values of order 1e-5.

That every field with no transcendental in its dependency chain (`CAPG`, `CHKLOWQ`, `FLHC`,
`FLQC`) is exact on the device is the cross-check that this attribution is right.

For scale: the accepted `sfclayrev` port carried a host/device `UST` difference of ~15 ULP
at relative 8.5e-07…4.7e-06.  Slab's worst prognostic-field effect is 1 ULP.

**One artifact worth recording.**  The device arms print `ieee_invalid is signaling` at
exit; the host arms do not.  No non-finite value reaches any output (every reported
`max_abs` is finite and the fields with zero differences are identical).  The likely cause
is the device compiler if-converting a masked branch — e.g. `QSFC = QX + QFX/FLQC` on the
`FLQC == 0` columns — into a select, evaluating both sides and discarding the invalid one.

### 3.3 Whole-model validation — `SLAB_VALIDATION: PASS`

Job 5618036, 4 ranks on 4 V100s, 100³ LES, 20 steps at `dt = 1 s`, 20 `wrf.exe` runs.

**L0 acceptance.**  Both `sf_surface_physics = 0` configurations give a `wrfinput_d01` that
is **byte-identical** across the initializer change:
`7387dbbdcf1eea572ba83c469d02781e16c35dd08bb7c2b0ea2ddc109efffee5` for `fix0_ctl` and
`fix0_flux` under both `ideal.exe.i0` and `ideal.exe.iL`.  The guard holds.

**Fixture sanity** (all three slab fixtures).  `ZS = [0.005, 0.02, 0.05, 0.11, 0.23]`,
`DZS = [0.01, 0.02, 0.04, 0.08, 0.16]` — `init_soil_depth_1`'s doubling ladder, so `ZS`/`DZS`
do reach `wrf.exe` through `wrfinput_d01`.  `TSLB` is monotone in depth with layer 1 exactly
`TSK` and layer 5 exactly `TMN`.

**Gated comparisons — all nine EXACT**, over every wrfout variable and record:

| comparison | fields | result |
|---|---:|---|
| `fix0_flux` P vs G | 318 | EXACT — slab is never called; tests the experiment itself |
| `fix1_flux` P vs H | 318 | EXACT |
| `fix1_flux` sP vs sH | 318 | EXACT |
| `fix1_rad` P vs H | 382 | EXACT |
| `fix1_rad` sP vs sH | 382 | EXACT |
| `fix1_water` P vs H | 318 | EXACT |
| `fix1_water` sP vs sH | 318 | EXACT |
| **`fix1_water` sH vs sG** | 318 | **EXACT** |
| **`fix1_water` H vs G** | 318 | **EXACT** |

The last two are the ocean-mask proof at whole-model scale.  With every column water, SLAB
owns only `CAPG`, `QSFC` and `CHKLOWQ` — none of which involve a transcendental — so the
**device** arm is required to be byte-identical, and is.  If the per-column mask leaked
where the pre-port `XLDCOL` row test would have skipped, this is where it would show.

The P/H/sP/sH arms produce *literally identical wrfout files* on each fixture, not merely
equal fields — one SHA-256 per fixture across four binaries.

**Device vs host, reported (all fields, 20 steps, strict codegen, `fix1_flux`):**

| field | changed | max_abs | max_ulp |
|---|---|---|---|
| `TSK` | 74 / 9801 | 3.05e-05 K | 1 |
| `TSLB` | 75 / 49005 | 3.05e-05 K | 1 |
| `T2` | 2385 / 9801 | 6.10e-05 K | 2 |
| `TH2` | 2386 / 9801 | 2.44e-04 K | 8 |
| `UST` | 6637 / 9801 | 7.45e-08 m s⁻¹ | 20 |
| `HFX` | 7270 / 9801 | 5.20e-03 W m⁻² | 341 |
| `QFX` | 7565 / 9801 | 1.67e-10 kg m⁻² s⁻¹ | 46 |
| `QVAPOR` | 570472 / 970299 | 1.86e-08 kg kg⁻¹ | 33 |
| `T` | 42876 / 970299 | 9.16e-05 K | — |
| `U` / `V` / `W` | ~all | ≤ 7.23e-05 m s⁻¹ | — |

**Read `max_abs`, not `max_rel`, for the dycore fields.**  `U`, `V`, `W` and `T` report
`max_rel ≈ 2` and ULP counts of order 10⁹.  That is a zero-crossing artifact: LES velocity
perturbations pass through zero, so a relative error taken against a near-zero reference is
unbounded and the ULP distance between values of opposite sign is meaningless.  The
absolute differences are ≤ 7.3e-05 m s⁻¹ on fields of order 10 m s⁻¹ after 20 steps.

**Exercise proof** (arm G):

| fixture | TSK Δ over 20 s | TSLB(1) Δ | HFX at t=20 | T2 spread |
|---|---|---|---|---|
| `fix1_flux` | 0.2603 K | 0.2603 K | 191.64 … 195.63 W m⁻² (spread 3.99) | 8.04e-02 K |
| `fix1_rad` | 0.3426 K | 0.3426 K | 187.94 … 192.12 W m⁻² (spread 4.18) | 8.02e-02 K |
| `fix1_water` | **0.0** | **0.0** | 29.90 … 30.70 (surface layer's, not slab's) | 9.75e-02 K |

The scheme does real, spatially varying work on land and provably none on water.  `HFX` and
`LH` are non-zero over water because with `isfflx = 1` the surface layer computes them for
every column and SLAB overwrites them only on land — that is correct, not a leak; `TSK` and
`TSLB` are the fields SLAB owns and they do not move by a single bit.

### 3.4 Performance — −7.40% on the 400³ step

Job 5618037, casper25, 400³ LES on 4 ranks / 4 V100s, `sf_surface_physics = 1`,
`isfflx = 1`, 120 steps per run, steps 4–120 scored, arms interleaved **H G G H** twice.

Sole estimand `port` = candidate-host (arm H, slab on the CPU) vs candidate-GPU (arm G).
The two binaries differ in exactly one archive member.

| run | arm | median (s/step) | min | max |
|---|---|---:|---:|---:|
| b1_p1 | H | 0.24433 | 0.24234 | 0.24781 |
| b1_p2 | G | 0.22670 | 0.22485 | 0.23047 |
| b1_p3 | G | 0.22632 | 0.22379 | 0.23135 |
| b1_p4 | H | 0.24455 | 0.24243 | 0.24869 |
| b2_p1 | H | 0.24494 | 0.24179 | 0.24837 |
| b2_p2 | G | 0.22646 | 0.22473 | 0.22941 |
| b2_p3 | G | 0.22689 | 0.22493 | 0.22997 |
| b2_p4 | H | 0.24474 | 0.24277 | 0.24800 |

| arm | run-median | floor–max | repeat span |
|---|---:|---:|---:|
| H | 0.24465 s | 0.24433–0.24494 | 0.00061 s |
| G | 0.22658 s | 0.22632–0.22689 | 0.00057 s |

**Δ = −0.01806 s/step, G/H = 0.9261583110, −7.384169%.**  *(Job 5618037.  Replicated under the G4 interlock as job 5618127: H = 0.24466, G = 0.22655, **Δ = −0.01812 s/step, −7.404001%**, effect 27.4× the repeat span, node verified private by distinct-job-ID count.  The packet cites 5618127, the run whose timed binaries are hash-verified against the model-gate arms; 5618037 predates that interlock.)*  The effect is **29.6×** the larger
repeat span, and the arms do not overlap at all: the slowest G run (0.22689) is faster than
the fastest H run (0.24433).  Each arm produced one identical wrfout SHA-256 across both
blocks, so the runs are deterministic and the interleaving cannot be hiding drift.

**The node was private.**  The job's own check first printed "co-tenant job slots: 16 —
WARNING: this node is shared", which was a bug in the check, not a real co-tenant: `pbsnodes`
lists one `jobs =` entry per allocated CPU slot, so this job's own `ncpus=16` request shows
16 entries.  Every entry is `5618037.casper-pbs/<slot>`; there is exactly one distinct job ID
on casper25.  The check now counts distinct job IDs.  This matters because co-tenancy
contaminates timing without failing anything — one config of the RRTMG performance job was
lost to it.

**This is larger than the plan expected, and the reason is scope.**  `PHASE_LSM_PLAN.md` A5
predicted "no meaningful arithmetic speedup" for SLAB alone and framed the gain as deleting a
host holdout.  That is exactly what was measured — but the holdout deleted here is the whole
slab path, not just the scheme: `SLAB`, `SFCDIAGS`, and the three elementwise nests in the
driver's `SLABSCHEME` branch.  All of them walked the full tile of 2-D managed fields on the
host once per step, faulting pages back off the device that the dycore and surface layer had
just produced.  A5's instruction to report "below the repeat floor" if that is what the data
says did not apply; the floor resolves this effect 30× over.

### 3.5 Decomposition — `SLAB_DECOMPOSITION: PASS`

Job 5618126, closing the gap recorded in `PHASE_LSM_PLAN.md` §7: the model gate had run one
rank layout only, so rule 4 — *test decompositions, not just rank counts; 1×2 specifically* —
had not been applied.  1×2 is the orientation where the upstream `module_bc` defect lived, and
that defect passed at 1×1, 2×1, 2×2 and rank-4.

Five layouts (`1×2, 2×1, 1×4, 4×1, 2×2`), forced with `nproc_x`/`nproc_y` and each **verified
to have actually taken** by parsing `Ntasks in X/Y` from the run's own output — a namelist key
WRF silently ignored would make every geometry the same run and the gate vacuous.

Acceptance is per-geometry, not cross-geometry: **6/6 exact**, `P vs H` at all five layouts
plus `sP vs sH` at 1×2.

The cross-geometry attribution, re-derived by the audit (the job's own diagnostic was
unusable — see below):

| | P (pre-port) | H (ported, host) | G (ported, device) |
|---|---|---|---|
| r1x2 vs r1x4 | 0 differing variables | 0 | 0 |
| r1x2 vs r2x1 | 24 | 24 | 24 |
| r1x2 vs r4x1 | 24 | 24 | 24 |
| r1x2 vs r2x2 | 24 | 24 | 24 |

Identical for the pre-port arm and both ported arms.  WRF is not decomposition-invariant
across an x/y layout change — that is an upstream property, and the port did not change it by
one variable.  Changing rank *count* along y alone (1×2 → 1×4) is exact.

### 3.6 G4 audit — `SLAB_PORT_AUDIT: PASS`, 176 checks, 0 failed

`phase0/slab_port/audit_slab_port.py`, sha256
`dd29d558f2f272576a9d607b311b05bf369357877e83c4e1347706e3e7a8cf60`.  A different program from
the ones that ran the experiments, reading none of their verdicts.  It re-hashes every source
and binary, re-compares every NetCDF output with **its own** bitwise comparator rather than the
project's engine, re-computes the performance statistics from the raw timing rows, and checks
that every run executed the binary and consumed the fixture it claims.

| section | what it re-derives |
|---|---|
| A sources | live hashes vs build pins vs git HEAD; the slab source has not moved since the arms were built |
| B build | all 8 binaries hash to the inventory; six arms pairwise distinct; slab objects distinct; `ideal_em.o` `.text` identical across ideal arms (re-extracted); kernels present; zero hidden `NVFORTRAN-W` |
| C model | **the interlock** — every gated run's `wrf.exe` hashes to its arm and its `wrfinput_d01` to the audited fixture; all 9 gated comparisons re-derived exact; L0 identity re-derived; exercise and masked-off proofs recomputed from the outputs |
| D performance | medians/ratio recomputed from `timings.tsv` and required to equal the job's own number; every timed binary verified against the model-gate arms |
| E decomposition | 6 gated comparisons re-derived; layouts verified; cross-geometry pattern compared across arms |
| F negative controls | a 1-ULP mutation of `TSK` must be caught; a 1-bit tamper of a binary must be rejected; a truncated log must fail its literal check |

**Two things the audit found that the experiments had not.**

1. **The build record in this document was wrong.**  Job 5617468 aborted with
   `i0 compiled something other than the one initializer`; the `ideal_em.o differs` reason I
   had recorded belonged to a *later* job.  The check now extracts the abort line from the log
   and gates it against an allow-list instead of asserting a remembered string.
2. **The decomposition job's cross-geometry diagnostic was unusable.**  The project comparator
   refuses at the global attribute `NTASKS_X` (1 vs 2) before comparing a single field, so its
   "DIFFERENT" carried no information about the physics.  The audit's comparator ignores global
   attributes, which is what produced the table in §3.5.

**Packet:** `phase0/slab_port/slab_port_result_reference.json`, sha256
`7f81962a8d215861f25dad186b075ac5f14076fe49707c7f6e356408146614a1`, format
`port-result-reference-v1` — sources, references, 8 binary hashes, six job records with their
log hashes and terminal literals, and the derived performance/exercise/cross-geometry figures.
Audit record `slab_port_result_reference.audit.json`, all 176 checks itemised.

Note the packet records `build: SLAB_ARM_BUILD: FAIL` verbatim.  That job did abort — after
producing all six `wrf.exe` arms, on an over-strict check of the *ideal* arms, which were then
built by the resume job 5618035.  The packet does not hide it, and the audit verifies the six
arms by hash regardless, which is the point of auditing artefacts instead of verdicts.

---

## 4. A pre-existing tree defect this work had to fix first

The live tree could not complete a full build at all, for reasons unrelated to this port.

`share/output_wrf.F` is generated by the registry and was committed in `ae17b88` referencing
`config_flags%rrtmg_irng`.  But `frame/Makefile` makes `module_state_description.F` depend on
`Registry/Registry` **only** — not on the files that `Registry/Registry` includes.  Editing
`Registry/Registry.EM_COMMON` therefore never retriggers the registry, so `inc/*.inc` stayed
at their 2026-08-05 content with no `rrtmg_irng` in them, and `output_wrf.o` failed to
compile with `NVFORTRAN-S-0142-rrtmg_irng is not a component of this OBJECT`.

The failure is quiet in the worst way.  `make -i` prints `Error 2 (ignored)`; the `ar ru`
that follows lists `output_wrf.o` among many share objects, so `ar` fails as a whole and
adds **none** of them; the link then dies with hundreds of undefined references, and
`./compile` still returns 0.  This is README.GPU.md's trap 3 in the wild.

The build job fixes it by running `./clean` (**not** `./clean -a`, which would delete
`configure.wrf`, `Registry/Registry`, every data-table link under `test/` and
`run/input_sounding`) and then touching `Registry/Registry` to force the regeneration.

### 4.1 Harness traps hit while building this evidence

Three, all of the "nothing fails, the answer is just wrong" kind.

**A resume job that reused its own stale pin.**  `build_ideal_arms.pbs` restored the live
initializer from the copy the *original* build had pinned, so an edit made between the two
runs was silently overwritten and the next `ideal.exe` was built from the pre-edit source.
The validation caught it only because the fixture sanity check asserted a property the stale
source violated.  The resume job now re-pins from the live tree and prints both hashes.

**A co-tenancy check that counted CPU slots.**  `pbsnodes` lists one `jobs =` entry per
allocated CPU slot, so a single `ncpus=16` job reports 16 entries and a naive count declares
a private node "shared".  Count distinct job IDs.

**An over-strict controlled-build check.**  main's `em_ideal` target legitimately rebuilds
`ideal_em.o` as well, because `ideal_em.F` USEs `module_initialize` and the regenerated
`.mod` makes it out of date.  Worse, the two `ideal_em.o` are *not* byte-identical even
though their source is: nvfortran embeds a module-consistency hash symbol
(`_12ideal_em_f90_<hash>`) derived from the USEd module's interface.  `.text` is identical;
only that symbol and the debug/relocation entries referencing it differ.  The right
invariant is a `.text` comparison, not `cmp` on the object.

### 4.2 A second trap, from this session's own harness

The first build attempt scattered its pinned sources into `/glade/work/fzhao/`.  Cause:
the script set `WORK=$OUT/work` and then ran `module load ncarenv`, which **exports
`WORK=/glade/work/$USER`** and silently overwrote it.  Nothing failed; the build simply
read and wrote its "pinned" sources from the wrong directory, outside the tree the job
believed it controlled.

All three job scripts now load modules *first* and use `SLAB_`-prefixed variable names.
Worth remembering for any future harness on this machine: `module load ncarenv` sets at
least `WORK`, and a shell variable is not a private namespace.

---

## 5. Build and validation harness

| script | what it does |
|---|---|
| `phase0/slab_port/build_slab_arms.pbs` | one clean full build, then six `wrf.exe` arms and two `ideal.exe` arms, each differing in exactly one archive member, each built by one compile + one `ar r` + one main-only link with zero compiles during the link |
| `phase0/slab_port/build_ideal_arms.pbs` | resume of the above for the two `ideal.exe` arms only, re-pinning from the live tree |
| `phase0/slab_port/validate_slab.pbs` | L0 bit-identity, fixture sanity, 20 whole-model runs, exact comparisons over every wrfout variable and record, and an exercise proof |
| `phase0/slab_port/perf_slab.pbs` | separated performance, one estimand, interleaved H G G H twice at 400³ |
| `phase0/slab_port/oracle/slab_oracle_v100.pbs` | the direct oracle, its three mutants, and the transcendental attribution probe |

Jobs of record: build `5617468` (clean build + six wrf arms), `5618035` (ideal arms),
`5618036` (validation, PASS), `5618037` (performance), `5617475` (device oracle, PASS).

Arms:

| arm | slab source | codegen | slab runs on |
|---|---|---|---|
| `P` | pre-port (git HEAD) | normal | host |
| `H` | ported | normal, `-DSLAB_HOST_ONLY` | host |
| `G` | ported | normal | device |
| `sP`/`sH`/`sG` | the same three | `-Mnofma` + device `nofma` | — |

`P` vs `H` and `sP` vs `sH` are the transcription gates and must be exact.  `sH` vs `sG` and
`H` vs `G` are reported, not gated, for the reason in §3.2.

---

## 6. Not claimed, not attempted

- Noah (`sf_surface_physics = 2`) — Phase B, not started.
- Options 3–8, `lsm_mosaic`, urban, lake, ocean coupling, sea ice, `SFLX_GLACIAL`, nesting,
  A100, and any `real.exe` land-surface configuration.
- `SFCDIAGS` is shared with the `LSMSCHEME` and PX branches of the surface driver.  Those
  branches are not exercised anywhere in this tree and are not gated here; the change to
  them is a pure loop parallelisation with the arithmetic and branch structure untouched.
  The validated default path, `sf_surface_physics = 0`, has no matching `CASE` and never
  calls `SFCDIAGS`, so no existing gate is affected.
- The seven-gate durable-packet chain (controlled build → calibration → independent
  no-margin policy freeze → fresh acceptance → separated performance → checksummed packet)
  that every microphysics scheme went through has **not** been run for slab.  What exists is
  the direct oracle, the arm build, the whole-model comparison and the performance job.
