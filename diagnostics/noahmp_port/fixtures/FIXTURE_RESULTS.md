CLEARED: the applied selector and live-`ISICE` patches were rebuilt and runtime-proven; see [`REBUILD_RESULTS.md`](REBUILD_RESULTS.md). The pre-patch finding below is retained as the baseline.

# Noah-MP mixed-mask fixture results

Date: 2026-09-04

All writes for this task are under `diagnostics/noahmp_port/fixtures/`. No tracked WRF source was changed and no WRF build was started. Two exact source changes are supplied only as files under `pending_patches/`.

## Outcome and artifacts

The following fixture inputs were created. `fixtures/input_sounding` preserves the Noah family's shared-file layout, and every directory also contains a self-contained copy for direct staging; all copies and the original have SHA-256 `6aed509b22519dcd933e3dc6ad57b60dbd0b7aa7a8b0edf983bb3c808a905b90`.

| Fixture | `ideal_xland` | Intended mask | Noah-MP option status | Live-source result |
|---|---:|---|---|---|
| `fix4_land` | 1 | all land; control | exact S4 tuple | all land |
| `fix4_water` | 2 | all open water | exact S4 tuple | all open water |
| `fix4_seaice` | 6 | all sea ice | exact option tuple; sea ice itself is outside the current S4 domain envelope | **all land** until patch 0001 |
| `fix4_mix` | 7 | west land / middle water / east sea ice | exact option tuple; sea ice itself is outside the current S4 domain envelope | **all land** until patch 0001 |
| `fix4_snow` | 4 | cold, snow-covered land | exact S4 tuple | all snowy land |
| `fix4_fallback` | 1 | all land | deliberate `opt_alb=3` positive fallback control | all land; SNICAR initialized |

Fixture namelist SHA-256 values are:

```text
fix4_fallback  19b500c62bd10706af1ed952a0c644bee9296df96c3ac6dc2f1e3940f266eb55
fix4_land      a37620d055bdb2eb8033ba013b969ca64f60d241c2e89dfe763943926f135812
fix4_mix       45a7769250fba74d05ae8a3d3fc21c7365ad6520f521509b1ac052f9658bffa8
fix4_seaice    15bd7b6ec1ac1b1d51d3c46c4c1857eceb6b1b00a89886e534c2da68f81f4907
fix4_snow      0857c628d3bca46847c221fd01b10d95c7435684a6f713eb5f6cab9ec3243c2e
fix4_water     898f24fac468d1c15a8335f507bf7c331c06dc85b8ce5fd41e2bde0e4d7390c9
```

### Verification of the premises

- `diagnostics/noah_port/fixtures/` contains `fix0_ctl`, `fix0_flux`, `fix1_flux`, `fix2_land`, `fix2_water`, `fix2_seaice`, `fix2_mix`, `fix2_snow`, `fix2_glacier`, `fix2_land12`, `fix2_long`, `fix2_rad`, and the shared `input_sounding`. Its relevant selectors are 1 (`fix2_land`), 2 (`fix2_water` and `fix2_seaice`), 3 (`fix2_mix`), and 4 (`fix2_snow`). The name `fix2_seaice` is not produced by its namelist: `diagnostics/noah_port/validate_noah.pbs:566-580` first runs the all-water selector and then writes the literal `SEAICE=1.0` into `wrfinput_d01`.
- The mask implementation is in `dyn_em/module_initialize_ideal.F`: the two assignment sites are lines 684-694 and 1789-1855; `noah_ideal_is_water` is lines 1967-1978; `noah_ideal_has_snow` is lines 1983-1987.
- The statement that no existing fixture sets `sf_surface_physics=4` is false in this checkout. The exact search

  ```text
  rg -n -U "sf_surface_physics\s*=\s*4" diagnostics --glob namelist.input
  ```

  found the pre-existing `diagnostics/noahmp_baseline/fixtures/em_les/namelist.input:59`. It is an all-land Noah-MP fixture and already contains the 40-entry `&noah_mp` tuple used here; it is not a mixed-mask fixture.

## Live `ideal_xland` semantics

These are the complete live semantics, not names inferred from fixture directory names. `noah_ideal_is_water` has explicit cases only for 2 and `(3,5)` (`module_initialize_ideal.F:1970-1976`), the snow helper accepts only 4 and 5 (`:1983-1987`), and the initializer unconditionally assigns `grid%xice(i,j)=0.` (`:1824-1825`).

| Selector | Water rule | Snow rule | Live result | Counts on this 99x99 mass grid (land / water / sea ice) |
|---:|---|---|---|---:|
| 1 | none | no | all warm land | 9801 / 0 / 0 |
| 2 | every `i` | no | all open water | 0 / 9801 / 0 |
| 3 | `i >= ids + (ide-ids)/2` | no | west land, east water | 4851 / 4950 / 0 |
| 4 | none | all non-water points | all cold, snow-covered land | 9801 / 0 / 0 |
| 5 | same half-domain water rule as 3 | all non-water points | west snowy land, east water | 4851 / 4950 / 0 |
| any other integer, including 6 and 7 | none (`CASE DEFAULT`) | no | all warm land | 9801 / 0 / 0 |

The half-domain arithmetic is exact Fortran integer arithmetic. The WRF mass grid is `i=1..99`, `j=1..99`, because `s_we=s_sn=1`, `e_we=e_sn=100`, and the initializer bounds the loops by `ide-1,jde-1` (`module_initialize_ideal.F:1789-1790`). The split is

```text
ids + (ide-ids)/2 = 1 + 99/2 = 50
land  i=1..49: 49*99 = 4,851
water i=50..99: 50*99 = 4,950
total:                  9,801
```

`mminlu` changes what happens after that mask is initialized. `phy_init` first overwrites `XLAND` uniformly from `ideal_xland` (`phys/module_physics_init.F:1256-1259`), but because the ideal initializer sets nonblank `mminlu='USGS'` (`module_initialize_ideal.F:667-669`), `landuse_init` runs (`module_physics_init.F:1423-1436`). It then derives `XLAND=1/2` from `lu_index` (`:2099-2103`) and forces a point with `XICE >= xice_threshold` back to `XLAND=1` (`:2104-2123`). The default threshold is 0.5 (`:1935-1938`).

### Pending selector semantics

Patch 0001 deliberately preserves selectors 1-5 and adds:

| Selector | Pending behavior | Static counts (land / water / sea ice) |
|---:|---|---:|
| 6 | all sea ice (`XICE=1`, USGS ice category 24) | 0 / 0 / 9801 |
| 7 | west third land, middle third open water, east third sea ice | 3267 / 3267 / 3267 |

For selector 7, Fortran integer division gives thresholds `1+99/3=34` and `1+2*99/3=67`; therefore `i=1..33`, `34..66`, and `67..99` each contain 33 x-columns, and `33*99=3,267` columns per category.

## Namelist changes and their source requirements

Relative to `diagnostics/noah_port/fixtures/fix2_land/namelist.input`, formatting-only comma/spacing changes are ignored below. These are all semantic additions or changes.

| Entry | Value | Why it is present; exact source |
|---|---:|---|
| `sf_surface_physics` | 4 | Changed from Noah's 2. Declared at `Registry/Registry.EM_COMMON:2488`; selects `CASE (NOAHMPSCHEME)` and `NoahmpWRFinit` at `phys/module_physics_init.F:3577-3616`; S4 requires 4 at `s4_supported_config.json:6`. |
| `sf_urban_physics` | 0 | Added explicitly. Registry default/declaration at `Registry.EM_COMMON:2515`; copied into NoahmpIO at `NoahmpWRFinitMod.F90:204`; S4 requires 0 at JSON line 13. |
| `num_soil_layers` | 4 | Already explicit in the Noah inputs, retained because Registry defaults to 5 (`Registry.EM_COMMON:2534`) while `init_soil_depth_2` fatals unless it is 4 (`share/module_soil_pre.F:1138-1143`); S4 requires 4 at JSON line 7. |
| `num_snow_layers` | 3 | Added explicitly; Noah-MP dimension declaration at `Registry.EM_COMMON:2539`; S4 line 8. |
| `num_snso_layers` | 7 | Added explicitly; Noah-MP dimension declaration at `Registry.EM_COMMON:2540`; S4 line 9. |
| `num_radn_layers` | 2 | Added explicitly; Noah-MP radiation dimension declaration at `Registry.EM_COMMON:2541`; S4 line 10. |
| `ideal_xland` | 1, 2, 4, 6, or 7 by fixture | Registry integer at `Registry.EM_COMMON:2531`; live selector implementation at `module_initialize_ideal.F:1962-1987`; selectors 6 and 7 require pending patch 0001. |

The following **40 entries** are all added in `&noah_mp`. WRF's Registry defaults currently happen to equal the supported values, but spelling them out makes each fixture's capability contract self-contained and auditable. The S4 JSON, not guesswork, is the requirement for each value. `fix4_fallback` has the one stated exception: `opt_alb=3`, the positive fallback control at JSON line 67.

| `&noah_mp` entry | Supported fixture value | Registry source | S4 source |
|---|---:|---:|---:|
| `dveg` | 4 | `Registry.EM_COMMON:2713` | JSON `:24` |
| `opt_crs` | 1 | `:2714` | `:25` |
| `opt_btr` | 1 | `:2715` | `:26` |
| `opt_runsrf` | 3 | `:2716` | `:27` |
| `opt_runsub` | 3 | `:2717` | `:28` |
| `opt_compact` | 2 | `:2718` | `:29` |
| `opt_tksno` | 1 | `:2719` | `:30` |
| `opt_scf` | 1 | `:2720` | `:31` |
| `opt_wetland` | 0 | `:2721` | `:32` |
| `opt_sfc` | 1 | `:2722` | `:33` |
| `opt_frz` | 1 | `:2723` | `:34` |
| `opt_inf` | 1 | `:2724` | `:35` |
| `opt_rad` | 3 | `:2725` | `:36` |
| `opt_alb` | 2 (`fix4_fallback`: 3) | `:2726` | `:37` (fallback `:67`) |
| `opt_snf` | 1 | `:2727` | `:38` |
| `opt_tbot` | 2 | `:2728` | `:39` |
| `opt_stc` | 1 | `:2729` | `:40` |
| `opt_gla` | 1 | `:2730` | `:41` |
| `opt_rsf` | 1 | `:2731` | `:42` |
| `opt_soil` | 1 | `:2732` | `:43` |
| `opt_pedo` | 1 | `:2733` | `:44` |
| `opt_crop` | 0 | `:2734` | `:45` |
| `opt_irr` | 0 | `:2735` | `:46` |
| `opt_irrm` | 0 | `:2736` | `:47` |
| `opt_infdv` | 0 | `:2737` | `:48` |
| `opt_tdrn` | 0 | `:2738` | `:49` |
| `soiltstep` | 0.0 | `:2739` | `:50` |
| `noahmp_acc_dt` | 0.0 | `:2741` | `:51` |
| `noahmp_output` | 1 | `:2742` | `:52` |
| `snicar_bandnumber_opt` | 1 | `:2744` | `:53` |
| `snicar_solarspec_opt` | 1 | `:2745` | `:54` |
| `snicar_snowoptics_opt` | 3 | `:2746` | `:55` |
| `snicar_dustoptics_opt` | 1 | `:2747` | `:56` |
| `snicar_rtsolver_opt` | 2 | `:2748` | `:57` |
| `snicar_snowshape_opt` | 3 | `:2749` | `:58` |
| `snicar_use_aerosol` | `.true.` | `:2750` | `:59` |
| `snicar_snowbc_intmix` | `.true.` | `:2751` | `:60` |
| `snicar_snowdust_intmix` | `.false.` | `:2752` | `:61` |
| `snicar_use_oc` | `.false.` | `:2753` | `:62` |
| `snicar_aerosol_readtable` | `.true.` | `:2754` | `:63` |

A parser audit against the JSON reported `entries=40 mismatches=[]` for land, water, sea-ice, mix, and snow, and exactly `mismatches=['opt_alb:3!=2']` for fallback.

The runtime driver copies the physics-selection portion of this tuple into `NoahmpIO` at `phys/noahmp/drivers/wrf/NoahmpWRFmainMod.F90:482-527`; `ConfigVarInTransferMod.F90:39-77` transfers it into the refactored Noah-MP configuration. `SOILTSTEP` is consumed at `NoahmpWRFmainMod.F90:511` and `NoahmpDriverMainMod.F90:87`; `noahmp_acc_dt`/`noahmp_output` control diagnostics at `phys/module_diagnostics_driver.F:1162-1174`.

### Values that are not namelist entries

`mminlu`, `iswater`, and `isice` are Registry `derived` fields with blank/zero defaults (`Registry.EM_COMMON:3035-3038`), so adding them to a namelist would be wrong. The live ideal initializer sets `USGS`, 16, and 24 at `module_initialize_ideal.F:667-682`. Likewise, `IVGTYP`, `ISLTYP`, `VEGFRA`, `CANWAT`, `XICE`, `SNOW`, `SMOIS`, `SH2O`, and `TSLB` are input fields, not extra Noah-MP namelist controls. The post-`process_soil_ideal` block assigns them at `module_initialize_ideal.F:1786-1846`.

This matters because `process_soil_ideal` routes Noah-MP through `init_soil_2_ideal` (`share/module_soil_pre.F:918-925`), whose arguments are declared `INTENT(OUT)` (`:1781-1786`) but whose body assigns only `SMOIS` and `TSLB`, and only over land (`:1797-1813`). Before calling `NoahmpInitMain`, `NoahmpWRFinit` records dimensions, `NSOIL`, `MMINLU`, and its initialization-relevant options at `NoahmpWRFinitMod.F90:176-214`; initializes NoahmpIO defaults and reads tables at `:216-220`; copies `DZS`, flags, timing, and grid spacing at `:229-240`; copies input-only vegetation/soil/position fields at `:242-257`; and copies the WRF soil/snow/canopy/restart state at `:258-350`. It calls `NoahmpInitMain` at `:358-360`. No further fixture-specific namelist input was found in that path. `NoahmpInitMain` explicitly stops for `ISLTYP < 1` and indexes its soil tables by `ISLTYP` (`NoahmpInitMainMod.F90:82-110`).

`WTDDT` was not added: it is a separate optional WRF-Hydro physics entry at `Registry.EM_COMMON:2740`, while the supported envelope pins `compiled_wrf_hydro=false` (`s4_supported_config.json:15`).

## Parameter files

Every fixture links `LANDUSE.TBL` and `NoahmpTable.TBL` from `run/`; `find -L fixtures -type l` reported no broken links. `landuse_init` opens `LANDUSE.TBL` and fatals on failure (`phys/module_physics_init.F:1967-1973`). `NoahmpWRFinit` stores `MMINLU`, calls `NoahmpReadTable`, and that reader opens `NoahmpTable.TBL` for vegetation, soil, general, and radiation data (`NoahmpWRFinitMod.F90:200,216-220`; `NoahmpReadTableMod.F90:709-733,839-912`).

There is no live `MPTABLE.TBL` file to link. `phys/noahmp/parameters/NoahmpTable.TBL:4` says it “reformats and merges original MPTABLE.TBL, SOILPARM.TBL, GENPARM.TBL,” and `phys/noahmp/README.md:52` says the original three tables were merged starting with Noah-MP v5.

`fix4_fallback` additionally links the two filenames hard-coded when `opt_alb==3`: `snicar_optics_5bnd_c013122.nc` and `snicar_drdt_bst_fit_60_c070416.nc` (`NoahmpWRFinitMod.F90:209-226`). The other fixtures use `opt_alb=2` and do not need those files.

## Mask proof

### Method and exact-source binary

The primary table below is **runtime-measured**, not inferred from the fixture names. I found existing CPU executables under `diagnostics/pathA_20260822/build_cpu/main/`, staged each fixture in scratch, ran `ideal.exe` and then `wrf.exe` for the fixture's 20-second interval with one MPI rank, and counted `SEAICE >= 0.5` first, then non-ice `XLAND-1.5 >= 0`, then land from the last `wrfout`.

The relevant build-copy sources are byte-for-byte equal to the live sources:

```text
module_initialize_ideal.F  live/build SHA256 71bbf5e5c7caf12bce29c5b18acfb1d239a974cd39138587455c6f6dd455cb31
NoahmpWRFinitMod.F90       live/build SHA256 d89953a9cfb01c9c3d52fae898080e055976be76252204d0216712b4f5fdd736
module_physics_init.F      live/build SHA256 df49fe763e3458f5c01a6e29504fd77bb2419d267527a89092ae9623fb664ff1
Registry.EM_COMMON         live/build SHA256 3fbe3500cb1cf1830b8425fc5dd2d1ec3a5c31526b36c7e5dbd2215fea6f488d
ideal.exe SHA256           269be02b83d9be06a8b03867239038213eef429df6df2001e053bd4c17c1833b
wrf.exe SHA256             210d1b8e3e5a343af9fbf0b786a101b3659e2b8ac83d52f489ccff5577ab0910
```

Each `rsl.error.0000` contains the literal `SUCCESS COMPLETE WRF`. Scratch run directories are:

```text
fix4_land      /glade/derecho/scratch/fzhao/tmp/noahmp_fixture_runtime.sXlHFk
fix4_water     /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_water_runtime.Fzpdto
fix4_snow      /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_snow_runtime.bxuxcK
fix4_mix       /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_mix_runtime.ArFWw5
fix4_seaice    /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_seaice_runtime.W9Bg17
fix4_fallback  /glade/derecho/scratch/fzhao/tmp/noahmp_fix4_fallback_runtime.QcXDfN
```

### Runtime-measured category counts

Classification follows upstream ILOOP precedence at `phys/noahmp/drivers/wrf/NoahmpDriverMainMod.F90:184-203`: sea ice first, then open water, then processed land. The sea-ice branch writes `ICE=1`, `SH2O=1`, and `LAI=0.01` before cycling (`:187-194`), while the timestep-1 ocean/sea-ice block is at `:162-182`.

| Fixture | Total | Land | Open water | Sea ice | Unique `XLAND` | Unique `SEAICE` |
|---|---:|---:|---:|---:|---|---|
| `fix4_land` | 9801 | 9801 | 0 | 0 | `[1.0]` | `[0.0]` |
| `fix4_water` | 9801 | 0 | 9801 | 0 | `[2.0]` | `[0.0]` |
| `fix4_seaice` | 9801 | 9801 | 0 | 0 | `[1.0]` | `[0.0]` |
| `fix4_mix` | 9801 | 9801 | 0 | 0 | `[1.0]` | `[0.0]` |
| `fix4_snow` | 9801 | 9801 | 0 | 0 | `[1.0]` | `[0.0]` |
| `fix4_fallback` | 9801 | 9801 | 0 | 0 | `[1.0]` | `[0.0]` |

This is the required finding: live `fix4_mix` has zero in two categories, so it does not yet perform its intended job and the task cannot honestly be marked PASS.

### `verify_masks.py`

`verify_masks.py` is a standard-library static tracer. It parses each fixture's dimensions, scheme, and selector; checks the exact live helper literals; uses the mass-grid bounds and ILOOP category precedence; and returns nonzero if any mix category is zero. Its default run against live source returned exit 1:

```text
METHOD=STATIC-DERIVED
SOURCE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/dyn_em/module_initialize_ideal.F
SOURCE_MODE=live-no-seaice-selector
fixture       selector  mass_grid  total  land  open_water  sea_ice
fix4_fallback        1   99x99    9801  9801           0        0
fix4_land            1   99x99    9801  9801           0        0
fix4_mix             7   99x99    9801  9801           0        0
fix4_seaice          6   99x99    9801  9801           0        0
fix4_snow            4   99x99    9801  9801           0        0
fix4_water           2   99x99    9801     0        9801        0
RESULT=FAIL: fix4_mix has zero columns in: open_water, sea_ice
```

The script's review-only `--source` option was also run against a scratch copy with both pending patches stacked. It returned exit 0 and the following static preview:

```text
fix4_mix             7   99x99    9801  3267        3267     3267
fix4_seaice          6   99x99    9801     0           0     9801
RESULT=PASS: fix4_mix has non-zero land, open-water, and sea-ice counts
```

That preview is not represented as runtime evidence; it proves only that the proposed selector arithmetic and verifier agree.

## Second live blocker: stale `ISICE` metadata

All six generated `wrfinput_d01` files have `MMINLU="USGS"`, `ISWATER=16`, but `ISICE=0`. This was independently read from each NetCDF global attribute during the runtime count.

The source path explains the observation:

- The ideal initializer calls `nl_set_isice(1,24)` and then `nl_get_isice(1,grid%isice)` (`module_initialize_ideal.F:671-682`). Generated `nl_set_isice` writes `model_config_rec%isice` (`inc/nl_config.inc:21752-21758`).
- `share/output_wrf.F` gets live `mminlu`, `iswater`, and `islake`, but not `isice` (`:295-303`), then writes `ISICE` from its stale `config_flags%isice` (`:970-980`).
- On input, WRF substitutes 24 only if reading the attribute fails. A present zero attribute has `ierr=0`, so `share/input_wrf.F:849-862` preserves zero.

Without patch 0002, a sea-ice mask makes `landuse_init` index ice properties through category zero at `module_physics_init.F:2106-2122`. Therefore patch 0001 alone is not a valid runtime sea-ice fixture.

## Pending patches — prepared, not applied

1. `pending_patches/0001-add-ideal-seaice-and-mixed-mask-selectors.patch`

   This changes only `dyn_em/module_initialize_ideal.F`. It adds selector 6 (all sea ice), selector 7 (exact land/water/sea-ice thirds), a single shared `noah_ideal_is_seaice` helper, and initialized USGS ice state. It is required because the live water helper falls through for 6/7 (`:1970-1976`) and live code overwrites every `XICE` with zero (`:1824-1825`). Selectors 1-5 are unchanged.

2. `pending_patches/0002-write-live-isice-to-ideal-output.patch`

   This changes the inaccurate nearby comment in `module_initialize_ideal.F` and changes `share/output_wrf.F` to call `nl_get_isice`, exactly mirroring its live `iswater` handling, before writing the NetCDF attribute. It is required by the measured `ISICE=0` result and the source chain above.

Both individual patches pass `git apply --check`. They were also applied in order to a scratch-only copy under `/glade/derecho/scratch/fzhao/tmp/noahmp_patchstack_check3/`; both applied, and `verify_masks.py --source` passed there. No live source file was modified.

No Registry change is needed: `ideal_xland` is already an unconstrained integer and selectors 6/7 parse and run (they currently take `CASE DEFAULT`). If a later change does touch `Registry/Registry.EM_COMMON`, `PHASE_NOAHMP_WRF_INTEGRATION_PLAN.md:287-288` is binding: Registry edits do not retrigger Registry generation, and a failed intermediate command can let `ar` silently drop all of `share/`; use a clean rebuild rather than accepting `rc=0` from an incremental build.

## Capability-envelope finding

The five non-fallback namelists exactly match all 40 named Noah-MP values and all six explicit physics/dimension pins. Nevertheless, the requested sea-ice and mixed domains are not device-capable under the current frozen S4 contract:

- `s4_supported_config.json:20` requires `has_seaice=false` and line 89 names `has_seaice=true` as the `seaice_column` positive fallback control.
- The generated evaluator sets reason bit 50 for any `config%has_seaice` and declares eligibility only when the entire reason mask is zero (`generated/capability/NoahmpGpuCapabilityContractMod.F90:169-172`).
- The standalone scanner sets the domain flag when any `XICE >= XICE_THRESHOLD` (`src/StandaloneCapabilityMod.F90:82-102`). Open water, by contrast, is explicitly a supported skip (`s4_supported_config.json:21`).

Thus `fix4_mix` and `fix4_seaice` should take whole-domain host fallback under today's predicate; `fix4_fallback` is the separate requested **namelist** fallback control through `opt_alb=3`. This conflicts with using the mixed domain to exercise a capable device column list while handling only its boundary columns on the host. The WRF integration must reconcile that policy before this fixture can prove the device packing rules.

The existing CPU binary cannot emit a device/host dispatch tag, and the contract itself records `production_dispatch_enabled=false` (`s4_supported_config.json:100`). The successful `fix4_fallback` run therefore verifies that its SNICAR configuration and files initialize; it does **not** prove that a future GPU WRF driver selects the host path.

## TASK L0-B: status of the three original blockers

| Original `PHASE_LSM_PLAN.md:252-262` blocker | Noah-MP status | Evidence |
|---|---|---|
| 1. `IVGTYP`/`ISLTYP`/`VEGFRA`/`CANWAT`/`XICE`/`SNOW` unset | **Does not remain for live selectors 1-5.** The generic `init_soil_2_ideal` defect still exists, but the sf=4 post-call block repairs it. Selector-specific sea-ice state still requires patch 0001. | Runtime `wrfinput`: land has `IVGTYP=18, ISLTYP=8, VEGFRA=50, CANWAT=0, SEAICE=0, SNOW=0`; water has `16,14,0,0,0,0`; snow has land types plus `SNOW=20, SNOWH=0.1`. Source: `module_initialize_ideal.F:1774-1846`. |
| 2. blank `mminlu` | **Does not remain**, but `ISICE` propagation is separately broken. | Source sets `USGS` at `:667-682`; every runtime `wrfinput` measured `MMINLU=USGS` and `ISWATER=16`. Every one measured the newly reported bad `ISICE=0`, addressed by patch 0002. |
| 3. missing `VEGPARM.TBL`/`SOILPARM.TBL`/`GENPARM.TBL`/`LANDUSE.TBL` | **The exact legacy-table claim does not apply to Noah-MP v5.** Missing required files would still block a run, and this family supplies the Noah-MP equivalents. | All six runtime directories contained `LANDUSE.TBL` and `NoahmpTable.TBL`, none contained the three legacy files, and all six completed. The merged-table source is cited above. Fallback also carried the two SNICAR NetCDF files. |

## What cannot be verified without rebuilding WRF

No build was started, as required. The following remain unverified:

1. Compilation and runtime behavior of patches 0001 and 0002. At minimum, applying them requires recompiling `dyn_em/module_initialize_ideal.F` and `share/output_wrf.F` and relinking `ideal.exe`; the corrected `wrfinput_d01` must then be fed to an appropriate `wrf.exe`. A clean build/relink is the safe path for this tree. The acceptance run must measure `fix4_mix = 3267/3267/3267`, `fix4_seaice = 0/0/9801`, and global `ISICE=24`.
2. The mixed fixture's timestep-1 host ocean/sea-ice initialization and ILOOP writes (`ICE`, `SH2O`, `LAI`) because live source produced no sea-ice columns.
3. The future GPU packed-list membership, ordering, rebuild behavior, and every-output equality at land/water/ice boundaries. The production WRF device dispatch described by plan W3 is not enabled in the executable used here.
4. Host fallback selection for `fix4_fallback`, `fix4_seaice`, and `fix4_mix`; the available executable is CPU-only and has no `NOAH_PATH`/equivalent dispatch evidence.
5. Whether the integration will retain the current whole-domain sea-ice fallback or change it so capable land columns in a mixed domain reach the device. That is a policy/source decision, not something a fixture namelist can resolve.

Until items 1 and 2 pass at minimum, the requested mixed-mask artifact is correctly reported as BLOCKED rather than relabeled.

## 2026-09-05 rebuild resolution

Items 1 and 2 above now pass. The isolated rebuilt CPU executables produced runtime-measured
`fix4_mix = 3267 / 3267 / 3267`, `fix4_seaice = 0 / 0 / 9801`, and `ISICE=24` in every
`wrfinput_d01`; every fixture completed WRF successfully. The land and water controls remained
unchanged. Full build, archive-integrity, runtime, and verifier evidence is in
[`REBUILD_RESULTS.md`](REBUILD_RESULTS.md).
