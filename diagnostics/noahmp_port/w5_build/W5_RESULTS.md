PASS

W5 preparation and source checks passed on 2026-09-05. **No live installation,
WRF build, compiler invocation, or PBS submission was performed.** All new
artifacts are under `diagnostics/noahmp_port/w5_build/`; retained test fixtures
are under `/glade/derecho/scratch/fzhao/tmp/`. PASS here is the preparation result;
compiler acceptance and the build gates below remain unmeasured.

**Installer and full dry-run literal**

[install_gpu_noahmp.sh](install_gpu_noahmp.sh) defaults to dry-run. It requires
`--apply` for target writes and installs exactly the recipe's 162 paths:
159 projected S9GPU sources, the W4c driver and rewritten dispatcher, and the C4
payload. The obsolete `GpuDriverMainMod.F90` is replaced by the exact reviewed
six-line compatibility module. The other 158 S9GPU outputs stay byte-identical.
The driver remains staged at `../w3_driver/NoahmpGpuDriverMod.F90`; its W4c SHA-256
is `3b9793d66b355bd11655d1700c241db57a8264668b47aa8aaa4a446e8dcd1c37`.
All 162 origin hashes independently match `../w4_residency/w4c/audit_evidence.json`.

The installer pins [install_manifest.json](install_manifest.json) to SHA-256
`2bdeb8ac2a485a335996742ef4fa0b87e6086e8009d6e420b18f3896d70dcadc`. It verifies **all source and output payload
hashes before any copy**, records all 579 existing `phys/noahmp` entries (files,
directories and symbolic links), and guards 248 upstream paths using the clean
pinned upstream commit and the existing profiler manifest. Only an approved
upstream/profiler pre-image or the exact already-installed post-image is
accepted. New destinations must be absent or already match. Unknown contents,
symlinked destination parents, hard-linked replacements and hash mismatches are
nonzero refusals that name the path. Each copied destination is hashed again;
a final pass checks all 162 outputs and preservation of unrelated entries.
There is no deletion, rename, carrier application, or Makefile edit in the installer.
Reapplying an installed image reports `already installed` and exits 0.

The literal below is captured from the actual subprocess, including its exit
status; it is also saved in [install_dry_run.literal.txt](install_dry_run.literal.txt).
Dry-run writes evidence and a proposed overlay inside its fresh record directory;
its target-tree write count is zero.

```text
$ bash /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build/install_gpu_noahmp.sh --dry-run --record-dir /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build/dry_run_final_20260905
W5_INSTALL_MODE=dry-run
W5_INSTALL_TARGET=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
W5_INSTALL_MANIFEST_SHA256=2bdeb8ac2a485a335996742ef4fa0b87e6086e8009d6e420b18f3896d70dcadc
W5_SOURCE_SHA256_VERIFIED=162 (159 S9GPU origins, 2 staged sources, 1 C4 payload)
W5_PREINSTALL_MANIFEST=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build/dry_run_final_20260905/preinstall_manifest.tsv
W5_PRESTATE_GUARD=PASS (248 upstream paths; 162 destinations)
W5_INSTALL_PLAN=162 files; new=161; replace=1; already_installed=0
W5_CARRIER_INPUTS=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build/dry_run_final_20260905/{proposed,composition.tsv,origins.json}
W5_INSTALL_RESULT=DRY_RUN would install 162 files; target writes=0; refusal=none; exit 0
W5_DRY_RUN_EXIT_STATUS=0
```

The full per-file plan is [operations.tsv](dry_run_final_20260905/operations.tsv).
The pre-install record is [preinstall_manifest.tsv](dry_run_final_20260905/preinstall_manifest.tsv).
The carrier inputs are [composition.tsv](dry_run_final_20260905/composition.tsv),
[origins.json](dry_run_final_20260905/origins.json), and
`dry_run_final_20260905/proposed/phys/noahmp/`. The composition's input hashes
refer to pristine upstream, as the carrier builder's `validate_provenance`
requires; origin hashes are recorded separately. Calling just that reader and
validator passed for all 162 paths. **The carrier generator and preparation
script were not run.** The latter contains restore/deletion logic and is not
part of this W5 installer.

A later W0/W9 carrier freeze can consume these reviewed inputs with this command
(shown only; not executed):

```bash
TASK_W5_CARRIER_SCRATCH=$(mktemp -d /glade/derecho/scratch/fzhao/tmp/w5-carrier-freeze.XXXXXX)
TMPDIR="$TASK_W5_CARRIER_SCRATCH" python3 /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/patches/noahmp_gpu_port/build_port_carrier.py \
  /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build/dry_run_final_20260905/proposed \
  /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/upstream/noahmp \
  --input-manifest /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build/dry_run_final_20260905/composition.tsv \
  --output-dir "$TASK_W5_CARRIER_SCRATCH/carrier" --repo-root /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0
```

This freezes the proposed source overlay; acceptance of a subsequently built
image and promotion under `patches/` belong to W9. No claim of pre-port binary
identity is made: the rewritten dispatcher removes its old profiling region,
while the other three profiler-carrier sources remain at their pinned post-state.
The proposed job unsets `NOAHMP_PROFILE_CPP`.

**Module ordering and graph**

| Quantity | Count |
|---|---:|
| Current `NOAHMP_MODULES`, live `phys/Makefile:262` | 160 |
| Proposed explicit `NOAHMP_MODULES` | 321 |
| Net new object entries | 161 |
| Installation destinations | 162 |
| Fortran modules defined in the 321 source objects | 323 |
| Actual `use` statements, including CPP branches | 1,562 |
| Internal inter-object `use` statements | 1,547 |
| Distinct inter-object dependency edges | 1,542 |
| Same-file `use` statements, definition precedes use | 1 |
| External `use` statements / external module names | 14 / 12 |
| Dependency cycles | 0 |

[prepare_w5.py](prepare_w5.py) reads the actual canonical sources plus the exact
installation overlay, joins continuations, removes comments/string contents,
handles `use, intrinsic ::`, and keeps the union of CPP branches. It maps module
names to source objects, verifies the multi-module driver's intra-file ordering,
and runs a deterministic Kahn topological sort. A bootstrap preference chooses
only among graph-ready nodes: `Machine`, GPU status, the C4 type, the five SoA
types, then the allocators. No invented `use` edge is used to break a cycle.
A detected cycle would be emitted as a witness and stop generation nonzero.
**No cycle was found**, including the scratch traversal through existing WRF
prerequisites and the proposed rules.

[module_dependency_order.tsv](module_dependency_order.tsv) contains every ordered
object, source SHA-256, defined module name, internal prerequisite and external
use. [module_use_edges.tsv](module_use_edges.tsv) retains every individual `use`
with its source line and provider. [external_modules.tsv](external_modules.tsv)
resolves host providers to disk (`frame`, `phys`, `share`), and labels the
compiler/library modules `iso_fortran_env`, `mpi` and `netcdf` explicitly.
All 159 installed GPU source paths are named explicitly in the proposed list,
including the compatibility wrapper; no wildcard compilation selects a flavor.
One canonical `Machine`, `ConstantDefineMod` and `NoahmpIOVarType` is retained.

The first 15 entries are:

```text
 1. noahmp/utility/Machine.o
 2. noahmp/src/GpuStatusMod.o
 3. noahmp/drivers/wrf/GpuC4ParameterTypeMod.o
 4. noahmp/src/GpuBiochemSoaVarType.o
 5. noahmp/src/GpuConfigSoaVarType.o
 6. noahmp/src/GpuEnergySoaVarType.o
 7. noahmp/src/GpuForcingSoaVarType.o
 8. noahmp/src/GpuWaterSoaVarType.o
 9. noahmp/src/GpuWaterSoaAllocMod.o
10. noahmp/src/GpuSoaAllocMod.o
11. noahmp/drivers/wrf/NoahmpIOVarType.o
12. noahmp/drivers/wrf/GpuIOVarInitMod.o
13. noahmp/drivers/wrf/GpuReadTableMod.o
14. noahmp/drivers/wrf/GpuSnowInitMod.o
15. noahmp/drivers/wrf/GpuInitMainMod.o
```

`NoahmpGpuStatusMod` is entry 2. All five SoA types precede the water allocator
(entry 9) and aggregate allocator (entry 10), which precede the SoA consumers.
The declared module names differ from their object basenames; for example,
`GpuSoaAllocMod.o` defines `NoahmpGpuSoaAllocMod`.

A reordered variable alone is insufficient: `phys/Makefile` places `$(MODULES)`
before `$(NOAHMP_MODULES)` in `non_nmm`, and `main/depend.common:1187` reaches
`NoahmpDriverMainMod.o` through `NoahmpWRFmainMod.o`. The latter's old prerequisites
at line 1221 do not include the newly introduced GPU driver. Therefore the
proposal also appends [noahmp_dependencies.make](noahmp_dependencies.make),
containing the actual new/replaced sources' prerequisite rules, **after** the
existing include at EOF. This preserves `physics` as make's default target.
The supplemental rules include canonical host-service prerequisites as needed.
The human must apply the whole diff; pasting only the reordered variable is not
sufficient. No edit to `main/depend.common` is proposed.

The complete replacement block is [noahmp_modules.make](noahmp_modules.make):

```make
NOAHMP_MODULES = \
        noahmp/utility/Machine.o \
        noahmp/src/GpuStatusMod.o \
        noahmp/drivers/wrf/GpuC4ParameterTypeMod.o \
        noahmp/src/GpuBiochemSoaVarType.o \
        noahmp/src/GpuConfigSoaVarType.o \
        noahmp/src/GpuEnergySoaVarType.o \
        noahmp/src/GpuForcingSoaVarType.o \
        noahmp/src/GpuWaterSoaVarType.o \
        noahmp/src/GpuWaterSoaAllocMod.o \
        noahmp/src/GpuSoaAllocMod.o \
        noahmp/drivers/wrf/NoahmpIOVarType.o \
        noahmp/drivers/wrf/GpuIOVarInitMod.o \
        noahmp/drivers/wrf/GpuReadTableMod.o \
        noahmp/drivers/wrf/GpuSnowInitMod.o \
        noahmp/drivers/wrf/GpuInitMainMod.o \
        noahmp/drivers/wrf/GroundWaterMmfMod.o \
        noahmp/drivers/wrf/NoahmpGroundwaterInitMod.o \
        noahmp/drivers/wrf/NoahmpIOVarInitMod.o \
        noahmp/drivers/wrf/NoahmpReadTableMod.o \
        noahmp/drivers/wrf/NoahmpSnowInitMod.o \
        noahmp/drivers/wrf/NoahmpInitMainMod.o \
        noahmp/drivers/wrf/NoahmpUrbanDriverMainMod.o \
        noahmp/src/BiochemVarType.o \
        noahmp/src/ConfigVarType.o \
        noahmp/src/ConstantDefineMod.o \
        noahmp/src/EnergyVarType.o \
        noahmp/src/ForcingVarType.o \
        noahmp/src/GpuBiochemVarType.o \
        noahmp/src/GpuConfigVarType.o \
        noahmp/src/GpuEnergyVarType.o \
        noahmp/src/GpuForcingVarType.o \
        noahmp/src/GpuSnowLayerWaterComboMod.o \
        noahmp/src/GpuWaterVarType.o \
        noahmp/src/GpuVarType.o \
        noahmp/drivers/wrf/GpuBiochemVarInTransferMod.o \
        noahmp/drivers/wrf/GpuBiochemVarOutTransferMod.o \
        noahmp/drivers/wrf/GpuConfigVarInTransferMod.o \
        noahmp/drivers/wrf/GpuConfigVarOutTransferMod.o \
        noahmp/drivers/wrf/GpuEnergyVarInTransferMod.o \
        noahmp/drivers/wrf/GpuEnergyVarOutTransferMod.o \
        noahmp/drivers/wrf/GpuForcingVarInTransferMod.o \
        noahmp/drivers/wrf/GpuForcingVarOutTransferMod.o \
        noahmp/drivers/wrf/GpuPedoTransferSR2006Mod.o \
        noahmp/drivers/wrf/GpuWaterVarInTransferMod.o \
        noahmp/drivers/wrf/GpuWaterVarOutTransferMod.o \
        noahmp/src/GpuAtmosForcingMod.o \
        noahmp/src/GpuBalanceErrorCheckGlacierMod.o \
        noahmp/src/GpuBalanceErrorCheckMod.o \
        noahmp/src/GpuBiochemVarInitMod.o \
        noahmp/src/GpuCanopyHydrologyMod.o \
        noahmp/src/GpuCanopyRadiationTwoStreamMod.o \
        noahmp/src/GpuCanopyWaterInterceptMod.o \
        noahmp/src/GpuCarbonFluxCropMod.o \
        noahmp/src/GpuCarbonFluxNatureVegMod.o \
        noahmp/src/GpuBiochemNatureVegMainMod.o \
        noahmp/src/GpuConfigVarInitMod.o \
        noahmp/src/GpuCropGrowDegreeDayMod.o \
        noahmp/src/GpuCropPhotosynthesisMod.o \
        noahmp/src/GpuBiochemCropMainMod.o \
        noahmp/src/GpuEnergyVarInitMod.o \
        noahmp/src/GpuForcingVarInitMod.o \
        noahmp/src/GpuGeneralInitGlacierMod.o \
        noahmp/src/GpuGeneralInitMod.o \
        noahmp/src/GpuGlacierIceThermalPropertyMod.o \
        noahmp/src/GpuGlacierPhaseChangeMod.o \
        noahmp/src/GpuGlacierThermalDiffusionMod.o \
        noahmp/src/GpuGroundAlbedoGlacierMod.o \
        noahmp/src/GpuGroundAlbedoMod.o \
        noahmp/src/GpuGroundRoughnessPropertyGlacierMod.o \
        noahmp/src/GpuGroundRoughnessPropertyMod.o \
        noahmp/src/GpuGroundWaterTopModelMod.o \
        noahmp/src/GpuHumiditySaturationMod.o \
        noahmp/src/GpuIrrigationTriggerMod.o \
        noahmp/src/GpuIrrigationPrepareMod.o \
        noahmp/src/GpuMatrixSolverTriDiagonalMod.o \
        noahmp/src/GpuGlacierTemperatureSolverMod.o \
        noahmp/src/GpuGlacierTemperatureMainMod.o \
        noahmp/src/GpuPhenologyMainMod.o \
        noahmp/src/GpuPrecipitationHeatAdvectGlacierMod.o \
        noahmp/src/GpuPrecipitationHeatAdvectMod.o \
        noahmp/src/GpuPsychrometricVariableGlacierMod.o \
        noahmp/src/GpuPsychrometricVariableMod.o \
        noahmp/src/GpuResistanceAboveCanopyChen97Mod.o \
        noahmp/src/GpuResistanceAboveCanopyMostMod.o \
        noahmp/src/GpuResistanceBareGroundChen97Mod.o \
        noahmp/src/GpuResistanceBareGroundMostMod.o \
        noahmp/src/GpuResistanceCanopyStomataBallBerryMod.o \
        noahmp/src/GpuResistanceCanopyStomataJarvisMod.o \
        noahmp/src/GpuResistanceGroundEvaporationGlacierMod.o \
        noahmp/src/GpuResistanceGroundEvaporationMod.o \
        noahmp/src/GpuResistanceLeafToGroundMod.o \
        noahmp/src/GpuRunoffSubSurfaceDrainageMod.o \
        noahmp/src/GpuRunoffSubSurfaceGroundWaterMod.o \
        noahmp/src/GpuRunoffSurfaceBatsMod.o \
        noahmp/src/GpuRunoffSurfaceExcessDynamicVicMod.o \
        noahmp/src/GpuRunoffSurfaceTopModelEquiMod.o \
        noahmp/src/GpuRunoffSurfaceTopModelGrdMod.o \
        noahmp/src/GpuRunoffSurfaceTopModelMmfMod.o \
        noahmp/src/GpuRunoffSurfaceVicMod.o \
        noahmp/src/GpuRunoffSurfaceWetlandMod.o \
        noahmp/src/GpuRunoffSurfaceXinAnJiangMod.o \
        noahmp/src/GpuShallowWaterTableMmfMod.o \
        noahmp/src/GpuRunoffSubSurfaceShallowMmfMod.o \
        noahmp/src/GpuSnowAerosolSnicarMod.o \
        noahmp/src/GpuSnowAgingBatsMod.o \
        noahmp/src/GpuSnowAgingSnicarMod.o \
        noahmp/src/GpuSnowAlbedoBatsMod.o \
        noahmp/src/GpuSnowAlbedoClassMod.o \
        noahmp/src/GpuSnowCoverGlacierMod.o \
        noahmp/src/GpuSnowCoverGroundAR25Mod.o \
        noahmp/src/GpuSnowCoverGroundNiu07Mod.o \
        noahmp/src/GpuSnowFreshRadiusMod.o \
        noahmp/src/GpuSnowLayerCombineMod.o \
        noahmp/src/GpuSnowLayerDivideMod.o \
        noahmp/src/GpuSnowThermalPropertyMod.o \
        noahmp/src/GpuGroundThermalPropertyGlacierMod.o \
        noahmp/src/GpuSnowfallBelowCanopyMod.o \
        noahmp/src/GpuSnowpackCompactionAR24Mod.o \
        noahmp/src/GpuSnowpackCompactionMod.o \
        noahmp/src/GpuSnowpackHydrologyGlacierMod.o \
        noahmp/src/GpuSnowWaterMainGlacierMod.o \
        noahmp/src/GpuSnowpackHydrologyMod.o \
        noahmp/src/GpuSnowWaterMainMod.o \
        noahmp/src/GpuSoilHydraulicPropertyMod.o \
        noahmp/src/GpuIrrigationInfilPhilipMod.o \
        noahmp/src/GpuIrrigationFloodMod.o \
        noahmp/src/GpuIrrigationMicroMod.o \
        noahmp/src/GpuRunoffSurfaceFreeDrainMod.o \
        noahmp/src/GpuSoilMoistureSolverMod.o \
        noahmp/src/GpuSoilSnowTemperatureSolverMod.o \
        noahmp/src/GpuSoilSnowThermalDiffusionMod.o \
        noahmp/src/GpuSoilSnowTemperatureMainMod.o \
        noahmp/src/GpuSoilThermalPropertyMod.o \
        noahmp/src/GpuGroundThermalPropertyMod.o \
        noahmp/src/GpuSoilWaterDiffusionRichardsMod.o \
        noahmp/src/GpuSoilWaterInfilGreenAmptMod.o \
        noahmp/src/GpuSoilWaterInfilPhilipMod.o \
        noahmp/src/GpuSoilWaterInfilSmithParlangeMod.o \
        noahmp/src/GpuRunoffSurfaceDynamicVicMod.o \
        noahmp/src/GpuSoilWaterMainMod.o \
        noahmp/src/GpuSoilWaterSupercoolKoren99Mod.o \
        noahmp/src/GpuSoilWaterSupercoolNiu06Mod.o \
        noahmp/src/GpuSoilSnowWaterPhaseChangeMod.o \
        noahmp/src/GpuSoilWaterTranspirationMod.o \
        noahmp/src/GpuSurfaceAlbedoMod.o \
        noahmp/src/GpuSurfaceEmissivityGlacierMod.o \
        noahmp/src/GpuSurfaceEmissivityMod.o \
        noahmp/src/GpuSurfaceRadiationGlacierMod.o \
        noahmp/src/GpuSurfaceRadiationMod.o \
        noahmp/src/GpuTileDrainageEquiDepthMod.o \
        noahmp/src/GpuTileDrainageSimpleMod.o \
        noahmp/src/GpuVaporPressureSaturationMod.o \
        noahmp/src/GpuSurfaceEnergyFluxBareGroundMod.o \
        noahmp/src/GpuSurfaceEnergyFluxGlacierMod.o \
        noahmp/src/GpuSurfaceEnergyFluxVegetatedMod.o \
        noahmp/src/GpuEnergyMainMod.o \
        noahmp/src/GpuWaterMainGlacierMod.o \
        noahmp/src/GpuWaterMainMod.o \
        noahmp/src/GpuMainMod.o \
        noahmp/src/GpuWaterTableDepthSearchMod.o \
        noahmp/src/GpuWaterTableEquilibriumMod.o \
        noahmp/src/GpuRunoffSubSurfaceEquiWaterTableMod.o \
        noahmp/src/GpuTileDrainageHooghoudtMod.o \
        noahmp/src/GpuWaterVarInitMod.o \
        noahmp/drivers/wrf/NoahmpGpuDriverMod.o \
        noahmp/drivers/wrf/GpuDriverMainMod.o \
        noahmp/src/GpuWetlandWaterZhang22Mod.o \
        noahmp/src/SnowInputSnicarMod.o \
        noahmp/drivers/wrf/NoahmpWRFinitMod.o \
        noahmp/src/SnowLayerWaterComboMod.o \
        noahmp/src/WaterVarType.o \
        noahmp/src/NoahmpVarType.o \
        noahmp/drivers/wrf/BiochemVarInTransferMod.o \
        noahmp/drivers/wrf/BiochemVarOutTransferMod.o \
        noahmp/drivers/wrf/ConfigVarInTransferMod.o \
        noahmp/drivers/wrf/ConfigVarOutTransferMod.o \
        noahmp/drivers/wrf/EnergyVarInTransferMod.o \
        noahmp/drivers/wrf/EnergyVarOutTransferMod.o \
        noahmp/drivers/wrf/ForcingVarInTransferMod.o \
        noahmp/drivers/wrf/ForcingVarOutTransferMod.o \
        noahmp/drivers/wrf/PedoTransferSR2006Mod.o \
        noahmp/drivers/wrf/WaterVarInTransferMod.o \
        noahmp/drivers/wrf/WaterVarOutTransferMod.o \
        noahmp/src/AtmosForcingMod.o \
        noahmp/src/BalanceErrorCheckGlacierMod.o \
        noahmp/src/BalanceErrorCheckMod.o \
        noahmp/src/BiochemVarInitMod.o \
        noahmp/src/CanopyHydrologyMod.o \
        noahmp/src/CanopyRadiationTwoStreamMod.o \
        noahmp/src/CanopyWaterInterceptMod.o \
        noahmp/src/CarbonFluxCropMod.o \
        noahmp/src/CarbonFluxNatureVegMod.o \
        noahmp/src/BiochemNatureVegMainMod.o \
        noahmp/src/ConfigVarInitMod.o \
        noahmp/src/CropGrowDegreeDayMod.o \
        noahmp/src/CropPhotosynthesisMod.o \
        noahmp/src/BiochemCropMainMod.o \
        noahmp/src/EnergyVarInitMod.o \
        noahmp/src/ForcingVarInitMod.o \
        noahmp/src/GeneralInitGlacierMod.o \
        noahmp/src/GeneralInitMod.o \
        noahmp/src/GlacierIceThermalPropertyMod.o \
        noahmp/src/GlacierPhaseChangeMod.o \
        noahmp/src/GlacierThermalDiffusionMod.o \
        noahmp/src/GroundAlbedoGlacierMod.o \
        noahmp/src/GroundAlbedoMod.o \
        noahmp/src/GroundRoughnessPropertyGlacierMod.o \
        noahmp/src/GroundRoughnessPropertyMod.o \
        noahmp/src/GroundWaterTopModelMod.o \
        noahmp/src/HumiditySaturationMod.o \
        noahmp/src/IrrigationTriggerMod.o \
        noahmp/src/IrrigationPrepareMod.o \
        noahmp/src/MatrixSolverTriDiagonalMod.o \
        noahmp/src/GlacierTemperatureSolverMod.o \
        noahmp/src/GlacierTemperatureMainMod.o \
        noahmp/src/PhenologyMainMod.o \
        noahmp/src/PrecipitationHeatAdvectGlacierMod.o \
        noahmp/src/PrecipitationHeatAdvectMod.o \
        noahmp/src/PsychrometricVariableGlacierMod.o \
        noahmp/src/PsychrometricVariableMod.o \
        noahmp/src/ResistanceAboveCanopyChen97Mod.o \
        noahmp/src/ResistanceAboveCanopyMostMod.o \
        noahmp/src/ResistanceBareGroundChen97Mod.o \
        noahmp/src/ResistanceBareGroundMostMod.o \
        noahmp/src/ResistanceCanopyStomataBallBerryMod.o \
        noahmp/src/ResistanceCanopyStomataJarvisMod.o \
        noahmp/src/ResistanceGroundEvaporationGlacierMod.o \
        noahmp/src/ResistanceGroundEvaporationMod.o \
        noahmp/src/ResistanceLeafToGroundMod.o \
        noahmp/src/RunoffSubSurfaceDrainageMod.o \
        noahmp/src/RunoffSubSurfaceGroundWaterMod.o \
        noahmp/src/RunoffSurfaceBatsMod.o \
        noahmp/src/RunoffSurfaceExcessDynamicVicMod.o \
        noahmp/src/RunoffSurfaceTopModelEquiMod.o \
        noahmp/src/RunoffSurfaceTopModelGrdMod.o \
        noahmp/src/RunoffSurfaceTopModelMmfMod.o \
        noahmp/src/RunoffSurfaceVicMod.o \
        noahmp/src/RunoffSurfaceWetlandMod.o \
        noahmp/src/RunoffSurfaceXinAnJiangMod.o \
        noahmp/src/ShallowWaterTableMmfMod.o \
        noahmp/src/RunoffSubSurfaceShallowMmfMod.o \
        noahmp/src/SnowAerosolSnicarMod.o \
        noahmp/src/SnowAgingBatsMod.o \
        noahmp/src/SnowAgingSnicarMod.o \
        noahmp/src/SnowAlbedoBatsMod.o \
        noahmp/src/SnowAlbedoClassMod.o \
        noahmp/src/SnowCoverGlacierMod.o \
        noahmp/src/SnowCoverGroundAR25Mod.o \
        noahmp/src/SnowCoverGroundNiu07Mod.o \
        noahmp/src/SnowFreshRadiusMod.o \
        noahmp/src/SnowLayerCombineMod.o \
        noahmp/src/SnowLayerDivideMod.o \
        noahmp/src/SnowThermalPropertyMod.o \
        noahmp/src/GroundThermalPropertyGlacierMod.o \
        noahmp/src/SnowfallBelowCanopyMod.o \
        noahmp/src/SnowpackCompactionAR24Mod.o \
        noahmp/src/SnowpackCompactionMod.o \
        noahmp/src/SnowpackHydrologyGlacierMod.o \
        noahmp/src/SnowWaterMainGlacierMod.o \
        noahmp/src/SnowpackHydrologyMod.o \
        noahmp/src/SnowWaterMainMod.o \
        noahmp/src/SoilHydraulicPropertyMod.o \
        noahmp/src/IrrigationInfilPhilipMod.o \
        noahmp/src/IrrigationFloodMod.o \
        noahmp/src/IrrigationMicroMod.o \
        noahmp/src/RunoffSurfaceFreeDrainMod.o \
        noahmp/src/SoilMoistureSolverMod.o \
        noahmp/src/SoilSnowTemperatureSolverMod.o \
        noahmp/src/SoilSnowThermalDiffusionMod.o \
        noahmp/src/SoilSnowTemperatureMainMod.o \
        noahmp/src/SoilThermalPropertyMod.o \
        noahmp/src/GroundThermalPropertyMod.o \
        noahmp/src/SoilWaterDiffusionRichardsMod.o \
        noahmp/src/SoilWaterInfilGreenAmptMod.o \
        noahmp/src/SoilWaterInfilPhilipMod.o \
        noahmp/src/SoilWaterInfilSmithParlangeMod.o \
        noahmp/src/RunoffSurfaceDynamicVicMod.o \
        noahmp/src/SoilWaterSupercoolKoren99Mod.o \
        noahmp/src/SoilWaterSupercoolNiu06Mod.o \
        noahmp/src/SoilSnowWaterPhaseChangeMod.o \
        noahmp/src/SoilWaterTranspirationMod.o \
        noahmp/src/SurfaceEmissivityGlacierMod.o \
        noahmp/src/SurfaceEmissivityMod.o \
        noahmp/src/SurfaceRadiationGlacierMod.o \
        noahmp/src/SurfaceRadiationMod.o \
        noahmp/src/TileDrainageEquiDepthMod.o \
        noahmp/src/TileDrainageSimpleMod.o \
        noahmp/src/VaporPressureSaturationMod.o \
        noahmp/src/SurfaceEnergyFluxBareGroundMod.o \
        noahmp/src/SurfaceEnergyFluxGlacierMod.o \
        noahmp/src/SurfaceEnergyFluxVegetatedMod.o \
        noahmp/src/WaterMainGlacierMod.o \
        noahmp/src/WaterTableDepthSearchMod.o \
        noahmp/src/WaterTableEquilibriumMod.o \
        noahmp/src/RunoffSubSurfaceEquiWaterTableMod.o \
        noahmp/src/TileDrainageHooghoudtMod.o \
        noahmp/src/SoilWaterMainMod.o \
        noahmp/src/WaterVarInitMod.o \
        noahmp/src/WetlandWaterZhang22Mod.o \
        noahmp/src/WaterMainMod.o \
        noahmp/utility/CheckNanMod.o \
        noahmp/src/IrrigationSprinklerMod.o \
        noahmp/utility/GpuCheckNanMod.o \
        noahmp/src/GpuIrrigationSprinklerMod.o \
        noahmp/utility/GpuPiecewiseLinearInterp1dMod.o \
        noahmp/src/GpuSnowRadiationSnicarMod.o \
        noahmp/src/GpuSnowAlbedoSnicarMod.o \
        noahmp/src/GpuSurfaceAlbedoGlacierMod.o \
        noahmp/src/GpuEnergyMainGlacierMod.o \
        noahmp/src/GpuMainGlacierMod.o \
        noahmp/utility/PiecewiseLinearInterp1dMod.o \
        noahmp/src/SnowRadiationSnicarMod.o \
        noahmp/src/SnowAlbedoSnicarMod.o \
        noahmp/src/SurfaceAlbedoGlacierMod.o \
        noahmp/src/EnergyMainGlacierMod.o \
        noahmp/src/NoahmpMainGlacierMod.o \
        noahmp/src/SurfaceAlbedoMod.o \
        noahmp/src/EnergyMainMod.o \
        noahmp/src/NoahmpMainMod.o \
        noahmp/drivers/wrf/NoahmpDriverMainMod.o \
        noahmp/drivers/wrf/NoahmpWRFmainMod.o
```

**Live `phys/Makefile` unified diff**

[phys.Makefile.diff](phys.Makefile.diff) is the complete unified diff, with
[phys.Makefile.proposed](phys.Makefile.proposed) as its reviewable result.
The original SHA-256 is `461d4bfabf27084d2e0c7d600ba13b609c8770adebbe186662adc2ccce0e40bc`;
the proposed SHA-256 is `54fe8a2e896d57692b1f8e75326c43f47c8631b7f703764d4eef979aaca072f0`.
The original was left unchanged. `patch --dry-run --fuzz=0` against a scratch
copy passed. The complete literal diff follows:

```diff
--- a/phys/Makefile
+++ b/phys/Makefile
@@ -260,166 +260,327 @@
     physics_mmm/bl_ysu.o
 
 NOAHMP_MODULES = \
-	noahmp/drivers/wrf/NoahmpWRFinitMod.o \
-        noahmp/drivers/wrf/NoahmpWRFmainMod.o \
-	noahmp/drivers/wrf/NoahmpUrbanDriverMainMod.o \
+        noahmp/utility/Machine.o \
+        noahmp/src/GpuStatusMod.o \
+        noahmp/drivers/wrf/GpuC4ParameterTypeMod.o \
+        noahmp/src/GpuBiochemSoaVarType.o \
+        noahmp/src/GpuConfigSoaVarType.o \
+        noahmp/src/GpuEnergySoaVarType.o \
+        noahmp/src/GpuForcingSoaVarType.o \
+        noahmp/src/GpuWaterSoaVarType.o \
+        noahmp/src/GpuWaterSoaAllocMod.o \
+        noahmp/src/GpuSoaAllocMod.o \
+        noahmp/drivers/wrf/NoahmpIOVarType.o \
+        noahmp/drivers/wrf/GpuIOVarInitMod.o \
+        noahmp/drivers/wrf/GpuReadTableMod.o \
+        noahmp/drivers/wrf/GpuSnowInitMod.o \
+        noahmp/drivers/wrf/GpuInitMainMod.o \
+        noahmp/drivers/wrf/GroundWaterMmfMod.o \
         noahmp/drivers/wrf/NoahmpGroundwaterInitMod.o \
+        noahmp/drivers/wrf/NoahmpIOVarInitMod.o \
+        noahmp/drivers/wrf/NoahmpReadTableMod.o \
         noahmp/drivers/wrf/NoahmpSnowInitMod.o \
         noahmp/drivers/wrf/NoahmpInitMainMod.o \
-        noahmp/drivers/wrf/NoahmpDriverMainMod.o \
-        noahmp/drivers/wrf/NoahmpIOVarType.o \
-        noahmp/drivers/wrf/NoahmpIOVarInitMod.o \
-        noahmp/drivers/wrf/NoahmpReadTableMod.o \
-        noahmp/drivers/wrf/ConfigVarOutTransferMod.o \
-        noahmp/drivers/wrf/ForcingVarOutTransferMod.o \
-        noahmp/drivers/wrf/EnergyVarOutTransferMod.o \
-        noahmp/drivers/wrf/WaterVarOutTransferMod.o \
+        noahmp/drivers/wrf/NoahmpUrbanDriverMainMod.o \
+        noahmp/src/BiochemVarType.o \
+        noahmp/src/ConfigVarType.o \
+        noahmp/src/ConstantDefineMod.o \
+        noahmp/src/EnergyVarType.o \
+        noahmp/src/ForcingVarType.o \
+        noahmp/src/GpuBiochemVarType.o \
+        noahmp/src/GpuConfigVarType.o \
+        noahmp/src/GpuEnergyVarType.o \
+        noahmp/src/GpuForcingVarType.o \
+        noahmp/src/GpuSnowLayerWaterComboMod.o \
+        noahmp/src/GpuWaterVarType.o \
+        noahmp/src/GpuVarType.o \
+        noahmp/drivers/wrf/GpuBiochemVarInTransferMod.o \
+        noahmp/drivers/wrf/GpuBiochemVarOutTransferMod.o \
+        noahmp/drivers/wrf/GpuConfigVarInTransferMod.o \
+        noahmp/drivers/wrf/GpuConfigVarOutTransferMod.o \
+        noahmp/drivers/wrf/GpuEnergyVarInTransferMod.o \
+        noahmp/drivers/wrf/GpuEnergyVarOutTransferMod.o \
+        noahmp/drivers/wrf/GpuForcingVarInTransferMod.o \
+        noahmp/drivers/wrf/GpuForcingVarOutTransferMod.o \
+        noahmp/drivers/wrf/GpuPedoTransferSR2006Mod.o \
+        noahmp/drivers/wrf/GpuWaterVarInTransferMod.o \
+        noahmp/drivers/wrf/GpuWaterVarOutTransferMod.o \
+        noahmp/src/GpuAtmosForcingMod.o \
+        noahmp/src/GpuBalanceErrorCheckGlacierMod.o \
+        noahmp/src/GpuBalanceErrorCheckMod.o \
+        noahmp/src/GpuBiochemVarInitMod.o \
+        noahmp/src/GpuCanopyHydrologyMod.o \
+        noahmp/src/GpuCanopyRadiationTwoStreamMod.o \
+        noahmp/src/GpuCanopyWaterInterceptMod.o \
+        noahmp/src/GpuCarbonFluxCropMod.o \
+        noahmp/src/GpuCarbonFluxNatureVegMod.o \
+        noahmp/src/GpuBiochemNatureVegMainMod.o \
+        noahmp/src/GpuConfigVarInitMod.o \
+        noahmp/src/GpuCropGrowDegreeDayMod.o \
+        noahmp/src/GpuCropPhotosynthesisMod.o \
+        noahmp/src/GpuBiochemCropMainMod.o \
+        noahmp/src/GpuEnergyVarInitMod.o \
+        noahmp/src/GpuForcingVarInitMod.o \
+        noahmp/src/GpuGeneralInitGlacierMod.o \
+        noahmp/src/GpuGeneralInitMod.o \
+        noahmp/src/GpuGlacierIceThermalPropertyMod.o \
+        noahmp/src/GpuGlacierPhaseChangeMod.o \
+        noahmp/src/GpuGlacierThermalDiffusionMod.o \
+        noahmp/src/GpuGroundAlbedoGlacierMod.o \
+        noahmp/src/GpuGroundAlbedoMod.o \
+        noahmp/src/GpuGroundRoughnessPropertyGlacierMod.o \
+        noahmp/src/GpuGroundRoughnessPropertyMod.o \
+        noahmp/src/GpuGroundWaterTopModelMod.o \
+        noahmp/src/GpuHumiditySaturationMod.o \
+        noahmp/src/GpuIrrigationTriggerMod.o \
+        noahmp/src/GpuIrrigationPrepareMod.o \
+        noahmp/src/GpuMatrixSolverTriDiagonalMod.o \
+        noahmp/src/GpuGlacierTemperatureSolverMod.o \
+        noahmp/src/GpuGlacierTemperatureMainMod.o \
+        noahmp/src/GpuPhenologyMainMod.o \
+        noahmp/src/GpuPrecipitationHeatAdvectGlacierMod.o \
+        noahmp/src/GpuPrecipitationHeatAdvectMod.o \
+        noahmp/src/GpuPsychrometricVariableGlacierMod.o \
+        noahmp/src/GpuPsychrometricVariableMod.o \
+        noahmp/src/GpuResistanceAboveCanopyChen97Mod.o \
+        noahmp/src/GpuResistanceAboveCanopyMostMod.o \
+        noahmp/src/GpuResistanceBareGroundChen97Mod.o \
+        noahmp/src/GpuResistanceBareGroundMostMod.o \
+        noahmp/src/GpuResistanceCanopyStomataBallBerryMod.o \
+        noahmp/src/GpuResistanceCanopyStomataJarvisMod.o \
+        noahmp/src/GpuResistanceGroundEvaporationGlacierMod.o \
+        noahmp/src/GpuResistanceGroundEvaporationMod.o \
+        noahmp/src/GpuResistanceLeafToGroundMod.o \
+        noahmp/src/GpuRunoffSubSurfaceDrainageMod.o \
+        noahmp/src/GpuRunoffSubSurfaceGroundWaterMod.o \
+        noahmp/src/GpuRunoffSurfaceBatsMod.o \
+        noahmp/src/GpuRunoffSurfaceExcessDynamicVicMod.o \
+        noahmp/src/GpuRunoffSurfaceTopModelEquiMod.o \
+        noahmp/src/GpuRunoffSurfaceTopModelGrdMod.o \
+        noahmp/src/GpuRunoffSurfaceTopModelMmfMod.o \
+        noahmp/src/GpuRunoffSurfaceVicMod.o \
+        noahmp/src/GpuRunoffSurfaceWetlandMod.o \
+        noahmp/src/GpuRunoffSurfaceXinAnJiangMod.o \
+        noahmp/src/GpuShallowWaterTableMmfMod.o \
+        noahmp/src/GpuRunoffSubSurfaceShallowMmfMod.o \
+        noahmp/src/GpuSnowAerosolSnicarMod.o \
+        noahmp/src/GpuSnowAgingBatsMod.o \
+        noahmp/src/GpuSnowAgingSnicarMod.o \
+        noahmp/src/GpuSnowAlbedoBatsMod.o \
+        noahmp/src/GpuSnowAlbedoClassMod.o \
+        noahmp/src/GpuSnowCoverGlacierMod.o \
+        noahmp/src/GpuSnowCoverGroundAR25Mod.o \
+        noahmp/src/GpuSnowCoverGroundNiu07Mod.o \
+        noahmp/src/GpuSnowFreshRadiusMod.o \
+        noahmp/src/GpuSnowLayerCombineMod.o \
+        noahmp/src/GpuSnowLayerDivideMod.o \
+        noahmp/src/GpuSnowThermalPropertyMod.o \
+        noahmp/src/GpuGroundThermalPropertyGlacierMod.o \
+        noahmp/src/GpuSnowfallBelowCanopyMod.o \
+        noahmp/src/GpuSnowpackCompactionAR24Mod.o \
+        noahmp/src/GpuSnowpackCompactionMod.o \
+        noahmp/src/GpuSnowpackHydrologyGlacierMod.o \
+        noahmp/src/GpuSnowWaterMainGlacierMod.o \
+        noahmp/src/GpuSnowpackHydrologyMod.o \
+        noahmp/src/GpuSnowWaterMainMod.o \
+        noahmp/src/GpuSoilHydraulicPropertyMod.o \
+        noahmp/src/GpuIrrigationInfilPhilipMod.o \
+        noahmp/src/GpuIrrigationFloodMod.o \
+        noahmp/src/GpuIrrigationMicroMod.o \
+        noahmp/src/GpuRunoffSurfaceFreeDrainMod.o \
+        noahmp/src/GpuSoilMoistureSolverMod.o \
+        noahmp/src/GpuSoilSnowTemperatureSolverMod.o \
+        noahmp/src/GpuSoilSnowThermalDiffusionMod.o \
+        noahmp/src/GpuSoilSnowTemperatureMainMod.o \
+        noahmp/src/GpuSoilThermalPropertyMod.o \
+        noahmp/src/GpuGroundThermalPropertyMod.o \
+        noahmp/src/GpuSoilWaterDiffusionRichardsMod.o \
+        noahmp/src/GpuSoilWaterInfilGreenAmptMod.o \
+        noahmp/src/GpuSoilWaterInfilPhilipMod.o \
+        noahmp/src/GpuSoilWaterInfilSmithParlangeMod.o \
+        noahmp/src/GpuRunoffSurfaceDynamicVicMod.o \
+        noahmp/src/GpuSoilWaterMainMod.o \
+        noahmp/src/GpuSoilWaterSupercoolKoren99Mod.o \
+        noahmp/src/GpuSoilWaterSupercoolNiu06Mod.o \
+        noahmp/src/GpuSoilSnowWaterPhaseChangeMod.o \
+        noahmp/src/GpuSoilWaterTranspirationMod.o \
+        noahmp/src/GpuSurfaceAlbedoMod.o \
+        noahmp/src/GpuSurfaceEmissivityGlacierMod.o \
+        noahmp/src/GpuSurfaceEmissivityMod.o \
+        noahmp/src/GpuSurfaceRadiationGlacierMod.o \
+        noahmp/src/GpuSurfaceRadiationMod.o \
+        noahmp/src/GpuTileDrainageEquiDepthMod.o \
+        noahmp/src/GpuTileDrainageSimpleMod.o \
+        noahmp/src/GpuVaporPressureSaturationMod.o \
+        noahmp/src/GpuSurfaceEnergyFluxBareGroundMod.o \
+        noahmp/src/GpuSurfaceEnergyFluxGlacierMod.o \
+        noahmp/src/GpuSurfaceEnergyFluxVegetatedMod.o \
+        noahmp/src/GpuEnergyMainMod.o \
+        noahmp/src/GpuWaterMainGlacierMod.o \
+        noahmp/src/GpuWaterMainMod.o \
+        noahmp/src/GpuMainMod.o \
+        noahmp/src/GpuWaterTableDepthSearchMod.o \
+        noahmp/src/GpuWaterTableEquilibriumMod.o \
+        noahmp/src/GpuRunoffSubSurfaceEquiWaterTableMod.o \
+        noahmp/src/GpuTileDrainageHooghoudtMod.o \
+        noahmp/src/GpuWaterVarInitMod.o \
+        noahmp/drivers/wrf/NoahmpGpuDriverMod.o \
+        noahmp/drivers/wrf/GpuDriverMainMod.o \
+        noahmp/src/GpuWetlandWaterZhang22Mod.o \
+        noahmp/src/SnowInputSnicarMod.o \
+        noahmp/drivers/wrf/NoahmpWRFinitMod.o \
+        noahmp/src/SnowLayerWaterComboMod.o \
+        noahmp/src/WaterVarType.o \
+        noahmp/src/NoahmpVarType.o \
+        noahmp/drivers/wrf/BiochemVarInTransferMod.o \
         noahmp/drivers/wrf/BiochemVarOutTransferMod.o \
         noahmp/drivers/wrf/ConfigVarInTransferMod.o \
+        noahmp/drivers/wrf/ConfigVarOutTransferMod.o \
+        noahmp/drivers/wrf/EnergyVarInTransferMod.o \
+        noahmp/drivers/wrf/EnergyVarOutTransferMod.o \
         noahmp/drivers/wrf/ForcingVarInTransferMod.o \
-        noahmp/drivers/wrf/EnergyVarInTransferMod.o \
+        noahmp/drivers/wrf/ForcingVarOutTransferMod.o \
+        noahmp/drivers/wrf/PedoTransferSR2006Mod.o \
         noahmp/drivers/wrf/WaterVarInTransferMod.o \
-        noahmp/drivers/wrf/BiochemVarInTransferMod.o \
-        noahmp/drivers/wrf/GroundWaterMmfMod.o \
-        noahmp/drivers/wrf/PedoTransferSR2006Mod.o \
-        noahmp/utility/Machine.o \
-        noahmp/utility/CheckNanMod.o \
-        noahmp/utility/PiecewiseLinearInterp1dMod.o \
-        noahmp/src/ConstantDefineMod.o \
-        noahmp/src/ConfigVarType.o \
-        noahmp/src/ForcingVarType.o \
-        noahmp/src/EnergyVarType.o \
-        noahmp/src/WaterVarType.o \
-        noahmp/src/BiochemVarType.o \
-        noahmp/src/NoahmpVarType.o \
-        noahmp/src/ConfigVarInitMod.o \
-        noahmp/src/ForcingVarInitMod.o \
-        noahmp/src/EnergyVarInitMod.o \
-        noahmp/src/WaterVarInitMod.o \
+        noahmp/drivers/wrf/WaterVarOutTransferMod.o \
+        noahmp/src/AtmosForcingMod.o \
+        noahmp/src/BalanceErrorCheckGlacierMod.o \
+        noahmp/src/BalanceErrorCheckMod.o \
         noahmp/src/BiochemVarInitMod.o \
         noahmp/src/CanopyHydrologyMod.o \
+        noahmp/src/CanopyRadiationTwoStreamMod.o \
+        noahmp/src/CanopyWaterInterceptMod.o \
+        noahmp/src/CarbonFluxCropMod.o \
+        noahmp/src/CarbonFluxNatureVegMod.o \
+        noahmp/src/BiochemNatureVegMainMod.o \
+        noahmp/src/ConfigVarInitMod.o \
+        noahmp/src/CropGrowDegreeDayMod.o \
+        noahmp/src/CropPhotosynthesisMod.o \
+        noahmp/src/BiochemCropMainMod.o \
+        noahmp/src/EnergyVarInitMod.o \
+        noahmp/src/ForcingVarInitMod.o \
+        noahmp/src/GeneralInitGlacierMod.o \
+        noahmp/src/GeneralInitMod.o \
+        noahmp/src/GlacierIceThermalPropertyMod.o \
+        noahmp/src/GlacierPhaseChangeMod.o \
+        noahmp/src/GlacierThermalDiffusionMod.o \
+        noahmp/src/GroundAlbedoGlacierMod.o \
+        noahmp/src/GroundAlbedoMod.o \
+        noahmp/src/GroundRoughnessPropertyGlacierMod.o \
+        noahmp/src/GroundRoughnessPropertyMod.o \
         noahmp/src/GroundWaterTopModelMod.o \
-        noahmp/src/IrrigationFloodMod.o \
-        noahmp/src/IrrigationInfilPhilipMod.o \
-        noahmp/src/IrrigationMicroMod.o \
+        noahmp/src/HumiditySaturationMod.o \
+        noahmp/src/IrrigationTriggerMod.o \
+        noahmp/src/IrrigationPrepareMod.o \
         noahmp/src/MatrixSolverTriDiagonalMod.o \
+        noahmp/src/GlacierTemperatureSolverMod.o \
+        noahmp/src/GlacierTemperatureMainMod.o \
+        noahmp/src/PhenologyMainMod.o \
+        noahmp/src/PrecipitationHeatAdvectGlacierMod.o \
+        noahmp/src/PrecipitationHeatAdvectMod.o \
+        noahmp/src/PsychrometricVariableGlacierMod.o \
+        noahmp/src/PsychrometricVariableMod.o \
+        noahmp/src/ResistanceAboveCanopyChen97Mod.o \
+        noahmp/src/ResistanceAboveCanopyMostMod.o \
+        noahmp/src/ResistanceBareGroundChen97Mod.o \
+        noahmp/src/ResistanceBareGroundMostMod.o \
+        noahmp/src/ResistanceCanopyStomataBallBerryMod.o \
+        noahmp/src/ResistanceCanopyStomataJarvisMod.o \
+        noahmp/src/ResistanceGroundEvaporationGlacierMod.o \
+        noahmp/src/ResistanceGroundEvaporationMod.o \
+        noahmp/src/ResistanceLeafToGroundMod.o \
         noahmp/src/RunoffSubSurfaceDrainageMod.o \
-        noahmp/src/RunoffSubSurfaceEquiWaterTableMod.o \
         noahmp/src/RunoffSubSurfaceGroundWaterMod.o \
-        noahmp/src/RunoffSubSurfaceShallowMmfMod.o \
         noahmp/src/RunoffSurfaceBatsMod.o \
-        noahmp/src/RunoffSurfaceDynamicVicMod.o \
         noahmp/src/RunoffSurfaceExcessDynamicVicMod.o \
-        noahmp/src/RunoffSurfaceFreeDrainMod.o \
         noahmp/src/RunoffSurfaceTopModelEquiMod.o \
         noahmp/src/RunoffSurfaceTopModelGrdMod.o \
         noahmp/src/RunoffSurfaceTopModelMmfMod.o \
         noahmp/src/RunoffSurfaceVicMod.o \
+        noahmp/src/RunoffSurfaceWetlandMod.o \
         noahmp/src/RunoffSurfaceXinAnJiangMod.o \
-        noahmp/src/RunoffSurfaceWetlandMod.o \
-        noahmp/src/WetlandWaterZhang22Mod.o \
         noahmp/src/ShallowWaterTableMmfMod.o \
-        noahmp/src/SnowfallBelowCanopyMod.o \
-        noahmp/src/SnowLayerCombineMod.o \
-        noahmp/src/SnowLayerDivideMod.o \
-        noahmp/src/SnowLayerWaterComboMod.o \
-        noahmp/src/SnowpackCompactionMod.o \
-        noahmp/src/SnowpackCompactionAR24Mod.o \
-        noahmp/src/SnowpackHydrologyMod.o \
-        noahmp/src/SnowWaterMainMod.o \
-        noahmp/src/SoilHydraulicPropertyMod.o \
-        noahmp/src/SoilMoistureSolverMod.o \
-        noahmp/src/SoilWaterDiffusionRichardsMod.o \
-        noahmp/src/SoilWaterInfilGreenAmptMod.o \
-        noahmp/src/SoilWaterInfilPhilipMod.o \
-        noahmp/src/SoilWaterInfilSmithParlangeMod.o \
-        noahmp/src/SoilWaterMainMod.o \
-        noahmp/src/TileDrainageEquiDepthMod.o \
-        noahmp/src/TileDrainageHooghoudtMod.o \
-        noahmp/src/TileDrainageSimpleMod.o \
-        noahmp/src/WaterMainMod.o \
-        noahmp/src/WaterTableDepthSearchMod.o \
-        noahmp/src/WaterTableEquilibriumMod.o \
-        noahmp/src/IrrigationTriggerMod.o \
-        noahmp/src/IrrigationSprinklerMod.o \
-        noahmp/src/CanopyWaterInterceptMod.o \
-        noahmp/src/PrecipitationHeatAdvectMod.o \
-        noahmp/src/SnowThermalPropertyMod.o \
-        noahmp/src/SoilThermalPropertyMod.o \
-        noahmp/src/GroundThermalPropertyMod.o \
-        noahmp/src/EnergyMainMod.o \
-        noahmp/src/NoahmpMainMod.o \
+        noahmp/src/RunoffSubSurfaceShallowMmfMod.o \
         noahmp/src/SnowAerosolSnicarMod.o \
         noahmp/src/SnowAgingBatsMod.o \
         noahmp/src/SnowAgingSnicarMod.o \
         noahmp/src/SnowAlbedoBatsMod.o \
         noahmp/src/SnowAlbedoClassMod.o \
-        noahmp/src/SnowAlbedoSnicarMod.o \
+        noahmp/src/SnowCoverGlacierMod.o \
+        noahmp/src/SnowCoverGroundAR25Mod.o \
+        noahmp/src/SnowCoverGroundNiu07Mod.o \
         noahmp/src/SnowFreshRadiusMod.o \
-        noahmp/src/SnowInputSnicarMod.o \
-        noahmp/src/SnowRadiationSnicarMod.o \
-        noahmp/src/GroundAlbedoMod.o \
-        noahmp/src/CanopyRadiationTwoStreamMod.o \
-        noahmp/src/SurfaceAlbedoMod.o \
-        noahmp/src/SurfaceRadiationMod.o \
-        noahmp/src/HumiditySaturationMod.o \
-        noahmp/src/ResistanceAboveCanopyChen97Mod.o \
-        noahmp/src/ResistanceAboveCanopyMostMod.o \
-        noahmp/src/ResistanceCanopyStomataBallBerryMod.o \
-        noahmp/src/ResistanceCanopyStomataJarvisMod.o \
-        noahmp/src/ResistanceLeafToGroundMod.o \
-        noahmp/src/VaporPressureSaturationMod.o \
-        noahmp/src/SurfaceEnergyFluxVegetatedMod.o \
-        noahmp/src/ResistanceBareGroundChen97Mod.o \
-        noahmp/src/ResistanceBareGroundMostMod.o \
-        noahmp/src/SurfaceEnergyFluxBareGroundMod.o \
-        noahmp/src/SoilSnowTemperatureMainMod.o \
+        noahmp/src/SnowLayerCombineMod.o \
+        noahmp/src/SnowLayerDivideMod.o \
+        noahmp/src/SnowThermalPropertyMod.o \
+        noahmp/src/GroundThermalPropertyGlacierMod.o \
+        noahmp/src/SnowfallBelowCanopyMod.o \
+        noahmp/src/SnowpackCompactionAR24Mod.o \
+        noahmp/src/SnowpackCompactionMod.o \
+        noahmp/src/SnowpackHydrologyGlacierMod.o \
+        noahmp/src/SnowWaterMainGlacierMod.o \
+        noahmp/src/SnowpackHydrologyMod.o \
+        noahmp/src/SnowWaterMainMod.o \
+        noahmp/src/SoilHydraulicPropertyMod.o \
+        noahmp/src/IrrigationInfilPhilipMod.o \
+        noahmp/src/IrrigationFloodMod.o \
+        noahmp/src/IrrigationMicroMod.o \
+        noahmp/src/RunoffSurfaceFreeDrainMod.o \
+        noahmp/src/SoilMoistureSolverMod.o \
         noahmp/src/SoilSnowTemperatureSolverMod.o \
         noahmp/src/SoilSnowThermalDiffusionMod.o \
-        noahmp/src/SoilSnowWaterPhaseChangeMod.o \
+        noahmp/src/SoilSnowTemperatureMainMod.o \
+        noahmp/src/SoilThermalPropertyMod.o \
+        noahmp/src/GroundThermalPropertyMod.o \
+        noahmp/src/SoilWaterDiffusionRichardsMod.o \
+        noahmp/src/SoilWaterInfilGreenAmptMod.o \
+        noahmp/src/SoilWaterInfilPhilipMod.o \
+        noahmp/src/SoilWaterInfilSmithParlangeMod.o \
+        noahmp/src/RunoffSurfaceDynamicVicMod.o \
         noahmp/src/SoilWaterSupercoolKoren99Mod.o \
         noahmp/src/SoilWaterSupercoolNiu06Mod.o \
-        noahmp/src/SnowCoverGroundNiu07Mod.o \
-        noahmp/src/SnowCoverGroundAR25Mod.o \
-        noahmp/src/GroundRoughnessPropertyMod.o \
+        noahmp/src/SoilSnowWaterPhaseChangeMod.o \
+        noahmp/src/SoilWaterTranspirationMod.o \
+        noahmp/src/SurfaceEmissivityGlacierMod.o \
         noahmp/src/SurfaceEmissivityMod.o \
-        noahmp/src/PsychrometricVariableMod.o \
-        noahmp/src/ResistanceGroundEvaporationMod.o \
-        noahmp/src/SoilWaterTranspirationMod.o \
-        noahmp/src/AtmosForcingMod.o \
-        noahmp/src/PhenologyMainMod.o \
-        noahmp/src/BiochemCropMainMod.o \
-        noahmp/src/BiochemNatureVegMainMod.o \
-        noahmp/src/CarbonFluxCropMod.o \
-        noahmp/src/CarbonFluxNatureVegMod.o \
-        noahmp/src/CropGrowDegreeDayMod.o \
-        noahmp/src/CropPhotosynthesisMod.o \
-        noahmp/src/IrrigationPrepareMod.o \
-        noahmp/src/BalanceErrorCheckMod.o \
-        noahmp/src/GeneralInitMod.o \
-        noahmp/src/BalanceErrorCheckGlacierMod.o \
+        noahmp/src/SurfaceRadiationGlacierMod.o \
+        noahmp/src/SurfaceRadiationMod.o \
+        noahmp/src/TileDrainageEquiDepthMod.o \
+        noahmp/src/TileDrainageSimpleMod.o \
+        noahmp/src/VaporPressureSaturationMod.o \
+        noahmp/src/SurfaceEnergyFluxBareGroundMod.o \
+        noahmp/src/SurfaceEnergyFluxGlacierMod.o \
+        noahmp/src/SurfaceEnergyFluxVegetatedMod.o \
+        noahmp/src/WaterMainGlacierMod.o \
+        noahmp/src/WaterTableDepthSearchMod.o \
+        noahmp/src/WaterTableEquilibriumMod.o \
+        noahmp/src/RunoffSubSurfaceEquiWaterTableMod.o \
+        noahmp/src/TileDrainageHooghoudtMod.o \
+        noahmp/src/SoilWaterMainMod.o \
+        noahmp/src/WaterVarInitMod.o \
+        noahmp/src/WetlandWaterZhang22Mod.o \
+        noahmp/src/WaterMainMod.o \
+        noahmp/utility/CheckNanMod.o \
+        noahmp/src/IrrigationSprinklerMod.o \
+        noahmp/utility/GpuCheckNanMod.o \
+        noahmp/src/GpuIrrigationSprinklerMod.o \
+        noahmp/utility/GpuPiecewiseLinearInterp1dMod.o \
+        noahmp/src/GpuSnowRadiationSnicarMod.o \
+        noahmp/src/GpuSnowAlbedoSnicarMod.o \
+        noahmp/src/GpuSurfaceAlbedoGlacierMod.o \
+        noahmp/src/GpuEnergyMainGlacierMod.o \
+        noahmp/src/GpuMainGlacierMod.o \
+        noahmp/utility/PiecewiseLinearInterp1dMod.o \
+        noahmp/src/SnowRadiationSnicarMod.o \
+        noahmp/src/SnowAlbedoSnicarMod.o \
+        noahmp/src/SurfaceAlbedoGlacierMod.o \
         noahmp/src/EnergyMainGlacierMod.o \
-        noahmp/src/GeneralInitGlacierMod.o \
-        noahmp/src/GlacierIceThermalPropertyMod.o \
-        noahmp/src/GlacierPhaseChangeMod.o \
-        noahmp/src/GlacierTemperatureMainMod.o \
-        noahmp/src/GlacierTemperatureSolverMod.o \
-        noahmp/src/GlacierThermalDiffusionMod.o \
-        noahmp/src/GroundAlbedoGlacierMod.o \
-        noahmp/src/GroundRoughnessPropertyGlacierMod.o \
-        noahmp/src/GroundThermalPropertyGlacierMod.o \
         noahmp/src/NoahmpMainGlacierMod.o \
-        noahmp/src/PrecipitationHeatAdvectGlacierMod.o \
-        noahmp/src/PsychrometricVariableGlacierMod.o \
-        noahmp/src/ResistanceGroundEvaporationGlacierMod.o \
-        noahmp/src/SnowCoverGlacierMod.o \
-        noahmp/src/SnowWaterMainGlacierMod.o \
-        noahmp/src/SnowpackHydrologyGlacierMod.o \
-        noahmp/src/SurfaceAlbedoGlacierMod.o \
-        noahmp/src/SurfaceEmissivityGlacierMod.o \
-        noahmp/src/SurfaceEnergyFluxGlacierMod.o \
-        noahmp/src/SurfaceRadiationGlacierMod.o \
-        noahmp/src/WaterMainGlacierMod.o
+        noahmp/src/SurfaceAlbedoMod.o \
+        noahmp/src/EnergyMainMod.o \
+        noahmp/src/NoahmpMainMod.o \
+        noahmp/drivers/wrf/NoahmpDriverMainMod.o \
+        noahmp/drivers/wrf/NoahmpWRFmainMod.o
 
 OBJS    =
 
@@ -529,3 +690,167 @@
 # DO NOT DELETE
 
 include ../main/depend.common
+
+# W5: prerequisites derived from USE statements (serial build still required).
+noahmp/src/GpuStatusMod.o: noahmp/utility/Machine.o
+noahmp/drivers/wrf/GpuC4ParameterTypeMod.o: noahmp/utility/Machine.o
+noahmp/src/GpuBiochemSoaVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuConfigSoaVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuEnergySoaVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuForcingSoaVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuWaterSoaVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuWaterSoaAllocMod.o: noahmp/src/GpuWaterSoaVarType.o
+noahmp/src/GpuSoaAllocMod.o: noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaAllocMod.o
+noahmp/drivers/wrf/GpuIOVarInitMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o
+noahmp/drivers/wrf/GpuReadTableMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o
+noahmp/drivers/wrf/GpuSnowInitMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o
+noahmp/drivers/wrf/GpuInitMainMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/drivers/wrf/GpuSnowInitMod.o
+noahmp/src/GpuBiochemVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuConfigVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuEnergyVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuForcingVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuSnowLayerWaterComboMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o
+noahmp/src/GpuWaterVarType.o: noahmp/utility/Machine.o
+noahmp/src/GpuVarType.o: noahmp/src/GpuBiochemVarType.o noahmp/src/GpuConfigVarType.o noahmp/src/GpuEnergyVarType.o noahmp/src/GpuForcingVarType.o noahmp/src/GpuWaterVarType.o
+noahmp/drivers/wrf/GpuBiochemVarInTransferMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuBiochemVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuConfigVarInTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuConfigVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuEnergyVarInTransferMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuEnergyVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuForcingVarInTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuForcingSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuForcingVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuForcingSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuPedoTransferSR2006Mod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuWaterVarInTransferMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/GpuWaterVarOutTransferMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o
+noahmp/src/GpuAtmosForcingMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuBalanceErrorCheckGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuBalanceErrorCheckMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuBiochemVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuVarType.o
+noahmp/src/GpuCanopyHydrologyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuCanopyRadiationTwoStreamMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuCanopyWaterInterceptMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuCarbonFluxCropMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuCarbonFluxNatureVegMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuBiochemNatureVegMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuCarbonFluxNatureVegMod.o
+noahmp/src/GpuConfigVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuVarType.o
+noahmp/src/GpuCropGrowDegreeDayMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuCropPhotosynthesisMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuBiochemCropMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuCarbonFluxCropMod.o noahmp/src/GpuCropGrowDegreeDayMod.o noahmp/src/GpuCropPhotosynthesisMod.o
+noahmp/src/GpuEnergyVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuVarType.o
+noahmp/src/GpuForcingVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGeneralInitGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGeneralInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGlacierIceThermalPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGlacierPhaseChangeMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGlacierThermalDiffusionMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGroundAlbedoGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGroundAlbedoMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGroundRoughnessPropertyGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGroundRoughnessPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGroundWaterTopModelMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuHumiditySaturationMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuIrrigationTriggerMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuIrrigationPrepareMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuIrrigationTriggerMod.o
+noahmp/src/GpuMatrixSolverTriDiagonalMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGlacierTemperatureSolverMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuMatrixSolverTriDiagonalMod.o
+noahmp/src/GpuGlacierTemperatureMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGlacierThermalDiffusionMod.o noahmp/src/GpuGlacierTemperatureSolverMod.o
+noahmp/src/GpuPhenologyMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuPrecipitationHeatAdvectGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuPrecipitationHeatAdvectMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuPsychrometricVariableGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuPsychrometricVariableMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuResistanceAboveCanopyChen97Mod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuResistanceAboveCanopyMostMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuResistanceBareGroundChen97Mod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuResistanceBareGroundMostMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuResistanceCanopyStomataBallBerryMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuResistanceCanopyStomataJarvisMod.o: noahmp/utility/Machine.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuHumiditySaturationMod.o
+noahmp/src/GpuResistanceGroundEvaporationGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuResistanceGroundEvaporationMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuResistanceLeafToGroundMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSubSurfaceDrainageMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSubSurfaceGroundWaterMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGroundWaterTopModelMod.o
+noahmp/src/GpuRunoffSurfaceBatsMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSurfaceExcessDynamicVicMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSurfaceTopModelEquiMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSurfaceTopModelGrdMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSurfaceTopModelMmfMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSurfaceVicMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSurfaceWetlandMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSurfaceXinAnJiangMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuShallowWaterTableMmfMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSubSurfaceShallowMmfMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuShallowWaterTableMmfMod.o
+noahmp/src/GpuSnowAerosolSnicarMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowAgingBatsMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowAgingSnicarMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowAlbedoBatsMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowAlbedoClassMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowCoverGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowCoverGroundAR25Mod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowCoverGroundNiu07Mod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowFreshRadiusMod.o: noahmp/utility/Machine.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowLayerCombineMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuSnowLayerWaterComboMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowLayerDivideMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuSnowLayerWaterComboMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowThermalPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGroundThermalPropertyGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGlacierIceThermalPropertyMod.o noahmp/src/GpuSnowThermalPropertyMod.o
+noahmp/src/GpuSnowfallBelowCanopyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowpackCompactionAR24Mod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowpackCompactionMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSnowpackHydrologyGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowLayerCombineMod.o
+noahmp/src/GpuSnowWaterMainGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowAerosolSnicarMod.o noahmp/src/GpuSnowLayerCombineMod.o noahmp/src/GpuSnowLayerDivideMod.o noahmp/src/GpuSnowfallBelowCanopyMod.o noahmp/src/GpuSnowpackCompactionAR24Mod.o noahmp/src/GpuSnowpackCompactionMod.o noahmp/src/GpuSnowpackHydrologyGlacierMod.o
+noahmp/src/GpuSnowpackHydrologyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowLayerCombineMod.o
+noahmp/src/GpuSnowWaterMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowLayerCombineMod.o noahmp/src/GpuSnowLayerDivideMod.o noahmp/src/GpuSnowfallBelowCanopyMod.o noahmp/src/GpuSnowpackCompactionAR24Mod.o noahmp/src/GpuSnowpackHydrologyMod.o
+noahmp/src/GpuSoilHydraulicPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuIrrigationInfilPhilipMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
+noahmp/src/GpuIrrigationFloodMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuIrrigationInfilPhilipMod.o
+noahmp/src/GpuIrrigationMicroMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuIrrigationInfilPhilipMod.o
+noahmp/src/GpuRunoffSurfaceFreeDrainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
+noahmp/src/GpuSoilMoistureSolverMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSoilSnowTemperatureSolverMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuMatrixSolverTriDiagonalMod.o
+noahmp/src/GpuSoilSnowThermalDiffusionMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSoilSnowTemperatureMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilSnowTemperatureSolverMod.o noahmp/src/GpuSoilSnowThermalDiffusionMod.o
+noahmp/src/GpuSoilThermalPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuGroundThermalPropertyMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowThermalPropertyMod.o noahmp/src/GpuSoilThermalPropertyMod.o
+noahmp/src/GpuSoilWaterDiffusionRichardsMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
+noahmp/src/GpuSoilWaterInfilGreenAmptMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
+noahmp/src/GpuSoilWaterInfilPhilipMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
+noahmp/src/GpuSoilWaterInfilSmithParlangeMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilHydraulicPropertyMod.o
+noahmp/src/GpuRunoffSurfaceDynamicVicMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuRunoffSurfaceExcessDynamicVicMod.o noahmp/src/GpuSoilWaterInfilGreenAmptMod.o noahmp/src/GpuSoilWaterInfilPhilipMod.o noahmp/src/GpuSoilWaterInfilSmithParlangeMod.o
+noahmp/src/GpuSoilWaterMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuRunoffSubSurfaceDrainageMod.o noahmp/src/GpuRunoffSurfaceFreeDrainMod.o noahmp/src/GpuSoilMoistureSolverMod.o noahmp/src/GpuSoilWaterDiffusionRichardsMod.o
+noahmp/src/GpuSoilWaterSupercoolKoren99Mod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSoilWaterSupercoolNiu06Mod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSoilSnowWaterPhaseChangeMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSoilWaterSupercoolNiu06Mod.o
+noahmp/src/GpuSoilWaterTranspirationMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSurfaceAlbedoMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuCanopyRadiationTwoStreamMod.o noahmp/src/GpuGroundAlbedoMod.o noahmp/src/GpuSnowAlbedoClassMod.o noahmp/src/GpuSnowFreshRadiusMod.o
+noahmp/src/GpuSurfaceEmissivityGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSurfaceEmissivityMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSurfaceRadiationGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSurfaceRadiationMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuTileDrainageEquiDepthMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuTileDrainageSimpleMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuVaporPressureSaturationMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuSurfaceEnergyFluxBareGroundMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuResistanceBareGroundMostMod.o noahmp/src/GpuVaporPressureSaturationMod.o
+noahmp/src/GpuSurfaceEnergyFluxGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuResistanceBareGroundMostMod.o noahmp/src/GpuVaporPressureSaturationMod.o
+noahmp/src/GpuSurfaceEnergyFluxVegetatedMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuResistanceAboveCanopyMostMod.o noahmp/src/GpuResistanceCanopyStomataBallBerryMod.o noahmp/src/GpuResistanceLeafToGroundMod.o noahmp/src/GpuVaporPressureSaturationMod.o
+noahmp/src/GpuEnergyMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuBiochemSoaVarType.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGroundRoughnessPropertyMod.o noahmp/src/GpuPsychrometricVariableMod.o noahmp/src/GpuResistanceGroundEvaporationMod.o noahmp/src/GpuSnowCoverGroundNiu07Mod.o noahmp/src/GpuSoilSnowTemperatureMainMod.o noahmp/src/GpuGroundThermalPropertyMod.o noahmp/src/GpuSoilSnowWaterPhaseChangeMod.o noahmp/src/GpuSoilWaterTranspirationMod.o noahmp/src/GpuSurfaceAlbedoMod.o noahmp/src/GpuSurfaceEmissivityMod.o noahmp/src/GpuSurfaceRadiationMod.o noahmp/src/GpuSurfaceEnergyFluxBareGroundMod.o noahmp/src/GpuSurfaceEnergyFluxVegetatedMod.o
+noahmp/src/GpuWaterMainGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowWaterMainGlacierMod.o
+noahmp/src/GpuWaterMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuCanopyHydrologyMod.o noahmp/src/GpuSnowWaterMainMod.o noahmp/src/GpuSoilWaterMainMod.o
+noahmp/src/GpuMainMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuAtmosForcingMod.o noahmp/src/GpuBalanceErrorCheckMod.o noahmp/src/GpuCanopyWaterInterceptMod.o noahmp/src/GpuBiochemNatureVegMainMod.o noahmp/src/GpuGeneralInitMod.o noahmp/src/GpuPhenologyMainMod.o noahmp/src/GpuPrecipitationHeatAdvectMod.o noahmp/src/GpuEnergyMainMod.o noahmp/src/GpuWaterMainMod.o
+noahmp/src/GpuWaterTableDepthSearchMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuWaterTableEquilibriumMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/src/GpuRunoffSubSurfaceEquiWaterTableMod.o: noahmp/utility/Machine.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuWaterTableEquilibriumMod.o
+noahmp/src/GpuTileDrainageHooghoudtMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuTileDrainageEquiDepthMod.o noahmp/src/GpuWaterTableDepthSearchMod.o noahmp/src/GpuWaterTableEquilibriumMod.o
+noahmp/src/GpuWaterVarInitMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/GpuVarType.o
+noahmp/drivers/wrf/NoahmpGpuDriverMod.o: noahmp/utility/Machine.o noahmp/src/GpuStatusMod.o noahmp/drivers/wrf/GpuC4ParameterTypeMod.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuSoaAllocMod.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/src/GpuVarType.o noahmp/drivers/wrf/GpuBiochemVarInTransferMod.o noahmp/drivers/wrf/GpuBiochemVarOutTransferMod.o noahmp/drivers/wrf/GpuConfigVarInTransferMod.o noahmp/drivers/wrf/GpuConfigVarOutTransferMod.o noahmp/drivers/wrf/GpuEnergyVarInTransferMod.o noahmp/drivers/wrf/GpuEnergyVarOutTransferMod.o noahmp/drivers/wrf/GpuForcingVarInTransferMod.o noahmp/drivers/wrf/GpuForcingVarOutTransferMod.o noahmp/drivers/wrf/GpuWaterVarInTransferMod.o noahmp/drivers/wrf/GpuWaterVarOutTransferMod.o noahmp/src/GpuBiochemVarInitMod.o noahmp/src/GpuConfigVarInitMod.o noahmp/src/GpuEnergyVarInitMod.o noahmp/src/GpuForcingVarInitMod.o noahmp/src/GpuMainMod.o noahmp/src/GpuWaterVarInitMod.o ../frame/module_configure.o
+noahmp/drivers/wrf/GpuDriverMainMod.o: noahmp/drivers/wrf/NoahmpGpuDriverMod.o
+noahmp/src/GpuWetlandWaterZhang22Mod.o: noahmp/utility/Machine.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o
+noahmp/utility/GpuCheckNanMod.o: noahmp/utility/Machine.o
+noahmp/src/GpuIrrigationSprinklerMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuIrrigationInfilPhilipMod.o noahmp/utility/GpuCheckNanMod.o
+noahmp/utility/GpuPiecewiseLinearInterp1dMod.o: noahmp/utility/Machine.o
+noahmp/src/GpuSnowRadiationSnicarMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/utility/GpuPiecewiseLinearInterp1dMod.o
+noahmp/src/GpuSnowAlbedoSnicarMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuSnowRadiationSnicarMod.o
+noahmp/src/GpuSurfaceAlbedoGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGroundAlbedoGlacierMod.o noahmp/src/GpuSnowAgingBatsMod.o noahmp/src/GpuSnowAgingSnicarMod.o noahmp/src/GpuSnowAlbedoBatsMod.o noahmp/src/GpuSnowAlbedoClassMod.o noahmp/src/GpuSnowFreshRadiusMod.o noahmp/src/GpuSnowAlbedoSnicarMod.o
+noahmp/src/GpuEnergyMainGlacierMod.o: noahmp/utility/Machine.o noahmp/src/GpuConfigSoaVarType.o noahmp/src/GpuEnergySoaVarType.o noahmp/src/GpuForcingSoaVarType.o noahmp/src/GpuWaterSoaVarType.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuGlacierPhaseChangeMod.o noahmp/src/GpuGroundRoughnessPropertyGlacierMod.o noahmp/src/GpuGlacierTemperatureMainMod.o noahmp/src/GpuPsychrometricVariableGlacierMod.o noahmp/src/GpuResistanceGroundEvaporationGlacierMod.o noahmp/src/GpuSnowCoverGlacierMod.o noahmp/src/GpuGroundThermalPropertyGlacierMod.o noahmp/src/GpuSurfaceEmissivityGlacierMod.o noahmp/src/GpuSurfaceRadiationGlacierMod.o noahmp/src/GpuSurfaceEnergyFluxGlacierMod.o noahmp/src/GpuSurfaceAlbedoGlacierMod.o
+noahmp/src/GpuMainGlacierMod.o: noahmp/utility/Machine.o noahmp/src/ConstantDefineMod.o noahmp/src/GpuVarType.o noahmp/src/GpuAtmosForcingMod.o noahmp/src/GpuBalanceErrorCheckGlacierMod.o noahmp/src/GpuGeneralInitGlacierMod.o noahmp/src/GpuPrecipitationHeatAdvectGlacierMod.o noahmp/src/GpuWaterMainGlacierMod.o noahmp/src/GpuEnergyMainGlacierMod.o
+noahmp/drivers/wrf/NoahmpDriverMainMod.o: noahmp/utility/Machine.o noahmp/drivers/wrf/NoahmpIOVarType.o noahmp/drivers/wrf/NoahmpGpuDriverMod.o noahmp/src/NoahmpVarType.o noahmp/drivers/wrf/BiochemVarInTransferMod.o noahmp/drivers/wrf/BiochemVarOutTransferMod.o noahmp/drivers/wrf/ConfigVarInTransferMod.o noahmp/drivers/wrf/ConfigVarOutTransferMod.o noahmp/drivers/wrf/EnergyVarInTransferMod.o noahmp/drivers/wrf/EnergyVarOutTransferMod.o noahmp/drivers/wrf/ForcingVarInTransferMod.o noahmp/drivers/wrf/ForcingVarOutTransferMod.o noahmp/drivers/wrf/WaterVarInTransferMod.o noahmp/drivers/wrf/WaterVarOutTransferMod.o noahmp/src/BiochemVarInitMod.o noahmp/src/ConfigVarInitMod.o noahmp/src/EnergyVarInitMod.o noahmp/src/ForcingVarInitMod.o noahmp/src/WaterVarInitMod.o noahmp/src/NoahmpMainGlacierMod.o noahmp/src/NoahmpMainMod.o module_ra_gfdleta.o
```

**Registry evidence**

[registry_probe.py](registry_probe.py) extracted the actual rule from
`frame/Makefile:211` and the EM timestamp guard from `compile:174-191`, then used
`make -q` on a fresh miniature fixture. It executed no recipe, registry generator
or compiler. The full record is [registry_trap.log](registry_trap.log):

```text
W5_REGISTRY_RULE=module_state_description.F : ../Registry/$(REGISTRY)
W5_REGISTRY_COMPILE_GUARD=Registry.EM timestamp only; Registry.EM_COMMON absent
W5_REGISTRY_QUERY_INITIAL_RC=0
W5_REGISTRY_QUERY_AFTER_EM_COMMON_EDIT_RC=0
W5_REGISTRY_QUERY_AFTER_ROOT_REGISTRY_TOUCH_RC=1
W5_IDEAL_XLAND=Registry/Registry.EM_COMMON:2531: rconfig   integer ideal_xland             namelist,physics	1             1        rh    "IDEAL_XLAND"  "land=1(def), water=2, for ideal cases with no land-use"      ""
W5_REGISTRY_CHANGE_NEEDED=no (existing integer; default 1; no new registry field)
W5_REGISTRY_RECIPES_EXECUTED=0
W5_REGISTRY_TRAP=VERIFIED
```

`Registry/Registry.EM_COMMON:2531` already declares `ideal_xland` as an integer;
`inc/namelist_defines.inc:317` declares that integer and
`inc/namelist_defaults.inc:316` sets its default to 1. W5 adds no registry fields
or constrained enumeration. **This build needs no registry change.**
The job also verifies the recorded Registry source hashes. A changed Registry
input requires a reviewed new packet and a fresh build, never incremental reuse.
Every job already creates a source-only tree, omits the generated root Registry
and `frame/module_state_description.F`, writes the root Registry from `Registry.EM`,
and requires actual registry generation in the build log and generated output.

**Build job and gates**

[build_noahmp_gpu.pbs](build_noahmp_gpu.pbs) takes its account, Casper queue,
V100/32GB request, 160GB memory, 11:30 walltime and environment modules from
`diagnostics/pathA_20260822/build_pathA_arm.pbs`. It requests one rank and eight
CPUs but **compiles serially with `./compile -j 1 em_les`**. `J=-j 1` is set in
both configuration and environment. WRF's internal `make -j 2` capability probe
runs only its message-only default target; it does not compile objects.

Every job uses a new `/glade/derecho/scratch/fzhao/tmp/w5-build.<jobid>.XXXXXX/tree`.
There is no resume path. The source copy omits diagnostics (including the
accepted Path A trees), Git metadata, objects, modules, archives, executables,
preprocessed temporary sources and specified generated Registry sources.
It materializes symbolic links into independent files and checks copy hashes.
Both configuration and the environment set `WRF_SRC_ROOT_DIR` to the scratch
copy, because `compile:426,465` can otherwise forward an inherited live-tree
path as a make command-line override. No source tree is cleaned or built in place.

[build_support.py](build_support.py) and [compiler_probe.py](compiler_probe.py)
implement these gates:

1. Require a human-submitted PBS job, a fresh scratch destination, all 162 installed
   post-hashes, all 321 dependency-source hashes, the complete proposed Makefile,
   and the pinned configuration/Registry/build rules. Require the observed empty
   `arch/Externals.cfg` so checkout machinery cannot replace the port.
2. Verify a source-only independent copy. Omit every old `.o`, `.mod`, `.smod`,
   `.a`, `.exe`, ELF tool and generated Registry target. Record copy hashes and
   materialized links. All work paths, `TMPDIR` and `WRF_SRC_ROOT_DIR` point to scratch.
3. Remove the two bare `-w` options from the copied `configure.wrf` (C flags at
   live line 183 and Fortran base options at 195). Keep production `-O2`,
   `-acc=gpu`, CUDA 12.9/cc70 for V100, `mem:managed`, and `-Minfo=accel`.
   Record the configuration diff. Every Fortran invocation rejects `-w`; command
   scans also catch visible C/Fortran `-w` options.
4. Record every real Fortran command, unfiltered output, status and log hash.
   Require exactly one fresh successful compilation of each of the 321 Noah-MP
   objects. Every Noah-MP command must carry GPU, managed-memory and Minfo flags.
5. Require **zero `NVFORTRAN-W` anywhere in the Noah-MP object logs**, including
   W-1054. Report every distinct NVFORTRAN/NVC warning code with full-build and
   Noah-MP counts in `logs/warning_codes.tsv`; unrecognized NVFORTRAN-W messages
   still fail the zero-warning check. There is no Noah-MP warning exception.
6. Require compile status 0, zero real compiler failures, no NVVM/fatal compiler,
   link or dependency-cycle diagnostics, and zero non-submodule ignored make
   errors. Retain `ignored_errors.txt`. The only bounded exception is the supplied
   Path A template's at-most-two errors explicitly attributed to `submodules`;
   all copied physics sources must independently retain their hashes after the
   build for that exception to be accepted. This does not waive object, archive,
   source or warning checks.
7. Count **compiler-generated loop diagnostic lines**, matching
   `^\s*\d+,\s*!\$acc loop\b`, from the Noah-MP compiler logs. Record all such
   lines, per-object counts, total counts and parallel-loop counts separately.
   Require a positive total and parallel loops in the W4c driver. This excludes
   source directives and `Generating acc routine seq` messages.
8. Save the candidate in `logs/generated_loop_count.candidate.json`. On the first
   successful build, create `w5_build/generated_loop_count.pinned.json` exclusively
   **after all gates pass**, recording the compiler version, modules, configuration
   hash, source-manifest hash and job. Later builds compare per-object and total
   counts against it and fail on differences; they never overwrite the pin.
   No W5 count has been invented: [generated_loop_count.NOT_RUN.json](generated_loop_count.NOT_RUN.json)
   records preparation-time status with null count. The parser test's seven loops
   from an old standalone log are test data, never the W5 baseline.
9. Save raw `ar t` member lists before and after. Require every Noah-MP object to
   exist, be nonempty, and appear exactly once in `main/libwrflib.a`. Require the
   **49 `share/`-derived members (48 unique names)** to match their entire baseline
   multiset, including `track_driver.o` twice. `share/Makefile:65,70` lists it
   twice; [share_archive_members.expected.txt](share_archive_members.expected.txt)
   and [archive_members.before.txt](archive_members.before.txt) pin the observed
   baseline. Total pre-build archive members: 584. A successful `make` status with
   missing share members fails this independent gate.
10. Require executable ELF `main/wrf.exe` and `main/ideal.exe`, each with an
    `.nv_fatbin` section; actual Registry generation; all installed/source hashes
    still matching after checkout/build; and saved binary, archive, configuration
    and log hashes. Retain every job directory and write `logs/build_gates.json`.

Two existing submodule sentinel paths are findings: from make's `phys/` working
directory, live `phys/Makefile:453` checks `run/NoahmpTable.TBL`, and line 467 checks
`phys/physics_mmm/README.md`; the corresponding `phys/run/...` and
`phys/phys/physics_mmm/...` paths do not exist. Their real source/data paths do.
The source copy has no Git metadata, so these stale tests can provoke the
metadata-only failure handled in the supplied template. All such diagnostics
remain recorded. W5 does not patch these sentinels or conceal a compiler failure.

The historical plan says six `acc declare` lines. The actual installed GPU set
contains **five**, independently also represented by W4c's five SoA declarations:
`forcing_soa`, `config_soa`, `biochem_soa`, `energy_soa`, and `water_soa`.
[acc_declare_inventory.tsv](acc_declare_inventory.tsv) records their exact paths,
lines and directives. No sixth line was invented or removed in W5. Whether
additional declarations are necessary is a compiler finding for the mandatory
unsuppressed warning gate, not a source-count assumption.

**What must be true before submitting**

- [ ] A human has reviewed the installer, all 162 origin/destination hashes,
  the preserved pre-install manifest, W4c driver and wrapper substitution.
  The current upstream/profiler bytes and source hashes still pass a new dry-run.
- [ ] A human has run `bash /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build/install_gpu_noahmp.sh --apply` and seen all
  162 destination hashes verified. This agent has not performed a live apply.
- [ ] A human has applied the **whole** [phys.Makefile.diff](phys.Makefile.diff),
  including the appended dependency rules, and the resulting SHA-256 is
  `54fe8a2e896d57692b1f8e75326c43f47c8631b7f703764d4eef979aaca072f0`. There are 321 object entries.
  Only the installer plus that reviewed Makefile diff is the installation step.
- [ ] The other three profiler files retain their recorded bytes. Profiling
  macro settings are understood: this job unsets `NOAHMP_PROFILE_CPP`; no CPU
  pre-port binary-identity claim follows from that choice.
- [ ] No Registry edit is required for this source set; the pinned Registry and
  build-rule hashes still match. Any changed input has been re-reviewed and
  re-pinned for a fresh source-only build, never an incremental attempt.
- [ ] The human can use account `WYOM0247`, the template's Casper/V100 resources,
  and the pinned `ncarenv/25.10 nvhpc/25.9 openmpi/5.0.8 netcdf/4.9.3` modules.
  Scheduler acceptance, module availability and successful device compilation
  are not established by `bash -n`.
- [ ] Scratch has enough capacity for a complete independent source tree,
  binaries and full logs; the diagnostic folder is writable for PBS output and
  the first successful loop-count pin. The job never reuses
  `diagnostics/pathA_20260822/build_cpu` or any prior build tree.
- [ ] The human has reviewed the five-versus-six declaration finding and the
  bounded submodule-metadata exception above. Zero Noah-MP warnings and the full
  object/archive checks remain mandatory.
- [x] `bash -n` passed for both shell scripts; Python AST checks passed.
- [x] Scratch install, idempotence, refusal, provenance, Makefile patch, dependency
  traversal, registry-trigger, log-parser and archive-baseline checks passed.
- [x] No job was submitted and no actual WRF build or compiler was started.

From the authorized output directory, the exact human submission command is:

```bash
cd /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build
qsub /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/w5_build/build_noahmp_gpu.pbs
```

Running `qsub` from this directory also keeps default PBS stdout/stderr here.
Do not submit before completing the unchecked install/input/resource items.

**Validation records and remaining limits**

- [verification.log](verification.log): default dry-run, scratch apply and
  idempotence; refusals for unknown old/new destinations, altered source and
  symlinked parents; all 162 origins also matching W4c; carrier provenance
  validation without generation; all internal dependencies ordered even when
  make reaches the dispatcher first; unchanged default target; clean patch
  dry-run; share multiplicity; protected inputs unchanged.
- [build_support_verification_final.log](build_support_verification_final.log): `-w` is
  refused before compiler process creation, warning-code aggregation catches
  synthetic W-1054, and generated-loop parsing recognizes real historical
  compiler output. The copy fixture contains no old binaries/Registry, retains
  no links back to sources, and leaves its source unchanged.
- [syntax_validation.log](syntax_validation.log): literal `bash -n` exit statuses
  and AST parsing. [reproduction.log](reproduction.log): re-deriving all generated
  manifests, ordering and diff produced the same bytes.
- [evidence_hashes.json](evidence_hashes.json) pins the live input files used for
  these claims. The installer tests independently confirmed the full live
  `phys/noahmp` inventory stayed byte-identical; none of the protected input hashes
  changed. Fixtures/logs under scratch are retained and named in the records.

Actual W5 warning codes/counts, generated-loop count, all 321 compiler successes,
NVHPC acceptance of W4c derived-type mappings, link/ABI success, post-build archive
membership, generated Registry output, ELF/device sections and binary hashes
cannot be verified without running the proposed build. Even a passing build
would not establish runtime numerical equivalence, residency/coherence, CPU
fallback behavior or GPU speedup; those require the later runtime gates.
