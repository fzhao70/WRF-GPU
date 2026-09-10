# N1 — solver iteration cost probe

## 1. Verdict

The measured warm ITERATION CEILING statistic is C = median(t_forced)/median(t_base) = **1.359259**, covering **0.195675 (19.57%)** of the incremental 2.836× gap via (C−1)/1.836. Mixed gives **C = 1.325278**, covering **0.177167 (17.72%)**. These cap probes quantify part of the required slowdown under the tested forcing; neither reaches 2.836×. A universal maximum slowdown for ANY forcing is **not established**: compile-time caps bound individual invocation counts, but forcing can change solver activation, calls per column-step, branches within iterations, and the numerical trajectory after forced iterations. Fifteen catalog entries are inactive in both scenarios. Thus the measured cap effect does not explain the full gap in these fixtures, while its ability to explain the full WRF gap under arbitrary forcing remains undetermined. The probe includes the forcing-dependent three/six soil-water substeps as well as convergence-exit loops.

## 2. Provenance and equivalence gates

Node: **casper36**. PBS job: **5871561.casper-pbs**. GPU identification:

```
GPU 0: Tesla V100-SXM2-32GB (UUID: GPU-efb5a3ed-ee22-000a-8b82-26cb723575ce)
```

The submitted job requested account WYOM0247, queue casper, one node with ncpus=4, mpiprocs=1, one v100_32gb GPU, mem=100GB, walltime=03:00:00. It checks hostname before proceeding and aborts on casper25. OMP_NUM_THREADS=1, one process, no GPU kernels in the CPU oracle. Both scenarios use columns=131072, steps=30, output=/dev/null, seven repeats interleaving base, t_base, t_forced within each repeat/scenario. All timings are from this one job/node.

SHA256 (all three distinct):

```
40844836e25f83b28eeff91dd1dbe56448b1ceb805ea7ab4f9275e485e197f62  /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_n1_iterations/.build_base/noahmp_oracle
49711eac60c2e03ea810f383c64c55aa3cd958c087e065a350b361a1babb2ded  /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_n1_iterations/.build_t_base/noahmp_oracle
703b0e26c803b3e1b2fb19eecdd592d4fe4a83a7fea86ea10a61b7b42aa32635  /glade/derecho/scratch/fzhao/WRF-GPU/WRFV4.8.0/diagnostics/noahmp_n1_iterations/.build_t_forced/noahmp_oracle
```

Executed comparison gates, columns=4096, steps=5, scenario=warm:

```
G-COPY:             cmp base.csv orig.csv       => exit 0; stdout/stderr: <empty>
G-NONINTERFERENCE:  cmp base.csv count_gate.csv => exit 0; stdout/stderr: <empty>
t_base-vs-base:     cmp base.csv t_base.csv     => exit 0; stdout/stderr: <empty>
diff -r original/.work/noahmp tree_base/noahmp  => exit 0; stdout/stderr: <empty>
```

Actual empty outputs are retained in g_copy_cmp.log, g_noninterference_cmp.log, t_base_cmp.log, tree_base_diff.log, and tree_base_diff_final.log. Gate-run status is in gates_copy.log and gates_count.log. Original binary ran from its own parameter directory and wrote only orig.csv and its log inside the authorized directory. The generated/capability directory was additionally copied because the supplied CMakeLists requires it.

Build exception: three single-core login-node compile attempts were killed by signal 9 at StandaloneCapabilityTestMod.F90; the account memory cgroup reported three OOM kills and a 30 GiB limit. Its source and effective compiler/flags matched the original. Imported noahmpiovartype.mod and standalonecapabilitymod.mod matched byte-for-byte after removing compiler timestamps (empty module_compare_*.diff). The original self-test object and module were copied to cached_selftest/ and linked identically into every arm; all physics and other harness sources compiled locally. This self-test is not invoked by the measurement commands. No compiler or optimization flags changed. cached_selftest/provenance.txt records hashes; build_base.log and build_base_retry1/2.log retain all failures. Thus the requested all-local rebuild required one cached, unchanged harness-object exception.

build_verification.log checks all five arms' compiler/options and symbol tables: counting symbols are present only in count and t_forced_count. The timing arms contain no counting instrumentation. All builds use --parallel 1. build_arm.sh is the supplied build script with local path/arm/extra-CMake-argument adaptation and an in-folder TMPDIR.

## 3. Forcing took effect

**PASS: all 921,600 recorded solver invocations equal their cap**, across warm and mixed, 4096 columns × 30 steps each. Warm has 491,520 invocations; mixed has 430,080. Cap forcing reaches canopy=20, vegetated ground=5, bare ground=5, and soil-water substeps=6. Every active loop has exactly one invocation per active column-step in these runs. No mismatch was found. Inactive entries have no dynamic proof; their zeros are not presented as successful exercise of their branches.

```
warm loop=1 cap=20 invocations=122880 active_column_steps=122880 mismatches=0
warm loop=2 cap=5 invocations=122880 active_column_steps=122880 mismatches=0
warm loop=3 cap=5 invocations=122880 active_column_steps=122880 mismatches=0
warm loop=4 cap=5 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=5 cap=100 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=6 cap=23 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=7 cap=10 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=8 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=9 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=10 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=11 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=12 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=13 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=14 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=15 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=16 cap=100 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=17 cap=100 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=18 cap=44 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
warm loop=19 cap=6 invocations=122880 active_column_steps=122880 mismatches=0
mixed loop=1 cap=20 invocations=92160 active_column_steps=92160 mismatches=0
mixed loop=2 cap=5 invocations=92160 active_column_steps=92160 mismatches=0
mixed loop=3 cap=5 invocations=122880 active_column_steps=122880 mismatches=0
mixed loop=4 cap=5 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=5 cap=100 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=6 cap=23 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=7 cap=10 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=8 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=9 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=10 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=11 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=12 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=13 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=14 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=15 cap=20 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=16 cap=100 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=17 cap=100 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=18 cap=44 invocations=0 active_column_steps=0 mismatches=0 (INACTIVE: not dynamically exercised)
mixed loop=19 cap=6 invocations=122880 active_column_steps=122880 mismatches=0
PASS: every recorded invocation equals its cap; inactive loops have no dynamic proof.
```

Counts come from calls on each actually executed iteration, with consecutive-count checks, per-column ordinal set in NoahmpDriverMain, and explicit timestep set in the harness. New invocation starts at count=1. iter_counts accumulates totals per loop and flattened column-step; events retain each invocation separately. CSV rows are loop_id,step,column,count, with one row per active invocation. Inactive entries have zero activity (missing rows). Count output is emitted only after model stepping, and counting binaries are never used for timing.

## 4. Solver-loop audit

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


## 5. Actual iteration distributions

Statistics use active column-steps only. Counts are total executed iterations per loop per column-step; invocation statistics are also preserved in count_statistics.json. p95 is nearest-rank. Histograms are sparse: every unlisted integer bin has frequency zero. Inactive loops have no mean/percentiles and fraction-at-cap is undefined, not zero. A solver can be invoked more than once per column-step; cap proofs apply to each invocation.

| Scenario | ID | Active column-steps | Invocations | Mean | Median | p95 | Max | Count at cap | Fraction at cap | Full histogram (iterations: column-steps) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| warm | 1 | 122880 | 122880 | 12.3346 | 12 | 16 | 20 | 1591 | 0.0129476 | 6: 5681, 7: 673, 8: 922, 9: 537, 10: 9821, 11: 23735, 12: 24475, 13: 30839, 14: 3945, 15: 12083, 16: 6658, 18: 541, 19: 1379, 20: 1591 |
| warm | 2 | 122880 | 122880 | 5 | 5 | 5 | 5 | 122880 | 1 | 5: 122880 |
| warm | 3 | 122880 | 122880 | 5 | 5 | 5 | 5 | 122880 | 1 | 5: 122880 |
| warm | 4 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 5 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 6 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 7 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 8 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 9 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 10 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 11 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 12 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 13 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 14 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 15 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 16 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 17 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 18 | 0 | 0 | — | — | — | — | 0 | — | empty |
| warm | 19 | 122880 | 122880 | 3 | 3 | 3 | 3 | 0 | 0 | 3: 122880 |
| mixed | 1 | 92160 | 92160 | 11.6054 | 12 | 16 | 20 | 2253 | 0.0244466 | 6: 17451, 7: 3778, 8: 722, 9: 578, 10: 4198, 11: 9701, 12: 11297, 13: 13793, 14: 10686, 15: 15336, 16: 1897, 17: 41, 18: 43, 19: 386, 20: 2253 |
| mixed | 2 | 92160 | 92160 | 5 | 5 | 5 | 5 | 92160 | 1 | 5: 92160 |
| mixed | 3 | 122880 | 122880 | 5 | 5 | 5 | 5 | 122880 | 1 | 5: 122880 |
| mixed | 4 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 5 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 6 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 7 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 8 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 9 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 10 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 11 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 12 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 13 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 14 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 15 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 16 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 17 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 18 | 0 | 0 | — | — | — | — | 0 | — | empty |
| mixed | 19 | 122880 | 122880 | 3 | 3 | 3 | 3 | 0 | 0 | 3: 122880 |


## 6. Timings

Metric: NOAHMP_ORACLE_DRIVER_SECONDS / (131072×30) × 10^6. Each row summarizes seven observations. Spread is (max−min)/median. Raw seconds and all 42 converted values are in timing_statistics.json and the per-run logs in results_5871561.casper-pbs.

| Arm | Scenario | Median us/column-step | Min | Max | Spread (max−min)/median |
|---|---|---:|---:|---:|---:|
| base | warm | 18.123087 | 17.858678 | 18.539629 | 3.76% |
| t_base | warm | 18.030767 | 17.760832 | 18.435082 | 3.74% |
| t_forced | warm | 24.508485 | 24.080280 | 25.019190 | 3.83% |
| base | mixed | 17.794217 | 17.493667 | 18.290401 | 4.48% |
| t_base | mixed | 17.722106 | 17.403727 | 17.950801 | 3.09% |
| t_forced | mixed | 23.486721 | 23.163590 | 24.229537 | 4.54% |


## 7. Honest limits

The current warm base median is 18.123087 us/column-step, -16.72% relative to the supplied 21.761 anchor. The requested comparison remains against the historical 2.836× target; C uses t_forced and t_base measured in this job. The supplied historical run-to-run spread is 15–20%. Observed spreads range from 3.09% to 4.54%; individual values are in the timing table. Combining observed extrema gives warm forced/base ratios [1.306220, 1.408672] and mixed [1.290393, 1.392204]. These are descriptive extrema, not confidence intervals. Both scenario ratios remain below 2.836 even when combining the largest forced timing with the smallest baseline timing; that comparison survives the observed spread. Counts and equivalence gates do not depend on timing spread.

Forcing loops to their caps changes numerical results and subsequent state. t_forced is a cost probe only; its output is not expected to match base. These timings therefore do not isolate an identical-state, identical-branch arithmetic increment. A cap on one invocation does not fix how many invocations execute or their branch costs under arbitrary forcing. The canopy loop itself calls stomatal resistance only on IndIter==1 (SurfaceEnergyFluxVegetatedMod.F90:248); other temperature/stability branches are state dependent. The fixture fixes runoff surface/subsurface to 3, supercooling to Niu06 (1), and snow albedo to CLASS (2), leaving VIC, Koren, water-table, drainage, SNICAR, and the glacier energy solver inactive. The two groundwater initialization solvers are not linked at all. Neither scenario is a WRF real-forcing sample. These limitations prevent the requested statement that C is a proven maximum for ANY forcing.

The strict early-exit scan alone would omit SoilWaterMain's forcing-dependent 3-or-6 bound. This probe explicitly includes it and forces six before computing TimeStepFine. Fixed ground/bare/glacier controls are recorded without changing their already capped loop bodies. No extra physics options were enabled to manufacture activity in inactive solvers.

All created task files are under the authorized directory. CREATED_FILES.txt lists every file and symlink present, including copied trees and build products. No existing file was manually deleted, renamed, or moved. The original tree remains byte-identical.
