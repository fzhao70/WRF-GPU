| ID | file (relative to noahmp/) | line | loop label | variable | cap (name and value) | exit condition / bound selection (verbatim) |
|---|---|---:|---|---|---|---|
| 1 | src/SurfaceEnergyFluxVegetatedMod.F90 | 218 | loop1 | IndIter | NumIterC; 20 trips | `if ( LastIter == 1 ) then` |
| 2 | src/SurfaceEnergyFluxVegetatedMod.F90 | 342 | loop2 | IndIter | NumIterG; 5 trips | `none (fixed trip count)` |
| 3 | src/SurfaceEnergyFluxBareGroundMod.F90 | 121 | loop3 | IndIter | NumIter; 5 trips | `none (fixed trip count)` |
| 4 | src/SurfaceEnergyFluxGlacierMod.F90 | 123 | loop3 | IndIter | NumIter; 5 trips | `none (fixed trip count)` |
| 5 | src/WaterTableEquilibriumMod.F90 | 62 | unlabelled fine-layer search | IndSoil | NumSoilFineLy; 100 trips | `if ( abs(WatDeficitFine-WatDeficitCoarse) <= 0.01 ) then` |
| 6 | src/TileDrainageEquiDepthMod.F90 | 47 | unlabelled series | LoopInd | literal 1:45:2 (23 trips); 23 trips | `if ( DrainFacTmp < 1.0e-6 ) then` |
| 7 | src/SoilWaterSupercoolKoren99Mod.F90 | 83 | 1001 → 1002 (GOTO) | NumIter | literal 10; 10 trips | `if ( .not. ((NumIter < 10) .and. (IndCnt == 0)) ) goto 1002` |
| 8 | src/RunoffSurfaceDynamicVicMod.F90 | 144 | upper 1 | IndIter | NumIter=20 (assigned literal); 20 trips | `if ( (abs(DepthYTmp-DepthYPrev) <= Error) .or. (IndIter == NumIter) ) then` |
| 9 | src/RunoffSurfaceDynamicVicMod.F90 | 169 | upper 2 | IndIter | NumIter=20 (assigned literal); 20 trips | `if ( (abs(DepthYTmp-DepthYPrev) <= Error) .or. (IndIter == NumIter) ) then` |
| 10 | src/RunoffSurfaceDynamicVicMod.F90 | 181 | upper 3_0 | IndIter | NumIter=20 (assigned literal); 20 trips | `if ( (abs(DepthYTmp-DepthYPrev) <= Error) .or. (IndIter == NumIter) ) then` |
| 11 | src/RunoffSurfaceDynamicVicMod.F90 | 193 | upper 3 | IndIter | NumIter=20 (assigned literal); 20 trips | `if ( (abs(DepthYTmp-DepthYPrev) <= Error) .or. (IndIter == NumIter) ) then` |
| 12 | src/RunoffSurfaceDynamicVicMod.F90 | 222 | lower 1 | IndIter | NumIter=20 (assigned literal); 20 trips | `if ( (abs(DepthYTmp-DepthYPrev) <= Error) .or. (IndIter == NumIter) ) then` |
| 13 | src/RunoffSurfaceDynamicVicMod.F90 | 237 | lower 2 | IndIter | NumIter=20 (assigned literal); 20 trips | `if ( (abs(DepthYTmp-DepthYPrev) <= Error) .or. (IndIter == NumIter) ) then` |
| 14 | src/RunoffSurfaceDynamicVicMod.F90 | 248 | lower 3_0 | IndIter | NumIter=20 (assigned literal); 20 trips | `if ( (abs(RunoffSatExcTmp+(InfilSfcMax*TimeStep)-WaterInSoilSfc) <= Error) .or. (IndIter == NumIter) ) then` |
| 15 | src/RunoffSurfaceDynamicVicMod.F90 | 262 | lower 3 | IndIter | NumIter=20 (assigned literal); 20 trips | `if ( (abs(DepthYTmp-DepthYPrev) <= Error) .or. (IndIter == NumIter) ) then` |
| 16 | drivers/hrldas/NoahmpGroundwaterInitMod.F90 | 219 | deep moisture Newton | ITER | literal 100; 100 trips | `if ( abs(DX) < 1.0e-6 ) exit` |
| 17 | drivers/hrldas/NoahmpGroundwaterInitMod.F90 | 307 | EquilibriumSoilMoisture Newton | ITER | literal 100; 100 trips | `if ( abs(DX) < 1.0e-6 ) exit` |
| 18 | src/SnowRadiationSnicarMod.F90 | 674 | flg_dover retry state machine | flg_dover / err_idx | derived 4+2*20=44 (literal err_idx limit); 44 trips | `else` |
| 19 | src/SoilWaterMainMod.F90 | 171 | soil-water substeps | IndIter | NumIterSoilWat=3 or 6 (literal 3*2); 6 trips | `none; bound selection: if ( (InfilRateSfc*SoilTimeStep) > (ThicknessSnowSoilLayer(1)*SoilMoistureSat(1)) ) then` |

SNICAR early-exit condition is the literal `else` at line 1255, setting `flg_dover = 0` at 1256 after the preceding retry-state tests. Its cap branch is `elseif((trip == 1).and.(flg_dover == 4).and.(err_idx >= 20)) then` at line 1242. Adding-doubling sets `flg_dover = 0` unconditionally at line 1574.

Canopy `LastIter` is set by `if ( (IndIter >= 5) .and. (abs(TemperatureCanChg) <= 0.01) .and. (LastIter == 0) ) then`; the exit occurs on the next pass.
The strict named-bound, early-exit set is canopy, the fine-layer water-table search, and eight Dynamic VIC loops (whose bound is a local literal assignment, not a Fortran PARAMETER). Literal-bound Koren, drainage, and initialization loops are included to avoid missing bounded solvers. SNICAR and soil-water substeps extend the scan to bounded WHILE/GOTO and forcing-dependent bounds. Rows 2–4 are fixed-count controls and are counted but need no forcing edits.

Explicit exclusions:

- `SurfaceEnergyFluxVegetatedMod.F90:342` (5), `SurfaceEnergyFluxBareGroundMod.F90:121` (5), `SurfaceEnergyFluxGlacierMod.F90:123` (5): excluded from *variable-count* solver set; fixed-count controls above.
- `drivers/hrldas/NoahmpGroundwaterInitMod.F90:98`: fixed 500-pass NITER loop with no early EXIT/GOTO; its body is gated by NCOUNT, so fixed trip count does not imply fixed arithmetic. This initialization module is not linked.
- `SnowRadiationSnicarMod.F90:1349`: fixed ngmax=8 Gaussian quadrature loop, no convergence exit.
- `ResistanceCanopyStomataBallBerryMod.F90:128`: NumIter=3, no early exit. Jarvis has no iterative loop.
- `SoilWaterDiffusionRichardsMod` and `SoilMoistureSolverMod`: layer sweeps/direct tridiagonal solve, no convergence exits. No additional SoilMoisture solver files supply a convergence loop.
- `SoilSnowTemperatureSolverMod`, `SoilSnowTemperatureMainMod`, and glacier temperature counterparts: direct layer sweeps, no convergence exit.
- `SnowWaterMainMod` and `SnowWaterMainGlacierMod`: layer traversals, no convergence exit. `SnowLayerCombineMod:201` exits at line 265 when only one snow layer remains; runtime snow-layer merge traversal, not a constant-cap iterative solve.
- `GroundWaterTopModelMod:109`, `RunoffSurfaceBatsMod:49`, `ShallowWaterTableMmfMod:59`, `TileDrainageHooghoudtMod:158`: searches/integrations over runtime NumSoilLayer, not compile-time solver caps. Disabling their exits would change selected layers or permit invalid indexing.
- `drivers/hrldas/GroundWaterMmfMod` loops at 420, 440, 482, 529, 561, 567 and `NoahmpGroundwaterInitMod:239`: runtime layer traversals with early exits, not capped convergence solves. Both modules are absent from this harness's CMake source list; the two literal-100 initialization solvers remain catalogued but cannot execute here.
- `IrrigationInfiltrationHydrology*` is absent from this tree. Every existing `Irrigation*.F90` was inspected: layer loops in IrrigationTrigger have no convergence exits; no other bounded iterative solve was found.
- All remaining dimension/band/grid/table loops and fixed-work loops have no solver convergence exit; each DO statement and exclusion is listed in `loops_inventory.csv`. `all_loops_scan.txt`, `early_exits_scan.txt`, and `returns_cycles_scan.txt` preserve the raw searches. No loop-contained RETURN termination was found outside the exits catalogued above.

Forcing edits preserve the original convergence branch assignments while suppressing exits. VIC retains its final-cap jump so existing control flow and required assignments remain defined. Koren retains its cap test and convergence flag updates. Soil-water substeps are set to six before TimeStepFine is calculated. SNICAR repeats at most 44 times in the forced build; its normal retry-state transitions are preserved and a zero continuation flag is reset to one on entry to the next forced pass. Initialization edits are present in the source copies but are not linked into any arm.
