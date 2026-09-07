# W3-0 architecture decision — upstream fallback and GPU namespace

Date: 2026-09-04

## Verdict

**Recommend Option A: retain the complete upstream WRF Noah-MP implementation under its existing
module names, and generate a `NoahmpGpu*`-namespaced clone of the specialized C10 implementation.**
The two paths should share exactly one driver-boundary type, the canonical upstream
`NoahmpIOVarType::NoahmpIO_type`; no internal `noahmp_type` may cross that boundary.

That is the only evaluated option that preserves the stated safety property without undoing the
specialization work. The unsupported branch can execute the upstream loop and upstream physics;
the capable branch can execute the reduced fixed-shape/SoA implementation. The four AoS components
removed in C10 remain removed only from the namespaced GPU `noahmp_type`, while the upstream
`noahmp_type` retains all five of its original components.

This task changed no driver or physics source. The only created repository file is this report.

## Evidence base and counting rules

The investigation used the pinned checkout at
`diagnostics/noahmp_port/upstream/noahmp` (commit
`5da0b241e48ecfd9a2a1bd667ed554765856d589`), the final ported tree
`diagnostics/noahmp_standalone/soa_c10/s9wrf_c10_tree/phys/noahmp`, the live WRF
`phys/noahmp`, and the generated `configure.wrf` and `phys/Makefile`.

Module inventories are case-insensitive. A module definition is a line beginning with `module`
after whitespace, excluding `module procedure`, `module subroutine`, and `module function`.
Every inventoried `.F90` file has exactly one module definition and one named `end module`; there
are no duplicate module names within any one inventory.

Call counts exclude comments. This matters for the preliminary 27-versus-12 claim.

## 1. The collision, proved

### 1.1 Module-name inventories

| Inventory | `.F90` files | module statements | unique names |
|---|---:|---:|---:|
| upstream `src/` | 135 | 135 | 135 |
| upstream `drivers/wrf/` | 22 | 22 | 22 |
| upstream `utility/` | 4 | 4 | 4 |
| ported `src/` | 143 | 143 | 143 |
| ported `drivers/hrldas/` | 20 | 20 | 20 |
| ported `utility/` | 4 | 4 | 4 |
| **ported whole tree** | **167** | **167** | **167** |

The intersections are:

- upstream `src/` versus the ported tree: **135 shared names**. Every upstream core module name is
  present in the ported tree.
- upstream `drivers/wrf/` versus the ported tree: **19 shared names**. The three WRF-only names not
  present in the HRLDAS-derived ported tree are `NoahmpUrbanDriverMainMod`, `NoahmpWRFinitMod`, and
  `NoahmpWRFmainMod`.
- upstream `utility/` versus the ported tree: **4 shared names**.
- upstream `src/ + drivers/wrf/` versus the ported tree: **154 shared names**.
- the complete upstream source union (`src + drivers/wrf + utility`) has 161 names and shares
  **158** with the ported tree.
- WRF does not put `utility/ErrorHandleMod.o` in `NOAHMP_MODULES`. Its actual 160-module build list
  therefore shares **157 module names** with the ported tree. This is the collision count relevant
  to the present WRF link.

The ported `src/`-only additions are exactly these eight:

`BiochemSoaVarType`, `ConfigSoaVarType`, `EnergySoaVarType`, `ForcingSoaVarType`,
`NoahmpStatusMod`, `SoaAllocMod`, `WaterSoaAllocMod`, and `WaterSoaVarType`.

Relative to the complete upstream source union, the ported whole-tree-only list is those eight plus
`NoahmpReadNamelistMod`. Conversely, the complete-upstream-only list is the three WRF modules named
above. This is the compact full-set proof in place of repeating the 158-name intersection.

Thus the preliminary statement “all 135 upstream `src` names occur in the ported tree, which adds
eight `src` names” is correct. It understates the same-binary collision because 19 driver names and
four utility names also overlap; 157 of those overlapping names are on WRF's current object list.

### 1.2 WRF's build is one object list, one module-output directory, and one archive

`phys/Makefile:262-422` defines a single `NOAHMP_MODULES` list. It has **160 entries**: 22 WRF
drivers, three utility objects, and all 135 `src` objects. The beginning of the list is:

```make
NOAHMP_MODULES = \
	noahmp/drivers/wrf/NoahmpWRFinitMod.o \
        noahmp/drivers/wrf/NoahmpWRFmainMod.o \
	noahmp/drivers/wrf/NoahmpUrbanDriverMainMod.o \
        noahmp/drivers/wrf/NoahmpGroundwaterInitMod.o \
        noahmp/drivers/wrf/NoahmpSnowInitMod.o \
        noahmp/drivers/wrf/NoahmpInitMainMod.o \
        noahmp/drivers/wrf/NoahmpDriverMainMod.o \
        noahmp/drivers/wrf/NoahmpIOVarType.o \
```

The same list continues through `noahmp/src/WaterMainGlacierMod.o` at line 422. The archive rule at
`phys/Makefile:429-433` is:

```make
$(LIBTARGET) :
	(cd .. && ./tools/manage_externals/checkout_externals --externals ./arch/Externals.cfg)
	$(MAKE) $(J) non_nmm ; \
	$(AR) $(ARFLAGS) ../main/$(LIBWRFLIB) $(MODULES) $(OBJS)  \
		$(FIRE_MODULES) $(DIAGNOSTIC_MODULES_EM) $(PHYSMMM_MODULES) $(NOAHMP_MODULES)
```

`phys/Makefile:450` makes the same list a prerequisite of `non_nmm`:

```make
non_nmm : $(MODULES) $(FIRE_MODULES) $(OBJS) $(DIAGNOSTIC_MODULES_EM) $(NOAHMP_MODULES)
```

The corresponding generated configuration says:

```make
# configure.wrf:107
LIBWRFLIB = libwrflib.a

# configure.wrf:132-139
SFC             =       nvfortran
DM_FC           =       mpif90
FC              =       time $(DM_FC)
LD              =       $(FC)

# configure.wrf:197,200-201
MODULE_SRCH_FLAG =     -module $(WRF_SRC_ROOT_DIR)/main
AR              =      ar
ARFLAGS         =      ru
```

The `.F90.o` rule at `configure.wrf:418-424` invokes `$(FC)` with `$(MODULE_DIRS)`. The current tree
corroborates the configuration: there are zero `.mod` files under `phys/`, 645 directly under
`main/`, including `noahmpmainmod.mod` and `noahmpiovartype.mod`. The current
`main/libwrflib.a` contains basename-only members such as `NoahmpMainMod.o` and
`NoahmpDriverMainMod.o`.

So “one flat archive” is correct in the operational sense relevant here: both flavors would be
compiled into one shared module namespace and archived into `main/libwrflib.a`.

There is also an object-member hygiene issue. GNU `ar ru` accepted two path-qualified objects both
named `Same.o` and retained two members both displayed as `Same.o`. That is linkable when their
symbols differ, but updates/extraction and WRF's archive-membership gate become ambiguous. Option A
should therefore prefix generated source/object basenames as well as Fortran module names.

### 1.3 Concrete NVFORTRAN experiment

Scratch directory:

`/glade/derecho/scratch/fzhao/tmp/w3-module-collision.z2MZCw`

The two defining sources were deliberately different:

```fortran
module CollisionMod                 ! upstream.F90
  implicit none
  integer :: shared_marker = 101
contains
  integer function upstream_value()
    upstream_value = shared_marker
  end function upstream_value
end module CollisionMod
```

```fortran
module CollisionMod                 ! ported.F90
  implicit none
  integer :: shared_marker = 202
contains
  integer function ported_value()
    ported_value = shared_marker
  end function ported_value
end module CollisionMod
```

Separate `upstream_entry` and `ported_entry` objects use their respective module procedures, and
`main_both` calls both entries. This forces a real linker to extract both module objects; it avoids
the misleading case where archive search happens to extract only the first duplicate.

After loading the WRF NVHPC environment, `mpif90 -show` begins with this compiler, the same exact
binary used by the accepted C10 build:

```text
/glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/bin/nvfortran
```

Its version is:

```text
nvfortran 25.9-0 64-bit target on x86-64 Linux -tp znver5
NVIDIA Compilers and Tools
Copyright (c) 2025, NVIDIA CORPORATION & AFFILIATES.  All rights reserved.
```

The probe used WRF's relevant V100 flags from `configure.wrf:140-141,170-172,187,192,194-197,251`:

```text
-O2 -tp=skylake -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed
-Minfo=accel -w -Mfree -byteswapio -r4 -i4 -module mod
```

Result by stage:

1. Compile upstream `CollisionMod`: exit 0, no diagnostic.
2. Compile its user against that `.mod`: exit 0.
3. Compile the second `CollisionMod` into the same module directory: exit 0, **no duplicate-module
   diagnostic**. It silently replaced `mod/collisionmod.mod`; in the recorded exact-flag run the
   hash changed from `87d31e5fa87572dd567b370148b87d277c8fb05032cbdf21d663befe67a6d09f`
   to `c823830fbc4245064399edb54fa1fd781e3a84ac58ce0636706aa15f09e05a02`.
4. Compile its user: exit 0.
5. `ar ru libwrflib.a upstream.o ported.o upstream_user.o ported_user.o`: exit 0, with all four
   members present.
6. Link `main_both.o libwrflib.a`: exit **2**. The verbatim linker diagnostic was:

```text
/usr/bin/ld: libwrflib.a(ported.o): in function `collisionmod_':
nvfortranOre40sR8bSO.ll:(.text+0x0): multiple definition of `collisionmod_'; libwrflib.a(upstream.o):nvfortranOTd48SOK198.ll:(.text+0x0): first defined here
/usr/bin/ld: libwrflib.a(ported.o):(.data+0x0): multiple definition of `_collisionmod_8_'; libwrflib.a(upstream.o):(.data+0x0): first defined here
pgacclnk: child process exit status 1: /usr/bin/ld
```

I repeated the compile with separate `mods_upstream/` and `mods_ported/` directories and put the
objects in separate `libupstream.a` and `libported.a`. Both compiles and both archive creations
succeeded. Linking both libraries still exited 2:

```text
/usr/bin/ld: libported.a(ported_sep.o): in function `collisionmod_':
nvfortransc2A89owsj.ll:(.text+0x0): multiple definition of `collisionmod_'; libupstream.a(upstream_sep.o):nvfortransc2_SsyGmI.ll:(.text+0x0): first defined here
/usr/bin/ld: libported.a(ported_sep.o):(.data+0x0): multiple definition of `_collisionmod_8_'; libupstream.a(upstream_sep.o):(.data+0x0): first defined here
pgacclnk: child process exit status 1: /usr/bin/ld
```

The exact finding is therefore more specific than the preliminary claim: duplicate module names
do **not** necessarily cause a compile-time or archive-time error with NVFORTRAN. A common module
directory is silently order-dependent. Separate module directories preserve two incompatible
compile-time interfaces, but they do not rename the module's external symbols. When both
implementations are needed, the final link fails. A link that needs only one could instead succeed
by archive-order selection, which is silent selection, not coexistence.

## 2. What the fallback actually needs

### 2.1 Correction to the `NoahmpMainMod` call counts

The live, profiler-instrumented `phys/noahmp/src/NoahmpMainMod.F90` has **26 executable call
statements**, not 27: 14 physics calls and 12 `system_clock` calls. The pinned pristine upstream
file has the 14 physics calls. The final C10 file has **11 executable calls**, not 12.

The off-by-one in each preliminary number comes from counting this comment as a statement:

```fortran
! call sprinkler irrigation before canopy process to have canopy interception
```

The substantive conclusion is unchanged. C10 removed exactly three executable top-level calls:
`IrrigationPrepare`, `IrrigationSprinkler`, and `BiochemCropMain`.

### 2.2 All specialized dispatch calls removed from the tree

`generate_s4_specialized.py:2-6` explicitly says the unsupported `use` and `call` statements are
physically absent from nine dispatch files. Its generated `manifest.json` contains **30 distinct
routine names and 34 removed call sites**. These are all of them:

| Removed routine (site count) | Upstream reachability condition | Upstream source |
|---|---|---|
| `BiochemCropMain` (1) | `OptCropModel == 1` and `FlagDynamicCrop` | `NoahmpMainMod.F90:113-114` |
| `IrrigationPrepare` (1) | Call is unconditional, and this routine does not itself test `OptIrrigation`. WRF initialization uses `IOPT_IRR`; the routine uses `IOPT_IRRM`, cropland/fraction, rainfall, and `FlagSoilProcess`. | `NoahmpMainMod.F90:76`; `IrrigationPrepareMod.F90:46-80` |
| `IrrigationSprinkler` (1) | cropland and `IrrigationAmtSprinkler > 0` | `NoahmpMainMod.F90:83-84` |
| `IrrigationFlood` (1) | within `FlagSoilProcess`, cropland and `IrrigationAmtFlood > 0` | `WaterMainMod.F90:174-178` |
| `IrrigationMicro` (1) | within `FlagSoilProcess`, cropland and `IrrigationAmtMicro > 0` | `WaterMainMod.F90:180-182` |
| `SnowCoverGroundAR25` (1) | `IOPT_SCF` / `OptSnowCoverGround == 2` | `EnergyMainMod.F90:199-200` |
| `SnowpackCompaction` (1) | multilayer snow and `IOPT_COMPACT` / `OptSnowCompaction == 1` | `SnowWaterMainMod.F90:81-83` |
| `SnowAerosolSnicar` (1) | `IOPT_ALB` / `OptSnowAlbedo == 3` | `SnowWaterMainMod.F90:137-138` |
| `SnowAgingBats` (1) | `OptSnowAlbedo == 1`; runs at night too | `SurfaceAlbedoMod.F90:112-113` |
| `SnowAgingSnicar` (1) | inside `OptSnowAlbedo == 3` | `SurfaceAlbedoMod.F90:116-121` |
| `SnowAlbedoBats` (1) | `OptSnowAlbedo == 1` and daylight | `SurfaceAlbedoMod.F90:124,135` |
| `SnowAlbedoSnicar` (1) | `OptSnowAlbedo == 3` and daylight | `SurfaceAlbedoMod.F90:124,137` |
| `ResistanceBareGroundChen97` (1) | `IOPT_SFC` / `OptSurfaceDrag == 2`, bare-ground flux iteration | `SurfaceEnergyFluxBareGroundMod.F90:131-132` |
| `ResistanceAboveCanopyChen97` (1) | `OptSurfaceDrag == 2`, vegetated flux iteration | `SurfaceEnergyFluxVegetatedMod.F90:230-231` |
| `ResistanceCanopyStomataJarvis` (2) | `IOPT_CRS` / `OptStomataResistance == 2`, first energy iteration; sunlit and shaded calls | `SurfaceEnergyFluxVegetatedMod.F90:253-259` |
| `SoilWaterSupercoolKoren99` (1) | land, `IOPT_FRZ` / `OptSoilSupercoolWater == 2`, below-freezing layer | `SoilSnowWaterPhaseChangeMod.F90:119-128` |
| `RunoffSurfaceTopModelGrd` (1) | `IOPT_RUNSRF` / `OptRunoffSurface == 1` | `SoilWaterMainMod.F90:146` |
| `RunoffSurfaceTopModelEqui` (1) | `OptRunoffSurface == 2` | `SoilWaterMainMod.F90:147` |
| `RunoffSurfaceBATS` (1) | `OptRunoffSurface == 4` | `SoilWaterMainMod.F90:149` |
| `RunoffSurfaceTopModelMMF` (1) | `OptRunoffSurface == 5` | `SoilWaterMainMod.F90:150` |
| `RunoffSurfaceVIC` (2) | `OptRunoffSurface == 6`; initial and positive-inflow substep sites | `SoilWaterMainMod.F90:151,174` |
| `RunoffSurfaceXinAnJiang` (2) | `OptRunoffSurface == 7`; initial and positive-inflow substep sites | `SoilWaterMainMod.F90:152,175` |
| `RunoffSurfaceDynamicVic` (2) | `OptRunoffSurface == 8`; initial and positive-inflow substep sites | `SoilWaterMainMod.F90:153,176` |
| `RunoffSurfaceWetland` (1) | `IOPT_WETLAND` / `OptWetlandModel > 0` | `SoilWaterMainMod.F90:156-157` |
| `RunoffSubSurfaceGroundWater` (1) | `IOPT_RUNSUB` / `OptRunoffSubsurface == 1` | `SoilWaterMainMod.F90:245` |
| `RunoffSubSurfaceEquiWaterTable` (1) | `OptRunoffSubsurface == 2` | `SoilWaterMainMod.F90:140` |
| `RunoffSubSurfaceShallowWaterMMF` (1) | `OptRunoffSubsurface == 5` | `SoilWaterMainMod.F90:259` |
| `TileDrainageSimple` (1) | `IOPT_TDRN == 1`, `TileDrainFrac > 0.3`, and surface runoff option 3 | `SoilWaterMainMod.F90:190-193` |
| `TileDrainageHooghoudt` (1) | `IOPT_TDRN == 2`, `TileDrainFrac > 0.1`, and surface runoff option 3 | `SoilWaterMainMod.F90:194-196` |
| `WetlandWaterZhang22` (1) | `OptWetlandModel > 0` | `WaterMainMod.F90:211-215` |

A raw upstream-versus-C10 call multiset has one additional absent call, so the literal final-tree
total is **35 sites and 31 routine names**. The extra routine is `MatrixSolverTriDiagonal`, called
at upstream `SoilMoistureSolverMod.F90:81`. It was not removed as unsupported physics: C6 replaced
it with an exact-order, scalar, four-layer inline solver (`generate_c6_soil_solver.py:114-137`). It
has no namelist/land-cover guard. It is listed separately so “dropped call” is not conflated with
“deleted fallback branch.”

### 2.3 Routine bodies versus executable paths

The preliminary description “the ported tree deleted the out-of-envelope physics” is true for the
dispatch and portions of the input/output contract, but not for the routine files themselves. A
direct definition scan found **all 30 S4-removed routine bodies still present** in the final C10
`src/` tree. For example, `BiochemCropMainMod.F90`, `IrrigationPrepareMod.F90`, every named runoff
module, and the SNICAR modules still define their routines.

What is absent is the executable route to them:

- S4 removed 34 calls and the corresponding 30 `use` imports from the nine active dispatch files.
- `GeneralInitMod.F90:68-72` replaced the USGS/MODIS choice with an unconditional USGS mapping.
- S4c applied **88 recorded transformations in ten transfer files**, including 54 dead parameter
  assignments. `generate_s4c_specialized.py:284-340` removes SNICAR, crop, irrigation, alternative
  soil, urban, glacier, wetland, and `WRF_HYDRO` transfer branches.
- The C5 manifest records 160 persistent allocatable components converted to fixed shape and 160
  allocations removed for exactly four soil, three snow, and two radiation layers.
- C6 hard-codes the four-layer soil solver.
- The ported HRLDAS driver has neither the upstream WRF sea-ice bookkeeping nor the urban block nor
  the `NoahmpMainGlacier` split. The ported tree is also wholly missing the WRF-only
  `NoahmpUrbanDriverMainMod`, `NoahmpWRFinitMod`, and `NoahmpWRFmainMod` modules.

Compiling C10 without `-acc` makes OpenACC directives inert; it does not reconstruct any removed
call, `use`, transfer branch, driver branch, allocatable shape, or AoS component. “A host version of
the object exists” and “the requested physics remains reachable and correctly supplied” are
therefore different propositions.

### 2.4 The complete capability predicate

`diagnostics/noahmp_standalone/s4_supported_config.json:4-64` defines **51 evaluated inputs**:

| Group | Count | Required values |
|---|---:|---|
| Noah-MP | 40 | `dveg=4`; `opt_crs=1`; `opt_btr=1`; `opt_runsrf=3`; `opt_runsub=3`; `opt_compact=2`; `opt_tksno=1`; `opt_scf=1`; `opt_wetland=0`; `opt_sfc=1`; `opt_frz=1`; `opt_inf=1`; `opt_rad=3`; `opt_alb=2`; `opt_snf=1`; `opt_tbot=2`; `opt_stc=1`; `opt_gla=1`; `opt_rsf=1`; `opt_soil=1`; `opt_pedo=1`; `opt_crop=0`; `opt_irr=0`; `opt_irrm=0`; `opt_infdv=0`; `opt_tdrn=0`; `soiltstep=0`; `noahmp_acc_dt=0`; `noahmp_output=1`; SNICAR `bandnumber=1`, `solarspec=1`, `snowoptics=3`, `dustoptics=1`, `rtsolver=2`, `snowshape=3`, `use_aerosol=true`, `snowbc_intmix=true`, `snowdust_intmix=false`, `use_oc=false`, `aerosol_readtable=true` |
| dimensions | 5 | `sf_surface_physics=4`, `num_soil_layers=4`, `num_snow_layers=3`, `num_snso_layers=7`, `num_radn_layers=2` |
| WRF | 3 | `sf_urban_physics=0`, land-use enum `USGS`, not compiled with `WRF_HYDRO` |
| domain | 3 | no urban, glacier, or sea-ice columns |

`open_water_is_supported_skip=true` is metadata, not a 52nd evaluated bit. The generated contract
sets reason-mask bits 0 through 50 (`NoahmpGpuCapabilityContractMod.F90:121-171`).

`StandaloneCapabilityMod.F90:14-105` maps `NoahmpIO` into that contract and scans the tile. Its
`assert_s4_io` at lines 107-122 is a stopping guard: an unsupported mask prints the mask and executes
`error stop 31`; zero eligible land columns execute `error stop 32`. The final ported driver calls
it at `NoahmpDriverMainMod.F90:90-92`. It is not the W3 logical predicate yet.

Two inputs are hard-coded by that standalone adapter rather than read from `NoahmpIO`:
`sf_surface_physics=4` and `noahmp_acc_dt=0` (`StandaloneCapabilityMod.F90:73-80`). W3 must source
live WRF facts instead. In particular, `sf_surface_physics=2` is W7's outer null control: WRF should
not enter either Noah-MP branch at all.

### 2.5 Every named positive fallback control and host viability

The JSON has exactly **27** named positive fallback controls at lines 66-93. For every control that
can reach the current C10 driver, `assert_s4_io` rejects it before physics. The table answers the
more useful counterfactual: if that guard were bypassed and the files were compiled for the host,
does a structurally usable path remain?

| Named control | Test value | Underlying C10 host path if the guard were bypassed |
|---|---|---|
| `snicar` | `opt_alb=3` | **No.** Three land SNICAR dispatch calls and the SNICAR transfer branches are absent. The routine bodies remain disconnected. |
| `crop` | `opt_crop=1` | **No.** `BiochemCropMain` dispatch and crop input/map branches are absent. |
| `dynamic_vegetation` | `dveg=2` | **Structurally present, but unvalidated.** `PhenologyMain` still derives `FlagDynamicVeg`, `BiochemNatureVegMain` is still called, and `IOPT_DVEG` is transferred. The current guard nevertheless stops, and no dveg=2 equivalence run was found. It must still fall back. |
| `mmf_runoff` | `opt_runsrf=5` | **No.** `RunoffSurfaceTopModelMMF` dispatch is absent. |
| `vic_runoff` | `opt_runsrf=6` | **No.** Both `RunoffSurfaceVIC` sites are absent. |
| `xinanjiang_runoff` | `opt_runsrf=7` | **No.** Both `RunoffSurfaceXinAnJiang` sites are absent. |
| `dynamic_vic_runoff` | `opt_runsrf=8` | **No.** Both `RunoffSurfaceDynamicVic` sites are absent. |
| `groundwater_topmodel` | `opt_runsub=1` | **No.** `RunoffSubSurfaceGroundWater` dispatch is absent. |
| `equilibrium_water_table` | `opt_runsub=2` | **No.** `RunoffSubSurfaceEquiWaterTable` dispatch is absent. |
| `mmf_groundwater` | `opt_runsub=5` | **No.** `RunoffSubSurfaceShallowWaterMMF` dispatch is absent. |
| `wetland` | `opt_wetland=1` | **No.** Both wetland calls and wetland state/parameter/output transfer branches are absent. |
| `tile_drainage` | `opt_tdrn=1` | **No.** The simple and Hooghoudt dispatch sites are absent; relevant parameter copies were also pruned as dead. |
| `irrigation` | `opt_irr=1` | **No.** Prepare, sprinkler, flood, and micro dispatch sites are absent; crop/irrigation transfer support is pruned. |
| `bats_snow_albedo` | `opt_alb=1` | **No.** BATS aging and albedo calls are absent. |
| `ar25_snow_cover` | `opt_scf=2` | **No.** `SnowCoverGroundAR25` dispatch is absent. |
| `anderson_snow_compaction` | `opt_compact=1` | **No.** `SnowpackCompaction` dispatch is absent. |
| `chen97_surface_drag` | `opt_sfc=2` | **No.** Both bare and above-canopy Chen97 dispatches are absent. |
| `jarvis_stomata` | `opt_crs=2` | **No.** Both Jarvis shade dispatches are absent. |
| `koren_supercool` | `opt_frz=2` | **No.** Koren99 dispatch is absent. |
| `urban_option` | `sf_urban_physics=1` | **No.** WRF's urban driver behavior is not in the ported driver, and S4c removed urban transfer branches. |
| `urban_column` | `has_urban=true` | **No.** `FlagUrban` defaults false after the relevant transfer branch was removed; WRF urban handling is absent. |
| `glacier_column` | `has_glacier=true` | **No.** Glacier routine files remain, but the ported driver has no `NoahmpMainGlacier` split and glacier in/out branches were removed. |
| `seaice_column` | `has_seaice=true` | **No.** Sea ice is an upstream driver skip with required `ICE`, `SH2O`, `LAI`, and first-step writes. Those branches are not present in the ported loop; bypassing the guard would process some sea ice as land. |
| `wrf_hydro` | `compiled_wrf_hydro=true` | **No.** S4c physically removed the `#ifdef WRF_HYDRO` input and output blocks. |
| `landuse` | `MODIFIED_IGBP_MODIS_NOAH` | **No.** `GeneralInit` is hard-wired to the USGS category ranges. |
| `soil_bound` | `num_soil_layers=5` | **No.** Persistent arrays and solver dummies are explicit `1:4`; C6 unrolled the four-layer solve. |
| `surface_scheme` | `sf_surface_physics=2` | **Not a C10 host path.** WRF selects its separate Noah LSM before `NoahmpDriverMain`; this is an outer bypass/null control, not a Noah-MP fallback execution. The standalone adapter cannot observe this value because it hard-codes 4. |

This table also corrects an overgeneralization: not every predicate-negative setting has had its
implementation erased. The predicate is deliberately narrower than structural reachability.
`dveg=2` is the named example whose path remains. Other values not selected as named positive tests
may also retain branches. That does not make them supported: only a zero 51-bit mask may enter the
GPU path.

### 2.6 Required same-binary boundary

The fallback needs the upstream WRF driver, all upstream transfer modules, the upstream core, and
the full upstream `noahmp_type`; restoring only the three missing top-level calls is insufficient.
The safe call graph is:

```text
upstream NoahmpWRFmainMod + one canonical upstream NoahmpIO_type
                              |
                    read-only capability test
                         /                 \
                 false /                   \ true
                       /                     \
  verbatim upstream host loop          NoahmpGpuDriverMod
  + upstream modules/types             + NoahmpGpu* modules/types
```

The type boundary is viable. The WRF and HRLDAS `NoahmpIO_type` bodies each contain 1,104 lines;
after removing comments and whitespace their 973 code statements are identical. Their module files
differ outside the type (for example WRF exports `NoahmpIOdom`) and in SNICAR comment spacing, so
two independently compiled copies must not be used. Compile the upstream WRF definition once and
make the namespaced GPU transfer modules import that canonical type.

The wrapper must not expose either flavor's `noahmp_type`. Upstream's type has
`forcing/config/energy/water/biochem`; C10's reduced type has only `config` and uses global SoA
storage for the other families. Treating either as the other would be a nominal-type and layout
error even if duplicate symbols were forced through the linker.

## 3. Options, priced

“Pass” below means predicate false executes the pre-port upstream WRF loop and upstream physics in
the same executable. Merely rejecting an input is not a pass.

| Option | Safety property | Rough concrete cost | C10 dead-AoS interaction |
|---|---|---|---|
| **A. Namespace the GPU flavor** | **PASS — recommended** | Conservative WRF clone: 157 generated files / 31,154 physical lines; 157 `module` + 157 `end module` + 874 internal `use` rewrites = **1,188 source-statement rewrites**, plus 157 prefixed filenames/object entries. One late namespace generator, one independent audit, a manifest, and Makefile integration; estimated **450-800 new Python/build lines** (not yet implemented). | Ideal isolation: upstream keeps all five components; GPU type keeps only `config`. No C10 rollback. |
| **B. Ported tree only; abort when unsupported** | **FAIL** | Lowest incremental cost: existing stopping guard plus WRF adapter/diagnostic, roughly 1-3 driver/capability files and low hundreds of lines; no second physics tree. | Deletion remains, but unsupported WRF Noah-MP configurations cease to run. |
| **C. Separate static libraries, same module names** | **FAIL** | No physics-line changes, but two module directories, two object lists/libraries, and about 150 extra object entries. The probe still links with exit 2 when both are used. | Both incompatible `noahmp_type` layouts retain the same linker/module identity; separate archives do not isolate them. |
| **D. De-specialize the ported tree** | **FAIL as a simple restoration; conditional PASS only with a full byte-faithful dual host representation** | At least 10 dispatch/general-init files, 10 transfer files/88 transformations, 74 C5 files, C6, the SoA chain, and the WRF driver. Current C10 versus upstream `src` already spans 129 changed shared files + 8 new files and about **14,996 added/deleted line positions**. Expect at least ~150 files and many thousands of generator/source lines. | A real host path must restore the four deleted components or add a second full upstream state representation, forfeiting C10's simplicity and much of its memory saving. |

### 3.1 Option A — namespace separation

The conservative namespace inventory used for the price is all 143 C10 `src` modules, the three
utility modules WRF actually builds, and the 11 transplanted transfer/Pedo modules: **157 modules**.
Within those files there are 874 `use` statements whose targets are also in that set. Prefixing all
definitions, named ends, and internal imports therefore changes exactly 1,188 Fortran statements.
For comparison, blindly prefixing all 167 modules in the current HRLDAS tree would change 167
definitions, 167 named ends, and 923 local imports: 1,257 statements in 167 files.

A collision-only transformation could rename 149 of the conservative 157 modules and 538 imports
(836 statements), leaving the eight already-new SoA/status modules unprefixed. A uniform namespace
is preferable as an interface invariant and protects against a future upstream name acquisition;
the cost table uses that uniform version.

Implementation contract for W3/W5:

1. Add a final generated projection after C10, parameterized as, for example,
   `--module-prefix NoahmpGpu`. An empty prefix must reproduce every C10 source byte and filename.
   This can be one late generator rather than edits threaded through all 17 historical generation
   edges.
2. Rewrite only parsed module definitions, matching named `end module` statements, and `use`
   targets resolved against the generated module inventory. Do not textual-replace comments,
   strings, procedure names, or external module names.
3. Emit unique prefixed source and object basenames. Record old/new module, old/new path, every
   rewritten import, and input/output SHA-256 in a namespace manifest.
4. Do not emit a GPU copy of `NoahmpIOVarType`. Keep `use NoahmpIOVarType, only: NoahmpIO_type`
   unprefixed in the GPU boundary modules. External WRF, MPI, NetCDF, capability-contract, and C4
   payload modules also remain outside the mechanical map unless explicitly added to it.
5. Put GPU-only types and routines behind `NoahmpGpuDriverMod`. If public routine names are the
   same, use local import renaming in that module; never import both flavors' same-named procedures
   into the dispatch scope without aliases.
6. Keep the predicate read-only and evaluate it before either path mutates `NoahmpIO`. Predicate
   false must enter a source-hashed upstream fallback region in
   `drivers/wrf/NoahmpDriverMainMod.F90`; it must not touch a namespaced transfer or type first.
7. Add independent gates: zero unintended module-name intersection, every generated `use` resolves
   once, zero source/object basename intersection, `nm` shows disjoint module symbols, and a forced
   link that extracts both flavors succeeds. Then retain W7's bit-for-bit fallback model test.

The existing S4c inventory found a 72-procedure/78-module reachable closure before the later SoA
stages. A smaller build could eventually namespace only a recomputed final closure. No post-C10 WRF
closure manifest exists, so the initial price and recommendation intentionally use the complete
157-module conservative set.

One subtle baseline choice must be frozen. W0 proved the live tree is pinned upstream plus a
profiler carrier in four files, including the host driver and `NoahmpMainMod`. Thus “verbatim
upstream” can mean pristine pinned bytes or the pre-port profiler-instrumented bytes, but not both.
For G3's pre-port binary identity, the fallback region should be pinned to W0's reconstructed
pre-port source under the same `NOAHMP_PROFILE` setting used by each arm. The physics/control flow
must remain upstream in either setting.

### 3.2 Option B — ported tree only, fail closed

This option is fail-closed but does not preserve functionality. For `sf_surface_physics=4`, every
deviation from the exact 51-input envelope stops instead of running upstream. That includes all 26
named controls other than the outer `surface_scheme` null control: SNICAR, crop, dynamic vegetation,
the named surface/subsurface runoff schemes, wetland, tile drainage, irrigation, BATS/AR25/Anderson,
Chen97/Jarvis/Koren, urban, glacier, sea ice, WRF-Hydro, MODIS land use, and five soil layers.

It also stops source-admitted configurations not represented by the 27 positive examples, including
other values of `opt_btr`, `opt_tksno`, `opt_inf`, `opt_rad`, `opt_snf`, `opt_tbot`, `opt_stc`,
`opt_gla`, `opt_rsf`, `opt_soil`, `opt_pedo`, `opt_irrm`, `opt_infdv`, `soiltstep`,
`noahmp_output`, any frozen SNICAR suboption, non-3 snow/non-7 combined/non-2 radiation dimensions,
and unlisted values of every other option. Alternative runoff values 1, 2, and 4 and tile option 2
are examples that the predicate rejects even though the positive-control list does not name them.

Two exceptions should not be mislabeled as lost configurations: open water remains a supported
skip, and `sf_surface_physics=2` stays on WRF's separate Noah path and should never call this guard.

No whole-WRF runs of those configurations were performed here, so “currently working” is not an
empirical claim. The upstream source contains their dispatch and support paths; Option B removes or
rejects those source-admitted paths.

### 3.3 Option C — separate static libraries without renaming

This option does not work with NVFORTRAN's module ABI. Separate `.mod` output directories address
which interface a dependent source sees at compile time. Separate `.a` files address archive search
order. Neither changes symbols such as `collisionmod_` and `_collisionmod_8_`. The forced two-library
probe above is the concrete failure.

Linker flags such as `--allow-multiple-definition` would not repair it: they select one definition
by order. In this tree that would combine procedures and module data compiled against different
`noahmp_type` layouts (five components upstream versus one in C10), turning a clear link failure
into an order-dependent wrong binary. This option is rejected, not deferred.

### 3.4 Option D — de-specialize the ported tree

Restoring only the 34 calls and 30 imports does not pass. Their inputs and outputs were also
specialized; WRF-specific sea-ice/urban/glacier behavior is absent; `WRF_HYDRO` blocks are gone;
land use is hard-wired; state shapes and the solver require four layers; and the host would still
be a transformed SoA implementation rather than the requested upstream oracle.

A version that genuinely passes would need two representations inside one source architecture:
the byte-faithful upstream AoS host path and the specialized SoA device path, with explicit
conversion/dispatch boundaries. That is duplication under a more coupled design. It must restore
the four C10-deleted `forcing`, `energy`, `water`, and `biochem` components for the host or introduce
a separate full host state type. It also has to conditionalize every C1-C6 and SoA assumption so
host compilation can use dynamic layer counts and all transfer branches without expanding the
device closure.

The concrete lower bounds explain the price:

- 34 S4 fallback calls plus 30 imports across nine dispatch files, plus `GeneralInit`;
- 88 S4c transfer transformations in ten files, 54 of them dead-parameter copies;
- 160 fixed components and 160 removed allocations in C5 across a 74-file generated set;
- the C6 fixed-four-layer solver replacement;
- four C10-deleted top-level AoS components;
- 129 changed shared `src` files plus eight new `src` files in the final upstream/C10 comparison,
  with 9,762 added and 5,234 deleted line positions (14,996 total source churn), before a WRF driver
  is authored.

The design would be harder to audit than two disjoint module namespaces, would couple the upstream
oracle to accelerator constraints, and would give back the roughly one-copy state-memory reduction
that motivated C10. It is not recommended.

## 4. Corrections to the task framing

1. **Call counts:** live `NoahmpMainMod` has 26 executable calls and C10 has 11, not 27 and 12. The
   extra apparent “call” in both files is a comment. After removing 12 profiler `system_clock`
   calls, pristine upstream has 14 physics calls versus C10's 11; the three named removals are
   correct.
2. **Dropped-call total:** S4 removed 34 dispatch call sites for 30 routines, not 35. The final C10
   raw diff has 35/31 only because C6 also inlined `MatrixSolverTriDiagonal`; that is an optimization,
   not missing fallback physics.
3. **Physics deletion wording:** all 30 removed-dispatch routine definitions still exist in C10.
   The calls/imports and necessary portions of transfer/driver support are gone, so the paths are
   non-executable. This distinction does not rescue ported-only fallback.
4. **Not every unsupported setting is structurally gone:** named `dveg=2` still has a plausible host
   path, although the guard rejects it and it is unvalidated. The capability predicate is an exact
   validation envelope, not merely a list of deleted routines.
5. **Collision count:** 135 shared names is correct for `src` alone. The complete source trees share
   158; WRF's actual 160-entry `NOAHMP_MODULES` list shares 157 because it omits
   `ErrorHandleMod.o`.
6. **Failure phase:** NVFORTRAN did not reject the second module compile and `ar` did not reject the
   duplicate. The second `.mod` silently overwrote the first; the forced final link produced the
   literal multiple-definition error.
7. **Separate module directories:** they do not make the two flavors linkable. They only allow each
   dependent object to compile against a different interface before the identical linker symbols
   collide.
8. **Dead AoS count:** current C10 removed four components—`forcing`, `energy`, `water`, and
   `biochem`—and retained `config`. The older integration plan text saying “five dead AoS
   components” is stale; the task's “four components” statement is correct.
9. **`sf_surface_physics=2`:** this is an outer WRF null/bypass control, not a call to the upstream
   Noah-MP fallback loop. The current standalone `assert_s4_io` hard-codes the value 4 and cannot
   test that control through `NoahmpIO`.
10. **“Verbatim upstream” baseline:** the live pre-port tree includes the profiler carrier, so the
    exact byte baseline must be declared per build arm. W0 proves how to reconstruct both the
    pinned upstream input and the live profiler post-state.

The central claims that *are* confirmed are: the ported flavor cannot provide general WRF fallback,
genuine upstream physics must coexist in the binary, all 135 core module names collide, and WRF
currently assembles the Noah-MP objects through one `NOAHMP_MODULES` list into one
`main/libwrflib.a`.

## 5. Not verified in this task

- No driver was written and no full WRF build or model run was performed, by task scope. Therefore
  the proposed 157-module namespace projection has not yet passed a real WRF compile/link.
- No unsupported WRF case was run. “Source-admitted” above is verified from branches and transfers;
  it is not proof that every such configuration is scientifically correct or currently covered by
  WRF regression tests.
- The surviving `dveg=2` C10 path was not executed or compared with upstream. It remains fallback
  despite its structural presence.
- A post-C10 minimal device module closure was not available. The 157-module Option A price is the
  conservative complete WRF-relevant clone; a smaller exact number requires regenerating and
  auditing that closure during implementation.
- The choice between pristine-upstream and profiler-instrumented bytes for the literal fallback
  region is not stated consistently by the existing phrase “unmodified upstream.” This report
  recommends pinning the W0 pre-port source corresponding to each arm's `NOAHMP_PROFILE` setting;
  W3 must record that choice in its manifest.

## Decision record for W3

Proceed only with Option A and these invariants:

- upstream WRF modules and their full AoS state remain canonical and unprefixed;
- all generated GPU implementation modules and object basenames are disjointly namespaced;
- the only shared Noah-MP data type at dispatch is the single upstream `NoahmpIO_type`;
- predicate false reaches the source-hashed upstream host-loop region before any GPU-path mutation;
- predicate true is the only route into C10;
- no linker flag or archive order is used to choose between duplicate definitions;
- C10's four-component deletion is not reverted.
