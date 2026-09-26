# C3 diagnosis

The current C3 archive is **584 members**, versus **747** in C2. The exact difference is **163 port-only GPU/profiling members**; no upstream member in C2 is missing from C3. Job **7556294 linked successfully**, then failed its invalid comparison against the ported archive. This is a build-completeness finding, not a runtime/numerical validation.

The first three jobs really failed. Their causes were a parallel Fortran-module dependency failure (7552687) and a ported Noah-MP driver combined with upstream build rules (7553025 and 7555620). Serial compilation alone did not fix the latter. Separately, the old restoration missed OpenACC directives in `physics_mmm/mp_wsm6_effectRad.F90`, so the latest source tree still needs that pristine-source correction.

## Inputs and reproducible evidence

All inputs were read only. Only `git -C <repo> show v4.8.0:<path>` and `git -C <repo> ls-tree` were used on the repository.

- C2 archive: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/phase14_hotspot_20260917/build_cpu/WRFV4.8.0/main/libwrflib.a`
- C3 archive: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/cldfra_attribution_20260920/build_c3_pristine/WRFV4.8.0/main/libwrflib.a`
- Repository: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0`
- Logs: `/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/cldfra_attribution_20260920/logs/build_c3.<job>.desched1/compile.log`

The complete old script, including its header, was read. Saved raw `ar t` output is in [evidence/c2.members](evidence/c2.members) and [evidence/c3.members](evidence/c3.members). [evidence/missing_members.tsv](evidence/missing_members.tsv) records each absent member and its uniquely matched C2 object directory. [evidence/compile_errors.txt](evidence/compile_errors.txt) records all nvfortran severe/fatal and make ignored-error lines in the four logs.

Comparison uses member multiplicities, not just a set: both archives contain `track_driver.o` twice. There are 746 distinct C2 names and 583 distinct C3 names. All 163 absent names occur once in C2; none exists on the current C3 disk either. There are no C3-only names. None of the 163 names occurs as an object token in the tag's `phys`, `frame`, `dyn_em`, `share`, or `main` Makefiles.

## Exact missing-member groups and their cause

“Missing” here means absent relative to **ported C2**, not a failed upstream compilation. There is **no first compile-error line for any of these five groups in 7556294**: the members are intentionally absent from upstream build rules. Assigning the earlier Noah-MP errors to these GPU objects would conflate different jobs and different objects.

| Directory | Missing members | First real compile error for these members in 7556294 | Cause |
|---|---:|---|---|
| `frame` | 1 | None; no error line exists | `module_wrf_prof.o` is our profiler, omitted by the upstream Makefile. |
| `phys` | 1 | None; no error line exists | `module_ysu_gpu_workspace.o` is our GPU workspace, omitted by the upstream Makefile. |
| `phys/noahmp/drivers/wrf` | 18 | None; no error line exists | Port-only GPU driver/transfer modules, absent from pristine Noah-MP and upstream build rules. |
| `phys/noahmp/src` | 141 | None; no error line exists | Port-only GPU implementation/type modules, absent from pristine Noah-MP and upstream build rules. |
| `phys/noahmp/utility` | 2 | None; no error line exists | Port-only GPU utilities, absent from pristine Noah-MP and upstream build rules. |
| **Total** | **163** | **No failed upstream object group in the latest archive** | **747 − 163 = 584** |

### `frame` — 1 members

```text
module_wrf_prof.o
```

### `phys` — 1 members

```text
module_ysu_gpu_workspace.o
```

### `phys/noahmp/drivers/wrf` — 18 members

```text
GpuBiochemVarInTransferMod.o
GpuBiochemVarOutTransferMod.o
GpuC4ParameterTypeMod.o
GpuConfigVarInTransferMod.o
GpuConfigVarOutTransferMod.o
GpuDriverMainMod.o
GpuEnergyVarInTransferMod.o
GpuEnergyVarOutTransferMod.o
GpuForcingVarInTransferMod.o
GpuForcingVarOutTransferMod.o
GpuIOVarInitMod.o
GpuInitMainMod.o
GpuPedoTransferSR2006Mod.o
GpuReadTableMod.o
GpuSnowInitMod.o
GpuWaterVarInTransferMod.o
GpuWaterVarOutTransferMod.o
NoahmpGpuDriverMod.o
```

### `phys/noahmp/src` — 141 members

```text
GpuAtmosForcingMod.o
GpuBalanceErrorCheckGlacierMod.o
GpuBalanceErrorCheckMod.o
GpuBiochemCropMainMod.o
GpuBiochemNatureVegMainMod.o
GpuBiochemSoaVarType.o
GpuBiochemVarInitMod.o
GpuBiochemVarType.o
GpuCanopyHydrologyMod.o
GpuCanopyRadiationTwoStreamMod.o
GpuCanopyWaterInterceptMod.o
GpuCarbonFluxCropMod.o
GpuCarbonFluxNatureVegMod.o
GpuConfigSoaVarType.o
GpuConfigVarInitMod.o
GpuConfigVarType.o
GpuCropGrowDegreeDayMod.o
GpuCropPhotosynthesisMod.o
GpuEnergyMainGlacierMod.o
GpuEnergyMainMod.o
GpuEnergySoaVarType.o
GpuEnergyVarInitMod.o
GpuEnergyVarType.o
GpuForcingSoaVarType.o
GpuForcingVarInitMod.o
GpuForcingVarType.o
GpuGeneralInitGlacierMod.o
GpuGeneralInitMod.o
GpuGlacierIceThermalPropertyMod.o
GpuGlacierPhaseChangeMod.o
GpuGlacierTemperatureMainMod.o
GpuGlacierTemperatureSolverMod.o
GpuGlacierThermalDiffusionMod.o
GpuGroundAlbedoGlacierMod.o
GpuGroundAlbedoMod.o
GpuGroundRoughnessPropertyGlacierMod.o
GpuGroundRoughnessPropertyMod.o
GpuGroundThermalPropertyGlacierMod.o
GpuGroundThermalPropertyMod.o
GpuGroundWaterTopModelMod.o
GpuHumiditySaturationMod.o
GpuIrrigationFloodMod.o
GpuIrrigationInfilPhilipMod.o
GpuIrrigationMicroMod.o
GpuIrrigationPrepareMod.o
GpuIrrigationSprinklerMod.o
GpuIrrigationTriggerMod.o
GpuMainGlacierMod.o
GpuMainMod.o
GpuMatrixSolverTriDiagonalMod.o
GpuPhenologyMainMod.o
GpuPrecipitationHeatAdvectGlacierMod.o
GpuPrecipitationHeatAdvectMod.o
GpuPsychrometricVariableGlacierMod.o
GpuPsychrometricVariableMod.o
GpuResistanceAboveCanopyChen97Mod.o
GpuResistanceAboveCanopyMostMod.o
GpuResistanceBareGroundChen97Mod.o
GpuResistanceBareGroundMostMod.o
GpuResistanceCanopyStomataBallBerryMod.o
GpuResistanceCanopyStomataJarvisMod.o
GpuResistanceGroundEvaporationGlacierMod.o
GpuResistanceGroundEvaporationMod.o
GpuResistanceLeafToGroundMod.o
GpuRunoffSubSurfaceDrainageMod.o
GpuRunoffSubSurfaceEquiWaterTableMod.o
GpuRunoffSubSurfaceGroundWaterMod.o
GpuRunoffSubSurfaceShallowMmfMod.o
GpuRunoffSurfaceBatsMod.o
GpuRunoffSurfaceDynamicVicMod.o
GpuRunoffSurfaceExcessDynamicVicMod.o
GpuRunoffSurfaceFreeDrainMod.o
GpuRunoffSurfaceTopModelEquiMod.o
GpuRunoffSurfaceTopModelGrdMod.o
GpuRunoffSurfaceTopModelMmfMod.o
GpuRunoffSurfaceVicMod.o
GpuRunoffSurfaceWetlandMod.o
GpuRunoffSurfaceXinAnJiangMod.o
GpuShallowWaterTableMmfMod.o
GpuSnowAerosolSnicarMod.o
GpuSnowAgingBatsMod.o
GpuSnowAgingSnicarMod.o
GpuSnowAlbedoBatsMod.o
GpuSnowAlbedoClassMod.o
GpuSnowAlbedoSnicarMod.o
GpuSnowCoverGlacierMod.o
GpuSnowCoverGroundAR25Mod.o
GpuSnowCoverGroundNiu07Mod.o
GpuSnowFreshRadiusMod.o
GpuSnowLayerCombineMod.o
GpuSnowLayerDivideMod.o
GpuSnowLayerWaterComboMod.o
GpuSnowRadiationSnicarMod.o
GpuSnowThermalPropertyMod.o
GpuSnowWaterMainGlacierMod.o
GpuSnowWaterMainMod.o
GpuSnowfallBelowCanopyMod.o
GpuSnowpackCompactionAR24Mod.o
GpuSnowpackCompactionMod.o
GpuSnowpackHydrologyGlacierMod.o
GpuSnowpackHydrologyMod.o
GpuSoaAllocMod.o
GpuSoilHydraulicPropertyMod.o
GpuSoilMoistureSolverMod.o
GpuSoilSnowTemperatureMainMod.o
GpuSoilSnowTemperatureSolverMod.o
GpuSoilSnowThermalDiffusionMod.o
GpuSoilSnowWaterPhaseChangeMod.o
GpuSoilThermalPropertyMod.o
GpuSoilWaterDiffusionRichardsMod.o
GpuSoilWaterInfilGreenAmptMod.o
GpuSoilWaterInfilPhilipMod.o
GpuSoilWaterInfilSmithParlangeMod.o
GpuSoilWaterMainMod.o
GpuSoilWaterSupercoolKoren99Mod.o
GpuSoilWaterSupercoolNiu06Mod.o
GpuSoilWaterTranspirationMod.o
GpuStatusMod.o
GpuSurfaceAlbedoGlacierMod.o
GpuSurfaceAlbedoMod.o
GpuSurfaceEmissivityGlacierMod.o
GpuSurfaceEmissivityMod.o
GpuSurfaceEnergyFluxBareGroundMod.o
GpuSurfaceEnergyFluxGlacierMod.o
GpuSurfaceEnergyFluxVegetatedMod.o
GpuSurfaceRadiationGlacierMod.o
GpuSurfaceRadiationMod.o
GpuTileDrainageEquiDepthMod.o
GpuTileDrainageHooghoudtMod.o
GpuTileDrainageSimpleMod.o
GpuVaporPressureSaturationMod.o
GpuVarType.o
GpuWaterMainGlacierMod.o
GpuWaterMainMod.o
GpuWaterSoaAllocMod.o
GpuWaterSoaVarType.o
GpuWaterTableDepthSearchMod.o
GpuWaterTableEquilibriumMod.o
GpuWaterVarInitMod.o
GpuWaterVarType.o
GpuWetlandWaterZhang22Mod.o
```

### `phys/noahmp/utility` — 2 members

```text
GpuCheckNanMod.o
GpuPiecewiseLinearInterp1dMod.o
```

## First real errors and cascades in the earlier jobs

Line numbers below are **compile.log line numbers**, not the generated Fortran source line numbers inside parentheses. Every quoted message is copied from the indicated log.

| Job | First real error | Root cause and evidence |
|---|---|---|
| `7552687` | **3206:** `NVFORTRAN-F-0004-Unable to open MODULE file ccpp_kind_types.mod (physics_mmm/bl_shinhong.tmp.f90: 3)` | Physics make used `-j 8` at **3154**. `bl_shinhong.o` started at **3195**, before `ccpp_kind_types.o` started at **3199**. The required module was unavailable; make ignored the failure at **3211**. |
| `7553025` | **6380:** `NVFORTRAN-F-0004-Unable to open MODULE file noahmpgpucapabilitymod.mod (noahmp/drivers/wrf/NoahmpDriverMainMod.tmp.f90: 10)` | Upstream `phys/Makefile` was paired with the ported Noah-MP driver, which contains `use NoahmpGpuCapabilityMod` and `use NoahmpGpuDriverMod`. The upstream rules do not provide those modules. This job used `-j 2` at **3145**, but the concrete first error is the missing port dependency, not proof of a race. |
| `7555620` | **6124:** `NVFORTRAN-F-0004-Unable to open MODULE file noahmpgpucapabilitymod.mod (noahmp/drivers/wrf/NoahmpDriverMainMod.tmp.f90: 10)` | The same source/build-rule mismatch persists with **`-j 1` at 3145**, proving that serialization alone cannot repair it. |
| `7556294` | **None.** No nvfortran severe/fatal, make ignored-error, or undefined-reference messages. | Serial physics make at **3145**; **6908** says `Executables successfully built`; **6910–6913** list `ndown.exe`, `real.exe`, `tc.exe`, and `wrf.exe`. The failure is in **job.log 45–47**, where 584 is compared with 747. |

The directory-level error chains explain the genuinely incomplete earlier builds:

| Directory / first affected object(s) | First error in that group | Cause and downstream effect |
|---|---|---|
| `phys/physics_mmm`: `bl_shinhong.o` | 7552687 **3206**: `NVFORTRAN-F-0004-Unable to open MODULE file ccpp_kind_types.mod (physics_mmm/bl_shinhong.tmp.f90: 3)` | Parallel dependency ordering described above. |
| `phys`: `module_bl_shinhong.o` | 7552687 **4402**: `NVFORTRAN-F-0004-Unable to open MODULE file bl_shinhong.mod (module_bl_shinhong.f90: 4)` | Cascades into `module_pbl_driver.o` (**6249**, missing `module_bl_shinhong.mod`) and `module_physics_init.o` (**6416**, same missing module). Archiving first fails at **6433**: `ar: module_bl_shinhong.o: No such file or directory`. |
| `dyn_em`: `start_em.o` | 7552687 **6657**: `NVFORTRAN-F-0004-Unable to open MODULE file module_physics_init.mod (start_em.f90: 37)` | Cascades into `module_first_rk_step_part1.o` (**6704**, missing `module_pbl_driver.mod`) and `solve_em.o` (**6718**, missing `module_first_rk_step_part1.mod`); archive failure at **6725**. |
| `phys/noahmp/drivers/wrf`: `NoahmpDriverMainMod.o` | 7553025 **6380** / 7555620 **6124**: missing `noahmpgpucapabilitymod.mod`, quoted above | Ported driver cannot compile with pristine build rules. `NoahmpWRFmainMod.o` first fails at 7553025 **6392** / 7555620 **6136**: `NVFORTRAN-F-0004-Unable to open MODULE file noahmpdrivermainmod.mod (noahmp/drivers/wrf/NoahmpWRFmainMod.tmp.f90: 90)`. |
| `phys`: `module_surface_driver.o` | 7553025 **6404** / 7555620 **6164**: `NVFORTRAN-F-0004-Unable to open MODULE file noahmpwrfmainmod.mod (module_surface_driver.f90: 347)` | Downstream of the Noah-MP driver failure. Physics archive update fails at **6420** in both logs: `ar: module_surface_driver.o: No such file or directory`. |
| `dyn_em`: `module_first_rk_step_part1.o` | 7553025 **6659** / 7555620 **6566**: `NVFORTRAN-F-0004-Unable to open MODULE file module_surface_driver.mod (module_first_rk_step_part1.f90: 43)` | Then `solve_em.o` fails at 7553025 **6679** / 7555620 **6633**: `NVFORTRAN-F-0004-Unable to open MODULE file module_first_rk_step_part1.mod (solve_em.f90: 80)`. Archive failure at **6688** in both logs. |

The three failed logs contain 9/6/6 nvfortran fatal messages and 16/12/12 make ignored errors respectively. The latest contains zero of each. The ensuing link errors in the first three jobs are consequences of the failed archive updates; not every object omitted by an aborted `ar` invocation necessarily failed its own compilation. Historical archive snapshots are not available here; the exact 163-member inventory above belongs to the current/latest archive only.

`XLAND == 2` cannot prevent these compile-time USE dependencies. Likewise, a zero `compile` exit status is not sufficient because WRF uses `make -i`. The old header's explanation of job 7553025 as a race is incomplete: its actual first error, also reproducible serially in 7555620, identifies the ported Noah-MP dependency.

## The latest binary exists, but the old pristine-source scan was incomplete

The current read-only C3 contains nonempty `main/wrf.exe` (63,646,424 bytes) and `main/real.exe` (48,545,528 bytes). All six newly requested objects, plus both previously required Noah-MP drivers, exist on disk and occur in `libwrflib.a`:

```text
dyn_em/solve_em.o
phys/module_ra_rrtmg_lw.o
phys/module_ra_rrtmg_sw.o
phys/module_radiation_driver.o
dyn_em/module_first_rk_step_part1.o
phys/module_surface_driver.o
phys/noahmp/drivers/wrf/NoahmpDriverMainMod.o
phys/noahmp/drivers/wrf/NoahmpWRFmainMod.o
```

All **224** current Noah-MP `*.F90` files match the supplied pristine copy byte for byte, with no missing/extra F90 files. Thus job.log **38**, `(phys/noahmp is left ported on purpose: XLAND == 2 everywhere, Noah-MP never runs)`, is a stale message, not evidence that the final driver is ported. Job.log **13** actually records the unported replacement. Its pre-clean reference count of 322 at **14** included more than the active F90 sources and was not an enforced source-only check.

Of the **13** `physics_mmm/*.F90` files, **one differs**: `mp_wsm6_effectRad.F90`. The difference consists of eight added `!$acc` directive lines, starting at current C3 source line **118** (data region, parallel loops, private/reduction clauses, and end data). The old script restored only `mp_wsm6.F90`, `bl_ysu.F90`, and `sf_sfclayrev.F90`, and its tag scan cannot inspect a gitlink's contents. Those directives are ignored without `-acc`, so this is a pristine-source violation, not the cause of missing archive members. Whole-submodule replacement fixes it without editing upstream source.

## New build script and validation policy

`build_c3_v2.pbs` keeps the PBS account/queue/node/walltime settings, fixes the destination to this workspace's `tree/WRFV4.8.0`, restores and independently compares all **454 tracked blobs** under `phys dyn_em share frame main Registry` (including missing files and files of every extension), and copies both supplied pristine submodules in full, excluding only build artifacts and `.git` metadata. It never imports srahimi's Registry. The other five physics submodules and their interface links come from C2. C2's existing frozen top-level Makefile is retained so the build does not fetch submodules.

The dry run does not invoke the guarded `rm -rf -- ./tree`, `./clean`, or `./compile`. Logs and temporary files are local to this workspace. No PBS job was submitted and no existing file was deleted, renamed, or moved by this work.

The script requires `main/wrf.exe`, the six requested objects and both Noah-MP drivers on disk and in the archive, no missing expected pristine archive members, and no compiler/ignored-make/link error diagnostics. It always invokes `./compile -j 1 em_real` in the real build, and refuses GPU compiler flags.

**Count-policy conflict:** the explicitly requested **at least 700** members and the old **at least 95% of 747 (=709 after integer truncation)** guard are retained pending a change in requirements. They will reject the observed complete **584-member** pristine archive. Adding port-only objects to satisfy that threshold would invalidate C3. The appropriate completeness reference is all C2 members after excluding the 163 documented port-only members; the script already computes and verifies that full expected member list as an additional check. Dry-run acceptance can pass independently of this later build-policy conflict.

## Verification

Executed locally on 2026-09-23:

```console
$ bash -n build_c3_v2.pbs && echo SYNTAX_OK
SYNTAX_OK
$ DRYRUN=1 PBS_JOBID=dryrun bash build_c3_v2.pbs ; echo rc=$?
```

Relevant output from the passing run (full output in [job.log](logs/build_c3_v2.dryrun.Ebupni/job.log)):

```text
restored 454 tracked files from v4.8.0
0 files differ; checked 454 tracked files (including missing files)
  noahmp: 224 pristine *.F90 files; diff -rq rc=0, no output
  physics_mmm: 13 pristine *.F90 files; diff -rq rc=0, no output
278 upstream directive-comment lines recorded; tracked files already byte-verified
0 OpenACC directives / NoahmpGpu references in pristine noahmp and physics_mmm
SFC             =       nvfortran
DM_FC           =       mpif90
FCOPTIM         =       -O3 -fast -Mvect=noaltcode -Mprefetch=distance:8 # -Mfprelaxed # -Minfo=all =Mneginfo=all
Reference: C2 747 members, expected pristine 584 after excluding port-only members
Requested count policy: >=700 AND >=95% of C2; a 584-member pristine archive will fail this policy.
DRYRUN PREPARATION PASSED: stopping before ./clean and ./compile
rc=0
```

Both `noahmp.diff` and `physics_mmm.diff` in that log directory are empty. The prepared tree contains no `*.o`, `*.a`, or `*.exe` files. The diagnostic inventory was checked against the exact archive multiset difference: all 163 names are included, and all eight required objects are members of the old C3 archive.

The initial dry run (`logs/build_c3_v2.dryrun.kHRx85/`) passed both source comparisons but returned `rc=1` because an overly broad directive scan rejected native upstream comments in fast-radiation/accelerator sources. The scan was corrected to retain the tag's byte-identical files, report those 278 upstream comment lines, require zero port references/directives in the two replacement submodules, and reject GPU compiler flags. The rerun above passed. The initial log and all preparation files were retained; nothing needs deletion to use the script.

Syntax, path restrictions, serial invocation, dry-run placement, the sole guarded removal, all required object checks, and the count checks were reviewed statically. The real clean/compile/post-check path has not been executed in this sandbox; the count-policy conflict above remains explicit.
