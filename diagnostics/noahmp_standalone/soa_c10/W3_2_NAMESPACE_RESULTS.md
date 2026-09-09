# W3-2 generated-GPU namespace results

Status: **PASS**

The generated GPU flavor now coexists with canonical upstream Noah-MP without a module or source-basename collision. The generator audit passes, a forced mixed-flavor archive reaches a successful final link, the complete S9GPU standalone target builds with NVFORTRAN 25.9, and PBS job `5824997.casper-pbs` reproduces the required CSV byte for byte.

```text
S9GPU_BITIDENTICAL_MD5=d6d92ffb318070873bbe224f5bc9fe5c
S9GPU_BITIDENTICAL_BASELINE_MD5=d6d92ffb318070873bbe224f5bc9fe5c
S9GPU_BITIDENTICAL_STATUS=PASS
```

The zero-byte `cmp` transcript and produced CSV are in `s9gpu_results/5824997.casper-pbs/`. The submitted job output is `noahmp_s9gpu_namespace.o5824997`.

## 1. Implemented projection

`generate_s9gpu_namespace.py` is a late, parameterized generator over `s9wrfdrv_tree` and `c0b_project_wrf`:

- The default `--module-prefix ''` is byte-inert and reproduces both inputs exactly.
- `--module-prefix NoahmpGpu` changes a leading `Noahmp` to `NoahmpGpu`; otherwise it prepends `NoahmpGpu`. Examples are `NoahmpMainMod -> NoahmpGpuMainMod` and `AtmosForcingMod -> NoahmpGpuAtmosForcingMod`.
- It lexically masks comments and quoted character literals, then changes only parsed module definitions, matching named `end module` statements, and `use` targets. It handles `use X`, `use X, only: ...`, `use :: X`, and intrinsic/non-intrinsic qualifiers. It does not rewrite comments, literals, imported entities, OpenACC routine/declare entity names, or arbitrary identifier substrings.
- The generated source/object basenames use a shorter collision-free `Gpu*` spelling, such as `GpuMainMod.F90`. The Fortran module is still uniformly `NoahmpGpu*`. This avoids an NVFORTRAN 25.9 `fort2` crash caused by long absolute path-derived internal identifiers while also eliminating source/object basename collisions.
- The output tree omits the three shared inputs and five dropped inputs; no existing on-disk file was deleted or moved.

The generator recorded:

```text
S9GPU_NAMESPACE_INPUT_MODULES=167
S9GPU_NAMESPACE_PREFIXED_MODULES=159
S9GPU_NAMESPACE_SHARED_MODULES=3
S9GPU_NAMESPACE_DROPPED_MODULES=5
S9GPU_NAMESPACE_MODULE_REWRITES=159
S9GPU_NAMESPACE_END_MODULE_REWRITES=159
S9GPU_NAMESPACE_TREE_USE_REWRITES=618
S9GPU_NAMESPACE_PROJECT_USE_REWRITES=119
S9GPU_NAMESPACE_HELPER_USE_SITES=4
S9GPU_NAMESPACE_COLLISION_ROWS=159
S9GPU_NAMESPACE_COMMENTS_CHECKED=10324
S9GPU_NAMESPACE_STRING_LITERALS_CHECKED=2748
S9GPU_NAMESPACE_PROTECTED_REWRITES=0
S9GPU_NAMESPACE_STATUS=PASS
```

The eight GPU-only, noncolliding modules are also prefixed for a uniform future-proof namespace: `BiochemSoaVarType`, `ConfigSoaVarType`, `EnergySoaVarType`, `ForcingSoaVarType`, `NoahmpStatusMod`, `SoaAllocMod`, `WaterSoaAllocMod`, and `WaterSoaVarType`.

### Harness compiler workaround

`c0b_project_gpu` is generated from, rather than substituted for, `c0b_project_wrf`. Prefixing exposed a second NVHPC 25.9 compiler defect: two accelerator routines that initialize status in the same `StandaloneC6DriverMod.F90` compilation unit produced duplicate nominal LLVM globals. In prefix mode only, the generator relocates the unchanged `NoahmpC6InitializeColumnConfig` routine into generated helper module `StandaloneC6InitializeMod`, emitted as `src/C6I.F90`; the remainder is emitted as `src/C6D.F90`. Its public GPU physics module/procedure names and executable statements are unchanged. The audit reconstructs the original unit, verifies the relocated routine hash and exact statement projection, and includes all helper imports in resolution checks. Default mode performs no split.

## 2. Boundary and per-module disposition

Exactly one derived type crosses the flavor boundary: canonical upstream `NoahmpIOVarType :: NoahmpIO_type`. The GPU tree does not emit `NoahmpIOVarType`. Neither flavor's `noahmp_type` crosses: GPU `NoahmpVarType` is emitted as `NoahmpGpuVarType`, and its users are consistently prefixed.

Two additional modules are legitimately shared but do not add a shared derived type: `Machine` contains byte-identical kind/sentinel parameters, and `ConstantDefineMod` contains byte-identical scalar `parameter` constants and depends only on `Machine`. They expose no mutable state or flavor-specific derived type. This leaves the boundary rule at exactly one shared type.

The raw generated/upstream union across `src/`, `utility/`, `drivers/wrf/`, and `drivers/hrldas/` has **159** colliding names. WRF's real 160-object `NOAHMP_MODULES` list has **157** of them: the two additional raw-union rows are `ErrorHandleMod`, which WRF omits, and HRLDAS-only `NoahmpReadNamelistMod`. Thus W3-0's 157 is correct for the WRF build list, while 159 is the correct audit/disposition scope requested across all four upstream directories.

Among the 159 collision rows, the source ledger classes are `verbatim:128`, `use_rebase:11`, `reauthor:1`, and `unchanged:19`; dispositions are `prefixed:151`, `shared-from-upstream:3`, and `dropped:5`. Adding the eight noncolliding new modules yields all 159 emitted/prefixed GPU modules.

The complete table below is generated from the canonical `s9gpu_disposition.tsv`. Every colliding module has an explicit decision and reason.

| Module | Source class | Disposition | Generated module | Reason |
|---|---|---|---|---|
| `AtmosForcingMod` | verbatim | **prefixed** | `NoahmpGpuAtmosForcingMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `BalanceErrorCheckGlacierMod` | verbatim | **prefixed** | `NoahmpGpuBalanceErrorCheckGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `BalanceErrorCheckMod` | verbatim | **prefixed** | `NoahmpGpuBalanceErrorCheckMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `BiochemCropMainMod` | verbatim | **prefixed** | `NoahmpGpuBiochemCropMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `BiochemNatureVegMainMod` | verbatim | **prefixed** | `NoahmpGpuBiochemNatureVegMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `BiochemVarInitMod` | verbatim | **prefixed** | `NoahmpGpuBiochemVarInitMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `BiochemVarInTransferMod` | use_rebase | **prefixed** | `NoahmpGpuBiochemVarInTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `BiochemVarOutTransferMod` | use_rebase | **prefixed** | `NoahmpGpuBiochemVarOutTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `BiochemVarType` | verbatim | **prefixed** | `NoahmpGpuBiochemVarType` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `CanopyHydrologyMod` | verbatim | **prefixed** | `NoahmpGpuCanopyHydrologyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `CanopyRadiationTwoStreamMod` | verbatim | **prefixed** | `NoahmpGpuCanopyRadiationTwoStreamMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `CanopyWaterInterceptMod` | verbatim | **prefixed** | `NoahmpGpuCanopyWaterInterceptMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `CarbonFluxCropMod` | verbatim | **prefixed** | `NoahmpGpuCarbonFluxCropMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `CarbonFluxNatureVegMod` | verbatim | **prefixed** | `NoahmpGpuCarbonFluxNatureVegMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `CheckNanMod` | unchanged | **prefixed** | `NoahmpGpuCheckNanMod` | exports a procedure referenced by a generated module; keep procedure symbols in the GPU namespace |
| `ConfigVarInitMod` | verbatim | **prefixed** | `NoahmpGpuConfigVarInitMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ConfigVarInTransferMod` | use_rebase | **prefixed** | `NoahmpGpuConfigVarInTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `ConfigVarOutTransferMod` | use_rebase | **prefixed** | `NoahmpGpuConfigVarOutTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `ConfigVarType` | verbatim | **prefixed** | `NoahmpGpuConfigVarType` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ConstantDefineMod` | unchanged | **shared-from-upstream** | — | byte-identical scalar PARAMETER constants only; depends solely on shared Machine |
| `CropGrowDegreeDayMod` | verbatim | **prefixed** | `NoahmpGpuCropGrowDegreeDayMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `CropPhotosynthesisMod` | verbatim | **prefixed** | `NoahmpGpuCropPhotosynthesisMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `EnergyMainGlacierMod` | verbatim | **prefixed** | `NoahmpGpuEnergyMainGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `EnergyMainMod` | verbatim | **prefixed** | `NoahmpGpuEnergyMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `EnergyVarInitMod` | verbatim | **prefixed** | `NoahmpGpuEnergyVarInitMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `EnergyVarInTransferMod` | use_rebase | **prefixed** | `NoahmpGpuEnergyVarInTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `EnergyVarOutTransferMod` | use_rebase | **prefixed** | `NoahmpGpuEnergyVarOutTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `EnergyVarType` | verbatim | **prefixed** | `NoahmpGpuEnergyVarType` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ErrorHandleMod` | unchanged | **dropped** | — | not present in WRF NOAHMP_MODULES and has no emitted GPU dependency |
| `ForcingVarInitMod` | verbatim | **prefixed** | `NoahmpGpuForcingVarInitMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ForcingVarInTransferMod` | use_rebase | **prefixed** | `NoahmpGpuForcingVarInTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `ForcingVarOutTransferMod` | use_rebase | **prefixed** | `NoahmpGpuForcingVarOutTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `ForcingVarType` | unchanged | **prefixed** | `NoahmpGpuForcingVarType` | defines forcing_type; sharing it would violate the exactly-one-shared-derived-type boundary |
| `GeneralInitGlacierMod` | verbatim | **prefixed** | `NoahmpGpuGeneralInitGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GeneralInitMod` | verbatim | **prefixed** | `NoahmpGpuGeneralInitMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GlacierIceThermalPropertyMod` | verbatim | **prefixed** | `NoahmpGpuGlacierIceThermalPropertyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GlacierPhaseChangeMod` | verbatim | **prefixed** | `NoahmpGpuGlacierPhaseChangeMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GlacierTemperatureMainMod` | verbatim | **prefixed** | `NoahmpGpuGlacierTemperatureMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GlacierTemperatureSolverMod` | verbatim | **prefixed** | `NoahmpGpuGlacierTemperatureSolverMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GlacierThermalDiffusionMod` | verbatim | **prefixed** | `NoahmpGpuGlacierThermalDiffusionMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GroundAlbedoGlacierMod` | verbatim | **prefixed** | `NoahmpGpuGroundAlbedoGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GroundAlbedoMod` | verbatim | **prefixed** | `NoahmpGpuGroundAlbedoMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GroundRoughnessPropertyGlacierMod` | verbatim | **prefixed** | `NoahmpGpuGroundRoughnessPropertyGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GroundRoughnessPropertyMod` | verbatim | **prefixed** | `NoahmpGpuGroundRoughnessPropertyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GroundThermalPropertyGlacierMod` | verbatim | **prefixed** | `NoahmpGpuGroundThermalPropertyGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GroundThermalPropertyMod` | verbatim | **prefixed** | `NoahmpGpuGroundThermalPropertyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `GroundWaterMmfMod` | unchanged | **dropped** | — | not compiled by the specialized harness; the WRF-flavour implementation belongs to upstream fallback |
| `GroundWaterTopModelMod` | verbatim | **prefixed** | `NoahmpGpuGroundWaterTopModelMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `HumiditySaturationMod` | unchanged | **prefixed** | `NoahmpGpuHumiditySaturationMod` | imports NoahmpVarType and is referenced from the generated module graph |
| `IrrigationFloodMod` | verbatim | **prefixed** | `NoahmpGpuIrrigationFloodMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `IrrigationInfilPhilipMod` | verbatim | **prefixed** | `NoahmpGpuIrrigationInfilPhilipMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `IrrigationMicroMod` | verbatim | **prefixed** | `NoahmpGpuIrrigationMicroMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `IrrigationPrepareMod` | verbatim | **prefixed** | `NoahmpGpuIrrigationPrepareMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `IrrigationSprinklerMod` | verbatim | **prefixed** | `NoahmpGpuIrrigationSprinklerMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `IrrigationTriggerMod` | verbatim | **prefixed** | `NoahmpGpuIrrigationTriggerMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `Machine` | unchanged | **shared-from-upstream** | — | byte-identical compile-time kind/sentinel parameters only; no derived type, procedure, or mutable state |
| `MatrixSolverTriDiagonalMod` | verbatim | **prefixed** | `NoahmpGpuMatrixSolverTriDiagonalMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `NoahmpDriverMainMod` | reauthor | **prefixed** | `NoahmpGpuDriverMainMod` | reauthor file carries the generated GPU port and must remain namespace-isolated |
| `NoahmpGroundwaterInitMod` | unchanged | **dropped** | — | not compiled by the specialized harness and depends on WRF-only domain/MPP infrastructure |
| `NoahmpInitMainMod` | unchanged | **prefixed** | `NoahmpGpuInitMainMod` | HRLDAS bytes differ from the WRF-flavour initializer and it depends on the prefixed snow initializer |
| `NoahmpIOVarInitMod` | unchanged | **prefixed** | `NoahmpGpuIOVarInitMod` | HRLDAS bytes differ from the WRF-flavour initializer; prefixing preserves accepted GPU behavior while using canonical NoahmpIO_type |
| `NoahmpIOVarType` | unchanged | **shared-from-upstream** | — | mandatory canonical WRF boundary definition; NoahmpIO_type is the only shared derived type |
| `NoahmpMainGlacierMod` | unchanged | **prefixed** | `NoahmpGpuMainGlacierMod` | public procedure accepts the private GPU noahmp_type and must remain nominally isolated |
| `NoahmpMainMod` | verbatim | **prefixed** | `NoahmpGpuMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `NoahmpReadNamelistMod` | unchanged | **dropped** | — | HRLDAS-only reader, absent from WRF NOAHMP_MODULES and unused by the GPU harness |
| `NoahmpReadTableMod` | unchanged | **prefixed** | `NoahmpGpuReadTableMod` | HRLDAS bytes differ from the WRF-flavour reader; prefixing preserves accepted GPU behavior while using canonical NoahmpIO_type |
| `NoahmpSnowInitMod` | unchanged | **prefixed** | `NoahmpGpuSnowInitMod` | WRF flavour changes tile-bound arithmetic; prefixing is required for numerical inertness |
| `NoahmpVarType` | unchanged | **prefixed** | `NoahmpGpuVarType` | defines the reduced GPU noahmp_type; neither flavour's noahmp_type may cross the boundary |
| `PedoTransferSR2006Mod` | use_rebase | **prefixed** | `NoahmpGpuPedoTransferSR2006Mod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `PhenologyMainMod` | verbatim | **prefixed** | `NoahmpGpuPhenologyMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `PiecewiseLinearInterp1dMod` | unchanged | **prefixed** | `NoahmpGpuPiecewiseLinearInterp1dMod` | exports a procedure referenced by a generated module; keep procedure symbols in the GPU namespace |
| `PrecipitationHeatAdvectGlacierMod` | verbatim | **prefixed** | `NoahmpGpuPrecipitationHeatAdvectGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `PrecipitationHeatAdvectMod` | verbatim | **prefixed** | `NoahmpGpuPrecipitationHeatAdvectMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `PsychrometricVariableGlacierMod` | verbatim | **prefixed** | `NoahmpGpuPsychrometricVariableGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `PsychrometricVariableMod` | verbatim | **prefixed** | `NoahmpGpuPsychrometricVariableMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceAboveCanopyChen97Mod` | verbatim | **prefixed** | `NoahmpGpuResistanceAboveCanopyChen97Mod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceAboveCanopyMostMod` | verbatim | **prefixed** | `NoahmpGpuResistanceAboveCanopyMostMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceBareGroundChen97Mod` | verbatim | **prefixed** | `NoahmpGpuResistanceBareGroundChen97Mod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceBareGroundMostMod` | verbatim | **prefixed** | `NoahmpGpuResistanceBareGroundMostMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceCanopyStomataBallBerryMod` | verbatim | **prefixed** | `NoahmpGpuResistanceCanopyStomataBallBerryMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceCanopyStomataJarvisMod` | verbatim | **prefixed** | `NoahmpGpuResistanceCanopyStomataJarvisMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceGroundEvaporationGlacierMod` | verbatim | **prefixed** | `NoahmpGpuResistanceGroundEvaporationGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceGroundEvaporationMod` | verbatim | **prefixed** | `NoahmpGpuResistanceGroundEvaporationMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ResistanceLeafToGroundMod` | verbatim | **prefixed** | `NoahmpGpuResistanceLeafToGroundMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSubSurfaceDrainageMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSubSurfaceDrainageMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSubSurfaceEquiWaterTableMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSubSurfaceEquiWaterTableMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSubSurfaceGroundWaterMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSubSurfaceGroundWaterMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSubSurfaceShallowMmfMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSubSurfaceShallowMmfMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceBatsMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceBatsMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceDynamicVicMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceDynamicVicMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceExcessDynamicVicMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceExcessDynamicVicMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceFreeDrainMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceFreeDrainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceTopModelEquiMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceTopModelEquiMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceTopModelGrdMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceTopModelGrdMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceTopModelMmfMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceTopModelMmfMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceVicMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceVicMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceWetlandMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceWetlandMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `RunoffSurfaceXinAnJiangMod` | verbatim | **prefixed** | `NoahmpGpuRunoffSurfaceXinAnJiangMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `ShallowWaterTableMmfMod` | verbatim | **prefixed** | `NoahmpGpuShallowWaterTableMmfMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowAerosolSnicarMod` | verbatim | **prefixed** | `NoahmpGpuSnowAerosolSnicarMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowAgingBatsMod` | verbatim | **prefixed** | `NoahmpGpuSnowAgingBatsMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowAgingSnicarMod` | verbatim | **prefixed** | `NoahmpGpuSnowAgingSnicarMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowAlbedoBatsMod` | verbatim | **prefixed** | `NoahmpGpuSnowAlbedoBatsMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowAlbedoClassMod` | verbatim | **prefixed** | `NoahmpGpuSnowAlbedoClassMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowAlbedoSnicarMod` | verbatim | **prefixed** | `NoahmpGpuSnowAlbedoSnicarMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowCoverGlacierMod` | verbatim | **prefixed** | `NoahmpGpuSnowCoverGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowCoverGroundAR25Mod` | verbatim | **prefixed** | `NoahmpGpuSnowCoverGroundAR25Mod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowCoverGroundNiu07Mod` | verbatim | **prefixed** | `NoahmpGpuSnowCoverGroundNiu07Mod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowfallBelowCanopyMod` | verbatim | **prefixed** | `NoahmpGpuSnowfallBelowCanopyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowFreshRadiusMod` | verbatim | **prefixed** | `NoahmpGpuSnowFreshRadiusMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowInputSnicarMod` | unchanged | **dropped** | — | excluded from the frozen CLASS-albedo GPU closure; upstream fallback owns SNICAR input |
| `SnowLayerCombineMod` | verbatim | **prefixed** | `NoahmpGpuSnowLayerCombineMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowLayerDivideMod` | verbatim | **prefixed** | `NoahmpGpuSnowLayerDivideMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowLayerWaterComboMod` | verbatim | **prefixed** | `NoahmpGpuSnowLayerWaterComboMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowpackCompactionAR24Mod` | verbatim | **prefixed** | `NoahmpGpuSnowpackCompactionAR24Mod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowpackCompactionMod` | verbatim | **prefixed** | `NoahmpGpuSnowpackCompactionMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowpackHydrologyGlacierMod` | verbatim | **prefixed** | `NoahmpGpuSnowpackHydrologyGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowpackHydrologyMod` | verbatim | **prefixed** | `NoahmpGpuSnowpackHydrologyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowRadiationSnicarMod` | verbatim | **prefixed** | `NoahmpGpuSnowRadiationSnicarMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowThermalPropertyMod` | verbatim | **prefixed** | `NoahmpGpuSnowThermalPropertyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowWaterMainGlacierMod` | verbatim | **prefixed** | `NoahmpGpuSnowWaterMainGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SnowWaterMainMod` | verbatim | **prefixed** | `NoahmpGpuSnowWaterMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilHydraulicPropertyMod` | verbatim | **prefixed** | `NoahmpGpuSoilHydraulicPropertyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilMoistureSolverMod` | verbatim | **prefixed** | `NoahmpGpuSoilMoistureSolverMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilSnowTemperatureMainMod` | verbatim | **prefixed** | `NoahmpGpuSoilSnowTemperatureMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilSnowTemperatureSolverMod` | verbatim | **prefixed** | `NoahmpGpuSoilSnowTemperatureSolverMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilSnowThermalDiffusionMod` | verbatim | **prefixed** | `NoahmpGpuSoilSnowThermalDiffusionMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilSnowWaterPhaseChangeMod` | verbatim | **prefixed** | `NoahmpGpuSoilSnowWaterPhaseChangeMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilThermalPropertyMod` | verbatim | **prefixed** | `NoahmpGpuSoilThermalPropertyMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilWaterDiffusionRichardsMod` | verbatim | **prefixed** | `NoahmpGpuSoilWaterDiffusionRichardsMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilWaterInfilGreenAmptMod` | verbatim | **prefixed** | `NoahmpGpuSoilWaterInfilGreenAmptMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilWaterInfilPhilipMod` | verbatim | **prefixed** | `NoahmpGpuSoilWaterInfilPhilipMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilWaterInfilSmithParlangeMod` | verbatim | **prefixed** | `NoahmpGpuSoilWaterInfilSmithParlangeMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilWaterMainMod` | verbatim | **prefixed** | `NoahmpGpuSoilWaterMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilWaterSupercoolKoren99Mod` | verbatim | **prefixed** | `NoahmpGpuSoilWaterSupercoolKoren99Mod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilWaterSupercoolNiu06Mod` | verbatim | **prefixed** | `NoahmpGpuSoilWaterSupercoolNiu06Mod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SoilWaterTranspirationMod` | verbatim | **prefixed** | `NoahmpGpuSoilWaterTranspirationMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceAlbedoGlacierMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceAlbedoGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceAlbedoMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceAlbedoMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceEmissivityGlacierMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceEmissivityGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceEmissivityMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceEmissivityMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceEnergyFluxBareGroundMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceEnergyFluxBareGroundMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceEnergyFluxGlacierMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceEnergyFluxGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceEnergyFluxVegetatedMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceEnergyFluxVegetatedMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceRadiationGlacierMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceRadiationGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `SurfaceRadiationMod` | verbatim | **prefixed** | `NoahmpGpuSurfaceRadiationMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `TileDrainageEquiDepthMod` | unchanged | **prefixed** | `NoahmpGpuTileDrainageEquiDepthMod` | imports NoahmpVarType and is referenced from the generated module graph |
| `TileDrainageHooghoudtMod` | verbatim | **prefixed** | `NoahmpGpuTileDrainageHooghoudtMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `TileDrainageSimpleMod` | verbatim | **prefixed** | `NoahmpGpuTileDrainageSimpleMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `VaporPressureSaturationMod` | verbatim | **prefixed** | `NoahmpGpuVaporPressureSaturationMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `WaterMainGlacierMod` | verbatim | **prefixed** | `NoahmpGpuWaterMainGlacierMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `WaterMainMod` | verbatim | **prefixed** | `NoahmpGpuWaterMainMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `WaterTableDepthSearchMod` | verbatim | **prefixed** | `NoahmpGpuWaterTableDepthSearchMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `WaterTableEquilibriumMod` | verbatim | **prefixed** | `NoahmpGpuWaterTableEquilibriumMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `WaterVarInitMod` | verbatim | **prefixed** | `NoahmpGpuWaterVarInitMod` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `WaterVarInTransferMod` | use_rebase | **prefixed** | `NoahmpGpuWaterVarInTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `WaterVarOutTransferMod` | use_rebase | **prefixed** | `NoahmpGpuWaterVarOutTransferMod` | use_rebase file carries the generated GPU port and must remain namespace-isolated |
| `WaterVarType` | verbatim | **prefixed** | `NoahmpGpuWaterVarType` | verbatim file carries the generated GPU port and must remain namespace-isolated |
| `WetlandWaterZhang22Mod` | verbatim | **prefixed** | `NoahmpGpuWetlandWaterZhang22Mod` | verbatim file carries the generated GPU port and must remain namespace-isolated |

The 19 `unchanged` decisions deserve emphasis. Three are shared (`Machine`, `ConstantDefineMod`, `NoahmpIOVarType`); five are dropped (`ErrorHandleMod`, `GroundWaterMmfMod`, `NoahmpGroundwaterInitMod`, `NoahmpReadNamelistMod`, `SnowInputSnicarMod`); eleven are prefixed. Four ledger-`unchanged` HRLDAS files—`NoahmpIOVarInitMod`, `NoahmpReadTableMod`, `NoahmpSnowInitMod`, and `NoahmpInitMainMod`—are unchanged relative to their transplant provenance but are not byte-identical to the WRF-driver counterparts, so sharing them would change the accepted GPU behavior.

### Rewrite-count reconciliation

An independent parse of `s9wrfdrv_tree` finds 936 total active `use` statements, of which 923 target one of its 167 local modules—the exact all-module local-import count stated by W3 architecture. Of those 923, 304 target the deliberately shared `Machine`, `ConstantDefineMod`, or `NoahmpIOVarType`; one targets a dropped module in a file that is itself dropped. Therefore `923 - 304 - 1 = 618` active tree imports require renaming. W3's 874/1,188 price assumed uniformly prefixing its conservative 157-module set; it was an estimate before these per-module shared/drop decisions, not an implementation invariant.

## 3. Namespace audit and negative control

`audit_namespace.py` independently reparses the source input, the generated tree, the upstream four-directory union, the WRF build inventory, both harnesses, the generator manifest, and the disposition table. Its final positive-control output is:

```text
NAMESPACE_AUDIT_INPUT_MODULES=167
NAMESPACE_AUDIT_OUTPUT_MODULES=159
NAMESPACE_AUDIT_RAW_INPUT_COLLISIONS=159
NAMESPACE_AUDIT_WRF_BUILD_MODULES=160
NAMESPACE_AUDIT_WRF_INPUT_COLLISIONS=157
NAMESPACE_AUDIT_RAW_NOT_WRF=ErrorHandleMod,NoahmpReadNamelistMod
NAMESPACE_AUDIT_OUTPUT_COLLISIONS=0
NAMESPACE_AUDIT_DISPOSITION_ROWS=159
NAMESPACE_AUDIT_DISPOSITION_HISTOGRAM=dropped:5,prefixed:151,shared-from-upstream:3
NAMESPACE_AUDIT_SOURCE_CLASS_HISTOGRAM=reauthor:1,unchanged:19,use_rebase:11,verbatim:128
NAMESPACE_AUDIT_RENAMED_USE_SITES=741
NAMESPACE_AUDIT_UNRENAMED_USE_SITES=0
NAMESPACE_AUDIT_COMMENTS_CHECKED=10324
NAMESPACE_AUDIT_STRING_LITERALS_CHECKED=2748
NAMESPACE_AUDIT_PROTECTED_REWRITES=0
NAMESPACE_AUDIT_RESIDUAL_OLD_MODULE_CODE_TOKENS=0
NAMESPACE_AUDIT_SOA_ICOL_CAPTURES_EXPECTED=133
NAMESPACE_AUDIT_SOA_ICOL_CAPTURES_OUTPUT=133
NAMESPACE_AUDIT_IO_GRID_SITES_EXPECTED=285
NAMESPACE_AUDIT_IO_GRID_SITES_OUTPUT=285
NAMESPACE_AUDIT_DEAD_AOS_FORCING_EXPECTED=0
NAMESPACE_AUDIT_DEAD_AOS_FORCING_OUTPUT=0
NAMESPACE_AUDIT_DEAD_AOS_ENERGY_EXPECTED=0
NAMESPACE_AUDIT_DEAD_AOS_ENERGY_OUTPUT=0
NAMESPACE_AUDIT_DEAD_AOS_WATER_EXPECTED=0
NAMESPACE_AUDIT_DEAD_AOS_WATER_OUTPUT=0
NAMESPACE_AUDIT_DEAD_AOS_BIOCHEM_EXPECTED=0
NAMESPACE_AUDIT_DEAD_AOS_BIOCHEM_OUTPUT=0
NAMESPACE_AUDIT_CONFIG_EXPECTED=1
NAMESPACE_AUDIT_CONFIG_OUTPUT=1
NAMESPACE_AUDIT_SHARED_TYPES=NoahmpIOVarType::NoahmpIO_type
NAMESPACE_AUDIT_BASENAME_COLLISIONS=0
NAMESPACE_AUDIT_STATUS=PASS
```

The W2A/W3-1 expected values above are measured at runtime from `s9wrfdrv_tree`, not copied into the audit as acceptance constants. The 741 resolved renamed imports comprise 618 tree sites, 119 harness sites, and four sites in the generated C6 helper. Comment and literal validation compares protected-segment content and line identity; the exact-projection check additionally rejects any code change outside the approved definition/end/import edits and audited harness relocation.

The one negative control copied the generated artifacts under `/glade/derecho/scratch/fzhao/tmp/`, changed only `GpuAtmosForcingMod.F90:6` from `use NoahmpGpuVarType` to `use NoahmpVarType`, and reran the same audit. Its literal failure was:

```text
NAMESPACE_AUDIT_PROBLEM=tree/src/GpuAtmosForcingMod.F90:6: unrenamed use NoahmpVarType; expected NoahmpGpuVarType
NAMESPACE_AUDIT_PROBLEM=renamed USE sites=740, manifest expected=741
NAMESPACE_AUDIT_PROBLEM=phys/noahmp/src/GpuAtmosForcingMod.F90:6: source differs outside the exact module/end/use namespace projection
NAMESPACE_AUDIT_PROBLEM=phys/noahmp/src/GpuAtmosForcingMod.F90:6: residual old module code token NoahmpVarType
NAMESPACE_AUDIT_STATUS=FAIL
NAMESPACE_NEGATIVE_CONTROL_EXIT=1
```

The full positive and negative transcripts are `s9gpu_audit.log` and `s9gpu_negative_control.log`.

## 4. Forced mixed-flavor archive and final link

`namespace_link_test/run_link_test.sh` loads the production compiler environment and uses the exact required GPU flag string. It compiles canonical upstream `CheckNanMod`, generated `NoahmpGpuCheckNanMod`, and one user of each flavor; puts both flavor implementations and both users into one `libwrflib.a`; displays its global definitions; then performs and runs the final link. The verbatim transcript is:

```text
The following modules were not unloaded:
  (Use "module --force purge" to unload all):

  1) ncarenv/25.10
NAMESPACE_LINK_SCRATCH=/glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC
+ /glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/bin/nvfortran -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel -Mpreprocess -Mextend -Kieee -module /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -c /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/upstream/noahmp/utility/Machine.F90 -o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/Machine.o
+ /glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/bin/nvfortran -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel -Mpreprocess -Mextend -Kieee -I/glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -module /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -c /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_port/upstream/noahmp/utility/CheckNanMod.F90 -o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/UpstreamCheckNanMod.o
+ /glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/bin/nvfortran -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel -Mpreprocess -Mextend -Kieee -I/glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -module /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -c /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/s9gpu_tree/phys/noahmp/utility/GpuCheckNanMod.F90 -o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/GpuCheckNanMod.o
+ /glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/bin/nvfortran -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel -Mpreprocess -Mextend -Kieee -I/glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -module /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -c /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/namespace_link_test/UpstreamUser.F90 -o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/UpstreamUser.o
+ /glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/bin/nvfortran -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel -Mpreprocess -Mextend -Kieee -I/glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -module /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -c /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/namespace_link_test/GpuUser.F90 -o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/GpuUser.o
+ /glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/bin/nvfortran -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel -Mpreprocess -Mextend -Kieee -I/glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -module /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/mod -c /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/namespace_link_test/MainBoth.F90 -o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/MainBoth.o
+ ar ru /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/libwrflib.a /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/Machine.o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/UpstreamCheckNanMod.o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/GpuCheckNanMod.o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/UpstreamUser.o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/GpuUser.o
ar: creating /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/libwrflib.a
+ nm -g --defined-only /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/libwrflib.a

Machine.o:
0000000000000000 T machine_

UpstreamCheckNanMod.o:
0000000000000000 T checknanmod_
0000000000000040 T checknanmod_checkrealnan_

GpuCheckNanMod.o:
0000000000000000 T noahmpgpuchecknanmod_
0000000000000040 T noahmpgpuchecknanmod_checkrealnan_

UpstreamUser.o:
0000000000000000 T namespacelinkupstreamuser_
0000000000000040 T namespacelinkupstreamuser_namespaceupstreamentry_

GpuUser.o:
0000000000000000 T namespacelinkgpuuser_
0000000000000040 T namespacelinkgpuuser_namespacegpuentry_
+ /glade/u/apps/casper/24.12/spack/opt/spack/nvhpc/25.9/gcc/12.4.0/luur/Linux_x86_64/25.9/compilers/bin/nvfortran -acc=gpu -gpu=cuda12.9,cc70,lineinfo,mem:managed,ptxinfo,nofma,noflushz -Minfo=accel /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/MainBoth.o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/libwrflib.a -o /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/namespace_link.exe
+ /glade/derecho/scratch/fzhao/tmp/w3-2-link.livsvC/namespace_link.exe
NAMESPACE_LINK_RUNTIME=PASS
+ set +x
NAMESPACE_LINK_STATUS=PASS
```

The leading `+` is Bash `set -x` output; the commands and output above are otherwise literal from `s9gpu_link_test.log`. Unlike a compile/archive-only probe, this reaches and runs the executable.

## 5. Generator default and diff proof

The generator parameter defaults to the old unprefixed form. This was tested into fresh scratch destinations, including the untouched harness copy:

```text
$ python generate_s9gpu_namespace.py --output-tree /glade/derecho/scratch/fzhao/tmp/w3_2_default_final_tree --project-output /glade/derecho/scratch/fzhao/tmp/w3_2_default_final_project --manifest /glade/derecho/scratch/fzhao/tmp/w3_2_default_final_manifest.json --disposition /glade/derecho/scratch/fzhao/tmp/w3_2_default_final_disposition.tsv
S9GPU_NAMESPACE_PREFIX=
S9GPU_NAMESPACE_INPUT_MODULES=167
S9GPU_NAMESPACE_PREFIXED_MODULES=0
S9GPU_NAMESPACE_SHARED_MODULES=0
S9GPU_NAMESPACE_DROPPED_MODULES=0
S9GPU_NAMESPACE_MODULE_REWRITES=0
S9GPU_NAMESPACE_END_MODULE_REWRITES=0
S9GPU_NAMESPACE_TREE_USE_REWRITES=0
S9GPU_NAMESPACE_PROJECT_USE_REWRITES=0
S9GPU_NAMESPACE_HELPER_USE_SITES=0
S9GPU_NAMESPACE_COLLISION_ROWS=159
S9GPU_NAMESPACE_COMMENTS_CHECKED=0
S9GPU_NAMESPACE_STRING_LITERALS_CHECKED=0
S9GPU_NAMESPACE_PROTECTED_REWRITES=0
S9GPU_NAMESPACE_STATUS=PASS
$ diff -qr s9wrfdrv_tree /glade/derecho/scratch/fzhao/tmp/w3_2_default_final_tree
S9GPU_DEFAULT_TREE_DIFF_EXIT=0
$ diff -qr c0b_project_wrf /glade/derecho/scratch/fzhao/tmp/w3_2_default_final_project
S9GPU_DEFAULT_PROJECT_DIFF_EXIT=0
S9GPU_DEFAULT_SOURCE_FILES=192
S9GPU_DEFAULT_DEFAULT_FILES=192
```

The complete generator addition is recorded as unified diff `w3_2_generator.diff` (`/dev/null` to `generate_s9gpu_namespace.py`, 1,048 lines). `s9gpu_namespace_manifest.json` records every emitted old/new module and path, its source/output SHA-256 and definition/end/import rewrites, every harness file containing rewritten imports, protected-segment totals, CMake edits, and the C6 relocation invariant. No generated source was hand-edited.

## 6. Build, warning comparison, and PBS execution

`build_s9gpu.sh` and `run_s9gpu.pbs` are copies of the S9WRFDRV scripts with only the allowed tree, project, build directory, results/output names, job name, and tag substitutions. Their unified diffs contain no other change. The build retained the exact flag string, `CMAKE_BUILD_PARALLEL_LEVEL=1`, module loads, and all required paths/settings. It ended:

```text
[100%] Linking Fortran executable noahmp_c6_gpu
[100%] Built target noahmp_c6_gpu
S9GPU_EXECUTABLE=/glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_standalone/soa_c10/.build_s9gpu/noahmp_c6_gpu
S9GPU_BUILD_STATUS=PASS
```

Warning comparison, by distinct `NVFORTRAN-W` class:

```text
$ rg -o 'NVFORTRAN-W-[0-9]+' s9wrfdrv_build.log | sort | uniq -c
      1 NVFORTRAN-W-0016
$ rg -o 'NVFORTRAN-W-[0-9]+' s9gpu_build.log | sort | uniq -c
      1 NVFORTRAN-W-0016
S9GPU_WARNING_BASELINE_CLASSES=NVFORTRAN-W-0016:1
S9GPU_WARNING_CLASSES=NVFORTRAN-W-0016:1
S9GPU_WARNING_NEW_CLASSES=NONE
S9GPU_WARNING_COUNT_CHANGE=0
```

There is one identifier-truncation warning in each build, at the corresponding resistance-ground-evaporation-glacier source. The anticipated increase did **not** occur: this compiler-generated identifier derives from the absolute source path, and the necessary short collision-free `Gpu*` basename offsets the longer directory/module namespace. Longer natural names were tested and caused `fort2` to terminate with SIGSEGV, so retaining them merely to produce more warnings was not viable. No different warning class appeared.

PBS submission and result:

```text
$ /opt/pbs/bin/qsub run_s9gpu.pbs
5824997.casper-pbs
S9GPU_BITIDENTICAL_MD5=d6d92ffb318070873bbe224f5bc9fe5c
S9GPU_BITIDENTICAL_BASELINE_MD5=d6d92ffb318070873bbe224f5bc9fe5c
S9GPU_BITIDENTICAL_STATUS=PASS
```

The run used `--columns 4096 --steps 30 --warmup-steps 3 --scenario mixed --stage 4`, the fixed baseline and MD5, `cmp`, and `../gpu_bind_pbs.sh` through the unchanged copied logic. The result CSV MD5 is `d6d92ffb318070873bbe224f5bc9fe5c`, and `exactness_s9gpu.cmp.log` is zero bytes.

## 7. Files created or changed

No pre-existing source, generator output, build script, PBS script, tracked WRF source, or file under `diagnostics/noahmp_port/` was modified, renamed, moved, or deleted. Task-authored artifacts in `soa_c10/` are:

- Implementation/audit: `generate_s9gpu_namespace.py`, `audit_namespace.py`, `w3_2_generator.diff`, `s9gpu_namespace_manifest.json`, `s9gpu_disposition.tsv`, and this `W3_2_NAMESPACE_RESULTS.md`.
- Generated projections: `s9gpu_tree/` (184 regular files) and `c0b_project_gpu/` (99 regular files). The manifest enumerates and hashes every emitted module source and every harness file changed by import rewriting; the remaining files are byte-copied support inputs.
- Link probe: `namespace_link_test/UpstreamUser.F90`, `namespace_link_test/GpuUser.F90`, `namespace_link_test/MainBoth.F90`, and `namespace_link_test/run_link_test.sh`.
- Build/run drivers: `build_s9gpu.sh` and `run_s9gpu.pbs`.
- Evidence: `s9gpu_generation.log`, `s9gpu_audit.log`, `s9gpu_negative_control.log`, `s9gpu_link_test.log`, `s9gpu_default_reproduction.log`, `s9gpu_warning_comparison.log`, `s9gpu_build.log`, and `noahmp_s9gpu_namespace.o5824997`.
- Build/run products: `.build_s9gpu/` (755 regular files) and `s9gpu_results/5824997.casper-pbs/` (`exactness_s9gpu.csv`, `exactness_s9gpu.log`, and the zero-byte `exactness_s9gpu.cmp.log`).
- Python bytecode created by verification/import: `__pycache__/generate_s9gpu_namespace.cpython-311.pyc` and `__pycache__/audit_namespace.cpython-311.pyc`.

Scratch experiments and controls were kept, per the no-delete rule. The exact top-level scratch entries created are:

```text
w3_2_default_final_disposition.tsv
w3_2_default_final_manifest.json
w3_2_default_final_project/
w3_2_default_final_tree/
w3_2_exact_build_q/
w3_2_exact_build_y/
w3_2_exact_build_z/
w3_2_exact_disposition.tsv
w3_2_exact_disposition_q.tsv
w3_2_exact_disposition_y.tsv
w3_2_exact_disposition_z.tsv
w3_2_exact_driver_generator.o
w3_2_exact_driver_short.o
w3_2_exact_manifest.json
w3_2_exact_manifest_q.json
w3_2_exact_manifest_y.json
w3_2_exact_manifest_z.json
w3_2_exact_project/
w3_2_exact_project_q/
w3_2_exact_project_y/
w3_2_exact_project_z/
w3_2_exact_qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq/
w3_2_exact_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx/
w3_2_exact_yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy/
w3_2_exact_zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz/
w3-2-generator-test.KpIA5V/
w3-2-link.livsvC/
w3_2_negative_disposition.tsv
w3_2_negative_manifest.json
w3_2_negative_project/
w3_2_negative_tree/
```

These are all under `/glade/derecho/scratch/fzhao/tmp/`. The final/default/negative-control roots are named explicitly in their saved logs; the `w3_2_exact_*` roots are compiler-path diagnosis attempts and are not consumed by any deliverable. Directory contents are generated copies, compiler objects/modules, or CMake products corresponding to the named root rather than additional authored sources.

## 8. Findings, framing corrections, and remaining scope

- The requested four-directory collision audit has 159 rows, not 157. The difference is exactly `ErrorHandleMod` plus HRLDAS-only `NoahmpReadNamelistMod`; W3-0's 157 remains correct for WRF's actual object list.
- Ledger class `unchanged` is a transplant classification, not proof of byte identity against every upstream driver flavor. Four such HRLDAS files differ from their WRF counterparts and therefore remain prefixed.
- Prefixing did not increase `NVFORTRAN-W-0016`: short source basenames were required to avoid an NVHPC 25.9 compiler crash, and the path-derived warning count stayed 1 versus 1. No other warning class appeared.
- The referenced standalone W3-1 report was not present in `soa_c10/` or `diagnostics/noahmp_port/`; the available `w3_generator.diff`, W3-1 audit/build/job logs, generated trees, and passing job `5824630` supplied the required precedent and baseline.
- This task verifies the complete generated standalone flavor, its real final executable, and a representative same-archive upstream/GPU final link. A full top-level WRF build and execution of every fallback capability remain W5/W7 integration scope; no such result is claimed here.

All verification requested for W3-2 itself completed successfully; there is no unverified acceptance criterion.
